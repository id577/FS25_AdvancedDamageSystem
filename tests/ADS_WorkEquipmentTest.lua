-- Scope, shared loader activity, cylinder/pivot failures and save/stream migration.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_WorkEquipmentTest.lua")

local checks = 0
local function equal(actual, expected, message)
    checks = checks + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function near(actual, expected, message)
    checks = checks + 1
    assert(math.abs(actual - expected) < 0.00001, message)
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
-- Load the real core coordinator with only engine registration mocked.
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")

local storeItems = {}
g_storeManager = {
    getItemByXMLFilename = function(_, filename) return storeItems[filename] end
}
local nextVehicle = 0
local function makeVehicle(vehicleType, category, motorized, movingTools)
    nextVehicle = nextVehicle + 1
    local filename = "testVehicle" .. nextVehicle
    storeItems[filename] = {categoryName = category}
    local vehicle = {
        type = {name = vehicleType},
        configFileName = filename,
        isServer = true,
        motorRunning = true,
        speed = 0,
        dirtyCount = 0,
        spec_motorized = motorized ~= false and {} or nil,
        spec_cylindered = {movingTools = movingTools ~= false and {{node = 1}} or {}},
        spec_AdvancedDamageSystem = {
            reliability = 1,
            isUnderRoof = true,
            implements = {{isHead = true, mass = 10, isCylinderedMoving = false}},
            debugData = {lubricationPoints = {loader = {}}},
            adsDirtyFlag_components = 4,
            adsDirtyFlag_breakdowns = 8
        },
        getIsMotorStarted = function(self) return self.motorRunning end,
        getLastSpeed = function(self) return self.speed end,
        getIsADSExcluded = function() return false end,
        getTotalMass = function() return 10 end,
        getActiveBreakdowns = ADS_VehiclePerformance.getActiveBreakdowns,
        hasBreakdown = ADS_VehiclePerformance.hasBreakdown,
        addBreakdown = ADS_VehiclePerformance.addBreakdown,
        reconcileEffectLifecycle = function() end,
        raiseDirtyFlags = function(self) self.dirtyCount = self.dirtyCount + 1 end
    }
    AdvancedDamageSystem.initializeVehicleCapabilities(vehicle)
    ADS_VehiclePerformance.initializeState(vehicle)
    ADS_Components.initializeState(vehicle)
    ADS_Factors.initializeState(vehicle)
    ADS_Consumables.normalizeState(vehicle)
    return vehicle
end

local cases = {
    {"tractor", "frontLoaderVehicles", true},
    {"tractor", "wheelLoaderVehicles", true},
    {"tractorReverseDriving", "wheelLoaderVehicles", true},
    {"tractor", "teleLoaderVehicles", true},
    {"teleHandler", "frontLoaderVehicles", true},
    {"teleHandler", "teleLoaderVehicles", true},
    {"teleHandler", "skidSteerVehicles", true},
    {"forestryExcavator", "forestryExcavators", true},
    {"forestryExcavatorGrapple", "forestryMisc", true},
    {"forestryExcavatorHarvester", "forestryExcavators", true},
    {"forestryExcavatorHarvesterGrapple", "forestryExcavators", true},
    {"selfPropelledFellerBuncher", "forestryHarvesters", true},
    {"woodHarvester", "forestryHarvesters", true},
    {"forwarder", "forestryForwarders", true},
    {"forwarder", "forestryMisc", true},
    {"tractorForestry", "forestryMisc", true},
    {"woodTruck", "woodTransport", true},
    {"tractor", "tractorsM", false},
    {"tractorReverseDriving", "tractorsL", false},
    {"teleHandler", "forklifts", false},
    {"teleHandler", "miscDrivables", false},
    {"teleHandler", nil, false},
    {"loaderVehicle", "beetLoading", false},
    {"loaderVehicle", "miscDrivables", false},
    {"combineDrivable", "harvesters", false},
    {"truck", "trucks", false},
    {"attachableFrontloader", "frontLoaders", false},
    {"forwarderTrailer", "woodTransport", false},
    {"craneTrailer", "woodTransport", false},
    {"unknown", "wheelLoaderVehicles", false}
}
local cylinderId, pinsId = "workEquipmentHydraulicCylinders", "workEquipmentPinsBushings"
for _, case in ipairs(cases) do
    local vehicle = makeVehicle(case[1], case[2])
    local caps = vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities
    equal(caps.hasWorkEquipment, case[3], case[1] .. "/" .. tostring(case[2]) .. " scope")
    local found = {}
    for _, definition in ipairs(ADS_Components.getApplicableComponents(vehicle)) do
        found[definition.id] = true
    end
    equal(found[cylinderId] == true, case[3], "cylinder installation")
    equal(found[pinsId] == true, case[3], "pin installation")
    if case[3] then
        equal(caps.loaderEquipmentLubricationEnabled, true, "allowed crane gets loader service point")
    end
end
equal(makeVehicle("woodTruck", "woodTransport", false).spec_AdvancedDamageSystem.adsVehicleCapabilities.hasWorkEquipment,
    false, "unmotorized crane excluded")
equal(makeVehicle("woodHarvester", "forestryHarvesters", true, false).spec_AdvancedDamageSystem.adsVehicleCapabilities.hasWorkEquipment,
    false, "machine without own moving equipment excluded")

local vehicle = makeVehicle("teleHandler", "teleLoaderVehicles")
local spec = vehicle.spec_AdvancedDamageSystem
local cylinder = ADS_Components.getComponentDefinition(cylinderId)
local pins = ADS_Components.getComponentDefinition(pinsId)
local function greaseStep(seconds)
    ADS_Consumables.updateLoaderLubrication(vehicle, seconds / (ADS_Config.getConsumablesWearIntervalHours() * 3600))
    equal(ADS_Components.isComponentActive(vehicle, cylinder), ADS_Consumables.isLoaderEquipmentActive(vehicle),
        "components share grease activity")
end
equal(ADS_Consumables.isLoaderEquipmentActive(vehicle), false, "new idle vehicle has no work window")
spec.implements[1].isCylinderedMoving = true
greaseStep(1)
equal(ADS_Components.isComponentActive(vehicle, pins), true, "own boom motion activates pins")
spec.implements[1].isCylinderedMoving = false
greaseStep(30)
equal(ADS_Consumables.isLoaderEquipmentActive(vehicle), true, "30-second boundary remains active")
near(spec.loaderSinceBoomMovedSeconds, 30, "getter does not advance the timer")
greaseStep(0.01)
equal(ADS_Consumables.isLoaderEquipmentActive(vehicle), false, "window expires above 30 seconds")
vehicle.speed = 15
equal(ADS_Components.isComponentActive(vehicle, pins), false, "driving alone is not active loader work")
spec.implements[1].isCylinderedMoving = true
greaseStep(1)
vehicle.motorRunning = false
equal(ADS_Consumables.isLoaderEquipmentActive(vehicle), false, "engine-off motion is not work")
vehicle.motorRunning = true

-- Empty-boom work still exposes cylinders to cold oil; grease deficit is
-- linear and disappears outside loader work or outside the allowed scope.
spec.transmissionTemperature = 0
spec.consumables.loaderLubrication.level = 0.25
ADS_Factors.update(vehicle, 1000)
near(ADS_Factors.get(vehicle, "loaderLubricationDeficit"), 0.5, "half deficit at 25% grease")
equal(ADS_Factors.get(vehicle, "coldHydraulicOil") > 0, true, "own-boom cold oil exposure")
spec.consumables.loaderLubrication.level = 0.5
ADS_Factors.update(vehicle, 1000)
near(ADS_Factors.get(vehicle, "loaderLubricationDeficit"), 0, "no deficit at 50% grease")
spec.consumables.loaderLubrication.level = 0
ADS_Factors.update(vehicle, 1000)
near(ADS_Factors.get(vehicle, "loaderLubricationDeficit"), 1, "full deficit at empty grease point")
spec.implements[1].isCylinderedMoving = false
spec.loaderSinceBoomMovedSeconds = 31
ADS_Factors.update(vehicle, 1000)
near(ADS_Factors.get(vehicle, "loaderLubricationDeficit"), 0, "inactive deficit is zero")
near(ADS_Factors.get(vehicle, "coldHydraulicOil"), 0, "inactive own boom has no cold work")
local forklift = makeVehicle("teleHandler", "forklifts")
forklift.spec_AdvancedDamageSystem.implements[1].isCylinderedMoving = true
forklift.spec_AdvancedDamageSystem.consumables.loaderLubrication.level = 0
ADS_Factors.update(forklift, 1000)
near(ADS_Factors.get(forklift, "loaderLubricationDeficit"), 0, "mast receives no new factor")
equal(ADS_Factors.DEFINITIONS_BY_ID.workEquipmentLoad, nil, "no new load factor")

-- Existing serialization carries new IDs without extra schema/stream fields.
local xml = {values = {}}
function xml:setValue(key, value) self.values[key] = value end
function xml:getValue(key, fallback)
    if self.values[key] == nil then return fallback end
    return self.values[key]
end
ADS_Components.finalizeLoadedState(vehicle)
spec.components[cylinderId].resource = 0.42
spec.components[cylinderId].stress = 0.23
spec.components[cylinderId].defect = true
spec.components[pinsId].resource = 0.61
ADS_Components.saveState(vehicle, xml, "ads")
local restored = makeVehicle("teleHandler", "teleLoaderVehicles")
ADS_Components.loadState(restored, xml, "ads")
near(restored.spec_AdvancedDamageSystem.components[cylinderId].resource, 0.42, "saved cylinder resource")
near(restored.spec_AdvancedDamageSystem.components[cylinderId].stress, 0.23, "saved cylinder stress")
equal(restored.spec_AdvancedDamageSystem.components[cylinderId].defect, true, "saved defect flag")
near(restored.spec_AdvancedDamageSystem.components[pinsId].resource, 0.61, "saved pin resource")
xml.values["ads#componentStateVersion"] = 5
xml.values["ads#componentsState"] = "mainHydraulicPump|0.800000|0.200000|OEM|0.000|0"
local migrated = makeVehicle("teleHandler", "teleLoaderVehicles")
ADS_Components.loadState(migrated, xml, "ads")
near(migrated.spec_AdvancedDamageSystem.components.mainHydraulicPump.resource, 0.8, "migration preserves existing wear")
near(migrated.spec_AdvancedDamageSystem.components[cylinderId].resource, 0.8, "missing cylinders inherit saved condition")
near(migrated.spec_AdvancedDamageSystem.components[pinsId].resource, 0.8, "missing pins inherit saved condition")
near(migrated.spec_AdvancedDamageSystem.conditionLevel, 0.8, "new components do not inflate condition")
near(migrated.spec_AdvancedDamageSystem.components[cylinderId].stress, 0, "migration does not invent cylinder stress")
equal(migrated.spec_AdvancedDamageSystem.components[cylinderId].partType, AdvancedDamageSystem.PART_TYPES.OEM, "migration starts with OEM")
equal(migrated.spec_AdvancedDamageSystem.components[cylinderId].defect, false, "migration does not invent defects")

xml.values["ads#componentsState"] = "mainHydraulicPump|0.800000|0.200000|OEM|0.000|0;hydraulicValveBlock|0.200000|0.100000|OEM|0.000|0"
local weighted = makeVehicle("teleHandler", "teleLoaderVehicles")
ADS_Components.loadState(weighted, xml, "ads")
local pumpPrice = ADS_Components.getComponentDefinition("mainHydraulicPump").workshop.priceRatio
local valvePrice = ADS_Components.getComponentDefinition("hydraulicValveBlock").workshop.priceRatio
local expectedCondition = (0.8 * pumpPrice + 0.2 * valvePrice) / (pumpPrice + valvePrice)
near(weighted.spec_AdvancedDamageSystem.components[cylinderId].resource, expectedCondition, "migration uses existing price weights")
near(weighted.spec_AdvancedDamageSystem.components[pinsId].resource, expectedCondition, "all missing parts use one snapshot")
near(weighted.spec_AdvancedDamageSystem.conditionLevel, expectedCondition, "weighted condition remains stable")
near(weighted.spec_AdvancedDamageSystem.components.hydraulicValveBlock.resource, 0.2, "existing low resource stays unchanged")
ADS_Components.saveState(weighted, xml, "ads")
local weightedReload = makeVehicle("teleHandler", "teleLoaderVehicles")
ADS_Components.loadState(weightedReload, xml, "ads")
near(weightedReload.spec_AdvancedDamageSystem.components[cylinderId].resource, expectedCondition, "migrated resource survives reload")

-- Genuine new machines and saves without component state still use their
-- operating hours; a migration must not make an old machine fully new.
local firstLoad = makeVehicle("teleHandler", "teleLoaderVehicles")
firstLoad.getOperatingTime = function() return 20 * 3600 * 1000 end
ADS_Components.loadState(firstLoad, {getValue = function(_, _, fallback) return fallback end}, "ads")
ADS_Components.finalizeLoadedState(firstLoad)
equal(firstLoad.spec_AdvancedDamageSystem.components[cylinderId].resource < 1, true, "first ADS load uses operating hours")

-- Saved engine parts are inapplicable to this test vehicle (no motor).
xml.values["ads#componentsState"] = "turbocharger|0.800000|0.100000|OEM|0.000|0"
local changedType = makeVehicle("teleHandler", "teleLoaderVehicles")
changedType.getOperatingTime = firstLoad.getOperatingTime
ADS_Components.loadState(changedType, xml, "ads")
ADS_Components.finalizeLoadedState(changedType)
equal(changedType.spec_AdvancedDamageSystem.components[cylinderId].resource < 1, true, "no usable saved parts falls back to hours")
local ordinary = makeVehicle("tractor", "tractorsM")
ADS_Components.loadState(ordinary, xml, "ads")
equal(ordinary.spec_AdvancedDamageSystem.components[cylinderId], nil, "old save cannot install parts outside scope")

local stream, cursor = {}, 1
local function write(_, value) stream[#stream + 1] = value; return value end
local function read() local value = stream[cursor]; cursor = cursor + 1; return value end
streamWriteUInt8, streamWriteString, streamWriteBool = write, write, write
streamReadUInt8, streamReadString, streamReadBool = read, read, read
bitAND = function(a, b) return a == b and b or 0 end
ADS_Components.writeStream(vehicle, 1)
ADS_Components.readStream(restored, 1)
near(restored.spec_AdvancedDamageSystem.components[cylinderId].stress, 0.23, "initial stream symmetry")
equal(restored.spec_AdvancedDamageSystem.components[cylinderId].defect, true, "networked defect")
equal(cursor, #stream + 1, "all initial stream fields consumed")
stream, cursor = {}, 1
spec.components[pinsId].resource = 0.37
ADS_Components.writeUpdateStream(vehicle, 1, 4)
ADS_Components.readUpdateStream(restored, 1)
near(restored.spec_AdvancedDamageSystem.components[pinsId].resource, 0.37, "dirty update symmetry")
equal(cursor, #stream + 1, "all update stream fields consumed")

-- Both work-equipment components participate in normal stress simulation.
spec.components = {
    [cylinderId] = {resource = 0.01, stress = 1, partType = "OEM"},
    [pinsId] = {resource = 0.01, stress = 1, partType = "OEM"}
}
spec.implements[1].isCylinderedMoving = true
spec.consumables.loaderLubrication.level = 0
spec.transmissionTemperature = 40
ADS_Factors.update(vehicle, 1000)
ADS_Components.update(vehicle, 1000)
local M = ADS_VehiclePerformance
local failureId = "WORK_EQUIPMENT_HYDRAULIC_CYLINDERS_FAILURE"
equal(vehicle:hasBreakdown(failureId), true, "cylinder stress triggers its configured failure")
equal(vehicle:hasBreakdown("WORK_EQUIPMENT_PINS_BUSHINGS_FAILURE"), true, "pivot stress triggers its configured failure")
equal(spec.components[pinsId].resource < 0.01, true, "grease deficit causes actual resource loss")
equal(vehicle.dirtyCount > 0, true, "component changes synchronize through existing dirty flag")

-- Exercise resolved effects, not just static definitions. Healthy resources
-- isolate failure progression from the additive oil-consumption wear effect.
local balanced = makeVehicle("teleHandler", "teleLoaderVehicles")
ADS_Components.finalizeLoadedState(balanced)
local function value(v, id)
    local effect = M.resolveEffect(v, id)
    return effect ~= nil and effect.value or 0
end
local function resource(v, amount)
    v.spec_AdvancedDamageSystem.components[cylinderId].resource = amount
    M.invalidateResolvedEffects(v)
end
resource(balanced, 0.41)
near(value(balanced, "HYDRAULIC_OIL_CONSUMPTION_MODIFIER"), 0, "oil wear starts only at forty percent resource")
resource(balanced, 0.40)
near(value(balanced, "HYDRAULIC_OIL_CONSUMPTION_MODIFIER"), 1, "oil wear begins at twice baseline consumption")
resource(balanced, 0.41)
equal(M.resolveEffect(balanced, "WORK_EQUIPMENT_CYLINDER_LEAKAGE_EFFECT"), nil, "leakage wear starts only at forty percent resource")
resource(balanced, 0.31)
equal(M.resolveEffect(balanced, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT"), nil, "drift wear starts only at thirty percent resource")
resource(balanced, 0)
near(value(balanced, "HYDRAULIC_OIL_CONSUMPTION_MODIFIER"), 5, "fully worn cylinder oil modifier reaches five")
near(value(balanced, "WORK_EQUIPMENT_CYLINDER_LEAKAGE_EFFECT"), 0.25, "fully worn cylinder leaks a quarter of the boom flow at relief")
near(value(balanced, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT"), 0.20, "fully worn cylinder lets the raised boom sink")
equal(M.resolveEffect(balanced, "WORK_EQUIPMENT_SPEED_MODIFIER"), nil, "cylinder wear adds no flat slowdown")
resource(balanced, 1)
equal(balanced:addBreakdown(failureId), true, "explicit cylinder failure can be installed in scope")
local failure = balanced.spec_AdvancedDamageSystem.activeBreakdowns[failureId]
near(value(balanced, "WORK_EQUIPMENT_CYLINDER_LEAKAGE_EFFECT"), 0.35, "failure starts with thirty-five percent piston leakage")
equal(M.resolveEffect(balanced, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT"), nil, "failure starts without drift")
failure.breakdownProgress = 0.20
M.invalidateResolvedEffects(balanced)
near(value(balanced, "HYDRAULIC_OIL_CONSUMPTION_MODIFIER"), 5, "failure oil loss starts at twenty percent progress")
failure.breakdownProgress = 0.249
M.invalidateResolvedEffects(balanced)
equal(M.resolveEffect(balanced, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT"), nil, "drift remains absent below quarter progress")
failure.breakdownProgress = 0.25
M.invalidateResolvedEffects(balanced)
near(value(balanced, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT"), 0.15, "drift activates at quarter progress")
failure.breakdownProgress = 0.99
M.invalidateResolvedEffects(balanced)
equal(value(balanced, "WORK_EQUIPMENT_CYLINDER_LEAKAGE_EFFECT") < 1, true, "terminal leakage is not applied prematurely")
failure.breakdownProgress = 1
M.invalidateResolvedEffects(balanced)
near(value(balanced, "WORK_EQUIPMENT_CYLINDER_LEAKAGE_EFFECT"), 1, "terminal cylinder failure passes all the boom oil")
near(value(balanced, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT"), 0.85, "terminal failure keeps weight-dependent passive drift")
near(value(balanced, "HYDRAULIC_OIL_CONSUMPTION_MODIFIER"), 30, "terminal failure oil modifier reaches thirty")
equal(M.resolveEffect(balanced, "HYDRAULIC_SPEED_MODIFIER"), nil, "local cylinder failure does not slow other hydraulic circuits")
equal(M.resolveEffect(balanced, "HYDRAULIC_HOLD_DRIFT_EFFECT"), nil, "local cylinder failure does not add rear-hitch drift")
local terminal = M.resolveEffect(balanced, "WORK_EQUIPMENT_CYLINDER_LEAKAGE_EFFECT")
equal(terminal.metadata.disableAi, true, "terminal failure disables AI through the existing effect metadata")
resource(balanced, 0)
near(value(balanced, "HYDRAULIC_OIL_CONSUMPTION_MODIFIER"), 35, "cylinder wear and failure oil modifiers compose additively")
local definition = M.getConditionDefinition(failureId)
equal(definition.componentId, cylinderId, "failure ownership points at the new cylinder component")
equal(M.isFailureRandomlyTriggerable(failureId), true, "new failure uses normal stress triggering")
equal(definition.registryId, M.getConditionDefinition("ENGINE_SEIZURE").registryId + 1, "new short ID is appended after existing IDs")
equal(ordinary:addBreakdown(failureId), false, "ordinary tractor cannot acquire the new cylinder failure")

M.saveState(balanced, xml, "cylinderFailure")
M.loadState(restored, xml, "cylinderFailure")
near(restored.spec_AdvancedDamageSystem.activeBreakdowns[failureId].breakdownProgress, 1,
    "cylinder failure progress survives save/load")
stream, cursor = {}, 1
M.writeStream(balanced, 1)
M.readStream(restored, 1)
near(value(restored, "WORK_EQUIPMENT_CYLINDER_LEAKAGE_EFFECT"), 1, "initial performance stream restores terminal cylinder effect")
equal(cursor, #stream + 1, "new failure consumes all initial performance stream fields")
failure.breakdownProgress = 0.25
M.invalidateResolvedEffects(balanced)
stream, cursor = {}, 1
M.writeUpdateStream(balanced, 1, 8)
M.readUpdateStream(restored, 1)
near(value(restored, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT"), 0.15, "update performance stream restores cylinder drift progression")
equal(cursor, #stream + 1, "new failure consumes all update performance stream fields")

-- The pre-shift visual findings list reads the same condition inspection entry.
-- Load its actual helpers without constructing the engine GUI.
local dialogFile = assert(io.open("gui/dialogs/ADS_InspectionDialog.lua", "r"))
local dialogSource = dialogFile:read("*a"):gsub("\r\n", "\n")
dialogFile:close()
local appendFinding = assert(dialogSource:match("local function appendAdditionalLine%b().-\nend"))
local applyFindings = assert(dialogSource:match("local function applyBreakdownInspectionFindings%b().-\nend"))
local inspectVisualFindings = assert(loadstring(appendFinding .. "\n" .. applyFindings
    .. "\nreturn applyBreakdownInspectionFindings"))()
local findingKey = "ads_inspection_finding_work_equipment_hydraulic_cylinders"
local translationFile = assert(io.open("translations/l10n_ru.xml", "r"))
local translationSource = translationFile:read("*a")
translationFile:close()
local visualText = assert(translationSource:match('<text name="' .. findingKey .. '" text="([^"]+)"'))
local oldI18n = g_i18n
g_i18n = {getText = function(_, key) return key == findingKey and visualText or key end}
local lines = {}
failure.breakdownProgress = 0.249
inspectVisualFindings({vehicle = balanced}, lines)
equal(#lines, 0, "pre-shift visual finding is absent below quarter failure progress")
failure.breakdownProgress = 0.25
inspectVisualFindings({vehicle = balanced}, lines)
equal(#lines, 1, "pre-shift visual finding appears at quarter failure progress")
equal(lines[1], "На гидроцилиндрах рабочего оборудования и стреле видны подтёки масла.",
    "pre-shift visual list displays the localized oil-leak clue")
g_i18n = oldI18n

-- Pivot wear, failure progression, sensor-free presentation and persistence.
do
    local pivotFailureId = "WORK_EQUIPMENT_PINS_BUSHINGS_FAILURE"
    local pivot = makeVehicle("teleHandler", "teleLoaderVehicles")
    ADS_Components.finalizeLoadedState(pivot)
    local pivotState = pivot.spec_AdvancedDamageSystem.components[pinsId]
    local function pivotResource(amount)
        pivotState.resource = amount
        M.invalidateResolvedEffects(pivot)
    end
    pivotResource(0.31)
    equal(M.resolveEffect(pivot, "WORK_EQUIPMENT_BACKLASH_EFFECT"), nil, "healthy pivots add no input delay")
    pivotResource(0.30)
    near(value(pivot, "WORK_EQUIPMENT_BACKLASH_EFFECT"), 0, "pivot wear starts at thirty percent resource")
    pivotResource(0.15)
    near(value(pivot, "WORK_EQUIPMENT_BACKLASH_EFFECT"), 37.5, "pivot wear follows the approved quadratic curve")
    pivotResource(0)
    near(value(pivot, "WORK_EQUIPMENT_BACKLASH_EFFECT"), 150, "fully worn pivots add one hundred fifty milliseconds backlash")
    equal(M.resolveEffect(pivot, "WORK_EQUIPMENT_STICKING_EFFECT"), nil, "ordinary pivot wear adds no random jams")
    equal(M.resolveEffect(pivot, "WORK_EQUIPMENT_SPEED_MODIFIER"), nil, "ordinary pivot wear adds no continuous slowdown")

    pivotResource(1)
    equal(pivot:addBreakdown(pivotFailureId), true, "pivot failure installs within work-equipment scope")
    local pivotFailure = pivot.spec_AdvancedDamageSystem.activeBreakdowns[pivotFailureId]
    local function pivotProgress(progress)
        pivotFailure.breakdownProgress = progress
        M.invalidateResolvedEffects(pivot)
    end
    near(value(pivot, "WORK_EQUIPMENT_BACKLASH_EFFECT"), 150, "pivot failure begins with noticeable backlash")
    equal(M.resolveEffect(pivot, "WORK_EQUIPMENT_STICKING_EFFECT"), nil, "early pivot failure has no random jam")
    pivotProgress(0.249)
    equal(M.resolveEffect(pivot, "WORK_EQUIPMENT_STICKING_EFFECT"), nil, "sticking remains absent below quarter failure progress")
    pivotProgress(0.25)
    near(value(pivot, "WORK_EQUIPMENT_STICKING_EFFECT"), 0.1, "sticking starts weakly at quarter failure progress")
    pivotProgress(0.5)
    near(value(pivot, "WORK_EQUIPMENT_BACKLASH_EFFECT"), 237.5, "half-progress pivot failure increases backlash quadratically")
    near(value(pivot, "WORK_EQUIPMENT_STICKING_EFFECT"), 0.19, "half-progress sticking follows the existing severity buckets")
    pivotProgress(0.75)
    near(value(pivot, "WORK_EQUIPMENT_BACKLASH_EFFECT"), 342.5, "late pivot failure has substantial backlash")
    near(value(pivot, "WORK_EQUIPMENT_STICKING_EFFECT"), 0.505, "late pivot failure makes jams more frequent")
    pivotProgress(0.99)
    equal(M.resolveEffect(pivot, "WORK_EQUIPMENT_SPEED_MODIFIER"), nil, "pivot failure cannot lock equipment prematurely")
    pivotProgress(1)
    near(value(pivot, "WORK_EQUIPMENT_BACKLASH_EFFECT"), 500, "terminal pivot failure reaches approved maximum backlash")
    near(value(pivot, "WORK_EQUIPMENT_STICKING_EFFECT"), 1, "terminal pivot failure reaches maximum sticking strength")
    near(value(pivot, "WORK_EQUIPMENT_SPEED_MODIFIER"), -1, "terminal pivot failure locks work-equipment controls")
    local stop = M.resolveEffect(pivot, "WORK_EQUIPMENT_SPEED_MODIFIER")
    equal(stop.metadata.disableAi, true, "terminal pivot failure stops AI through existing metadata")
    equal(stop.metadata.message, "ads_breakdowns_work_equipment_pins_bushings_stage4_message",
        "terminal pivot failure has its own repair message")
    equal(M.resolveEffect(pivot, "HYDRAULIC_SPEED_MODIFIER"), nil, "pivot failure preserves other hydraulic circuits")
    equal(M.resolveEffect(pivot, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT"), nil, "pivot failure adds no cylinder drift")
    pivotResource(0)
    near(value(pivot, "WORK_EQUIPMENT_BACKLASH_EFFECT"), 500, "pivot wear and failure use the worse backlash instead of summing")

    local pivotDefinition = M.getConditionDefinition(pivotFailureId)
    equal(pivotDefinition.componentId, pinsId, "pivot failure belongs to its repairable component")
    equal(M.isFailureRandomlyTriggerable(pivotFailureId), true, "pivot failure follows normal stress triggering")
    equal(pivotDefinition.registryId, definition.registryId + 1, "pivot failure appends its short ID without shifting old IDs")
    equal(ordinary:addBreakdown(pivotFailureId), false, "ordinary tractor cannot receive boom pivot failure")
    equal(#definition.indicators, 0, "cylinder failure has no invented sensor indicator")
    equal(#pivotDefinition.indicators, 0, "pivot failure has no invented sensor indicator")
    M.recalculateAndApplyIndicators(balanced)
    M.recalculateAndApplyIndicators(pivot)
    equal(next(balanced.spec_AdvancedDamageSystem.activeIndicators), nil, "cylinder failure never lights a dashboard lamp")
    equal(next(pivot.spec_AdvancedDamageSystem.activeIndicators), nil, "pivot failure never lights a dashboard lamp")

    local pivotFindingKey = "ads_inspection_finding_work_equipment_pins_bushings"
    local pivotText = assert(translationSource:match('<text name="' .. pivotFindingKey .. '" text="([^"]+)"'))
    g_i18n = {getText = function(_, key) return key == pivotFindingKey and pivotText or key end}
    local pivotLines = {}
    pivotProgress(0.249)
    inspectVisualFindings({vehicle = pivot}, pivotLines)
    equal(#pivotLines, 0, "pivot inspection finding remains absent below quarter progress")
    pivotProgress(0.25)
    inspectVisualFindings({vehicle = pivot}, pivotLines)
    equal(#pivotLines, 1, "pivot inspection finding appears at quarter progress")
    equal(pivotLines[1], "На шарнирах стрелы заметны следы сухого трения и металлическая пыль вокруг пальцев и втулок.",
        "pre-shift inspection displays the localized dry-friction clue")
    g_i18n = oldI18n

    pivotProgress(1)
    M.saveState(pivot, xml, "pivotFailure")
    M.loadState(restored, xml, "pivotFailure")
    near(value(restored, "WORK_EQUIPMENT_SPEED_MODIFIER"), -1, "pivot terminal failure survives save/load")
    stream, cursor = {}, 1
    M.writeStream(pivot, 1)
    M.readStream(restored, 1)
    near(value(restored, "WORK_EQUIPMENT_STICKING_EFFECT"), 1, "pivot failure survives initial network stream")
    equal(cursor, #stream + 1, "pivot initial stream consumes symmetrical fields")
    pivotProgress(0.5)
    stream, cursor = {}, 1
    M.writeUpdateStream(pivot, 1, 8)
    M.readUpdateStream(restored, 1)
    near(value(restored, "WORK_EQUIPMENT_STICKING_EFFECT"), 0.19, "pivot failure progress survives update network stream")
    equal(cursor, #stream + 1, "pivot update stream consumes symmetrical fields")

    M.removeBreakdown(pivot, pivotFailureId)
    near(value(pivot, "WORK_EQUIPMENT_BACKLASH_EFFECT"), 150, "failure removal preserves the component's wear")
    equal(M.resolveEffect(pivot, "WORK_EQUIPMENT_STICKING_EFFECT"), nil, "failure removal clears sticking")
    equal(M.resolveEffect(pivot, "WORK_EQUIPMENT_SPEED_MODIFIER"), nil, "failure removal restores control")
    pivotResource(1)
    near(value(pivot, "WORK_EQUIPMENT_BACKLASH_EFFECT"), 0, "restoring resource clears remaining wear backlash")
end
print("ADS_WorkEquipmentTest: " .. checks .. " checks passed")

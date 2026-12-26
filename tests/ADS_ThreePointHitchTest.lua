-- Live output-joint detection, grease applicability and old-save reconciliation.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_ThreePointHitchTest.lua")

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
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
VehicleMotor = {TRANSMISSION_TYPE = {POWERSHIFT = 1}}
-- Deliberately distinct IDs: detection must use the engine constant.
AttacherJoints = {
    JOINTTYPE_IMPLEMENT = 17,
    JOINTTYPE_TRAILER = 23,
    JOINTTYPE_TELEHANDLER = 31,
    JOINTTYPE_WHEELLOADER = 42
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")

local storeItems = {}
g_storeManager = {
    getItemByXMLFilename = function(_, filename) return storeItems[filename] end
}
local function makeVehicle(vehicleType, category, jointTypes)
    local filename = vehicleType .. "/" .. category
    storeItems[filename] = {categoryName = category}
    local joints = {}
    for _, jointType in ipairs(jointTypes) do
        table.insert(joints, {jointType = jointType})
    end
    local vehicle = {
        type = {name = vehicleType},
        configFileName = filename,
        isServer = true,
        spec_motorized = {},
        spec_cylindered = {movingTools = {{node = 1}}},
        spec_attacherJoints = {attacherJoints = joints},
        spec_AdvancedDamageSystem = {},
        getMotor = function() return {} end,
        getTotalMass = function() return 10 end
    }
    AdvancedDamageSystem.initializeVehicleCapabilities(vehicle)
    ADS_Components.initializeState(vehicle)
    ADS_VehiclePerformance.initializeState(vehicle)
    ADS_Consumables.normalizeState(vehicle)
    ADS_Components.finalizeLoadedState(vehicle)
    return vehicle
end

local implement = AttacherJoints.JOINTTYPE_IMPLEMENT
local trailer = AttacherJoints.JOINTTYPE_TRAILER
local telehandler = AttacherJoints.JOINTTYPE_TELEHANDLER
local wheelLoader = AttacherJoints.JOINTTYPE_WHEELLOADER
local cases = {
    {"JCB 541-70", "teleHandler", "teleLoaderVehicles", {telehandler, trailer, trailer}, false, true},
    -- Merlo's omitted XML jointType is normalized to IMPLEMENT by the game.
    {"Merlo Multifarmer 44.9", "teleHandler", "teleLoaderVehicles", {telehandler, implement, trailer}, true, true},
    {"CLAAS ARION", "tractor", "tractorsS", {implement, implement, trailer}, true, false},
    {"JCB 435S without trailer hitch", "tractor", "wheelLoaderVehicles", {wheelLoader}, false, true},
    {"JCB 435S with trailer hitch", "tractor", "wheelLoaderVehicles", {wheelLoader, trailer}, false, true},
    {"tractor without implement joints", "tractor", "tractorsS", {trailer}, false, false},
    {"forestry tractor without hitch", "tractorForestry", "forestryMisc", {}, false, true},
    {"unknown machine with hitch only", "unknown", "misc", {implement}, true, false},
    {"unknown machine without grease points", "unknown", "misc", {trailer}, false, false}
}
local vehicles = {}
for _, case in ipairs(cases) do
    local vehicle = makeVehicle(case[2], case[3], case[4])
    vehicles[case[1]] = vehicle
    local spec = vehicle.spec_AdvancedDamageSystem
    local caps = spec.adsVehicleCapabilities
    equal(caps.hasThreePointHitch, case[5], case[1] .. " physical hitch")
    equal(caps.hitchLubricationEnabled, case[5], case[1] .. " grease capability")
    for _, componentId in ipairs({"threePointHitch", "hitchLiftCylinders"}) do
        equal(spec.components[componentId] ~= nil, case[5], case[1] .. " " .. componentId)
    end
    for _, componentId in ipairs({"mainHydraulicPump", "hydraulicValveBlock"}) do
        equal(spec.components[componentId] ~= nil, true, case[1] .. " keeps " .. componentId)
    end
    for _, componentId in ipairs({"workEquipmentHydraulicCylinders", "workEquipmentPinsBushings"}) do
        equal(spec.components[componentId] ~= nil, case[6], case[1] .. " work equipment scope")
    end
    equal(ADS_Consumables.isConsumableApplicable(vehicle, "hitchLubrication"), case[5],
        case[1] .. " rear hitch grease point")
    equal(ADS_Consumables.isConsumableApplicable(vehicle, "ptoLubrication"), false,
        case[1] .. " no PTO grease point without an output")
    equal(caps.requiresLubrication, caps.workUnitLubricationEnabled
        or caps.frontAxleSteeringLubricationEnabled or caps.loaderEquipmentLubricationEnabled
        or caps.hitchLubricationEnabled, case[1] .. " total grease applicability")
end
equal(vehicles["unknown machine with hitch only"].spec_AdvancedDamageSystem.adsVehicleCapabilities.requiresLubrication,
    true, "a hitch alone requires grease")
equal(vehicles["unknown machine without grease points"].spec_AdvancedDamageSystem.adsVehicleCapabilities.requiresLubrication,
    false, "a trailer joint alone requires no grease")

equal(ADS_VehicleProfile.detectHasThreePointHitch(nil), false, "no vehicle")
equal(ADS_VehicleProfile.detectHasThreePointHitch({}), false, "no output specialization")
equal(ADS_VehicleProfile.detectHasThreePointHitch({spec_attacherJoints = {}}), false, "unloaded output list")
equal(ADS_VehicleProfile.detectHasThreePointHitch({spec_attacherJoints = {attacherJoints = {{}}}}),
    false, "an untyped runtime joint is not evidence")
equal(ADS_VehicleProfile.detectHasThreePointHitch({spec_attachable = {inputAttacherJoints = {{jointType = implement}}}}),
    false, "input implement joint is not an output hitch")
local engineJoints = AttacherJoints
AttacherJoints = nil
equal(ADS_VehicleProfile.detectHasThreePointHitch(vehicles["CLAAS ARION"]), false, "missing engine constants")
AttacherJoints = engineJoints
do
    local tractor = makeVehicle("tractor", "tractorsM", {implement, trailer})
    local spec = tractor.spec_AdvancedDamageSystem
    local native = localToLocal
    localToLocal = function(node) return 0, 0, node end
    tractor.rootNode = 100
    local lift = tractor.spec_attacherJoints.attacherJoints[1]
    lift.jointTransform = 2
    local front = {outputNode = 2, attacherJointIndices = {[1] = true}}
    local rear = {outputNode = -2, attacherJointIndices = {[2] = true}}
    tractor.spec_powerTakeOffs = {outputPowerTakeOffs = {front, rear}}
    local caps = AdvancedDamageSystem.initializeVehicleCapabilities(tractor)
    equal(caps.hitchLubricationEnabled, false, "front-only lift cannot add rear grease")
    equal(caps.ptoLubricationEnabled, true, "drawbar PTO without rear linkage")
    equal(spec.externalPtoOutputs[front] and spec.externalPtoOutputs[rear], true, "both genuine outputs qualify")
    lift.jointTransform = -2
    caps = AdvancedDamageSystem.initializeVehicleCapabilities(tractor)
    ADS_Consumables.finalizeLoadedState(tractor)
    equal(caps.hitchLubricationEnabled, true, "rear lift has its own grease")
    equal(ADS_Consumables.isConsumableApplicable(tractor, "hitchLubrication"), true, "hitch point available")
    equal(ADS_Consumables.isConsumableApplicable(tractor, "ptoLubrication"), true, "PTO point available")
    equal(spec.consumables.hitchLubrication ~= spec.consumables.ptoLubrication, true,
        "both shaft outputs share a grease supply separate from the lift")
    tractor.spec_powerTakeOffs = {localPowerTakeOffs = {{}}, inputPowerTakeOffs = {{}},
        outputPowerTakeOffs = {{skipToInputAttacherIndex = 1}}}
    caps = AdvancedDamageSystem.initializeVehicleCapabilities(tractor)
    equal(caps.ptoLubricationEnabled, false, "internal and pass-through drives do not create a service point")
    equal(spec.externalPtoOutputs, nil, "configuration changes drop stale output identities")
    localToLocal = native
end

local jcb = vehicles["JCB 541-70"]
jcb.spec_AdvancedDamageSystem.adsVehicleCapabilities.hitchLubricationEnabled = true
equal(ADS_Components.isApplicable(jcb, ADS_Components.APPLICABILITY.THREE_POINT_HITCH),
    false, "a grease flag cannot install a physical hitch")
AdvancedDamageSystem.initializeVehicleCapabilities(jcb)

-- The live list reflects the selected configuration, not all XML options.
local configured = makeVehicle("unknown", "misc", {trailer})
configured.configurations = {attacherJoint = 1}
configured.xmlFile = {getValue = function() return "implement" end}
AdvancedDamageSystem.initializeVehicleCapabilities(configured)
equal(configured.spec_AdvancedDamageSystem.adsVehicleCapabilities.hasThreePointHitch, false,
    "unselected implement option in XML is ignored")
table.insert(configured.spec_attacherJoints.attacherJoints, {jointType = implement})
configured.configurations.attacherJoint = 2
AdvancedDamageSystem.initializeVehicleCapabilities(configured)
equal(configured.spec_AdvancedDamageSystem.adsVehicleCapabilities.hasThreePointHitch, true,
    "selected implement option present in live list")
configured.spec_attacherJoints.attacherJoints[2] = nil
configured.configurations.attacherJoint = 1
AdvancedDamageSystem.initializeVehicleCapabilities(configured)
equal(configured.spec_AdvancedDamageSystem.adsVehicleCapabilities.hitchLubricationEnabled, false,
    "reinitialization does not retain a removed hitch")

local xml = {values = {}}
function xml:setValue(key, value) self.values[key] = value end
function xml:getValue(key, fallback)
    if self.values[key] == nil then return fallback end
    return self.values[key]
end
xml.values["ads#componentStateVersion"] = 5
xml.values["ads#componentSimulationTime"] = 12.5
xml.values["ads#componentsState"] = table.concat({
    "mainHydraulicPump|0.800000|0.200000|PREMIUM|3.500|1",
    "hydraulicValveBlock|0.200000|0.100000|OEM|2.500|0",
    "threePointHitch|0.990000|0.700000|OEM|1.500|1",
    "hitchLiftCylinders|0.990000|0.600000|OEM|1.250|0"
}, ";")
ADS_Components.loadState(jcb, xml, "ads")
local spec = jcb.spec_AdvancedDamageSystem
spec.activeBreakdowns = {
    THREE_POINT_HITCH_FAILURE = {breakdownProgress = 0.7},
    HITCH_LIFT_CYLINDERS_FAILURE = {breakdownProgress = 0.6},
    MAIN_HYDRAULIC_PUMP_FAILURE = {breakdownProgress = 0.2}
}
ADS_VehiclePerformance.saveState(jcb, xml, "ads")
ADS_VehiclePerformance.loadState(jcb, xml, "ads")
ADS_Components.finalizeLoadedState(jcb)
equal(spec.components.threePointHitch, nil, "old save removes false hitch")
equal(spec.components.hitchLiftCylinders, nil, "old save removes false lift cylinders")
equal(spec.activeBreakdowns.THREE_POINT_HITCH_FAILURE, nil, "old hitch failure removed")
equal(spec.activeBreakdowns.HITCH_LIFT_CYLINDERS_FAILURE, nil, "old lift failure removed")
near(spec.activeBreakdowns.MAIN_HYDRAULIC_PUMP_FAILURE.breakdownProgress, 0.2, "unrelated failure retained")
near(spec.components.mainHydraulicPump.resource, 0.8, "pump resource retained")
near(spec.components.mainHydraulicPump.stress, 0.2, "pump stress retained")
near(spec.components.mainHydraulicPump.lastStressTime, 3.5, "pump stress time retained")
equal(spec.components.mainHydraulicPump.partType, AdvancedDamageSystem.PART_TYPES.PREMIUM, "pump part tier retained")
equal(spec.components.mainHydraulicPump.defect, true, "pump defect retained")
near(spec.components.hydraulicValveBlock.resource, 0.2, "valve resource retained")
near(spec.componentSimulationTime, 12.5, "simulation time retained")
local pumpPrice = ADS_Components.getComponentDefinition("mainHydraulicPump").workshop.priceRatio
local valvePrice = ADS_Components.getComponentDefinition("hydraulicValveBlock").workshop.priceRatio
local savedCondition = (0.8 * pumpPrice + 0.2 * valvePrice) / (pumpPrice + valvePrice)
for _, componentId in ipairs({"workEquipmentHydraulicCylinders", "workEquipmentPinsBushings"}) do
    near(spec.components[componentId].resource, savedCondition, "missing equipment inherits surviving saved condition")
    equal(spec.components[componentId].defect, false, "missing equipment has no invented defect")
end
near(spec.conditionLevel, savedCondition, "removed hitch does not inflate migration condition")
ADS_Components.saveState(jcb, xml, "ads")
local reloaded = makeVehicle("teleHandler", "teleLoaderVehicles", {telehandler, trailer})
ADS_Components.loadState(reloaded, xml, "ads")
ADS_Components.finalizeLoadedState(reloaded)
equal(reloaded.spec_AdvancedDamageSystem.components.threePointHitch, nil, "false hitch stays absent after resave")
near(reloaded.spec_AdvancedDamageSystem.components.mainHydraulicPump.resource, 0.8, "pump survives resave")

for _, name in ipairs({"Merlo Multifarmer 44.9", "CLAAS ARION"}) do
    local vehicle = vehicles[name]
    local state = vehicle.spec_AdvancedDamageSystem
    state.components.threePointHitch = {resource = 0.43, stress = 0.27, lastStressTime = 4.25, partType = "OEM", defect = true}
    state.components.hitchLiftCylinders = {resource = 0.61, stress = 0.38, lastStressTime = 5.5, partType = "OEM", defect = false}
    ADS_Components.saveState(vehicle, xml, "ads")
    ADS_Components.loadState(vehicle, xml, "ads")
    state.activeBreakdowns = {
        THREE_POINT_HITCH_FAILURE = {breakdownProgress = 0.27},
        HITCH_LIFT_CYLINDERS_FAILURE = {breakdownProgress = 0.38}
    }
    ADS_VehiclePerformance.saveState(vehicle, xml, "ads")
    ADS_VehiclePerformance.loadState(vehicle, xml, "ads")
    ADS_Components.finalizeLoadedState(vehicle)
    near(state.components.threePointHitch.resource, 0.43, name .. " saved hitch resource")
    near(state.components.threePointHitch.stress, 0.27, name .. " saved hitch stress")
    near(state.components.threePointHitch.lastStressTime, 4.25, name .. " saved hitch time")
    equal(state.components.threePointHitch.defect, true, name .. " saved hitch defect")
    equal(state.components.threePointHitch.partType, AdvancedDamageSystem.PART_TYPES.OEM, name .. " saved hitch tier")
    near(state.components.hitchLiftCylinders.resource, 0.61, name .. " saved lift resource")
    near(state.components.hitchLiftCylinders.stress, 0.38, name .. " saved lift stress")
    near(state.components.hitchLiftCylinders.lastStressTime, 5.5, name .. " saved lift time")
    equal(state.components.hitchLiftCylinders.defect, false, name .. " saved lift defect")
    near(state.activeBreakdowns.THREE_POINT_HITCH_FAILURE.breakdownProgress, 0.27, name .. " hitch failure retained")
    near(state.activeBreakdowns.HITCH_LIFT_CYLINDERS_FAILURE.breakdownProgress, 0.38, name .. " lift failure retained")
end
print("ADS_ThreePointHitchTest: " .. checks .. " checks passed")

-- Stock and custom mower construction, independent ownership, wear, failures and job control.
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory, g_currentModName = "", "FS25_AdvancedDamageSystem"
g_modsDirectory, g_baseDirectory = "C:/Mods/", "C:/Game/"
g_currentMission = {time = 1000}
AttacherJoints = {JOINTTYPE_CUTTER = 3, JOINTTYPE_CUTTERHARVESTER = 4}
Logging = {warning = function() end}
g_brandManager = {getBrandByIndex = function() return {name = "LIZARD"} end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")
dofile("scripts/core/ADS_ImplementState.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
dofile("scripts/core/ADS_ImplementSpecialization.lua")
WorkAreaType = {MOWER = 1, AUXILIARY = 2}
g_i18n = {getText = function(_, key) return key end}
local P, L = ADS_VehiclePerformance, ADS_Consumables
local C, F, S = ADS_Components, ADS_Factors, ADS_ImplementState

local checks = 0
local function equal(actual, expected, label)
    checks = checks + 1
    assert(actual == expected, label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

local function mower(path, tractor, powered, xml)
    local spec = {}
    local area = {index = 1, type = WorkAreaType.MOWER, workWidth = 3}
    local v = {
        configFileName = "data/vehicles/" .. path .. ".xml",
        xmlFile = xml,
        type = {name = powered and "selfPropelledMower" or "mower"},
        spec_mower = {workAreas = {area}}, spec_workArea = {workAreas = {area}},
        isServer = true, speed = 0, speedLimit = 20, attacher = tractor,
        getName = function(self) return self.configFileName end,
        getBrand = function() return 1 end,
        getIsTurnedOn = function(self) return self.on == true end,
        setIsTurnedOn = function(self, on) self.on = on end,
        getIsLowered = function(self) return self.lowered == true end,
        getIsUnfolded = function(self) return not self.folded end,
        getAttacherVehicle = function(self) return self.attacher end,
        getRootVehicle = function(self) return self.attacher or self end,
        getLastSpeed = function(self) return self.speed end,
        getRawSpeedLimit = function(self) return self.speedLimit end,
        getIsADSImplementExcluded = function() return spec.isExcludedByPlayer end,
        getIsADSExcluded = function() return spec.isExcludedByPlayer end,
        getIsMotorStarted = function() return true end,
        isUnderService = ADS_Maintenance.isUnderService,
        addBreakdown = P.addBreakdown, hasBreakdown = P.hasBreakdown, getActiveBreakdowns = P.getActiveBreakdowns
    }
    if powered then
        v.spec_motorized, v.spec_enterable, v.spec_AdvancedDamageSystem = {}, {}, spec
        AdvancedDamageSystem.initializeVehicleCapabilities(v)
        L.initializeState(v)
    else
        v.spec_AdvancedDamageSystemImplement = spec
        v.spec_attachable = {inputAttacherJoints = {{jointType = 1}}}
        S.initializeState(v)
        ADS_VehicleProfile.resolveImplementProfile(v)
        S.detectCapabilities(v)
        L.initializeImplementState(v)
    end
    C.initializeState(v)
    C.initializeFromOperatingHours(v, 0)
    return v, spec, ADS_Mowers.getProfile(v)
end

for _, id in ipairs({"mowerBar", "mowerKnife", "mowerDrive", "mowerMerger", "mowerConditioner", "mowerSuspension"}) do
    local path = "images/icons/service/components/" .. id .. ".dds"
    equal(C.getComponentIconPath(id), path, "component art")
    local file = assert(io.open(path, "rb"))
    equal(file:read(4), "DDS ", "component texture")
    file:close()
end

local tractor = {
    spec_AdvancedDamageSystem = {components = {}, consumables = {}}, spec_motorized = {},
    getIsMotorStarted = function() return true end,
    getIsAIActive = function(self) return self.ai end,
    getIsFieldWorkActive = function(self) return self.field end,
    getIsCpFieldWorkActive = function(self) return self.cp end,
    stopCurrentAIJob = function(self) self.ai = false end
}
local frontPath, rearPath = "kuhn/gmd3123F/gmd3123F", "samasz/kdd941STH/kdd941STH"
local poweredPath = "krone/bigM450/bigM450"
for _, model in ipairs({
    {frontPath}, {"kuhn/gmd8730/gmd8730"}, {"samasz/kdf341S/kdf341S", true},
    {"samasz/xt390/xt390"}, {rearPath, true, true}, {"elho/duett7300/duett7300", true},
    {"vermeer/tm1410/tm1410", false, false, true}, {poweredPath, true, true}
}) do
    local path = model[1]
    local powered = path == poweredPath
    local v, spec, profile = mower(path, tractor, powered)
    assert(profile and profile.kind == "disc", path)
    local parts = spec.components
    for id, installed in pairs({
        mowerDrive = true, mowerBar = true, mowerKnife = false, mowerSuspension = powered,
        mowerConditioner = model[2] == true, mowerMerger = model[3] == true,
        implementFrame = not powered, implementRunningGear = model[4] == true,
        headerDrive = false, headerFeed = false
    }) do
        equal(parts[id] ~= nil, installed, path .. " " .. id)
    end
    equal(profile.hasOwnHydraulicDrive, path == rearPath, path .. " isolated drive")
    assert(L.getConsumableState(v, "gearOil"))
    if not powered then
        equal(S.isStandaloneServiceImplement(v), true, path .. " remains independent")
        equal(ADS_Headers.getProfile(v), nil, path .. " header detection")
        v.attacher = nil
        equal(S.isStandaloneServiceImplement(v), true, path .. " detached service")
    end
end

-- The profile requires real mowing areas. A cutter, a hand tool and
-- a configuration which only keeps auxiliary drops must not acquire parts.
local V = ADS_VehicleProfile
equal(V.detectMowerProfile({spec_cutter = {}}), nil, "swather header")
local auxiliary = {spec_mower = {}, spec_workArea = {workAreas = {{type = 2}}}}
equal(V.detectMowerProfile(auxiliary), nil, "drop areas only")
auxiliary.spec_pushHandTool, auxiliary.spec_workArea.workAreas[1].type = {}, 1
equal(V.detectMowerProfile(auxiliary), nil, "walk-behind mower")
local options = {
    ["vehicle.advancedDamageSystem.mower#kind"] = "sickle",
    ["vehicle.advancedDamageSystem.mower#hasJoints"] = false,
    ["vehicle.advancedDamageSystem.mower#hasChains"] = true
}
local custom, customState = mower("custom/sickle", tractor, false,
    {getValue = function(_, key, default) if options[key] ~= nil then return options[key] end return default end})
assert(customState.components.mowerKnife and not customState.components.mowerBar)
equal(L.isConsumableApplicable(custom, "implementJointLubrication"), false, "joint override")
equal(L.isConsumableApplicable(custom, "implementChainLubrication"), true, "chain override")
equal(L.isConsumableApplicable(custom, "gearOil"), false, "no invented gearbox")
local function setup(v)
    local result = {}
    for _, row in ipairs(ADS_VehicleSetup.getFieldStates(v)) do
        assert(result[row.path] == nil, row.path)
        result[row.path] = row.value
    end
    return result
end
local customFields = setup(custom)
equal(customFields["mower.kind"], "sickle", "XML construction")
equal(customFields["mower.hydraulicOilLiters"], 0, "inactive reservoir default")
equal(customFields["mower.hasHydraulicFilter"], false, "inactive filter default")
equal(customFields["header.kind"], nil, "no header options")
local front, fs = mower(frontPath, tractor)
local rear, rs = mower(rearPath, tractor)
tractor.spec_attacherJoints = {attachedImplements = {{object = front}, {object = rear}}}
equal(ADS_Maintenance.getWorkshopHeader(tractor), nil, "no common workshop order")
equal(S.getAttachedFrontLoader(tractor), nil, "no loader service link")
equal(setup(rear)["mower.hydraulicOilLiters"], 33, "catalog oil capacity")
equal(rs.consumables.hydraulicOil ~= nil, true, "conveyor reservoir")
equal(rs.consumables.hydraulicOilFilter ~= nil, true, "conveyor filter")
equal(fs.consumables.hydraulicOil, nil, "tractor supplied lift only")
-- An order stays local to the front tool even when a running tractor
-- pauses progress. A drive command arriving during that hold cannot cut.
do
    local function allowed() return true end
    local function unexpectedCut() error("service mower reached native cutting") end
    local impl, m = AdvancedDamageSystemImplement, ADS_Maintenance
    local order = {status = m.WORK_ORDER_STATUS.DRAFT}
    fs.workOrder = order
    equal(impl.getCanBeTurnedOn(front, allowed), true, "draft leaves mower available")
    order.status, order.hold = m.WORK_ORDER_STATUS.RUNNING, {labelKey = "ads_ws_error_engineRunning"}
    front.on, front.lowered, rear.on = true, true, true
    equal(impl.getCanBeTurnedOn(front, allowed), false, "order blocks startup")
    equal(impl.getTurnedOnNotAllowedWarning(front, nil), "ads_mower_under_service", "reason for blocked startup")
    equal(ADS_Mowers.getWorkingWarning(front, true, false), nil, "restriction notices can be disabled")
    equal(ADS_Mowers.getActivity(front), false, "no load during hold")
    local changed, total = ADS_Mowers.processArea(front, unexpectedCut, front.spec_mower.workAreas[1], 100)
    equal(changed, 0, "no mowing before shutdown")
    equal(total, 0, "no area credited")
    P.syncDisableAiWorkersForImplement(front)
    equal(front.on, false, "stop a late drive command")
    equal(ADS_Mowers.getWorkingWarning(front), "ads_mower_under_service", "notice after forced stop")
    tractor.ai, tractor.field = true, true
    P.syncDisableAiWorkersForImplement(front)
    equal(tractor.ai, true, "idle service mower leaves other jobs running")
    equal(impl.getCanBeTurnedOn(rear, allowed), true, "rear mower can engage")
    equal(rear.on, true, "other drive unaffected")
    equal(tractor:getIsMotorStarted(), true, "carrier still runs")
    tractor.ai, tractor.field, front.lowered, fs.workOrder = false, false, false, nil
    equal(impl.getCanBeTurnedOn(front, allowed), true, "release after order")
    local powered, spec = mower(poweredPath, nil, true)
    spec.workOrder, powered.on = order, true
    equal(P.getCanBeTurnedOnOverwrite(powered, allowed), false, "self-propelled drive locked")
    equal(P.getMowerNotAllowedWarning(powered, nil), "ads_mower_under_service", "self-propelled warning")
    equal(ADS_Mowers.processArea(powered, unexpectedCut, powered.spec_mower.workAreas[1], 100), 0, "no powered cut")
    P.syncDisableAiWorkers(powered)
    equal(powered.on, false, "self-propelled drive stopped")
    spec.workOrder = nil
    equal(P.getCanBeTurnedOnOverwrite(powered, allowed), true, "self-propelled drive released")
end
-- Feed a routed cut through the server sampler before the component tick.
local function routedCut(v, section, dt, load)
    local params = v.spec_mower.workAreaParameters
    params.lastUsedAreas = params.lastUsedAreas + 1
    section.pickedUpLiters = section.workWidth * v.speedLimit * dt / 3600
        * ADS_Config.COMPONENTS.MOWER.FULL_LOAD_LITERS_PER_SQM * load
    return 1, 1
end
local function step(v, dt, load)
    g_currentMission.time = g_currentMission.time + dt
    if load > 0 then
        v.spec_mower.workAreaParameters = {lastUsedAreas = 0}
        ADS_Mowers.processArea(v, routedCut, v.spec_mower.workAreas[1], dt, load)
    end
    S.updateHitchContext(v)
    S.updateOperatingState(v)
    F.updateImplement(v, dt, false)
    C.update(v, dt, {inactive = false})
end
front.on, rear.on, rear.speed = true, true, 30
local area = rear.spec_mower.workAreas[1]
area.dropWindrow, area.dropAreaIndex = true, 3
rear.spec_workArea.workAreas = {area, {type = 2}, {type = 2}}
rear.spec_workMode = {state = 2, workModes = {
    {name = "action_workMode_broad", workAreas = {{workAreaIndex = 1, dropAreaIndex = 2}}},
    {name = "swath", workAreas = {{workAreaIndex = 1, dropAreaIndex = 3}}}
}}
rs.consumables.hydraulicOil.quality, rs.consumables.gearOil.quality = 0.1, 0.1
step(rear, 5000, 1)
equal(rs.operatingState.mowerDriveActive, true, "drive")
assert(math.abs(rs.operatingState.mowerLoad - 1) < 0.00001)
assert(F.get(rear, "implementWorkOverspeed") > 0)
assert(F.get(rear, "mowerMergerHydraulicLubricationDeficit") > 0)
assert(F.get(rear, "gearOilLubricationDeficit") > 0)
assert(C.isComponentActive(rear, "mowerMerger"))
assert(math.abs(rs.componentDebug.mowerMerger.baseActivityRate - 1) < 0.00001)
step(rear, 5000, 0.5)
assert(math.abs(rs.componentDebug.mowerMerger.baseActivityRate - 0.65) < 0.00001)
area.dropWindrow = false
step(rear, 5000, 1)
equal(C.isComponentActive(rear, "mowerMerger"), false, "empty belts under full cutting load")
equal(C.isComponentIdle(rear, "mowerMerger"), true, "belts still turning")
equal(rs.componentDebug.mowerMerger.baseActivityRate, 0.30, "empty belt wear")
assert(math.abs(rs.componentDebug.mowerBar.baseActivityRate - 1) < 0.00001)
area.dropWindrow, area.dropAreaIndex = true, 2
rear.spec_workMode.state = 1
step(rear, ADS_Config.IMPLEMENT.WORK_PROCESSING_WINDOW_MS + 1, 0)
equal(F.get(rear, "mowerMergerHydraulicLubricationDeficit"), 0, "inactive belts")
equal(C.isComponentIdle(rear, "mowerBar"), true, "spinning empty")
equal(C.isComponentIdle(rear, "mowerMerger"), false, "broad discharge")
step(rear, 250, 1)
rear.attacher = nil
ADS_Mowers.resetActivity(rear)
equal(ADS_Mowers.getActivity(rear), false, "detached with stale turn-on state")
rear.attacher = tractor
local _, newLoad = ADS_Mowers.getActivity(rear)
equal(newLoad, 0, "cut sample cleared for new carrier")
rear.on = false
step(rear, 250, 0)
equal(C.isComponentIdle(rear, "mowerDrive"), false, "transport")

-- A KDD's conveyor tank and the tractor-fed lift run independently. Use
-- opposite oil conditions so reading the wrong reservoir fails the test.
for _, separate in ipairs({true, false}) do
    local supply = {components = {hydraulicHoses = {}}, consumables = {
        hydraulicOil = {level = 1}, transmissionHydraulicOil = {level = 1}
    }}
    local carrier = {spec_AdvancedDamageSystem = supply, spec_motorized = {},
        adsSeparateHydraulicCircuit = separate, getIsMotorStarted = function() return true end}
    local tool, spec = mower(rearPath, carrier)
    local cylinder = spec.components.implementHydraulicCylinders
    local id = "headerCylinderHydraulicLubricationDeficit"
    local workingKey = separate and "hydraulicOil" or "transmissionHydraulicOil"
    local oils = supply.consumables
    local function setSupply(quality, level)
        oils.hydraulicOil.quality = separate and quality or 1 - quality
        oils.transmissionHydraulicOil.quality = separate and 1 - quality or quality
        oils[workingKey].level = level or 1
        supply.hydraulicLubricationLevel = L.calculateOilLubrication(carrier, "hydraulicOil", oils.hydraulicOil)
        supply.transmissionHydraulicLubricationLevel =
            L.calculateOilLubrication(carrier, "transmissionHydraulicOil", oils.transmissionHydraulicOil)
    end
    local function near(actual, expected, label)
        equal(math.abs(actual - expected) < 1e-9, true, workingKey .. " " .. label .. " (" .. actual .. ")")
    end
    tool.spec_attachable.lowerAnimation = "lowerDeck"
    tool.getIsAnimationPlaying = function(self, name) return self.lifting and name == "lowerDeck" end
    tool.lifting = true
    spec.consumables.hydraulicOil.quality = 0.1
    setSupply(1)
    step(tool, 1000, 0)
    equal(spec.operatingState.hasHydraulicMotion, true, "lift active with mowing drive off")
    near(F.get(tool, id), 0, "poor conveyor oil cannot affect lift")
    local baseline = spec.componentDebug.implementHydraulicCylinders.resourceLossPerHour
    assert(baseline > 0)
    spec.consumables.hydraulicOil.quality = 1
    setSupply(0.1)
    step(tool, 1000, 0)
    near(F.get(tool, id), 0.8, "poor tractor oil affects lift")
    near(spec.componentDebug.implementHydraulicCylinders.resourceLossPerHour, baseline * 4.2, "same wear as header")
    assert(cylinder.totalStress > 0)
    near(cylinder.maintenanceStress, cylinder.totalStress, "maintenance evidence")
    local shown = {}
    for _, entry in ipairs(F.getDisplayEntries(tool)) do shown[entry.id] = true end
    equal(shown[id], true, "cylinder oil diagnostic")
    tool.lifting, tool.on = false, true
    local total = cylinder.totalStress
    step(tool, 1000, 1)
    near(F.get(tool, id), 0, "stationary lift during mowing")
    near(cylinder.totalStress, total, "no oil stress while stationary")
    tool.lifting, tool.on = true, false
    setSupply(1, 0.16)
    tool:addBreakdown("IMPLEMENT_HYDRAULIC_HOSES_FAILURE", {breakdownProgress = 0.8})
    local before = cylinder.maintenanceStress
    step(tool, 1000, 0)
    assert(F.get(tool, id) > 0 and cylinder.totalStress > total)
    near(cylinder.maintenanceStress, before, "hose leak alone is not neglect")
    setSupply(0.25, 0.16)
    total = cylinder.totalStress
    step(tool, 1000, 0)
    near(cylinder.maintenanceStress - before, (cylinder.totalStress - total) * 0.5 / F.get(tool, id),
        "only independent quality loss counts during leak")
    carrier.getIsADSExcluded = function() return true end
    step(tool, 1000, 0)
    near(F.get(tool, id), 0, "excluded tractor")
    carrier.getIsADSExcluded = nil
    tool.attacher = nil
    step(tool, 1000, 0)
    near(F.get(tool, id), 0, "disconnected supply")
end

-- A stationary lift has no base operating wear. It remains exposed to
-- transport vibration and to ordinary outdoor aging when parked.
do
    local factors = {vibration = 0}
    local carrier = {spec_motorized = {}, spec_AdvancedDamageSystem = {factorFrame = {values = factors}},
        getIsMotorStarted = function() return true end}
    local tool, spec = mower(rearPath, carrier)
    local cylinder = spec.components.implementHydraulicCylinders
    local function stationaryLift(speed, drive, load, label)
        tool.speed, tool.on = speed, drive
        local before = cylinder.resource
        step(tool, 1000, load)
        local data = spec.componentDebug.implementHydraulicCylinders
        equal(data.isIdle, true, label .. " stationary rods")
        equal(data.baseActivityRate, 0, label .. " no base cylinder wear")
        equal(cylinder.resource < before, factors.vibration > 0, label .. " cylinder wear")
        return data
    end
    stationaryLift(12, true, 1, "mowing")
    stationaryLift(0, true, 0, "stationary with PTO on")
    stationaryLift(12, false, 0, "smooth transport")
    factors.vibration = 0.5
    local rough = stationaryLift(12, false, 0, "rough transport")
    equal(rough.dominantFactorId, "implementVibration", "vibration still reaches the cylinders")
    local spinning = stationaryLift(12, true, 0, "rough transport with PTO on")
    equal(spinning.resourceLossPerHour, rough.resourceLossPerHour, "mounted lift sees the same vibration")
    tool.speed, tool.attacher = 0, nil
    local parked = cylinder.resource
    C.update(tool, 1000, {inactive = true, isUnderRoof = true})
    equal(cylinder.resource, parked, "sheltered lift")
    C.update(tool, 1000, {inactive = true, isUnderRoof = false})
    equal(cylinder.resource < parked, true, "unsheltered lift ages")
end

-- A spinning cutter on a cleared strip must not suspend running-gear wear.
do
    local factors = {vibration = 0.5}
    local carrier = {spec_motorized = {}, spec_AdvancedDamageSystem = {factorFrame = {values = factors}},
        getIsMotorStarted = function() return true end}
    local drawn, spec = mower("vermeer/tm1410/tm1410", carrier)
    local function rolling(speed, drive, load, dt, expected, label)
        drawn.speed, drawn.on = speed, drive
        local before = spec.components.implementRunningGear.resource
        step(drawn, dt, load)
        local gear = spec.componentDebug.implementRunningGear
        equal(gear.baseActivityRate, expected, label)
        equal(gear.isActive, expected == 1, label .. " transport")
        equal(gear.isIdle, expected == 0.35, label .. " mowing")
        equal(spec.components.implementRunningGear.resource < before, expected > 0, label .. " resource")
        local vibration = expected == 1 and ADS_Config.FACTORS.IMPLEMENT_VIBRATION.ENABLED and factors.vibration or 0
        equal(F.get(drawn, "implementVibration"), vibration, label .. " transmitted vibration")
        return gear
    end
    local towing = rolling(15, false, 0, 250, 1, "road")
    local empty = rolling(15, true, 0, 250, 1, "spinning over cut grass")
    assert(towing.resourceLossPerHour > towing.baseResourceLossPerHour)
    equal(empty.resourceLossPerHour, towing.resourceLossPerHour, "same total transport wear with PTO on")
    equal(spec.componentDebug.mowerBar.isIdle, true, "bar still spins empty")
    local cutting = rolling(15, true, 0.5, 250, 0.35, "cutting")
    equal(cutting.resourceLossPerHour, cutting.baseResourceLossPerHour, "no transport penalty while cutting")
    rolling(15, true, 0, 50, 0.35, "brief gap in crop flow")
    rolling(0, true, 0, 50, 0, "stopped with recent cut")
    equal(spec.operatingState.hasWorkContact, true, "last cut still in processing window")
    factors.vibration = 0.25
    rolling(15, true, 0, ADS_Config.IMPLEMENT.WORK_PROCESSING_WINDOW_MS + 1, 1, "clear headland")
    local config = ADS_Config.FACTORS.IMPLEMENT_VIBRATION
    local enabled = config.ENABLED
    config.ENABLED = false
    local disabled = rolling(15, true, 0, 250, 1, "vibration disabled")
    equal(disabled.resourceLossPerHour, disabled.baseResourceLossPerHour, "vibration setting respected")
    config.ENABLED = enabled
    rolling(0, true, 0, 250, 0, "standing with PTO on")
    rolling(0, false, 0, 250, 0, "parked")
    drawn.attacher = nil
    rolling(15, false, 0, 250, 0, "detached mower carried as cargo")
end

-- Moving over cut grass still loads a cracked frame at road speed. The
-- rotating drive retains its own base rate, so compare the speed penalty.
do
    local function pass(speed, drive, load, cracked)
        local tool, spec = mower(rearPath, tractor)
        tool.speed, tool.on, tool.lowered = speed, drive, load > 0
        if cracked then tool:addBreakdown("IMPLEMENT_FRAME_FAILURE", {breakdownProgress = 0.25}) end
        step(tool, 1000, load)
        local fault = spec.activeBreakdowns and spec.activeBreakdowns.IMPLEMENT_FRAME_FAILURE
        return F.get(tool, "implementTransportSpeed"), fault and fault.breakdownProgress,
            spec.components.implementFrame.resource
    end
    local transport = ADS_Config.FACTORS.IMPLEMENT_TRANSPORT_SPEED
    local road, slowCrack = pass(15, true, 0, true)
    equal(road, 0, "no speed penalty at the threshold")
    local towing = pass(30, false, 0, true)
    local spinning, fastCrack = pass(30, true, 0, true)
    assert(towing > 0 and towing < 1)
    equal(spinning, towing, "PTO does not suppress the frame transport speed factor")
    assert(fastCrack > slowCrack)
    equal(pass(50, true, 0, true), 1, "full transport penalty with PTO on")
    equal(pass(20, true, 1, true), 0, "cutting above transport threshold")
    equal(pass(0, true, 0, true), 0, "stationary drive")
    local _, _, healthy = pass(30, true, 0, false)
    local enabled = transport.ENABLED
    transport.ENABLED = false
    local disabled, disabledCrack = pass(30, true, 0, true)
    local _, _, control = pass(30, true, 0, false)
    transport.ENABLED = enabled
    equal(disabled, 0, "disabled transport speed factor")
    equal(disabledCrack, slowCrack, "only the existing crack speed penalty changes")
    equal(healthy, control, "transport speed does not wear an intact frame")
end

-- Native startup rejection and the carrier HUD must agree about the part
-- that stops mowing. The optional merger never blocks the cutting drive.
do
    local original = g_i18n.getText
    g_i18n.getText = function(self, key)
        if key == "ads_mower_missing_component" then return "Missing %s" end
        return original(self, key)
    end
    local impl = AdvancedDamageSystemImplement
    local function allowed() return true end
    local function nativeWarning() return "native" end
    local function checkWarnings(v, spec, carrier)
        local powered = v == carrier
        local start = powered and P.getCanBeTurnedOnOverwrite or impl.getCanBeTurnedOn
        local warning = powered and P.getMowerNotAllowedWarning or impl.getTurnedOnNotAllowedWarning
        v.on = false
        spec.components.mowerMerger.installed = false
        equal(P.getImplementWarningMessage(carrier), nil, "no transport notice in swath mode")
        equal(start(v, allowed), true, "missing merger allows mowing")
        equal(warning(v, nativeWarning), "native", "no false native startup rejection")
        v.on = true
        equal(P.getImplementWarningMessage(carrier, true, false), nil, "merger respects restriction setting")
        local key, text = P.getImplementWarningMessage(carrier)
        equal(key, "mowerMergerMissing", "merger has its own notice")
        equal(text, "ads_mower_merger_missing", "broad discharge remains possible")
        if not powered then
            equal(P.getImplementDismantledBlockWarning(v), nil, "optional merger never blocks the implement")
            spec.components.implementHydraulicHoses.installed = false
            equal(P.getImplementWarningMessage(carrier), "dismantled:implementHydraulicHoses",
                "hydraulic restriction takes priority over bypass advice")
            spec.components.implementHydraulicHoses.installed = true
        end
        v.spec_workMode.state = 1
        equal(P.getImplementWarningMessage(carrier), nil, "no warning on broad discharge")
        v.spec_workMode.state = 2
        equal(P.getImplementWarningMessage(carrier), "mowerMergerMissing", "running swath request")
        v.on = false
        equal(P.getImplementWarningMessage(carrier), nil, "no merger warning after shutdown")
        spec.components.mowerMerger.installed = true
        for _, id in ipairs({"mowerDrive", "mowerBar", "mowerConditioner"}) do
            g_currentMission.time = g_currentMission.time + 1200
            spec.components[id].installed = false
            local expected = "Missing " .. C.getComponentDefinition(id).name
            equal(P.getImplementWarningMessage(carrier), nil, "silent transport without " .. id)
            equal(start(v, allowed), false, "startup blocked without " .. id)
            equal(warning(v, nativeWarning), expected, "native rejection names " .. id)
            if not powered then
                equal(P.getImplementDismantledBlockWarning(v), expected, "work check names " .. id)
            end
            v.on = true
            ADS_Mowers.stopBlockedWork(v)
            equal(P.getImplementWarningMessage(carrier, true, false), nil, "restriction off")
            local _, stopped = P.getImplementWarningMessage(carrier)
            equal(stopped, expected, "HUD names " .. id .. " after shutdown")
            spec.components[id].installed = true
        end
        equal(P.getImplementWarningMessage(carrier), nil, "repair clears the warning")
    end
    rear.spec_workMode.state, area.dropAreaIndex = 2, 3
    checkWarnings(rear, rs, tractor)
    rs.components.implementHydraulicHoses.installed = false
    equal(P.getImplementWarningMessage(tractor), "dismantled:implementHydraulicHoses", "hydraulic restriction preserved")
    rs.components.implementHydraulicHoses.installed = true
    rs.components.implementFrame.installed = false
    equal(P.getImplementWarningMessage(tractor), "dismantled:implementFrame", "attachment restriction preserved")
    rs.components.implementFrame.installed = true
    local powered, spec = mower(poweredPath, nil, true)
    powered.spec_workMode, powered.spec_workArea = rear.spec_workMode, rear.spec_workArea
    checkWarnings(powered, spec, powered)
    g_i18n.getText = original
end

front:addBreakdown("MOWER_DRIVE_FAILURE", {breakdownProgress = 0.75})
local function limit(speed)
    return AdvancedDamageSystemImplement.getSpeedLimit(front, function() return speed, true end, true)
end
assert(limit(20) < 20 and limit(20) > 8)
equal(limit(8), 8, "downstream limit applied once")
P.removeBreakdown(front, "MOWER_DRIVE_FAILURE")
equal(limit(20), 20, "repaired speed")
front:addBreakdown("MOWER_BAR_FAILURE", {breakdownProgress = 0.99999})
local copy, cs = mower(frontPath, tractor)
P.deserializeImplementState(copy, P.serializeImplementState(fs))
equal(ADS_Mowers.isBlocked(copy), false, "network rounding does not jam the machine")
assert(P.resolveEffect(copy, "MOWER_CUT_FAILURE").value > 0.99)
cs.adsDirtyFlag_effects, copy.sent = 1, 0
copy.raiseDirtyFlags = function(self, flag) equal(flag, 1, "mower effect group") self.sent = self.sent + 1 end
local fault = cs.activeBreakdowns.MOWER_BAR_FAILURE
for _, threshold in ipairs({0.05, 0.25, 0.75, 1}) do
    fault.breakdownProgress = threshold - 0.00001
    P.initializeSyncState(copy)
    local before = copy.sent
    for _ = 1, 100 do P.markDirty(copy) end
    equal(copy.sent, before, "no duplicate packets")
    fault.breakdownProgress = threshold
    P.markDirty(copy)
    equal(copy.sent, before + 1, "notify transition " .. threshold)
end
P.setBreakdownProgress(front, "MOWER_BAR_FAILURE", 1, true)
equal(ADS_Mowers.isBlocked(front), true, "jam")
rear.on, tractor.ai, tractor.field = true, true, true
P.syncDisableAiWorkersForImplement(front)
equal(tractor.ai, false, "stop active job")
equal(front.on, false, "stop broken deck")
equal(ADS_Mowers.getWorkingWarning(front), "ads_mower_work_blocked", "operator sees jam after stop")
g_currentMission.time = g_currentMission.time + 1200
equal(ADS_Mowers.getWorkingWarning(front), nil, "no persistent warning while parked")
equal(rear.on, true, "rear mower still available")
equal(ADS_Mowers.isBlocked(rear), false, "independent failure")
tractor.ai, front.folded, front.lowered = true, true, true
P.syncDisableAiWorkersForImplement(front)
equal(tractor.ai, true, "stowed tool does not prevent other work")
front.folded, tractor.field, tractor.cp = false, false, true
P.syncDisableAiWorkersForImplement(front)
equal(tractor.ai, false, "lowered mower blocks CP pass")
tractor.ai, tractor.ad = true, {stateModule = {isActive = function() return true end}}
P.syncDisableAiWorkersForImplement(front)
equal(tractor.ai, true, "AutoDrive transfer")
P.removeBreakdown(front, "MOWER_BAR_FAILURE")
equal(ADS_Mowers.isBlocked(front), false, "repair restores work")

-- A stalled mower actuator matters when the job commands it, even before
-- the mower can start. Both the implement and tractor run stop checks.
do
    local carrier = setmetatable({
        isServer = true, spec_AdvancedDamageSystem = {components = {}, consumables = {}},
        stopAutoDrive = function(self) self.transport = false end
    }, {__index = tractor})
    carrier.ad = {stateModule = {isActive = function() return carrier.transport end}}
    local tool, spec = mower(rearPath, carrier)
    local other = mower(frontPath, carrier)
    carrier.spec_attacherJoints = {attachedImplements = {{object = tool}, {object = other}}}
    local fold = {hasFoldingParts = true, allowUnfoldingByAI = true, foldMoveDirection = 0,
        foldingParts = {{animationName = "wings"}}}
    tool.spec_foldable = fold
    local function checkJob(expected, label)
        carrier.ai = true
        P.syncDisableAiWorkersForImplement(tool)
        equal(carrier.ai, expected, label .. " (implement)")
        carrier.ai = true
        P.syncDisableAiWorkers(carrier)
        equal(carrier.ai, expected, label .. " (tractor)")
    end
    for _, faultId in ipairs({"IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE", "IMPLEMENT_HYDRAULIC_HOSES_FAILURE"}) do
        tool.folded, tool.on, tool.lowered = true, false, false
        carrier.field, carrier.cp, carrier.transport = false, false, false
        carrier.field, fold.foldMoveDirection = true, 1
        tool:addBreakdown(faultId, {breakdownProgress = 0.5})
        checkJob(true, "slower hydraulic movement still available")
        carrier.field, fold.foldMoveDirection = false, 0
        P.setBreakdownProgress(tool, faultId, 1, true)
        equal(P.getImplementHydraulicSpeedModifier(tool), -1, "full hydraulic failure retained")
        local leak = P.resolveEffect(tool, "IMPLEMENT_HYDRAULIC_LEAK_RATE").value
        assert(leak > 0)
        checkJob(true, "AI transfer with folded mower")
        carrier.transport = true
        checkJob(true, "AutoDrive transfer")
        equal(carrier.transport, true, "AutoDrive not stopped")
        carrier.transport, carrier.field, other.on = false, true, true
        checkJob(true, "other mower working")
        other.on, fold.foldMoveDirection = false, 1
        checkJob(false, "unfolding stalled before startup")
        tool:addBreakdown("MOWER_BAR_FAILURE", {breakdownProgress = 1})
        checkJob(false, "jam cannot mask a stalled unfolding command")
        P.removeBreakdown(tool, "MOWER_BAR_FAILURE")
        fold.foldMoveDirection, tool.folded, tool.lowered, tool.on = 0, false, true, true
        checkJob(true, "no hydraulic movement needed on pass")
        carrier.field, carrier.cp, fold.foldMoveDirection = false, true, -1
        checkJob(false, "Courseplay headland lift stalled")
        fold.foldMoveDirection = 0
        tool.spec_attachable.lowerAnimation = "lowerDeck"
        tool.getIsAnimationPlaying = function(_, name) return name == "lowerDeck" end
        spec.hitchContext.isAttached = true
        S.updateOperatingState(tool, g_currentMission.time)
        checkJob(false, "separate lift animation stalled")
        tool.getIsAnimationPlaying = function() return false end
        S.updateOperatingState(tool, g_currentMission.time)
        checkJob(true, "motion request cleared")
        equal(P.resolveEffect(tool, "IMPLEMENT_HYDRAULIC_LEAK_RATE").value, leak, "leak unchanged")
        P.removeBreakdown(tool, faultId)
        fold.foldMoveDirection = 1
        checkJob(true, "repaired hydraulics")
        fold.foldMoveDirection = 0
    end
end

local big, bs = mower(poweredPath, nil, true)
local poweredSetup = setup(big)
equal(poweredSetup["mower.hydraulicOilLiters"], nil, "no second tank option")
equal(poweredSetup["mower.gearOilLiters"], 18, "working gear oil option")
big.on, big.speed = true, 30
big.spec_mower.adsMowerState = {sampleTime = g_currentMission.time, load = 1}
bs.consumables.gearOil.quality = 0.1
bs.consumables.implementFasteners.level = 0
F.update(big, 250, false)
assert(F.get(big, "gearOilLubricationDeficit") > 0)
assert(F.get(big, "implementWorkOverspeed") > 0)
assert(F.get(big, "implementLooseFasteners") > 0)
C.update(big, 250, {inactive = false})
assert(C.isComponentActive(big, "mowerBar"))
big:addBreakdown("MOWER_CONDITIONER_FAILURE", {breakdownProgress = 1})
equal(ADS_Mowers.isBlocked(big), true, "conditioner jam on motorized owner")
P.removeBreakdown(big, "MOWER_CONDITIONER_FAILURE")
equal(ADS_Mowers.isBlocked(big), false, "working units available after repair")
bs.components.mowerBar.installed = false
equal(C.hasDismantledComponent(big), true, "missing cutting unit")
equal(C.hasDismantledComponent(big, true), false, "drive home with removed bar")
equal(ADS_Mowers.isBlocked(big), true, "cannot cut without bar")
local xml = {
    setValue = function(self, key, value) self[key] = value end,
    getValue = function(self, key, default) if self[key] ~= nil then return self[key] end return default end
}
C.saveState(big, xml, "ads")
local loaded, ls = mower(poweredPath, nil, true)
C.loadState(loaded, xml, "ads")
equal(ls.components.mowerBar.installed, false, "saved component state")
equal(ADS_Mowers.isBlocked(loaded), true, "saved work interlock")
local display = {}
for _, entry in ipairs(F.getDisplayEntries(big)) do display[entry.id] = true end
equal(display.gearOilLubricationDeficit, true, "self-propelled drive diagnostic")
equal(display.mowerMergerHydraulicLubricationDeficit, nil, "no additional oil circuit")
equal(display.headerCylinderHydraulicLubricationDeficit, nil, "no tractor-fed cylinders on self-propelled mower")
-- Simulate a pre-mower save: existing parts retain their state, new
-- components take the machine condition instead of resetting the whole unit.
for id, state in pairs(bs.components) do
    if id:match("^mower") then bs.components[id] = nil else state.resource = 0.62 end
end
C.saveState(big, xml, "old")
C.loadState(loaded, xml, "old")
assert(math.abs(ls.components.mowerDrive.resource - 0.62) < 0.001)
equal(ls.components.mowerBar.installed, true, "older save adds cutting mechanism")
-- Price the complete BiG M, including the chassis and powertrain omitted
-- from the cutting-only fixture. Check model quotes without a live vehicle too.
do
    local machine, spec = mower(poweredPath, nil, true)
    dofile("scripts/items/ADS_Canisters.lua")
    local maintenance, shop = ADS_Maintenance, ADS_PartsShop
    local oem = AdvancedDamageSystem.PART_TYPES.OEM
    local function money(value, expected, label)
        equal(math.floor(value * 100 + 0.5), math.floor(expected * 100 + 0.5), label)
    end
    VehicleMotor = {TRANSMISSION_TYPE = {POWERSHIFT = 7}}
    FillType = {DIESEL = 1, DEF = 2, ELECTRICCHARGE = 3}
    machine.spec_motorized.consumers = {{fillType = FillType.DIESEL}, {fillType = FillType.DEF}}
    machine.spec_wheels = {wheels = {{}, {}, {}, {}}}
    machine.spec_cylindered = {movingTools = {{}}}
    machine.getMotor = function() return {minForwardGearRatio = 12.4, peakMotorPower = 330} end
    spec.year, spec.maintainability = 2019, 1
    AdvancedDamageSystem.initializeVehicleCapabilities(machine)
    C.initializeFromOperatingHours(machine, 0)
    local model = {xmlFilename = machine.configFileName, price = 468000, defaultConfigurationIds = {motor = 1},
        configurations = {motor = {{power = 449}}}, specs = {power = 449}}
    local implement = mower(rearPath, tractor, false)
    local drawn = {xmlFilename = implement.configFileName, price = 70500, specs = {neededPower = 160}}
    g_storeManager = {getItemByXMLFilename = function(_, path)
        if path == model.xmlFilename then return model end
        if path == drawn.xmlFilename then return drawn end
    end}
    local sum, mowing = 0, 0
    for _, part in ipairs(C.getApplicableComponents(machine)) do
        local price = maintenance.getPartPrice(machine, part.id, oem)
        sum = sum + price
        if part.assemblyId == "mowerMechanisms" then
            mowing = mowing + price
        else
            money(price, model.price * part.workshop.priceRatio, "unchanged " .. part.id)
        end
    end
    money(mowing, 179712, "five mowing components")
    money(sum, 476424, "complete BiG M OEM parts")
    local quote = maintenance.getComponentReplacementQuote(machine, "mowerBar", oem)
    money(quote.partPrice, 59904, "powered cutterbar")
    money(quote.laborPrice, 23961.60, "replacement labor")
    equal(quote.laborHours, 2, "replacement time unchanged")
    money(maintenance.getComponentLaborPrice(machine, "mowerBar", "repair", nil, 0.5), 17971.20, "repair labor")
    local target = shop.createModelTarget(model)
    local order = {{componentId = "mowerBar", tier = "OEM", count = 1}}
    equal(shop.quoteOrder(machine, order), 59904, "catalog with live machine")
    equal(shop.quoteOrder(nil, order, target), 59904, "server order without preview")
    ADS_SparePartsBox = {isBox = function() return true end, isReserved = function() return false end,
        getState = function(box) return box.state end}
    local box = {state = {vehicleModel = model.xmlFilename, componentId = "mowerBar", tier = "OEM", resource = 1}}
    equal(shop.getResaleInfo(box).newPrice, 59904, "box reference price")
    for _, tier in ipairs({"PREMIUM", "AFTERMARKET"}) do
        local expected = math.floor(maintenance.getPartPrice(machine, "mowerBar", AdvancedDamageSystem.PART_TYPES[tier]) + 0.5)
        equal(shop.getUnitPrice(target, "mowerBar", tier), expected, tier .. " same price in shop")
    end
    money(maintenance.getPartPrice(implement, "mowerBar", oem), 11280, "attached implement")
    equal(shop.quoteOrder(nil, order, shop.createModelTarget(drawn)), 11280, "implement model")
    local before = C.getVehicleAppraisal(machine)
    spec.components.mowerBar.installed = false
    local after = C.getVehicleAppraisal(machine)
    money(after.replacementMaterialPenalty - before.replacementMaterialPenalty,
        quote.partPrice * ADS_Config.COMPONENTS.APPRAISAL.REPLACEMENT_MATERIAL_RATIO, "missing part appraisal")
end
-- The integrated cutting units share the carrier's shift, invoice and log.
do
    local worker, maintenance = ADS_AIWorker, ADS_Maintenance
    local farm, charges, events = {money = 10000}, {}, 0
    g_farmManager = {getFarmById = function() return farm end}
    MoneyType = {VEHICLE_RUNNING_COSTS = 1}
    g_currentMission.environment = {currentPeriod = 1, currentYear = 1}
    g_currentMission.addMoney = function(_, amount)
        charges[#charges + 1] = -amount
        farm.money = farm.money + amount
    end
    ADS_LogEntrySyncEvent = {updateOnClients = function() events = events + 1 end}
    local function shiftMower(path, overrides)
        local machine, spec = mower(path, nil, true, overrides)
        machine.propertyState = 1
        machine.getOwnerFarmId = function() return 1 end
        machine.isUnderService = maintenance.isUnderService
        machine.getOperatingTime = function() return 0 end
        spec.maintenanceLog = {}
        return machine, spec, spec.consumables
    end
    local machine, spec, points = shiftMower(poweredPath)
    local dirty = 0
    spec.adsDirtyFlag_consumables = 8
    machine.raiseDirtyFlags = function(_, flag)
        if flag == spec.adsDirtyFlag_consumables then dirty = dirty + 1 end
    end
    local job = {vehicleParameter = {getVehicle = function() return machine end}}
    local expected = 0
    for _, key in ipairs({"workUnitLubrication", "implementJointLubrication"}) do
        points[key].level = 0.3
        expected = expected + 0.7 * L.getLubricationPointGrams(machine, key)
            * maintenance.getGreasePricePerGram(L.getRecommendedGreaseType(key, machine))
    end
    points.implementFasteners.level = 0.3
    worker.onJobStartWork(job)
    equal(spec.aiWorkerShift.refused, false, "service precedes refusal on BiG M")
    equal(points.workUnitLubrication.level, 1, "integrated work unit greased")
    equal(points.implementJointLubrication.level, 1, "integrated joints greased")
    equal(points.implementFasteners.level, 1, "integrated fasteners tightened")
    equal(#charges, 1, "one charge for the whole machine")
    assert(expected > 0 and math.abs(charges[1] - expected) < 1e-6)
    equal(#spec.maintenanceLog, 3, "one log entry per serviced point")
    equal(worker.serviceVehicle(machine).changed, false, "full machine needs no repeat service")
    equal(dirty, 1, "one consumables update for the entire service")
    equal(events, 3, "no repeat service events")
    equal(#charges, 1, "no duplicate charge")

    points.implementFasteners.level = 0.39
    ADS_Config.AI_WORKER.SELF_SERVICE.ENABLED = false
    worker.onJobStartWork(job)
    equal(spec.aiWorkerShift.refused, true, "loose fasteners stop a shift without self-service")
    equal(points.implementFasteners.level, 0.39, "disabled self-service leaves fasteners alone")
    ADS_Config.AI_WORKER.SELF_SERVICE.ENABLED = true
    local reasons = worker.getRefusalReasons(machine)
    equal(#reasons, 1, "loose fasteners alone prevent work")
    equal(reasons[1].operation, "tighten", "fastener refusal remedy")
    points.implementFasteners.level = 0.4
    equal(#worker.getRefusalReasons(machine), 0, "operating threshold inclusive")
    points.implementJointLubrication.level = 0.3
    equal(#worker.getRefusalReasons(machine), 1, "no duplicate joint refusal")
    farm.money = 0
    worker.onJobStartWork(job)
    equal(spec.aiWorkerShift.refused, true, "unaffordable joints prevent work")
    equal(points.implementJointLubrication.level, 0.3, "no free grease")
    machine.propertyState = 4
    worker.onJobStartWork(job)
    equal(spec.aiWorkerShift.refused, false, "contract mower can start")
    equal(points.implementJointLubrication.level, 1, "contract joints serviced")
    equal(#charges, 1, "contract grease and tightening are free")

    local chainMower, _, chainPoints = shiftMower("custom/selfPropelled", custom.xmlFile)
    equal(chainPoints.implementJointLubrication, nil, "no joints on custom model")
    chainPoints.implementChainLubrication.level = 0.25
    farm.money = 10000
    local oilPrice = 0.75 * L.getChainOilCapacityMl(chainMower) * maintenance.getChainOilPricePerMl()
    worker.serviceVehicle(chainMower)
    equal(chainPoints.implementChainLubrication.level, 1, "optional integrated chain oiled")
    equal(#worker.getRefusalReasons(chainMower), 0, "oiled chain allows work")
    equal(#charges, 2, "one additional oil payment")
    assert(oilPrice > 0 and math.abs(charges[2] - oilPrice) < 1e-6)
end
print(string.format("Mower integration: %d checks", checks))

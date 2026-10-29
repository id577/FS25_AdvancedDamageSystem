-- Harvest purpose is independent of engine type; runtime caches use actual
-- crop input/discharge, including vines, simultaneous unloading and pickups.
local checks = 0
local function equal(actual, expected, label)
    checks = checks + 1
    assert(actual == expected, label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
g_currentMission = {time = 10000}
Baler = {UNLOADING_CLOSED = 0, UNLOADING_OPENING = 1, UNLOADING_OPEN = 2, UNLOADING_CLOSING = 3}
Dischargeable = {DISCHARGE_STATE_OFF = 0, DISCHARGE_STATE_OBJECT = 1}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")

local storeItems = {}
g_storeManager = {getItemByXMLFilename = function(_, filename) return storeItems[filename] end}
local function makeVehicle(vehicleType, category, extra)
    local vehicle = {
        type = {name = vehicleType}, configFileName = vehicleType .. tostring(category),
        isServer = true, spec_motorized = {}, spec_combine = {lastCuttersAreaTime = -10000},
        spec_dischargeable = {dischargeNodes = {{fillUnitIndex = 1}}},
        spec_AdvancedDamageSystem = {}, motorStarted = true, turnedOn = false,
        getIsMotorStarted = function(self) return self.motorStarted end,
        getMotor = function() return {} end,
        getIsTurnedOn = function(self) return self.turnedOn end,
        getIsADSExcluded = function(self) return self.excluded == true end
    }
    for key, value in pairs(extra or {}) do vehicle[key] = value end
    storeItems[vehicle.configFileName] = category ~= nil and {categoryName = category} or nil
    ADS_VehicleState.initializeState(vehicle)
    AdvancedDamageSystem.initializeVehicleCapabilities(vehicle)
    return vehicle
end
local function profile(vehicle) return vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities.harvestProfile end
local function getUpvalue(fn, wanted)
    for index = 1, 100 do
        local name, value = debug.getupvalue(fn, index)
        if name == nil then break end
        if name == wanted then return value, index end
    end
    error("missing upvalue: " .. wanted)
end
local sample = getUpvalue(ADS_VehicleState.updateVehicleStateSnapshot, "updateHarvestState")

for _, case in ipairs({
    {"combineDrivable", "harvesters", "grain", "threshingSeparation", "auger"},
    {"combineDrivable", "forageHarvesters", "forage", "forageChopping", "blower"},
    {"combineDrivable", "beetHarvesters", "rootCrop", "rootCropCleaning", "conveyor"},
    {"combineCutterFruitPreparer", "potatoHarvesting", "rootCrop", "rootCropCleaning", "conveyor"},
    {"combineCutterFruitPreparer", "sugarcaneHarvesters", "sugarcane", "sugarcaneChopping", "conveyor"},
    {"combineCutter", "greenBeanHarvesters", "vegetable", "vegetableHarvesting", "conveyor"},
    {"combineCutter", "peaHarvesters", "vegetable", "vegetableHarvesting", "conveyor"},
    {"combineCutter", "spinachHarvesters", "vegetable", "vegetableHarvesting", "conveyor"},
    {"combineCutter", "vegetableHarvesters", "vegetable", "vegetableHarvesting", "conveyor"},
    {"riceHarvester", "riceHarvesters", "rice", "threshingSeparation", "auger"},
    {"Mod.customGrain", "HARVESTERS", "grain", "threshingSeparation", "auger"},
    {"Mod.customForage", "forageHarvesters", "forage", "forageChopping", "blower"}
}) do
    local vehicle = makeVehicle(case[1], case[2])
    local resolved = profile(vehicle)
    equal(resolved.id, case[3], "purpose " .. case[2])
    equal(resolved.processing, case[4], "processing " .. case[2])
    equal(resolved.unloading, case[5], "unloading " .. case[2])
    equal(resolved.hasIntegratedHeader, false, "header comes from own specialization")
    local caps = vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities
    equal(caps.hasUnloadingAuger, case[5] == "auger", "auger is not inferred from type")
    equal(caps.hasHarvestProcessingSystem, true, "processing capability")
    equal(caps.workUnitLubricationEnabled, true, "modded harvest work-unit grease")
    equal(caps.ptoSharpAngleWearEnabled, false, "harvest drive angle rule")
end

local vine = makeVehicle("Mod.vine", "misc", {spec_vineCutter = {}})
equal(profile(vine).id, "vine", "vine specialization fallback")
equal(profile(vine).hasIntegratedHeader, true, "vine built-in header")
for _, category in ipairs({"grapeHarvesters", "oliveHarvesters"}) do
    equal(profile(makeVehicle("vineHarvester", category)).id, "vine", "vine category")
end
local cotton = makeVehicle("Mod.cotton", "misc", {spec_baler = {}, spec_cutter = {}})
cotton.spec_dischargeable = nil
AdvancedDamageSystem.initializeVehicleCapabilities(cotton)
equal(profile(cotton).id, "cotton", "cotton specialization fallback")
equal(profile(cotton).unloading, "module", "cotton module instead of discharge node")
equal(profile(cotton).hasIntegratedHeader, true, "cotton built-in header")
equal(profile(makeVehicle("riceHarvester", nil)).id, "rice", "unambiguous rice type fallback")
local unknown = makeVehicle("Mod.unknownCombine", "misc")
equal(profile(unknown).id, "generic", "unknown purpose stays generic")
equal(profile(unknown).processing, "unknown", "unknown combine gets no fictional drum")
equal(profile(unknown).unloading, "unknown", "unknown discharge gets no fictional auger")
local noDischarge = makeVehicle("combineDrivable", "harvesters", {spec_dischargeable = {dischargeNodes = {}}})
equal(profile(noDischarge).unloading, "none", "no live discharge nodes")
equal(noDischarge.spec_AdvancedDamageSystem.adsVehicleCapabilities.hasUnloadingAuger, false, "no auger without discharge")
local tractor = makeVehicle("tractor", "tractorsM")
tractor.spec_combine = nil
AdvancedDamageSystem.initializeVehicleCapabilities(tractor)
tractor.getAttachedImplements = function() return {{object = {spec_cutter = {}, spec_combine = {}}}} end
equal(profile(tractor), nil, "attached machinery does not install a harvest profile")
local header = makeVehicle("cutter", "headers", {spec_cutter = {}})
header.spec_motorized = nil
AdvancedDamageSystem.initializeVehicleCapabilities(header)
equal(profile(header), nil, "nonmotorized header outside scope")
local multi = makeVehicle("Mod.multi", "misc")
storeItems[multi.configFileName].categoryNames = {forageHarvesters = true}
AdvancedDamageSystem.initializeVehicleCapabilities(multi)
equal(profile(multi).id, "forage", "secondary store category")

local vehicle = makeVehicle("combineDrivable", "harvesters")
local spec, state = vehicle.spec_AdvancedDamageSystem, vehicle.spec_AdvancedDamageSystem.harvestState
sample(vehicle)
equal(state.isDriveActive, false, "mechanism off")
vehicle.turnedOn = true
sample(vehicle)
equal(state.isDriveActive, true, "running empty")
equal(state.isProcessing, false, "running empty is not harvesting")
vehicle.spec_combine.lastCuttersAreaTime = g_currentMission.time
sample(vehicle)
equal(state.isProcessing, true, "native crop input")
equal(spec.isHarvesting, true, "existing consumers reuse the crop cache")
-- No speed/field/header-area guesses: pickup and vine input use the same signal.
vehicle.getLastSpeed = function() return 0 end
vehicle.getIsOnField = function() return false end
sample(vehicle)
equal(state.isProcessing, true, "accepted input remains valid when stationary or outside a field")
g_currentMission.time = g_currentMission.time + ADS_Config.VEHICLE_STATE.HARVEST_ACTIVITY_WINDOW_MS + 1
sample(vehicle)
equal(state.isProcessing, false, "crop cache expires after leaving crop")
vehicle.spec_combine.isFilling = true
sample(vehicle)
equal(state.isProcessing, false, "delayed filling effects are not new input")
vehicle.spec_combine.lastCuttersAreaTime = g_currentMission.time
vehicle.motorStarted = false
sample(vehicle)
equal(state.isDriveActive, false, "stopped engine")
equal(state.isProcessing, false, "recent input cannot keep a stopped drive working")
vehicle.motorStarted = true
vehicle.turnedOn = false
sample(vehicle)
equal(state.isProcessing, false, "switched-off mechanism")

local function discharge(amount)
    return ADS_VehicleState.discharge(vehicle, function(self, node, liters)
        equal(self, vehicle, "discharge receiver preserved")
        equal(liters, 25, "requested liters preserved")
        return amount, false, nil
    end, {}, 25)
end
vehicle.spec_dischargeable.dischargedLiters = -100
vehicle.spec_dischargeable.currentDischargeState = 1
sample(vehicle)
equal(state.isUnloading, false, "stale native liters/open pipe are not discharge")
equal(state.isUnloadingActive, true, "enabled unloading is active even without material flow")
local function componentMode(component)
    if ADS_Components.isComponentActive(vehicle, component) then return "active" end
    if ADS_Components.isComponentIdle(vehicle, component) then return "idle" end
    return "passive"
end
local drive = {activityMode = ADS_Components.ACTIVITY_MODES.HARVEST_DRIVE_ACTIVE,
    idleMode = ADS_Components.ACTIVITY_MODES.ENGINE_RUNNING}
local auger = {activityMode = ADS_Components.ACTIVITY_MODES.HARVEST_UNLOADING_ACTIVE,
    idleMode = ADS_Components.ACTIVITY_MODES.ENGINE_RUNNING}
equal(componentMode(drive), "idle", "switched-off mechanism with running engine is idle")
vehicle.turnedOn = true
vehicle.spec_combine.lastCuttersAreaTime = -10000
sample(vehicle)
equal(state.isProcessing, false, "no crop required for active drive")
equal(componentMode(drive), "active", "turned-on empty mechanism is active")
equal(componentMode(auger), "active", "enabled unloading is active before transfer")
vehicle.turnedOn = false
vehicle.spec_dischargeable.currentDischargeState = Dischargeable.DISCHARGE_STATE_OFF
sample(vehicle)
equal(state.isUnloadingActive, false, "disabled unloading mechanism")
equal(componentMode(auger), "idle", "disabled auger with running engine is idle")
vehicle.motorStarted = false
sample(vehicle)
equal(componentMode(drive), "passive", "stopped engine leaves drive eligible for passive wear")
equal(componentMode(auger), "passive", "stopped engine leaves auger eligible for passive wear")
vehicle.motorStarted = true
vehicle.spec_dischargeable.currentDischargeState = Dischargeable.DISCHARGE_STATE_OBJECT
sample(vehicle)
discharge(0)
sample(vehicle)
equal(state.isUnloading, false, "blocked or full target")
local amount, minimum, hasFill = discharge(-25)
equal(amount, -25, "negative native transfer preserved")
equal(minimum, false, "false return preserved")
equal(hasFill, nil, "nil return preserved")
sample(vehicle)
equal(state.isUnloading, true, "unloading with harvest drive off")
vehicle.turnedOn = true
vehicle.spec_combine.lastCuttersAreaTime = g_currentMission.time
sample(vehicle)
equal(state.isProcessing and state.isUnloading, true, "simultaneous harvesting and unloading")
g_currentMission.time = g_currentMission.time + ADS_Config.VEHICLE_STATE.HARVEST_ACTIVITY_WINDOW_MS + 1
sample(vehicle)
equal(state.isUnloading, false, "discharge cache expires")
vehicle.isServer = false
discharge(-25)
equal(state.lastDischargeTime < g_currentMission.time, true, "clients cannot record authoritative transfer")
vehicle.isServer = true
vehicle.excluded = true
discharge(-25)
equal(state.lastDischargeTime < g_currentMission.time, true, "excluded vehicle is not sampled")
vehicle.excluded = false

vine.turnedOn = true
vine.spec_combine.lastCuttersAreaTime = g_currentMission.time
sample(vine)
equal(vine.spec_AdvancedDamageSystem.isHarvesting, true, "vines harvest without spec_cutter")
for _, case in ipairs({
    {{unloadingState = Baler.UNLOADING_CLOSED}, false},
    {{unloadingState = Baler.UNLOADING_OPEN}, false},
    {{unloadingState = Baler.UNLOADING_OPENING}, true},
    {{unloadingState = Baler.UNLOADING_CLOSING}, true},
    {{isBaleUnloading = true}, true},
    {{platformDropInProgress = true}, true}
}) do
    cotton.spec_baler = case[1]
    sample(cotton)
    equal(cotton.spec_AdvancedDamageSystem.harvestState.isUnloading, case[2], "module motion vs stationary chamber")
end

-- Exercise the owning timer with unrelated engine/physics samplers isolated.
local snapshot = ADS_VehicleState.updateVehicleStateSnapshot
for index = 1, 100 do
    local name = debug.getupvalue(snapshot, index)
    if name == nil then break end
    if name:match("^update") and name ~= "updateHarvestState" then
        debug.setupvalue(snapshot, index, function() end)
    end
end
local timerVehicle = makeVehicle("combineDrivable", "harvesters")
timerVehicle.isUnderRoof = function() return false end
local timerSpec = timerVehicle.spec_AdvancedDamageSystem
timerSpec.updateVehicleStateTimerOne, timerSpec.updateVehicleStateTimerTwo, timerSpec.updateVehicleStateTimerThree = 0, 0, 0
timerVehicle.turnedOn = true
snapshot(timerVehicle, 199)
equal(timerSpec.harvestState.isDriveActive, false, "no per-frame evaluation")
snapshot(timerVehicle, 51)
equal(timerSpec.harvestState.isDriveActive, true, "200 ms timer samples harvest")
equal(timerSpec.updateVehicleStateTimerTwo, 50, "timer remainder preserved")
timerVehicle.turnedOn = false
snapshot(timerVehicle, 149)
equal(timerSpec.harvestState.isDriveActive, true, "cached between samples")
snapshot(timerVehicle, 1)
equal(timerSpec.harvestState.isDriveActive, false, "next periodic sample clears drive")
timerVehicle.turnedOn = true
timerVehicle.isServer = false
snapshot(timerVehicle, 200)
equal(timerSpec.harvestState.isDriveActive, false, "client snapshot does not simulate harvest")

local registered = {}
SpecializationUtil = {registerOverwrittenFunction = function(_, name, fn) registered[name] = fn end}
ADS_VehicleState.registerOverwrittenFunctions({functions = {discharge = function() end}})
equal(registered.discharge, ADS_VehicleState.discharge, "native discharge hook registered")
registered = {}
ADS_VehicleState.registerOverwrittenFunctions({functions = {}})
equal(registered.discharge, nil, "vehicles without discharge retain their API")

print("ADS_HarvestProfileTest: " .. checks .. " checks passed")

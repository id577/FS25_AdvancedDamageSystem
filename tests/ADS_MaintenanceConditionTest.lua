-- Parked physics jitter must not become warranty or leasing exposure while
-- the main simulation is still waiting to enter its slower update mode.
local checks = 0
local function equal(actual, expected, label)
    checks = checks + 1
    assert(actual == expected, label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
g_modsDirectory = "C:/Mods/"
g_baseDirectory = "C:/Game/"
g_currentMission = {time = 0}
FillType = {ELECTRICCHARGE = 777}
VehicleMotor = {TRANSMISSION_TYPE = {POWERSHIFT = 1}}
AttacherJoints = {JOINTTYPE_IMPLEMENT = 1}
Logging = {warning = function() end}
MotorState = {OFF = 0, IGNITION = 1, ON = 2}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")

-- Keep real component activity, condition thresholds and warranty rules;
-- replace only vehicle discovery and mission storage with small fixtures.
local definitions = {}
for _, id in ipairs({"cylinderPistonCranktrain", "cvtVariator", "steeringMechanism"}) do
    definitions[#definitions + 1] = assert(ADS_Components.getComponentDefinition(id))
end
ADS_Components.getApplicableComponents = function() return definitions end
ADS_Components.hasComponentSystem = function() return true end
AdvancedDamageSystem.getVehicleCapability = function() return true end
ADS_Workshop.getAbsoluteHours = function() return 0 end

local records, writes = {}, 0
ADS_WorkshopState.get = function(moduleId, vehicleId)
    return records[moduleId] ~= nil and records[moduleId][vehicleId] or nil
end
ADS_WorkshopState.update = function(moduleId, vehicleId, mutate)
    records[moduleId] = records[moduleId] or {}
    records[moduleId][vehicleId] = records[moduleId][vehicleId] or {}
    mutate(records[moduleId][vehicleId])
    writes = writes + 1
    return true
end

local function createVehicle()
    records, writes = {}, 0
    local vehicle = {
        uniqueId = "parked", isServer = true, age = 0,
        motorState = MotorState.OFF, speed = 0.02,
        spec_AdvancedDamageSystem = {consumables = {
            transmissionHydraulicOil = {level = 0.1, quality = 1},
            chassisLubrication = {level = 0.1}
        }}
    }
    function vehicle:getMotorState() return self.motorState end
    function vehicle:getIsMotorStarted() return self.motorState == MotorState.ON end
    function vehicle:getIsOperating() return self:getIsMotorStarted() end
    function vehicle:getLastSpeed() return self.speed end
    function vehicle:getOperatingTime() return 0 end
    function vehicle:getIsADSExcluded() return false end
    function vehicle:isUnderService() return self.underService == true end
    function vehicle:getFullName() return "Parked fixture" end
    ADS_Warranty.refresh(vehicle)
    return vehicle
end

local vehicle = createVehicle()
equal(ADS_Components.isComponentActive(vehicle, "cvtVariator"), true, "fine wear detects tiny motion")
equal(ADS_VehicleState.getIsSimulationInactive(vehicle), true, "resting physics stays inactive")
equal(ADS_Consumables.hasMaintenanceViolation(vehicle), false, "parked tutorial has no operating violation")
local before = writes
for _ = 1, 120 do
    equal(next(ADS_Consumables.updateMaintenanceCondition(vehicle, 250)), nil, "parked step has no leasing exposure")
    ADS_Warranty.refresh(vehicle)
end
equal(writes, before, "waiting for slow mode writes no violations")
equal(next(ADS_Consumables.getMaintenanceRecord(vehicle)), nil, "parked counters stay empty")
equal(ADS_Warranty.getVehicleStatus(vehicle).factoryActive, true, "parked factory coverage stays active")

vehicle.motorState = MotorState.ON
equal(ADS_Consumables.hasMaintenanceViolation(vehicle), true, "starting with low fluids is a violation")
local exposure = ADS_Consumables.updateMaintenanceCondition(vehicle, 250)
equal((exposure.cvtVariator or 0) > 0, true, "running transmission produces leasing exposure")
ADS_Warranty.refresh(vehicle)
equal(ADS_Warranty.getVehicleStatus(vehicle).factoryActive, true, "condition exposure alone never cancels coverage")
local recordedMs = ADS_Consumables.getMaintenanceRecord(vehicle).badMs.transmissionHydraulicOil
vehicle.motorState = MotorState.OFF
ADS_Consumables.updateMaintenanceCondition(vehicle, 2000)
equal(ADS_Consumables.getMaintenanceRecord(vehicle).badMs.transmissionHydraulicOil,
    recordedMs, "stopping pauses exposure")
equal(ADS_Warranty.getVehicleStatus(vehicle).factoryVoided, false, "stopping retains coverage")

vehicle = createVehicle()
vehicle.speed = ADS_Config.MAIN.INACTIVE_SPEED_THRESHOLD + 1
equal(ADS_Consumables.hasMaintenanceViolation(vehicle), true, "real movement with engine off still counts")
equal(next(ADS_Consumables.updateMaintenanceCondition(vehicle, 250)) ~= nil, true, "real movement produces exposure")

vehicle = createVehicle()
vehicle.motorState, vehicle.speed = MotorState.ON, 0
vehicle.spec_AdvancedDamageSystem.consumables.transmissionHydraulicOil.level = 1
vehicle.spec_AdvancedDamageSystem.consumables.chassisLubrication.level = 1
equal(ADS_Consumables.hasMaintenanceViolation(vehicle), false, "healthy running systems have no violation")
do
    local fluids = vehicle.spec_AdvancedDamageSystem.consumables
    fluids.motorOil = {level = 0.65, quality = 1}
    for _, level in ipairs({0.699, 0.69, 0.65}) do
        fluids.motorOil.level = level
        equal(ADS_Consumables.hasMaintenanceViolation(vehicle), false, "oil level within operating tolerance")
        equal(#ADS_AIWorker.getRefusalReasons(vehicle), 0, "no refusal at or above 65 percent")
    end
    fluids.motorOil.level = 0.6499
    equal(ADS_Consumables.hasMaintenanceViolation(vehicle), true, "oil below operating minimum")
    local reasons = ADS_AIWorker.getRefusalReasons(vehicle)
    equal(#reasons, 1, "low engine oil alone justifies refusal")
    equal(reasons[1].key, "motorOil", "engine oil is identified")
    equal(reasons[1].operation, "topUp", "worker requests a top-up")
    fluids.motorOil.level, fluids.motorOil.quality = 0.65, 0.399
    equal(ADS_AIWorker.getRefusalReasons(vehicle)[1].operation, "replace", "oil quality threshold unchanged")
    fluids.motorOil = nil
    fluids.transmissionHydraulicOil.level = 0.699
    equal(ADS_Consumables.hasMaintenanceViolation(vehicle), true, "other fluids still require 70 percent")
    fluids.transmissionHydraulicOil.level = 1
end
vehicle.spec_AdvancedDamageSystem.consumables.oilFilter = {clogging = 0.65}
equal(ADS_Consumables.hasMaintenanceViolation(vehicle), true, "clogged filter still prompts service")
equal(next(ADS_Consumables.updateMaintenanceCondition(vehicle, 250)), nil, "no component exposure from the filter")
equal(ADS_Consumables.getMaintenanceRecord(vehicle).badMs.oilFilter, 250, "filter service timer is independent")
vehicle.spec_AdvancedDamageSystem.consumables.oilFilter.clogging = 0
vehicle.spec_AdvancedDamageSystem.consumables.transmissionHydraulicOil.level = 0.1
vehicle.isServer = false
equal(next(ADS_Consumables.updateMaintenanceCondition(vehicle, 250)), nil, "client cannot accrue exposure")
vehicle.isServer, vehicle.underService = true, true
equal(next(ADS_Consumables.updateMaintenanceCondition(vehicle, 250)), nil, "service pauses exposure")

print(string.format("ADS_MaintenanceConditionTest: PASS (%d checks)", checks))

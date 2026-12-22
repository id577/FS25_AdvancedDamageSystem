-- PTO load integration: equipment demand, fixed engine capacity, shutdown,
-- mixed consumer RPMs and component routing. Run with a Lua 5.1+ host.
local assertions = 0
local function assertNear(actual, expected, message)
    assertions = assertions + 1
    if type(actual) ~= "number" or actual ~= actual or math.abs(actual - expected) > 0.000001 then
        error(message .. ": got " .. tostring(actual) .. ", expected " .. tostring(expected))
    end
end
local function assertTrue(value, message)
    assertions = assertions + 1
    if not value then error(message) end
end
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
AdvancedDamageSystem = {
    sanitizeNumber = function(value, fallback, minimum, maximum)
        local result = tonumber(value)
        if result == nil or result ~= result or result == math.huge or result == -math.huge then
            result = tonumber(fallback) or 0
        end
        if minimum ~= nil then result = math.max(result, minimum) end
        if maximum ~= nil then result = math.min(result, maximum) end
        return result
    end
}
MotorState = {OFF = 0, ON = 1, STARTING = 2}
ADS_Thermal = {getCoolingFanSpeed = function() return 0 end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_VehicleState.lua")
dofile("scripts/core/ADS_Factors.lua")
dofile("scripts/core/ADS_Components.lua")

PowerConsumer = {getTotalConsumedPtoTorque = function(object, _, expected, ignorePeak)
    assertTrue(expected == nil and ignorePeak == true, "only active demand without startup amplification is requested")
    local function sum(consumer)
        local torque = consumer.getConsumedPtoTorque ~= nil and consumer:getConsumedPtoTorque(expected, ignorePeak) or 0
        for _, implement in pairs(consumer.getAttachedImplements ~= nil and consumer:getAttachedImplements() or {}) do
            torque = torque + sum(implement.object)
        end
        return torque
    end
    return sum(object) * (object.demandScale or 1), object.virtualMultiplier or 1
end}
local function consumer(power, rpm)
    return {
        power = power,
        active = true,
        spec_powerConsumer = {ptoRpm = rpm},
        getConsumedPtoTorque = function(self, expected, ignorePeak)
            assertTrue(expected == nil and ignorePeak == true, "each consumer uses the active non-virtual request")
            return self.active and self.power / (self.spec_powerConsumer.ptoRpm * math.pi / 30) or 0, 5
        end
    }
end
local function connectPto(parent, child)
    local input = {connectedOutput = {}, connectedVehicle = parent}
    child.getInputPowerTakeOffs = function() return {input} end
end
local function vehicle(horsepower, equipment)
    local result = {
        isServer = true,
        motorState = MotorState.ON,
        spec_AdvancedDamageSystem = {},
        motor = {peakMotorPower = horsepower / 1.36, maxRpm = 2200,
            getLastModulatedMotorRpm = function(self) return self.rpm or 2000 end},
        attachedImplements = equipment ~= nil and {{object = equipment}} or {},
        getMotor = function(self) return self.motor end,
        getMotorState = function(self) return self.motorState end,
        getIsMotorStarted = function(self) return self.motorState == MotorState.ON end,
        getIsADSExcluded = function() return false end,
        getAttachedImplements = function(self) return self.attachedImplements end,
        getLastSpeed = function(self) return self.speed or 0 end
    }
    ADS_VehicleState.initializeState(result)
    ADS_Factors.initializeState(result)
    if equipment ~= nil then connectPto(result, equipment) end
    return result
end
local function intensity(object)
    return ADS_Factors.update(object, 50).values.ptoLoad
end

local equipment = consumer(150 / 1.36, 540)
local large = vehicle(300, equipment)
local small = vehicle(180, consumer(150 / 1.36, 540))
assertNear(ADS_VehicleState.getPtoLoadData(large).load, 0.5, "150 hp on a 300 hp engine is 50%")
assertNear(ADS_VehicleState.getPtoLoadData(small).load, 150 / 180, "150 hp on a 180 hp engine has no capacity discount")
assertNear(intensity(large), 0, "ample reserve produces no additional PTO load wear")
assertNear(intensity(small), 1 / 9, "the smaller tractor receives the agreed quadratic stress")

for _, case in ipairs({{0.50, 0}, {0.75, 0}, {0.80, 0.04}, {0.875, 0.25}, {0.90, 0.36}, {1, 1}, {1.2, 1}}) do
    equipment.power = large.motor.peakMotorPower * case[1]
    assertNear(intensity(large), case[2], "PTO threshold/curve at " .. tostring(case[1]))
end
equipment.power = large.motor.peakMotorPower * 0.9
large.spec_AdvancedDamageSystem.dynamicMotorLoad = 0.1
local baseline = intensity(large)
large.spec_AdvancedDamageSystem.dynamicMotorLoad = 1.5
large.motor.rpm = 700
large.motor.lastMotorAvailableTorque = 0.1
large.motor.lastMotorExternalTorque = 999
large.motor.externalTorqueVirtualMultiplicator = 25
large.motor.lastAcceleratorPedal = 0
large.virtualMultiplier = 25
large.speed = 20
assertNear(intensity(large), baseline, "engine load, RPM, throttle, travel and virtual/physical losses do not alter PTO load")
large.demandScale = 0.5
assertNear(ADS_VehicleState.getPtoLoadData(large).load, 0.45, "real aggregate torque modifiers are retained")
large.demandScale = nil

equipment.active = false
large.spec_AdvancedDamageSystem.isPtoActive = true
assertNear(intensity(large), 0, "switched-off equipment clears the factor even with a stale activity flag")
equipment.active = true
large.motorState = MotorState.OFF
assertNear(intensity(large), 0, "engine shutdown suppresses stale equipment demand")
large.motorState = MotorState.ON
large.attachedImplements = {}
assertNear(intensity(large), 0, "detached equipment clears the factor")

-- A harvester's own consumer and its nested header use different shaft RPMs.
local harvester = vehicle(100)
local body = consumer(10, 400)
harvester.spec_powerConsumer = body.spec_powerConsumer
harvester.power, harvester.active = body.power, true
harvester.getConsumedPtoTorque = body.getConsumedPtoTorque
local header = consumer(50, 470)
local adapter = {getAttachedImplements = function() return {{object = header}} end}
connectPto(harvester, adapter)
connectPto(adapter, header)
harvester.attachedImplements = {{object = adapter}}
assertNear(ADS_VehicleState.getPtoLoadData(harvester).demandPower, 60, "own and nested consumers sum power at their own RPM")
assertNear(ADS_VehicleState.getPtoLoadData(harvester).shaftLoad, 0.68, "internal consumer excluded from shaft grease load")
assertNear(ADS_VehicleState.getPtoLoadData(harvester).load, 0.816, "harvester demand is relative to its own engine")
assertTrue(intensity(harvester) > 0, "an internal harvester consumer does not require an external PTO joint")

-- Native engine demand can represent a hydraulic fan with no mechanical PTO.
local hydraulic = consumer(1000, 540)
local mixed = vehicle(300, hydraulic)
hydraulic.getInputPowerTakeOffs = nil
assertNear(ADS_VehicleState.getPtoLoadData(mixed).demandPower, 0, "unconnected consumers do not load PTO components")
assertNear(intensity(mixed), 0, "hydraulic engine demand does not create PTO stress")
local mechanical = consumer(50, 540)
connectPto(mixed, mechanical)
mixed.attachedImplements[2] = {object = mechanical}
assertNear(ADS_VehicleState.getPtoLoadData(mixed).demandPower, 50, "mixed chains retain only mechanical PTO demand")
mixed.demandScale = 0.5
assertNear(ADS_VehicleState.getPtoLoadData(mixed).demandPower, 25, "mixed demand retains the aggregate torque modifier")
adapter.getInputPowerTakeOffs = nil
assertNear(ADS_VehicleState.getPtoLoadData(harvester).demandPower, 10, "a broken upstream drive excludes the nested header")
connectPto(harvester, adapter)

for _, invalidPower in ipairs({0, -1, math.huge, 0 / 0}) do
    harvester.motor.peakMotorPower = invalidPower
    assertNear(intensity(harvester), 0, "invalid engine power produces no guessed load")
end
harvester.motor.peakMotorPower = nil
assertNear(intensity(harvester), 0, "missing engine power is safe")
harvester.motor.peakMotorPower = 100 / 1.36
header.getConsumedPtoTorque = function() return 1, 1 end
header.spec_powerConsumer.ptoRpm = nil
assertTrue(ADS_VehicleState.getPtoLoadData(harvester).demandPower == nil, "unknown consumer RPM is not guessed")
assertNear(intensity(harvester), 0, "unknown demand cannot create false PTO wear")

for _, case in ipairs({{"ptoClutch", 1.05}, {"ptoDriveShaft", 1.00}}) do
    local definition = ADS_Components.getComponentDefinition(case[1])
    assertNear(definition.wearFactors.ptoLoad, case[2], "agreed PTO coefficient for " .. case[1])
    assertTrue(definition.wearFactors.engineLoad == nil, "engine load is removed from " .. case[1])
end
-- The grease sample and factor frame share a single traversal of the consumers.
do
    local tractor = vehicle(200, consumer(100 / 1.36, 540))
    local spec = tractor.spec_AdvancedDamageSystem
    spec.adsVehicleCapabilities = {ptoLubricationEnabled = true, hitchLubricationEnabled = true}
    spec.consumables = {hitchLubrication = {level = 0.5}, ptoLubrication = {level = 0.25}}
    local sample = ADS_VehicleState.getPtoLoadData(tractor)
    local original = ADS_VehicleState.getPtoLoadData
    ADS_VehicleState.getPtoLoadData = function() error("demand already sampled") end
    local values = ADS_Factors.update(tractor, 250, false, sample).values
    assertNear(sample.shaftLoad, 0.5, "a driven external shaft reports its load")
    assertNear(values.ptoGreaseDeficit, 0.5, "shaft deficit below half")
    assertNear(values.hitchGreaseDeficit, 0, "linkage at the threshold")
    spec.consumables.hitchLubrication.level, spec.consumables.ptoLubrication.level = 0, 0.8
    values = ADS_Factors.update(tractor, 250, false, sample).values
    assertNear(values.hitchGreaseDeficit, 1, "full deficit at zero linkage grease")
    assertNear(values.ptoGreaseDeficit, 0, "healthy shaft independent of linkage")
    ADS_VehicleState.getPtoLoadData = original
end
local generation = large.spec_AdvancedDamageSystem.factorFrame.generation
large.isServer = false
intensity(large)
assertNear(large.spec_AdvancedDamageSystem.factorFrame.generation, generation, "clients do not evaluate authoritative factors")
print(string.format("ADS_PtoLoadTest: %d assertions passed", assertions))

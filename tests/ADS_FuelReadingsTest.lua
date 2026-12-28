-- Time-weighted fuel window, work-rate units and the existing client timer.
local function near(actual, expected, message)
    assert(type(actual) == "number" and math.abs(actual - expected) < 0.000001,
        message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

AdvancedDamageSystem = {
    sanitizeNumber = function(value, fallback, minimum, maximum)
        value = tonumber(value)
        if value == nil or value ~= value or value == math.huge or value == -math.huge then
            value = tonumber(fallback) or 0
        end
        if minimum ~= nil then value = math.max(value, minimum) end
        if maximum ~= nil then value = math.min(value, maximum) end
        return value
    end,
    getIsElectricVehicle = function(vehicle) return vehicle.electric == true end
}
ADS_Config = {VEHICLE_STATE = {UPDATE_DELAY_ONE = 50, UPDATE_DELAY_TWO = 200,
    UPDATE_DELAY_THREE = 500, FUEL_READINGS = {AVERAGE_WINDOW_MS = 300000, MIN_WORK_SPEED = 0.5}}}
g_workAreaTypeManager = {getWorkAreaTypeIsAIArea = function(_, kind) return kind == "field" end}
dofile("scripts/core/ADS_VehicleState.lua")
local M = ADS_VehicleState

local function tool(width, active, turnedOn)
    local result = {spec_workArea = {workAreas = {
        {type = "field", workWidth = width}, {type = "auxiliary", workWidth = 100}}}}
    function result:getIsWorkAreaActive() return active end
    if turnedOn ~= nil then
        function result:getIsTurnedOn() return turnedOn end
    end
    return result
end
local function vehicle()
    local result = {isServer = false, isClient = true, running = true, speed = 10, onField = true,
        spec_motorized = {lastFuelUsage = 999},
        spec_AdvancedDamageSystem = {_fuelUsageRaw = 30, updateVehicleStateTimerThree = 0}}
    result.rootVehicle = {childVehicles = {result, tool(6, true), tool(6, true), tool(12, false), tool(20, true, false)}}
    function result:getIsMotorStarted() return self.running end
    function result:getLastSpeed() return self.speed end
    function result:getIsOnField() return self.onField end
    function result:getIsADSExcluded() return false end
    return result
end

local v = vehicle()
FillType = {METHANE = 5, DIESEL = 6}
v.spec_motorized.consumersByFillTypeName = {METHANE = {fillType = FillType.METHANE}}
M.updateFuelReadings(v, 500)
assert(v.spec_AdvancedDamageSystem.fuelReadings.byMass, "methane usage is measured by mass")
v.spec_motorized.consumersByFillTypeName.METHANE = nil
v.spec_motorized.consumersByFillTypeName.DIESEL = {fillType = FillType.DIESEL}
M.updateFuelReadings(v, 500)
assert(not v.spec_AdvancedDamageSystem.fuelReadings.byMass, "motor change restores volume units")
v = vehicle()
v.spec_AdvancedDamageSystem._fuelUsageRaw = 0
M.updateFuelReadings(v, 500)
assert(v.spec_AdvancedDamageSystem.fuelReadings.average == nil,
    "zero samples do not invent an average before any fuel use")
assert(v.spec_AdvancedDamageSystem.fuelReadings.perHectare == nil,
    "hectare reading waits for a valid average")
v = vehicle()
M.updateFuelReadings(v, 500)
local readings = v.spec_AdvancedDamageSystem.fuelReadings
near(readings.current, 30, "replicated fuel wins over stale native client display")
near(readings.average, 30, "partial window displays available samples")
near(readings.currentKmPerLiter, 10 / 30, "instant economy uses current speed and fuel rate")
near(readings.perHectare, 5, "30 litres/hour divided by 6 hectares/hour")
v.spec_AdvancedDamageSystem._fuelUsageRaw = 10
M.updateFuelReadings(v, 1500)
near(readings.average, 15, "average weights elapsed time rather than sample count")
near(readings.perHectare, 2.5, "hectare reading uses average fuel rate rather than current rate")
v.spec_AdvancedDamageSystem._fuelUsageRaw = 8
M.updateFuelReadings(v, 320000)
near(readings.average, 8, "long sample replaces all older window data")
near(readings.duration, 300000, "five-minute window remains bounded")
assert(readings.sampleTail - readings.sampleHead + 1 == 1, "expired samples are discarded")
local tail = readings.sampleTail
v.spec_AdvancedDamageSystem._fuelUsageRaw = 0
M.updateFuelReadings(v, 60000)
near(readings.current, 0, "zero current consumption stays visible")
assert(readings.currentKmPerLiter == nil, "zero fuel rate has no instant distance reading")
near(readings.average, 8, "zero samples with running engine do not dilute average")
near(readings.duration, 300000, "zero samples do not advance nonzero-usage window")
assert(readings.sampleTail == tail, "zero samples do not allocate history entries")
near(readings.perHectare, 8 / 6, "valid work rate still uses existing average during a zero sample")
v.spec_AdvancedDamageSystem._fuelUsageRaw = 8
v.running = false
M.updateFuelReadings(v, 60000)
near(readings.current, 0, "engine off shows zero")
assert(readings.currentKmPerLiter == nil, "engine off clears instant distance economy")
near(readings.average, 8, "engine-off time does not dilute running-engine average")
near(readings.duration, 300000, "engine-off time does not advance window")
assert(readings.perHectare == nil, "engine off clears hectare reading")
v.running = true
v.onField = false
M.updateFuelReadings(v, 500)
assert(readings.perHectare == nil, "road travel has no hectare consumption")
v.onField = true
v.speed = 0
M.updateFuelReadings(v, 500)
assert(readings.perHectare == nil, "stationary vehicle avoids division by zero")
v.speed = 10
v.rootVehicle.childVehicles = {v, tool(6, false)}
M.updateFuelReadings(v, 500)
assert(readings.perHectare == nil, "raised tool has no work rate")
v.electric = true
M.updateFuelReadings(v, 500)
assert(readings.current == nil and readings.average == nil and readings.perHectare == nil,
    "electric vehicles do not pretend to consume litres")
assert(readings.currentKmPerLiter == nil and readings.averageKmPerLiter == nil,
    "electric vehicles have no distance per litre")

ADS_Config.VEHICLE_STATE.FUEL_READINGS.AVERAGE_WINDOW_MS = 1200
v = vehicle()
v.spec_AdvancedDamageSystem._fuelUsageRaw = 10
M.updateFuelReadings(v, 1000)
v.spec_AdvancedDamageSystem._fuelUsageRaw = 30
v.speed = -20
M.updateFuelReadings(v, 500)
readings = v.spec_AdvancedDamageSystem.fuelReadings
near(readings.average, (10 * 700 + 30 * 500) / 1200, "partial oldest sample is trimmed exactly")
near(readings.samples[1].duration, 700, "remaining fraction is retained")
near(readings.currentKmPerLiter, 20 / 30, "distance economy is positive when reversing")
near(readings.averageKmPerLiter, (10 * 700 + 20 * 500) / (10 * 700 + 30 * 500),
    "distance and fuel trim the same fraction of the oldest sample")
v.speed = 0
M.updateFuelReadings(v, 200)
assert(readings.currentKmPerLiter == nil, "standing still clears instant distance economy")
near(readings.averageKmPerLiter, (10 * 500 + 20 * 500) / (10 * 500 + 30 * 700),
    "idling uses fuel without adding distance")

v = vehicle()
v.onField = false
for index = 1, 1000 do
    v.spec_AdvancedDamageSystem._fuelUsageRaw = index % 2 == 0 and 40 or 20
    M.updateFuelReadings(v, 500)
end
readings = v.spec_AdvancedDamageSystem.fuelReadings
near(readings.average, (40 * 500 + 20 * 500 + 40 * 200) / 1200, "FIFO retains precise rolling average")
local entries = 0
for _ in pairs(readings.samples) do entries = entries + 1 end
assert(entries == 3, "expired history releases storage during repeated window turnover")
assert(readings.samples[readings.sampleHead - 1] == nil, "oldest expired entry is cleared")

v = vehicle()
M.updateFuelReadings(v, 0)
readings = v.spec_AdvancedDamageSystem.fuelReadings
M.updateVehicleStateSnapshot(v, 200)
M.updateVehicleStateSnapshot(v, 200)
near(readings.duration, 0, "client waits for existing 500 ms timer")
M.updateVehicleStateSnapshot(v, 200)
near(readings.duration, 500, "client consumes whole interval")
near(v.spec_AdvancedDamageSystem.updateVehicleStateTimerThree, 100, "timer remainder is retained")
M.updateVehicleStateSnapshot(v, 1100)
near(readings.duration, 1200, "long frame is time-weighted and window-trimmed")
near(v.spec_AdvancedDamageSystem.updateVehicleStateTimerThree, 200, "long frame preserves remainder")
v = vehicle()
v.isClient = false
M.updateFuelReadings(v, 500)
assert(v.spec_AdvancedDamageSystem.fuelReadings == nil, "dedicated server skips presentation")
print("ADS fuel readings tests passed")

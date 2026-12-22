-- Run the real parked scheduler and electrical solve against an adjustable calendar.
math.clamp = function(v, lo, hi) return math.max(lo, math.min(hi, v)) end
math.random = function() return 0.5 end
local function close(actual, expected, message)
    assert(math.abs(actual - expected) < 1e-8, message .. ": " .. tostring(actual) .. " vs " .. tostring(expected))
end
local ambient = 20
local env = {currentPeriod = 1, currentYear = 1, currentDayInPeriod = 1, daysPerPeriod = 1, dayTime = 0,
    weather = {forecast = {getCurrentWeather = function() return {temperature = ambient} end}}}
g_currentMission = {time = 100, environment = env, missionInfo = {timeScale = 1}}
MotorState = {OFF = 0, IGNITION = 1, ON = 2}
AdvancedDamageSystem = {isFiniteNumber = function(v) return type(v) == "number" and math.abs(v) < math.huge end}
ADS_Consumables = {
    isConsumableApplicable = function() return true end,
    isConsumableInstalled = function(v) return v.spec_AdvancedDamageSystem.consumables.battery.installed end
}
ADS_VehiclePerformance = {resolveEffect = function() end}
ADS_VehicleState = {getIsSimulationInactive = function(v) return v.mode == MotorState.OFF end}
ADS_UsedVehicles = {isVehicleForSale = function(v) return v.stock end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_Electrical.lua")
local file = assert(io.open("scripts/core/ADS_Specialization.lua", "r"))
local src = file:read("*a")
file:close()
local first = assert(src:find("local function getSimulationTime()", 1, true))
local last = assert(src:find("-- Only the inactive mode is saved.", first, true))
assert(loadstring(src:sub(first, last - 1)))()
local E, C = ADS_Electrical, ADS_Config.ELECTRICAL
local function make(ecu, terminal, isolated)
    local v = {
        isServer = true, mode = MotorState.OFF, dirty = 0,
        getIsADSExcluded = function() return false end,
        getIsMotorStarted = function(self) return self.mode == MotorState.ON end,
        getMotorState = function(self) return self.mode end,
        getMotor = function() return {maxRpm = 2000, getLastModulatedMotorRpm = function() return 1000 end} end,
        raiseDirtyFlags = function(self) self.dirty = self.dirty + 1 end,
        updateBatteryChargingModel = E.updateBatteryChargingModel, updateBatteryConsumable = function() end,
        adsUpdate = function(self, dt, options)
            E.updateBatterySystems(self, dt, options and options.inactive, options and options.batteryMonths,
                options and options.batteryCalendarTime)
        end,
        spec_AdvancedDamageSystem = {adsDirtyFlag_electrical = 1, consumables = {
            battery = {tier = "ORIGINAL", installed = true, health = 1}},
            vehicleProfile = {electronicEngineControl = ecu, hasCabTerminal = terminal}}
    }
    E.initializeState(v)
    local s = v.spec_AdvancedDamageSystem
    s.batteryTerminalsDisconnected, s.batteryTempC = isolated or false, ambient
    return v, s
end

local function parked(v, months, dt)
    g_currentMission.time = g_currentMission.time + (dt or 250)
    E.updateBatteryChargingModel(v, dt or 250, true, months)
    return v.spec_AdvancedDamageSystem.batterySoc
end
close(parked(make(false, false), 1), 0.946, "5 mA basic")
close(parked(make(true, false), 1), 0.898, "15 mA ECU")
close(parked(make(false, true), 1), 0.898, "15 mA terminal")
close(parked(make(true, true), 1), 0.85, "25 mA both")
close(parked(make(true, true, true), 1), 0.97, "terminals stop standby only")
local v, s = make(true, true)
s.batteryCapacityAh = 225
close(parked(v, 1), 0.89, "large battery")
v, s = make(true, true)
s.consumables.battery.tier = "PREMIUM"
close(parked(v, 1), 0.87, "quality increases storage capacity")
v, s = make(true, true)
s.batterySoc = 0.5
close(parked(v, 1), 0.365, "constant standby and proportional self-discharge")
local oldUsable = C.BATTERY_USABLE_CAPACITY_FACTOR
C.BATTERY_USABLE_CAPACITY_FACTOR = 1
close(parked(make(true, true), 1), 0.85, "storage ignores active capacity setting")
C.BATTERY_USABLE_CAPACITY_FACTOR = oldUsable
local coarse = parked(make(true, true), 6)
close(coarse, 5 * 0.97 ^ 6 - 4, "six months")
v, s = make(true, true)
for i = 1, 1200 do parked(v, 0.005, 2000) end
close(s.batterySoc, coarse, "small steps equivalent to a calendar jump")
close(parked(v, 12), 0, "bounded at empty")
close(s.systemVoltageV, 0, "empty bus")
for _, factor in ipairs({0, 0.5, 1, 1.5, 2}) do
    C.STORAGE_DISCHARGE_FACTOR = factor
    close(parked(make(true, true), 1), 5 * 0.97 ^ factor - 4, "configured intensity")
end
C.STORAGE_DISCHARGE_FACTOR = 1
v, s = make(true, true)
v.stock = true
close(parked(v, 1), 1, "seller inventory exempt")
v.stock, v.isServer = false, false
close(parked(v, 1), 1, "no client calendar solve")
v.isServer, s.electricalLabOverrides = true, {freezeCharge = 1}
close(parked(v, 1), 1, "freeze charge")
s.electricalLabOverrides = nil
close(parked(v, 0, 3600000), 1, "no second real-time drain")
v.mode = MotorState.IGNITION
E.updateBatteryChargingModel(v, 1000, false, 0)
close(s.iLoads, 5, "ignition circuits unchanged")
v.mode = MotorState.ON
local reference, ref = make(true, true)
reference.mode, ref.batterySoc, ref.batteryTempC = v.mode, s.batterySoc, s.batteryTempC
E.updateBatteryChargingModel(v, 250, false, 1)
E.updateBatteryChargingModel(reference, 250, false, 0)
close(s.batterySoc, ref.batterySoc, "no calendar loss with engine running")
close(s.iAltAvail, ref.iAltAvail, "alternator unchanged")

-- A month is independent of days per month and wall time. A transfer or
-- setting change settles only its own interval, even before slow mode.
for _, days in ipairs({1, 3, 28}) do
    env.daysPerPeriod, env.currentPeriod, env.dayTime = days, 1, 0
    v, s = make(true, true)
    AdvancedDamageSystem.updateScheduledSimulation(v, 250)
    env.currentPeriod = 2
    E.flushVehicleStorage(v)
    E.flushVehicleStorage(v)
    close(s.batterySoc, 0.85, "settled once before disconnect")
    s.batteryTerminalsDisconnected = true
    env.currentPeriod = 3
    g_currentMission.time = g_currentMission.time + 250
    AdvancedDamageSystem.updateScheduledSimulation(v, 250)
    close(s.batterySoc, 0.85 * 0.97, "only next month isolated")
end
ADS_Main = {vehicles = {v}}
env.currentPeriod = 4
E.flushStorageDischarge()
C.STORAGE_DISCHARGE_FACTOR = 0
env.currentPeriod = 5
E.flushStorageDischarge()
C.STORAGE_DISCHARGE_FACTOR = 1
g_currentMission.time = g_currentMission.time + 250
AdvancedDamageSystem.updateScheduledSimulation(v, 250)
close(s.batterySoc, 0.85 * 0.97 ^ 2, "disabled month does not catch up")

-- A pair of stopped machines cannot use jumper leads as an indefinite supply.
local a, sa = make(true, true)
local b, sb = make(true, true)
sa.externalPowerConnection, sb.externalPowerConnection = b, a
AdvancedDamageSystem.updateScheduledSimulation(a, 250)
AdvancedDamageSystem.updateScheduledSimulation(b, 250)
env.currentPeriod = 6
g_currentMission.time = g_currentMission.time + 250
AdvancedDamageSystem.updateScheduledSimulation(a, 250)
AdvancedDamageSystem.updateScheduledSimulation(b, 250)
close(sa.batterySoc, 0.85, "jumper pair first battery")
close(sb.batterySoc, 0.85, "jumper pair second battery")
sa.externalPowerConnection, sb.externalPowerConnection = nil, nil
env.currentPeriod = 7
assert(E.setLabOverride(a, "freezeCharge", 1))
close(sa.batterySoc, 0.85 * 0.97 - 0.12, "freeze starts after prior month")
env.currentPeriod = 8
assert(E.clearLabOverrides(a))
close(sa.batterySoc, 0.85 * 0.97 - 0.12, "clear freeze does not replay paused losses")

-- A native shelf can hold an unloaded item through multiple weather changes.
E.setStorageExposure(0)
env.currentPeriod = 1
local exposure = E.getStorageExposure()
for _, pair in ipairs({{-30, 0.005}, {15, 0.025}, {20, 0.03}, {45, 0.08}}) do
    ambient = pair[1]
    E.updateStorageWeather()
    env.currentPeriod = env.currentPeriod + 1
    local now = E.getStorageExposure()
    close(E.getExposedBatterySoc(1, 1, now - exposure), 1 - pair[2], "temperature curve")
    v, s = make(false, false, true)
    s.consumables.battery.health = 0.4
    close(parked(v, 1), E.getExposedBatterySoc(1, 0.4, now - exposure), "same worn battery in/out")
    assert(s.batterySoc < 1 - pair[2])
    exposure = now
end
E.setStorageExposure(exposure)
env.currentPeriod = 11
close(E.getStorageExposure(), exposure, "load starts at saved exposure")
close(E.getStorageExposure(), exposure, "repeated read")

-- A hot shutdown must not turn a shorter real-time cooling period into a
-- larger calendar loss. The actual battery temperatures should still differ.
ambient = 0
env.daysPerPeriod, env.currentPeriod, env.dayTime = 1, 1, 0
E.setStorageExposure(0)
E.updateStorageWeather()
local function hotShutdown(dt)
    local tractor, state = make(true, true)
    state.rawEngineTemperature, state.batteryTempC = 0, 40
    E.updateBatteryChargingModel(tractor, dt, true, 1, 14)
    close(state.batterySoc, 0.865, "hot battery storage uses zero degree air")
    return state.batteryTempC
end
assert(hotShutdown(86400000) < hotShutdown(240000), "body still cools in real time")

-- Read the native air temperature once for the fleet. A shelf remains
-- unloaded while the scheduler handles two different halves of one month.
local air, weatherReads = -20, 0
env.weather.getCurrentTemperature = function()
    weatherReads = weatherReads + 1
    return air
end
E.setStorageExposure(0)
E.updateStorageWeather()
local split, splitState = make(true, true)
local delayed, delayedState = make(true, true)
local isolated, isolatedState = make(true, true, true)
for _, machine in ipairs({split, delayed, isolated}) do
    AdvancedDamageSystem.updateScheduledSimulation(machine, 250)
end
env.dayTime = 43200000
air = 40
E.updateStorageWeather(100)
E.updateStorageWeather(C.STORAGE_WEATHER_INTERVAL_MS - 100)
E.flushVehicleStorage(split)
local firstHalf = math.sqrt(0.995)
close(splitState.batterySoc, firstHalf - 0.12 / (1 + firstHalf), "cold first half with standby")
env.currentPeriod, env.dayTime = 2, 0
g_currentMission.time = g_currentMission.time + 250
E.updateStorageWeather(C.STORAGE_WEATHER_INTERVAL_MS)
local shelf = E.getExposedBatterySoc(1, 1, E.getStorageExposure())
local expected = splitState.batterySoc * math.sqrt(0.92) - 0.12 / (1 + math.sqrt(0.92))
for _, machine in ipairs({split, delayed, isolated}) do
    AdvancedDamageSystem.updateScheduledSimulation(machine, 250)
end
close(shelf, math.sqrt(0.995 * 0.92), "unread shelf uses both temperatures")
close(isolatedState.batterySoc, shelf, "isolated battery matches shelf")
close(splitState.batterySoc, expected, "early settlement applies standby once")
close(delayedState.batterySoc, expected, "coarse solver preserves order of standby and weather")
assert(weatherReads == 3, "weather polling is independent of battery count")

-- A bounded history must still give correct results after its slots wrap.
for i = 1, 120 do
    env.dayTime = i * 60000
    air = i % 2 == 0 and 40 or -20
    E.updateStorageWeather(C.STORAGE_WEATHER_INTERVAL_MS)
    E.flushVehicleStorage(split)
    if i % 40 == 0 then
        E.flushVehicleStorage(delayed)
        close(delayedState.batterySoc, splitState.batterySoc, "weather history survives rollover")
    end
end
print("ADS_BatteryStorageTest passed")

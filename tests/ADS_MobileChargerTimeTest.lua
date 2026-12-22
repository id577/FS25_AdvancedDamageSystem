-- Mobile charger charge uses game time; all currents and thermal updates use
-- real time. Run with Lua 5.1+: dofile("tests/ADS_MobileChargerTimeTest.lua").
local function assertNear(actual, expected, tolerance, message)
    assert(type(actual) == "number" and actual == actual and math.abs(actual - expected) <= tolerance,
        string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
AdvancedDamageSystem = {
    isFiniteNumber = function(value)
        return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
    end
}
ADS_Consumables = {isConsumableInstalled = function() return true end}
ADS_VehiclePerformance = {resolveEffect = function() return nil end}
g_currentMission = {
    time = 0,
    missionInfo = {timeScale = 1},
    environment = {weather = {forecast = {
        getCurrentWeather = function() return {temperature = 25} end
    }}}
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_Electrical.lua")
ADS_Config.DEBUG = true
math.random = function() return 0.5 end

local function makeVehicle(soc, connected, started, cranking)
    return {
        isServer = true,
        spec_AdvancedDamageSystem = {
            batteryCapacityAh = 150,
            batterySoc = soc,
            batteryTempC = 25,
            extraCurrentPeak = 0,
            isCranking = cranking == true,
            consumables = {battery = {installed = true, health = 1, tier = "ORIGINAL"}},
            externalPowerConnection = connected and {kind = "mobileCharger", object = {}} or nil
        },
        getIsMotorStarted = function() return started == true end,
        getMotor = function()
            return {maxRpm = 2000, getLastModulatedMotorRpm = function() return 2000 end}
        end
    }
end

local function update(vehicle, dt, timeScale)
    g_currentMission.time = g_currentMission.time + dt
    g_currentMission.missionInfo.timeScale = timeScale
    ADS_Electrical.updateBatteryChargingModel(vehicle, dt)
    return vehicle.spec_AdvancedDamageSystem
end

-- Deep SOC has constant acceptance, so the expected charge is exact.
local normal = update(makeVehicle(0.05, true), 50, 1)
local fast = update(makeVehicle(0.05, true), 50, 10000)
local capacity = normal.debugData.battery.capacityEffectiveAh
local chargeCurrent = ADS_Config.ELECTRICAL.MOBILE_CHARGER_CHARGE_CURRENT_A
assertNear(normal.batteryChargeAh, 0.05 * capacity + chargeCurrent * 0.05 / 3600, 1e-9,
    "x1 preserves the existing charge increment")
assertNear(fast.batteryChargeAh, 0.05 * capacity + chargeCurrent * 500 / 3600, 1e-9,
    "x10000 scales only charger charge")
assertNear(fast.batteryTempC, normal.batteryTempC, 1e-12, "temperature still uses real time")
assertNear(fast.iLoads, normal.iLoads, 1e-12, "consumer currents stay unchanged")
assertNear(fast.debugData.battery.iNet, normal.debugData.battery.iNet, 1e-12,
    "instantaneous battery current stays unchanged")

-- Ordinary charging/discharge, including alternator output, ignore time scale.
for _, started in ipairs({false, true}) do
    local slow = update(makeVehicle(0.3, false, started), 250, 1)
    local quick = update(makeVehicle(0.3, false, started), 250, 10000)
    assertNear(quick.batteryChargeAh, slow.batteryChargeAh, 1e-12, "ordinary charge/discharge uses real time")
    assertNear(quick.batteryTempC, slow.batteryTempC, 1e-12, "ordinary temperature uses real time")
end

-- With mobile charging disabled, the connected branch must also remain real time.
ADS_Config.ELECTRICAL.MOBILE_CHARGER_CHARGE_CURRENT_A = 0
for _, case in ipairs({{true, false}, {false, true}}) do
    local slow = update(makeVehicle(0.3, true, case[1], case[2]), 250, 1)
    local quick = update(makeVehicle(0.3, true, case[1], case[2]), 250, 10000)
    assertNear(quick.batteryChargeAh, slow.batteryChargeAh, 1e-12,
        "connected alternator and starter deficit use real time")
end
ADS_Config.ELECTRICAL.MOBILE_CHARGER_CHARGE_CURRENT_A = chargeCurrent

local crankNormal = update(makeVehicle(0.05, true, false, true), 250, 1)
local crankFast = update(makeVehicle(0.05, true, false, true), 250, 10000)
assertNear(crankFast.debugData.battery.externalCommonNetA,
    crankNormal.debugData.battery.externalCommonNetA, 1e-12, "starter support current stays unchanged")
assertNear(crankFast.batteryTempC, crankNormal.batteryTempC, 1e-12, "starter heating stays real time")

local runningNormal = update(makeVehicle(0.05, true, true), 50, 1)
local runningFast = update(makeVehicle(0.05, true, true), 50, 10000)
local runningRealCurrent = runningNormal.debugData.battery.iNet - chargeCurrent
assertNear(runningFast.batteryChargeAh,
    0.05 * capacity + runningRealCurrent * 0.05 / 3600 + chargeCurrent * 500 / 3600,
    1e-9, "running alternator charge remains real time alongside accelerated mobile charge")
assertNear(runningFast.iAltAvail, runningNormal.iAltAvail, 1e-12, "alternator current is not scaled")
assertNear(runningFast.batteryTempC, runningNormal.batteryTempC, 1e-12,
    "combined source heating remains real time")

-- Starter demand can exhaust the device output, leaving no charging headroom.
local crankLimit = ADS_Config.ELECTRICAL.MOBILE_CHARGER_CRANK_CURRENT_A
ADS_Config.ELECTRICAL.MOBILE_CHARGER_CRANK_CURRENT_A = 100
local blockedNormal = update(makeVehicle(0.1, true, false, true), 250, 1)
local blockedFast = update(makeVehicle(0.1, true, false, true), 250, 10000)
assert(blockedFast.batterySoc < 0.1, "unsupported starter demand still drains the battery")
assertNear(blockedFast.batteryChargeAh, blockedNormal.batteryChargeAh, 1e-12,
    "no accelerated charge when output is exhausted by loads")
local empty = update(makeVehicle(0, true, false, true), 250, 10000)
assertNear(empty.batterySoc, 0, 1e-12, "empty battery stays bounded during unsupported cranking")
assertNear(empty.debugData.battery.localBatteryCurrentA, 0, 1e-12, "empty battery cannot supplement the charger")
assertNear(empty.busUnservedA, empty.iLoads - 100, 1e-12, "starter demand above the charger limit stays unserved")
ADS_Config.ELECTRICAL.MOBILE_CHARGER_CRANK_CURRENT_A = crankLimit

-- Compare a coarse high-speed update with a fine trajectory across each taper.
for _, soc in ipairs({0.19, 0.79, 0.975}) do
    local coarse = update(makeVehicle(soc, true), 1000, 10000)
    local fineVehicle = makeVehicle(soc, true)
    for _ = 1, 4000 do
        -- Freeze temperature to isolate numerical charging error from thermal drift.
        fineVehicle.spec_AdvancedDamageSystem.batteryTempC = 25
        update(fineVehicle, 250, 10)
    end
    assertNear(coarse.batterySoc, fineVehicle.spec_AdvancedDamageSystem.batterySoc, 0.001,
        "large game-time step follows acceptance near SOC " .. soc)
end

local full = update(makeVehicle(0.01, true), 3600000, 10000)
assertNear(full.batterySoc, 1, 1e-12, "extreme interval stops at full SOC")
assertNear(full.batteryChargeAh, full.debugData.battery.capacityEffectiveAh, 1e-9,
    "extreme interval never exceeds capacity")
assertNear(full.debugData.battery.dAh, full.batteryChargeAh - 0.01 * capacity, 1e-9,
    "debug charge reports actual accepted Ah")

local paused = update(makeVehicle(0.05, true), 250, 0)
assertNear(paused.batterySoc, 0.05, 1e-12, "zero game-time speed adds no mobile charge")
local fallback = update(makeVehicle(0.05, true), 50, nil)
assertNear(fallback.batteryChargeAh, normal.batteryChargeAh, 1e-12, "missing time scale defaults to x1")

print("ADS_MobileChargerTimeTest: OK")

-- The electrical solve and fuel thermal step keep their real-time inertia
-- across changes in local or outdoor air.
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"

local outdoorC = -20
g_currentMission = {
    time = 0,
    missionInfo = {timeScale = 60},
    environment = {weather = {forecast = {
        getCurrentWeather = function() return {temperature = outdoorC} end
    }}}
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")
local Electrical, VehicleState = ADS_Electrical, ADS_VehicleState

local function near(actual, expected, message)
    assert(type(actual) == "number" and math.abs(actual - expected) < 1e-8,
        string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
end

local function expectedStep(current, target, dtS, tauS)
    return target + (current - target) * math.exp(-dtS / tauS)
end

local spec = {
    adsVehicleCapabilities = {},
    adsDirtyFlag_electrical = 1,
    components = {},
    consumables = {battery = {installed = true, health = 1, tier = "ORIGINAL"}}
}
local vehicle = {
    isServer = true,
    spec_AdvancedDamageSystem = spec,
    getIsMotorStarted = function() return false end,
    raiseDirtyFlags = function() end
}
Electrical.initializeState(vehicle)
spec.batteryTerminalsDisconnected = true
spec.batteryTempC, spec.rawEngineTemperature = outdoorC, outdoorC

local function advanceBattery(dt)
    g_currentMission.time = g_currentMission.time + dt
    Electrical.updateBatteryChargingModel(vehicle, dt, true)
    return spec.batteryTempC
end

local batteryTau = ADS_Config.ELECTRICAL.BATTERY_THERMAL_TAU_S
spec.heatedRoom = {temperature = 20}
local inRoom = advanceBattery(2000)
near(inRoom, expectedStep(-20, 20, 2, batteryTau), "battery warms gradually in the heated room")

spec.heatedRoom = nil
local outside = advanceBattery(3000)
near(outside, expectedStep(inRoom, outdoorC, 3, batteryTau), "battery cools gradually upon leaving")
outdoorC = 5
local warmedOutside = advanceBattery(4000)
near(warmedOutside, expectedStep(outside, 5, 4, batteryTau), "battery also warms gradually outdoors")

spec.testLabThermalOverrides = {ambient = 30}
local warmedInLab = advanceBattery(250)
near(warmedInLab, expectedStep(warmedOutside, 30, 0.25, batteryTau), "Test Lab ambient warms the battery gradually")
spec.testLabThermalOverrides = nil
local forecast = g_currentMission.environment.weather.forecast
g_currentMission.environment.weather.forecast = nil
near(advanceBattery(1000), expectedStep(warmedInLab, 15, 1, batteryTau), "battery retains its no-forecast fallback")
g_currentMission.environment.weather.forecast = forecast

local fuelTau = ADS_Config.THERMAL.FUEL_TAU_S
VehicleState.updateFuelTemperature(vehicle, 2000, false, -20)
local fuel = spec.fuelState
near(fuel.temperature, -20, "an unmeasured tank starts at ambient")
fuel.level, fuel.currentUsageRatio = 0.6, 0.5

VehicleState.updateFuelTemperature(vehicle, 2000, false, 20)
local warmFuel = fuel.temperature
near(warmFuel, expectedStep(-20, 20, 2, fuelTau), "a parked tank warms gradually in the heated room")
VehicleState.updateFuelTemperature(vehicle, 3000, false, -20)
near(fuel.temperature, expectedStep(warmFuel, -20, 3, fuelTau), "a parked tank cools gradually upon leaving")

fuel.temperature, spec.engineTemperature = 0, 80
local transfer = ADS_Config.FACTORS.COLD_FUEL.ENGINE_HEAT_TRANSFER
local runningTarget = 20 + (80 - 20) * transfer
VehicleState.updateFuelTemperature(vehicle, 4000, true, 20)
near(fuel.temperature, expectedStep(0, runningTarget, 4, fuelTau),
    "measured zero is retained and a running engine raises the tank target")
near(fuel.level, 0.6, "thermal updates preserve tank level")
near(fuel.currentUsageRatio, 0.5, "thermal updates preserve fuel usage")

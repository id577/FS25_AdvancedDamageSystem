-- The parked battery exchanges heat on the mission clock and accumulates
-- only circuit-generated heat on the electrical clock.
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
MotorState = {OFF = 1, IGNITION = 2, STARTING = 3, ON = 4}

local environment = {currentDay = 1, dayTime = 0}
g_currentMission = {time = 0, missionInfo = {timeScale = 1}, environment = environment}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")

local Electrical = ADS_Electrical
local C = ADS_Config.ELECTRICAL
local tauSeconds = ADS_Config.THERMAL.PARKED_TAU_H.BATTERY * 3600

local function close(actual, expected, message)
    assert(type(actual) == "number" and math.abs(actual - expected) < 1e-8,
        string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
end

local function makeBattery(temperature)
    local spec = {
        adsVehicleCapabilities = {},
        adsDirtyFlag_electrical = 1,
        components = {alternator = {resource = 1}},
        consumables = {battery = {installed = true, health = 1, tier = "ORIGINAL"}}
    }
    local vehicle = {
        isServer = true,
        dirtyCount = 0,
        spec_AdvancedDamageSystem = spec,
        motorState = MotorState.OFF,
        getMotorState = function(self) return self.motorState end,
        getIsMotorStarted = function(self) return self.motorState == MotorState.ON end,
        getLastSpeed = function() return 0 end,
        raiseDirtyFlags = function(self, flag)
            assert(flag == 1)
            self.dirtyCount = self.dirtyCount + 1
        end
    }
    Electrical.initializeState(vehicle)
    spec.batterySoc = 0.6
    spec.batteryTempC = temperature
    Electrical.rescaleBatteryChargeFromSoc(vehicle)
    Electrical.initializeSyncState(vehicle)
    return vehicle, spec
end

local vehicle, spec = makeBattery(40)
local warmAh = spec.batteryChargeAh
spec.batteryTerminalsDisconnected = true
Electrical.advanceParkedBatteryTemperature(vehicle, tauSeconds, -20, -20)
local cooled = -20 + 60 * math.exp(-1)
close(spec.batteryTempC, cooled, "isolated battery cools on the game clock")
close(spec.batterySoc, 0.6, "cooling preserves SOC")
close(spec.batteryChargeAh, warmAh * (1 - (25 - cooled) * 0.004), "available Ah follow temperature")
assert(vehicle.dirtyCount == 1, "the available-Ah change marks the existing electrical stream")

Electrical.updateBatteryTemperatureC(vehicle, C.BATTERY_THERMAL_TAU_S, -20, 90, 0, 1, 1)
close(spec.batteryTempC, cooled, "an electrical update must not repeat passive exchange")

-- A linear ambient ramp gives the same answer across a single large interval
-- and across small steps, including the warming part of an overnight trend.
local coarse, coarseSpec = makeBattery(-18)
local fine, fineSpec = makeBattery(-18)
local airStart, airEnd = -10, 12
local airChange = airEnd - airStart
Electrical.advanceParkedBatteryTemperature(coarse, tauSeconds, airStart, airEnd)
local steps = 20
for i = 1, steps do
    local first = airStart + airChange * (i - 1) / steps
    local last = airStart + airChange * i / steps
    Electrical.advanceParkedBatteryTemperature(fine, tauSeconds / steps, first, last)
end
close(coarseSpec.batteryTempC, airEnd - airChange + (-18 - airStart + airChange) * math.exp(-1),
    "battery follows a linear air ramp")
close(fineSpec.batteryTempC, coarseSpec.batteryTempC, "partitioning a linear air ramp preserves the result")

local load = 150
local duration = 10
local tier = ADS_Config.CONSUMABLES.BATTERY_TIERS.ORIGINAL
local jouleRise = load * load * C.RINT_REF_OHM * tier.INTERNAL_RESISTANCE_MULTIPLIER
    * duration / C.BATTERY_THERMAL_CAPACITY_J_PER_K
local function applyCurrent(scale, steps, motorState)
    local loaded, state = makeBattery(20)
    loaded.motorState = motorState
    g_currentMission.missionInfo.timeScale = scale
    for _ = 1, steps do
        Electrical.updateBatteryTemperatureC(loaded, duration / steps, -20, 90, load, 1, 1)
    end
    return state.batteryTempC
end
close(applyCurrent(1, 1, MotorState.STARTING), 20 + jouleRise, "starter heat uses real seconds")
close(applyCurrent(360, 10, MotorState.STARTING), 20 + jouleRise, "time scale and partitioning preserve Joule heat")

-- Isolate starter heat at a fixed cold resistance (10 mOhm) and 250 A.
-- Even repeated attempts should leave the reference battery well below freezing.
local cranking, cold = makeBattery(-30)
cranking.motorState = MotorState.STARTING
for attempt = 1, 5 do
    for step = 1, 112 do
        Electrical.updateBatteryTemperatureC(cranking, 0.25, -30, -30, 250, 2, 1)
    end
    close(cold.batteryTempC, -30 + attempt * 0.875, "28-second cold crank " .. attempt)
end

local activeTau = C.BATTERY_THERMAL_TAU_S
local activeTarget = -20 + 110 * C.ENGINE_BAY_COUPLING + jouleRise * activeTau / duration
close(applyCurrent(360, 1, MotorState.ON), 20 + (activeTarget - 20) * (1 - math.exp(-duration / activeTau)),
    "running battery keeps its real-time thermal target")

local probe, probeSpec = makeBattery(10)
probeSpec.roomProbe = {batteryTempC = 10}
probeSpec.rawEngineTemperature = -20
Electrical.advanceParkedBatteryTemperature(probe, tauSeconds, -20, -20)
close(probeSpec.batteryTempC, 10, "mission clock does not affect a virtual room test")
Electrical.updateRoomBatteryTemperature(probe, tauSeconds, -20)
local probed = -20 + 30 * math.exp(-1)
close(probeSpec.batteryTempC, probed, "parked room test uses the parked tau on the probe clock")
probe.motorState = MotorState.ON
probeSpec.rawEngineTemperature = 90
Electrical.updateBatteryTemperatureC(probe, activeTau, -20, 90, 0, 1, 1)
local probeTarget = -20 + 110 * C.ENGINE_BAY_COUPLING
close(probeSpec.batteryTempC, probeTarget + (probed - probeTarget) * math.exp(-1),
    "running room test retains the engine-bay thermal target")
close(probeSpec.roomProbe.batteryTempC, 10, "room test preserves the underlying battery snapshot")

local lab, labSpec = makeBattery(-15)
labSpec.electricalLabOverrides = {batteryTempC = 25}
Electrical.rescaleBatteryChargeFromSoc(lab)
local labAh = labSpec.batteryChargeAh
Electrical.advanceParkedBatteryTemperature(lab, tauSeconds, -24, -24)
assert(labSpec.batteryTempC < -15, "the lab battery-temperature override only affects the effective reading")
close(Electrical.getBatteryTemperatureC(lab), 25, "electrical temperature override remains effective")
close(labSpec.batteryChargeAh, labAh, "unchanged effective temperature needs no available-Ah update")
labSpec.testLabThermalOverrides = {ambient = 40}
local labStart = labSpec.batteryTempC
Electrical.advanceParkedBatteryTemperature(lab, 1, 40, 40)
close(labSpec.batteryTempC, 40 + (labStart - 40) * math.exp(-1 / tauSeconds),
    "parked exchange also follows the explicit Lab ambient gradually")

local removed, removedSpec = makeBattery(30)
removedSpec.batteryTempC = nil
removedSpec.consumables.battery.installed = false
Electrical.advanceParkedBatteryTemperature(removed, tauSeconds, -20, -20)
assert(removedSpec.batteryTempC == nil and removed.dirtyCount == 0, "removed batteries cannot be recreated")

environment.currentDay = nil
local fallback, fallbackSpec = makeBattery(20)
Electrical.updateBatteryTemperatureC(fallback, activeTau, -20, -20, 0, 1, 1)
close(fallbackSpec.batteryTempC, -20 + 40 * math.exp(-1), "a missing mission clock retains the real-time fallback")

print("ADS_ParkedBatteryThermalTest: OK")

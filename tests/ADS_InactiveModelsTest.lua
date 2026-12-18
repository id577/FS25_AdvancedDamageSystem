-- Production passive models: late engine/light changes cannot rewrite parked time.
local assertions = 0
local function equal(actual, expected, message)
    assertions = assertions + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function near(actual, expected, tolerance, message)
    assertions = assertions + 1
    assert(math.abs(actual - expected) <= tolerance, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
AdvancedDamageSystem = {
    isFiniteNumber = function(value)
        return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
    end,
    getVehicleCapability = function() return false end,
    getIsElectricVehicle = function() return false end,
    hasCVTTransmission = function() return false end,
    hasCVTAddon = function() return false end,
    TRANSMISSION_TYPES = {MANUAL = "manual", VARIABLE = "variable", CVT = "variable"}
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Factors.lua")
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/core/ADS_Thermal.lua")
dofile("scripts/core/ADS_Electrical.lua")
dofile("scripts/core/ADS_VehicleProfile.lua")
ADS_VehicleProfile.getTransmissionType = function() return "manual" end
ADS_VehiclePerformance = {
    ConditionRegistry = {}, CONDITION_KINDS = {COMPONENT = "component"},
    beginEffectUpdateBatch = function() end, endEffectUpdateBatch = function() end,
    resolveEffectForComponent = function() return 1 end,
    resolveEffect = function() return nil end,
    getEffectRuntime = function() return nil end,
    didCrossEffectThreshold = function() return false end,
    didResolvedEffectBucketChange = function() return false end,
    markDirty = function() end, raiseDirty = function() end
}
dofile("scripts/core/ADS_Components.lua")
g_currentMission = {time = 0, missionInfo = {timeScale = 1}, environment = {weather = {forecast = {
    getCurrentWeather = function() return {temperature = 20} end
}}}}
g_sleepManager = {isSleeping = false}
ADS_Config.DEBUG = true
local motor = {maxRpm = 2000, peakMotorTorque = 1, motorExternalTorque = 0,
    getLastModulatedMotorRpm = function() return 2000 end}
local function makeVehicle(started, temperature)
    local vehicle = {isServer = true, started = started == true,
        spec_AdvancedDamageSystem = {
            reliability = 1, isUnderRoof = false, componentSimulationTime = 1,
            adsDirtyFlag_components = 4, activeBreakdowns = {},
            components = {injectorSet = {resource = 0.9, stress = 0.1, lastStressTime = 0}},
            batteryCapacityAh = 150, batterySoc = 0.8, batteryTempC = 20, extraCurrentPeak = 0,
            consumables = {battery = {installed = true, health = 0.9, tier = "ORIGINAL"},
                coolant = {level = 1, quality = 1, tier = "ORIGINAL"}},
            chassisVibState = {smoothed = started and 1 or 0, fieldMultiplier = 2},
            dynamicMotorLoad = started and 1 or 0, year = 2025
        },
        getIsADSExcluded = function() return false end,
        getIsMotorStarted = function(self) return self.started end,
        getMotor = function() return motor end,
        getMotorRpmPercentage = function() return 1 end,
        getMotorLoadPercentage = function() return 1 end,
        getLastSpeed = function(self) return self.started and 20 or 0 end,
        getLightsTypesMask = function(self) return self.started and 7 or 0 end,
        hasBreakdown = function() return false end,
        raiseDirtyFlags = function() end
    }
    vehicle.spec_lights = {maxLightStateMask = 7}
    ADS_Thermal.initializeState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.engineTemperature, spec.rawEngineTemperature = temperature or 100, temperature or 100
    spec.transmissionTemperature, spec.rawTransmissionTemperature = temperature or 100, temperature or 100
    vehicle.updateEngineThermalModel = ADS_Thermal.updateEngineThermalModel
    vehicle.updateTransmissionThermalModel = ADS_Thermal.updateTransmissionThermalModel
    return vehicle
end

-- Newly queued actions survive a passive frame, then remain available to components.
local vehicle = makeVehicle(true)
local spec = vehicle.spec_AdvancedDamageSystem
spec.factorRuntime = {pendingEvents = {starterAttempt = 1}, pendingEventImpacts = {
    ptoEngagementShock = {count = 1, intensity = 0.8}
}}
ADS_Factors.update(vehicle, 1750, true)
equal(ADS_Factors.getEventCount(vehicle, "starterAttempt"), 0, "passive frame does not replay a new starter event")
equal(spec.factorRuntime.pendingEvents.starterAttempt, 1, "starter event remains queued")
equal(spec.factorRuntime.pendingEventImpacts.ptoEngagementShock.count, 1, "PTO event remains queued")
equal(ADS_Factors.get(vehicle, "engineLoad"), 0, "passive load stays zero after engine starts")

-- Rest must recover the real overload/start timers at the original rates,
-- even if the activating action has already changed the live input/load state.
local timerFields = {"crankingTimer", "pullOverloadTimer"}
local baselineTimers, parkedTimers = makeVehicle(false), makeVehicle(true)
baselineTimers.spec_AdvancedDamageSystem.factorRuntime = {crankingTimer = 14, pullOverloadTimer = 60}
parkedTimers.spec_AdvancedDamageSystem.factorRuntime = {crankingTimer = 14, pullOverloadTimer = 60,
    pendingEvents = {starterAttempt = 1}, pendingEventImpacts = {ptoEngagementShock = {count = 1, intensity = 0.8}}}
parkedTimers.spec_AdvancedDamageSystem.isCranking = true
parkedTimers.spec_AdvancedDamageSystem.isImplementOperating = true
ADS_Factors.update(parkedTimers, 2000, true)
for _ = 1, 8 do ADS_Factors.update(baselineTimers, 250) end
for _, field in ipairs(timerFields) do
    near(parkedTimers.spec_AdvancedDamageSystem.factorRuntime[field],
        baselineTimers.spec_AdvancedDamageSystem.factorRuntime[field], 1e-10, field .. " recovers over a passive step")
end
for _ = 1, 1799 do ADS_Factors.update(parkedTimers, 2000, true) end
for _ = 1, 14392 do ADS_Factors.update(baselineTimers, 250) end
for _, field in ipairs(timerFields) do
    equal(parkedTimers.spec_AdvancedDamageSystem.factorRuntime[field], 0, field .. " fully recovers after an hour")
    equal(baselineTimers.spec_AdvancedDamageSystem.factorRuntime[field], 0, field .. " agrees with original recovery")
end
equal(parkedTimers.spec_AdvancedDamageSystem.factorRuntime.pendingEvents.starterAttempt, 1,
    "cooldown does not consume a newly queued start")
equal(parkedTimers.spec_AdvancedDamageSystem.factorRuntime.pendingEventImpacts.ptoEngagementShock.count, 1,
    "cooldown does not consume a newly queued PTO impact")

-- A single long active frame must agree with the former nominal thermal steps.
for _, duration in ipairs({1000, 5000, 15000, 60000}) do
    local stalled, nominal = makeVehicle(true, 88), makeVehicle(true, 88)
    ADS_Thermal.updateThermalSystems(stalled, duration)
    for _ = 1, duration / 250 do ADS_Thermal.updateThermalSystems(nominal, 250) end
    for _, field in ipairs({"rawEngineTemperature", "rawTransmissionTemperature", "thermostatState"}) do
        near(stalled.spec_AdvancedDamageSystem[field], nominal.spec_AdvancedDamageSystem[field], 1e-10,
            field .. " stable after a " .. duration .. " ms stall")
    end
end

-- Actual component rules see running engine now, but old time must stay passive.
local stopped = makeVehicle(false)
local lateWake = makeVehicle(true)
ADS_Components.update(stopped, 2000)
ADS_Components.update(lateWake, 2000, {inactive = true, isUnderRoof = false})
near(lateWake.spec_AdvancedDamageSystem.components.injectorSet.resource,
    stopped.spec_AdvancedDamageSystem.components.injectorSet.resource, 1e-12, "same passive component wear after late wake")
near(lateWake.spec_AdvancedDamageSystem.components.injectorSet.stress,
    stopped.spec_AdvancedDamageSystem.components.injectorSet.stress, 1e-12, "same passive stress recovery")
equal(lateWake.spec_AdvancedDamageSystem.componentDebug.injectorSet.isActive, false, "late wake cannot engage component retroactively")
local sheltered = makeVehicle(true)
ADS_Components.update(sheltered, 2000, {inactive = true, isUnderRoof = true})
near(sheltered.spec_AdvancedDamageSystem.components.injectorSet.resource, 0.9, 1e-12, "old roof state prevents outdoor ageing")
local recovery = makeVehicle(false)
ADS_Config.COMPONENTS.STRESS_RECOVERY_RATE = 0.1
recovery.spec_AdvancedDamageSystem.components.injectorSet.lastStressTime = 1 - 4 / 3600
ADS_Components.update(recovery, 2000, {inactive = true, isUnderRoof = true})
near(recovery.spec_AdvancedDamageSystem.components.injectorSet.stress,
    0.1 - ADS_Config.COMPONENTS.STRESS_RECOVERY_RATE / ADS_Config.COMPONENTS.VEHICLE_LIFESPAN / 3600,
    1e-12, "only the second parked second is past the five-second recovery delay")

-- Ordinary discharge and battery ageing match despite new engine, lights or cranking.
stopped, lateWake = makeVehicle(false), makeVehicle(true)
lateWake.spec_AdvancedDamageSystem.isCranking = true
lateWake.spec_AdvancedDamageSystem.externalPowerConnection = {kind = "mobileCharger", object = {}}
math.random = function() return 0.5 end
ADS_Electrical.updateBatteryChargingModel(stopped, 2000)
ADS_Electrical.updateBatteryChargingModel(lateWake, 2000, true)
near(lateWake.spec_AdvancedDamageSystem.batteryChargeAh, stopped.spec_AdvancedDamageSystem.batteryChargeAh,
    1e-12, "old time uses parked discharge rather than new loads/source")
near(lateWake.spec_AdvancedDamageSystem.batteryTempC, stopped.spec_AdvancedDamageSystem.batteryTempC,
    1e-12, "battery heating stays passive")
near(lateWake.spec_AdvancedDamageSystem.iAltAvail, 0, 1e-12, "old interval receives no alternator current")
equal(lateWake.spec_AdvancedDamageSystem.debugData.battery.termIsCranking, 0, "old interval receives no starter current")
ADS_Consumables.updateBatteryConsumable(stopped, 2000)
ADS_Consumables.updateBatteryConsumable(lateWake, 2000, true)
near(lateWake.spec_AdvancedDamageSystem.consumables.battery.health,
    stopped.spec_AdvancedDamageSystem.consumables.battery.health, 1e-12, "old battery ageing excludes new engine/vibration")

-- Full old elapsed time is retained at coarse cadence.
local coarse, fine = makeVehicle(false), makeVehicle(false)
for _ = 1, 60 do ADS_Electrical.updateBatteryChargingModel(coarse, 2000) end
for _ = 1, 480 do ADS_Electrical.updateBatteryChargingModel(fine, 250) end
near(coarse.spec_AdvancedDamageSystem.batteryChargeAh, fine.spec_AdvancedDamageSystem.batteryChargeAh,
    0.00001, "two-minute battery discharge preserves elapsed time")

-- The mains thermostat follows mission minutes, including the final fraction
-- before unplugging. Sleep resets unheated nodes only.
do
    local env = g_currentMission.environment
    env.currentDay, env.dayTime = 3, 23 * 3600000 + 55 * 60000
    local oldFlush = AdvancedDamageSystem.flushInactiveSimulation
    local flushes = 0
    AdvancedDamageSystem.flushInactiveSimulation = function(_, keepSlow)
        assert(keepSlow)
        flushes = flushes + 1
    end
    local tractor, outlet = makeVehicle(false, -10), {}
    local s = tractor.spec_AdvancedDamageSystem
    s.testLabThermalOverrides = {ambient = -10}
    equal(ADS_Thermal.connectEngineBlockHeater(tractor, outlet), false, "requires workshop heater")
    tractor.hasBreakdown = function(_, key) return key == "ENGINE_BLOCK_HEATER" end
    tractor.isServer = false
    equal(ADS_Thermal.connectEngineBlockHeater(tractor, outlet), false, "clients cannot energize heater")
    tractor.isServer = true
    equal(ADS_Thermal.connectEngineBlockHeater(tractor, outlet), true, "connect parked heater")
    equal(ADS_Thermal.connectEngineBlockHeater(tractor, {}), false, "single source")
    equal(ADS_Thermal.disconnectEngineBlockHeater(tractor, {}), false, "source ownership")
    ADS_Thermal.updateThermalSystems(tractor, 2000, true)
    near(s.rawEngineTemperature, -10, 1e-8, "no retroactive heat or heat while clock is paused")
    env.currentDay, env.dayTime = 4, 10 * 60000
    ADS_Thermal.updateThermalSystems(tractor, 2000, true)
    near(s.rawEngineTemperature, 5, 1e-8, "cold penalty gone after 15 game minutes across midnight")
    near(s.rawTransmissionTemperature, -10, 1e-8, "gearbox stays cold")
    near(s.batterySoc, 0.8, 1e-8, "no battery load")
    s.testLabFrozenTemperatures = {rawEngineTemperature = true}
    env.dayTime = env.dayTime + 600000
    ADS_Thermal.updateThermalSystems(tractor, 250)
    s.testLabFrozenTemperatures = nil
    near(s.rawEngineTemperature, 5, 1e-8, "test lab freeze")
    env.dayTime = env.dayTime + 30000
    equal(ADS_Thermal.disconnectEngineBlockHeater(tractor, outlet), true, "unplug")
    near(s.rawEngineTemperature, 5.5, 1e-8, "only new time applied up to unplug")
    equal(flushes, 2, "settle exactly on both connection edges")
    ADS_Thermal.updateThermalSystems(tractor, 2000, true)
    equal(s.rawEngineTemperature < 5.5, true, "normal cooling resumes")
    s.rawEngineTemperature, s.engineTemperature = 75, 75
    assert(ADS_Thermal.connectEngineBlockHeater(tractor, outlet))
    ADS_Thermal.updateThermalSystems(tractor, 2000, true)
    equal(s.rawEngineTemperature > 74 and s.rawEngineTemperature < 75, true, "no abrupt cooling to target")
    g_sleepManager.isSleeping = true
    env.dayTime = env.dayTime + 7 * 3600000
    ADS_Thermal.updateThermalSystems(tractor, 2000, true)
    near(s.rawEngineTemperature, 40, 1e-8, "a hot parked engine cools to the thermostat overnight")
    s.rawEngineTemperature, s.engineTemperature = -10, -10
    env.dayTime = env.dayTime + 20 * 60000
    ADS_Thermal.updateThermalSystems(tractor, 2000, true)
    near(s.rawEngineTemperature, 10, 1e-8, "short sleep heats partway")
    env.dayTime = env.dayTime + 7 * 3600000
    ADS_Thermal.updateThermalSystems(tractor, 2000, true)
    g_sleepManager.isSleeping = false
    near(s.engineTemperature, 40, 1e-8, "overnight target")
    for i = 1, 120 do
        env.dayTime = env.dayTime + 250
        ADS_Thermal.updateThermalSystems(tractor, 250)
    end
    near(s.rawEngineTemperature, 40, 1e-8, "thermostat holds between starts")
    tractor.started = true
    ADS_Thermal.updateThermalSystems(tractor, 250)
    equal(ADS_Thermal.getEngineBlockHeaterSource(tractor), nil, "releases on start")
    equal(ADS_Thermal.connectEngineBlockHeater(tractor, outlet), false, "no connection while running")
    env.currentDay, env.dayTime = nil, nil
    AdvancedDamageSystem.flushInactiveSimulation = oldFlush
end

-- Thermal rates explicitly stay stopped even when native state already changed.
stopped, lateWake = makeVehicle(false), makeVehicle(true)
ADS_Thermal.updateThermalSystems(stopped, 2000)
ADS_Thermal.updateThermalSystems(lateWake, 2000, true)
near(lateWake.spec_AdvancedDamageSystem.rawEngineTemperature, stopped.spec_AdvancedDamageSystem.rawEngineTemperature,
    1e-12, "late wake does not heat old engine interval")
near(lateWake.spec_AdvancedDamageSystem.rawTransmissionTemperature, stopped.spec_AdvancedDamageSystem.rawTransmissionTemperature,
    1e-12, "late wake does not heat old transmission interval")
AdvancedDamageSystem.hasCVTTransmission = function() return true end
AdvancedDamageSystem.hasCVTAddon = function() return true end
local addon = makeVehicle(true)
addon.spec_motorized = {motorTemperature = {value = 160}}
ADS_Thermal.updateThermalSystems(addon, 2000, true)
near(addon.spec_AdvancedDamageSystem.rawTransmissionTemperature, addon.spec_AdvancedDamageSystem.rawEngineTemperature,
    1e-12, "parked CVTaddon retains its engine-temperature proxy without native heating")
AdvancedDamageSystem.hasCVTTransmission = function() return false end
AdvancedDamageSystem.hasCVTAddon = function() return false end
for _, temperature in ipairs({20, 80, 85, 100, 150}) do
    coarse, fine = makeVehicle(false, temperature), makeVehicle(false, temperature)
    local function cool(object, dt)
        ADS_Thermal.updateThermalSystems(object, dt, true)
        object.spec_AdvancedDamageSystem.engineTemperature = object.spec_AdvancedDamageSystem.rawEngineTemperature
        object.spec_AdvancedDamageSystem.transmissionTemperature = object.spec_AdvancedDamageSystem.rawTransmissionTemperature
    end
    for _ = 1, 60 do cool(coarse, 2000) end
    for _ = 1, 480 do cool(fine, 250) end
    near(coarse.spec_AdvancedDamageSystem.rawEngineTemperature, fine.spec_AdvancedDamageSystem.rawEngineTemperature,
        0.3, "engine coarse cooling error stays below 0.3 C at " .. temperature)
    near(coarse.spec_AdvancedDamageSystem.rawTransmissionTemperature, fine.spec_AdvancedDamageSystem.rawTransmissionTemperature,
        0.03, "transmission coarse cooling error stays below 0.03 C at " .. temperature)
end

-- Every grease point still ages, with its original roof/rain/type multipliers.
WeatherType = {SUN = 0, RAIN = 1, SNOW = 2, HAIL = 3}
local greaseKeys = {"workUnitLubrication", "chassisLubrication", "loaderLubrication", "hitchLubrication"}
AdvancedDamageSystem.getVehicleCapability = function(_, key)
    return key == "workUnitLubricationEnabled" or key == "frontAxleSteeringLubricationEnabled"
        or key == "loaderEquipmentLubricationEnabled" or key == "hitchLubricationEnabled"
end
local function greaseVehicle(started, roof)
    local object = makeVehicle(started)
    object.spec_AdvancedDamageSystem.isUnderRoof = roof
    for _, key in ipairs(greaseKeys) do
        object.spec_AdvancedDamageSystem.consumables[key] = {level = 1, tier = "ORIGINAL"}
    end
    object.updateWorkUnitLubrication = ADS_Consumables.updateWorkUnitLubrication
    object.updateChassisLubrication = ADS_Consumables.updateChassisLubrication
    object.updateLoaderLubrication = ADS_Consumables.updateLoaderLubrication
    object.updateHitchLubrication = ADS_Consumables.updateHitchLubrication
    return object
end
for _, roof in ipairs({false, true}) do
    stopped, lateWake = greaseVehicle(false, roof), greaseVehicle(true, not roof)
    ADS_Main = {currentWeather = WeatherType.SUN}
    ADS_Consumables.updateLubricationPoints(stopped, 2000)
    for _, key in ipairs(greaseKeys) do
        near(stopped.spec_AdvancedDamageSystem.consumables[key].level, 1, 1e-12,
            key .. " does not age without elapsed calendar time")
    end

    local parked = {parkedMonths = 1, isUnderRoof = roof, weather = WeatherType.RAIN}
    ADS_Consumables.updateLubricationPoints(stopped, 2000, parked)
    parked.inactive = true
    ADS_Consumables.updateLubricationPoints(lateWake, 2000, parked)
    for _, key in ipairs(greaseKeys) do
        local loss = roof and 0.04 or (key == "chassisLubrication" and 0.12 or 0.216)
        near(stopped.spec_AdvancedDamageSystem.consumables[key].level, 1 - loss, 1e-12,
            key .. " follows the monthly roof and ORIGINAL water resistance rates")
        near(lateWake.spec_AdvancedDamageSystem.consumables[key].level, 1 - loss, 1e-12,
            key .. " uses the parked snapshot after wake-up")
    end
end

for _, example in ipairs({{"LIZARD", 0.36}, {"PREMIUM", 0.336}}) do
    local object = greaseVehicle(false, false)
    object.spec_AdvancedDamageSystem.consumables.hitchLubrication.tier = example[1]
    ADS_Consumables.updateLubricationPoints(object, 2000, {parkedMonths = 1, weather = WeatherType.RAIN})
    near(object.spec_AdvancedDamageSystem.consumables.hitchLubrication.level, 1 - example[2], 1e-12,
        example[1] .. " scales only the rain increase")
end
do
    local originalGetTransmissionType = ADS_VehicleProfile.getTransmissionType
    ADS_VehicleProfile.getTransmissionType = function(object) return object.testTransmissionType end
    local currentBoost = ADS_Config.THERMAL.WARMING_BOOST_POWER
    local warmupVehicle = makeVehicle(true, 12)
    local warmupSpec = warmupVehicle.spec_AdvancedDamageSystem
    warmupVehicle.getLastSpeed = function(self) return self.testSpeed or 0 end
    local function gearboxHeat(kind, temperature, load, speed, family)
        warmupVehicle.testTransmissionType, warmupVehicle.testSpeed = kind, speed
        warmupSpec.vehicleProfile = {fluidCapacityCalculation = {family = family}}
        warmupSpec.rawTransmissionTemperature = temperature
        local debugData = ADS_Thermal.updateTransmissionThermalModel(
            warmupVehicle, 0, warmupSpec, true, load, 0, 12, 0, kind == "variable"
        )
        return debugData.transmissionHeat
    end

    for _, row in ipairs({
        {"manual", 0.13, 0.085}, {"manual_powershift", 0.18, 0.115},
        {"powershift", 0.22, 0.15}, {"automatic", 0.23, 0.15},
        {"variable", 0.27, 0.18}, {"unknown", 0.15, 0.09},
        {"variable", 0.24, 0.16, "skidSteer"}
    }) do
        near(gearboxHeat(row[1], 12, 0.05, 0, row[4]), row[2], 0.000001, "cold idle " .. row[1])
        near(gearboxHeat(row[1], 60, 0.05, 0, row[4]), row[3], 0.000001, "warm idle " .. row[1])
    end
    near(gearboxHeat("variable", 45, 0.05, 0, "skidSteer"), 0.20, 0.000001, "idle heat tapers in warm oil")
    near(gearboxHeat("variable", 12, 0.35, 0), 0.795, 0.000001, "working heat at standstill")
    near(gearboxHeat("variable", 12, 0.05, 8), 0.54, 0.000001, "unloaded road travel keeps working heat")
    near(gearboxHeat("variable", 12, 0.05, 4), 0.405, 0.000001, "idle heat fades at low speed")
    ADS_Config.THERMAL.WARMING_BOOST_POWER = 1
    near(gearboxHeat("variable", 12, 0.05, 0, "skidSteer"), 0.16, 0.000001, "warm-up can be disabled at idle")
    ADS_Config.THERMAL.WARMING_BOOST_POWER = currentBoost
    ADS_VehicleProfile.getTransmissionType = originalGetTransmissionType
end

print(string.format("ADS_InactiveModelsTest: PASS (%d assertions)", assertions))

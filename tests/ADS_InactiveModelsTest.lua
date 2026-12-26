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

-- A parked frame must keep every zero (including compatibility aliases)
-- without sharing writable data or filtering the registry for each vehicle.
do
    local function checkParkedFrames(make, update)
        local first, second = make(), make()
        ADS_Factors.initializeState(first)
        local initial = ADS_Factors.getFrame(first).values
        local previous = update(first, 2000, true)
        local originalIpairs, scans = ipairs, 0
        ipairs = function(list)
            if list == ADS_Factors.DEFINITIONS then scans = scans + 1 end
            return originalIpairs(list)
        end
        local other = update(second, 750, true)
        local current = update(first, 3250, true)
        ipairs = originalIpairs
        equal(scans, 0, "repeated parked frames skip the full factor registry")
        equal(current.generation, previous.generation + 1, "parked frame advances exactly once")
        equal(current.dt, 3250, "parked frame retains elapsed time")
        for _, frame in ipairs({previous, other, current}) do
            for id in pairs(initial) do equal(frame.values[id], 0, "missing parked factor " .. id) end
            for id in pairs(frame.values) do equal(initial[id], 0, "unexpected parked factor " .. id) end
        end
        for _, key in ipairs({"values", "diagnostics", "events", "eventImpacts"}) do
            assert(current[key] ~= previous[key] and current[key] ~= other[key], "shared parked " .. key)
        end
    end
    checkParkedFrames(makeVehicle, ADS_Factors.update)
    local function makeTool()
        return {isServer = true, spec_AdvancedDamageSystemImplement = {implementCapabilities = {}}}
    end
    checkParkedFrames(makeTool, ADS_Factors.updateImplement)
    local tool = makeTool()
    local definitions = ADS_Factors.DEFINITIONS
    table.insert(definitions, {id = "extraToolFactor", domain = "implement"})
    equal(ADS_Factors.updateImplement(tool, 2000, true).values.extraToolFactor, 0, "added factor included")
    table.remove(definitions)
    equal(ADS_Factors.updateImplement(tool, 2000, true).values.extraToolFactor, nil, "removed factor forgotten")
    ADS_Factors.DEFINITIONS = {{id = "firstRegistry", domain = "implement"}}
    equal(ADS_Factors.updateImplement(tool, 2000, true).values.firstRegistry, 0, "new registry included")
    ADS_Factors.DEFINITIONS = {{id = "sameLength", domain = "implement"}}
    equal(ADS_Factors.updateImplement(tool, 2000, true).values.sameLength, 0, "same-size registry replaced")
    ADS_Factors.DEFINITIONS = definitions

    local caps = tool.spec_AdvancedDamageSystemImplement.implementCapabilities
    caps.isTractorFrontLoader = true
    equal(ADS_Factors.updateImplement(tool, 2000, true).values.ptoEngagementShock, nil, "loader without PTO")
    caps.hasPtoInput = true
    equal(ADS_Factors.updateImplement(tool, 2000, true).values.ptoEngagementShock, 0, "loader acquired PTO")
    caps.hasPtoInput = false
    equal(ADS_Factors.updateImplement(tool, 2000, true).values.ptoEngagementShock, nil, "loader lost PTO")
end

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
    local originalSpeed = ADS_Config.THERMAL.PARKED_SPEED
    ADS_Config.THERMAL.PARKED_SPEED = 2 -- block heater must still add one degree per game minute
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
    near(s.rawEngineTemperature, 5.5, 1e-8, "paused game clock after unplug")
    env.dayTime = env.dayTime + 2000
    ADS_Thermal.updateThermalSystems(tractor, 2000, true)
    equal(s.rawEngineTemperature < 5.5, true, "normal cooling resumes")
    s.rawEngineTemperature, s.engineTemperature = 75, 75
    assert(ADS_Thermal.connectEngineBlockHeater(tractor, outlet))
    env.dayTime = env.dayTime + 2000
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
    ADS_Config.THERMAL.PARKED_SPEED = originalSpeed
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
ADS_Thermal.updateThermalSystems(addon, 100, false)
near(addon.spec_AdvancedDamageSystem.rawTransmissionTemperature, 160, 1e-12, "active CVT proxy reads the native sensor")
addon.spec_motorized.motorTemperature = nil
ADS_Thermal.updateThermalSystems(addon, 100, false)
near(addon.spec_AdvancedDamageSystem.rawTransmissionTemperature, addon.spec_AdvancedDamageSystem.rawEngineTemperature,
    1e-12, "CVT proxy falls back to the engine when the native sensor is missing")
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

-- Diagnostic room exposure settles against air on the virtual clock only,
-- and ordinary thermal, battery and fuel updates keep using the exposed nodes.
do
    dofile("scripts/core/ADS_VehicleState.lua")
    local oldSanitizeNumber = AdvancedDamageSystem.sanitizeNumber
    AdvancedDamageSystem.sanitizeNumber = function(value, fallback, minimum, maximum)
        if not AdvancedDamageSystem.isFiniteNumber(value) then value = fallback end
        if minimum ~= nil then value = math.max(value, minimum) end
        if maximum ~= nil then value = math.min(value, maximum) end
        return value
    end
    local oldMissionDynamicInfo = g_currentMission.missionDynamicInfo
    g_currentMission.missionDynamicInfo = {isMultiplayer = false}
    local oldFillType = FillType
    FillType = {DIESEL = 1}
    local oldHydraulic = ADS_Hydraulic
    ADS_Hydraulic = {hasSeparateCircuit = function(object) return object.testHasSeparateOil == true end}

    local temperatureFields = {
        "rawEngineTemperature", "engineTemperature", "rawTransmissionTemperature",
        "transmissionTemperature", "rawHydraulicOilTemperature", "hydraulicOilTemperature", "batteryTempC"
    }
    local function makeRoomVehicle(temperature)
        local object = makeVehicle(false, temperature)
        local s = object.spec_AdvancedDamageSystem
        object.testHasSeparateOil = true
        s.rawHydraulicOilTemperature, s.hydraulicOilTemperature = temperature, temperature
        s.components.alternator = {resource = 1, stress = 0}
        s.batteryTempC = temperature
        s.fuelState = {level = 0.6, currentUsageRatio = 0, smoothedUsageRatio = 0, temperature = temperature}
        object.spec_motorized = {consumers = {{fillType = FillType.DIESEL, fillUnitIndex = 1, usage = 0.002}}}
        object.getFillUnitFillLevel = function() return 60 end
        object.getFillUnitCapacity = function() return 100 end
        object.isUnderRoof = function() return true end
        return object, s
    end

    local function runFuelSnapshot(object, s)
        -- Trigger the 500 ms group only. There are no attachments, wheels or work equipment.
        local period = ADS_Config.VEHICLE_STATE.UPDATE_DELAY_THREE
        s.updateVehicleStateTimerOne, s.updateVehicleStateTimerTwo = -period, -period
        s.updateVehicleStateTimerThree = 0
        ADS_VehicleState.updateVehicleStateSnapshot(object, period)
    end

    local cold, coldSpec = makeRoomVehicle(-73)
    local warm, warmSpec = makeRoomVehicle(28)
    local forecast = g_currentMission.environment.weather.forecast
    local oldGetCurrentWeather = forecast.getCurrentWeather
    forecast.getCurrentWeather = function() return {temperature = -73} end
    ADS_Thermal.updateRoomExposure(cold, -2, 100000)
    forecast.getCurrentWeather = function() return {temperature = 28} end
    ADS_Thermal.updateRoomExposure(warm, -2, 100000)
    forecast.getCurrentWeather = oldGetCurrentWeather
    for _, field in ipairs(temperatureFields) do
        equal(coldSpec[field], -73, "first room sample preserves cold " .. field)
        equal(warmSpec[field], 28, "first room sample preserves warm " .. field)
    end
    ADS_Thermal.updateRoomExposure(cold, -2, 100030)
    ADS_Thermal.updateRoomExposure(warm, -2, 100030)
    local coldTemperatures, warmTemperatures = {}, {}
    for _, field in ipairs(temperatureFields) do
        local colder, warmer = coldSpec[field], warmSpec[field]
        equal(colder > -73 and colder < -2, true, "cold " .. field .. " warms gradually toward the air")
        equal(warmer < 28 and warmer > -2, true, "warm " .. field .. " cools gradually toward the air")
        coldTemperatures[field], warmTemperatures[field] = colder, warmer
    end
    local coldFuel, warmFuel = coldSpec.fuelState.temperature, warmSpec.fuelState.temperature
    equal(coldFuel > -73 and coldFuel < -2, true, "cold diesel warms gradually toward the air")
    equal(warmFuel < 28 and warmFuel > -2, true,
        "warm diesel cools gradually toward the air")

    local function runParkedUpdates(object, s, temperatures, fuel, sleeping)
        ADS_Thermal.updateRoomExposure(object, -2, 100030)
        ADS_Thermal.updateThermalSystems(object, 2000, true)
        ADS_Thermal.getSmoothedTemperature(object, 2000)
        ADS_Electrical.updateBatteryChargingModel(object, 2000, true)
        runFuelSnapshot(object, s)
        for _, field in ipairs(temperatureFields) do
            near(s[field], temperatures[field], 1e-10,
                "ordinary parked update cannot advance " .. field .. " with sleep " .. tostring(sleeping))
        end
        near(s.fuelState.temperature, fuel, 1e-10, "fuel snapshot retains parked room temperature")
        near(s.fuelState.level, 0.6, 1e-10, "fuel snapshot still reads the diesel tank")
    end
    for _, sleeping in ipairs({false, true}) do
        g_sleepManager.isSleeping = sleeping
        runParkedUpdates(cold, coldSpec, coldTemperatures, coldFuel, sleeping)
        runParkedUpdates(warm, warmSpec, warmTemperatures, warmFuel, sleeping)
    end
    g_sleepManager.isSleeping = false

    local saved = {}
    local xmlFile = {setValue = function(_, key, value) saved[key] = value end}
    ADS_Thermal.saveState(cold, xmlFile, "thermal")
    ADS_Electrical.saveState(cold, xmlFile, "electrical")
    for _, field in ipairs({"engineTemperature", "transmissionTemperature", "hydraulicOilTemperature"}) do
        equal(saved["thermal#" .. field], -73, "save keeps the pre-test " .. field)
    end
    equal(saved["electrical#batteryTempC"], -73, "save keeps the pre-test battery temperature")

    ADS_Thermal.clearRoomExposure(cold)
    for _, field in ipairs(temperatureFields) do
        equal(coldSpec[field], -73, "clearing room exposure restores " .. field)
    end
    equal(coldSpec.fuelState.temperature, -73, "clearing exposure restores the original parked fuel reading")
    equal(ADS_Thermal.getEnvironmentTemperature(cold), 20, "clearing exposure restores the weather")

    warmSpec.testLabThermalOverrides = {ambient = -12}
    warmSpec.testLabFrozenTemperatures = {rawEngineTemperature = true}
    warmSpec.consumables.battery.installed = false
    ADS_Electrical.updateBatteryChargingModel(warm, 2000, true)
    equal(warmSpec.batteryTempC, nil, "the probe cannot keep a removed battery alive")
    warmSpec.consumables.battery.installed, warmSpec.batteryTempC = true, 12
    local frozenEngine = warmSpec.rawEngineTemperature
    ADS_Thermal.updateRoomExposure(warm, -2, 100060)
    ADS_Thermal.updateThermalSystems(warm, 2000, true)
    equal(ADS_Thermal.getEnvironmentTemperature(warm), -12, "explicit laboratory ambient takes precedence")
    near(warmSpec.rawEngineTemperature, frozenEngine, 1e-10, "room exchange honors the explicit engine freeze")
    ADS_Thermal.clearRoomExposure(warm)
    equal(warmSpec.batteryTempC, 12, "restore the replacement battery's own initial temperature")
    equal(warmSpec.testLabFrozenTemperatures, nil, "a test freeze cannot pin the restored engine temperature")

    local hot, hotSpec = makeRoomVehicle(110)
    local split, splitSpec = makeRoomVehicle(110)
    hotSpec.testLabFrozenTemperatures = {rawTransmissionTemperature = true}
    ADS_Thermal.updateRoomExposure(hot, -2, 0)
    ADS_Thermal.updateRoomExposure(split, -2, 0)
    hotSpec.testLabFrozenTemperatures.rawTransmissionTemperature = nil
    for i = 1, 120 do ADS_Thermal.updateRoomExposure(split, -2, i) end
    ADS_Thermal.updateRoomExposure(hot, -2, 120)
    near(hotSpec.rawEngineTemperature, -2 + 112 * math.exp(-120 / (3.2 * 3600)), 1e-9,
        "hot and cold engines use the same parked inertia")
    near(hotSpec.rawEngineTemperature, splitSpec.rawEngineTemperature, 1e-9, "probe time is applied once")
    ADS_Thermal.clearRoomExposure(hot)
    equal(hotSpec.testLabFrozenTemperatures.rawTransmissionTemperature, true, "restore a pre-existing freeze")
    ADS_Thermal.clearRoomExposure(split)

    local running, runningSpec = makeRoomVehicle(-2)
    running.testHasSeparateOil = false
    ADS_Thermal.updateRoomExposure(running, -2, 0)
    running.started = true
    runningSpec.dynamicMotorLoad = 1
    ADS_Thermal.updateRoomExposure(running, 12, 8 * 3600)
    near(runningSpec.batteryTempC, -2, 1e-8, "running battery ignores virtual hours")
    near(runningSpec.fuelState.temperature, -2, 1e-8, "running fuel ignores virtual hours")
    ADS_Thermal.updateThermalSystems(running, 2000)
    equal(runningSpec.fuelState.temperature > -2 and runningSpec.fuelState.temperature < -1.9, true,
        "running tank still exchanges heat in real seconds")
    equal(runningSpec.rawEngineTemperature > -2 and runningSpec.rawEngineTemperature < 20, true,
        "running engine heats without jumping to the outdoor temperature")

    ADS_Thermal.clearRoomExposure(running)

    -- Room and street use identical elapsed mission time, even at different scales.
    local function climateStep(object)
        ADS_Thermal.updateThermalSystems(object, 2000, true)
        ADS_Electrical.updateBatteryChargingModel(object, 2000, true)
    end
    local parked, parkedSpec = makeRoomVehicle(-20)
    local street, streetSpec = makeRoomVehicle(-20)
    local previousScale = g_currentMission.missionInfo.timeScale
    local env = g_currentMission.environment
    env.currentMonotonicDay, env.dayTime = 3, 0
    forecast.getCurrentWeather = function() return {temperature = -30} end
    parkedSpec.heatedRoom = {temperature = 10}
    g_currentMission.missionInfo.timeScale = 120
    ADS_Thermal.resetParkedClock(parked)
    env.dayTime = 240000
    climateStep(parked)
    g_currentMission.missionInfo.timeScale = 1
    forecast.getCurrentWeather = function() return {temperature = 10} end
    ADS_Thermal.resetParkedClock(street)
    env.dayTime = env.dayTime + 240000
    climateStep(street)
    ADS_Thermal.getSmoothedTemperature(street, 2000)
    for _, field in ipairs(temperatureFields) do
        equal(parkedSpec[field] > -20 and parkedSpec[field] < 10, true, field .. " warms gradually in a live room")
        near(parkedSpec[field], streetSpec[field], 1e-10, field .. " uses the same inertia outdoors")
    end
    equal(parkedSpec.fuelState.temperature > -20 and parkedSpec.fuelState.temperature < 10, true, "live fuel inertia")
    near(parkedSpec.fuelState.temperature, streetSpec.fuelState.temperature, 1e-10, "same fuel clock outdoors")
    parkedSpec.heatedRoom = nil
    forecast.getCurrentWeather = function() return {temperature = -30} end
    ADS_Thermal.resetParkedClock(parked)
    env.dayTime = env.dayTime + 240000
    climateStep(parked)
    equal(parkedSpec.rawEngineTemperature < streetSpec.rawEngineTemperature and parkedSpec.rawEngineTemperature > -30,
        true, "a cold street reverses the heat flow without resetting the engine")
    local engine, engineSpec = makeRoomVehicle(80)
    engineSpec.heatedRoom = {temperature = -10}
    g_currentMission.missionInfo.timeScale = 120
    ADS_Thermal.resetParkedClock(engine)
    env.dayTime = env.dayTime + 240000
    climateStep(engine)
    near(engineSpec.rawEngineTemperature, -10 + 90 * math.exp(-240 / (3.2 * 3600)), 1e-10,
        "parked cooling uses actual elapsed game time exactly once")
    -- Identical parking from 20:00 to 04:00. Clock acceleration, sleep,
    -- time spent with ignition on and the idle scheduler must all agree.
    local function overnight(scale, ticks, sleeping, ramp)
        env.currentDay, env.currentMonotonicDay, env.dayTime = 100, 8, 20 * 3600000
        local machine, state = makeRoomVehicle(80)
        state.rawTransmissionTemperature, state.transmissionTemperature = 60, 60
        state.rawHydraulicOilTemperature, state.hydraulicOilTemperature = 50, 50
        state.batteryTempC, state.fuelState.temperature = 20, 10
        local room = {temperature = ramp and 1 or -10}
        state.heatedRoom = room
        ADS_Thermal.resetParkedClock(machine)
        g_currentMission.missionInfo.timeScale = scale
        g_sleepManager.isSleeping = sleeping
        for i = 1, ticks do
            local time = 20 + i * 8 / ticks
            env.currentMonotonicDay = 8 + math.floor(time / 24)
            env.dayTime = (time % 24) * 3600000
            env.currentDay = 300 -- season length rescaled while parked
            if ramp then room.temperature = 1 - 13 * i / ticks end
            ADS_Thermal.updateThermalSystems(machine, 28800000 / scale / ticks, i % 2 == 1)
        end
        g_sleepManager.isSleeping = false
        return machine, state
    end
    local overnightTractor, night = overnight(500, 1, true, false)
    for _, factor in ipairs({0.5, 2}) do
        ADS_Config.THERMAL.PARKED_SPEED = factor
        local _, scaled = overnight(500, 1, true, false)
        local function expected(start, tau)
            return -10 + (start + 10) * math.exp(-8 * factor / tau)
        end
        near(scaled.rawEngineTemperature, expected(80, 3.2), 1e-8, "parked speed engine")
        near(scaled.rawTransmissionTemperature, expected(60, 1.6), 1e-8, "parked speed transmission")
        near(scaled.rawHydraulicOilTemperature, expected(50, 1.2), 1e-8, "parked speed hydraulics")
        near(scaled.batteryTempC, expected(20, 5), 1e-8, "parked speed battery")
        near(scaled.fuelState.temperature, expected(10, 1.99), 1e-8, "parked speed at 60% fuel")
        near(ADS_Thermal.exchangeParked(-20, 10, 10, 7200, 3.2), 10 - 30 * math.exp(-2 * factor / 3.2),
            1e-8, "same multiplier for passive warming")
    end
    ADS_Config.THERMAL.PARKED_SPEED = 1
    local _, slowNight = overnight(1, 96, false, false)
    local _, accelerated = overnight(500, 16, false, false)
    for field, setup in pairs({
        rawEngineTemperature = {80, 3.2}, rawTransmissionTemperature = {60, 1.6},
        rawHydraulicOilTemperature = {50, 1.2}, batteryTempC = {20, 5}
    }) do
        local expected = -10 + (setup[1] + 10) * math.exp(-8 / setup[2])
        near(night[field], expected, 1e-8, "eight-hour sleep " .. field)
        near(slowNight[field], expected, 1e-8, "normal time " .. field)
        near(accelerated[field], expected, 1e-8, "x500 " .. field)
    end
    near(night.fuelState.temperature, -10 + 20 * math.exp(-8 / 1.99), 1e-8, "overnight at 60% fuel")
    near(night.engineTemperature, night.rawEngineTemperature, 1e-9, "no stale overnight saved reading")
    near(slowNight.fuelState.temperature, night.fuelState.temperature, 1e-8, "same fuel after sleep")
    local _, coldNight = overnight(500, 1, true, true)
    local _, steppedNight = overnight(1, 96, false, true)
    near(coldNight.rawEngineTemperature, -0.742127101556, 1e-8, "linear overnight weather")
    for _, field in ipairs(temperatureFields) do
        near(steppedNight[field], coldNight[field], 1e-8, "changing air " .. field)
    end
    -- Same timestamp, backwards correction and a long interval with a held node.
    local initial = night.rawEngineTemperature
    ADS_Thermal.updateThermalSystems(overnightTractor, 250, false)
    near(night.rawEngineTemperature, initial, 1e-9, "paused")
    env.dayTime = 0
    ADS_Thermal.updateThermalSystems(overnightTractor, 250, false)
    near(night.rawEngineTemperature, initial, 1e-9, "clock correction reanchors")
    night.testLabFrozenTemperatures = {rawEngineTemperature = true}
    env.dayTime = 3600000
    ADS_Thermal.flushParked(overnightTractor)
    night.testLabFrozenTemperatures = nil
    env.dayTime = 7200000
    ADS_Thermal.flushParked(overnightTractor)
    near(night.rawEngineTemperature, -10 + (initial + 10) * math.exp(-1 / 3.2), 1e-9,
        "flush before starting settles only unfrozen time")
    local shared, sharedState = makeRoomVehicle(60)
    shared.testHasSeparateOil = false
    ADS_Hydraulic.hasWorkHydraulics = function() return true end
    sharedState.heatedRoom = {temperature = -10}
    ADS_Thermal.resetParkedClock(shared)
    env.dayTime = env.dayTime + 7200000
    ADS_Thermal.updateThermalSystems(shared, 250, false)
    near(sharedState.rawTransmissionTemperature, -10 + 70 * math.exp(-2 / 2.5), 1e-8, "shared UTTO")
    equal(sharedState.rawHydraulicOilTemperature, nil, "no second UTTO integration")
    sharedState.fluidCapacities = {transmissionHydraulicOilLiters = 160}
    env.dayTime = env.dayTime + 7200000
    ADS_Thermal.updateThermalSystems(shared, 250, false)
    near(sharedState.rawTransmissionTemperature, -10 + 70 * math.exp(-2 / 2.5 - 2 / (2.5 * 1.15)),
        1e-8, "shared UTTO uses the full nominal capacity once")
    ADS_Hydraulic.hasWorkHydraulics = nil
    do
        local machine, state = makeRoomVehicle(80)
        state.heatedRoom = {temperature = -10}
        state.fluidCapacities = {motorOilLiters = 10, coolantLiters = 15,
            transmissionHydraulicOilLiters = 180, hydraulicOilLiters = 15}
        ADS_Thermal.resetParkedClock(machine)
        local function step()
            env.dayTime = env.dayTime + 3600000
            ADS_Thermal.flushParked(machine)
        end
        step()
        local cached = state.parkedTimeConstants
        step()
        equal(state.parkedTimeConstants, cached, "stable profile reuses inertia")
        near(state.rawEngineTemperature, -10 + 90 * math.exp(-2 / (3.2 * 0.9)), 1e-8, "small engine")
        near(state.rawTransmissionTemperature, -10 + 90 * math.exp(-2 / (1.6 * 1.15)), 1e-8, "large gearbox")
        near(state.rawHydraulicOilTemperature, -10 + 90 * math.exp(-2 / (1.2 * 0.85)), 1e-8, "small hydraulic tank")
        local before = state.rawEngineTemperature
        state.fluidCapacities = {motorOilLiters = 40, coolantLiters = 80}
        state.heatedRoom.temperature, state.parkedAir = 100, 100
        step()
        near(state.rawEngineTemperature, 100 + (before - 100) * math.exp(-1 / (3.2 * 1.1)),
            1e-8, "profile replacement also changes warming inertia")
    end
    local warmStart, warmState = makeRoomVehicle(-20)
    warmState.heatedRoom = {temperature = 10}
    ADS_Thermal.resetParkedClock(warmStart)
    env.dayTime = env.dayTime + 7200000
    ADS_Thermal.flushParked(warmStart)
    near(warmState.rawEngineTemperature, 10 - 30 * math.exp(-2 / 3.2), 1e-9, "cold tractor in hangar")
    warmStart.started = true
    ADS_Hydraulic.getViscosityRatio = function() return 1 end
    env.dayTime = env.dayTime + 8 * 3600000
    ADS_Thermal.updateThermalSystems(warmStart, 250, false)
    equal(warmState.rawEngineTemperature < 0, true, "first running step does not snap to warm air or consume parked hours")
    do
        local previousMain, previousServer = ADS_Main, g_server
        local parkedVehicle, state = makeRoomVehicle(80)
        state.heatedRoom = {temperature = -10}
        ADS_Thermal.resetParkedClock(parkedVehicle)
        ADS_Main, g_server = {vehicles = {parkedVehicle, warmStart}}, {}
        Class, InitEventClass = function(t) return {__index = t} end, function() end
        dofile("scripts/events/ADS_SettingsSyncEvent.lua")
        env.dayTime = env.dayTime + 3600000
        local apply = ADS_SettingsSyncEvent.applyConfigValues
        equal(apply({parkedThermalSpeed = 1}), false, "unchanged speed skips the fleet")
        near(state.rawEngineTemperature, 80, 1e-8, "unchanged speed leaves pending interval alone")
        equal(apply({parkedThermalSpeed = 2}), true, "speed changed")
        near(state.rawEngineTemperature, -10 + 90 * math.exp(-1 / 3.2), 1e-8, "old rate until edit")
        env.dayTime = env.dayTime + 3600000
        ADS_Thermal.flushParked(parkedVehicle)
        near(state.rawEngineTemperature, -10 + 90 * math.exp(-3 / 3.2), 1e-8, "new rate applies prospectively")
        local function runningStep(speed)
            local machine, runningState = makeRoomVehicle(-20)
            machine.started = true
            runningState.heatedRoom = {temperature = 10}
            apply({parkedThermalSpeed = speed})
            ADS_Thermal.updateThermalSystems(machine, 250, false)
            return runningState.rawEngineTemperature
        end
        near(runningStep(0.5), runningStep(2), 1e-10, "running cold engine ignores parked speed")
        apply({parkedThermalSpeed = 1})
        ADS_Main, g_server = previousMain, previousServer
    end
    env.currentDay = nil
    env.currentMonotonicDay, env.dayTime = nil, nil
    g_currentMission.missionInfo.timeScale = previousScale
    forecast.getCurrentWeather = oldGetCurrentWeather
    ADS_Hydraulic = oldHydraulic
    FillType = oldFillType
    g_currentMission.missionDynamicInfo = oldMissionDynamicInfo
    AdvancedDamageSystem.sanitizeNumber = oldSanitizeNumber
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

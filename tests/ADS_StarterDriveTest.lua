-- Held diesel starts with the production voltage solve, runtime states and drive.
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
g_modsDirectory = "C:/Mods/"
g_baseDirectory = "C:/Game/"
g_currentMission = {time = 10000, missionInfo = {timeScale = 1}, environment = {weather = {forecast = {
    getCurrentWeather = function() return {temperature = 20} end
}}}}
g_sleepManager = {isSleeping = false}
FillType = {ELECTRICCHARGE = 777, DIESEL = 1}
VehicleMotor = {TRANSMISSION_TYPE = {POWERSHIFT = 1}}
AttacherJoints = {JOINTTYPE_IMPLEMENT = 1}
Logging = {warning = function() end}
g_i18n = {getText = function(_, key) return key end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")
local P, E = ADS_VehiclePerformance, ADS_Electrical
local function makeVehicle(started)
    local vehicle = {isServer = true, started = started == true,
        spec_AdvancedDamageSystem = {
            vehicleProfile = {electronicEngineControl = true, hasCabTerminal = true},
            components = {}, year = 2025,
            consumables = {battery = {installed = true, health = 1, tier = "ORIGINAL"}}
        },
        spec_lights = {maxLightStateMask = 7},
        spec_motorized = {consumers = {{fillType = FillType.DIESEL}}},
        getIsADSExcluded = function() return false end,
        getIsMotorStarted = function(self) return self.started end,
        getMotorState = function(self) return self.started and 4 or 1 end,
        getMotorRpmPercentage = function() return 1 end,
        getLightsTypesMask = function() return 7 end,
        getActiveBreakdowns = P.getActiveBreakdowns,
        getMotor = function(self) return self.motor end,
        raiseDirtyFlags = function() end
    }
    E.initializeState(vehicle)
    P.initializeState(vehicle)
    return vehicle
end

-- Run the real electrical admission, before-crank states, held input and catch
-- handler together. Only the native FS start and network delivery are replaced.
MotorState = {ON = 4, STARTING = 3, OFF = 1, IGNITION = 2}
g_currentMission.missionInfo.automaticMotorStartEnabled = false
ADS_Factors.recordEvent = function() end
AdvancedDamageSystem.flushInactiveSimulation = nil
local id = "ENGINE_HARD_START_MODIFIER"
local progressCount = 0
ADS_EffectSyncEvent = {send = function(_, name)
    if name == "STARTER_PROGRESS" then progressCount = progressCount + 1 end
end}
local states = P.RUNTIME_STATE_DEFINITIONS
P.RUNTIME_STATE_DEFINITIONS = {}
for _, entry in ipairs(states) do
    if entry.state.beforeCrank or entry.id == "DEAD_BATTERY" or entry.id == "INSUFFICIENT_FUEL_SUPPLY" then
        table.insert(P.RUNTIME_STATE_DEFINITIONS, entry)
    end
end
P.EffectRegistry[id].handler.getCrankingDurationMs = function() error("diesel used a countdown") end
local function start(temp, soc, tier, starter, electronic, heat, options)
    math.randomseed(12280)
    local v = makeVehicle(false)
    local s = v.spec_AdvancedDamageSystem
    v.addBreakdown, v.removeBreakdown, v.setBreakdownProgress = P.addBreakdown, P.removeBreakdown, P.setBreakdownProgress
    v.getLightsTypesMask = function() return 0 end
    v.recalculateAndApplyIndicators = function() end
    s.components.alternator = {resource = 1}
    s.components.starterMotor = {resource = starter or 1}
    s.consumables.motorOil = {tier = tier or "ORIGINAL", quality = 1}
    s.rawEngineTemperature, s.batteryTempC = temp, temp
    options = options or {}
    v.motor = {minRpm = 800}
    s.testLabThermalOverrides = {ambient = options.ambient or temp}
    s.components.cylinderPistonCranktrain = {resource = options.rings or 1}
    s.components.cylinderHeadValveTrain = {resource = options.valves or 1}
    s.components.highPressureFuelPump = {resource = options.pump or 1}
    s.components.injectorSet = {resource = options.injectors or 1}
    s.batterySoc, s.batteryCapacityAh = soc, 225
    s.vehicleProfile.featureValues = {["engine.fuelType"] = "diesel"}
    s.vehicleProfile.electronicEngineControl = electronic ~= false
    if options.solenoid ~= nil then
        s.vehicleProfile.catalogResolved = true
        s.vehicleProfile.catalogValues = {["engine.hasFuelShutoffSolenoid"] = options.solenoid}
        s.vehicleProfile.catalogSources = {}
    end
    if options.size then s.vehicleProfile.machineSize = options.size end
    if options.rail then s.vehicleProfile.isYearKnown, s.vehicleProfile.year = true, 2025 end
    if options.clog then s.consumables.fuelFilter = {clogging = options.clog, installed = true} end
    s.electricalLabOverrides = {freezeCharge = 1, batteryTempC = temp}
    for i = 1, 10 do
        g_currentMission.time = g_currentMission.time + 250
        E.updateBatteryChargingModel(v, 250)
        P.syncRuntimeStates(v, 250)
    end
    for name, severity in pairs(options.faults or {}) do
        s.activeBreakdowns[name] = {breakdownProgress = severity}
    end
    if options.fault then
        s.activeBreakdowns[options.fault] = {breakdownProgress = options.damage}
    end
    if options.injectorDamage then
        s.activeBreakdowns.INJECTOR_SET_FAILURE = {breakdownProgress = options.injectorDamage}
    end
    if options.wiring then
        s.activeBreakdowns.ENGINE_WIRING_HARNESS_FAILURE = {breakdownProgress = options.wiring}
    end
    P.invalidateResolvedEffects(v)
    P.reconcileEffectLifecycle(v)
    if heat then
        s.components[options.grid and "intakeAirHeater" or "glowPlugSet"] = {resource = 1}
        local heater = options.grid and ADS_Config.COMPONENTS.INTAKE_HEATER or ADS_Config.COMPONENTS.GLOW_PLUGS
        local cycle = P.getColdStartCurveValue(P.getColdStartDeficit(v), heater.CYCLE_SECONDS)
        local ready = g_currentMission.time + heater.HOLD_SECONDS * 1000
        s.glowPlugCycle = {heat = heat, nominalSeconds = cycle, intake = options.grid, readyUntil = ready,
            coolUntil = ready + heater.COOL_SECONDS * 1000}
    end
    function v:startMotor(no, passed)
        P.startMotor(self, function() v.started = true end, no, passed)
    end
    s.startButtonHeld = true
    v:startMotor(false)
    local rt = s.effectRuntime[id]
    if options.native then
        assert(v.started and (not rt or rt.status == "IDLE") and not s.dieselAfterStart)
        return
    end
    local function step(dt)
        g_currentMission.time = g_currentMission.time + dt
        s.isCranking = true
        s.activeFunctions[id](v, dt)
    end
    step(100)
    assert(rt.drive and not rt.crankDurationMs)
    return rt, step, s, v
end

-- A seized engine must veto cranking even when another failure would
-- allow the starter to turn. Test the registry and the native permission.
do
    local v = makeVehicle(false)
    local s = v.spec_AdvancedDamageSystem
    local function allowed() return true end
    for _, blocked in ipairs({"ENGINE_SEIZURE", "TURBOCHARGER_FAILURE"}) do
        for _, rotating in ipairs({"INJECTOR_SET_FAILURE", "HIGH_PRESSURE_FUEL_PUMP_FAILURE"}) do
            for _, first in ipairs({blocked, rotating}) do
                local second = first == blocked and rotating or blocked
                s.activeBreakdowns = {}
                s.activeBreakdowns[first] = {breakdownProgress = 1}
                P.invalidateResolvedEffects(v)
                assert(P.getCanMotorRun(v, allowed) == (first == rotating))
                s.activeBreakdowns[second] = {breakdownProgress = 1}
                P.invalidateResolvedEffects(v)
                local effect = P.resolveEffect(v, "ENGINE_FAILURE")
                assert(not P.getCanMotorRun(v, allowed), "no cranking with " .. blocked .. " and " .. rotating)
                assert(effect.metadata.disableAi and not effect.metadata.starter)
                assert(effect.contributions[effect.winnerContributionIndex].source.breakdownId == blocked)
            end
        end
    end
    -- A new veto can also arrive while the driver still holds the key.
    local rt, _, running, cab = start(-10, 1)
    running.activeBreakdowns.ENGINE_SEIZURE = {breakdownProgress = 1}
    P.invalidateResolvedEffects(cab)
    P.reconcileEffectLifecycle(cab)
    assert(rt.status == "IDLE" and not rt.drive, "a seized engine must stop an active crank")
    running.activeBreakdowns.ENGINE_SEIZURE = nil
    running.activeBreakdowns.INJECTOR_SET_FAILURE = {breakdownProgress = 1}
    P.invalidateResolvedEffects(cab)
    P.reconcileEffectLifecycle(cab)
    cab:startMotor(false)
    local failed = running.effectRuntime.ENGINE_FAILURE
    assert(failed.status == "IDLE" and rt.status == "CRANKING", "one physical crank for terminal fuel faults")
    running.activeBreakdowns.ENGINE_SEIZURE = {breakdownProgress = 1}
    P.invalidateResolvedEffects(cab)
    P.reconcileEffectLifecycle(cab)
    assert(failed.status == "IDLE" and rt.status == "IDLE" and not cab.started)
end

-- Healthy warm and fully preheated cold starts retain native behavior.
start(70, 1, nil, nil, true, nil, {native = true})
start(-10, 1, nil, nil, false, 1, {native = true})

-- A warm engine can have multiple faults below the old timed thresholds.
-- Preheating only removes cold, and no diagnostic score can start a timer.
do
    local minor = {ENGINE_CONTROL_UNIT_FAILURE = 0.30, INJECTOR_SET_FAILURE = 0.35,
        CYLINDER_HEAD_VALVE_TRAIN_FAILURE = 0.40, CYLINDER_PISTON_CRANKTRAIN_FAILURE = 0.30}
    local rt, step, s, v = start(40, 1, nil, nil, true, nil, {faults = minor})
    local d = rt.drive
    assert(not P.resolveEffect(v, id) and rt.timer == 0 and not rt.crankDurationMs)
    assert(d.fuel.ecu > 0 and d.fuel.nozzleLoss > 0 and d.leak > 0.10)
    step(100)
    assert(rt.status == "CRANKING" and d.turns > 0 and not v.started)
    for _, options in ipairs({{rings = 0.10}, {valves = 0.10}}) do
        local worn = start(40, 1, nil, nil, true, nil, options).drive
        assert(worn.leak > ADS_Config.COMPONENTS.HARD_START.COMPRESSION.BASE_LEAK)
    end
    local old = P.getUnheatedDieselCrankSeconds
    P.getUnheatedDieselCrankSeconds = function() error("physical start used legacy cold delay") end
    rt, step, s, v = start(-10, 1, nil, nil, true, 1, {faults = minor})
    assert(rt.drive.assist == 1 and rt.drive.fuel.nozzleLoss > 0 and not v.started)
    local frost = start(-20, 1, nil, nil, true, 1, {faults = minor}).drive
    assert(frost.assist > 0 and frost.assist < 1 and frost.minimum > 120)
    P.getUnheatedDieselCrankSeconds = old
    -- Removing the last trigger must not steal an attempt already in progress.
    s.activeBreakdowns = {}
    P.invalidateResolvedEffects(v)
    P.reconcileEffectLifecycle(v)
    step(100)
    assert(rt.drive and rt.status == "CRANKING" and rt.drive.fuel.nozzleLoss == 0)
    P.cancelStarterCranking(v, id)
    P.reconcileEffectLifecycle(v)
    assert(not s.effectRuntime[id] and not s.activeFunctions[id])
end

-- All terminal faults that allow rotation use the same shaft solver.
-- Fuel and control cuts dominate lost compression in either combination.
do
    local compression = {"CYLINDER_PISTON_CRANKTRAIN_FAILURE", "CYLINDER_HEAD_VALVE_TRAIN_FAILURE"}
    local dry = {HIGH_PRESSURE_FUEL_PUMP_FAILURE = 1, INJECTOR_SET_FAILURE = 1,
        ENGINE_CONTROL_UNIT_FAILURE = 1, FUEL_LINE_AIR_LEAK = 0.75, FUEL_FILTER_CLOGGING = 0.75}
    local function terminal(faults, noFuel, noPressure)
        local rt, step, s, v = start(75, 1, nil, nil, true, nil, {faults = faults})
        local d = rt.drive
        v:startMotor(false)
        step(2200)
        assert(rt.status == "CRANKING" and s.effectRuntime.ENGINE_FAILURE.status == "IDLE")
        assert(d.rpm > 0 and d.strokeCount > 0 and d.fireCount == 0 and not d.caught and not v.started)
        assert((d.fuel.mistCode == 1) == noFuel and (d.fuel.fueledMs == 0) == noFuel)
        assert((d.pressureBar < d.minPressureBar) == noPressure)
        P.cancelStarterCranking(v, id)
        assert(not rt.drive and not s.pendingCrankMs)
    end
    for _, name in ipairs(compression) do terminal({[name] = 1}, false, true) end
    for name, progress in pairs(dry) do
        terminal({[name] = progress}, true, false)
        for _, part in ipairs(compression) do terminal({[name] = progress, [part] = 1}, true, true) end
    end

    local function fail(s, v)
        s.activeBreakdowns.INJECTOR_SET_FAILURE = {breakdownProgress = 1}
        P.invalidateResolvedEffects(v)
        P.reconcileEffectLifecycle(v)
        v:startMotor(false)
        assert(s.effectRuntime.ENGINE_FAILURE.status == "IDLE")
    end
    local rt, step, s, v = start(-15, 1)
    fail(s, v)
    step(100)
    assert(rt.drive and rt.drive.fuel.mistCode == 1 and rt.status == "CRANKING")
    for _, phase in ipairs({"runUp", "passed"}) do
        rt, step, s, v = start(70, 1, nil, nil, true, nil, {injectorDamage = 0.30})
        for i = 1, 500 do
            if phase == "runUp" and rt.drive and rt.drive.runUp or rt.status == "PASSED" then break end
            step(10)
        end
        assert(s.physicalStarterReleased and (rt.status == "PASSED") == (phase == "passed"))
        fail(s, v)
        assert(rt.status == "IDLE" and s.starterStalled and not s.physicalStarterReleased)
        assert(not rt.caughtDrive and not s.pendingCrankMs and not v.started and not s.dieselAfterStart)
    end
end

local function measure(temp, soc, tier, starter, electronic, dt)
    local rt, step, s, v = start(temp, soc, tier, starter, electronic)
    local d = rt.drive
    assert(d.rpm > 0 and d.rpm < d.targetRpm)
    rt.timer = 0
    step(100)
    assert(rt.status == "CRANKING" and d.turns > 0, "presentation timer cannot cause a catch")
    while rt.status == "CRANKING" and d.elapsedMs < 120000 do step(dt or 100) end
    assert(rt.status == "PASSED" and d.caught and not rt.drive, "expected enough shaft work")
    assert(s.pendingCrankMs == math.floor(d.fuel.fueledMs + 0.5) and not v.started, "dosed soot age and separate native handoff")
    assert(s.pendingCrankMs > 0 and s.pendingCrankMs <= d.elapsedMs)
    step(ADS_Config.COMPONENTS.HARD_START.MOTOR_START_DELAY_MS)
    assert(v.started and rt.status == "IDLE")
    assert(d.fireCount > 1 and d.rpm >= d.catchRpm and d.fireRpm >= d.minimum)
    return d.elapsedMs, d.targetRpm
end
-- The preview must not roll the next attempt, consume heat or advance a
-- live crank. Its speed range describes the shaft, not the chance of firing.
do
    local rt, step, s, v = start(-20, 1, nil, nil, true, 1, {rail = true})
    local drive, heat, charge = rt.drive, s.glowPlugCycle, s.batterySoc
    local elapsed, sequence = drive.elapsedMs, drive.randomState
    local roll = math.random
    math.random = function() error("a crank forecast cannot consume a random draw") end
    local estimate = P.getDieselCrankEstimate(v)
    math.random = roll
    assert(estimate.kind == "commonRail" and estimate.feedV and not estimate.powerBlocked)
    assert(estimate.lowRpm < drive.targetRpm and drive.targetRpm < estimate.highRpm)
    assert(estimate.minimum == drive.minimum and estimate.volts == drive.volts)
    assert(estimate.nominalRpm > 163 and estimate.nominalRpm < 173)
    assert(heat == s.glowPlugCycle and s.batterySoc == charge and rt.drive == drive)
    assert(drive.elapsedMs == elapsed and drive.randomState == sequence)
    while rt.status == "CRANKING" and drive.elapsedMs < 6000 do step(100) end
    assert(drive.caught and drive.elapsedMs >= 1000 and drive.elapsedMs < 4000)
    v.isServer = false
    assert(P.getDieselCrankEstimate(v) == nil)

    local cold, tick, spec, cab = start(-20, 1, nil, nil, true, nil, {rail = true})
    local shaft = cold.drive
    assert(shaft.minimum > estimate.minimum)
    while cold.status == "CRANKING" and shaft.elapsedMs < 45000 do tick(100) end
    assert(shaft.caught and shaft.elapsedMs > 16000 and shaft.elapsedMs < 36000)
    tick(ADS_Config.COMPONENTS.HARD_START.MOTOR_START_DELAY_MS)
    assert(cab.started and spec.dieselAfterStart)
    local before = P.getDieselCrankEstimate(cab)
    spec.activeBreakdowns.STARTER_MOTOR_FAILURE = {breakdownProgress = 0.8}
    local weak = P.getDieselCrankEstimate(cab)
    assert(weak.highRpm < weak.minimum and before.nominalRpm > before.minimum)
    spec.activeBreakdowns.STARTER_MOTOR_FAILURE = nil
    spec.activeBreakdowns.CYLINDER_PISTON_CRANKTRAIN_FAILURE = {breakdownProgress = 0.6}
    assert(P.getDieselCrankEstimate(cab).nominalRpm > before.nominalRpm)
    assert(cab.started and cold.status == "IDLE" and spec.dieselAfterStart)
end

local normal, rpm = measure(-15, 1)
local premium, fast = measure(-15, 1, "PREMIUM")
local cheap, slow = measure(-15, 1, "LIZARD")
assert(premium < normal and normal < cheap and slow < rpm and rpm < fast)
assert(measure(-10, 1) < normal and measure(-20, 1) > normal)
assert(measure(-15, 1, nil, nil, false) > normal)
assert(measure(-15, 1, nil, 0.8) > normal)
assert(math.abs(measure(-15, 1, nil, nil, nil, 47) - normal) <= 150, "elapsed dt governs integration")

do
    local rt, _, _, cab = start(-20, 1)
    local cold = rt.drive
    cab.spec_drivable = {axisForward = 1}
    cab.getIsControlled = function() error("explicit request must bypass player input") end
    ADS_DieselStart.advance(cold, 10, cab, 0.25)
    assert(cold.pedal == 0.25)
    ADS_DieselStart.advance(cold, 10, cab, 0)
    assert(cold.pedal == 0)
end

do
    local cold = start(-20, 1).drive
    local hot = start(-20, 1, nil, nil, true, 1).drive
    assert(hot.minimum < cold.minimum and hot.marginC > cold.marginC)
    assert(hot.catchRpm == cold.catchRpm, "preheat assists ignition, not flywheel speed")
    assert(hot.drag == cold.drag, "glow heat aids ignition but cannot thin the oil")
    local grid = start(-20, 1, nil, nil, true, 1, {grid = true}).drive
    assert(grid.glowC == 0 and grid.intakeC > cold.intakeC and grid.airC > cold.airC)
    assert(hot.intakeC == cold.intakeC and hot.glowC > 0 and hot.airC == cold.airC)
    local room = start(-20, 1, nil, nil, true, nil, {ambient = 5}).drive
    assert(room.airC > cold.airC and room.drag == cold.drag and room.ambientC == 5)
end

do
    local rt, step, s, v = start(-15, 1)
    AdvancedDamageSystem.starterDebug = v
    for i = 1, 40 do step(100) end
    local d = rt.drive
    P.cancelStarterCranking(v, id)
    assert(rt.status == "IDLE" and not rt.drive)
    assert(s.starterDebugLast == d and d.result == "RELEASED" and d.lastReason == "LOW TEMP")
    local credit = s.coldCrankProgress.heatC
    assert(credit > 0 and credit < d.heatC and s.rawEngineTemperature == -15)
    assert(s.crankSmokeProgress.retainedMs == d.fuel.fueledMs * ADS_Config.RUNTIME_STATES.COLD_ENGINE.RETRY_RETAINED_SHARE)
    g_currentMission.time = g_currentMission.time + 60000
    v:startMotor(false)
    step(100)
    assert(math.abs(rt.drive.retainedHeatC - credit / 2) < 1e-8, "one minute of cooling halves stored heat")
    assert(rt.drive.elapsedMs == 100 and rt.drive.rpm < rt.drive.targetRpm)
    s.batterySoc = 0
    step(100)
    assert(rt.status == "IDLE" and not rt.drive and not s.pendingCrankMs and not v.started)
    assert(s.starterDebugLast.result == "POWER LOSS")
    AdvancedDamageSystem.starterDebug = nil
end

do
    local rt, step, s, v = start(-20, 0.4)
    local d = rt.drive
    progressCount, g_server = 0, {}
    for i = 1, 500 do step(100) end
    assert(d.turns > 0 and d.rpm < d.minimum and d.fireCount == 0)
    assert(rt.status == "CRANKING" and not s.pendingCrankMs and not v.started)
    assert(progressCount <= 1, "steady stalled progress does not broadcast per tick")
    g_server = nil
    -- Supply restored while the driver still holds the key.
    s.batterySoc = 1
    for i = 1, 5 do step(100) end
    assert(rt.drive == d and d.rpm > d.minimum and d.fireCount > 0)
    while rt.status == "CRANKING" and d.elapsedMs < 120000 do step(100) end
    assert(rt.status == "PASSED" and s.pendingCrankMs == math.floor(d.fuel.fueledMs + 0.5) and d.elapsedMs > 50000)
end

-- Releasing the key after takeover neither kills the engine nor buys
-- another turn from the starter. The same shaft still needs fuel to run.
do
    local function takeOver()
        local rt, step, s, v = start(-20, 0.96, nil, nil, false, nil, {ambient=-0.5})
        local d = rt.drive
        local begin = g_currentMission.time - d.elapsedMs
        while not d.runUp and d.elapsedMs < 60000 do step(47) end
        assert(d.runUp and not d.caught and not v.started and rt.status == "CRANKING")
        assert(s.physicalStarterReleased and s.starterReleaseMs == begin + d.releaseMs)
        assert(d.starterRpm == 0 and d.amps == 0 and d.rpm == d.fireRpm and d.result == "RUN UP")
        assert(not s.pendingCrankMs)
        return rt, step, s, v, d
    end
    local rt, step, s, v, d = takeOver()
    local fuelMs, release = d.fuel.fueledMs, s.starterReleaseMs
    s.startButtonHeld = false
    P.resetStarterAttempt(v)
    local supply = E.getCrankSupply
    E.getCrankSupply = function() error("starter solve after release") end
    for i = 1, 80 do if rt.status == "CRANKING" then step(47) end end
    assert(d.caught and d.turns >= d.releaseTurns + 2 and d.rpm >= 0.85 * v.motor.minRpm)
    assert(d.fuel.fueledMs == fuelMs and s.starterReleaseMs == release)
    assert(rt.status == "PASSED" and not v.started)
    step(ADS_Config.COMPONENTS.HARD_START.MOTOR_START_DELAY_MS)
    E.getCrankSupply = supply
    assert(v.started and rt.status == "IDLE")

    rt, step, s, v, d = takeOver()
    AdvancedDamageSystem.starterDebug = v
    s.components.highPressureFuelPump.installed = false
    local speed = d.rpm
    step(50)
    assert(d.rpm < speed and not d.fuel.ready and d.fireRpm == d.rpm)
    for i = 1, 25 do step(100) end
    assert(d.stalled and d.result == "STALLED" and s.starterDebugLast == d)
    assert(not d.caught and not v.started and not s.pendingCrankMs and not s.physicalStarterReleased)
    assert(rt.status == "IDLE" and s.coldCrankProgress.heatC > 0 and s.starterStalled)
    s.components.highPressureFuelPump.installed = true
    v:startMotor(false)
    assert(rt.status == "IDLE" and not v.started)
    s.startButtonHeld = false
    P.resetStarterAttempt(v)
    s.startButtonHeld = true
    v:startMotor(false)
    step(100)
    assert(rt.drive and rt.drive ~= d and rt.drive.retainedHeatC > 0 and not rt.drive.runUp)
    AdvancedDamageSystem.starterDebug = nil
end

-- No fuel cut or forced stall flag. A marginal injector set can lose the
-- first run-up, then sustain the same engine with residual cylinder heat.
do
    local rt, step, s, v = start(-15, 0.96, nil, nil, false, nil, {ambient=-0.5, injectorDamage=0.81})
    local first = rt.drive
    while rt.status == "CRANKING" and first.elapsedMs < 90000 do step(100) end
    assert(first.stalled and first.runUp and first.rpm < first.minimum and not v.started)
    assert(first.elapsedMs > first.releaseMs and first.fuel.ready and not s.pendingCrankMs)
    s.startButtonHeld = false
    P.resetStarterAttempt(v)
    g_currentMission.time = g_currentMission.time + 3000
    s.startButtonHeld = true
    v:startMotor(false)
    step(100)
    local retry = rt.drive
    while rt.status == "CRANKING" and retry.elapsedMs < 90000 do step(100) end
    assert(retry.caught and retry.retainedHeatC > 0 and retry.releaseMs < first.releaseMs)
    assert(rt.status == "PASSED" and retry.fuel.nozzleLoss == first.fuel.nozzleLoss)
end

-- Gas is available at starter release, before the native motor exists.
-- Keep the same cylinder sequence for each pair, including a six-cylinder
-- run where the driver reacts to the first sound of independent combustion.
do
    local function runUp(injector, pedal, delay, six)
        local rt, step, s, cab = start(-15, 0.96, nil, nil, false, nil,
            {ambient = -0.5, injectorDamage = injector, size = six and "L" or "M"})
        local shaft = rt.drive
        if six then shaft.randomState = 11 * 123456 end
        cab.spec_drivable = {axisForward = 0}
        cab.getIsControlled = function() return true end
        cab.getIsManualDirectionChangeActive = function() return true end
        cab.getDirectionChangeMode = function() return 1 end
        cab.getAccelerationAxis = function() error("manual gear pedal is independent of travel direction") end
        local peak = 0
        while rt.status == "CRANKING" and shaft.elapsedMs < 60000 do
            local pressed = not delay or (shaft.runUp and shaft.elapsedMs >= shaft.releaseMs + delay)
            cab.spec_drivable.axisForward = pressed and pedal or 0
            step(100)
            if not shaft.runUp then assert(shaft.fuel.extraDose == 0) end
            peak = math.max(peak, shaft.fuel.extraDose)
        end
        assert(not cab.started and not s.dieselAfterStart)
        return shaft, peak
    end
    for _, six in ipairs({false, true}) do
        local damage = six and 0.80 or 0.85
        local dry, none = runUp(damage, 0, nil, six)
        local helped, extra = runUp(damage, 0.35, six and 200 or nil, six)
        assert(dry.stalled and none == 0 and helped.caught and extra > 0)
        assert(dry.releaseMs == helped.releaseMs and dry.fuel.fueledMs == helped.fuel.fueledMs)
        assert(extra <= ADS_Config.COMPONENTS.HARD_START.FUEL.MAX_FLOW - 1)
    end
    local severe = runUp(0.90, 1)
    assert(severe.stalled and severe.pedal == 1, "throttle cannot guarantee a catch")
end

-- The host continues from the physical catch only after FS accepts it.
-- All measurements below use the production starter and fuel system.
do
    local hooks = {}
    SpecializationUtil = {registerOverwrittenFunction = function(_, name, fn) hooks[name] = fn end}
    P.registerOverwrittenFunctions({})
    local function nativeState(self, mode)
        self.mode, self.started = mode, mode == MotorState.ON
    end
    local function catch(temp, opts, mode)
        local rt, step, s, v = start(temp, 1, nil, nil, opts ~= nil and opts.rail == true, nil, opts)
        local drive = rt.drive
        AdvancedDamageSystem.starterDebug = v
        while rt.status == "CRANKING" and drive.elapsedMs < 80000 do step(100) end
        assert(rt.status == "PASSED" and not s.dieselAfterStart and rt.caughtDrive == drive)
        local startMotor = v.startMotor
        if mode then
            v.getMotorState = function(self) return self.mode or MotorState.OFF end
            v.startMotor = function(self) self.mode = mode end
        else
            v.startMotor = function(self) hooks.setMotorState(self, nativeState, MotorState.ON, true) end
        end
        step(ADS_Config.COMPONENTS.HARD_START.MOTOR_START_DELAY_MS)
        v.startMotor = startMotor
        AdvancedDamageSystem.starterDebug = nil
        assert(not rt.caughtDrive and not rt.drive and s.starterDebugLast == drive)
        v.stopMotor = function(self)
            assert(self:getMotorState() == MotorState.ON)
            hooks.setMotorState(self, nativeState, MotorState.OFF, true)
        end
        return v, s, drive, s.dieselAfterStart
    end

    local update = ADS_DieselStart.updateAfterStart
    local v, s, drive, d = catch(-15, nil, MotorState.STARTING)
    assert(d and d.heatC == drive.heatC and d.wallRiseC == drive.wallRiseC and d.randomState == drive.randomState)
    assert(d.fuel ~= drive.fuel and d.fuel.air == drive.fuel.air and d.fuel.pressureBar == drive.fuel.pressureBar)
    local cranked, heat, fired = drive.fuel.fueledMs, drive.heatC, drive.fireCount
    update(v, 3000)
    assert(d.strokes == 0 and d.elapsedMs == 0, "native intro is not running time")
    v.mode = MotorState.ON
    d.onAt = g_currentMission.time - 40
    update(v, 100, 0.3)
    assert(d.pedal == 0.3)
    assert(d.runningMs == 40 and d.elapsedMs <= 40 and d.strokes > 0)
    P.resetStarterAttempt(v)
    assert(s.dieselAfterStart == d, "normal release preserves combustion")
    v.isServer = false
    local before = d.strokes
    update(v, 250)
    assert(d.strokes == before)
    v.isServer = true
    local soc, packets = s.batterySoc, progressCount
    v.motor.getLastRealMotorRpm = function() return 1200 end
    update(v, 1000)
    assert(d.misses > 0 and d.strokes > before + 32 and d.strokes < before + 40)
    assert(d.rpm < 1200 and d.rpm == 1200 * (1 - math.max(d.speedLoss, d.sag)) and d.wallRiseC > drive.wallRiseC)
    assert(v.motor:getLastRealMotorRpm() == 1200, "missing work slows the simulated shaft only")
    assert(s.starterDebugLast == drive and drive.afterStart == d and drive.heatC == heat and drive.fireCount == fired)
    assert(drive.fuel.fueledMs == cranked and not d.fuel.fueledMs and s.batterySoc == soc and packets == progressCount)
    assert(drive.amps == 0 and drive.starterRpm == 0)
    v.mode = MotorState.OFF
    update(v, 100)
    assert(not s.dieselAfterStart and not d.stable)
    v.mode = MotorState.ON
    update(v, 100)
    assert(not s.dieselAfterStart, "a native restart cannot reuse an old catch")

    v, s, drive, d = catch(-10, nil, MotorState.OFF)
    assert(not d and not drive.afterStart, "native veto leaves no running phase")

    -- Switching off during STARTING, just after ON or after stabilization
    -- keeps the last cylinder readings. Only the time spent OFF cools them.
    local function stopAndRetry(phase)
        local cab, state, first, running = catch(-15, nil, MotorState.STARTING)
        local function change(mode) hooks.setMotorState(cab, nativeState, mode, true) end
        local function tick(ms)
            g_currentMission.time = g_currentMission.time + ms
            update(cab, ms, 0)
        end
        state.startButtonHeld, state.isCranking = false, false
        P.resetStarterAttempt(cab)
        tick(500)
        if phase ~= "starting" then
            change(MotorState.ON)
            if phase == "early" then tick(500) end
            if phase == "settled" then
                for _ = 1, 100 do tick(100) end
                assert(not state.dieselAfterStart and not state.coldCrankProgress)
                g_currentMission.time = g_currentMission.time + 2000
            end
        end
        local heat, walls = running.heatC, running.wallRiseC
        if phase == "early" then assert(heat > first.heatC) end
        local target = phase == "starting" and MotorState.IGNITION or MotorState.OFF
        change(target)
        local history = state.coldCrankProgress
        assert(history and not state.dieselAfterStart and not state.starterStalled,
            "manual " .. phase .. " shutdown must retain heat without a stall")
        assert(history.pausedAtMs == g_currentMission.time and history.heatC == heat * 0.8
            and history.wallRiseC == walls * 0.8 and not state.crankSmokeProgress)
        g_currentMission.time = g_currentMission.time + 60000
        change(MotorState.OFF)
        assert(history == state.coldCrankProgress, "a second OFF cannot apply the loss twice or reset cooling")
        state.startButtonHeld = true
        cab:startMotor(false)
        g_currentMission.time = g_currentMission.time + 100
        state.activeFunctions[id](cab, 100)
        local retry = state.effectRuntime[id].drive
        assert(retry and math.abs(retry.retainedHeatC - heat * 0.4) < 1e-8 and retry.wallRiseC > 0)
    end
    for _, phase in ipairs({"starting", "on", "early", "settled"}) do stopAndRetry(phase) end

    -- Stop before the first running sample and again after pressure has
    -- fallen. Neither stop should top up the rail or purge the leaking line.
    for _, elapsed in ipairs({0, 100}) do
        v, s, drive, d = catch(-10, {rail = true, fault = "FUEL_LINE_AIR_LEAK", damage = 0.2})
        if elapsed > 0 then
            s.components.highPressureFuelPump.installed = false
            update(v, elapsed)
            s.components.highPressureFuelPump.installed = true
            assert(d.fuel.pressureBar < drive.fuel.pressureBar)
        end
        local air, pressure = d.fuel.air, d.fuel.pressureBar
        assert(air > 0 and pressure > 0 and v.started)
        v:stopMotor()
        assert(not s.dieselAfterStart and not s.starterStalled)
        local retry = ADS_DieselFuel.beginCrank(v, "commonRail", true)
        assert(retry.air == air and retry.pressureBar == pressure, "manual stop must retain actual priming")
    end

    local function settle(temp, dt)
        local cab, state, saved, sample = catch(temp)
        for i = 1, math.ceil(10000 / dt) do
            update(cab, dt)
            if not state.dieselAfterStart then break end
        end
        assert((sample.stable or sample.timedOut) and not state.dieselAfterStart and saved.afterStart == sample)
        assert(sample.heatC > saved.heatC and sample.burned > 0 and sample.unburned > 0)
        local strokes = sample.strokes
        update(cab, 3000)
        assert(sample.strokes == strokes and cab.started, "settled engines do no more work")
        return sample
    end
    local mild, cold, split = settle(-5, 100), settle(-15, 100), settle(-15, 47)
    assert(mild.stable and not mild.timedOut and mild.runningMs < 10000)
    assert(cold.timedOut and not cold.stable and cold.runningMs == 10000 and split.runningMs == 10000)
    assert(math.abs(cold.elapsedMs + cold.partialMs - 10000) < 1e-5)
    assert(mild.elapsedMs < cold.elapsedMs and mild.misses < cold.misses)
    assert(cold.strokes == split.strokes and cold.misses == split.misses and cold.randomState == split.randomState)
    assert(math.abs(cold.elapsedMs - split.elapsedMs) < 0.001 and math.abs(cold.burned - split.burned) < 1e-6)

    v, s, drive, d = catch(-15)
    s.dynamicMotorLoad = 1
    update(v, 2000)
    assert(not d.stable and d.fireChance == 1, "full dose cannot prove cold idle stability")
    s.dynamicMotorLoad = 0
    update(v, 100)
    assert(d.fireChance < 1)
    local burned, unburned, misses = d.burned, d.unburned, d.misses
    s.components.highPressureFuelPump.installed = false
    update(v, 200)
    assert(d.burned == burned and d.unburned == unburned and d.misses > misses and not d.fuel.ready)
    assert(v.started and not d.stable, "flywheel carries a brief interruption")
    s.components.highPressureFuelPump.installed = true
    update(v, 1000)
    assert(d.burned > burned and d.fuel.ready)

    -- Identical cold catch and cylinder scatter. Only driver input changes.
    local function marginal(dt, pedal)
        local cab, state, saved, sample = catch(-15, {injectorDamage = 0.7})
        cab.spec_drivable = {axisForward = 0}
        cab.getIsControlled = function() return true end
        cab.getDirectionChangeMode = function() return 2 end
        for i = 1, math.ceil(11000 / dt) do
            cab.spec_drivable.axisForward = i * dt > 300 and i * dt <= 7000 and pedal or 0
            update(cab, dt)
            if sample.stalled then break end
        end
        return cab, state, saved, sample
    end
    v, s, drive, d = marginal(100, 0)
    assert(d.stalled and d.misses > 0 and not v.started and not s.dieselAfterStart and s.starterStalled)
    assert(d.elapsedMs > 1000 and d.elapsedMs < 12000 and drive.afterStart == d)
    assert(s.coldCrankProgress.heatC == 0.8 * d.heatC and s.coldCrankProgress.wallRiseC == 0.8 * d.wallRiseC)
    local _, _, _, splitStall = marginal(47, 0)
    assert(splitStall.stalled and splitStall.strokes == d.strokes and math.abs(splitStall.elapsedMs - d.elapsedMs) < 0.001)
    v:startMotor(false)
    assert(not v.started and not s.effectRuntime[id].drive, "held key must not re-engage")
    s.startButtonHeld = false
    P.resetStarterAttempt(v)
    g_currentMission.time = g_currentMission.time + 2000
    s.startButtonHeld = true
    v:startMotor(false)
    s.activeFunctions[id](v, 100)
    local retry = s.effectRuntime[id].drive
    assert(retry and retry.retainedHeatC > 0 and retry.retainedHeatC < d.heatC)
    assert(retry.wallRiseC > 0 and retry.wallRiseC < d.wallRiseC)

    v, s, drive, d = marginal(100, 0.35)
    assert(v.started and not d.stalled and d.pedal == 0 and d.timedOut and d.runningMs == 10000)
    assert(d.wallRiseC > splitStall.wallRiseC and d.rpm > 500, "can release after warming, even at native idle")
    local governor = ADS_Config.COMPONENTS.HARD_START.AFTER_START.GOVERNOR
    governor.ENABLED = false
    local fallback, _, _, passive = marginal(100, 0)
    governor.ENABLED = true
    assert(fallback.started and passive.deficit == 0 and passive.misses > 0)

    v, s, drive, d = catch(-15)
    v.spec_drivable = {axisForward = -0.8}
    v.getDirectionChangeMode = function() return 2 end
    v.getIsControlled = function() return true end
    update(v, 100)
    assert(d.pedal == 0, "shuttle brake")
    v.getDirectionChangeMode = function() return 1 end
    v.getAccelerationAxis = function() return 0.8 end
    s.acceleratorPedalLimit = 0.3
    update(v, 100)
    assert(d.pedal == 0.3, "replicated reverse pedal obeys limiter")
    s.fullThrottleOverridePressed = true
    update(v, 100)
    assert(d.pedal == 0.8)
    v.getIsControlled = function() return false end
    update(v, 100)
    assert(d.pedal == 0)
    v.getIsControlled = function() return true end
    v.spec_drivable.axisForward = 0
    update(v, 100)
    assert(d.pedal == 0, "no assistance from cruise alone")
    v.spec_drivable.axisForward = 1
    s.components.highPressureFuelPump.installed = false
    local prior, priorServer, notices = ADS_EffectSyncEvent.send, g_server, 0
    ADS_EffectSyncEvent.send = function(subject, event, status)
        assert(subject == v and event == "ENGINE_STALLS_CHANCE" and status == "AFTER_START")
        notices = notices + 1
    end
    g_server = {}
    update(v, 4000)
    update(v, 4000)
    ADS_EffectSyncEvent.send, g_server = prior, priorServer
    assert(d.pedal > 0 and d.stalled and not v.started and notices == 1, "throttle cannot replace fuel")
    v, s, drive, d = catch(-15)
    v.ad = {stateModule = {isActive = function() return true end}}
    update(v, 500)
    assert(v.started and not s.dieselAfterStart and d.strokes == 0, "automation takeover")

    -- Fuel faults own these symptoms only during the simulated start.
    -- Check the real registry, including a weaker independent winner.
    v, s, drive, d = catch(-10, {injectorDamage = 0.75})
    local idle, hesitation, stalls = "IDLE_HUNTING_EFFECT", "ENGINE_HESITATION_CHANCE", "ENGINE_STALLS_CHANCE"
    v.getLastSpeed = function() return 0 end
    v.getIsAIActive = function() return false end
    v.getMotorLoadPercentage = function() return 1 end
    v.getCruiseControlState = function() return 0 end
    local chance, rolls = ADS_Utils.getChancePerFrameFromMeanTime, 0
    ADS_Utils.getChancePerFrameFromMeanTime = function() rolls = rolls + 1; return 0 end
    local oldStall, oldHesitation = P.resolveEffect(v, stalls), P.resolveEffect(v, hesitation)
    assert(oldStall and oldHesitation and P.resolveEffect(v, "ENGINE_TORQUE_MODIFIER"))
    s.activeFunctions[idle](v, 100)
    s.activeFunctions[stalls](v, 100)
    s.activeFunctions[hesitation](v, 100)
    assert(v.motor.minRpm == 800 and rolls == 0 and not P.resolveRunningChance(v, stalls))
    assert(P.resolveEffect(v, stalls) == oldStall and P.resolveEffect(v, hesitation) == oldHesitation)

    s.activeBreakdowns.TURBOCHARGER_FAILURE = {breakdownProgress = 0.65}
    s.activeBreakdowns.ECU_UNDERVOLTAGE = {breakdownProgress = 0.1}
    P.invalidateResolvedEffects(v)
    local independent = P.resolveRunningChance(v, hesitation)
    assert(independent and independent.source.breakdownId == "ECU_UNDERVOLTAGE")
    assert(P.resolveEffect(v, hesitation).value < independent.value)
    s.activeFunctions[stalls](v, 100)
    assert(rolls == 1 and P.resolveRunningChance(v, stalls).value > P.resolveEffect(v, stalls).value)
    s.activeBreakdowns.ECU_UNDERVOLTAGE = nil
    P.invalidateResolvedEffects(v)
    assert(P.resolveRunningChance(v, stalls).source.breakdownId == "TURBOCHARGER_FAILURE")
    assert(not P.resolveRunningChance(v, hesitation))
    s.activeBreakdowns.ECU_UNDERVOLTAGE = {breakdownProgress = 0.1}
    P.invalidateResolvedEffects(v)
    ADS_Utils.getChancePerFrameFromMeanTime = function() return 1 end
    s.activeFunctions[hesitation](v, 100)
    local choking = s.effectRuntime[hesitation]
    assert(choking.status == "CHOKING" and choking.amplitude == independent.metadata.amplitude)
    assert(choking.duration == math.floor(independent.metadata.duration + 0.5))

    v.getIsControlled = function() return true end
    v.getDirectionChangeMode = function() return 2 end
    v.spec_drivable = {axisForward = 0.35}
    update(v, 12000)
    assert(d.timedOut and not s.dieselAfterStart and d.runningMs == 10000 and v.started and not s.dieselIdleBlendMs)
    s.activeFunctions[hesitation](v, choking.duration + 1)
    assert(choking.status == "IDLE" and choking.duration == nil and choking.amplitude == nil)
    ADS_Utils.getChancePerFrameFromMeanTime = chance
    assert(P.resolveRunningChance(v, stalls) == P.resolveEffect(v, stalls))
    assert(P.resolveRunningChance(v, hesitation) == P.resolveEffect(v, hesitation))
    s.activeFunctions[idle](v, 100)
    assert(v.motor.minRpm ~= 800)
    P.resetEffectRuntime(v, idle)
    assert(v.motor.minRpm == 800, "removing idle hunting must restore the motor limit")

    -- Hold the old power limits throughout the transition. Physical
    -- misses replace only the two overlapping random running penalties.
    v, s, drive, d = catch(-5, {rail = true})
    s.activeBreakdowns.ENGINE_WIRING_HARNESS_FAILURE = {breakdownProgress = 0.8}
    s.activeBreakdowns.ENGINE_CONTROL_UNIT_FAILURE = {breakdownProgress = 0.8}
    P.invalidateResolvedEffects(v)
    local torque, limp = P.resolveEffect(v, "ENGINE_TORQUE_MODIFIER"), P.resolveEffect(v, "ENGINE_LIMP_EFFECT")
    assert(torque.value == -0.10 and limp.value < 0)
    assert(not P.resolveRunningChance(v, stalls) and not P.resolveRunningChance(v, hesitation))
    d.fuel.cutRemaining = 3
    update(v, 100)
    assert(d.strokes > 0 and d.misses == d.strokes and d.unburned == 0 and d.burned == 0)
    assert(d.fuel.ready and d.fuel.cut == "contact")
    update(v, 9900)
    assert(d.timedOut and v.started and not s.dieselAfterStart and d.burned > 0)
    assert(P.resolveRunningChance(v, stalls) and P.resolveRunningChance(v, hesitation))
    assert(P.resolveEffect(v, "ENGINE_TORQUE_MODIFIER") == torque and P.resolveEffect(v, "ENGINE_LIMP_EFFECT") == limp)

    -- Low compression at 600 rpm, masked by revving with residual glow.
    -- The chamber walls are already warm, isolating the compression check.
    v, s, drive = catch(-10)
    drive.leak, drive.idleRpm, drive.heatC, drive.wallRiseC = 0.8, 600, 14, 17
    ADS_DieselStart.beginAfterStart(v, drive)
    d = s.dieselAfterStart
    local getHeat = ADS_GlowPlugs.getStoredHeat
    ADS_GlowPlugs.getStoredHeat = function() return 1, false, 10, 1 end
    v.motor.getLastRealMotorRpm = function() return 2000 end
    update(v, 450)
    ADS_GlowPlugs.getStoredHeat = getHeat
    assert(d.strokes >= 28 and d.misses == 0 and d.fireChance == 1 and not d.stable)
    v.motor.getLastRealMotorRpm = function() return 600 end
    update(v, 300)
    assert(d.fireChance < 0.8 and d.misses > 0)

    -- An unfueled miss still slows the shaft. With injection, the same
    -- packet carries unburned fuel. Never send one packet per cylinder.
    v, s, drive, d = catch(-15)
    local send, oldServer = ADS_EffectSyncEvent.send, g_server
    local sent, drop, dose = 0
    g_server = {}
    ADS_EffectSyncEvent.send = function(subject, event, _, peak, temp, fuel)
        assert(subject == v and event == "DIESEL_MISS" and temp == -15)
        sent, drop, dose = sent + 1, peak, fuel
    end
    s.components.highPressureFuelPump.installed = false
    update(v, 100)
    assert(d.misses > 1 and sent == 1 and drop > 0 and dose == 0)
    s.components.highPressureFuelPump.installed = true
    local minimum = d.minPressureBar
    d.minPressureBar = math.huge
    update(v, 100)
    assert(sent == 2 and dose > 0 and dose <= 1)
    assert(drop == ADS_Config.COMPONENTS.HARD_START.AFTER_START.MISS.MAX_DROP and not s.dieselMiss)
    local low = d.rpm
    d.minPressureBar, s.dynamicMotorLoad = minimum, 1
    update(v, 100)
    assert(sent == 2 and d.rpm > low and d.rpm < 800 and v.started)
    ADS_EffectSyncEvent.send, g_server = send, oldServer

    -- At 10 FPS every update may carry a new miss. The listen host must
    -- reach the jet's leading edge before the next tick resets the pulse.
    local audio, exhaust, dust = ADS_Audio, ADS_ExhaustPuffs, ADS_Consumables.updateRadiatorFanDustPresentation
    dofile("scripts/core/ADS_Audio.lua")
    local rendered = 0
    ADS_ExhaustPuffs = {
        skipDistantPresentation = function() return false end,
        update = function()
            assert(s.dieselMiss.leading and s.dieselMiss.fuel > 0 and s.dieselMiss.offset > 0)
            rendered = rendered + 1
        end
    }
    ADS_Consumables.updateRadiatorFanDustPresentation = function() end
    v.isClient, d.minPressureBar = true, math.huge
    for _ = 1, 4 do
        update(v, 100)
        AdvancedDamageSystem.onPostUpdate(v, 100)
    end
    assert(rendered == 4)
    ADS_DieselStart.clearMiss(v)
    ADS_Audio, ADS_ExhaustPuffs, ADS_Consumables.updateRadiatorFanDustPresentation = audio, exhaust, dust

    v, s, drive, d = catch(-10, {injectorDamage = 0.7})
    v.getIsControlled = function() return true end
    v.getDirectionChangeMode = function() return 2 end
    v.spec_drivable = {axisForward = 0.35}
    update(v, 6500)
    assert(d.misses > 0 and not d.stable and d.fuel.spray < 0.7)
    assert(s.dieselAfterStart == d and v.started and d.unburned > 0)
    s.activeBreakdowns.INJECTOR_SET_FAILURE = nil
    update(v, 3500)
    assert(d.stable and not s.dieselAfterStart, "recovery follows current injection quality")

    v, s, drive, d = catch(-15)
    g_currentMission.time = g_currentMission.time + 12000
    s.components.highPressureFuelPump.installed = false
    update(v, 100)
    assert(v.started and d.timedOut and d.strokes == 0 and not s.dieselAfterStart,
        "an inactive vehicle cannot resume old combustion after the deadline")

    -- A long frame that crosses the cutoff cannot replay a late miss, keep
    -- integrating into ordinary running time or manufacture a stall.
    v, s, drive, d = catch(-15)
    update(v, 9999)
    assert(s.dieselAfterStart == d and d.runningMs == 9999)
    local events, sender, host = 0, ADS_EffectSyncEvent.send, g_server
    g_server = {}
    ADS_EffectSyncEvent.send = function(subject, event, status)
        assert(subject == v and event == "DIESEL_PHASE" and status == "END")
        events = events + 1
    end
    update(v, 30000)
    update(v, 1000)
    ADS_EffectSyncEvent.send, g_server = sender, host
    assert(events == 1 and not s.dieselAfterStart and d.timedOut and not d.stalled and v.started)
    assert(d.runningMs == 10000 and d.strokes == cold.strokes and d.randomState == cold.randomState)
    assert(not s.coldCrankProgress and not s.starterStalled)

    -- Only the unspent part of the handoff should reach observers. The
    -- idle handler takes over without another cylinder or network update.
    v, s, drive, d = catch(-10, {injectorDamage = 0.7})
    v.getIsControlled = function() return true end
    v.getDirectionChangeMode = function() return 2 end
    v.spec_drivable = {axisForward = 0.35}
    v.getLastSpeed = function() return 0 end
    events, g_server = 0, {}
    ADS_EffectSyncEvent.send = function(subject, event, status, remaining)
        assert(subject == v and event == "DIESEL_PHASE" and status == "END" and remaining == 950)
        events = events + 1
    end
    update(v, 10050)
    assert(d.timedOut and d.runningMs == 10000 and s.dieselIdleBlendMs == 50 and not s.dieselAfterStart)
    local strokes, wave = d.strokes, P.resolveEffect(v, idle)
    s.activeFunctions[idle](v, 450)
    local phase = 2 * math.pi * 500 / wave.metadata.period
    assert(math.abs(v.motor.minRpm - 800 * (1 + 0.5 * wave.value * math.sin(phase))) < 1e-6)
    s.activeFunctions[idle](v, 500)
    update(v, 1000)
    ADS_EffectSyncEvent.send, g_server = sender, host
    assert(d.strokes == strokes and events == 1 and not s.dieselIdleBlendMs)
end

-- A faulty starter can engage and draw full current, yet lack enough
-- torque to clear cold compression. The same unit still starts a warm diesel.
do
    local function damaged(temp, severity, resource)
        return start(temp, 1, nil, resource, false, nil, {fault = "STARTER_MOTOR_FAILURE", damage = severity})
    end
    local mild = damaged(-15, 0.25).drive
    local rt, step, s, v = damaged(-15, 0.70)
    local cold = rt.drive
    local originalTorque = cold.torqueFactor
    assert(cold.amps > mild.amps and cold.amps > cold.nominal)
    assert(cold.torqueFactor < mild.torqueFactor and cold.targetRpm < mild.targetRpm)
    assert(cold.tau > mild.tau and cold.rpm < mild.rpm)
    assert(cold.targetRpm < cold.minimum and mild.targetRpm > mild.minimum)
    step(4000)
    assert(rt.status == "CRANKING" and cold.fireCount == 0 and cold.result == "LOW RPM")

    -- A failure that reaches its limit between key polls must cut drive.
    s.activeBreakdowns.STARTER_MOTOR_FAILURE.breakdownProgress = 1
    step(100)
    assert(rt.status == "IDLE" and not rt.drive and not v.started and cold.torqueFactor == 0)

    rt, step, s = damaged(75, 0.70)
    local warm = rt.drive
    assert(warm.torqueFactor == originalTorque)
    assert(warm.targetRpm > warm.minimum and not rt.crankDurationMs)
    while rt.status == "CRANKING" and not warm.runUp and warm.elapsedMs < 5000 do step(10) end
    assert(warm.runUp and warm.amps == 0)
    s.activeBreakdowns.STARTER_MOTOR_FAILURE.breakdownProgress = 1
    while rt.status == "CRANKING" and warm.elapsedMs < 6000 do step(100) end
    assert(warm.caught and rt.status == "PASSED", "starter no longer drives the shaft after release")

    -- Isolate torque from current draw. The same motor can have both low
    -- resource and a fault, but only the stronger torque loss applies.
    local worn = start(-15, 1, nil, 0.05, false).drive
    local wearWins = damaged(-15, 0.25, 0.05).drive
    local faultWins = damaged(-15, 0.70, 0.05).drive
    assert(wearWins.torqueFactor == worn.torqueFactor and wearWins.torqueFactor < mild.torqueFactor)
    assert(faultWins.torqueFactor == originalTorque and faultWins.torqueFactor < worn.torqueFactor)
end

-- One live source solve feeds two independent branches. The rail can
-- build pressure without a single injection, puff or soot credit.
do
    local rt, step, s, v = start(-15, 0.20, nil, nil, true, nil, {rail = true})
    local d, f = rt.drive, rt.drive.fuel
    step(2000)
    assert(d.result == "INJECTION POWER" and f.feedV > d.volts and f.pressureBar > f.minimumBar)
    assert(f.powerCut and not f.ready and f.fueledMs == 0 and f.delivery == 0 and f.mistCode == 1)
    assert(d.strokeCount > 0 and d.fireCount == 0 and d.pulses == 0)
    local donor = makeVehicle(true)
    local ds = donor.spec_AdvancedDamageSystem
    ds.batterySoc, ds.batteryCapacityAh, ds.batteryTempC, ds.iAltRaw = 1, 225, 20, 90
    local reboot = ADS_Config.COMPONENTS.HARD_START.INJECTION_CONTROL.ECU_REBOOT_MS
    s.externalPowerConnection = donor
    step(100)
    assert(f.rebootMs == reboot - 100 and f.powerCut and f.fueledMs == 0)
    s.externalPowerConnection = nil
    step(100)
    assert(f.rebootMs == reboot and not f.ready)
    s.externalPowerConnection = donor
    step(reboot - 10)
    assert(f.rebootMs == 10 and f.mistCode == 1 and f.delivery == 0)
    step(10)
    assert(not f.powerCut and not f.rebootMs and f.ready and f.delivery > 0 and f.mistCode > 1)
    local soot = f.fueledMs
    s.externalPowerConnection = nil
    step(100)
    assert(f.powerCut and f.fueledMs == soot and f.mistCode == 1 and rt.status == "CRANKING")
    assert(s.batterySoc == 0.20 and ds.batterySoc == 1 and d.amps == d.nominal)
end

do
    local function mechanical(solenoid)
        local rt, step, s = start(-15, 0.17, nil, nil, false, nil, {solenoid = solenoid})
        step(1000)
        return rt.drive, step, s
    end
    local manual, absent = mechanical(false), mechanical(nil)
    local valve, step, s = mechanical(true)
    local f = valve.fuel
    assert(not manual.injectionConsumer and not absent.injectionConsumer and manual.fuel.ready and absent.fuel.ready)
    assert(manual.volts == valve.volts and manual.amps == valve.amps and manual.targetRpm == valve.targetRpm)
    assert(valve.injectionConsumer == "FUEL_SOLENOID" and f.powerCut and f.pressureBar == 0 and f.fueledMs == 0)
    s.batterySoc = 0.20
    step(100)
    assert(f.powerCut and not f.ready)
    s.batterySoc = 0.25
    step(100)
    assert(not f.powerCut and f.ready and not f.rebootMs and f.delivery > 0)
    s.batterySoc = 0.20
    step(100)
    assert(f.ready and f.delivery > 0, "holding an open stop valve needs less voltage than reopening it")
end

do
    local function marginal(dt)
        local rt, step = start(75, 0.08)
        local d, f = rt.drive, rt.drive.fuel
        assert(f.voltageSkip > 0 and not f.powerCut)
        local skips, wet = 0, 0
        while rt.status == "CRANKING" and d.elapsedMs < 12000 do
            local before, soot = d.strokeCount, f.fueledMs
            step(dt)
            if dt == 10 and d.strokeCount > before and not d.runUp and f.ready then
                if f.cut == "voltage" then
                    assert(f.delivery == 0 and f.fueledMs == soot and f.mistCode == 1 and d.pulses == 0)
                    skips = skips + 1
                elseif f.delivery > 0 then
                    wet = wet + 1
                end
            end
        end
        assert(d.caught and not f.feedV and not f.voltageSkip and not f.commandFault)
        if dt == 10 then assert(skips > 0 and wet > 0) end
        return d
    end
    local fine, coarse = marginal(10), marginal(137)
    assert(fine.releaseMs == coarse.releaseMs and fine.fireCount == coarse.fireCount)
    assert(fine.fuel.fueledMs == coarse.fuel.fueledMs and fine.fuel.voltageSeed == coarse.fuel.voltageSeed)
end

-- Metering faults have independent shaft-clock sequences. Prevent ignition
-- so all variants see the same uninterrupted cranking observation window.
do
    local ecu = "ENGINE_CONTROL_UNIT_FAILURE"
    local function run(damage, wiring, dt, mechanical)
        local rt, step = start(-10, 1, nil, nil, not mechanical, nil,
            {fault = damage and ecu, damage = damage, wiring = wiring, rail = not mechanical})
        local d = rt.drive
        local f = d.fuel
        d.minPressureBar = math.huge
        local cuts, scatter, longest, consecutive = 0, 0, 0, 0
        while d.elapsedMs < 12000 do
            local before, soot = d.strokeCount, f.fueledMs
            step(math.min(dt, 12000 - d.elapsedMs))
            if dt == 10 and d.strokeCount > before and f.ready then
                if f.cut then
                    assert(f.delivery == 0 and f.unburned == 0 and f.mistCode == 1 and f.fueledMs == soot)
                    assert(f.pressureBar > f.minimumBar and d.pulses == 0)
                    consecutive = consecutive + 1
                    longest = math.max(longest, consecutive)
                    cuts = cuts + 1
                else
                    consecutive = 0
                    assert(f.delivery > 0 and f.unburned > 0 and f.mistCode > 1)
                    if f.timingError and f.timingError ~= 0 and f.delivery < f.availableDose then
                        scatter = scatter + 1
                    end
                end
            end
        end
        return d, cuts, scatter, longest
    end
    local clean = run(nil, nil, 10)
    local light, earlyCuts = run(nil, 0.01, 10)
    local wire, cuts, scatter, longest = run(nil, 0.85, 10)
    assert(earlyCuts == 0 and clean.volts - light.volts < 0.001)
    assert(wire.volts < light.volts and wire.targetRpm < light.targetRpm and wire.amps == clean.amps)
    assert(cuts > 0 and longest >= 2 and scatter == 0)
    local controller, skips, errors = run(0.85, nil, 10)
    assert(controller.volts == clean.volts and controller.targetRpm == clean.targetRpm)
    assert(skips > 0 and errors > 0 and controller.fuel.fueledMs < clean.fuel.fueledMs)
    local mixed = run(0.85, 0.85, 10)
    local split = run(0.85, 0.85, 47)
    assert(mixed.fuel.contactSeed == wire.fuel.contactSeed and mixed.fuel.ecuSeed)
    assert(mixed.fuel.fueledMs < wire.fuel.fueledMs and mixed.strokeCount == wire.strokeCount)
    assert(mixed.fuel.fueledMs == split.fuel.fueledMs and mixed.fuel.pressureBar == split.fuel.pressureBar)
    assert(mixed.randomState == split.randomState and mixed.fuel.ecuSeed == split.fuel.ecuSeed)
    local mech, interrupted, errorsOnPump = run(0.85, 0.85, 10, true)
    assert(interrupted > 0 and errorsOnPump == 0 and not mech.fuel.ecuSeed)
end

-- A worn diesel can spin faster while compressing less effectively.
do
    local function sample(options)
        local rt, step = start(-15, 1, nil, nil, true, nil, options)
        local d = rt.drive
        for i = 1, 25 do step(100) end
        assert(d.rpm > d.minimum and d.marginC < 0 and not d.caught)
        local ratio = (d.airC + 273.15) / (d.intakeC + d.heatC + 273.15)
        assert(math.abs(d.pressureBar / d.compressionRatio - ratio) < 1e-8)
        return d
    end
    local fresh = sample({})
    for _, options in ipairs({{rings = 0.1}, {valves = 0.1},
        {fault = "CYLINDER_PISTON_CRANKTRAIN_FAILURE", damage = 0.55},
        {fault = "CYLINDER_HEAD_VALVE_TRAIN_FAILURE", damage = 0.7}}) do
        local worn = sample(options)
        assert(worn.rpm > fresh.rpm and worn.seal < fresh.seal)
        assert(worn.pressureBar < fresh.pressureBar and worn.airC < fresh.airC)
        assert(not worn.fuel.commandFault and not fresh.fuel.commandFault, "compression loss cannot also cause control cuts")
    end
end

do
    local rt, step, s, v = start(-20, 1, nil, nil, true, 1,
        {fault = "CYLINDER_PISTON_CRANKTRAIN_FAILURE", damage = 0.99, valves = 0.01})
    local d = rt.drive
    assert(d.glowC > 0)
    for i = 1, 1000 do step(100) end
    assert(rt.status == "CRANKING" and d.rpm > d.minimum and d.result == "LOW PRESSURE")
    assert(d.glowC == 0 and d.heatC > 0 and d.heatC < ADS_Config.COMPONENTS.HARD_START.COMPRESSION.HEAT_LIMIT_C)
    assert(d.pressureBar < d.minPressureBar and d.fireCount == 0 and not s.pendingCrankMs)
    assert(not s.starterDebugLast and not v.started)
end

do
    local rt, step, s, v = start(-20, 1, nil, nil, true, 1)
    AdvancedDamageSystem.starterDebug = v
    local d = rt.drive
    while rt.status == "CRANKING" and d.elapsedMs < 12000 do step(100) end
    assert(rt.status == "PASSED" and d.marginC >= 0 and d.airC < d.ignitionC)
    assert(d.heatC > 0 and d.progress == 1 and d.result == "CATCH")
    assert(s.starterDebugLast == d and d.batterySoc == s.batterySoc and d.batteryTempC == -20)
    AdvancedDamageSystem.starterDebug = nil
end

-- A conventional pump works stroke by stroke. The rail fills against return
-- leakage, so two otherwise startable faults can prevent injection together.
do
    local function sample(options, temp)
        local rt, step = start(temp or -15, 1, nil, nil, options.rail, nil, options)
        local d = rt.drive
        for i = 1, 50 do if not d.caught then step(100) end end
        assert(not d.fuel.commandFault, "fuel faults cannot also cause unrelated control cuts")
        return d
    end
    local pump = "HIGH_PRESSURE_FUEL_PUMP_FAILURE"
    local healthy = sample({rail=true})
    local worn = sample({rail=true, pump=0.01, injectors=0.01})
    local weak = sample({rail=true, fault=pump, damage=0.5})
    local spray = sample({rail=true, injectorDamage=0.6})
    local both = sample({rail=true, fault=pump, damage=0.5, injectorDamage=0.6})
    assert(healthy.fuel.kind == "commonRail" and healthy.fuel.ready)
    assert(worn.fuel.pump < 1 and worn.fuel.spray < healthy.fuel.spray)
    assert(weak.fuel.ready and spray.fuel.ready and not both.fuel.ready)
    assert(both.fuel.pressureBar < weak.fuel.pressureBar and both.result == "LOW FUEL PRESSURE")
    assert(spray.fuel.penaltyC > weak.fuel.penaltyC and spray.marginC < weak.marginC)
    assert(both.fuel.delivery == 0 and both.fuel.unburned == 0 and both.fuel.mistCode == 1)
    local cold = sample({rail=false, fault=pump, damage=0.7}, -20)
    local warm = sample({rail=false, fault=pump, damage=0.7}, 40)
    assert(cold.fuel.kind == "mechanical" and cold.result == "LOW FUEL PRESSURE")
    assert(warm.fuel.ready and warm.caught and warm.fuel.pressureBar > cold.fuel.pressureBar)
    local filter = sample({rail=true, clog=0.97}, 40)
    assert(filter.fuel.restriction > 0.8 and not filter.fuel.ready and not filter.caught)
end

-- Fuel loss is independent of compression heating. Equivalent soot time does
-- not grow while dry. Resuming the same crank must not reuse a stale shutoff.
do
    local rt, step, s, v = start(-15, 1)
    local d = rt.drive
    v.getConsumerFillUnitIndex = function() return 1 end
    local level = 0
    v.getFillUnitFillLevel = function() return level end
    v.getFillUnitCapacity = function() return 100 end
    local initial = d.fuel.fueledMs
    for i = 1, 240 do step(100) end
    assert(d.marginC > 0 and d.result == "NO FUEL" and d.fireCount == 0 and d.fuel.fueledMs == initial)
    level = 50
    s.components.highPressureFuelPump.installed = false
    step(100)
    assert(d.result == "NO FUEL" and rt.mistCode == 1)
    s.components.highPressureFuelPump.installed = true
    for i = 1, 3 do step(100) end
    assert(d.fuel.ready and d.fireCount > 0 and rt.mistCode > 1)
    for i = 1, 30 do if not d.caught then step(100) end end
    assert(d.caught and s.pendingCrankMs < 2000)
end

-- Releasing the key retains priming separately from shaft speed and heat.
-- Persist only air, never a pressurised rail, and drain back in game time.
do
    local env = g_currentMission.environment
    local leak = "FUEL_LINE_AIR_LEAK"
    local rt, step, s, v = start(-15, 1, nil, nil, true, nil, {rail=true, fault=leak, damage=0.7})
    local first = rt.drive.fuel
    assert(first.air > 0.65 and first.blocked == "AIR LOCK")
    for i = 1, 20 do step(100) end
    assert(first.air < 0.5 and first.pressureBar > 100)
    P.cancelStarterCranking(v, id)
    local xml = {}
    function xml:setValue(k, value) self[k] = value end
    function xml:getValue(k, default) return self[k] or default end
    P.saveState(v, xml, "ads")
    local loaded = makeVehicle(false)
    P.loadState(loaded, xml, "ads")
    local history = loaded.spec_AdvancedDamageSystem.dieselPrime
    assert(history.air == first.air and not history.pressure)
    xml["ads#fuelLineAir"] = nil
    P.loadState(loaded, xml, "ads")
    assert(not loaded.spec_AdvancedDamageSystem.dieselPrime, "old saves need no air field")
    v:startMotor(false)
    step(100)
    local retry = rt.drive.fuel
    assert(retry ~= first and retry.air < first.air and retry.pressureBar > 100)
    P.cancelStarterCranking(v, id)
    env.dayTime = 10 * 3600000
    v:startMotor(false)
    step(100)
    assert(rt.drive.fuel.air > 0.65 and rt.drive.fuel.pressureBar < 50)
    for i = 1, 100 do step(100) end
    assert(rt.drive.fuel.ready and rt.drive.fuel.air < 0.2)
    P.cancelStarterCranking(v, id)
    ADS_DieselFuel.onStopped(v)
    local hot = ADS_DieselFuel.beginCrank(v, "commonRail", true)
    assert(hot.air == 0 and hot.pressureBar > hot.minimumBar)
    g_currentMission.time = g_currentMission.time + 20000
    assert(ADS_DieselFuel.beginCrank(v, "commonRail", true).pressureBar < 1)
    v:removeBreakdown(leak)
    assert(not s.dieselPrime)
    env.dayTime = nil
end

-- A single firing really moves the shaft. If fuel then disappears, its
-- angular impulse is lost, not banked as progress toward a timed start.
do
    local rt, step, s, v = start(-20, 1, nil, nil, false)
    local d = rt.drive
    while d.fireCount == 0 and d.elapsedMs < 60000 do step(10) end
    assert(d.fireCount == 1 and d.fireRpm > 0 and d.lastKickRpm == d.fireRpm)
    assert(d.rpm > d.targetRpm and d.pulses > 0 and d.progress > 0 and not d.caught)
    local rpm, progress, turns, heat = d.rpm, d.progress, d.turns, d.heatC
    s.components.highPressureFuelPump.installed = false
    step(100)
    assert(d.turns - turns > d.targetRpm / 600 and d.rpm < rpm and d.progress < progress)
    for i = 1, 50 do step(100) end
    assert(d.fireCount == 1 and d.pulses == 0 and d.fireRpm < 0.1 and d.heatC > heat)
    assert(not d.caught and rt.status == "CRANKING" and d.fuel.mistCode == 1)
    s.components.highPressureFuelPump.installed = true
    while not d.caught and not d.stalled and d.elapsedMs < 90000 do step(100) end
    assert(d.caught and d.fireCount > 2 and d.rpm >= d.catchRpm)
end

-- Identical shaft, injectors and random sequence. Late combustion should
-- soften the run-up without delaying the first firing or imposing a timer.
do
    local cfg = ADS_Config.COMPONENTS.HARD_START.COMBUSTION
    local loss = cfg.LATE_BURN_LOSS
    local function run(temp, penalty)
        cfg.LATE_BURN_LOSS = penalty
        local rt, step = start(temp, 1, nil, nil, true, nil, {ambient=0, injectorDamage=0.60})
        local d = rt.drive
        local first, kick, second
        while not d.caught and not d.stalled and d.elapsedMs < 60000 do
            step(100)
            if not first and d.fireCount > 0 then first, kick = d.elapsedMs, d.lastKickRpm end
            if not second and d.fireCount > 1 then second = d.elapsedMs end
        end
        cfg.LATE_BURN_LOSS = loss
        assert(d.caught and second and d.fireCount > 2)
        return first, kick, d.elapsedMs - second, d.fireCount
    end
    local first, kick, afterPair, count = run(-20, 0)
    local cold, softer, buildup, fires = run(-20, loss)
    assert(cold == first and softer > 0 and softer < kick)
    assert(buildup > afterPair and fires > count, "two early firings no longer force a rapid takeover")
    local _, warmKick, warmTime = run(40, 0)
    local _, hotKick, hotTime = run(40, loss)
    assert(hotKick == warmKick and hotTime == warmTime, "warm starts keep full work")
    assert(start(-20, 1, nil, nil, true, 1).drive.lateBurnLoss == 0)
end

-- Four-cylinder mechanical diesel with healthy injectors. Recreate the
-- observed 159 rpm, -8 C margin just before firing, then vary the draws.
-- Even a successful pair should usually leave room for missed strokes.
do
    local intermittent = 0
    for i = 1, 32 do
        local d = start(-20, 0.96, nil, nil, false, nil, {ambient=-0.5}).drive
        d.targetRpm = 159
        d.randomState = 332598
        ADS_DieselStart.advance(d, 14500 - d.elapsedMs)
        assert(d.fireCount == 0 and d.strokeCount == 76 and math.abs(d.marginC + 8) < 1)
        d.randomState = d.randomState + 7919 * (i - 1)
        local second, stroke
        while not d.caught and not d.stalled and d.elapsedMs < 35000 do
            ADS_DieselStart.advance(d, 50)
            if not second and d.fireCount == 2 then second, stroke = d.elapsedMs, d.strokeCount end
        end
        assert(d.caught and second, "healthy diesel must still take over")
        local misses = d.strokeCount - stroke - (d.fireCount - 2)
        if misses >= 2 and d.elapsedMs - second >= 1000 then intermittent = intermittent + 1 end
    end
    assert(intermittent >= 24, "cold firing became continuous immediately after the first pair")
end

-- A new frame partition cannot generate new firing chances. Each real hit
-- travels at most once in the existing pitch packet, including the final one.
do
    local function run(dt, size)
        local rt, step = start(-15, 1, nil, nil, false, nil, {size=size})
        local d = rt.drive
        local packets, count, previous = 0, 0, 0
        local released, soot
        local send = ADS_EffectSyncEvent.send
        g_server = {}
        ADS_EffectSyncEvent.send = function(_, event, status, rpm, data)
            if event == "STARTER_SOOT" then
                assert(status == "RELEASE" and not soot and released == d.elapsedMs,
                    "one soot cue immediately after signed release RPM")
                soot = data
            elseif event == "STARTER_PITCH" then
                if rpm < 0 and not released then released = d.elapsedMs end
                assert(data >= 0 and data < 2147483648)
                local packed = math.floor(data / 32)
                if packed > 0 then
                    packets = packets + 1
                    assert(packed == d.pulses and math.abs(math.abs(rpm) - d.rpm) <= 0.5)
                    assert((rpm < 0) == (d.runUp == true))
                end
                while packed > 0 do
                    assert(packed % 256 >= 16)
                    count, packed = count + 1, math.floor(packed / 256)
                end
            end
        end
        while not d.caught and not d.stalled and d.elapsedMs < 60000 do
            previous = d.fireCount
            step(dt)
            assert((d.fireCount > previous) == (d.pulses > 0))
        end
        ADS_EffectSyncEvent.send, g_server = send, nil
        assert(d.caught and packets > 0 and count == d.fireCount)
        assert(soot == math.floor(d.fuel.fueledMs + rt.retainedSmokeMs + 0.5) and released < d.elapsedMs)
        assert(d.strokeCount == math.floor(d.turns * d.cylinders / 2))
        return d
    end
    local a, b = run(47, "L"), run(100, "L")
    assert(a.fireCount == b.fireCount and a.cylinders == 6 and a.turns == b.turns and a.rpm == b.rpm)
    assert(run(100, "M").cylinders == 4)
end

do
    local rt, step = start(40, 1, nil, nil, true, nil, {injectorDamage=0.5})
    local d = rt.drive
    step(4000)
    assert(d.caught and d.elapsedMs < 4000 and d.pulses > 0, "a hitch keeps the actual last impulses")
end

-- Physical scenarios use the same held key, thermal history and battery
-- integrator as ordinary starts. Exercise the console parser and teardown.
do
    dofile("scripts/core/ADS_TestLabTools.lua")
    local commands = AdvancedDamageSystem.ConsoleCommands
    local previousPlayer, info = g_localPlayer, g_currentMission.missionDynamicInfo
    local _, step, s, v = start(-8, 0.82, nil, nil, true, nil, {rail = true})
    local function release()
        s.isCranking, s.startButtonHeld = false, false
        P.resetStarterAttempt(v)
    end
    release()
    v.isUnderService = function() return false end
    v.getFullName = function() return "Test diesel" end
    g_localPlayer = {getCurrentVehicle = function() return v end}
    g_currentMission.missionDynamicInfo = {isMultiplayer = true}
    local realFaults, realParts, realSupplies = s.activeBreakdowns, s.components, s.consumables
    local charge, stored, overrides = s.batteryChargeAh, s.coldCrankProgress, s.electricalLabOverrides
    local function original()
        assert(not s.startSim and s.activeBreakdowns == realFaults and s.components == realParts)
        assert(s.consumables == realSupplies and s.electricalLabOverrides == overrides)
        assert(s.batterySoc == 0.82 and s.batteryChargeAh == charge and s.batteryTempC == -8)
        assert(s.rawEngineTemperature == -8 and ADS_Thermal.getEnvironmentTemperature(v) == -8)
        assert(s.coldCrankProgress == stored and not s.dieselAfterStart and not s.dieselRunningHeat and not s.starterTest)
    end

    commands:startSim("cold -20")
    original()
    g_currentMission.missionDynamicInfo.isMultiplayer = false
    commands:startSim("cold", "-20", "battery=-5", "soc=65%", "injector=50", "pump=25")
    local sim = s.startSim
    assert(sim and not s.starterTest and not s.coldCrankProgress and not s.electricalLabOverrides)
    assert(s.batterySoc == 0.65 and s.batteryTempC == -5 and s.rawEngineTemperature == -20)
    assert(ADS_Thermal.getEnvironmentTemperature(v) == -20 and s.activeBreakdowns ~= realFaults)
    assert(not realFaults.INJECTOR_SET_FAILURE and s.activeBreakdowns.INJECTOR_SET_FAILURE.breakdownProgress == 0.5)
    assert(s.activeBreakdowns.HIGH_PRESSURE_FUEL_PUMP_FAILURE.breakdownProgress == 0.25)
    for _, bad in ipairs({"warm soc=101", "cold -80", "warm duration=4", "starter=20 starter=30", "warm grid=80"}) do
        commands:startSim(bad)
        assert(s.startSim == sim and s.batterySoc == 0.65)
    end
    s.components.starterMotor.resource = 0.99
    s.consumables.battery.health = 0.99
    assert(realParts.starterMotor.resource == 1 and realSupplies.battery.health == 1)
    local function engage()
        s.startButtonHeld = true
        v:startMotor(false)
        step(100)
        local runtime = s.effectRuntime[id]
        assert(runtime.drive and not runtime.crankDurationMs)
        return runtime.drive
    end
    local shaft = engage()
    assert(shaft.fuel.nozzleLoss > 0 and shaft.fuel.pump < 1 and shaft.ambientC == -20)
    for i = 1, 8 do step(250); E.updateBatteryChargingModel(v, 250) end
    assert(s.batterySoc < 0.65 and shaft.heatC > 0)
    commands:startSim("warm")
    assert(s.startSim == sim)
    release()
    assert(engage().retainedHeatC > 0)
    release()
    commands:startSim("repeat")
    assert(s.startSim ~= sim and not s.coldCrankProgress and s.batterySoc == 0.65)
    assert(s.components.starterMotor.resource == 1 and s.consumables.battery.health == 1)
    commands:startSim("warm soc=0")
    assert(s.activeBreakdowns.DEAD_BATTERY and s.systemVoltageV == 0 and not s.activeBreakdowns.INJECTOR_SET_FAILURE)
    commands:startSim("engine=-20 ambient=-20 battery=-20 soc=100")
    assert(not s.activeBreakdowns.DEAD_BATTERY and s.systemVoltageV > 0)
    local physical = engage()
    for i = 1, 450 do
        if v.started then break end
        step(100)
        if i % 3 == 0 then E.updateBatteryChargingModel(v, 300) end
    end
    assert(physical.caught and v.started and s.dieselAfterStart and physical.afterStart == s.dieselAfterStart)
    commands:startSim("status")
    ADS_DieselStart.updateAfterStart(v, 10000, 0)
    assert(s.dieselRunningHeat and not s.dieselAfterStart)
    commands:startSim("reset")
    original()
    -- The fixture substitutes a flag for Motorized.setMotorState(ON).
    v.started, s.physicalStarterReleased, s.starterReleaseMs = false, nil, nil
    release()
    commands:startSim("cold -20 air=50")
    assert(engage().fuel.leak == 0.5)
    AdvancedDamageSystem.onLeaveVehicle(v, true)
    original()

    -- A save during cranking must restore the real data before the very
    -- first serializer, even if the driver never released the start key.
    s.isCranking = false
    commands:startSim("warm 75 injector=55 soc=50")
    engage()
    local ads = AdvancedDamageSystem
    local flush, locked, box = ads.flushInactiveSimulation, ads.getIsExclusionLockedByDefault, ADS_VehicleToolBox
    ads.flushInactiveSimulation = function() original() end
    ads.getIsExclusionLockedByDefault = function() return true end
    ADS_VehicleToolBox = {saveState = function() original() end}
    ads.saveToXMLFile(v, {}, "vehicle")
    original()
    ads.flushInactiveSimulation, ads.getIsExclusionLockedByDefault, ADS_VehicleToolBox = flush, locked, box
    g_localPlayer, g_currentMission.missionDynamicInfo = previousPlayer, info
end

-- The two standalone supply faults have no repair owner. Exercise the
-- actual console path rather than assigning a synthetic component.
do
    local rt, step, s, v = start(-15, 1)
    P.cancelStarterCranking(v, id)
    local commands = AdvancedDamageSystem.ConsoleCommands
    g_currentMission.getIsServer = function() return true end
    commands.getTargetVehicle = function() return v end
    v.getFullName = function() return "Test diesel" end
    for _, fault in ipairs({"FUEL_LINE_AIR_LEAK", "FUEL_FILTER_CLOGGING"}) do
        commands:addBreakdown(fault, "0.60")
        assert(s.activeBreakdowns[fault].breakdownProgress == 0.6)
        v:startMotor(false)
        step(100)
        local f = rt.drive.fuel
        assert(f.leak == 0.6 or f.restriction == 0.6)
        P.cancelStarterCranking(v, id)
        commands:removeBreakdown(fault)
        assert(not s.activeBreakdowns[fault] and not s.dieselPrime)
    end
end

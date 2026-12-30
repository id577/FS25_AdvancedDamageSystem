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
    if options.size then s.vehicleProfile.machineSize = options.size end
    if options.rail then s.vehicleProfile.isYearKnown, s.vehicleProfile.year = true, 2025 end
    if options.clog then s.consumables.fuelFilter = {clogging = options.clog, installed = true} end
    s.electricalLabOverrides = {freezeCharge = 1, batteryTempC = temp}
    for i = 1, 10 do
        g_currentMission.time = g_currentMission.time + 250
        E.updateBatteryChargingModel(v, 250)
        P.syncRuntimeStates(v, 250)
    end
    if options.fault then
        s.activeBreakdowns[options.fault] = {breakdownProgress = options.damage}
    end
    if options.injectorDamage then
        s.activeBreakdowns.INJECTOR_SET_FAILURE = {breakdownProgress = options.injectorDamage}
    end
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
    local function step(dt)
        g_currentMission.time = g_currentMission.time + dt
        s.isCranking = true
        s.activeFunctions[id](v, dt)
    end
    step(100)
    assert(rt.drive and not rt.crankDurationMs)
    return rt, step, s, v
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
local normal, rpm = measure(-15, 1)
local premium, fast = measure(-15, 1, "PREMIUM")
local cheap, slow = measure(-15, 1, "LIZARD")
assert(premium < normal and normal < cheap and slow < rpm and rpm < fast)
assert(measure(-10, 1) < normal and measure(-20, 1) > normal)
assert(measure(-15, 1, nil, nil, false) > normal)
assert(measure(-15, 1, nil, 0.8) > normal)
assert(math.abs(measure(-15, 1, nil, nil, nil, 47) - normal) <= 150, "elapsed dt governs integration")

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
    local rt, step, s, v = start(-15, 0.96, nil, nil, false, nil, {ambient=-0.5, injectorDamage=0.8})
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

-- The host continues from the physical catch only after FS accepts it.
-- All measurements below use the production starter and fuel system.
do
    local function catch(temp, opts, mode)
        local rt, step, s, v = start(temp, 1, nil, nil, false, nil, opts)
        local drive = rt.drive
        AdvancedDamageSystem.starterDebug = v
        while rt.status == "CRANKING" and drive.elapsedMs < 80000 do step(100) end
        assert(rt.status == "PASSED" and not s.dieselAfterStart and rt.caughtDrive == drive)
        if mode then
            v.getMotorState = function(self) return self.mode or MotorState.OFF end
            v.startMotor = function(self) self.mode = mode end
        end
        step(ADS_Config.COMPONENTS.HARD_START.MOTOR_START_DELAY_MS)
        AdvancedDamageSystem.starterDebug = nil
        assert(not rt.caughtDrive and not rt.drive and s.starterDebugLast == drive)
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
    update(v, 100)
    assert(d.elapsedMs <= 40 and d.strokes > 0)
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
    assert(d.rpm < 1200 and d.rpm == 1200 * (1 - d.speedLoss) and d.wallRiseC > drive.wallRiseC)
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

    local function settle(temp, dt)
        local cab, state, saved, sample = catch(temp)
        for i = 1, math.ceil(45000 / dt) do
            update(cab, dt)
            if sample.stable then break end
        end
        assert(sample.stable and not state.dieselAfterStart and saved.afterStart == sample)
        assert(sample.heatC > saved.heatC and sample.burned > 0 and sample.unburned > 0)
        local strokes = sample.strokes
        update(cab, 3000)
        assert(sample.strokes == strokes and cab.started, "settled engines do no more work")
        return sample
    end
    local mild, cold, split = settle(-5, 100), settle(-15, 100), settle(-15, 47)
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
    update(v, 1000)
    assert(d.burned == burned and d.unburned == unburned and d.misses > misses and not d.fuel.ready)
    assert(v.started and not d.stable, "diagnostics cannot stop a running motor")
    s.components.highPressureFuelPump.installed = true
    update(v, 1000)
    assert(d.burned > burned and d.fuel.ready)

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
    d.control = 0
    update(v, 100)
    assert(sent == 2 and dose > 0 and dose <= 1)
    assert(drop == ADS_Config.COMPONENTS.HARD_START.AFTER_START.MISS.MAX_DROP and not s.dieselMiss)
    local low = d.rpm
    d.control, s.dynamicMotorLoad = 1, 1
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
    v.isClient, d.control = true, 0
    for _ = 1, 4 do
        update(v, 100)
        AdvancedDamageSystem.onPostUpdate(v, 100)
    end
    assert(rendered == 4)
    ADS_DieselStart.clearMiss(v)
    ADS_Audio, ADS_ExhaustPuffs, ADS_Consumables.updateRadiatorFanDustPresentation = audio, exhaust, dust

    v, s, drive, d = catch(-10, {injectorDamage = 0.7})
    update(v, 30000)
    assert(d.misses > cold.misses and not d.stable and d.fuel.spray < 0.7)
    assert(s.dieselAfterStart == d and v.started and d.unburned > 0)
    s.activeBreakdowns.INJECTOR_SET_FAILURE = nil
    update(v, 5000)
    assert(d.stable and not s.dieselAfterStart, "recovery follows current injection quality")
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
        assert(worn.control == fresh.control, "compression loss cannot also cause control cuts")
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
        assert(d.control == 1, "fuel faults cannot also cause unrelated control cuts")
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
    local cold = sample({rail=false, fault=pump, damage=0.7})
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
        local send = ADS_EffectSyncEvent.send
        g_server = {}
        ADS_EffectSyncEvent.send = function(_, event, _, rpm, data)
            if event == "STARTER_PITCH" then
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

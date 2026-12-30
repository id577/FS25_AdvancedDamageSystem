-- Server-side four-stroke diesel start. The starter and combustion contribute
-- separately to shaft speed. Each compression stroke samples the shared charge,
-- injection and cylinder scatter. A successful burn adds angular impulse and
-- residual heat before the next stroke. Late cold burns transfer less work
-- to the shaft, and reliable firing needs sustained temperature across
-- successive compressions. After starter release, combustion alone must
-- carry the flywheel into the idle band. After native ON, follow the real
-- shaft until combustion settles. Lost power strokes slow the simulated
-- flywheel and drive local gauges, audio and mist without changing gearbox
-- limits, tank consumption or start eligibility. No strokes run on parked vehicles
-- or remote clients. Only heat and fuel priming survive a failed attempt.
-- This reduced model uses a common mean charge, not individual gas dynamics.

ADS_DieselStart = ADS_DieselStart or {}
local M = ADS_DieselStart

local function leakage(parts, faults, partId, faultId, wearScale, faultScale)
    local part = parts and parts[partId]
    local threshold = ADS_Config.RUNTIME_STATES.COLD_ENGINE.WEAR_START
    local wear = math.clamp((1 - (part and part.resource or 1) - threshold) / (1 - threshold), 0, 1)
    local fault = faults and faults[faultId]
    local damage = math.clamp(fault and fault.breakdownProgress or 0, 0, 1)
    -- Wear and the corresponding breakdown can describe the same leaking path.
    return math.max(wear * wear * wearScale, damage * damage * faultScale)
end

function M.getOilDrag(spec, temp)
    local cfg = ADS_Config.COMPONENTS.HARD_START.DRIVE
    local oil = spec.consumables and spec.consumables.motorOil
    local frost = ADS_Config.COMPONENTS.HARD_START.DIESEL_FULL_EXTRA_C
    return cfg.COLD_DRAG * 2 ^ (math.clamp(frost - temp, -90, 20) / cfg.DRAG_INTERVAL_C)
        * (oil and cfg.OIL_DRAG[oil.tier] or 1)
        * (1 + cfg.AGED_OIL_DRAG * (1 - (oil and oil.quality or 1)))
end

local function runningLoss(d, run)
    return run.FRICTION + run.COMPRESSION_LOSS * d.compression + run.OIL_LOSS * d.drag
end

local function applyStartingAid(d, heat, grid, cycle, peak)
    local start = ADS_Config.COMPONENTS.HARD_START
    local cfg = start.COMPRESSION
    d.heater = heat
    local threshold = ADS_Config.RUNTIME_STATES.COLD_ENGINE.DIESEL_THRESHOLD_C
    local cold = math.clamp((threshold - d.engineC) / (threshold - start.DIESEL_FULL_EXTRA_C), 0, 1)
    d.unheatedColdShare = cold
    d.coldStartShare = cold * math.max(0, 1 - heat)
    d.lateBurnLoss = start.COMBUSTION.LATE_BURN_LOSS * d.coldStartShare
    -- Long frost cycles supply more energy. A wear-induced delay cannot
    -- increase this benefit. A hot plug tip remains effective locally as
    -- it cools, while bulk inlet heating follows the remaining heat directly.
    local seconds = cycle or 0
    d.unheatedIntakeC = d.ambientC + (d.engineC - d.ambientC) * cfg.WALL_SHARE
    d.intakeC = d.unheatedIntakeC + (grid and heat * seconds * cfg.INTAKE_C_PER_S or 0)
    d.glowC = grid and 0 or math.sqrt(heat * (peak or 0)) * seconds * cfg.GLOW_C_PER_S
    d.baseIgnitionC = cfg.IGNITION_C + (d.mechanical and cfg.MECHANICAL_EXTRA_C * math.max(0, 1 - heat) or 0)
    d.ignitionC = d.baseIgnitionC
end

function M.initialize(vehicle, d, retainedHeat)
    local spec = vehicle.spec_AdvancedDamageSystem
    local cfg = ADS_Config.COMPONENTS.HARD_START.COMPRESSION
    local rings = leakage(spec.components, spec.activeBreakdowns, "cylinderPistonCranktrain",
        "CYLINDER_PISTON_CRANKTRAIN_FAILURE", cfg.RING_WEAR_LEAK, cfg.RING_FAULT_LEAK)
    local valves = leakage(spec.components, spec.activeBreakdowns, "cylinderHeadValveTrain",
        "CYLINDER_HEAD_VALVE_TRAIN_FAILURE", cfg.VALVE_WEAR_LEAK, cfg.VALVE_FAULT_LEAK)
    d.leak = cfg.BASE_LEAK + rings + valves
    -- Lower trapped mass reduces the compressive part of shaft resistance.
    -- The oil drag and the starting position sampled on engagement stay intact.
    d.compression = d.compression * (1 - cfg.LOAD_SHARE * (1 - math.exp(-rings - valves)))
    d.ambientC = ADS_Thermal.getEnvironmentTemperature(vehicle, d.engineC)
    if d.fuel then
        d.mechanical = d.fuel.kind == "mechanical"
    else
        d.mechanical = not ADS_Electrical.hasElectronicEngineControl(vehicle)
    end
    applyStartingAid(d, ADS_GlowPlugs.getStoredHeat(vehicle))
    d.minPressureBar = cfg.MIN_PRESSURE_BAR
    d.retainedHeatC = math.clamp(retainedHeat, 0, cfg.HEAT_LIMIT_C)
    d.heatC = d.retainedHeatC
    local fire = ADS_Config.COMPONENTS.HARD_START.COMBUSTION
    d.cylinders = ADS_VehicleProfile.getCrankingCylinderCount(vehicle)
    d.strokeTurns = 2 / d.cylinders
    d.stabilityGain = 1 - math.exp(-d.strokeTurns / fire.STABILITY_TURNS)
    d.nextStroke = d.strokeTurns
    d.fireCount, d.strokeCount, d.lastKickRpm = 0, 0, 0
    d.fireRpm, d.starterRpm, d.progress = 0, 0, 0
    d.catchRpm = fire.CATCH_RPM
    local run = ADS_Config.COMPONENTS.HARD_START.RUN_UP
    local motor = vehicle.getMotor and vehicle:getMotor()
    local idle = motor and tonumber(motor.minRpm)
    d.idleRpm = idle and idle > d.catchRpm and idle or run.IDLE_FALLBACK_RPM
    d.control = math.max(fire.MIN_CONTROL, fire.CONTROL_SCALE / (fire.CONTROL_SCALE + (d.controlFault or 0)))
    d.randomState = math.floor(math.random() * 2147483645) + 1
    d.remainderMs, d.lastBurn = 0, 0
    d.wallRiseC = 0
    d.hits = {}
end

-- A long failed attempt must not preserve the heater's initial output.
function M.refreshStartingAid(vehicle, d)
    local heat, grid, cycle, peak = ADS_GlowPlugs.getStoredHeat(vehicle)
    if heat == d.heater then return false end
    applyStartingAid(d, heat, grid, cycle, peak)
    return true
end

-- Leaks and wall losses have more time to act at low rpm. Use Kelvin for
-- T2/T1 = r^(n-1). The corresponding absolute pressure is p1 * r^n.
local function compression(d, rpm, cfg)
    local exposure = cfg.REFERENCE_RPM / math.max(rpm, 1)
    local seal = math.exp(-d.leak * exposure)
    local ratio = 1 + (cfg.RATIO - 1) * seal
    local gain = ratio ^ math.max(0, cfg.POLYTROPIC_N - 1 - cfg.WALL_LOSS * exposure)
    return seal, ratio, gain, cfg.INTAKE_BAR * ratio * gain
end

-- A small share of compression work warms the next charge. The finite
-- store and heat loss to the block give a speed-dependent equilibrium.
local function heatBalance(d, rpm, gain, cfg)
    local rise = (273.15 + d.intakeC) * (gain - 1)
    local input = cfg.HEAT_PER_TURN * rpm / 60 * rise / 400
    local loss = input / cfg.HEAT_LIMIT_C + cfg.HEAT_LOSS_PER_S
    return input / math.max(loss, 0.000001), loss
end

-- One draw per compression, never per frame. Keep the sequence local so
-- muted clients, extra HUD updates and unrelated effects cannot change it.
local function nextSample(d)
    d.randomState = d.randomState * 16807 % 2147483647
    return d.randomState / 2147483647
end

local function ignitionChance(d, cfg, quality, stableMarginC, coldShare)
    local stability = math.clamp(stableMarginC / cfg.FULL_WORK_MARGIN_C, 0, 1)
    local reliability = 1 - coldShare * (1 - cfg.MARGINAL_FIRE_CHANCE) * (1 - stability)
    return d.control * math.min(quality ^ 4, reliability) * (1 - cfg.MISFIRE_SHARE * d.fuel.nozzleLoss ^ 2)
end

-- One common ignition decision both before and after the starter hands off.
local function sampleBurn(d, start, quench)
    local f, cfg = d.fuel, start.COMBUSTION
    local cylinder = d.strokeCount % d.cylinders
    d.strokeCount = d.strokeCount + 1
    d.lastBurn, d.fireChance = 0, 0
    local sample = nextSample(d)
    -- One kick improves compression immediately, but cannot warm every
    -- chamber at once. Follow rising margins in shaft turns, including
    -- missed strokes. A loss of speed or heat takes effect immediately.
    if d.fireCount == 0 or d.marginC < d.stableMarginC then
        d.stableMarginC = d.marginC
    else
        d.stableMarginC = d.stableMarginC + (d.marginC - d.stableMarginC) * d.stabilityGain
    end
    if not f.ready or f.spray < start.FUEL.MIN_SPRAY or d.rpm < d.minimum
        or d.pressureBar < d.minPressureBar then return end

    -- Repeatable differences between cylinders plus cycle-to-cycle variation.
    -- A marginal charge can produce a weak isolated burn before the mean
    -- charge is hot enough for a continuous sequence.
    local bias = cfg.CYLINDER_SPREAD_C * (2 * cylinder + 1 - d.cylinders) / d.cylinders
    local margin = d.marginC + bias
    local quality = math.clamp(1 + margin / cfg.SCATTER_C, 0, 1)
    d.fireChance = ignitionChance(d, cfg, quality, d.stableMarginC, d.coldStartShare)
    if quench then d.fireChance = d.fireChance * (1 - start.AFTER_START.COLD_MISS_SHARE * quench) end
    if sample >= d.fireChance then return end
    d.lastBurn = quality ^ 3
    if quench then d.lastBurn = d.lastBurn * (1 - start.AFTER_START.COLD_BURN_LOSS * quench) end
    return margin, quality
end

local function addBurnHeat(d, start, energy)
    d.heatC = math.min(start.COMPRESSION.HEAT_LIMIT_C, d.heatC + start.COMBUSTION.HEAT_C * energy * 4 / d.cylinders)
    d.wallRiseC = d.wallRiseC + start.AFTER_START.WALL_HEAT_C * energy * 4 / d.cylinders
end

local function compressStroke(d, start, time)
    local f, cfg = d.fuel, start.COMBUSTION
    local margin, quality = sampleBurn(d, start)
    if not margin then return end
    local energy = f.delivery * f.spray * d.lastBurn
    -- Late combustion leaves less expansion travel. Keep its heat and audible
    -- stroke while the shaft gains progressively more work with thermal margin.
    -- Blend the loss in with burn quality. Tiny isolated burns are already
    -- weak, and the strongest correction belongs at the threshold itself.
    local work = 1 - d.lateBurnLoss * quality * (1 - math.clamp(margin / cfg.FULL_WORK_MARGIN_C, 0, 1))
    local impulse
    if d.runUp then
        -- Expansion work adds to squared speed (flywheel energy). Distribute
        -- full-load acceleration across the actual firing order. The governor
        -- trims the dose when the next burn would overshoot idle.
        local run = start.RUN_UP
        local gain = 120 * d.strokeTurns * run.FULL_LOAD * math.sqrt(f.delivery) * f.spray * d.lastBurn * work
        local headroom = d.idleRpm ^ 2 - d.rpm ^ 2
        if headroom <= 0 or gain <= 0 then
            d.lastBurn = 0
            return
        end
        energy = energy * math.min(1, headroom / gain)
        impulse = math.sqrt(d.rpm ^ 2 + math.min(gain, headroom)) - d.rpm
    else
        impulse = cfg.IMPULSE_RPM * 4 / d.cylinders * math.sqrt(f.delivery * f.spray) * d.lastBurn * work
    end
    d.lastKickRpm = impulse
    d.fireRpm = d.fireRpm + impulse
    d.rpm = d.starterRpm + d.fireRpm
    d.fireCount = d.fireCount + 1
    addBurnHeat(d, start, energy)

    local index = (d.fireCount - 1) % 3 + 1
    d.hits[index] = time
    d.hits[index + 3] = math.clamp(math.floor(math.sqrt(energy) * 15 + 0.5), 1, 15)
    if d.runUp then
        -- At least one complete four-stroke cycle without starter torque.
        d.caught = d.turns >= d.releaseTurns + 2 and d.rpm >= d.idleRpm * start.RUN_UP.IDLE_SHARE
    elseif d.fireCount > 1 and d.rpm >= d.catchRpm and d.fireRpm >= d.minimum and d.marginC >= 0 then
        -- The overrunning clutch releases without destroying shaft momentum.
        local run = start.RUN_UP
        d.runLoss = runningLoss(d, run)
        d.runUp, d.releaseTurns = true, d.turns
        d.releaseMs = d.elapsedMs - d.remainderMs + time + cfg.STEP_MS
        d.starterRpm, d.amps, d.fireRpm = 0, 0, d.rpm
    end
end

local function updateCharge(d, gain, turns, dt, released)
    d.airC = (273.15 + d.intakeC + d.heatC) * gain - 273.15
    ADS_DieselFuel.advanceCrank(d.fuel, d.rpm, turns, d.turns, dt, released)
    d.ignitionC = d.baseIgnitionC + d.fuel.penaltyC
    d.marginC = d.airC + d.glowC - d.ignitionC
end

-- Resolve short pulses on a fixed shaft clock only during an active crank.
-- Carry the partial step across updates. Integrate both exponential speed
-- responses exactly over each step, including the turns between impulses.
function M.advance(d, dt)
    local start = ADS_Config.COMPONENTS.HARD_START
    local cfg, fire = start.COMPRESSION, start.COMBUSTION
    local step = fire.STEP_MS
    local wallDecay = math.exp(-start.AFTER_START.WALL_LOSS_PER_S * step / 1000)
    local response = 1 - math.exp(-step / d.tau)
    local coast = fire.COAST_MS / (1 + d.drag)
    local loss = 1 - math.exp(-step / coast)
    local interval = d.remainderMs + dt
    local remaining, prior = interval, d.fireCount
    d.pulses = 0
    while remaining >= step and not d.caught and not d.stalled do
        local turns
        if d.runUp then
            local nextRpm = math.max(0, d.rpm - d.runLoss * step / 1000)
            turns = (d.rpm + nextRpm) * step / 120000
            d.rpm, d.fireRpm = nextRpm, nextRpm
            -- Below firing speed there is no remaining source of torque.
            d.stalled = nextRpm < d.minimum
        else
            local delta = d.targetRpm - d.starterRpm
            turns = (d.targetRpm * step - delta * d.tau * response + d.fireRpm * coast * loss) / 60000
            d.starterRpm = d.starterRpm + delta * response
            d.fireRpm = d.fireRpm * (1 - loss)
            d.rpm = d.starterRpm + d.fireRpm
        end
        d.turns = d.turns + turns

        local gain
        d.seal, d.compressionRatio, gain, d.pressureBar = compression(d, d.rpm, cfg)
        local eq, cooling = heatBalance(d, turns * 60000 / step, gain, cfg)
        d.heatC = eq + (d.heatC - eq) * math.exp(-cooling * step / 1000)
        d.wallRiseC = d.wallRiseC * wallDecay
        updateCharge(d, gain, turns, step, d.runUp)
        -- Large cylinder counts can cross two firing positions in a single
        -- shaft step near idle. Only presentation has a bounded pulse history.
        while d.turns >= d.nextStroke and not d.caught do
            d.nextStroke = d.nextStroke + d.strokeTurns
            compressStroke(d, start, interval - remaining)
        end
        remaining = remaining - step
    end
    local finished = d.caught or d.stalled
    d.elapsedMs = d.elapsedMs + dt - (finished and remaining or 0)
    d.remainderMs = finished and 0 or remaining
    -- Pack at most three recent strokes, relative to the actual cutoff if
    -- the motor caught during a long frame. High nibble = strength, low = time.
    local first = math.max(0, interval - remaining - 160)
    for i = math.max(prior, d.fireCount - 3), d.fireCount - 1 do
        local index = i % 3 + 1
        local offset = d.hits[index] - first
        if offset >= 0 then
            d.pulses = d.pulses * 256 + d.hits[index + 3] * 16 + math.floor(offset / 10)
        end
    end
    if not d.marginC then return end
    local fuel = d.fuel
    if not fuel.ready then d.lastBurn = 0 end
    ADS_DieselFuel.evaluateBurn(fuel, d.lastBurn)
    local goal = d.runUp and d.idleRpm * start.RUN_UP.IDLE_SHARE or math.max(d.minimum, d.catchRpm - d.starterRpm)
    d.progress = d.caught and 1 or math.min(0.99, d.fireRpm / goal)
    d.result = d.caught and "CATCH" or d.stalled and "STALLED" or d.runUp and "RUN UP"
        or (d.rpm < d.minimum and (d.targetRpm < d.minimum and "LOW RPM" or "SPIN UP"))
        or (d.pressureBar < d.minPressureBar and "LOW PRESSURE")
        or fuel.blocked
        or (d.fireRpm >= 1 and "FIRING")
        or ((fuel.spray < start.FUEL.MIN_SPRAY or (d.marginC < 0 and d.marginC + fuel.penaltyC >= 0)) and "POOR SPRAY")
        or (d.marginC < 0 and "LOW TEMP") or "CRANKING"
end

-- ==========================================================
--                  COMBUSTION AFTER START
-- ==========================================================

-- Keep the final crank reading immutable. The new counters start at ON,
-- but injection pressure, shaft phase, heat and the local random stream
-- continue from the last successful compression.
function M.beginAfterStart(vehicle, drive)
    local spec = vehicle.spec_AdvancedDamageSystem
    local f = drive.fuel
    local d = {
        mechanical = drive.mechanical, compression = drive.compression, leak = drive.leak,
        control = drive.control, minimum = drive.minimum, minPressureBar = drive.minPressureBar,
        idleRpm = drive.idleRpm, engineC = drive.engineC, heatC = drive.heatC, wallRiseC = drive.wallRiseC,
        stableMarginC = drive.stableMarginC, stabilityGain = drive.stabilityGain,
        cylinders = drive.cylinders, strokeTurns = drive.strokeTurns, randomState = drive.randomState,
        turns = drive.turns, nextStroke = drive.nextStroke, lastStroke = drive.turns, partialMs = 0,
        fireCount = drive.fireCount, strokeCount = drive.strokeCount,
        elapsedMs = 0, strokes = 0, misses = 0, steadyTurns = 0, burned = 0, unburned = 0, speedLoss = 0,
        fuel = {kind = f.kind, rail = f.rail, pressureBar = f.pressureBar, minimumBar = f.minimumBar, air = f.air}
    }
    -- Leakage and the idle target belong to this start. Cache the reference
    -- compression for an unaided return to idle, even if the driver revs up.
    local cfg = ADS_Config.COMPONENTS.HARD_START.COMPRESSION
    local _, _, gain, pressure = compression(d, d.idleRpm, cfg)
    d.idleGain, d.idlePressure = gain, pressure
    d.idleIgnitionC = cfg.IGNITION_C + (d.mechanical and cfg.MECHANICAL_EXTRA_C or 0)
    -- A very short final solver step can have crossed a second firing slot.
    -- Only count slots ahead of the shaft when the native motor takes over.
    while d.nextStroke <= d.turns do d.nextStroke = d.nextStroke + d.strokeTurns end
    spec.dieselAfterStart = d
    if spec.starterDebugLast == drive then drive.afterStart = d end
end

local function runningStroke(d, start, dt, turns, gain, eq, cooling)
    local cfg, f = start.AFTER_START, d.fuel
    d.elapsedMs = d.elapsedMs + dt
    d.heatC = eq + (d.heatC - eq) * math.exp(-cooling * dt / 1000)
    d.wallRiseC = d.wallRiseC * math.exp(-cfg.WALL_LOSS_PER_S * dt / 1000)
    updateCharge(d, gain, turns, dt, true)

    -- The governor only needs to cover friction and current shaft load.
    -- A small idle dose is particularly vulnerable to cold surface losses
    -- even when the air at the end of compression is already hot enough.
    local capacity = math.sqrt(f.delivery) * f.spray
    local dose = capacity > 0 and math.min(1, d.demand / capacity) or 0
    local cold = ADS_Config.RUNTIME_STATES.COLD_ENGINE.DIESEL_THRESHOLD_C
    local wall = math.clamp((cold - d.engineC - d.wallRiseC) / (cold - start.DIESEL_FULL_EXTRA_C), 0, 1)
    local quench = wall * math.max(0, 1 - d.heater) * (1 - dose)
    sampleBurn(d, start, quench)
    d.strokes = d.strokes + 1
    if d.lastBurn > 0 then
        d.fireCount = d.fireCount + 1
    else
        d.misses = d.misses + 1
    end
    f.delivery = f.delivery * dose
    ADS_DieselFuel.evaluateBurn(f, d.lastBurn)
    addBurnHeat(d, start, f.burned)
    d.burned = d.burned + f.burned
    d.unburned = d.unburned + f.unburned

    -- Verify idle without temporary glow assistance or an extra dose under
    -- load. A lucky streak alone cannot hide a persistent injection fault.
    local idleLoss = wall * math.max(0, 1 - d.idleDemand)
    local idleMargin = (273.15 + d.unheatedIntakeC + d.heatC) * d.idleGain - 273.15 - d.idleIgnitionC - f.penaltyC
    local idleChance = ignitionChance(d, start.COMBUSTION, 1, idleMargin, d.unheatedColdShare)
    if d.idlePressure >= d.minPressureBar and idleMargin >= start.COMBUSTION.CYLINDER_SPREAD_C
        and idleChance * (1 - cfg.COLD_MISS_SHARE * idleLoss) >= cfg.STABLE_FIRE_CHANCE
        and d.fireChance >= cfg.STABLE_FIRE_CHANCE and d.lastBurn >= cfg.STABLE_BURN and capacity >= d.demand then
        d.steadyTurns = d.steadyTurns + d.strokeTurns
        d.stable = d.steadyTurns + 1e-8 >= cfg.STABLE_TURNS
    else
        d.steadyTurns = 0
    end
end

-- A brief, self-expiring response shared by the tachometers, stock motor
-- samples and exhaust. A listener joining later only hears future misses.
function M.receiveMiss(vehicle, drop, temp, fuel)
    if not vehicle.isClient or ADS_Utils.isHeadlessServer() or vehicle:getMotorState() ~= MotorState.ON then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    local cfg = ADS_Config.COMPONENTS.HARD_START.AFTER_START.MISS
    local pulse = spec.dieselMiss or {offset = 0}
    pulse.from = pulse.offset
    pulse.drop = math.clamp(drop, 0, cfg.MAX_DROP)
    pulse.fuel = math.clamp(fuel, 0, 1)
    pulse.temp, pulse.age, pulse.jetAge = temp, 0, nil
    spec.dieselMiss = pulse
end

function M.clearMiss(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec.dieselMiss then
        ADS_Audio.restoreDieselMiss(spec.dieselMiss)
        spec.dieselMiss = nil
    end
end

-- Smooth the short attack between server updates. An isolated miss has a
-- small governor rebound. A second miss starts at the current deflection.
function M.updateMiss(vehicle, dt)
    local pulse = vehicle.spec_AdvancedDamageSystem.dieselMiss
    local cfg = ADS_Config.COMPONENTS.HARD_START.AFTER_START.MISS
    local age = pulse.age + dt
    if age >= cfg.ATTACK_MS + cfg.RETURN_MS or vehicle:getMotorState() ~= MotorState.ON then
        M.clearMiss(vehicle)
        return
    end
    pulse.leading = pulse.age < cfg.ATTACK_MS and age >= cfg.ATTACK_MS
    pulse.age = age
    if age < cfg.ATTACK_MS then
        local t = age / cfg.ATTACK_MS
        pulse.offset = pulse.from + (pulse.drop - pulse.from) * t * (2 - t)
    else
        local t = (age - cfg.ATTACK_MS) / cfg.RETURN_MS
        local fade = math.exp(-t * cfg.RETURN_MS / cfg.RECOVERY_MS)
        pulse.offset = pulse.drop * (fade * (1 - t) - cfg.REBOUND * math.sin(math.pi * t) ^ 2)
    end
    ADS_Audio.updateDieselMiss(vehicle, pulse, cfg)
end

-- Sample native rpm once per effects tick. Integrate exactly to each
-- compression instead of running the cranking shaft solver at 10 ms.
function M.updateAfterStart(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    local d = spec.dieselAfterStart
    if not d or not vehicle.isServer then return end
    local mode = vehicle:getMotorState()
    if mode == MotorState.STARTING then return end
    if mode ~= MotorState.ON or spec.starterTest then
        spec.dieselAfterStart = nil
        return
    end
    if d.onAt then
        dt = math.min(dt, g_currentMission.time - d.onAt)
        d.onAt = nil
    end
    if dt <= 0 then return end
    local start = ADS_Config.COMPONENTS.HARD_START
    local motor = vehicle.getMotor and vehicle:getMotor()
    local rpm = motor and motor.getLastRealMotorRpm and motor:getLastRealMotorRpm()
    if not rpm or rpm <= 0 then
        rpm = motor and motor.getLastModulatedMotorRpm and motor:getLastModulatedMotorRpm()
    end
    d.rpm = AdvancedDamageSystem.sanitizeNumber(rpm, d.idleRpm, 0, motor and motor.maxRpm)
    if d.rpm <= 0 then d.rpm = d.idleRpm end
    local temp = spec.rawEngineTemperature or spec.engineTemperature
    if temp and temp > -90 then d.engineC = temp end
    d.ambientC = ADS_Thermal.getEnvironmentTemperature(vehicle, d.engineC)
    applyStartingAid(d, ADS_GlowPlugs.getStoredHeat(vehicle))
    ADS_DieselFuel.sampleSupply(vehicle, d.fuel)
    d.drag = M.getOilDrag(spec, d.engineC)
    d.idleDemand = runningLoss(d, start.RUN_UP) / start.RUN_UP.FULL_LOAD
    d.demand = math.clamp(d.idleDemand + (spec.dynamicMotorLoad or 0), 0, 1)
    local shaft = d.rpm
    local remaining = dt
    local peak, mist = 0, 0
    local cfg = start.AFTER_START.MISS
    -- A missed power stroke leaves the flywheel carrying the load. Advance
    -- to the next compression at the resulting speed, carrying the fraction
    -- across effects ticks. Native drivetrain RPM remains the reference.
    while remaining > 0 do
        d.rpm = shaft * (1 - d.speedLoss)
        local ms = math.max(0, d.nextStroke - d.turns) * 60000 / d.rpm
        if ms > remaining + 1e-7 then
            d.partialMs = d.partialMs + remaining
            d.turns = d.turns + remaining * d.rpm / 60000
            break
        end
        remaining = remaining - ms
        d.turns = d.nextStroke
        d.nextStroke = d.nextStroke + d.strokeTurns
        local interval = ms + d.partialMs
        local gain
        d.seal, d.compressionRatio, gain, d.pressureBar = compression(d, d.rpm, start.COMPRESSION)
        local eq, cooling = heatBalance(d, d.rpm, gain, start.COMPRESSION)
        runningStroke(d, start, interval, d.turns - d.lastStroke, gain, eq, cooling)
        d.lastStroke, d.partialMs = d.turns, 0
        if d.lastBurn == 0 then
            -- Missing torque integrated over one firing interval. Several
            -- adjacent misses stack, but this phase cannot stall the motor.
            local lost = cfg.WORK_SCALE * d.demand * start.RUN_UP.FULL_LOAD * d.strokeTurns * 60 / (shaft * shaft)
            d.speedLoss = math.min(cfg.MAX_DROP, d.speedLoss + lost)
            -- A long frame must not replay old strokes as a fresh smoke cloud.
            if remaining < cfg.MIST_MS then
                peak = math.max(peak, d.speedLoss)
                mist = mist + d.fuel.unburned
            end
        else
            d.speedLoss = d.speedLoss * math.exp(-interval / cfg.RECOVERY_MS)
        end
        if d.stable then
            spec.dieselAfterStart = nil
            break
        end
    end
    d.rpm = shaft * (1 - d.speedLoss)
    if peak > 0 then
        local fuel = math.min(1, mist / cfg.MIST_DOSE)
        local temp = math.floor(d.engineC + 0.5)
        if vehicle.isClient and not ADS_Utils.isHeadlessServer() then M.receiveMiss(vehicle, peak, temp, fuel) end
        if g_server ~= nil then ADS_EffectSyncEvent.send(vehicle, "DIESEL_MISS", "", peak, temp, fuel) end
    end
end

function M.finish(vehicle, drive, reason)
    if not drive or AdvancedDamageSystem.starterDebug ~= vehicle then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    drive.lastReason = drive.result
    drive.result = reason or drive.result
    drive.batterySoc = spec.batterySoc
    drive.batteryTempC = ADS_Electrical.getBatteryTemperatureC(vehicle)
    spec.starterDebugLast = drive
end

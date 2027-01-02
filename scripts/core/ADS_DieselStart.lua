-- The hard-start channel carries the request and its presentation. Diesel
-- admission uses live causes, independent of legacy difficulty scores.
-- An audio forecast may supply the current cold condition before the
-- stopped engine's marker refreshes. Actual requests use the synced state.
-- The starter slows on compression and recovers after top dead center.
-- Shaft angle, flywheel inertia and per-stroke load changes determine speed.
-- Near the cold firing threshold part of the load persists across several cycles.
-- This changes shaft speed within the existing torque envelope only.
-- Server-side four-stroke diesel start. The starter and combustion contribute
-- separately to shaft speed. Each compression samples the shared charge,
-- injection and cylinder scatter. During cranking and stabilization,
-- metering and timing errors reduce useful work. A lost command delivers
-- no fuel even when the pump is maintaining pressure. Starter-induced
-- voltage faults end as the overrunning clutch releases. A successful burn
-- adds impulse and residual heat. Late cold burns transfer less work
-- to the shaft, and reliable firing needs sustained temperature across
-- successive compressions. By default the governor draws on spare pump
-- flow after weak strokes until the engine reaches idle or stalls. Regular
-- effects take over at native ON. Optional stabilization enables pedal
-- assistance at release and continues combustion briefly after native ON.
-- The governor and driver meter fuel. Sustained missing work can stop
-- the engine. After the last stroke, the existing RPM, sound and mist
-- response fades as the regular idle wave returns. No extra combustion
-- or fuel usage is required. No strokes run on parked vehicles
-- or remote clients. At handoff only the final charge and wall temperature
-- rises are kept for shutdown. Cooling starts when the engine actually stops.
-- This reduced model uses a common mean charge, not individual gas dynamics.

ADS_DieselStart = ADS_DieselStart or {}
local M = ADS_DieselStart

-- Immutable requests share the existing effect lifecycle and wire ID.
-- Only a cold-only request may disappear when preheating finishes. No
-- duration or resolved winner is involved in choosing a physical attempt.
local coldRequest = {id = "ENGINE_HARD_START_MODIFIER", physical = true, coldOnly = true}
local faultRequest = {id = "ENGINE_HARD_START_MODIFIER", physical = true, coldOnly = false}

local function worn(parts, id, threshold)
    local part = parts and parts[id]
    return part and 1 - (part.resource or 1) >= threshold
end

function M.getCrankRequest(vehicle, spec, forecastCold)
    local runtime = spec.effectRuntime and spec.effectRuntime.ENGINE_HARD_START_MODIFIER
    if runtime and runtime.dieselRequest and runtime.status ~= "IDLE" then
        return runtime.dieselRequest, true
    end
    local features = spec.vehicleProfile and spec.vehicleProfile.featureValues
    local fuel = features and features["engine.fuelType"]
    if not fuel or fuel == "unknown" then fuel = ADS_VehicleProfile.getEngineFuelType(vehicle) end
    if fuel ~= "diesel" then return nil, false end
    local faults, parts = spec.activeBreakdowns, spec.components
    local request
    local cfg = ADS_Config.COMPONENTS.HARD_START
    local compressionWear = ADS_Config.RUNTIME_STATES.COLD_ENGINE.WEAR_START
    local filter = spec.consumables and spec.consumables.fuelFilter
    local restricted = ADS_DieselFuel.filterRestriction(filter) >= cfg.FUEL.FILTER_START_RESTRICTION
    -- A small defect can matter in combination before its old timed
    -- symptom becomes visible. Do not force a manual start for normal wear.
    if (faults and (faults.LOW_STARTING_VOLTAGE or faults.STARTER_UNDERVOLTAGE
        or faults.STARTER_MOTOR_FAILURE or faults.ENGINE_WIRING_HARNESS_FAILURE
        or faults.ENGINE_CONTROL_UNIT_FAILURE or faults.CYLINDER_PISTON_CRANKTRAIN_FAILURE
        or faults.CYLINDER_HEAD_VALVE_TRAIN_FAILURE or faults.HIGH_PRESSURE_FUEL_PUMP_FAILURE
        or faults.INJECTOR_SET_FAILURE or faults.FUEL_LINE_AIR_LEAK or faults.FUEL_FILTER_CLOGGING))
        or restricted or worn(parts, "starterMotor", ADS_Config.COMPONENTS.STARTER_WEAR_HARD_START_PROGRESS)
        or worn(parts, "highPressureFuelPump", cfg.PUMP_WEAR_PROGRESS)
        or worn(parts, "injectorSet", cfg.INJECTOR_WEAR_PROGRESS)
        or worn(parts, "cylinderPistonCranktrain", compressionWear)
        or worn(parts, "cylinderHeadValveTrain", compressionWear)
        or (spec.debugEffects and spec.debugEffects.ENGINE_HARD_START_MODIFIER) then
        request = faultRequest
    elseif forecastCold or (forecastCold == nil and faults and faults.COLD_ENGINE) then
        request = coldRequest
    end
    -- Compatibility vehicles without an ADS electrical system keep their
    -- original handling. Never scan components for an ordinary warm start.
    if request and not ADS_Consumables.isConsumableApplicable(vehicle, "battery") then return nil, false end
    return request, true
end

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

-- The prospective shaft estimate uses the same leakage as a live attempt
-- without consuming a firing sequence or changing retained cylinder heat.
function M.applyCompressionLoad(spec, d)
    local cfg = ADS_Config.COMPONENTS.HARD_START.COMPRESSION
    local rings = leakage(spec.components, spec.activeBreakdowns, "cylinderPistonCranktrain",
        "CYLINDER_PISTON_CRANKTRAIN_FAILURE", cfg.RING_WEAR_LEAK, cfg.RING_FAULT_LEAK)
    local valves = leakage(spec.components, spec.activeBreakdowns, "cylinderHeadValveTrain",
        "CYLINDER_HEAD_VALVE_TRAIN_FAILURE", cfg.VALVE_WEAR_LEAK, cfg.VALVE_FAULT_LEAK)
    d.leak = cfg.BASE_LEAK + rings + valves
    local drive = ADS_Config.COMPONENTS.HARD_START.DRIVE
    local escaped = 1 - math.exp(-rings - valves)
    local mean = (drive.LOAD_MIN + drive.LOAD_MAX) * 0.5
    -- A leak also costs expansion work on the return stroke. Use a
    -- quadratic relief for net motoring drag so a small leak cannot
    -- buy the full reduction in peak resistance on every shaft turn.
    d.crankLoad = mean * (1 - cfg.LOAD_SHARE * escaped * escaped)
    d.loadRange = (drive.LOAD_MAX - drive.LOAD_MIN) * 0.5 * (1 - cfg.LOAD_SHARE * escaped)
    d.compression = mean * (1 - cfg.LOAD_SHARE * escaped)
end

function M.initialize(vehicle, d, retainedHeat)
    local spec = vehicle.spec_AdvancedDamageSystem
    local cfg = ADS_Config.COMPONENTS.HARD_START.COMPRESSION
    M.applyCompressionLoad(spec, d)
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
    -- Randomize only the initial shaft position. Compression variation
    -- and combustion have independent, repeatable sequences after engagement.
    d.nextStroke = (1 - math.random()) * d.strokeTurns
    d.loadState = math.floor(math.random() * 2147483645) + 1
    -- Cold mechanical resistance follows the block, not glow plug temperature.
    -- Warm engines retain their original per-stroke load, even with a weak starter.
    local drive = ADS_Config.COMPONENTS.HARD_START.DRIVE
    local threshold = ADS_Config.RUNTIME_STATES.COLD_ENGINE.DIESEL_THRESHOLD_C
    d.slowLoadShare = drive.SLOW_LOAD_SHARE * math.clamp((threshold - d.engineC) / (threshold - drive.SLOW_LOAD_FULL_C), 0, 1)
    d.loadBias, d.slowLoad, d.meanStarterRpm = 0, 0, 0
    d.fireCount, d.strokeCount, d.lastKickRpm = 0, 0, 0
    d.fireRpm, d.starterRpm, d.progress = 0, 0, 0
    d.catchRpm = fire.CATCH_RPM
    local run = ADS_Config.COMPONENTS.HARD_START.RUN_UP
    local motor = vehicle.getMotor and vehicle:getMotor()
    local idle = motor and tonumber(motor.minRpm)
    d.idleRpm = idle and idle > d.catchRpm and idle or run.IDLE_FALLBACK_RPM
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
    -- At terminal loss the charge vents before compression can build.
    if d.compressionFailed then return 0, 1, 1, cfg.INTAKE_BAR end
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

-- Advance independent load and firing sequences by stroke, never by frame.
local function nextSample(state)
    state = state * 16807 % 2147483647
    return state, state / 2147483647
end

-- Sample once per compression, even on a misfire. Keep the same stroke
-- sequence as the shaft moves in and out of the marginal speed range.
local function updateCompressionLoad(d, cfg)
    local sample
    d.loadState, sample = nextSample(d.loadState)
    local bias = 2 * sample - 1
    if d.slowLoadShare > 0 then
        if (d.strokeCount - 1) % (d.cylinders * cfg.SLOW_LOAD_CYCLES) == 0 then
            d.slowLoad = bias
        end
        -- Use starter speed alone so a firing impulse cannot change resistance.
        -- Redistribute the existing scatter without adding another torque term.
        local gap = math.abs(d.targetRpm - d.minimum)
        if gap < cfg.SLOW_LOAD_END_RPM then
            local fade = (cfg.SLOW_LOAD_END_RPM - gap) / (cfg.SLOW_LOAD_END_RPM - cfg.SLOW_LOAD_FULL_RPM)
            local share = d.slowLoadShare * math.min(1, fade)
            bias = (1 - share) * bias + share * d.slowLoad
        end
    end
    d.loadBias = d.loadBias + (cfg.LOAD_SCATTER * bias - d.loadBias) * cfg.LOAD_RESPONSE
end

local function ignitionChance(d, cfg, quality, stableMarginC, coldShare)
    local stability = math.clamp(stableMarginC / cfg.FULL_WORK_MARGIN_C, 0, 1)
    local reliability = 1 - coldShare * (1 - cfg.MARGINAL_FIRE_CHANCE) * (1 - stability)
    return math.min(quality ^ 4, reliability) * (1 - cfg.MISFIRE_SHARE * d.fuel.nozzleLoss ^ 2)
end

-- One common ignition decision both before and after the starter hands off.
local function sampleBurn(d, start, quench)
    local f, cfg = d.fuel, start.COMBUSTION
    local cylinder = d.strokeCount % d.cylinders
    d.strokeCount = d.strokeCount + 1
    d.lastBurn, d.fireChance = 0, 0
    local sample
    d.randomState, sample = nextSample(d.randomState)
    -- One kick improves compression immediately, but cannot warm every
    -- chamber at once. Follow rising margins in shaft turns, including
    -- missed strokes. A loss of speed or heat takes effect immediately.
    if d.fireCount == 0 or d.marginC < d.stableMarginC then
        d.stableMarginC = d.marginC
    else
        d.stableMarginC = d.stableMarginC + (d.marginC - d.stableMarginC) * d.stabilityGain
    end
    if not f.ready or f.delivery <= 0 or f.spray < start.FUEL.MIN_SPRAY or d.rpm < d.minimum
        or d.pressureBar < d.minPressureBar then return end

    -- Repeatable differences between cylinders plus cycle-to-cycle variation.
    -- A marginal charge can produce a weak isolated burn before the mean
    -- charge is hot enough for a continuous sequence.
    local bias = cfg.CYLINDER_SPREAD_C * (2 * cylinder + 1 - d.cylinders) / d.cylinders
    -- Away from the optimum injection angle the charge sees less heat
    -- near TDC and burns less completely, even when hot enough to ignite.
    local timing = math.abs(f.timingError or 0)
    local margin = d.marginC + bias - timing * start.INJECTION_CONTROL.TIMING_LOSS_C_PER_DEG
    local quality = math.clamp(1 + margin / cfg.SCATTER_C, 0, 1)
    d.fireChance = ignitionChance(d, cfg, quality, d.stableMarginC, d.coldStartShare)
    if quench then d.fireChance = d.fireChance * (1 - start.AFTER_START.COLD_MISS_SHARE * quench) end
    if sample >= d.fireChance then return end
    d.lastBurn = quality ^ 3
    if timing > 0 then
        local control = start.INJECTION_CONTROL
        d.lastBurn = d.lastBurn * (1 - control.TIMING_BURN_LOSS * (timing / control.TIMING_ERROR_DEG) ^ 2)
    end
    if quench then d.lastBurn = d.lastBurn * (1 - start.AFTER_START.COLD_BURN_LOSS * quench) end
    return margin, quality
end

local function addBurnHeat(d, start, energy)
    d.heatC = math.min(start.COMPRESSION.HEAT_LIMIT_C, d.heatC + start.COMBUSTION.HEAT_C * energy * 4 / d.cylinders)
    d.wallRiseC = d.wallRiseC + start.AFTER_START.WALL_HEAT_C * energy * 4 / d.cylinders
end

-- Drivable replicates the driver's axis even in neutral, where the gearbox
-- can report zero torque request. In shuttle mode the pedal is positive
-- in both directions. Otherwise let Drivable distinguish brake from drive.
local function startPedal(vehicle, request)
    if request ~= nil then
        return math.clamp(request, 0, ADS_VehiclePerformance.getMaxAllowedAcceleration(vehicle, true))
    end
    local drive = vehicle.spec_drivable
    if not drive or not drive.axisForward or drive.axisForward == 0 or drive.brakeToStop or drive.idleTurningActive
        or not vehicle.getIsControlled or not vehicle:getIsControlled() then return 0 end
    local pedal = 0
    local manual
    if vehicle.getIsManualDirectionChangeActive then
        manual = vehicle:getIsManualDirectionChangeActive()
    elseif vehicle.getDirectionChangeMode then
        manual = vehicle:getDirectionChangeMode() == 2
    end
    if manual then
        pedal = drive.axisForward
    elseif vehicle.getAccelerationAxis then
        pedal = vehicle:getAccelerationAxis()
    end
    if pedal <= 0 then return 0 end
    return math.min(pedal, ADS_VehiclePerformance.getMaxAllowedAcceleration(vehicle, true))
end

local function compressStroke(d, start, time)
    local f, cfg = d.fuel, start.COMBUSTION
    if f.commandFault then ADS_DieselFuel.commandInjection(f, d.randomState, start.INJECTION_CONTROL, false) end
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
        -- Keep the low-dose response for starved cylinders. Above the nominal
        -- dose the automatic governor earns work in proportion to fuel delivered.
        local dose = f.delivery
        if dose < 1 or start.AFTER_START.ENABLED then dose = math.sqrt(dose) end
        local gain = 120 * d.strokeTurns * run.FULL_LOAD * dose * f.spray * d.lastBurn * work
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
        ADS_DieselFuel.releaseStarter(f)
        d.releaseMs = d.elapsedMs - d.remainderMs + time + cfg.STEP_MS
        d.starterRpm, d.amps, d.fireRpm = 0, 0, d.rpm
    end
end

local function updateCharge(d, gain, turns, dt, released)
    d.airC = (273.15 + d.intakeC + d.heatC) * gain - 273.15
    ADS_DieselFuel.advanceCrank(d.fuel, d.rpm, turns, d.turns, dt, released, d.runUpRequest)
    d.ignitionC = d.baseIgnitionC + d.fuel.penaltyC
    d.marginC = d.airC + d.glowC - d.ignitionC
end

-- Resolve short pulses on a fixed shaft clock only during an active crank.
-- Carry the partial step across updates. Integrate both exponential speed
-- responses exactly over each step, including the turns between impulses.
function M.advance(d, dt, vehicle, pedal)
    local start = ADS_Config.COMPONENTS.HARD_START
    local governor = start.AFTER_START.GOVERNOR
    -- The optional manual mode accepts either a replicated axis or a caller's
    -- request. Automatic run-up never samples the driver's controls.
    local automatic = not start.AFTER_START.ENABLED
    d.pedal = not automatic and vehicle and governor.ENABLED and startPedal(vehicle, pedal) or 0
    if not automatic then d.runUpRequest = d.pedal * governor.PEDAL_GAIN end
    local cfg, fire = start.COMPRESSION, start.COMBUSTION
    local step = fire.STEP_MS
    local wallDecay = math.exp(-start.AFTER_START.WALL_LOSS_PER_S * step / 1000)
    local response = 1 - math.exp(-step / d.tau)
    local drive = start.DRIVE
    local rated = ADS_Config.ELECTRICAL.CRANK_SPEED.RATED_RPM
    local wave = (1 - drive.LOAD_SCATTER) * d.rippleRpm
    local radians = 2 * math.pi / d.strokeTurns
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
            -- Torque opposes the shaft before TDC and helps it afterwards.
            -- Apply it through the same inertial response as electrical drive.
            local phase = (d.nextStroke - d.turns) * radians
            local target = math.clamp(d.loadCenterRpm - d.rippleRpm * d.loadBias - wave * math.sin(phase), 0, rated)
            local delta = target - d.starterRpm
            turns = (target * step - delta * d.tau * response + d.fireRpm * coast * loss) / 60000
            d.starterRpm = d.starterRpm + delta * response
            d.meanStarterRpm = d.meanStarterRpm + (d.targetRpm - d.meanStarterRpm) * response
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
            if not d.runUp then
                updateCompressionLoad(d, drive)
            elseif automatic then
                -- Request reserve for the next stroke, starting at release.
                -- The pump must still build pressure and cover return flow.
                local shortfall = 1 - d.lastBurn * d.fuel.spray
                d.runUpRequest = math.clamp(shortfall * (1 - d.rpm / d.idleRpm), 0, start.RUN_UP.AUTO_RESERVE)
            end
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
        or (fuel.powerCut and fuel.blocked)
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

-- Retain only the temperature rises for a quick restart. Cooling starts
-- at shutdown and bulk engine temperature remains ADS_Thermal's concern.
local function rememberRunningHeat(spec, d)
    spec.dieselRunningHeat = {heatC = d.heatC, wallRiseC = d.wallRiseC}
end

-- Keep the final crank reading immutable. The new counters start at ON,
-- but injection pressure, shaft phase, heat and the local random stream
-- continue from the last successful compression.
function M.beginAfterStart(vehicle, drive)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not ADS_Config.COMPONENTS.HARD_START.AFTER_START.ENABLED then
        rememberRunningHeat(spec, drive)
        return
    end
    local f = drive.fuel
    local d = {
        mechanical = drive.mechanical, compression = drive.compression, leak = drive.leak,
        minimum = drive.minimum, minPressureBar = drive.minPressureBar,
        idleRpm = drive.idleRpm, engineC = drive.engineC, heatC = drive.heatC, wallRiseC = drive.wallRiseC,
        stableMarginC = drive.stableMarginC, stabilityGain = drive.stabilityGain,
        cylinders = drive.cylinders, strokeTurns = drive.strokeTurns, randomState = drive.randomState,
        turns = drive.turns, nextStroke = drive.nextStroke, lastStroke = drive.turns, partialMs = 0,
        fireCount = drive.fireCount, strokeCount = drive.strokeCount,
        elapsedMs = 0, runningMs = 0, strokes = 0, misses = 0, steadyTurns = 0, burned = 0, unburned = 0, speedLoss = 0,
        deficit = 0, sag = 0, pedal = 0,
        -- The driver can stop the motor before the first supply update.
        fuel = {kind = f.kind, rail = f.rail, pressureBar = f.pressureBar, minimumBar = f.minimumBar,
            air = f.air, leak = f.leak, cutRemaining = f.cutRemaining,
            contactSeed = f.contactSeed, ecuSeed = f.ecuSeed}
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
    spec.dieselIdleBlendMs = nil
    -- Some vehicles enter ON synchronously, before this state exists.
    if vehicle:getMotorState() == MotorState.ON then d.startedAtMs = g_currentMission.time end
    -- Only the server keeps cylinder state. Observers need the phase even
    -- when no cylinder misses. OFF cancels it through the native motor event.
    if not spec.dieselAfterStart and g_server then
        ADS_EffectSyncEvent.send(vehicle, "DIESEL_PHASE", "BEGIN")
    end
    spec.dieselRunningHeat = nil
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
    if f.commandFault then ADS_DieselFuel.commandInjection(f, d.randomState, start.INJECTION_CONTROL, true) end
    local capacity = math.sqrt(f.delivery) * f.spray
    local cold = ADS_Config.RUNTIME_STATES.COLD_ENGINE.DIESEL_THRESHOLD_C
    local wall = math.clamp((cold - d.engineC - d.wallRiseC) / (cold - start.DIESEL_FULL_EXTRA_C), 0, 1)
    local governor = cfg.GOVERNOR
    local dose, idleDose, reserve
    if governor.ENABLED then
        reserve = (d.mechanical and governor.MECHANICAL_RESERVE or governor.ELECTRONIC_RESERVE)
            + governor.WARM_RESERVE * (1 - wall)
        local correction = reserve * math.min(1, d.sag / governor.FULL_CORRECTION_DROP)
        local extra = correction + d.pedal * governor.PEDAL_GAIN
        idleDose = math.min(1, d.idleDemand + extra)
        dose = math.min(1, d.demand + extra)
    else
        dose = capacity > 0 and math.min(1, d.demand / capacity) or 0
    end
    if f.commandFault then
        dose = math.min(1, dose * f.doseScale)
        idleDose = math.min(1, idleDose * f.doseScale)
    end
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

    if governor.ENABLED then
        -- Work per firing interval changes squared RPM. Carry the missing
        -- fraction of flywheel energy across ticks, even when native RPM
        -- is clamped at idle. The drivetrain already pays the external load.
        local work = capacity * idleDose * d.lastBurn
        local loss = d.idleDemand - work
        if loss > 0 then loss = loss * governor.LOSS_SCALE end
        d.deficit = math.clamp(d.deficit + turns * d.workScale * loss, 0, 1)
        d.sag = 1 - math.sqrt(1 - d.deficit)
    end

    -- Verify idle without temporary glow assistance or an extra dose under
    -- load. A lucky streak alone cannot hide a persistent injection fault.
    local idleLoss = wall * math.max(0, 1 - d.idleDemand)
    local idleMargin = (273.15 + d.unheatedIntakeC + d.heatC) * d.idleGain - 273.15 - d.idleIgnitionC - f.penaltyC
    local idleChance = ignitionChance(d, start.COMBUSTION, 1, idleMargin, d.unheatedColdShare)
    -- A clean streak cannot prove stability with frequent pending cuts.
    -- This estimate only governs early retirement, never ignition itself.
    if f.commandFault then
        local control = start.INJECTION_CONTROL
        idleChance = idleChance * (1 - f.ecu * control.ECU_SKIP_CHANCE)
            * (1 - f.wiring * control.CONTACT_LOSS_CHANCE)
    end
    local canHoldIdle = not governor.ENABLED or (d.sag < governor.FULL_CORRECTION_DROP
        and capacity * math.min(1, d.idleDemand + reserve) >= d.idleDemand)
    if canHoldIdle and d.idlePressure >= d.minPressureBar and idleMargin >= start.COMBUSTION.CYLINDER_SPREAD_C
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
    if spec.dieselIdleBlendMs or (spec.dieselMiss and spec.dieselMiss.handoffMs) then return end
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

-- The legacy idle controller uses the rising side at its normal effects
-- cadence. Audio, gauges and exhaust use the complement on each frame.
function M.idleWeight(elapsedMs)
    local duration = ADS_Config.COMPONENTS.HARD_START.AFTER_START.HANDOFF_MS
    if elapsedMs >= duration then return 1 end
    local t = elapsedMs / duration
    return t * t * (3 - 2 * t)
end

function M.beginHandoff(vehicle, remainingMs)
    if not remainingMs or remainingMs <= 0 then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    local cfg = ADS_Config.COMPONENTS.HARD_START.AFTER_START
    local elapsed = math.max(0, cfg.HANDOFF_MS - remainingMs)
    local idle = spec.effectRuntime and spec.effectRuntime.IDLE_HUNTING_EFFECT
    if idle then spec.dieselIdleBlendMs = elapsed end
    local pulse = spec.dieselMiss
    if not pulse or pulse.handoffMs then return end

    -- Start at the current deflection. Only a hit still on its way to
    -- the trough may finish its attack. Never replay a completed jet.
    pulse.handoffMs, pulse.handoffWeight = elapsed, 1 - M.idleWeight(elapsed)
    pulse.handoffOffset = pulse.age < cfg.MISS.ATTACK_MS and pulse.drop or pulse.offset
end

-- Smooth the short attack between server updates. An isolated miss has a
-- small governor rebound. A second miss starts at the current deflection.
function M.updateMiss(vehicle, dt)
    local pulse = vehicle.spec_AdvancedDamageSystem.dieselMiss
    local cfg = ADS_Config.COMPONENTS.HARD_START.AFTER_START.MISS
    local age = pulse.age + dt
    if pulse.handoffMs then
        pulse.handoffMs = pulse.handoffMs + dt
        pulse.handoffWeight = 1 - M.idleWeight(pulse.handoffMs)
    end
    if pulse.handoffWeight == 0 or (not pulse.handoffMs and age >= cfg.ATTACK_MS + cfg.RETURN_MS)
        or vehicle:getMotorState() ~= MotorState.ON then
        M.clearMiss(vehicle)
        return
    end
    pulse.leading = pulse.age < cfg.ATTACK_MS and age >= cfg.ATTACK_MS
    pulse.age = age
    if age < cfg.ATTACK_MS then
        local t = age / cfg.ATTACK_MS
        pulse.offset = pulse.from + (pulse.drop - pulse.from) * t * (2 - t)
    elseif pulse.handoffMs then
        pulse.offset = pulse.handoffOffset * pulse.handoffWeight
    else
        local t = (age - cfg.ATTACK_MS) / cfg.RETURN_MS
        local fade = math.exp(-t * cfg.RETURN_MS / cfg.RECOVERY_MS)
        pulse.offset = pulse.drop * (fade * (1 - t) - cfg.REBOUND * math.sin(math.pi * t) ^ 2)
    end
    ADS_Audio.updateDieselMiss(vehicle, pulse, cfg)
end

-- The starter can be released before native ON. Use the same thermal
-- history for a driver cutoff and a stall, without retaining drive state.
function M.rememberStopHeat(spec)
    local source = spec.dieselAfterStart or spec.dieselRunningHeat
    spec.dieselRunningHeat = nil
    if not source or spec.starterTest or not source.heatC then return end
    local retained = ADS_Config.RUNTIME_STATES.COLD_ENGINE.RETRY_RETAINED_SHARE
    spec.coldCrankProgress = {pausedAtMs = g_currentMission.time,
        heatC = source.heatC * retained, wallRiseC = source.wallRiseC * retained}
end

function M.endAfterStart(vehicle, overshootMs)
    local spec = vehicle.spec_AdvancedDamageSystem
    local d = spec.dieselAfterStart
    if not d then return end
    if (d.stable or d.timedOut) and not spec.starterTest then
        rememberRunningHeat(spec, d)
    end
    spec.dieselAfterStart = nil
    -- Only a normal exit has a handoff. A long effects tick may already
    -- have consumed part or all of it. Do not start a new timer per peer.
    local remaining = overshootMs and math.max(0, ADS_Config.COMPONENTS.HARD_START.AFTER_START.HANDOFF_MS - overshootMs) or 0
    M.beginHandoff(vehicle, remaining)
    if g_server then ADS_EffectSyncEvent.send(vehicle, "DIESEL_PHASE", "END", remaining) end
end

local function traceRunning(vehicle, d, state)
    local performance = ADS_VehiclePerformance
    if not performance.isStarterTraced(vehicle) then return end
    if state == "ON" and d.nextLog and d.elapsedMs < d.nextLog
        and (d.loggedPedal > 0) == (d.pedal > 0) then return end
    performance.traceStarter(vehicle, false,
        "AFTER START %s %.2fs pedal=%.0f%% rpm=%.0f deficit=%.2f spray=%.2f dose=%.2f misses=%d/%d",
        state, d.runningMs / 1000, d.pedal * 100, d.rpm or d.idleRpm, d.deficit, d.fuel.spray or 0,
        d.fuel.delivery or 0, d.misses, d.strokes)
    d.loggedPedal, d.nextLog = d.pedal, d.elapsedMs + 1000
end

-- Sample native rpm once per effects tick. Integrate exactly to each
-- compression instead of running the cranking shaft solver at 10 ms.
function M.updateAfterStart(vehicle, dt, pedal)
    local spec = vehicle.spec_AdvancedDamageSystem
    local d = spec.dieselAfterStart
    if not d or not vehicle.isServer then return end
    local mode = vehicle:getMotorState()
    if mode == MotorState.STARTING then return end
    if mode ~= MotorState.ON or spec.starterTest or ADS_VehiclePerformance.isAutomatedDriver(vehicle) then
        -- Some integrations bypass the normal motor state hook.
        if mode == MotorState.OFF or mode == MotorState.IGNITION then M.rememberStopHeat(spec) end
        M.endAfterStart(vehicle)
        return
    end
    if d.onAt then
        dt = math.min(dt, g_currentMission.time - d.onAt)
        d.startedAtMs, d.onAt = d.onAt, nil
    end
    if dt <= 0 then return end
    local start = ADS_Config.COMPONENTS.HARD_START
    -- Count all ON time, including the unfinished fraction of a stroke.
    -- A long frame may straddle the deadline. Never simulate beyond it.
    local limit = start.AFTER_START.MAX_MS
    -- A sleeping vehicle can wake with a short dt after the deadline.
    -- Do not replay missed time or turn a later fuel cut into a start stall.
    if d.startedAtMs then
        local beforeTick = g_currentMission.time - d.startedAtMs - dt
        if beforeTick >= limit then
            d.runningMs, d.timedOut = limit, true
            traceRunning(vehicle, d, "TIMEOUT")
            M.endAfterStart(vehicle)
            return
        end
        d.runningMs = math.max(d.runningMs, beforeTick)
    end
    local overshoot = math.max(0, dt - (limit - d.runningMs))
    dt = math.min(dt, limit - d.runningMs)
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
    local governor = start.AFTER_START.GOVERNOR
    d.pedal = governor.ENABLED and startPedal(vehicle, pedal) or 0
    d.workScale = 120 * start.RUN_UP.FULL_LOAD / (shaft * shaft)
    local cutoff = math.max(d.minimum, d.idleRpm * governor.STALL_IDLE_SHARE)
    local remaining = dt
    local peak, mist = 0, 0
    local cfg = start.AFTER_START.MISS
    -- A missed power stroke leaves the flywheel carrying the load. Advance
    -- to the next compression at the resulting speed, carrying the fraction
    -- across effects ticks. Native drivetrain RPM remains the reference.
    while remaining > 0 do
        -- The quick miss response and sustained sag describe the same lost work.
        d.rpm = shaft * (1 - math.max(d.speedLoss, d.sag))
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
        if d.sag > 0 and shaft * (1 - d.sag) <= cutoff then
            d.rpm = shaft * (1 - d.sag)
            d.runningMs = d.runningMs + dt - remaining
            ADS_VehiclePerformance.stallAfterStart(vehicle, d)
            traceRunning(vehicle, d, d.stalled and "STALLED" or "STOP VETO")
            return
        end
        if d.lastBurn == 0 then
            -- Missing torque integrated over one firing interval. Several
            -- adjacent misses stack up to the presentation limit.
            local lost = cfg.WORK_SCALE * d.demand * start.RUN_UP.FULL_LOAD * d.strokeTurns * 60 / (shaft * shaft)
            d.speedLoss = math.min(cfg.MAX_DROP, d.speedLoss + lost)
            -- A long frame must not replay old strokes as a fresh smoke cloud.
            if remaining < cfg.MIST_MS then
                peak = math.max(peak, d.speedLoss, math.min(cfg.MAX_DROP, d.sag))
                mist = mist + d.fuel.unburned
            end
        else
            d.speedLoss = d.speedLoss * math.exp(-interval / cfg.RECOVERY_MS)
        end
        if d.stable then break end
    end
    d.rpm = shaft * (1 - math.max(d.speedLoss, d.sag))
    d.runningMs = d.runningMs + (d.stable and dt - remaining or dt)
    if d.stable or d.runningMs >= limit then
        d.timedOut = not d.stable
        traceRunning(vehicle, d, d.stable and "STABLE" or "TIMEOUT")
        M.endAfterStart(vehicle, overshoot + (d.stable and math.max(0, remaining) or 0))
        return
    end
    traceRunning(vehicle, d, "ON")
    if peak > 0 then
        local fuel = math.min(1, mist / cfg.MIST_DOSE)
        local temp = math.floor(d.engineC + 0.5)
        if vehicle.isClient and not ADS_Utils.isHeadlessServer() then M.receiveMiss(vehicle, peak, temp, fuel) end
        if g_server ~= nil then ADS_EffectSyncEvent.send(vehicle, "DIESEL_MISS", "", peak, temp, fuel) end
    end
end

function M.finish(vehicle, drive, reason)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not drive or (AdvancedDamageSystem.starterDebug ~= vehicle and not spec.startSim) then return end
    drive.lastReason = drive.result
    drive.result = reason or drive.result
    drive.batterySoc = spec.batterySoc
    drive.batteryTempC = ADS_Electrical.getBatteryTemperatureC(vehicle)
    spec.starterDebugLast = drive
end

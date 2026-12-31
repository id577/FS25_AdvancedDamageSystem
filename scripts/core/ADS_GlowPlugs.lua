-- Glow plugs and intake grids share the same held input and cold-start curve.
-- The diesel cylinder model reads actual stored heat at engagement. The
-- RPM assistance curve controls the cold marker and starting speed threshold.
-- Legacy timed starts keep the original duration-based efficiency separately.
-- Both show READY. Only the intake grid pulses, and only before the first crank.
-- glowPlugActive tracks the two visible phases. Electrical cutoff and residual
-- heat have independent deadlines that survive a quick stop and restart.
-- Unequipped vehicles listen for a hold without advertising preheat in F1.
-- The F1 action remains visible even when the engine is too warm. A request then
-- only flashes the driver's lamp in its own color, with no text over the screen.
-- That flash is local, silent and never reaches the server. The server removes
-- the cold-start state as soon as the stored heat covers its entire delay.
-- Only the server keeps the heat and electrical samples.
-- Remote drivers request a cycle even with a flat battery. Only the server
-- knows whether jumper cables or a mobile charger can supply the heater.
-- Timing is in mission milliseconds (independent of calendar acceleration).
-- The electrical solve supplies loaded voltage and the fraction of demand
-- actually served. A power-limited cycle retains its heat without signalling
-- READY or starting grid maintenance. Once power is off, cooling
-- is evaluated lazily on the next request or crank, with no parked timer.
ADS_GlowPlugs = ADS_GlowPlugs or {}

local M = ADS_GlowPlugs
local cfg = ADS_Config.COMPONENTS.GLOW_PLUGS

local function nowMs()
    return (g_currentMission ~= nil and g_currentMission.time) or g_time or 0
end

function M.hasGlowPlugs(vehicle)
    local spec = vehicle and vehicle.spec_AdvancedDamageSystem
    local part = spec and spec.components and spec.components.glowPlugSet
    return part ~= nil and part.installed ~= false
end

function M.hasIntakeHeater(vehicle)
    local spec = vehicle and vehicle.spec_AdvancedDamageSystem
    local part = spec and spec.components and spec.components.intakeAirHeater
    return part ~= nil and part.installed ~= false
end

local function cycleMatches(vehicle, state)
    if state.intake then return M.hasIntakeHeater(vehicle) end
    return M.hasGlowPlugs(vehicle)
end

function M.isActive(vehicle)
    local spec = vehicle and vehicle.spec_AdvancedDamageSystem
    return spec ~= nil and spec.glowPlugActive == true
end

function M.isReady(vehicle)
    local spec = vehicle and vehicle.spec_AdvancedDamageSystem
    return spec ~= nil and spec.glowPlugActive == true and spec.glowPlugReady == true
end

-- The warm-engine answer to a request. It ends early when the driver cranks.
function M.isNotNeeded(vehicle)
    local spec = vehicle and vehicle.spec_AdvancedDamageSystem
    local untilMs = spec and spec.preheatNotNeededUntil
    return untilMs ~= nil and (g_time or 0) < untilMs and M.hasInput(vehicle)
end

function M.hasPreheater(vehicle)
    return M.hasGlowPlugs(vehicle) or M.hasIntakeHeater(vehicle)
end

local function isStopped(vehicle)
    return not vehicle:getIsADSExcluded()
        and not vehicle:getIsMotorStarted() and not vehicle:isUnderService()
end

local function powerWarning(vehicle, spec)
    if ADS_Electrical.areBatteryTerminalsDisconnected(vehicle) then
        return "ads_battery_terminals_disconnected_warning"
    end
    if not vehicle.isServer then return nil end
    if spec.externalPowerConnection ~= nil and ADS_Electrical.hasExternalStartPower(vehicle) then return nil end
    if not ADS_Consumables.isConsumableInstalled(vehicle, "battery") then
        return "ads_jumper_cables_no_battery"
    end
    if (spec.batterySoc or 0) < ADS_VehiclePerformance.ConditionRegistry.DEAD_BATTERY.state.chargeThreshold then
        return "ads_breakdowns_dead_battery_message"
    end
end

local function isStarting(vehicle, spec)
    if spec.isCranking or vehicle:getMotorState() == MotorState.STARTING then return true end
    local runtime = spec.effectRuntime and spec.effectRuntime.ENGINE_HARD_START_MODIFIER
    return runtime ~= nil and (runtime.status == "CRANKING" or runtime.status == "PASSED")
end

function M.hasInput(vehicle)
    local spec = vehicle and vehicle.spec_AdvancedDamageSystem
    return spec ~= nil and isStopped(vehicle) and not isStarting(vehicle, spec) and not spec.startButtonHeld
end

-- Returns whether heating may start, a warning text key, and whether the engine
-- is simply warm enough to start without it.
function M.canStart(vehicle)
    if not M.hasInput(vehicle) or M.isActive(vehicle) then return false end
    if not M.hasPreheater(vehicle) then return false, "ads_preheat_not_equipped" end
    local warning = powerWarning(vehicle, vehicle.spec_AdvancedDamageSystem)
    if warning ~= nil then return false, warning end
    local deficit, diesel = ADS_VehiclePerformance.getColdStartDeficit(vehicle)
    if deficit <= 0 then return false, nil, true end
    return diesel == true
end

function M.request(vehicle)
    if vehicle.isServer then ADS_Thermal.flushParked(vehicle) end
    local allowed, warning, notNeeded = M.canStart(vehicle)
    if allowed then return ADS_GlowPlugEvent.request(vehicle) end
    if ADS_Utils.isHeadlessServer() then return false end
    if notNeeded then
        vehicle.spec_AdvancedDamageSystem.preheatNotNeededUntil = (g_time or 0) + cfg.INDICATOR.NOT_NEEDED_DURATION
    elseif warning ~= nil then
        g_currentMission:showBlinkingWarning(g_i18n:getText(warning), 2500)
    end
    return false
end

local function effectValue(vehicle, id)
    local effect = ADS_VehiclePerformance.resolveEffect(vehicle, id)
    return effect and effect.value or 0
end

-- Running time counts toward the original deadline. Neither starting nor
-- stopping the engine grants another hold period. Plug stress starts falling
-- as soon as the elements lose power, even during their passive READY phase.
local function residual(state, now)
    if state == nil then return 0, 0 end
    local left = math.max(state.coolUntil - now, 0) / 1000
    local hold = state.intake and 0 or cfg.HOLD_SECONDS
    local cool = state.intake and ADS_Config.COMPONENTS.INTAKE_HEATER.COOL_SECONDS or cfg.COOL_SECONDS
    local remaining = math.min(left / (hold + cool), 1)
    local useful = now <= state.readyUntil and 1 or math.min(left / cool, 1)
    return state.heat * useful, (math.min(state.heat, 1) * remaining) ^ 2
end

function M.start(vehicle)
    if not vehicle.isServer then return false end
    ADS_Thermal.flushParked(vehicle)
    local allowed, warning = M.canStart(vehicle)
    if not allowed then return false, warning end
    AdvancedDamageSystem.flushInactiveSimulation(vehicle)
    allowed, warning = M.canStart(vehicle)
    if not allowed then return false, warning end

    local spec = vehicle.spec_AdvancedDamageSystem
    local now = nowMs()
    local intake = M.hasIntakeHeater(vehicle)
    local config = intake and ADS_Config.COMPONENTS.INTAKE_HEATER or cfg
    local last = spec.glowPlugCycle
    local previous, stress = residual(last and cycleMatches(vehicle, last) and last or nil, now)
    local deficit = ADS_VehiclePerformance.getColdStartDeficit(vehicle)
    local duration = ADS_VehiclePerformance.getColdStartCurveValue(deficit, config.CYCLE_SECONDS)
    local loss = effectValue(vehicle, "GLOW_PLUG_HEAT_LOSS")
    local delay = effectValue(vehicle, "GLOW_PLUG_DURATION_MODIFIER")
    local failureId = intake and "INTAKE_AIR_HEATER_FAILURE" or "GLOW_PLUG_FAILURE"
    local failure = spec.activeBreakdowns and spec.activeBreakdowns[failureId]
    -- Open elements stop drawing current. Age alone still draws the normal load.
    local failedShare = failure and (config.FAILURE_LOSS_MIN
        + (1 - config.FAILURE_LOSS_MIN) * (failure.breakdownProgress or 0)) or 0
    local state = {
        intake = intake,
        startedAt = now, sampledAt = now, nominalSeconds = duration, durationMs = duration * (1 + delay) * 1000,
        currentA = config.CURRENT_A * math.max(1 - failedShare, 0),
        capacity = 1 - loss, previous = previous, heat = previous, lostHeatingMs = 0
    }
    state.readyUntil = now + state.durationMs + config.HOLD_SECONDS * 1000
    state.coolUntil = state.readyUntil + config.COOL_SECONDS * 1000
    spec.glowPlugCycle = state
    spec.glowPlugActive = true
    spec.glowPlugReady = false
    -- A heating attempt costs a cycle even if the driver cranks early.
    ADS_Factors.recordEvent(vehicle, intake and "intakeHeatCycle" or "glowCycle", 1)
    if stress > 0 then
        ADS_Factors.recordEventImpact(vehicle, intake and "intakeOverheat" or "glowOverheat", stress)
    end
    ADS_GlowPlugEvent.sync(vehicle)
    return true
end

local function stop(vehicle, spec, now)
    local state = spec.glowPlugCycle
    if state.stoppedAt == nil then
        local endMs = state.startedAt + state.durationMs
        state.stoppedAt = math.min(now, state.intake and state.readyUntil or endMs)
        if now < endMs or (state.intake and state.insufficientPower) then
            -- An interrupted cycle keeps only the heat already gained. Plugs
            -- retain it briefly. The grid never entered its maintenance phase.
            local config = state.intake and ADS_Config.COMPONENTS.INTAKE_HEATER or cfg
            state.readyUntil = math.min(now, endMs) + (state.intake and 0 or cfg.HOLD_SECONDS * 1000)
            state.coolUntil = state.readyUntil + config.COOL_SECONDS * 1000
        end
    end
    spec.glowPlugActive = false
    spec.glowPlugReady = false
    ADS_GlowPlugEvent.sync(vehicle)
    if state.insufficientPower then
        ADS_GlowPlugEvent.warnDriver(vehicle, "ads_preheat_insufficient_power")
    end
end

function M.reset(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not vehicle.isServer then return end
    if spec.glowPlugActive then stop(vehicle, spec, nowMs()) end
    spec.glowPlugCycle = nil
end

-- Integrate only the elapsed part of this cycle, including on early cranking.
-- Reheating retains existing heat and approaches a limited extra reserve.
function M.sampleSupply(spec, now)
    local state = spec.glowPlugCycle
    if state == nil then return end
    local endMs = state.startedAt + state.durationMs
    if state.sampledAt >= endMs or now <= state.sampledAt then return endMs end
    local config = state.intake and ADS_Config.COMPONENTS.INTAKE_HEATER or cfg
    local untilMs = math.min(now, endMs)
    local elapsed = math.max(untilMs - state.sampledAt, 0)
    local voltage = spec.rawSystemVoltageV or spec.batteryTerminalVoltageV or 0
    local voltageFactor = math.clamp((voltage - config.NO_HEAT_V) / (config.FULL_HEAT_V - config.NO_HEAT_V), 0, 1)
    -- The bus shares a shortfall proportionally between consumers. Its
    -- open-circuit voltage alone can look healthy even with a flat battery.
    local supply = voltageFactor * (spec.busServedRatio or 1)
    -- Integrate only the loss. Subtracting two mission timestamps to recover
    -- a fractional cycle length can otherwise leave a phantom cranking delay.
    state.lostHeatingMs = state.lostHeatingMs + elapsed * (1 - supply)
    state.sampledAt = untilMs
    local target = state.capacity * (1 + config.REPEAT_HEAT_SHARE * state.previous)
    local elapsedMs = untilMs == endMs and state.durationMs or untilMs - state.startedAt
    local fraction = math.clamp((elapsedMs - state.lostHeatingMs) / state.durationMs, 0, 1)
    state.heat = state.previous + math.max(target - state.previous, 0) * fraction
    if untilMs == endMs and state.currentA > 0 and fraction < cfg.MIN_READY_SUPPLY then
        state.insufficientPower = true
    end
    return endMs
end

-- Sample the heater itself, independently of the legacy delay curves. A grid
-- heats the intake air while glow plugs provide a local ignition source.
function M.getStoredHeat(vehicle)
    local state = vehicle.spec_AdvancedDamageSystem.glowPlugCycle
    if state == nil or not cycleMatches(vehicle, state) then return 0, false end
    return residual(state, nowMs()), state.intake == true, state.nominalSeconds, state.heat
end

-- The runtime state checks stored heat without interrupting an active cycle.
function M.getStoredEfficiency(vehicle, deficit, physical)
    if deficit <= 0 then return 0 end
    local heat = M.getStoredHeat(vehicle)
    if heat <= 0 then return 0 end
    local normal
    if physical then
        local remaining = ADS_VehiclePerformance.getColdStartCurveValue(deficit, cfg.COLD_RPM_REMAINDER)
        if remaining > 0 and not ADS_Electrical.hasElectronicEngineControl(vehicle) then
            remaining = remaining * cfg.MECHANICAL_RPM_REMAINDER_SCALE
        end
        normal = 1 - remaining
    else
        local base = ADS_VehiclePerformance.getUnheatedDieselCrankSeconds(vehicle, deficit)
        if base <= 0 then return 0 end
        local heated = ADS_VehiclePerformance.getColdStartCurveValue(deficit, cfg.HEATED_CRANK_SECONDS)
        normal = 1 - heated / base
    end
    -- Extra heat from a repeat can only remove part of the remaining penalty.
    return normal * math.min(heat, 1) + (1 - normal) * math.max(heat - 1, 0)
end

function M.update(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not vehicle.isServer or not spec.glowPlugActive then return end
    local state = spec.glowPlugCycle
    if not cycleMatches(vehicle, state) or vehicle:getIsADSExcluded() or vehicle:isUnderService() then
        M.reset(vehicle)
        return
    end
    local now = nowMs()
    local warning = powerWarning(vehicle, spec)
    if warning then
        if warning == "ads_breakdowns_dead_battery_message" and not spec.glowPlugReady then
            state.insufficientPower = true
            stop(vehicle, spec, now)
        else
            M.reset(vehicle)
        end
        return
    end
    local endMs = M.sampleSupply(spec, now)
    if state.insufficientPower or vehicle:getIsMotorStarted() or isStarting(vehicle, spec) then
        stop(vehicle, spec, now)
        return
    end
    if now < endMs then return end
    if state.heat > 0 and now < state.readyUntil then
        if spec.glowPlugReady then return end
        spec.glowPlugReady = true
        ADS_GlowPlugEvent.sync(vehicle)
    else
        stop(vehicle, spec, state.heat > 0 and state.readyUntil or endMs)
    end
    -- Check heat without ending READY. A delayed runtime tick must not leave
    -- a zero-duration hard-start sound when the driver sees the signal.
    if spec.activeBreakdowns.COLD_ENGINE then
        local deficit = ADS_VehiclePerformance.getColdStartDeficit(vehicle)
        if M.getStoredEfficiency(vehicle, deficit, true) >= 1 then vehicle:removeBreakdown("COLD_ENGINE") end
    end
end

function M.getStartEfficiency(vehicle, physical)
    local spec = vehicle.spec_AdvancedDamageSystem
    local state = spec.glowPlugCycle
    if state == nil or not cycleMatches(vehicle, state) then return 0 end
    local now = nowMs()
    if spec.glowPlugActive then
        if now > state.sampledAt and not spec.glowPlugReady then
            ADS_Electrical.flushElectricalInterval(vehicle)
            M.sampleSupply(spec, now)
        end
        stop(vehicle, spec, now)
    end
    local deficit, diesel = ADS_VehiclePerformance.getColdStartDeficit(vehicle)
    return diesel and M.getStoredEfficiency(vehicle, deficit, physical) or 0
end

-- A native start can bypass the ADS crank handler entirely. A quick shutdown
-- may restore the lamp, but never restarts electrical demand or counts a cycle.
function M.onMotorStateChanged(vehicle, previous, current)
    local spec = vehicle.spec_AdvancedDamageSystem
    local state = spec.glowPlugCycle
    if current == MotorState.STARTING or current == MotorState.ON then
        if spec.glowPlugActive then M.getStartEfficiency(vehicle, true) end
    elseif (previous == MotorState.STARTING or previous == MotorState.ON)
        and (current == MotorState.OFF or current == MotorState.IGNITION)
        and not spec.glowPlugActive and not state.insufficientPower and state.heat > 0 and nowMs() < state.readyUntil
        and state.sampledAt >= state.startedAt + state.durationMs
        and cycleMatches(vehicle, state) and isStopped(vehicle) then
        local deficit, diesel = ADS_VehiclePerformance.getColdStartDeficit(vehicle)
        if diesel and deficit > 0 then
            spec.glowPlugActive, spec.glowPlugReady = true, true
            ADS_GlowPlugEvent.sync(vehicle)
        end
    end
end

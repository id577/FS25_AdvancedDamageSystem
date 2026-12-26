-- ==========================================================
--                  INDEPENDENT EXHAUST PUFFS
-- ==========================================================
-- One production exhaust effect uses a bounded pool of independent puffs.
-- Each local-space renderer contains one stationary
-- sprite; its own world transform follows an ADS analytical trajectory. There
-- is no movable plume frame and no native particle velocity to compensate.
-- Position is evaluated from birth data and age, not integrated frame by frame:
-- A short coherent jet keeps launch and vehicle momentum before separate drag
-- takes over. Birth-time energy variation makes some puffs penetrate farther;
-- a narrow independent launch cone softens the otherwise straight jet core.
-- independent age-based eddies develop only beyond that jet. This makes paths
-- independent of frame partitioning and of the vehicle's later transforms.
-- Demand reuses ADS's existing throttle model in the specialization timer.
-- Limit driver input before computing pedal rise, emission and plume motion.
-- The separate startup impulse does not depend on accelerator travel.
-- A client-local STARTING edge schedules a brief visual full-pedal impulse
-- independently of the late ON flag. It never changes engine inputs or replays on ON/load.
-- Dedicated hosts never allocate a layer. Distant clients drain existing
-- particles and return the exhaust outlet to the native renderer.
-- Presentation must run every frame: births are timed inside the frame and
-- each already emitted puff has an independent position, size and fade.
-- Color profiles use numeric effect metadata for normal save/network
-- synchronization. Effect color 0..1 blends from the stock smoke color to the
-- profile's full color. RGB is captured at birth; switching never recolors old
-- smoke. Effect intensity is the amount of smoke: a calibrated curve sets the
-- puff count and size, while every puff is born with the same opacity.
-- An optional load share darkens each new puff toward soot with the visual
-- throttle and pedal-rise impulse already used for emission; it is evaluated
-- only at birth.
-- Inherited motion comes from body physics when available. Client pose-derived
-- velocity has bounded acceleration so one render step cannot launch a rogue puff.
-- Native exhaust sources can arrive after save/network restoration. Empty
-- source lists are retried by the existing periodic control cycle.
-- That cycle also caches outlet visibility through the full parent hierarchy;
-- only installed, visible pipes share the emission budget. Hidden alternatives
-- stay registered for configuration changes; existing puffs finish normally.
-- Every smoke profile requires a diesel engine according to the shared vehicle
-- profile. Non-diesel/unknown consumers retain native exhaust; later catalog
-- declarations can correct vehicles whose game fuel does not match reality.
-- The gameplay toggle releases local renderers and restores native exhaust;
-- enabling it rebuilds presentation from the current effects without changing them.
-- Every source carries its own amount, color share, lifespan and load
-- darkening. All active sources blend by intensity on the existing 100 ms
-- control timer, with the base exhaust as a permanent layer under real causes.
-- Player settings scale lifespan, size and rate relative to their defaults;
-- a console preset stays exact. Existing puffs finish with their birth data.
-- Without an explicit source, the normal effect lifecycle supplies the full
-- base preset, replacing native diesel exhaust even after the engine warms up.
-- Fan dust reuses the renderer pool, analytical pose and outlet-motion reader
-- through a separate configured layer; it never changes the exhaust controls.
-- A fixed-speed auxiliary engine can drive a single pipe from measured load
-- without a native vehicle motor, stock exhaust or driver throttle.
ADS_ExhaustPuffs = ADS_ExhaustPuffs or {}
local M = ADS_ExhaustPuffs
local modDirectory = g_currentModDirectory
local EFFECT_NAME = "EXHAUST_SMOKE_EFFECT"
local TWO_PI = math.pi * 2
local number = AdvancedDamageSystem.sanitizeNumber

local function config()
    return ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE
end

local smokeEnabled = config().ENABLED ~= false


-- ----------------------------------------------------------
--                  ENGINE AND NATIVE EXHAUST
-- ----------------------------------------------------------

local function hideStockEffects(state)
    for node in pairs(state.stockExhaustNodes or {}) do
        if entityExists(node) then setVisibility(node, false) end
    end
    for _, ps in ipairs(state.stockParticleSystems or {}) do
        ParticleUtil.setEmittingState(ps, false)
    end
end

local function setStockSuppression(vehicle, state, suppressed)
    if state.stockSuppressed == suppressed then return end
    if suppressed then
        state.stockExhaustNodes = {}
        for _, exhaust in ipairs(vehicle.spec_motorized.exhaustEffects or {}) do
            if exhaust.effectNode ~= nil and exhaust.effectNode ~= 0 then
                state.stockExhaustNodes[exhaust.effectNode] = true
            end
        end
        state.stockParticleSystems = vehicle.spec_motorized.exhaustParticleSystems or {}
        hideStockEffects(state)
    elseif state.stockSuppressed then
        -- Motorized normally shows exhaust while starting/running. Use the
        -- current engine state so stopping/restarting during an effect restores
        -- the right visibility rather than a stale pre-effect snapshot.
        local motorState = vehicle.getMotorState ~= nil and vehicle:getMotorState() or nil
        local emitting = vehicle:getIsMotorStarted()
            or (MotorState ~= nil and motorState == MotorState.STARTING)
        for node in pairs(state.stockExhaustNodes or {}) do
            if entityExists(node) then setVisibility(node, emitting) end
        end
        for _, ps in ipairs(state.stockParticleSystems or {}) do
            ParticleUtil.setEmittingState(ps, emitting)
        end
        state.stockExhaustNodes, state.stockParticleSystems = nil, nil
    end
    state.stockSuppressed = suppressed
end

local function getComponentNode(vehicle, outlet)
    local componentNodes = {}
    for _, component in ipairs(vehicle.components or {}) do
        componentNodes[component.node] = true
    end
    local node = outlet
    while node ~= nil and node ~= 0 do
        if componentNodes[node] then return node end
        node = getParent(node)
    end
    return nil
end

local function getDemand(vehicle, state, configuration, dt)
    local motor = vehicle.spec_motorized.motor
    local throttle = math.abs(AdvancedDamageSystem.sanitizeNumber(motor.lastAcceleratorPedal, 0, -1, 1))
    if vehicle.getAccelerationAxis ~= nil then
        throttle = math.max(throttle, math.abs(AdvancedDamageSystem.sanitizeNumber(
            vehicle:getAccelerationAxis(), 0, -1, 1
        )))
    end
    -- W and MR's pre-physics pedal can both read 1 even with the pedal blocked.
    -- Clamp once, before the deadzone and burst history, without scaling analog input.
    local spec = vehicle.spec_AdvancedDamageSystem
    local limit = spec.acceleratorPedalLimit or 1
    if limit < 1 and not ADS_ThrottleControl.isFullThrottleOverrideActive(vehicle) then
        throttle = math.min(throttle, limit)
    end
    -- The pedal is computed by server physics and never streamed, and the
    -- input axis stays at zero under cruise control or for another player's
    -- vehicle. Preserve actual synchronized load for observers (including
    -- another driver's manual override, which is only sent to the server).
    if not vehicle.isServer and vehicle.getMotorLoadPercentage ~= nil then
        throttle = math.max(throttle, AdvancedDamageSystem.sanitizeNumber(
            vehicle:getMotorLoadPercentage(), 0, 0, 1
        ))
    end
    throttle = math.clamp((throttle - configuration.THROTTLE_DEADZONE)
        / (1 - configuration.THROTTLE_DEADZONE), 0, 1)
    local dtMs = math.max(dt, 1)
    local burst = (state.burst or 0) * math.exp(-dtMs / configuration.BURST_DECAY_MS)
    if state.lastThrottle ~= nil then
        local rise = math.max(throttle - state.lastThrottle, 0)
        burst = math.max(burst, math.clamp(rise * 1000 / dtMs / configuration.BURST_RISE_PER_SECOND, 0, 1))
    end
    state.lastThrottle, state.burst = throttle, burst
    local target = configuration.THROTTLE_EMISSION * throttle ^ configuration.THROTTLE_EMISSION_EXPONENT
        + configuration.BURST_EMISSION * burst * throttle
    local previous = state.emissionDemand or target
    local smoothingMs = target > previous and configuration.EMISSION_RISE_MS or configuration.EMISSION_FALL_MS
    state.emissionDemand = target + (previous - target) * math.exp(-dtMs / smoothingMs)
    if target == 0 and state.emissionDemand < 0.0001 then state.emissionDemand = 0 end
    return state.emissionDemand
end

local function getStartupThrottle(state)
    if state.startupBurstAtMs == nil then return 0, 0 end
    local shared = config()
    local age = state.clockMs - state.startupBurstAtMs
    if age < 0 then return 0, 0 end
    if age < shared.STARTUP_BURST_HOLD_MS then return 1, age end
    local fraction = (age - shared.STARTUP_BURST_HOLD_MS) / math.max(shared.STARTUP_BURST_FADE_MS, 1)
    if fraction >= 1 then
        state.startupBurstAtMs = nil
        return 0, 0
    end
    return 1 - fraction * fraction * (3 - 2 * fraction), age
end

-- ----------------------------------------------------------
--                     SMOKE PROFILES
-- ----------------------------------------------------------

function M.getProfile(nameOrId)
    local id = tonumber(nameOrId)
    if id ~= nil then return config().PROFILES[id], id end
    local name = string.lower(tostring(nameOrId or "dark"))
    for profileId, profile in ipairs(config().PROFILES) do
        if profile.NAME == name then return profile, profileId end
    end
    return nil
end

-- ----------------------------------------------------------
--                    ANALYTICAL MOTION
-- ----------------------------------------------------------

local function distanceFactor(seconds, decay)
    return decay * (1 - math.exp(-seconds / decay))
end

local function jetDistance(seconds, hold, decay)
    -- Position and velocity are continuous at the end of the coherent jet.
    if seconds <= hold then return seconds end
    return hold + distanceFactor(seconds - hold, decay)
end

function M.getPuffPose(puff, ageMs)
    local t = math.max(ageMs, 0) / 1000
    local jet = jetDistance(t, puff.jetHoldSeconds, puff.jetTau)
    local carried = jetDistance(t, puff.jetHoldSeconds, puff.motionTau)
    local rise = t - distanceFactor(t, puff.riseTau)
    local drift = t - distanceFactor(t, puff.driftTau)
    local x = puff.originX + puff.jetX * jet + puff.motionX * carried + puff.driftX * drift
    local y = puff.originY + puff.jetY * jet + puff.motionY * carried + puff.riseSpeed * rise
    local z = puff.originZ + puff.jetZ * jet + puff.motionZ * carried + puff.driftZ * drift
    local curlTime = math.max(t - puff.curlStartSeconds, 0)
    if curlTime > 0 then
        -- Squared onset leaves initial position and velocity untouched. Phase,
        -- strength and frequency belong to this puff, never to the whole plume.
        local onset = 1 - math.exp(-curlTime / puff.curlRampSeconds)
        local radius = puff.curlRadius * onset * onset
        local angle = puff.curlPhase + puff.curlOmega * curlTime
        x = x + radius * math.sin(angle)
        y = y + radius * puff.curlVerticalShare * math.sin(angle + puff.curlVerticalPhase)
        z = z + radius * math.cos(angle)
    end
    local size = puff.startSize + puff.growth * t
    local fadeIn = math.min(math.max(ageMs, 0) / puff.fadeInMs, 1)
    local u = math.clamp((ageMs / puff.lifespanMs - puff.fadeStart) / (1 - puff.fadeStart), 0, 1)
    local alpha = puff.opacity * fadeIn * (1 - u * u * (3 - 2 * u))
    return x, y, z, size, alpha
end

function M.randomUnit(state)
    -- Local Park-Miller sequence keeps visual variation out of gameplay RNG.
    state.randomSeed = (state.randomSeed * 48271) % 2147483647
    return state.randomSeed / 2147483647
end

-- ----------------------------------------------------------
--                       RENDERER POOL
-- ----------------------------------------------------------

local function fail(state, reason)
    if not state.failed then Logging.warning("[ADS] %s: %s", state.label or "Independent exhaust", reason) end
    state.failed = true
    state.emissionEnabled = false
end

local function acquireSlot(state)
    local count = #state.free
    if count > 0 then
        local slot = state.free[count]
        state.free[count] = nil
        return slot
    end
    local cfg = state.configuration or config()
    if #state.slots >= state.poolLimit or state.newSlots >= cfg.MAX_NEW_SLOTS_PER_FRAME then return nil end
    if type(addParticleSystemSimulationTime) ~= "function"
        or ParticleUtil.resetNumOfEmittedParticles == nil then
        fail(state, "required particle renderer API is unavailable")
        return nil
    end
    local root, requestId = g_i3DManager:loadSharedI3DFile(modDirectory .. cfg.FILENAME, false, false)
    if root == nil or root == 0 then
        if requestId ~= nil then g_i3DManager:releaseSharedI3DFile(requestId) end
        fail(state, "unable to load " .. cfg.FILENAME)
        return nil
    end
    if getNumOfChildren(root) == 0 or getNumOfChildren(getChildAt(root, 0)) == 0 then
        delete(root)
        if requestId ~= nil then g_i3DManager:releaseSharedI3DFile(requestId) end
        fail(state, "puff preset has no emitter")
        return nil
    end
    local node = getChildAt(root, 0)
    local ps = {}
    ParticleUtil.loadParticleSystemFromNode(node, ps, false, false, true)
    if ps.shape == nil or ps.shape == 0 then
        delete(root)
        if requestId ~= nil then g_i3DManager:releaseSharedI3DFile(requestId) end
        fail(state, "unable to initialize puff renderer")
        return nil
    end
    link(getRootNode(), node)
    ParticleUtil.setEmitterShape(ps, getChildAt(node, 0))
    ParticleUtil.setParticleSystemVelocityScale(ps, 0)
    local lifespan = math.max(cfg.RENDERER_LIFESPAN_MS, cfg.MAX_LIFESPAN * 1000 + 200)
    ParticleUtil.setParticleLifespan(ps, lifespan)
    setVisibility(node, false)
    delete(root)
    local slot = { node = node, ps = ps, geometry = getGeometry(node), requestId = requestId,
        rendererLifespanMs = lifespan }
    state.slots[#state.slots + 1] = slot
    state.newSlots = state.newSlots + 1
    return slot
end

local function draw(slot, ageMs, cfg)
    local puff = slot.puff
    local x, y, z, _, alpha = M.getPuffPose(puff, ageMs)
    setWorldTranslation(slot.node, x, y, z)
    if slot.alpha == nil or math.abs(alpha - slot.alpha) >= cfg.ALPHA_EPSILON then
        setShaderParameter(slot.node, "colorAlpha", puff.red, puff.green, puff.blue, alpha, false)
        slot.alpha = alpha
    end
end

function M.emitPuff(state, puff)
    local slot = acquireSlot(state)
    if slot == nil then return false end
    -- Recycle the renderer only after its previous puff is retired. Flush the
    -- hidden native sprite, then seed one new sprite at the local origin.
    ParticleUtil.setEmittingState(slot.ps, false)
    if slot.used then addParticleSystemSimulationTime(slot.geometry, slot.rendererLifespanMs + 1) end
    slot.puff, slot.alpha, slot.used = puff, nil, true
    -- Give the native sprite only its birth size and linear visual growth.
    -- Position and opacity remain explicit; never rescale a shared plume node.
    local ageMs = math.max(state.clockMs - puff.bornMs, 0)
    local initialSize = puff.startSize + puff.growth * ageMs / 1000
    ParticleUtil.setParticleSystemSpriteScaleX(slot.ps, initialSize)
    ParticleUtil.setParticleSystemSpriteScaleY(slot.ps, initialSize)
    ParticleUtil.setParticleSystemSpriteScaleXGain(slot.ps, puff.growth / 1000)
    ParticleUtil.setParticleSystemSpriteScaleYGain(slot.ps, puff.growth / 1000)
    draw(slot, state.clockMs - puff.bornMs, state.configuration or config())
    ParticleUtil.resetNumOfEmittedParticles(slot.ps)
    ParticleUtil.setEmittingState(slot.ps, true)
    addParticleSystemSimulationTime(slot.geometry, 1)
    ParticleUtil.setEmittingState(slot.ps, false)
    setVisibility(slot.node, true)
    state.active[#state.active + 1] = slot
    return true
end

local function updateExisting(state)
    for i = #state.active, 1, -1 do
        local slot = state.active[i]
        local age = state.clockMs - slot.puff.bornMs
        if age >= slot.puff.lifespanMs then
            setVisibility(slot.node, false)
            slot.puff = nil
            state.free[#state.free + 1] = slot
            state.active[i] = state.active[#state.active]
            state.active[#state.active] = nil
        else
            draw(slot, age, state.configuration or config())
        end
    end
end

-- Separate layers share rendering code and asset format, but own all live
-- slots, budgets and birth data. Dust can drain without touching engine smoke.
function M.createPuffLayer(configuration, label)
    local cfg = configuration or config()
    return {slots = {}, active = {}, free = {}, clockMs = 0, newSlots = 0,
        configuration = configuration, label = label,
        randomSeed = math.floor(g_time or 0) % 2147483646 + 1,
        poolLimit = number(cfg.POOL_LIMIT, 640, 16, 1024)}
end

function M.updatePuffLayer(state, dt)
    state.clockMs = state.clockMs + dt
    state.newSlots = 0
    updateExisting(state)
end

function M.releasePuffLayer(state)
    for _, slot in ipairs(state.slots) do
        if entityExists(slot.node) then ParticleUtil.deleteParticleSystem(slot.ps) end
        g_i3DManager:releaseSharedI3DFile(slot.requestId)
    end
    state.slots, state.active, state.free = {}, {}, {}
end

function M.createPuffOutlet(vehicle, node, offset, direction)
    return {node = node, remainder = 0, offset = offset, direction = direction,
        componentNode = getComponentNode(vehicle, node)}
end

-- ----------------------------------------------------------
--                   CONTROLS AND SOURCES
-- ----------------------------------------------------------

local function discoverOutlets(vehicle, state)
    local seen = {}
    for _, exhaust in ipairs(vehicle.spec_motorized.exhaustEffects or {}) do
        local node = exhaust.node
        if node ~= nil and node ~= 0 and entityExists(node) and not seen[node] then
            state.outlets[#state.outlets + 1] = M.createPuffOutlet(vehicle, node)
            seen[node] = true
        end
    end
end

-- Returns the puff rate and size multipliers for an effect intensity.
local function getAmount(intensity)
    local curve = config().INTENSITY_AMOUNT_CURVE
    for i = 2, #curve do
        local previous, current = curve[i - 1], curve[i]
        if intensity <= current[1] then
            local fraction = (intensity - previous[1]) / (current[1] - previous[1])
            return previous[2] + (current[2] - previous[2]) * fraction,
                previous[3] + (current[3] - previous[3]) * fraction
        end
    end
    local last = curve[#curve]
    return last[2], last[3]
end

-- Player smoke settings scale every source relative to their defaults.
local function getSettingScale(shared, key)
    local default = ADS_Config.getDefaultSettingValue ~= nil
        and ADS_Config.getDefaultSettingValue("VEHICLE_PERFORMANCE.EXHAUST_SMOKE." .. key) or nil
    return number(shared[key], 1, 0) / math.max(number(default, shared[key], 0.001), 0.001)
end

local function addMixLayer(mix, shared, value, metadata)
    value = number(value, 0, 0, 1)
    if value <= 0 then return end
    local profile = M.getProfile(metadata.profile) or M.getProfile("dark")
    local share = number(metadata.color, 1, 0, 1)
    local stock, full = shared.STOCK_COLOR, profile.COLOR or shared.COLOR
    local weight = value ^ shared.COLOR_MIX_EXPONENT
    for i = 1, 3 do mix.color[i] = mix.color[i] + weight * (stock[i] + (full[i] - stock[i]) * share) end
    mix.lifespan = mix.lifespan
        + weight * number(metadata.lifespan, shared.PRESET_LIFESPAN, 0.5, shared.MAX_LIFESPAN)
    mix.load = mix.load + weight * number(metadata.load, 0, 0, 1)
    mix.weight = mix.weight + weight
    if value > mix.value then mix.value, mix.profile = value, profile end
end

-- Visual mix of every smoke source. Color, lifespan and load darkening are
-- weighted by intensity ^ COLOR_MIX_EXPONENT, so a growing cause fades in
-- instead of switching the plume; the amount follows the strongest source.
-- The base exhaust stays a permanent layer under real causes. A console
-- preset suppresses it, keeping manual calibration exact.
local function updateMix(state, effect, shared)
    local mix = state.mix or {color = {}, base = {}}
    state.mix = mix
    mix.color[1], mix.color[2], mix.color[3] = 0, 0, 0
    mix.lifespan, mix.load, mix.weight, mix.value, mix.profile = 0, 0, 0, 0, nil
    local contributions = effect.contributions or {}
    local debug, hasBase = false, false
    for _, contribution in ipairs(contributions) do
        local kind = contribution.source ~= nil and contribution.source.kind or nil
        debug, hasBase = debug or kind == "debug", hasBase or kind == "baseline"
        addMixLayer(mix, shared, contribution.value, contribution.metadata or {})
    end
    if #contributions == 0 then
        addMixLayer(mix, shared, effect.value, effect.metadata or {})
    elseif not debug and not hasBase then
        local baseline, base = shared.BASELINE, mix.base
        base.color, base.lifespan, base.profile, base.load =
            baseline.COLOR, baseline.LIFESPAN, baseline.PROFILE, baseline.LOAD
        addMixLayer(mix, shared, baseline.INTENSITY, base)
    end
    mix.debug = debug
    if mix.weight <= 0 then return false end
    for i = 1, 3 do mix.color[i] = mix.color[i] / mix.weight end
    mix.lifespan, mix.load = mix.lifespan / mix.weight, mix.load / mix.weight
    return true
end

-- Color of a puff born now: the mixed color, darkened toward soot by the
-- mixed load share of the current visual throttle and pedal-rise impulse.
local function getBirthColor(state, cfg)
    local color = state.color
    local load = (state.loadColor or 0) * (cfg.LOAD_COLOR_THROTTLE_SHARE * (state.visualThrottle or 0)
        + cfg.LOAD_COLOR_BURST_SHARE * (state.visualBurst or 0))
    if load <= 0 then return color[1], color[2], color[3] end
    load = math.min(load, 1)
    local dark = cfg.COLOR
    return color[1] + (dark[1] - color[1]) * load, color[2] + (dark[2] - color[2]) * load,
        color[3] + (dark[3] - color[3]) * load
end

local function updateControls(vehicle, dt)
    local state = vehicle.spec_AdvancedDamageSystem.exhaustSmoke
    if state == nil or state.draining or state.distanceCulled then return end
    local effect = ADS_VehiclePerformance.resolveEffect(vehicle, EFFECT_NAME)
    local shared = config()
    state.emissionEnabled = effect ~= nil and effect.value > 0 and not state.failed
        and ADS_VehicleProfile.getEngineFuelType(vehicle) == "diesel"
    if not state.emissionEnabled then state.startupBurstAtMs = nil; return end
    -- Motorized's asynchronous exhaust load can finish after the effect's
    -- handler ran during onPostLoad. Wait for valid sources without resetting
    -- the effect or scanning a ready vehicle on every frame.
    if #state.outlets == 0 then discoverOutlets(vehicle, state) end
    state.activeOutletCount = 0
    for _, outlet in ipairs(state.outlets) do
        -- The native effectNode is hidden by ADS itself. Test its source node
        -- instead, including parents hidden by cab/pipe configuration changes.
        outlet.isActive = entityExists(outlet.node) and getEffectiveVisibility(outlet.node)
        if outlet.isActive then
            state.activeOutletCount = state.activeOutletCount + 1
        else
            outlet.remainder = 0
        end
    end
    if not updateMix(state, effect, shared) then
        state.emissionEnabled, state.startupBurstAtMs = false, nil
        return
    end
    local mix = state.mix
    state.profile, state.color, state.loadColor = mix.profile, mix.color, mix.load
    -- Console presets stay exact; everything else follows the player's settings.
    local lifespanScale, sizeScale, rateScale = 1, 1, 1
    if not mix.debug then
        lifespanScale = getSettingScale(shared, "LIFESPAN")
        sizeScale, rateScale = getSettingScale(shared, "SIZE"), getSettingScale(shared, "RATE")
    end
    local amountRate, amountSize = getAmount(mix.value)
    state.lifespanMs = number(mix.lifespan * lifespanScale, 1, 0.5, shared.MAX_LIFESPAN) * 1000
    state.size = number(amountSize * sizeScale, 1, 0.1, shared.MAX_SIZE)
    state.rate = number(amountRate * rateScale, 1, 0, shared.MAX_RATE)
    -- Longer lifetimes and higher rates need more slots. Scale both safety
    -- budgets together so the selected rate is preserved inside a bounded pool.
    local basePoolLimit = number(shared.POOL_LIMIT, 640, 16, 1024)
    local referenceLifespanMs = shared.POOL_REFERENCE_LIFESPAN * 1000
    state.poolLimit = math.ceil(basePoolLimit * math.max(1, state.lifespanMs / referenceLifespanMs) * math.max(1, state.rate))
    state.emissionRateLimit = math.min(shared.MAX_SPAWN_RATE, basePoolLimit * 900 / referenceLifespanMs) * state.rate
    state.emissionEnabled = state.rate > 0
    if not state.emissionEnabled then state.startupBurstAtMs = nil end
    state.frequency = number(vehicle:getMotorRpmReal(), 800, 0) * shared.PULSE_HZ_PER_RPM
    state.frequency = math.clamp(state.frequency, shared.PULSE_MIN_HZ, shared.PULSE_MAX_HZ)
    if vehicle:getIsMotorStarted() then
        state.demand = getDemand(vehicle, state, shared, dt)
    else
        state.lastThrottle, state.burst, state.emissionDemand, state.demand = nil, 0, nil, 0
    end
end

function M.onMotorStateChanged(vehicle, previousState, currentState)
    if ADS_Utils.isHeadlessServer() then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    local state = spec ~= nil and spec.exhaustSmoke or nil
    if state == nil or state.distanceCulled then return end
    if state.stockSuppressed then hideStockEffects(state) end
    if MotorState == nil or currentState == nil then return end
    if currentState ~= MotorState.STARTING and currentState ~= MotorState.ON then
        state.startupBurstAtMs = nil
        return
    end
    -- Native STARTING is reached when ADS actually allows the start, unlike
    -- isCranking, which also includes refused/failed starter attempts. Ignore
    -- repeated state packets and a restored ON engine; neither is a new start.
    if currentState ~= MotorState.STARTING or previousState == nil
        or previousState == MotorState.STARTING or previousState == MotorState.ON or state.draining then return end
    -- Refresh once at the event to check the active effect before scheduling.
    -- Ordinary control evaluation stays on its existing timer.
    updateControls(vehicle, ADS_Config.SPECIALIZATION.UPDATE_DELAY)
    if state.emissionEnabled then
        state.startupBurstAtMs = state.clockMs + config().STARTUP_BURST_DELAY_MS
    end
end

function M.readOutlet(outlet, dt, vehicle, configuration)
    local cfg = configuration or config()
    local x, y, z
    if outlet.offset ~= nil then x, y, z = localToWorld(outlet.node, unpack(outlet.offset))
    else x, y, z = getWorldTranslation(outlet.node) end
    local dx, dy, dz
    if outlet.direction ~= nil then dx, dy, dz = localDirectionToWorld(outlet.node, unpack(outlet.direction))
    else dx, dy, dz = localDirectionToWorld(outlet.node, 0, 1, 0) end
    local length = math.sqrt(dx * dx + dy * dy + dz * dz)
    if length < 0.000001 then dx, dy, dz, length = 0, 1, 0, 1 end
    dx, dy, dz = dx / length, dy / length, dz / length
    x, y, z = x + dx * cfg.OUTLET_OFFSET_M, y + dy * cfg.OUTLET_OFFSET_M, z + dz * cfg.OUTLET_OFFSET_M
    local hasPrevious = outlet.x ~= nil
    local oldX, oldY, oldZ = outlet.x or x, outlet.y or y, outlet.z or z
    outlet.x, outlet.y, outlet.z = x, y, z
    local vx, vy, vz = (x - oldX) * 1000 / dt, (y - oldY) * 1000 / dt, (z - oldZ) * 1000 / dt
    local distance = math.sqrt((x - oldX)^2 + (y - oldY)^2 + (z - oldZ)^2)
    local component = outlet.componentNode
    local usesPhysics = vehicle.isServer and getLinearVelocity ~= nil and component ~= nil and entityExists(component)
    if usesPhysics then
        -- Render interpolation, pipe vibration and changing outlet rotation are
        -- not vehicle momentum. Capture the owning body's physical velocity.
        vx, vy, vz = getLinearVelocity(component)
    elseif not hasPrevious or dt > cfg.MAX_EMISSION_GAP_MS or distance > cfg.MAX_SOURCE_STEP_M then
        vx, vy, vz = 0, 0, 0
    else
        if outlet.vx ~= nil then
            local changeX, changeY, changeZ = vx - outlet.vx, vy - outlet.vy, vz - outlet.vz
            local change = math.sqrt(changeX * changeX + changeY * changeY + changeZ * changeZ)
            local allowed = cfg.MAX_MOTION_ACCEL_MPS2 * dt / 1000
            local blend = change > 0 and math.min(1, allowed / change) or 1
            vx, vy, vz = outlet.vx + changeX * blend, outlet.vy + changeY * blend, outlet.vz + changeZ * blend
        end
    end
    local speed = math.sqrt(vx * vx + vy * vy + vz * vz)
    if speed > cfg.MAX_SOURCE_SPEED_MPS then
        local scale = cfg.MAX_SOURCE_SPEED_MPS / speed
        vx, vy, vz = vx * scale, vy * scale, vz * scale
    end
    if not usesPhysics then outlet.vx, outlet.vy, outlet.vz = vx, vy, vz end
    return oldX, oldY, oldZ, x, y, z, dx, dy, dz, vx, vy, vz, distance
end

-- ----------------------------------------------------------
--                     SUBFRAME BIRTHS
-- ----------------------------------------------------------

local function integratedRate(seconds, base, amplitude, phase, omega)
    return base * seconds + amplitude / omega * (math.cos(phase) - math.cos(phase + omega * seconds))
end

function M.getLaunchDirection(state, dx, dy, dz, configuration)
    local spread = number((configuration or config()).JET_SPREAD_DEGREES, 3, 0, 15) * math.pi / 180
    if spread == 0 then return dx, dy, dz end
    -- Build a basis perpendicular to the real outlet, including vertical pipes.
    -- The direction is sampled only at birth; no shared steering moves old puffs.
    local ux, uy, uz = -dz, 0, dx
    if math.abs(dy) > 0.9 then ux, uy, uz = 0, dz, -dy end
    local length = math.sqrt(ux * ux + uy * uy + uz * uz)
    ux, uy, uz = ux / length, uy / length, uz / length
    local vx, vy, vz = dy * uz - dz * uy, dz * ux - dx * uz, dx * uy - dy * ux
    local angle = spread * math.sqrt(M.randomUnit(state))
    local azimuth = TWO_PI * M.randomUnit(state)
    local forward = math.cos(angle)
    local u, v = math.sin(angle) * math.cos(azimuth), math.sin(angle) * math.sin(azimuth)
    return dx * forward + ux * u + vx * v,
        dy * forward + uy * u + vy * v, dz * forward + uz * u + vz * v
end

local function emitFromOutlet(vehicle, state, outlet, dt, canEmit, phase)
    local ax, ay, az, bx, by, bz, dx, dy, dz, vx, vy, vz, distance = M.readOutlet(outlet, dt, vehicle)
    local cfg = config()
    if not canEmit or dt > cfg.MAX_EMISSION_GAP_MS or distance > cfg.MAX_SOURCE_STEP_M then
        outlet.remainder = 0
        return
    end
    local seconds, omega = dt / 1000, state.frequency * TWO_PI
    local idle, loaded = cfg.IDLE_RATE, cfg.DEMAND_RATE * (state.visualDemand or 0)
    local base = (idle + loaded) * state.rate
    local amplitude = (idle * cfg.IDLE_PULSE_DEPTH + loaded * cfg.DEMAND_PULSE_DEPTH) * state.rate
    local scale = math.min(1, state.emissionRateLimit / math.max(base, 0.001)) / state.activeOutletCount
    base, amplitude = base * scale, amplitude * scale
    local remainder = outlet.remainder
    local total = remainder + integratedRate(seconds, base, amplitude, phase, omega)
    local births = math.floor(total)
    outlet.remainder = total - births
    local count = math.min(births, math.max(cfg.MAX_BIRTHS_PER_FRAME - state.birthsThisFrame, 0))
    for i = 1, count do
        -- Invert the monotone emission integral. This gives each birth a time
        -- inside the frame even at changing rpm, instead of emitting a batch
        -- at the vehicle's newest position and spacing it by eye.
        local target = math.ceil(i * births / count) - remainder
        local low, high = 0, seconds
        for _ = 1, cfg.BIRTH_TIME_ITERATIONS do
            local middle = (low + high) * 0.5
            if integratedRate(middle, base, amplitude, phase, omega) < target then low = middle else high = middle end
        end
        local birthSeconds = (low + high) * 0.5
        local fraction = birthSeconds / seconds
        local throttle = state.visualThrottle or 0
        local energy = M.randomUnit(state) * 2 - 1
        local jetSpeed = cfg.EXIT_SPEED_MPS * (1 + cfg.THROTTLE_SPEED_GAIN * throttle)
            * (1 + cfg.JET_SPEED_VARIATION * energy)
        local hold = (cfg.JET_HOLD_SECONDS + cfg.THROTTLE_JET_HOLD_SECONDS * throttle)
            * (1 + cfg.JET_SPEED_VARIATION * energy)
        local jetX, jetY, jetZ = M.getLaunchDirection(state, dx, dy, dz)
        local red, green, blue = getBirthColor(state, cfg)
        local puff = {
            bornMs = state.clockMs - dt + birthSeconds * 1000, lifespanMs = state.lifespanMs,
            originX = ax + (bx - ax) * fraction, originY = ay + (by - ay) * fraction,
            originZ = az + (bz - az) * fraction,
            jetX = jetX * jetSpeed, jetY = jetY * jetSpeed, jetZ = jetZ * jetSpeed,
            motionX = vx, motionY = vy, motionZ = vz,
            jetHoldSeconds = math.max(hold, 0),
            jetTau = number(cfg.JET_DECAY_SECONDS * (1 + cfg.JET_DECAY_VARIATION * energy), 0.14, 0.01),
            motionTau = number(cfg.MOTION_DECAY_SECONDS * (1 + cfg.THROTTLE_MOTION_DECAY_GAIN * throttle), 1.8, 0.01),
            riseTau = number(cfg.RISE_DELAY_SECONDS, 0.6, 0.01),
            driftTau = number(cfg.DRIFT_DELAY_SECONDS, 0.8, 0.01), riseSpeed = cfg.RISE_SPEED_MPS,
            driftX = (M.randomUnit(state) * 2 - 1) * cfg.DRIFT_SPEED_MPS,
            driftZ = (M.randomUnit(state) * 2 - 1) * cfg.DRIFT_SPEED_MPS,
            curlStartSeconds = math.max(hold + cfg.CURL_DELAY_SECONDS, 0),
            curlRampSeconds = number(cfg.CURL_RAMP_SECONDS, 0.45, 0.01),
            curlRadius = cfg.CURL_RADIUS_M + cfg.THROTTLE_CURL_RADIUS_M * throttle,
            curlOmega = TWO_PI * cfg.CURL_FREQUENCY_HZ
                * (1 + cfg.CURL_FREQUENCY_VARIATION * (M.randomUnit(state) * 2 - 1)),
            curlPhase = M.randomUnit(state) * TWO_PI, curlVerticalPhase = M.randomUnit(state) * TWO_PI,
            curlVerticalShare = cfg.CURL_VERTICAL_SHARE,
            startSize = cfg.START_SIZE_M * state.size * (1 + cfg.THROTTLE_SIZE_GAIN * throttle)
                * (0.92 + 0.16 * M.randomUnit(state)),
            growth = cfg.GROWTH_MPS * state.size * (1 + cfg.GROWTH_VARIATION * (M.randomUnit(state) * 2 - 1)),
            opacity = math.clamp(cfg.OPACITY * (1 + cfg.THROTTLE_OPACITY_GAIN * throttle), 0, 1),
            fadeInMs = math.max(cfg.FADE_IN_MS, 1), fadeStart = math.clamp(cfg.FADE_OUT_SHARE, 0, 0.95),
            red = red, green = green, blue = blue
        }
        state.birthsThisFrame = state.birthsThisFrame + 1
        if not M.emitPuff(state, puff) then break end
    end
end

-- ----------------------------------------------------------
--                      EFFECT LIFECYCLE
-- ----------------------------------------------------------

function M.release(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local state = spec ~= nil and spec.exhaustSmoke or nil
    if state == nil then return end
    setStockSuppression(vehicle, state, false)
    M.releasePuffLayer(state)
    spec.activeFunctions[EFFECT_NAME] = nil
    spec.exhaustSmoke = nil
end

-- Keep the display decision local to the camera. Entering a vehicle takes
-- precedence over a cached far result, including after a camera switch.
local function isDistant(vehicle, spec, dt)
    local cfg = ADS_Config.SPECIALIZATION
    local limit = cfg.PUFF_CULL_DISTANCE
    if limit == nil or limit <= 0 or vehicle.rootNode == nil or g_cameraManager == nil
        or g_cameraManager.getActiveCamera == nil then return false end
    local root = vehicle.rootVehicle or vehicle
    if root.getIsEntered ~= nil and root:getIsEntered() then
        spec.puffDistanceTimer = 0
        return false
    end
    spec.puffDistanceTimer = (spec.puffDistanceTimer or 0) - dt
    if spec.puffDistanceTimer > 0 then return spec.puffsDistant end
    spec.puffDistanceTimer = cfg.PUFF_CULL_INTERVAL
    local camera = g_cameraManager:getActiveCamera()
    if camera == nil or camera == 0 or not entityExists(camera) or not entityExists(vehicle.rootNode) then
        return false
    end
    local x, y, z = getWorldTranslation(vehicle.rootNode)
    local cx, cy, cz = getWorldTranslation(camera)
    if spec.puffsDistant then limit = math.max(limit - cfg.PUFF_CULL_HYSTERESIS, 0) end
    return (x - cx)^2 + (y - cy)^2 + (z - cz)^2 > limit * limit
end

-- The owner supplies normalized demand (zero at idle, nil to drain) and
-- retains the returned layer until the last puff expires or the owner goes away.
function M.updateAuxiliaryExhaust(vehicle, spec, state, node, cfg, dt, demand)
    local shared = config()
    if shared.ENABLED == false then
        if state ~= nil then M.releasePuffLayer(state) end
        return nil
    end
    if demand ~= nil then
        spec.puffsDistant = isDistant(vehicle, spec, dt)
        if spec.puffsDistant then demand = nil end
    end
    if demand == nil then
        if state == nil then return nil end
        M.updatePuffLayer(state, dt)
        state.outlet = nil
        if #state.active > 0 then return state end
        M.releasePuffLayer(state)
        return nil
    end
    if state == nil then
        state = M.createPuffLayer(nil, "auxiliary exhaust")
        state.activeOutletCount, state.frequency, state.phase = 1, cfg.PULSE_HZ, 0
        state.color, state.loadColor = cfg.COLOR, 1
        state.poolLimit = cfg.POOL_LIMIT
        state.emissionRateLimit = shared.MAX_SPAWN_RATE
    end
    if state.outlet == nil then state.outlet = M.createPuffOutlet(vehicle, node) end
    if state.sizeSetting ~= shared.SIZE or state.rateSetting ~= shared.RATE or state.lifeSetting ~= shared.LIFESPAN then
        state.sizeSetting, state.rateSetting, state.lifeSetting = shared.SIZE, shared.RATE, shared.LIFESPAN
        state.size = cfg.SIZE * getSettingScale(shared, "SIZE")
        state.rate = cfg.RATE * getSettingScale(shared, "RATE")
        state.lifespanMs = cfg.LIFESPAN_MS * getSettingScale(shared, "LIFESPAN")
    end
    M.updatePuffLayer(state, dt)
    state.visualThrottle, state.visualDemand, state.birthsThisFrame = demand, demand, 0
    if not state.failed then emitFromOutlet(vehicle, state, state.outlet, dt, true, state.phase) end
    state.phase = (state.phase + dt / 1000 * state.frequency * TWO_PI) % TWO_PI
    return state
end

local function setLayerDistance(state, distant)
    if state == nil or (state.distanceCulled == true) == distant then return end
    state.distanceCulled = distant
    -- Never interpolate a trail from the old position when rendering resumes.
    for _, outlet in ipairs(state.outlets) do
        outlet.x, outlet.y, outlet.z = nil, nil, nil
        outlet.vx, outlet.vy, outlet.vz, outlet.remainder = nil, nil, nil, 0
    end
end

function M.skipDistantPresentation(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then return true end
    local smoke, dust = spec.exhaustSmoke, spec.radiatorFanDust
    if smoke == nil and dust == nil then return true end
    if vehicle:getIsADSExcluded() then
        M.release(vehicle)
        if dust ~= nil then ADS_Consumables.releaseRadiatorFanDust(vehicle) end
        return true
    end
    local distant = isDistant(vehicle, spec, dt)
    spec.puffsDistant = distant
    if not distant then
        if smoke ~= nil and smoke.distanceCulled then
            setLayerDistance(smoke, false)
            updateControls(vehicle, ADS_Config.SPECIALIZATION.UPDATE_DELAY)
        end
        if dust ~= nil and dust.distanceCulled then setLayerDistance(dust, false) end
        return false
    end
    local active = false
    if smoke ~= nil then
        if not smoke.distanceCulled then
            setLayerDistance(smoke, true)
            setStockSuppression(vehicle, smoke, false)
            smoke.lastThrottle, smoke.burst, smoke.emissionDemand, smoke.demand = nil, 0, nil, 0
        end
        smoke.startupBurstAtMs = nil
        if #smoke.active > 0 then M.updatePuffLayer(smoke, dt) end
        active = #smoke.active > 0
        if smoke.draining and not active then M.release(vehicle) end
    end
    if dust ~= nil then
        setLayerDistance(dust, true)
        if #dust.active > 0 then M.updatePuffLayer(dust, dt) end
        if not dust.emitting and #dust.active == 0 then ADS_Consumables.releaseRadiatorFanDust(vehicle) end
        active = active or #dust.active > 0
    end
    if active and vehicle.raiseActive ~= nil then vehicle:raiseActive() end
    return true
end

function M.update(vehicle, dt)
    if ADS_Utils.isHeadlessServer() then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    local state = spec ~= nil and spec.exhaustSmoke or nil
    if state == nil or dt <= 0 then return end
    if vehicle:getIsADSExcluded() then M.release(vehicle); return end
    M.updatePuffLayer(state, dt)
    state.birthsThisFrame = 0
    local running = vehicle:getIsMotorStarted()
    local starting = MotorState ~= nil and vehicle.getMotorState ~= nil
        and vehicle:getMotorState() == MotorState.STARTING
    -- Only the short envelope is evaluated per frame, alongside puff motion;
    -- this keeps its fade smooth without changing actual throttle or rpm.
    local startupThrottle, startupAge = getStartupThrottle(state)
    state.visualThrottle = math.max(state.lastThrottle or 0, startupThrottle)
    state.visualDemand = state.demand or 0
    state.visualBurst = state.burst or 0
    if startupThrottle > 0 then
        local shared = config()
        local startupBurst = math.exp(-startupAge / shared.BURST_DECAY_MS) * startupThrottle
        local startupDemand = shared.THROTTLE_EMISSION * startupThrottle ^ shared.THROTTLE_EMISSION_EXPONENT
            + shared.BURST_EMISSION * startupBurst
        state.visualDemand = math.max(state.visualDemand, startupDemand)
        state.visualBurst = math.max(state.visualBurst, startupBurst)
    end
    local canEmit = not state.draining and state.emissionEnabled and (running or starting) and not state.failed
        and state.activeOutletCount > 0
    local phase = state.phase
    for _, outlet in ipairs(state.outlets) do
        if entityExists(outlet.node) then
            emitFromOutlet(vehicle, state, outlet, dt, canEmit and outlet.isActive, phase)
        end
    end
    state.phase = (phase + dt / 1000 * state.frequency * TWO_PI) % TWO_PI
    setStockSuppression(vehicle, state,
        canEmit and not state.failed and #state.active > 0)
    if not running then state.lastThrottle, state.burst, state.emissionDemand, state.demand = nil, 0, nil, 0 end
    if state.draining and #state.active == 0 then M.release(vehicle); return end
    if (canEmit or #state.active > 0) and vehicle.raiseActive ~= nil then vehicle:raiseActive() end
end

local function apply(vehicle)
    if ADS_Utils.isHeadlessServer() then return end
    if not vehicle.isClient or vehicle.spec_motorized == nil or config().ENABLED == false then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    local state = spec.exhaustSmoke
    if state == nil then
        state = M.createPuffLayer()
        state.outlets, state.activeOutletCount, state.phase, state.frequency = {}, 0, 0, 5
        spec.exhaustSmoke = state
        discoverOutlets(vehicle, state)
        -- Seed the source pose before the first presentation frame; otherwise
        -- puffs born in that frame would miss the vehicle's inherited motion.
        for _, outlet in ipairs(state.outlets) do M.readOutlet(outlet, 1, vehicle) end
    end
    state.draining = false
    spec.activeFunctions[EFFECT_NAME] = updateControls
    updateControls(vehicle, ADS_Config.SPECIALIZATION.UPDATE_DELAY)
end

function M.onConfigChanged()
    if ADS_Utils.isHeadlessServer() then return end
    local enabled = config().ENABLED ~= false
    if enabled == smokeEnabled then return end
    smokeEnabled = enabled
    if ADS_Main == nil or ADS_Main.vehicles == nil then return end

    for _, vehicle in pairs(ADS_Main.vehicles) do
        if vehicle.spec_AdvancedDamageSystem ~= nil then
            if not enabled then
                M.release(vehicle)
            elseif vehicle.isClient and not vehicle:getIsADSExcluded() then
                local effect = ADS_VehiclePerformance.resolveEffect(vehicle, EFFECT_NAME)
                if effect ~= nil and effect.value > 0 then apply(vehicle) end
            end
        end
    end
end

local function remove(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local state = spec ~= nil and spec.exhaustSmoke or nil
    if state == nil then return end
    state.draining, state.emissionEnabled = true, false
    state.startupBurstAtMs = nil
    setStockSuppression(vehicle, state, false)
    if vehicle:getIsADSExcluded() or #state.active == 0 then M.release(vehicle) end
end

ADS_VehiclePerformance.EffectRegistry[EFFECT_NAME].handler = {apply = apply, remove = remove}

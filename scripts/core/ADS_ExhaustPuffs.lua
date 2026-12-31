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
-- Before native STARTING, cold diesels produce white mist between firings.
-- Prolonged warm cranking with fuel leaves a faint haze, even without audio
-- or a firing profile. Actual strokes add stronger jets to that same layer.
-- After ON, misfires with unburned fuel add a separate pale jet
-- over the normal running plume, using the same clock as the motor dip.
-- On handoff to normal idle, the latest visible jet finishes its emission
-- and fades independently of the running plume.
-- Held diesel cranks use the replicated mixture from ADS_DieselFuel. The
-- preview, legacy and terminal paths retain their tank and pump checks.
-- The diesel starter profile scales white mist independently of firing audio.
-- With no compression, injected fuel forms mist without firing pulses.
-- A cab test can supply a temperature for these jets without changing coolant.
-- Warm haze bridges PASSED and the first part of STARTING. Physical starts
-- finish their last actual strokes. Only previews use the recorded roll.
-- A physical diesel emits its soot impulse at starter release, alongside
-- the last real strokes. A later stall cancels the rest of the jet. Neither
-- STARTING nor a late join replays this one-shot. Timed starts keep their
-- scheduled cue. A DPF suppresses the extra soot jet, not the mist or the
-- running exhaust. Unfiltered road diesels have a softer catch.
-- After prolonged fuel delivery, the soot jet grows denser while the white
-- particles of the final roll fade together from the starter release.
-- The impulse never changes engine inputs or replays on ON/load.
-- The same impulse carries soot according to current and retained cranking time,
-- injection control, intake, injectors and DPF. Stroke mist stays separate.
-- Dedicated hosts never allocate a layer. Distant clients drain existing
-- particles and return the exhaust outlet to the native renderer.
-- Presentation must run every frame: births are timed inside the frame and
-- each already emitted puff has an independent position, size and fade.
-- Color profiles use numeric effect metadata for normal save/network
-- synchronization. Effect color 0..1 blends from the stock smoke color to the
-- profile's full color. RGB is captured at birth; switching never recolors old
-- smoke. Effect intensity is the amount of smoke: a calibrated curve sets the
-- puff count and size. Jet pressure and startup soot affect opacity at birth.
-- The optional load share uses actual throttle and pedal rise separately
-- from the successful start's soot pulse.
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

local function getStartClockMs()
    return (g_currentMission and g_currentMission.time) or g_time or 0
end

local function getStartupThrottle(state)
    if state.startupBurstAtMs == nil then return 0, 0 end
    local shared = config()
    local age = getStartClockMs() - state.startupBurstAtMs
    if age < 0 then return 0, 0, -age end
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
    -- Only particles from this jet or catch share its fade. Keep their individual
    -- trajectories and never brighten a particle already fading naturally.
    local fade = puff.missJet or puff.coldRoll
    if fade and fade.fadeAtMs then
        u = math.max(u, math.min(1, (puff.bornMs + ageMs - fade.fadeAtMs) / fade.fadeMs))
    end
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
        local fade = slot.puff.missJet or slot.puff.coldRoll
        if age >= slot.puff.lifespanMs or (fade and fade.fadeEndMs and state.clockMs >= fade.fadeEndMs) then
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

-- The startup jet has its own soot content. Applying full pedal darkening
-- to that simulated throttle as well would bypass the DPF on a warm start.
local function getBirthColor(state, cfg)
    local color = state.color
    local throttle = state.visualSoot and (state.lastThrottle or 0) or state.visualThrottle or 0
    local load = (state.loadColor or 0) * (cfg.LOAD_COLOR_THROTTLE_SHARE * throttle
        + cfg.LOAD_COLOR_BURST_SHARE * (state.visualBurst or 0))
    if state.visualSoot then load = math.max(load, state.visualSoot) end
    if load <= 0 then return color[1], color[2], color[3] end
    load = math.min(load, 1)
    local dark = cfg.COLOR
    return color[1] + (dark[1] - color[1]) * load, color[2] + (dark[2] - color[2]) * load,
        color[3] + (dark[3] - color[3]) * load
end

local function updateControls(vehicle, dt)
    local state = vehicle.spec_AdvancedDamageSystem.exhaustSmoke
    if state == nil or state.draining or state.distanceCulled then return end
    -- Sample the tank lazily, at most once per control tick while cranking.
    state.crankFuelShare = nil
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
            outlet.remainder, outlet.catchRemainder = 0, nil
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
    return effect
end

-- Sample once at the catch. The supply calculation already
-- combines the intake and installed filter; count each physical cause once.
local function getStartupSoot(vehicle, effect, cfg, crankMs)
    local spec = vehicle.spec_AdvancedDamageSystem
    local test = spec.starterTest
    local injection = ADS_VehicleProfile.getDieselInjectionType(vehicle)
    local electronic = injection ~= "mechanical" and (injection ~= nil or ADS_Electrical.hasElectronicEngineControl(vehicle))
    local filtered = ADS_VehicleProfile.getHasDieselParticulateFilter(vehicle)
    if test and test.exhaust then
        electronic, filtered = test.exhaust ~= "mechanical", test.exhaust == "dpf"
    end
    if filtered then return 0, 0 end
    local kind = spec.adsVehicleCapabilities and spec.adsVehicleCapabilities.resolvedVehicleType
    local scale = electronic and cfg.ELECTRONIC or cfg.MECHANICAL
    local quick, duration = cfg.QUICK, crankMs or 0
    if kind == "truck" then
        scale = electronic and cfg.ELECTRONIC_TRUCK or cfg.MECHANICAL_TRUCK
    elseif electronic and (kind == "car" or kind == "carFillable") then
        scale, quick = cfg.ELECTRONIC_CAR, 0
        duration = duration - cfg.BOOST_START_MS
    end
    local restriction = ADS_VehiclePerformance.ConditionRegistry.INSUFFICIENT_AIR_SUPPLY.state.calculateProgress(vehicle)
    local injector = 0
    for _, part in ipairs(effect.contributions or {}) do
        local source = part.source
        if source and source.breakdownId == "INJECTOR_SET_FAILURE" then
            injector = math.max(injector, part.value / ADS_Config.BREAKDOWNS.INJECTOR_SET_FAILURE.EXHAUST.INTENSITY.max)
        elseif source and source.kind == "wear" and source.componentId == "injectorSet" then
            injector = math.max(injector, part.severity)
        elseif source and source.breakdownId == "INSUFFICIENT_AIR_SUPPLY" then
            restriction = math.max(restriction, part.severity)
        end
    end
    if test then
        if test.injector then injector = 1 end
        if test.intake then restriction = 1 end
    end
    -- The server includes the fading share of interrupted attempts once.
    -- Faults can still produce soot on a quick unfiltered start.
    local elapsed = math.max(duration, 0) / math.max(cfg.BUILD_MS, 1)
    local build = 1 - math.exp(-(elapsed ^ cfg.BUILD_EXPONENT))
    local fault = cfg.INJECTOR_GAIN * injector + cfg.RESTRICTION_GAIN * restriction
    local soot = scale * (quick + (cfg.LONG - quick) * build) + fault
    -- Ease the visual throttle as well as tint. A trace of soot should
    -- not launch a full-speed jet, especially just above the car threshold.
    local jet = math.min(1, scale + fault, soot / math.max(cfg.QUICK, 0.001))
    return soot, math.sqrt(jet)
end

local function applyStartupSoot(vehicle, state, effect, crankMs)
    local cfg = config().STARTUP_SOOT
    local soot, throttle = getStartupSoot(vehicle, effect, cfg, crankMs)
    state.startupSoot = soot
    state.startupThrottleScale = throttle
    state.startupJetShare = soot > 0 and (cfg.MIN_JET_SHARE + (1 - cfg.MIN_JET_SHARE) * math.min(soot, 1)) or 0
    -- Use duration alone so a short start with faulty injectors keeps its
    -- existing puff. White mist still uses this timing on filtered engines.
    local t = math.clamp(((crankMs or 0) - cfg.BOOST_START_MS) / math.max(1, cfg.BOOST_FULL_MS - cfg.BOOST_START_MS), 0, 1)
    local boost = t * t * (3 - 2 * t)
    state.longCrankShare = boost
    state.startupOpacityGain = cfg.OPACITY_GAIN + boost * (cfg.LONG_OPACITY_GAIN - cfg.OPACITY_GAIN)
    state.startupSizeGain = cfg.SIZE_GAIN + boost * (cfg.LONG_SIZE_GAIN - cfg.SIZE_GAIN)
end

-- Refresh the visible outlets once on the event, even between control ticks.
local function scheduleStartup(vehicle, state, crankMs, atMs)
    local effect = updateControls(vehicle, ADS_Config.SPECIALIZATION.UPDATE_DELAY)
    if state.emissionEnabled then
        state.startupBeganMs = getStartClockMs()
        state.startupBurstAtMs = atMs or state.startupBeganMs
        applyStartupSoot(vehicle, state, effect, crankMs)
        if state.activeOutletCount > 0 then setStockSuppression(vehicle, state, true) end
    end
end

function M.receiveStarterSoot(vehicle, crankMs, released)
    local spec = vehicle.spec_AdvancedDamageSystem
    if released then
        local state = spec.exhaustSmoke
        if not spec.physicalStarterReleased or not state or state.draining or state.distanceCulled
            or state.runUpBurst or ADS_Utils.isHeadlessServer() then return end
        state.runUpBurst = true
        scheduleStartup(vehicle, state, crankMs, spec.starterReleaseMs)
        return
    end
    -- A direct retry can reach STARTING locally before the server's reply.
    -- Update the pending burst in place without triggering a second puff.
    local motor = vehicle:getMotorState()
    if motor ~= MotorState.STARTING and motor ~= MotorState.ON then
        spec.pendingCrankMs = crankMs
        return
    end
    local state = spec.exhaustSmoke
    if state and state.startupBurstAtMs and state.emissionEnabled and not state.distanceCulled then
        local effect = ADS_VehiclePerformance.resolveEffect(vehicle, EFFECT_NAME)
        if effect then applyStartupSoot(vehicle, state, effect, crankMs) end
    end
end

function M.onMotorStateChanged(vehicle, previousState, currentState, crankMs)
    if ADS_Utils.isHeadlessServer() then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    local state = spec ~= nil and spec.exhaustSmoke or nil
    if state == nil or state.distanceCulled then return end
    if state.stockSuppressed then hideStockEffects(state) end
    if MotorState == nil or currentState == nil then return end
    if currentState ~= MotorState.STARTING and currentState ~= MotorState.ON then
        state.startupBurstAtMs, state.runUpBurst = nil, nil
        if previousState ~= currentState and (currentState == MotorState.OFF
            or previousState == MotorState.STARTING or previousState == MotorState.ON) then
            state.coldCatch = nil
        end
        return
    end
    -- Native STARTING is reached when ADS actually allows the start, unlike
    -- isCranking, which also includes refused/failed starter attempts. Ignore
    -- repeated state packets and a restored ON engine; neither is a new start.
    if currentState ~= MotorState.STARTING or previousState == nil
        or previousState == MotorState.STARTING or previousState == MotorState.ON or state.draining then return end
    -- The physical release was already presented, possibly outside this
    -- listener's range. Even an expired impulse must not be re-armed here.
    state.runUpBurst = nil
    if not spec.physicalStarterReleased then scheduleStartup(vehicle, state, crankMs, spec.starterReleaseMs) end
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

-- The starter countdown ends before the recording does. Follow that recording
-- independently of the key, without replaying old strokes on a delayed frame.
function M.setColdCatch(vehicle, pitchOffset, playedRoll)
    local state = vehicle.spec_AdvancedDamageSystem.exhaustSmoke
    if not state then return end
    state.coldCatch = nil
    if pitchOffset == nil or state.draining or state.distanceCulled or not config().COLD_CRANK.ENABLED then return end
    state.coldCatch = {elapsedMs = 0, speed = 1 + pitchOffset, nextStroke = 1, playedRoll = playedRoll}
end

local function updateColdCatch(vehicle, state, dt)
    local cycle = state.coldCatch
    local cfg = config().COLD_CRANK
    local clipMs = cycle.playedRoll and ADS_Audio.getPlaybackElapsed(vehicle, "vehicle.coldStartCatch")
    local previous = cycle.elapsedMs
    cycle.elapsedMs = clipMs and clipMs > previous and clipMs or previous + dt * cycle.speed
    local stroke = cfg.CATCH_STROKES[cycle.nextStroke]
    if not cfg.ENABLED or (not stroke and cycle.elapsedMs - cycle.firingMs >= cfg.FIRING_DURATION_MS * cycle.speed) then
        state.coldCatch = nil
        return nil
    end
    while stroke and stroke[1] <= cycle.elapsedMs do
        cycle.firingMs, cycle.firingStrength = cycle.elapsedMs, stroke[2]
        cycle.nextStroke = cycle.nextStroke + 1
        stroke = cfg.CATCH_STROKES[cycle.nextStroke]
    end
    -- The recording and stroke clock continue even once the white tail is gone.
    if cycle.fadeEndMs and state.clockMs >= cycle.fadeEndMs then return nil end
    return cycle
end

-- ADS models restrictions separately from a complete loss of injection.
-- A terminal compression or valve failure still allows fuel delivery. Any
-- accompanying fuel or control failure takes precedence over that case.
local function getCrankFuelShare(vehicle, spec, cycle)
    local failed = (spec.observedStarter and spec.observedStarter.id == "ENGINE_FAILURE")
        or (spec.effectRuntime and spec.effectRuntime.ENGINE_FAILURE)
    local noCompression = false
    if failed then
        local failure = ADS_VehiclePerformance.resolveEffect(vehicle, "ENGINE_FAILURE")
        local parts = failure and failure.contributions
        if not parts or #parts == 0 then return 0 end
        for _, part in ipairs(parts) do
            local id = part.source and part.source.breakdownId
            if id ~= "CYLINDER_PISTON_CRANKTRAIN_FAILURE" and id ~= "CYLINDER_HEAD_VALVE_TRAIN_FAILURE" then
                return 0
            end
        end
        noCompression = true
    end
    local filter = spec.consumables and spec.consumables.fuelFilter
    local pump = spec.components and spec.components.highPressureFuelPump
    local injectors = spec.components and spec.components.injectorSet
    if (filter and filter.installed == false) or (pump and pump.installed == false)
        or (injectors and injectors.installed == false) then return 0 end
    -- A custom tank with no readable level is not evidence of an empty tank.
    if ADS_VehicleState.getFuelLevelRatio(vehicle) == 0 then return 0 end

    -- Wear and failure describe the same pump. The breakdown takes over
    -- from the fully worn value, never multiplying the two penalties.
    local cfg = config().CRANK_FUEL
    local breakdown = spec.activeBreakdowns and spec.activeBreakdowns.HIGH_PRESSURE_FUEL_PUMP_FAILURE
    local share = 1
    if breakdown then
        local progress = math.clamp(breakdown.breakdownProgress or 0, 0, 1)
        share = cfg.WORN_PUMP_SHARE * (1 - progress * progress)
    elseif pump and pump.resource then
        local start = ADS_Config.COMPONENTS.HARD_START.PUMP_WEAR_PROGRESS
        local worn = math.clamp((1 - pump.resource - start) / math.max(1 - start, 0.001), 0, 1)
        share = 1 - (1 - cfg.WORN_PUMP_SHARE) * worn * worn
    end
    -- Test cues can describe a bad pump on a healthy tractor. A replica
    -- receiving just the cue has no local starterTest table.
    local preview = spec.starterTest and spec.starterTest.pump
    if not breakdown and cycle.faults and cycle.faults.pump then
        preview = preview or not pump or (1 - (pump.resource or 1) < ADS_Config.COMPONENTS.HARD_START.PUMP_WEAR_PROGRESS)
    end
    if preview then
        share = math.min(share, cfg.PREVIEW_PUMP_SHARE)
    end
    return share, noCompression
end

local function getCrankTemperature(spec, threshold)
    local temp = spec.starterTest and spec.starterTest.temperatureC or spec.rawEngineTemperature
    if not temp or temp <= -90 then temp = spec.engineTemperature or threshold end
    return temp
end

-- Battery, starter and unclassified delays have no firing schedule. Use
-- the same actual engagement as the starter loop, never a key press alone.
local plainWarmCrank = {warm = true, faults = {}}
local plainColdCrank = {}
local compressionFault = {compression = true}
local function getActiveCrank(spec)
    local observed, runtime = spec.observedStarter, spec.effectRuntime
    if not observed then
        if not (spec.startButtonHeld or spec.physicalStarterReleased) or not runtime then return end
        local failed = runtime.ENGINE_FAILURE and runtime.ENGINE_FAILURE.status == "CRANKING"
        local hard = runtime.ENGINE_HARD_START_MODIFIER
        if not failed and (not hard or hard.status ~= "CRANKING") then return end
    end
    local voice = spec.starterVoice
    if voice and voice.warm then return voice end
    local threshold = ADS_Config.RUNTIME_STATES.COLD_ENGINE.DIESEL_THRESHOLD_C
    return getCrankTemperature(spec, threshold) < threshold and plainColdCrank or plainWarmCrank
end

-- Combine the symptoms once per stroke, without resampling the rhythm.
local function setWarmStroke(mist, shared, cfg, faults, temp, threshold)
    local cool = math.clamp((cfg.HOT_C - temp) / math.max(cfg.HOT_C - threshold, 1), 0, 1)
    local density = (1 + cfg.COOL_DENSITY_GAIN * cool)
        * (faults.injector and cfg.INJECTOR_DENSITY or 1)
        * (faults.compression and cfg.COMPRESSION_DENSITY or 1)
    density = math.clamp(density, 0, cfg.MAX_DENSITY)
    local share = math.clamp(cfg.WHITE_SHARE + cfg.COOL_WHITE_GAIN * cool
        + (faults.injector and cfg.INJECTOR_WHITE_GAIN or 0)
        + (faults.compression and cfg.COMPRESSION_WHITE_GAIN or 0), 0, 1)
    local dark, white = shared.COLOR, M.getProfile("white").COLOR
    for i = 1, 3 do mist.color[i] = dark[i] + (white[i] - dark[i]) * share end
    mist.size = math.min(cfg.SIZE * math.sqrt(density) * mist.sizeScale, shared.MAX_SIZE)
    mist.lifespanMs = math.min(cfg.LIFESPAN_MS * mist.lifeScale, shared.MAX_LIFESPAN * 1000)
    mist.extraPuffs = cfg.FIRING_EXTRA_PUFFS * density * mist.rateScale
    mist.hazeRate = cfg.HAZE_RATE * mist.rateScale
end

local function applyFiringJet(state, shared, cfg, mist, age, duration, dt, strength)
    mist.pressure, mist.extraRate, mist.leading = 0, 0, false
    if age then
        -- The leading puff appears with the sound. Integrate the remaining
        -- triangular pulse over the frame so low FPS cannot multiply the jet.
        if age == 0 then
            mist.leading, mist.pressure = true, strength
            -- The leading puff is emitted last, at the pipe's newest pose.
            -- Thin the older births first when the startup burst fills the pool.
            local available = #state.free + math.max(0, math.min(shared.MAX_NEW_SLOTS_PER_FRAME,
                state.poolLimit - #state.slots))
            mist.pipeBudget = math.max(1, math.floor(math.min(available, shared.MAX_BIRTHS_PER_FRAME)
                / state.activeOutletCount))
        elseif age < duration + dt then
            local from = math.max(0, 1 - math.max(age - dt, 0) / duration)
            local to = math.max(0, 1 - age / duration)
            mist.pressure = strength * (from + to) * 0.5
            mist.extraRate = mist.extraPuffs * strength
                * (from * from - to * to) * 1000 / dt
        end
    end
    mist.speed = cfg.EXIT_SPEED_MPS + cfg.FIRING_SPEED_GAIN_MPS * mist.pressure
    return mist
end

-- The running exhaust keeps its original mix. Only an injected, unburned
-- charge gets a pale jet timed to the trough of the motor sound.
local function fadeMissMist(state, pulse, dt)
    if pulse.handoffMs == nil or not pulse.jetAge or pulse.fuel <= 0 then return end
    local mist = state.afterStartMist
    local jet = mist and mist.jet
    if not jet or not jet.emitted or jet.fadeAtMs then return end
    local response = ADS_Config.COMPONENTS.HARD_START.AFTER_START
    if pulse.age - pulse.handoffMs >= response.MISS.ATTACK_MS + response.MISS.RETURN_MS then return end
    jet.fadeAtMs = state.clockMs + dt - pulse.handoffMs
    jet.fadeMs = response.HANDOFF_MS
    jet.fadeEndMs = jet.fadeAtMs + jet.fadeMs
end

local function getMissEmission(state, spec, dt)
    local pulse = spec.dieselMiss
    local response = ADS_Config.COMPONENTS.HARD_START.AFTER_START.MISS
    local age = pulse.age - response.ATTACK_MS
    if pulse.fuel <= 0 or age < 0 or age >= response.MIST_MS + dt then return end
    local shared = config()
    local threshold = ADS_Config.RUNTIME_STATES.COLD_ENGINE.DIESEL_THRESHOLD_C
    local warm = pulse.temp > threshold
    local cfg = warm and shared.WARM_CRANK or shared.COLD_CRANK
    if not cfg.ENABLED then return end
    local mist = state.afterStartMist
    if pulse.leading and pulse.handoffMs == nil then
        mist = mist or {color = {}, overlay = true}
        state.afterStartMist = mist
        mist.jet = {}
        local white = M.getProfile("white").COLOR
        local tint = warm and (1 - cfg.WHITE_SHARE) * math.clamp((pulse.temp - threshold) / (cfg.HOT_C - threshold), 0, 1) or 0
        for i = 1, 3 do mist.color[i] = white[i] + (shared.COLOR[i] - white[i]) * tint end
        local profile = spec.starterSoundProfile
        local density = math.sqrt(pulse.fuel)
        mist.fuelScale = density * (profile and profile.MIST or 1)
        mist.size = math.min(shared.MAX_SIZE, response.MIST_SIZE * density * getSettingScale(shared, "SIZE"))
        mist.lifespanMs = math.min(shared.MAX_LIFESPAN * 1000, cfg.LIFESPAN_MS * getSettingScale(shared, "LIFESPAN"))
        mist.extraPuffs = response.MIST_PUFFS * density * getSettingScale(shared, "RATE")
        pulse.jetAge = 0
    elseif mist and pulse.jetAge and (pulse.handoffMs == nil or mist.jet.fadeAtMs) then
        pulse.jetAge = pulse.jetAge + dt
    else
        return
    end
    return applyFiringJet(state, shared, cfg, mist, pulse.jetAge, response.MIST_MS, dt, math.sqrt(pulse.fuel))
end

local function getCrankEmission(vehicle, state, spec, dt, cycle, overlay, untilCatch)
    local shared = config()
    local cfg = cycle.warm and shared.WARM_CRANK or shared.COLD_CRANK
    if not cfg.ENABLED then return nil end
    -- Physical cranks follow the server's live mixture, including individual
    -- interruptions. Retain the last value through the native catch tail.
    local crank = spec.observedStarter or (spec.effectRuntime and spec.effectRuntime.ENGINE_HARD_START_MODIFIER)
    if cycle.physical then
        local code = cycle.crank.mistCode or 1
        state.crankFuelShare, state.noCompression = (code - 1) / 10, false
    elseif crank and crank.mistCode and (crank == spec.observedStarter or crank.status == "CRANKING") then
        state.crankFuelShare, state.noCompression = (crank.mistCode - 1) / 10, false
    elseif state.crankFuelShare == nil then
        state.crankFuelShare, state.noCompression = getCrankFuelShare(vehicle, spec, cycle)
    end
    local fuel = state.crankFuelShare
    -- A later dry stroke in the same packet cannot erase a delivered pulse.
    if cycle.physical and cycle.firingMs == cycle.elapsedMs then fuel = math.max(fuel, cycle.firingStrength) end
    if fuel <= 0 then return nil end
    if cycle.warm and not state.warmCrankAtMs then
        state.warmCrankAtMs = state.clockMs - (cycle.elapsedMs or dt)
    end
    local duration = math.max(cfg.FIRING_DURATION_MS, 1)
    local age = cycle.firingMs and (cycle.elapsedMs - cycle.firingMs) / (cycle.speed or 1)
    if state.noCompression then age = nil end
    local key = cycle.warm and "warmCrankMist" or "crankMist"
    local mist = state[key]
    -- If the outlet was culled at ignition, do not replay a partial jet
    -- with the color or pressure of an earlier attempt on returning to view.
    if cycle.warm and age and age > 0 and (not mist or mist.seed ~= cycle.seed or mist.strokeMs ~= cycle.firingMs) then
        age = nil
    end
    if not mist then
        mist = {color = cycle.warm and {} or M.getProfile("white").COLOR}
        -- Preserve the warm mix while the starter loop gives way to the end
        -- sample. Never retain the voice or repeat its last firing.
        if cycle.warm then mist.tail = {warm = true} end
        state[key] = mist
    end
    local changed = mist.sizeSetting ~= shared.SIZE or mist.rateSetting ~= shared.RATE or mist.lifeSetting ~= shared.LIFESPAN
    if changed then
        mist.sizeSetting, mist.rateSetting, mist.lifeSetting = shared.SIZE, shared.RATE, shared.LIFESPAN
        mist.sizeScale = getSettingScale(shared, "SIZE")
        mist.rateScale = getSettingScale(shared, "RATE")
        mist.lifeScale = getSettingScale(shared, "LIFESPAN")
    end
    if not cycle.warm or age == 0 or changed or mist.startedAtMs ~= state.warmCrankAtMs or mist.seed ~= cycle.seed
        or mist.fuel ~= fuel or mist.noCompression ~= state.noCompression then
        local threshold = ADS_Config.RUNTIME_STATES.COLD_ENGINE.DIESEL_THRESHOLD_C
        local temp = getCrankTemperature(spec, threshold)
        local rate = fuel * (state.noCompression and shared.CRANK_FUEL.NO_COMPRESSION_RATE_GAIN or 1)
        if cycle.warm then
            local faults = state.noCompression and compressionFault or cycle.faults or plainWarmCrank.faults
            setWarmStroke(mist, shared, cfg, faults, temp, threshold)
            mist.tail.faults, mist.tail.seed = faults, cycle.seed
            mist.hazeRate = mist.hazeRate * rate
            mist.startedAtMs, mist.seed = state.warmCrankAtMs, cycle.seed
            mist.strokeMs = age and cycle.firingMs or nil
        else
            mist.size = math.min(cfg.SIZE * mist.sizeScale, shared.MAX_SIZE)
            mist.lifespanMs = math.min(cfg.LIFESPAN_MS * mist.lifeScale, shared.MAX_LIFESPAN * 1000)
            local cold = math.clamp((threshold - temp) / math.max(threshold - cfg.FULL_EFFECT_C, 1), 0, 1)
            mist.rate = (cfg.RATE + (cfg.FROST_RATE - cfg.RATE) * cold) * mist.rateScale * rate
            mist.extraPuffs = cfg.FIRING_EXTRA_PUFFS * mist.rateScale
        end
        if mist.fuel ~= fuel then mist.fuel, mist.fuelScale = fuel, math.sqrt(fuel) end
        mist.noCompression = state.noCompression
        mist.size = mist.size * mist.fuelScale
        mist.extraPuffs = mist.extraPuffs * fuel
    end
    if cycle.warm then
        local elapsed = state.clockMs - state.warmCrankAtMs - cfg.HAZE_DELAY_MS
        mist.rate = mist.hazeRate * math.clamp((elapsed - 0.5 * dt) / math.max(cfg.HAZE_RISE_MS, 1), 0, 1)
        if untilCatch then
            local window = math.max(1, state.startupBurstAtMs - state.startupBeganMs)
            mist.rate = mist.rate * (1 + cfg.CATCH_HAZE_GAIN * math.clamp(1 - untilCatch / window, 0, 1))
        end
    end
    mist.overlay = overlay
    return applyFiringJet(state, shared, cfg, mist, age, duration, dt, cycle.firingStrength)
end

local function emitFromOutlet(vehicle, state, outlet, dt, canEmit, phase, mist)
    local ax, ay, az, bx, by, bz, dx, dy, dz, vx, vy, vz, distance = M.readOutlet(outlet, dt, vehicle)
    local cfg = config()
    if not canEmit or dt > cfg.MAX_EMISSION_GAP_MS or distance > cfg.MAX_SOURCE_STEP_M then
        outlet.remainder, outlet.catchRemainder = 0, nil
        return
    end
    if mist and not mist.overlay and mist.rate == 0 and not mist.leading and mist.extraRate == 0 then return end
    local seconds, omega = dt / 1000, state.frequency * TWO_PI
    local base, amplitude, limit
    if mist and not mist.overlay then
        base, amplitude = mist.rate + mist.extraRate, mist.rate * cfg.DEMAND_PULSE_DEPTH
        limit = cfg.MAX_SPAWN_RATE
    else
        local idle, loaded = cfg.IDLE_RATE, cfg.DEMAND_RATE * (state.visualDemand or 0)
        base = (idle + loaded) * state.rate
        amplitude = (idle * cfg.IDLE_PULSE_DEPTH + loaded * cfg.DEMAND_PULSE_DEPTH) * state.rate
        limit = state.emissionRateLimit
    end
    local scale = math.min(1, limit / math.max(base, 0.001)) / state.activeOutletCount
    base, amplitude = base * scale, amplitude * scale
    local remainder = outlet.remainder
    local total = remainder + integratedRate(seconds, base, amplitude, phase, omega)
    local continuousBirths = math.floor(total)
    outlet.remainder = total - continuousBirths
    -- Once the normal engine exhaust takes over, keep its existing mix and
    -- fractional count separate from the extra white strokes. Both streams
    -- share the same outlet, frame budget and pool.
    local births = continuousBirths
    local extra, carry
    if mist and mist.overlay then
        extra, carry = seconds * mist.extraRate / state.activeOutletCount, outlet.catchRemainder or 0
        local additional = math.floor(carry + extra)
        births = births + additional
        outlet.catchRemainder = carry + extra - additional
    elseif outlet.catchRemainder then
        outlet.catchRemainder = nil
    end
    if mist and mist.leading then births = births + 1 end
    local count = math.min(births, math.max(cfg.MAX_BIRTHS_PER_FRAME - state.birthsThisFrame, 0))
    if mist and mist.leading then count = math.min(count, mist.pipeBudget) end
    for i = 1, count do
        -- Invert the monotone emission integral. This gives each birth a time
        -- inside the frame even at changing rpm, instead of emitting a batch
        -- at the vehicle's newest position and spacing it by eye.
        local index = math.ceil(i * births / count)
        local target = index - remainder
        local pulse = mist and (not mist.overlay or index > continuousBirths)
        local birthSeconds = seconds
        -- The leading stroke belongs at the current pipe position, outside
        -- the continuous rate integral and without spending its remainder.
        if index <= continuousBirths then
            local low, high = 0, seconds
            for _ = 1, cfg.BIRTH_TIME_ITERATIONS do
                local middle = (low + high) * 0.5
                if integratedRate(middle, base, amplitude, phase, omega) < target then low = middle else high = middle end
            end
            birthSeconds = (low + high) * 0.5
        elseif not (mist.leading and i == count) then
            birthSeconds = seconds * (index - continuousBirths - carry) / extra
        end
        local fraction = birthSeconds / seconds
        local source = pulse and mist or state
        local throttle = pulse and mist.pressure or state.visualThrottle or 0
        local energy = M.randomUnit(state) * 2 - 1
        local jetSpeed = (pulse and mist.speed or cfg.EXIT_SPEED_MPS * (1 + cfg.THROTTLE_SPEED_GAIN * throttle))
            * (1 + cfg.JET_SPEED_VARIATION * energy)
        local hold = (cfg.JET_HOLD_SECONDS + cfg.THROTTLE_JET_HOLD_SECONDS * throttle)
            * (1 + cfg.JET_SPEED_VARIATION * energy)
        local jetX, jetY, jetZ = M.getLaunchDirection(state, dx, dy, dz)
        local red, green, blue = getBirthColor(source, cfg)
        local opacity = cfg.OPACITY * (1 + cfg.THROTTLE_OPACITY_GAIN * throttle)
        -- Even the guaranteed leading particle fades as delivery approaches zero.
        if pulse then
            opacity = opacity * mist.fuelScale
            if source == state.crankMist then
                local voice = vehicle.spec_AdvancedDamageSystem.starterSoundProfile
                if voice then opacity = opacity * voice.MIST end
            end
        end
        if source == state.warmCrankMist and throttle == 0 then
            opacity = opacity * cfg.WARM_CRANK.HAZE_OPACITY_SCALE
        end
        local size = source.size
        if source.visualSoot then
            opacity = opacity * (1 + source.startupOpacityGain * source.visualSoot)
            size = math.min(cfg.MAX_SIZE, size * (1 + source.startupSizeGain * source.visualSoot))
        end
        local puff = {
            bornMs = state.clockMs - dt + birthSeconds * 1000, lifespanMs = source.lifespanMs,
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
            startSize = cfg.START_SIZE_M * size * (1 + cfg.THROTTLE_SIZE_GAIN * throttle)
                * (0.92 + 0.16 * M.randomUnit(state)),
            growth = cfg.GROWTH_MPS * size * (1 + cfg.GROWTH_VARIATION * (M.randomUnit(state) * 2 - 1)),
            opacity = math.clamp(opacity, 0, 1),
            fadeInMs = math.max(cfg.FADE_IN_MS, 1), fadeStart = math.clamp(cfg.FADE_OUT_SHARE, 0, 0.95),
            red = red, green = green, blue = blue
        }
        if pulse then
            if source == state.afterStartMist then
                puff.missJet = mist.jet
            else
                puff.coldRoll = state.coldCatch
            end
        end
        state.birthsThisFrame = state.birthsThisFrame + 1
        if not M.emitPuff(state, puff) then break end
        if puff.missJet then puff.missJet.emitted = true end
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
        outlet.catchRemainder = nil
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
            smoke.warmCrankAtMs, smoke.crankFuelShare = nil, nil
            smoke.afterStartMist = nil
            smoke.lastThrottle, smoke.burst, smoke.emissionDemand, smoke.demand = nil, 0, nil, 0
        end
        smoke.startupBurstAtMs, smoke.runUpBurst = nil, nil
        smoke.coldCatch = nil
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
    -- Only the short envelope is evaluated per frame, alongside puff motion;
    -- this keeps its fade smooth without changing actual throttle or rpm.
    if state.runUpBurst and not spec.physicalStarterReleased then
        state.startupBurstAtMs, state.runUpBurst = nil, nil
    end
    local startupThrottle, startupAge, untilCatch = getStartupThrottle(state)
    local roll = state.coldCatch
    if roll and startupThrottle > 0 and not roll.fadeAtMs and state.longCrankShare > 0 then
        local shared = config()
        local life = shared.COLD_CRANK.LIFESPAN_MS
        roll.fadeAtMs = state.clockMs + dt - startupAge
        roll.fadeMs = math.max(1, life + (shared.STARTUP_BURST_HOLD_MS - life) * state.longCrankShare)
        roll.fadeEndMs = roll.fadeAtMs + roll.fadeMs
    end
    local running = vehicle:getIsMotorStarted()
    if running and spec.dieselMiss then
        fadeMissMist(state, spec.dieselMiss, dt)
    elseif not running and state.afterStartMist then
        state.afterStartMist = nil
    end
    M.updatePuffLayer(state, dt)
    state.birthsThisFrame = 0
    local starting = MotorState ~= nil and vehicle.getMotorState ~= nil
        and vehicle:getMotorState() == MotorState.STARTING
    state.visualDemand = state.demand or 0
    state.visualBurst = state.burst or 0
    state.visualSoot = nil
    -- Always finish the white roll on the shared clock, including when
    -- the running exhaust takes over directly with no startup impulse.
    if startupThrottle > 0 and state.startupSoot > 0 then
        local shared = config()
        state.visualSoot = state.startupSoot * startupThrottle
        startupThrottle = startupThrottle * state.startupThrottleScale
        local startupBurst = math.exp(-startupAge / shared.BURST_DECAY_MS) * startupThrottle
        local startupDemand = shared.THROTTLE_EMISSION * startupThrottle ^ shared.THROTTLE_EMISSION_EXPONENT
            + shared.BURST_EMISSION * startupBurst
        state.visualDemand = math.max(state.visualDemand, startupDemand * state.startupJetShare)
    else
        startupThrottle = 0
    end
    -- Before STARTING only the actual catch can draw the dark jet. The
    -- remaining white combustion pulses share the outlet as an overlay.
    local firing = ((running or starting) and not untilCatch) or (state.runUpBurst and startupThrottle > 0)
    state.visualThrottle = math.max(state.lastThrottle or 0, startupThrottle)
    local ready = not state.draining and state.emissionEnabled and not state.failed and state.activeOutletCount > 0
    local mist, cycle
    if spec.starterTail then
        cycle = spec.starterTail
    elseif state.coldCatch then
        cycle = updateColdCatch(vehicle, state, dt)
    elseif state.warmCrankAtMs and (untilCatch or (not running and not starting and spec.pendingCrankMs)) then
        cycle = state.warmCrankMist.tail
    elseif not running and not starting then
        cycle = spec.coldCrankSound
        if not cycle and ready and (spec.observedStarter or spec.startButtonHeld or spec.physicalStarterReleased) then
            cycle = getActiveCrank(spec)
        end
    end
    if ready and cycle then
        mist = getCrankEmission(vehicle, state, spec, dt, cycle, firing, untilCatch)
    elseif state.crankFuelShare ~= nil then
        state.crankFuelShare = nil
    end
    if state.warmCrankAtMs and mist ~= state.warmCrankMist then state.warmCrankAtMs = nil end
    if ready and running and spec.dieselMiss then
        -- A lingering catch sound must not drop the first missed charge.
        -- Existing puffs and the normal running stream keep their own mix.
        mist = getMissEmission(state, spec, dt) or mist
    end
    local canEmit = ready and (firing or mist ~= nil)
    local phase = state.phase
    for _, outlet in ipairs(state.outlets) do
        if entityExists(outlet.node) then
            emitFromOutlet(vehicle, state, outlet, dt, canEmit and outlet.isActive, phase, mist)
        end
    end
    state.phase = (phase + dt / 1000 * state.frequency * TWO_PI) % TWO_PI
    -- Native exhaust can already be visible during STARTING, including
    -- silent frames before the first ADS particle.
    setStockSuppression(vehicle, state, ready and not state.failed
        and (untilCatch ~= nil or (canEmit and (#state.active > 0 or startupThrottle > 0))))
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
    state.coldCatch = nil
    state.startupBurstAtMs = nil
    setStockSuppression(vehicle, state, false)
    if vehicle:getIsADSExcluded() or #state.active == 0 then M.release(vehicle) end
end

ADS_VehiclePerformance.EffectRegistry[EFFECT_NAME].handler = {apply = apply, remove = remove}

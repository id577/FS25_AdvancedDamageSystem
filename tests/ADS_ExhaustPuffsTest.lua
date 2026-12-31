-- Independent puff integration: age-based motion, subframe births, bounded
-- renderers, immutable birth data, cold firing cues and effect serialization.
local checks = 0
local function check(value, message)
    checks = checks + 1
    assert(value, message)
end
local function near(a, b, tolerance, message)
    check(math.abs(a - b) <= tolerance, message .. ": " .. tostring(a) .. " vs " .. tostring(b))
end
math.clamp = function(x, a, b) return math.min(math.max(x, a), b) end
AdvancedDamageSystem = { sanitizeNumber = function(x, fallback, a, b)
    x = tonumber(x)
    if x == nil or x ~= x or x == math.huge or x == -math.huge then x = fallback end
    if a ~= nil then x = math.max(x, a) end
    if b ~= nil then x = math.min(x, b) end
    return x
end }
g_currentModDirectory, g_time = "mod/", 0
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehicleCatalog.lua")
dofile("scripts/core/ADS_VehicleProfile.lua")
dofile("scripts/core/ADS_VehicleState.lua")
dofile("scripts/core/ADS_Electrical.lua")
dofile("scripts/core/ADS_DieselFuel.lua")
dofile("scripts/core/ADS_VehiclePerformance.lua")
dofile("scripts/input/ADS_ThrottleControl.lua")
dofile("scripts/core/ADS_ExhaustPuffs.lua")
local P, V = ADS_ExhaustPuffs, ADS_VehiclePerformance
local name = "EXHAUST_SMOKE_EFFECT"
local handler = V.EffectRegistry[name].handler
local cfg = ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE
FillType = {DIESEL=1, METHANE=2, ELECTRICCHARGE=3, DEF=4, PETROL=5}
local nodes = { [1] = { children = {} }, [10] = { children = {}, position = {0, 0, 0} },
    [20] = { children = {}, position = {0, 0, 0} }, [30] = { children = {}, visible = true } }
local nextNode, loads, releases, warnings, births, recycled = 100, 0, 0, 0, 0, 0
local failedLoad = false
local function newNode(parent)
    nextNode = nextNode + 1
    nodes[nextNode] = { parent = parent, children = {}, visible = true }
    if parent ~= nil then table.insert(nodes[parent].children, nextNode) end
    return nextNode
end
function entityExists(node) return nodes[node] ~= nil end
function getRootNode() return 1 end
function getChildAt(node, i) return assert(nodes[node].children[i + 1]) end
function getNumOfChildren(node) return #nodes[node].children end
function getGeometry(node) return node + 10000 end
function link(parent, node)
    local previous = nodes[node].parent
    if previous ~= nil then
        for i, child in ipairs(nodes[previous].children) do
            if child == node then table.remove(nodes[previous].children, i); break end
        end
    end
    nodes[node].parent = parent
    table.insert(nodes[parent].children, node)
end
function delete(node)
    check(nodes[node] ~= nil, "nodes are not deleted twice")
    while #nodes[node].children > 0 do delete(nodes[node].children[1]) end
    local parent = nodes[node].parent
    if parent ~= nil then
        for i, child in ipairs(nodes[parent].children) do
            if child == node then table.remove(nodes[parent].children, i); break end
        end
    end
    nodes[node] = nil
end
function getWorldTranslation(node) return unpack(nodes[node].position or {0, 0, 0}) end
function getParent(node) return node == 10 and 20 or (nodes[node].parent or 0) end
function getEffectiveVisibility(node)
    while node ~= 0 do
        if nodes[node].visible == false then return false end
        node = getParent(node)
    end
    return true
end
function getLinearVelocity(node) return unpack(nodes[node].velocity or {0, 0, 0}) end
function localDirectionToWorld() return 0, 1, 0 end
function setWorldTranslation(node, x, y, z)
    check(x == x and y == y and z == z, "renderer positions stay finite")
    nodes[node].position = { x, y, z }
end
function setVisibility(node, visible) nodes[node].visible = visible end
function setShaderParameter(node, parameter, r, g, b, a, shared)
    check(parameter == "colorAlpha" and shared == false, "each puff has its own opacity and material")
    nodes[node].color = {r, g, b, a}
end
Logging = { warning = function() warnings = warnings + 1 end }
g_i3DManager = {
    loadSharedI3DFile = function(_, path)
        loads = loads + 1
        check(path == "mod/" .. cfg.FILENAME, "only the ADS puff asset is loaded")
        if failedLoad then return 0, loads end
        local root = newNode(1)
        local particle = newNode(root)
        newNode(particle)
        return root, loads
    end,
    releaseSharedI3DFile = function(_, request)
        check(request ~= nil, "shared renderer loads have release tokens")
        releases = releases + 1
    end
}
ParticleUtil = {
    loadParticleSystemFromNode = function(node, ps, emitting, worldSpace, fullLife)
        check(not emitting and not worldSpace and fullLife, "one stationary local sprite is used")
        ps.shape = node
        nodes[node].ps = ps
    end,
    setEmitterShape = function(ps, node) ps.emitter = node end,
    setParticleSystemVelocityScale = function(ps, value) ps.velocityScale = value end,
    setParticleLifespan = function(ps, value) ps.lifespan = value end,
    setParticleSystemSpriteScaleX = function(ps, value) ps.sizeX = value end,
    setParticleSystemSpriteScaleY = function(ps, value) ps.sizeY = value end,
    setParticleSystemSpriteScaleXGain = function(ps, value) ps.growthX = value end,
    setParticleSystemSpriteScaleYGain = function(ps, value) ps.growthY = value end,
    setEmittingState = function(ps, value) ps.emitting = value end,
    resetNumOfEmittedParticles = function(ps) ps.count = 0 end,
    deleteParticleSystem = function(ps) delete(ps.shape) end
}
function addParticleSystemSimulationTime(geometry, dt)
    local ps = assert(nodes[geometry - 10000].ps)
    if ps.emitting then
        check(dt == 1 and (ps.count or 0) == 0, "a birth seeds exactly one sprite")
        ps.count = 1
        births = births + 1
    elseif dt > ps.lifespan then
        ps.count = 0
        recycled = recycled + 1
    end
end

local function vehicle(client)
    nodes[10].position = {0, 0, 0}
    nodes[20].velocity = {0, 0, 0}
    nodes[30].visible = true
    return {
        isClient = client, isServer = true, running = true, rpm = 800, excluded = false,
        configFileName = "data/vehicles/test/smoke.xml",
        components = {{node=20}},
        spec_motorized = { motor = { lastAcceleratorPedal = 0 },
            consumers = {{fillType=FillType.DIESEL, fillUnitIndex=1}},
            exhaustEffects = { {node=10, effectNode=30}, {node=10}, {node=0} },
            exhaustParticleSystems = {} },
        spec_AdvancedDamageSystem = { activeFunctions = {} },
        getIsMotorStarted = function(self) return self.running end,
        getMotorRpmReal = function(self) return self.rpm end,
        getIsADSExcluded = function(self) return self.excluded end,
        raiseActive = function(self) self.raised = true end,
        getFullName = function() return "Analytical exhaust test" end
    }
end
-- Intensity 0.5 is the unit amount: preset rate and 1.15x size.
local effect = { value = 0.5, metadata = {} }
-- A mocked source without its own lifespan uses the preset default; keep the
-- long reference lifetime that the motion and pool checks below assume.
local savedPresetLifespan = cfg.PRESET_LIFESPAN
cfg.PRESET_LIFESPAN = cfg.LIFESPAN
local actualResolve = V.resolveEffect
V.resolveEffect = function(_, id)
    check(id == name, "renderer resolves the sole production exhaust effect")
    if id == name then return effect end
end
local function frame(v, dt, velocity)
    g_time = g_time + dt
    nodes[20].velocity = {velocity or 0, 0, 0}
    nodes[10].position[1] = nodes[10].position[1] + (velocity or 0) * dt / 1000
    v.controlTimer = (v.controlTimer or 0) + dt
    if v.controlTimer >= 100 then
        local fn = v.spec_AdvancedDamageSystem.activeFunctions[name]
        if fn ~= nil then fn(v, v.controlTimer) end
        v.controlTimer = 0
    end
    P.update(v, dt)
end
local function drive(v, ms, step, velocity)
    while ms > 0 do
        local dt = math.min(ms, step)
        frame(v, dt, velocity)
        ms = ms - dt
    end
end

check(V.EffectRegistry[name].registryId == 192, "production exhaust ID stays stable")
for _, retiredId in ipairs({109, 181, 191}) do
    check(V.getEffectNameByRegistryId(retiredId) == nil, "retired exhaust IDs remain empty without shifting other effects")
end
for _, retiredName in ipairs({"DARK_EXHAUST_EFFECT", "EXHAUST_SMOKE_TEST_EFFECT", "EXHAUST_PUFF_TEST_EFFECT"}) do
    check(V.EffectRegistry[retiredName] == nil, "retired exhaust implementations are absent")
end
local smokeSchema = V.getEffectParameterSchema(name)
check(table.concat(smokeSchema.positional, ",") == "value,color,lifespan,profile,load"
    and smokeSchema.optional.color and smokeSchema.optional.lifespan and smokeSchema.optional.profile
    and smokeSchema.optional.load,
    "console schema is amount, color share, lifespan, profile and load; only the amount is required")
local server = vehicle(false)
handler.apply(server)
check(server.spec_AdvancedDamageSystem.exhaustSmoke == nil and loads == 0, "dedicated server creates no visual resources")

-- Camera culling releases stock suppression and lets old puffs finish in
-- world space. A local driver bypasses even a cached far decision.
do
    local subject, cameraReads = vehicle(true), 0
    local spec = subject.spec_AdvancedDamageSystem
    subject.rootNode = 20
    subject.getIsEntered = function(self) return self.entered end
    nodes[40] = {position = {0, 0, 0}}
    g_cameraManager = {getActiveCamera = function() cameraReads = cameraReads + 1; return 40 end}
    handler.apply(subject)
    drive(subject, 800, 16)
    local smoke = spec.exhaustSmoke
    check(#smoke.active > 0 and not nodes[30].visible, "near smoke suppresses native exhaust")
    local dust = P.createPuffLayer()
    dust.outlets, dust.emitting = {{x = 2, remainder = 0.9}}, true
    spec.radiatorFanDust = dust
    check(not P.skipDistantPresentation(subject, 16), "near vehicle renders")
    nodes[40].position[1] = 120
    check(not P.skipDistantPresentation(subject, 16) and cameraReads == 1, "distance decision is cached")
    check(P.skipDistantPresentation(subject, 500) and nodes[30].visible, "far vehicle restores native exhaust")
    check(dust.distanceCulled and dust.outlets[1].remainder == 0 and smoke.outlets[1].x == nil, "both trails reset")
    local count = births
    for _ = 1, 100 do P.skipDistantPresentation(subject, 100) end
    subject.raised = false
    P.skipDistantPresentation(subject, 100)
    check(#smoke.active == 0 and births == count and not subject.raised, "old puffs expire and wakeups stop")
    nodes[40].position[1] = 95
    check(P.skipDistantPresentation(subject, 500), "hysteresis prevents rapid toggling")
    nodes[40].position[1] = 85
    check(not P.skipDistantPresentation(subject, 500) and not dust.distanceCulled, "approach restores both layers")
    drive(subject, 800, 16)
    check(births > count and not nodes[30].visible, "near vehicle emits and suppresses stock again")
    nodes[40].position[1] = 1000
    check(P.skipDistantPresentation(subject, 500), "far after camera switch")
    subject.entered = true
    check(not P.skipDistantPresentation(subject, 1), "enter overrides a cached far result")
    subject.entered = false
    spec.radiatorFanDust = nil
    handler.remove(subject)
    for _ = 1, 100 do P.skipDistantPresentation(subject, 100) end
    check(spec.exhaustSmoke == nil and loads == releases, "draining far smoke releases the pool")
    nodes[40], g_cameraManager = nil, nil
end

-- All automatic/debug color profiles use the same diesel gate. Carrying fuel
-- is not consuming it, and a catalog declaration overrides provisional DIESEL.
do
    for _, fuel in ipairs({"PETROL", "METHANE", "ELECTRICCHARGE", "DEF", "unknown"}) do
        for profileId = 1, 3 do
            local subject = vehicle(true)
            subject.spec_motorized.consumers = {{fillType=FillType[fuel], fillUnitIndex=1}}
            subject.spec_fillUnit = {fillUnits = {{fillType=FillType.DIESEL}}}
            effect.metadata = {profile=profileId}
            local beforeBirths, beforeLoads = births, loads
            handler.apply(subject)
            drive(subject, 300, 10)
            check(births == beforeBirths and loads == beforeLoads and nodes[30].visible,
                fuel .. " never emits or suppresses native exhaust for profile " .. profileId)
            P.release(subject)
        end
    end
    effect.metadata = {}
    local subject = vehicle(true)
    subject.spec_motorized.consumers = nil
    handler.apply(subject)
    local pending = subject.spec_AdvancedDamageSystem.exhaustSmoke
    local beforeBirths = births
    drive(subject, 200, 10)
    check(births == beforeBirths, "uninitialized consumers cannot start smoke")
    subject.spec_motorized.consumers = {{fillType=FillType.DIESEL}}
    drive(subject, 400, 10)
    check(births > beforeBirths and pending.stockSuppressed,
        "late diesel consumers start an already restored effect")
    local oldPuff = pending.active[1].puff
    subject.spec_motorized.consumers = {{fillType=FillType.METHANE}}
    frame(subject, 100)
    beforeBirths = births
    drive(subject, 200, 10)
    check(births == beforeBirths and not pending.stockSuppressed and nodes[30].visible,
        "changing to non-diesel stops new smoke and restores native exhaust")
    check(pending.active[1].puff == oldPuff, "non-diesel transition preserves existing puffs")
    subject.spec_motorized.consumers = {{fillType=FillType.DIESEL}}
    drive(subject, 400, 10)
    check(births > beforeBirths and pending.stockSuppressed, "returning to diesel resumes smoke")
    P.release(subject)

    local identity = "basegame:data/vehicles/test/smoke.xml"
    ADS_VehicleCatalog.vehicles = {[identity] = {features = {engine = {fuelType="petrol"}}}}
    subject = vehicle(true)
    beforeBirths = births
    handler.apply(subject)
    drive(subject, 300, 10)
    check(births == beforeBirths and nodes[30].visible, "catalog petrol overrides native DIESEL for rendering")
    P.release(subject)
    ADS_VehicleCatalog.vehicles = {}
    check(loads == releases, "fuel classification transitions release every renderer resource")
end

-- Transtar-style configurations keep all three outlets in the scene, hiding
-- the unused cab and optional second pipe through their parent nodes.
do
    local subject = vehicle(true)
    local dayCab, sleeperCab = newNode(20), newNode(20)
    local dualPipe = newNode(sleeperCab)
    local pipes = {newNode(dayCab), newNode(sleeperCab), newNode(dualPipe)}
    subject.spec_motorized.exhaustEffects = {}
    for i, node in ipairs(pipes) do
        nodes[node].position = {i * 5, 0, 0}
        subject.spec_motorized.exhaustEffects[i] = {node=node, effectNode=newNode(node)}
    end
    subject.spec_motorized.exhaustEffects[4] = {node=pipes[2]}
    setVisibility(dayCab, false)
    setVisibility(dualPipe, false)
    handler.apply(subject)
    local configured = subject.spec_AdvancedDamageSystem.exhaustSmoke
    check(#configured.outlets == 3 and configured.activeOutletCount == 1,
        "hidden parents leave only the installed pipe active, without duplicate outlets")
    local beforeBirths = births
    drive(subject, 1000, 10)
    local singlePipeBirths = births - beforeBirths
    near(singlePipeBirths, cfg.IDLE_RATE, 2, "hidden alternatives do not dilute the installed pipe's emission")
    for _, slot in ipairs(configured.active) do
        near(slot.puff.originX, 10, 0, "only the visible sleeper-cab pipe emits")
    end
    check(configured.stockSuppressed and configured.activeOutletCount == 1,
        "suppressing native effect nodes never deactivates their source pipe")
    local oldPuff = configured.active[1].puff

    setVisibility(dayCab, true)
    setVisibility(sleeperCab, false)
    frame(subject, 100)
    local changedAt = configured.clockMs
    drive(subject, 400, 10)
    check(configured.activeOutletCount == 1 and subject.spec_AdvancedDamageSystem.exhaustSmoke == configured,
        "changing cab configuration reuses the renderer and updates the active pipe")
    local oldPuffSurvives, newPuffs = false, 0
    for _, slot in ipairs(configured.active) do
        if slot.puff == oldPuff then oldPuffSurvives = true end
        if slot.puff.bornMs > changedAt then
            near(slot.puff.originX, 5, 0, "new smoke follows the selected day cab")
            newPuffs = newPuffs + 1
        end
    end
    check(oldPuffSurvives and newPuffs > 0, "configuration changes let existing smoke dissipate naturally")

    setVisibility(dayCab, false)
    setVisibility(sleeperCab, true)
    setVisibility(dualPipe, true)
    frame(subject, 100)
    changedAt, beforeBirths = configured.clockMs, births
    drive(subject, 1000, 10)
    check(configured.activeOutletCount == 2, "a real dual exhaust keeps both installed pipes active")
    near(births - beforeBirths, singlePipeBirths, 2, "dual exhaust shares the same total emission budget")
    local emitted = {}
    for _, slot in ipairs(configured.active) do
        if slot.puff.bornMs > changedAt then emitted[slot.puff.originX] = true end
    end
    check(emitted[10] and emitted[15] and not emitted[5], "both installed pipes emit without the hidden cab")

    setVisibility(sleeperCab, false)
    frame(subject, 100)
    beforeBirths = births
    drive(subject, 300, 10)
    check(configured.activeOutletCount == 0 and births == beforeBirths and #configured.active > 0,
        "zero visible pipes stop births while existing smoke continues to dissipate")
    check(not configured.stockSuppressed, "zero visible pipes release native exhaust suppression")

    setVisibility(dayCab, true)
    setVisibility(pipes[1], false)
    frame(subject, 100)
    check(configured.activeOutletCount == 0, "a directly hidden source also stays inactive")
    setVisibility(pipes[1], true)
    frame(subject, 100)
    beforeBirths = births
    drive(subject, 400, 10)
    check(configured.activeOutletCount == 1 and births > beforeBirths and configured.stockSuppressed,
        "revealing a pipe resumes smoke without restarting the effect")
    delete(pipes[1])
    frame(subject, 100)
    check(configured.activeOutletCount == 0, "deleted outlets are excluded from the active emission budget")
    P.release(subject)
    delete(dayCab)
    delete(sleeperCab)
    check(loads == releases, "configuration transitions release every renderer resource")
end

-- Changing the shared setting must rebuild presentation even when the resolved
-- effect remains active, so lifecycle reconciliation has no apply edge to replay.
local previousMain = ADS_Main
local toggled = vehicle(true)
ADS_Main = {vehicles = {toggled, server}}
handler.apply(toggled)
drive(toggled, 400, 10)
check(#toggled.spec_AdvancedDamageSystem.exhaustSmoke.active > 0 and not nodes[30].visible,
    "enabled smoke starts with active puffs and suppresses native exhaust")
cfg.ENABLED = false
ADS_Config.notifyConfigValuesChanged()
check(toggled.spec_AdvancedDamageSystem.exhaustSmoke == nil and nodes[30].visible,
    "disabling immediately releases puffs and restores native exhaust")
check(toggled.spec_AdvancedDamageSystem.activeFunctions[name] == nil and loads == releases,
    "disabled smoke retains no periodic callback or renderer resources")
local disabledLoads, disabledBirths = loads, births
handler.apply(toggled)
drive(toggled, 400, 10)
check(toggled.spec_AdvancedDamageSystem.exhaustSmoke == nil and loads == disabledLoads and births == disabledBirths,
    "an effect applied while disabled cannot allocate or emit smoke")
cfg.ENABLED = true
ADS_Config.notifyConfigValuesChanged()
drive(toggled, 400, 10)
local resumedState = toggled.spec_AdvancedDamageSystem.exhaustSmoke
check(resumedState ~= nil and #resumedState.active > 0 and not nodes[30].visible,
    "enabling restores an already active effect without an engine restart")
ADS_Config.notifyConfigValuesChanged()
check(toggled.spec_AdvancedDamageSystem.exhaustSmoke == resumedState,
    "unrelated config changes do not reset active smoke")
check(server.spec_AdvancedDamageSystem.exhaustSmoke == nil, "toggle allocates no dedicated server renderers")
P.release(toggled)
ADS_Main = previousMain

-- Global settings scale every source relative to their defaults on top of its
-- amount. Explicit console metadata remains separate, and existing puffs retain
-- their birth data. Intensity 0.5 maps to unit rate and 1.15 size.
local previousMetadata, previousValue = effect.metadata, effect.value
effect.value = 0.5
local baselineBirths
for _, sample in ipairs({
    {lifespan=3.5, size=1.2, rate=1},
    {lifespan=1, size=0.5, rate=0.5},
    {lifespan=6, size=2, rate=2}
}) do
    for profile = 1, 3 do
        effect.metadata = {profile=profile}
        cfg.LIFESPAN, cfg.SIZE, cfg.RATE = sample.lifespan, sample.size, sample.rate
        local subject = vehicle(true)
        subject.spec_motorized.motor.lastAcceleratorPedal = 1
        handler.apply(subject)
        local state = subject.spec_AdvancedDamageSystem.exhaustSmoke
        near(state.lifespanMs, sample.lifespan * 1000, 0.000001, "shared setting controls lifespan for every profile")
        near(state.size, 1.15 * sample.size / 1.2, 0.000001, "shared setting scales size for every profile")
        near(state.rate, sample.rate, 0.000001, "shared setting controls emission frequency for every profile")
        local beforeBirths = births
        drive(subject, 9000, 10)
        if baselineBirths == nil then baselineBirths = births - beforeBirths end
        near(births - beforeBirths, baselineBirths * sample.rate, 2, "rate changes the loaded birth count proportionally")
        check(#state.slots <= state.poolLimit, "adjusted smoke stays inside its bounded renderer pool")
        if sample.rate == 2 and profile == 3 then
            local existingPuff = state.active[#state.active].puff
            local oldSize, oldLifespan, changeClock = existingPuff.startSize, existingPuff.lifespanMs, state.clockMs
            cfg.LIFESPAN, cfg.SIZE, cfg.RATE = 1, 0.5, 0.5
            ADS_Main = {vehicles = {subject}}
            ADS_Config.notifyConfigValuesChanged()
            drive(subject, 100, 10)
            check(subject.spec_AdvancedDamageSystem.exhaustSmoke == state,
                "changing settings keeps the active renderer and engine state")
            near(state.lifespanMs, 1000, 0.000001, "running smoke adopts lifespan on its existing timer")
            near(state.size, 1.15 * 0.5 / 1.2, 0.000001, "running smoke adopts size on its existing timer")
            near(state.rate, 0.5, 0.000001, "running smoke adopts rate on its existing timer")
            check(existingPuff.startSize == oldSize and existingPuff.lifespanMs == oldLifespan,
                "already emitted puffs finish with their original size and lifetime")
            local foundNewPuff = false
            for _, slot in ipairs(state.active) do
                if slot.puff.bornMs > changeClock and slot.puff.lifespanMs == state.lifespanMs then foundNewPuff = true end
            end
            check(foundNewPuff, "new puffs use the changed settings")
            ADS_Main = previousMain
        end
        P.release(subject)
    end
end
cfg.LIFESPAN, cfg.SIZE, cfg.RATE, effect.metadata, effect.value = 3.5, 1.2, 1, previousMetadata, previousValue

local v = vehicle(true)
v.running = false
local stoppedLoads = loads
handler.apply(v)
drive(v, 200, 16)
check(loads == stoppedLoads and nodes[30].visible, "stopped engine preserves stock exhaust and allocates nothing")
v.running = true
local before = births
drive(v, 1000, 10)
local idleBirths = births - before
local state = v.spec_AdvancedDamageSystem.exhaustSmoke
check(idleBirths >= cfg.IDLE_RATE - 2 and idleBirths <= cfg.IDLE_RATE + 1, "idle is a continuous overlapping stream")
check(#state.outlets == 1 and not nodes[30].visible, "outlets are deduplicated and stock exhaust is suppressed")
local overrides = {}
SpecializationUtil = { registerOverwrittenFunction = function(_, id, fn) overrides[id] = fn end }
V.registerOverwrittenFunctions({})
check(overrides.setMotorState(v, function()
    nodes[30].visible = true
    return "native result"
end) == "native result" and not nodes[30].visible, "native engine transitions cannot reveal stock exhaust during the new test")
local idleFrequency = state.frequency
v.rpm = 1600
handler.apply(v)
near(state.frequency, idleFrequency * 2, 0.000001, "doubling rpm doubles pulse frequency within its bounds")
v.rpm = 800
handler.apply(v)
for _, slot in ipairs(state.active) do
    check(nodes[slot.node].parent == 1 and slot.ps.velocityScale == 0, "every puff has an independent world anchor and no native motion inheritance")
end
local original = state.active[1]
local originalPuff = original.puff
local originX, originalRed, originalSize = originalPuff.originX, originalPuff.red, originalPuff.startSize
local originalOpacity, originalHold = originalPuff.opacity, originalPuff.jetHoldSeconds
v.spec_motorized.motor.lastAcceleratorPedal = 1
before = births
drive(v, 1200, 10)
check(births - before > idleBirths * 2, "pedal alone makes the plume much denser")
check(original.puff == originalPuff and originalPuff.red == originalRed and originalPuff.startSize == originalSize,
    "pedal changes never recolor, resize or replace already emitted puffs")
check(originalPuff.opacity == originalOpacity and originalPuff.jetHoldSeconds == originalHold,
    "stronger pedal demand never changes opacity or trajectory of existing smoke")
local slowest, fastest, lowest, highest = math.huge, -math.huge, math.huge, -math.huge
local loadedCount = 0
for _, slot in ipairs(state.active) do
    local puff = slot.puff
    if puff.bornMs > state.clockMs - 300 then
        loadedCount = loadedCount + 1
        check(puff.jetY > originalPuff.jetY * 1.5 and puff.opacity > originalOpacity * 1.8,
            "fresh full-throttle puffs have both stronger launch and higher concentration")
        check(puff.startSize > originalSize * 1.25 and puff.jetHoldSeconds > originalHold * 3,
            "full throttle thickens the coherent near-pipe jet")
        slowest, fastest = math.min(slowest, puff.jetTau), math.max(fastest, puff.jetTau)
        local _, height = P.getPuffPose(puff, 2000)
        lowest, highest = math.min(lowest, height), math.max(highest, height)
        for _, boundary in ipairs({puff.jetHoldSeconds * 1000, puff.curlStartSeconds * 1000}) do
            local x0, y0, z0 = P.getPuffPose(puff, boundary - 0.01)
            local x1, y1, z1 = P.getPuffPose(puff, boundary)
            local x2, y2, z2 = P.getPuffPose(puff, boundary + 0.01)
            check(math.abs(x2 - 2*x1 + x0) + math.abs(y2 - 2*y1 + y0) + math.abs(z2 - 2*z1 + z0) < 0.000001,
                "drag and eddy onset introduce no position or velocity jump")
        end
    end
end
check(loadedCount > 10 and fastest / slowest > 1.5 and highest - lowest > 1,
    "strong puffs penetrate higher while other puffs have already slowed")
nodes[10].position[1] = 10000
frame(v, 16)
check(originalPuff.originX == originX and math.abs(nodes[original.node].position[1]) < 5,
    "moving the vehicle cannot translate the already emitted plume")
local color = cfg.COLOR
cfg.COLOR = {1, 0, 0}
drive(v, 100, 10)
check(nodes[original.node].color[1] == originalRed, "new puff material changes cannot recolor old puff renderers")
cfg.COLOR = color
for _, profileId in ipairs({2, 3}) do
    effect.metadata = {profile=profileId}
    handler.apply(v)
    local switchedAt = state.clockMs
    drive(v, 100, 10)
    local fresh = 0
    for _, slot in ipairs(state.active) do
        if slot.puff.bornMs > switchedAt then
            fresh = fresh + 1
            near(slot.puff.red, cfg.PROFILES[profileId].COLOR[1], 0, "new puffs receive the selected profile")
            near(nodes[slot.node].color[3], cfg.PROFILES[profileId].COLOR[3], 0, "renderer receives the profile's blue component")
        end
    end
    check(fresh > 0 and nodes[original.node].color[1] == originalRed,
        "switching profiles emits new colors while leaving old smoke unchanged")
end
effect.metadata = {}
handler.apply(v)
handler.remove(v)
check(nodes[30].visible and #state.active > 0, "removal restores stock exhaust and lets puffs finish")
local beforeReapply = loads
handler.apply(v)
check(v.spec_AdvancedDamageSystem.exhaustSmoke == state and loads == beforeReapply and not state.draining,
    "reapplying during fade-out reuses the existing pool and tails")
frame(v, 16)
check(not nodes[30].visible, "reapplying restores stock suppression")
handler.remove(v)
drive(v, 4000, 100)
check(v.spec_AdvancedDamageSystem.exhaustSmoke == nil, "drained prototype releases its update callback and state")
check(loads == releases, "every successful renderer load is released")

-- Compare complete birth schedules and rendered positions, not just the formula.
local function snapshot(pattern, throttle, speed, intensity)
    local machine = vehicle(true)
    machine.spec_motorized.motor.lastAcceleratorPedal = throttle or 0
    effect.value = intensity or 0.5
    handler.apply(machine)
    machine.spec_AdvancedDamageSystem.exhaustSmoke.randomSeed = 321
    local elapsed, index = 0, 1
    while elapsed < 1000 do
        local dt = math.min(pattern[(index - 1) % #pattern + 1], 1000 - elapsed)
        frame(machine, dt, speed)
        elapsed, index = elapsed + dt, index + 1
    end
    local result = {}
    for _, slot in ipairs(machine.spec_AdvancedDamageSystem.exhaustSmoke.active) do
        local position = nodes[slot.node].position
        result[#result + 1] = { slot.puff.bornMs, position[1], position[2], position[3],
            nodes[slot.node].color[4], slot.puff.opacity }
    end
    P.release(machine)
    effect.value = 0.5
    return result
end
for _, throttle in ipairs({0, 1}) do
    local a, b = snapshot({10}, throttle, 20), snapshot({16,17,17}, throttle, 20)
    check(#a == #b, "different frame partitions produce the same number of births")
    for i = 1, #a do
        near(a[i][1], b[i][1], 0.1, "subframe birth time is stable at 60 and 100 fps")
        for axis = 2, 4 do near(a[i][axis], b[i][axis], 0.001, "moving idle and full-throttle trajectories stay stable across frame rates") end
    end
end

-- Intensity is the amount of smoke: more and larger puffs, same birth opacity.
local amounts = {}
for _, intensity in ipairs({0.1, 0.5, 1}) do
    amounts[#amounts + 1] = snapshot({10}, 1, 20, intensity)
    effect.value = intensity
    local machine = vehicle(true)
    handler.apply(machine)
    local rate, size = 0.25 + 0.75 * math.min(intensity, 0.5) / 0.5, 0.8 + 0.35 * math.min(intensity, 0.5) / 0.5
    if intensity > 0.5 then rate, size = 1 + (intensity - 0.5) * 2, 1.15 + (intensity - 0.5) * 0.7 end
    near(machine.spec_AdvancedDamageSystem.exhaustSmoke.rate, rate * cfg.RATE, 1e-9, "intensity sets the puff rate")
    near(machine.spec_AdvancedDamageSystem.exhaustSmoke.size, size, 1e-9, "intensity sets the puff size at default settings")
    P.release(machine)
    effect.value = 0.5
end
check(#amounts[1] > 0 and #amounts[1] < #amounts[2] and #amounts[2] < #amounts[3],
    "weak, medium and strong smoke differ by puff count")
for _, sample in ipairs(amounts) do
    for i = 1, #sample do
        near(sample[i][6], amounts[3][1][6], 0, "intensity never changes the opacity of a puff")
    end
end

v = vehicle(true)
v.spec_motorized.motor.lastAcceleratorPedal = 1
handler.apply(v)
frame(v, 1)
frame(v, 100, 10)
state = v.spec_AdvancedDamageSystem.exhaustSmoke
local minimum, maximum = math.huge, -math.huge
for _, slot in ipairs(state.active) do
    minimum, maximum = math.min(minimum, slot.puff.originX), math.max(maximum, slot.puff.originX)
    near(slot.puff.motionX, 10, 0.000001, "new puffs inherit measured pipe velocity")
    local x, yEarly = P.getPuffPose(slot.puff, 100)
    local uncarried = {}
    for key, value in pairs(slot.puff) do uncarried[key] = value end
    uncarried.motionX = 0
    local uncarriedX = P.getPuffPose(uncarried, 100)
    near(x - uncarriedX, 1, 0.01, "fresh loaded jet retains vehicle motion independently of launch spread")
    local _, yEarlyNext = P.getPuffPose(slot.puff, 150)
    local _, yLate = P.getPuffPose(slot.puff, 1800)
    local _, yLateNext = P.getPuffPose(slot.puff, 1850)
    check(yLateNext - yLate < (yEarlyNext - yEarly) * 0.6, "loaded puffs slow down beyond their coherent jet")
end
check(#state.active >= 3 and minimum >= 0 and maximum <= 1 and maximum - minimum > 0.2,
    "births during one frame are distributed along the actual pipe path within the cold allocation budget")
local allocationBeforeHitch = loads
frame(v, 1000, 10)
check(loads == allocationBeforeHitch, "long hitches do not allocate a catch-up burst")
P.release(v)

-- A render pose step must never become a long-lived launch velocity. Exercise
-- both authoritative body physics and the pose-only network-client fallback.
for _, authoritative in ipairs({true, false}) do
    v = vehicle(true)
    v.isServer = authoritative
    v.spec_motorized.motor.lastAcceleratorPedal = 1
    handler.apply(v)
    drive(v, 1500, 10, 10)
    state = v.spec_AdvancedDamageSystem.exhaustSmoke
    local retained = state.active[1].puff
    local retainedMotionX = retained.motionX
    for _, sign in ipairs({1, -1}) do
        local beforeStep = state.clockMs
        nodes[10].position[1] = nodes[10].position[1] + sign * 0.6
        nodes[10].position[2] = nodes[10].position[2] + sign * 0.4
        nodes[10].position[3] = nodes[10].position[3] - sign * 0.5
        frame(v, 16, 10)
        local fresh = 0
        for _, slot in ipairs(state.active) do
            local puff = slot.puff
            if puff.bornMs > beforeStep then
                fresh = fresh + 1
                local error = math.sqrt((puff.motionX - 10)^2 + puff.motionY^2 + puff.motionZ^2)
                check(error <= cfg.MAX_MOTION_ACCEL_MPS2 * 0.016 + 0.000001,
                    "an outlet pose jump cannot fling a puff ahead or sideways")
                if authoritative then near(error, 0, 0.000001, "body physics ignores render-pose velocity spikes") end
                local x = P.getPuffPose(puff, 1000)
                check(x < puff.originX + 10, "smoke cannot gain a forward lead from a one-frame pose jump")
            end
        end
        check(fresh > 0 and retained.motionX == retainedMotionX,
            "pose-spike handling keeps emission running and leaves existing puffs independent")
    end
    P.release(v)
end

v = vehicle(true)
v.isServer = false
v.spec_motorized.motor.lastAcceleratorPedal = 1
handler.apply(v)
nodes[10].position[1] = 0.6
frame(v, 16, 0)
for _, slot in ipairs(v.spec_AdvancedDamageSystem.exhaustSmoke.active) do
    check(math.abs(slot.puff.motionX) <= cfg.MAX_MOTION_ACCEL_MPS2 * 0.016,
        "client startup also rejects a first-frame pose velocity spike")
end
P.release(v)

-- Raw keyboard input and MR's pre-limit pedal must not create a full puff.
do
    local subject = vehicle(true)
    local spec = subject.spec_AdvancedDamageSystem
    local input = {axisForward = 0}
    subject.spec_drivable = input
    subject.getAccelerationAxis = function() return math.abs(input.axisForward) end
    spec.acceleratorPedalLimit = 0
    handler.apply(subject)
    drive(subject, 600, 100)
    local smoke = spec.exhaustSmoke
    input.axisForward = 1
    frame(subject, 100)
    check(smoke.lastThrottle == 0 and smoke.burst == 0 and smoke.demand == 0,
        "W at zero limit creates neither acceleration smoke nor a pedal-rise burst")
    subject.spec_motorized.motor.lastAcceleratorPedal = 1
    spec.acceleratorPedalLimit = 0.35
    frame(subject, 100)
    local limited = (0.35 - cfg.THROTTLE_DEADZONE) / (1 - cfg.THROTTLE_DEADZONE)
    near(smoke.lastThrottle, limited, 1e-9, "pedal and axis obey the cap before the deadzone")
    input.axisForward, subject.spec_motorized.motor.lastAcceleratorPedal = -0.2, 0
    frame(subject, 100)
    near(smoke.lastThrottle, (0.2 - cfg.THROTTLE_DEADZONE) / (1 - cfg.THROTTLE_DEADZONE),
        1e-9, "partial reverse input below the cap is not scaled twice")
    input.axisForward, spec.fullThrottleOverridePressed = 1, true
    frame(subject, 100)
    near(smoke.lastThrottle, 1, 1e-9, "manual full throttle restores smoke")
    local previousDrivable = Drivable
    Drivable = {CRUISECONTROL_STATE_OFF = 0}
    input.axisForward, input.cruiseControl = 0, {state = 1}
    subject.spec_motorized.motor.lastAcceleratorPedal = 1
    frame(subject, 100)
    near(smoke.lastThrottle, limited, 1e-9, "Ctrl cannot bypass cruise limit")
    Drivable = previousDrivable
    P.release(subject)
end

-- Remote clients never receive the physics pedal and see no input axis under
-- cruise control; the synchronized motor load drives their smoke instead.
local function cruiseThrottle(authoritative, motorLoad)
    local subject = vehicle(true)
    subject.isServer = authoritative
    subject.spec_motorized.motor.lastAcceleratorPedal = 0
    subject.getAccelerationAxis = function() return 0 end
    subject.getMotorLoadPercentage = function() return motorLoad end
    handler.apply(subject)
    drive(subject, 600, 100)
    local throttle = subject.spec_AdvancedDamageSystem.exhaustSmoke.lastThrottle or 0
    P.release(subject)
    return throttle
end
local cruiseLoadThrottle = cruiseThrottle(false, 0.6)
local expectedCruiseThrottle = (0.6 - cfg.THROTTLE_DEADZONE) / (1 - cfg.THROTTLE_DEADZONE)
near(cruiseLoadThrottle, expectedCruiseThrottle, 1e-9, "remote cruise smoke follows the synchronized motor load")
check(cruiseThrottle(false, 0) == 0, "remote idle smoke stays at idle without load")
check(cruiseThrottle(true, 0.6) == 0, "the server keeps using its own physics pedal")
check(cruiseThrottle(false, 0/0) == 0, "an invalid synchronized load falls back to idle")

local poolLimit = cfg.POOL_LIMIT
cfg.POOL_LIMIT = 16
effect.metadata = {lifespan=0.5, rate=3}
v = vehicle(true)
v.spec_motorized.motor.lastAcceleratorPedal = 1
handler.apply(v)
drive(v, 5000, 10)
state = v.spec_AdvancedDamageSystem.exhaustSmoke
check(#state.slots <= 16 and #state.active + #state.free == #state.slots, "pool ownership stays bounded under high demand")
check(recycled > 0, "expired renderers are flushed and reused")
local warmLoads = loads
drive(v, 2000, 10)
check(loads == warmLoads, "a warmed-up pool performs no new asset loads")
v.running = false
frame(v, 16)
check(not nodes[30].visible and not state.stockSuppressed, "engine shutdown releases suppression and keeps stopped exhaust hidden")
local shutdownBirths = births
drive(v, 200, 10)
check(births == shutdownBirths, "engine shutdown stops births immediately")
v.excluded = true
frame(v, 16)
check(v.spec_AdvancedDamageSystem.exhaustSmoke == nil, "exclusion releases client resources")
cfg.POOL_LIMIT = poolLimit
effect.metadata = {}

failedLoad = true
v = vehicle(true)
handler.apply(v)
local failedBefore = loads
drive(v, 2000, 10)
check(loads == failedBefore + 1 and warnings == 1, "asset failure is reported once without repeated loading")
check(nodes[30].visible, "asset failure keeps native exhaust visible")
P.release(v)
failedLoad = false
check(loads == releases, "failure and exclusion release all shared resource tokens")

-- A native STARTING edge must emit before the much later ON flag. Exercise
-- the real motor-state wrapper, including repeated packets and cancellation.
MotorState = { OFF=0, IGNITION=2, STARTING=3, ON=4 }
local function setMotorState(subject, target)
    return overrides.setMotorState(subject, function(self, value)
        self.motorState = value
        self.running = value == MotorState.ON
        nodes[30].visible = value == MotorState.STARTING or self.running
        return "native transition"
    end, target)
end
local function startingVehicle()
    local subject = vehicle(true)
    subject.motorState, subject.running = MotorState.OFF, false
    subject.getMotorState = function(self) return self.motorState end
    handler.apply(subject)
    return subject
end
-- Native running exhaust and post-start misses share the outlet without
-- tinting the existing plume or using a starter sound as the clock.
do
    local subject = startingVehicle()
    local spec = subject.spec_AdvancedDamageSystem
    local layer = spec.exhaustSmoke
    local response = ADS_Config.COMPONENTS.HARD_START.AFTER_START.MISS
    local white = P.getProfile("white").COLOR
    subject.motorState, subject.running = MotorState.ON, true
    drive(subject, 200, 20)
    local color = layer.color[1]
    local pulse = {age=response.ATTACK_MS, leading=true, fuel=0, temp=-10}
    spec.dieselMiss = pulse
    frame(subject, 20)
    check(layer.afterStartMist == nil, "dry miss emits no fuel plume")
    pulse.fuel = 1
    spec.starterTail = {physical=true, crank={mistCode=11}, elapsedMs=50, speed=1}
    frame(subject, 20)
    spec.starterTail = nil
    local jet = layer.afterStartMist
    local first = layer.active[#layer.active].puff
    check(jet.leading and jet.overlay and first.red == white[1], "cold missed charge has a leading white puff")
    check(layer.color[1] == color and first.jetY > 0, "running exhaust keeps its mix")
    pulse.leading, pulse.age = false, pulse.age + 20
    frame(subject, 20)
    check(not jet.leading and jet.extraRate > 0 and jet.pressure < 1, "same jet decays")
    pulse.leading, pulse.age, pulse.temp, pulse.fuel = true, response.ATTACK_MS, 80, 0.25
    frame(subject, 20)
    local warm = layer.active[#layer.active].puff
    check(warm.red < first.red and warm.opacity < first.opacity, "smaller warm dose emits thinner grey mist")
    spec.dieselMiss = nil
    P.release(subject)
end
-- Let a real, visible jet finish its short emission across the handoff.
-- Its particles fade with the same clock at different frame rates.
do
    local response = ADS_Config.COMPONENTS.HARD_START.AFTER_START
    local duration = response.HANDOFF_MS
    local white = P.getProfile("white").COLOR[1]
    local oldDieselStart, oldAudio = ADS_DieselStart, ADS_Audio
    dofile("scripts/core/ADS_DieselStart.lua")
    ADS_Audio = {updateDieselMiss=function() end, restoreDieselMiss=function() end}
    local function makeSubject()
        local subject = startingVehicle()
        subject.motorState, subject.running = MotorState.ON, true
        drive(subject, 200, 20)
        return subject, subject.spec_AdvancedDamageSystem, subject.spec_AdvancedDamageSystem.exhaustSmoke
    end
    local function sample(step)
        local subject, spec, layer = makeSubject()
        ADS_DieselStart.receiveMiss(subject, response.MISS.MAX_DROP, -10, 1)
        ADS_DieselStart.updateMiss(subject, response.MISS.ATTACK_MS)
        frame(subject, 20)
        local first = layer.active[#layer.active].puff
        local normal = layer.active[1].puff
        check(first.red == white and first.missJet and not normal.missJet, "only missed-charge puffs join the fade")
        local begin = layer.clockMs
        ADS_DieselStart.beginHandoff(subject, duration)
        local elapsed = 0
        local function advanceTo(time)
            while elapsed < time do
                local dt = math.min(step, time - elapsed)
                ADS_DieselStart.updateMiss(subject, dt)
                elapsed = elapsed + dt
                frame(subject, dt)
            end
        end
        local function countMist()
            local count = 0
            for _, slot in ipairs(layer.active) do
                if slot.puff.missJet then
                    count = count + 1
                    check(slot.puff.bornMs <= begin + response.MISS.MIST_MS, "no new jet during handoff")
                end
            end
            return count
        end
        advanceTo(duration * 0.25)
        local emitted = countMist()
        check(emitted > 1, "an in-progress real jet finishes its emission")
        check(normal.missJet == nil and normal.red == layer.color[1], "the regular plume keeps its mix")
        local _, _, _, _, early = P.getPuffPose(first, duration * 0.25)
        advanceTo(duration * 0.75)
        check(countMist() == emitted, "the tail adds no late puffs")
        local _, _, _, _, late = P.getPuffPose(first, duration * 0.75)
        check(early > late and late > 0, "the visible mist fades smoothly")
        advanceTo(duration)
        check(not spec.dieselMiss and countMist() == 0 and #layer.active > 0,
            "only normal exhaust remains after handoff")
        P.release(subject)
        return early, late, emitted
    end
    local early, late, emitted = sample(10)
    local slowerEarly, slowerLate, slowerEmitted = sample(50)
    near(slowerEarly, early, 1e-9, "first-quarter fade is independent of frame rate")
    near(slowerLate, late, 1e-9, "last-quarter fade is independent of frame rate")
    check(slowerEmitted == emitted, "the real jet supplies the same number of puffs at both frame rates")

    for _, reason in ipairs({"dry", "expired", "unseen", "stopped", "culled"}) do
        local subject, spec, layer = makeSubject()
        local pulse = {age=response.MISS.ATTACK_MS, leading=true, fuel=1, temp=-10}
        spec.dieselMiss = pulse
        if reason == "dry" then pulse.fuel = 0 end
        if reason ~= "unseen" then frame(subject, 20) end
        pulse.leading = false
        if reason == "expired" then
            pulse.age = response.MISS.ATTACK_MS + response.MISS.RETURN_MS
        elseif reason == "stopped" then
            subject.motorState, subject.running = MotorState.OFF, false
        elseif reason == "culled" then
            local oldCamera, oldNode = g_cameraManager, nodes[40]
            subject.rootNode = 20
            nodes[40] = {position={1000, 0, 0}}
            g_cameraManager = {getActiveCamera=function() return 40 end}
            check(P.skipDistantPresentation(subject, 20) and not layer.afterStartMist,
                "distance culling drops the previous jet reference")
            nodes[40].position[1] = 0
            check(not P.skipDistantPresentation(subject, ADS_Config.SPECIALIZATION.PUFF_CULL_INTERVAL + 1),
                "returning to the vehicle resumes regular exhaust")
            g_cameraManager, nodes[40] = oldCamera, oldNode
        end
        local start = layer.clockMs
        pulse.age, pulse.handoffMs = pulse.age + 20, 20
        frame(subject, 20)
        for _, slot in ipairs(layer.active) do
            local puff = slot.puff
            check(not puff.missJet or (not puff.missJet.fadeAtMs and puff.bornMs <= start),
                reason .. " cannot start a fading exhaust jet")
        end
        if reason == "stopped" then check(layer.afterStartMist == nil, "stop drops the previous jet reference") end
        P.release(subject)
    end
    ADS_DieselStart, ADS_Audio = oldDieselStart, oldAudio
end
-- Drive the actual firing scheduler before presentation, as onUpdate and
-- onPostUpdate do. A dark load-sensitive mix must not tint cranking mist.
do
    local originalAudio, shots = ADS_Audio, 0
    local hard = "ENGINE_HARD_START_MODIFIER"
    local white = P.getProfile("white").COLOR
    effect.value, effect.metadata = 0.5, {profile=1, load=1}
    ADS_Audio = {
        play = function(_, id) if id == "vehicle.coldStartPuff" then shots = shots + 1 end end,
        setPitch = function() end, updateLoop = function() end
    }
    local subject = startingVehicle()
    local spec = subject.spec_AdvancedDamageSystem
    local layer = spec.exhaustSmoke
    subject.isServer = false
    spec.samples, spec.rawEngineTemperature, spec.isCranking = {starterCranking={}}, -25, true
    local count = births
    drive(subject, 500, 20)
    check(births == count, "generic or refused cranks never produce diesel smoke")
    spec.observedStarter = {id=hard}
    V.receiveColdCrankSound(subject, 11900, 9517, 12000)
    local function step()
        V.updateColdCrankSound(subject, 20)
        frame(subject, 20)
    end
    for i = 1, 50 do step() end
    check(shots == 0 and births > count and births - count < cfg.IDLE_RATE, "light mist precedes first firing")
    local weak = layer.active[1].puff
    check(weak.red == white[1] and weak.blue == white[3] and weak.jetY < cfg.EXIT_SPEED_MPS,
        "slow white mist ignores ordinary soot and throttle")
    for i = 1, 120 do step() end
    check(shots == 0 and not spec.coldCrankSound.firingMs, "no firing or pressure pulse during early cranking")
    for i = 1, 125 do
        step()
        if shots > 0 then break end
    end
    local hit = layer.active[#layer.active].puff
    check(shots == 1 and hit.bornMs == layer.clockMs and hit.jetY > weak.jetY and hit.opacity > weak.opacity,
        "firing creates a stronger leading puff on the sound frame")
    check(hit.red == white[1] and layer.startupBurstAtMs == nil and layer.visualThrottle == 0,
        "cold strokes cannot arm or darken the native startup burst")
    count = births
    for i = 1, 6 do step() end
    check(births >= count + 2, "firing emits a short train behind its leading puff")
    V.receiveStarterSound(subject, hard, "IDLE")
    count = births
    drive(subject, 100, 20)
    check(births == count and #layer.active > 0, "release stops births and lets existing mist drift")
    drive(subject, 2000, 20)
    check(#layer.active == 0, "interrupted cold exhaust drains")
    P.release(subject)

    -- Actual fire packets own both the sound and the leading jet. A dry
    -- interval leaves neither, and audio muting cannot turn off the smoke.
    do
        subject = startingVehicle()
        subject.isServer = false
        spec = subject.spec_AdvancedDamageSystem
        layer = spec.exhaustSmoke
        spec.samples, spec.rawEngineTemperature = {starterCranking={}}, -20
        spec.observedStarter = {id=hard, mistCode=1}
        V.receiveColdCrankSound(subject, 1, 777, 0, "")
        local oldShots = shots
        count = births
        for i = 1, 120 do step() end
        check(births == count and shots == oldShots, "no seeded strokes or mist when dry")
        spec.observedStarter.mistCode = 11
        V.receiveStarterPulses(subject, 15 * 16 + 6)
        step()
        step()
        check(shots == oldShots and not spec.starterVoice.firingMs, "wait for the compression stroke")
        step()
        check(shots == oldShots + 1 and layer.active[#layer.active].puff.bornMs == layer.clockMs
            and layer.crankMist.leading, "physical audio and exhaust share an impulse")
        local audio = ADS_Config.RUNTIME_STATES.COLD_ENGINE.FIRING_SOUND
        local enabled = audio.ENABLED
        audio.ENABLED = false
        V.receiveStarterPulses(subject, 12 * 16)
        V.finishStarterPulses(spec)
        spec.observedStarter = nil
        step()
        check(layer.crankMist.leading and layer.crankMist.pressure == 12 / 15 and shots == oldShots + 1,
            "last muted combustion still produces the matching jet after PASSED")
        audio.ENABLED = enabled
        P.release(subject)
    end

    -- Road starters accelerate silently on the same first firing. It still
    -- emits a lighter white stroke, with no tractor audio.
    local voices = ADS_Config.COMPONENTS.HARD_START.SOUND.PROFILES
    for _, voice in ipairs({voices.CAR, voices.TRUCK, voices.ELECTRONIC}) do
        subject = startingVehicle()
        subject.isServer = false
        spec = subject.spec_AdvancedDamageSystem
        layer = spec.exhaustSmoke
        spec.samples, spec.rawEngineTemperature, spec.isCranking = {starterCranking={}}, -25, true
        spec.starterSoundProfile, spec.observedStarter = voice, {id=hard}
        shots = 0
        V.receiveColdCrankSound(subject, 11900, 9517, 12000)
        for i = 1, 295 do
            step()
            if spec.coldCrankSound.firingMs then break end
        end
        local lead = layer.active[#layer.active].puff
        check(lead.bornMs == layer.clockMs and shots == (voice.BANK and 0 or 1), "profiled first stroke")
        near(lead.opacity, hit.opacity * voice.MIST, 1e-8, "vehicle-specific white mist")
        P.release(subject)
    end

    -- Warm mist builds even in long gaps. The real mixed scheduler still
    -- supplies the exact frame and pressure of each stronger stroke.
    local function warmAttempt(profile, temp)
        subject = startingVehicle()
        subject.isServer = false
        spec = subject.spec_AdvancedDamageSystem
        layer = spec.exhaustSmoke
        spec.samples, spec.rawEngineTemperature = {starterCranking={}}, temp
        spec.observedStarter = {id=hard}
        V.receiveColdCrankSound(subject, 5900, 742931, 6000, profile, true)
    end
    local function runWarm(profile, muted, disabled, dt)
        dt = dt or 20
        local sound = ADS_Config.COMPONENTS.HARD_START.SOUND
        sound.ENABLED, cfg.WARM_CRANK.ENABLED = not muted, not disabled
        warmAttempt(profile, 84)
        local traces, emitted, last = {}, 0, nil
        -- End in the pause before the last three strokes. Comparing partway
        -- through a 95 ms jet would count different fractions at each FPS.
        for i = 1, math.floor(5500 / dt + 0.5) do
            local before, voices = births, shots
            V.updateStarterSound(subject, dt)
            frame(subject, dt)
            local cycle = spec.starterVoice
            local hitNow = cycle and cycle.firingMs == cycle.elapsedMs
            check(shots - voices == (hitNow and not muted and 1 or 0), "warm sound follows accepted strokes")
            check(not spec.coldCrankSound and not layer.coldCatch and not layer.startupBurstAtMs,
                "warm faults cannot arm either startup burst")
            if hitNow then
                last = i
                traces[#traces + 1] = i
                if not disabled then
                    local puff = layer.active[#layer.active].puff
                    check(math.abs(puff.bornMs - layer.clockMs) < 0.001 and puff.red < white[1], "warm jet starts on the firing frame")
                    check(puff.opacity > cfg.OPACITY, "firing stroke rises above the haze")
                    near(layer.warmCrankMist.pressure, cycle.firingStrength, 0.0001, "warm jet follows firing strength")
                end
            end
            if disabled then
                check(births == before, "disabled warm smoke emits nothing")
            elseif births > before and (not last or (i - last - 1) * dt >= cfg.WARM_CRANK.FIRING_DURATION_MS) then
                check(cycle.elapsedMs >= cfg.WARM_CRANK.HAZE_DELAY_MS, "no immediate haze")
                near(layer.active[#layer.active].puff.opacity, cfg.OPACITY * cfg.WARM_CRANK.HAZE_OPACITY_SCALE,
                    1e-8, "silent gaps carry only thin haze")
            end
            emitted = emitted + births - before
        end
        V.receiveStarterSound(subject, hard, "IDLE")
        count = births
        drive(subject, 200, 20)
        check(births == count and not spec.starterVoice, "key release ends warm pulses")
        P.release(subject)
        sound.ENABLED, cfg.WARM_CRANK.ENABLED = true, true
        return traces, emitted
    end
    local neutral, gray = runWarm("warm")
    local quiet, quietGray = runWarm("warm", true)
    check(#neutral >= 4 and neutral[1] < 100 and gray > #neutral, "plain warm emits before the catch")
    check(neutral[2] - neutral[1] > neutral[#neutral] - neutral[#neutral - 1], "warm strokes get closer together")
    check(#neutral == #quiet and gray == quietGray, "muting the starter preserves neutral warm smoke")
    local air = runWarm("air")
    local mixed = "air+injector+compression+uneven"
    local hits, amount = runWarm(mixed)
    local silentHits, silentAmount = runWarm(mixed, true)
    local audibleHits, disabledAmount = runWarm(mixed, false, true)
    local dragHits, dragAmount = runWarm("+drag")
    check(#air > #hits and #hits > 0 and amount > #hits, "mixed faults miss strokes but still produce short jets")
    check(#hits == #silentHits and #hits == #audibleHits and amount == silentAmount,
        "audio and smoke switches preserve the shared schedule")
    check(disabledAmount == 0 and #dragHits == 0 and dragAmount > 0 and dragAmount < amount,
        "mechanical drag alone leaves haze without inventing firings")
    for _, fps in ipairs({30, 60, 120}) do
        local frames, total = runWarm(mixed, false, false, 1000 / fps)
        check(#frames == #hits and total == amount, "warm strokes and puff count at " .. fps .. " fps")
    end

    -- A battery-only delay has neither a timing cue nor an audio dependency.
    subject = startingVehicle()
    spec = subject.spec_AdvancedDamageSystem
    spec.rawEngineTemperature, spec.startButtonHeld = 85, true
    spec.effectRuntime = {[hard]={status="IDLE"}}
    local liters, reads = 50, 0
    subject.getFillUnitFillLevel = function() reads = reads + 1; return liters end
    subject.getFillUnitCapacity = function() return 100 end
    count = births
    drive(subject, 2000, 10)
    check(births == count and reads == 0, "key alone never samples the tank or emits")
    spec.effectRuntime[hard].status = "CRANKING"
    drive(subject, cfg.WARM_CRANK.HAZE_DELAY_MS, 10)
    check(births == count, "short cranks finish without haze")
    drive(subject, 2000, 10)
    check(births > count and reads <= 33 and not spec.starterVoice, "unprofiled crank samples fuel on the control timer")
    liters = 0
    drive(subject, 100, 10)
    count = births
    drive(subject, 2200, 10)
    check(births == count and #spec.exhaustSmoke.active == 0, "empty tank stops new smoke and old haze drains")
    liters = 50
    spec.consumables = {fuelFilter={installed=false}}
    drive(subject, 3000, 10)
    check(births == count, "missing fuel filter blocks the haze")
    spec.consumables.fuelFilter.installed = true
    spec.effectRuntime[hard].status = "PASSED"
    drive(subject, 2000, 10)
    check(births == count, "no haze during the handoff to native startup")
    P.release(subject)

    warmAttempt("injector", 85)
    subject.getFillUnitFillLevel = function() return 0 end
    subject.getFillUnitCapacity = function() return 100 end
    count = births
    for i = 1, 200 do
        V.updateStarterSound(subject, 20)
        frame(subject, 20)
    end
    check(spec.starterVoice.firingMs and births == count, "empty tank also suppresses scheduled warm jets")
    P.release(subject)

    -- A replica receives mixture changes without another intro or start event.
    warmAttempt("injector", 85)
    spec.observedStarter.mistCode = 1
    count = births
    drive(subject, 1800, 10)
    check(births == count, "a dry line suppresses the local warm haze")
    spec.observedStarter.mistCode = 11
    drive(subject, 2400, 10)
    check(births > count, "authoritative delivery resumes during this attempt")
    P.release(subject)

    -- Simulate losing delivery during cold cranking, with the shared firing
    -- clock still active. Neither leading puffs nor the recorded roll bypass it.
    subject = startingVehicle()
    spec = subject.spec_AdvancedDamageSystem
    spec.rawEngineTemperature = -25
    spec.coldCrankSound = {elapsedMs=100, firingMs=100, firingStrength=1}
    reads, liters = 0, 0
    subject.getFillUnitFillLevel = function() reads = reads + 1; return liters end
    subject.getFillUnitCapacity = function() return 100 end
    count = births
    drive(subject, 1000, 10)
    check(births == count and reads <= 11, "empty tank suppresses cold strokes at control tick cost")
    spec.coldCrankSound = nil
    P.setColdCatch(subject, 0, false)
    drive(subject, 1000, 10)
    check(births == count and spec.exhaustSmoke.coldCatch.nextStroke > 1, "cold roll also requires fuel")
    liters = 50
    drive(subject, 500, 10)
    check(births > count, "fuel returning refreshes the roll without a new attempt")
    P.release(subject)

    -- Compare equivalent strokes so changes in rhythm cannot mask the mix.
    local function warmStroke(profile, temp, testTemp)
        warmAttempt(profile, temp)
        if testTemp then spec.starterTest = {temperatureC = testTemp} end
        local cycle = spec.starterVoice
        cycle.firingMs, cycle.firingStrength = cycle.elapsedMs, 1
        frame(subject, 20)
        local mist = layer.warmCrankMist
        local red, size, extra = mist.color[1], mist.size, mist.extraPuffs
        check(spec.rawEngineTemperature == temp, "a starter test must not change actual coolant temperature")
        local first = layer.active[1].puff
        setMotorState(subject, MotorState.STARTING)
        drive(subject, 200, 20)
        check(layer.startupBurstAtMs and first.red == red and layer.active[#layer.active].puff.red == red,
            "native STARTING keeps the warm mist until starter release")
        drive(subject, spec.starterReleaseMs - g_time + 100, 10)
        check(layer.visualSoot and layer.active[#layer.active].puff.red ~= red,
            "normal exhaust takes over at starter release")
        P.release(subject)
        return red, size, extra
    end
    local gray, normalSize, normalExtra = warmStroke("air", 85)
    local injector, injectorSize = warmStroke("injector", 85)
    local pale, large, strong = warmStroke("compression+uneven", 85)
    local blend, combined, combinedExtra = warmStroke(mixed, 85)
    local _, pumpSize, pumpExtra = warmStroke("pump", 85)
    local _, reducedSize, reducedExtra = warmStroke(mixed .. "+pump", 85)
    local cool, coolSize = warmStroke("air", 25)
    local preview, previewSize = warmStroke("air", -20, 85)
    check(preview == gray and previewSize == normalSize, "preview uses the chosen temperature for firing smoke")
    check(injector < gray and gray < blend and blend < pale and pale < white[1], "mixed smoke blends gray and pale jets")
    check(pumpSize < normalSize and normalSize < injectorSize and injectorSize < large and large < combined,
        "pump weakens the jet while injectors and low compression increase its volume")
    check(pumpExtra < normalExtra and normalExtra < strong and reducedExtra < combinedExtra and reducedSize < combined,
        "mixed density follows fuel supply and compression")
    check(cool > gray and coolSize > normalSize, "cooler engines have paler, larger jets")

    -- The warm voice ends at PASSED. Preserve its mix without replaying a
    -- stroke, including through the 500 ms gap before native STARTING.
    warmAttempt("injector", 85)
    subject.spec_motorized.motorStartDuration = 3500
    drive(subject, 2800, 20)
    local tail = layer.warmCrankMist
    local initialRate, tint = tail.rate, tail.color[1]
    V.receiveStarterSound(subject, hard, "PASSED", false, 0, 6000)
    check(not spec.starterVoice and not spec.observedStarter, "cranking voice ended before native start")
    count = births
    drive(subject, ADS_Config.COMPONENTS.HARD_START.MOTOR_START_DELAY_MS, 10)
    check(births > count and tail.color[1] == tint and tail.pressure == 0,
        "confirmed warm start keeps injector haze through PASSED without extra firing")
    setMotorState(subject, MotorState.STARTING)
    local release = spec.starterReleaseMs
    count = births
    drive(subject, release - g_time - 10, 10)
    check(births > count and tail.rate > initialRate and tail.color[1] == tint and not layer.visualSoot,
        "warm haze intensifies up to the shared release")
    for _, slot in ipairs(layer.active) do
        near(slot.puff.red, tint, 1e-8, "running exhaust stays off throughout native cranking")
    end
    frame(subject, 10)
    check(layer.visualSoot and not layer.warmCrankAtMs and layer.startupBurstAtMs == release,
        "release ends the warm haze and starts soot on the same frame")
    P.release(subject)

    -- The recorded firing roll continues after PASSED and through the
    -- native motor transition. Verify actual white births against its clock.
    local firingCfg = ADS_Config.RUNTIME_STATES.COLD_ENGINE.FIRING_SOUND
    for _, fps in ipairs({30, 60, 120}) do
        subject = startingVehicle()
        subject.isServer = false
        spec = subject.spec_AdvancedDamageSystem
        layer = spec.exhaustSmoke
        local speed = fps == 60 and 1 or 0.75
        spec.samples = {starterCranking = {}, starterCrankingEnd = {}}
        spec.observedStarter = {id=hard, starterPitch=speed - 1}
        local position, rolls, hits, sootAt = 0, 0, 0, nil
        ADS_Audio.isPlaying = function() return false end
        ADS_Audio.play = function(_, id, options)
            if id == "vehicle.coldStartCatch" then
                rolls = rolls + 1
                near(options.pitch, speed - 1, 0.0001, "cold catch pitch follows battery voltage")
                near(options.volumeScale, firingCfg.VOLUME * firingCfg.CATCH_VOLUME, 0.0001, "shared firing volume")
            end
            return true
        end
        ADS_Audio.getPlaybackElapsed = function(_, id)
            check(id == "vehicle.coldStartCatch", "read only the firing recording")
            return position
        end
        V.receiveColdCrankSound(subject, 500, 9517, 12000)
        V.receiveStarterSound(subject, hard, "PASSED")
        check(rolls == 1 and not spec.coldCrankSound and layer.coldCatch, "confirmed catch takes over from cranking")
        local dt = 1000 / fps
        for i = 1, fps * 3 do
            if i == math.floor(fps / 2) then setMotorState(subject, MotorState.STARTING) end
            if i == fps * 2 then setMotorState(subject, MotorState.ON) end
            position = i * dt * speed
            frame(subject, dt)
            if layer.visualSoot and not sootAt then sootAt = position end
            local stroke = cfg.COLD_CRANK.CATCH_STROKES[hits + 1]
            if stroke and position >= stroke[1] then
                local leader = layer.active[#layer.active].puff
                check(math.abs(leader.bornMs - layer.clockMs) < 0.001 and leader.red == white[1],
                    "white catch stroke " .. (hits + 1) .. " at " .. fps .. " fps")
                near(layer.crankMist.pressure, stroke[2], 0.0001, "each stroke follows the recording's accent")
                hits = hits + 1
            end
            check(layer.birthsThisFrame <= cfg.MAX_BIRTHS_PER_FRAME, "catch respects frame budget")
        end
        check(hits == 24 and not layer.coldCatch, "all firing cues finish without replay")
        near(sootAt, cfg.STARTUP_SOOT.CATCH_AT_MS, dt, "soot follows the pitched catch at " .. fps .. " fps")
        local finished = layer.clockMs
        drive(subject, 200, 20)
        local regular = 0
        for _, slot in ipairs(layer.active) do
            if slot.puff.bornMs > finished then
                check(slot.puff.red ~= white[1], "no more white strokes after the roll")
                regular = regular + 1
            end
        end
        check(regular > 0, "the regular running mix remains after the roll")
        P.release(subject)
    end
    -- A long crank clears the final white strokes together, including
    -- particles already in flight, without shortening the firing clock.
    for _, speed in ipairs({1, 0.75, 0.9}) do
        subject = startingVehicle()
        subject.isServer = false
        spec = subject.spec_AdvancedDamageSystem
        layer = spec.exhaustSmoke
        local filtered = speed == 0.9
        if filtered then spec.starterTest = {exhaust="dpf"} end
        spec.pendingCrankMs, spec.rawEngineTemperature = 22000, -20
        P.setColdCatch(subject, speed - 1, false)
        local roll = layer.coldCatch
        drive(subject, 500, 10)
        setMotorState(subject, MotorState.STARTING)
        drive(subject, spec.starterReleaseMs - g_time - 1, 10)
        check(not roll.fadeAtMs and not layer.visualSoot, "white mist holds until starter release")
        local sample
        for _, slot in ipairs(layer.active) do
            if slot.puff.coldRoll == roll and layer.clockMs - slot.puff.bornMs < 300 then sample = slot.puff end
        end
        check(sample, "white particles are in flight before release")
        frame(subject, 2)
        check((layer.visualSoot == nil) == filtered and roll.fadeAtMs, "white fade starts at release even with DPF")
        local _, _, _, _, alpha = P.getPuffPose(sample, roll.fadeAtMs + 200 - sample.bornMs)
        near(alpha, sample.opacity * 0.5, 1e-6, "half opacity after 200 ms")
        drive(subject, 410, 10)
        check((layer.visualSoot == nil) == filtered and layer.coldCatch == roll and #layer.active > 0, "running exhaust and firing continue")
        for _, slot in ipairs(layer.active) do
            check(not slot.puff.coldRoll, "late firing cannot bring the white cloud back")
        end
        drive(subject, 700, 10)
        check(roll.nextStroke == #cfg.COLD_CRANK.CATCH_STROKES + 1 and not layer.coldCatch, "roll finishes on time")
        P.release(subject)
    end
    subject = startingVehicle()
    layer = subject.spec_AdvancedDamageSystem.exhaustSmoke
    P.setColdCatch(subject, -0.25, false)
    frame(subject, 16)
    check(layer.coldCatch.nextStroke == 1, "silent catch honors the slower starter")
    frame(subject, 16)
    check(layer.coldCatch.nextStroke == 2 and layer.crankMist.leading, "silent firing uses elapsed time")
    setMotorState(subject, MotorState.STARTING)
    setMotorState(subject, MotorState.OFF)
    count = births
    drive(subject, 500, 20)
    check(not layer.coldCatch and births == count, "aborting a catch cancels further strokes")
    P.release(subject)
    ADS_Audio = originalAudio

    -- Same pulse area at different frame rates, including with no sound
    -- samples loaded. The normal profile takes over at starter release.
    local expected
    for _, stepMs in ipairs({10, 25, 50, 100}) do
        subject = startingVehicle()
        spec = subject.spec_AdvancedDamageSystem
        spec.rawEngineTemperature, spec.observedStarter = -25, {id=hard}
        V.receiveColdCrankSound(subject, 14900, 50, 15000)
        local cycle = spec.coldCrankSound
        cycle.firingMs, cycle.firingStrength = cycle.elapsedMs, 1
        count = births
        frame(subject, 10)
        for i = 1, 200 / stepMs do
            V.updateColdCrankSound(subject, stepMs)
            frame(subject, stepMs)
        end
        expected = expected or births - count
        check(births - count == expected and expected >= 6, "frame-independent cold firing budget")
        layer = spec.exhaustSmoke
        local original = layer.active[1].puff
        setMotorState(subject, MotorState.STARTING)
        drive(subject, 200, 20)
        check(not layer.visualSoot and layer.active[#layer.active].puff.red == white[1], "no early running smoke")
        drive(subject, spec.starterReleaseMs - g_time + 100, 10)
        check(layer.startupBurstAtMs ~= nil and layer.active[#layer.active].puff.red ~= white[1]
            and original.red == white[1], "native handoff restores regular profile without recoloring old mist")
        P.release(subject)
    end
    subject = vehicle(true)
    subject.running = false
    local second, hidden = newNode(20), newNode(20)
    setVisibility(hidden, false)
    nodes[second].position = {2, 0, 0}
    subject.spec_motorized.exhaustEffects = {{node=10}, {node=second}, {node=hidden}}
    handler.apply(subject)
    spec = subject.spec_AdvancedDamageSystem
    spec.coldCrankSound = {elapsedMs=100, firingMs=100, firingStrength=1}
    count = births
    cfg.COLD_CRANK.ENABLED = false
    P.setColdCatch(subject, 0, false)
    check(not spec.exhaustSmoke.coldCatch, "disabled cranking smoke cannot arm the firing roll")
    frame(subject, 20)
    check(births == count, "disabled cranking smoke ignores the firing cue")
    cfg.COLD_CRANK.ENABLED = true
    spec.coldCrankSound.elapsedMs, spec.coldCrankSound.firingMs = 250, 250
    frame(subject, 20)
    layer = spec.exhaustSmoke
    check(births == count + 2 and layer.active[1].puff.originX == 0 and layer.active[2].puff.originX == 2,
        "the same firing reaches each installed pipe and skips hidden alternatives")
    P.release(subject)
    delete(second)
    delete(hidden)
    check(loads == releases, "cold exhaust uses and releases the existing pool")
end
effect.value, effect.metadata = 0.5, {profile=3}
-- Mission and rendering clocks have unrelated origins. Exercise the real
-- motor hook with short, long, capped and pitched starts on a listen host.
do
    local previous = g_currentMission
    g_currentMission = {time=4000}
    for _, duration in ipairs({1000, 3000, 6000, 4500}) do
        local subject = startingVehicle()
        local spec = subject.spec_AdvancedDamageSystem
        local layer = spec.exhaustSmoke
        subject.spec_motorized.motorStartDuration = duration
        if duration == 4500 then
            spec.effectRuntime = {ENGINE_HARD_START_MODIFIER={status="PASSED", coldReleaseMs=g_currentMission.time + 1370}}
        end
        setMotorState(subject, MotorState.STARTING)
        local delay = duration == 4500 and 1370 or V.getNativeCrankMs(duration)
        near(layer.startupBurstAtMs, g_currentMission.time + delay, 1e-6, "use the motor release deadline")
        local beforeStart = births
        g_currentMission.time = g_currentMission.time + delay - 1
        frame(subject, 20)
        check(not layer.visualSoot and births == beforeStart and not nodes[30].visible, "no running smoke before release")
        g_currentMission.time = g_currentMission.time + 1
        frame(subject, 20)
        check(layer.visualSoot and layer.visualThrottle == 1, "shared mission deadline wins over layer age")
        P.release(subject)
    end
    g_currentMission = previous
end
for _, remoteClient in ipairs({false, true}) do
    v = startingVehicle()
    v.isServer = not remoteClient
    state = v.spec_AdvancedDamageSystem.exhaustSmoke
    v.spec_AdvancedDamageSystem.pendingCrankMs = 22000
    check(setMotorState(v, MotorState.STARTING) == "native transition", "start hook preserves native result")
    local startupAt = state.startupBurstAtMs
    check(startupAt == v.spec_AdvancedDamageSystem.starterReleaseMs, "reuse electrical cutoff")
    before = births
    drive(v, startupAt - g_time - 10, 10)
    check(births == before and not nodes[30].visible, "no early ADS idle or stock exhaust")
    check(state.visualThrottle == 0 and state.startupBurstAtMs == startupAt,
        "startup waits for the configured delay without dropping the pending impulse")
    setMotorState(v, MotorState.STARTING)
    check(state.startupBurstAtMs == startupAt, "repeated STARTING cannot postpone a scheduled impulse")
    drive(v, 10, 10)
    before = births
    drive(v, cfg.STARTUP_BURST_HOLD_MS, 10)
    check(not v:getIsMotorStarted() and births - before > idleBirths * 2,
        "startup emits dense smoke during STARTING before native ON, on host and remote client")
    check(not nodes[30].visible, "startup puffs replace native exhaust immediately")
    near(state.visualThrottle, 1, 0, "startup holds a full visual pedal")
    check(state.lastThrottle == nil and v.spec_motorized.motor.lastAcceleratorPedal == 0,
        "startup leaves engine input and real throttle history untouched")
    local startupPuff
    for _, slot in ipairs(state.active) do
        if state.clockMs - slot.puff.bornMs < g_time - startupAt - 20 then startupPuff = slot.puff; break end
    end
    check(startupPuff ~= nil, "starter release creates new full-pedal puffs")
    local startupOpacity, startupJet = startupPuff.opacity, startupPuff.jetY
    local white = P.getProfile("white").COLOR
    near(startupPuff.red, cfg.COLOR[1], 1e-9, "mechanical catch punches through a white profile")
    near(state.color[1], white[1], 0, "underlying warm-up mix is unchanged")
    near(startupPuff.opacity, cfg.OPACITY * (1 + cfg.THROTTLE_OPACITY_GAIN) * (1 + cfg.STARTUP_SOOT.LONG_OPACITY_GAIN * state.startupSoot),
        1e-9, "startup soot gains density on the existing full-pedal jet")
    check(startupPuff.jetY > cfg.EXIT_SPEED_MPS * (1 + cfg.JET_SPEED_VARIATION),
        "startup reuses the strong full-pedal launch instead of the idle jet")
    v.rpm = 1600
    drive(v, cfg.STARTUP_BURST_FADE_MS / 2, 10)
    near(state.visualThrottle, 0.5, 1e-9, "startup smoothly fades to half pedal")
    near(state.visualSoot, state.startupSoot * 0.5, 1e-9, "soot fades with the startup jet")
    near(state.frequency, math.clamp(v.rpm * cfg.PULSE_HZ_PER_RPM, cfg.PULSE_MIN_HZ, cfg.PULSE_MAX_HZ),
        1e-9, "startup pulse frequency follows actual rpm")
    setMotorState(v, MotorState.STARTING)
    near(state.startupBurstAtMs, startupAt, 0, "repeated STARTING never retriggers the impulse")
    drive(v, cfg.STARTUP_BURST_FADE_MS / 2, 10)
    check(state.startupBurstAtMs == nil and state.visualThrottle == 0 and not state.visualSoot,
        "startup impulse ends even when the native started flag stays false")
    check(startupPuff.opacity == startupOpacity and startupPuff.jetY == startupJet,
        "startup fade leaves previously emitted smoke unchanged")
    before = births
    drive(v, 1000, 10)
    check(births - before >= cfg.IDLE_RATE - 2 and births - before <= cfg.IDLE_RATE + 1
        and state.stockSuppressed, "long STARTING falls back to ADS idle smoke without exposing vanilla exhaust")
    setMotorState(v, MotorState.ON)
    before = births
    drive(v, 1000, 10)
    check(state.startupBurstAtMs == nil and births - before <= cfg.IDLE_RATE + 1,
        "late ON transition does not replay the startup burst")
    local spec = v.spec_AdvancedDamageSystem
    spec.engineOilPressureBar, spec.engineOilPressureFactor, spec.engineOilPressureSampled = 3.5, 1, true
    setMotorState(v, MotorState.OFF)
    check(spec.engineOilPressureBar == 0 and spec.engineOilPressureFactor == 0 and not spec.engineOilPressureSampled,
        "motor shutdown clears pressure even if there is no further runtime tick")
    setMotorState(v, MotorState.IGNITION)
    setMotorState(v, MotorState.STARTING)
    near(state.startupSoot, cfg.STARTUP_SOOT.QUICK, 1e-9, "a later ordinary start forgets the previous long crank")
    check(state.startupBurstAtMs ~= nil, "a new ignition cycle arms a new impulse")
    drive(v, 50, 10)
    setMotorState(v, MotorState.OFF)
    before = births
    drive(v, 200, 10)
    check(state.startupBurstAtMs == nil and births == before, "cancelled start immediately stops new births")
    P.release(v)
end

for _, restoredState in ipairs({MotorState.ON, MotorState.STARTING}) do
    v = vehicle(true)
    v.motorState, v.running = restoredState, restoredState == MotorState.ON
    v.getMotorState = function(self) return self.motorState end
    handler.apply(v)
    state = v.spec_AdvancedDamageSystem.exhaustSmoke
    setMotorState(v, restoredState)
    drive(v, 300, 10)
    check(state.startupBurstAtMs == nil and state.visualThrottle == 0,
        "applying smoke to an already running/starting engine never replays a start")
    P.release(v)
end
v = startingVehicle()
state = v.spec_AdvancedDamageSystem.exhaustSmoke
setMotorState(v, MotorState.ON)
check(state.startupBurstAtMs == nil, "restoring ON directly from OFF does not trigger a burst")
P.release(v)

local originalEffect = effect
for _, inactiveEffect in ipairs({false, {value=0, metadata={}}}) do
    effect = inactiveEffect or nil
    v = startingVehicle()
    before = births
    local previousLoads = loads
    setMotorState(v, MotorState.STARTING)
    drive(v, 200, 10)
    check(v.spec_AdvancedDamageSystem.exhaustSmoke.startupBurstAtMs == nil
        and births == before and loads == previousLoads, "no active smoke means no startup impulse or render allocation")
    P.release(v)
end
effect = originalEffect
v = startingVehicle()
state = v.spec_AdvancedDamageSystem.exhaustSmoke
setMotorState(v, MotorState.STARTING)
drive(v, 100, 10)
local impulseAt = state.startupBurstAtMs
setMotorState(v, MotorState.ON)
drive(v, 100, 10)
check(state.startupBurstAtMs == impulseAt and state.visualThrottle == 0,
    "an early ON preserves the pending impulse without bypassing its delay")
drive(v, impulseAt - g_time + 100, 10)
check(state.startupBurstAtMs == impulseAt and state.visualThrottle == 1,
    "scheduled startup fires even when the engine reached ON during the delay")
drive(v, cfg.STARTUP_BURST_HOLD_MS + cfg.STARTUP_BURST_FADE_MS, 10)
check(state.startupBurstAtMs == nil and state.visualThrottle == 0 and state.demand == 0,
    "startup hands off to idle without adding a false real-pedal transient")
P.release(v)
v = startingVehicle()
P.release(v)
setMotorState(v, MotorState.STARTING)
check(v.spec_AdvancedDamageSystem.exhaustSmoke == nil, "starting cannot create a smoke effect on its own")
v = startingVehicle()
state = v.spec_AdvancedDamageSystem.exhaustSmoke
setMotorState(v, MotorState.STARTING)
drive(v, v.spec_AdvancedDamageSystem.starterReleaseMs - g_time + 100, 10)
handler.remove(v)
before = births
drive(v, 100, 10)
check(state.startupBurstAtMs == nil and births == before, "removing the active effect cancels its startup impulse")
P.release(v)
effect.value, effect.metadata = 1, {}
check(loads == releases, "startup lifecycles release all shared resources")

-- Use the production effect's normal debug contribution and serializers.
V.resolveEffect = actualResolve
cfg.PRESET_LIFESPAN = savedPresetLifespan
v = vehicle(false)
V.initializeState(v)
check(V.setDebugEffect(v, name, {value=1, color=0.4, lifespan=2, profile=3}), "production smoke can be selected through the console API")
local saved
local xml = { setValue=function(_, _, value) saved=value end, getValue=function() return saved end }
V.saveState(v, xml, "vehicle")
local restored = vehicle(false)
V.initializeState(restored)
V.loadState(restored, xml, "vehicle")
near(restored.spec_AdvancedDamageSystem.debugEffects[name].lifespan, 2, 0, "new debug metadata survives save/load")
near(restored.spec_AdvancedDamageSystem.debugEffects[name].color, 0.4, 0, "color share survives save/load")
near(restored.spec_AdvancedDamageSystem.debugEffects[name].profile, 3, 0, "selected profile survives save/load")
local payload
function streamWriteString(_, value) payload=value end
function streamReadString() return payload end
V.writeStream(v, 1)
V.readStream(restored, 1)
near(restored.spec_AdvancedDamageSystem.debugEffects[name].color, 0.4, 0, "new debug metadata survives network serialization")
near(restored.spec_AdvancedDamageSystem.debugEffects[name].profile, 3, 0, "selected profile survives network serialization")
check(restored.spec_AdvancedDamageSystem.exhaustSmoke == nil, "visual state never enters saved or network state")
-- Compatibility is limited to deserialization; retired effects cannot run.
for _, retiredName in ipairs({"DARK_EXHAUST_EFFECT", "EXHAUST_SMOKE_TEST_EFFECT", "EXHAUST_PUFF_TEST_EFFECT"}) do
    local oldRecord = "v5e," .. retiredName .. ",5,lifespan,3.5,profile,3,rate,1,size,1.5,value,0.7"
    local migrationXml = {getValue=function() return oldRecord end}
    local migrated = vehicle(false)
    V.initializeState(migrated)
    V.loadState(migrated, migrationXml, "vehicle")
    near(V.resolveEffect(migrated, name).value, 0.7, 0, "saved trial intensity migrates to production smoke")
    check(migrated.spec_AdvancedDamageSystem.debugEffects[retiredName] == nil, "save migration drops the retired name")
    near(V.resolveEffect(migrated, name).metadata.profile, 3, 0, "save migration preserves color")
    V.saveState(migrated, {setValue=function(_,_,text)
        check(not text:find(retiredName,1,true) and text:find(name,1,true), "next save writes only production smoke")
    end}, "vehicle")
    payload = oldRecord
    V.readStream(migrated, 1)
    near(V.resolveEffect(migrated, name).metadata.size, 1.5, 0, "network migration retains shape parameters")
    local added = V.setDebugEffect(migrated, retiredName, {value=1})
    check(not added, "retired effects cannot be added through the runtime API")
end

-- Real console parsing: amount, color share, lifespan and profile; validate
-- profiles before mutation and forward text through the existing request.
function addConsoleCommand() end
g_currentMission = { getIsServer = function() return true end }
v = vehicle(false)
V.initializeState(v)
g_localPlayer = { getCurrentVehicle = function() return v end }
dofile("scripts/ADS_ConsoleCommands.lua")
local commands = AdvancedDamageSystem.ConsoleCommands
commands:addEffect("192 1 0 1 white")
local positional = V.resolveEffect(v, name)
check(positional.metadata.profile == 3 and positional.metadata.color == 0 and positional.metadata.lifespan == 1,
    "positional amount, color share, lifespan and profile name reach handler metadata")
commands:addEffect("192 profile=BLUE value=0.8 color=0.6 lifespan=2 load=0.3")
local parsed = V.resolveEffect(v, name)
check(parsed.metadata.profile == 2 and parsed.metadata.color == 0.6 and parsed.metadata.lifespan == 2
    and parsed.metadata.load == 0.3 and parsed.value == 0.8,
    "named profile and regular parameters can be mixed without losing settings")
local unchanged = v.spec_AdvancedDamageSystem.debugEffects[name]
commands:addEffect("192 1 1 1 purple")
commands:addEffect("192 1 1 1 99")
commands:addEffect("192 1 1 1 blue profile=white")
commands:addEffect("192 color=1 profile=white")
commands:addEffect("192 1 1 1 white 0.5 2")
check(v.spec_AdvancedDamageSystem.debugEffects[name] == unchanged,
    "invalid, duplicate, incomplete and overlong smoke commands never change the active effect")
commands:addEffect("192 1")
check(V.resolveEffect(v, name).metadata.profile == nil and P.getProfile().NAME == "dark",
    "the amount-only form keeps the dark profile")
commands:addEffect("181 1 1 1 white")
check(V.resolveEffect(v, name) ~= nil, "profiles cannot accidentally alter unrelated effects")
local forwarded
ADS_ConsoleCommandEvent = { sendToServer = function(command, args, _, target)
    forwarded = {command=command, args=args, target=target}
end }
g_currentMission.getIsServer = function() return false end
commands:addEffect("192", "1", "1", "2", "white")
check(forwarded.command == "addEffect" and forwarded.args == "192 1 1 2 white" and forwarded.target == v,
    "client forwards the profile through the existing vehicle-scoped console event")
g_currentMission.getIsServer = function() return true end
commands:addEffect(forwarded.args)
near(V.resolveEffect(v, name).metadata.profile, 3, 0, "server parses the forwarded profile")
-- Use the real dynamic-state cycle, effect resolver and lifecycle together.
local automaticName = name
check(V.EffectRegistry[automaticName].registryId == 192, "automatic smoke appends its effect ID")
check(V.ConditionRegistry.ENGINE_WARMUP.registryId == 223, "warm-up appends its state ID")
check(V.ConditionRegistry.COLD_ENGINE.registryId == 201, "extreme-cold state ID stays stable")
check(not V.isComponentBreakdown("ENGINE_WARMUP"), "warm-up is a runtime state rather than damage")
local allRuntimeStates = V.RUNTIME_STATE_DEFINITIONS
local warmupEntry
for _, entry in ipairs(allRuntimeStates) do
    if entry.id == "ENGINE_WARMUP" then warmupEntry = entry end
end
check(warmupEntry ~= nil, "warm-up participates in the existing runtime cycle")
V.RUNTIME_STATE_DEFINITIONS = {warmupEntry}
AdvancedDamageSystem.getVehicleCapability = function(subject, capability)
    return capability == "isElectricVehicle" and subject.electric == true
end
local function warmVehicle(client)
    local subject = vehicle(client)
    V.initializeState(subject)
    subject.getActiveBreakdowns = function(self) return self.spec_AdvancedDamageSystem.activeBreakdowns end
    subject.hasBreakdown = V.hasBreakdown
    subject.addBreakdown = V.addBreakdown
    subject.removeBreakdown = V.removeBreakdown
    subject.setBreakdownProgress = V.setBreakdownProgress
    subject.reconcileEffectLifecycle = V.reconcileEffectLifecycle
    subject.recalculateAndApplyIndicators = function() end
    subject.raiseDirtyFlags = function(self) self.dirtyCalls = (self.dirtyCalls or 0) + 1 end
    subject.spec_AdvancedDamageSystem.adsDirtyFlag_breakdowns = 1
    return subject
end

-- Compare identical cranks with real component wear, a developing failure,
-- and the preview. Exercise both the mist and the leading particle.
do
    local function sample(temp, resource, progress, preview)
        local subject = warmVehicle(true)
        local spec = subject.spec_AdvancedDamageSystem
        subject.running, spec.rawEngineTemperature = false, temp
        spec.components = {highPressureFuelPump={resource=resource}}
        if progress then
            spec.activeBreakdowns.HIGH_PRESSURE_FUEL_PUMP_FAILURE =
                {breakdownProgress=progress, componentId="highPressureFuelPump"}
        end
        if preview then spec.starterTest = {temperatureC=temp, pump=true} end
        V.invalidateResolvedEffects(subject)
        handler.apply(subject)
        spec.observedStarter = {id="ENGINE_HARD_START_MODIFIER"}
        local cycle = {elapsedMs=3000, warm=temp > 0}
        if cycle.warm then spec.starterVoice = cycle else spec.coldCrankSound = cycle end
        local before = births
        drive(subject, 3000, 20)
        local count = births - before
        cycle.firingMs, cycle.firingStrength = cycle.elapsedMs, 1
        frame(subject, 20)
        local layer = spec.exhaustSmoke
        local mist = cycle.warm and layer.warmCrankMist or layer.crankMist
        local last = layer.active[#layer.active]
        local opacity = last and last.puff.opacity or 0
        local extra = mist and mist.extraPuffs or 0
        P.release(subject)
        return count, opacity, extra
    end
    for _, temp in ipairs({-25, 85}) do
        local normal, full, maxExtra = sample(temp, 1)
        local worn, light = sample(temp, 0)
        local partial, faint, fewer = sample(temp, 1, 0.5)
        local bad, weak, least = sample(temp, 1, 0.9)
        local off, none, zero = sample(temp, 1, 1)
        check(normal > worn and worn > partial and partial > bad and off == 0, "pump limits mist at " .. temp)
        check(full > light and light > faint and faint > weak and weak > none and none == 0, "leading puff fades with fuel")
        check(maxExtra > fewer and fewer > least and least > zero and zero == 0, "pump limits the firing train")
        local _, combined = sample(temp, 0, 0.5)
        near(combined, faint, 1e-8, "one pump never incurs two smoke penalties")
        local _, test = sample(temp, 1, nil, true)
        check(test < full and test > weak, "pump preview works with a healthy installed pump")
    end
end

-- A failed engine may still turn over. Use the actual stopping contributions
-- to distinguish loss of compression from loss of fuel or injection control.
do
    local subject = warmVehicle(true)
    local spec = subject.spec_AdvancedDamageSystem
    subject.running, spec.rawEngineTemperature = false, 85
    spec.observedStarter = {id="ENGINE_FAILURE"}
    spec.activeBreakdowns.CYLINDER_PISTON_CRANKTRAIN_FAILURE =
        {breakdownProgress=1, componentId="cylinderPistonCranktrain"}
    V.invalidateResolvedEffects(subject)
    handler.apply(subject)
    local before = births
    drive(subject, 3000, 20)
    check(births > before, "compression loss alone still permits fuel mist")
    local warmCount = births - before
    local layer = spec.exhaustSmoke
    local pale = layer.active[#layer.active].puff.red
    check(pale > cfg.COLOR[1] and pale < P.getProfile("white").COLOR[1], "warm compression loss gives light gray mist")
    spec.rawEngineTemperature = -25
    before = births
    drive(subject, 3000, 20)
    check(births - before > warmCount and layer.active[#layer.active].puff.red == P.getProfile("white").COLOR[1],
        "cold compression loss gives dense white mist without any firing clock")
    check(not layer.crankMist.leading and layer.crankMist.pressure == 0, "unburnt fuel invents no strokes")
    for _, id in ipairs({"HIGH_PRESSURE_FUEL_PUMP_FAILURE", "INJECTOR_SET_FAILURE",
        "ENGINE_CONTROL_UNIT_FAILURE", "FUEL_FILTER_CLOGGING", "FUEL_LINE_AIR_LEAK"}) do
        spec.activeBreakdowns[id] = {breakdownProgress=1}
        V.invalidateResolvedEffects(subject)
        local failure = V.resolveEffect(subject, "ENGINE_FAILURE")
        check(#failure.contributions == 2, id .. " also prevents starting")
        for _, temp in ipairs({-25, 85}) do
            spec.rawEngineTemperature = temp
            drive(subject, 100, 20)
            before = births
            drive(subject, 3000, 20)
            check(births == before, id .. " suppresses mist even with compression loss at " .. temp)
        end
        spec.activeBreakdowns[id] = nil
    end
    P.release(subject)
end

-- The base preset is derived presentation, not a saved debug effect or a
-- severity floor. It must match the selected console preset exactly.
local function checkBaseline(subject, message)
    local resolved = V.resolveEffect(subject, name)
    check(resolved ~= nil and resolved.sources[1].kind == "baseline", message .. " resolves the base source")
    near(resolved.value, 0.18, 0, message .. " intensity")
    near(resolved.metadata.lifespan, 1, 0, message .. " lifespan")
    near(resolved.metadata.color, 0.4, 0, message .. " soot-grey color share")
    near(resolved.metadata.load, 0.75, 0, message .. " load darkening")
    check(resolved.metadata.profile == 1, message .. " dark profile")
    check(resolved.metadata.size == nil and resolved.metadata.rate == nil, message .. " amount comes from intensity")
end
do
    local subject = warmVehicle(true)
    subject.running = false
    subject.spec_AdvancedDamageSystem.rawEngineTemperature = 80
    checkBaseline(subject, "healthy warm engine")
    local previousLoads = loads
    V.reconcileEffectLifecycle(subject)
    drive(subject, 200, 10)
    check(loads == previousLoads, "stopped base exhaust allocates no renderer slots")
    subject.running = true
    local beforeBirths = births
    drive(subject, 1000, 10)
    local baseState = subject.spec_AdvancedDamageSystem.exhaustSmoke
    check(#baseState.active > 0 and baseState.stockSuppressed and not nodes[30].visible,
        "a healthy diesel replaces native exhaust without a breakdown or debug command")
    near(births - beforeBirths, cfg.IDLE_RATE * 0.52, 2, "base intensity 0.18 sets the idle puff count")
    near(baseState.lifespanMs, 1000, 0, "base puffs live one second")
    near(baseState.size, 0.926, 1e-9, "base intensity sets the puff size")
    local idleRed = cfg.STOCK_COLOR[1] + (cfg.COLOR[1] - cfg.STOCK_COLOR[1]) * 0.4
    near(baseState.color[1], idleRed, 1e-9, "base smoke is soot-grey at idle")
    near(baseState.active[#baseState.active].puff.red, idleRed, 1e-9, "idle base puffs are born soot-grey")
    -- Load darkening: full pedal after a sharp rise darkens only new puffs.
    local idlePuff = baseState.active[#baseState.active].puff
    subject.spec_motorized.motor.lastAcceleratorPedal = 1
    drive(subject, 100, 10)
    local loadedPuff = baseState.active[#baseState.active].puff
    check(loadedPuff.red < idleRed and baseState.visualBurst > 0, "a sharp pedal rise darkens new base puffs")
    check(idlePuff.red == idleRed, "load darkening never recolors existing puffs")
    -- Darkening moves the idle color toward soot by load * pedal signal:
    -- at most share 0.85 with a fresh impulse, 0.67 at steady full load.
    local function redAt(share) return cfg.STOCK_COLOR[1] + (cfg.COLOR[1] - cfg.STOCK_COLOR[1]) * share end
    check(loadedPuff.red >= redAt(0.85) - 1e-9, "load darkening stays within the configured share")
    drive(subject, 3000, 10)
    near(baseState.active[#baseState.active].puff.red, redAt(0.67), 0.002,
        "steady full load keeps a moderately darker grey after the impulse fades")
    subject.spec_motorized.motor.lastAcceleratorPedal = 0
    drive(subject, 3000, 10)
    check(next(subject.spec_AdvancedDamageSystem.debugEffects) == nil
        and next(subject.spec_AdvancedDamageSystem.activeBreakdowns) == nil,
        "normal exhaust creates no persistent condition or debug state")
    local savedLifespan, savedSize, savedRate = cfg.LIFESPAN, cfg.SIZE, cfg.RATE
    cfg.LIFESPAN, cfg.SIZE, cfg.RATE = 6, 2, 2
    V.invalidateResolvedEffects(subject)
    checkBaseline(subject, "legacy smoke settings")
    cfg.LIFESPAN, cfg.SIZE, cfg.RATE = savedLifespan, savedSize, savedRate
    check(V.setDebugEffect(subject, name, {value=0.1, color=0.5, lifespan=2, profile=2}),
        "a weaker explicit preset can replace the base")
    drive(subject, 100, 10)
    check(baseState.profile.NAME == "blue" and baseState.lifespanMs == 2000,
        "explicit smoke keeps its complete preset instead of inheriting base geometry")
    near(baseState.size, 0.87, 1e-9, "explicit amount sets the size without player settings")
    near(baseState.rate, 0.4, 1e-9, "explicit amount sets the rate without player settings")
    local blue = cfg.PROFILES[2].COLOR
    for i = 1, 3 do
        near(baseState.color[i], (cfg.STOCK_COLOR[i] + blue[i]) * 0.5, 1e-9, "color share blends stock and profile color")
    end
    V.setDebugEffect(subject, name, {value=0.1, color=1, lifespan=2})
    drive(subject, 100, 10)
    for i = 1, 3 do near(baseState.color[i], cfg.COLOR[i], 1e-9, "full dark color share is the maximally black smoke") end
    V.setDebugEffect(subject, name, {value=0.1})
    drive(subject, 100, 10)
    near(baseState.lifespanMs, cfg.PRESET_LIFESPAN * 1000, 0, "explicit preset without lifespan uses the preset default")
    near(V.resolveEffect(subject, name).value, 0.1, 0, "the base is not a minimum intensity")
    V.removeDebugEffect(subject, name)
    drive(subject, 100, 10)
    checkBaseline(subject, "removing a debug preset")
    check(subject.spec_AdvancedDamageSystem.exhaustSmoke == baseState and baseState.stockSuppressed,
        "returning to the base reuses the pool and keeps native smoke hidden")
    subject.running = false
    beforeBirths = births
    drive(subject, 2200, 100)
    check(births == beforeBirths and #baseState.active == 0 and not baseState.stockSuppressed,
        "stopping the engine stops base emission and lets existing puffs expire")
    P.release(subject)

    subject = warmVehicle(true)
    subject.isServer = false
    V.reconcileEffectLifecycle(subject)
    drive(subject, 200, 10)
    checkBaseline(subject, "healthy connected client")
    check(#subject.spec_AdvancedDamageSystem.exhaustSmoke.active > 0,
        "a client derives base exhaust without waiting for a breakdown packet")
    P.release(subject)

    subject = warmVehicle(false)
    V.reconcileEffectLifecycle(subject)
    checkBaseline(subject, "healthy dedicated server")
    check(subject.spec_AdvancedDamageSystem.exhaustSmoke == nil,
        "base exhaust creates no dedicated-server renderers")
    subject.excluded = true
    check(V.resolveEffect(subject, name) == nil, "excluded vehicles receive no base effect")
    check(loads == releases, "base lifecycle releases every renderer resource")
end

-- Warm-up smoke follows engine and air temperature on the server.
local testAirTemperature = 15
ADS_Thermal = {getEnvironmentTemperature = function() return testAirTemperature end}
local function warmupValue(engine, air)
    local warmup = ADS_Config.RUNTIME_STATES.ENGINE_WARMUP
    local frost = math.clamp((warmup.AIR_WARM_TEMPERATURE - air)
        / (warmup.AIR_WARM_TEMPERATURE - warmup.AIR_COLD_TEMPERATURE), 0, 1)
    local endTemperature = warmup.END_TEMPERATURE + (warmup.FROST_END_TEMPERATURE - warmup.END_TEMPERATURE) * frost
    local coldness = math.clamp((endTemperature - engine) / (endTemperature - warmup.FULL_EFFECT_TEMPERATURE), 0, 1)
    local progress = coldness * (warmup.WARM_AIR_SHARE + (1 - warmup.WARM_AIR_SHARE) * frost)
    if progress <= 0 then return nil end
    return warmup.EXHAUST.INTENSITY.min + (warmup.EXHAUST.INTENSITY.max - warmup.EXHAUST.INTENSITY.min) * progress
end
v = warmVehicle(true)
v.running = false
v.spec_AdvancedDamageSystem.rawEngineTemperature = 0
local beforeWarmupLoads = loads
V.syncRuntimeStates(v, 100)
check(V.hasBreakdown(v, "ENGINE_WARMUP"), "cold engine acquires the general warm-up state")
near(V.resolveEffect(v, automaticName).value, warmupValue(0, 15), 1e-9, "a frozen engine in mild air gives medium white smoke")
drive(v, 200, 10)
check(loads == beforeWarmupLoads, "parked warm-up state allocates no native particles")
v.running = true
drive(v, 200, 10)
local warmState = v.spec_AdvancedDamageSystem.exhaustSmoke
check(#warmState.active > 0 and warmState.profile.NAME == "white", "running cold engine emits white smoke automatically")
local firstWarmPuff = warmState.active[1].puff
local birthOpacity = firstWarmPuff.opacity
v.spec_AdvancedDamageSystem.rawEngineTemperature = 25
V.syncRuntimeStates(v, 100)
near(V.resolveEffect(v, automaticName).value, warmupValue(25, 15), 1e-9, "halfway temperature interpolates toward the minimum smoke intensity")
drive(v, 100, 10)
near(firstWarmPuff.opacity, birthOpacity, 0, "warming never changes already emitted smoke")
v.spec_AdvancedDamageSystem.rawEngineTemperature = 37
V.syncRuntimeStates(v, 100)
near(V.resolveEffect(v, automaticName).value, warmupValue(37, 15), 1e-9, "temperature maps to a continuous effect")
v.spec_AdvancedDamageSystem.rawEngineTemperature = 37.1
V.syncRuntimeStates(v, 100)
near(V.resolveEffect(v, automaticName).value, warmupValue(37.1, 15), 1e-9, "small temperature changes invalidate the resolved cache")
v.spec_AdvancedDamageSystem.rawEngineTemperature = 53
V.syncRuntimeStates(v, 100)
check(not V.hasBreakdown(v, "ENGINE_WARMUP"), "warm-up state disappears above its end temperature")
check(not warmState.draining and #warmState.active > 0, "finishing warm-up retains the base renderer and old puffs")
checkBaseline(v, "finished warm-up")
local birthsAfterWarmup = births
drive(v, 200, 10)
check(births > birthsAfterWarmup and not nodes[30].visible, "warm engine emits base smoke instead of restoring native exhaust")
drive(v, 4000, 100)
check(v.spec_AdvancedDamageSystem.exhaustSmoke == warmState and warmState.lifespanMs == 1000,
    "warm engine keeps the same pool with base puff lifetime")

for _, air in ipairs({30, 15, 0, -15, -30}) do
    testAirTemperature = air
    for _, engine in ipairs({-15, 0, 10, 25, 49, 55, 65, 75, -99}) do
        v.spec_AdvancedDamageSystem.rawEngineTemperature = engine
        V.syncRuntimeStates(v, 100)
        local resolved = V.resolveEffect(v, automaticName)
        local expected = engine ~= -99 and warmupValue(engine, air) or nil
        near(resolved ~= nil and resolved.value or 0, expected or 0.18, 1e-9,
            "warm-up boundary at engine " .. engine .. " and air " .. air)
        if resolved ~= nil then
            check(resolved.metadata.profile == (expected ~= nil and 3 or 1),
                "warm-up smoke is white and the warm base is soot-grey")
        end
    end
end
check(warmupValue(0, -15) > warmupValue(0, 15) and warmupValue(0, 15) > warmupValue(0, 30),
    "colder air makes warm-up smoke denser")
check(warmupValue(60, -15) ~= nil and warmupValue(60, 15) == nil, "frost keeps white exhaust visible longer")
testAirTemperature = 15
check((v.dirtyCalls or 0) > 0, "authoritative warm-up changes mark synchronized state dirty")
v.electric = true
v.spec_AdvancedDamageSystem.rawEngineTemperature = 0
V.syncRuntimeStates(v, 100)
check(not V.hasBreakdown(v, "ENGINE_WARMUP"), "electric vehicles do not acquire combustion warm-up")
v.electric = false
V.syncRuntimeStates(v, 100)
v.excluded = true
V.syncRuntimeStates(v, 100)
check(not V.hasBreakdown(v, "ENGINE_WARMUP") and v.spec_AdvancedDamageSystem.exhaustSmoke == nil,
    "excluding a vehicle removes automatic state and client resources")

v = warmVehicle(true)
v.spec_AdvancedDamageSystem.rawEngineTemperature = 0
V.syncRuntimeStates(v, 100)
drive(v, 200, 10)
warmState = v.spec_AdvancedDamageSystem.exhaustSmoke
V.setDebugEffect(v, name, {value=0.8, lifespan=3.5, size=1.5, rate=1, profile=1})
drive(v, 100, 10)
check(V.hasBreakdown(v, "ENGINE_WARMUP") and warmState.profile.NAME == "dark", "stronger debug contribution wins without deleting the physical state")
V.removeDebugEffect(v, name)
drive(v, 100, 10)
check(v.spec_AdvancedDamageSystem.exhaustSmoke == warmState and warmState.profile.NAME == "white" and not warmState.draining,
    "removing the trial returns to automatic white smoke using the same pool")
V.setDebugEffect(v, name, {value=1, lifespan=3.5, size=1.2, rate=1, profile=2})
v.spec_AdvancedDamageSystem.rawEngineTemperature = 53
V.syncRuntimeStates(v, 100)
drive(v, 100, 10)
check(v.spec_AdvancedDamageSystem.exhaustSmoke == warmState and warmState.profile.NAME == "blue" and not warmState.draining,
    "finishing warm-up does not interrupt a manual trial")
V.removeDebugEffect(v, name)
drive(v, 4000, 100)
checkBaseline(v, "removing the final contributor")
check(v.spec_AdvancedDamageSystem.exhaustSmoke == warmState and warmState.stockSuppressed,
    "removing the final contributor returns to the base without restoring native smoke")
P.release(v)

v = warmVehicle(false)
v.spec_AdvancedDamageSystem.rawEngineTemperature = 25
V.syncRuntimeStates(v, 100)
check(V.hasBreakdown(v, "ENGINE_WARMUP") and v.spec_AdvancedDamageSystem.exhaustSmoke == nil,
    "dedicated server calculates warm-up without simulating smoke")
V.saveState(v, xml, "vehicle")
restored = warmVehicle(false)
V.loadState(restored, xml, "vehicle")
near(V.resolveEffect(restored, automaticName).value, warmupValue(25, 15), 0.0001, "warm-up progress survives the existing save format")
V.writeStream(v, 1)
local remote = warmVehicle(true)
remote.isServer = false
V.readStream(remote, 1)
-- The specialization reconciles presentation after its initial module stream.
V.reconcileEffectLifecycle(remote)
near(V.resolveEffect(remote, automaticName).value, warmupValue(25, 15), 0.0001, "warm-up progress survives existing network serialization")
check(remote.spec_AdvancedDamageSystem.exhaustSmoke ~= nil, "receiving synchronized state installs client presentation")
V.syncRuntimeStates(remote, 100)
check(V.hasBreakdown(remote, "ENGINE_WARMUP"), "client does not overwrite authoritative progress from local temperature")
local streamBoolean
function streamReadBool() return streamBoolean end
function bitAND(a, b) return a == b and a or 0 end
-- The real update stream uses its boolean dirty marker before the same payload.
function streamWriteBool(_, value) streamBoolean = value; return value end
v.spec_AdvancedDamageSystem.rawEngineTemperature = 37.1
V.syncRuntimeStates(v, 100)
V.writeUpdateStream(v, 1, 1)
V.readUpdateStream(remote, 1)
near(V.resolveEffect(remote, automaticName).value, warmupValue(37.1, 15), 0.0001, "severity-only network updates preserve continuous intensity")
drive(remote, 200, 10)
check(#remote.spec_AdvancedDamageSystem.exhaustSmoke.active > 0, "client renders smoke after a severity-only update")
V.initializeState(remote)
check(remote.spec_AdvancedDamageSystem.exhaustSmoke == nil, "vehicle reinitialization releases automatic visual resources")

-- Motorized loads its native exhaust asynchronously, after ADS onPostLoad can
-- already restore an active effect. Replay that order with actual serializers.
for _, source in ipairs({"baseline", "manual", "ENGINE_WARMUP", "CYLINDER_PISTON_CRANKTRAIN_FAILURE", "CYLINDER_HEAD_VALVE_TRAIN_FAILURE", "TURBOCHARGER_FAILURE", "INJECTOR_SET_FAILURE"}) do
    for _, initial in ipairs({"missing", "empty", "pendingNode"}) do
        local savedVehicle = warmVehicle(false)
        if source == "manual" then
            V.setDebugEffect(savedVehicle, name, {value=0.5, lifespan=3.5, size=1.5, rate=1, profile=2})
        elseif source ~= "baseline" then
            savedVehicle.spec_AdvancedDamageSystem.activeBreakdowns[source] = {breakdownProgress=0.5}
        end
        V.saveState(savedVehicle, xml, "vehicle")
        if initial == "pendingNode" then V.writeStream(savedVehicle, 1) end
        local loaded = warmVehicle(true)
        loaded.getMotor = function(self) return self.spec_motorized.motor end
        local outlets = loaded.spec_motorized.exhaustEffects
        if initial == "missing" then
            loaded.spec_motorized.exhaustEffects = nil
        elseif initial == "pendingNode" then
            loaded.spec_motorized.exhaustEffects = {{node=0}}
        else
            loaded.spec_motorized.exhaustEffects = {}
        end
        loaded.running = false
        if initial == "pendingNode" then
            loaded.isServer = false
            V.readStream(loaded, 1)
        else
            V.loadState(loaded, xml, "vehicle")
        end
        V.reconcileEffectLifecycle(loaded)
        local beforeLoads, beforeBirths = loads, births
        drive(loaded, 200, 10)
        check(loads == beforeLoads and births == beforeBirths, "loading waits for exhaust without allocating native sprites")
        loaded.running = true
        drive(loaded, 200, 10)
        check(births == beforeBirths and nodes[30].visible, "running without a ready outlet preserves stock visibility")
        loaded.spec_motorized.exhaustEffects = outlets
        drive(loaded, 300, 10)
        local resumed = loaded.spec_AdvancedDamageSystem.exhaustSmoke
        check(resumed ~= nil and #resumed.outlets == 1 and #resumed.active > 0 and births > beforeBirths,
            source .. " resumes after delayed " .. initial .. " exhaust initialization")
        check(not nodes[30].visible, "resumed effect owns stock exhaust visibility")
        local expectedProfile = source == "baseline" and "dark"
            or (source == "ENGINE_WARMUP" or source == "INJECTOR_SET_FAILURE") and "white" or "blue"
        check(resumed.profile.NAME == expectedProfile, "save restoration preserves the selected smoke profile")
        drive(loaded, 300, 10)
        check(#resumed.outlets == 1, "retrying cannot duplicate exhaust outlets")
        P.release(loaded)
    end
end
V.RUNTIME_STATE_DEFINITIONS = allRuntimeStates
check(loads == releases, "automatic and manual lifecycles release all renderer resources")

-- Failure smoke follows its configured preset without wear. With a worn
-- component the resolved effect still reports the strongest source; the
-- renderer blends them. Failure peaks remain stronger than wear peaks.
dofile("scripts/core/ADS_Components.lua")
for _, failure in ipairs({
    {id="CYLINDER_PISTON_CRANKTRAIN_FAILURE", component="cylinderPistonCranktrain", profile=2},
    {id="CYLINDER_HEAD_VALVE_TRAIN_FAILURE", component="cylinderHeadValveTrain", profile=2},
    {id="TURBOCHARGER_FAILURE", component="turbocharger", profile=2},
    {id="INJECTOR_SET_FAILURE", component="injectorSet", profile=3}
}) do
    local preset = ADS_Config.BREAKDOWNS[failure.id].EXHAUST
    failure.minimum, failure.maximum = preset.INTENSITY.min, preset.INTENSITY.max
    check(preset.PROFILE == failure.profile, failure.id .. " keeps its agreed smoke color")
    local subject = warmVehicle(false)
    local spec = subject.spec_AdvancedDamageSystem
    spec.components = {[failure.component] = {resource=0}}
    V.invalidateResolvedEffects(subject)
    local wear = V.resolveEffect(subject, name)
    check(wear ~= nil and wear.value < failure.maximum, "failure peak exceeds maximum wear smoke")
    for _, progress in ipairs({0, 0.1, 0.5, 0.9, 1}) do
        spec.components[failure.component].resource = 1
        spec.activeBreakdowns[failure.id] = {breakdownProgress=progress, componentId=failure.component}
        V.invalidateResolvedEffects(subject)
        local resolved = V.resolveEffect(subject, name)
        local strength = failure.minimum + (failure.maximum - failure.minimum) * progress
        near(resolved.value, strength, 1e-9, failure.id .. " starts at its minimum and scales continuously")
        check(resolved.metadata.profile == failure.profile, "failure without wear keeps its smoke color")
        near(resolved.metadata.color, preset.COLOR.min + (preset.COLOR.max - preset.COLOR.min) * progress, 1e-9,
            "failure color share grows with progress")
        near(resolved.metadata.lifespan, preset.LIFESPAN.min + (preset.LIFESPAN.max - preset.LIFESPAN.min) * progress,
            1e-9, "failure lifespan grows with progress")
        check(resolved.metadata.size == nil and resolved.metadata.rate == nil, "amount comes from intensity only")
        spec.components[failure.component].resource = 0
        V.invalidateResolvedEffects(subject)
        resolved = V.resolveEffect(subject, name)
        near(resolved.value, math.max(strength, wear.value), 1e-9, "simultaneous wear combines by maximum without addition")
        local failureWins = strength >= wear.value
        check(resolved.metadata.profile == (failureWins and failure.profile or wear.metadata.profile),
            "the strongest contribution selects the resulting smoke color")
        local winner = resolved.contributions[resolved.winnerContributionIndex]
        check(winner.source.kind == (failureWins and "breakdown" or "wear"),
            "the winner follows maximum intensity rather than a special failure priority")
    end
    V.saveState(subject, xml, "vehicle")
    local loaded = warmVehicle(false)
    loaded.spec_AdvancedDamageSystem.components = spec.components
    V.loadState(loaded, xml, "vehicle")
    local resolved = V.resolveEffect(loaded, name)
    near(resolved.value, failure.maximum, 1e-9, "failure smoke survives save restoration")
    check(resolved.metadata.profile == failure.profile, "saved failure keeps its smoke color")
    V.writeStream(subject, 1)
    local receiver = warmVehicle(false)
    receiver.isServer = false
    receiver.spec_AdvancedDamageSystem.components = spec.components
    V.readStream(receiver, 1)
    resolved = V.resolveEffect(receiver, name)
    near(resolved.value, failure.maximum, 1e-9, "failure smoke survives network restoration")
    check(resolved.metadata.profile == failure.profile, "networked failure keeps its smoke color")
    spec.activeBreakdowns = {}
    V.invalidateResolvedEffects(subject)
    near(V.resolveEffect(subject, name).value, wear.value, 1e-9, "removing a failure returns to wear-only intensity")
end

-- Use actual baseline, wear and breakdown contributions. Compare the jet
-- itself, including warm load darkening which must not bypass the filter.
do
    local function catch(options)
        local subject = warmVehicle(true)
        local spec = subject.spec_AdvancedDamageSystem
        subject.motorState, subject.running = MotorState.OFF, false
        subject.getMotorState = function(self) return self.motorState end
        ADS_VehicleProfile.refreshCatalog(subject)
        if options.kind then spec.adsVehicleCapabilities = {resolvedVehicleType=options.kind} end
        spec.vehicleProfile.electronicEngineControl = not options.mechanical
        spec.vehicleProfile.catalogValues["engine.dieselParticulateFilter"] = options.dpf
        spec.engineAirSupplyLevel = options.supply
        spec.starterTest = options.test
        spec.components = {injectorSet = {resource = options.resource or 1}}
        if options.failure then
            spec.activeBreakdowns.INJECTOR_SET_FAILURE = {breakdownProgress=options.failure, componentId="injectorSet"}
        end
        if options.restricted then spec.activeBreakdowns.INSUFFICIENT_AIR_SUPPLY = {breakdownProgress=1} end
        V.invalidateResolvedEffects(subject)
        handler.apply(subject)
        if options.retry then
            subject.isServer = false
            if options.retry == "early" then P.receiveStarterSoot(subject, options.ms) end
        else
            spec.pendingCrankMs = options.ms
        end
        if options.runUp then
            spec.physicalStarterReleased, spec.starterReleaseMs = true, g_time
            P.receiveStarterSoot(subject, options.ms, true)
            local started = g_time
            local before = births
            drive(subject, 100, 10)
            local smoke = spec.exhaustSmoke
            check(subject.motorState == MotorState.OFF and smoke.startupBurstAtMs == started,
                "physical catch starts before the game enters STARTING")
            if options.dpf then
                check(not smoke.visualSoot and births == before, "no early soot through a DPF")
            else
                check(smoke.visualSoot and smoke.visualSoot > 0 and births > before, "emit dark puffs during run-up")
            end
            P.receiveStarterSoot(subject, options.ms, true)
            check(smoke.startupBurstAtMs == started, "duplicate release cannot refresh the puff")
            if options.cancel then
                spec.physicalStarterReleased, spec.starterReleaseMs = nil, nil
                local count = births
                drive(subject, 100, 10)
                check(not smoke.startupBurstAtMs and not smoke.visualSoot and births == count, "a stall cancels further soot")
                P.release(subject)
                return
            end
            if options.slow then drive(subject, 1300, 10) end
        end
        setMotorState(subject, MotorState.STARTING)
        if options.runUp then
            if options.slow then
                drive(subject, 100, 10)
                check(not spec.exhaustSmoke.startupBurstAtMs and not spec.exhaustSmoke.visualSoot,
                    "an expired physical puff must not replay at STARTING")
                P.release(subject)
                return
            end
            check(spec.exhaustSmoke.startupBurstAtMs == spec.starterReleaseMs,
                "the original catch clock survives transition to STARTING")
        end
        if options.retry == "late" then
            local at = spec.exhaustSmoke.startupBurstAtMs
            drive(subject, 100, 10)
            P.receiveStarterSoot(subject, options.ms)
            check(at == spec.exhaustSmoke.startupBurstAtMs, "late retry cue cannot reschedule the burst")
        end
        check(not spec.pendingCrankMs, "no duration left for another start")
        -- A DPF has no early births. Give its normal idle stream a full
        -- sampling window after native STARTING, just as on direct starts.
        drive(subject, math.max(150, spec.exhaustSmoke.startupBurstAtMs - g_time + 150), 10)
        local layer = spec.exhaustSmoke
        local puff = layer.active[#layer.active].puff
        check(layer.clockMs - puff.bornMs < g_time - layer.startupBurstAtMs, "sample an actual catch puff")
        local soot = layer.visualSoot or 0
        if soot == 0 then
            check(layer.visualSoot == nil and layer.visualThrottle == 0 and layer.visualDemand == 0,
                "clean starts have no synthetic throttle, tint or jet")
            near(puff.red, layer.color[1], 1e-9, "retain normal running color")
        end
        P.release(subject)
        return soot, puff.red, puff.opacity, puff.startSize, layer.visualDemand
    end
    local mechanical, black, thick, small, quickJet = catch({mechanical=true})
    check(catch({mechanical=true, runUp=true, ms=20000}) > mechanical, "run-up retains cranking soot")
    catch({mechanical=true, runUp=true, ms=20000, slow=true})
    catch({mechanical=true, runUp=true, ms=20000, cancel=true})
    catch({dpf=true, runUp=true, ms=20000})
    local peak = cfg.OPACITY * (1 + cfg.THROTTLE_OPACITY_GAIN)
    near(thick, peak * (1 + cfg.STARTUP_SOOT.OPACITY_GAIN * mechanical), 1e-9, "unchanged quick catch")
    local shortSoot, _, shortPeak = catch({mechanical=true, ms=3000, supply=0, failure=1})
    near(shortPeak, peak * (1 + cfg.STARTUP_SOOT.OPACITY_GAIN * shortSoot), 1e-9, "no duration boost from faults")
    local ecu, gray, thin = catch({})
    local filtered, pale, faint = catch({dpf=true})
    check(black < gray and gray < pale and thick > thin and thin > faint, "real warm jet follows injection and DPF")
    check(filtered == 0 and ecu < 0.1 and mechanical < 0.25, "ordinary starts give only a light puff without DPF")
    local medium = catch({mechanical=true, ms=6000})
    for _, timing in ipairs({"early", "late"}) do
        near(catch({mechanical=true, retry=timing, ms=6000}), medium, 1e-9, "native retry cue " .. timing)
    end
    local long, dark, dense, large, longJet = catch({mechanical=true, ms=22000})
    check(mechanical < medium and medium < long and long > 1.7 and dark < black, "duration drives saturation")
    check(dense >= 0.45 and dense <= 0.5 and large > small and longJet > quickJet, "dense mechanical catch")
    local midSoot, _, midPeak = catch({mechanical=true, ms=10000})
    check(midPeak > peak * (1 + cfg.STARTUP_SOOT.OPACITY_GAIN * midSoot)
        and midPeak < peak * (1 + cfg.STARTUP_SOOT.LONG_OPACITY_GAIN * midSoot), "gradual boost")
    local _, _, retryPeak = catch({mechanical=true, ms=22000, retry="late"})
    near(retryPeak, dense, 1e-9, "retry duration controls density on clients")
    check(catch({mechanical=true, ms=120000}) <= cfg.STARTUP_SOOT.LONG, "long attempt stays bounded")
    local dpfSoot, _, dpfPeak = catch({ms=22000, dpf=true, supply=0, failure=1})
    check(dpfSoot == 0, "filter suppresses the difficult catch")
    near(dpfPeak, cfg.OPACITY, 1e-9, "no extra opacity through the DPF")
    do
        local car, _, carPeak = catch({kind="car", ms=22000})
        local truck, _, truckPeak = catch({kind="truck", ms=22000})
        local classic, _, classicPeak = catch({kind="truck", mechanical=true, ms=22000})
        local tractor, _, tractorPeak = catch({ms=22000})
        check(0 < car and car < truck and truck < tractor and tractor < classic and classic < long, "long start tint by class")
        check(faint < carPeak and carPeak < truckPeak and truckPeak < tractorPeak
            and tractorPeak < classicPeak and classicPeak < dense, "long start opacity by class")
        check(catch({kind="car"}) == 0 and catch({kind="carFillable", ms=3000}) == 0, "clean quick car starts")
        check(catch({kind="truck"}) < ecu and catch({kind="truck",mechanical=true}) < mechanical, "quick truck starts")
        check(catch({kind="car", failure=1}) > car and catch({kind="truck",supply=0}) > truck, "road faults still matter")
        near(catch({kind="car", retry="late", ms=22000}), car, 1e-9, "retained cranking on a road diesel")
        check(catch({kind="truck",mechanical=true,ms=22000,dpf=true}) == 0, "DPF overrides vehicle class")
    end
    local wear, fault = catch({resource=0.1}), catch({failure=1})
    check(ecu < wear and wear < fault, "injector wear and failure intensify catch")
    near(catch({failure=1, resource=0}), fault, 1e-9, "no double counting injector wear and failure")
    local intake = catch({supply=0})
    check(ecu < intake, "blocked intake matters before the runtime state ramps up")
    near(catch({supply=0, restricted=true}), intake, 1e-9, "same restriction counted once")
    local mixed = catch({supply=0, failure=1})
    check(mixed > fault and mixed > intake, "fuel and air problems combine")
    check(catch({supply=0, failure=1, dpf=true}) == 0, "filter overrides injector and intake faults")
    near(catch({mechanical=true, test={exhaust="ecu", injector=true, intake=true}}), mixed, 1e-9,
        "console test uses the same soot model")
    near(catch({test={exhaust="dpf"}}), filtered, 1e-9, "console DPF preview")
    near(catch({dpf=true, test={exhaust="mechanical"}}), mechanical, 1e-9, "console mechanical preview")
end

-- Renderer blending: a weak failure tints the permanent base layer, a strong
-- one dominates it, and the amount follows the strongest source.
do
    local failure = ADS_Config.BREAKDOWNS.CYLINDER_PISTON_CRANKTRAIN_FAILURE.EXHAUST
    local base = cfg.BASELINE
    local function layerRed(profile, share)
        local full = cfg.PROFILES[profile].COLOR or cfg.COLOR
        return cfg.STOCK_COLOR[1] + (full[1] - cfg.STOCK_COLOR[1]) * share
    end
    local baseRed = layerRed(base.PROFILE, base.COLOR)
    local previousI18n = g_i18n
    g_i18n = {getText = function(_, key) return key end}
    local previousShare
    for _, progress in ipairs({0, 0.5, 1}) do
        local subject = warmVehicle(true)
        subject.spec_AdvancedDamageSystem.activeBreakdowns.CYLINDER_PISTON_CRANKTRAIN_FAILURE =
            {breakdownProgress=progress, componentId="cylinderPistonCranktrain"}
        V.invalidateResolvedEffects(subject)
        V.reconcileEffectLifecycle(subject)
        drive(subject, 200, 10)
        local state = subject.spec_AdvancedDamageSystem.exhaustSmoke
        local value = failure.INTENSITY.min + (failure.INTENSITY.max - failure.INTENSITY.min) * progress
        local share = failure.COLOR.min + (failure.COLOR.max - failure.COLOR.min) * progress
        local failureWeight, baseWeight = value ^ cfg.COLOR_MIX_EXPONENT, base.INTENSITY ^ cfg.COLOR_MIX_EXPONENT
        local expected = (failureWeight * layerRed(failure.PROFILE, share) + baseWeight * baseRed)
            / (failureWeight + baseWeight)
        near(state.color[1], expected, 1e-9, "failure smoke blends with the base layer by intensity")
        local failureShare = failureWeight / (failureWeight + baseWeight)
        check(previousShare == nil or failureShare > previousShare, "a growing failure takes over the plume gradually")
        previousShare = failureShare
        near(state.size, (function()
            local v = math.max(value, base.INTENSITY)
            if v <= 0.5 then return 0.8 + 0.35 * v / 0.5 end
            return 1.15 + (v - 0.5) * 0.7
        end)(), 1e-9, "the amount follows the strongest source")
        P.release(subject)
    end
    check(previousShare > 0.9, "a fully developed failure dominates the base exhaust")
    g_i18n = previousI18n
end
-- The portable generator has no native motor or vehicle smoke specialization.
do
    local engine, spec = {rootNode = 20}, {}
    local preset = ADS_Config.DIESEL_GENERATOR.EXHAUST
    local layer, before, previousCamera = nil, loads - releases, g_cameraManager
    local oldEnabled, oldPosition = cfg.ENABLED, nodes[20].position
    cfg.ENABLED = true
    g_cameraManager = {getActiveCamera = function() return 1 end}
    local function step(demand, dt)
        layer = P.updateAuxiliaryExhaust(engine, spec, layer, 10, preset, dt or 20, demand)
    end
    nodes[20].position = {0, 0, 0}
    for _ = 1, 100 do step(0) end
    local idle = #layer.active
    for _ = 1, 100 do step(preset.RATED_DEMAND) end
    check(idle > 0 and #layer.active > idle and #layer.slots <= preset.POOL_LIMIT,
        "DG7500 demand increases emission within its own pool")
    step(nil)
    check(layer and #layer.active > 0, "last puffs drift after shutdown")
    step(nil, 4000)
    check(layer == nil and loads - releases == before, "shutdown frees auxiliary renderers")
    nodes[20].position = {10000, 0, 0}
    step(1, ADS_Config.SPECIALIZATION.PUFF_CULL_INTERVAL + 1)
    check(layer == nil and spec.puffsDistant, "no distant generator layer")
    nodes[20].position = {0, 0, 0}
    step(0, ADS_Config.SPECIALIZATION.PUFF_CULL_INTERVAL + 1)
    for _ = 1, 20 do step(0) end
    check(layer and #layer.active > 0, "returning to a running generator resumes exhaust")
    cfg.ENABLED = false
    step(1)
    check(layer == nil and loads - releases == before, "player smoke toggle releases generator puffs")
    cfg.ENABLED, nodes[20].position, g_cameraManager = oldEnabled, oldPosition, previousCamera
end
print(string.format("ADS_ExhaustPuffsTest: %d checks passed", checks))

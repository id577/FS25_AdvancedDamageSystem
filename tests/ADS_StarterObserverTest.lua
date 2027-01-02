-- Separate vehicle replicas exercise real button events, starter effects,
-- the initial stream, queued starter audio, cold firing and catch cues and the effect relay.
local function noop() end
math.clamp = function(x, lo, hi) return math.max(lo, math.min(hi, x)) end
Event = {new = function(mt) return setmetatable({}, mt) end}
Class = function(t) return {__index = t} end
InitEventClass, source, g_currentModDirectory = noop, noop, ""
streamWriteString = function(stream, value) stream.data = value end
streamReadString = function(stream) return stream.data end
streamWriteBool = function(stream, value) stream.dirty = value return value end
bitAND = function(a, b) return a == b and a or 0 end
ADS_Consumables = {registerMaintenanceState = noop}
ADS_VehicleState = {raiseDirty = noop}
g_currentMission = {time = 100, userManager = {getUserIdByConnection = function(_, c) return c.id end}}
g_farmManager = {getFarmByUserId = function() return {farmId = 10} end}
g_localPlayer = {userId = 11}
InputAction = {TOGGLE_MOTOR_STATE = "toggle"}
Motorized = {actionEventToggleMotorState = function(v) v:startMotor(false) end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")
dofile("scripts/core/ADS_Audio.lua")
dofile("scripts/core/ADS_DieselStart.lua")
dofile("scripts/core/ADS_VehiclePerformance.lua")
dofile("scripts/events/ADS_StartButtonEvent.lua")
dofile("scripts/events/ADS_EffectSyncEvent.lua")
local P, E = ADS_VehiclePerformance, ADS_EffectSyncEvent
Utils = {overwrittenFunction = function(original, wrapper)
    return function(event, ...) return wrapper(event, original, ...) end
end}
local hooks = {}
SpecializationUtil = {registerOverwrittenFunction = function(_, name, fn) hooks[name] = fn end}
MotorSetTurnedOnEvent = {run = function(event, connection)
    if event.turnedOn and event.vehicle:getIsSynchronized() then event.vehicle:startMotor(true) end
end}
P.registerOverwrittenFunctions({})
local runMotorEvent = MotorSetTurnedOnEvent.run
P.registerOverwrittenFunctions({})
assert(MotorSetTurnedOnEvent.run == runMotorEvent, "install the event hook once across vehicle types")
local hard, failed = "ENGINE_HARD_START_MODIFIER", "ENGINE_FAILURE"
local engagement = "STARTER_ENGAGEMENT_FAILURE_EFFECT"
AdvancedDamageSystem.flushInactiveSimulation = noop
local driver = {id = 11, getIsServer = function() return false end}
local passenger = {id = 22, getIsServer = driver.getIsServer}
local server = {getIsServer = function() return true end}
local requests, broadcasts = {}, {}
function server:sendEvent(event) requests[#requests + 1] = event end
g_client = {getServerConnection = function() return server end}
local host = {broadcastEvent = function(_, event, _, excluded, vehicle)
    assert(event.vehicle == vehicle)
    broadcasts[#broadcasts + 1] = {event = event, excluded = excluded}
end}
ADS_Factors = {recordEvent = function(v, id, n)
    assert(v.isServer and id == "starterAttempt" and n == 1)
    v.attempts = v.attempts + 1
end}
g_soundManager = {
    getIsSamplePlaying = function(_, sample) return sample.playing end,
    setSamplePitchOffset = function(_, sample, pitch)
        assert(not g_isDedicatedServer)
        sample.pitch = pitch
    end,
    playSample = function(_, sample, delay, after)
        assert(not g_isDedicatedServer)
        local v = sample.vehicle
        sample.playing = true
        local samples = v.spec_AdvancedDamageSystem.samples
        if sample == samples.starterCrankingStart then
            assert(sample.loops == 1 and not v.loop)
            v.runUps = v.runUps + 1
        elseif sample == samples.starterCranking then
            assert(sample.loops == 0, "long cranks must outlast the first audio sample")
            if after then
                assert(delay == 0 and after == samples.starterCrankingStart and after.playing)
                sample.playing, sample.queued = false, true
            end
            v.loop, v.loops = true, v.loops + 1
        elseif sample == samples.starterCoast then
            assert(v.loop and sample.loops == 1 and not samples.starterCrankingEnd.playing)
            v.coasts = v.coasts + 1
        elseif sample == samples.coldStartCatch then
            assert(samples.starterCrankingEnd.playing and samples.starterCrankingEnd.pitch == sample.pitch,
                "the firing roll follows the catch at the same playback speed")
            v.catchRolls = v.catchRolls + 1
        elseif sample == samples.dieselCatchStop then
            assert(sample.loops == 1)
            sample.starts = (sample.starts or 0) + 1
        elseif sample == samples.dieselIdleBridge then
            assert(sample.loops == 0 and not samples.starterCrankingEnd.playing)
            sample.starts = (sample.starts or 0) + 1
        elseif sample == samples.dieselRunUpRoll then
            assert(sample.loops == 1 and not samples.starterCrankingEnd.playing)
            sample.delay = delay
            v.runUpRolls = v.runUpRolls + 1
        elseif sample.variant then
            v.puffs[#v.puffs + 1] = {variant = sample.variant, pitch = sample.pitch, gain = sample.volumeScale}
        else
            v.catches = v.catches + 1
        end
    end,
    stopSample = function(_, sample)
        assert(not g_isDedicatedServer)
        sample.playing = false
        local v = sample.vehicle
        local samples = v.spec_AdvancedDamageSystem.samples
        if sample == samples.starterCranking then
            v.loop, sample.queued = false, false
        elseif sample == samples.starterCrankingStart then
            assert(not samples.starterCranking.queued, "release cancels queued loop first")
        end
    end
}
local resolveReal = P.resolveEffect
local sampleCrank = P.EffectRegistry[hard].handler.getCrankingDurationMs
P.EffectRegistry[hard].handler.getCrankingDurationMs = function(v)
    assert(v.isServer)
    v.rolls = v.rolls + 1
    return 300
end
P.resolveEffect = function(v, id)
    if v.spec_AdvancedDamageSystem.effectRuntime[id] then
        -- Use deterministic engagement outcomes while exercising the server's decision.
        return {id = id, value = id == engagement and (v.engagementChance or 0) or v.hardValue or 2, metadata = {starter = true},
            contributions = v.hardSources}
    end
end
local function machine(id, isServer, localDriver)
    local cab = {controllerUserId = 11, isControlled = true, isEntered = localDriver}
    local spec = {startButtonHeld = false, batteryTerminalVoltageV = 12.0, adsDirtyFlag_breakdowns = 1,
        samples = {starterCranking = {}, starterCrankingEnd = {}}}
    local v = {isServer = isServer, isClient = true, spec_enterable = cab, spec_AdvancedDamageSystem = spec,
        loops = 0, runUps = 0, catches = 0, starts = 0, attempts = 0, rolls = 0,
        getIsControlled = function() return cab.isControlled end,
        getIsSynchronized = function() return true end, getOwnerFarmId = function() return 10 end,
        getIsADSExcluded = function() return false end, getIsMotorStarted = function(self) return self.starts > 0 end}
    function v:startMotor(noEventSend, passed)
        P.startMotor(self, function(_, skipEvent)
            assert(self.isServer or skipEvent, "a replica must not send a native start request")
            self.skipStartEvent = skipEvent
            self.starts = self.starts + 1
        end, noEventSend, passed)
    end
    function v:getCanMotorRun() return true end
    P.initializeState(v)
    spec.vehicleProfile = {featureValues = {["engine.fuelType"] = "diesel"}}
    spec.samples.starterCrankingStart = {vehicle = v}
    spec.samples.starterCoast = {vehicle = v}
    v.coasts = 0
    spec.samples.coldStartCatch = {vehicle = v}
    spec.samples.dieselRunUpRoll = {vehicle = v}
    spec.samples.dieselIdleBridge = {vehicle = v}
    spec.samples.dieselCatchStop = {vehicle = v, duration = 1120}
    v.runUpRolls = 0
    v.catchRolls = 0
    spec.samples.starterCranking.vehicle, spec.samples.starterCrankingEnd.vehicle = v, v
    v.puffs = {}
    for i = 1, 2 do spec.samples["coldStartPuff" .. i] = {vehicle = v, variant = i} end
    if id then
        spec.effectRuntime[id] = {status = "IDLE", timer = 0}
        local handler = P.EffectRegistry[id].handler
        if id ~= engagement then handler.apply(v, nil, handler) end
    end
    return v, spec, spec.effectRuntime[id]
end
local function tick(v, dt)
    for _, fn in pairs(v.spec_AdvancedDamageSystem.activeFunctions) do fn(v, dt or 100) end
end
local function deliver(v, packet)
    local event = packet.event
    E.new(v, event.effectId, event.status, event.timer, event.extraInt, event.extraFloat):run(server)
end
local function key(v, down)
    P.onStartButtonAction(v, InputAction.TOGGLE_MOTOR_STATE, down and 1 or 0)
end

-- Joiners suppress the idle wave without inheriting the physical solver.
-- Breakdown updates cannot clear or re-arm an ongoing phase.
do
    local cab, hostState = machine(nil, true, false)
    local listener, spec = machine(nil, false, false)
    local initial, delta = {}, {}
    hostState.dieselAfterStart = {runningMs = 7000}
    P.writeStream(cab, initial)
    P.writeStream(cab, delta, true)
    P.readStream(listener, initial)
    assert(spec.remoteDieselStart and not spec.dieselAfterStart and not spec.dieselMiss)
    P.readStream(listener, delta, true)
    assert(spec.remoteDieselStart)
    P.readStream(listener, delta)
    assert(not spec.remoteDieselStart, "a new initial snapshot can clear an old phase")
    P.readStream(listener, initial)
    local begin = E.new(listener, "DIESEL_PHASE", "BEGIN")
    local finish = E.new(listener, "DIESEL_PHASE", "END", 1000)
    finish:run(driver)
    assert(spec.remoteDieselStart, "clients cannot finish a physical start")
    local id = "IDLE_HUNTING_EFFECT"
    local handler = P.EffectRegistry[id].handler
    spec.effectRuntime[id] = {timer=0, rpmBackup=0}
    listener.motor, listener.starts = {minRpm=800}, 1
    listener.getMotor = function(self) return self.motor end
    listener.getLastSpeed = function() return 0 end
    local resolve = P.resolveEffect
    P.resolveEffect = function(v, name)
        if name == id then return {value=0.1, metadata={period=1800}} end
        return resolve(v, name)
    end
    handler.apply(listener, nil, handler)
    tick(listener)
    assert(listener.motor.minRpm == 800)
    finish:run(server)
    assert(not spec.remoteDieselStart)
    begin:run(driver)
    assert(not spec.remoteDieselStart)
    tick(listener)
    local wave = 80 * math.sin(2 * math.pi * 100 / 1800)
    assert(math.abs(listener.motor.minRpm - 800 - wave * 0.028) < 1e-6)
    assert(spec.dieselIdleBlendMs == 100 and not spec.dieselMiss)
    tick(listener, 400)
    assert(math.abs(listener.motor.minRpm - 800 - 40 * math.sin(2 * math.pi * 500 / 1800)) < 1e-6)
    local joined = {}
    hostState.dieselAfterStart, hostState.dieselIdleBlendMs = nil, 500
    P.writeStream(cab, joined)
    local peer, peerSpec = machine(nil, false, false)
    P.readStream(peer, joined)
    assert(peerSpec.dieselIdleBlendMs == 500 and not peerSpec.remoteDieselStart and not peerSpec.dieselMiss)
    peerSpec.effectRuntime[id] = {timer=0, rpmBackup=0}
    peer.motor, peer.starts = {minRpm=800}, 1
    peer.getMotor, peer.getLastSpeed = listener.getMotor, listener.getLastSpeed
    handler.apply(peer, nil, handler)
    for i = 1, 5 do
        tick(listener)
        tick(peer)
        assert(listener.motor.minRpm == peer.motor.minRpm)
    end
    assert(not spec.dieselIdleBlendMs and not peerSpec.dieselIdleBlendMs)
    assert(math.abs(listener.motor.minRpm - 800 - 80 * math.sin(2 * math.pi * 1000 / 1800)) < 1e-6)
    begin:run(server)
    tick(listener)
    assert(listener.motor.minRpm == 800 and spec.remoteDieselStart)
    local previousModes = MotorState
    MotorState = {OFF=1, IGNITION=2, STARTING=3, ON=4}
    listener.mode = MotorState.ON
    listener.getMotorState = function(self) return self.mode end
    hooks.setMotorState(listener, function(self, mode) self.mode = mode end, MotorState.OFF, true)
    assert(not spec.remoteDieselStart)
    MotorState = previousModes
    P.resolveEffect = resolve

    spec.effectRuntime.ENGINE_HESITATION_CHANCE = {status="IDLE", timer=0, cruiseState=0}
    listener.getCruiseControlState = function() return 0 end
    E.new(listener, "ENGINE_HESITATION_CHANCE", "CHOKING", 0, 340, 0.41):run(server)
    local interrupted = spec.effectRuntime.ENGINE_HESITATION_CHANCE
    assert(interrupted.duration == 340 and interrupted.amplitude == 0.41)
end

-- The open-ended physical mode has no seeded firing clock. Only the server
-- can deliver impulses, including those still in flight across PASSED.
do
    local cab, state, rt = machine(hard, true, false)
    state.startButtonHeld, rt.status, rt.timer = true, "CRANKING", 1
    rt.drive = {rpm=190, elapsedMs=8400, fuel={mistCode=11}, pulses=240}
    rt.starterCue = {cold=true, profile="", seed=121, total=0}
    local initial = {}
    P.writeStream(cab, initial)
    local listener, spec = machine(nil, false, false)
    P.readStream(listener, initial)
    local sound = spec.starterVoice
    assert(sound.physical and sound.elapsedMs == 8400 and not sound.atMs)
    for i = 1, 200 do P.updateStarterSound(listener, 20) end
    assert(#listener.puffs == 0 and not sound.firingMs and listener.runUps == 0)
    local pair = 11 + 32 * (8 * 16 * 256 + 15 * 16 + 8)
    E.new(listener, "STARTER_PITCH", hard, 240, pair, 0):run(driver)
    assert(sound.pending == 0)
    E.new(listener, "STARTER_PITCH", hard, 240, pair, 0):run(server)
    P.updateStarterSound(listener, 20)
    assert(#listener.puffs == 1 and sound.firingStrength == 8 / 15 and sound.lift > 0)
    assert(spec.observedStarter.mistCode == 11 and spec.observedStarter.shaftRpm == 240)
    E.new(listener, hard, "PASSED", 500, 9340, 0):run(server)
    assert(listener.catches == 0 and listener.catchRolls == 0 and spec.starterTail == sound)
    for i = 1, 3 do P.updateStarterSound(listener, 20) end
    assert(#listener.puffs == 2 and sound.firingStrength == 1)
    for i = 1, 30 do P.updateStarterSound(listener, 20) end
    assert(not spec.starterTail and #listener.puffs == 2)
end

-- The sign of shaft rpm switches off the starter, not combustion sounds.
-- Neither a listener joining now nor a driver releasing the key replays it.
do
    local v, s = machine(nil, false, false)
    E.new(v, hard, "CRANKING"):run(server)
    E.new(v, "COLD_CRANK_SOUND", "", 1, 202, 0):run(server)
    local voice = s.starterVoice
    assert(voice.physical and v.loop)
    E.new(v, "STARTER_PITCH", hard, -410, 11 + 32 * 240, 0):run(server)
    assert(s.physicalStarterReleased and not v.loop and s.starterVoice == voice)
    assert(s.observedStarter.shaftRpm == 410 and s.observedStarter.mistCode == 11)
    P.updateStarterSound(v, 20)
    assert(#v.puffs == 1 and v.catches == 0)
    E.new(v, hard, "IDLE"):run(server)
    assert(not s.physicalStarterReleased and not s.starterVoice and not s.observedStarter and v.catches == 0)

    local cab, state, rt = machine(hard, true, false)
    state.physicalStarterReleased, rt.status, rt.timer = true, "CRANKING", 1
    rt.drive = {rpm=440, runUp=true, elapsedMs=8400, fuel={mistCode=10}, pulses=240}
    rt.starterCue = {cold=true, profile="", seed=121, total=0}
    local initial = {}
    P.writeStream(cab, initial)
    local listener, spec = machine(nil, false, false)
    P.readStream(listener, initial)
    assert(spec.physicalStarterReleased and spec.observedStarter.shaftRpm == 440)
    assert(spec.starterVoice.physical and listener.runUps == 0 and not listener.loop)
    P.updateStarterSound(listener, 20)
    assert(#listener.puffs == 0)
    E.new(listener, hard, "PASSED", 500, 9340, 0):run(server)
    assert(listener.catches == 0 and not listener.loop and spec.pendingCrankMs == 9340 and listener.coasts == 0)
    rt.status, state.pendingCrankMs = "PASSED", 9340
    P.writeStream(cab, initial)
    listener, spec = machine(nil, false, false)
    P.readStream(listener, initial)
    assert(spec.physicalStarterReleased and spec.pendingCrankMs == 9340 and not listener.loop)
    -- An expired server handoff must also clear a late join with no
    -- installed effect, or a peer whose local PASSED timer already ended.
    local exhaust = ADS_ExhaustPuffs
    dofile("scripts/core/ADS_ExhaustPuffs.lua")
    for _, installed in ipairs({false, true}) do
        if installed then
            listener, spec = machine(hard, false, false)
            P.readStream(listener, initial)
        end
        spec.exhaustSmoke = {coldCatch = {}}
        spec.samples.starterCrankingEnd.playing, spec.samples.coldStartCatch.playing = true, true
        E.new(listener, hard, "IDLE"):run(server)
        assert(not spec.pendingCrankMs and not spec.physicalStarterReleased and not spec.starterReleaseMs)
        assert(not spec.exhaustSmoke.coldCatch and not listener.loop and listener.starts == 0)
        assert(not spec.samples.starterCrankingEnd.playing and not spec.samples.coldStartCatch.playing)
    end
    ADS_ExhaustPuffs = exhaust
end

-- Local prediction may see the key release on either side of the server
-- correction. Run-up must continue in both orders and clear on a stall.
do
    for _, early in ipairs({true, false}) do
        local v, s, rt = machine(hard, false, true)
        key(v, true)
        tick(v)
        E.new(v, "COLD_CRANK_SOUND", "", 1, 202, 0):run(server)
        if early then key(v, false) end
        E.new(v, "STARTER_PITCH", hard, -410, 11 + 32 * 240, 0):run(server)
        if not early then key(v, false) end
        tick(v)
        P.updateStarterSound(v, 20)
        assert(not v.loop and s.physicalStarterReleased and #v.puffs == 1)
        E.new(v, "STARTER_PITCH", hard, -370, 11 + 32 * 240, 0):run(server)
        P.updateStarterSound(v, 40)
        assert(#v.puffs == 2 and not v.loop)
        E.new(v, hard, "IDLE"):run(server)
        assert(not s.physicalStarterReleased and not s.starterVoice and not s.observedStarter)
        assert(rt.status == "IDLE" and v.catches == 0)
    end
    requests = {}
end

-- The native loop fades in under the last driven strokes. Release adds
-- a catch accent, while only confirmed ignition can rev it above idle.
do
    local oldManager, oldExists, oldStates, oldSmoke = g_soundManager, entityExists, MotorState, ADS_ExhaustPuffs
    MotorState = {OFF=1, IGNITION=2, STARTING=3, ON=4}
    ADS_ExhaustPuffs = nil
    entityExists = function(n) return n == 11 end
    local copies, deleted = 0, 0
    g_soundManager = setmetatable({
        cloneSample = function(_, original, node, owner)
            assert(node == original.linkNode and original == owner.spec_motorized.motorSamples[owner.expectedMotor or 1])
            copies = copies + 1
            local sample = {}
            for k, v in pairs(original) do sample[k] = v end
            sample.copy = true
            return sample
        end,
        getSampleLoopSynthesisStartDuration = function(_, sample) return sample.intro end,
        setSampleLoopSynthesisParameters = function(_, sample, rpm, load)
            assert(sample.copy and rpm >= 0 and rpm <= 1 and load >= 0 and load <= 1)
            sample.load, sample.rev = load, rpm
        end,
        playSample = function(self, sample, ...)
            if sample.shutdown then
                assert(not sample.playing)
                sample.playing, sample.plays = true, sample.plays + 1
                return
            end
            if not sample.copy then return oldManager.playSample(self, sample, ...) end
            assert(sample.volumeScale == 0 and sample.offsets.volume == 0 and not sample.playing)
            sample.playing = true
        end,
        stopSample = function(self, sample, delay, fade)
            if sample.shutdown then sample.playing = false; return end
            if not sample.copy then
                sample.stopFade = fade
                return oldManager.stopSample(self, sample, delay, fade)
            end
            if delay == nil then
                assert(sample.isGlsFile and sample.playing and not sample.ending)
                sample.ending = true
                return
            end
            assert(delay == 0)
            sample.playing, sample.stopFade = false, fade
        end,
        deleteSample = function(_, sample)
            assert(sample.copy and not sample.playing)
            deleted = deleted + 1
        end
    }, {__index = oldManager})
    local function parkedMotor(intro, profile, localDriver)
        local v, s = machine(nil, false, localDriver)
        s.starterSoundProfile = profile
        local primary = {soundSample=7, linkNode=11, filename="engine", isGlsFile=intro > 0,
            pitchScale=1.1, volumeScale=0.8, offsets={volume=0.1}, intro=intro}
        v.rootNode, v.mode = 11, MotorState.OFF
        v.getMotorState = function(self) return self.mode end
        v.spec_motorized = {motor={minRpm=800}, motorSamples={primary, {soundSample=8, volumeScale=0.5}},
            samples={motorStart={soundSample=9, duration=500, volumeScale=0.7}}}
        return v, s, primary
    end
    local function prepare(intro, profile)
        local v, s, primary = parkedMotor(intro, profile, false)
        E.new(v, hard, "CRANKING"):run(server)
        E.new(v, "COLD_CRANK_SOUND", "", 1, 202, 0):run(server)
        return v, s, primary, s.dieselRunSound.voice
    end
    local v, s, primary, voice = prepare(700)
    assert(voice.playing and voice.volumeScale == 0 and primary.offsets.volume == 0.1)
    P.updateStarterSound(v, 800)
    assert(voice.volumeScale == 0)
    E.new(v, "STARTER_PITCH", hard, 220, 11, 0):run(server)
    P.updateStarterSound(v, 100)
    assert(voice.volumeScale == 0, "the starter alone cannot sound like a running engine")
    E.new(v, "STARTER_PITCH", hard, 240, 11 + 32 * 240, 0):run(server)
    P.updateStarterSound(v, 20)
    assert(#v.puffs == 1 and voice.volumeScale > 0 and voice.rev == 0 and v.loop)
    local lead = voice.volumeScale
    E.new(v, "STARTER_PITCH", hard, 170, 11, 0):run(server)
    P.updateStarterSound(v, 250)
    assert(voice.volumeScale < lead and v.loop and not s.samples.dieselIdleBridge.playing)
    E.new(v, "STARTER_PITCH", hard, 290, 11, 0):run(server)
    P.updateStarterSound(v, 100)
    assert(voice.volumeScale > lead and v.loop and v.runUpRolls == 0 and v.coasts == 0)
    local accent = s.samples.dieselIdleBridge
    assert(not accent.starts and v.loop and voice.volumeScale > 0, "native catch overlaps the last driven strokes")
    local preGain = voice.volumeScale
    local unloaded = s.starterVoice
    local lift = (1 + unloaded.loopPitch) / (1 + unloaded.coastPitch) - 1
    assert(lift > 0 and lift <= 0.045001, "only a slight pitch lift before the pinion disengages")
    E.new(v, "STARTER_PITCH", hard, -310, 11 + 32 * 240, 0):run(server)
    P.updateStarterSound(v, 60)
    local pitch, gain = voice.pitchScale, voice.volumeScale
    assert(not accent.starts and gain > preGain, "the native loop carries the attack alone")
    local cfg = ADS_Config.COMPONENTS.HARD_START.SOUND.RUN_UP
    local roll = s.samples.dieselRunUpRoll
    assert(v.runUpRolls == 1 and roll.playing and roll.delay == 0)
    assert(roll.volumeScale == cfg.ROLL_GAIN * ADS_Config.RUNTIME_STATES.COLD_ENGINE.FIRING_SOUND.VOLUME)
    assert(s.samples.starterCranking.stopFade == cfg.OFF_ROAD.RELEASE_MS)
    assert(v.coasts == 1 and s.samples.starterCoast.pitch == unloaded.coastPitch)
    assert(pitch < 0.6 * primary.pitchScale and gain > lead and not v.loop and not primary.playing)
    E.new(v, "STARTER_PITCH", hard, -620, 11 + 32 * 240, 0):run(server)
    P.updateStarterSound(v, 60)
    assert(#v.puffs == 1 and s.starterVoice.firingMs == s.starterVoice.elapsedMs)
    assert(voice.pitchScale > pitch and voice.rev == 0 and voice.load > 0)
    assert(voice.volumeScale > gain and not accent.starts)
    local peakGain = voice.volumeScale
    local acceleratingLoad = voice.load
    P.updateStarterSound(v, 400)
    assert(voice.load < acceleratingLoad and voice.volumeScale > 0 and voice.rev == 0)
    assert(voice.volumeScale >= peakGain and not accent.starts, "hold the peak through the coast")
    E.new(v, hard, "PASSED", 500, 9340, 0):run(server)
    P.updateStarterSound(v, 150)
    assert(voice.rev == 0 and voice.pitchScale < primary.pitchScale and voice.volumeScale > 0)
    P.updateStarterSound(v, 350)
    assert(voice.rev == 0 and voice.pitchScale <= primary.pitchScale and v.coasts == 1)
    assert(v.catches == 0 and voice.playing and s.dieselRunSound.confirmed)
    assert(not accent.starts and voice.volumeScale < primary.volumeScale * cfg.OFF_ROAD.IDLE_GAIN
        and voice.load < cfg.OFF_ROAD.CATCH_LOAD, "native gain and load settle without a retrigger")
    local intro = v.spec_motorized.samples.motorStart
    hooks.setMotorState(v, function(self, mode)
        assert(primary.volumeScale == 0 and primary.offsets.volume == 0 and intro.volumeScale == 0)
        assert(self.spec_motorized.motorSamples[2].volumeScale == 0.5)
        self.mode, primary.playing = mode, true
    end, MotorState.STARTING, true)
    P.updateStarterSound(v, 650)
    assert(voice.playing and primary.volumeScale == 0 and voice.rev == 0)
    assert(voice.volumeScale > 0 and not accent.starts, "still audible at 1.67 s")
    P.updateStarterSound(v, 100)
    assert(primary.volumeScale > 0 and primary.volumeScale < 0.8 and voice.volumeScale < 0.8)
    P.updateStarterSound(v, 250)
    assert(voice.playing and primary.volumeScale > 0 and primary.volumeScale < 0.8, "overlap extends past 2 s")
    P.updateStarterSound(v, 180)
    assert(not s.dieselRunSound and primary.volumeScale == 0.8 and primary.offsets.volume == 0.1)
    assert(primary.pitchScale == 1.1 and primary.playing and intro.volumeScale == 0.7)
    assert(not accent.starts)
    assert(v.runUpRolls == 1 and not roll.playing and #v.puffs == 1 and not s.samples.starterCoast.playing)

    -- Same machine, second engagement. A faster catch can precede the
    -- first audible frame of the already playing GLS copy.
    local function changeMode(self, mode) self.mode = mode end
    hooks.setMotorState(v, changeMode, MotorState.ON, true)
    hooks.setMotorState(v, changeMode, MotorState.OFF, true)
    primary.playing = false
    E.new(v, hard, "CRANKING"):run(server)
    E.new(v, "COLD_CRANK_SOUND", "", 1, 203, 0):run(server)
    local second = s.dieselRunSound.voice
    assert(second ~= voice and second.playing and second.volumeScale == 0)
    P.updateStarterSound(v, 550)
    E.new(v, "STARTER_PITCH", hard, -410, 11, 0):run(server)
    E.new(v, hard, "PASSED", 500, 9340, 0):run(server)
    assert(v.catches == 0 and not s.samples.starterCrankingEnd.playing, "GLS still muted on retry must not replay the old starter")
    P.updateStarterSound(v, 200)
    assert(second.playing and second.volumeScale > 0 and s.dieselRunSound.confirmed)
    assert(not accent.starts and second.volumeScale > 0, "the intro cleared within the release frame")
    hooks.setMotorState(v, function(self, mode)
        assert(primary.volumeScale == 0 and intro.volumeScale == 0)
        self.mode, primary.playing = mode, true
    end, MotorState.STARTING, true)
    P.updateStarterSound(v, 1050)
    assert(second.playing and primary.volumeScale > 0 and primary.volumeScale < 0.8)
    P.updateStarterSound(v, 950)
    assert(v.catches == 0 and not s.dieselRunSound and primary.volumeScale == 0.8 and intro.volumeScale == 0.7)

    v, s, primary, voice = prepare(0, ADS_Config.COMPONENTS.HARD_START.SOUND.PROFILES.ELECTRONIC)
    assert(not voice.playing)
    E.new(v, "STARTER_PITCH", hard, 260, 11 + 32 * 240, 0):run(server)
    P.updateStarterSound(v, 20)
    E.new(v, "STARTER_PITCH", hard, -370, 11, 0):run(server)
    P.updateStarterSound(v, 40)
    local softRoll = s.samples.dieselRunUpRoll
    assert(v.runUpRolls == 1 and softRoll.delay == cfg.ROLL_GAP_MS - 40)
    assert(softRoll.volumeScale == roll.volumeScale * s.starterSoundProfile.ROLL)
    pitch, gain = voice.pitchScale, voice.volumeScale
    E.new(v, hard, "IDLE"):run(server)
    P.updateStarterSound(v, 50)
    assert(voice.stopFade == cfg.SPINDOWN_MS and voice.pitchScale < pitch and voice.volumeScale == gain)
    assert(not softRoll.playing and softRoll.stopFade == cfg.ROLL_STOP_MS)
    assert(v.coasts == 1 and not s.samples.starterCoast.playing)
    P.updateStarterSound(v, cfg.SPINDOWN_MS)
    assert(not s.dieselRunSound and v.catches == 0 and primary.volumeScale == 0.8)
    v, s, primary, voice = prepare(4000)
    E.new(v, hard, "IDLE"):run(server)
    assert(not s.dieselRunSound and not voice.playing and copies == 4 and deleted == copies and v.coasts == 0)

    -- Road engines without GLS use a gentler pitch sweep, then settle at stock pitch.
    v, s, primary, voice = prepare(0, ADS_Config.COMPONENTS.HARD_START.SOUND.PROFILES.CAR)
    E.new(v, "STARTER_PITCH", hard, 260, 11 + 32 * 240, 0):run(server)
    P.updateStarterSound(v, 20)
    E.new(v, "STARTER_PITCH", hard, -410, 11, 0):run(server)
    P.updateStarterSound(v, 100)
    E.new(v, hard, "PASSED", 500, 9340, 0):run(server)
    P.updateStarterSound(v, cfg.FLARE_RISE_MS)
    assert(voice.pitchScale > primary.pitchScale and voice.pitchScale < primary.pitchScale * (1 + cfg.FLARE_PITCH * cfg.ROAD_SHARE))
    P.updateStarterSound(v, cfg.FLARE_FALL_MS)
    assert(math.abs(voice.pitchScale - primary.pitchScale) < 0.001)
    assert(v.runUpRolls == 0 and #v.puffs == 0 and v.coasts == 0)
    assert(not s.samples.dieselIdleBridge.starts, "keep the road profile independent")
    ADS_Audio.stopDieselRunSound(v)
    assert(copies == 5 and deleted == copies)

    -- A server miss acts on the native motor and the gauge together.
    -- No new starter cue, re-triggered samples, or writes to idle limits.
    do
        local cab, state = machine(nil, false, false)
        local engine = {soundSample=7, pitchScale=1.1, volumeScale=0.8}
        local layer = {soundSample=8, pitchScale=0.9, volumeScale=0.5}
        cab.spec_motorized = {motor={minRpm=800}, motorSamples={engine, layer}}
        cab.getMotorState = function(self) return self.mode end
        local function nativeRpm() return 800 end
        local miss = E.new(cab, "DIESEL_MISS", "", 0.08, -12, 0.6)
        cab.mode = MotorState.STARTING
        miss:run(server)
        assert(not state.dieselMiss)
        cab.mode = MotorState.ON
        miss:run(driver)
        assert(not state.dieselMiss, "clients cannot inject a missed stroke")
        g_isDedicatedServer = true
        miss:run(server)
        g_isDedicatedServer = nil
        assert(not state.dieselMiss)
        miss:run(server)
        local cfgMiss = ADS_Config.COMPONENTS.HARD_START.AFTER_START.MISS
        ADS_DieselStart.updateMiss(cab, cfgMiss.ATTACK_MS)
        assert(state.dieselMiss.leading and state.dieselMiss.fuel == 0.6)
        assert(hooks.getMotorRpmReal(cab, nativeRpm) == 736 and cab.spec_motorized.motor.minRpm == 800)
        assert(math.abs(engine.pitchScale - 1.1 * (1 - 0.08 * cfgMiss.PITCH_SHARE)) < 1e-6)
        assert(engine.volumeScale < 0.65 and layer.pitchScale < 0.9)
        assert(cab.runUps == 0 and cab.coasts == 0 and #cab.puffs == 0)
        local low = engine.pitchScale
        miss:run(server)
        ADS_DieselStart.updateMiss(cab, cfgMiss.ATTACK_MS)
        assert(engine.pitchScale == low, "overlay never multiplies its own gain")
        layer.volumeScale = 0.48
        ADS_DieselStart.updateMiss(cab, cfgMiss.RETURN_MS)
        assert(not state.dieselMiss and engine.pitchScale == 1.1 and engine.volumeScale == 0.8)
        assert(layer.pitchScale == 0.9 and layer.volumeScale == 0.48 and hooks.getMotorRpmReal(cab, nativeRpm) == 800)
        -- Hold no synthetic engine sample. A saturated volume dip and
        -- the tachometer both recover from their actual previous values.
        local start = E.new(cab, "DIESEL_PHASE", "BEGIN")
        local finish = E.new(cab, "DIESEL_PHASE", "END", 1000)
        local deep = E.new(cab, "DIESEL_MISS", "", cfgMiss.MAX_DROP, -12, 0.7)
        for _, step in ipairs({10, 47, 100}) do
            start:run(server)
            deep:run(server)
            ADS_DieselStart.updateMiss(cab, cfgMiss.ATTACK_MS)
            local pitch, gain = engine.pitchScale, engine.volumeScale
            local rpm = hooks.getMotorRpmReal(cab, nativeRpm)
            finish:run(server)
            assert(state.dieselMiss.handoffMs == 0 and not state.remoteDieselStart)
            assert(engine.pitchScale == pitch and engine.volumeScale == gain)
            local t = 0
            while t < 500 do
                local dt = math.min(step, 500 - t)
                ADS_DieselStart.updateMiss(cab, dt)
                t = t + dt
                assert(not state.dieselMiss.leading and state.dieselMiss.fuel == 0.7)
            end
            assert(math.abs(hooks.getMotorRpmReal(cab, nativeRpm) - (rpm + 800) / 2) < 1e-6)
            assert(math.abs(engine.pitchScale - (pitch + 1.1) / 2) < 1e-6)
            assert(math.abs(engine.volumeScale - (gain + 0.8) / 2) < 1e-6)
            miss:run(server)
            assert(state.dieselMiss.handoffMs == 500, "late packet cannot restart the attack")
            ADS_DieselStart.updateMiss(cab, 499)
            assert(state.dieselMiss and math.abs(engine.pitchScale - 1.1) < 1e-5)
            ADS_DieselStart.updateMiss(cab, 1)
            assert(not state.dieselMiss and engine.pitchScale == 1.1 and engine.volumeScale == 0.8)
        end
        start:run(server)
        finish:run(server)
        assert(not state.dieselMiss, "quiet starts do not create a final hit")
        start:run(server)
        miss:run(server)
        ADS_DieselStart.updateMiss(cab, 30)
        finish:run(server)
        ADS_DieselStart.updateMiss(cab, 20)
        assert(state.dieselMiss.leading, "complete a real attack already in flight")
        ADS_DieselStart.updateMiss(cab, 20)
        assert(not state.dieselMiss.leading)
        hooks.setMotorState(cab, function(self, mode) self.mode = mode end, MotorState.OFF, true)
        assert(not state.dieselMiss and engine.pitchScale == 1.1 and engine.volumeScale == 0.8)
        miss:run(server)
        assert(not state.dieselMiss, "late packets cannot restart a stopped engine")
        local warning = AdvancedDamageSystem.getWarningMessagesEnabled
        AdvancedDamageSystem.getWarningMessagesEnabled = function() return false end
        state.startButtonHeld, state.starterStalled = true, nil
        cab.stopMotor = function() error("OFF is already replicated by Motorized") end
        local stall = E.new(cab, "ENGINE_STALLS_CHANCE", "AFTER_START")
        stall:run(driver)
        assert(not state.starterStalled)
        stall:run(server)
        assert(state.starterStalled)
        AdvancedDamageSystem.getWarningMessagesEnabled = warning
    end

    -- A short IH-style run loses speed before the coast and roll have finished.
    -- A failed catch should stay below idle and die away on the same voice.
    local oldStopDuration = getSampleLoopSynthesisStopDuration
    getSampleLoopSynthesisStopDuration = function(handle) assert(handle == 7); return 2200 end
    local function runUntilStop(introMs, holdSpeed)
        local cab, state, original, copy = prepare(introMs)
        P.updateStarterSound(cab, introMs + 10)
        local stop = {soundSample=12, shutdown=true, plays=0}
        cab.spec_motorized.samples.motorStop = stop
        E.new(cab, "STARTER_PITCH", hard, 295, 11 + 32 * 240, 0):run(server)
        P.updateStarterSound(cab, 100)
        E.new(cab, "STARTER_PITCH", hard, -310, 11, 0):run(server)
        P.updateStarterSound(cab, 100)
        if not holdSpeed then
            local level = copy.volumeScale
            local beats = state.samples.dieselRunUpRoll.volumeScale
            assert(not state.samples.dieselIdleBridge.starts)
            for _, rpm in ipairs({260, 215, 165}) do
                E.new(cab, "STARTER_PITCH", hard, -rpm, 11, 0):run(server)
                P.updateStarterSound(cab, 100)
            end
            assert(copy.volumeScale > level and copy.pitchScale > 0.45 * original.pitchScale)
            assert(state.samples.dieselRunUpRoll.volumeScale < beats * 0.5)
            assert(not state.samples.dieselIdleBridge.starts, "a faltering native motor stays on its own voice")
            assert(state.samples.starterCoast.volumeScale < 0.5 and #cab.puffs == 1)
        end
        E.new(cab, hard, "IDLE"):run(server)
        assert(not state.samples.dieselIdleBridge.playing)
        return cab, state, copy, stop
    end
    local stop
    v, s, voice, stop = runUntilStop(700)
    assert(voice.playing and not voice.ending and stop.plays == 0)
    pitch, gain = voice.pitchScale, voice.volumeScale
    P.updateStarterSound(v, 0)
    assert(voice.pitchScale == pitch and voice.volumeScale == gain)
    P.updateStarterSound(v, 203)
    local peak, level = voice.pitchScale, voice.volumeScale
    assert(peak > pitch and peak < 0.82 * s.dieselRunSound.pitch and level > gain * 0.90)
    P.updateStarterSound(v, 545 - 203)
    local dip, quiet = voice.pitchScale, voice.volumeScale
    assert(dip < peak and quiet < level and voice.load > 0)
    ADS_Audio.stopDieselRunSound(v, true) -- a duplicate stop must not restart the curve
    P.updateStarterSound(v, 785 - 545)
    assert(voice.pitchScale > dip and voice.pitchScale < peak and voice.volumeScale > quiet and voice.volumeScale < level)
    local rebound, reboundGain = voice.pitchScale, voice.volumeScale
    assert(not s.dieselRunSound.confirmed and not s.dieselRunSound.native and v.mode == MotorState.OFF)
    P.updateStarterSound(v, 1140 - 785)
    assert(voice.pitchScale < dip and voice.volumeScale < quiet and voice.rev == 0 and voice.load == 0)
    P.updateStarterSound(v, 1599 - 1140)
    assert(voice.playing and voice.volumeScale < 0.001 and voice.pitchScale < 0.2 * s.dieselRunSound.pitch)
    P.updateStarterSound(v, 1)
    assert(not voice.ending and stop.plays == 0 and #v.puffs == 1 and v.coasts == 1 and v.runUpRolls == 1)
    assert(not voice.playing and not s.dieselRunSound and deleted == copies)

    -- The same rebound at a different frame rate, interrupted by a retry.
    v, s, voice, stop = runUntilStop(700)
    for i = 1, 157 do P.updateStarterSound(v, 5) end
    assert(math.abs(voice.pitchScale - rebound) < 1e-6 and math.abs(voice.volumeScale - reboundGain) < 1e-6)
    E.new(v, hard, "CRANKING"):run(server)
    E.new(v, "COLD_CRANK_SOUND", "", 1, 203, 0):run(server)
    assert(not voice.playing and not voice.ending and s.dieselRunSound.voice ~= voice)
    ADS_Audio.stopDieselRunSound(v)
    assert(copies == deleted)

    -- Same IH-style engine, a long first crank and quicker retries.
    -- The muted starter intro must never replace a dying engine mid-tail.
    do
        local cab, state, original = parkedMotor(3000, nil, false)
        for attempt, crankMs in ipairs({3100, 1000, 2300, 2700}) do
            E.new(cab, hard, "CRANKING"):run(server)
            E.new(cab, "COLD_CRANK_SOUND", "", 1, 202 + attempt, 0):run(server)
            local copy, bridge = state.dieselRunSound.voice, state.samples.dieselIdleBridge
            P.updateStarterSound(cab, crankMs)
            for _, rpm in ipairs({295, -310, -260, -215, -165}) do
                E.new(cab, "STARTER_PITCH", hard, rpm, 11, 0):run(server)
                P.updateStarterSound(cab, 100)
            end
            if attempt == 4 then
                -- The real loop just became usable during the catch.
                P.updateStarterSound(cab, 250)
                assert(copy.volumeScale > 0 and bridge.volumeScale > 0)
            end
            local source = attempt == 1 and copy or bridge
            local before, motorBefore = source.volumeScale, copy.volumeScale
            assert(source.playing and before > 0)
            E.new(cab, hard, "IDLE"):run(server)
            assert(state.dieselRunSound and state.dieselRunSound.stallKey and source.playing,
                "lost failed catch ending on attempt " .. attempt)
            P.updateStarterSound(cab, 0)
            assert(source.volumeScale == before and copy.volumeScale == motorBefore)
            P.updateStarterSound(cab, 545)
            local low, lowPitch = source.volumeScale, source.pitch
            P.updateStarterSound(cab, 240)
            assert(low > 0 and source.volumeScale > low)
            if source == bridge then
                assert(bridge.pitch > lowPitch and bridge.starts == attempt - 1)
                assert((copy.volumeScale > 0) == (attempt == 4))
            end
            P.updateStarterSound(cab, 814)
            assert(source.playing and source.volumeScale < 0.001)
            P.updateStarterSound(cab, 1)
            assert(not state.dieselRunSound and not bridge.playing and not copy.playing)
            assert(original.volumeScale == 0.8 and deleted == copies)
        end
    end

    -- A plain loop also fades to silence without a second motorStop.
    v, s, voice, stop = runUntilStop(0)
    P.updateStarterSound(v, 785)
    assert(voice.playing and math.abs(voice.pitchScale - rebound) < 1e-6)
    P.updateStarterSound(v, 900)
    assert(not s.dieselRunSound and stop.plays == 0 and copies == deleted)

    -- Other stops still use the vehicle's own ending. FS may report the
    -- steady loop stopped while its embedded ending is still audible.
    v, s, voice, stop = runUntilStop(700, true)
    assert(voice.ending and stop.plays == 0)
    voice.playing = false
    P.updateStarterSound(v, 20)
    P.updateStarterSound(v, 2179)
    assert(s.dieselRunSound and deleted == copies - 1)
    P.updateStarterSound(v, 1)
    assert(not s.dieselRunSound and deleted == copies)

    -- A longer real tail is allowed to finish past its nominal duration.
    v, s, voice, stop = runUntilStop(700, true)
    P.updateStarterSound(v, 2400)
    assert(voice.ending and s.dieselRunSound)
    voice.playing = false
    P.updateStarterSound(v, 10)
    assert(not s.dieselRunSound and copies == deleted)

    -- A vehicle without a GLS ending can supply a dedicated motorStop.
    getSampleLoopSynthesisStopDuration = function() return 0 end
    v, s, voice, stop = runUntilStop(700, true)
    assert(not voice.ending and stop.playing and stop.plays == 1)
    P.updateStarterSound(v, 420)
    assert(stop.playing and s.dieselRunSound)
    E.new(v, hard, "CRANKING"):run(server)
    E.new(v, "COLD_CRANK_SOUND", "", 1, 203, 0):run(server)
    assert(not stop.playing and s.dieselRunSound and not s.dieselRunSound.stopping)
    P.updateStarterSound(v, 800)
    E.new(v, "STARTER_PITCH", hard, 265, 11, 0):run(server)
    P.updateStarterSound(v, 100)
    E.new(v, hard, "IDLE"):run(server)
    P.updateStarterSound(v, cfg.STALL_MS)
    assert(stop.plays == 1 and not s.dieselRunSound and deleted == copies, "no shutdown before disengagement")

    -- Before ON the game may cancel its starter without playing a shutdown.
    v, s, primary, voice = prepare(700)
    P.updateStarterSound(v, 800)
    E.new(v, "STARTER_PITCH", hard, -410, 11, 0):run(server)
    P.updateStarterSound(v, 120)
    E.new(v, hard, "PASSED", 500, 9340, 0):run(server)
    local function changeMode(self, mode) self.mode = mode end
    hooks.setMotorState(v, changeMode, MotorState.STARTING, true)
    assert(primary.volumeScale == 0)
    hooks.setMotorState(v, changeMode, MotorState.OFF, true)
    local shutdown = s.samples.dieselCatchStop
    assert(shutdown.playing and shutdown.starts == 1 and not voice.ending and not s.samples.dieselIdleBridge.playing)
    assert(primary.volumeScale == 0.8 and primary.offsets.volume == 0.1 and voice.stopFade == cfg.OFF_ROAD.CATCH_STOP_FADE_MS)
    hooks.setMotorState(v, changeMode, MotorState.OFF, true)
    P.updateStarterSound(v, 350)
    assert(shutdown.playing and shutdown.starts == 1)
    shutdown.playing = false
    P.updateStarterSound(v, 800)
    assert(not s.dieselRunSound and copies == deleted)
    -- Short repeat: FS enters STARTING before the muted GLS reaches idle.
    -- The primary and the standalone start must both stay quiet on entry.
    v, s, primary, voice = prepare(3000, ADS_Config.COMPONENTS.HARD_START.SOUND.PROFILES.ELECTRONIC)
    local oldLoad, oldGroup = loadXMLFile, AudioGroup
    loadXMLFile, AudioGroup = function() return 1 end, {VEHICLE=1}
    s.samples.dieselIdleBridge = nil
    g_soundManager.loadSampleFromXML = function(_, _, _, name, _, node, _, _, _, owner)
        assert(name == "dieselIdleBridge" and node == v.rootNode and owner == v)
        return {vehicle = owner}
    end
    P.updateStarterSound(v, 950)
    assert(not s.samples.dieselIdleBridge and voice.volumeScale == 0)
    E.new(v, "STARTER_PITCH", hard, 260, 11 + 32 * 240, 0):run(server)
    P.updateStarterSound(v, 50)
    E.new(v, "STARTER_PITCH", hard, -410, 11, 0):run(server)
    P.updateStarterSound(v, 100)
    local bridge = s.samples.dieselIdleBridge
    loadXMLFile, AudioGroup, g_soundManager.loadSampleFromXML = oldLoad, oldGroup, nil
    assert(v.coasts == 1 and v.runUpRolls == 1 and bridge.playing and bridge.volumeScale > 0,
        "short crank needs combustion audio under the coasting starter")
    local initialPitch = bridge.pitch
    E.new(v, hard, "PASSED", 500, 1400, 0):run(server)
    P.updateStarterSound(v, 500)
    assert(voice.volumeScale == 0 and bridge.pitch > initialPitch and v.catches == 0)
    intro = v.spec_motorized.samples.motorStart
    hooks.setMotorState(v, function(self, mode)
        assert(primary.volumeScale == 0 and primary.offsets.volume == 0 and intro.volumeScale == 0)
        self.mode, primary.playing = mode, true
    end, MotorState.STARTING, true)
    P.updateStarterSound(v, 1300)
    assert(voice.volumeScale == 0 and bridge.playing and primary.volumeScale == 0)
    assert(math.abs(bridge.volumeScale - cfg.OFF_ROAD.BRIDGE_GAIN * 0.75) < 1e-6,
        "a late GLS settles 25% below normal bridge gain during its silent starter")
    P.updateStarterSound(v, 120)
    assert(voice.volumeScale > 0 and primary.volumeScale == 0 and v.runUpRolls == 1)
    assert(bridge.playing and bridge.volumeScale > 0, "the running loop must overlap the end of the silent intro")
    local beforeOverlap = bridge.volumeScale
    P.updateStarterSound(v, cfg.CROSSFADE_MS)
    assert(bridge.playing and bridge.volumeScale > 0.8 * beforeOverlap and voice.volumeScale > 0,
        "a late GLS still needs a full overlap after a quick preheated catch")
    local earlyMotor = voice.volumeScale
    P.updateStarterSound(v, 400)
    assert(bridge.playing and bridge.volumeScale < beforeOverlap and voice.volumeScale > earlyMotor)
    P.updateStarterSound(v, 950)
    assert(bridge.playing and primary.volumeScale > 0 and primary.volumeScale < 0.8, "still mixing at 1.63 s")
    P.updateStarterSound(v, 170)
    assert(not bridge.playing and primary.volumeScale < 0.8 and voice.volumeScale > 0)
    P.updateStarterSound(v, 200)
    assert(not s.dieselRunSound and primary.volumeScale == 0.8 and intro.volumeScale == 0.7 and v.catches == 0)

    -- Aborting while the clone is still silent must not leave the bridge running.
    v, s, primary, voice = prepare(3000)
    P.updateStarterSound(v, 850)
    E.new(v, "STARTER_PITCH", hard, -310, 11, 0):run(server)
    P.updateStarterSound(v, 80)
    assert(s.samples.dieselIdleBridge.playing)
    E.new(v, hard, "IDLE"):run(server)
    assert(not s.samples.dieselIdleBridge.playing and not voice.playing and not s.dieselRunSound)
    assert(copies == deleted and primary.volumeScale == 0.8)
    -- A quick retry can be cut off before even the copy has left its
    -- starter intro. An immediate new crank must cancel just our ending.
    v, s, primary, voice = prepare(3500)
    P.updateStarterSound(v, 750)
    E.new(v, "STARTER_PITCH", hard, 290, 11 + 32 * 240, 0):run(server)
    P.updateStarterSound(v, 80)
    assert(v.loop and voice.volumeScale == 0 and s.samples.dieselIdleBridge.playing)
    E.new(v, "STARTER_PITCH", hard, -410, 11, 0):run(server)
    E.new(v, hard, "PASSED", 500, 1400, 0):run(server)
    P.updateStarterSound(v, 500)
    hooks.setMotorState(v, changeMode, MotorState.STARTING, true)
    P.updateStarterSound(v, 100)
    assert(primary.volumeScale == 0 and voice.volumeScale == 0)
    hooks.setMotorState(v, changeMode, MotorState.IGNITION, true)
    assert(s.samples.dieselCatchStop.playing and s.samples.dieselCatchStop.starts == 1)
    assert(primary.volumeScale == 0.8 and not s.samples.dieselIdleBridge.playing)
    E.new(v, hard, "CRANKING"):run(server)
    E.new(v, "COLD_CRANK_SOUND", "", 1, 203, 0):run(server)
    assert(not s.samples.dieselCatchStop.playing and s.dieselRunSound.voice ~= voice)
    ADS_Audio.stopDieselRunSound(v)

    -- Respect both a native shutdown inside the state callback and ON.
    for _, running in ipairs({false, true}) do
        v, s, primary, voice = prepare(700)
        P.updateStarterSound(v, 800)
        E.new(v, "STARTER_PITCH", hard, -410, 11, 0):run(server)
        E.new(v, hard, "PASSED", 500, 1400, 0):run(server)
        P.updateStarterSound(v, 500)
        hooks.setMotorState(v, changeMode, MotorState.STARTING, true)
        if running then hooks.setMotorState(v, changeMode, MotorState.ON, true) end
        local nativeStop = {soundSample=12, shutdown=true, plays=0}
        v.spec_motorized.samples.motorStop = nativeStop
        hooks.setMotorState(v, function(self, mode)
            if running then
                assert(primary.volumeScale == 0.8 and not voice.playing)
            else
                g_soundManager:playSample(nativeStop)
            end
            changeMode(self, mode)
        end, MotorState.OFF, true)
        assert(not s.samples.dieselCatchStop.starts and not s.dieselRunSound and primary.volumeScale == 0.8)
        assert(running or (nativeStop.playing and nativeStop.plays == 1))
    end
    assert(copies == deleted)
    -- Admission is the real diesel request. Sitting in a healthy, warm
    -- vehicle or observing another driver must never create a muted loop.
    do
        local electrical, fuel, applicable = ADS_Electrical, ADS_DieselFuel, ADS_Consumables.isConsumableApplicable
        local now, before = g_currentMission.time, copies
        ADS_Electrical = {getCrankSupply = function() error("sound must not simulate power") end,
            areBatteryTerminalsDisconnected = function(v) return v.spec_AdvancedDamageSystem.batteryTerminalsDisconnected end}
        dofile("scripts/core/ADS_DieselFuel.lua")
        ADS_Consumables.isConsumableApplicable = function(_, id) return id == "battery" end
        local cab, state, original = parkedMotor(3000, nil, true)
        state.batterySoc, state.activeBreakdowns, state.engineTemperature = 1, {}, 60
        AdvancedDamageSystem.onEnterVehicle(cab, true)
        assert(copies == before and not state.dieselStandby)
        state.activeBreakdowns.COLD_ENGINE = {}
        AdvancedDamageSystem.onEnterVehicle(cab, true)
        assert(copies == before, "a stale cold marker cannot override a warm engine")
        state.engineTemperature = -15
        local plugs, checked = ADS_GlowPlugs, false
        state.glowPlugCycle = {}
        ADS_GlowPlugs = {getStoredEfficiency = function(v, deficit, physical)
            assert(v == cab and deficit > 0 and physical)
            checked = true
            return 1
        end}
        AdvancedDamageSystem.onEnterVehicle(cab, true)
        assert(checked and copies == before, "full preheat alone permits a stock start")
        state.glowPlugCycle, ADS_GlowPlugs = nil, plugs
        state.batteryTerminalsDisconnected = true
        AdvancedDamageSystem.onEnterVehicle(cab, true)
        state.batteryTerminalsDisconnected = false
        cab.spec_enterable.isEntered = false
        AdvancedDamageSystem.onEnterVehicle(cab, false)
        P.primeStarterAudio(cab)
        cab.spec_enterable.isEntered = true
        g_isDedicatedServer = true
        AdvancedDamageSystem.onEnterVehicle(cab, true)
        g_isDedicatedServer = nil
        assert(copies == before)
        local resolve = P.resolveEffect
        P.resolveEffect = function(_, id)
            if id == "STARTER_FULL_FAILURE_EFFECT" then return {value=true} end
        end
        AdvancedDamageSystem.onEnterVehicle(cab, true)
        assert(copies == before, "a dead starter cannot use the running motor")
        P.resolveEffect = resolve
        AdvancedDamageSystem.onEnterVehicle(cab, true)
        local ready = state.dieselStandby.voice
        P.primeStarterAudio(cab)
        assert(copies == before + 1 and ready.playing and ready.volumeScale == 0 and not state.dieselRunSound)
        assert(not state.isCranking and original.volumeScale == 0.8 and not original.playing)
        g_currentMission.time = now + 3100
        ADS_Audio.prepareDieselRunSound(cab, {shaftRpm = 295})
        assert(state.dieselRunSound.voice == ready and not state.dieselStandby and copies == before + 1)
        ADS_Audio.updateDieselRunSound(cab, 30)
        assert(ready.volumeScale > 0 and not state.samples.dieselIdleBridge.starts)
        ADS_Audio.stopDieselRunSound(cab)
        cab.mode = MotorState.ON
        state.activeBreakdowns.COLD_ENGINE = nil
        hooks.setMotorState(cab, changeMode, MotorState.IGNITION, true)
        assert(not state.activeBreakdowns.COLD_ENGINE, "forecast after shutdown must leave the cold marker alone")
        local retry = state.dieselStandby.voice
        assert(retry ~= ready and retry.playing and retry.volumeScale == 0)
        g_currentMission.time = now + 4100
        ADS_Audio.prepareDieselRunSound(cab, {shaftRpm = 295})
        assert(state.dieselRunSound.voice == retry and state.dieselRunSound.remaining == 2000)
        ADS_Audio.updateDieselRunSound(cab, 100)
        assert(retry.volumeScale == 0 and state.samples.dieselIdleBridge.playing)
        -- A failed catch never goes through native ON/OFF. Prime for the
        -- seated driver even if the final rpm drop fell between audio frames.
        local crank = state.dieselRunSound.crank
        crank.status, crank.drive = "CRANKING", {rpm=310}
        state.effectRuntime[hard], state.physicalStarterReleased = crank, true
        ADS_Audio.updateDieselRunSound(cab, 100)
        assert(not state.dieselRunSound.weak)
        crank.drive.stalled = true
        P.cancelStarterCranking(cab, hard, true)
        assert(state.dieselRunSound.stallKey and state.samples.dieselIdleBridge.playing)
        local standby = state.dieselStandby and state.dieselStandby.voice
        assert(standby and standby.playing and standby.volumeScale == 0 and standby ~= retry)
        g_currentMission.time = now + 4900
        ADS_Audio.updateDieselRunSound(cab, 800)
        ADS_Audio.prepareDieselRunSound(cab, {shaftRpm = 200})
        assert(state.dieselRunSound.voice == standby and state.dieselRunSound.remaining == 2200)
        assert(not retry.playing and not state.samples.dieselIdleBridge.playing)
        ADS_Audio.stopDieselRunSound(cab)
        state.effectRuntime[hard] = nil
        state.activeBreakdowns, state.engineTemperature = {}, 60
        cab.mode = MotorState.ON
        hooks.setMotorState(cab, changeMode, MotorState.OFF, true)
        assert(not state.dieselStandby and copies == deleted)

        -- A newly applied fault while seated, then full assist / bypass,
        -- an expired copy, cab exit and unloading are independent lifetimes.
        state.activeBreakdowns.INJECTOR_SET_FAILURE = {}
        local handler = P.EffectRegistry[hard].handler
        handler.apply(cab, {physical=true}, handler)
        local unused = state.dieselStandby.voice
        hooks.setMotorState(cab, changeMode, MotorState.STARTING, true)
        assert(not unused.playing and not unused.ending and copies == deleted)
        hooks.setMotorState(cab, changeMode, MotorState.OFF, true)
        state.dieselStandby.voice.playing = false
        ADS_Audio.prepareDieselRunSound(cab, {shaftRpm = 200})
        assert(state.dieselRunSound.remaining == 3000 and state.dieselRunSound.voice.playing)
        ADS_Audio.stopDieselRunSound(cab)
        P.primeStarterAudio(cab)
        cab.spec_enterable.isEntered = false
        AdvancedDamageSystem.onLeaveVehicle(cab, true)
        assert(not state.dieselStandby and copies == deleted)
        cab.spec_enterable.isEntered = true
        P.primeStarterAudio(cab)
        handler.remove(cab, handler)
        assert(not state.dieselStandby and copies == deleted)
        original.intro = 0
        P.primeStarterAudio(cab)
        assert(not state.dieselStandby and copies == deleted)
        original.intro = 3000
        P.primeStarterAudio(cab)
        state.samples = nil
        ADS_Audio.releaseVehicleSamples(cab)
        assert(not state.dieselStandby and copies == deleted)
        g_currentMission.time = now
        ADS_Electrical, ADS_DieselFuel, ADS_Consumables.isConsumableApplicable = electrical, fuel, applicable
    end
    -- FH16 appends the chosen engine to six shared layers. Select the same
    -- source on entry, engagement and handoff, even with no engine intro.
    do
        local cab, state, engine = parkedMotor(700, ADS_Config.COMPONENTS.HARD_START.SOUND.PROFILES.TRUCK, true)
        local samples = {}
        local function layer(name, template)
            return {filename = name, templateName = template, soundSample = 8, linkNode = 11,
                isGlsFile = true, intro = 0, volumeScale = 0.6}
        end
        for i, template in ipairs({"transmissionTruck_01", "transmissionTruck_01", "fanModern_01",
            "cabinTruck_01", "indoorCabinRumble", "indoorCabinRumble"}) do
            samples[i] = layer("unknown.gls", template)
        end
        samples[1].intro = 4000 -- an auxiliary GLS must not delay the engine
        engine.filename, engine.templateName = "data/vehicles/volvo/fh16/sounds/fh16_loop.gls", "engineMedium"
        samples[7], cab.expectedMotor, cab.spec_motorized.motorSamples = engine, 7, samples
        local crank = {drive = {rpm = 290}}
        ADS_Audio.primeDieselRunSound(cab)
        local primed = state.dieselStandby.voice
        ADS_Audio.prepareDieselRunSound(cab, crank)
        assert(state.dieselRunSound.voice == primed and state.dieselRunSound.original == engine)
        assert(crank.drive.motorSoundIndex == 7 and crank.drive.motorSoundFile == engine.filename)
        assert(crank.drive.motorSoundTemplate == "engineMedium")
        ADS_Audio.updateDieselRunSound(cab, 750)
        assert(primed.volumeScale > 0)
        ADS_Audio.beginDieselHandoff(cab)
        assert(engine.volumeScale == 0 and state.dieselRunSound.native)
        for i = 1, 6 do assert(samples[i].volumeScale == 0.6) end
        engine.playing = true
        ADS_Audio.updateDieselRunSound(cab, 1100)
        assert(engine.volumeScale == 0.8 and not state.dieselRunSound and copies == deleted)

        -- A configuration swap after priming must discard the previous clone.
        engine.playing = false
        ADS_Audio.primeDieselRunSound(cab)
        local previous = state.dieselStandby.voice
        local replacement = layer("data/vehicles/fanMod/sounds/series9RX830.gls", "engineMedium")
        cab.spec_motorized.motorSamples = {layer("SPF400FFan_loop.gls", "engineLarge"),
            layer("xerion12Exhaust_loop.gls", "engineLarge"), layer("9RX185_tone.gls", "engineMedium"), replacement}
        cab.expectedMotor = 4
        ADS_Audio.prepareDieselRunSound(cab, crank)
        assert(not previous.playing and state.dieselRunSound.original == replacement and crank.drive.motorSoundIndex == 4)
        ADS_Audio.updateDieselRunSound(cab, 20)
        ADS_Audio.beginDieselHandoff(cab)
        assert(replacement.volumeScale == 0, "also mute a late-index engine without a GLS intro")
        ADS_Audio.stopDieselRunSound(cab)
        assert(replacement.volumeScale == 0.6 and copies == deleted)

        local oldTypes = SoundModifierType
        SoundModifierType = {MOTOR_RPM_REAL = 1, DIFFERENTIAL_SPEED = 2}
        local speed, rpm = layer("other.gls"), layer("custom.gls")
        speed.modifiers = {loopSynthesisRpm = {[2] = {}}}
        speed.intro = 300
        rpm.modifiers = {volume = {[1] = {}, [2] = {}}}
        cab.spec_motorized.motorSamples, cab.expectedMotor = {speed, rpm}, 2
        ADS_Audio.prepareDieselRunSound(cab, crank)
        assert(state.dieselRunSound.original == rpm)
        ADS_Audio.stopDieselRunSound(cab)
        cab.spec_motorized.motorSamples = {speed, layer("Fan.gls", "engineMedium")}
        ADS_Audio.prepareDieselRunSound(cab, crank)
        assert(not state.dieselRunSound and crank.drive.motorSoundIndex == 0 and not crank.drive.motorSoundFile)
        assert(copies == deleted and speed.volumeScale == 0.6)
        SoundModifierType = oldTypes
    end
    getSampleLoopSynthesisStopDuration = oldStopDuration
    g_soundManager, entityExists, MotorState, ADS_ExhaustPuffs = oldManager, oldExists, oldStates, oldSmoke
end

-- A second network update can arrive before the first one's final beat.
-- Road diesels use the end sample pitch and no tractor puff on handoff.
do
    local v, s = machine(nil, false, false)
    s.starterSoundProfile = ADS_Config.COMPONENTS.HARD_START.SOUND.PROFILES.TRUCK
    E.new(v, hard, "CRANKING"):run(server)
    E.new(v, "STARTER_FAULT_SOUND", "pump", 1, 202, 0):run(server)
    local voice = s.starterVoice
    E.new(v, "STARTER_PITCH", hard, 240, 11 + 32 * (9 * 16 + 7), 0):run(server)
    E.new(v, "STARTER_PITCH", hard, 305, 11 + 32 * (15 * 16), 0):run(server)
    assert(voice.pending == 2)
    E.new(v, hard, "PASSED", 500, 3000, 0):run(server)
    for i = 1, 7 do P.updateStarterSound(v, 10) end
    assert(voice.pending == 1 and voice.firingStrength == 9 / 15)
    for i = 1, 3 do P.updateStarterSound(v, 10) end
    assert(voice.pending == 0 and voice.firingStrength == 1 and #v.puffs == 0)
    assert(s.samples.starterCrankingEnd.pitch > 0)
    for i = 1, 20 do P.updateStarterSound(v, 10) end
    assert(not s.starterTail and s.samples.starterCrankingEnd.pitch == 0)
end

-- A newly accepted physical crank can reach the driver before the fault
-- snapshot. The loop must follow server RPM and stop without a local timer.
do
    local cab, state = machine(nil, false, true)
    state.startButtonHeld = true
    E.new(cab, hard, "CRANKING"):run(server)
    E.new(cab, "STARTER_FAULT_SOUND", "", 1, 202, 0):run(server)
    E.new(cab, "STARTER_PITCH", hard, 125, 1, -0.08):run(server)
    assert(state.observedStarter.shaftRpm == 125 and state.starterVoice.physical and cab.loop)
    E.new(cab, hard, "IDLE"):run(server)
    assert(not state.observedStarter and not state.starterVoice and not cab.loop)

    local v, s, rt = machine(hard, true, false)
    s.startButtonHeld, rt.status = true, "CRANKING"
    s.effectRuntime[failed] = {status = "IDLE"}
    E.new(v, failed, "CRANKING"):run(driver)
    assert(s.effectRuntime[failed].status == "IDLE" and rt.status == "CRANKING")
end

-- Slow rotation can outlast the nominal firing schedule. Mid-crank joins
-- resume its cursor, but starter playback and puff age use real elapsed time.
do
    local cab, state, rt = machine(hard, true, false)
    state.startButtonHeld, rt.status = true, "CRANKING"
    rt.drive = {rpm = 111, elapsedMs = 12000, fuel = {mistCode = 1}}
    rt.timer = 5000
    rt.starterCue = {cold = true, profile = "", seed = 121, total = 8000, rate = 0}
    local initial = {}
    P.writeStream(cab, initial)
    local listener, spec = machine(nil, false, false)
    P.readStream(listener, initial)
    local sound = spec.starterVoice
    assert(sound.cursorMs == 3000 and sound.elapsedMs == 12000 and sound.playbackMs == 12000)
    assert(spec.observedStarter.shaftRpm == 111 and spec.observedStarter.mistCode == 1)
    E.new(listener, "STARTER_PITCH", hard, 128, 8, -0.07):run(server)
    assert(spec.observedStarter.shaftRpm == 128 and spec.observedStarter.mistCode == 8)
    E.new(listener, "STARTER_PROGRESS", "", 4000, 122, 1):run(server)
    E.new(listener, "STARTER_PROGRESS", "", 4000, 121, 1):run(driver)
    P.updateStarterSound(listener, 500)
    assert(spec.starterVoice == sound and sound.cursorMs == 3000 and sound.elapsedMs == 12500)
    E.new(listener, "STARTER_PROGRESS", "", 3100, 121, 0.5):run(server)
    P.updateStarterSound(listener, 200)
    assert(sound.cursorMs == 3200 and sound.elapsedMs == 12700)
    E.new(listener, hard, "IDLE"):run(server)
    E.new(listener, "STARTER_PROGRESS", "", 4000, 121, 1):run(server)
    assert(not spec.starterVoice and not spec.observedStarter)
end

do
    local original, received = ADS_ExhaustPuffs, nil
    local cab = machine(nil, true, false)
    local listener = machine(nil, false, false)
    local released
    ADS_ExhaustPuffs = {receiveStarterSoot = function(_, ms, early) received, released = ms, early end}
    E.new(cab, "STARTER_SOOT", "", 0, 9000):run(driver)
    assert(not received, "a driver cannot set the retained duration")
    E.new(listener, "STARTER_SOOT", "", 0, 8000):run(server)
    assert(received == 8000 and not released and listener.starts == 0, "server cue only sets the smoke duration")
    E.new(listener, "STARTER_SOOT", "RELEASE", 0, 15700):run(server)
    assert(received == 15700 and released and listener.starts == 0, "authoritative release is distinct from a retry")
    ADS_ExhaustPuffs = original
end

do
    local cab, spec = machine(hard, false, false)
    local intro = spec.samples.starterCrankingStart
    spec.samples.starterCrankingStart = nil
    P.receiveStarterSound(cab, hard, "CRANKING")
    assert(cab.runUps == 0 and spec.samples.starterCranking.playing, "missing run-up falls back to steady loop")
    P.receiveStarterSound(cab, hard, "IDLE")
    spec.samples.starterCrankingStart = intro
    P.receiveStarterSound(cab, hard, "CRANKING")
    g_soundManager.deleteSamples = function(_, samples)
        assert(not samples.starterCranking.queued and not intro.playing)
    end
    ADS_Audio.releaseVehicleSamples(cab)
    assert(not cab.loop and not cab.adsAudio.loops["vehicle.starterCranking"].intro)
    g_soundManager.deleteSamples = nil
end

for _, id in ipairs({hard, failed}) do
    -- Local prediction and quick retries need no server round trip.
    requests, broadcasts, g_server = {}, {}, nil
    local localCab, _, localRuntime = machine(id, false, true)
    key(localCab, true)
    tick(localCab)
    assert(localCab.loop and #requests == 2 and requests[1].isHeld and requests[2].status == "CRANKING")
    local samples = localCab.spec_AdvancedDamageSystem.samples
    local intro, loop = samples.starterCrankingStart, samples.starterCranking
    for i = 1, 10 do tick(localCab) end
    assert(localCab.runUps == 1 and localCab.loops == 1 and loop.queued and not loop.playing)
    assert(intro.pitch == loop.pitch and ADS_Audio.isPlaying(localCab, "vehicle.starterCranking"))
    ADS_Audio.setPitch(localCab, "vehicle.starterCranking", 0.1)
    assert(intro.pitch == 0.1 and loop.pitch == 0.1, "early firing affects both sides of the splice")
    key(localCab, false)
    assert(not localCab.loop and not intro.playing and not loop.queued and localRuntime.status == "IDLE" and #requests == 3)
    key(localCab, true)
    tick(localCab)
    assert(localCab.loop and localCab.loops == 2 and localCab.runUps == 2 and #requests == 5)
    intro.playing, loop.queued, loop.playing = false, false, true
    for i = 1, 200 do tick(localCab) end
    assert(localCab.runUps == 2 and localCab.loops == 2, "steady cranking never replays the run-up")
    E.new(localCab, id, "IDLE"):run(server)
    assert(not localCab.loop and not localRuntime.crankDurationMs and not localRuntime.starterPitch and #requests == 5)

    -- A listen host observes a remote driver via its authoritative runtime.
    requests, g_server = {}, host
    local v, spec, runtime = machine(id, true, false)
    local begin = E.new(v, id, "CRANKING", 999, 13)
    begin:run(driver)
    ADS_StartButtonEvent.new(v, true, true, false):run(driver)
    begin:run(passenger)
    assert(#broadcasts == 0 and runtime.status == "IDLE")
    begin:run(driver)
    tick(v)
    begin:run(driver)
    assert(v.loop and runtime.status == "CRANKING" and #broadcasts == 1 and broadcasts[1].excluded == nil)
    assert(id ~= hard or (runtime.timer == 200 and v.attempts == 1 and v.rolls == 1))

    local initial, update, saved = {}, {}, nil
    spec.cabTerminalOff, spec.instrumentsOff = true, true
    P.writeStream(v, initial)
    P.writeUpdateStream(v, update, 1)
    P.saveState(v, {setValue = function(_, _, value) saved = value end}, "ads")
    assert(update.dirty and update.data == "dp,2" and saved == "")
    g_server = nil
    local observer, observed, observerRuntime = machine(id, false, false)
    deliver(observer, broadcasts[1])
    deliver(observer, broadcasts[1])
    for i = 1, 25 do tick(observer) end
    assert(observer.loop and observer.loops == 1 and not observed.startButtonHeld and observerRuntime.status == "IDLE")
    assert(observer.starts == 0 and observer.attempts == 0 and #requests == 0)
    local joining = machine(nil, false, false)
    P.readStream(joining, initial)
    assert(observer.runUps == 1 and joining.runUps == 0, "a late listener skips the run-up")
    assert(joining.loop and joining.spec_AdvancedDamageSystem.observedStarter.id == id)

    g_server = host
    local release = ADS_StartButtonEvent.new(v, false, false, true)
    release:run(driver)
    release:run(driver)
    begin:run(driver)
    tick(v)
    assert(not v.loop and runtime.status == "IDLE" and runtime.timer == 0)
    assert(#broadcasts == 2 and broadcasts[2].event.status == "IDLE" and broadcasts[2].excluded == driver)
    g_server = nil
    deliver(observer, broadcasts[2])
    deliver(joining, broadcasts[2])
    assert(not joining.loop and not observer.loop and observer.catches == 0 and #requests == 0)

    -- Host input is local. Stop once on release, power loss, removal or disconnect.
    for _, cause in ipairs({"release", "battery", "remove", "disconnect"}) do
        broadcasts, g_server = {}, host
        local cab, state = machine(id, true, true)
        key(cab, true)
        tick(cab)
        assert(cab.loop and #broadcasts == 1 and broadcasts[1].excluded == nil)
        if cause == "release" then
            key(cab, false)
        elseif cause == "battery" then
            state.isCranking = false -- the vehicle snapshot can still be one tick behind
            P.ConditionRegistry.DEAD_BATTERY.state.onActivate(cab)
        elseif cause == "remove" then
            P.resetEffectRuntime(cab, id)
        else
            cab.spec_enterable.isControlled = false
            AdvancedDamageSystem.onLeaveVehicle(cab, false)
        end
        tick(cab)
        assert(not cab.loop and cab.catches == 0 and #broadcasts == 2 and broadcasts[2].excluded == nil)
        assert(broadcasts[2].event.status == "IDLE" and #requests == 0)
    end
end

-- Server corrections reach both the predicting cab and a late observer.
-- No sender can spoof them, retrigger an intro or change the sampled delay.
do
    requests, broadcasts, g_server = {}, {}, nil
    local cab, cs, predicted = machine(hard, false, true)
    key(cab, true)
    tick(cab)
    local predictedTimer = predicted.timer
    g_server = host
    local tractor, ts, authoritative = machine(hard, true, false)
    ts.crankSourceOcvV, ts.batteryTerminalVoltageV = 12.6, 8
    ts.electricalConsumers = {STARTER={isProspective=true, voltageV=9.05}}
    ADS_StartButtonEvent.new(tractor, true, true, false):run(driver)
    E.new(tractor, hard, "CRANKING", 999, 13, -0.25):run(driver)
    tick(tractor, 20)
    assert(#broadcasts == 1 and math.abs(broadcasts[1].event.extraFloat + 0.125) < 0.00001)
    deliver(cab, broadcasts[1])
    assert(cab.runUps == 1 and predicted.timer == predictedTimer and predicted.status == "CRANKING")
    local stream = {}
    P.writeStream(tractor, stream)
    local listener, ls = machine(nil, false, false)
    P.readStream(listener, stream)
    assert(listener.runUps == 0 and math.abs(ls.starterVoice.loadPitch + 0.125) < 0.00001)
    ts.electricalConsumers.STARTER.voltageV = 9.07
    tick(tractor, 20)
    assert(#broadcasts == 1, "tiny drift sends no event")
    ts.electricalConsumers.STARTER.voltageV = 9.12
    tick(tractor, 20)
    assert(#broadcasts == 2 and broadcasts[2].event.effectId == "STARTER_PITCH", "drift accumulates")
    E.new(tractor, "STARTER_PITCH", hard, 0, 0, 0):run(driver)
    assert(#broadcasts == 2 and authoritative.starterPitch < -0.11, "client cannot set server pitch")
    ts.electricalConsumers.STARTER.voltageV = 11
    tick(tractor, 20)
    tick(tractor, 20)
    assert(#broadcasts == 3 and authoritative.timer == 200 and tractor.rolls == 1)
    for _, v in ipairs({cab, listener}) do
        deliver(v, broadcasts[2])
        deliver(v, broadcasts[3])
        for i = 1, 50 do P.updateStarterSound(v, 20) end
        assert(v.spec_AdvancedDamageSystem.starterVoice.loadPitch > -0.001 and v.loops == 1)
    end
    tick(tractor, 200)
    assert(#broadcasts == 4 and broadcasts[4].event.extraInt == 300 and ts.pendingCrankMs == 300)
    deliver(listener, broadcasts[4])
    assert(ls.pendingCrankMs == 300 and not listener.loop)
    ts.startButtonHeld = false
    P.writeStream(tractor, stream)
    local late, lateState = machine(nil, false, false)
    P.readStream(late, stream)
    assert(lateState.pendingCrankMs == 300 and not late.loop and late.catches == 0, "join in handoff keeps only soot")
    deliver(listener, broadcasts[2])
    assert(not listener.loop and listener.runUps == 0, "late corrections cannot resume cranking")
    requests, broadcasts, g_server = {}, {}, nil
end

-- Machine pitch changes the audible crank, never the replicated voltage or
-- catch clock. Road vehicles keep the accepted strokes without the recordings.
do
    local voices = ADS_Config.COMPONENTS.HARD_START.SOUND.PROFILES
    for _, warm in ipairs({false, true}) do
        local reference
        for _, voice in ipairs({voices.MECHANICAL, voices.ELECTRONIC, voices.TRUCK, voices.CAR}) do
            local cab, state = machine(nil, false, false)
            local offset = voice.PITCH and voice.PITCH.L or 0
            state.starterSoundProfile, state.starterPitchOffset = voice, offset
            state.batteryTerminalVoltageV = 12.6
            P.receiveStarterSound(cab, hard, "CRANKING")
            assert(state.samples.starterCrankingStart.pitch == offset and state.samples.starterCranking.pitch == offset)
            P.receiveColdCrankSound(cab, 7900, 742931, 8000, warm and "injector+air" or "", warm)
            local events, peak = {}, 0
            for t = 120, 7999, 20 do
                P.updateStarterSound(cab, 20)
                local sound = state.starterVoice
                if sound.firingMs == t then events[#events + 1] = t end
                peak = math.max(peak, sound.lift)
                assert(sound.loadPitch == 0 and state.samples.starterCranking.pitch == state.samples.starterCrankingStart.pitch)
            end
            local pattern = table.concat(events, ",")
            reference = reference or pattern
            assert(#events > 0 and pattern == reference and peak > 0, "same firing clock, audible pitch accents")
            assert(#cab.puffs == (voice.BANK and 0 or #events))
            P.receiveStarterSound(cab, hard, "PASSED")
            assert(cab.catches == 1 and state.samples.starterCrankingEnd.pitch == 0)
            assert(cab.catchRolls == ((warm or voice.BANK) and 0 or 1))
        end
    end
end

-- A vehicle owns a single bank, even when setup changes the injection type.
do
    local oldProfile, oldGroup, oldLoad, oldFloat = ADS_VehicleProfile, AudioGroup, loadXMLFile, getXMLFloat
    local voices = ADS_Config.COMPONENTS.HARD_START.SOUND.PROFILES
    local choice, loads, deleted = voices.CAR, 0, 0
    ADS_VehicleProfile = {getStarterSoundProfile = function() return choice, 0 end}
    AudioGroup, loadXMLFile, getXMLFloat = {VEHICLE=1}, function() return 1 end, noop
    local owner, spec = machine(nil, false, false)
    spec.samples = nil
    function g_soundManager:loadSampleFromXML(_, _, name)
        if name:find("^starterCranking") then loads = loads + 1 end
        return {name = name, vehicle = owner}
    end
    function g_soundManager:deleteSamples(samples)
        for _, sample in pairs(samples) do
            assert(not sample.deleted)
            sample.deleted, deleted = true, deleted + 1
        end
    end
    ADS_Audio.loadVehicleSamples(owner)
    local first = spec.samples.starterCranking
    assert(loads == 3 and first.name == "starterCrankingCar" and not spec.samples.starterCrankingCar)
    ADS_Audio.refreshStarterProfile(owner)
    assert(loads == 3 and deleted == 0)
    choice = voices.TRUCK
    ADS_Audio.refreshStarterProfile(owner)
    assert(first.deleted and loads == 6 and deleted == 3)
    assert(spec.samples.starterCrankingStart.name == "starterCrankingStartTruck")
    assert(spec.samples.starterCrankingEnd.name == "starterCrankingEndTruck")
    choice = voices.MECHANICAL
    ADS_Audio.refreshStarterProfile(owner)
    assert(spec.samples.starterCranking.name == "starterCranking" and loads == 9 and deleted == 6)
    ADS_Audio.releaseVehicleSamples(owner)
    g_soundManager.loadSampleFromXML, g_soundManager.deleteSamples = nil, nil
    ADS_VehicleProfile, AudioGroup, loadXMLFile, getXMLFloat = oldProfile, oldGroup, oldLoad, oldFloat
end

-- A fresh long crank should stay quiet even on the earliest random draws.
-- Reconnecting or retrying with retained heat uses the same full timeline.
do
    local cab, state = machine(nil, false, false)
    state.observedStarter = {id = hard}
    for _, total in ipairs({17600, 22000, 33000, 72000}) do
        local late = 0
        for i = 1, 100 do
            local seed = i * 443
            P.receiveColdCrankSound(cab, total - 100, seed, total)
            local sound = state.coldCrankSound
            assert(sound.atMs >= 0.30 * total and sound.atMs < 0.50 * total and sound.burstLeft == 0,
                "first stroke is isolated and scales with the full cold delay")
            if sound.atMs >= 0.4 * total then late = late + 1 end
        end
        assert(late >= 60 and late < 100, "most first strokes favor the end of the window")
        local first = state.coldCrankSound.atMs
        state.coldCrankSound, state.starterVoice = nil, nil
        P.receiveColdCrankSound(cab, total * 0.75, 44300, total)
        assert(state.coldCrankSound.atMs == first, "retained progress does not restart the quiet phase")
    end
end

-- A dedicated server may also report isClient. It never uses the samples.
broadcasts, g_server, g_isDedicatedServer = {}, host, true
do
    local original, play = ADS_Electrical, g_soundManager.playSample
    ADS_Electrical = {hasSufficientCrankPower = function(v) assert(v.isServer) return false end}
    local cab, state = machine(nil, true, false)
    state.batterySoc = 0
    state.samples.starterDepleted = {}
    local down = ADS_StartButtonEvent.new(cab, true, true, false)
    local up = ADS_StartButtonEvent.new(cab, false, false, true)
    down:run(driver)
    down:run(driver)
    up:run(driver)
    down:run(driver)
    assert(#broadcasts == 2 and cab.attempts == 0 and cab.starts == 0)
    assert(broadcasts[1].event.effectId == "BREAKDOWN_SOUND" and broadcasts[1].event.status == "vehicle.starterDepleted")
    local predicted, weak, runtime = machine(hard, true, false)
    weak.batterySoc = 0.02
    ADS_StartButtonEvent.new(predicted, true, true, false):run(driver)
    E.new(predicted, hard, "CRANKING"):run(driver)
    assert(runtime.status == "IDLE" and predicted.attempts == 0 and predicted.rolls == 0)
    assert(#broadcasts == 4 and broadcasts[3].event.status == "IDLE"
        and broadcasts[4].event.status == "vehicle.starterSolenoidClick", "reject a stale remote prediction once")
    local listener, spec = machine(nil, false, false)
    spec.samples.starterDepleted = {}
    local heard = 0
    g_soundManager.playSample = function(_, sample) assert(sample == spec.samples.starterDepleted) heard = heard + 1 end
    g_isDedicatedServer, g_server = false, nil
    deliver(listener, broadcasts[1])
    assert(heard == 1 and not spec.starterVoice and not listener.loop)
    ADS_Electrical, g_soundManager.playSample = original, play
    broadcasts, g_server, g_isDedicatedServer = {}, host, true
end
do
    local handler = P.EffectRegistry[hard].handler
    local stub, random, electrical = handler.getCrankingDurationMs, math.random, ADS_Electrical
    handler.getCrankingDurationMs = sampleCrank
    math.random = function() return 0.5 end
    ADS_Electrical = {hasElectronicEngineControl = function() return true end}
    local cab, state, runtime = machine(hard, true, false)
    state.rawEngineTemperature = -20
    cab.hardValue = 0
    function cab:getCanMotorRun() return true end
    local down = ADS_StartButtonEvent.new(cab, true, true, false)
    local up = ADS_StartButtonEvent.new(cab, false, false, true)
    down:run(driver)
    E.new(cab, hard, "ATTEMPT"):run(driver)
    g_currentMission.time = g_currentMission.time + 10000
    tick(cab, 10000)
    assert(runtime.timer == 12000 and cab.attempts == 1)
    up:run(passenger)
    assert(runtime.status == "CRANKING")
    up:run(driver)
    up:run(driver)
    g_currentMission.time = g_currentMission.time + 60100
    -- A new two-second electrical penalty must survive the shorter retry.
    cab.hardValue = 2
    down:run(driver)
    E.new(cab, hard, "CRANKING", 999999, 0):run(driver)
    tick(cab, 100)
    assert(runtime.timer == 19900 and cab.attempts == 2, "server keeps four seconds after a minute")
    assert(#broadcasts == 5 and broadcasts[3].excluded == driver and state.coldCrankSound == nil)
    local cue = broadcasts[5].event
    assert(cue.effectId == "COLD_CRANK_SOUND" and broadcasts[5].excluded == nil)
    assert(cue.timer == 19900 and cue.extraFloat == 24000, "retry audio includes retained heat")
    local initial, update = {}, {}
    tick(cab, 3000)
    P.writeStream(cab, initial)
    P.writeUpdateStream(cab, update, 1)
    assert(not update.data:find("cf,", 1, true) and #broadcasts == 5, "no per-shot or periodic sound packets")

    g_isDedicatedServer, g_server = false, nil
    local nearby, ns = machine(nil, false, false)
    local localCab, localState, predicted = machine(hard, false, true)
    localState.startButtonHeld, predicted.status = true, "CRANKING"
    tick(localCab)
    deliver(nearby, broadcasts[4])
    E.new(localCab, "COLD_CRANK_SOUND", "", 1000, 5, 2000):run(driver)
    assert(localState.coldCrankSound == nil, "drivers cannot author timing cues")
    deliver(nearby, broadcasts[5])
    deliver(localCab, broadcasts[5])
    assert(ns.coldCrankSound.elapsedMs == 4100 and localState.coldCrankSound.elapsedMs == 4100)
    for i = 1, 150 do
        P.updateColdCrankSound(nearby, 20)
        P.updateColdCrankSound(localCab, 20)
    end
    local joined, js = machine(nil, false, false)
    P.readStream(joined, initial)
    assert(js.coldCrankSound.elapsedMs == 7100 and #joined.puffs == 0, "join skips past shots")
    local count = #nearby.puffs
    local lifted, recovered, firstPitch, varied, early, beforeFinal = false, false
    deliver(nearby, broadcasts[5])
    assert(ns.coldCrankSound.elapsedMs == 7100, "duplicate timing cue cannot rewind")
    for i = 1, 844 do
        P.updateColdCrankSound(nearby, 20)
        P.updateColdCrankSound(localCab, 20)
        P.updateColdCrankSound(joined, 20)
        if i % 5 == 0 then tick(localCab) end
        assert(#localCab.puffs == #nearby.puffs and #nearby.puffs - count == #joined.puffs)
        if i == 150 then early = #joined.puffs end
        if i == 694 then beforeFinal = #joined.puffs end
        if ns.coldCrankSound.lift > 0 then
            lifted = true
            assert(ns.samples.starterCranking.pitch > ns.coldCrankSound.basePitch)
            assert(math.abs(localState.samples.starterCranking.pitch - ns.samples.starterCranking.pitch) < 0.0001)
        elseif lifted then
            recovered = ns.samples.starterCranking.pitch == ns.coldCrankSound.basePitch
        end
    end
    for i, shot in ipairs(joined.puffs) do
        local other = localCab.puffs[count + i]
        assert(shot.variant == other.variant and shot.pitch == other.pitch and shot.gain == other.gain)
        assert(shot.gain > 0.35 and shot.gain <= 1.15 and math.abs(shot.pitch) <= 0.11)
        firstPitch = firstPitch or shot.pitch
        if shot.pitch ~= firstPitch then varied = true end
    end
    assert(#joined.puffs - beforeFinal > early, "more firings in the final three seconds")
    local lastStroke = ns.coldCrankSound.totalMs - ns.coldCrankSound.firingMs
    assert(lastStroke > 0 and lastStroke < 180, "no long pause before the firing roll")
    assert(lifted and recovered and varied and #joined.puffs > 10 and nearby.loops == 1 and localCab.loops == 1)
    assert(predicted.status == "CRANKING" and localCab.starts == 0 and localCab.catches == 0)
    P.updateColdCrankSound(nearby, 40)
    assert(ns.coldCrankSound == nil and nearby.catchRolls == 0, "countdown alone cannot start the catch")
    E.new(nearby, hard, "PASSED", 500):run(server)
    assert(not nearby.loop and nearby.catches == 1 and nearby.catchRolls == 1,
        "observer without a runtime still hears the transition on confirmation")
    E.new(joined, hard, "IDLE"):run(server)
    assert(js.coldCrankSound == nil and not joined.loop and joined.catchRolls == 0)
    key(localCab, false)
    deliver(localCab, broadcasts[5])
    assert(not localCab.loop and localState.coldCrankSound == nil and predicted.coldCrankSoundSeed == nil
        and localCab.catchRolls == 0, "no firing after release or delayed cue")
    local remote, remoteSpec = machine(hard, false, false)
    P.readStream(remote, initial)
    E.new(remote, hard, "PASSED", 500):run(server)
    tick(remote, 100)
    tick(remote, 100)
    assert(remote.catchRolls == 1 and remote.catches == 1 and not remote.loop,
        "joining observer transfers the cold firing cue to the normal catch once")
    P.resetEffectRuntime(remote, hard)
    assert(not remoteSpec.samples.coldStartCatch.playing, "removing the effect stops the overlap")
    g_isDedicatedServer, g_server, requests = true, host, {}
    tick(cab, 16900)
    local passed = broadcasts[#broadcasts].event
    assert(passed.status == "PASSED" and passed.extraInt == 24000, "20 s crank plus 4 s retained for soot")
    local handoff = {}
    P.writeStream(cab, handoff)
    g_isDedicatedServer = false
    local viewer, viewerSpec = machine(nil, false, false)
    P.readStream(viewer, handoff)
    assert(viewerSpec.pendingCrankMs == 24000, "joining during catch gets the same combined duration")
    g_isDedicatedServer = true
    handler.getCrankingDurationMs, math.random, ADS_Electrical = stub, random, electrical
    broadcasts = {}
end
-- A short cold start still gets a late catch. Muted audio keeps the shared
-- exhaust timing. An unidentified delay or both layers disabled need no timing packet.
do
    local handler = P.EffectRegistry[hard].handler
    local stub = handler.getCrankingDurationMs
    local cfg = ADS_Config.RUNTIME_STATES.COLD_ENGINE.FIRING_SOUND
    g_isDedicatedServer = false
    local smoke = ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.COLD_CRANK
    for _, mode in ipairs({"short", "fault", "muted", "disabled"}) do
        cfg.ENABLED = mode ~= "disabled" and mode ~= "muted"
        smoke.ENABLED = mode ~= "disabled"
        handler.getCrankingDurationMs = function()
            if mode == "fault" then return 1000 end
            return 1000, 0
        end
        local cab, state, runtime = machine(hard, true, true)
        key(cab, true)
        tick(cab, 100)
        assert(cab.loop and runtime.timer == 900)
        if mode == "short" or mode == "muted" then
            assert(state.coldCrankSound and #broadcasts == 2)
            for i = 1, 44 do P.updateColdCrankSound(cab, 20) end
            assert((#cab.puffs > 0) == cfg.ENABLED and runtime.timer == 900 and cab.loops == 1)
            assert(state.coldCrankSound.firingMs and state.coldCrankSound.firingStrength > 0)
        else
            assert(state.coldCrankSound == nil and #broadcasts == 1)
        end
        tick(cab, 900)
        tick(cab, 100)
        assert(runtime.status == "PASSED" and cab.catches == 1 and cab.catchRolls == (mode == "short" and 1 or 0),
            "only a confirmed, audible cold attempt plays the firing roll once")
        key(cab, false)
        assert(not cab.loop and not state.coldCrankSound and state.samples.starterCranking.pitch == 0)
        if mode == "short" then
            assert(state.samples.coldStartCatch.playing, "normal release after a catch keeps the overlap")
            P.cancelStarterCranking(cab, hard, true)
            assert(not state.samples.coldStartCatch.playing, "aborting the catch stops the firing roll")
        end
        broadcasts = {}
    end
    handler.getCrankingDurationMs, cfg.ENABLED, smoke.ENABLED, g_isDedicatedServer = stub, true, true, true
end
-- The server chooses causes once. A warm fault cannot trigger cold exhaust,
-- a cold catch recording, extra attempts or a packet for every firing.
do
    local handler = P.EffectRegistry[hard].handler
    local original = handler.getCrankingDurationMs
    handler.getCrankingDurationMs = function() return 4000 end
    g_isDedicatedServer = false
    for _, row in ipairs({
        {"HIGH_PRESSURE_FUEL_PUMP_FAILURE", "pump"}, {"INJECTOR_SET_FAILURE", "injector"},
        {"FUEL_LINE_AIR_LEAK", "air"}, {"ENGINE_CONTROL_UNIT_FAILURE", "wiring"},
        {"ENGINE_WIRING_HARNESS_FAILURE", "wiring"}, {"STARTER_MOTOR_FAILURE", "+drag"},
        {"CYLINDER_PISTON_CRANKTRAIN_FAILURE", "compression+uneven"}, {nil, "injector+pump+drag"}
    }) do
        local cab, spec, runtime = machine(hard, true, true)
        cab.hardSources = {{value=4, source={breakdownId=row[1], componentId=not row[1] and "injectorSet" or nil}}}
        if not row[1] then
            table.insert(cab.hardSources, {value=1, source={componentId="starterMotor"}})
            table.insert(cab.hardSources, {value=2, source={componentId="highPressureFuelPump"}})
            table.insert(cab.hardSources, {value=4, source={breakdownId="INJECTOR_SET_FAILURE"}})
            table.insert(cab.hardSources, {value=0, source={breakdownId="FUEL_LINE_AIR_LEAK"}})
        end
        key(cab, true)
        tick(cab, 100)
        assert(#broadcasts == 2 and broadcasts[2].event.effectId == "STARTER_FAULT_SOUND"
            and broadcasts[2].event.status == row[2], row[2])
        local remote, rs = machine(nil, false, false)
        deliver(remote, broadcasts[1])
        deliver(remote, broadcasts[2])
        local first, low, high = nil, 1, -1
        for i = 1, 194 do
            P.updateStarterSound(cab, 20)
            P.updateStarterSound(remote, 20)
            if not first and #cab.puffs > 0 then first = i * 20 + 100 end
            local pitch = spec.samples.starterCranking.pitch
            low, high = math.min(low, pitch), math.max(high, pitch)
            assert(#remote.puffs == #cab.puffs and rs.samples.starterCranking.pitch == pitch)
            assert(not spec.coldCrankSound and not rs.coldCrankSound)
            if i == 80 then
                tick(cab, 1600)
                local stream = {}
                P.writeStream(cab, stream)
                local joined, js = machine(nil, false, false)
                P.readStream(joined, stream)
                assert(js.starterVoice.warm and js.starterVoice.atMs == spec.starterVoice.atMs
                    and #joined.puffs == 0 and joined.runUps == 0, "late join restores the next stroke")
            end
        end
        if row[2] == "+drag" then
            assert(not first and high - low > 0.1, "starter drag changes pitch without firing")
        elseif row[2] == "pump" then
            assert(first > 3500 and #cab.puffs <= 3, "pressure builds before the first firing")
        elseif not row[1] then
            assert(first > 2000 and first < 3500 and #cab.puffs > 3, "pump delays the injector pattern")
        else
            assert(first < 2000 and #cab.puffs >= 3, row[2])
        end
        assert(#broadcasts == 2 and runtime.timer == 2300)
        tick(cab, 2300)
        assert(cab.catches == 1 and cab.catchRolls == 0 and not spec.starterVoice and not runtime.starterCue)
        broadcasts = {}
    end
    -- Muting starter faults must not remove the server cue needed for smoke.
    local sound = ADS_Config.COMPONENTS.HARD_START.SOUND
    local smoke = ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.WARM_CRANK
    sound.ENABLED = false
    for _, enabled in ipairs({true, false}) do
        smoke.ENABLED = enabled
        local vehicle, state = machine(hard, true, true)
        vehicle.hardSources = {{value=2, source={breakdownId="INJECTOR_SET_FAILURE"}}}
        key(vehicle, true)
        tick(vehicle, 100)
        assert(#broadcasts == (enabled and 2 or 1))
        for i = 1, 150 do P.updateStarterSound(vehicle, 20) end
        assert(#vehicle.puffs == 0 and (state.starterVoice ~= nil) == enabled)
        if enabled then assert(state.starterVoice.firingMs and not state.coldCrankSound) end
        key(vehicle, false)
        broadcasts = {}
    end
    sound.ENABLED, smoke.ENABLED = true, true
    local cab, spec = machine(nil, false, false)
    spec.crankSourceOcvV, spec.batteryTerminalVoltageV = 12.6, 11
    spec.electricalConsumers = {STARTER = {voltageV=10.8, isProspective=true}}
    P.receiveStarterSound(cab, failed, "CRANKING")
    assert(spec.starterVoice.loadPitch == 0, "a repeat sees the source rather than lingering terminal sag")
    spec.electricalConsumers.STARTER.voltageV = 8.0
    P.updateStarterSound(cab, 20)
    local start = spec.samples.starterCranking.pitch
    for i = 1, 40 do P.updateStarterSound(cab, 20) end
    assert(start < 0 and start > -0.05 and spec.samples.starterCranking.pitch < -0.15)
    spec.electricalConsumers.STARTER.voltageV = 11
    for i = 1, 50 do P.updateStarterSound(cab, 20) end
    assert(math.abs(spec.samples.starterCranking.pitch) < 0.002 and #cab.puffs == 0)
    spec.crankSourceOcvV = 11.7
    for i = 1, 50 do P.updateStarterSound(cab, 20) end
    assert(spec.starterVoice.loadPitch < -0.248, "live loss of source charge")
    spec.crankSourceOcvV = 12.6
    for i = 1, 50 do P.updateStarterSound(cab, 20) end
    assert(spec.starterVoice.loadPitch > -0.002, "donor support restores pitch without restarting the loop")
    spec.crankSourceOcvV, spec.electricalConsumers.STARTER.voltageV = 11.95, 9.05
    assert(math.abs(P.getStarterPitchTarget(cab) + 0.125) < 0.00001, "losses do not stack")
    P.receiveStarterSound(cab, failed, "IDLE")
    assert(not spec.starterVoice and not cab.loop)
    handler.getCrankingDurationMs, g_isDedicatedServer = original, true
end

-- Low source voltage loads the run-up and the loop, without feeding audio
-- speed back into the timer, the pitch sent over the network or starter wear.
do
    g_isDedicatedServer = false
    local function weakCrank(dt)
        local cab, spec = machine(nil, false, false)
        spec.starterPitchOffset = ADS_Config.COMPONENTS.HARD_START.SOUND.PROFILES.ELECTRONIC.PITCH.L
        local intro, loop = spec.samples.starterCrankingStart, spec.samples.starterCranking
        P.receiveStarterSound(cab, hard, "CRANKING", false, -0.24)
        assert(intro.pitch == loop.pitch and intro.pitch < -0.5 and intro.volumeScale == loop.volumeScale)
        assert(intro.volumeScale < 0.9 and cab.runUps == 1)
        P.updateStarterSound(cab, 100)
        local turns = spec.starterVoice.turns
        P.receiveColdCrankSound(cab, 21900, 742931, 22000, "", false)
        assert(turns > 0 and spec.starterVoice.turns == turns)
        local early, late, slow, fast, quiet = 0, 0, 1, 0, 1
        for t = dt, 6000, dt do
            P.updateStarterSound(cab, dt)
            local speed = loop.pitch + 1
            if t <= 1500 then early = early + speed end
            if t > 4500 then
                late = late + speed
                slow, fast = math.min(slow, speed), math.max(fast, speed)
                quiet = math.min(quiet, loop.volumeScale)
            end
        end
        assert(late < early * 0.91 and fast - slow > 0.25 and slow >= 0.129 and quiet < 0.6)
        assert(spec.starterVoice.elapsedMs == 6100 and spec.starterVoice.loadPitch == -0.24)
        assert(cab.attempts == 0 and cab.starts == 0 and #cab.puffs == 0)
        P.receiveStarterSound(cab, hard, "PITCH", false, 0)
        for i = 1, 75 do P.updateStarterSound(cab, 20) end
        assert(loop.volumeScale == 1 and math.abs(loop.pitch - spec.starterPitchOffset) < 0.001)
        assert(cab.runUps == 1 and not spec.starterVoice.turns)
        P.receiveStarterSound(cab, hard, "IDLE")
        P.receiveStarterSound(cab, hard, "CRANKING", false, -0.24)
        P.receiveStarterSound(cab, hard, "IDLE")
        P.receiveStarterSound(cab, hard, "CRANKING", false, 0)
        assert(loop.volumeScale == 1 and intro.volumeScale == 1 and intro.pitch == spec.starterPitchOffset)
        return late * dt / 1500
    end
    assert(math.abs(weakCrank(10) - weakCrank(30)) < 0.025)
    for _, joined in ipairs({false, true}) do
        local cab, spec = machine(nil, false, false)
        P.receiveStarterSound(cab, hard, "CRANKING", joined, -0.24)
        P.receiveColdCrankSound(cab, 17000, 742931, 22000, "", false)
        P.updateStarterSound(cab, 20)
        assert(spec.starterVoice.elapsedMs == 5020)
        assert(spec.starterVoice.playbackMs == (joined and 5020 or 20),
            "only a late listener skips the run-up when firing progress is already advanced")
    end
    g_isDedicatedServer = true
end

-- Compare actual firings at a fixed seed. A missed stroke must not reseed
-- the next air pocket, kick the starter or trigger an exhaust pulse.
do
    g_isDedicatedServer = false
    local function trace(profile, warm, dt)
        local cab, spec = machine(nil, false, false)
        spec.batteryTerminalVoltageV = 12.6
        P.receiveStarterSound(cab, hard, "CRANKING")
        local total = warm and 6000 or 22000
        P.receiveColdCrankSound(cab, total - 100, 742931, total, profile, warm)
        local hits, times = {}, {}
        for t = 100 + dt, total - 1, dt do
            P.updateStarterSound(cab, dt)
            local voice = spec.starterVoice
            if voice.firingMs == t then
                assert(#cab.puffs == #times + 1 and voice.ageMs == dt)
                assert((spec.coldCrankSound == voice) == not warm)
                hits[t] = {gain = voice.firingStrength, pitch = cab.puffs[#cab.puffs].pitch}
                times[#times+1] = t
            end
        end
        assert(#cab.puffs == #times and times[1] and total - times[#times] < 180)
        return hits, times
    end
    for _, warm in ipairs({true, false}) do
        local air, base = trace("air", warm, 20)
        local missed, kept = trace("air+injector", warm, 20)
        local mixed, final = trace("air+injector+compression+uneven", warm, 20)
        assert(#kept < #base and #kept == #final and kept[1] == base[1])
        local low, high = 1, 0
        for i, t in ipairs(kept) do
            assert(air[t] and t == final[i] and missed[t].pitch == air[t].pitch)
            local ratio = mixed[t].gain / missed[t].gain
            low, high = math.min(low, ratio), math.max(high, ratio)
        end
        assert(low > 0 and high < 1 and high - low > 0.1, "compression varies individual strokes")
        for _, t in ipairs(base) do
            if t > (warm and 5600 or 21300) then assert(mixed[t], "the catch run stays connected") end
        end
        local _, delayed = trace("air+wiring+injector+compression+pump+drag+uneven", warm, 20)
        assert(delayed[1] > base[1], "pressure delay survives other faults")
        local _, fine = trace("air+injector+compression+uneven", warm, 10)
        assert(#fine == #final)
        for i, t in ipairs(fine) do assert(math.abs(t - final[i]) <= 10) end
    end
    g_isDedicatedServer = true
end
local v = machine(hard, true, false)
ADS_StartButtonEvent.new(v, true, true, false):run(driver)
E.new(v, hard, "CRANKING"):run(driver)
for i = 1, 3 do tick(v) end
assert(v.rolls == 1 and v.attempts == 1 and #broadcasts == 2 and broadcasts[2].event.status == "PASSED")
ADS_StartButtonEvent.new(v, false, false, true):run(driver)
local delay = ADS_Config.COMPONENTS.HARD_START.MOTOR_START_DELAY_MS
tick(v, delay)
assert(v.starts == 1 and #broadcasts == 2 and v.loops == 0 and v.catches == 0)
g_server, g_isDedicatedServer = nil, false
local spectator = machine(hard, false, false)
deliver(spectator, broadcasts[1])
assert(spectator.loop)
deliver(spectator, broadcasts[2])
assert(not spectator.loop)
tick(spectator, delay - 1)
assert(spectator.catches == 1 and spectator.starts == 0)
tick(spectator, 1)
assert(spectator.starts == 1 and spectator.catches == 1 and #requests == 0)

-- A player can join after PASSED and before MotorSetTurnedOnEvent. With
-- no key held, the native event must not be interpreted as a fresh crank.
local late = machine(hard, false, false)
runMotorEvent({vehicle = late, turnedOn = true}, server)
assert(late.starts == 1 and late.loops == 0 and #requests == 0)

-- Each replica calls startMotor(true) on entry. Only the native event can
-- confirm a start while the cold marker is still present on the client.
g_currentMission.missionInfo = {automaticMotorStartEnabled = true}
do
    -- On entry every replica runs startMotor(true), even if its parked
    -- temperature and cold marker have not caught up with the server.
    g_currentMission.missionDynamicInfo = {isMultiplayer = true}
    local oldMotorState = MotorState
    MotorState = {OFF = 1, STARTING = 3, ON = 4}
    local sent = 0
    local function replica(id, authoritative, localDriver)
        local cab, state = machine(id, authoritative, localDriver)
        cab.hardValue = 0
        cab.motorState = MotorState.OFF
        function cab:getMotorState() return self.motorState end
        function cab:startMotor(skip, passed)
            P.startMotor(self, function(v, noEventSend)
                if v.motorState ~= MotorState.OFF then return end
                if not noEventSend then
                    assert(v.isServer, "replica sent a native start request")
                    sent = sent + 1
                end
                v.motorState, v.starts = MotorState.STARTING, v.starts + 1
            end, skip, passed)
        end
        return cab, state
    end
    local coldServer, coldState = replica(hard, true, false)
    coldState.rawEngineTemperature = -13
    local driverCab = replica(nil, false, true)
    local observerCab = replica(nil, false, false)
    for _, cab in ipairs({driverCab, observerCab}) do
        cab.spec_AdvancedDamageSystem.rawEngineTemperature = 80
        cab:startMotor(true)
        assert(cab.starts == 0 and not cab.loop, "stale warm client must wait on entry")
    end
    for i = 1, 10 do coldServer:startMotor(true) end
    assert(coldServer.starts == 0 and coldServer.attempts == 0 and sent == 0 and #requests == 0)

    -- Successful entry broadcasts once. The driver's confirmation can
    -- arrive before the enter response, the observer's after it.
    local warmServer = replica(nil, true, false)
    warmServer:startMotor(true)
    warmServer:startMotor(true)
    assert(warmServer.starts == 1 and warmServer.attempts == 1 and sent == 1)
    local early = replica(nil, false, true)
    early.spec_enterable.isControlled = false
    runMotorEvent({vehicle = early, turnedOn = true}, server)
    early.spec_enterable.isControlled = true
    early:startMotor(true)
    runMotorEvent({vehicle = observerCab, turnedOn = true}, server)
    assert(early.starts == 1 and observerCab.starts == 1 and #requests == 0 and sent == 1)

    -- GIANTS already relays an incoming request on the server.
    local relay = replica(nil, true, false)
    runMotorEvent({vehicle = relay, turnedOn = true}, driver)
    assert(relay.starts == 1 and sent == 1, "server must not duplicate the native relay")
    for _, mode in ipairs({"excluded", "electric", "worker", "passed"}) do
        local other, state = replica(nil, false, false)
        other.getIsADSExcluded = function() return mode == "excluded" end
        other.getIsAIActive = function() return mode == "worker" end
        state.adsVehicleCapabilities = {isElectricVehicle = mode == "electric"}
        other:startMotor(true, mode == "passed")
        assert(other.starts == 1, mode .. " must retain its own start path")
    end
    MotorState = oldMotorState
    g_currentMission.missionDynamicInfo = nil
end
for _, isDriver in ipairs({true, false}) do
    local cab, state, runtime = machine(hard, false, isDriver)
    cab.hardValue = 0
    cab:startMotor(true)
    assert(cab.starts == 0 and runtime.status == "IDLE" and #requests == 0)
    runMotorEvent({vehicle = cab, turnedOn = true}, server)
    assert(cab.starts == 1 and cab.skipStartEvent and #requests == 0)
    cab:startMotor(true)
    assert(cab.starts == 1 and state.receivingMotorStart == nil)
    cab.getIsSynchronized = function() error("interrupted event") end
    assert(not pcall(runMotorEvent, {vehicle = cab, turnedOn = true}, server))
    assert(state.receivingMotorStart == nil)
end

g_server = host
ADS_GlowPlugs = {getStartEfficiency = function() return 1 end}
for _, mode in ipairs({"dedicated", "listen", "localHost"}) do
    g_isDedicatedServer = mode == "dedicated"
    local function press(cab, down)
        if mode == "localHost" then
            key(cab, down)
        else
            ADS_StartButtonEvent.new(cab, down, down, not down):run(driver)
        end
    end
    broadcasts = {}
    local cold, state = machine(hard, true, mode == "localHost")
    cold.hardValue = 0
    state.glowPlugCycle, state.activeBreakdowns = {}, {COLD_ENGINE = true}
    function cold:removeBreakdown(id) state.activeBreakdowns[id] = nil end
    cold:startMotor(true)
    assert(cold.starts == 0 and cold.attempts == 0 and #broadcasts == 0)
    press(cold, true)
    cold:startMotor(true)
    assert(cold.starts == 1 and not cold.skipStartEvent and not state.activeBreakdowns.COLD_ENGINE,
        mode .. ": a fully heated start must reach the driver and observers")
    assert(cold.attempts == 1 and #broadcasts == 0)

    -- The glow plug update can also remove the marker before the server
    -- retries. A successful retry must still publish the native start once.
    local ready, readyState = machine(hard, true, mode == "localHost")
    ready.hardValue = 0
    ready:startMotor(true)
    readyState.effectRuntime[hard] = nil
    ready:startMotor(true)
    assert(ready.starts == 1 and not ready.skipStartEvent and not readyState.coldAutoStartDeferred)
    local parked, parkedState = machine(hard, true, mode == "localHost")
    parked.hardValue = 0
    parked:startMotor(true)
    AdvancedDamageSystem.onLeaveVehicle(parked, mode == "localHost")
    parkedState.effectRuntime[hard] = nil
    parked:startMotor(true)
    assert(parked.starts == 1 and parked.skipStartEvent, "leaving must clear the deferred start")

    local cab, _, runtime = machine(failed, true, mode == "localHost")
    press(cab, true)
    for i = 1, 125 do
        cab:startMotor(true)
        if i % 6 == 0 then tick(cab, 96) end
    end
    assert(runtime.status == "CRANKING" and cab.attempts == 1 and cab.starts == 0)
    assert(#broadcasts == 1 and broadcasts[1].event.status == "CRANKING", mode .. ": duplicate cranking")
    press(cab, false)
    cab:startMotor(true)
    assert(runtime.status == "IDLE" and #broadcasts == 2 and broadcasts[2].event.status == "IDLE")
    press(cab, true)
    cab:startMotor(true)
    assert(cab.attempts == 2 and #broadcasts == 3 and broadcasts[3].event.status == "CRANKING")
end
g_currentMission.missionInfo, ADS_GlowPlugs = nil, nil

-- A contractor takes over the owner's cab. Even with the new driver holding
-- the key, late packets from the previous driver must have no effect.
g_farmManager.getFarmByUserId = function(_, id) return {farmId = id == driver.id and 20 or 10} end
g_server = host
for _, id in ipairs({hard, failed, engagement}) do
    for _, mode in ipairs({"dedicated", "listen", "localHost"}) do
        g_isDedicatedServer = mode == "dedicated"
        broadcasts, requests = {}, {}
        local cab, state, runtime = machine(id, true, mode == "localHost")
        local status = id == engagement and "ATTEMPT" or "CRANKING"
        assert(not ADS_Utils.connectionOwnsVehicle(driver, cab) and ADS_Utils.connectionOwnsVehicle(passenger, cab))
        if mode == "localHost" then
            cab.spec_enterable.controllerUserId = passenger.id
            key(cab, true)
            assert(not state.startButtonHeld and cab.attempts == 0 and #broadcasts == 0)
            cab.spec_enterable.controllerUserId = driver.id
            key(cab, true)
        else
            cab.spec_enterable.controllerUserId = passenger.id
            local delayed = E.new(cab, id, status)
            cab.spec_enterable.controllerUserId = driver.id
            ADS_StartButtonEvent.new(cab, true, true, false):run(driver)
            assert(state.startButtonHeld)
            delayed:run(passenger)
            assert(runtime.status == "IDLE" and cab.attempts == 0 and cab.starts == 0 and #broadcasts == 0,
                mode .. ": non-driver from owner farm accepted for " .. id)
            E.new(cab, id, status):run(driver)
        end
        assert(#requests == 0, "no loopback to the server")
        if id == engagement then
            assert(cab.attempts == 1 and cab.starts == 1, mode .. ": engagement attempt")
        else
            assert(runtime.status == "CRANKING" and #broadcasts == 1, mode .. ": contractor crank " .. id)
            tick(cab, 300)
            tick(cab, delay)
            assert(cab.starts == (id == hard and 1 or 0), mode .. ": respect the engine fault")
        end
    end
end

-- A remote key press arrives before the engagement request. Only the server
-- may consume that press, including when its engagement roll fails.
do
    broadcasts, requests = {}, {}
    local remote = machine(engagement, false, true)
    local originalServer, originalDedicated = g_server, g_isDedicatedServer
    g_server, g_isDedicatedServer = nil, false
    key(remote, true)
    assert(#requests == 2 and requests[1].isHeld and requests[2].status == "ATTEMPT")
    assert(requests[2].effectId == engagement and remote.starts == 0)

    g_server, g_isDedicatedServer = host, true
    local cab, state = machine(engagement, true, false)
    local calls = 0
    local startMotor = cab.startMotor
    function cab:startMotor(...)
        calls = calls + 1
        return startMotor(self, ...)
    end
    local allowed = false
    function cab:getCanMotorRun() return allowed end
    local down = ADS_StartButtonEvent.new(cab, true, true, false)
    local up = ADS_StartButtonEvent.new(cab, false, false, true)
    local attempt = E.new(cab, requests[2].effectId, requests[2].status)
    attempt:run(driver)
    down:run(driver)
    attempt:run(driver)
    allowed = true
    attempt:run(passenger)
    attempt:run(server)
    local modes = MotorState
    MotorState = {STARTING = 3, ON = 4}
    cab.getMotorState = function() return MotorState.STARTING end
    attempt:run(driver)
    cab.getMotorState = function() return MotorState.ON end
    attempt:run(driver)
    cab.getMotorState, MotorState = nil, modes
    E.new(cab, engagement, "CRANKING"):run(driver)
    state.effectRuntime[hard] = {status = "CRANKING"}
    attempt:run(driver)
    state.effectRuntime[hard] = nil
    state.effectRuntime[failed] = {status = "CRANKING"}
    attempt:run(driver)
    state.effectRuntime[failed] = nil
    up:run(driver)
    attempt:run(driver)
    assert(calls == 0 and cab.attempts == 0 and cab.starts == 0 and #broadcasts == 0)

    down:run(driver)
    cab.engagementChance = 1
    local random = math.random
    math.random = function() return 0.1 end
    attempt:run(driver)
    math.random = random
    assert(calls == 1 and cab.attempts == 1 and cab.starts == 0 and #broadcasts == 1)
    attempt:run(driver)
    assert(calls == 1 and cab.attempts == 1 and #broadcasts == 1)
    up:run(driver)
    attempt:run(driver)
    assert(calls == 1)

    down:run(driver)
    cab.engagementChance = 0
    attempt:run(driver)
    attempt:run(driver)
    assert(calls == 2 and cab.attempts == 2 and cab.starts == 1 and #broadcasts == 1)
    g_server, g_isDedicatedServer = originalServer, originalDedicated
end

-- Exercise the registered console callback through the real hard-start
-- resolver, handler, key input and save serializer.
do
    P.EffectRegistry[hard].handler.getCrankingDurationMs = sampleCrank
    P.resolveEffect = resolveReal
    local commands, registered = nil, nil
    addConsoleCommand = function(name, _, fn, owner)
        if name == "ads_startTest" then commands, registered = owner, fn end
    end
    dofile("scripts/ADS_ConsoleCommands.lua")
    local function run(...) commands[registered](commands, ...) end
    local selected, fuel = nil, "diesel"
    g_localPlayer.getCurrentVehicle = function() return selected end
    g_currentMission.getIsServer = function() return selected.isServer end
    ADS_VehicleProfile = {getEngineFuelType = function() return fuel end}
    local cab, state = machine(nil, true, true)
    selected = cab
    cab.getFullName = function() return "Test diesel" end
    cab.getActiveBreakdowns = function() return state.activeBreakdowns end
    cab.recalculateAndApplyIndicators = noop
    P.refreshMotorPerformance, P.applyElectronicMaxSpeedLimit = noop, noop
    state.rawEngineTemperature, state.engineTemperature = -12, -10
    state.testLabFrozenTemperatures = {rawEngineTemperature=true}
    state.testLabThermalOverrides = {ambient = -18}
    state.coldCrankProgress = {retainedMs=2700, pausedAtMs=g_currentMission.time}
    local function saved()
        local result = {}
        P.saveState(cab, {setValue=function(_, k, v) result[k] = v end}, "ads")
        return result["ads#breakdowns"]
    end
    local before = saved()
    do
        local electrical, sent, received = ADS_Electrical, #requests, #broadcasts
        ADS_Electrical = nil
        dofile("scripts/core/ADS_Electrical.lua")
        local listener, spec = machine(nil, false, true)
        selected = listener
        listener.getFullName = cab.getFullName
        spec.consumables = {battery = {installed = true, health = 1}}
        spec.batterySoc, spec.batteryChargeAh, spec.batteryTempC = 0.62, 93, -10
        spec.crankSourceOcvV = 11.7
        spec.electricalConsumers = {STARTER = {voltageV = 0, isProspective = true}}
        spec.samples.starterDepleted = {vehicle = listener}
        run("soc 100")
        assert(listener.loop and spec.starterPreview.totalMs == 6000)
        local full = spec.starterPreview.loadPitch
        assert(full > -0.07, "real terminal sag must not mask a full preview")
        run("soc", "30", "8")
        local medium = spec.starterPreview.loadPitch
        assert(medium < full and spec.starterPreview.totalMs == 8000)
        run("battery 5% 2")
        local weak = spec.starterPreview
        assert(weak.loadPitch < medium and weak.loopPitch < -0.4 and listener.runUps == 3)
        for _, invalid in ipairs({"soc", "soc -1", "soc 101", "soc bad", "soc 10 0", "soc 10 121", "soc 10 5 2"}) do
            run(invalid)
        end
        run("status")
        assert(spec.starterPreview == weak and listener.runUps == 3)
        for i = 1, 99 do P.updateStarterSound(listener, 20) end
        assert(listener.loop and spec.starterPreview == weak and weak.loopPitch == spec.samples.starterCranking.pitch)
        P.updateStarterSound(listener, 20)
        assert(not spec.starterPreview and not listener.loop and spec.samples.starterCranking.volumeScale == 1)
        run("soc 0")
        assert(spec.samples.starterDepleted.playing and not spec.starterPreview and not listener.loop)
        run("soc 15%")
        run("reset")
        assert(not listener.loop and not spec.starterPreview)
        run("soc 5")
        spec.startButtonHeld = true
        P.updateStarterSound(listener, 16)
        assert(not listener.loop and not spec.starterPreview, "the real key takes priority")
        spec.startButtonHeld = false
        run("soc 15")
        g_isDedicatedServer = true
        run("soc 50")
        g_isDedicatedServer = false
        assert(spec.starterPreview.percent == 15)
        AdvancedDamageSystem.onLeaveVehicle(listener, true)
        assert(not listener.loop and not spec.starterPreview and not spec.starterVoice and not spec.starterTest)
        assert(spec.batterySoc == 0.62 and spec.batteryChargeAh == 93 and spec.batteryTempC == -10)
        assert(spec.crankSourceOcvV == 11.7 and spec.electricalConsumers.STARTER.voltageV == 0)
        assert(listener.attempts == 0 and listener.starts == 0 and not spec.isCranking and #listener.puffs == 0)
        assert(#requests == sent and #broadcasts == received)
        selected, ADS_Electrical = cab, electrical
        run("battery 8")
        assert(state.starterTest.value == 8 and state.starterTest.voltageV == 11.76 and not state.starterPreview)
        run("reset")
    end
    run("warm")
    do
        local test, originalPlay, heard = state.starterTest, g_soundManager.playSample, {}
        state.samples.starterSolenoidClick, state.samples.starterStall, state.samples.starterDepleted = {}, {}, {}
        g_soundManager.playSample = function(_, sample) heard[#heard + 1] = sample end
        local sent, received = #requests, #broadcasts
        run("clicks")
        cab.isServer = false
        run("stall")
        run("depleted")
        run("clicks 6")
        g_isDedicatedServer = true
        run("stall")
        g_isDedicatedServer, cab.isServer, g_soundManager.playSample = false, true, originalPlay
        assert(#heard == 3 and heard[1] == state.samples.starterSolenoidClick and heard[2] == state.samples.starterStall)
        assert(heard[3] == state.samples.starterDepleted)
        assert(state.starterTest == test and saved() == before and cab.attempts == 0 and cab.starts == 0)
        assert(#requests == sent and #broadcasts == received, "sound previews stay local")
    end
    key(cab, true)
    tick(cab, 100)
    local warm = state.effectRuntime[hard]
    assert(warm.timer == 5900 and warm.starterCue and warm.starterCue.profile == "warm",
        "standalone warm must schedule cranking smoke before the catch")
    local first
    for i = 1, 200 do
        P.updateStarterSound(cab, 20)
        if i % 5 == 0 then tick(cab, 100) end
        if i == 100 then first = #cab.puffs end
    end
    assert(first > 0 and state.starterVoice.firingMs and warm.status == "CRANKING" and cab.catches == 0)
    assert(state.starterTest.temperatureC == 85 and #state.starterTest.contributions == 0 and saved() == before)
    key(cab, false)
    run("warm+injector")
    key(cab, true)
    tick(cab, 100)
    assert(state.effectRuntime[hard].starterCue.profile == "injector", "specific fault replaces neutral rhythm")
    key(cab, false)
    run("cold+intake+injector+dpf 5")
    assert(state.starterTest.exhaust == "dpf" and state.starterTest.intake and state.starterTest.injector)
    run("mechanical+ecu")
    assert(state.starterTest.exhaust == "dpf" and saved() == before, "conflicting smoke choices preserve preview")
    run("air+injector+compression")
    local preview = state.starterTest
    assert(preview.injector and not preview.intake and not preview.exhaust, "air in the fuel line never restricts intake")
    assert(preview.value == 6 and preview.temperatureC == 85 and not resolveReal(cab, hard))
    run("status")
    run("pump+unknown")
    run("injector", "-1")
    run("air 4 -75")
    assert(state.starterTest == preview and saved() == before)
    P.reconcileEffectLifecycle(cab)
    key(cab, true)
    tick(cab, 100)
    local runtime = state.effectRuntime[hard]
    assert(runtime.timer == 5900 and runtime.starterCue.profile == "air+injector+compression+uneven")
    assert(state.starterVoice.warm and not state.coldCrankSound and saved() == before)
    key(cab, false)
    assert(preview.crankSmokeProgress.retainedMs == 80 and not state.crankSmokeProgress,
        "interrupted test cranks stay in the preview")
    run("cold+pump 8 -20")
    assert(not state.starterTest.crankSmokeProgress, "switching presets clears preview smoke")
    key(cab, true)
    tick(cab, 100)
    assert(state.coldCrankSound and state.effectRuntime[hard].timer == 7900)
    tick(cab, 2000)
    run("reset")
    key(cab, false)
    assert(not state.starterTest and not state.effectRuntime[hard] and not cab.loop)
    assert(state.coldCrankProgress.retainedMs == 2700 and state.batteryTerminalVoltageV == 12)
    assert(state.rawEngineTemperature == -12 and state.engineTemperature == -10)
    assert(state.testLabFrozenTemperatures.rawEngineTemperature and state.testLabThermalOverrides.ambient == -18)
    assert(saved() == before)
    run("pump")
    run("air", "injector", "3", "70")
    key(cab, true)
    tick(cab, 100)
    assert(state.effectRuntime[hard].starterCue.profile == "air+injector", "a new command replaces the previous test")
    tick(cab, 2900)
    assert(cab.catches == 1 and cab.catchRolls == 0 and not cab.loop)
    tick(cab, delay)
    key(cab, false)
    assert(cab.starts == 1, "test retains the normal manual start and native handoff")
    run("reset")
    assert(not state.effectRuntime[hard] and cab.starts == 1, "reset does not stop a running engine")
    cab.starts = 0
    state.debugEffects[hard] = {value=3}
    P.invalidateResolvedEffects(cab)
    P.reconcileEffectLifecycle(cab)
    before = saved()
    run("all", "5", "80")
    key(cab, true)
    tick(cab, 100)
    runtime = state.effectRuntime[hard]
    assert(runtime.timer == 4900 and state.starterVoice.loadPitch < -0.18 and runtime.starterCue.profile ==
        "air+wiring+injector+compression+pump+drag+uneven")
    assert(saved() == before and resolveReal(cab, hard).value == 3)
    AdvancedDamageSystem.onLeaveVehicle(cab, true)
    assert(not state.starterTest and state.effectRuntime[hard] and state.activeFunctions[hard])
    assert(state.debugEffects[hard].value == 3 and saved() == before)
    run("reset")
    assert(state.effectRuntime[hard] and saved() == before)
    fuel = "electric"
    run("air")
    assert(not state.starterTest)
    fuel, cab.isServer = "diesel", false
    run("pump")
    assert(not state.starterTest)
end

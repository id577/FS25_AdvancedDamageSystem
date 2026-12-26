-- Separate vehicle replicas exercise real button events, starter effects,
-- the initial stream and both sides of the effect relay.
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
dofile("scripts/core/ADS_VehiclePerformance.lua")
dofile("scripts/events/ADS_StartButtonEvent.lua")
dofile("scripts/events/ADS_EffectSyncEvent.lua")
local P, E = ADS_VehiclePerformance, ADS_EffectSyncEvent
Utils = {overwrittenFunction = function(original, wrapper)
    return function(event, ...) return wrapper(event, original, ...) end
end}
SpecializationUtil = {registerOverwrittenFunction = noop}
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
    playSample = function(_, sample)
        assert(not g_isDedicatedServer)
        local v = sample.vehicle
        sample.playing = true
        if sample == v.spec_AdvancedDamageSystem.samples.starterCranking then
            assert(sample.loops == 0, "long cranks must outlast the first audio sample")
            v.loop, v.loops = true, v.loops + 1
        else
            v.catches = v.catches + 1
        end
    end,
    stopSample = function(_, sample)
        assert(not g_isDedicatedServer)
        sample.playing = false
        local v = sample.vehicle
        if sample == v.spec_AdvancedDamageSystem.samples.starterCranking then v.loop = false end
    end
}
P.EffectRegistry[hard].handler.getCrankingDurationMs = function(v)
    assert(v.isServer)
    v.rolls = v.rolls + 1
    return 300
end
P.resolveEffect = function(v, id)
    if v.spec_AdvancedDamageSystem.effectRuntime[id] then
        -- Exercise the server's engagement decision with a guaranteed successful roll.
        return {id = id, value = id == engagement and 0 or v.hardValue or 2, metadata = {starter = true}}
    end
end
local function machine(id, isServer, localDriver)
    local cab = {controllerUserId = 11, isControlled = true, isEntered = localDriver}
    local spec = {startButtonHeld = false, batteryTerminalVoltageV = 12.0, adsDirtyFlag_breakdowns = 1,
        samples = {starterCranking = {}, starterCrankingEnd = {}}}
    local v = {isServer = isServer, isClient = true, spec_enterable = cab, spec_AdvancedDamageSystem = spec,
        loops = 0, catches = 0, starts = 0, attempts = 0, rolls = 0,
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
    P.initializeState(v)
    spec.samples.starterCranking.vehicle, spec.samples.starterCrankingEnd.vehicle = v, v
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

for _, id in ipairs({hard, failed}) do
    -- Local prediction and quick retries need no server round trip.
    requests, broadcasts, g_server = {}, {}, nil
    local localCab, _, localRuntime = machine(id, false, true)
    key(localCab, true)
    tick(localCab)
    assert(localCab.loop and #requests == 2 and requests[1].isHeld and requests[2].status == "CRANKING")
    key(localCab, false)
    assert(not localCab.loop and localRuntime.status == "IDLE" and #requests == 3)
    key(localCab, true)
    tick(localCab)
    assert(localCab.loop and localCab.loops == 2 and #requests == 5)
    E.new(localCab, id, "IDLE"):run(server)
    assert(not localCab.loop and localRuntime.preCrankVoltageV == nil and #requests == 5)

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
    assert(v.loop and runtime.status == "CRANKING" and #broadcasts == 1 and broadcasts[1].excluded == driver)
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

-- A dedicated server may also report isClient. It never uses the samples.
broadcasts, g_server, g_isDedicatedServer = {}, host, true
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

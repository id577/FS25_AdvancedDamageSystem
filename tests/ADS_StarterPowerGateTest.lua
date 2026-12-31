-- The electrical solver supplies the decision. Exercise starter admission,
-- catch and the native event relay between separate replicas.
math.clamp = function(value, min, max) return math.max(min, math.min(value, max)) end
MotorState = {OFF = 0, IGNITION = 2, STARTING = 3, ON = 4}
g_currentMission = {time = 10, missionInfo = {automaticMotorStartEnabled = false}}
AdvancedDamageSystem = {}
ADS_Electrical = {hasSufficientCrankPower = function(vehicle, requiredRpm)
    assert(vehicle.isServer, "only the server knows whether the donor can supply the starter")
    return vehicle.powered and (not requiredRpm or (vehicle.rpm or 225) >= requiredRpm)
end}
ADS_Factors = {recordEvent = function(vehicle) vehicle.attempts = vehicle.attempts + 1 end}
ADS_EffectSyncEvent = {send = function(vehicle, id, status)
    vehicle.effects[#vehicle.effects + 1] = {id = id, status = status}
end}

local requests, confirmations = 0, 0
local driver = {getIsServer = function() return false end, userId = 1}
local passenger = {getIsServer = function() return false end, userId = 2}
g_currentMission.userManager = {getUserIdByConnection = function(_, c) return c.userId end}
local server = {getIsServer = function() return true end}
local stateRequests, stateReplies, relays = 0, 0, 0
MotorStateEvent = {
    run = function(event, connection)
        if event.vehicle:getIsSynchronized() then event.vehicle:setMotorState(event.motorState, true) end
        -- Native FS relays even a rejected transition, excluding the sender.
        if not connection:getIsServer() then relays = relays + 1 end
    end,
    sendEvent = function(vehicle, state, skip)
        if skip then return end
        assert(state == MotorState.STARTING)
        if vehicle.isServer then stateReplies = stateReplies + 1 else stateRequests = stateRequests + 1 end
    end
}
MotorSetTurnedOnEvent = {
    run = function(event, connection)
        if event.vehicle:getIsSynchronized() then event.vehicle:startMotor(true) end
        if not connection:getIsServer() then confirmations = confirmations + 1 end
    end,
    sendEvent = function(vehicle, _, noEventSend)
        if noEventSend then return end
        if vehicle.isServer then confirmations = confirmations + 1 else requests = requests + 1 end
    end
}
Utils = {overwrittenFunction = function(original, wrapper)
    return function(event, ...) return wrapper(event, original, ...) end
end}
local hooks = {}
SpecializationUtil = {registerOverwrittenFunction = function(_, name, func) hooks[name] = func end}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehiclePerformance.lua")
local P = ADS_VehiclePerformance
P.registerOverwrittenFunctions({})
local hardStart = "ENGINE_HARD_START_MODIFIER"
P.resolveEffect = function(vehicle, id) return vehicle.resolved[id] end

local function makeVehicle(isServer, powered)
    local spec = {startButtonHeld = true, startButtonDown = true, batterySoc = 0.1,
        vehicleProfile = {featureValues = {["engine.fuelType"] = "diesel"}}}
    local vehicle = {
        isServer = isServer, powered = powered, state = MotorState.OFF,
        nativeStarts = 0, attempts = 0, effects = {}, resolved = {}, spec_AdvancedDamageSystem = spec,
        getIsADSExcluded = function(self) return self.excluded == true end,
        getIsAIActive = function(self) return self.automated == true end,
        getIsMotorStarted = function(self) return self.state == MotorState.ON end,
        getMotorState = function(self) return self.state end,
        spec_enterable = {controllerUserId = 1},
        getIsControlled = function() return true end,
        getIsSynchronized = function(self) return not self.unsynchronized end
    }
    P.initializeState(vehicle)
    function vehicle:setMotorState(state, skip)
        hooks.setMotorState(self, function(v, nextState, silent)
            if v.state ~= nextState then MotorStateEvent.sendEvent(v, nextState, silent) end
            v.state = nextState
        end, state, skip)
    end
    function vehicle:startMotor(noEventSend, passed)
        hooks.startMotor(self, function(v, skip)
            if v.state ~= MotorState.OFF and v.state ~= MotorState.IGNITION then return end
            MotorSetTurnedOnEvent.sendEvent(v, true, skip)
            v:setMotorState(MotorState.STARTING, true)
            v.nativeStarts = v.nativeStarts + 1
        end, noEventSend, passed)
    end
    return vehicle, spec
end

local function crank(vehicle, spec, status, remaining, total)
    vehicle.resolved[hardStart] = {id = hardStart, value = 2}
    local runtime = {status = status, timer = remaining, crankDurationMs = total, retainedSmokeMs = 0}
    spec.effectRuntime[hardStart] = runtime
    local handler = P.EffectRegistry[hardStart].handler
    handler.apply(vehicle, nil, handler)
    return runtime, spec.activeFunctions[hardStart]
end

local vehicle, spec = makeVehicle(true, false)
do
    local flat, state = makeVehicle(true, false)
    state.batterySoc, state.consumables = 0, {battery = {installed = true}}
    flat.resolved.ENGINE_FAILURE = {metadata = {starter = false}}
    assert(not P.getCanMotorRun(flat, function() return true end))
    P.onDepletedStarterInput(flat)
    assert(#flat.effects == 1 and flat.effects[1].id == "BREAKDOWN_SOUND"
        and flat.effects[1].status == "vehicle.starterDepleted", "early motor veto must still be audible")
    flat.resolved.ENGINE_FAILURE = nil
    for i = 1, 4 do flat:startMotor(false) end
    assert(#flat.effects == 1 and flat.nativeStarts == 0 and flat.attempts == 0)
    P.resetStarterAttempt(flat)
    flat:startMotor(false)
    assert(#flat.effects == 2 and flat.effects[2].status == "vehicle.starterDepleted")
    P.resetStarterAttempt(flat)
    state.consumables.battery.installed = false
    P.onDepletedStarterInput(flat)
    flat:startMotor(false)
    P.resetStarterAttempt(flat)
    state.consumables.battery.installed = true
    state.batteryTerminalsDisconnected = true
    ADS_Electrical.areBatteryTerminalsDisconnected = function() return true end
    P.onDepletedStarterInput(flat)
    flat:startMotor(false)
    state.batteryTerminalsDisconnected = false
    flat.powered = true
    P.onDepletedStarterInput(flat)
    flat:startMotor(false)
    assert(#flat.effects == 2 and flat.nativeStarts == 1, "missing, disconnected and donor-powered starts stay quiet")
    confirmations = 0
end
vehicle.resolved.STARTER_ENGAGEMENT_FAILURE_EFFECT = {value = 0}
local rolls = 0
math.random = function() rolls = rolls + 1 return 0.99 end
for _ = 1, 4 do vehicle:startMotor(false) end
assert(vehicle.nativeStarts == 0 and rolls == 0 and vehicle.attempts == 0,
    "an otherwise successful engagement roll cannot overcome insufficient current")
assert(#vehicle.effects == 1 and vehicle.effects[1].status == "vehicle.starterSolenoidClick",
    "the key sounds one refusal while held")
P.resetStarterAttempt(vehicle)
vehicle.powered = true
vehicle:startMotor(false)
assert(vehicle.state == MotorState.STARTING and vehicle.attempts == 1 and rolls == 1,
    "the next attempt uses the restored supply")

vehicle = makeVehicle(true, true)
AdvancedDamageSystem.flushInactiveSimulation = function(v) v.powered = false end
vehicle:startMotor(false)
assert(vehicle.nativeStarts == 0, "native start rechecks supply after settling pending electrical time")
AdvancedDamageSystem.flushInactiveSimulation = nil

for _, automated in ipairs({true, false}) do
    vehicle, spec = makeVehicle(true, false)
    vehicle.automated = automated
    spec.startButtonHeld, spec.startButtonDown = false, false
    g_currentMission.missionInfo.automaticMotorStartEnabled = not automated
    for _ = 1, 10 do vehicle:startMotor() end
    assert(vehicle.nativeStarts == 0 and vehicle.attempts == 0, "automatic requests use the same electrical gate")
end
g_currentMission.missionInfo.automaticMotorStartEnabled = false

vehicle, spec = makeVehicle(true, false)
vehicle:setMotorState(MotorState.STARTING)
assert(vehicle.state == MotorState.OFF, "direct STARTING request cannot bypass the electrical gate")
vehicle.excluded = true
vehicle:setMotorState(MotorState.STARTING)
assert(vehicle.state == MotorState.STARTING, "excluded vehicles retain the native path")

for _, cutoff in ipairs({"admission", "catch", "handoff"}) do
    vehicle, spec = makeVehicle(true, false)
    local status = cutoff == "handoff" and "PASSED" or "CRANKING"
    local total = cutoff ~= "admission" and 200 or nil
    local runtime, tick = crank(vehicle, spec, status, 100, total)
    if status == "PASSED" then spec.pendingCrankMs = total end
    tick(vehicle, 100)
    assert(vehicle.nativeStarts == 0 and runtime.status == "IDLE" and spec.pendingCrankMs == nil,
        "insufficient current at " .. cutoff .. " aborts the hard start")
    assert(#vehicle.effects == 1 and vehicle.effects[1].status == "IDLE", "aborted crank only sends cancellation")
end

do
    local v, s = makeVehicle(true, true)
    v.rpm = 112
    local runtime, tick = crank(v, s, "CRANKING", 200, 200)
    tick(v, 100)
    assert(runtime.status == "CRANKING", "the starter can turn below ignition speed")
    tick(v, 100)
    assert(runtime.status == "IDLE" and v.nativeStarts == 0 and not s.pendingCrankMs)
    assert(#v.effects == 1 and v.effects[1].status == "IDLE", "slow crank cannot publish a catch")
    v, s = makeVehicle(true, true)
    v.rpm = 112
    runtime, tick = crank(v, s, "CRANKING", 200, 200)
    tick(v, 100)
    v.rpm = 130
    tick(v, 100)
    assert(runtime.status == "PASSED", "recovered speed is checked at the catch")
    v.rpm = 118
    tick(v, ADS_Config.COMPONENTS.HARD_START.MOTOR_START_DELAY_MS)
    assert(v.nativeStarts == 1, "speed changes after ignition cannot undo a powered catch")
    v, s = makeVehicle(true, true)
    v.rpm = 112
    v:startMotor(false)
    assert(v.nativeStarts == 0 and v.attempts == 0, "warm native start also needs ignition speed")
    v.automated, s.startButtonHeld, s.startButtonDown = true, false, false
    v:startMotor(false)
    assert(v.nativeStarts == 0 and v.attempts == 0, "automation must not bypass ignition speed")
    v, s = makeVehicle(true, false)
    s.electricalConsumers = {STARTER = {voltageV = 7, isProspective = true}}
    runtime, tick = crank(v, s, "CRANKING", 30000, 31000)
    tick(v, 100)
    assert(runtime.status == "IDLE" and v.nativeStarts == 0, "loss of starter power stops even a long crank")
end

local replica, replicaSpec = makeVehicle(false, false)
vehicle = makeVehicle(true, false)
requests, confirmations = 0, 0
for _ = 1, 2 do replica:startMotor(false) end
assert(replica.nativeStarts == 0 and requests == 1, "remote driver waits for the server without repeating the request")
MotorSetTurnedOnEvent.run({vehicle = vehicle, turnedOn = true}, driver)
assert(vehicle.nativeStarts == 0 and confirmations == 0, "server refusal never relays a start")

P.resetStarterAttempt(vehicle)
vehicle.powered = true
MotorSetTurnedOnEvent.run({vehicle = vehicle, turnedOn = true}, driver)
assert(vehicle.nativeStarts == 1 and confirmations == 1, "server relays one confirmation of an accepted start")
replicaSpec.batteryTerminalsDisconnected = true -- stale client reading
MotorSetTurnedOnEvent.run({vehicle = replica, turnedOn = true}, server)
assert(replica.nativeStarts == 1 and requests == 1, "driver applies the server's decision without another request")

replica, replicaSpec = makeVehicle(false, false)
local runtime, tick = crank(replica, replicaSpec, "PASSED", 100, 200)
tick(replica, 100)
assert(replica.nativeStarts == 0 and runtime.status == "IDLE", "replica catch timer does not predict a native start")

g_currentMission.missionDynamicInfo = {isMultiplayer = true}
do
    local host, requester, observer = makeVehicle(true, false), makeVehicle(false, true), makeVehicle(false, false)
    local function direct(target, sender, state)
        MotorStateEvent.run({vehicle = target, motorState = state or MotorState.STARTING}, sender)
    end
    stateRequests, stateReplies = 0, 0
    direct(host, driver)
    assert(host.state == MotorState.OFF and relays == 0 and stateReplies == 0, "a vetoed STARTING must not be relayed")
    requester:setMotorState(MotorState.STARTING)
    requester:setMotorState(MotorState.STARTING)
    assert(requester.state == MotorState.OFF and stateRequests == 1, "direct requester waits for the server")
    host.powered = true
    direct(host, passenger)
    host.unsynchronized = true
    direct(host, driver)
    host.unsynchronized = false
    assert(host.state == MotorState.OFF and stateReplies == 0 and relays == 0)
    direct(host, driver)
    direct(host, driver)
    assert(host.state == MotorState.STARTING and stateReplies == 1 and relays == 0)
    direct(requester, server)
    direct(observer, server)
    assert(requester.state == host.state and observer.state == host.state and stateRequests == 1)
    local late = makeVehicle(false, false)
    late:setMotorState(MotorState.STARTING, true)
    assert(late.state == host.state and stateRequests == 1, "initial stream is a snapshot, not another request")
    direct(requester, server, MotorState.ON)
    direct(host, driver, MotorState.OFF)
    assert(requester.state == MotorState.ON and host.state == MotorState.OFF and relays == 1)
    for _, kind in ipairs({"excluded", "electric"}) do
        local other, s = makeVehicle(true, false)
        other.excluded = kind == "excluded"
        s.adsVehicleCapabilities = {isElectricVehicle = kind == "electric"}
        direct(other, driver)
        assert(other.state == MotorState.STARTING)
    end
    assert(relays == 3, "non-ADS motor states retain the native relay")
    local attachment = makeVehicle(true, true)
    attachment.state = MotorState.IGNITION
    attachment.getRootVehicle = function() return host end
    attachment.spec_enterable.controllerUserId = 2
    direct(attachment, driver)
    assert(attachment.state == MotorState.IGNITION, "the towing driver cannot take over an occupied cab")
    attachment.spec_enterable = nil
    direct(attachment, driver)
    assert(attachment.state == MotorState.STARTING and stateReplies == 2, "root driver can start a powered attachment")
    MotorSetTurnedOnEvent.run({vehicle = host, turnedOn = true}, passenger)
    assert(host.state == MotorState.OFF, "passengers cannot start the engine through the other native event")
end

for _, worker in ipairs({true, false}) do
    local host, s = makeVehicle(true, false)
    local client, cs = makeVehicle(false, false)
    host.automated, client.automated = worker, worker
    host.getIsControlled, client.getIsControlled = function() return false end, function() return false end
    s.startButtonHeld, s.startButtonDown, cs.startButtonHeld, cs.startButtonDown = false, false, false, false
    g_currentMission.missionInfo.automaticMotorStartEnabled = not worker
    requests, confirmations = 0, 0
    client:startMotor(true)
    host:startMotor(true)
    assert(confirmations == 0 and requests == 0 and client.nativeStarts == 0 and host.nativeStarts == 0)
    host.powered = true
    host:startMotor(true)
    host:startMotor(true)
    assert(host.nativeStarts == 1 and confirmations == 1, "server must publish one silent AI or power-demand start")
    MotorSetTurnedOnEvent.run({vehicle = client, turnedOn = true}, server)
    assert(client.state == MotorState.STARTING and client.nativeStarts == 1 and requests == 0)
end

print("ADS_StarterPowerGateTest: passed")

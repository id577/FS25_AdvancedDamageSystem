-- A host and a remote driver exchange delayed, ordered motor events.
-- FS25 rules reproduced: silent local starts/stops on cab exit and AI jobs,
-- no reply to the sender, and no new ON event from a motor that already runs.
-- Run: python tests/run_tests.py ADS_MotorStateSyncTest.lua
local function noop() end
math.clamp = function(x, lo, hi) return math.max(lo, math.min(hi, x)) end
Event = {new = function(mt) return setmetatable({}, mt) end}
Class = function(t) return {__index = t} end
InitEventClass, source, g_currentModDirectory = noop, noop, ""
ADS_Consumables = {registerMaintenanceState = noop}
ADS_VehicleState = {raiseDirty = noop}
ADS_Factors = {recordEvent = noop}
MotorState = {OFF = 1, IGNITION = 2, STARTING = 3, ON = 4}
g_currentMission = {time = 0, missionInfo = {}, missionDynamicInfo = {isMultiplayer = true}}
g_localPlayer = {userId = 11}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")
dofile("scripts/core/ADS_VehiclePerformance.lua")
local P, A = ADS_VehiclePerformance, AdvancedDamageSystem
ADS_Utils.connectionDrivesVehicle = function() return true end
ADS_ThrottleControl = {update = noop}
P.resolveEffect, P.isCrankPowerBlocked = noop, function() return false end
A.flushInactiveSimulation = nil
Utils = {overwrittenFunction = function(original, wrapper)
    return function(event, ...) return wrapper(event, original, ...) end
end}

local toClient = {getIsServer = function() return false end}
local toServer = {getIsServer = function() return true end}
local host, cab, queue, sent
local function post(target, fn) queue[#queue + 1] = {at = g_currentMission.time + 80, target = target, fn = fn} end
-- The sender is excluded from a relay, exactly as in FS25.
local function eventClass(apply)
    local class = {}
    class.run = function(event, connection)
        apply(event.vehicle, event)
        if connection == toClient then class.relays = (class.relays or 0) + 1 end
    end
    class.send = function(vehicle, event)
        local target = vehicle.isServer and cab or host
        sent[#sent + 1] = {from = vehicle, event = event}
        post(target, function()
            event.vehicle = target
            class.run(event, target.isServer and toClient or toServer)
        end)
    end
    return class
end
MotorSetTurnedOnEvent = eventClass(function(v, e) if e.turnedOn then v:startMotor(true) else v:stopMotor(true) end end)
MotorSetTurnedOnEvent.sendEvent = function(v, on, silent) if not silent then MotorSetTurnedOnEvent.send(v, {turnedOn = on}) end end
MotorStateEvent = eventClass(function(v, e) v:setMotorState(e.motorState, true) end)
MotorStateEvent.sendEvent = function(v, state, silent) if not silent then MotorStateEvent.send(v, {motorState = state}) end end
P.installMotorStartEventHook()

local function machine(isServer, electric)
    local v = {isServer = isServer, state = MotorState.OFF, ai = false, controlled = false, changes = 0,
        spec_enterable = {}, spec_motorized = {}, getIsSynchronized = function() return true end,
        spec_AdvancedDamageSystem = {batterySoc = 1, effectRuntime = {}, activeBreakdowns = {}, activeFunctions = {},
            adsVehicleCapabilities = {isElectricVehicle = electric}}}
    function v:getMotorState() return self.state end
    function v:getIsControlled() return self.controlled end
    function v:getIsAIActive() return self.ai end
    function v:getIsADSExcluded() return true end
    function v:getCanMotorRun() return true end
    function v:raiseActive() self.raised = true end
    function v:setMotorState(state, silent)
        if state == self.state then return end
        self.state, self.changes = state, self.changes + 1
        self.startedAt = g_currentMission.time
        MotorStateEvent.sendEvent(self, state, silent)
    end
    local function nativeStart(self, silent)
        if self.state < MotorState.STARTING then
            MotorSetTurnedOnEvent.sendEvent(self, true, silent)
            self:setMotorState(MotorState.STARTING, true)
        end
    end
    function v:startMotor(silent, ...) return P.startMotor(self, nativeStart, silent, ...) end
    function v:stopMotor(silent)
        if self.state >= MotorState.STARTING then
            MotorSetTurnedOnEvent.sendEvent(self, false, silent)
            self:setMotorState(MotorState.OFF, true)
        end
    end
    return v
end

local function enter(v)
    v.controlled = true
    A.onEnterVehicle(v, false)
    if g_currentMission.missionInfo.automaticMotorStartEnabled then v:startMotor(true) end
end
local function leave(v)
    v.controlled = false
    A.onLeaveVehicle(v, false)
    if g_currentMission.missionInfo.automaticMotorStartEnabled and not v.ai then v:stopMotor(true) end
end
local function job(v, active)
    v.ai = active
    if active then
        A.onAIJobStarted(v)
        v:startMotor(true)
    else
        A.onAIJobFinished(v)
        if not v.controlled then v:stopMotor(true) end
    end
    if v.isServer then post(cab, function() job(cab, active) end) end
end
local function run(ms)
    for _ = 1, ms / 20 do
        g_currentMission.time = g_currentMission.time + 20
        while queue[1] and queue[1].at <= g_currentMission.time do table.remove(queue, 1).fn() end
        if host.state == MotorState.STARTING and g_currentMission.time - host.startedAt > 1000 then
            host:setMotorState(MotorState.ON)
        end
        A.onUpdate(host, 20)
        A.onUpdate(cab, 20)
    end
end
local function remote(action, argument)
    action(cab, argument)
    post(host, function() action(host, argument) end)
end
local function toggle(v) if v.state >= MotorState.STARTING then v:stopMotor() else v:startMotor() end end
local function agree(state, label)
    assert(host.state == state and cab.state == state, label .. ": " .. host.state .. "/" .. cab.state)
    assert(not host.spec_AdvancedDamageSystem.motorStateConfirmationPending, label .. ": confirmation left pending")
end
local function session(auto, electric)
    g_currentMission.missionInfo.automaticMotorStartEnabled = auto
    queue, sent = {}, {}
    host, cab = machine(true, electric), machine(false, electric)
    remote(enter)
    run(400)
    if not auto then toggle(cab) end
    run(2000)
    agree(MotorState.ON, "boot")
end

for _, electric in ipairs({false, true}) do
    -- The driver starts a helper and gets out before the server's reply.
    session(true, electric)
    post(host, function() job(host, true) end)
    run(40)
    remote(leave)
    run(1000)
    agree(MotorState.ON, "helper start race")
    remote(enter)
    run(1000)
    agree(MotorState.ON, "return to a working cab")

    -- The driver stops a helper and gets out. The server keeps the motor running.
    session(false, electric)
    post(host, function() job(host, true) end)
    run(1000)
    post(host, function() job(host, false) end)
    run(40)
    remote(leave)
    run(1000)
    agree(MotorState.ON, "helper stop race")

    -- A request matching the server's state still gets an answer.
    session(false, electric)
    cab.state = MotorState.OFF
    toggle(cab)
    run(1000)
    agree(MotorState.ON, "start request on a running motor")
    toggle(cab)
    run(1000)
    agree(MotorState.OFF, "normal stop")
    run(1000)
    toggle(cab)
    run(2000)
    agree(MotorState.ON, "normal restart")

    -- An older reply can cross a stop request without reviving the motor.
    for gap = 20, 200, 20 do
        session(false, electric)
        remote(leave)
        run(1000)
        remote(enter)
        run(gap)
        toggle(cab)
        run(1000)
        agree(MotorState.OFF, "stop crossing a reply after " .. gap)
    end
end

-- Repeated actions in one frame share one event. Idle frames send nothing.
session(false)
sent = {}
for _ = 1, 5 do P.queueMotorStateConfirmation(host) end
assert(host.raised and #sent == 0, "the reply waits for the update")
local changes = cab.changes
run(1000)
assert(#sent == 1 and sent[1].from == host and cab.changes == changes, "one reply, no repeated state change")

-- Replicas and single player never queue a reply.
P.queueMotorStateConfirmation(cab)
g_currentMission.missionDynamicInfo.isMultiplayer = false
P.queueMotorStateConfirmation(host)
run(200)
assert(#sent == 1 and not cab.spec_AdvancedDamageSystem.motorStateConfirmationPending)

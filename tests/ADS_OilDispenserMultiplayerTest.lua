-- Two separate gun replicas. Only the requesting connection receives a reply.
-- Reorder both requests and replies and omit transient active updates.
local world = dofile("tests/ADS_DrumFixture.lua")
dofile("scripts/ADS_Utils.lua")
Class = function(t) return {__index = t} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
dofile("scripts/events/ADS_OilDispenserEvent.lua")
local E, O, D = ADS_OilDispenserEvent, ADS_OilBarrels, ADS_OilDispenser
local player = {rootNode = {x = 0}, farmId = 1, getIsInVehicle = function() return false end}
getHasShaderParameter = function() return false end
local target = world.pallet({places = 1, painted = true})
local function newGun()
    local cart = world.trolley("ADS_MOTOR_OIL_ORIGINAL", 20)
    local spec = cart[O.DISPENSER_SPEC]
    spec.chargeAh, spec.batteryFlag = 44, cart:getNextDirtyFlag()
    D.setChargeAh(cart, 44)
    local tool = {spec_tethered = {attachedHolder = {parent = cart}}, [O.GUN_SPEC] = {dirtyFlag = 1},
        owner = player, held = true, getCarryingPlayer = function(self) return self.owner end,
        getIsHeld = function(self) return self.held end, raiseActive = function() end, raiseDirtyFlags = function() end}
    return tool, tool[O.GUN_SPEC], cart
end
local client, pending, clientCart = newGun()
local server, running, source = newGun()
local secondServer, secondRunning = newGun()
local secondClient, secondPending = newGun()
local replacement, replacementSpec, replacementCart = newGun()
local sent, replies, notice, onServer
local function pack(event, connection)
    local stream = {}
    event:writeStream(stream, connection)
    return stream
end
local function receive(stream, connection)
    E.emptyNew():readStream(stream, connection)
    assert(stream.cursor == #stream)
end
local incoming = {getIsServer = function() return false end}
local outbound = {getIsServer = function() return true end}
incoming.sendEvent = function(self, event) table.insert(replies, pack(event, self)) end
outbound.sendEvent = function(self, event) table.insert(sent, pack(event, self)) end
g_currentMission = {connectionsToPlayer = {[incoming] = player},
    showBlinkingWarning = function(_, text) assert(not onServer) notice = text end}
ADS_MainsCord = {isPowerRequired = function() return true end, flushCharge = function() end,
    closeDispenserCharge = function() end}
ADS_Canisters.findPourTarget = function() return target, 1 end
g_client = {getServerConnection = function() return outbound end}
g_server, sent, replies = nil, {}, {}
NetworkUtil.getObjectId = function(node)
    if node.unsynchronized then return nil end
    if node == secondServer or node == secondClient then return 3 end
    assert(node == client or node == server or node == target)
    return node == target and 2 or 1
end
NetworkUtil.writeNodeObject = function(stream, node)
    NetworkUtil.writeNodeObjectId(stream, NetworkUtil.getObjectId(node))
end
NetworkUtil.readNodeObject = function(stream)
    local id = NetworkUtil.readNodeObjectId(stream)
    if id == 2 then return target end
    if id == 3 then return onServer and secondServer or secondClient end
    return onServer and server or client
end
local function deliverRequest(stream, connection)
    onServer, g_server = true, {}
    stream.cursor = nil
    receive(stream, connection or incoming)
    onServer, g_server = false, nil
end
local function request(i)
    local stream = table.remove(sent, i or 1)
    deliverRequest(stream)
    return stream
end
local function reply()
    notice = nil
    receive(table.remove(replies, 1), outbound)
end
local function press()
    O.requestGunPourStart(client)
    assert(pending.pourRequested and pending.pourRequestId)
    pending.triggerLocked = true
end
local function tickServer(ms)
    onServer, g_server = true, {}
    O.updateGunPourServer(server, ms)
    onServer, g_server = false, nil
end

-- An unregistered replica has no wire identity and must not latch the trigger.
client.unsynchronized = true
O.requestGunPourStart(client)
assert(#sent == 0 and not pending.pourRequested and pending.pourRequestId == nil)
client.unsynchronized = nil

-- Client has stale positive charge. A denial must release its local trigger
-- immediately, even when the charging update has not yet been delivered.
D.setChargeAh(source, 8.8)
D.setChargeSupply(source, true)
press()
request()
assert(not running.isPouring and #replies == 1)
reply()
assert(not pending.pourRequested and not pending.triggerLocked and notice == "ads_pump_batteryRecovering")
D.setChargeSupply(source, false)
press()
request()
reply()
assert(not pending.pourRequested and notice == "ads_pump_batteryEmpty")

-- The tool was stowed or changed hands before the start reached the server.
for _, state in ipairs({"stowed", "transferred"}) do
    server.held = state ~= "stowed"
    server.owner = state == "transferred" and {} or player
    press()
    request()
    reply()
    assert(not pending.pourRequested and not running.isPouring and notice == nil)
end
server.held, server.owner = true, player

-- A late battery update must not suppress the first press after sleep.
D.setChargeAh(clientCart, 8.8)
D.setChargeSupply(clientCart, true)
D.setChargeAh(source, 10)
press()
request()
assert(running.isPouring)
O.requestGunPourStop(client)
request()
D.setChargeAh(source, 8.8)
D.setChargeAh(clientCart, 44)

-- Denial A arrives after the release of A and the successful press B.
-- The old release must not stop B either. A nonterminal overflow warning
-- cannot end a different pour or release the latch.
press()
request()
O.requestGunPourStop(client)
D.setChargeAh(source, 44)
press()
request(2)
assert(running.isPouring)
request(1)
reply()
assert(pending.pourRequested and pending.triggerLocked and running.isPouring and notice == nil)
E.sendFeedback(incoming, O.GUN_FEEDBACK.OVERFLOW)
reply()
assert(pending.pourRequested and notice == "ads_canister_pour_overflow")
pending.isPouring = true
O.updateGunPourClient(client)
pending.isPouring = false
O.updateGunPourClient(client)
assert(pending.pourRequested, "old stream edge cannot end the new press")
O.requestGunPourStop(client)
request()
assert(not running.isPouring and #replies == 0)

-- Whole draw ends within one replication interval; the terminal message
-- is sufficient even with no positive activity update on the client.
D.setChargeAh(source, 8.8 + 0.1 * 20 / 288)
press()
request()
tickServer(1000)
assert(not running.isPouring and #replies == 1)
reply()
assert(not pending.pourRequested and notice == "ads_pump_batteryEmpty")
world.near(target:getFillUnitFillLevel(1), 0.1)

-- The target disappears silently, then the owner disconnects on a new pour.
D.setChargeAh(source, 44)
press()
local deletedTargetStart = request()
target.isDeleted = true
tickServer(100)
reply()
assert(not pending.pourRequested and not running.isPouring and notice == nil)
target.isDeleted = false
deliverRequest(deletedTargetStart)
assert(not running.isPouring and #replies == 0, "an automatic stop must not allow the same press to restart")
press()
request()
assert(running.isPouring and server:getCarryingPlayer() == player and server:getIsHeld())
local sourceBeforeDisconnect = O.getDispenserLiters(source)
local targetBeforeDisconnect = target:getFillUnitFillLevel(1)
local chargeBeforeDisconnect = source[O.DISPENSER_SPEC].chargeAh
g_currentMission.connectionsToPlayer[incoming] = nil
tickServer(1000)
assert(not running.isPouring and #replies == 0 and not running.pourConnection)
world.near(O.getDispenserLiters(source), sourceBeforeDisconnect, "disconnect leaves source fluid in place")
world.near(target:getFillUnitFillLevel(1), targetBeforeDisconnect, "disconnect stops the transfer")
world.near(source[O.DISPENSER_SPEC].chargeAh, chargeBeforeDisconnect, "disconnect does not discharge the pump")
O.requestGunPourStop(client)
request()
g_currentMission.connectionsToPlayer[incoming] = player

-- STOP can win the race with START, even with no previous pour running.
press()
O.requestGunPourStop(client)
local earlyStop = request(2)
local lateStart = request()
deliverRequest(earlyStop)
deliverRequest(lateStart)
tickServer(1000)
assert(not running.isPouring and #replies == 0, "STOP must keep a late START from running")
world.near(O.getDispenserLiters(source), sourceBeforeDisconnect)
world.near(source[O.DISPENSER_SPEC].chargeAh, chargeBeforeDisconnect)

-- START B arriving before STOP A replaces an active A. Old packets for A
-- cannot change B, and repeats of B must neither reset it nor restart it.
press()
local firstId = pending.pourRequestId
local firstStart = request()
assert(running.isPouring and running.serverRequestId == firstId)
E.sendFlowStep(client, 1)
request()
deliverRequest(firstStart)
assert(running.isPouring and running.flowStep == 1 and #replies == 0, "duplicate START must not reset flow or clear the latch")
O.requestGunPourStop(client)
press()
local secondId = pending.pourRequestId
local secondStart = request(2)
assert(running.isPouring and running.serverRequestId == secondId, "new press should replace the old pour")
request()
deliverRequest(firstStart)
assert(running.isPouring and running.serverRequestId == secondId and #replies == 0)
O.requestGunPourStop(client)
request()
deliverRequest(secondStart)
assert(not running.isPouring and #replies == 0)

-- Releasing B before its START still closes A, even with STOP A delayed.
press()
request()
O.requestGunPourStop(client)
press()
O.requestGunPourStop(client)
request(3)
assert(not running.isPouring)
request(2)
request()
assert(not running.isPouring and #replies == 0)

local function directRequest(gun, requestId, isStart, connection)
    E.sendPourRequest(gun, target, isStart, 1, 0, requestId)
    deliverRequest(table.remove(sent, 1), connection)
end

-- Each gun has its own sequence. A different tool cannot advance this gun
-- beyond the server's half-window, even if its client replica is recreated.
press()
local previousId = pending.pourRequestId
request()
O.requestGunPourStop(client)
request()
O.requestGunPourStart(secondClient)
assert(secondPending.pourRequestId == 1)
request()
assert(secondRunning.isPouring)
O.requestGunPourStop(secondClient)
request()
client, pending, clientCart = replacement, replacementSpec, replacementCart
press()
assert(pending.pourRequestId == previousId + 1, "press IDs follow the network gun across client recreation")
request()
assert(running.isPouring)
O.requestGunPourStop(client)
request()

-- Another tool can use the same serial without inheriting the first tool's
-- release. A separate connection cannot stop a pour it does not own.
directRequest(secondServer, secondId, true, incoming)
assert(secondRunning.isPouring and secondRunning.serverRequestId == secondId)
directRequest(secondServer, secondId, false, incoming)
assert(not secondRunning.isPouring)
local otherPlayer = {rootNode = player.rootNode, farmId = player.farmId, getIsInVehicle = player.getIsInVehicle}
local other = {getIsServer = incoming.getIsServer, sendEvent = incoming.sendEvent}
g_currentMission.connectionsToPlayer[other] = otherPlayer
press()
local ownerId = pending.pourRequestId
request()
server.owner = otherPlayer
directRequest(client, ownerId, false, other)
assert(running.isPouring and running.pourConnection == incoming and running.serverRequestId == ownerId)
server.owner = player
O.requestGunPourStop(client)
request()

-- A fresh connection has independent history. Wrap to 1 without allowing
-- a delayed START or STOP from before the wrap to replace the current pour.
secondServer.owner = otherPlayer
directRequest(secondServer, 65535, true, other)
assert(secondRunning.isPouring and secondRunning.serverRequestId == 65535)
directRequest(secondServer, 1, true, other)
assert(secondRunning.isPouring and secondRunning.serverRequestId == 1)
directRequest(secondServer, 65535, false, other)
directRequest(secondServer, 65535, true, other)
assert(secondRunning.isPouring and secondRunning.serverRequestId == 1)
directRequest(secondServer, 1, false, other)
directRequest(secondServer, 0, true, other)
assert(not secondRunning.isPouring and #replies == 0)

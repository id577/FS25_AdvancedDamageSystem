-- Separate server, operator and observer replicas. Pump events and gun
-- activity updates travel through the real serializers on independent queues.
local world = dofile("tests/ADS_DrumFixture.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/ADS_Units.lua")
dofile("scripts/items/ADS_UsedFluids.lua")
dofile("scripts/items/ADS_PushCart.lua")
dofile("scripts/items/ADS_DrumBung.lua")
dofile("scripts/items/ADS_OilDrainCart.lua")
dofile("scripts/items/ADS_OilGunHandTool.lua")
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
dofile("scripts/events/ADS_OilDrainCartEvent.lua")

local pump, hand, event = ADS_OilDrainCart, ADS_OilGunHandTool, ADS_OilDrainCartPumpEvent
local cfg = ADS_Config.OIL_DRAIN_CART
local gunSpec = ADS_OilBarrels.GUN_SPEC
local cartSpec = "spec_" .. g_currentModName .. ".adsOilDrainCart"
local carrierSpec = "spec_" .. g_currentModName .. ".adsPushCart"
local oil = world.ids.ADS_USED_OIL
local cartLiters = 20
local batteryCfg = ADS_Config.ELECTRICAL.DRAIN_CART_BATTERY
local reserveAh = batteryCfg.CAPACITY_AH * batteryCfg.RESERVE_SOC

CollisionFlag = {STATIC_OBJECT = 1, BUILDING = 2, TREE = 4, VEHICLE = 8, VEHICLE_FORK = 16,
    DYNAMIC_OBJECT = 32, TERRAIN = 64, ROAD = 128}
g_i18n.getText = function(_, key) return key == "ads_waste_pump_target" and "Drum %d: %s/%s %s" or key end
ADS_MainsCord = {isPowerRequired = function() return true end, flushCharge = function() end}
function entityExists(node) return node ~= nil end
function getParent() return 0 end
function getHasShaderParameter() return false end
function worldToLocal(node, x, y, z) return x - node.x, y, z end

-- The gun uses floats for its display. Store these as distinctly typed
-- entries, like the fixture's integer, boolean and node ID streams.
function streamWriteFloat32(stream, value) stream[#stream + 1] = {value, "float"} end
function streamReadFloat32(stream)
    stream.cursor = (stream.cursor or 0) + 1
    local entry = stream[stream.cursor]
    assert(entry ~= nil and entry[2] == "float")
    return entry[1]
end

local function extendContainer(container)
    function container:getFillUnits() return self.spec_fillUnit.fillUnits end
    function container:getFillUnitFreeCapacity(index)
        return self:getFillUnitCapacity(index) - self:getFillUnitFillLevel(index)
    end
    function container:getFillUnitSupportsToolTypeAndFillType(index, _, fillType)
        return self:getFillUnitSupportsFillType(index, fillType)
    end
    container.isAddedToPhysics = true
    return container
end

local function newPlayer()
    return {rootNode = {x = 0}, farmId = 1, getIsInVehicle = function() return false end,
        getHeldHandTool = function(self) return self.held end,
        targeter = {getLastLookRay = function() return 0, 0, 0, 1, 0, 0 end}}
end

local function newReplica(isServer)
    local cart = extendContainer(world.container({{capacity = 65, fillLevel = cartLiters, fillType = oil,
        supportedFillTypes = {[oil] = true}}}, isServer))
    cart[cartSpec] = {phase = 0, batteryFlag = cart:getNextDirtyFlag(), chargeAh = batteryCfg.CAPACITY_AH}
    cart[carrierSpec] = {gunHoseStart = {x = 0.5}}
    local pallet = extendContainer(world.pallet({places = 1, painted = true, isServer = isServer}))
    local collider = ADS_BarrelPallet.getWasteDrumCollider(pallet, 1)
    assert(collider ~= nil)
    collider.x, pallet.rootNode.x = 1, 1
    local player = newPlayer()
    local gun = {isServer = isServer, isClient = not isServer, owner = player, [gunSpec] = {dirtyFlag = 1},
        spec_tethered = {maximumRange = 6, attachedHolder = {parent = cart, holderNode = {x = 0.5}}},
        getCarryingPlayer = function(self) return self.owner end,
        getIsHeld = function(self) return self.owner ~= nil and self.owner.held == self end,
        getIsSynchronized = function() return true end,
        raiseActive = function() end, raiseDirtyFlags = function() end}
    player.held = gun
    local peer = {gun = gun, cart = cart, pallet = pallet, player = player, spec = gun[gunSpec], warnings = {}}
    peer.mission = {connectionsToPlayer = {}, accessHandler = {canPlayerAccess = function() return true end},
        getNodeObject = function(_, node) return node == pallet.rootNode and pallet or nil end,
        showBlinkingWarning = function(_, warning)
            assert(not isServer, "the server must send feedback to the requesting client")
            peer.warnings[#peer.warnings + 1] = warning
        end}
    return peer
end

local current
NetworkUtil.getObjectId = function(node)
    if node == current.gun then return 1 end
    if node == current.pallet then return 2 end
    assert(node == nil, "the stream may only reference objects known to the sending replica")
    return 0
end
NetworkUtil.writeNodeObject = function(stream, node)
    NetworkUtil.writeNodeObjectId(stream, NetworkUtil.getObjectId(node))
end
NetworkUtil.readNodeObject = function(stream)
    local id = NetworkUtil.readNodeObjectId(stream)
    if id == 1 then return current.gun end
    if id == 2 then return current.pallet end
    assert(id == 0)
end
function raycastAll(_, _, _, _, _, _, _, callback, context)
    local pallet = current.pallet
    local collider = ADS_BarrelPallet.getWasteDrumCollider(pallet, 1)
    context[callback](context, pallet.rootNode, collider.x, 0, 0, 1, 0, 1, 0, 0, collider)
end

local function newSession(oneWayMs)
    g_currentMission, g_client = nil, nil
    local server, owner, observer = newReplica(true), newReplica(false), newReplica(false)
    observer.player.held = nil
    observer.gun.owner = newPlayer()
    observer.gun.owner.held = observer.gun
    local session = {server = server, owner = owner, observer = observer, packets = {}, time = 0}
    function session:use(peer)
        current, g_time, g_currentMission = peer, self.time, peer.mission
        g_server = peer == server and server or nil
        g_localPlayer = peer ~= server and peer.player or nil
        g_client = peer ~= server and peer.client or nil
    end
    local function connect(peer, serverPlayer)
        local toServer = {getIsServer = function() return true end}
        local toClient = {getIsServer = function() return false end}
        local function queue(connection, message, destination, receivingConnection)
            local stream = {}
            message:writeStream(stream, connection)
            session.packets[#session.packets + 1] = {stream = stream, arrivesAt = session.time + oneWayMs,
                destination = destination, connection = receivingConnection}
        end
        function toServer:sendEvent(message) queue(self, message, server, toClient) end
        function toClient:sendEvent(message) queue(self, message, peer, toServer) end
        server.mission.connectionsToPlayer[toClient] = serverPlayer
        peer.toServer, peer.toClient = toServer, toClient
        peer.client = {getServerConnection = function() return toServer end}
    end
    connect(owner, server.player)
    connect(observer, newPlayer())
    function session:take()
        return assert(table.remove(self.packets, 1), "expected a pump event on the wire")
    end
    function session:receive(packet)
        self:use(packet.destination)
        packet.stream.cursor = nil
        event.emptyNew():readStream(packet.stream, packet.connection)
        assert(packet.stream.cursor == #packet.stream, "pump event reader left unread data")
    end
    function session:deliverDue()
        while self.packets[1] ~= nil and self.packets[1].arrivesAt <= self.time do
            self:receive(self:take())
        end
    end
    function session:input(value)
        self:use(owner)
        hand.onPourAction(owner.gun, nil, value)
        if value > 0 then
            assert(owner.spec.pourRequested and owner.spec.wastePumpRequest, "a valid press must send START")
            return assert(owner.spec.wastePumpRequest.requestId)
        end
    end
    function session:tickOwner()
        self:use(owner)
        pump.updatePumpClient(owner.gun, owner.cart)
    end
    function session:tickServer(dt)
        self:use(server)
        pump.updatePumpServer(server.gun, dt)
    end
    function session:advance(ms)
        local endAt = self.time + ms
        while self.time < endAt do
            local step = math.min(endAt - self.time, 25)
            self.time = self.time + step
            self:deliverDue()
            self:tickServer(step)
            self:tickOwner()
            self:deliverDue()
        end
    end
    function session:writeActivity()
        self:use(server)
        local stream = {}
        hand.onWriteUpdateStream(server.gun, stream, owner.toClient, server.spec.dirtyFlag)
        return stream
    end
    function session:readActivity(stream, peer)
        self:use(peer)
        stream.cursor = nil
        hand.onReadUpdateStream(peer.gun, stream, self.time, peer.toServer)
        assert(stream.cursor == #stream, "gun activity reader left unread data")
    end
    return session
end

local function assertCurrent(spec, id)
    assert(spec.pourRequested and spec.wastePumpRequest ~= nil and spec.wastePumpRequest.requestId == id,
        "the current trigger hold was cleared or replaced")
end

local function assertReleased(spec)
    assert(not spec.pourRequested and spec.wastePumpRequest == nil, "the trigger hold survived its terminal event")
end

-- Sustain a press past the lease with no visual updates at all. The owner
-- must acknowledge, renew and release solely through the event connection.
for _, rtt in ipairs({0, 100, 160, 200, 300, 400, 900}) do
    local net = newSession(rtt / 2)
    local owner, server = net.owner, net.server
    local id = net:input(1)
    net:deliverDue()
    net:advance(rtt / 2)
    net:advance(rtt / 2)
    assertCurrent(owner.spec, id)
    assert(owner.spec.wastePumpRequest.acknowledged, "no START acknowledgement at " .. rtt .. " ms RTT")
    assert(not owner.spec.isPouring and not net.observer.spec.isPouring)
    net:advance(cfg.PUMP_REQUEST_TIMEOUT_MS * 2)
    assertCurrent(owner.spec, id)
    assert(server.spec.isPouring and server.spec.wastePump.requestId == id)
    local transferred = server.pallet:getFillUnitFillLevel(1)
    assert(transferred > 0)
    world.near(server.cart:getFillUnitFillLevel(1) + transferred, cartLiters)
    world.near(owner.cart:getFillUnitFillLevel(1), cartLiters)
    net:input(0)
    net:deliverDue()
    net:advance(rtt / 2)
    assertReleased(owner.spec)
    assert(not server.spec.isPouring and server.spec.wastePump == nil)
    assert(#owner.warnings == 0 and #net.observer.warnings == 0)
end

-- Reproduce the original race on the same timeline as the 150 ms aim check.
-- Two packets from A straddle that check while B is waiting for its own reply.
for _, rtt in ipairs({160, 200, 300, 400}) do
    local net = newSession(rtt / 2)
    local owner, server = net.owner, net.server
    net:input(1)
    net:advance(rtt / 2)
    local active = net:writeActivity()
    net:input(0)
    net:advance(rtt / 2)
    local inactive = net:writeActivity()
    local id = net:input(1)
    net:readActivity(active, owner)
    net:advance(150)
    net:readActivity(inactive, owner)
    net:advance(300)
    assertCurrent(owner.spec, id)
    assert(server.spec.wastePump.requestId == id and owner.spec.wastePumpRequest.acknowledged)
    net:input(0)
    net:advance(rtt / 2)
    assert(not server.spec.isPouring)
end

-- Two operators on separate guns aim at the last 0.375 L of the same drum.
-- Both can start, and each pays only for the amount their server step added.
for _, reverse in ipairs({false, true}) do
    local a, b = newSession(0), newSession(0)
    local first, second = reverse and b or a, reverse and a or b
    local drum = a.server.pallet
    b.server.pallet = drum
    b.server.mission.connectionsToPlayer = a.server.mission.connectionsToPlayer
    a.server.mission.connectionsToPlayer[b.owner.toClient] = b.server.player
    drum:addFillUnitFillLevel(1, 1, 199.625, oil)
    for _, net in ipairs({a, b}) do
        net:input(1)
        net:deliverDue()
        assert(net.owner.spec.wastePumpRequest.acknowledged)
    end
    for _, net in ipairs({first, second}) do
        net.time = cfg.PUMP_STEP_MS
        net:tickServer(cfg.PUMP_STEP_MS)
        net:deliverDue()
        local moved = net == first and 0.25 or 0.125
        world.near(net.server.cart:getFillUnitFillLevel(1), cartLiters - moved)
        world.near(net.server.cart[cartSpec].chargeAh, batteryCfg.CAPACITY_AH - moved / 60)
    end
    first.time = 2 * cfg.PUMP_STEP_MS
    first:tickServer(cfg.PUMP_STEP_MS)
    first:deliverDue()
    assertReleased(first.owner.spec)
    assertReleased(second.owner.spec)
    world.near(drum:getFillUnitFillLevel(1), 200)
    world.near(first.server.cart:getFillUnitFillLevel(1), cartLiters - 0.25)
    first:input(1)
    first:deliverDue()
    assertReleased(first.owner.spec)
    assert(first.owner.warnings[1] == "ads_waste_pump_full" and #second.owner.warnings == 0)
end

-- A rapid press/release/press can leave both the old ACK and both old visual
-- states in flight. None of those messages may acknowledge or release B.
for _, stopFirst in ipairs({true, false}) do
    local net = newSession(0)
    local owner, server, observer = net.owner, net.server, net.observer
    local inactiveA = net:writeActivity()
    local idA = net:input(1)
    local startA = net:take()
    net:receive(startA)
    local ackA = net:take()
    assert(ackA.destination == owner)
    local activeA = net:writeActivity()
    net:readActivity(activeA, observer)
    assert(observer.spec.isPouring and observer.spec.wastePumpRequest == nil)

    net:input(0)
    local stopA = net:take()
    local idB = net:input(1)
    assert(idB ~= idA, "consecutive presses need distinct request IDs")
    local startB = net:take()
    if stopFirst then
        net:receive(stopA)
        net:deliverDue()
        assert(not server.spec.isPouring)
        inactiveA = net:writeActivity()
    end
    net:readActivity(inactiveA, observer)
    assert(not observer.spec.isPouring)
    net:receive(startB)
    local ackB = net:take()
    if not stopFirst then
        net:receive(stopA)
        assert(server.spec.isPouring and server.spec.wastePump.requestId == idB)
    end

    net:readActivity(activeA, owner)
    net:tickOwner()
    assert(owner.spec.isPouring and not owner.spec.wastePumpRequest.acknowledged,
        "an old visual start cannot acknowledge the new press")
    net.time = cfg.PUMP_AIM_INTERVAL_MS
    net:readActivity(inactiveA, owner)
    net:tickOwner()
    assert(not owner.spec.isPouring)
    assertCurrent(owner.spec, idB)
    net:receive(ackA)
    assertCurrent(owner.spec, idB)
    assert(not owner.spec.wastePumpRequest.acknowledged, "the previous ACK cannot acknowledge the new press")
    net:receive(ackB)
    net:receive(ackA)
    net:receive(ackB)
    assert(owner.spec.wastePumpRequest.acknowledged)
    net.time = net.time + cfg.PUMP_AIM_INTERVAL_MS
    net:tickOwner()
    assertCurrent(owner.spec, idB)
    net:deliverDue()

    local activeB = server.spec.wastePump
    net.time = net.time + 25
    local expiresAt = activeB.expiresAt
    net:receive(startA)
    net:receive(stopA)
    net:receive(startB)
    net:use(owner)
    event.sendRequest(owner.gun, event.ACTION.RENEW, nil, nil, idA)
    net:deliverDue()
    assertCurrent(owner.spec, idB)
    assert(server.spec.wastePump == activeB and activeB.requestId == idB and activeB.expiresAt == expiresAt,
        "delayed or duplicate events changed the active lease")
    assert(#owner.warnings == 0)

    net:input(0)
    net:deliverDue()
    assert(not server.spec.isPouring)
    net:receive(startB)
    net:deliverDue()
    assert(not server.spec.isPouring, "replaying a completed START reopened the pump")
end

-- Even if STOP overtakes START, the released press cannot turn on the pump
-- after the owner has already moved on.
do
    local net = newSession(0)
    local owner, server = net.owner, net.server
    net:input(1)
    local delayedStart = net:take()
    net:input(0)
    net:receive(net:take())
    net:receive(delayedStart)
    net:deliverDue()
    assertReleased(owner.spec)
    assert(not server.spec.isPouring and server.spec.wastePump == nil)
    world.near(server.cart:getFillUnitFillLevel(1), cartLiters)
    local id = net:input(1)
    net:deliverDue()
    assertCurrent(owner.spec, id)
    assert(owner.spec.wastePumpRequest.acknowledged and server.spec.wastePump.requestId == id)
    net:input(0)
    net:deliverDue()
end

-- The server can finish before the first active visual update. FINISH must
-- release the trigger with either reply order, and duplicates cannot revive it.
for _, finishFirst in ipairs({false, true}) do
    local net = newSession(0)
    local owner, server = net.owner, net.server
    server.cart:getFillUnitByIndex(1).fillLevel = 0.1
    net:input(1)
    net:receive(net:take())
    local ack = net:take()
    net.time = cfg.PUMP_STEP_MS
    net:tickServer(cfg.PUMP_STEP_MS)
    local finish = net:take()
    assert(finish.destination == owner and not server.spec.isPouring)
    world.near(server.pallet:getFillUnitFillLevel(1), 0.1)
    if not finishFirst then
        net:receive(ack)
        assert(owner.spec.wastePumpRequest.acknowledged)
    end
    net:receive(finish)
    assertReleased(owner.spec)
    net:receive(ack)
    net:receive(finish)
    assertReleased(owner.spec)
    assert(not owner.spec.isPouring and #net.packets == 0)
end

-- A stale charge reading allows a local press. The server sends a refusal to
-- the owner. An old denial must stay silent once the next press is active.
do
    local net = newSession(0)
    local owner, server = net.owner, net.server
    ADS_PumpBattery.setChargeAh(server.cart, reserveAh)
    net:input(1)
    net:receive(net:take())
    local denial = net:take()
    assert(denial.destination == owner and not server.spec.isPouring)
    net:receive(denial)
    assertReleased(owner.spec)
    assert(owner.warnings[1] == "ads_drainCart_batteryEmpty")
    net:receive(denial)
    assert(#owner.warnings == 1, "duplicate refusal repeated the warning")
    world.near(server.cart:getFillUnitFillLevel(1), cartLiters)

    net:input(1)
    net:receive(net:take())
    local lateDenial = net:take()
    net:input(0)
    ADS_PumpBattery.setChargeAh(server.cart, batteryCfg.CAPACITY_AH)
    local id = net:input(1)
    net:deliverDue()
    assertCurrent(owner.spec, id)
    assert(owner.spec.wastePumpRequest.acknowledged and server.spec.isPouring)
    net:receive(lateDenial)
    assertCurrent(owner.spec, id)
    assert(#owner.warnings == 1 and #net.observer.warnings == 0)
    net:input(0)
    net:deliverDue()
end

-- Recovery may have completed on the server before the next charge snapshot.
-- Keep renewing through stale hints, but let the server reject a genuine lock.
do
    local net = newSession(200)
    local owner, server = net.owner, net.server
    local function recovering(cart)
        ADS_PumpBattery.setChargeAh(cart, reserveAh)
        ADS_PumpBattery.setChargeSupply(cart, true)
    end
    recovering(server.cart)
    local stale = {}
    ADS_PumpBattery.writeStream(stale, server.cart[cartSpec])
    ADS_PumpBattery.readStream(stale, owner.cart)
    assert(owner.cart[cartSpec].charging and owner.cart[cartSpec].restartBlocked)
    ADS_PumpBattery.setChargeAh(server.cart, reserveAh + 0.3)
    local id = net:input(1)
    net:advance(1200)
    assertCurrent(owner.spec, id)
    assert(owner.spec.wastePumpRequest.acknowledged and server.spec.isPouring)
    assert(server.pallet:getFillUnitFillLevel(1) > 0 and #owner.warnings == 0)
    net:input(0)
    net:advance(200)
    assert(not server.spec.isPouring)
    recovering(server.cart)
    local level = server.pallet:getFillUnitFillLevel(1)
    net:input(1)
    net:advance(400)
    assertReleased(owner.spec)
    assert(not server.spec.isPouring and #owner.warnings == 0, "the current hint already states the refusal")
    world.near(server.pallet:getFillUnitFillLevel(1), level)
end

-- With the connection still registered, losing the release and all
-- heartbeats must stop both transfer and battery debit at the lease deadline.
do
    local net = newSession(0)
    local owner, server = net.owner, net.server
    local id = net:input(1)
    net:deliverDue()
    assert(owner.spec.wastePumpRequest.acknowledged and server.spec.isPouring)
    net.time = cfg.PUMP_STEP_MS
    net:tickServer(cfg.PUMP_STEP_MS)
    local liters = server.cart:getFillUnitFillLevel(1)
    local charge = server.cart[cartSpec].chargeAh
    assert(liters < cartLiters and charge < batteryCfg.CAPACITY_AH)
    net.time = server.spec.wastePump.expiresAt
    net:tickServer(cfg.PUMP_STEP_MS)
    assertCurrent(owner.spec, id)
    assert(not server.spec.isPouring and server.spec.wastePump == nil)
    world.near(server.cart:getFillUnitFillLevel(1), liters)
    world.near(server.cart[cartSpec].chargeAh, charge)
    local finish = net:take()
    assert(finish.destination == owner)
    net:receive(finish)
    assertReleased(owner.spec)
end

-- A second peer can see the gun and drum IDs but cannot operate the owner's
-- lease. A disconnect ends the flow immediately. A lost ACK separately
-- expires on the client.
do
    local net = newSession(0)
    local owner, server, observer = net.owner, net.server, net.observer
    local id = net:input(1)
    net:receive(net:take())
    local lostAck = net:take()
    local active = server.spec.wastePump
    local expiresAt = active.expiresAt
    net.time = cfg.PUMP_AIM_INTERVAL_MS
    net:use(observer)
    event.sendRequest(observer.gun, event.ACTION.START, observer.pallet, 1, id + 1)
    event.sendRequest(observer.gun, event.ACTION.RENEW, nil, nil, id)
    event.sendRequest(observer.gun, event.ACTION.STOP, nil, nil, id)
    net:deliverDue()
    assert(server.spec.wastePump == active and active.expiresAt == expiresAt,
        "another client changed the operator's lease")
    assertCurrent(owner.spec, id)
    assert(not owner.spec.wastePumpRequest.acknowledged and #owner.warnings == 0)

    net:tickServer(cfg.PUMP_STEP_MS)
    local liters = server.cart:getFillUnitFillLevel(1)
    local charge = server.cart[cartSpec].chargeAh
    assert(liters < cartLiters and charge < batteryCfg.CAPACITY_AH)
    server.mission.connectionsToPlayer[owner.toClient] = nil
    net.time = expiresAt - 1
    net:tickServer(cfg.PUMP_STEP_MS)
    assert(not server.spec.isPouring and server.spec.wastePump == nil)
    assert(#net.packets == 0, "server replied to a disconnected client")
    world.near(server.cart:getFillUnitFillLevel(1), liters)
    world.near(server.cart[cartSpec].chargeAh, charge)

    net.time = owner.spec.wastePumpRequest.acknowledgeBy
    net:tickOwner()
    assertReleased(owner.spec)
    net:deliverDue()
    net:receive(lostAck)
    assertReleased(owner.spec)
    assert(#owner.warnings == 0 and #observer.warnings == 0)
end

print("ADS_WastePumpMultiplayerTest: PASS")

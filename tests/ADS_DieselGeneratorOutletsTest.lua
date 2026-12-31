-- The DG7500 and stationary outlet banks share the heater and appliance socket protocol.
-- Exercise movement, separate heating and cord state, joining, and restoring.
g_currentModName, g_currentModDirectory, g_dedicatedServer = "ADS", "", {}
local CORD_SPEC = "spec_ADS.adsMainsCord"

local function node(x, parent)
    return {x = x, parent = parent}
end

function getWorldTranslation(n) return n.x + (n.parent and getWorldTranslation(n.parent) or 0), 0, 0 end
function entityExists(n) return n ~= nil end
function localToWorld(n, x, y, z) return n.x + x, y, z end
function worldToLocal(n, x, y, z) return x - n.x, y, z end

local function object(x, id, server)
    return {
        rootNode = node(x), id = id, isServer = server, isClient = not server,
        getUniqueId = function(self) return "saved-" .. self.id end,
        getIsSynchronized = function() return true end,
        getLastSpeed = function(self) return self.speed or 0 end,
        raiseActive = function() end,
        getNextDirtyFlag = function(self)
            self.nextDirtyFlag = (self.nextDirtyFlag or 0) + 1
            return self.nextDirtyFlag
        end,
        raiseDirtyFlags = function(self, flag)
            self.lastDirtyFlag = flag
            self.dirtyCount = (self.dirtyCount or 0) + 1
        end
    }
end

local function person(x, id)
    local player = object(x, id)
    player.getIsInVehicle = function() return false end
    player.getHeldHandTool = function() return nil end
    player.getAreHandsHoldingObject = function() return false end
    return player
end

local player, guest = person(0, 10), person(0, 11)
local server = {getIsServer = function() return true end}
local remote = {getIsServer = function() return false end}
g_currentMission = {
    isMissionStarted = true, missionInfo = {timeScale = 1},
    accessHandler = {canPlayerAccess = function(_, target, user)
        return target.access == nil or user == target.access
    end},
    playerSystem = {
        getPlayerByRootNode = function(_, root)
            if root == player.rootNode then return player end
            if root == guest.rootNode then return guest end
        end,
        getPlayerByConnection = function(_, connection)
            if connection == remote then return player end
        end
    }
}

ADS_ServicePoints = {
    getHeaterSocketOffset = function() return 0 end,
    getOffsetPosition = function(vehicle) return getWorldTranslation(vehicle.rootNode) end
}
ADS_VehicleProfile = {hasEngineBlockHeater = function(vehicle) return vehicle.hasHeater end}
ADS_Thermal = {
    getEngineBlockHeaterSource = function(vehicle) return vehicle.heater end,
    connectEngineBlockHeater = function(vehicle, socket)
        if vehicle.heater ~= nil or vehicle.running then return false end
        vehicle.heater = socket
        return true
    end,
    disconnectEngineBlockHeater = function(vehicle, socket)
        if vehicle.heater == socket then vehicle.heater = nil end
    end,
    getEngineBlockHeaterLoadKW = function(vehicle)
        assert(vehicle.heater ~= nil)
        return 1.5
    end
}
local rechargeCalls = 0
ADS_MobileCharger = {
    flushOutput = function(vehicle) assert(vehicle.isServer, "settle the old supply only on the server") end,
    rechargeServer = function() rechargeCalls = rechargeCalls + 1 end,
    getMainsLoadKW = function() return 0.6 end
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_PowerOutlet.lua")
dofile("scripts/items/ADS_PumpBattery.lua")
dofile("scripts/items/ADS_MainsCord.lua")
local Outlet, Cord = ADS_PowerOutlet, ADS_MainsCord

local function vehicleWithHeater(id)
    local vehicle = object(2, id, true)
    vehicle.spec_AdvancedDamageSystem = {}
    vehicle.hasHeater = true
    vehicle.getIsMotorStarted = function(self) return self.running end
    vehicle.getIsADSExcluded = function() return false end
    vehicle.size = {width = 2, length = 2}
    return vehicle
end

local function appliance(id, isServer)
    local cart = object(0, id, isServer)
    cart[CORD_SPEC] = {cordOutlet = cart.rootNode, plugPoint = cart.rootNode, dirtyFlag = 1}
    cart["spec_ADS.adsMobileCharger"] = {}
    return cart
end

local function installSockets(generator)
    local a = Outlet.mountOnGenerator(generator, 1, node(0, generator.rootNode), nil, "")
    local b = Outlet.mountOnGenerator(generator, 2, node(0.1, generator.rootNode), nil, "")
    Outlet.onFinalizePlacement(a)
    Outlet.onFinalizePlacement(b)
    return a, b
end

local generator, tractor, cart = object(0, 1, true), vehicleWithHeater(2), appliance(3, true)
generator.access = player
local first, second = installSockets(generator)
assert(Outlet.getSocketOwner(first) == generator and Outlet.getGeneratorOutlet(generator, 2) == second)
assert(not Outlet.requestServer(first, guest, "take"))
assert(Outlet.requestServer(first, player, "take") and generator.lastDirtyFlag == first.adsPowerOutlet.dirtyFlag)
assert(not Outlet.requestServer(second, player, "take"), "only one free plug in hand per player")
player.rootNode.x = 2
assert(Outlet.requestServer(first, player, "connect", tractor))
assert(tractor.heater == nil and Outlet.getConnectedOutlet(tractor) == first)
player.rootNode.x = 0

local byId = {}
local function put(stream, value) stream[#stream + 1] = value return value end
local function take(stream)
    stream.index = (stream.index or 0) + 1
    assert(stream[stream.index] ~= nil)
    return stream[stream.index]
end
streamReadBool, streamWriteBool, streamReadUIntN, streamWriteUIntN = take, put, take, put
NetworkUtil = {
    writeNodeObject = function(stream, endpoint) put(stream, endpoint.id) end,
    writeNodeObjectId = put, readNodeObjectId = take,
    readNodeObject = function(stream) return byId[take(stream)] end,
    getObject = function(id) return byId[id] end
}
function Class(class) return {__index = class} end
function InitEventClass() end
Event = {new = function(mt) return setmetatable({}, mt) end}
dofile("scripts/events/ADS_PowerOutletEvent.lua")
dofile("scripts/events/ADS_MobileChargerEvent.lua")

local function deliver(event, receiver)
    local stream = {}
    event:writeStream(stream, server)
    event:readStream(stream, receiver)
    assert(stream.index == #stream)
end

byId[generator.id], byId[tractor.id], byId[cart.id] = generator, tractor, cart
local lead = ADS_PowerOutletEvent.emptyNew()
lead.placeable, lead.action = second, "take"
deliver(lead, server)
assert(Outlet.getHeldOutlet(player) == nil)
deliver(lead, remote)
assert(Outlet.getHeldOutlet(player) == second and generator.lastDirtyFlag == second.adsPowerOutlet.dirtyFlag)
lead.action = "return"
deliver(lead, remote)
assert(Outlet.getHeldOutlet(player) == nil and Outlet.getConnectedOutlet(tractor) == first)

assert(Cord.requestServer(cart, player, "take"))
assert(Cord.blocksMovement(cart), "a loose cord still keeps the cart in place")
assert(not Cord.requestServer(cart, player, "plug", first), "heater occupies only the first socket")
local plug = ADS_MobileChargerEvent.emptyNew()
plug.appliance, plug.action, plug.outlet = cart, "plug", second
deliver(plug, remote)
assert(Cord.getOutlet(cart) == second and not Cord.getIsPowered(cart))
assert(Cord.getIsOut(cart) and not Cord.blocksMovement(cart))
assert(Cord.getCanBePickedUp(cart, function() return true end))
assert(Cord.getIsEnterable(cart, function() return true end))
assert(not Cord.getCanBePickedUp(cart, function() return false end), "native pickup restrictions still apply")
assert(Outlet.getLoadKW(first) == 0 and Outlet.getLoadKW(second) == 0)

for _, outlet in ipairs({first, second}) do Outlet.setPowered(outlet, true) end
assert(tractor.heater == first and Cord.getPoweredOutlet(cart) == second)
assert(Outlet.getLoadKW(first) == 1.5 and Outlet.getLoadKW(second) == 0.6)
Cord.update(ADS_Config.HAND_TOOLS.MAINS_CORD.CHECK_INTERVAL_MS)
assert(rechargeCalls == 1)
for _, outlet in ipairs({first, second}) do Outlet.setPowered(outlet, false) end
Outlet.update(ADS_Config.ENGINE_BLOCK_HEATER.CHECK_INTERVAL_MS)
Cord.update(ADS_Config.HAND_TOOLS.MAINS_CORD.CHECK_INTERVAL_MS)
assert(tractor.heater == nil and Outlet.getConnectedOutlet(tractor) == first)
assert(Cord.getOutlet(cart) == second and not Cord.getIsPowered(cart) and rechargeCalls == 1)

local function updateConnections()
    Outlet.update(ADS_Config.ENGINE_BLOCK_HEATER.CHECK_INTERVAL_MS)
    Cord.update(ADS_Config.HAND_TOOLS.MAINS_CORD.CHECK_INTERVAL_MS)
end

local generatorDirty, cartDirty = generator.dirtyCount, cart.dirtyCount
generator.speed, generator.rootNode.x = 2, 1
updateConnections()
cart.speed, cart.rootNode.x = 3, 5
tractor.speed, tractor.rootNode.x, tractor.running = 4, 6, true
updateConnections()
assert(Cord.getOutlet(cart) == second and Outlet.getConnectedOutlet(tractor) == first)
for _, outlet in ipairs({first, second}) do Outlet.setPowered(outlet, true) end
assert(tractor.heater == nil and Outlet.getLoadKW(first) == 0)
assert(Cord.getPoweredOutlet(cart) == second and Outlet.getLoadKW(second) == 0.6)
updateConnections()
assert(rechargeCalls == 2, "the powered charger still recharges while the carts roll")
tractor.running, tractor.speed = false, 0
updateConnections()
assert(tractor.heater == first and Outlet.getLoadKW(first) == 1.5)
tractor.running, tractor.speed = true, 5
updateConnections()
assert(tractor.heater == nil and Outlet.getConnectedOutlet(tractor) == first)
for _, outlet in ipairs({first, second}) do Outlet.setPowered(outlet, false) end
assert(generator.dirtyCount == generatorDirty and cart.dirtyCount == cartDirty, "no endpoint changes to replicate")

-- A remote appliance can arrive before its generator. The pending reference
-- keeps the socket index until the owner is synchronized.
local replica = object(0, 1, false)
local clientCart = appliance(3, false)
local cartStream, heaterStream = {}, {}
Cord.onWriteStream(cart, cartStream, remote)
Outlet.onWriteStream(first, heaterStream)
byId[generator.id], byId[tractor.id] = nil, nil
Cord.onReadStream(clientCart, cartStream, server)
assert(Cord.getOutlet(clientCart) == nil and clientCart[CORD_SPEC].pendingSlot == 2)
local a, b = installSockets(replica)
Outlet.onReadStream(a, heaterStream)
assert(a.adsPowerOutlet.vehicle == nil and a.adsPowerOutlet.pendingObjectId == tractor.id)
byId[generator.id], byId[tractor.id] = replica, vehicleWithHeater(tractor.id)
Outlet.update(ADS_Config.ENGINE_BLOCK_HEATER.CHECK_INTERVAL_MS)
Cord.update(ADS_Config.HAND_TOOLS.MAINS_CORD.CHECK_INTERVAL_MS)
assert(a.adsPowerOutlet.vehicle == byId[tractor.id] and b.adsPowerOutlet.vehicle == nil)
assert(Cord.getOutlet(clientCart) == b and not Cord.getIsPowered(clientCart))
Outlet.setPowered(b, true)
assert(Cord.getIsPowered(clientCart))
Outlet.onDelete(a)
Outlet.onDelete(b)
Cord.onDelete(clientCart)
assert(Outlet.getGeneratorOutlet(replica, 2) == nil)

-- A joining player may receive the new occupant before the old occupant's
-- delayed reference resolves. Exercise both orders, then deliver the release.
for _, oldFirst in ipairs({false, true}) do
    local old, current = appliance(71, false), appliance(72, false)
    local source, other = object(0, generator.id, false), object(0, 81, false)
    byId[generator.id], byId[tractor.id] = nil, nil
    local function readCart(copy)
        local stream = {}
        Cord.onWriteStream(cart, stream, remote)
        Cord.onReadStream(copy, stream, server)
        assert(stream.index == #stream)
    end
    local function readHeater(outlet)
        local stream = {}
        Outlet.onWriteStream(first, stream)
        Outlet.onReadStream(outlet, stream)
        assert(stream.index == #stream)
    end
    readCart(old)
    local oldSocket, shared = installSockets(source)
    local newSocket, unused = installSockets(other)
    readHeater(oldSocket)
    local target = vehicleWithHeater(tractor.id)
    byId[generator.id], byId[tractor.id] = source, target
    if oldFirst then updateConnections() end
    readCart(current)
    readHeater(newSocket)
    updateConnections()
    Cord.onReadUpdateStream(old, {true, false}, 0, server)
    Outlet.onReadUpdateStream(oldSocket, {true, false}, 0, server)
    updateConnections()
    assert(Cord.getOutlet(old) == nil and Cord.getOutlet(current) == shared)
    assert(shared.adsPowerOutlet.appliance == current and not Outlet.isFree(shared), "lost new plug")
    assert(Outlet.getConnectedOutlet(target) == newSocket and newSocket.adsPowerOutlet.vehicle == target,
        "lost heater connection on change of source")
    Cord.onDelete(old)
    Cord.onDelete(current)
    for _, socket in ipairs({oldSocket, shared, newSocket, unused}) do Outlet.onDelete(socket) end
end

local xml = {
    setValue = function(self, key, value) self[key] = value end,
    getValue = function(self, key) return self[key] end
}
Outlet.saveToXMLFile(first, xml, "socket(0)")
Outlet.saveToXMLFile(second, xml, "socket(1)")
Cord.saveToXMLFile(cart, xml, "cart.ADS.adsMainsCord")
assert(xml["socket(0)#vehicleUniqueId"] == tractor:getUniqueId() and xml["socket(1)#vehicleUniqueId"] == nil)
assert(xml["cart.ADS.adsMainsCord#outletUniqueId"] == generator:getUniqueId())
assert(xml["cart.ADS.adsMainsCord#outletSocket"] == 2)
Outlet.onDelete(first)
Outlet.onDelete(second)
assert(Cord.getOutlet(cart) == nil and Outlet.getConnectedOutlet(tractor) == nil)
Cord.onDelete(cart)

g_currentMission.vehicleSystem = {
    getVehicleByUniqueId = function(_, id) if id == tractor:getUniqueId() then return tractor end end
}
local restored = object(0, generator.id, true)
restored.speed = 2
local restoredCart = appliance(cart.id, true)
Cord.onPostLoad(restoredCart, {xmlFile = xml, key = "cart"})
first = Outlet.mountOnGenerator(restored, 1, node(0, restored.rootNode), nil, "")
second = Outlet.mountOnGenerator(restored, 2, node(0.1, restored.rootNode), nil, "")
Outlet.loadFromXMLFile(first, xml, "socket(0)", false)
Outlet.loadFromXMLFile(second, xml, "socket(1)", false)
Outlet.onFinalizePlacement(first)
Outlet.onFinalizePlacement(second)
Cord.update(ADS_Config.HAND_TOOLS.MAINS_CORD.CHECK_INTERVAL_MS)
assert(Outlet.getConnectedOutlet(tractor) == first and tractor.heater == nil)
assert(Cord.getOutlet(restoredCart) == second and not Cord.getIsPowered(restoredCart))
Outlet.setPowered(first, true)
assert(tractor.heater == nil, "the running tractor keeps its restored cord without heating")
tractor.speed, tractor.running = 0, false
updateConnections()
assert(tractor.heater == first)

-- An authorized player can still unplug from the generator while it rolls.
assert(Cord.requestServer(restoredCart, player, "unplug", second))
byId[restored.id], byId[tractor.id] = restored, tractor
lead.placeable, lead.action, lead.vehicle = first, "disconnect", tractor
deliver(lead, remote)
assert(tractor.heater == nil and Outlet.getConnectedOutlet(tractor) == nil and Cord.getOutlet(restoredCart) == nil)

-- Taking/connecting a new lead still uses the normal parked interactions.
assert(not Outlet.requestServer(first, player, "take"))
restored.speed, tractor.rootNode.x = 0, 2
assert(Outlet.requestServer(first, player, "take"))
player.rootNode.x = 2
assert(Outlet.requestServer(first, player, "connect", tractor))
player.rootNode.x = 0
assert(Cord.requestServer(restoredCart, player, "take") and Cord.requestServer(restoredCart, player, "plug", second))
restored.speed, restored.rootNode.x = 2, 3
local heaterLength = ADS_Config.ENGINE_BLOCK_HEATER.CABLE_LENGTH_M
local cordLength = ADS_Config.HAND_TOOLS.MAINS_CORD.CABLE_LENGTH_M
tractor.rootNode.x = restored.rootNode.x + heaterLength - 0.01
restoredCart.rootNode.x = getWorldTranslation(second.adsPowerOutlet.node) + cordLength - 0.01
updateConnections()
assert(tractor.heater == first and Cord.getOutlet(restoredCart) == second)
restored.rootNode.x = restored.rootNode.x - 0.02
updateConnections()
assert(tractor.heater == nil and Outlet.getConnectedOutlet(tractor) == nil and Cord.getOutlet(restoredCart) == nil)
print("DG7500 sockets retain leads through movement, power changes, saving and joining")

-- A stationary bank shares a placeable ID but never the generator's movement
-- rules. Exercise both event types, sparse saves and out-of-order joins.
local function bank(count, isServer)
    local owner = object(0, 60, isServer)
    owner.access = player
    owner.isClient = true -- a dedicated host can also advertise isClient
    owner.getNextDirtyFlag = function(self)
        self.flag = (self.flag or 0.5) * 2
        return self.flag
    end
    owner.xmlFile = {
        iterate = function(_, path, fn)
            assert(path == "placeable.powerOutlet.socket")
            for i = 0, count - 1 do fn(i, path .. "(" .. i .. ")") end
        end,
        getValue = function(_, path, default)
            local slot = tonumber(path:match("socket%((%d+)%)#plugMount"))
            if slot ~= nil then return node((slot - (count - 1) / 2) * 0.076, owner.rootNode) end
            return default
        end
    }
    Outlet.onLoad(owner)
    local sockets = owner.adsPowerOutlet.sockets
    assert(#sockets == count and not Outlet.outlets[owner])
    for i, socket in ipairs(sockets) do
        assert(not Outlet.outlets[socket] and Outlet.getSocketOwner(socket) == owner)
        assert(Outlet.getSocketSlot(socket) == i and socket.adsPowerOutlet.dirtyFlag == 2^(i - 1))
    end
    return owner, sockets
end

local panel, sockets = bank(5, true)
byId[panel.id] = panel
assert(not Outlet.requestServer(sockets[1], player, "take"), "preview")
Outlet.onFinalizePlacement(panel)
assert(not Outlet.requestServer(sockets[1], guest, "take"), "access is checked on the actual owner")
assert(Outlet.readSocketReference({panel.id}) == nil, "a bank has no unnumbered outlet")
assert(Outlet.readSocketReference({0, panel.id, true}) == nil, "wrong source type")
assert(Outlet.readSocketReference({0, 0, panel.id, 5}) == nil, "nonexistent socket")
local machines, appliances = {}, {}
for i, socket in ipairs(sockets) do
    if i == 1 or i == 3 then
        local machine = vehicleWithHeater(60 + i)
        machines[i], byId[machine.id] = machine, machine
        lead.placeable, lead.action, lead.vehicle = socket, "take", nil
        deliver(lead, remote)
        assert(Outlet.getHeldOutlet(player) == socket)
        if i == 3 then assert(not Outlet.requestServer(socket, player, "connect", machines[1])) end
        lead.action, lead.vehicle = "connect", machine
        deliver(lead, remote)
        assert(machine.heater == socket and panel.lastDirtyFlag == 2^(i - 1))
    else
        local item = appliance(60 + i, true)
        appliances[i], byId[item.id] = item, item
        assert(Cord.requestServer(item, player, "take"))
        assert(not Cord.requestServer(item, player, "plug", sockets[1]))
        plug.appliance, plug.action, plug.outlet = item, "plug", socket
        deliver(plug, remote)
        assert(not Cord.blocksMovement(item) and Cord.getPoweredOutlet(item) == socket)
    end
    assert(not Outlet.isFree(socket) and not Outlet.requestServer(socket, player, "take"))
end
local before = rechargeCalls
updateConnections()
assert(rechargeCalls == before + 3 and panel.dirtyCount == 4, "only heater lead changes dirty the bank")
for i, socket in ipairs(sockets) do
    assert(Outlet.getLoadKW(socket) == (machines[i] and 1.5 or 0.6))
end
appliances[5].rootNode.x = getWorldTranslation(sockets[5].adsPowerOutlet.node) + cordLength - 0.1
updateConnections()
assert(Cord.getOutlet(appliances[5]) == sockets[5], "a fixed outlet bank retains a plug within reach")
appliances[5].rootNode.x = 0

local initial, applianceStream = {}, {}
Outlet.onWriteStream(panel, initial)
Cord.onWriteStream(appliances[5], applianceStream, remote)
assert(#initial == 9 and applianceStream[3] == 0 and applianceStream[4] == 0
    and applianceStream[5] == panel.id and applianceStream[6] == 4)
byId[panel.id], byId[machines[3].id] = nil, nil
local joining = appliance(65, false)
Cord.onReadStream(joining, applianceStream, server)
assert(not Cord.blocksMovement(joining) and not Cord.getIsPowered(joining))
local copy, other = bank(5, false)
Outlet.onFinalizePlacement(copy)
byId[machines[1].id] = vehicleWithHeater(61)
Outlet.onReadStream(copy, initial)
assert(initial.index == #initial and other[3].adsPowerOutlet.pendingObjectId == 63)
byId[panel.id], byId[63] = copy, vehicleWithHeater(63)
updateConnections()
assert(Cord.getOutlet(joining) == other[5] and not Cord.blocksMovement(joining))
assert(other[3].adsPowerOutlet.vehicle == byId[63] and other[1].adsPowerOutlet.vehicle == byId[61])
local joinedMachine = byId[machines[1].id]
byId[panel.id], byId[machines[1].id] = panel, machines[1]
lead.placeable, lead.action, lead.vehicle = sockets[3], "disconnect", machines[1]
deliver(lead, remote)
assert(machines[3].heater == sockets[3], "a request for a different endpoint preserves the socket")
lead.placeable = sockets[1]
deliver(lead, remote)
assert(machines[1].heater == nil)
byId[panel.id], byId[machines[1].id] = copy, joinedMachine
bit32 = {btest = function(mask, flag) return math.floor(mask / flag) % 2 == 1 end}
local delta = {}
Outlet.onWriteUpdateStream(panel, delta, remote, panel.lastDirtyFlag)
assert(#delta == 6 and delta[1] and not delta[2], "only changed socket sends a payload")
Outlet.onReadUpdateStream(copy, delta, 0, server)
assert(delta.index == #delta and Outlet.isFree(other[1]))
assert(other[3].adsPowerOutlet.vehicle == byId[63] and Cord.getOutlet(joining) == other[5])
Outlet.onDelete(copy)
assert(not Cord.getIsOut(joining))
Cord.onDelete(joining)

assert(Cord.requestServer(appliances[2], player, "unplug", sockets[2]))
assert(Outlet.requestServer(sockets[1], player, "take"))
local saved = {setValue = xml.setValue, getValue = xml.getValue}
Outlet.saveToXMLFile(panel, saved, "panel")
assert(saved["panel.socket3#vehicleUniqueId"] == machines[3]:getUniqueId())
assert(saved["panel.socket1#vehicleUniqueId"] == nil and saved["panel#vehicleUniqueId"] == nil)
for i, item in pairs(appliances) do
    local key = "cart" .. i .. ".ADS.adsMainsCord"
    Cord.saveToXMLFile(item, saved, key)
    if i ~= 2 then assert(saved[key .. "#outletSocket"] == i and saved[key .. "#outletUniqueId"] == panel:getUniqueId()) end
end
Outlet.onDelete(panel)
assert(Outlet.getHeldOutlet(player) == nil and not machines[3].heater)
for _, item in pairs(appliances) do assert(not Cord.getIsOut(item)) end
for _, socket in ipairs(sockets) do assert(not Outlet.outlets[socket] and not Outlet.activeOutlets[socket]) end
g_currentMission.vehicleSystem.getVehicleByUniqueId = function(_, id)
    if id == machines[3]:getUniqueId() then return machines[3] end
end
for i, item in pairs(appliances) do Cord.onPostLoad(item, {key = "cart" .. i, xmlFile = saved}) end
panel, sockets = bank(5, true)
Outlet.loadFromXMLFile(panel, saved, "panel", false)
Outlet.onFinalizePlacement(panel)
updateConnections()
assert(Outlet.isFree(sockets[1]) and Outlet.isFree(sockets[2]) and machines[3].heater == sockets[3])
assert(Cord.getOutlet(appliances[4]) == sockets[4] and Cord.getOutlet(appliances[5]) == sockets[5])
machines[3].running = true
updateConnections()
assert(Outlet.getConnectedOutlet(machines[3]) == sockets[3] and machines[3].heater == nil)
assert(Cord.getIsPowered(appliances[4]) and Cord.getIsPowered(appliances[5]))
Outlet.onDelete(panel)
for _, item in pairs(appliances) do Cord.onDelete(item) end

panel, sockets = bank(3, true)
byId[panel.id] = panel
Outlet.onFinalizePlacement(panel)
assert(Outlet.readSocketReference({0, 0, panel.id, 2}) == sockets[3])
assert(Outlet.readSocketReference({0, 0, panel.id, 3}) == nil)
assert(Outlet.requestServer(sockets[3], player, "take"))
panel.access = nil
assert(Outlet.requestServer(sockets[1], guest, "take"), "two players can hold different leads")
assert(not Outlet.requestServer(sockets[3], guest, "return"))
Outlet.onDelete(panel)
assert(not Outlet.getHeldOutlet(player) and not Outlet.getHeldOutlet(guest))

-- Run: python tests/run_tests.py ADS_PowerOutletTest.lua
dofile("scripts/ADS_Config.lua")
assert(ADS_Config.ENGINE_BLOCK_HEATER.CABLE_LENGTH_M == 20)

local refreshes, releases = 0, 0
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_Cables.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
ADS_PowerOutletView = {
    refresh = function() refreshes = refreshes + 1 end,
    release = function() releases = releases + 1 end
}

local function connected(vehicle) return vehicle.heaterSource end
ADS_Thermal = {
    getEngineBlockHeaterSource = connected,
    connectEngineBlockHeater = function(vehicle, placeable)
        if connected(vehicle) ~= nil or vehicle.rejectHeat then return false end
        vehicle.heaterSource = placeable
        return true
    end,
    disconnectEngineBlockHeater = function(vehicle, placeable)
        if connected(vehicle) == placeable then vehicle.heaterSource = nil end
    end
}
ADS_VehicleProfile = {hasEngineBlockHeater = function(vehicle) return vehicle.hasHeater end}
function getWorldTranslation(node) return node.x, node.y or 0, node.z or 0 end
function localToWorld(node, x, y, z) return x + node.x, y + (node.y or 0), z + (node.z or 0) end
function worldToLocal(node, x, y, z) return x - node.x, y - (node.y or 0), z - (node.z or 0) end
local function object(x)
    return {rootNode = {x = x}, getIsSynchronized = function(self) return not self.unsynchronized end}
end
local player, guest = object(1), object(1)
for _, person in ipairs({player, guest}) do
    person.getIsInVehicle = function(self) return self.driving end
    person.getHeldHandTool = function(self) return self.tool end
    person.getAreHandsHoldingObject = function(self) return self.carrying end
    person.connected = true
end
local remote = {getIsServer = function() return false end}
local server = {getIsServer = function() return true end}
g_currentMission = {
    playerSystem = {
        getPlayerByRootNode = function(_, node)
            for _, person in ipairs({player, guest}) do
                if person.connected and person.rootNode == node then return person end
            end
        end,
        getPlayerByConnection = function(_, connection) if connection == remote then return player end end
    },
    accessHandler = {canPlayerAccess = function(_, target, person) return target.access == person end}
}
g_localPlayer = player

dofile("scripts/items/ADS_PowerOutlet.lua")
local M = ADS_PowerOutlet
local function outlet(x, isClient)
    local placeable = object(x)
    placeable.dirty = 0
    placeable.access = player
    placeable.isClient, placeable.isServer = isClient, not isClient
    placeable.xmlFile = {iterate = function() end, getValue = function(_, path)
        if path == "placeable.powerOutlet#plugMount" then return placeable.rootNode end
    end}
    placeable.getNextDirtyFlag = function() return 1 end
    placeable.raiseDirtyFlags = function(self, flag) assert(flag == 1) self.dirty = self.dirty + 1 end
    M.onLoad(placeable)
    return placeable
end
local a, b = outlet(0), outlet(1)
local vehicle = object(8)
vehicle.access, vehicle.hasHeater, vehicle.spec_AdvancedDamageSystem = player, true, {}
vehicle.size = {width = 2, length = 10, widthOffset = 0.5, heightOffset = 0.1, lengthOffset = -1}
vehicle.getIsADSExcluded = function(self) return self.excluded end
vehicle.getIsMotorStarted = function(self) return self.running end
vehicle.getLastSpeed = function(self) return self.speed or 0 end
vehicle.getUniqueId = function() return "vehicle-a" end
local cx, cy, cz = M.getVehiclePosition(vehicle)
assert(cx == 8.5 and cy == 0.4 and cz == -1, "cable length uses the offset underbody center")
vehicle.size = {width = 2, length = 10}
vehicle.rootNode.y = -ADS_Config.HAND_TOOLS.MOBILE_CHARGER.FALLBACK_CLIP_HEIGHT

-- The Daily's service supply is usable with the engine running, but
-- neither the truck itself nor a closed or moving source can be used.
local daily = outlet(2)
daily.adsGetIsDailyServiceBayOpen = function(self, bay) return bay == 2 and self.open end
daily.getLastSpeed = vehicle.getLastSpeed
daily.raiseActive = function(self) self.awake = true end
function getChildAt(node, index) assert(index == 0) return node end
M.mountOnDaily(daily, daily.rootNode)
M.onFinalizePlacement(daily)
assert(not M.request(daily, "take"))
player.rootNode.x = 2.5
assert(not M.canPreviewRequest(daily, player, "take"), "the shut bay hides its socket")
daily.open = true
assert(M.canPreviewRequest(daily, player, "take") and not M.request(daily, "take"))
player.rootNode.x = 1
assert(not M.canPreviewRequest(daily, player, "take"), "the right bay side enables the actual action")
assert(M.request(daily, "take") and daily.awake)
assert(not M.request(daily, "connect", daily))
player.rootNode.x = 8
assert(M.request(daily, "connect", vehicle) and connected(vehicle) == daily)
daily.speed = 5
M.update(250)
assert(connected(vehicle) == nil and M.getConnectedOutlet(vehicle) == daily)
player.rootNode.x = 1
assert(not M.request(daily, "take"))
daily.speed = 0
M.update(250)
assert(connected(vehicle) == daily and M.request(daily, "disconnect", vehicle, true))
assert(M.request(daily, "take"))
M.onDelete(daily)
assert(M.getHeldOutlet(player) == nil and not M.outlets[daily])

-- SU-400: the external socket is available even with every shutter shut.
local bed = outlet(1)
bed.raiseActive = daily.raiseActive
function bed:getLastSpeed(followCarrier) return followCarrier and self.carrierSpeed or 0 end
function bed:adsGetIsDailyServiceBayOpen() error("exterior outlet does not depend on a shutter") end
M.mountOnDaily(bed, bed.rootNode, "", true)
M.onFinalizePlacement(bed)
assert(M.isSocketExposed(bed.adsPowerOutlet) and M.getIsPowered(bed))
player.rootNode.z = -1
assert(M.canPreviewRequest(bed, player, "take"))
assert(not M.request(bed, "take"), "cannot take the plug through the body")
assert(not M.canPreviewRequest(bed, guest, "take"), "the preview respects socket access")
player.tool = {}
assert(not M.canPreviewRequest(bed, player, "take"), "the preview respects occupied hands")
player.tool = nil
bed.carrierSpeed = 5
assert(not M.canPreviewRequest(bed, player, "take"), "a moving supply remains unavailable")
bed.carrierSpeed = nil
player.rootNode.z = 1
assert(not M.canPreviewRequest(bed, player, "take"))
assert(M.canConnectAppliance(bed, player) and M.canFeedAppliance(bed, vehicle, player.rootNode, 2))
assert(M.request(bed, "take") and M.getHeldOutlet(player) == bed)
player.rootNode.z = -1
assert(M.canPreviewRequest(bed, player, "return") and not M.request(bed, "return"))
player.rootNode.z = 1
player.rootNode.x = 8
assert(M.request(bed, "connect", vehicle))
local saved
M.saveToXMLFile(bed, {setValue = function(_, k, v) saved = k .. "=" .. v end}, "bed")
assert(saved == "bed#vehicleUniqueId=vehicle-a")
bed.carrierSpeed = 5
M.update(250)
assert(not M.getIsPowered(bed) and connected(vehicle) == nil)
assert(M.getConnectedOutlet(vehicle) == bed and M.canFeedAppliance(bed, vehicle, player.rootNode, 20, true))
assert(not M.canFeedAppliance(bed, vehicle, player.rootNode, 20, false))
M.onDelete(bed)
player.rootNode.x, player.rootNode.z = 1, nil

assert(not M.request(a, "take"), "shop preview is not an outlet")
M.onFinalizePlacement(a)
M.onFinalizePlacement(b)
a.unsynchronized = true
assert(not M.request(a, "take"), "a placeable must be synchronized")
a.unsynchronized = nil
assert(not M.requestServer(a, guest, "take"))
player.tool = {}
assert(not M.request(a, "take"))
player.tool = nil
assert(M.request(a, "take") and M.getHeldOutlet(player) == a and M.activeOutlets[a])
assert(not M.request(a, "take") and not M.request(b, "take"), "a player can only take one lead")
assert(a.dirty == 1 and b.dirty == 0, "denied requests do not replicate")
assert(not M.request(a, "connect", vehicle), "vehicle must be in reach")
assert(M.request(a, "return") and M.getHeldOutlet(player) == nil and not M.activeOutlets[a])
assert(M.request(a, "take"))
player.rootNode.x = 8
assert(not M.request(a, "return"), "return requires reaching the outlet")
vehicle.excluded = true
assert(not M.request(a, "connect", vehicle))
vehicle.excluded, vehicle.running = false, true
assert(not M.request(a, "connect", vehicle))
vehicle.running, vehicle.speed = false, 1
assert(not M.request(a, "connect", vehicle))
vehicle.speed, vehicle.hasHeater = 0, false
local warnings = 0
g_i18n = {getText = function(_, key) return key end}
g_currentMission.showBlinkingWarning = function(_, text)
    assert(text == "ads_outlet_no_heater")
    warnings = warnings + 1
end
assert(not M.requestServer(a, player, "connect", vehicle) and warnings == 0)
assert(not M.request(a, "connect", vehicle) and warnings == 1 and M.getHeldOutlet(player) == a)
vehicle.access = guest
assert(not M.request(a, "connect", vehicle) and warnings == 1, "denied access cannot reveal equipment")
vehicle.hasHeater, vehicle.access = true, guest
assert(not M.request(a, "connect", vehicle))
vehicle.access, vehicle.rejectHeat = player, true
assert(not M.request(a, "connect", vehicle) and M.getHeldOutlet(player) == a and connected(vehicle) == nil)
vehicle.rejectHeat = false
player.rootNode.z = -7.6
assert(not M.requestServer(a, player, "connect", vehicle), "server checks reach from rear of vehicle")
player.rootNode.z = -7.4
assert(M.request(a, "connect", vehicle) and connected(vehicle) == a and M.getConnectedOutlet(vehicle) == a)
assert(not M.request(a, "disconnect", vehicle, true), "wrong end of cable is out of player reach")
assert(not M.request(a, "disconnect", {}), "vehicle-end disconnect must match the connected vehicle")

local byId = {}
local function write(stream, value) stream[#stream + 1] = value return value end
local function read(stream)
    stream.index = (stream.index or 0) + 1
    assert(stream[stream.index] ~= nil)
    return stream[stream.index]
end
streamWriteBool, streamReadBool = write, read
streamWriteUIntN, streamReadUIntN = write, read
NetworkUtil = {
    writeNodeObject = function(stream, endpoint) write(stream, endpoint.id) end,
    readNodeObjectId = read,
    getObject = function(id) return byId[id] end,
    readNodeObject = function(stream) return byId[read(stream)] end
}
bit32 = {btest = function(a, b) return a == b end}
vehicle.id, a.id, player.id = 42, 43, 44
local copy = outlet(0, true)
M.onFinalizePlacement(copy)
local initial = {}
M.onWriteStream(a, initial)
M.onReadStream(copy, initial)
assert(copy.adsPowerOutlet.pendingObjectId == vehicle.id and M.activeOutlets[copy])
local clientVehicle = object(8)
clientVehicle.id = vehicle.id
byId[vehicle.id] = clientVehicle
M.update(250)
assert(copy.adsPowerOutlet.vehicle == byId[vehicle.id] and copy.adsPowerOutlet.pendingObjectId == nil)

-- Clients may only request changes. The server derives the player from the sending connection.
function Class(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
function InitEventClass() end
dofile("scripts/events/ADS_PowerOutletEvent.lua")
byId[a.id], byId[vehicle.id] = a, vehicle
local function encodeDisconnect(outlet, expectedVehicle)
    local event = ADS_PowerOutletEvent.emptyNew()
    event.placeable, event.action, event.vehicle = outlet, "disconnect", expectedVehicle
    local stream = {}
    event:writeStream(stream, server)
    return stream
end
local function deliver(stream, connection)
    ADS_PowerOutletEvent.emptyNew():readStream(stream, connection)
    assert(stream.index == #stream)
end
deliver(encodeDisconnect(a, vehicle), server)
assert(connected(vehicle) == a)
a.access = guest
deliver(encodeDisconnect(a, vehicle), remote)
assert(connected(vehicle) == nil and M.getConnectedOutlet(vehicle) == nil and not M.activeOutlets[a])
a.access = player

-- Replace the connected vehicle before delivering the outlet-end request.
player.rootNode.x, player.rootNode.z = 1, 0
assert(M.request(a, "take"))
player.rootNode.x = 8
assert(M.request(a, "connect", vehicle))
player.rootNode.x = 1
local stale = {}
copy.id = a.id
server.sendEvent = function(_, event) event:writeStream(stale, server) end
g_client = {getServerConnection = function() return server end}
assert(M.request(copy, "disconnect", clientVehicle, true), "outlet-end request uses the replicated vehicle")
g_client, server.sendEvent = nil, nil
assert(#stale == 4 and stale[3] and stale[4] == vehicle.id)
assert(M.request(a, "disconnect", vehicle, true))
local replacement = object(19)
replacement.id, replacement.access, replacement.hasHeater, replacement.spec_AdvancedDamageSystem = 45, player, true, {}
replacement.getIsADSExcluded = vehicle.getIsADSExcluded
replacement.getIsMotorStarted, replacement.getLastSpeed = vehicle.getIsMotorStarted, vehicle.getLastSpeed
byId[replacement.id] = replacement
assert(M.request(a, "take"))
player.rootNode.x = 19
assert(M.request(a, "connect", replacement))
player.rootNode.x = 1
local unchanged = a.dirty
deliver(stale, remote)
deliver(encodeDisconnect(a, nil), remote)
deliver(encodeDisconnect(a, {id = 999}), remote)
assert(not M.requestServer(a, player, "disconnect"), "direct server requests also need the expected vehicle")
assert(connected(replacement) == a and a.dirty == unchanged, "stale and missing endpoints preserve the connection")
assert(not M.request(a, "disconnect", replacement), "the vehicle end is out of reach")
a.access = guest
deliver(encodeDisconnect(a, replacement), remote)
a.access = player
player.rootNode.x = 9
deliver(encodeDisconnect(a, replacement), remote)
assert(connected(replacement) == a and a.dirty == unchanged, "neither end is accessible and within reach")
player.rootNode.x = 1
replacement.access = guest
deliver(encodeDisconnect(a, replacement), remote)
assert(connected(replacement) == nil and a.dirty == unchanged + 1, "outlet-end access suffices for a long lead")

local delta = {}
M.onWriteUpdateStream(a, delta, remote, 1)
M.onReadUpdateStream(copy, delta, 0, server)
assert(copy.adsPowerOutlet.vehicle == nil and not M.activeOutlets[copy] and refreshes >= 4)
player.rootNode.x = 1
assert(M.request(a, "take"))
local heldDelta = {}
M.onWriteUpdateStream(a, heldDelta, remote, 1)
M.onReadUpdateStream(copy, heldDelta, 0, server)
assert(copy.adsPowerOutlet.pendingObjectId == player.id)
byId[player.id] = object(1)
M.update(250)
assert(copy.adsPowerOutlet.holder == byId[player.id] and M.getHeldOutlet(byId[player.id]) == copy)
M.onDelete(copy)
assert(releases == 1 and not M.outlets[copy] and M.getHeldOutlet(byId[player.id]) == nil)
assert(M.request(a, "return"))

player.rootNode.x = 1
assert(M.request(a, "take"))
player.rootNode.x = 20
M.update(250)
assert(M.getHeldOutlet(player) == a, "a 20 m garage lead reaches its nominal length")
player.rootNode.x = 20.1
M.update(249)
assert(M.getHeldOutlet(player) == a)
M.update(1)
assert(M.getHeldOutlet(player) == nil)
player.rootNode.x = 1
assert(M.request(a, "take"))
player.connected = false
M.update(250)
assert(M.getHeldOutlet(player) == nil, "disconnected holder releases the lead")
player.connected = true

local function connect()
    player.rootNode.x = 1
    vehicle.rootNode.x = 8
    assert(M.request(a, "take"))
    player.rootNode.x = 8
    assert(M.request(a, "connect", vehicle))
end
-- A changed socket can extend or shorten a live connection independent of the vehicle center.
local socket
ADS_ServicePointOverrides = {
    pointId = function() return "electrical/blockHeater/socket" end,
    resolve = function(_, _, base) return socket or base end
}
connect()
vehicle.rootNode.x = 21
socket = {-1, 0.3, 0}
ADS_ServicePoints.resetGeometryCache(vehicle)
M.update(250)
assert(connected(vehicle) == a, "socket is still within 20 m")
vehicle.rootNode.x = 19
socket = {1.1, 0.3, 0}
ADS_ServicePoints.resetGeometryCache(vehicle)
M.update(250)
assert(connected(vehicle) == nil, "moving the socket beyond 20 m releases the cable")
player.rootNode.x = 1
assert(M.request(a, "take"))
player.rootNode.x = 19
assert(not M.request(a, "connect", vehicle), "out-of-range socket also blocks connection")
player.rootNode.x = 1
assert(M.request(a, "return"))
ADS_ServicePointOverrides = nil
ADS_ServicePoints.resetGeometryCache(vehicle)
connect()
vehicle.rootNode.x = 20
M.update(250)
assert(connected(vehicle) == a, "a vehicle can stay connected at exactly 20 m")
vehicle.rootNode.x = 20.1
M.update(250)
assert(connected(vehicle) == nil and not M.activeOutlets[a], "vehicle moved beyond cable range")
connect()
player.rootNode.x = 1
assert(M.request(a, "disconnect", vehicle, true) and connected(vehicle) == nil)
connect()
vehicle.running = true
M.update(250)
assert(connected(vehicle) == nil and M.getConnectedOutlet(vehicle) == a, "starting stops heat only")
local beforeMotion = a.dirty
vehicle.running, vehicle.speed = false, 5
M.update(250)
assert(connected(vehicle) == nil and M.getConnectedOutlet(vehicle) == a)
vehicle.speed = 0
M.update(250)
assert(connected(vehicle) == a and a.dirty == beforeMotion, "resuming heat needs no cable update")
vehicle.speed = 3
M.update(250)

-- Save the permanent ID only. Player hands and network IDs belong to one session.
XMLValueType = {STRING = "string"}
local key = "placeables.placeable(0).adsPowerOutlet"
local attribute = key .. "#vehicleUniqueId"
local registered = {}
M.registerSavegameXMLPaths({register = function(_, kind, path)
    assert(kind == XMLValueType.STRING and not registered[path])
    registered[path] = true
end}, key)
assert(registered[attribute])
for i = 1, 5 do assert(registered[key .. ".socket" .. i .. "#vehicleUniqueId"]) end
local xml = {
    setValue = function(self, path, value) assert(path == attribute) self.id = value end,
    getValue = function(self, path) assert(path == attribute) return self.id end
}
local function save(placeable)
    xml.id = nil
    M.saveToXMLFile(placeable, xml, key)
    return xml.id
end
local savedId = save(a)
vehicle.speed = 0
assert(savedId == "vehicle-a" and savedId ~= vehicle.id)
M.onDelete(a)
assert(connected(vehicle) == nil and not M.activeOutlets[a] and not M.outlets[a])

local pending, lookups = {}, 0
MessageType = {CURRENT_MISSION_START = 1}
g_messageCenter = {
    subscribeOneshot = function(_, eventType, callback, target)
        assert(eventType == MessageType.CURRENT_MISSION_START and not pending[target])
        pending[target] = callback
    end,
    unsubscribe = function(_, eventType, target)
        assert(eventType == MessageType.CURRENT_MISSION_START)
        pending[target] = nil
    end
}
local function load(id, client, reset)
    local placeable = outlet(0, client)
    xml.id = id
    M.loadFromXMLFile(placeable, xml, key, reset)
    M.onFinalizePlacement(placeable)
    return placeable
end
local legacy = load(nil)
local removed = load(savedId)
local restored = load(savedId)
local replica = load(savedId, true)
assert(pending[legacy] == nil and pending[replica] == nil and pending[restored] ~= nil)
assert(pending[load(savedId, false, true)] == nil, "reset does not resurrect a cable")
M.onDelete(removed)
assert(pending[removed] == nil and not M.activeOutlets[restored], "wait until the vehicles have loaded")

-- Rebuild the vehicle with a different network ID and no player nearby.
local tractor = object(7)
tractor.id, tractor.hasHeater, tractor.spec_AdvancedDamageSystem = 93, true, {}
tractor.getUniqueId, tractor.getIsADSExcluded = vehicle.getUniqueId, vehicle.getIsADSExcluded
tractor.getLastSpeed, tractor.getIsMotorStarted = vehicle.getLastSpeed, vehicle.getIsMotorStarted
g_localPlayer = nil
g_currentMission.vehicleSystem = {getVehicleByUniqueId = function(_, id)
    lookups = lookups + 1
    if id == tractor:getUniqueId() and not tractor.unregistered then return tractor end
end}
g_currentMission.isMissionStarted = true
pending[restored](restored)
assert(lookups == 1 and restored.dirty == 1 and M.getConnectedOutlet(tractor) == restored)
assert(connected(tractor) == restored and save(restored) == savedId, "heat and cable survive a second save")
M.update(500)
assert(lookups == 1 and restored.dirty == 1, "no repeated lookup or network updates")
local joined = {}
byId[tractor.id] = object(7)
M.onWriteStream(restored, joined)
M.onReadStream(replica, joined)
assert(replica.adsPowerOutlet.vehicle == byId[93], "joining client sees the restored vehicle")
assert(not M.activeOutlets[load(savedId)], "a second saved cable cannot take over")
M.onDelete(replica)
player.rootNode.x = 1
assert(M.requestServer(restored, player, "disconnect", tractor) and save(restored) == nil)
assert(M.requestServer(restored, player, "take") and save(restored) == nil, "do not persist a loose lead")
assert(M.requestServer(restored, player, "return"))
local missing = load("missing")
assert(not M.isFree(missing) and save(missing) == "missing")
for i = 1, ADS_Config.ENGINE_BLOCK_HEATER.RESTORE_RETRIES do M.update(250) end
assert(M.isFree(missing) and not M.activeOutlets[missing] and save(missing) == nil)
local count = lookups
M.update(250)
assert(lookups == count, "stop looking for a removed vehicle")
tractor.rootNode.x = 21
assert(not M.activeOutlets[load(savedId)], "moved beyond cable length")
tractor.rootNode.x, tractor.unregistered = 7, true
local late = load(savedId)
assert(not M.isFree(late) and save(late) == savedId and late.dirty == 0)
tractor.unregistered, tractor.spec_AdvancedDamageSystem.adsLoadDeferred = nil, true
M.update(250)
assert(M.getConnectedOutlet(tractor) == nil and not M.isFree(late))
tractor.spec_AdvancedDamageSystem.adsLoadDeferred, tractor.hasHeater = nil, false
M.update(250)
assert(not M.isFree(late) and save(late) == savedId and late.dirty == 0)
tractor.hasHeater, tractor.running = true, true
M.update(250)
assert(M.getConnectedOutlet(tractor) == late and connected(tractor) == nil and save(late) == savedId)
tractor.running = false
M.update(250)
assert(connected(tractor) == late and late.dirty == 1)
M.onDelete(late)
tractor.speed = 2
local rolling = load(savedId)
assert(M.getConnectedOutlet(tractor) == rolling and connected(tractor) == nil)
tractor.speed = 0
M.update(250)
assert(connected(tractor) == rolling)
M.onDelete(rolling)
ADS_Config.ENGINE_BLOCK_HEATER.ENABLED = false
assert(not M.activeOutlets[load(savedId)] and connected(tractor) == nil)
ADS_Config.ENGINE_BLOCK_HEATER.ENABLED = true
assert(connected(tractor) == nil and M.activeOutlets[load(savedId)], "load into a started mission")

-- Use the real ADS sound registry with a recording sound manager.
g_currentModDirectory, g_localPlayer = "", player
dofile("scripts/core/ADS_Audio.lua")
AudioGroup = {VEHICLE = 5, GUI = 6}
loadXMLFile = function() return 1 end
local played, loaded, freed = {}, 0, 0
g_soundManager = {
    loadSample2DFromXML = function(_, _, _, name) return name end,
    loadSampleFromXML = function(_, _, _, name, _, root, loops, group, mappings, owner)
        assert(name == "powerOutletConnect" and loops == 1 and group == AudioGroup.VEHICLE)
        assert(root == owner.components and mappings.endPlug == owner.adsPowerOutlet.endPlug)
        loaded = loaded + 1
        return name
    end,
    playSample = function(_, name) played[#played + 1] = name end,
    deleteSample = function(_, name) assert(name == "powerOutletConnect") freed = freed + 1 end
}
ADS_Audio.loadGlobalSamples()
local function audioOutlet(isHost)
    local o = outlet(0, true)
    o.isServer = isHost
    o.adsPowerOutlet.endPlug = {x = 0}
    o.components, o.i3dMappings = {{node = o.rootNode}}, {endPlug = o.adsPowerOutlet.endPlug}
    M.onFinalizePlacement(o)
    return o
end
local host = audioOutlet(true)
player.rootNode.x = 1
assert(M.request(host, "take") and played[1] == "toolCaseTake2D" and loaded == 0)
player.rootNode.x = 8
vehicle.hasHeater = false
assert(not M.request(host, "connect", vehicle) and #played == 1 and loaded == 0)
vehicle.hasHeater = true
assert(M.request(host, "connect", vehicle) and played[2] == "powerOutletConnect" and loaded == 1)
assert(M.request(host, "disconnect", vehicle) and #played == 3 and played[3] == "toolCaseReturn2D")
g_dedicatedServer = {}
player.rootNode.x = 1
assert(M.requestServer(host, player, "take"))
player.rootNode.x = 8
assert(M.requestServer(host, player, "connect", vehicle) and #played == 3)
g_dedicatedServer = nil
M.onDelete(host)
assert(freed == 1)

local clientOutlet = audioOutlet(false)
byId[player.id], byId[vehicle.id], byId[45] = player, vehicle, guest
local function updateEnd(isVehicle, id)
    M.onReadUpdateStream(clientOutlet, {true, id ~= nil, isVehicle, id}, 0, server)
end
M.onReadStream(clientOutlet, {true, true, vehicle.id})
updateEnd(true, vehicle.id)
updateEnd(false, nil)
updateEnd(false, 45)
updateEnd(false, nil)
assert(#played == 3 and loaded == 1, "initial sync, repeats and another player's pickup are silent")
updateEnd(false, player.id)
updateEnd(false, player.id)
updateEnd(true, vehicle.id)
updateEnd(true, vehicle.id)
assert(#played == 5 and played[4] == "toolCaseTake2D" and played[5] == "powerOutletConnect")
updateEnd(false, nil)
updateEnd(false, 45)
updateEnd(true, vehicle.id)
assert(#played == 6 and played[6] == "powerOutletConnect" and loaded == 2, "reuse the spatial click")
M.onDelete(clientOutlet)
assert(freed == 2)

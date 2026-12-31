g_currentModName = "ADS_TEST"
dofile("scripts/ADS_Config.lua")
dofile("scripts/items/ADS_TractorJack.lua")

local jack = ADS_TractorJack
local action = jack.ACTION
local specKey = "spec_ADS_TEST.adsTractorJack"
local cfg = ADS_Config.TRACTOR_JACK
VehiclePropertyState = {SHOP_CONFIG = 1}
RigidBodyType = {KINEMATIC = 1, DYNAMIC = 2}
local physics, allowed, hit = {}, true, 10
local filters, nodeObjects, positions, visible = {}, {}, {}, {}
local VEHICLE_GROUP, VEHICLE_MASK = 0x10004, 0xfe3ffb83
local player = {rootNode = 1, isControlled = true}
function player:getIsInVehicle() return false end
function player:getIsHoldingHandTool() return false end
function player:getAreHandsHoldingObject() return false end
player.targeter = {getLastLookRay = function() return 0, 1, 0, 0, -1, 0 end}
local players = {player}
g_currentMission = {
    addNodeObject = function(_, node, object) nodeObjects[node] = object end,
    removeNodeObject = function(_, node) nodeObjects[node] = nil end,
    getNodeObject = function(_, node) return nodeObjects[node] end,
    accessHandler = {canPlayerAccess = function() return allowed end},
    playerSystem = {
        getPlayerCount = function() return #players end,
        getPlayerByIndex = function(_, i) return players[i] end
    }
}
function getWorldTranslation() return 0, 1, 0 end
function worldToLocal(_, x, y, z) return x, y, z end
function setRigidBodyType(node, kind) physics[node] = kind end
function getCollisionFilterGroup() return VEHICLE_GROUP end
function getCollisionFilterMask(node) return node % 10 == 3 and 0 or VEHICLE_MASK end
function setCollisionFilter(node, group, mask) filters[node] = {group, mask} end
function setTranslation(node, x, y, z) positions[node] = {x, y, z} end
function getTranslation(node) return unpack(positions[node]) end
function setVisibility(node, value) visible[node] = value end
ADS_Utils = {isHeadlessServer = function() return false end}
I3DUtil = {indexToObject = function(_, name, mappings) return mappings[name] end}

local function assertLiftCollision(object, active)
    for _, name in ipairs({"liftArm", "saddle", "saddleAdapter"}) do
        local enabled = active and (name ~= "saddleAdapter" or object[specKey].adapterInstalled)
        local filter = filters[object.i3dMappings[name]]
        assert(filter[1] == (enabled and VEHICLE_GROUP or 0) and filter[2] == (enabled and VEHICLE_MASK or 0))
    end
end

local function newJack(server, node, savegame)
    local self = {rootNode = node, isServer = server, isClient = not server, [specKey] = {}, isAddedToPhysics = true,
        components = {{node = node, isDynamic = true}}, pose = {}, dirty = 0,
        i3dMappings = {liftArm = node * 10 + 1, saddle = node * 10 + 2, saddleAdapter = node * 10 + 3,
            saddleAdapterVisual = node * 10 + 4, jackAnchorPoint = node * 10 + 5, jackAdapterPoint = node * 10 + 6,
            jackPumpPoint = node * 10 + 7}}
    physics[node] = RigidBodyType.DYNAMIC
    nodeObjects[node] = self
    setTranslation(self.i3dMappings.saddle, 0, 0.11, 0.49)
    function self:getNextDirtyFlag() return 1 end
    function self:raiseActive() end
    function self:raiseDirtyFlags() self.dirty = self.dirty + 1 end
    function self:removeFromPhysics() self.isAddedToPhysics = false end
    function self:addToPhysics() self.isAddedToPhysics = true end
    function self:setAnimationTime(name, value)
        self.pose[name] = value
        if name == "jackLift" then
            setTranslation(self.i3dMappings.saddle, 0, 0.11 + 0.43 * value, 0.49 - 0.17 * value)
        end
    end
    jack.onLoad(self, savegame)
    jack.onLoadFinished(self)
    return self
end
local server = newJack(true, 10)
local client = newJack(false, 11)
function raycastAll(_, _, _, _, _, _, _, callback, probe)
    probe[callback](probe, 10, 0, 0, 0, 1)
    if hit ~= 10 then probe[callback](probe, hit, 0, 0, 0, .5) end
end
local function pickup(object)
    return jack.getCanBePickedUp(object, function() return true end, player)
end

local function assertAdapterAlignment(object)
    local saddle, adapter = positions[object.i3dMappings.saddle], positions[object.i3dMappings.saddleAdapter]
    assert(adapter[1] == saddle[1] and adapter[2] == saddle[2] and adapter[3] == saddle[3],
        "the adapter follows both vertical and horizontal saddle travel")
end

local values, nextValue = {}, 1
local function write(_, value)
    values[#values + 1] = value
    return value
end
local function read()
    local value = values[nextValue]
    assert(value ~= nil, "stream read beyond payload")
    nextValue = nextValue + 1
    return value
end
streamWriteBool, streamWriteUInt8, streamWriteUInt16, streamWriteFloat32 = write, write, write, write
streamReadBool, streamReadUInt8, streamReadUInt16, streamReadFloat32 = read, read, read, read
bit32 = {btest = function(mask, flag) return mask == flag end}
local function transfer(update, mask)
    values, nextValue = {}, 1
    local serverConn = {getIsServer = function() return true end}
    local clientConn = {getIsServer = function() return false end}
    if update then
        jack.onWriteUpdateStream(server, 1, clientConn, mask)
        jack.onReadUpdateStream(client, 1, 0, serverConn)
    else
        jack.onWriteStream(server, 1, clientConn)
        jack.onReadStream(client, 1, serverConn)
    end
    assert(nextValue == #values + 1, "stream payload fully consumed")
end

assert(jack.getTarget(player) == server and pickup(server))
assertLiftCollision(server, false)
assertLiftCollision(client, false)
hit = 99
assert(jack.getTarget(player) == nil, "obstacle blocks jack targeting")
hit = 10
allowed = false
jack.requestServer(server, player, action.ANCHOR_OR_LOWER)
assert(pickup(server), "farm access required to anchor")
assert(jack.getControlPoints(server, player) == nil, "inaccessible jacks have no controls")
jack.requestServer(server, player, action.TOGGLE_ADAPTER)
assert(not server[specKey].adapterInstalled and server.dirty == 0, "farm access required to fit the adapter")
allowed = true
players[2] = {hands = {spec_hands = {heldItemNode = server.rootNode}}}
jack.requestServer(server, player, action.ANCHOR_OR_LOWER)
assert(pickup(server), "another player's held jack cannot be anchored")
jack.requestServer(server, player, action.TOGGLE_ADAPTER)
assert(not server[specKey].adapterInstalled and server.dirty == 0, "a held jack cannot be modified")
players[2] = nil
assert(jack.getActionKey(server, 3) == nil, "invalid network action cannot operate the jack")
local controls = jack.getControlPoints(server, player)
assert(#controls == 3 and controls[1].node == server.i3dMappings.jackAnchorPoint
    and controls[2].node == server.i3dMappings.jackAdapterPoint and controls[3].node == server.i3dMappings.jackPumpPoint)
local pump = controls[3].action
assert(select(2, jack.getActionKey(server, pump)) == nil, "the pump point is hidden before anchoring")
assert(jack.getActionKey(server, controls[1].action) == "ads_tractor_jack_anchor")
assert(jack.getActionKey(server, controls[2].action) == "ads_tractor_jack_fit_adapter")
jack.requestServer(server, player, action.PUMP)
assert(pickup(server) and server.dirty == 0, "pumping an unanchored jack leaves native pickup available")
jack.requestServer(server, player, controls[2].action)
assert(server[specKey].adapterInstalled and server.dirty == 1)
assertAdapterAlignment(server)
assertLiftCollision(server, false)
jack.requestServer(server, player, controls[1].action)
assert(physics[10] == RigidBodyType.KINEMATIC and not pickup(server) and server.isAddedToPhysics)
assert(server[specKey].stroke == 0 and server[specKey].elapsed == nil, "anchoring is separate from pumping")
assert(jack.getActionKey(server, controls[1].action) == "ads_tractor_jack_lower")
assert(jack.getActionKey(server, pump) == "ads_tractor_jack_pump")
assertLiftCollision(server, true)
assert(jack.getActionKey(server, action.TOGGLE_ADAPTER) == nil, "anchoring locks the lowered adapter")
jack.requestServer(server, player, action.TOGGLE_ADAPTER)
assert(server[specKey].adapterInstalled and server.dirty == 2, "server rejects toggling while anchored")
hit = server.i3dMappings.saddleAdapter
assert(jack.getTarget(player) == server, "aiming at the adapter collider still targets the jack")
hit = 10
transfer(true, 0)
assert(pickup(client), "clean update does not carry state")
assertLiftCollision(client, false)
transfer(true, 1)
assert(not pickup(client), "client cannot pick up an anchored jack")
assertLiftCollision(client, true)
assert(visible[client.i3dMappings.saddleAdapterVisual] == true and client[specKey].adapterInstalled)
for i = 1, cfg.PUMP_STROKES do
    jack.requestServer(server, player, pump)
    jack.requestServer(server, player, action.PUMP)
    assert(server[specKey].stroke == i, "a moving handle cannot start a second stroke")
    local available, marker, reason = jack.getActionKey(server, pump)
    assert(reason == "ads_tractor_jack_wait", "even the final stroke must finish before reporting maximum height")
    assert(available == nil and marker == "ads_tractor_jack_pump", "the pump remains visible but inactive during motion")
    jack.onUpdate(server, cfg.PUMP_MS / 4)
    transfer(i ~= 1, 1)
    assert(client.pose.jackLift == server.pose.jackLift and client.pose.jackPump > 0)
    assertAdapterAlignment(server)
    assertAdapterAlignment(client)
    jack.onUpdate(server, cfg.PUMP_MS)
    jack.onUpdate(client, cfg.PUMP_MS)
    assert(client.pose.jackLift == i / cfg.PUMP_STROKES and server.pose.jackLift == client.pose.jackLift)
end
assert(jack.getActionKey(server, action.PUMP) == nil and server.pose.jackLift == 1)
assert(select(2, jack.getActionKey(server, pump)) == "ads_tractor_jack_pump", "the marker remains visible at full height")
assert(select(3, jack.getActionKey(server, pump)) == "ads_tractor_jack_max_height")
local data = {}
local saved = {setValue = function(_, key, val) data[key] = val end,
    getValue = function(_, key, default) if data[key] == nil then return default end return data[key] end}
jack.saveToXMLFile(server, saved, "vehicle.ADS_TEST.adsTractorJack")
local restored = newJack(true, 12, {key = "vehicle", xmlFile = saved})
assert(physics[12] == RigidBodyType.KINEMATIC and restored.pose.jackLift == 1 and not pickup(restored))
assert(restored[specKey].adapterInstalled)
assertAdapterAlignment(restored)
assertLiftCollision(restored, true)
data["vehicle.ADS_TEST.adsTractorJack#adapterInstalled"] = nil
local legacy = newJack(true, 13, {key = "vehicle", xmlFile = saved})
assert(not legacy[specKey].adapterInstalled, "older saves default to the standard saddle")
assertLiftCollision(legacy, true)

jack.requestServer(server, player, action.ANCHOR_OR_LOWER)
assert(jack.getActionKey(server, controls[1].action) == nil, "the anchor point is inactive during descent")
assert(select(2, jack.getActionKey(server, pump)) == nil, "the pump marker is hidden during descent")
jack.onUpdate(server, cfg.LOWER_MS / 2)
assert(not pickup(server) and server.pose.jackLift == .5)
jack.requestServer(server, player, action.TOGGLE_ADAPTER)
assert(server[specKey].adapterInstalled, "an adapter cannot be removed while lowering")
assertLiftCollision(server, true)
transfer(true, 1)
assert(not pickup(client) and client.pose.jackLift == .5)
jack.onUpdate(client, cfg.LOWER_MS)
assert(not pickup(client), "only the server authorizes release")
assertLiftCollision(client, true)
jack.onUpdate(server, cfg.LOWER_MS)
transfer(true, 1)
assert(pickup(server) and pickup(client) and physics[10] == RigidBodyType.DYNAMIC)
assert(server.pose.jackLift == 0 and client.pose.jackLift == 0 and server.pose.jackPump == 0)
assertLiftCollision(server, false)
assertLiftCollision(client, false)
assert(jack.getActionKey(server, action.TOGGLE_ADAPTER) == "ads_tractor_jack_remove_adapter")
jack.requestServer(server, player, action.TOGGLE_ADAPTER)
transfer(true, 1)
assert(not server[specKey].adapterInstalled and not client[specKey].adapterInstalled)
assert(visible[client.i3dMappings.saddleAdapterVisual] == false)
assertLiftCollision(server, false)
assertLiftCollision(client, false)

-- A remote player's action must survive the request event as well as the
-- resulting vehicle state stream.
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
NetworkUtil = {writeNodeObject = write, readNodeObject = read}
streamWriteUIntN = function(id, value, bits) assert(bits == 2); write(id, value) end
streamReadUIntN = function(_, bits) assert(bits == 2); return read() end
dofile("scripts/events/ADS_TractorJackEvent.lua")
local remoteConnection = {getIsServer = function() return false end}
g_currentMission.connectionsToPlayer = {[remoteConnection] = player}
function server:getIsSynchronized() return true end
g_client = {getServerConnection = function()
    return {sendEvent = function(_, event)
        values, nextValue = {}, 1
        event:writeStream(1, remoteConnection)
        ADS_TractorJackEvent.emptyNew():readStream(1, remoteConnection)
        assert(nextValue == #values + 1)
    end}
end}
jack.request(player, server, action.TOGGLE_ADAPTER)
assert(server[specKey].adapterInstalled, "the dedicated toggle reaches the server through the request event")

jack.onDelete(restored)
assert(nodeObjects[restored.i3dMappings.liftArm] == nil and nodeObjects[restored.i3dMappings.saddle] == nil
    and nodeObjects[restored.i3dMappings.saddleAdapter] == nil)

-- Sounds: a host (server + client) hears a pump stroke and the pressure release when each
-- motion starts; a late reader of a motion under way does not replay it.
local played, loaded = {}, 0
ADS_Audio = {loadToolSamples = function(owner) assert(owner.adsAudioToolKind == "tractorJack"); loaded = loaded + 1 end,
    releaseToolSamples = function() end, play = function(_, id) played[#played + 1] = id end}
local host = newJack(true, 30)
host.isClient = true
jack.onLoad(host)
assert(loaded == 1, "a client loads the jack sounds")
jack.requestServer(host, player, action.ANCHOR_OR_LOWER)
jack.requestServer(host, player, action.PUMP)
assert(played[#played] == "tool.tractorJack.pump", "a pump stroke plays the pump sound")
jack.onUpdate(host, cfg.PUMP_MS)
jack.requestServer(host, player, action.ANCHOR_OR_LOWER)
assert(played[#played] == "tool.tractorJack.release" and #played == 2, "lowering plays the release sound")

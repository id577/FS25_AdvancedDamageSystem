g_currentModName = "ADS_TEST"
dofile("scripts/ADS_Config.lua")
dofile("scripts/items/ADS_TractorJack.lua")

local jack = ADS_TractorJack
local specKey = "spec_ADS_TEST.adsTractorJack"
local cfg = ADS_Config.TRACTOR_JACK
VehiclePropertyState = {SHOP_CONFIG = 1}
RigidBodyType = {KINEMATIC = 1, DYNAMIC = 2}
local physics, allowed, hit = {}, true, 10
local filters, nodeObjects = {}, {}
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
function getCollisionFilterMask() return VEHICLE_MASK end
function setCollisionFilter(node, group, mask) filters[node] = {group, mask} end
I3DUtil = {indexToObject = function(_, name, mappings) return mappings[name] end}

local function assertLiftCollision(object, active)
    local expectedGroup = active and VEHICLE_GROUP or 0
    local expectedMask = active and VEHICLE_MASK or 0
    for _, node in pairs(object.i3dMappings) do
        assert(filters[node][1] == expectedGroup and filters[node][2] == expectedMask)
    end
end

local function newJack(server, node, savegame)
    local self = {rootNode = node, isServer = server, [specKey] = {}, isAddedToPhysics = true,
        components = {{node = node, isDynamic = true}}, pose = {}, dirty = 0,
        i3dMappings = {liftArm = node * 10 + 1, saddle = node * 10 + 2}}
    physics[node] = RigidBodyType.DYNAMIC
    nodeObjects[node] = self
    function self:getNextDirtyFlag() return 1 end
    function self:raiseActive() end
    function self:raiseDirtyFlags() self.dirty = self.dirty + 1 end
    function self:removeFromPhysics() self.isAddedToPhysics = false end
    function self:addToPhysics() self.isAddedToPhysics = true end
    function self:setAnimationTime(name, value) self.pose[name] = value end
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
jack.requestServer(server, player, false)
assert(pickup(server), "farm access required to anchor")
allowed = true
players[2] = {hands = {spec_hands = {heldItemNode = server.rootNode}}}
jack.requestServer(server, player, false)
assert(pickup(server), "another player's held jack cannot be anchored")
players[2] = nil
jack.requestServer(server, player, false)
assert(physics[10] == RigidBodyType.KINEMATIC and not pickup(server) and server.isAddedToPhysics)
assertLiftCollision(server, true)
hit = server.i3dMappings.saddle
assert(jack.getTarget(player) == server, "aiming at a separate collider still targets the jack")
hit = 10
transfer(true, 0)
assert(pickup(client), "clean update does not carry state")
assertLiftCollision(client, false)
transfer(true, 1)
assert(not pickup(client), "client cannot pick up an anchored jack")
assertLiftCollision(client, true)
for i = 1, cfg.PUMP_STROKES do
    jack.requestServer(server, player, true)
    jack.requestServer(server, player, true)
    assert(server[specKey].stroke == i, "a moving handle cannot start a second stroke")
    jack.onUpdate(server, cfg.PUMP_MS / 4)
    transfer(i ~= 1, 1)
    assert(client.pose.jackLift == server.pose.jackLift and client.pose.jackPump > 0)
    jack.onUpdate(server, cfg.PUMP_MS)
    jack.onUpdate(client, cfg.PUMP_MS)
    assert(client.pose.jackLift == i / cfg.PUMP_STROKES and server.pose.jackLift == client.pose.jackLift)
end
assert(jack.getActionKey(server, true) == nil and server.pose.jackLift == 1)
local data = {}
local saved = {setValue = function(_, key, val) data[key] = val end,
    getValue = function(_, key, default) if data[key] == nil then return default end return data[key] end}
jack.saveToXMLFile(server, saved, "vehicle.ADS_TEST.adsTractorJack")
local restored = newJack(true, 12, {key = "vehicle", xmlFile = saved})
assert(physics[12] == RigidBodyType.KINEMATIC and restored.pose.jackLift == 1 and not pickup(restored))
assertLiftCollision(restored, true)

jack.requestServer(server, player, false)
jack.onUpdate(server, cfg.LOWER_MS / 2)
assert(not pickup(server) and server.pose.jackLift == .5)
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
jack.onDelete(restored)
assert(nodeObjects[restored.i3dMappings.liftArm] == nil and nodeObjects[restored.i3dMappings.saddle] == nil)

-- Sounds: a host (server + client) hears a pump stroke and the pressure release when each
-- motion starts; a late reader of a motion under way does not replay it.
local played, loaded = {}, 0
ADS_Audio = {loadToolSamples = function(owner) assert(owner.adsAudioToolKind == "tractorJack"); loaded = loaded + 1 end,
    releaseToolSamples = function() end, play = function(_, id) played[#played + 1] = id end}
local host = newJack(true, 30)
host.isClient = true
jack.onLoad(host)
assert(loaded == 1, "a client loads the jack sounds")
host[specKey].anchored = true
jack.requestServer(host, player, true)
assert(played[#played] == "tool.tractorJack.pump", "a pump stroke plays the pump sound")
jack.onUpdate(host, cfg.PUMP_MS)
jack.requestServer(host, player, false)
assert(played[#played] == "tool.tractorJack.release" and #played == 2, "lowering plays the release sound")

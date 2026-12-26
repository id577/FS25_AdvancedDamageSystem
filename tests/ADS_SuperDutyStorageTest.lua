-- The SU-400's drawer and shelf use the same eight saved and networked slots.
local function no() return false end
local function yes() return true end
local function noop() end

g_currentModName, g_currentModDirectory = "ADS_TEST", ""
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = noop
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_FieldServiceSkid.lua")
dofile("scripts/items/ADS_VehicleToolBox.lua")
dofile("scripts/items/ADS_ToolCase.lua")
dofile("scripts/events/ADS_VehicleToolBoxEvent.lua")

local Skid, Box, Case = ADS_FieldServiceSkid, ADS_VehicleToolBox, ADS_ToolCase
local ToolBoxEvent = ADS_VehicleToolBoxEvent
local nodes = { body = {0, 0, 0}, player = {1.8, 0, -0.2725},
    drawer = {1.148, 1.357, -0.2725}, shelf = {1.02, 1.53, -0.2725} }
function getWorldTranslation(node) return unpack(nodes[node]) end
function worldToLocal(node, x, y, z)
    local nx, ny, nz = getWorldTranslation(node)
    return x - nx, y - ny, z - nz
end
I3DUtil = {indexToObject = function(_, key, mappings) return mappings[key] end}

local objects = {}
local function write(stream, value) stream[#stream + 1] = value; return value end
local function read(stream) return table.remove(stream, 1) end
streamWriteUIntN, streamWriteUInt8, streamWriteUInt16, streamWriteBool = write, write, write, write
streamReadUIntN, streamReadUInt8, streamReadUInt16, streamReadBool = read, read, read, read
NetworkUtil = {
    getObjectId = function(object) return object.id end,
    getObject = function(id) return objects[id] end,
    writeNodeObject = function(stream, object) write(stream, object.id) end,
    readNodeObject = function(stream) return objects[read(stream)] end,
    writeNodeObjectId = write,
    readNodeObjectId = read,
}
local aim, wheelOpen = "drawer", false
local hands = {spec_hands = {}, dropHeldItem = function(self) self.spec_hands.heldItemNode = nil end}
local player = {rootNode = "player", hands = hands, getIsInVehicle = no, getHeldHandTool = noop,
    getAreHandsHoldingObject = function() return hands.spec_hands.heldItemNode ~= nil end}
player.targeter = {getLastLookRay = function()
    local x, _, z = getWorldTranslation(player.rootNode)
    local ax, ay, az = getWorldTranslation(aim)
    local dx, dy, dz = ax - x, ay - 1.65, az - z
    local length = math.sqrt(dx * dx + dy * dy + dz * dz)
    return x, 1.65, z, dx / length, dy / length, dz / length
end}
ADS_ServicePointHud = {isCaseWheelOpenOn = function() return wheelOpen end}

local outgoing, incoming, broadcast
local server = {broadcastEvent = function(_, event) broadcast = event end}
local clientConnection = {getIsServer = no, sendEvent = function(_, event) incoming = event end}
local serverConnection = {getIsServer = yes, sendEvent = function(_, event) outgoing = event end}
g_client = {getServerConnection = function() return serverConnection end}
local access = true
g_currentMission = {
    accessHandler = {canPlayerAccess = function() return access end},
    connectionsToPlayer = {[clientConnection] = player},
    getNodeObject = function(_, node) return objects[node] end,
}
g_i18n = {getText = function(_, key)
    assert(key == "ads_sd_tools_store")
    return "Put away (%d/%d)"
end}

ADS_Canisters = {
    CANISTER_CAPACITY_LITERS = 10,
    getCanisterFluid = function(item) return item.fillType, 0, item.capacity end,
    isToolItem = function(item) return item.tool end,
    isGreaseCartridgeItem = function(item) return item.cartridge end,
    isParked = function(item) return item.parked end,
    isStored = function(item) return item.parked end,
    parkStoredServer = function(item) item.parked = true end,
    canTakeIntoHands = yes, isGrippable = yes,
    gripStoredServer = function(_, item) item.parked = false; hands.spec_hands.heldItemNode = item.rootNode; return true end,
}
ADS_SparePartsBox = {
    isBox = function(item) return item.box ~= nil end,
    getState = function(item) return item.box end,
    isReserved = function(item) return item.reserved end,
    isLooseFilter = function(item) return item.looseFilter end,
}
ADS_ConsumablePack = {isGrippable = function(item) return item.pack ~= nil end,
    getPartState = function(item) return item.pack end}

local bayOpen, speed, carrierSpeed = false, 0, 0
local body = {
    id = 1, rootNode = "body", ["spec_ADS_TEST.adsFieldServiceSkid"] = {},
    typeName = "ADS_TEST.adsSuperDutyWorkshop", isServer = true,
    i3dMappings = {workshopDrawerLocker = "drawer", workshopShelfLocker = "shelf"},
    adsGetIsDailyServiceBayOpen = function(_, index) assert(index == 7); return bayOpen end,
    getNextDirtyFlag = function() return 1 end, getLastSpeed = function() return speed end,
    getDynamicMountObject = function() return {getLastSpeed = function() return carrierSpeed end} end,
    getOwnerFarmId = function() return 1 end, getIsSynchronized = yes,
    getFullName = function() return "SU-400" end, xmlFile = {getValue = noop},
}
objects[body.id] = body
Skid.onLoad(body)

local function hold(item)
    item.id = item.id or #objects + 1
    item.rootNode = item.id
    item.getOwnerFarmId = function() return item.farm or 1 end
    nodes[item.rootNode], objects[item.id] = nodes.player, item
    hands.spec_hands.heldItemNode = item.rootNode
end

local function deliver(event, sender, recipient)
    local stream = {}
    event:writeStream(stream, sender)
    ToolBoxEvent.emptyNew():readStream(stream, recipient)
    assert(#stream == 0)
end

g_localPlayer = player
local sizes = ADS_Config.SPARE_PARTS_BOX.PREVIEW_SIZES
local pump = {box = sizes.M, uniqueId = "engine-oil-pump"}
hold(pump)
assert(Skid.getStorageDisplayMarker(body, player) == nil and Case.getReturnChoice(body, player) == nil)
bayOpen = true
assert(Box.getSlotCount(body) == 8 and Case.getMarker(body, player) == "drawer")
local action, title = Case.getReturnChoice(body, player)
assert(action == Box.ACTION_STORE and title == "Put away (1/8)")
aim = "shelf"
assert(Case.getMarker(body, player) == "shelf" and Case.getReturnChoice(body, player) == action)
wheelOpen, aim = true, "drawer"
assert(Case.getMarker(body, player) == "shelf", "the wheel keeps its anchor while selecting a sector")
wheelOpen = false
assert(Case.getMarker(body, player) == "drawer")

for _, item in ipairs({{box = sizes.S}, {box = sizes.L}, {fillType = 1, capacity = 10},
        {fillType = 1, capacity = 30}, {pack = {targetId = "airFilter"}}, {pack = {targetId = "battery"}},
        {box = sizes.S, looseFilter = true}, {tool = true}, {cartridge = true}}) do
    hold(item)
    assert(Case.getReturnChoice(body, player) == action)
end
for _, item in ipairs({{box = sizes.M, reserved = true}, {box = sizes.L, farm = 2},
        {fillType = 1, capacity = 200}, {pack = {targetId = "unknown"}}}) do
    hold(item)
    assert(Case.getReturnChoice(body, player) == nil)
end

hold(pump)
aim = "shelf"
assert(Case.request(body, action, pump) and outgoing.item == pump and outgoing.compartment == 0)
assert(not player:getAreHandsHoldingObject(), "client releases a bare-hand item before sending")
g_server, g_localPlayer, bayOpen = server, nil, false
deliver(outgoing, serverConnection, clientConnection)
assert(incoming.code == Box.FEEDBACK.UNAVAILABLE and Box.getSlotItem(body, 1) == nil and not pump.parked)
bayOpen, incoming = true, nil
deliver(outgoing, serverConnection, clientConnection)
assert(incoming == nil and pump.parked and Box.getSlotItem(body, 1) == pump)

local savedValues = {}
local xml = {
    setValue = function(_, key, value) savedValues[key] = value end,
    getValue = function(_, key) return savedValues[key] end,
    hasProperty = function(_, key) return savedValues[key .. "#slot"] ~= nil end,
}
Skid.saveToXMLFile(body, xml, "vehicle.ADS_TEST.adsFieldServiceSkid")
Box.reset()
g_currentMission.vehicleSystem = {vehicles = {pump}}
Skid.onPostLoad(body, {key = "vehicle", xmlFile = xml})
Box.update(1)
assert(Box.getSlotItem(body, 1) == pump and pump.parked, "the medium box survives save and load")

g_server, g_localPlayer = nil, player
deliver(broadcast, clientConnection, serverConnection)
aim = "drawer"
local first, count = Box.getSlotRange(body, player)
assert(Case.getMarker(body, player) == "drawer" and first == 1 and count == 8 and Box.getSlotItem(body, 1) == pump)
assert(Case.request(body, 1, pump))
g_server, g_localPlayer = server, nil
deliver(outgoing, serverConnection, clientConnection)
assert(Box.getSlotItem(body, 1) == nil and not pump.parked and player:getAreHandsHoldingObject())
g_server, g_localPlayer = nil, player
deliver(broadcast, clientConnection, serverConnection)
assert(Box.getSlotItem(body, 1) == nil and Case.getReturnChoice(body, player) == action)

speed = 2
assert(Skid.getStorageDisplayMarker(body, player) == nil)
speed, carrierSpeed = 0, 2
assert(Case.getMarker(body, player) == nil)
carrierSpeed, access = 0, false
assert(Case.getMarker(body, player) == nil)
access = true
nodes.player = {-1.8, 0, -0.2725}
assert(Case.getMarker(body, player) == nil, "the other side of the body cannot use the locker")
nodes.player = {3.8, 0, -0.2725}
assert(Case.getMarker(body, player) == nil and Skid.getStorageDisplayMarker(body, player) ~= nil,
    "approach marker stays visible outside interaction reach")
nodes.player = {1.03, 1.53, 1.927}
assert(Case.getMarker(body, player) == "shelf" and Box.getAccessBlock(body, player, 0) == nil,
    "the shelf has its own reach even when the drawer marker is too far")

print("ADS_SuperDutyStorageTest: PASS")

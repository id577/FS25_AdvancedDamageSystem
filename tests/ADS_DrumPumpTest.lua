-- LP-200 sockets use the original physical item, including after a save or a failed grip.
g_currentModName, g_currentModDirectory, g_server = "ADS_TEST", "/mod/", {}
VehiclePropertyState = {SHOP_CONFIG = 99}
FillType = {UNKNOWN = 0, DIESEL = 1}
g_fillTypeManager = {getFillTypeNameByIndex = function() return "ADS_MOTOR_OIL_ORIGINAL" end,
    getFillTypeIndexByName = function() return 5 end}
math.clamp = function(n, a, b) return math.max(a, math.min(n, b)) end
dofile("scripts/ADS_Config.lua")
dofile("scripts/items/ADS_Canisters.lua")
dofile("scripts/items/ADS_VehicleToolBox.lua")
dofile("scripts/items/ADS_OilDispenser.lua")
dofile("scripts/items/ADS_BarrelPallet.lua")
local B, C, T = ADS_BarrelPallet, ADS_Canisters, ADS_VehicleToolBox
local spec = ADS_OilBarrels.PALLET_SPEC
local function owner(self) return self.farmId end
local function no() return false end
local function zero() return 0 end
local pump = {customEnvironment = g_currentModName, configFileName = "/mod/objects/drumPump/drumPumpItem.xml",
    uniqueId = "pump17", rootNode = 17, farmId = 1, getOwnerFarmId = owner}
local tool = {[C.HAND_TOOL_SPEC_NAME] = {}, getCanisterVehicle = function() return pump end}
assert(C.isDrumPump(pump) and C.isGrippable(pump))
assert(C.getHandToolFilenameFor(pump) == "/mod/objects/drumPump/drumPumpHand.xml")
local player = {rootNode = 5, farmId = 1, getIsInVehicle = no, getAreHandsHoldingObject = no,
    getHeldHandTool = function(self) return self.held end, held = tool}
local far = false
function localToWorld() return far and 30 or 0, 1, 0 end
function getWorldTranslation() return 0, 1, 0 end
function getWorldRotation() return 0, 0, 0 end
ADS_Utils = {getDropPositionBesideVehicle = getWorldTranslation, isHeadlessServer = function() return true end}
NetworkUtil = {getObjectId = function(item) return item.rootNode end}
g_currentMission = {vehicleSystem = {vehicles = {pump}}}
local failed
C.canTakeIntoHands = function() return true end
C.storeHeldServer = function(p, proxy, item)
    assert(p.held == proxy and item == pump)
    item.stored, p.held = true, nil
    return true
end
C.gripStoredServer = function(p, item, _, rollback)
    assert(item == pump and pump.stored)
    if failed then failed = rollback; return true end
    p.held, item.stored = tool, false
    return true
end
C.isStored = function(item) return item.stored end
C.parkStoredServer = function(item) item.stored = true end
C.unparkStoredServer = function(item) item.stored = false end
local pallet = {
    [spec] = {}, rootNode = 12, farmId = 1, getOwnerFarmId = owner, isServer = true,
    spec_fillUnit = {fillUnits = {{startFillTypeIndex = 5}, {startFillTypeIndex = 5}, {startFillTypeIndex = 5}, {startFillTypeIndex = 5}}},
    configurations = {multipleItemPurchaseAmount = 2}, raiseDirtyFlags = no,
    getFillUnitFillType = function() return 5 end, getLastSpeed = zero, getNextDirtyFlag = function() return 1 end,
    getFillUnitFillLevel = function(_, index) return index <= 2 and 200 or 0 end,
    xmlFile = {iterator = function() return ipairs({1, 2, 3, 4}) end}
}
function pallet.xmlFile:getValue(key, default)
    if key:find("infoTitleKey") then return nil end
    if key:find("independentDrums") then return true end
    if default ~= nil then return default end
    return 1
end
getNumOfChildren, link, setTranslation, setVisibility = zero, no, no, no
createTransformGroup = function() return {} end
ADS_OilBarrels.initCollision, ADS_OilBarrels.setCollisionEnabled = no, no
ADS_OilBarrels.getLabelKey = function() return "motor_oil_original" end
B.onLoad(pallet)
assert(#B.getPumpSockets(pallet) == 4)
local trolley = {[ADS_OilBarrels.DISPENSER_SPEC] = {fillUnitIndex = 1, drum = {present = false}},
    getFillUnitFillLevel = zero, getFillUnitSupportsFillType = function() return true end}
local function request(action, index)
    return T.requestServer(pallet, player, action, nil, action ~= 0 and pump or nil, index)
end
assert(not request(0, 3) and not request(0, 0), "empty and invalid positions")
player.farmId = 2
assert(not request(0, 2))
player.farmId, far = 1, true
assert(not request(0, 2))
far = false
pump.configFileName = "/mod/objects/jumperCables/jumperCablesItem.xml"
assert(not request(0, 2), "other handheld tool")
pump.configFileName = "/mod/objects/drumPump/drumPumpItem.xml"
assert(request(0, 2) and player.held == nil and T.getSlots(pallet)[2] == pump)
local function nextDrum() return select(2, ADS_OilBarrels.canLoadFromPallet(pallet, trolley)) end
assert(nextDrum() == 1, "the trolley skips the drum with the pump")
assert(not B.getCanBeSold(pallet, function() return true end))
assert(B.getIsInUse(pallet, no), "mounted pumps prevent storage and remote sale")
assert(not request(1, 2) and not request(0, 2) and not request(1, 1))
local count, ids = T.getNetworkState(pallet)
assert(count == 4 and ids[2] == 17 and ids[1] == 0)
local xml = {}
function xml:setValue(k, v) self[k] = v end
function xml:getValue(k) return self[k] end
function xml:hasProperty(k) return self[k .. "#slot"] ~= nil end
B.saveToXMLFile(pallet, xml, "v.ADS_TEST.adsBarrelPallet")
T.reset()
pump.stored = false
B.onPostLoad(pallet, {key = "v", xmlFile = xml})
assert(B.hasPump(pallet, 2), "pending slot is reserved")
T.update(20)
assert(T.getSlots(pallet)[2] == pump and pump.stored)
failed = true
assert(request(2, 2))
failed(pump)
failed = false
assert(T.getSlots(pallet)[2] == pump, "failed grip restores the same slot")
assert(not T.requestServer(pallet, player, 2, nil, {}, 2) and T.getSlotItem(pallet, 2) == pump,
    "a request for a different pump leaves the socket unchanged")
B.requestPump(pallet, 2, player, false)
assert(player.held == tool and not B.hasPump(pallet, 2))
assert(nextDrum() == 2)
assert(not B.getIsInUse(pallet, no))
assert(request(0, 2))
B.setDrum(pallet, 2, nil)
assert(not pump.stored and not B.hasPump(pallet, 2), "unexpected drum loss releases the physical pump")
player.held, failed = tool, true
assert(request(0, 1) and request(1, 1))
pallet.isDeleted, pallet.rootNode = true, nil
T.onVehicleDelete(pallet)
failed(pump)
assert(not pump.stored and T.getStoredContainer(pump) == nil, "failed grip after deletion returns pump to world")
pallet.isDeleted, pallet.rootNode = false, 12
g_server = nil
T.applyNetworkState(12, count, ids)
assert(B.hasPump(pallet, 2) and not B.hasPump(pallet, 1))

-- A socket can appear before its physical pump is available on a joining client.
local function paintMesh(material, color)
    return {materials = {[0] = "fixed atlas", [1] = material}, color = color}
end
local function setPumpPaint(item, material, color)
    item.components = {}
    item.i3dMappings = {pumpBody = paintMesh(material, color), leverVisual = paintMesh(material, color)}
end
local function assertPaint(body, lever, material, red)
    for _, node in ipairs({body, lever}) do
        assert(node.materials[0] == "fixed atlas" and node.materials[1] == material and node.color[1] == red)
    end
end
local graphite = {0.059, 0.064, 0.078, 1}
local soundCount, paintCount, loadCount = 0, 0, 0
local body, lever
function getChildAt(node, index) return node.children[index + 1] end
function getNumOfChildren(node) return node.children ~= nil and #node.children or 0 end
function getHasClassId(node, id) return id == ClassIds.SHAPE and node.materials ~= nil end
function getMaterial(node, index) return node.materials[index] end
function setMaterial(node, material, index)
    assert(index == 1, "the fixed texture atlas must not be changed")
    node.materials[index] = material
    paintCount = paintCount + 1
end
function getHasShaderParameter(node, name, index) return name == "colorScale" and index == 1 and node.color ~= nil end
function getShaderParameter(node, _, index) assert(index == 1); return unpack(node.color) end
function setShaderParameter(node, _, red, green, blue, alpha, shared, index)
    assert(index == 1 and not shared, "one painted pump must not tint other instances")
    node.color = {red, green, blue, alpha}
end
entityExists, delete = function() return true end, no
ClassIds = {SHAPE = 1}
I3DUtil = {indexToObject = function(_, id, mappings) return mappings[id] end}
g_i3DManager = {
    loadSharedI3DFile = function()
        loadCount = loadCount + 1
        body, lever = paintMesh("graphite", graphite), paintMesh("graphite", graphite)
        return {children = {{children = {body, {children = {lever}}}}}}, 1
    end,
    releaseSharedI3DFile = no
}
ADS_Utils.isHeadlessServer = no
ADS_Audio = {playAt = function() soundCount = soundCount + 1 end}
g_time = 4000
pallet.isClient = true
local remoteObjects = {}
NetworkUtil.getObject = function(id) return remoteObjects[id] end
B.updatePumpVisuals(pallet)
assertPaint(body, lever, "graphite", graphite[1])
assert(loadCount == 1 and paintCount == 0 and soundCount == 1)

local synchronized = false
pump.getIsSynchronized = function() return synchronized end
remoteObjects[17] = pump
setPumpPaint(pump, "navy", {0.017, 0.043, 0.119, 1})
B.updatePumpVisuals(pallet)
assert(paintCount == 0, "wait for native vehicle configuration to finish")
synchronized = true
B.updatePumpVisuals(pallet)
B.updatePumpVisuals(pallet)
assertPaint(body, lever, "navy", 0.017)
assert(loadCount == 1 and paintCount == 2 and soundCount == 1, "painting a resolved item happens once")

local replacement = {customEnvironment = g_currentModName, configFileName = pump.configFileName}
setPumpPaint(replacement, "ochre", {0.360, 0.237, 0.066, 1})
T.applyNetworkState(12, count, {[2] = 18})
B.updatePumpVisuals(pallet)
assert(paintCount == 2, "an unresolved replacement cannot supply paint")
remoteObjects[18] = replacement
B.updatePumpVisuals(pallet)
B.updatePumpVisuals(pallet)
assertPaint(body, lever, "ochre", 0.360)
assert(loadCount == 1 and paintCount == 4 and soundCount == 1, "a different pump repaints the existing socket visual")

T.applyNetworkState(12, count, {})
B.updatePumpVisuals(pallet)
local socket = B.getPumpSockets(pallet)[2]
assert(not B.hasPump(pallet, 2) and socket.visual == nil and socket.paintedItem == nil and soundCount == 2)

dofile("scripts/items/ADS_CanisterHandTool.lua")
local H = adsCanisterHandTool
local handSpec = "spec_ADS_TEST.adsCanisterHandTool"
local function newProxy()
    local hand = {isClient = true, components = {}, getNextDirtyFlag = function() return 1 end,
        getCarryingPlayer = no, raiseActive = no, i3dMappings = {drumPumpVisual = {},
            pumpBody = paintMesh("graphite", graphite), leverVisual = paintMesh("graphite", graphite)}}
    H.onLoad(hand)
    return hand
end
local proxy = newProxy()
H.setCanisterVehicle(proxy, replacement)
assertPaint(proxy.i3dMappings.pumpBody, proxy.i3dMappings.leverVisual, "ochre", 0.360)
assertPaint(pump.i3dMappings.pumpBody, pump.i3dMappings.leverVisual, "navy", 0.017)

-- A remote hand proxy can resolve the object before the native paint is ready.
local parks = 0
C.parkFromClientSnapshot = function(item)
    assert(item == pump)
    parks = parks + 1
end
local joiningProxy = newProxy()
joiningProxy[handSpec].pendingVehicleId = 17
synchronized = false
H.onUpdate(joiningProxy, 16)
H.onUpdate(joiningProxy, 16)
assert(H.getCanisterVehicle(joiningProxy) == pump and parks == 1, "grip resolution and parking happen only once")
assertPaint(joiningProxy.i3dMappings.pumpBody, joiningProxy.i3dMappings.leverVisual, "graphite", graphite[1])
synchronized = true
H.onUpdate(joiningProxy, 16)
H.onUpdate(joiningProxy, 16)
assertPaint(joiningProxy.i3dMappings.pumpBody, joiningProxy.i3dMappings.leverVisual, "navy", 0.017)
assert(parks == 1 and paintCount == 8, "ready paint copies once without parking again")

local releasedProxy = newProxy()
releasedProxy[handSpec].pendingVehicleId = 17
synchronized = false
H.onUpdate(releasedProxy, 16)
releasedProxy[handSpec].isReleased = true
synchronized = true
H.onUpdate(releasedProxy, 16)
assertPaint(releasedProxy.i3dMappings.pumpBody, releasedProxy.i3dMappings.leverVisual, "graphite", graphite[1])
assert(parks == 2 and paintCount == 8, "release cancels the pending visual copy")

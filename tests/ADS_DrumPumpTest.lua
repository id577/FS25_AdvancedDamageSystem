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
    return T.requestServer(pallet, player, action, nil, nil, index)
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
assert(request(2, 2) and player.held == tool and not B.hasPump(pallet, 2))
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
T.applyNetworkState(12, count, {})
assert(not B.hasPump(pallet, 2))

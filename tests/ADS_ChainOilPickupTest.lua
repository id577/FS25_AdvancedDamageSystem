dofile("scripts/ADS_Units.lua")
-- Exercise shop pricing, carry poses and the server's two asynchronous pickup loads.
g_currentModName, g_currentModDirectory = "ADS", "/mod/"
g_server = {}
math.clamp = function(v, low, high) return math.max(low, math.min(high, v)) end
AdvancedDamageSystem = {sanitizeNumber = function(v, fallback, low)
    return math.max(tonumber(v) or fallback, low)
end}
g_storeManager = {getItemByXMLFilename = function(_, path) return {xmlFilename=path} end}
g_i18n = { getText = function(_, key) return key == "ads_vehicle_toolbox_take" and "Take: %s" or key end }
VehiclePropertyState = { OWNED = 1, SHOP_CONFIG = 2 }
VehicleLoadingState = { OK = 1 }
HandToolLoadingState = { OK = 1, ERROR = 2 }
FillType = { UNKNOWN = 0 }
ToolType = { UNDEFINED = 0 }
HandToolHands = {}
g_fillTypeManager = {
    getFillTypeIndexByName = function(_, name) return name == "ADS_CHAIN_OIL" and 11 or FillType.UNKNOWN end,
    getFillTypeNameByIndex = function(_, index) return index == 11 and "ADS_CHAIN_OIL" or "UNKNOWN" end
}
function getWorldTranslation(node) return node, 0, 0 end
function getWorldRotation() return 0, 0, 0 end
function fileExists(filename) return filename == "/mod/images/icons/service/consumables/chainOil.dds" end
MathUtil = { vector3Length = function(x, y, z) return math.sqrt(x * x + y * y + z * z) end }

local access, targeted = true, nil
g_currentMission = {
    accessHandler = { canPlayerAccess = function() return access end },
    getNodeObject = function(_, node) return targeted ~= nil and targeted.rootNode == node and targeted or nil end,
    showBlinkingWarning = function() end
}
ADS_Workshop = { canUseServiceTools = function() return access end }
ADS_CanisterEvent = { broadcastParkState = function() end }

local vehicleLoad, toolLoad
local function makeLoader(assignCallback)
    return function()
        local data = {
            load = function(self, callback, target, arguments)
                self.finish = function(result, state) callback(target, result, state, arguments) end
                assignCallback(self)
            end
        }
        for _, key in ipairs({"Filename", "OwnerFarmId", "Configurations", "Position", "PropertyState",
            "IsSaved", "IsRegistered", "CanBeDropped"}) do
            data["set" .. key] = function(self, value) self[key] = value end
        end
        return data
    end
end
VehicleLoadingData = { new = makeLoader(function(data) vehicleLoad = data end) }
HandToolLoadingData = { new = makeLoader(function(data) toolLoad = data end) }

dofile("scripts/ADS_Config.lua")
dofile("scripts/items/ADS_Canisters.lua")
dofile("scripts/items/ADS_CanisterHandTool.lua")
dofile("scripts/items/ADS_GreaseBox.lua")
dofile("scripts/items/ADS_VehicleToolBox.lua")
local canisters, boxes, toolBox = ADS_Canisters, ADS_GreaseBox, ADS_VehicleToolBox
local path = "/mod/objects/chainService/"
local specName = "spec_ADS.adsGreaseBox"
local player = {
    farmId = 1,
    rootNode = 1,
    hands = { spec_hands = {} },
    targeter = { getClosestTargetedNodeFromType = function() return targeted and targeted.rootNode end },
    getIsInVehicle = function() return false end,
    getAreHandsHoldingObject = function(self) return self.hands.spec_hands.heldItemNode ~= nil end,
    getIsHoldingHandTool = function(self) return self.tool ~= nil end,
    getCanPickupHandTool = function() return true end,
    getHeldHandTool = function(self) return self.tool ~= nil and not self.tool.isDeleted and self.tool or nil end,
    setCurrentHandTool = function(self, tool)
        self.tool = tool
        self.carriedHandTools = tool ~= nil and {tool} or {}
    end
}
g_localPlayer = player

local material = ADS_ServiceMaterial
local function near(a,b) assert(math.abs(a-b)<0.00001, tostring(a) .. " vs " .. tostring(b)) end
local function item(filename, level, savegame)
    local object = {
        isServer = true, getNextDirtyFlag = function() return 1 end, raiseDirtyFlags = function() end,
        ["spec_ADS.adsServiceMaterial"] = {},
        level = level, rootNode = 2, components = {}, i3dMappings = { visual = 100 }, isAddedToPhysics = true,
        customEnvironment = "ADS", configFileName = path .. filename, fillType = 11,
        getFillUnitFillLevel = function(self) return self.level end,
        getFillUnitFillType = function(self) return self.fillType end,
        getOwnerFarmId = function() return 1 end,
        addFillUnitFillLevel = function(self, farm, index, amount, kind)
            assert(farm == 1 and index == 1 and kind == self.fillType)
            local previous = self.level
            self.level = math.max(previous + amount, 0)
            if self[specName] ~= nil then boxes.updateCartridges(self) end
            return self.level - previous
        end,
        removeFromPhysics = function(self) self.isAddedToPhysics = false end,
        addToPhysics = function(self) self.isAddedToPhysics = true end,
        setAbsolutePosition = function(self, x, y, z) self.position = {x, y, z} end,
        setVisibility = function(self, visible) self.visible = visible end,
        register = function(self) assert(self.isVehicleSaved); self.registered = true end,
        delete = function(self) self.isDeleted = true end
    }
    material.onLoad(object, savegame)
    material.onLoadFinished(object, savegame)
    return object
end

local visibility, slots = {}, 0
function getNumOfChildren(node) assert(node == 10); return slots end
function getChildAt(node, index) assert(node == 10); return index + 10 end
function setVisibility(node, value) visibility[node] = value end

local function makeBox(count, level)
    slots, visibility = count, {}
    local box = item("chainOilBox" .. count .. ".xml", level)
    box[specName] = {}
    box.spec_fillUnit = { fillUnits = { { startFillTypeIndex = 11 } } }
    box.xmlFile = { getValue = function(_, key)
        assert(key == "vehicle.adsGreaseBox#bottleNode")
        return 10
    end }
    boxes.onLoad(box)
    return box
end

local shopItem = { xmlFilename = path .. "buy_chainOil.xml", configurations = {
    multipleItemPurchaseAmount = {{name = "1"}, {name = "5"}, {name = "10"}}
}}
for id, expected in ipairs({8, 36, 72}) do
    assert(canisters.getShopPrice(shopItem, {multipleItemPurchaseAmount = id}) == expected)
end
assert(canisters.getShopPrice({xmlFilename = path .. "chainOilBox5.xml"}) == 36)
assert(canisters.getShopPrice({xmlFilename = path .. "chainOilBox10.xml"}) == 72)

local bottle, oiler = item("chainOil.xml", 500), item("leverOiler.xml", 0)
near(material.getCost(bottle),8)
near(material.getCost(oiler),0)
-- The old oiler's own purchase price is never counted as oil. Once
-- remaining cost exists, including zero, it overrides retail estimates.
local values = {["v#price"]=35}
local xml = {getValue=function(_,key,default) return values[key] or default end,
    setValue=function(_,key,value) values[key]=value end}
local saved = {key="v",xmlFile=xml}
near(material.getCost(item("leverOiler.xml",125,saved)),2)
near(material.getCost(item("chainOilBox5.xml",1250,saved)),18)
near(material.getCost(item("chainOil.xml",250,saved)),4)
material.setCost(oiler,1.8)
material.saveToXMLFile(oiler,xml,"v.ADS.adsServiceMaterial")
near(material.getCost(item("leverOiler.xml",125,saved)),1.8)
material.setCost(oiler,0)
material.saveToXMLFile(oiler,xml,"v.ADS.adsServiceMaterial")
near(material.getCost(item("leverOiler.xml",125,saved)),0)
for _, looseItem in ipairs({bottle, oiler}) do
    assert(canisters.isGrippable(looseItem) and not canisters.isCanister(looseItem))
    assert(not canisters.canUsePickupPoint(player, looseItem))
end
assert(toolBox.getItemKind(bottle) == toolBox.KIND.CHAIN_OIL)
assert(toolBox.getItemKind(oiler) == toolBox.KIND.TOOL)
assert(toolBox.getItemIcon(bottle).icon == "images/icons/service/consumables/chainOil.dds")
assert(toolBox.getItemIcon(oiler).icon == "images/icons/service/leverOiler.dds")
assert(canisters.getHandToolFilenameFor(bottle) == path .. "chainOilHand.xml")
assert(canisters.getHandToolFilenameFor(oiler) == path .. "leverOilerHand.xml")

local pose
I3DUtil = { indexToObject = function(_, name, mappings) return mappings[name] end }
function createTransformGroup() pose = {}; return 200 end
function link(parent, child) assert((parent == 300 and child == 200) or (parent == 200 and child == 400)) end
function setTranslation(node, x, y, z) if node == 200 then pose.translation = {x, y, z} end end
function setRotation(node, x, y, z) assert(node == 200); pose.rotation = {x, y, z} end
function clone(node) assert(node == 100); return 400 end
canisters.applyCarryVisuals(bottle, { isClient = true }, 300)
assert(pose.translation[2] == -0.08 and pose.rotation[2] == math.rad(90) and visibility[400], "carry the bottle neck forward like the larger cans")
canisters.applyCarryVisuals(oiler, { isClient = true }, 300)
assert(pose.translation[2] == -0.076 and pose.translation[3] == 0.086 and pose.rotation[2] == math.rad(-90))

local lateOiler = item("leverOiler.xml", 0)
local lateSpec = { pendingVehicleId = 24, carryGripNode = 300, canPour = false }
local lateProxy = {
    isClient = true,
    [canisters.HAND_TOOL_SPEC_NAME] = lateSpec,
    getCarryingPlayer = function() return nil end,
    raiseActive = function() end
}
NetworkUtil = { getObject = function(id) assert(id == 24); return lateOiler end }
lateOiler.getIsSynchronized = function(self) return self.isSynchronized == true end
adsCanisterHandTool.onUpdate(lateProxy, 16)
assert(lateSpec.pendingVehicle == lateOiler and lateProxy.adsCarryVisual == nil)
lateOiler.isSynchronized = true
adsCanisterHandTool.onUpdate(lateProxy, 16)
assert(lateSpec.vehicle == lateOiler and lateProxy.adsCarryVisual == 200 and lateSpec.pendingVehicle == nil)
local hint
g_currentMission.addExtraPrintText = function(_, text) hint = text end
lateProxy.getCarryingPlayer = function() return player end
lateProxy.getIsHeld = function() return true end
lateOiler.getFillUnitCapacity = function() return 300 end
adsCanisterHandTool.onDraw(lateProxy)
assert(hint:find("0 / 300", 1, true))
local getText = g_i18n.getText
function g_i18n:getText(key)
    return key == "ads_unit_fl_oz" and "fl oz" or getText(self, key)
end
ADS_Config.HUD.UNIT_SYSTEM = 2
adsCanisterHandTool.onDraw(lateProxy)
assert(hint:find("0.00 / 10.1 fl oz", 1, true))
ADS_Config.HUD.UNIT_SYSTEM = 3
adsCanisterHandTool.onDraw(lateProxy)
assert(hint:find("0.00 / 10.6 fl oz", 1, true))
ADS_Config.HUD.UNIT_SYSTEM = 1

local box = makeBox(10, 5000)
targeted = box
assert(boxes.getBottleCount(box) == 10 and visibility[19])
assert(canisters.getTargetCanister(player) == box and canisters.canUsePickupPoint(player, box))
assert(canisters.getTakeInHandText(box) == "Take: ads_chain_oil_bottle_name")
assert(boxes.getGramsPerCartridge(box) == nil and not boxes.hasCartridge(box))
assert(not boxes.setReloadPreview(box, true))
assert(not canisters.isGrippable(box) and not canisters.isCanister(box))
assert(toolBox.getItemKind(box) == nil)
access = false
assert(not canisters.gripServer(player, box) and not canisters.canUsePickupPoint(player, box))
access = true
player.hands.spec_hands.heldItemNode = 99
assert(not canisters.gripServer(player, box))
player.hands.spec_hands.heldItemNode = nil

local function startExtraction(source)
    assert(canisters.gripServer(player, source))
    assert(vehicleLoad.Filename == path .. "chainOil.xml" and vehicleLoad.Configurations.fillUnit == 1)
    assert(vehicleLoad.OwnerFarmId == 1 and vehicleLoad.IsSaved == false and vehicleLoad.IsRegistered == false)
    assert(not canisters.gripServer(player, source))
    local newBottle = item("chainOil.xml", 500)
    vehicleLoad.finish({newBottle}, VehicleLoadingState.OK)
    assert(toolLoad.Filename == path .. "chainOilHand.xml")
    assert(not newBottle.registered and not newBottle.visible and not newBottle.isAddedToPhysics)
    return newBottle
end

local function finishGrip()
    local handTool = {
        [canisters.HAND_TOOL_SPEC_NAME] = {},
        setCanisterVehicle = function(self, held)
            self.held = held
            self[canisters.HAND_TOOL_SPEC_NAME].vehicle = held
        end,
        getCanisterVehicle = function(self) return self.held end,
        setHolder = function(self, holder) self.holder = holder end,
        getCarryingPlayer = function(self) return self.holder end,
        register = function(self) assert(self.held.registered) end,
        raiseActive = function() end,
        delete = function(self) self.isDeleted = true end
    }
    toolLoad.finish(handTool, HandToolLoadingState.OK)
    assert(player.tool == handTool and canisters.isParked(handTool.held))
    return handTool
end

bottle = startExtraction(box)
assert(box.level == 5000)
toolLoad.finish(nil, HandToolLoadingState.ERROR)
assert(bottle.isDeleted and box.level == 5000 and visibility[19])
near(material.getCost(box),72)
bottle = startExtraction(box)
assert(finishGrip().held == bottle)
assert(box.level == 4500 and boxes.getBottleCount(box) == 9 and not visibility[19] and visibility[18])
near(material.getCost(box),64.8)
near(material.getCost(bottle),7.2)
-- A joining player receives the balance. A refill changes it only once.
do
    local peer = item("chainOil.xml",500)
    peer.isServer = false
    local stream = {}
    function streamWriteFloat32(_,value) stream[#stream+1] = value end
    function streamReadFloat32() return table.remove(stream,1) end
    function streamWriteBool(_,value) stream[#stream+1] = value; return value end
    function streamReadBool() return table.remove(stream,1) end
    bit32 = {btest=function(a,b) return a==b end}
    local client = {getIsServer=function() return false end}
    local server = {getIsServer=function() return true end}
    material.onWriteStream(bottle,1,client)
    material.onReadStream(peer,1,server)
    near(material.getCost(peer),7.2)
    local source = item("chainOil.xml",500)
    local receiver = item("leverOiler.xml",0)
    material.transferCost(source,receiver,300,500)
    material.onWriteUpdateStream(source,1,client,1)
    material.onReadUpdateStream(peer,1,0,server)
    near(material.getCost(peer),3.2)
    assert(#stream==0)
end
assert(boxes.getSellPrice(box, function() return 72 end) == 64.8)
local toolboxVehicle = {
    rootNode = 3, spec_AdvancedDamageSystem = {}, spec_motorized = {},
    getIsADSExcluded = function() return false end,
    getOwnerFarmId = function() return 1 end,
    getFullName = function() return "Tractor" end
}
ADS_Utils = {
    getDistanceToVehicleBounds = function() return 1 end,
    getDropPositionBesideVehicle = function(vehicle, offset) return vehicle.rootNode, 0, offset end
}
assert(not canisters.canTakeIntoHands(player))
assert(toolBox.requestServer(toolboxVehicle, player, toolBox.ACTION_STORE))
assert(canisters.isStored(bottle) and canisters.canTakeIntoHands(player))
assert(toolBox.requestServer(toolboxVehicle, player, 1, nil, bottle))
assert(toolLoad.Filename == path .. "chainOilHand.xml")
local held = finishGrip()
assert(held.held == bottle and bottle.level == 500)
assert(canisters.releaseServer(player, held))
assert(held.isDeleted and bottle.isAddedToPhysics and bottle.visible and not canisters.isParked(bottle))
assert(canisters.canTakeIntoHands(player))

oiler.registered = true
assert(canisters.gripServer(player, oiler))
assert(toolLoad.Filename == path .. "leverOilerHand.xml")
held = finishGrip()
assert(held.held == oiler and not canisters.canTakeIntoHands(player))
canisters.onProxyLostServer(held)
assert(held[canisters.HAND_TOOL_SPEC_NAME].isReleased and not canisters.isParked(oiler))
assert(oiler.isAddedToPhysics and oiler.visible and canisters.canTakeIntoHands(player))
player:setCurrentHandTool(nil)

box = makeBox(5, 200)
material.setCost(box,200*36/2500)
targeted = box
bottle = startExtraction(box)
assert(finishGrip().held == bottle and box.isDeleted and not visibility[10])
assert(bottle.level==200)
near(material.getCost(bottle),200*36/2500)
near(material.getCost(box),0)
assert(not canisters.canUsePickupPoint(player, box))

-- Run with python tests/run_tests.py ADS_WasteOilDeliveryTest.lua.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
dofile("scripts/ADS_Config.lua")

CollisionFlag = {TERRAIN = 1, STATIC_OBJECT = 2, BUILDING = 4, VEHICLE = 8, DYNAMIC_OBJECT = 16, TREE = 32, PLAYER = 64}
MountableObject = {MOUNT_TYPE_NONE = 0}
VehiclePropertyState, PlaceablePropertyState = {OWNED = 1}, {OWNED = 1}
PlaceableLoadingState, VehicleLoadingState = {OK = 1, ERROR = 2}, {OK = 1, ERROR = 2}
Placeable = {SELL_AND_DELETE = 1}
Farm = {PERMISSION = {BUY_PLACEABLE = "buyPlaceable", SELL_PLACEABLE = "sellPlaceable"}}
MathUtil = {getYRotationFromDirection = math.atan2}
ConfigurationUtil = {getSaveIdByConfigId = function(_, _, index) return ({"GRAPHITE", "NAVY"})[index] end}
ADS_PlayerWorkshop = {isImpactWrench = function(tool) return tool and tool.wrench end}
dofile("scripts/items/ADS_WasteOilGenerator.lua")
dofile("scripts/items/ADS_WasteOilRefill.lua")
dofile("scripts/ADS_Units.lua")
dofile("scripts/ADS_Utils.lua")
ADS_Utils.isHeadlessServer = function() return g_localPlayer == nil end
ADS_ServicePointHud = {playDenied = function() end}
ADS_Hud = {showHandActionContext = function() end}
InputAction = {ACTIVATE_HANDTOOL = 1}
g_gui = {getIsGuiVisible = function() return false end}
g_i18n = {
    getText = function(_, key) return key == "ads_wo8_sell_oil" and "Oil lost: %s" or key end,
    formatVolume = function(_, liters, decimals) assert(decimals == 1) return string.format("%.1f L", liters) end
}

local oilFillType = {massPerLiter = 0.00087}
g_fillTypeManager = {getFillTypeByName = function(_, name)
    assert(name == "ADS_USED_OIL")
    return oilFillType
end}
function setMass(node, mass)
    node.physicsMass = mass
    node.massUpdates = (node.massUpdates or 0) + 1
end
local function noAdditionalMass() return 0 end
local function assertMass(package, liters)
    local expected = 0.62 + liters * oilFillType.massPerLiter
    assert(math.abs(package.serverMass - expected) < 1e-10)
    assert(math.abs(package.components[1].mass - expected) < 1e-10)
    assert(math.abs(package.rootNode.physicsMass - expected) < 1e-10)
    assert(package.components[1].defaultMass == 0.62)
end

local deliveryPath, stationPath = "objects/wo8/wo8_delivery.xml", "objects/wo8/wo8.xml"
local buy, sell = true, true
local player = {rootNode = {x = 0, y = 0, z = 2.4}, farmId = 1, tool = {wrench = true}}
function player:getHeldHandTool() return self.tool end
function player:getIsInVehicle() return self.inVehicle end
function player:getAreHandsHoldingObject() return false end
player.targeter = {getLastLookRay = function() return 0, 1.5, 2.4, 0, -0.75, -0.66 end}
local tool = player.tool
local replies = {}
local client = {getIsServer = function() return false end, sendEvent = function(_, event) replies[#replies + 1] = event end}
local server = {getIsServer = function() return true end}
local warnings, releases = 0, 0
g_currentMission = {
    getHasPlayerPermission = function(_, action, connection, farmId)
        assert(connection == nil or connection == client)
        assert(farmId == player.farmId)
        if action == "sellPlaceable" then return sell end
        assert(action == "buyPlaceable")
        return buy
    end,
    playerSystem = {
        getPlayerByRootNode = function(_, node) if node == player.rootNode then return player end end,
        getPlayerByConnection = function(_, connection) if connection == client then return player end end
    },
    showBlinkingWarning = function() warnings = warnings + 1 end
}
g_time, g_localPlayer, g_server, g_terrainNode = 0, player, {}, {}

local outsideLand, slope, blocked, blockedSight, forksIn = false, false, false, false, false
local obstacle = {}
g_farmlandManager = {getOwnerIdAtWorldPosition = function(_, x) return (outsideLand and x > 0) and 2 or 1 end}
function localToWorld(node, x, y, z) return node.x + x, node.y + y, node.z + z end
function getWorldTranslation(node) return node.x, node.y, node.z end
function localDirectionToWorld(node, _, y)
    if y == 1 then return 0, 1, 0 end
    return math.sin(node.yaw), 0, math.cos(node.yaw)
end
function getParent(node) return node.parent or 0 end
function getHasTrigger(node) return node.trigger end
function getTerrainHeightAtWorldPos(_, x) return slope and x * 0.1 or 0 end
function raycastAll(_, _, _, _, _, _, _, callback, context, collisionMask)
    if blockedSight and collisionMask == 63 then context[callback](context, obstacle) end
end
function overlapBox(_, _, _, _, _, _, _, _, _, callback, context, collisionMask)
    if forksIn and collisionMask == 24 or blocked and collisionMask ~= 24 then
        context[callback](context, obstacle)
    end
end

local preview
g_i3DManager = {
    loadSharedI3DFile = function(_, filename)
        assert(filename == "objects/wo8/wo8_ghost.i3d")
        preview = {children = {{}, {}}}
        return preview, 42
    end,
    releaseSharedI3DFile = function(_, id) assert(id == 42); releases = releases + 1 end
}
function getRootNode() return {} end
function getChildAt(node, index) return node.children[index + 1] end
function link(parent, node) node.parent = parent end
function delete(node) node.deleted = true end
function setWorldTranslation(node, x, y, z) node.x, node.y, node.z = x, y, z end
function setRotation(node, _, yaw) node.yaw = yaw end
function setVisibility(node, value) node.visible = value end

local loads = {}
local function newLoadingData()
    return {
        setStoreItem = function(self, item) self.item = item end,
        setOwnerFarmId = function(self, value) self.farmId = value end,
        setIsRegistered = function(self, value) self.registered = value end,
        setIsSaved = function(self, value) self.isSaved = value end,
        setAddToPhysics = function(self, value) self.addToPhysics = value end,
        setIgnoreShopOffset = function(self, value) self.ignoreShopOffset = value end,
        setConfigurations = function(self, value) self.configurations = value end,
        setBoughtConfigurations = function(self, value) self.boughtConfigurations = value end,
        setPosition = function(self, ...) self.position = {...} end,
        setRotation = function(self, ...) self.rotation = {...} end,
        load = function(self, callback, context, request)
            assert(self.registered == false and self.farmId == 1)
            loads[#loads + 1] = {data = self, resolve = function(object, state) callback(context, object, state, request) end}
        end
    }
end
PlaceableLoadingData, VehicleLoadingData = {new = newLoadingData}, {new = newLoadingData}
local palette = {{saveId = "NAVY", index = 2}, {saveId = "GRAPHITE", index = 1}}
local items = {
    [deliveryPath] = {configurations = {baseColor = palette}},
    [stationPath] = {configurations = {color = palette}}
}
g_storeManager = {getItemByXMLFilename = function(_, path) return items[path] end}

local function makeItem(packing, liters, loaded)
    local node = {x = 0, y = 0, z = 0, yaw = 0}
    local mount = {x = 0, y = 0.85, z = 0.7, parent = node}
    local item = {rootNode = node, age = 13, price = 15975, farmId = 1, isServer = true, propertyState = 1}
    function item:getOwnerFarmId() return self.farmId end
    function item:getIsSynchronized() return true end
    function item:getPrice() return self.price end
    function item:getFullName() return "WO-8" end
    function item:register() self.registered = true end
    function item:delete() self.isDeleted = true end
    function item:setPose(x, y, z, _, yaw)
        self.rootNode.x, self.rootNode.y, self.rootNode.z, self.rootNode.yaw = x, y, z, yaw
    end
    if packing then
        item.station = {liters = liters, mountNode = mount, flag = 4}
        item.dirty = 0
        function item:raiseDirtyFlags(flag) assert(flag == 4) self.dirty = self.dirty + 1 end
        item.adsWasteOilGenerator, ADS_WasteOilGenerator.instances[item] = item.station, item.station
        item.configFileName, item.configurations = stationPath, {color = 2}
        function item:canBeSold()
            return ADS_WasteOilGenerator.canBeSold(self, function() return true end)
        end
        function item:getSellAction() return Placeable.SELL_AND_DELETE end
        item.spec_clearAreas = {areas = {"foundation"}}
        function item:finalizePlacement()
            self.cleared = #self.spec_clearAreas.areas
            self.finalized = true
        end
    else
        item.isAddedToPhysics, item.isVehicleSaved = not loaded, not loaded
        item.adsWasteOilDelivery = {node = mount, liters = liters}
        node.physicsMass = 0.62
        item.components = {{node = node, isDynamic = true, defaultMass = 0.62, mass = 0.62, lastMass = 0.62}}
        item.configFileName, item.configurations = deliveryPath, {baseColor = 2}
        item.setAbsolutePosition = item.setPose
        function item:addToPhysics()
            self.massAtPhysicsEntry = self.rootNode.physicsMass
            self.isAddedToPhysics = true
        end
        function item:getLastSpeed() return self.speed or 0 end
        function item:updateMass()
            local component = self.components[1]
            component.mass = component.defaultMass + ADS_WasteOilDelivery.getAdditionalComponentMass(self, noAdditionalMass, component)
            self.serverMass = component.mass
            if self.isServer and math.abs(component.lastMass - component.mass) > 0.02 then
                setMass(component.node, component.mass)
                component.lastMass = component.mass
            end
        end
    end
    return item
end

Class = function(object) return {__index = object} end
Event = {new = function(meta) return setmetatable({}, meta) end}
InitEventClass = function() end
local function put(stream, value) stream[#stream + 1] = value end
local function take(stream) return table.remove(stream, 1) end
streamWriteBool, streamReadBool = put, take
streamWriteUInt16, streamReadUInt16 = put, take
streamWriteFloat32, streamReadFloat32 = put, take
NetworkUtil = {writeNodeObject = put, readNodeObject = take}

dofile("scripts/items/ADS_WallMount.lua")
dofile("scripts/items/ADS_WasteOilDelivery.lua")
dofile("scripts/events/ADS_WasteOilDeliveryEvent.lua")
local delivery = ADS_WasteOilDelivery
do
    local body, mount = {}, {}
    local package = {isClient = true, xmlFile = {getValue = function(_, path)
        if path == "vehicle.wasteOilDelivery#paintNode" then return body end
        if path == "vehicle.wasteOilDelivery#mountPoint" then return mount end
    end}}
    function setMaterialSlotName(node, index, name)
        assert(node == body and index == 0)
        node.slot = name
    end
    delivery.onLoad(package)
    assert(body.slot == "ads_wo8" and package.adsWasteOilDelivery.node == mount)
    delivery.onDelete(package)
    body.slot = nil
    g_localPlayer = nil
    delivery.onLoad(package)
    assert(body.slot == nil and package.adsWasteOilDelivery.node == mount, "Headless skips material changes even with isClient set")
    delivery.onDelete(package)
    g_localPlayer = player
    setMaterialSlotName = nil
end
local event = ADS_WasteOilDeliveryEvent
local function request(item, id, packing, x, y, z, yaw)
    return delivery.requestServer(item, player, client, id, packing, x, y, z, yaw)
end

local package = makeItem(false, 123.375)
package.tensionMountObject = {}
assert(not delivery.getControlKey(package, player) and not request(package, 1, false, 0, 0, 0, 0))
assert(select(2, delivery.getControlKey(package, player, true)) == "ads_wo8_unstrap")
package.tensionMountObject, package.dynamicMountObject = nil, {}
assert(not delivery.getControlKey(package, player) and not request(package, 1, false, 0, 0, 0, 0))
assert(select(2, delivery.getControlKey(package, player, true)) == "ads_wo8_lower")
package.dynamicMountObject = nil
forksIn = true
assert(delivery.getGroundBlock(package) == "ads_wo8_lower")
forksIn = false
assert(delivery.getGroundBlock(package) == "ads_wo8_lower") -- display cache only
assert(delivery.getControlKey(package, player) == delivery.INSTALL)
assert(delivery.start(package) and delivery.isActive() and preview.children[1].visible)
blocked = true
g_time = ADS_Config.WASTE_OIL_GENERATOR.DELIVERY.PREVIEW_INTERVAL_MS
assert(not delivery.getGroundBlock(package))
delivery.update()
assert(preview.children[2].visible and not delivery.confirm() and warnings == 1)
delivery.cancel()
assert(not preview.visible and not delivery.isActive() and #loads == 0)
blocked = false

buy = false
assert(not request(package, 1, false, 0, 0, 0, 0))
buy = true
assert(not request(package, 1, false, 0/0, 0, 0, 0))
assert(not request(package, 1, false, 3, 0, 0, 0))
assert(not request(package, 1, false, 0, 5, 0, 0))
package.rootNode.y = 0.23
assert(not request(package, 1, false, 0, 0, 0, 0))
package.rootNode.y = 0
outsideLand = true
assert(not request(package, 1, false, 0, 0, 0, 0))
outsideLand, slope = false, true
assert(not request(package, 1, false, 0, 0, 0, 0))
slope, forksIn = false, true
assert(not request(package, 1, false, 0, 0, 0, 0))
forksIn, blockedSight = false, true
assert(not request(package, 1, false, 0, 0, 0, 0))
blockedSight = false
package.dynamicMountType = 1
assert(not request(package, 1, false, 0, 0, 0, 0))
package.dynamicMountType = MountableObject.MOUNT_TYPE_NONE
assert(#loads == 0)

assert(request(package, 1, false, 0, 0, 0, 0))
assert(request(package, 1, false, 0, 0, 0, 0) and #loads == 1, "A retry has the same reservation")
assert(not request(package, 2, false, 0, 0, 0, 0))
assert(not delivery.getCanBeSold(package, function() return true end))
assert(loads[1].data.configurations.color == 2 and loads[1].data.boughtConfigurations.color[2])
local failedStation = makeItem(true, 0)
blocked = true
loads[1].resolve(failedStation, PlaceableLoadingState.OK)
assert(failedStation.isDeleted and not failedStation.registered and not package.isDeleted)
assert(package.adsWasteOilDelivery.liters == 123.375 and replies[1].id == 1 and not replies[1].succeeded)
blocked = false

local requestStream = {}
event.writeStream({id = 3, packing = false, source = package, x = 0, y = 0, z = 0, yaw = 0.4}, requestStream, server)
event.readStream({}, requestStream, client)
assert(#requestStream == 0 and #loads == 2)
local station = makeItem(true, 0)
local footprint = station.spec_clearAreas.areas
local sellable, warning = station:canBeSold()
assert(sellable and warning == nil)
loads[2].resolve(station, PlaceableLoadingState.OK)
assert(station.finalized and station.registered and package.isDeleted and not package.isVehicleSaved)
assert(station.cleared == 0 and station.spec_clearAreas.areas == footprint and footprint[1] == "foundation")
sellable, warning = station:canBeSold()
assert(sellable and warning == "Oil lost: 123.4 L")
local function nativeSale(allow, reason)
    return ADS_WasteOilGenerator.canBeSold(station, function() return allow, reason end)
end
sellable, warning = nativeSale(false, "Veto")
assert(not sellable and warning == "Veto")
assert(select(2, nativeSale(true, "Warning")) == "Warning\n\nOil lost: 123.4 L")
assert(station.station.liters == 123.375 and station.price == 15975 and station.age == 13 and station.rootNode.yaw == 0.4)
assert(replies[2].id == 3 and replies[2].succeeded)

local function blockedPack(key)
    local node, reason = delivery.getDismantleNode(station, player, true)
    assert(node == station.station.mountNode and reason == key)
    assert(not delivery.getDismantleNode(station, player) and not request(station, 4, true))
end
station.station.running = true
blockedPack("ads_wo8_stop_first")
station.station.running, station.station.hatchOpen = false, true
blockedPack("ads_wo8_close_first")
station.station.refillActive = true
blockedPack("ads_wo8_refill_busy")
sellable, warning = station:canBeSold()
assert(not sellable and warning == "ads_wo8_refill_busy")
station.station.refillActive = false
local wand = {}
station.spec_handToolHolders = {handToolHolders = {{
    getSpawnedHandTool = function() return wand end, getHandTool = function() end
}}}
blockedPack("ads_wo8_return_first")
sellable, warning = station:canBeSold()
assert(not sellable and warning == "ads_wo8_return_first")
station.spec_handToolHolders = nil
station.station.hatchOpen, sell = false, false
assert(not request(station, 4, true))
sell = true
assert(request(station, 4, true) and station.station.busy)
assert(station.dirty == 1)
sellable, warning = station:canBeSold()
assert(not sellable and warning == "ads_wo8_pack_active")
assert(not request(station, 5, true))
assert(loads[3].data.configurations.baseColor == 2 and loads[3].data.boughtConfigurations.baseColor[2])
assert(not loads[3].data.isSaved and not loads[3].data.addToPhysics and loads[3].data.ignoreShopOffset)
local failedPackage = makeItem(false, 0, true)
player.tool = {wrench = true}
loads[3].resolve({failedPackage}, VehicleLoadingState.OK)
assert(failedPackage.isDeleted and not station.isDeleted and not station.station.busy and station.station.liters == 123.375)
assert(station.dirty == 2, "failed packing releases the replicated lock")
player.tool = tool

assert(request(station, 6, true))
loads[4].resolve({}, VehicleLoadingState.ERROR)
assert(not station.isDeleted and not station.station.busy)
assert(request(station, 7, true))
local packedStation = makeItem(false, 0, true)
loads[5].resolve({packedStation}, VehicleLoadingState.OK)
assert(station.isDeleted and packedStation.isAddedToPhysics and packedStation.registered and packedStation.isVehicleSaved)
assert(packedStation.price == 15975 and packedStation.age == 13 and packedStation.adsWasteOilDelivery.liters == 123.375)
assertMass(packedStation, 123.375)
assert(packedStation.massAtPhysicsEntry == packedStation.rootNode.physicsMass and packedStation.rootNode.massUpdates == 1)
assert(replies[#replies].id == 7 and replies[#replies].succeeded)

local save = {}
local key = "vehicles.vehicle(0).ADS_TEST.adsWasteOilDelivery"
local xml = {
    setValue = function(_, path, value) save[path] = value end,
    getValue = function(_, path, default) return save[path] or default end
}
local reloaded = makeItem(false, 0, true)
delivery.saveToXMLFile(packedStation, xml, key)
delivery.onPostLoad(reloaded, {xmlFile = xml, key = "vehicles.vehicle(0)"})
assert(reloaded.adsWasteOilDelivery.liters == 123.375)
assertMass(reloaded, 123.375)
local stream = {}
delivery.onWriteStream(packedStation, stream, client)
local joined = makeItem(false, 0)
joined.isServer = false
delivery.onReadStream(joined, stream, server)
assert(#stream == 0 and joined.adsWasteOilDelivery.liters == 123.375)
assertMass(joined, 123.375)

for _, liters in ipairs({0, 5, 200, 400}) do
    reloaded = makeItem(false, 0, true)
    joined = makeItem(false, 0)
    joined.isServer = false
    xml:setValue(key .. "#liters", tostring(liters))
    delivery.onPostLoad(reloaded, {xmlFile = xml, key = "vehicles.vehicle(0)"})
    delivery.onWriteStream(reloaded, stream, client)
    delivery.onReadStream(joined, stream, server)
    assertMass(reloaded, liters)
    assertMass(joined, liters)
    reloaded:updateMass()
    joined:updateMass()
    assertMass(reloaded, liters)
    assertMass(joined, liters)
    assert((reloaded.rootNode.massUpdates or 0) == (liters > 0 and 1 or 0))
    assert((joined.rootNode.massUpdates or 0) == (liters > 0 and 1 or 0))
end

g_server = nil
local sent
g_client = {getServerConnection = function()
    return {sendEvent = function(_, message) sent = message end}
end}
local remoteStation = makeItem(true, 38)
assert(delivery.requestDismantle(remoteStation, player) and delivery.isBusy() and sent.packing)
assert(not delivery.requestDismantle(remoteStation, player))
event.writeStream({id = sent.id + 1, succeeded = true}, stream, client)
event.readStream({}, stream, server)
assert(delivery.isBusy())
event.writeStream({id = sent.id, succeeded = false}, stream, client)
event.readStream({}, stream, server)
assert(#stream == 0 and not delivery.isBusy() and warnings == 2)
delivery.reset()
assert(preview.deleted and releases == 1)

print("WO-8 delivery preview, validation, conversion, rollback, persistence and message direction passed")

-- Run with python tests/run_tests.py ADS_HeaterDeliveryTest.lua.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
dofile("scripts/ADS_Config.lua")

CollisionFlag = {TERRAIN = 1, STATIC_OBJECT = 2, BUILDING = 4, VEHICLE = 8, DYNAMIC_OBJECT = 16, TREE = 32}
RigidBodyType = {STATIC = 1}
VehiclePropertyState = {OWNED = 1, LEASED = 2}
MountableObject = {MOUNT_TYPE_NONE = 0}
PlaceableLoadingState = {OK = 1, ERROR = 2}
Farm = {PERMISSION = {BUY_PLACEABLE = "buyPlaceable"}}
Placeable = {xmlSchema = {}}
MathUtil = {getYRotationFromDirection = math.atan2}

local wall = {group = CollisionFlag.BUILDING, rigid = RigidBodyType.STATIC}
local obstacle = {group = CollisionFlag.VEHICLE}
local wallOwner = {getOwnerFarmId = function() return 1 end}
local root, ghost, viewText = {}, nil, nil
local wallExists, allowWall, allowLand, permission = true, true, true, true
local blocked, obstructed, packageHeld, menuOpen = false, false, false, false
local loads, warnings, released, finalized, registered = {}, 0, 0, 0, 0
local boughtItem = {price = 350}
local lastPosedPath, clientRequest
local aim = {0, 1.55, 2, 0, 0, -1}
local player = {
    rootNode = {x = 0, y = 0, z = 2}, farmId = 1,
    getIsInVehicle = function(self) return self.inVehicle end,
    getHeldHandTool = function(self) return self.handTool end,
    getAreHandsHoldingObject = function(self) return self.carrying end,
    targeter = {
        getLastLookRay = function() return unpack(aim) end
    }
}
local deniedEvents = 0
local fromClient = {getIsServer = function() return false end, sendEvent = function() deniedEvents = deniedEvents + 1 end}
local fromServer = {getIsServer = function() return true end}
g_time, g_localPlayer, g_server, g_terrainNode = 0, player, {}, {}
g_gui = {getIsGuiVisible = function() return menuOpen end}
g_i18n = {getText = function(_, text) return text end}
InputAction = {ACTIVATE_HANDTOOL = 1}
ADS_Utils = {isHeadlessServer = function() return g_localPlayer == nil end}
ADS_Canisters = {getHeldByPlayer = function() return packageHeld and player or nil end}
ADS_ServicePointHud = {playDenied = function() end}
ADS_Hud = {showHandActionContext = function(text) viewText = text end}
ADS_WallHeater = {instances = {}}

local objects = {[wall] = wallOwner}
g_currentMission = {
    getNodeObject = function(_, node) return objects[node] end,
    getHasPlayerPermission = function(_, key, _, farmId)
        assert((key == Farm.PERMISSION.BUY_PLACEABLE or key == "sellPlaceable") and farmId == player.farmId)
        return permission
    end,
    showBlinkingWarning = function() warnings = warnings + 1 end,
    playerSystem = {
        getPlayerByRootNode = function(_, node) if node == player.rootNode then return player end end,
        getPlayerByConnection = function(_, connection) if connection == fromClient then return player end end
    },
    accessHandler = {
        canFarmAccess = function(_, _, object) return object == wallOwner and allowWall end,
        canFarmAccessLand = function() return allowLand end
    }
}

function localToWorld(node, x, y, z) return node.x + x, node.y + y, node.z + z end
function getWorldTranslation(node) return node.x, node.y, node.z end
function localDirectionToWorld(node) return math.sin(node.yaw), 0, math.cos(node.yaw) end
function getParent(node) return node.parent or 0 end
function entityExists(node) return not node.deleted end
function getRigidBodyType(node) return node.rigid end
function getCollisionFilterGroup(node) return node.group end
function getHasTrigger(node) return node.trigger end
function getTerrainHeightAtWorldPos() return 0 end
bit32 = bit32 or {}
function bit32.btest(group, flags) return group == CollisionFlag.BUILDING and flags == 6 end

-- The mounting wall is at z=0. An optional nearer vehicle can block sight
-- while leaving the short validation ray next to the wall unobstructed.
function raycastAll(x, y, z, dx, dy, dz, range, callback, context, mask)
    if dy == -1 then
        assert(mask == 6)
        context[callback](context, wall, x, 0.1, z, y - 0.1, 0, 1, 0)
        return
    end
    assert(mask == 63)
    if dz == 0 then return end
    local function hit(node, plane)
        local t = (plane - z) / dz
        if t >= 0 and t <= range then
            context[callback](context, node, x + dx * t, y + dy * t, plane, t, 0, 0, dz < 0 and 1 or -1)
        end
    end
    if wallExists then hit(wall, 0) end
    if obstructed then hit(obstacle, 1) end
end

local clearanceChecks, centerBlocked = 0, false
function overlapBox(x, _, _, _, _, _, _, _, _, callback, context, mask)
    assert(mask == 63)
    clearanceChecks = clearanceChecks + 1
    if blocked or (centerBlocked and x == 0) then context[callback](context, obstacle) end
end

XMLFile = {load = function(_, filename, schema)
    assert(schema == Placeable.xmlSchema)
    return {getValue = function(_, key, defaultValue)
        if key == "placeable.wallMount#minHeight" and filename:find("w60", 1, true) then return 1.55 end
        return defaultValue
    end, delete = function() end}
end}
g_storeManager = {getItemByXMLFilename = function(_, filename)
    lastPosedPath = filename
    return boughtItem
end}
PlaceableLoadingData = {new = function()
    return {
        setStoreItem = function(self, item) self.item = item end,
        setOwnerFarmId = function(self, id) self.farmId = id end,
        setPosition = function(self, ...) self.position = {...} end,
        setRotation = function(self, ...) self.rotation = {...} end,
        setIsRegistered = function(self, value) self.isRegistered = value end,
        setConfigurations = function(self, value) self.configurations = value end,
        setBoughtConfigurations = function(self, value) self.boughtConfigurations = value end,
        setConfigurationData = function(self, value) self.configurationData = value end,
        load = function(self, callback, target, request)
            assert(self.isRegistered == false and self.item == boughtItem)
            loads[#loads + 1] = {callback = callback, target = target, request = request, data = self}
        end
    }
end}
g_i3DManager = {
    loadSharedI3DFile = function(_, file)
        ghost = {children = {{}, {}}, path = file}
        return ghost, 1
    end,
    releaseSharedI3DFile = function(_, id) assert(id == 1); released = released + 1 end
}
function delete(node) node.deleted = true end
function link(parent, child) child.parent = parent end
function getRootNode() return root end
function getChildAt(node, index) return node.children[index + 1] end
function setVisibility(node, value) node.visible = value end
function setRotation(node, _, yaw) node.yaw = yaw end
function setWorldTranslation(node, x, y, z) node.x, node.y, node.z = x, y, z end

Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
NetworkUtil = {writeNodeObject = function(stream, node) stream[#stream + 1] = node end,
    readNodeObject = function(stream) return table.remove(stream, 1) end}
streamWriteFloat32 = function(stream, value) stream[#stream + 1] = value end
streamReadFloat32 = function(stream) return table.remove(stream, 1) end
g_client = {getServerConnection = function()
    return {sendEvent = function(_, event) clientRequest = event end}
end}

dofile("scripts/items/ADS_WallMount.lua")
dofile("scripts/items/ADS_HeaterDelivery.lua")
dofile("scripts/events/ADS_HeaterDeliveryEvent.lua")
local delivery = ADS_HeaterDelivery
local function package(model)
    local box = {
        rootNode = {x = 1, y = 0, z = 2}, size = {height = 0.6}, isServer = true, isAddedToPhysics = true,
        propertyState = VehiclePropertyState.OWNED,
        xmlFile = {getValue = function(_, key)
            if key == "vehicle.heaterDelivery#model" then return model end
            assert(key == "vehicle.heaterDelivery#mountPoint")
            return 42
        end},
        getOwnerFarmId = function(self) return self.overrideFarm or 1 end,
        getIsSynchronized = function(self) return not self.unsynchronized end,
        getPrice = function() return 349 end,
        getFullName = function() return model end,
        getLastSpeed = function(self) return self.speed or 0 end,
        delete = function(self)
            assert(registered == finalized and registered > 0, "package must outlive native publication")
            self.markedForDeletion = true
        end
    }
    delivery.onLoad(box)
    objects[box.rootNode] = box
    return box
end

local function finish(load, state)
    local item = {
        adsWallMount = {}, adsWallHeater = {}, rootNode = {},
        getOwnerFarmId = function() return load.data.farmId end,
        setPose = function(self, x, y, z, _, yaw) self.rootNode = {x = x, y = y, z = z, yaw = yaw} end,
        finalizePlacement = function(self) finalized = finalized + 1; ADS_WallHeater.instances[self] = true end,
        register = function(self)
            assert(not load.request.package.markedForDeletion and self.price == load.request.package:getPrice())
            registered = registered + 1
        end,
        delete = function(self) self.markedForDeletion = true end
    }
    load.callback(load.target, item, state, load.request)
    return item
end

local box = package("w03")
assert(box.adsHeaterDelivery.node == 42 and delivery.getControlKey(box, player) == delivery.INSTALL)
permission = false
assert(not delivery.getControlKey(box, player) and not delivery.start(box))
permission = true
box.dynamicMountType = 1
assert(not delivery.getControlKey(box, player) and not delivery.start(box), "mounted packages cannot be unpacked")
box.dynamicMountType = nil
assert(delivery.start(box) and ghost.visible and ghost.children[1].visible and not ghost.children[2].visible)
assert(ghost.path == "objects/roomHeaters/w03_ghost.i3d" and ghost.parent == root)
delivery.update()
assert(viewText == "w03")
blocked = true
g_time = g_time + ADS_Config.HEATER_DELIVERY.PREVIEW_INTERVAL_MS
delivery.update()
assert(not ghost.children[1].visible and ghost.children[2].visible and ghost.visible)
assert(not delivery.confirm() and warnings == 1 and #loads == 0 and not box.markedForDeletion)
delivery.cancel()
assert(not ghost.visible and not delivery.isActive() and #loads == 0)
blocked = false
assert(delivery.start(box))
box.rootNode.x = box.rootNode.x + 0.3
delivery.update()
assert(not delivery.isActive(), "moving the package cancels its preview")
box.rootNode.x = 1

g_server = nil
assert(delivery.start(box) and delivery.confirm() and clientRequest ~= nil and #loads == 0)
assert(not delivery.isActive() and not ghost.visible and not box.markedForDeletion)
local stream = {}
clientRequest:writeStream(stream, fromServer)
assert(#stream == 5 and stream[1] == box)
g_server, g_localPlayer = {}, nil
ADS_HeaterDeliveryEvent.emptyNew():readStream(stream, fromClient)
assert(#stream == 0 and #loads == 1, "network request uses the player supplied by its connection")
assert(not delivery.installServer(box, player, 0, 1.55, 0.001, 0, fromClient), "the same package is reserved")
local second = package("w15")
assert(not delivery.installServer(second, player, 0, 1.55, 0.001, 0, fromClient), "the same mount is reserved")
assert(finish(loads[1], PlaceableLoadingState.ERROR).markedForDeletion)
assert(not box.markedForDeletion and deniedEvents == 1 and finalized == 0 and registered == 0)

local function install(crate, x, y, z, yaw)
    return delivery.installServer(crate, player, x or 0, y or 1.55, z or 0.001, yaw or 0, fromClient)
end
for _, toggle in ipairs({"permission", "allowWall", "allowLand", "wallExists"}) do
    if toggle == "permission" then permission = false
    elseif toggle == "allowWall" then allowWall = false
    elseif toggle == "allowLand" then allowLand = false
    else wallExists = false end
    assert(not install(box), toggle .. " must be checked")
    permission, allowWall, allowLand, wallExists = true, true, true, true
end
packageHeld, obstructed = true, true
assert(not install(box))
packageHeld = false
assert(not install(box), "the server checks the player-to-wall sight line")
obstructed = false
box.tensionMountObject = {}
assert(not install(box))
box.tensionMountObject, box.speed = nil, 1
assert(not install(box))
box.speed, box.overrideFarm = nil, 2
assert(not install(box))
box.overrideFarm = nil
assert(not install(box, 0 / 0) and not install(box, math.huge) and not install(box, 10))
assert(not install(box, 0, 1.55, -0.001, math.pi), "the opposite side of the wall cannot be forged")
assert(#loads == 1)

assert(install(box) and not box.markedForDeletion)
allowLand = false
assert(finish(loads[2], PlaceableLoadingState.OK).markedForDeletion)
assert(not box.markedForDeletion and deniedEvents == 2 and finalized == 0)
allowLand = true
assert(install(box) and not box.markedForDeletion)
local placed = finish(loads[3], PlaceableLoadingState.OK)
assert(box.markedForDeletion and registered == 1 and finalized == 1 and placed.rootNode.z == 0.001)
assert(not install(second), "a just-registered heater occupies the mount before its next physics step")
assert(install(second, 1.0, 2) and lastPosedPath == "objects/roomHeaters/w15.xml")
assert(not finish(loads[4], PlaceableLoadingState.OK).markedForDeletion)

local large = package("w60")
assert(not install(large, -1, 1.3), "the W60 needs clearance below its wall thermostat")
local checksBefore = clearanceChecks
assert(install(large, -1, 2.5) and lastPosedPath == "objects/roomHeaters/w60.xml")
assert(clearanceChecks == checksBefore + 2, "the large heater checks its body and thermostat separately")
assert(not finish(loads[5], PlaceableLoadingState.OK).markedForDeletion)
assert(large.markedForDeletion and second.markedForDeletion and finalized == 3 and registered == 3)

-- The shop color is matched by save ID, so the two lists may differ in order.
ConfigurationUtil = {getSaveIdByConfigId = function(filename, name, id)
    assert(filename == "w03_delivery.xml" and name == "baseColor")
    return ({"GRAPHITE", "OXBLOOD", "REMOVED", "CUSTOM_COLOR"})[id]
end}
table.clone = function(source) return {color = source.color} end
local colors = {{saveId = "OXBLOOD", index = 1}, {saveId = "GRAPHITE", index = 2}, {saveId = "CUSTOM_COLOR", index = 3}}
local function paint(id, data, configurations)
    local loading = PlaceableLoadingData.new()
    ADS_WallMount.copyPaint({configFileName = "w03_delivery.xml", configurations = {baseColor = id},
        configurationData = data}, {configurations = configurations}, loading)
    return loading
end
local red = paint(2, nil, {color = colors})
assert(red.configurations.color == 1 and red.boughtConfigurations.color[1] and red.configurationData == nil)
assert(paint(1, nil, {color = colors}).configurations.color == 2)
assert(paint(3, nil, {color = colors}).configurations == nil, "an unknown color falls back to the native default")
assert(paint(nil, nil, {color = colors}).configurations == nil and paint(2).configurations == nil)
local custom = paint(4, {baseColor = {[4] = {color = {0.1, 0.2, 0.3}}}}, {color = colors})
assert(custom.configurations.color == 3 and custom.configurationData.color[3].color[2] == 0.2)

-- The paid delivery itself passes the color to the placeable it loads.
boughtItem.configurations = {color = colors}
local painted = package("w03")
painted.configFileName, painted.configurations = "w03_delivery.xml", {baseColor = 2}
painted.rootNode.x = 3
assert(install(painted, 3, 1.55), "colored package installs")
assert(loads[#loads].data.configurations.color == 1)
assert(finish(loads[#loads], PlaceableLoadingState.ERROR).markedForDeletion)
boughtItem.configurations = nil

g_localPlayer = player
local failure = ADS_HeaterDeliveryEvent.emptyNew()
local response = {}
failure:writeStream(response, fromClient)
assert(#response == 0)
failure:readStream(response, fromServer)
assert(warnings == 2)

-- A dedicated server stages the native carton before removing a working heater.
g_localPlayer = nil
PlaceablePropertyState, Placeable.SELL_AND_DELETE = {OWNED = 1}, 1
VehicleLoadingState = {OK = 1, ERROR = 2}
VehicleLoadingData = {new = function()
    local data = PlaceableLoadingData.new()
    function data:setIsSaved(value) self.saved = value end
    function data:setIgnoreShopOffset(value) self.ignoreOffset = value end
    function data:setPropertyState(value) self.propertyState = value end
    return data
end}
StoreItemUtil = {getSizeValues = function(path, baseName)
    assert(path == "objects/roomHeaters/w03_delivery.xml" and baseName == "vehicle")
    return {width = 0.462, length = 0.466, height = 0.43}
end}
boughtItem.xmlFilename = "objects/roomHeaters/w03_delivery.xml"
boughtItem.configurations = {baseColor = {{saveId = "GRAPHITE", index = 1}, {saveId = "OXBLOOD", index = 2}}}
ConfigurationUtil.getSaveIdByConfigId = function(filename, key, id)
    assert(filename == placed.configFileName and key == "color" and id == 1)
    return "OXBLOOD"
end
local repacked, stops, refusals = 0, 0, 0
placed.isServer, placed.propertyState, placed.age = true, PlaceablePropertyState.OWNED, 7
placed.configFileName, placed.configurations = "objects/roomHeaters/w03.xml", {color = 1}
placed.adsWallHeater.enabled, placed.adsWallHeater.timerEnabled = true, true
function placed:canBeSold() return true end
function placed:getSellAction() return self.protected and 2 or 1 end
function placed:getPrice() return self.price end
function placed:delete(immediate)
    assert(immediate and repacked == 1 and stops == 1 and not self.adsWallHeater.enabled)
    ADS_WallHeater.instances[self] = nil
    self.markedForDeletion = true
end
ADS_WallHeaterEvent = {
    getAccessibleNode = function(unit, who)
        assert(unit == placed and who == player)
        if who.rootNode.z > 0 then return unit.rootNode end
    end,
    sendPackDenied = function(unit, connection)
        assert(unit == placed and connection == fromClient)
        refusals = refusals + 1
    end
}
ADS_WallHeater.setEnabled = function(unit, value)
    assert(unit == placed and not value and repacked == 1)
    unit.adsWallHeater.enabled = value
    stops = stops + 1
end
local function pack()
    return delivery.packServer(placed, player, fromClient)
end
local function finishPack(state)
    local load = loads[#loads]
    local data, carton = load.data, package("w03")
    assert(data.saved == false and data.ignoreOffset and data.propertyState == VehiclePropertyState.OWNED)
    assert(data.farmId == 1 and data.configurations.baseColor == 2 and data.boughtConfigurations.baseColor[2])
    assert(math.abs(data.position[2] - 0.13) < 0.0001, "carton uses the actual shed floor")
    setWorldTranslation(carton.rootNode, unpack(data.position))
    function carton:removeFromPhysics() self.isAddedToPhysics = false end
    function carton:addToPhysics()
        assert(not self.isAddedToPhysics)
        self.isAddedToPhysics = true
    end
    function carton:register()
        assert(self.isAddedToPhysics and self.isVehicleSaved and self.price == 349 and self.age == 7 and not placed.markedForDeletion)
        repacked = repacked + 1
    end
    load.callback(load.target, {carton}, state, load.request)
    return carton
end
placed.protected = true
assert(not pack())
placed.protected, permission = false, false
assert(not pack())
permission, player.farmId = true, 2
assert(not pack())
player.farmId, player.rootNode.z = 1, -2
assert(not pack())
player.rootNode.z, obstructed = 2, true
assert(not pack())
obstructed, blocked = false, true
assert(not pack())
blocked = false
assert(pack() and lastPosedPath == boughtItem.xmlFilename and not pack(), "reserve the installed heater")
assert(finishPack(VehicleLoadingState.ERROR).markedForDeletion)
assert(pack())
blocked = true
assert(finishPack(VehicleLoadingState.OK).markedForDeletion, "new obstacle cancels the exchange")
blocked = false
assert(pack())
permission = false
assert(finishPack(VehicleLoadingState.OK).markedForDeletion)
assert(refusals == 3 and repacked == 0 and stops == 0 and not placed.markedForDeletion)
assert(placed.adsWallHeater.enabled and placed.adsWallHeater.timerEnabled)
permission, centerBlocked = true, true
assert(pack())
local carton = finishPack(VehicleLoadingState.OK)
assert(carton.rootNode.x > 0.46, "use the adjacent floor when the center is occupied")
centerBlocked = false
assert(repacked == 1 and stops == 1 and placed.markedForDeletion and not pack() and not carton.markedForDeletion)
carton.age = 8
boughtItem.configurations = nil
assert(install(carton))
local remounted = finish(loads[#loads], PlaceableLoadingState.OK)
assert(remounted.age == 8 and carton.markedForDeletion and carton.isVehicleSaved == false)
delivery.reset()
assert(ghost.deleted and released == 1)
print("ADS heater delivery passed")

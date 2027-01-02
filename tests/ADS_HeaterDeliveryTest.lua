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
local installReplies = {}
local fromClient = {getIsServer = function() return false end, sendEvent = function(_, event)
    if event.status then installReplies[#installReplies + 1] = event else deniedEvents = deniedEvents + 1 end
end}
local fromServer = {getIsServer = function() return true end}
g_time, g_localPlayer, g_server, g_terrainNode = 0, player, {}, {}
g_gui = {getIsGuiVisible = function() return menuOpen end}
g_i18n = {getText = function(_, text) return text end}
InputAction = {ACTIVATE_HANDTOOL = 1}
dofile("scripts/ADS_Utils.lua")
ADS_Utils.isHeadlessServer = function() return g_localPlayer == nil end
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
dofile("scripts/events/ADS_DismantleEvent.lua")
local wrench, spareWrench = {}, {}
ADS_PlayerWorkshop = {isImpactWrench = function(tool) return tool == wrench or tool == spareWrench end}
local installMs = ADS_Config.INSTALLATION_BOX.INSTALL_MS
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
            assert(not load.request.box.markedForDeletion and self.price == load.request.box:getPrice())
            registered = registered + 1
        end,
        delete = function(self) self.markedForDeletion = true end
    }
    load.callback(load.target, item, state, load.request)
    return item
end

local box = package("w03")
assert(ADS_WallMount.packages[box] and delivery.getTutorialControlNode(box, player) == 42)
assert(not delivery.getControlKey(box, player) and not delivery.start(box))
assert(not delivery.installServer(box, player, 0, 1.55, 0.001, 0, fromClient))
player.handTool = wrench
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
assert(not delivery.isActive() and ghost.visible and not box.markedForDeletion and not delivery.confirm())
assert(ADS_WallMount.getActiveInstallation() == box)
local workAudio, installProgress, installedCues = false, nil, 0
function ADS_PlayerWorkshop.startMountWork(item) assert(item == box); workAudio = true; return true end
function ADS_PlayerWorkshop.stopMountWork() workAudio = false end
function ADS_PlayerWorkshop.playMountCompleted(installing) assert(installing); installedCues = installedCues + 1 end
function ADS_Hud.setHandActivity(title, value) assert(title == "ads_wallMount_installing"); installProgress = value end
function ADS_Hud.clearHandActivity() installProgress = nil end
function streamWriteUIntN(s, v, n) assert(n == 3); s[#s + 1] = v end
function streamReadUIntN(s, n) assert(n == 3); return table.remove(s, 1) end
local function installStatus(event)
    local response = {}
    event:writeStream(response, fromClient)
    assert(#response == (event.status == ADS_DismantleEvent.INSTALLING and 2 or 1))
    ADS_DismantleEvent.emptyNew():readStream(response, fromServer)
    assert(#response == 0)
end
local stream = {}
clientRequest:writeStream(stream, fromServer)
assert(#stream == 5 and stream[1] == box)
g_server, g_localPlayer = {}, nil
ADS_HeaterDeliveryEvent.emptyNew():readStream(stream, fromClient)
assert(#stream == 0 and #loads == 0 and #installReplies == 1 and not workAudio)
assert(delivery.getIsInUse(box, function() return false end))
clientRequest:writeStream(stream, fromServer)
ADS_HeaterDeliveryEvent.emptyNew():readStream(stream, fromClient)
assert(#stream == 0 and #installReplies == 1 and deniedEvents == 0, "duplicate confirmation shares the result")
g_localPlayer = player
installStatus(installReplies[1])
assert(workAudio and not installProgress)
local frozenX = ghost.x
aim[1] = 0.25
delivery.update()
aim[1] = 0
assert(ghost.visible and ghost.x == frozenX, "the preview stays at the requested mount")
ADS_WallMount.update(installMs / 2)
assert(installProgress == 0.5 and workAudio and #loads == 0 and #installReplies == 1)
ADS_WallMount.update(installMs / 2)
assert(installProgress == 1 and not workAudio and #loads == 1 and installedCues == 0)
assert(not delivery.installServer(box, player, 0, 1.55, 0.001, 0, fromClient), "the same package is reserved")
local second = package("w15")
assert(not delivery.installServer(second, player, 0, 1.55, 0.001, 0, fromClient), "the same mount is reserved")
assert(finish(loads[1], PlaceableLoadingState.ERROR).markedForDeletion)
assert(not box.markedForDeletion and deniedEvents == 1 and finalized == 0 and registered == 0)
assert(not delivery.getIsInUse(box, function() return false end))
ADS_HeaterDeliveryEvent.emptyNew():readStream({}, fromServer)
assert(not ghost.visible and not installProgress and not ADS_WallMount.getActiveInstallation() and installedCues == 0)
g_localPlayer = nil

local function install(crate, x, y, z, yaw)
    local accepted = delivery.installServer(crate, player, x or 0, y or 1.55, z or 0.001, yaw or 0, fromClient)
    if accepted then ADS_WallMount.update(installMs) end
    return accepted
end
assert(delivery.installServer(box, player, 0, 1.55, 0.001, 0, fromClient))
assert(not delivery.installServer(second, player, 1, 2, 0.001, 0, fromClient), "one job per operator")
player.rootNode.z = 8
ADS_WallMount.update(ADS_Config.INSTALLATION_BOX.WORK_CHECK_MS)
assert(installReplies[#installReplies].status == ADS_DismantleEvent.CANCELLED and #loads == 1)
assert(not box.adsHeaterDelivery.pending and not box.markedForDeletion)
player.rootNode.z = 2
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
g_localPlayer = player
installStatus(installReplies[#installReplies])
assert(installedCues == 1 and not workAudio, "success needs no remaining carton on the client")
g_localPlayer = nil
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
assert(warnings == 3)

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
local repacked, stops = 0, 0
placed.isServer, placed.propertyState, placed.age = true, PlaceablePropertyState.OWNED, 7
placed.configFileName, placed.configurations = "objects/roomHeaters/w03.xml", {color = 1}
placed.adsWallHeater.enabled, placed.adsWallHeater.timerEnabled = true, true
function placed:canBeSold() return true end
function placed:getSellAction() return self.protected and 2 or 1 end
function placed:getPrice() return self.price end
function placed:delete(immediate)
    assert(immediate and repacked == 1 and stops == 1 and not self.adsWallHeater.enabled)
    ADS_WallHeater.instances[self] = nil
    ADS_WallMount.onDelete(self)
    self.markedForDeletion = true
end
function placed:getIsSynchronized() return true end
function worldToLocal(node, x, y, z) return x - node.x, y - node.y, z - node.z end
function g_currentMission.accessHandler:canPlayerAccess(object, who)
    return who.farmId == object:getOwnerFarmId()
end
ADS_MainsCord = {getHeld = function() end}
dofile("scripts/items/ADS_PowerOutlet.lua")
dofile("scripts/items/ADS_InstallationBox.lua")
local mounts = ADS_WallMount
local duration = ADS_Config.INSTALLATION_BOX.DISMANTLE_MS
local workStarts, workStops, removals, progress = 0, 0, 0, nil
function ADS_PlayerWorkshop.startMountWork(item)
    assert(g_localPlayer == player and player.handTool == wrench and mounts.instances[item])
    workStarts = workStarts + 1
    return true
end
function ADS_PlayerWorkshop.stopMountWork() workStops = workStops + 1 end
function ADS_PlayerWorkshop.playMountCompleted() removals = removals + 1 end
function ADS_Hud.setHandActivity(title, value, icon)
    assert(title == "ads_wallMount_packing" and icon == "workshop_repair.dds")
    progress = value
end
function ADS_Hud.clearHandActivity() progress = nil end
local readExtension = false
function streamWriteUIntN(stream, value, bits)
    assert(bits == (#stream == 0 and 3 or 2) and value >= 0 and value < 2^bits)
    if bits == 2 then assert(stream[1] == 7) end
    stream[#stream + 1] = value
end
function streamReadUIntN(stream, bits)
    assert(bits == (readExtension and 2 or 3))
    local value = table.remove(stream, 1)
    readExtension = bits == 3 and value == 7
    return value
end
local reply, replies = nil, 0
function fromClient:sendEvent(event)
    replies, reply = replies + 1, event
end
local function receiveStatus(status)
    assert(reply.status == status)
    reply:writeStream(response, fromClient)
    assert(#response == ((status == ADS_DismantleEvent.STARTED or status >= 7) and 2 or 1))
    local oldServer, oldPlayer = g_server, g_localPlayer
    g_server, g_localPlayer = nil, player
    ADS_DismantleEvent.emptyNew():readStream(response, fromServer)
    assert(#response == 0 and not readExtension)
    g_server, g_localPlayer = oldServer, oldPlayer
end
player.handTool = nil
mounts.onFinalizePlacement(placed)
assert(mounts.instances[placed] and not mounts.getDismantleNode(placed, player))
player.handTool = {}
assert(not mounts.getDismantleNode(placed, player))
player.handTool = wrench
assert(mounts.getDismantleNode(placed, player) == placed.rootNode)
ADS_WallHeater.setEnabled = function(unit, value)
    assert(unit == placed and not value and repacked == 1)
    unit.adsWallHeater.enabled = value
    stops = stops + 1
end
local function pack()
    return mounts.requestDismantle(placed, player, fromClient)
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
local reason
function g_currentMission:showBlinkingWarning(key) reason = key end
placed.protected = true
assert(not pack())
receiveStatus(ADS_DismantleEvent.BLOCKED)
assert(reason == "ads_wallMount_packBlocked")
placed.protected, permission = false, false
assert(not pack())
receiveStatus(ADS_DismantleEvent.NO_PERMISSION)
assert(reason == "ads_wallMount_noPermission")
permission, player.farmId = true, 2
assert(not pack())
player.farmId, player.rootNode.z = 1, -2
assert(not pack())
player.rootNode.z, obstructed = 2, true
assert(not pack())
receiveStatus(ADS_DismantleEvent.NO_ACCESS)
assert(reason == "ads_wallMount_noAccess")
obstructed, blocked = false, true
assert(not pack())
receiveStatus(ADS_DismantleEvent.NO_SPACE)
assert(reason == "ads_wallMount_noSpace")
blocked = false
-- Client sends only an object. Losing the wrench before the server sees
-- the request or during loading must leave the working appliance intact.
g_server, g_localPlayer, clientRequest = nil, player, nil
assert(mounts.requestDismantle(placed, player))
local function send()
    local payload = {}
    clientRequest:writeStream(payload, fromServer)
    assert(#payload == 1 and payload[1] == placed)
    ADS_DismantleEvent.emptyNew():readStream(payload, fromClient)
    assert(#payload == 0)
end
local before = #loads
g_server, g_localPlayer, player.handTool = {}, nil, nil
send()
assert(#loads == before)
player.handTool = wrench
send()
assert(#loads == before and not pack() and workStarts == 0, "server reserves before loading without local sound")
local acceptedAt = replies
mounts.update(duration / 2)
assert(#loads == before and replies == acceptedAt, "no early carton or tick packets")
player.handTool = nil
mounts.update(ADS_Config.INSTALLATION_BOX.WORK_CHECK_MS)
assert(reply.status == ADS_DismantleEvent.CANCELLED and #loads == before and not placed.markedForDeletion)
player.handTool = wrench
assert(pack())
mounts.update(duration - 1)
assert(#loads == before and not pack())
mounts.update(1)
assert(#loads == before + 1 and lastPosedPath == boughtItem.xmlFilename and not pack(), "load once after full work")
local beforeRefusals = replies
player.handTool = spareWrench
assert(finishPack(VehicleLoadingState.OK).markedForDeletion)
assert(reply.status == ADS_DismantleEvent.CANCELLED, "swapping tools during native loading cancels quietly")
player.handTool = wrench
assert(pack())
mounts.update(duration)
assert(finishPack(VehicleLoadingState.ERROR).markedForDeletion)
assert(pack())
mounts.update(duration)
blocked = true
assert(finishPack(VehicleLoadingState.OK).markedForDeletion, "new obstacle cancels the exchange")
receiveStatus(ADS_DismantleEvent.NO_SPACE)
blocked = false
assert(pack())
mounts.update(duration)
permission = false
assert(finishPack(VehicleLoadingState.OK).markedForDeletion)
receiveStatus(ADS_DismantleEvent.NO_PERMISSION)
assert(replies == beforeRefusals + 7 and repacked == 0 and stops == 0 and not placed.markedForDeletion)
assert(placed.adsWallHeater.enabled and placed.adsWallHeater.timerEnabled)
permission = true
assert(pack())
mounts.update(duration)
local originalOwner = placed.getOwnerFarmId
player.farmId, placed.getOwnerFarmId = 2, function() return 2 end
assert(finishPack(VehicleLoadingState.OK).markedForDeletion and not placed.markedForDeletion)
receiveStatus(ADS_DismantleEvent.NO_PERMISSION)
player.farmId, placed.getOwnerFarmId, centerBlocked = 1, originalOwner, true
assert(pack())
receiveStatus(ADS_DismantleEvent.STARTED)
assert(workStarts == 1 and mounts.getActiveDismantle() == placed)
g_localPlayer = player
mounts.update(duration / 2)
assert(progress == 0.5 and removals == 0 and workStops == 0)
mounts.update(duration / 2)
assert(progress == 1 and workStops == 1 and not placed.markedForDeletion)
mounts.update(100)
assert(progress == 1 and workStops == 1 and removals == 0, "native load waits silently with a full bar")
g_localPlayer = nil
local carton = finishPack(VehicleLoadingState.OK)
receiveStatus(ADS_DismantleEvent.DONE)
assert(removals == 1 and workStops == 1 and not progress and not mounts.getActiveDismantle())
assert(carton.rootNode.x > 0.46, "use the adjacent floor when the center is occupied")
centerBlocked = false
assert(repacked == 1 and stops == 1 and placed.markedForDeletion and not pack() and not carton.markedForDeletion)
assert(not mounts.instances[placed])
player.handTool = nil
carton.age = 8
boughtItem.configurations = nil
assert(not install(carton))
player.handTool = wrench
assert(install(carton))
local remounted = finish(loads[#loads], PlaceableLoadingState.OK)
assert(remounted.age == 8 and carton.markedForDeletion and carton.isVehicleSaved == false)

-- A second player may connect a lead while the server is loading a socket
-- bank's carton. Recheck all sockets and send feedback only to the requester.
local bank = {
    configFileName = "objects/powerOutlets/wallOutlet5.xml", adsWallMount = {},
    adsPowerOutlet = {sockets = {}}, rootNode = {x = 0, y = 1.2, z = 0.001, yaw = 0},
    isServer = true, propertyState = PlaceablePropertyState.OWNED, age = 3, price = 330,
    canBeSold = placed.canBeSold, getSellAction = placed.getSellAction, getPrice = placed.getPrice,
    getOwnerFarmId = placed.getOwnerFarmId, getIsSynchronized = placed.getIsSynchronized
}
local sockets = bank.adsPowerOutlet.sockets
for i = 1, 5 do
    sockets[i] = {adsPowerOutlet = {bank = bank, node = {x = (i - 3) * 0.08, y = 1.2, z = 0.06}}}
end
function bank:delete(immediate)
    assert(immediate and repacked == 2)
    mounts.onDelete(self)
    self.markedForDeletion = true
end
player.handTool = wrench
mounts.onFinalizePlacement(bank)
assert(mounts.getDismantleNode(bank, player) == sockets[3].adsPowerOutlet.node)
boughtItem.xmlFilename = "objects/powerOutlets/wallOutletBox.xml"
StoreItemUtil.getSizeValues = function(filename, baseName, rot, config)
    assert(filename == boughtItem.xmlFilename and config.design == 3)
    return {width = 0.48, length = 0.205, height = 0.125}
end
local function finishBank()
    local load = loads[#loads]
    local data = load.data
    local newBox = {rootNode = {}, configFileName = boughtItem.xmlFilename, configurations = data.configurations,
        size = {height = 0.125}, getOwnerFarmId = bank.getOwnerFarmId,
        xmlFile = {getValue = function(_, key)
            if key == "vehicle.installationBox#model" then return "wallOutlet" end
            return 42
        end}}
    ADS_InstallationBox.onLoad(newBox)
    setWorldTranslation(newBox.rootNode, unpack(data.position))
    function newBox:setAbsolutePosition(x, y, z, rx, yaw, rz)
        assert(not self.isAddedToPhysics and rx == 0 and yaw == 0 and rz == 0)
        setWorldTranslation(self.rootNode, x, y, z)
    end
    function newBox:addToPhysics() self.isAddedToPhysics = true end
    function newBox:delete() self.isDeleted = true end
    function newBox:register()
        assert(self.isAddedToPhysics and self.isVehicleSaved and self.price == 330 and self.age == 3)
        assert(self.adsInstallationBox.count == 5 and not bank.markedForDeletion)
        repacked = repacked + 1
    end
    load.callback(load.target, {newBox}, VehicleLoadingState.OK, load.request)
    return newBox
end
assert(mounts.requestDismantle(bank, player, fromClient))
mounts.update(duration)
sockets[5].adsPowerOutlet.appliance = {}
assert(finishBank().isDeleted and not bank.markedForDeletion and repacked == 1)
assert(not mounts.requestDismantle(bank, player, fromClient))
receiveStatus(ADS_DismantleEvent.CONNECTED)
assert(reason == "ads_wallMount_connected" and removals == 1)
g_localPlayer = player
sockets[5].adsPowerOutlet.appliance = nil
assert(mounts.requestDismantle(bank, player))
assert(workStarts == 2 and not mounts.requestDismantle(bank, player))
player.rootNode.z = 10
mounts.update(ADS_Config.INSTALLATION_BOX.WORK_CHECK_MS)
assert(not progress and workStops == 2 and removals == 1 and not bank.markedForDeletion)
-- A shelf and gate leave a narrow strip in front of the sockets. Nearest
-- spots are occupied by the operator or lack support or a clear sight line.
player.rootNode.z = 0.5
CollisionFlag.PLAYER = 64
local minDepth, floorChecks, candidates = 5.1, 0, 0
local cast = raycastAll
function raycastAll(x, y, z, dx, dy, dz, range, callback, context, mask)
    if mask == 6 then
        floorChecks = floorChecks + 1
        if z > 1 and z < 2 and x > 0.2 then
            context[callback](context, wall, x, 0.35, z, y - 0.35, 0, 1, 0)
            return
        end
    elseif y + dy * range < 0.5 and z + dz * range >= 2 and z + dz * range < 2.6 then
        context[callback](context, obstacle)
        return
    end
    cast(x, y, z, dx, dy, dz, range, callback, context, mask)
end
function overlapBox(x, y, z, rx, ry, rz, w, h, d, callback, context, mask)
    assert(mask == 127 and z > 0 and x*x + (z - bank.rootNode.z)^2 <= 25)
    candidates = candidates + 1
    if math.abs(x) > 0.3 or z < minDepth or math.abs(z - player.rootNode.z) < d + 0.25 then
        context[callback](context, obstacle)
    end
end
assert(not mounts.requestDismantle(bank, player) and reason == "ads_wallMount_noSpace")
assert(candidates > 3 and candidates < 200 and floorChecks < 250, "bounded search on a fully occupied floor")
minDepth = 0
assert(mounts.requestDismantle(bank, player))
mounts.update(duration)
local chosen = loads[#loads].data.position[3]
assert(chosen >= 2.6 and chosen < 3.6)
minDepth = 3.6
local shifted = finishBank()
assert(shifted.rootNode.z >= minDepth and shifted.rootNode.z <= 5, "find another clear spot before registration")
assert(not shifted.isDeleted and not mounts.instances[bank] and bank.markedForDeletion)
assert(workStarts == 3 and workStops == 3 and removals == 2 and not progress)
assert(repacked == 2 and stops == 1)
delivery.reset()
assert(ghost.deleted and released == 1)
print("ADS heater delivery passed")

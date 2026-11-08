-- Run: python tests/run_tests.py ADS_OilDrainCartTest.lua
g_currentModName = "ADS"
dofile("scripts/ADS_Config.lua")
dofile("scripts/items/ADS_OilDrainCart.lua")
local M = ADS_OilDrainCart
local specName = "spec_ADS.adsOilDrainCart"
Vehicle = {INTERACTION_FLAG_ENTERABLE = 1}
g_i18n = {getText = function(_, key) return key end}
math.clamp = function(value, min, max) return math.max(min, math.min(max, value)) end

local nodes = {}
local function node(name, parent, z)
    nodes[name] = {parent = parent, z = z or 0, children = {}, group = 1, mask = 3}
    if parent ~= nil then table.insert(nodes[parent].children, name) end
    return name
end
function entityExists(name) return nodes[name] ~= nil end
function getWorldTranslation(name)
    local n = nodes[name]
    local parentX, _, parentZ = 0, 0, 0
    if n.parent ~= nil then parentX, _, parentZ = getWorldTranslation(n.parent) end
    return parentX + (n.x or 0), 0, parentZ + n.z
end
function getWorldRotation() return 0, 0, 0 end
function getTranslation(name)
    return 0, nodes[name].y or 0, nodes[name].z
end
function localDirectionToWorld(_, x, y, z) return x, y, z end
function worldToLocal(root, x, y, z)
    local n = nodes[root]
    if n.isCatchArea then
        local cartX, _, cartZ = getWorldTranslation(n.parent)
        local dx, dz = x - cartX, z - cartZ
        if n.sideways then dx, dz = -dz, dx end
        return dx / 0.3, y - n.y, dz / 0.645
    end
    return x, y, z - n.z
end
function localToWorld(root, x, y, z)
    local n = nodes[root]
    local cartX, _, cartZ = getWorldTranslation(n.parent)
    local dx, dz = x * 0.3, z * 0.645
    if n.sideways then dx, dz = dz, -dx end
    return cartX + dx, n.y + y, cartZ + dz
end
function setRotation(name, rotation) nodes[name].rotation = rotation end
function setTranslation(name, x, y, z) nodes[name].y, nodes[name].z = y, z end
function getParent(name) return nodes[name].parent or 0 end
function getNumOfChildren(name) return #nodes[name].children end
function getChildAt(name, i) return nodes[name].children[i+1] end
function getCollisionFilterGroup(name) return nodes[name].group end
function getCollisionFilterMask(name) return nodes[name].mask end
function setCollisionFilter(name, group, mask) nodes[name].group, nodes[name].mask = group, mask end
RigidBodyType = {DYNAMIC = 1, KINEMATIC = 2}
function getRigidBodyType(name) return nodes[name].bodyType end
function setRigidBodyType(name, bodyType) nodes[name].bodyType = bodyType end
function setLinearVelocity(name, x, y, z)
    assert(nodes[name].bodyType == RigidBodyType.DYNAMIC and x == 0 and y == 0 and z == 0)
end
function getScale() return 0.2, 0.2, 0.2 end
I3DUtil = {indexToObject = function(_, name, mappings) return mappings[name] end}
CollisionFlag = {
    STATIC_OBJECT=1, BUILDING=2, TREE=4, VEHICLE=8, VEHICLE_FORK=16, DYNAMIC_OBJECT=32,
    TRAFFIC_VEHICLE=64, PLAYER=128, ANIMAL=256
}
local blocker, blockReverse = nil, false
function overlapBox(x, y, z, rx, ry, rz, sx, sy, sz, callback, target)
    assert(target[callback](target, target.root), "the cart's own collisions are ignored")
    if (blocker ~= nil and z > blocker) or (blockReverse and z < 0.4) then
        target[callback](target, "obstacle")
    end
end
node("obstacle")

local toolDocked, allowed = true, true
local player = {
    rootNode = node("player", nil, -1.4),
    isControlled = true,
    getIsInVehicle = function() return false end,
    getIsHoldingHandTool = function() return false end,
    getAreHandsHoldingObject = function() return false end
}
PlayerInputComponent = {}
g_localPlayer = player
local aimNode
player.targeter = {getClosestTargetedNodeFromType = function(_, targetType)
    assert(targetType == PlayerInputComponent)
    return aimNode
end}
local objects, registeredCarts = {}, {}
local lookAction
g_currentMission = {
    accessHandler = {canPlayerAccess = function() return allowed end},
    playerSystem = {getPlayerCount = function() return 1 end, getPlayerByIndex = function() return player end},
    getNodeObject = function(_, name) return objects[name] end,
    activatableObjectsSystem = {
        addActivatable = function(_, action)
            assert(lookAction == nil, "all carts share one native look activatable")
            lookAction = action
        end,
        removeActivatable = function(_, action)
            assert(lookAction == action)
            lookAction = nil
        end
    }
}
local function cart(name, isServer, z, savegame)
    local root = node(name, nil, z)
    nodes[root].bodyType = isServer and RigidBodyType.DYNAMIC or RigidBodyType.KINEMATIC
    local mappings = {}
    for _, key in ipairs({"foldHandle", "foldHose", "uprightCollision", "foldedCollision",
        "handleClearance", "bodyClearance", "pushStance"}) do
        mappings[key] = node(name .. key, root)
    end
    mappings.handTargets = node(name .. "grip", mappings.foldHandle, -0.22449)
    mappings.oilCatchArea = node(name .. "intake", root)
    nodes[mappings.oilCatchArea].isCatchArea, nodes[mappings.oilCatchArea].y = true, 0.19
    nodes[mappings.handTargets].y = 0.83779
    node(name .. "up", mappings.uprightCollision)
    node(name .. "down", mappings.foldedCollision)
    node(name .. "handleProbe", mappings.handleClearance)
    node(name .. "bodyProbe", mappings.bodyClearance)
    local self = {
        isServer = isServer, isClient = true, isAddedToPhysics = true, rootNode = root, i3dMappings = mappings,
        interactionFlag = Vehicle.INTERACTION_FLAG_ENTERABLE,
        components = {{node = root, isDynamic = isServer, isKinematic = not isServer}},
        [specName] = {}, vehicleDirtyFlag = 4,
        spec_handToolHolders = {handToolHolders = {{getHandTool = function() return toolDocked and {} or nil end}}},
        xmlFile = {getValue = function(_, _, default) return default end},
        getNextDirtyFlag = function() return 2 end,
        raiseActive = function() end, raiseDirtyFlags = function() end,
        getIsControlled = function() return false end,
        getIsSynchronized = function() return true end,
        getLastSpeed = function() return 0 end,
        setWorldPosition = function(self, _, _, pos)
            -- An active dynamic body can discard a transform write when
            -- the next physics pose is applied.
            if nodes[root].bodyType == RigidBodyType.KINEMATIC and not self.rejectPose then
                nodes[root].z = pos
            end
        end
    }
    objects[root] = self
    registeredCarts[#registeredCarts + 1] = self
    M.onLoad(self, savegame)
    M.onRegistered(self)
    return self, self[specName]
end
local function advance(self, ms)
    for _ = 1, math.ceil(ms / 50) do M.onUpdate(self, 50) end
end
local function close(a, b) return math.abs(a - b) < 1e-6 end

local server, spec = cart("server", true)
assert(not spec.lowered and not M.getIsMoving(server) and nodes.serverup.group == 1 and nodes.serverdown.group == 0)
allowed = false
M.requestServer(server, player, false)
allowed, toolDocked = true, false
M.requestServer(server, player, false)
toolDocked = true
assert(not M.getIsMoving(server), "permission and a docked gun are required")

g_server = {}
local action = {handToolHolder = server.spec_handToolHolders.handToolHolders[1]}
action.handToolHolder.parent = server
local spawnedGun = {}
action.handToolHolder.getSpawnedHandTool = function() return spawnedGun end
player.getHeldHandTool = function() return spawnedGun end
toolDocked = false
assert(not M.blocksHolderAction(action, player), "a gun already in hand can still be returned")
toolDocked = true
player.getHeldHandTool = function() return nil end
assert(M.blocksHolderAction(action, player), "being near the docked gun does not enable its action")
aimNode = nodes.serveruprightCollision.children[1]
for _, position in ipairs({{0, 1.4}, {1.4, 0}, {-1.4, 0}, {0, -1.4}}) do
    nodes.player.x, nodes.player.z = position[1], position[2]
    assert(M.getLookAction(player) == server, "the cart can be aimed at from every side")
end
assert(lookAction:getIsActivatable() and lookAction.activateText == "ads_oil_drain_cart_insert")
aimNode = "obstacle"
lookAction:run()
assert(not M.getIsMoving(server), "looking away before pressing R prevents insertion")
aimNode = "server"
lookAction:run()
assert(M.getIsMoving(server), "one native activation on the aimed-at cart starts insertion")
lookAction:run()
assert(M.getIsMoving(server) and M.blocksHolderAction(action, player), "repeated input during motion leaves the gun docked")
advance(server, 350)
assert(nodes.server.z == 0 and spec.progress > 0 and spec.progress < 1)
assert(nodes.serverup.group == 0 and nodes.serverdown.group == 0, "no stale collision during folding")
assert(nodes.server.bodyType == RigidBodyType.DYNAMIC, "folding alone leaves chassis physics active")
local allowedNative = function() return true end
assert(not M.getCanBePickedUp(server, allowedNative) and not M.getIsEnterable(server, allowedNative))
advance(server, 550)
assert(nodes.server.z > 0 and nodes.server.bodyType == RigidBodyType.KINEMATIC and server.components[1].isKinematic)
advance(server, 1200)
assert(close(nodes.server.z, 0.825) and close(spec.distance, 0.825))
assert(close(nodes.serverfoldHandle.rotation, math.rad(-30)) and nodes.serverdown.group == 1)
assert(nodes.server.bodyType == RigidBodyType.DYNAMIC and server.components[1].isDynamic)
assert(spec.lowered and M.getCanBePickedUp(server, allowedNative) and M.getIsEnterable(server, allowedNative),
    "the lowered cart remains available for carrying and on-foot interaction")
assert(not M.getIsEnterableFromMenu(server, allowedNative), "menu entry cannot bypass retraction")
assert(M.getInteractionHelp(server, function() return "enter" end) == "ads_oil_drain_cart_retract")
assert(nodes.serverpushStance.z < -0.38, "the player follows the grip away from the tray")

local save = {}
local xml = {
    setValue = function(_, key, value) save[key] = value end,
    getValue = function(_, key, default) if save[key] ~= nil then return save[key] end return default end
}
M.saveToXMLFile(server, xml, "vehicle.ADS.adsOilDrainCart")
local reloaded, loaded = cart("loaded", true, 0.825, {key = "vehicle", xmlFile = xml})
assert(loaded.lowered and close(loaded.distance, 0.825))
local nativeEntries = 0
local function nativeInteract(_, interactingPlayer)
    assert(interactingPlayer == player)
    nativeEntries = nativeEntries + 1
end
M.interact(reloaded, nativeInteract, player)
assert(M.getIsMoving(reloaded) and nativeEntries == 0, "trying to enter starts retraction")
M.interact(reloaded, nativeInteract, player)
assert(nativeEntries == 0, "repeated interaction cannot enter while retracting")
advance(reloaded, 500)
assert(nodes.loaded.z < 0.825 and close(nodes.loadedfoldHandle.rotation, math.rad(-30)))
assert(nodes.loaded.bodyType == RigidBodyType.KINEMATIC)
advance(reloaded, 1500)
assert(close(nodes.loaded.z, 0) and not loaded.lowered and not M.getIsMoving(reloaded))
assert(nodes.loaded.bodyType == RigidBodyType.DYNAMIC)
assert(M.getIsEnterable(reloaded, allowedNative))
assert(M.getIsEnterableFromMenu(reloaded, allowedNative))
assert(M.getInteractionHelp(reloaded, function() return "enter" end) == "enter")
M.interact(reloaded, nativeInteract, player)
assert(nativeEntries == 1, "native entry works after the handle rises")

local blocked, blockedSpec = cart("blocked", true)
blocker = 0.44
M.requestServer(blocked, player, false)
advance(blocked, 2200)
assert(blockedSpec.lowered and nodes.blocked.z > 0.4 and nodes.blocked.z <= blocker)
assert(nodes.blocked.bodyType == RigidBodyType.DYNAMIC, "a blocked insertion restores wheel physics")
local partial = nodes.blocked.z
blocker, blockReverse = nil, true
aimNode = "blocked"
assert(lookAction:getIsActivatable() and lookAction.activateText == "ads_oil_drain_cart_retract")
lookAction:run()
advance(blocked, 2200)
assert(blockedSpec.lowered and nodes.blocked.z < partial and nodes.blocked.z >= 0.4)
assert(nodes.blocked.bodyType == RigidBodyType.DYNAMIC, "a blocked retraction restores wheel physics")
blockReverse = false
M.requestServer(blocked, player, true)
advance(blocked, 2200)
assert(close(nodes.blocked.z, 0) and not blockedSpec.lowered and not M.getIsMoving(blocked), "retract only the actual insertion")

local carried, carriedSpec = cart("carried", true)
M.requestServer(carried, player, false)
advance(carried, 2200)
nodes.carried.z = 1.05
M.requestServer(carried, player, true)
advance(carried, 1000)
assert(close(nodes.carried.z, 1.05) and not carriedSpec.lowered and not M.getIsMoving(carried),
    "raising a manually repositioned cart does not move it again")

local resisted, resistedSpec = cart("resisted", true)
resisted.rejectPose = true
M.requestServer(resisted, player, false)
advance(resisted, 2200)
assert(resistedSpec.lowered and not M.getIsMoving(resisted))
assert(nodes.resisted.z == 0 and resistedSpec.distance == 0 and nodes.resisted.bodyType == RigidBodyType.DYNAMIC,
    "a rejected position is never saved as traveled distance")

local client, clientSpec = cart("client", false)
local values, cursor = {}, 1
local function write(_, value) values[#values+1] = value return value end
local function read() local value = values[cursor] cursor = cursor + 1 return value end
streamWriteBool, streamWriteUIntN, streamWriteFloat32 = write, write, write
streamReadBool, streamReadUIntN, streamReadFloat32 = read, read, read
bit32 = {btest = function(mask, flag) return mask == flag end}
local serverConnection = {getIsServer = function() return true end}
local clientConnection = {getIsServer = function() return false end}
M.onWriteStream(server, 1, clientConnection)
M.onReadStream(client, 1, serverConnection)
assert(cursor == #values + 1 and clientSpec.lowered and nodes.clientdown.group == 1)
Event = {}
Class = function() return {} end
InitEventClass = function() end
Utils = {overwrittenFunction = function(original, wrapper)
    return function(self, ...) return wrapper(self, original, ...) end
end}
local nativeRequests = 0
VehicleEnterRequestEvent = {run = function() nativeRequests = nativeRequests + 1 end}
g_currentMission.connectionsToPlayer = {[clientConnection] = player}
dofile("scripts/events/ADS_OilDrainCartEvent.lua")
VehicleEnterRequestEvent.run({object = server}, clientConnection)
assert(M.getIsMoving(server) and nativeRequests == 0, "the server converts stale native entry requests to retraction")
VehicleEnterRequestEvent.run({object = reloaded}, clientConnection)
assert(nativeRequests == 1, "the native server path still handles entry after retraction")
values, cursor = {}, 1
M.onWriteUpdateStream(server, 1, clientConnection, spec.dirtyFlag)
M.onReadUpdateStream(client, 1, 0, serverConnection)
assert(cursor == #values + 1 and clientSpec.phase == spec.phase)
advance(client, 500)
assert(nodes.client.z == 0, "clients never move the authoritative chassis")
for _, vehicle in ipairs(registeredCarts) do M.onDelete(vehicle) end
assert(lookAction == nil, "the last cart removes its shared look action")

local receiver, receiverSpec = cart("receiver", true, 4)
local higher = cart("higher", true, 4)
nodes.higherintake.y = 0.4
local hit, drop = M.findStreamReceiver(0.2, 0.7, 4.5, 1)
assert(hit == higher and close(drop, 0.3), "the higher opening intercepts the stream first")
M.onDelete(higher)
hit, drop = M.findStreamReceiver(0.2, 0.7, 4.5, 1)
assert(hit == receiver and close(drop, 0.51), "only a registered cart can intercept a stream")
assert(M.findStreamReceiver(0.4, 0.7, 4.5, 1) == nil, "a stream outside the tray misses")
assert(M.findStreamReceiver(0.2, 0.18, 4.5, 1) == nil, "a plug below the grate cannot fill the tray")
nodes[receiverSpec.catchArea].sideways = true
assert(M.findStreamReceiver(0.5, 0.7, 4.2, 1) == receiver, "capture area follows the cart's orientation")
local lipX, lipY, lipZ = M.getStreamOverflowPosition(receiver, 0.5, 0.19, 4.2)
assert(close(lipX, 0.5) and close(lipY, 0.19) and close(lipZ, 4.36), "overflow lands outside the tray wall")

FillType, ToolType = {UNKNOWN = 0}, {UNDEFINED = 1}
g_fillTypeManager = {getFillTypeIndexByName = function(_, name) assert(name == "ADS_USED_OIL"); return 90 end}
dofile("scripts/items/ADS_UsedFluids.lua")
local waste = 0
function receiver:getOwnerFarmId() return 2 end
function receiver:getFillUnitFreeCapacity(index, fillType)
    assert(index == 1 and fillType == 90)
    return 65 - waste
end
function receiver:addFillUnitFillLevel(farm, index, liters, fillType, tool)
    assert(farm == 2 and tool == ToolType.UNDEFINED)
    local added = math.min(liters, self:getFillUnitFreeCapacity(index, fillType))
    waste = waste + added
    return added
end
assert(M.collectStreamServer(receiver, "motorOil", 25) == 25)
assert(M.collectStreamServer(receiver, "transmissionHydraulicOil", 35) == 35)
assert(M.collectStreamServer(receiver, "coolant", 10) == 0 and waste == 60)
assert(M.collectStreamServer(receiver, "hydraulicOil", 10) == 5 and waste == 65)
assert(M.collectStreamServer(receiver, "motorOil", 10) == 0 and waste == 65)
M.onDelete(receiver)
print("ADS_OilDrainCartTest: PASS")

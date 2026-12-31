-- Run: python tests/run_tests.py ADS_OilDrainCartTest.lua
g_currentModName = "ADS"
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_PumpBattery.lua")
dofile("scripts/items/ADS_OilDrainCart.lua")
local M = ADS_OilDrainCart
local specName = "spec_ADS.adsOilDrainCart"
Vehicle = {INTERACTION_FLAG_ENTERABLE = 1}
g_i18n = {getText = function(_, key) return key == "ads_oil_drain_cart_hold" and "%s (hold)" or key end}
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
        return dx / (n.halfX or 0.3), y - n.y, dz / (n.halfZ or 0.645)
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
function getChild(name, child) return nodes[name][child] end
function getMaterial(name) return nodes[name].material end
function setMaterial(name, material) nodes[name].material = material end

local function wasteSurface(name, parent)
    local plane = node(name, parent)
    local reference = node(name .. "Coolant", plane)
    nodes[plane].wasteCoolantMaterial = reference
    nodes[plane].material, nodes[reference].material = "brown", "green"
    return plane
end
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

local allowed = true
local player = {
    rootNode = node("player", nil, -1.4),
    isControlled = true,
    getIsInVehicle = function() return false end,
    getIsHoldingHandTool = function(self) return self.currentHandTool ~= nil end,
    getHeldHandTool = function(self) return self.currentHandTool end,
    setCurrentHandTool = function(self, tool) self.currentHandTool = tool end,
    getCanPickupHandTool = function() return true end,
    getAreHandsHoldingObject = function() return false end
}
PlayerInputComponent = {}
g_localPlayer = player
ADS_PushCart = {getGunCarrier = function(tool) return tool.spec_tethered.attachedHolder.parent end}
local aimNode
player.targeter = {getClosestTargetedNodeFromType = function(_, targetType)
    assert(targetType == PlayerInputComponent)
    return aimNode
end}
local objects, registeredCarts = {}, {}
local lookAction
local actionCallback
g_time = 0
InputAction, GS_PRIO_VERY_HIGH = {ACTIVATE_OBJECT = 1}, 4
g_inputBinding = {
    registerActionEvent = function(_, action, target, callback, up, down, always)
        assert(action == InputAction.ACTIVATE_OBJECT and up and down and not always)
        actionCallback = function(value) callback(target, action, value) end
        return true, 1
    end,
    removeActionEventsByTarget = function() actionCallback = nil end,
    setActionEventText = function() end,
    setActionEventTextPriority = function() end,
    setActionEventTextVisibility = function() end,
}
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
    local holder = {
        parent = self,
        getHandTool = function(h) return h.docked end,
        getSpawnedHandTool = function(h) return h.gun end,
        getCanPickupHandTool = function(h, gun) return h.docked == nil and h.gun == gun end,
    }
    local gun = {
        spec_tethered = {attachedHolder = holder},
        getCarryingPlayer = function(tool) return tool.carrier end,
        setHolder = function(tool, target)
            if target == holder then
                if tool.carrier ~= nil then tool.carrier:setCurrentHandTool(nil) end
                tool.carrier, holder.docked = nil, tool
            else
                tool.carrier, holder.docked = target, nil
            end
        end,
    }
    holder.gun, holder.docked = gun, gun
    self.spec_handToolHolders = {handToolHolders = {holder}}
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
local holder = server.spec_handToolHolders.handToolHolders[1]
local gun = holder.gun
assert(not spec.lowered and not M.getIsMoving(server) and nodes.serverup.group == 1 and nodes.serverdown.group == 0)
allowed = false
M.requestServer(server, player, false)
allowed, holder.docked = true, nil
M.requestServer(server, player, false)
holder.docked = gun
assert(not M.getIsMoving(server), "permission and a docked gun are required")

g_server = {}
local handlePoint = M.getControlPositions(server)
assert(handlePoint == spec.handleGrip and M.getControlKey(server, player, false) == "ads_oil_drain_cart_insert")
assert(M.getControlKey(server, player, true) == "ads_oil_drain_cart_take_gun")
-- A fixed mains lead locks the cart, but its gun can still be taken.
ADS_MainsCord = {blocksMovement = function(vehicle) return vehicle == server end}
assert(M.getControlKey(server, player, false) == nil and M.getControlKey(server, player, true) == "ads_oil_drain_cart_take_gun")
M.requestServer(server, player, false)
assert(not M.getIsMoving(server), "the cart stays still while the player holds its plug")
ADS_MainsCord = nil
M.activateControlPoint(server, player, true, "ads_oil_drain_cart_insert")
assert(holder.docked == gun, "the gun point rejects a stale or mismatched label")
local action = {handToolHolder = holder}
assert(M.blocksHolderAction(action), "only the aimed gesture may use the holder")
aimNode = nodes.serveruprightCollision.children[1]
for _, position in ipairs({{0, 1.4}, {1.4, 0}, {-1.4, 0}, {0, -1.4}}) do
    nodes.player.x, nodes.player.z = position[1], position[2]
    assert(M.getLookAction(player) == server, "the cart can be aimed at from every side")
end
assert(lookAction:getIsActivatable() and lookAction.activateText:find("ads_oil_drain_cart_insert %(hold%)"))
lookAction:registerCustomInput()
local function holdR()
    actionCallback(1)
    g_time = g_time + ADS_Config.OIL_DRAIN_CART.INPUT_HOLD_MS
    M.updateLookInput(player)
    actionCallback(0)
end
local function tapR()
    actionCallback(1)
    actionCallback(0)
end
actionCallback(1)
aimNode = "obstacle"
M.updateLookInput(player)
aimNode = "server"
actionCallback(0)
assert(holder.docked == gun and not M.getIsMoving(server), "looking away cancels the pending press")
actionCallback(1)
lookAction:removeCustomInput()
assert(actionCallback == nil, "leaving the native activation context removes its input")
lookAction:registerCustomInput()
actionCallback(0)
assert(holder.docked == gun, "a release after re-entering the context does not take the gun")
tapR()
assert(player:getHeldHandTool() == gun and holder.docked == nil and not M.getIsMoving(server), "short R equips the gun")
local otherCart = cart("otherCart", true, -4)
nodes.player.z, aimNode = -4, "otherCart"
assert(lookAction:getIsActivatable() and lookAction.activateText == "ads_oil_drain_cart_return_gun"
    and lookAction:getDistance() < 0, "returning the held gun takes priority over the aimed cart")
allowed = false
actionCallback(1)
assert(player:getHeldHandTool() == nil and holder.docked == gun, "R returns the gun on press without looking at its cart or being in pickup range")
nodes.player.z, aimNode, allowed = -1.4, "server", true
g_time = g_time + ADS_Config.OIL_DRAIN_CART.INPUT_HOLD_MS
M.updateLookInput(player)
actionCallback(0)
assert(not M.getIsMoving(server) and not M.getIsMoving(otherCart) and holder.docked == gun,
    "holding or releasing the return press cannot move the cart or take the gun again")
M.activateControlPoint(server, player, true, "ads_oil_drain_cart_take_gun")
assert(player:getHeldHandTool() == gun and holder.docked == nil, "the gun point uses the regular pickup request")
local returnKey, heldGun = M.getControlKey(server, player, true)
assert(returnKey == "ads_oil_drain_cart_return_gun" and heldGun == gun and M.getControlKey(otherCart, player, true) == nil)
M.activateControlPoint(server, player, true, returnKey, {})
assert(player:getHeldHandTool() == gun and holder.docked == nil, "a stale tool cannot return the current gun")
M.activateControlPoint(server, player, true, returnKey, gun)
assert(player:getHeldHandTool() == nil and holder.docked == gun, "the dock point uses the original return request")
holdR()
assert(M.getIsMoving(server) and holder.docked == gun, "holding R slides the cart without taking the gun on release")
assert(M.getControlKey(server, player, true) == nil and M.getControlKey(server, player, false) == nil)
tapR()
M.requestGunServer(server, player, false)
assert(holder.docked == gun, "the gun cannot be taken while the cart is moving")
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
tapR()
assert(player:getHeldHandTool() == gun, "the gun remains accessible with the cart inserted")
tapR()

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
assert(lookAction:getIsActivatable() and lookAction.activateText:find("ads_oil_drain_cart_retract %(hold%)"))
holdR()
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
Event = {new = function(mt) return setmetatable({}, mt) end}
Class = function(class) return {__index = class} end
InitEventClass = function() end
NetworkUtil = {writeNodeObject = write, readNodeObject = read}
Utils = {overwrittenFunction = function(original, wrapper)
    return function(self, ...) return wrapper(self, original, ...) end
end}
local nativeRequests = 0
local nativeHolderRequests = 0
VehicleEnterRequestEvent = {run = function() nativeRequests = nativeRequests + 1 end}
HandToolSetHolderEvent = {run = function() nativeHolderRequests = nativeHolderRequests + 1 end}
g_currentMission.connectionsToPlayer = {[clientConnection] = player}
dofile("scripts/events/ADS_OilDrainCartEvent.lua")
local gunEvent = ADS_OilDrainCartGunEvent
local function roundTrip(event, outgoing, incoming)
    values, cursor = {}, 1
    event:writeStream(1, outgoing)
    gunEvent:readStream(1, incoming)
    assert(cursor == #values + 1, "gun event must read exactly what it writes")
end
local remoteHolder = reloaded.spec_handToolHolders.handToolHolders[1]
local remoteGun = remoteHolder.gun
local remoteEquip
clientConnection.sendEvent = function(_, event) remoteEquip = event end
local take = gunEvent.emptyNew()
take.cart, take.returning = reloaded, false
g_localPlayer, allowed = nil, false
roundTrip(take, serverConnection, clientConnection)
assert(remoteHolder.docked == remoteGun and remoteEquip == nil, "unauthorized clients cannot take a gun")
allowed = true
HandToolSetHolderEvent.run({handTool = remoteGun, hasHolder = true, holder = player}, clientConnection)
assert(nativeHolderRequests == 0, "a native event cannot bypass the server pickup request")
roundTrip(take, serverConnection, clientConnection)
assert(remoteHolder.docked == nil and remoteGun:getCarryingPlayer() == player and remoteEquip ~= nil)
g_localPlayer = player
roundTrip(remoteEquip, clientConnection, serverConnection)
assert(player:getHeldHandTool() == remoteGun, "the owner equips the gun after the server transfer")
roundTrip(take, serverConnection, clientConnection)
assert(player:getHeldHandTool() == remoteGun, "a repeated pickup cannot return the gun")
HandToolSetHolderEvent.run({handTool = remoteGun, hasHolder = true, holder = remoteHolder}, clientConnection)
assert(nativeHolderRequests == 1, "the carrying player can still return the gun via the native tether")
local returnGun = gunEvent.emptyNew()
returnGun.cart, returnGun.returning = reloaded, true
g_currentMission.connectionsToPlayer[clientConnection] = {}
roundTrip(returnGun, serverConnection, clientConnection)
assert(player:getHeldHandTool() == remoteGun, "another client cannot return the player's gun")
g_currentMission.connectionsToPlayer[clientConnection] = player
nodes.player.z, aimNode, allowed = -4, nil, false
roundTrip(returnGun, serverConnection, clientConnection)
assert(remoteHolder.docked == remoteGun and player:getHeldHandTool() == nil, "remote return works outside pickup range")
nodes.player.z, allowed = -1.4, true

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
local oil, fluids = 90, 91
local fillTypes = {ADS_USED_OIL = oil, ADS_USED_COOLANT = fluids}
g_fillTypeManager = {getFillTypeIndexByName = function(_, name) return fillTypes[name] end}
g_currentModDirectory = ""
dofile("scripts/items/ADS_UsedFluids.lua")
local waste, wasteType, rejectFill = 0, FillType.UNKNOWN, false
function receiver:getOwnerFarmId() return 2 end
function receiver:getFillUnitFillType(index)
    assert(index == 1)
    return wasteType
end
function receiver:getFillUnitSupportsToolTypeAndFillType(index, tool, fillType)
    return index == 1 and tool == ToolType.UNDEFINED and (fillType == oil or fillType == fluids)
end
function receiver:getFillUnitFillLevel(index)
    assert(index == 1)
    return waste
end
function receiver:getFillUnitFreeCapacity(index)
    assert(index == 1)
    return 65 - waste
end
function receiver:setFillUnitFillType(index, fillType)
    assert(index == 1)
    if fillType == wasteType then return end
    wasteType = fillType
    local specialization = self == receiver and M or ADS_DrainPan
    specialization.onChangedFillType(self, index, fillType)
end
function receiver:addFillUnitFillLevel(farm, index, liters, fillType, tool)
    assert(farm == 2 and tool == ToolType.UNDEFINED)
    if rejectFill then return 0 end
    -- Above the vanilla fill-type change threshold, a direct fill with a
    -- different type would be refused.
    assert(waste == 0 or fillType == wasteType, "native fill cannot add a different fluid to a loaded cart")
    local previous = waste
    waste = math.min(waste + liters, 65)
    self:setFillUnitFillType(index, fillType)
    return waste - previous
end
receiverSpec.oilLevel = node("receiverOilLevel", receiver.rootNode)
local cartSurface = wasteSurface("receiverOilSurface", receiverSpec.oilLevel)
wasteType = fluids
M.onRegistered(receiver)
assert(getMaterial(cartSurface) == "green", "a cart registers with the colour of its loaded fill type")
assert(M.getStreamSurfaceY(receiver, 0.2, 0.7, 4.5) == nil, "the cart stream still ends at its intake")
receiver:setFillUnitFillType(1, FillType.UNKNOWN)
assert(M.collectStreamServer(receiver, "motorOil", 25) == 25 and wasteType == oil)
assert(getMaterial(cartSurface) == "brown", "used oil is brown")
assert(M.collectStreamServer(receiver, "transmissionHydraulicOil", 35) == 35)
rejectFill = true
assert(M.collectStreamServer(receiver, "coolant", 10) == 0 and waste == 60 and wasteType == oil,
    "a rejected dose leaves the existing oil intact")
assert(getMaterial(cartSurface) == "brown", "rejecting coolant restores the oil material")
rejectFill = false
assert(M.collectStreamServer(receiver, "coolant", 0) == 0 and wasteType == oil)
assert(close(M.collectStreamServer(receiver, "coolant", 0.01), 0.01) and close(waste, 60.01) and wasteType == fluids,
    "a small accepted dose reclassifies all the oil and preserves the volume")
assert(getMaterial(cartSurface) == "green", "the whole mixture in the cart turns green")
assert(close(M.collectStreamServer(receiver, "hydraulicOil", 10), 4.99) and waste == 65 and wasteType == fluids,
    "adding oil keeps the mixed type and returns only the volume that fits")
assert(M.collectStreamServer(receiver, "motorOil", 10) == 0 and waste == 65)

waste, wasteType = 0, FillType.UNKNOWN
assert(M.collectStreamServer(receiver, "coolant", 15) == 15 and wasteType == fluids)
assert(M.collectStreamServer(receiver, "motorOil", 20) == 20 and waste == 35 and wasteType == fluids)
assert(M.collectStreamServer(receiver, "fuel", 5) == 0 and waste == 35)

waste, wasteType = 60, oil
assert(M.collectStreamServer(receiver, "hydraulicOil", 10) == 5 and waste == 65)
assert(M.collectStreamServer(receiver, "coolant", 10) == 0 and wasteType == oil,
    "coolant that overflows a full oil cart does not change its contents")
assert(M.collectStreamServer(client, "coolant", 10) == 0, "only the server can collect fluid")
M.onDelete(receiver)

-- The portable pan registers the same intake lifecycle with a circular opening.
dofile("scripts/items/ADS_DrainPan.lua")
local pan = {isAddedToPhysics = true, isServer = true, isClient = true, ["spec_ADS.adsDrainPan"] = {}}
nodes.panRoot = {x = 0, z = 0}
nodes.panIntake = {isCatchArea = true, parent = "panRoot", y = 0.122, z = 0, halfX = 0.242, halfZ = 0.242}
nodes.panSpout = {x = -0.296006, z = 0}
local panSurface = wasteSurface("panSurface")
pan.i3dMappings = {oilCatchArea = "panIntake", streamOutlet = "panSpout", fluidSurface = panSurface}
pan.getFillUnitFillType = receiver.getFillUnitFillType
ADS_OilBarrels = {pallets = {}}
ADS_OilBarrels.register = function(list, object) list[object] = true end
ADS_OilBarrels.unregister = function(list, object) list[object] = nil end
waste, wasteType = 0, FillType.UNKNOWN
ADS_DrainPan.onRegistered(pan)
assert(ADS_OilBarrels.pallets[pan] and ADS_DrainPan.isPan(pan))
local caught, panDrop = M.findStreamReceiver(0.06, 0.6, 0.06, 1)
assert(caught == pan and close(panDrop, 0.478))
assert(M.findStreamReceiver(0.215, 0.6, 0.215, 1) == nil, "corners of the pan's bounding box miss")
assert(M.findStreamReceiver(0.06, 0.1, 0.06, 1) == nil, "the plug must be above the pan")
assert(close(M.getStreamOverflowPosition(pan, 0, 0, 0), -0.296006), "overflow exits at the spout")

pan.getOwnerFarmId = receiver.getOwnerFarmId
pan.getFillUnitSupportsToolTypeAndFillType = receiver.getFillUnitSupportsToolTypeAndFillType
pan.setFillUnitFillType, pan.getFillUnitFillLevel = receiver.setFillUnitFillType, receiver.getFillUnitFillLevel
function pan:getFillUnitFreeCapacity(index)
    assert(index == 1)
    return 18 - waste
end
function pan:addFillUnitFillLevel(farm, index, liters, fillType, tool)
    return receiver.addFillUnitFillLevel(self, farm, index, math.min(liters, 18 - waste), fillType, tool)
end
assert(M.collectStreamServer(pan, "motorOil", 14) == 14 and getMaterial(panSurface) == "brown")
assert(M.getStreamRoom(pan, "coolant") == 4)
assert(M.collectStreamServer(pan, "coolant", 15) == 4 and waste == 18 and wasteType == fluids)
assert(getMaterial(panSurface) == "green", "mixing coolant also recolours the portable pan")
assert(M.collectStreamServer(pan, "motorOil", 1) == 0)
waste = 0
pan:setFillUnitFillType(1, FillType.UNKNOWN)
assert(M.collectStreamServer(pan, "coolant", 5) == 5 and getMaterial(panSurface) == "green",
    "pure coolant is green again after emptying the pan")
ADS_DrainPan.onDelete(pan)
assert(not ADS_OilBarrels.pallets[pan] and M.findStreamReceiver(0, 0.6, 0, 1) == nil)

print("ADS_OilDrainCartTest: PASS")

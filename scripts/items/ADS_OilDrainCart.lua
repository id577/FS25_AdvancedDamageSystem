-- ==========================================================
--                       OIL DRAIN CART
-- ==========================================================
-- Looking at the cart exposes the action to roll it in or retract it.
-- The server owns motion and clearance. Native vehicle sync moves the
-- chassis, while this specialization streams the handle transition.
-- Scripted travel controls the chassis pose only between the start and
-- stop of a slide. At rest the cart uses its normal wheel physics.
-- The intake follows the tray; captured waste oil uses a native fill unit.

ADS_OilDrainCart = ADS_OilDrainCart or {}
local M = ADS_OilDrainCart
local SPEC = "spec_" .. g_currentModName .. ".adsOilDrainCart"
local SAVE_KEY = g_currentModName .. ".adsOilDrainCart"
local IDLE, LOWER, INSERT, RETRACT, RAISE = 0, 1, 2, 3, 4
local POSITION_TOLERANCE = 0.002 -- scene transforms use single precision
local WASTE_OIL_FILL_UNIT = 1
local lookActivatable, lookSystem, clientCarts = {activateText = ""}, nil, {}
local registeredCarts = {}

local function config()
    return ADS_Config.OIL_DRAIN_CART
end

local function getSpec(cart)
    return cart ~= nil and not cart.isDeleted and not cart.isDeleting and cart[SPEC] or nil
end

-- ----------------------------------------------------------
--                       OIL INTAKE
-- ----------------------------------------------------------

function M.findStreamReceiver(x, y, z, maxDrop)
    local receiver, nearest = nil, maxDrop
    for cart in pairs(registeredCarts) do
        local spec = getSpec(cart)
        if spec ~= nil and spec.catchArea ~= nil and cart.isAddedToPhysics then
            local px, py, pz = worldToLocal(spec.catchArea, x, y, z)
            local bx, by, bz = worldToLocal(spec.catchArea, x, y - 1, z)
            if py > 0 and by < py then
                local drop = py / (py - by)
                if drop < nearest and math.abs(px + (bx - px) * drop) <= 1
                    and math.abs(pz + (bz - pz) * drop) <= 1 then
                    receiver, nearest = cart, drop
                end
            end
        end
    end
    return receiver, receiver ~= nil and nearest or 0
end

function M.getStreamOverflowPosition(cart, x, y, z)
    local area = cart[SPEC].catchArea
    local lx, _, lz = worldToLocal(area, x, y, z)
    -- Spill outside the nearest long side, clear of the steel lip.
    return localToWorld(area, lx < 0 and -1.2 or 1.2, 0, math.clamp(lz, -1, 1))
end

function M.collectStreamServer(cart, key, liters)
    if getSpec(cart) == nil or not cart.isServer or ADS_UsedFluids.getStreamForConsumable(key) ~= "oil" then
        return 0
    end
    local fillType = ADS_UsedFluids.getFillTypeIndex("oil")
    if fillType == nil or (cart:getFillUnitFreeCapacity(WASTE_OIL_FILL_UNIT, fillType) or 0) <= 0 then return 0 end
    return cart:addFillUnitFillLevel(cart:getOwnerFarmId(), WASTE_OIL_FILL_UNIT, liters, fillType, ToolType.UNDEFINED, nil)
end

-- ----------------------------------------------------------
--                       CART MOTION
-- ----------------------------------------------------------

local function setCollision(bodies, enabled)
    for _, body in ipairs(bodies) do
        setCollisionFilter(body.node, enabled and body.group or 0, enabled and body.mask or 0)
    end
end

local function setHandle(spec, progress)
    spec.progress = progress
    local angle = spec.foldAngle * progress
    setRotation(spec.handle, angle, 0, 0)
    setRotation(spec.hose, angle, 0, 0)
    local gripZ = spec.gripY * math.sin(angle) + spec.gripZ * math.cos(angle)
    setTranslation(spec.pushStance, 0, 0, gripZ - spec.gripZ)
end

local function rememberPosition(cart, spec)
    local x, _, z = getWorldTranslation(cart.rootNode)
    local _, yaw = getWorldRotation(cart.rootNode)
    spec.parked = {x = x, z = z, yaw = yaw}
end

local function getRetractDistance(cart, spec)
    local parked = spec.parked
    if parked ~= nil and spec.phase == IDLE and spec.distance > 0 then
        local x, _, z = getWorldTranslation(cart.rootNode)
        local _, yaw = getWorldRotation(cart.rootNode)
        if (x - parked.x)^2 + (z - parked.z)^2 > config().REPOSITION_DISTANCE^2
            or math.cos(yaw - parked.yaw) < math.cos(math.rad(config().REPOSITION_ANGLE_DEGREES)) then
            return 0
        end
    end
    return spec.distance
end

local function startRoll(cart, spec)
    local component = cart.components[1]
    local x, y, z = getWorldTranslation(component.node)
    local rx, ry, rz = getWorldRotation(component.node)
    local dx, dy, dz = localDirectionToWorld(component.node, 0, 0, 1)
    spec.roll = {
        x = x, y = y, z = z, rx = rx, ry = ry, rz = rz,
        dx = dx, dy = dy, dz = dz, distance = spec.distance,
        bodyType = getRigidBodyType(component.node),
        isDynamic = component.isDynamic, isKinematic = component.isKinematic
    }
    -- Moving the active dynamic chassis by transform alone lets wheel and
    -- contact simulation pull it back. Keep the actor and wheels in physics.
    setRigidBodyType(component.node, RigidBodyType.KINEMATIC)
    component.isDynamic, component.isKinematic = false, true
end

local function stopRoll(cart, spec)
    local roll = spec.roll
    local component = cart.components[1]
    setRigidBodyType(component.node, roll.bodyType)
    component.isDynamic, component.isKinematic = roll.isDynamic, roll.isKinematic
    if cart.isAddedToPhysics and roll.isDynamic then
        setLinearVelocity(component.node, 0, 0, 0)
    end
    spec.roll = nil
end

local function setPhase(cart, spec, phase)
    spec.phase = phase
    local tilting = phase == LOWER or phase == RAISE
    setCollision(spec.upright, not tilting and not spec.lowered)
    setCollision(spec.folded, not tilting and spec.lowered)
    if phase ~= IDLE then
        cart:raiseActive()
    end
    if cart.isServer then
        if phase == INSERT or phase == RETRACT then
            startRoll(cart, spec)
        elseif spec.roll ~= nil then
            stopRoll(cart, spec)
        end
        if phase == IDLE and spec.lowered then rememberPosition(cart, spec) end
        cart:raiseDirtyFlags(spec.dirtyFlag)
    end
end

-- ----------------------------------------------------------
--                        CLEARANCE
-- ----------------------------------------------------------

local function hitObstacle(query, actor)
    local node = actor
    while node ~= nil and node ~= 0 do
        if node == query.root then
            return true
        end
        local parent = getParent(node)
        if parent == node then break end
        node = parent
    end
    query.blocked = true
    return false
end

local function isClear(cart, boxes, dx, dy, dz)
    local query = {root = cart.rootNode, hitObstacle = hitObstacle, blocked = false}
    local mask = CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING + CollisionFlag.TREE
        + CollisionFlag.VEHICLE + CollisionFlag.VEHICLE_FORK + CollisionFlag.DYNAMIC_OBJECT
        + CollisionFlag.TRAFFIC_VEHICLE + CollisionFlag.PLAYER + CollisionFlag.ANIMAL
    for _, box in ipairs(boxes) do
        local x, y, z = getWorldTranslation(box.node)
        local rx, ry, rz = getWorldRotation(box.node)
        overlapBox(x + dx, y + dy, z + dz, rx, ry, rz, box.x, box.y, box.z,
            "hitObstacle", query, mask, true, true, true, true)
        if query.blocked then return false end
    end
    return true
end

-- ----------------------------------------------------------
--                      REQUESTS AND MOTION
-- ----------------------------------------------------------

local function canUse(cart, player)
    if player == nil or player.isDeleted or player.rootNode == nil or player.rootNode == 0
        or player:getIsInVehicle() or player:getIsHoldingHandTool() or player:getAreHandsHoldingObject()
        or not cart.isAddedToPhysics or cart:getIsControlled() or cart.dynamicMountObject ~= nil
        or cart.tensionMountObject ~= nil then
        return false
    end
    local x, y, z = getWorldTranslation(player.rootNode)
    local dx, dy, dz = worldToLocal(cart.rootNode, x, y, z)
    return dx * dx + dy * dy + dz * dz <= config().USE_DISTANCE ^ 2
        and g_currentMission.accessHandler:canPlayerAccess(cart, player)
end

local function isCarried(cart)
    local players = g_currentMission.playerSystem
    for i = 1, players:getPlayerCount() do
        local hands = players:getPlayerByIndex(i).hands
        if hands ~= nil and hands.spec_hands ~= nil and hands.spec_hands.heldItemNode == cart.rootNode then
            return true
        end
    end
    return false
end

function M.getIsMoving(cart)
    local spec = getSpec(cart)
    return spec ~= nil and spec.phase ~= nil and spec.phase ~= IDLE
end

function M.getIsEntryBlocked(cart)
    local spec = getSpec(cart)
    return spec ~= nil and (spec.lowered == true or M.getIsMoving(cart))
end

function M.blocksHolderAction(activatable, player)
    local holder = activatable ~= nil and activatable.handToolHolder or nil
    local cart = holder ~= nil and holder.parent or nil
    if getSpec(cart) == nil then return false end
    if holder:getHandTool() ~= nil or player == nil then return true end
    local gun = holder:getSpawnedHandTool()
    return gun == nil or player:getHeldHandTool() ~= gun
end

local function hasDockedGun(cart)
    local holders = cart.spec_handToolHolders
    local holder = holders ~= nil and holders.handToolHolders ~= nil and holders.handToolHolders[1] or nil
    return holder ~= nil and holder:getHandTool() ~= nil
end

function M.getLookAction(player)
    if player == nil or not player.isControlled or player.targeter == nil or g_currentMission == nil then return nil end
    -- Use the game's cached aim ray. Resolve compound shapes back to their
    -- vehicle so a hit on a handle or on either end of the tray works.
    local node = player.targeter:getClosestTargetedNodeFromType(PlayerInputComponent)
    local cart
    while node ~= nil and node ~= 0 and entityExists(node) do
        cart = g_currentMission:getNodeObject(node)
        if cart ~= nil then break end
        local parent = getParent(node)
        if parent == node then break end
        node = parent
    end
    local spec = getSpec(cart)
    if spec == nil or not hasDockedGun(cart) or not canUse(cart, player) then return nil end
    if spec.phase ~= IDLE then return cart, "ads_oil_drain_cart_moving" end
    if spec.lowered then return cart, "ads_oil_drain_cart_retract" end
    return cart, "ads_oil_drain_cart_insert"
end

function lookActivatable:getIsActivatable()
    local _, key = M.getLookAction(g_localPlayer)
    if key == nil then return false end
    self.activateText = g_i18n:getText(key)
    return true
end

function lookActivatable:getDistance()
    return 0 -- an aimed-at cart takes priority over proximity-only actions
end

function lookActivatable:run()
    local player = g_localPlayer
    local cart, key = M.getLookAction(player)
    if key == "ads_oil_drain_cart_insert" or key == "ads_oil_drain_cart_retract" then
        M.request(cart, player, key == "ads_oil_drain_cart_retract")
    end
end

function M.request(cart, player, retract)
    if g_server ~= nil then
        M.requestServer(cart, player, retract)
    else
        ADS_OilDrainCartEvent.sendRequest(cart, retract)
    end
end

function M.handleEnterAttempt(cart, player)
    if not M.getIsEntryBlocked(cart) then return false end
    if not M.getIsMoving(cart) then M.request(cart, player, true) end
    return true
end

function M.requestServer(cart, player, retract)
    local spec = getSpec(cart)
    if spec == nil or not cart.isServer or spec.phase ~= IDLE or spec.lowered ~= retract
        or cart:getLastSpeed() > config().MAX_START_SPEED_KMH
        or not canUse(cart, player) or isCarried(cart) then return end
    if not hasDockedGun(cart) then return end
    spec.stepTime = 0
    if retract then
        spec.distance = getRetractDistance(cart, spec)
        setPhase(cart, spec, spec.distance > 0 and RETRACT or RAISE)
    else
        setPhase(cart, spec, LOWER)
    end
end

local function tilt(cart, spec, dt)
    local lowering = spec.phase == LOWER
    local progress = math.clamp(spec.progress + (lowering and dt or -dt) / config().FOLD_MS, 0, 1)
    setHandle(spec, progress)
    if not cart.isServer then return end
    if not isClear(cart, spec.handleProbes, 0, 0, 0) then
        setHandle(spec, spec.lowered and 1 or 0)
        setPhase(cart, spec, IDLE)
    elseif lowering and progress >= 1 then
        spec.lowered = true
        setPhase(cart, spec, INSERT)
    elseif not lowering and progress <= 0 then
        spec.lowered = false
        setPhase(cart, spec, IDLE)
    end
end

local function roll(cart, spec, dt)
    local retract = spec.phase == RETRACT
    local distance = spec.travel * dt / config().TRAVEL_MS
    local nextDistance = math.clamp(spec.distance + (retract and -distance or distance), 0, spec.travel)
    local motion = spec.roll
    local offset = nextDistance - motion.distance
    local targetX = motion.x + motion.dx * offset
    local targetY = motion.y + motion.dy * offset
    local targetZ = motion.z + motion.dz * offset
    local x, y, z = getWorldTranslation(cart.rootNode)
    local dx, dy, dz = targetX - x, targetY - y, targetZ - z
    if not isClear(cart, spec.bodyProbes, dx, dy, dz) or not isClear(cart, spec.handleProbes, dx, dy, dz) then
        setPhase(cart, spec, IDLE)
        return
    end
    cart:setWorldPosition(targetX, targetY, targetZ, motion.rx, motion.ry, motion.rz, 1, false)
    cart:raiseDirtyFlags(cart.vehicleDirtyFlag)
    x, y, z = getWorldTranslation(cart.rootNode)
    if (x - targetX)^2 + (y - targetY)^2 + (z - targetZ)^2 > POSITION_TOLERANCE^2 then
        local actual = (x - motion.x) * motion.dx + (y - motion.y) * motion.dy + (z - motion.z) * motion.dz
        spec.distance = math.clamp(motion.distance + actual, 0, spec.travel)
        setPhase(cart, spec, IDLE)
        return
    end
    spec.distance = nextDistance
    if retract and nextDistance <= 0 then
        setPhase(cart, spec, RAISE)
    elseif not retract and nextDistance >= spec.travel then
        setPhase(cart, spec, IDLE)
    end
end

function M:onUpdate(dt)
    local spec = self[SPEC]
    if spec.phase == IDLE then return end
    if not self.isServer then
        if spec.phase == LOWER or spec.phase == RAISE then tilt(self, spec, dt) end
        self:raiseActive()
        return
    end
    if not self.isAddedToPhysics then
        setHandle(spec, spec.lowered and 1 or 0)
        setPhase(self, spec, IDLE)
        return
    end
    spec.stepTime = spec.stepTime + dt
    local step = config().STEP_MS
    while spec.stepTime >= step and spec.phase ~= IDLE do
        spec.stepTime = spec.stepTime - step
        if spec.phase == LOWER or spec.phase == RAISE then
            tilt(self, spec, step)
        else
            roll(self, spec, step)
        end
    end
    if spec.phase ~= IDLE then self:raiseActive() end
end

-- ----------------------------------------------------------
--                    LIFECYCLE AND STATE
-- ----------------------------------------------------------

local function getChildren(group, collect)
    local nodes = {}
    for i = 0, getNumOfChildren(group) - 1 do
        nodes[#nodes + 1] = collect(getChildAt(group, i))
    end
    return nodes
end

local function collisionBody(node)
    return {node = node, group = getCollisionFilterGroup(node), mask = getCollisionFilterMask(node)}
end

local function clearanceBox(node)
    local x, y, z = getScale(node)
    return {node = node, x = x, y = y, z = z}
end

function M:onLoad(savegame)
    local spec = self[SPEC]
    local function node(name)
        return I3DUtil.indexToObject(self.components, name, self.i3dMappings)
    end
    spec.handle = node("foldHandle")
    spec.hose = node("foldHose")
    spec.pushStance = node("pushStance")
    local _, gripY, gripZ = getTranslation(node("handTargets"))
    spec.gripY, spec.gripZ = gripY, gripZ
    spec.foldAngle = math.rad(-30) -- 15 to 45 degrees rearward of vertical
    spec.upright = getChildren(node("uprightCollision"), collisionBody)
    spec.folded = getChildren(node("foldedCollision"), collisionBody)
    spec.handleProbes = getChildren(node("handleClearance"), clearanceBox)
    spec.bodyProbes = getChildren(node("bodyClearance"), clearanceBox)
    spec.catchArea = node("oilCatchArea")
    local length = self.xmlFile:getValue("vehicle.base.size#length", 1.65)
    spec.travel = length * 0.5
    spec.dirtyFlag = self:getNextDirtyFlag()
    spec.phase, spec.progress, spec.stepTime, spec.distance, spec.lowered = IDLE, 0, 0, 0, false
    if self.isServer and savegame ~= nil and not savegame.resetVehicles then
        local key = savegame.key .. "." .. SAVE_KEY
        spec.lowered = savegame.xmlFile:getValue(key .. "#lowered", false)
        if spec.lowered then
            spec.distance = math.clamp(savegame.xmlFile:getValue(key .. "#distance", 0), 0, spec.travel)
        end
    end
    setHandle(spec, spec.lowered and 1 or 0)
    setCollision(spec.upright, not spec.lowered)
    setCollision(spec.folded, spec.lowered)
end

function M:onRegistered()
    local spec = self[SPEC]
    if spec.catchArea ~= nil and spec.catchArea ~= 0 then registeredCarts[self] = true end
    if self.isServer and spec.lowered then rememberPosition(self, spec) end
    local system = self.isClient and g_currentMission ~= nil and g_currentMission.activatableObjectsSystem or nil
    if system ~= nil then
        if lookSystem ~= system then
            lookSystem, clientCarts = system, {}
        end
        if next(clientCarts) == nil then system:addActivatable(lookActivatable) end
        clientCarts[self] = true
    end
end

function M:onDelete()
    registeredCarts[self] = nil
    if clientCarts[self] == nil then return end
    clientCarts[self] = nil
    if next(clientCarts) == nil then
        lookSystem:removeActivatable(lookActivatable)
        lookSystem = nil
    end
end

function M:saveToXMLFile(xmlFile, key)
    local spec = self[SPEC]
    -- Saves taken mid-fold retain the last settled handle pose and the exact
    -- travel so a reload never repeats the insertion or retraction.
    xmlFile:setValue(key .. "#lowered", spec.lowered)
    xmlFile:setValue(key .. "#distance", getRetractDistance(self, spec))
end

local function writeState(spec, streamId)
    streamWriteBool(streamId, spec.lowered)
    streamWriteUIntN(streamId, spec.phase, 3)
    streamWriteFloat32(streamId, spec.progress)
end

local function readState(cart, streamId)
    local spec = cart[SPEC]
    spec.lowered = streamReadBool(streamId)
    local phase = streamReadUIntN(streamId, 3)
    setHandle(spec, streamReadFloat32(streamId))
    setPhase(cart, spec, phase)
end

function M:onWriteStream(streamId, connection)
    writeState(self[SPEC], streamId)
end

function M:onReadStream(streamId, connection)
    readState(self, streamId)
end

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    local spec = self[SPEC]
    if not connection:getIsServer() and streamWriteBool(streamId, bit32.btest(dirtyMask, spec.dirtyFlag)) then
        writeState(spec, streamId)
    end
end

function M:onReadUpdateStream(streamId, timestamp, connection)
    if connection:getIsServer() and streamReadBool(streamId) then
        readState(self, streamId)
    end
end

function M:getIsEnterable(superFunc)
    -- Keep the lowered cart available for the on-foot interaction so the
    -- enter key can retract it. Actual entry is checked at dispatch.
    return not M.getIsMoving(self) and superFunc(self)
end

function M:getIsEnterableFromMenu(superFunc)
    return not M.getIsEntryBlocked(self) and superFunc(self)
end

function M:getInteractionHelp(superFunc)
    if self.interactionFlag == Vehicle.INTERACTION_FLAG_ENTERABLE and M.getIsEntryBlocked(self) then
        local key = M.getIsMoving(self) and "ads_oil_drain_cart_moving" or "ads_oil_drain_cart_retract"
        return g_i18n:getText(key)
    end
    return superFunc(self)
end

function M:interact(superFunc, player)
    if self.interactionFlag == Vehicle.INTERACTION_FLAG_ENTERABLE and M.handleEnterAttempt(self, player) then
        return
    end
    return superFunc(self, player)
end

function M:getCanBePickedUp(superFunc, player)
    return not M.getIsMoving(self) and superFunc(self, player)
end

function M.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(PushHandTool, specializations)
        and SpecializationUtil.hasSpecialization(FillUnit, specializations)
end

function M.initSpecialization()
    local key = "vehicles.vehicle(?)." .. SAVE_KEY
    Vehicle.xmlSchemaSavegame:register(XMLValueType.BOOL, key .. "#lowered", "Drain cart handle lowered")
    Vehicle.xmlSchemaSavegame:register(XMLValueType.FLOAT, key .. "#distance", "Drain cart insertion distance")
end

function M.registerEventListeners(vehicleType)
    for _, name in ipairs({"onLoad", "onRegistered", "onDelete", "onUpdate", "saveToXMLFile", "onWriteStream", "onReadStream",
        "onWriteUpdateStream", "onReadUpdateStream"}) do
        SpecializationUtil.registerEventListener(vehicleType, name, M)
    end
end

function M.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getIsEnterable", M.getIsEnterable)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getIsEnterableFromMenu", M.getIsEnterableFromMenu)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getInteractionHelp", M.getInteractionHelp)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "interact", M.interact)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getCanBePickedUp", M.getCanBePickedUp)
end

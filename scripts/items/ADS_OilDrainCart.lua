-- ==========================================================
--                       OIL DRAIN CART
-- ==========================================================
-- A short activation takes the gun; holding rolls the cart. While holding
-- the gun, activation returns it to its dock from anywhere on foot.
-- The server owns motion and clearance. Native vehicle sync moves the
-- chassis, while this specialization streams the handle transition.
-- Scripted travel controls the chassis pose only between the start and
-- stop of a slide. At rest the cart uses its normal wheel physics.
-- The cart and portable drain pan share stream interception and FillUnit collection.
-- The tethered gun pumps that fill unit into the aimed purchased waste drum.

ADS_OilDrainCart = ADS_OilDrainCart or {}
local M = ADS_OilDrainCart
local SPEC = "spec_" .. g_currentModName .. ".adsOilDrainCart"
local SAVE_KEY = g_currentModName .. ".adsOilDrainCart"
local IDLE, LOWER, INSERT, RETRACT, RAISE = 0, 1, 2, 3, 4
local POSITION_TOLERANCE = 0.002 -- scene transforms use single precision
local WASTE_FILL_UNIT = 1
local lookActivatable, lookSystem, clientCarts = {activateText = ""}, nil, {}
local streamReceivers = {}

local function config()
    return ADS_Config.OIL_DRAIN_CART
end

local function getSpec(cart)
    return cart ~= nil and not cart.isDeleted and not cart.isDeleting and cart[SPEC] or nil
end

-- ----------------------------------------------------------
--                       FLUID INTAKE
-- ----------------------------------------------------------

--- The cart has a rectangular tray; the round pan overflows through its spout.
function M.registerStreamReceiver(vehicle, area, spout)
    if area == nil or area == 0 then return end
    streamReceivers[vehicle] = {area = area, spout = spout}
end

function M.unregisterStreamReceiver(vehicle)
    streamReceivers[vehicle] = nil
end

function M.findStreamReceiver(x, y, z, maxDrop)
    local receiver, nearest = nil, maxDrop
    for vehicle, intake in pairs(streamReceivers) do
        if vehicle.isAddedToPhysics and not vehicle.isDeleted and not vehicle.isDeleting then
            local px, py, pz = worldToLocal(intake.area, x, y, z)
            local bx, by, bz = worldToLocal(intake.area, x, y - 1, z)
            if py > 0 and by < py then
                local drop = py / (py - by)
                local lx, lz = px + (bx - px) * drop, pz + (bz - pz) * drop
                local hit
                if intake.spout ~= nil and intake.spout ~= 0 then
                    hit = lx * lx + lz * lz <= 1
                else
                    hit = math.abs(lx) <= 1 and math.abs(lz) <= 1
                end
                if drop < nearest and hit then receiver, nearest = vehicle, drop end
            end
        end
    end
    return receiver, receiver ~= nil and nearest or 0
end

function M.getStreamOverflowPosition(vehicle, x, y, z)
    local intake = streamReceivers[vehicle]
    if intake.spout ~= nil and intake.spout ~= 0 then return getWorldTranslation(intake.spout) end
    local lx, _, lz = worldToLocal(intake.area, x, y, z)
    -- Spill outside the nearest long side, clear of the steel lip.
    return localToWorld(intake.area, lx < 0 and -1.2 or 1.2, 0, math.clamp(lz, -1, 1))
end

--- Litres the receiver can still take (client-safe, from the synced fill unit).
function M.getStreamRoom(vehicle, key)
    if streamReceivers[vehicle] == nil then return 0 end
    local stream = ADS_UsedFluids.getStreamForConsumable(key)
    local fillType = stream ~= nil and ADS_UsedFluids.getFillTypeIndex(stream) or nil
    if fillType == nil then return 0 end
    return math.max(vehicle:getFillUnitFreeCapacity(WASTE_FILL_UNIT, fillType) or 0, 0)
end

function M.collectStreamServer(vehicle, key, liters)
    if streamReceivers[vehicle] == nil then return 0 end
    local stream = ADS_UsedFluids.getStreamForConsumable(key)
    return ADS_UsedFluids.addWasteToFillUnitServer(vehicle, WASTE_FILL_UNIT, ADS_UsedFluids.getFillTypeIndex(stream), liters)
end

-- ----------------------------------------------------------
--                         WASTE PUMP
-- ----------------------------------------------------------

function M.getWasteFluid(cart)
    return cart:getFillUnitFillType(WASTE_FILL_UNIT), cart:getFillUnitFillLevel(WASTE_FILL_UNIT),
        cart:getFillUnitCapacity(WASTE_FILL_UNIT)
end

function M.getLocalPourDisplay()
    local player = g_localPlayer
    local gun = player ~= nil and player:getHeldHandTool() or nil
    local spec = gun ~= nil and gun[ADS_OilBarrels.GUN_SPEC] or nil
    if spec == nil or not spec.isPouring or (spec.pourCapacity or 0) <= 0 then return nil end
    local cart = ADS_PushCart.getGunCarrier(gun)
    if getSpec(cart) == nil then return nil end
    local _, liters, capacity = M.getWasteFluid(cart)
    return {sourceKind = "drainCart", sourceLiters = liters, sourceCapacity = capacity,
        consumableKey = spec.pourConsumableKey, level = spec.pourLevel, capacity = spec.pourCapacity}
end

local pumpRay = {}

function pumpRay:hit(actor, x, y, z, distance, nx, ny, nz, subShapeIndex, shape)
    if distance < self.distance then
        self.actor, self.shape, self.distance = actor, shape, distance
        self.x, self.y, self.z = x, y, z
    end
    return true
end

local function getRayPallet(node)
    while node ~= nil and node ~= 0 and entityExists(node) do
        local object = g_currentMission:getNodeObject(node)
        if object ~= nil then return ADS_UsedFluids.isPurchasedPallet(object) and object or nil end
        node = getParent(node)
    end
end

local function findPumpTarget(player)
    if player == nil or player.targeter == nil then return nil end
    local x, y, z, dx, dy, dz = player.targeter:getLastLookRay()
    if x == nil then return nil end
    local mask = CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING + CollisionFlag.TREE + CollisionFlag.VEHICLE
        + CollisionFlag.VEHICLE_FORK + CollisionFlag.DYNAMIC_OBJECT + CollisionFlag.TERRAIN + CollisionFlag.ROAD
    pumpRay.actor, pumpRay.shape, pumpRay.distance = nil, nil, math.huge
    raycastAll(x, y, z, dx, dy, dz, config().PUMP_AIM_DISTANCE, "hit", pumpRay, mask, false, true)
    local pallet = getRayPallet(pumpRay.shape) or getRayPallet(pumpRay.actor)
    if pallet == nil then return nil end
    for index in ipairs(pallet:getFillUnits()) do
        local collider = ADS_BarrelPallet.getWasteDrumCollider(pallet, index)
        if collider ~= nil and collider ~= 0 then
            if collider == pumpRay.shape or collider == pumpRay.actor then return pallet, index end
            -- Some compound hits report only the actor. The two drum
            -- colliders are 0.556 m across and 0.911 m tall.
            local hx, hy, hz = worldToLocal(collider, pumpRay.x, pumpRay.y, pumpRay.z)
            if math.abs(hy) <= 0.46 and hx * hx + hz * hz <= 0.28^2 then return pallet, index end
        end
    end
end

local function getPumpSource(gun, player, pallet, index)
    if player == nil or player.isDeleted or player.rootNode == nil or player.rootNode == 0
        or gun:getCarryingPlayer() ~= player or player:getHeldHandTool() ~= gun or player:getIsInVehicle()
        or (index ~= 1 and index ~= 2) or not ADS_UsedFluids.isPurchasedPallet(pallet)
        or not pallet.isAddedToPhysics then return nil end
    local cart = ADS_PushCart.getGunCarrier(gun)
    if getSpec(cart) == nil or not cart.isAddedToPhysics or M.getIsMoving(cart) then return nil end
    local access = g_currentMission.accessHandler
    if not access:canPlayerAccess(cart, player) or not access:canPlayerAccess(pallet, player) then return nil end
    local collider = ADS_BarrelPallet.getWasteDrumCollider(pallet, index)
    if collider == nil or collider == 0 then return nil end
    local px, py, pz = getWorldTranslation(player.rootNode)
    local x, y, z = getWorldTranslation(collider)
    if (px-x)^2 + (py-y)^2 + (pz-z)^2 > config().PUMP_PLAYER_DISTANCE^2 then return nil end
    local tether = gun.spec_tethered
    local hx, hy, hz = getWorldTranslation(tether.attachedHolder.holderNode)
    if (px-hx)^2 + (py-hy)^2 + (pz-hz)^2 > tether.maximumRange^2 then return nil end
    return cart
end

local function getPumpRoom(pallet, index, fillType)
    return pallet:getFillUnitFreeCapacity(index, fillType) or 0
end

local function updatePumpDisplay(gun, spec, pump, fillType)
    spec.pourConsumableKey = fillType == ADS_UsedFluids.getFillTypeIndex("coolant") and "coolant" or "motorOil"
    spec.pourCapacity = pump.pallet:getFillUnitCapacity(pump.index)
    spec.pourLevel = pump.pallet:getFillUnitFillLevel(pump.index) / spec.pourCapacity
    gun:raiseDirtyFlags(spec.dirtyFlag)
    gun:raiseActive()
end

function M.startPumpServer(gun, player, pallet, index)
    local spec = gun ~= nil and not gun.isDeleted and gun[ADS_OilBarrels.GUN_SPEC] or nil
    if spec == nil or not gun.isServer or spec.isPouring then return false end
    local cart = getPumpSource(gun, player, pallet, index)
    if cart == nil then return false end
    local fillType, liters = M.getWasteFluid(cart)
    if liters <= 0 or getPumpRoom(pallet, index, fillType) <= 0 then return false end
    local pump = {player = player, pallet = pallet, index = index, elapsed = 0,
        expiresAt = g_time + config().PUMP_REQUEST_TIMEOUT_MS}
    spec.wastePump, spec.isPouring = pump, true
    updatePumpDisplay(gun, spec, pump, fillType)
    return true
end

function M.renewPumpServer(gun, player)
    local spec = gun ~= nil and gun[ADS_OilBarrels.GUN_SPEC] or nil
    local pump = spec ~= nil and spec.wastePump or nil
    if pump ~= nil and player == pump.player and g_time < pump.expiresAt then
        pump.expiresAt = g_time + config().PUMP_REQUEST_TIMEOUT_MS
    end
end

function M.stopPumpServer(gun, player)
    local spec = gun[ADS_OilBarrels.GUN_SPEC]
    local pump = spec ~= nil and spec.wastePump or nil
    if pump == nil or (player ~= nil and player ~= pump.player) then return end
    spec.wastePump, spec.isPouring, spec.pourConsumableKey = nil, false, nil
    if not gun.isDeleted then gun:raiseDirtyFlags(spec.dirtyFlag) end
end

function M.updatePumpServer(gun, dt)
    local spec = gun[ADS_OilBarrels.GUN_SPEC]
    local pump = spec.wastePump
    if pump == nil then return end
    if g_time >= pump.expiresAt then M.stopPumpServer(gun); return end
    pump.elapsed = pump.elapsed + dt
    if pump.elapsed < config().PUMP_STEP_MS then return end
    local elapsed = pump.elapsed
    pump.elapsed = 0
    local pallet, index = pump.pallet, pump.index
    local cart = getPumpSource(gun, pump.player, pallet, index)
    if cart == nil then M.stopPumpServer(gun); return end
    local fillType, sourceLiters = M.getWasteFluid(cart)
    local amount = math.min(config().PUMP_LITERS_PER_SECOND * elapsed * 0.001, sourceLiters,
        getPumpRoom(pallet, index, fillType))
    if amount <= 0 then M.stopPumpServer(gun); return end

    -- Withdraw first so a refused source operation cannot create fluid. A
    -- receiving fill unit may still reject or limit the addition (e.g. mass).
    local farmId = cart:getOwnerFarmId()
    local taken = -(cart:addFillUnitFillLevel(farmId, WASTE_FILL_UNIT, -amount, fillType, ToolType.UNDEFINED, nil) or 0)
    local added = ADS_UsedFluids.addWasteToFillUnitServer(pallet, index, fillType, taken)
    if added < taken then
        cart:addFillUnitFillLevel(farmId, WASTE_FILL_UNIT, taken - added, fillType, ToolType.UNDEFINED, nil)
    end
    if added <= 0 or cart:getFillUnitFillLevel(WASTE_FILL_UNIT) <= 0 or getPumpRoom(pallet, index, fillType) <= 0 then
        M.stopPumpServer(gun)
    else
        updatePumpDisplay(gun, spec, pump, fillType)
    end
end

function M.requestPumpStop(gun)
    local spec = gun[ADS_OilBarrels.GUN_SPEC]
    if spec.wastePumpRequest == nil then return end
    spec.wastePumpRequest, spec.pourRequested = nil, false
    if gun.isServer then
        M.stopPumpServer(gun)
    else
        ADS_OilDrainCartPumpEvent.sendRequest(gun, ADS_OilDrainCartPumpEvent.ACTION.STOP)
    end
end

local function updatePumpHint(gun, cart, pallet, index)
    local spec = gun[ADS_OilBarrels.GUN_SPEC]
    local fillType, liters = M.getWasteFluid(cart)
    local action, notice
    if liters <= 0 then
        notice = g_i18n:getText("ads_waste_pump_empty")
    elseif pallet ~= nil and getPumpSource(gun, gun:getCarryingPlayer(), pallet, index) ~= nil then
        if getPumpRoom(pallet, index, fillType) <= 0 then
            notice = g_i18n:getText("ads_waste_pump_full")
        else
            action = string.format(g_i18n:getText("ads_waste_pump_target"), index, pallet:getFillUnitFillLevel(index),
                pallet:getFillUnitCapacity(index))
        end
    end
    spec.actionHintText, spec.actionNoticeText = action, notice
end

function M.requestPumpStart(gun, cart)
    local spec = gun[ADS_OilBarrels.GUN_SPEC]
    if spec.wastePumpRequest ~= nil then return end
    local player = gun:getCarryingPlayer()
    local pallet, index = findPumpTarget(player)
    updatePumpHint(gun, cart, pallet, index)
    if spec.actionHintText == nil then return end
    if gun.isServer and not M.startPumpServer(gun, player, pallet, index) then return end
    spec.wastePumpRequest = {pallet = pallet, index = index, acknowledgeBy = g_time + config().PUMP_REQUEST_TIMEOUT_MS}
    spec.pourRequested = true
    if not gun.isServer then
        ADS_OilDrainCartPumpEvent.sendRequest(gun, ADS_OilDrainCartPumpEvent.ACTION.START, pallet, index)
    end
    gun:raiseActive()
end

function M.updatePumpClient(gun, cart)
    local spec = gun[ADS_OilBarrels.GUN_SPEC]
    if not gun:getIsHeld() or (g_gui ~= nil and g_gui:getIsGuiVisible()) then M.requestPumpStop(gun); return end
    gun:raiseActive()
    if g_time < (spec.wasteAimAt or 0) then return end
    spec.wasteAimAt = g_time + config().PUMP_AIM_INTERVAL_MS
    local player = gun:getCarryingPlayer()
    local pallet, index = findPumpTarget(player)
    updatePumpHint(gun, cart, pallet, index)
    local request = spec.wastePumpRequest
    if request == nil then return end
    if spec.isPouring then request.acknowledged = true end
    if pallet ~= request.pallet or index ~= request.index or spec.actionHintText == nil
        or (not spec.isPouring and (request.acknowledged or g_time >= request.acknowledgeBy)) then
        M.requestPumpStop(gun)
    elseif gun.isServer then
        M.renewPumpServer(gun, player)
    else
        ADS_OilDrainCartPumpEvent.sendRequest(gun, ADS_OilDrainCartPumpEvent.ACTION.RENEW)
    end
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
        or player:getIsInVehicle() or player:getAreHandsHoldingObject()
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

function M.blocksHolderAction(activatable)
    local holder = activatable ~= nil and activatable.handToolHolder or nil
    return holder ~= nil and getSpec(holder.parent) ~= nil
end

local function getGunHolder(cart)
    local holders = cart.spec_handToolHolders
    return holders ~= nil and holders.handToolHolders ~= nil and holders.handToolHolders[1] or nil
end

local function hasDockedGun(cart)
    local holder = getGunHolder(cart)
    return holder ~= nil and holder:getHandTool() ~= nil
end

local function getGunForPickup(cart, player)
    local holder = getGunHolder(cart)
    local gun = holder ~= nil and holder:getSpawnedHandTool() or nil
    if gun ~= nil and holder:getHandTool() == gun and player:getHeldHandTool() == nil
        and player:getCanPickupHandTool(gun) then
        return gun
    end
end

function M.getLookAction(player)
    if player == nil or not player.isControlled or player:getIsInVehicle() or g_currentMission == nil then return nil end
    local held = player:getHeldHandTool()
    local gunCart = held ~= nil and ADS_PushCart ~= nil and ADS_PushCart.getGunCarrier(held) or nil
    if getSpec(gunCart) ~= nil then return gunCart, nil, "ads_oil_drain_cart_return_gun" end
    if player.targeter == nil then return nil end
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
    if spec == nil or not canUse(cart, player) then return nil end
    if spec.phase ~= IDLE then return cart, "ads_oil_drain_cart_moving" end
    if held == nil and hasDockedGun(cart) then
        local moveKey = spec.lowered and "ads_oil_drain_cart_retract" or "ads_oil_drain_cart_insert"
        local gunKey = getGunForPickup(cart, player) ~= nil and "ads_oil_drain_cart_take_gun" or nil
        return cart, moveKey, gunKey
    end
end

function lookActivatable:getIsActivatable()
    local cart, moveKey, gunKey = M.getLookAction(g_localPlayer)
    if cart == nil then return false end
    if moveKey == self.moveKey and gunKey == self.gunKey then return true end
    self.moveKey, self.gunKey = moveKey, gunKey
    local text = moveKey ~= nil and g_i18n:getText(moveKey) or nil
    if moveKey ~= nil and moveKey ~= "ads_oil_drain_cart_moving" then
        text = string.format(g_i18n:getText("ads_oil_drain_cart_hold"), text)
    end
    if gunKey ~= nil then
        local gunText = g_i18n:getText(gunKey)
        text = text ~= nil and (gunText .. " / " .. text) or gunText
    end
    if text ~= self.activateText then
        self.activateText = text
        if self.actionEventId ~= nil then g_inputBinding:setActionEventText(self.actionEventId, text) end
    end
    return true
end

function lookActivatable:getDistance()
    -- Returning the held gun wins even when another tool or case is aimed at.
    return self.gunKey == "ads_oil_drain_cart_return_gun" and -1 or 0
end

local function requestGun(cart, player, returning)
    if g_server ~= nil then
        M.requestGunServer(cart, player, returning)
    else
        ADS_OilDrainCartGunEvent.sendRequest(cart, returning)
    end
end

local function dispatchPress(activatable, player, released)
    local press = activatable.press
    if press == nil then return end
    local cart, moveKey, gunKey = M.getLookAction(player)
    if cart ~= press.cart or moveKey ~= press.moveKey or gunKey ~= press.gunKey then
        activatable.press = nil
        return
    end
    if g_time >= press.holdAt then
        activatable.press = nil
        if moveKey == "ads_oil_drain_cart_insert" or moveKey == "ads_oil_drain_cart_retract" then
            M.request(cart, player, moveKey == "ads_oil_drain_cart_retract")
        end
    elseif released then
        activatable.press = nil
        if gunKey == "ads_oil_drain_cart_take_gun" then requestGun(cart, player, false) end
    end
end

function lookActivatable:onInput(_, value)
    if value <= 0 then
        dispatchPress(self, g_localPlayer, true)
    elseif self.press == nil then
        local cart, moveKey, gunKey = M.getLookAction(g_localPlayer)
        if gunKey == "ads_oil_drain_cart_return_gun" then
            requestGun(cart, g_localPlayer, true)
        elseif cart ~= nil then
            self.press = {cart = cart, moveKey = moveKey, gunKey = gunKey, holdAt = g_time + config().INPUT_HOLD_MS}
        end
    end
end

function lookActivatable:registerCustomInput()
    local _, eventId = g_inputBinding:registerActionEvent(InputAction.ACTIVATE_OBJECT, self, self.onInput,
        true, true, false, true, nil, true)
    self.actionEventId = eventId
    if eventId ~= nil then
        g_inputBinding:setActionEventText(eventId, self.activateText)
        g_inputBinding:setActionEventTextPriority(eventId, GS_PRIO_VERY_HIGH)
        g_inputBinding:setActionEventTextVisibility(eventId, true)
    end
end

function lookActivatable:removeCustomInput()
    g_inputBinding:removeActionEventsByTarget(self)
    self.actionEventId, self.press = nil, nil
end

function M.updateLookInput(player)
    dispatchPress(lookActivatable, player, false)
end

function M.requestGunServer(cart, player, returning, connection)
    local spec = getSpec(cart)
    if spec == nil or not cart.isServer or player == nil or player.isDeleted then return end
    if returning then
        local holder = getGunHolder(cart)
        local gun = holder ~= nil and holder:getSpawnedHandTool() or nil
        -- Returning releases the gun already owned by this player. It must
        -- work outside pickup range and regardless of the cart's position.
        if gun ~= nil and gun:getCarryingPlayer() == player and holder:getCanPickupHandTool(gun) then
            gun:setHolder(holder)
        end
        return
    end
    if spec.phase ~= IDLE or not canUse(cart, player)
        or cart:getLastSpeed() > config().MAX_START_SPEED_KMH or isCarried(cart) then return end
    local gun = getGunForPickup(cart, player)
    if gun == nil then return end
    gun:setHolder(player)
    if gun:getCarryingPlayer() == player then
        if player == g_localPlayer then
            player:setCurrentHandTool(gun)
        elseif connection ~= nil then
            ADS_OilDrainCartGunEvent.sendEquip(connection, gun)
        end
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
        or not canUse(cart, player) or player:getIsHoldingHandTool() or isCarried(cart) then return end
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
    M.registerStreamReceiver(self, spec.catchArea)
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
    M.unregisterStreamReceiver(self)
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

-- ==========================================================
--                       OIL DRAIN CART
-- ==========================================================
-- A short activation takes the gun; holding rolls the cart. While holding
-- the gun, activation returns it to its dock from anywhere on foot.
-- World points at the moving handle and gun dock use the same requests.
-- The server owns motion and clearance. Native vehicle sync moves the
-- chassis, while this specialization streams the handle transition.
-- Scripted travel controls the chassis pose only between the start and
-- stop of a slide. At rest the cart uses its normal wheel physics.
-- The cart and portable drain pan share stream interception and FillUnit collection.
-- The tethered gun pumps that fill unit into the aimed empty or waste drum; a
-- drain pan held in a firm grip (ADS_DrainPanHandTool) is poured into a drum
-- through the same transfer, rules and request protocol (WASTE TRANSFER).
-- Each remote press has an owner-scoped ID. Only its direct reply can
-- acknowledge or finish it. Pour snapshots remain presentation state.
-- Those tools can deliver to a WO-8 filler. The WO-8 wand draws from the
-- aimed container through the same timed request, with its own grid load.
-- The OD-65 tank and battery are independent factory options. Both tank sizes
-- use one native fill unit. Its animation hides the first 25 L below the tray
-- on the extended cart. The tank fits inside the stock slide clearance box.
-- Standard OD-65 pumps use the mains. With the optional AGM pack the cord
-- supplies only its charger. The server caps each step at the reserve and
-- debits only accepted litres. Collection, rolling without a cord, external
-- suction and gravity pouring never draw from this pack.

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

--- Visual colour and pour sound key for the two waste categories.
function M.getWasteVisualKey(fillType)
    return fillType ~= nil and fillType == ADS_UsedFluids.getFillTypeIndex("coolant") and "coolant" or "motorOil"
end

local function findWasteSurface(node)
    local reference = getChild(node, "wasteCoolantMaterial")
    if reference ~= nil and reference ~= 0 then return node, reference end
    -- The cart's plane loads through an I3D reference under the fill animation.
    for i = 0, getNumOfChildren(node) - 1 do
        local surface, material = findWasteSurface(getChildAt(node, i))
        if surface ~= nil then return surface, material end
    end
end

--- The cart has a rectangular tray; the round pan overflows through its spout.
function M.registerStreamReceiver(vehicle, area, spout, surface)
    if area == nil or area == 0 then return end
    local intake = {area = area, spout = spout, surface = surface}
    streamReceivers[vehicle] = intake
    if vehicle.isClient and surface ~= nil and surface ~= 0 then
        local target, reference = findWasteSurface(surface)
        if target ~= nil then
            intake.materialNode = target
            intake.oilMaterial = getMaterial(target, 0)
            intake.coolantMaterial = getMaterial(reference, 0)
            M.onChangedFillType(vehicle, WASTE_FILL_UNIT, vehicle:getFillUnitFillType(WASTE_FILL_UNIT))
        end
    end
end

function M:onChangedFillType(fillUnitIndex, fillType)
    if fillUnitIndex ~= WASTE_FILL_UNIT then return end
    local intake = streamReceivers[self]
    if intake == nil or intake.materialNode == nil then return end
    local material = M.getWasteVisualKey(fillType) == "coolant" and intake.coolantMaterial or intake.oilMaterial
    setMaterial(intake.materialNode, material, 0)
end

function M.unregisterStreamReceiver(vehicle)
    streamReceivers[vehicle] = nil
end

local function intersectStreamPlane(node, x, y, z)
    local px, py, pz = worldToLocal(node, x, y, z)
    local bx, by, bz = worldToLocal(node, x, y - 1, z)
    if py <= 0 or by >= py then return nil end
    local drop = py / (py - by)
    return drop, px + (bx - px) * drop, pz + (bz - pz) * drop
end

function M.findStreamReceiver(x, y, z, maxDrop)
    local receiver, nearest = nil, maxDrop
    for vehicle, intake in pairs(streamReceivers) do
        if vehicle.isAddedToPhysics and not vehicle.isDeleted and not vehicle.isDeleting then
            local drop, lx, lz = intersectStreamPlane(intake.area, x, y, z)
            if drop ~= nil then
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

--- Visual impact on the animated fluid surface, which starts at the pan's bottom.
function M.getStreamSurfaceY(vehicle, x, y, z)
    local intake = streamReceivers[vehicle]
    if intake == nil or intake.spout == nil or intake.spout == 0 or not vehicle.isAddedToPhysics then return nil end
    local surface = intake.surface
    if surface == nil or surface == 0 then return nil end
    local drop = intersectStreamPlane(surface, x, y, z)
    return drop ~= nil and y - drop or nil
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

function M.collectStreamServer(vehicle, key, liters, drumIndex)
    if drumIndex == nil and streamReceivers[vehicle] == nil then return 0 end
    if drumIndex ~= nil and not ADS_UsedFluids.isPurchasedPallet(vehicle) then return 0 end
    local stream = ADS_UsedFluids.getStreamForConsumable(key)
    return ADS_UsedFluids.addWasteToFillUnitServer(vehicle, drumIndex or WASTE_FILL_UNIT, ADS_UsedFluids.getFillTypeIndex(stream), liters)
end

-- ----------------------------------------------------------
--                       WASTE TRANSFER
-- ----------------------------------------------------------

-- The cart gun, held pan and mobile station hoses share the timed pump
-- request and display. The station can also draw from a drain container.
local function getPumpSpec(tool)
    if tool == nil or tool.isDeleted then return nil end
    return tool[ADS_OilBarrels.GUN_SPEC]
        or (ADS_DrainPanHandTool ~= nil and ADS_DrainPanHandTool.getSpec(tool) or nil)
end

local function isPanTool(tool)
    return ADS_DrainPanHandTool ~= nil and ADS_DrainPanHandTool.getSpec(tool) ~= nil
end

function M.getWasteFluid(container, index)
    index = index or WASTE_FILL_UNIT
    return container:getFillUnitFillType(index), container:getFillUnitFillLevel(index),
        container:getFillUnitCapacity(index)
end

local function isDrainPan(container)
    return ADS_DrainPan ~= nil and ADS_DrainPan.isPan(container)
end

local function isDrainContainer(container)
    return getSpec(container) ~= nil or isDrainPan(container)
end

local function getSkidWasteSupply(tool)
    if ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.getWasteToolSupply ~= nil then
        return ADS_FieldServiceSkid.getWasteToolSupply(tool)
    end
end

local function getGeneratorSupply(tool)
    if ADS_WasteOilRefill ~= nil then return ADS_WasteOilRefill.getWandSupply(tool) end
end

function M.getPumpActionKey(tool)
    local spec = getPumpSpec(tool)
    if spec ~= nil and spec.wasteTargetGenerator and not spec.wasteTargetTaking then return "ads_wo8_refill_action" end
    local key = spec ~= nil and spec.wasteTargetTaking and "ads_skid_waste_suction" or "ads_waste_pump_action"
    return spec ~= nil and spec.wasteTargetStream ~= nil and key .. "_" .. spec.wasteTargetStream or key
end

function M.getLocalPourDisplay()
    local player = g_localPlayer
    local tool = player ~= nil and player:getHeldHandTool() or nil
    local spec = getPumpSpec(tool)
    if spec == nil or not spec.isPouring or (spec.pourCapacity or 0) <= 0 then return nil end
    local source, kind, sourceIndex
    if spec.isWastePickup then
        -- A previous suction snapshot can arrive while the new press is
        -- discharging into a WO-8 filler, which has no vehicle fill units.
        local request = spec.wastePumpRequest
        if request == nil or request.taking ~= (spec.wasteTaking == true) then return nil end
        if spec.wasteTaking then
            source = request.pallet
            kind = isDrainPan(source) and "drainPan" or "drainCart"
            if getGeneratorSupply(tool) ~= nil then
                sourceIndex = ADS_UsedFluids.isPurchasedPallet(source) and request.index or WASTE_FILL_UNIT
                if ADS_Canisters.isWasteCanister(source) then
                    kind = "canister"
                elseif not isDrainContainer(source) then
                    kind = "dispenser"
                end
            end
        else
            local station, _, tank = getSkidWasteSupply(tool)
            source, sourceIndex, kind = station, tank, "skidWaste"
        end
    elseif isPanTool(tool) then
        source, kind = ADS_DrainPanHandTool.getPan(tool), "drainPan"
    else
        source, kind = ADS_PushCart.getGunCarrier(tool), "drainCart"
        if getSpec(source) == nil then return nil end
    end
    if source == nil or source.isDeleted then return nil end
    local _, liters, capacity = M.getWasteFluid(source, sourceIndex)
    return {sourceKind = kind, sourceLiters = liters, sourceCapacity = capacity,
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

local function getRayTarget(node, allowSuction, generatorSuction)
    while node ~= nil and node ~= 0 and entityExists(node) do
        local object = g_currentMission:getNodeObject(node)
        if object ~= nil then
            if ADS_UsedFluids.isPurchasedPallet(object) or (allowSuction and isDrainContainer(object))
                or (generatorSuction and ADS_UsedFluids.isPallet(object)) then
                return object
            end
            return nil
        end
        node = getParent(node)
    end
end

--- Client: the aimed drum or, for a station hose, the aimed drain container.
function M.findWasteDrumTarget(player, allowSuction, generatorSuction)
    if player == nil or player.targeter == nil then return nil end
    local x, y, z, dx, dy, dz = player.targeter:getLastLookRay()
    if x == nil then return nil end
    local mask = CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING + CollisionFlag.TREE + CollisionFlag.VEHICLE
        + CollisionFlag.VEHICLE_FORK + CollisionFlag.DYNAMIC_OBJECT + CollisionFlag.TERRAIN + CollisionFlag.ROAD
    pumpRay.actor, pumpRay.shape, pumpRay.distance = nil, nil, math.huge
    raycastAll(x, y, z, dx, dy, dz, config().PUMP_AIM_DISTANCE, "hit", pumpRay, mask, false, true)
    local pallet = getRayTarget(pumpRay.shape, allowSuction, generatorSuction)
        or getRayTarget(pumpRay.actor, allowSuction, generatorSuction)
    if pallet == nil then return nil end
    if allowSuction and isDrainContainer(pallet) then return pallet, WASTE_FILL_UNIT end
    if generatorSuction and ADS_Canisters.isWasteCanister(pallet) then return pallet, WASTE_FILL_UNIT end
    if generatorSuction and ADS_UsedFluids.getPalletStream(pallet) ~= nil then
        return M.getWasteDrumAt(pumpRay.actor, pumpRay.shape, pumpRay.x, pumpRay.y, pumpRay.z, true)
    end
    return M.getWasteDrumAt(pumpRay.actor, pumpRay.shape, pumpRay.x, pumpRay.y, pumpRay.z)
end

--- Drum under a ray hit (actor and shape as reported by raycastAll). Some
--- compound hits report only the actor. The two drum colliders are 0.556 m across
--- and 0.911 m tall.
function M.getWasteDrumAt(actor, shape, x, y, z, automatic)
    local pallet = getRayTarget(shape, false, automatic) or getRayTarget(actor, false, automatic)
    if pallet == nil then return nil end
    local count = automatic and ADS_BarrelPallet.getBarrelCount(pallet) or #pallet:getFillUnits()
    for index = 1, count do
        local collider = ADS_BarrelPallet.getWasteDrumCollider(pallet, index, automatic)
        if collider ~= nil and collider ~= 0 then
            local px, py, pz = worldToLocal(collider, x, y, z)
            if collider == shape or collider == actor or (math.abs(py) <= 0.46 and px * px + pz * pz <= 0.28^2) then
                return pallet, index
            end
        end
    end
end

local function findPumpTarget(gun, player, spec)
    if getGeneratorSupply(gun) ~= nil then return M.findWasteDrumTarget(player, true, true) end
    if ADS_WasteOilRefill ~= nil then
        local station, slot = ADS_WasteOilRefill.findFillerTarget(player)
        if station ~= nil then return station, slot end
    end
    return M.findWasteDrumTarget(player, spec.isWastePickup)
end

--- Gravity intake for a vehicle's drain hose. Resolve the individual
--- drum collider, so oil-only drums and mixed waste use the same fill rules.
function M.findWasteStreamReceiver(x, y, z, maxDrop, player)
    pumpRay.actor, pumpRay.shape, pumpRay.distance = nil, nil, math.huge
    local mask = CollisionFlag.VEHICLE + CollisionFlag.DYNAMIC_OBJECT + CollisionFlag.STATIC_OBJECT
        + CollisionFlag.TERRAIN + CollisionFlag.ROAD + CollisionFlag.BUILDING
    raycastAll(x, y, z, 0, -1, 0, maxDrop, "hit", pumpRay, mask, false, true)
    local pallet, index = M.getWasteDrumAt(pumpRay.actor, pumpRay.shape, pumpRay.x, pumpRay.y, pumpRay.z)
    if pallet == nil or (player ~= nil and not g_currentMission.accessHandler:canPlayerAccess(pallet, player)) then return nil end
    return pallet, pumpRay.distance, index
end

local function withinHoseRange(gun, x, y, z)
    local tether = gun.spec_tethered
    local holder = tether ~= nil and tether.attachedHolder or nil
    local anchor = holder ~= nil and holder.holderNode or nil
    if anchor == nil or anchor == 0 then return false end
    local hx, hy, hz = getWorldTranslation(anchor)
    return (x-hx)^2 + (y-hy)^2 + (z-hz)^2 <= tether.maximumRange^2
end

local function getGeneratorSuction(gun, generator, player, vessel, index, px, py, pz)
    local allowed, reason = ADS_WasteOilRefill.canUseWand(generator, player)
    if not allowed then return nil, reason end
    if ADS_Canisters.getHeldByPlayer(vessel) ~= nil then return nil, "ads_waste_pump_busy" end
    local unit, node = WASTE_FILL_UNIT, nil
    if ADS_UsedFluids.isPurchasedPallet(vessel) then
        if index == nil or ADS_BarrelPallet.hasPump(vessel, index) then return nil end
        unit = index
        node = ADS_BarrelPallet.getWasteDrumCollider(vessel, index)
    elseif ADS_UsedFluids.getPalletStream(vessel) ~= nil then
        if index == nil then return nil end
        node = ADS_BarrelPallet.getWasteDrumCollider(vessel, index, true)
    elseif index == WASTE_FILL_UNIT and (isDrainContainer(vessel) or ADS_Canisters.isWasteCanister(vessel)) then
        if ADS_Canisters.isParked(vessel) then return nil end
        node = vessel.rootNode
    end
    if node == nil or node == 0 then return nil end
    local x, y, z = getWorldTranslation(node)
    if (px - x)^2 + (py - y)^2 + (pz - z)^2 > config().PUMP_PLAYER_DISTANCE^2
        or not withinHoseRange(gun, px, py, pz) or not withinHoseRange(gun, x, y, z)
        or not ADS_WallMount.canSeeControl(vessel, player, node) then return nil, "ads_waste_pump_outOfReach" end
    return vessel, unit, generator, 1, true, true
end

--- Server and owner: resolve both endpoints from the held tool and aimed vehicle.
local function getPumpTransfer(gun, player, pallet, index)
    if player == nil or player.isDeleted or player.rootNode == nil or player.rootNode == 0
        or gun:getCarryingPlayer() ~= player or player:getHeldHandTool() ~= gun or player:getIsInVehicle()
        or pallet == nil or pallet.isDeleted or pallet.isDeleting or pallet.markedForDeletion then return nil end
    local refill = ADS_WasteOilRefill
    local receivingGenerator = refill ~= nil and refill.isFiller(pallet, index)
    if not receivingGenerator and not pallet.isAddedToPhysics then return nil end
    local access = g_currentMission.accessHandler
    if not access:canPlayerAccess(pallet, player) then return nil, "ads_waste_pump_accessDenied" end
    local px, py, pz = getWorldTranslation(player.rootNode)
    local generator = getGeneratorSupply(gun)
    if generator ~= nil then
        if getSpec(pallet) ~= nil and M.getIsMoving(pallet) then return nil end
        if pallet.getLastSpeed ~= nil and pallet:getLastSpeed() > config().MAX_START_SPEED_KMH then return nil end
        return getGeneratorSuction(gun, generator, player, pallet, index, px, py, pz)
    end

    local station, _, tank = getSkidWasteSupply(gun)
    if station ~= nil and tank == nil then return nil end
    local taking = not receivingGenerator and station ~= nil and index == WASTE_FILL_UNIT and isDrainContainer(pallet)
    local node
    if receivingGenerator then
        local allowed, reason = refill.canReachFiller(pallet, player)
        if not allowed then return nil, reason end
        node = ADS_WasteOilGenerator.getState(pallet).fillingNode
    elseif taking then
        if getSpec(pallet) ~= nil and M.getIsMoving(pallet) then return nil end
        node = pallet.rootNode
    elseif index ~= nil and ADS_UsedFluids.isPurchasedPallet(pallet) then
        node = ADS_BarrelPallet.getWasteDrumCollider(pallet, index)
    end
    if node == nil or node == 0 then return nil end
    local x, y, z = getWorldTranslation(node)
    if not receivingGenerator and (px-x)^2 + (py-y)^2 + (pz-z)^2 > config().PUMP_PLAYER_DISTANCE^2 then
        return nil, "ads_waste_pump_outOfReach"
    end

    if station ~= nil then
        if not ADS_FieldServiceSkid.canUseToolSupply(gun, player) then
            if not access:canPlayerAccess(station, player) then return nil, "ads_waste_pump_accessDenied" end
            return nil
        end
        if not withinHoseRange(gun, px, py, pz) or not withinHoseRange(gun, x, y, z) then
            return nil, "ads_waste_pump_outOfReach"
        end
        if taking then return pallet, WASTE_FILL_UNIT, station, tank, true end
        return station, tank, pallet, index, false, receivingGenerator
    end
    if isPanTool(gun) then
        local pan = ADS_DrainPanHandTool.getPan(gun)
        if pan == nil or pan.isDeleted or not ADS_Canisters.isParked(pan) then return nil end
        if not access:canPlayerAccess(pan, player) then return nil, "ads_waste_pump_accessDenied" end
        return pan, WASTE_FILL_UNIT, pallet, index, false, receivingGenerator
    end
    local cart = ADS_PushCart.getGunCarrier(gun)
    if getSpec(cart) == nil or not cart.isAddedToPhysics or M.getIsMoving(cart) then return nil end
    if not access:canPlayerAccess(cart, player) then return nil, "ads_waste_pump_accessDenied" end
    if not withinHoseRange(gun, px, py, pz) or (receivingGenerator and not withinHoseRange(gun, x, y, z)) then
        return nil, "ads_waste_pump_outOfReach"
    end
    return cart, WASTE_FILL_UNIT, pallet, index, false, receivingGenerator
end

-- The cart's gun is the only tool here that its carrier's own pump feeds.
local function pumpPower(gun, source, settle)
    if ADS_MainsCord == nil or source ~= ADS_PushCart.getGunCarrier(gun) then return end
    local spec = getSpec(source)
    if spec and spec.chargeAh ~= nil then
        if not ADS_MainsCord.isPowerRequired() then return end
        -- At fast-forward a pump step can earn enough charge to avoid a
        -- false cutoff before the next cord tick. Supplying the timestamp
        -- preserves the generator's normal fuel sampling interval.
        if settle and spec.hasChargeSupply then
            ADS_MainsCord.flushCharge(source, ADS_RoomProbe and ADS_RoomProbe.gameTimeMs())
        end
        if spec.restartBlocked then
            return spec.charging and "ads_drainCart_batteryRecovering" or "ads_drainCart_batteryEmpty"
        end
        return nil, spec
    end
    if not ADS_MainsCord.getIsPowered(source) then return "ads_pump_noPower" end
end

-- Pouring from the lifted pan is slower than the cart's pump.
local function getPumpRate(tool)
    return isPanTool(tool) and config().PAN_POUR_LITERS_PER_SECOND or config().PUMP_LITERS_PER_SECOND
end

-- A drum can also hold a fresh service fluid: no waste on top of it.
local function holdsFreshFluid(target, index)
    local contents = ADS_BarrelPallet ~= nil and ADS_BarrelPallet.getDrums ~= nil
        and ADS_BarrelPallet.getDrumFillType(target, index) or nil
    return contents ~= nil and contents ~= ADS_UsedFluids.getFillTypeIndex("oil")
        and contents ~= ADS_UsedFluids.getFillTypeIndex("coolant")
end

local function getPumpRoom(pallet, index, fillType)
    if ADS_WasteOilRefill ~= nil and ADS_WasteOilRefill.isFiller(pallet, index) then
        return (ADS_WasteOilRefill.getRoom(pallet, fillType))
    end
    if holdsFreshFluid(pallet, index) then return 0 end
    return pallet:getFillUnitFreeCapacity(index, fillType) or 0
end

local function isSourceReserved(source, index, tool)
    return ADS_UsedFluids.isSourceReserved ~= nil and ADS_UsedFluids.isSourceReserved(source, index, tool)
end

local function getPumpTargetLevel(target, index, generator)
    if generator then return ADS_WasteOilRefill.getLiters(target), ADS_WasteOilRefill.getCapacity() end
    return target:getFillUnitFillLevel(index), target:getFillUnitCapacity(index)
end

local function updatePumpDisplay(gun, spec, target, index, fillType)
    spec.pourConsumableKey = M.getWasteVisualKey(fillType)
    local level, capacity = getPumpTargetLevel(target, index, spec.wastePump.generator)
    spec.pourCapacity, spec.pourLevel = capacity, level / capacity
    gun:raiseDirtyFlags(spec.dirtyFlag)
    gun:raiseActive()
end

-- The local hint and the server's admission check use the same priorities.
-- Only the server may settle pending charging time.
local function getPumpBlock(gun, source, sourceIndex, target, targetIndex, taking, generator, settle)
    if isSourceReserved(source, sourceIndex, gun) then return "ads_waste_pump_busy" end
    local powerNotice = pumpPower(gun, source, settle)
    local fillType, liters = M.getWasteFluid(source, sourceIndex)
    if liters <= 0 then
        return getSpec(source) ~= nil and "ads_waste_pump_empty" or "ads_skid_waste_source_empty"
    end
    local reason
    if generator and not ADS_WasteOilRefill.isOil(fillType) then
        reason = "ads_wo8_refill_oil_only"
    elseif generator and ADS_WasteOilRefill.isTransferBusy(target, gun) then
        reason = "ads_wo8_refill_busy"
    elseif powerNotice then
        reason = powerNotice
    elseif not generator and holdsFreshFluid(target, targetIndex) then
        reason = "ads_waste_drum_fresh_fluid"
    elseif getPumpRoom(target, targetIndex, fillType) <= 0 then
        reason = (taking or generator) and "ads_skid_waste_tank_full" or "ads_waste_pump_full"
    end
    return reason, fillType
end

function M.startPumpServer(gun, player, pallet, index, connection, requestId)
    local spec = getPumpSpec(gun)
    if spec == nil or not gun.isServer then return false, "ads_waste_pump_unavailable" end
    if spec.isPouring then return false, "ads_waste_pump_busy" end
    local source, sourceIndex, target, targetIndex, taking, generator = getPumpTransfer(gun, player, pallet, index)
    if source == nil then return false, sourceIndex or "ads_waste_pump_unavailable" end
    local reason, fillType = getPumpBlock(gun, source, sourceIndex, target, targetIndex, taking, generator, true)
    if reason then return false, reason end
    if generator and not ADS_WasteOilRefill.begin(target, gun, source, sourceIndex, taking) then
        return false, "ads_wo8_refill_busy"
    end
    local pump = {player = player, pallet = pallet, index = index, elapsed = 0,
        connection = connection, requestId = requestId,
        expiresAt = g_time + config().PUMP_REQUEST_TIMEOUT_MS, generator = generator}
    spec.wastePump, spec.isPouring, spec.wasteTaking = pump, true, taking
    if ADS_Electricity then ADS_Electricity.toolChanged(gun) end
    updatePumpDisplay(gun, spec, target, targetIndex, fillType)
    return true
end

function M.renewPumpServer(gun, player)
    local spec = getPumpSpec(gun)
    local pump = spec ~= nil and spec.wastePump or nil
    if pump ~= nil and player == pump.player and g_time < pump.expiresAt then
        pump.expiresAt = g_time + config().PUMP_REQUEST_TIMEOUT_MS
        if ADS_Electricity then ADS_Electricity.toolChanged(gun) end
    end
end

local function stillConnected(pump)
    local players = g_currentMission and g_currentMission.connectionsToPlayer
    return players ~= nil and players[pump.connection] == pump.player and not pump.player.isDeleted
end

local function clearPumpRequest(spec)
    spec.wastePumpRequest, spec.pourRequested = nil, false
end

function M.stopPumpServer(gun, player, released)
    local spec = getPumpSpec(gun)
    local pump = spec ~= nil and spec.wastePump or nil
    if pump == nil or (player ~= nil and player ~= pump.player) then return end
    spec.wastePump, spec.isPouring, spec.pourConsumableKey, spec.wasteTaking = nil, false, nil, nil
    if pump.generator then ADS_WasteOilRefill.finish(gun) end
    if ADS_Electricity then ADS_Electricity.toolChanged(gun) end
    if not gun.isDeleted then gun:raiseDirtyFlags(spec.dirtyFlag) end
    if pump.connection == nil then
        clearPumpRequest(spec)
    elseif not released and not gun.isDeleting and stillConnected(pump) then
        ADS_OilDrainCartPumpEvent.sendReply(pump.connection, gun, pump.requestId, false)
    end
end

-- Keep the latest press per connection on this tool, including releases that
-- arrived before START. New presses supersede only the same owner's transfer.
function M.handlePumpRequest(gun, player, connection, action, requestId, pallet, index)
    local spec = getPumpSpec(gun)
    if spec == nil or not gun.isServer then return end
    local net = ADS_OilDrainCartPumpEvent
    local pump = spec.wastePump
    local owns = pump ~= nil and pump.player == player and pump.connection == connection
    if action == net.ACTION.RENEW then
        if owns and pump.requestId == requestId then M.renewPumpServer(gun, player) end
        return
    end
    if action == net.ACTION.STOP and owns and pump.requestId == requestId then
        M.stopPumpServer(gun, player, true)
        return
    end
    if gun:getCarryingPlayer() ~= player or player.isDeleted or player:getHeldHandTool() ~= gun then
        if action == net.ACTION.START then net.sendReply(connection, gun, requestId, false, "ads_waste_pump_accessDenied") end
        return
    end
    if spec.wastePressIds == nil then spec.wastePressIds = setmetatable({}, {__mode = "k"}) end
    local last = spec.wastePressIds[connection]
    if last ~= nil then
        local delta = (requestId - last) % net.REQUEST_MODULUS
        if delta == 0 or delta >= net.REQUEST_MODULUS / 2 then return end
    end
    spec.wastePressIds[connection] = requestId
    if owns then M.stopPumpServer(gun, player, true) end
    if action == net.ACTION.START then
        local started, reason = M.startPumpServer(gun, player, pallet, index, connection, requestId)
        net.sendReply(connection, gun, requestId, started, reason)
    end
end

function M.updatePumpServer(gun, dt)
    local spec = getPumpSpec(gun)
    local pump = spec ~= nil and spec.wastePump or nil
    if pump == nil then return end
    if g_time >= pump.expiresAt or (pump.connection ~= nil and not stillConnected(pump)) then
        M.stopPumpServer(gun)
        return
    end
    pump.elapsed = pump.elapsed + dt
    if pump.elapsed < config().PUMP_STEP_MS then return end
    local elapsed = pump.elapsed
    pump.elapsed = 0
    local source, sourceIndex, target, targetIndex = getPumpTransfer(gun, pump.player, pump.pallet, pump.index)
    if source == nil or isSourceReserved(source, sourceIndex, gun) then
        M.stopPumpServer(gun)
        return
    end
    local blocked, battery = pumpPower(gun, source, true)
    if blocked then
        M.stopPumpServer(gun)
        return
    end
    local fillType, sourceLiters = M.getWasteFluid(source, sourceIndex)
    local amount = math.min(getPumpRate(gun) * elapsed * 0.001, sourceLiters, getPumpRoom(target, targetIndex, fillType))
    local ahPerLiter
    if battery then
        local cfg = ADS_Config.ELECTRICAL.DRAIN_CART_BATTERY
        amount, ahPerLiter = ADS_PumpBattery.limitVolume(battery, cfg, amount,
            cfg.INPUT_W / (cfg.VOLTAGE_V * cfg.NOMINAL_LPM * 60))
    end
    if amount <= 0 then
        M.stopPumpServer(gun)
        return
    end

    -- Withdraw first so a refused source operation cannot create fluid. A
    -- receiving fill unit may still reject or limit the addition (e.g. mass).
    local added
    if pump.generator then
        added = ADS_WasteOilRefill.transfer(target, source, sourceIndex, fillType, amount, gun)
    else
        local farmId = source:getOwnerFarmId()
        local taken = -(source:addFillUnitFillLevel(farmId, sourceIndex, -amount, fillType, ToolType.UNDEFINED, nil) or 0)
        added = ADS_UsedFluids.addWasteToFillUnitServer(target, targetIndex, fillType, taken)
        if added < taken then
            source:addFillUnitFillLevel(farmId, sourceIndex, taken - added, fillType, ToolType.UNDEFINED, nil)
        end
    end
    local depleted = battery and ADS_PumpBattery.debit(source, added, ahPerLiter)
    if depleted or added <= 0 or source:getFillUnitFillLevel(sourceIndex) <= 0 or getPumpRoom(target, targetIndex, fillType) <= 0 then
        M.stopPumpServer(gun)
    else
        updatePumpDisplay(gun, spec, target, targetIndex, fillType)
    end
end

local function showPumpRefusal(spec, reason)
    if reason == nil or ADS_Utils.isHeadlessServer() then return end
    local message = g_i18n:getText(reason)
    if message ~= spec.actionNoticeText then g_currentMission:showBlinkingWarning(message, 2000) end
end

function M.receivePumpReply(gun, requestId, started, reason)
    local spec = getPumpSpec(gun)
    local request = spec and spec.wastePumpRequest
    if request == nil or request.requestId ~= requestId then return end
    if started then
        request.acknowledged = true
    else
        clearPumpRequest(spec)
        showPumpRefusal(spec, reason)
    end
end

function M.requestPumpStop(gun)
    local spec = getPumpSpec(gun)
    local request = spec and spec.wastePumpRequest
    if request == nil then return end
    clearPumpRequest(spec)
    if gun.isServer then
        M.stopPumpServer(gun)
    else
        ADS_OilDrainCartPumpEvent.sendRequest(gun, ADS_OilDrainCartPumpEvent.ACTION.STOP, nil, nil, request.requestId)
    end
end

local function updatePumpHint(gun, cart, pallet, index)
    local spec = getPumpSpec(gun)
    local source, sourceIndex, target, targetIndex, taking, generator = getPumpTransfer(gun, gun:getCarryingPlayer(), pallet, index)
    local action, notice, recovering
    spec.wasteTargetStream = nil
    if source ~= nil then
        local reason, fillType = getPumpBlock(gun, source, sourceIndex, target, targetIndex, taking, generator, false)
        if fillType ~= nil then
            spec.wasteTargetStream = fillType == ADS_UsedFluids.getFillTypeIndex("oil") and "oil" or "coolant"
        end
        -- A time skip or a delayed charge snapshot can leave this hint
        -- behind the server. Never veto a press or renewal on recovery alone.
        recovering = reason == "ads_drainCart_batteryRecovering"
        local request = spec.wastePumpRequest
        if reason and not (recovering and request and request.acknowledged) then
            notice = g_i18n:getText(reason)
        else
            local litersInTarget, targetCapacity = getPumpTargetLevel(target, targetIndex, generator)
            local level = ADS_Units.number(litersInTarget, "l", 1)
            local capacity = ADS_Units.number(targetCapacity, "l", 0)
            local unit = ADS_Units.label("l", g_i18n:getText("unit_literShort"))
            if generator then
                action = string.format(g_i18n:getText("ads_canister_hud_level"),
                    g_i18n:getText("ads_wo8_refill_action"), level, capacity, unit)
            elseif taking then
                action = string.format(g_i18n:getText("ads_skid_waste_target"), level, capacity, unit)
            else
                action = string.format(g_i18n:getText("ads_waste_pump_target"), index, level, capacity, unit)
            end
        end
    elseif sourceIndex ~= nil then
        notice = g_i18n:getText(sourceIndex)
    elseif not spec.isWastePickup and cart ~= nil and cart:getFillUnitFillLevel(WASTE_FILL_UNIT) <= 0 then
        notice = g_i18n:getText(isPanTool(gun) and "ads_skid_waste_source_empty" or "ads_waste_pump_empty")
    end
    spec.wasteTargetTaking, spec.wasteTargetGenerator = taking, generator
    spec.actionHintText, spec.actionNoticeText = action, notice
    return action ~= nil or recovering
end

-- Survive holstering and recreation of the client-side hand tool.
local nextPressId = 0

--- Owner client: start the transfer into or out of the aimed container.
function M.requestPumpStart(gun, cart)
    local spec = getPumpSpec(gun)
    if spec == nil or spec.wastePumpRequest ~= nil then return end
    local cartSpec = getSpec(cart)
    if cartSpec and cartSpec.batteryFlag and ADS_Tutorial and ADS_Tutorial.onDrainCartBatteryInteraction then
        ADS_Tutorial:onDrainCartBatteryInteraction(cart)
    end
    local player = gun:getCarryingPlayer()
    local pallet, index = findPumpTarget(gun, player, spec)
    if not updatePumpHint(gun, cart, pallet, index) then return end
    local net = ADS_OilDrainCartPumpEvent
    local request = {pallet = pallet, index = index, taking = spec.wasteTargetTaking == true}
    if gun.isServer then
        local started, reason = M.startPumpServer(gun, player, pallet, index)
        if not started then showPumpRefusal(spec, reason); return end
        request.acknowledged = true
    else
        nextPressId = (nextPressId + 1) % net.REQUEST_MODULUS
        request.requestId = nextPressId
        -- Allow a round trip while renewals keep the one-way server lease alive.
        request.acknowledgeBy = g_time + 2 * config().PUMP_REQUEST_TIMEOUT_MS
    end
    spec.wastePumpRequest, spec.pourRequested = request, true
    if not gun.isServer then
        net.sendRequest(gun, net.ACTION.START, pallet, index, request.requestId)
    elseif spec.actionHintText == nil then
        -- The host just settled a pending charge and accepted the press.
        updatePumpHint(gun, cart, pallet, index)
    end
    gun:raiseActive()
end

function M.updatePumpClient(gun, cart)
    local spec = getPumpSpec(gun)
    if not gun:getIsHeld() or (g_gui ~= nil and g_gui:getIsGuiVisible()) then M.requestPumpStop(gun); return end
    gun:raiseActive()
    if g_time < (spec.wasteAimAt or 0) then return end
    spec.wasteAimAt = g_time + config().PUMP_AIM_INTERVAL_MS
    local player = gun:getCarryingPlayer()
    local pallet, index = findPumpTarget(gun, player, spec)
    local canPump = updatePumpHint(gun, cart, pallet, index)
    local request = spec.wastePumpRequest
    if request == nil then return end
    if pallet ~= request.pallet or index ~= request.index or not canPump
        or (not request.acknowledged and g_time >= request.acknowledgeBy) then
        M.requestPumpStop(gun)
    elseif gun.isServer then
        M.renewPumpServer(gun, player)
    else
        ADS_OilDrainCartPumpEvent.sendRequest(gun, ADS_OilDrainCartPumpEvent.ACTION.RENEW, nil, nil, request.requestId)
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
    -- The synced phase repeats; only the start of a handle movement is heard.
    if phase ~= spec.phase and (phase == LOWER or phase == RAISE) and spec.presentation and ADS_Audio ~= nil then
        ADS_Audio.playAt(phase == LOWER and "world.drainCart.fold" or "world.drainCart.unfold", spec.handleGrip)
    end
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
    return holder ~= nil and (getSpec(holder.parent) ~= nil
        or ADS_WasteOilRefill ~= nil and holder.holderType == ADS_WasteOilRefill.HOLDER_TYPE)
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

local function cordBlocksMovement(cart)
    return ADS_MainsCord ~= nil and ADS_MainsCord.blocksMovement(cart)
end

local function getIdleControlKeys(cart, spec, player)
    if player:getHeldHandTool() == nil and hasDockedGun(cart) then
        local moveKey
        if not cordBlocksMovement(cart) then
            moveKey = spec.lowered and "ads_oil_drain_cart_retract" or "ads_oil_drain_cart_insert"
        end
        local gunKey = getGunForPickup(cart, player) ~= nil and "ads_oil_drain_cart_take_gun" or nil
        return moveKey, gunKey
    end
end

function M.getControlPositions(cart)
    local spec = getSpec(cart)
    if spec == nil then return end
    local holder = getGunHolder(cart)
    return spec.handleGrip, holder ~= nil and holder.holderNode or nil
end

function M.getControlKey(cart, player, takeGun)
    local spec = getSpec(cart)
    if spec == nil or not canUse(cart, player) then return end
    local held = takeGun and player:getHeldHandTool() or nil
    if held ~= nil then
        local holder = getGunHolder(cart)
        if holder ~= nil and holder:getSpawnedHandTool() == held and held:getCarryingPlayer() == player
            and holder:getCanPickupHandTool(held) then
            return "ads_oil_drain_cart_return_gun", held
        end
        return
    end
    if spec.phase ~= IDLE then return end
    local moveKey, gunKey = getIdleControlKeys(cart, spec, player)
    if takeGun then return gunKey end
    return moveKey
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
    local moveKey, gunKey = getIdleControlKeys(cart, spec, player)
    if moveKey ~= nil or gunKey ~= nil then return cart, moveKey, gunKey end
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

function M.activateControlPoint(cart, player, takeGun, key, expectedTool)
    local currentKey, held = M.getControlKey(cart, player, takeGun)
    if key == nil or currentKey ~= key or held ~= expectedTool then return end
    if takeGun then
        requestGun(cart, player, held ~= nil)
    else
        M.request(cart, player, key == "ads_oil_drain_cart_retract")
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
    if player ~= g_localPlayer and connection ~= nil
        and ADS_OilGunHandTool ~= nil and ADS_OilGunHandTool.deferUnheldReturn ~= nil then
        ADS_OilGunHandTool.deferUnheldReturn(gun, config().GUN_EQUIP_TIMEOUT_MS)
    end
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
    if not hasDockedGun(cart) or cordBlocksMovement(cart) then return end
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
    spec.presentation = self.isClient and not ADS_Utils.isHeadlessServer()
    spec.handle = node("foldHandle")
    spec.hose = node("foldHose")
    spec.pushStance = node("pushStance")
    spec.handleGrip = node("handTargets")
    local _, gripY, gripZ = getTranslation(spec.handleGrip)
    spec.gripY, spec.gripZ = gripY, gripZ
    spec.foldAngle = math.rad(-30) -- 15 to 45 degrees rearward of vertical
    spec.upright = getChildren(node("uprightCollision"), collisionBody)
    spec.folded = getChildren(node("foldedCollision"), collisionBody)
    spec.handleProbes = getChildren(node("handleClearance"), clearanceBox)
    spec.bodyProbes = getChildren(node("bodyClearance"), clearanceBox)
    spec.catchArea = node("oilCatchArea")
    spec.oilLevel = node("oilLevel")
    local length = self.xmlFile:getValue("vehicle.base.size#length", 1.65)
    spec.travel = length * 0.5
    spec.dirtyFlag = self:getNextDirtyFlag()
    -- Design is replicated by the native configuration before this spec loads.
    if self.configurations and self.configurations.design == 2 then
        ADS_PumpBattery.load(self, spec, "odBattery")
        if self.isServer then
            -- The right edge of the tray and its leads sit outside the pump clearance box.
            spec.bodyProbes[#spec.bodyProbes + 1] = clearanceBox(node("odBatteryProbe"))
        end
    end
    if savegame then ADS_PumpBattery.restore(self, savegame.xmlFile, savegame.key .. "." .. SAVE_KEY) end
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

function M:onLoadFinished()
    -- Either kit (even both together) falls below the native mass update threshold.
    if self[SPEC].batteryFlag or (self.configurations and self.configurations.fillUnit == 2) then
        ADS_PumpBattery.applyMass(self)
    end
end

function M.onConfigChanged()
    for cart in pairs(clientCarts) do
        if cart[SPEC].batteryFlag then ADS_PumpBattery.refreshPanel(cart) end
    end
end

function M:showInfo(superFunc, box)
    superFunc(self, box)
    if self[SPEC].batteryFlag then ADS_PumpBattery.showInfo(self, box) end
end

function M:onRegistered()
    local spec = self[SPEC]
    M.registerStreamReceiver(self, spec.catchArea, nil, spec.presentation and spec.oilLevel or nil)
    if self.isServer and spec.lowered then rememberPosition(self, spec) end
    local system = spec.presentation and g_currentMission ~= nil and g_currentMission.activatableObjectsSystem or nil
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
    ADS_PumpBattery.save(self, xmlFile, key)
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
    if connection:getIsServer() then return end
    local spec = self[SPEC]
    writeState(spec, streamId)
    if spec.batteryFlag then ADS_PumpBattery.writeStream(streamId, spec) end
end

function M:onReadStream(streamId, connection)
    if not connection:getIsServer() then return end
    readState(self, streamId)
    if self[SPEC].batteryFlag then ADS_PumpBattery.readStream(streamId, self) end
end

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    if connection:getIsServer() then return end
    local spec = self[SPEC]
    if streamWriteBool(streamId, bit32.btest(dirtyMask, spec.dirtyFlag)) then writeState(spec, streamId) end
    if spec.batteryFlag then ADS_PumpBattery.writeStream(streamId, spec, dirtyMask) end
end

function M:onReadUpdateStream(streamId, timestamp, connection)
    if not connection:getIsServer() then return end
    if streamReadBool(streamId) then readState(self, streamId) end
    if self[SPEC].batteryFlag then ADS_PumpBattery.readStream(streamId, self, true) end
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
    ADS_PumpBattery.registerSavegame(key)
    Vehicle.xmlSchemaSavegame:register(XMLValueType.BOOL, key .. "#lowered", "Drain cart handle lowered")
    Vehicle.xmlSchemaSavegame:register(XMLValueType.FLOAT, key .. "#distance", "Drain cart insertion distance")
end

function M.registerEventListeners(vehicleType)
    for _, name in ipairs({"onLoad", "onLoadFinished", "onRegistered", "onDelete", "onChangedFillType", "onUpdate", "saveToXMLFile",
        "onWriteStream", "onReadStream", "onWriteUpdateStream", "onReadUpdateStream"}) do
        SpecializationUtil.registerEventListener(vehicleType, name, M)
    end
end

function M.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "showInfo", M.showInfo)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getIsEnterable", M.getIsEnterable)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getIsEnterableFromMenu", M.getIsEnterableFromMenu)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getInteractionHelp", M.getInteractionHelp)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "interact", M.interact)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getCanBePickedUp", M.getCanBePickedUp)
end

ADS_Evacuation = ADS_Evacuation or {}
local M = ADS_Evacuation

-- Paid transport of an existing vehicle or detached tillage implement. Orders keep the quoted
-- destination, payment and deadline in monotonic game hours in the shared
-- workshop state. Only the server may create, complete or refund them.

local STATE_MODULE = "evacuation"
local pending = {}

ADS_WorkshopState.registerModule(STATE_MODULE, {
    scope = ADS_WorkshopState.SCOPES.VEHICLE,
    version = 2,
    migrate = function(data, fromVersion)
        if fromVersion < 2 and data.dueHours ~= nil then
            -- Preserve the booked wait even if the configured delay changed.
            local remaining = math.max(data.dueHours - ADS_Workshop.getCalendarHours(), 0)
            data.dueHours = ADS_Workshop.getAbsoluteHours() + remaining
        end
        return data
    end,
    onChanged = function(key, data)
        pending[key] = data.dueHours ~= nil and data or nil
    end,
    shouldKeep = function(_, data)
        return data.dueHours ~= nil
    end
})

function M.reset()
    pending = {}
end

function M.getPending(vehicle)
    local key = ADS_WorkshopState.getVehicleKey(vehicle)
    return key ~= nil and pending[tostring(key)] or nil
end

function M.hasPending()
    return next(pending) ~= nil
end

local SITE_OFFSETS = {
    {0, 0}, {0, 2}, {0, -2}, {2, 0}, {-2, 0},
    {0, 4}, {0, -4}, {4, 0}, {-4, 0}, {2, 2}, {-2, 2}, {2, -2}, {-2, -2}
}

function M.canOffer(vehicle, farmId)
    return vehicle ~= nil and farmId ~= nil and farmId > 0 and not vehicle.isDeleted
        and ((vehicle.spec_AdvancedDamageSystem ~= nil and vehicle.spec_motorized ~= nil)
            or (ADS_ImplementState ~= nil and ADS_ImplementState.isStandaloneServiceImplement(vehicle)))
        and vehicle.rootNode ~= nil and vehicle.rootNode ~= 0 and vehicle.size ~= nil
        and vehicle:getOwnerFarmId() == farmId
        and (ADS_UsedVehicles == nil or not ADS_UsedVehicles.isVehicleForSale(vehicle))
end

-- The truck comes to the machine, so the player may order it from anywhere.
local function getRequestBlockReason(vehicle, player, farmId, connection)
    if not M.canOffer(vehicle, farmId) or player == nil or not vehicle:getIsSynchronized()
        or not g_currentMission:getHasPlayerPermission(Farm.PERMISSION.BUY_VEHICLE, connection, farmId) then
        return "noPermission"
    end
end

local function getMoveBlockReason(vehicle)
    if vehicle:getIsInUse() or (vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted())
        or vehicle:getLastSpeed() > 1
        or ADS_PlayerWorkshop.hasActiveWork(vehicle)
        or (ADS_FieldDrain ~= nil and ADS_FieldDrain.isActive(vehicle)) then
        return "busy"
    end
    local belts = vehicle.spec_tensionBelts
    if (vehicle.getAttacherVehicle ~= nil and vehicle:getAttacherVehicle() ~= nil)
        or (vehicle.getAttachedImplements ~= nil and #vehicle:getAttachedImplements() > 0)
        or (vehicle.getHasDynamicMountedObjects ~= nil and vehicle:getHasDynamicMountedObjects())
        or vehicle.dynamicMountObject ~= nil or vehicle.tensionMountObject ~= nil
        or (belts ~= nil and belts.objectsToJoint ~= nil and next(belts.objectsToJoint) ~= nil) then
        return "attached"
    end
    return nil
end

function M.getBlockReason(vehicle, player, farmId, connection)
    local reason = getRequestBlockReason(vehicle, player, farmId, connection)
    if reason ~= nil then return reason end
    if M.getPending(vehicle) ~= nil then return "inProgress" end
    return getMoveBlockReason(vehicle)
end

function M.canCancel(vehicle, farmId)
    local order = M.getPending(vehicle)
    return order ~= nil and order.farmId == farmId and M.canOffer(vehicle, farmId)
end

local function getNearestDealer(vehicle, farmId, requiredKey)
    local mission = g_currentMission
    local system = mission.placeableSystem
    local x, _, z = getWorldTranslation(vehicle.rootNode)
    local best, bestKey, bestDistance
    for _, placeable in pairs(system ~= nil and system.placeables or {}) do
        local spec = placeable.spec_workshop
        local point = spec ~= nil and spec.sellingPoint or nil
        local node = ADS_Workshop.getSiteTriggerNode(point)
        if node ~= nil and node ~= 0 and point.isEnabled ~= false
            and ADS_Workshop.isSiteAccessibleToFarm(placeable, farmId)
            and ADS_Workshop.getSiteType(placeable, point) == AdvancedDamageSystem.WORKSHOP.DEALER then
            local key = ADS_Workshop.getSiteKey(placeable)
            if requiredKey == nil or key == requiredKey then
                local dx, _, dz = getWorldTranslation(node)
                local distance = (x - dx)^2 + (z - dz)^2
                if bestDistance == nil or distance < bestDistance then
                    best, bestKey, bestDistance = point, key, distance
                end
            end
        end
    end
    return best, bestKey
end

function M.getDestinations(vehicle, farmId, dealerKey)
    local destinations = {}
    if not M.canOffer(vehicle, farmId) then return destinations end

    local dealer, siteKey
    if dealerKey ~= "store" then dealer, siteKey = getNearestDealer(vehicle, farmId, dealerKey) end
    local storePlace = g_currentMission.storeSpawnPlaces ~= nil and g_currentMission.storeSpawnPlaces[1] or nil
    if dealer ~= nil or (storePlace ~= nil and (dealerKey == nil or dealerKey == "store")) then
        destinations[#destinations + 1] = {point = dealer, storePlace = storePlace, siteKey = dealer == nil and "store" or siteKey,
            name = g_i18n:getText("ads_spec_workshop_dealer")}
    end
    for _, workshop in ipairs(ADS_OwnWorkshop.getFarmWorkshops(farmId)) do
        if workshop.placeable:getOwnerFarmId() == farmId then
            workshop.siteKey = ADS_Workshop.getSiteKey(workshop.placeable)
            destinations[#destinations + 1] = workshop
        end
    end
    return destinations
end

local function getRates(vehicle)
    local config = ADS_Config.MAINTENANCE.EVACUATION
    local category = AdvancedDamageSystem.getStoreCategoryNames(vehicle)[1]
    local class = config.CATEGORY_CLASS[string.upper(category or "")] or 1
    local mass = vehicle:getTotalMass(true)
    local width = vehicle.size ~= nil and vehicle.size.width or 0
    for index, rate in ipairs(config.RATES) do
        if mass >= rate.MIN_MASS or width >= rate.MIN_WIDTH then
            class = math.max(class, index)
        end
    end
    return config.RATES[class]
end

function M.getPrice(vehicle, destination)
    if vehicle == nil or vehicle.isDeleted or destination == nil then return nil end
    local node = ADS_Workshop.getSiteTriggerNode(destination.point)
    local tx, tz
    if node ~= nil then
        local x, _, z = getWorldTranslation(node)
        tx, tz = x, z
    else
        tx, tz = destination.storePlace.startX, destination.storePlace.startZ
    end
    local x, _, z = getWorldTranslation(vehicle.rootNode)
    local config = ADS_Config.MAINTENANCE.EVACUATION
    local km = math.sqrt((x - tx)^2 + (z - tz)^2) * config.ROAD_FACTOR / 1000
    local rate = getRates(vehicle)
    return math.floor((rate.CALLOUT + rate.PER_KM * km) / config.ROUND + 0.5) * config.ROUND
end

local triggerProbe = {}

function triggerProbe:onTrigger(hit)
    if hit == self.node then self.found = true end
    return not self.found
end

local function overlapsTrigger(node, x, y, z, rx, ry, rz, halfWidth, halfHeight, halfLength)
    triggerProbe.node, triggerProbe.found = node, false
    overlapBox(x, y, z, rx, ry, rz, halfWidth, halfHeight, halfLength,
        "onTrigger", triggerProbe, getCollisionFilterGroup(node), true, true, true, true)
    return triggerProbe.found
end

function M.isAtDestination(vehicle, destination)
    if destination.point ~= nil then
        local node = ADS_Workshop.getSiteTriggerNode(destination.point)
        if node == nil or node == 0 or destination.point.isEnabled == false then return false end

        -- Moving a vehicle out of physics can leave its shapes in the old
        -- selling point's trigger list. Check the current pose instead.
        local size, root = vehicle.size, vehicle.rootNode
        local x, y, z = localToWorld(root, size.widthOffset or 0,
            (size.heightOffset or 0) + size.height / 2, size.lengthOffset or 0)
        local rx, ry, rz = getWorldRotation(root)
        return overlapsTrigger(node, x, y, z, rx, ry, rz, size.width / 2, size.height / 2, size.length / 2)
    end
    local x, y, z = getWorldTranslation(vehicle.rootNode)
    return PlacementUtil.isInsidePlacementPlaces(g_currentMission.storeSpawnPlaces, x, y, z)
end

-- Find a free pose near the centre of the service trigger. The small probe
-- keeps the parking centre inside the trigger even on rotated workshops.
local function findWorkshopPose(vehicle, point)
    local node = ADS_Workshop.getSiteTriggerNode(point)
    local cx, cy, cz = getShapeWorldBoundingSphere(node)
    local _, yaw = getWorldRotation(node)
    local _, baseY = getWorldTranslation(node)
    local size = vehicle.size
    local halfWidth, halfHeight, halfLength = size.width / 2 + 0.2, size.height / 2, size.length / 2 + 0.2
    local mask = bit32.bor(CollisionFlag.STATIC_OBJECT, CollisionFlag.BUILDING, CollisionFlag.VEHICLE,
        CollisionFlag.TRAFFIC_VEHICLE, CollisionFlag.DYNAMIC_OBJECT, CollisionFlag.TREE, CollisionFlag.PLAYER,
        CollisionFlag.WATER)
    local surfaceMask = bit32.bor(CollisionFlag.STATIC_OBJECT, CollisionFlag.BUILDING, CollisionFlag.ROAD)
    local probe = {}
    function probe:onObstacle(hit)
        if hit ~= 0 and not getHasTrigger(hit) then self.blocked = true end
        return not self.blocked
    end
    function probe:onFloor(hit, _, y, _, _, _, ny)
        if not getHasTrigger(hit) and ny > 0.5 then self.floor = math.max(self.floor, y) end
        return true
    end

    local sinYaw, cosYaw = math.sin(yaw), math.cos(yaw)
    for _, offset in ipairs(SITE_OFFSETS) do
        local x = cx + cosYaw * offset[1] + sinYaw * offset[2]
        local z = cz - sinYaw * offset[1] + cosYaw * offset[2]
        if overlapsTrigger(node, x, cy, z, 0, 0, 0, 0.15, 0.25, 0.15) then
            local ground = getTerrainHeightAtWorldPos(g_terrainNode, x, 0, z)
            probe.floor = ground
            raycastAll(x, math.max(baseY, ground) + 0.75, z, 0, -1, 0, 2, "onFloor", probe, surfaceMask)
            local y = probe.floor + 0.25
            for _, rotation in ipairs({yaw, yaw + math.pi / 2}) do
                probe.blocked = false
                overlapBox(x, y + halfHeight, z, 0, rotation, 0, halfWidth, halfHeight, halfLength,
                    "onObstacle", probe, mask, true, true, true, true)
                if not probe.blocked then
                    local ox, oz = size.widthOffset or 0, size.lengthOffset or 0
                    local s, c = math.sin(rotation), math.cos(rotation)
                    return x - c * ox - s * oz, y, z + s * ox - c * oz, rotation
                end
            end
        end
    end
    return nil
end

local function findStorePose(vehicle)
    local mission = g_currentMission
    local x, y, z, place = PlacementUtil.getPlace(mission.storeSpawnPlaces, vehicle.size,
        mission.usedStorePlaces or {}, true, true, false, true)
    if place ~= nil then
        return x, y, z, MathUtil.getYRotationFromDirection(place.dirPerpX, place.dirPerpZ)
    end
    return nil
end

local function findPose(vehicle, destination)
    if destination.point ~= nil then return findWorkshopPose(vehicle, destination.point) end
    return findStorePose(vehicle)
end

local function moveVehicle(vehicle, x, y, z, yaw)
    vehicle:removeFromPhysics()
    vehicle:setAbsolutePosition(x, y, z, 0, yaw, 0)
    vehicle:addToPhysics()
    vehicle:raiseActive()
    vehicle:raiseDirtyFlags(vehicle.vehicleDirtyFlag)
end

local function finishOrder(key, order, refund)
    local farmId, price = order.farmId, order.price
    local shouldRefund = refund and g_farmManager:getFarmById(farmId) ~= nil
    if shouldRefund and not ADS_Workshop.changeFarmBalance(farmId, price) then
        return false
    end
    local cleared = ADS_WorkshopState.update(STATE_MODULE, key, function(data)
        data.dueHours, data.farmId, data.price, data.toWorkshop, data.siteKey = nil, nil, nil, nil, nil
    end)
    if not cleared and shouldRefund then
        ADS_Workshop.changeFarmBalance(farmId, -price)
    end
    return cleared
end

--- Returns a status key for scheduled orders and refusals, nil for an immediate move.
function M.evacuate(vehicle, player, farmId, connection, toWorkshop, placeable, expectedPrice, expectedInstant)
    if g_server == nil then return "noPermission" end
    local reason = M.getBlockReason(vehicle, player, farmId, connection)
    if reason ~= nil then return reason end

    local destination
    for _, option in ipairs(M.getDestinations(vehicle, farmId)) do
        if toWorkshop == (option.placeable ~= nil) and placeable == option.placeable then
            destination = option
            break
        end
    end
    if destination == nil then return "destinationUnavailable" end
    if M.isAtDestination(vehicle, destination) then
        return "alreadyThere"
    end

    local config = ADS_Config.MAINTENANCE.EVACUATION
    local instant = config.INSTANT == true
    if instant ~= expectedInstant then return "modeChanged" end
    local price = M.getPrice(vehicle, destination)
    if price ~= expectedPrice then return "priceChanged" end
    local farm = g_farmManager:getFarmById(farmId)
    if farm == nil or farm:getBalance() < price then return "insufficientFunds" end

    if instant then
        local x, y, z, yaw = findPose(vehicle, destination)
        if x == nil then return "noSpace" end
        if not ADS_Workshop.changeFarmBalance(farmId, -price) then return "noPermission" end
        moveVehicle(vehicle, x, y, z, yaw)
        return nil
    end

    local key = ADS_WorkshopState.getVehicleKey(vehicle)
    if key == nil or destination.siteKey == nil then return "destinationUnavailable" end
    if not ADS_Workshop.changeFarmBalance(farmId, -price) then return "noPermission" end
    if not ADS_WorkshopState.update(STATE_MODULE, key, function(data)
        data.dueHours = ADS_Workshop.getAbsoluteHours() + config.DELAY_HOURS
        data.farmId, data.price = farmId, price
        data.toWorkshop, data.siteKey = toWorkshop, destination.siteKey
    end) then
        ADS_Workshop.changeFarmBalance(farmId, price)
        return "destinationUnavailable"
    end
    return "scheduled"
end

function M.cancel(vehicle, player, farmId, connection)
    if g_server == nil then return "noPermission" end
    local reason = getRequestBlockReason(vehicle, player, farmId, connection)
    if reason ~= nil then return reason end
    if not M.canCancel(vehicle, farmId) then return "noOrder" end
    return finishOrder(ADS_WorkshopState.getVehicleKey(vehicle), M.getPending(vehicle), true)
        and "cancelled" or "noPermission"
end

local function findScheduledPose(vehicle, order)
    if not M.canOffer(vehicle, order.farmId) then return nil, "vehicleUnavailable" end
    local reason = getMoveBlockReason(vehicle)
    if reason ~= nil then return nil, reason end

    local dealerKey = not order.toWorkshop and order.siteKey or nil
    for _, option in ipairs(M.getDestinations(vehicle, order.farmId, dealerKey)) do
        if (option.placeable ~= nil) == order.toWorkshop and option.siteKey == order.siteKey then
            if M.isAtDestination(vehicle, option) then return nil, "alreadyThere" end
            local x, y, z, yaw = findPose(vehicle, option)
            if x == nil then return nil, "noSpace" end
            return {x, y, z, yaw}
        end
    end
    return nil, "destinationUnavailable"
end

function M.processServer()
    local mission = g_currentMission
    if g_server == nil or not M.hasPending() or mission == nil or not mission.isMissionStarted then return end

    local now = ADS_Workshop.getAbsoluteHours()
    for key, order in pairs(pending) do
        if now >= order.dueHours then
            local vehicle = mission.vehicleSystem:getVehicleByUniqueId(key)
            local farmId = order.farmId
            local pose, reason = findScheduledPose(vehicle, order)
            if finishOrder(key, order, pose == nil) then
                if pose ~= nil then
                    moveVehicle(vehicle, unpack(pose))
                    ADS_VehicleChangeStatusEvent.sendLocalized(vehicle, "ads_evacuation_complete")
                else
                    ADS_EvacuationResultEvent.sendRefund(farmId, reason)
                end
            end
        end
    end
end

function M.showWarning(status)
    g_currentMission:showBlinkingWarning(g_i18n:getText("ads_evacuation_" .. status), 2200)
end

function M.registerOverwrittenFunctions(vehicleType)
    if not SpecializationUtil.hasSpecialization(Enterable, vehicleType.specializations) then return end
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "interact", function(vehicle, superFunc, player)
        if M.getPending(vehicle) ~= nil and (vehicle.interactionFlag == Vehicle.INTERACTION_FLAG_ENTERABLE
            or vehicle.interactionFlag == Vehicle.INTERACTION_FLAG_ENTERABLE_PASSENGER) then
            if player == g_localPlayer then M.showWarning("inProgress") end
            return
        end
        return superFunc(vehicle, player)
    end)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getIsEnterableFromMenu", function(vehicle, superFunc)
        return M.getPending(vehicle) == nil and superFunc(vehicle)
    end)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getIsTabbable", function(vehicle, superFunc)
        return M.getPending(vehicle) == nil and superFunc(vehicle)
    end)
end

-- ==========================================================
--                      SERVICE POINTS
-- ==========================================================
-- Shared geometry and access rules for drain and filter interactions.
-- Body anchors place HUD markers; physical drain offsets govern fluid work.

ADS_ServicePoints = ADS_ServicePoints or {}
local M = ADS_ServicePoints
local RATCHET_TYPE = (g_currentModName or "") .. ".adsRatchet"
M.MOTOR_OIL = "motorOil"
M.DRAIN_KEYS = {"motorOil", "coolant", "transmissionHydraulicOil", "hydraulicOil"}
local filterAnchors = {
    oilFilter = {"motorOil", 0.22, 0.17, 0.04, 0.24},
    fuelFilter = {"coolant", -0.22, 0.14, -0.22, 0.16},
    transmissionHydraulicOilFilter = {"transmissionHydraulicOil", -0.24, 0.18, 0.05, -0.15},
    hydraulicOilFilter = {"hydraulicOil", 0.15, 0.18, -0.04, -0.23}
}
local drainCatalogPaths = {}
for _, key in ipairs(M.DRAIN_KEYS) do
    drainCatalogPaths[key] = "servicePoints." .. key .. "Drain"
end

local inferredGeometry = setmetatable({}, {__mode = "k"})

local function inferGeometry(vehicle)
    local family = ADS_VehicleProfile.getFluidCapacityFamily(vehicle)
    if family ~= "tractor" and family ~= "heavyTractor" then return nil end
    if vehicle.spec_articulatedAxis ~= nil and vehicle.spec_articulatedAxis.componentJoint ~= nil then return nil end

    local wheels = vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels or nil
    if wheels == nil or #wheels < 4 then return nil end
    local config = ADS_Config.SERVICE_POINTS
    local frontY, frontZ, frontRadius, rearY, rearZ, rearRadius, halfTrack
    for _, wheel in ipairs(wheels) do
        local physics = wheel.physics
        if physics ~= nil and physics.positionZ ~= nil and physics.radius ~= nil and physics.radius > 0
            and wheel.node ~= nil and wheel.node ~= 0 then
            local x, y, z = localToLocal(wheel.node, vehicle.rootNode, physics.positionX, physics.positionY, physics.positionZ)
            if frontZ == nil or z > frontZ then
                frontY, frontZ, frontRadius = y, z, physics.radius
            end
            if rearZ == nil or z < rearZ then
                rearY, rearZ, rearRadius = y, z, physics.radius
            end
            halfTrack = math.max(halfTrack or 0, math.abs(x))
        end
    end

    if frontZ ~= nil and frontZ - rearZ > config.DRAIN_AXLE_REAR_OFFSET then
        local wheelbase = frontZ - rearZ
        local frontDrainY = frontY - frontRadius * (1 - config.DRAIN_AXLE_HEIGHT_RATIO)
        local rearDrainY = rearY - rearRadius * (1 - config.DRAIN_AXLE_HEIGHT_RATIO)
        local motorZ = frontZ - config.DRAIN_AXLE_REAR_OFFSET
        local body = config.BODY_MARKERS
        return {
            drains = {
                motorOil = {0, frontDrainY, motorZ},
                coolant = {0, frontDrainY, frontZ + config.COOLANT_DRAIN_FRONT_OFFSET},
                transmissionHydraulicOil = {0, rearDrainY, rearZ + wheelbase * config.TRANSMISSION_DRAIN_WHEELBASE_RATIO},
                hydraulicOil = {halfTrack * config.HYDRAULIC_DRAIN_SIDE_RATIO, rearDrainY,
                    rearZ + wheelbase * config.HYDRAULIC_DRAIN_WHEELBASE_RATIO}
            },
            markers = {
                motorOil = {0, frontY + frontRadius * body.MOTOR_OIL_HEIGHT_RATIO, motorZ},
                coolant = {0, frontY + frontRadius * body.COOLANT_HEIGHT_RATIO,
                    frontZ + math.min(config.COOLANT_DRAIN_FRONT_OFFSET, frontRadius * body.COOLANT_FRONT_RATIO)},
                transmissionHydraulicOil = {0, rearY + rearRadius * body.TRANSMISSION_HEIGHT_RATIO,
                    rearZ + wheelbase * body.TRANSMISSION_WHEELBASE_RATIO},
                hydraulicOil = {halfTrack * body.HYDRAULIC_SIDE_RATIO, rearY + rearRadius * body.HYDRAULIC_HEIGHT_RATIO,
                    rearZ + wheelbase * body.HYDRAULIC_WHEELBASE_RATIO}
            }
        }
    end
end

local function getInferredGeometry(vehicle)
    local geometry = inferredGeometry[vehicle]
    if geometry == nil then
        geometry = inferGeometry(vehicle) or false
        inferredGeometry[vehicle] = geometry
    end
    return geometry
end

function M.getDrainOffset(vehicle, key)
    key = key or M.MOTOR_OIL
    local catalogPath = drainCatalogPaths[key]
    if catalogPath == nil or vehicle == nil or vehicle.isDeleted or vehicle.rootNode == nil or vehicle.rootNode == 0
        or vehicle.spec_AdvancedDamageSystem == nil
        or (vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded())
        or not ADS_Consumables.isConsumableApplicable(vehicle, key) then
        return nil
    end

    local offset = ADS_VehicleProfile.getCatalogValue(vehicle, catalogPath)
    if offset ~= nil then return offset end
    local geometry = getInferredGeometry(vehicle)
    if geometry then return geometry.drains[key] end
end

function M.getMarkerOffset(vehicle, key)
    key = key or M.MOTOR_OIL
    local drain = M.getDrainOffset(vehicle, key)
    if drain == nil then return nil end
    local marker = ADS_VehicleProfile.getCatalogValue(vehicle, "servicePoints." .. key .. "Marker")
    if marker == nil then
        local geometry = getInferredGeometry(vehicle)
        marker = geometry and geometry.markers[key] or drain
    end
    return marker, drain
end

function M.getFilterOffset(vehicle, key)
    local anchor = filterAnchors[key]
    if anchor == nil or vehicle == nil or vehicle.isDeleted or vehicle.rootNode == nil or vehicle.rootNode == 0
        or (vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded())
        or not ADS_Consumables.isConsumableApplicable(vehicle, key) then return nil end

    local marker = M.getMarkerOffset(vehicle, anchor[1])
    if marker ~= nil then
        return {marker[1] + anchor[2], marker[2] + anchor[3], marker[3] + anchor[4]}
    end

    local size = vehicle.size or {}
    local side = anchor[2] < 0 and -1 or 1
    return {side * (size.width or 2) * 0.40, (size.height or 2) * 0.37, (size.length or 3) * anchor[5]}
end

function M.getDrainPosition(vehicle, key)
    local offset = M.getDrainOffset(vehicle, key)
    if offset ~= nil then return localToWorld(vehicle.rootNode, offset[1], offset[2], offset[3]) end
end

local function isVehicleShape(vehicle, node)
    while node ~= nil and node ~= 0 do
        if node == vehicle.rootNode then return true end
        for _, component in ipairs(vehicle.components or {}) do
            if node == component.node then return true end
        end
        node = getParent(node)
    end
    return false
end

local outletProbe = {}

function outletProbe:hit(actor, x, y, z, distance, nx, ny, nz, subShape, shape)
    if getHasTrigger ~= nil and ((actor ~= nil and actor ~= 0 and getHasTrigger(actor))
        or (shape ~= nil and shape ~= 0 and getHasTrigger(shape))) then return true end
    if distance >= 0 and distance < self.distance and ny < -0.1
        and (isVehicleShape(self.vehicle, actor) or isVehicleShape(self.vehicle, shape)) then
        self.distance, self.y = distance, y
    end
    return true
end

-- Resolve the outlet once per drain. Keep the slight overlap inside the
-- underside so the rendered stream meets the body even on a lifted vehicle.
function M.getDrainOutletOffset(vehicle, key)
    local offset = M.getDrainOffset(vehicle, key)
    if offset == nil then return nil end
    local x, y, z = localToWorld(vehicle.rootNode, offset[1], offset[2], offset[3])
    local config = ADS_Config.SERVICE_POINTS.FIELD_DRAIN
    outletProbe.vehicle, outletProbe.distance, outletProbe.y = vehicle, math.huge, nil
    raycastAll(x, y, z, 0, 1, 0, config.OUTLET_PROBE_HEIGHT_METERS, "hit", outletProbe, CollisionFlag.VEHICLE, false, true)
    outletProbe.vehicle = nil
    if outletProbe.y == nil then return offset end
    return {worldToLocal(vehicle.rootNode, x, outletProbe.y + config.OUTLET_OVERLAP_METERS, z)}
end

function M.isDrainWithinReach(vehicle, offset, px, py, pz)
    local x, y, z = localToWorld(vehicle.rootNode, offset[1], offset[2], offset[3])
    return (px - x)^2 + (py - y)^2 + (pz - z)^2 <= ADS_Config.SERVICE_POINTS.USE_DISTANCE^2
end

function M.canAccess(vehicle, player)
    local farmId = player ~= nil and player.farmId or nil
    local shopConfig = VehiclePropertyState ~= nil and VehiclePropertyState.SHOP_CONFIG or nil
    return farmId ~= nil and farmId > 0 and not vehicle.isDeleted
        and (shopConfig == nil or vehicle.propertyState ~= shopConfig)
        and (vehicle:getOwnerFarmId() == farmId or ADS_Workshop.hasServicePartner(vehicle, farmId))
        and not (ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle))
        and not (ADS_RepairContracts ~= nil and ADS_RepairContracts.isWorkLocked(vehicle))
end

function M.isDrainTool(tool)
    return tool ~= nil and not tool.isDeleted and tool.typeName == RATCHET_TYPE
end

function M.getDrainBlockKey(vehicle, player, key)
    key = key or M.MOTOR_OIL
    if player == nil or player.isDeleted or player.rootNode == nil or player.rootNode == 0
        or player:getIsInVehicle() or vehicle == nil or not M.canAccess(vehicle, player)
        or not player:getIsHoldingHandTool() or not M.isDrainTool(player:getHeldHandTool()) then
        return "ads_service_point_unavailable"
    end

    local drain = M.getDrainOffset(vehicle, key)
    if drain == nil then return "ads_service_point_unavailable" end
    local px, py, pz = getWorldTranslation(player.rootNode)
    if not M.isDrainWithinReach(vehicle, drain, px, py, pz) then
        return "ads_service_point_unavailable"
    end
    if ADS_FieldDrain ~= nil and ADS_FieldDrain.isActive(vehicle) then return "ads_ws_work_status_active" end
    local blockKey = M.getDrainVehicleBlockKey(vehicle, key)
    if blockKey ~= nil then return blockKey end
    local _, capacity, level = ADS_Consumables.getFluidRoomLiters(vehicle, key)
    if capacity * level < 0.05 then return "ads_drain_nothing" end
end

-- Also checked while an open plug is draining, independently of the player.
function M.getDrainVehicleBlockKey(vehicle, key)
    if math.abs(vehicle:getLastSpeed()) > ADS_Config.SERVICE_POINTS.MAX_DRAIN_SPEED_KMH
        or (vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted()) then
        return "ads_service_point_park_and_stop"
    end
    if ADS_PlayerWorkshop.hasActiveWork(vehicle) then return "ads_ws_work_status_active" end
    if key == "coolant" and (vehicle.spec_AdvancedDamageSystem.engineTemperature or 0)
        > ADS_Config.SERVICE_POINTS.MAX_COOLANT_DRAIN_TEMPERATURE then
        return "ads_service_point_coolant_hot"
    end
end

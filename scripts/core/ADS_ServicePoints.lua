-- ==========================================================
--                      SERVICE POINTS
-- ==========================================================
-- Shared geometry and access rules for inspection, drain and filter interactions.
-- Tractor service regions keep outlets and screw-on filters inside the estimated
-- housings; lower offsets govern reach. Geometry is built once, never per frame.
-- Tractor shop categories also enable inferred geometry for custom vehicle types,
-- without changing their fluid-capacity family or hydraulic-circuit rules.
-- Articulated geometry is inferred in the components' original pose, then kept
-- component-local so steering cannot detach markers, filters or the drain stream.
-- Coolant alone refines its axle estimate from visible front cooling geometry,
-- inset into the housing; the marker and stream retain the same position.
-- Harvesters expose all applicable fluids and screw-on filters in lower service
-- banks: engine/cooling on one side, transmission/separate hydraulics opposite.
-- Engine oil is a remote lower outlet suitable for a later drain hose; no hose
-- connection or hose animation is implemented here.
-- Upper-body references select side/length only: the lower service band has a
-- narrower width limit, and paired drains/filters retain longitudinal separation.
-- Valid axle geometry caps the rear service area at the rear axle plus a short
-- overhang; missing axle data retains the size-based fallback.

ADS_ServicePoints = ADS_ServicePoints or {}
local M = ADS_ServicePoints
local RATCHET_TYPE = (g_currentModName or "") .. ".adsRatchet"
M.MOTOR_OIL = "motorOil"
M.DRAIN_KEYS = {"motorOil", "coolant", "transmissionHydraulicOil", "hydraulicOil"}
M.HAND_KEYS = {"inspection"}
local drainCatalogPaths = {}
for _, key in ipairs(M.DRAIN_KEYS) do
    drainCatalogPaths[key] = "servicePoints." .. key .. "Drain"
end

local inferredGeometry = setmetatable({}, {__mode = "k"})

local function inferGeometry(vehicle, references)
    local family = ADS_VehicleProfile.getFluidCapacityFamily(vehicle)
    if family ~= "tractor" and family ~= "heavyTractor"
        and not AdvancedDamageSystem.hasStoreCategory(AdvancedDamageSystem.getVehicleCapabilities(vehicle),
            "tractorsS", "tractorsM", "tractorsL") then return nil end

    local wheels = vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels or nil
    if wheels == nil or #wheels < 4 then return nil end
    local config = ADS_Config.SERVICE_POINTS.TRACTOR_GEOMETRY
    local frontY, frontZ, frontRadius, rearY, rearZ, rearRadius, halfTrack, frontNode, rearNode
    for _, wheel in ipairs(wheels) do
        local physics = wheel.physics
        if physics ~= nil and physics.positionZ ~= nil and physics.radius ~= nil and physics.radius > 0
            and wheel.node ~= nil and wheel.node ~= 0 and (references == nil or references[wheel.node] ~= nil) then
            local x, y, z = localToLocal(references and references[wheel.node] or wheel.node,
                references and references[vehicle.rootNode] or vehicle.rootNode,
                physics.positionX, physics.positionY, physics.positionZ)
            if frontZ == nil or z > frontZ then
                frontY, frontZ, frontRadius = y, z, physics.radius
                frontNode = wheel.node
            end
            if rearZ == nil or z < rearZ then
                rearY, rearZ, rearRadius = y, z, physics.radius
                rearNode = wheel.node
            end
            if math.abs(x) > 0.01 then halfTrack = math.min(halfTrack or math.huge, math.abs(x)) end
        end
    end

    if frontZ ~= nil and halfTrack ~= nil and frontZ - rearZ > config.MIN_WHEELBASE then
        local wheelbase = frontZ - rearZ
        local halfWidth = math.min(halfTrack * config.BODY_HALF_WIDTH_TRACK_RATIO, config.BODY_HALF_WIDTH_MAX)
        local regions = {
            engine = {frontZ - wheelbase * config.ENGINE_REAR_WHEELBASE_RATIO,
                frontZ + frontRadius * config.ENGINE_FRONT_RADIUS_RATIO, frontY, frontRadius, frontNode},
            transmission = {rearZ, rearZ + wheelbase * config.TRANSMISSION_FRONT_WHEELBASE_RATIO,
                rearY, rearRadius, rearNode}
        }
        local function place(definition, heightRatio)
            local region = regions[definition[1]]
            return {halfWidth * definition[2], region[3] + region[4] * heightRatio,
                region[1] + (region[2] - region[1]) * definition[3]}
        end
        local geometry = {drains = {}, markers = {}, filters = {}}
        for key, definition in pairs(config.DRAINS) do
            geometry.drains[key] = place(definition, config.REACH_HEIGHT_RADIUS_RATIO)
            geometry.markers[key] = place(definition, config.OUTLET_HEIGHT_RADIUS_RATIO)
        end
        for key, definition in pairs(config.FILTERS) do
            geometry.filters[key] = place(definition, config.FILTER_HEIGHT_RADIUS_RATIO)
        end
        -- Scan the actual front frame, then express the result in the same
        -- construction space as the axle estimate before anchoring the points.
        local coolingNode = references and frontNode or vehicle.rootNode
        local axleZ = select(3, localToLocal(references and references[vehicle.rootNode] or vehicle.rootNode,
            references and references[coolingNode] or coolingNode, 0, frontY, frontZ))
        local coolingX, coolingY, coolingZ = ADS_VehicleProfile.getFrontCoolingPosition(vehicle, coolingNode, axleZ, wheelbase, frontRadius)
        if coolingZ ~= nil then
            local _, _, z = localToLocal(references and references[coolingNode] or coolingNode,
                references and references[vehicle.rootNode] or vehicle.rootNode,
                coolingX, coolingY, coolingZ - config.COOLANT.INSET_METERS)
            z = math.max(regions.engine[1], z)
            geometry.drains.coolant[3], geometry.markers.coolant[3] = z, z
        end
        if references ~= nil then
            if frontNode == rearNode then return nil end
            for _, points in pairs(geometry) do
                for key, point in pairs(points) do
                    local definition = config.DRAINS[key] or config.FILTERS[key]
                    local node = regions[definition[1]][5]
                    point[1], point[2], point[3] = localToLocal(references[vehicle.rootNode], references[node],
                        point[1], point[2], point[3])
                    point.node = node
                end
            end
        end
        return geometry
    end
end

local function inferArticulatedGeometry(vehicle, joint)
    local components, indices = vehicle.components, joint.componentIndices
    if components == nil or indices == nil then return nil end
    local first, second = components[indices[1]], components[indices[2]]
    if first == nil or second == nil then return nil end
    local references = {}
    for _, component in ipairs({components[1], first, second}) do
        if component.originalTranslation == nil or component.originalRotation == nil then return nil end
    end
    -- Temporary reference nodes avoid reading a steered/saved pose as construction
    -- geometry. They are discarded immediately; only local offsets are cached.
    for _, component in ipairs({components[1], first, second}) do
        if references[component.node] == nil then
            local node = createTransformGroup("adsServiceReference")
            link(getRootNode(), node)
            setTranslation(node, unpack(component.originalTranslation))
            setRotation(node, unpack(component.originalRotation))
            references[component.node] = node
        end
    end
    local geometry = inferGeometry(vehicle, references)
    for _, node in pairs(references) do delete(node) end
    return geometry
end

local function inferHarvesterGeometry(vehicle)
    local config = ADS_Config.SERVICE_POINTS.HARVESTER_GEOMETRY
    local size = vehicle.size or {}
    local width, height, length = size.width or config.DEFAULT_WIDTH,
        size.height or config.DEFAULT_HEIGHT, size.length or config.DEFAULT_LENGTH
    local serviceY = math.max(config.MIN_SERVICE_HEIGHT, math.min(height * config.SERVICE_HEIGHT_RATIO, config.MAX_SERVICE_HEIGHT))
    local engineX, _, engineZ, engineNode = ADS_VehicleProfile.getHarvesterServicePosition(vehicle, "engine")
    local coolantX, _, coolantZ, coolantNode = ADS_VehicleProfile.getHarvesterServicePosition(vehicle, "cooling")
    local _, _, transmissionZ, transmissionNode = ADS_VehicleProfile.getHarvesterServicePosition(vehicle, "transmission")
    local _, _, hydraulicZ, hydraulicNode = ADS_VehicleProfile.getHarvesterServicePosition(vehicle, "hydraulic")
    local sideX = engineX ~= nil and math.abs(engineX) > config.BODY_INSET_METERS and engineX or coolantX
    local side = (sideX or -1) > 0 and 1 or -1
    local minZ, maxZ = -length * 0.5 + config.BODY_INSET_METERS, length * config.FRONT_SEARCH_LENGTH_RATIO
    local rearAxleZ, frontAxleZ
    for _, wheel in ipairs(vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels or {}) do
        local physics = wheel.physics
        if physics ~= nil and physics.positionZ ~= nil and physics.radius ~= nil and physics.radius > 0
            and wheel.node ~= nil and wheel.node ~= 0 then
            local _, _, z = localToLocal(wheel.node, vehicle.rootNode,
                physics.positionX, physics.positionY, physics.positionZ)
            rearAxleZ = math.min(rearAxleZ or z, z)
            frontAxleZ = math.max(frontAxleZ or z, z)
        end
    end
    -- The upper engine bay and chopper may extend far beyond the lower housing.
    -- Use axle positions in chassis space, not raw wheel-component coordinates.
    if rearAxleZ ~= nil and frontAxleZ - rearAxleZ >= config.MIN_AXLE_SPAN_METERS then
        minZ = math.min(maxZ - config.MIN_POINT_SEPARATION,
            math.max(minZ, rearAxleZ - config.REAR_AXLE_OVERHANG_METERS))
    end
    local function clampZ(z) return math.max(minZ, math.min(z, maxZ)) end
    engineZ = clampZ(engineZ or length * config.ENGINE_LENGTH_RATIO)
    coolantZ = clampZ(coolantZ or engineZ - config.COOLANT_REAR_OFFSET)
    local function separateZ(first, second)
        if math.abs(first - second) >= config.MIN_POINT_SEPARATION then return first, second end
        -- Keep cooling behind oil, but resolve crowding forwards into the lower
        -- housing rather than pushing the second point towards the rear overhang.
        first = math.min(maxZ, second + config.MIN_POINT_SEPARATION)
        second = math.max(minZ, first - config.MIN_POINT_SEPARATION)
        return first, second
    end
    engineZ, coolantZ = separateZ(engineZ, coolantZ)
    local oilFilterZ, fuelFilterZ = separateZ(clampZ(engineZ + config.FILTER_LONGITUDINAL_OFFSET),
        clampZ(engineZ - config.FILTER_LONGITUDINAL_OFFSET))
    local function point(x, z, node, sideRatio, y, upperZ)
        -- Upper aggregate geometry only selects side/length. Its lateral
        -- position is not the lower body's surface at service height.
        local px = math.max(0, math.min(width * sideRatio, config.LOWER_BODY_HALF_WIDTH_MAX,
            width * 0.5 - config.BODY_INSET_METERS))
        local pz = math.max(minZ, math.min(z, upperZ or maxZ))
        node = node or vehicle.rootNode
        local pointSide = x ~= nil and math.abs(x) > config.BODY_INSET_METERS and (x > 0 and 1 or -1) or side
        local offset = {localToLocal(vehicle.rootNode, node, pointSide * px, y, pz)}
        offset.node = node
        return offset
    end
    local geometry = {drains = {}, markers = {}, filters = {}}
    geometry.markers.motorOil = point(engineX, engineZ, engineNode, config.SERVICE_SIDE_WIDTH_RATIO, serviceY)
    geometry.markers.coolant = point(coolantX, coolantZ, coolantNode or engineNode, config.COOLANT_SIDE_WIDTH_RATIO, serviceY)
    -- Keep the accepted engine-side layout intact. The drive/tank service bank
    -- uses the other side so additional markers cannot bury the existing pair.
    local driveMaxZ = math.max(maxZ, math.min(length * config.DRIVE_FRONT_SEARCH_LENGTH_RATIO,
        frontAxleZ or length * config.DRIVE_FRONT_SEARCH_LENGTH_RATIO))
    local function driveZ(hint, axleRatio, lengthRatio)
        local fallback = rearAxleZ ~= nil and frontAxleZ - rearAxleZ >= config.MIN_AXLE_SPAN_METERS
            and (rearAxleZ + (frontAxleZ - rearAxleZ) * axleRatio) or length * lengthRatio
        return math.max(minZ, math.min(hint or fallback, driveMaxZ))
    end
    transmissionZ = driveZ(transmissionZ, config.TRANSMISSION_AXLE_RATIO, config.TRANSMISSION_LENGTH_RATIO)
    hydraulicZ = driveZ(hydraulicZ, config.HYDRAULIC_AXLE_RATIO, config.HYDRAULIC_LENGTH_RATIO)
    if math.abs(transmissionZ - hydraulicZ) < config.MIN_POINT_SEPARATION then
        transmissionZ = math.min(driveMaxZ, hydraulicZ + config.MIN_POINT_SEPARATION)
        hydraulicZ = math.max(minZ, transmissionZ - config.MIN_POINT_SEPARATION)
    end
    local driveSide = -side
    geometry.markers.transmissionHydraulicOil = point(driveSide, transmissionZ, transmissionNode,
        config.DRIVE_SIDE_WIDTH_RATIO, serviceY, driveMaxZ)
    geometry.markers.hydraulicOil = point(driveSide, hydraulicZ, hydraulicNode,
        config.DRIVE_SIDE_WIDTH_RATIO, serviceY, driveMaxZ)
    for key, marker in pairs(geometry.markers) do
        geometry.drains[key] = {marker[1], marker[2] - config.REACH_HEIGHT_OFFSET, marker[3], node = marker.node}
    end
    geometry.filters.oilFilter = point(engineX, oilFilterZ,
        engineNode, config.FILTER_SIDE_WIDTH_RATIO, serviceY + config.FILTER_HEIGHT_OFFSET)
    geometry.filters.fuelFilter = point(engineX, fuelFilterZ,
        engineNode, config.FILTER_SIDE_WIDTH_RATIO, serviceY + config.FILTER_HEIGHT_OFFSET)
    geometry.filters.transmissionHydraulicOilFilter = point(driveSide, transmissionZ, transmissionNode,
        config.FILTER_SIDE_WIDTH_RATIO, serviceY + config.FILTER_HEIGHT_OFFSET, driveMaxZ)
    geometry.filters.hydraulicOilFilter = point(driveSide, hydraulicZ, hydraulicNode,
        config.FILTER_SIDE_WIDTH_RATIO, serviceY + config.FILTER_HEIGHT_OFFSET, driveMaxZ)
    return geometry
end

local function getInferredGeometry(vehicle)
    local geometry = inferredGeometry[vehicle]
    if geometry == nil then
        local family = ADS_VehicleProfile.getFluidCapacityFamily(vehicle)
        local joint = vehicle.spec_articulatedAxis ~= nil and vehicle.spec_articulatedAxis.componentJoint or nil
        if family == "harvester" then
            geometry = inferHarvesterGeometry(vehicle)
        elseif joint ~= nil then
            geometry = inferArticulatedGeometry(vehicle, joint) or false
        else
            geometry = inferGeometry(vehicle) or false
        end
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
    local fallback = ADS_Config.SERVICE_POINTS.FILTER_FALLBACK[key]
    if fallback == nil or vehicle == nil or vehicle.isDeleted or vehicle.rootNode == nil or vehicle.rootNode == 0
        or (vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded())
        or not ADS_Consumables.isConsumableApplicable(vehicle, key) then return nil end

    local geometry = getInferredGeometry(vehicle)
    if geometry and geometry.filters[key] ~= nil then return geometry.filters[key] end

    local size = vehicle.size or {}
    return {(size.width or 2) * fallback[1], (size.height or 2) * fallback[2], (size.length or 3) * fallback[3]}
end

function M.getOffsetPosition(vehicle, offset)
    return localToWorld(offset.node or vehicle.rootNode, offset[1], offset[2], offset[3])
end

function M.getDrainPosition(vehicle, key)
    local offset = M.getDrainOffset(vehicle, key)
    if offset ~= nil then return M.getOffsetPosition(vehicle, offset) end
end

-- Use the displayed body point for both collection and the visible stream.
-- Collision meshes can sit below the body or omit it entirely; probing them
-- must not move the outlet away from the point the player opened.
function M.getDrainOutletOffset(vehicle, key)
    return M.getMarkerOffset(vehicle, key)
end

function M.isDrainWithinReach(vehicle, offset, px, py, pz)
    local x, y, z = M.getOffsetPosition(vehicle, offset)
    return (px - x)^2 + (py - y)^2 + (pz - z)^2 <= ADS_Config.SERVICE_POINTS.USE_DISTANCE^2
end

-- Inspections keep the existing access policy, including sale vehicles and
-- repair contracts whose hands-on service is still locked.
function M.canInspect(vehicle, player)
    if vehicle == nil or vehicle.isDeleted or vehicle.spec_AdvancedDamageSystem == nil
        or vehicle:getIsADSExcluded() then return false end
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then return true end
    local access = g_currentMission ~= nil and g_currentMission.accessHandler or nil
    return access == nil
        or (ADS_Workshop ~= nil and ADS_Workshop.canUseServiceTools ~= nil
            and ADS_Workshop.canUseServiceTools(vehicle, player))
        or access:canPlayerAccess(vehicle, player)
end

function M.getInspectionOffset(vehicle)
    local marker = ADS_VehicleProfile.getCatalogValue(vehicle, "servicePoints.inspectionMarker")
    if marker ~= nil then return marker, marker end
    local size = vehicle.size or {}
    marker = {0, (size.height or 2) * 0.40, (size.length or 3) * 0.5}
    return marker, marker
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
    if ADS_FieldDrain ~= nil and ADS_FieldDrain.isActive(vehicle, key) then return "ads_ws_work_status_active" end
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
end

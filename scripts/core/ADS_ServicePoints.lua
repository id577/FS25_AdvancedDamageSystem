-- ==========================================================
--                      SERVICE POINTS
-- ==========================================================
-- Shared geometry and access rules for inspection, drain and filter interactions.
-- The inspection marker uses the vehicle's bounds center, including size offsets.
-- Tractor service regions keep outlets and screw-on filters inside the estimated
-- housings; lower offsets govern reach. Geometry is built once, never per frame.
-- Tractor shop categories also enable inferred geometry for custom vehicle types,
-- without changing their fluid-capacity family or hydraulic-circuit rules.
-- Articulated geometry is inferred in the components' original pose, then kept
-- component-local so steering cannot detach markers, filters or the drain stream.
-- Coolant alone refines its axle estimate from visible front cooling geometry,
-- inset into the housing; the marker and stream retain the same position.
-- Broad grille meshes use a bounded front-extent estimate; tracked machines
-- without a usable cooling reference fall back to the body nose, not track centres.
-- Harvesters expose all applicable fluids and screw-on filters in lower service
-- banks: engine/cooling on one side, transmission/separate hydraulics opposite.
-- Engine oil is a remote lower outlet suitable for a later drain hose; no hose
-- connection or hose animation is implemented here.
-- Upper-body references select side/length only: the lower service band has a
-- narrower width limit, and paired drains/filters retain longitudinal separation.
-- Valid axle geometry caps the rear service area at the rear axle plus a short
-- overhang; missing axle data retains the size-based fallback.
-- Four-wheel light vehicles use a front engine bay bounded by axles/body size,
-- refined by aggregate geometry; transmission service sits behind the engine.
-- Single-front-wheel light vehicles use the rear paired-axle bay (Ape layout).
-- Truck engine/cooling points follow front chassis geometry; transmission and
-- applicable separate hydraulic tank points remain behind the engine, not on cab nodes.
-- Wheel/skid-steer loader categories use rear bays, including models typed as
-- tractors/telehandlers. Articulated loaders anchor service to the engine frame,
-- not a separate oscillating axle. Tracked skid steers retain a size fallback.
-- Telehandlers use chassis-local side banks between the axles. Engine/cooling
-- hints select the engine side; boom branches are excluded from their search.
-- Tracked tractors derive support regions from crawler groups, inner track
-- clearance and body height, not roller radius/count. Track components resolve
-- to their parent frame so rocking tracks cannot carry service markers away.
-- Remaining powered machines use bounded aggregate hints with type/layout
-- fallbacks. Forestry service follows its motor frame or rotating upper body;
-- upper-body bounds deliberately exclude the machine's extended boom envelope.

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

local function getCrawlerSupports(vehicle, references)
    local crawlers = vehicle.spec_crawlers ~= nil and vehicle.spec_crawlers.crawlers or nil
    if crawlers == nil or next(crawlers) == nil then return nil end
    local config = ADS_Config.SERVICE_POINTS.TRACTOR_GEOMETRY.CRAWLER
    local size = vehicle.size or {}
    local root = references and references[vehicle.rootNode] or vehicle.rootNode
    local steering = vehicle.spec_articulatedAxis ~= nil and vehicle.spec_articulatedAxis.componentJoint or nil
    local function frameFor(node)
        if not references then return vehicle.rootNode end
        local indices = steering.componentIndices
        local first, second = vehicle.components[indices[1]].node, vehicle.components[indices[2]].node
        if node == first or node == second then return node end
        for _, joint in ipairs(vehicle.componentJoints or {}) do
            local a, b = vehicle.components[joint.componentIndices[1]].node, vehicle.components[joint.componentIndices[2]].node
            local parent = a == node and b or (b == node and a or nil)
            if parent == first or parent == second then return parent end
        end
    end
    local supports = {}
    for _, crawler in ipairs(crawlers) do
        local minZ, maxZ, x, frame
        for _, entry in ipairs(crawler.wheels or {}) do
            local wheel = entry.wheel
            local physics = wheel ~= nil and wheel.physics or nil
            if physics ~= nil and physics.positionZ ~= nil and wheel.node ~= nil
                and (not references or references[wheel.node] ~= nil) then
                local wx, _, wz = localToLocal(references and references[wheel.node] or wheel.node, root,
                    physics.positionX, physics.positionY, physics.positionZ)
                minZ, maxZ = math.min(minZ or wz, wz), math.max(maxZ or wz, wz)
                x, frame = wx, frameFor(wheel.node)
            end
        end
        if minZ == nil and crawler.linkNode ~= nil and crawler.linkNode ~= 0 then
            local component = vehicle:getParentComponent(crawler.linkNode)
            frame = frameFor(component)
            if frame ~= nil then
                local lx, ly, lz = localToLocal(crawler.linkNode, frame, 0, 0, 0)
                local wx, _, wz = localToLocal(references and references[frame] or frame, root, lx, ly, lz)
                x, minZ = wx, wz
                maxZ = minZ
            end
        end
        if minZ ~= nil and frame ~= nil then
            local innerWidth = math.max(config.MIN_INNER_HALF_WIDTH,
                math.abs(x) - (crawler.trackWidth or config.DEFAULT_TRACK_WIDTH) * 0.5)
            local y = (size.height or 3) * config.SUPPORT_HEIGHT_RATIO
            local function add(z)
                supports[#supports + 1] = {x = innerWidth, y = y, z = z, node = frame, radius = config.SUPPORT_RADIUS}
            end
            if #crawlers <= 2 then
                local span = maxZ - minZ
                if span < ADS_Config.SERVICE_POINTS.TRACTOR_GEOMETRY.MIN_WHEELBASE then
                    span = (size.length or 5) * config.FALLBACK_LENGTH_RATIO
                    minZ, maxZ = minZ - span * 0.5, maxZ + span * 0.5
                end
                add(minZ + span * config.LONG_TRACK_END_INSET_RATIO)
                local bodyFront = (size.length or 5) * 0.5 + (size.lengthOffset or 0) - config.ENGINE_FRONT_BODY_INSET
                add(math.max(maxZ - span * config.LONG_TRACK_END_INSET_RATIO, bodyFront))
            else
                add((minZ + maxZ) * 0.5)
            end
        end
    end
    return supports
end

local function inferGeometry(vehicle, references)
    local family = ADS_VehicleProfile.getFluidCapacityFamily(vehicle)
    if family ~= "tractor" and family ~= "heavyTractor"
        and not AdvancedDamageSystem.hasStoreCategory(AdvancedDamageSystem.getVehicleCapabilities(vehicle),
            "tractorsS", "tractorsM", "tractorsL") then return nil end

    local supports = getCrawlerSupports(vehicle, references)
    local wheels = vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels or nil
    if supports == nil and (wheels == nil or #wheels < 4) then return nil end
    local config = ADS_Config.SERVICE_POINTS.TRACTOR_GEOMETRY
    local frontY, frontZ, frontRadius, rearY, rearZ, rearRadius, halfTrack, frontNode, rearNode
    for _, wheel in ipairs(supports or wheels) do
        local physics = wheel.physics
        if supports ~= nil or (physics ~= nil and physics.positionZ ~= nil and physics.radius ~= nil and physics.radius > 0
            and wheel.node ~= nil and wheel.node ~= 0 and (references == nil or references[wheel.node] ~= nil)) then
            local x, y, z
            local radius
            if supports ~= nil then
                x, y, z, radius = wheel.x, wheel.y, wheel.z, wheel.radius
            else
                x, y, z = localToLocal(references and references[wheel.node] or wheel.node,
                    references and references[vehicle.rootNode] or vehicle.rootNode,
                    physics.positionX, physics.positionY, physics.positionZ)
                radius = physics.radius
            end
            if frontZ == nil or z > frontZ then
                frontY, frontZ, frontRadius = y, z, radius
                frontNode = wheel.node
            end
            if rearZ == nil or z < rearZ then
                rearY, rearZ, rearRadius = y, z, radius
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
        if coolingZ == nil and supports ~= nil then
            -- Track centres describe running gear, not the end of the hood.
            -- With no cooling hint, use the body nose for coolant only.
            local size = vehicle.size or {}
            local noseZ = (size.length or 6) * 0.5 + (size.lengthOffset or 0) - config.COOLANT.BODY_FRONT_INSET
            coolingX, coolingY, coolingZ = localToLocal(references and references[vehicle.rootNode] or vehicle.rootNode,
                references and references[coolingNode] or coolingNode, 0, frontY, noseZ)
        end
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

local function inferArticulatedGeometry(vehicle, joint, infer, includeAxles)
    local components, indices = vehicle.components, joint.componentIndices
    if components == nil or indices == nil then return nil end
    local first, second = components[indices[1]], components[indices[2]]
    if first == nil or second == nil then return nil end
    local referenceComponents = includeAxles and components or {components[1], first, second}
    local references = {}
    for _, component in ipairs(referenceComponents) do
        if component.originalTranslation == nil or component.originalRotation == nil then return nil end
    end
    -- Temporary reference nodes avoid reading a steered/saved pose as construction
    -- geometry. They are discarded immediately; only local offsets are cached.
    for _, component in ipairs(referenceComponents) do
        if references[component.node] == nil then
            local node = createTransformGroup("adsServiceReference")
            link(getRootNode(), node)
            setTranslation(node, unpack(component.originalTranslation))
            setRotation(node, unpack(component.originalRotation))
            references[component.node] = node
        end
    end
    local geometry = infer(vehicle, references)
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

local function inferLightVehicleGeometry(vehicle)
    local config = ADS_Config.SERVICE_POINTS.LIGHT_VEHICLE_GEOMETRY
    local frontZ, rearZ, axleY, radius, rearY, rearRadius, frontX, rearX, halfTrack
    local wheels = vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels or {}
    -- Three-wheel road machines need their paired axle's bay, not the front fork.
    if #wheels < 3 then return nil end
    for _, wheel in ipairs(wheels) do
        local physics = wheel.physics
        if physics ~= nil and physics.positionZ ~= nil and physics.radius ~= nil and physics.radius > 0
            and wheel.node ~= nil and wheel.node ~= 0 then
            local x, y, z = localToLocal(wheel.node, vehicle.rootNode,
                physics.positionX, physics.positionY, physics.positionZ)
            if frontZ == nil or z > frontZ then frontZ, axleY, radius, frontX = z, y, physics.radius, x end
            if rearZ == nil or z < rearZ then rearZ, rearY, rearRadius, rearX = z, y, physics.radius, x end
            if math.abs(x) > 0.01 then halfTrack = math.min(halfTrack or math.huge, math.abs(x)) end
        end
    end
    if frontZ == nil or halfTrack == nil or frontZ - rearZ < config.MIN_WHEELBASE then return nil end
    local wheelbase = frontZ - rearZ
    local size = vehicle.size or {}
    if #wheels == 3 and math.abs(frontX) < halfTrack * config.TRICYCLE_SINGLE_WHEEL_TRACK_RATIO
        and math.abs(rearX) >= halfTrack * config.TRICYCLE_SINGLE_WHEEL_TRACK_RATIO then
        local bodyRear = -(size.length or config.DEFAULT_LENGTH) * 0.5 + (size.lengthOffset or 0) + config.TRICYCLE_BODY_INSET
        local bayZ = math.max(bodyRear, rearZ + config.TRICYCLE_ENGINE_AXLE_OFFSET)
        local side = math.min(halfTrack * config.FILTER_HALF_TRACK_RATIO, config.FILTER_SIDE_MAX)
        local function rearPoint(x, z, heightRatio)
            return {x, rearY + rearRadius * heightRatio, math.max(bodyRear, math.min(z, rearZ + wheelbase * 0.5))}
        end
        local geometry = {drains = {}, markers = {}, filters = {}}
        geometry.markers.motorOil = rearPoint(side, bayZ, config.OIL_HEIGHT_RADIUS_RATIO)
        geometry.markers.coolant = rearPoint(-side, bayZ, config.COOLANT_HEIGHT_RADIUS_RATIO)
        geometry.markers.transmissionHydraulicOil = rearPoint(0, bayZ - config.MIN_DRAIN_SEPARATION,
            config.TRANSMISSION_HEIGHT_RADIUS_RATIO)
        for key, marker in pairs(geometry.markers) do
            geometry.drains[key] = {marker[1], marker[2] - config.REACH_HEIGHT_OFFSET, marker[3]}
        end
        geometry.filters.oilFilter = rearPoint(side, bayZ, config.FILTER_HEIGHT_RADIUS_RATIO)
        geometry.filters.fuelFilter = rearPoint(-side, bayZ, config.FILTER_HEIGHT_RADIUS_RATIO)
        geometry.filters.transmissionHydraulicOilFilter = rearPoint(side, bayZ - config.MIN_DRAIN_SEPARATION,
            config.FILTER_HEIGHT_RADIUS_RATIO)
        return geometry
    end
    local bodyFront = (size.length or config.DEFAULT_LENGTH) * 0.5 + (size.lengthOffset or 0) - config.BODY_FRONT_INSET
    local minZ = frontZ - wheelbase * config.ENGINE_REAR_WHEELBASE_RATIO
    local maxZ = math.max(minZ + config.MIN_DRAIN_SEPARATION,
        math.min(bodyFront, frontZ + radius * config.FRONT_RADIUS_RATIO))
    local function clampZ(z) return math.max(minZ, math.min(z, maxZ)) end
    local _, _, engineZ = ADS_VehicleProfile.getRoadServicePosition(vehicle, "engine", minZ, maxZ, config)
    local _, _, coolingZ = ADS_VehicleProfile.getRoadServicePosition(vehicle, "cooling", minZ, maxZ + config.COOLANT_INSET, config)
    engineZ = math.max(minZ, math.min(engineZ or frontZ - wheelbase * config.ENGINE_AXLE_REAR_RATIO,
        maxZ - config.MIN_DRAIN_SEPARATION))
    coolingZ = math.min(maxZ, math.max(clampZ((coolingZ or maxZ + config.COOLANT_INSET) - config.COOLANT_INSET),
        engineZ + config.MIN_DRAIN_SEPARATION))
    local side = math.min(halfTrack * config.FILTER_HALF_TRACK_RATIO, config.FILTER_SIDE_MAX)
    local function point(x, z, heightRatio)
        return {x, axleY + radius * heightRatio, clampZ(z)}
    end
    local geometry = {drains = {}, markers = {}, filters = {}}
    geometry.markers.motorOil = point(0, engineZ, config.OIL_HEIGHT_RADIUS_RATIO)
    geometry.markers.coolant = point(0, coolingZ, config.COOLANT_HEIGHT_RADIUS_RATIO)
    local transmissionMinZ = frontZ - wheelbase * config.TRANSMISSION_REAR_WHEELBASE_RATIO
    local transmissionMaxZ = engineZ - config.MIN_DRAIN_SEPARATION
    local _, _, transmissionZ = ADS_VehicleProfile.getRoadServicePosition(vehicle,
        "transmission", transmissionMinZ, engineZ, config)
    transmissionZ = math.max(transmissionMinZ, math.min(transmissionZ
        or frontZ - wheelbase * config.TRANSMISSION_AXLE_REAR_RATIO, transmissionMaxZ))
    geometry.markers.transmissionHydraulicOil = {0, axleY + radius * config.TRANSMISSION_HEIGHT_RADIUS_RATIO, transmissionZ}
    for key, marker in pairs(geometry.markers) do
        geometry.drains[key] = {marker[1], marker[2] - config.REACH_HEIGHT_OFFSET, marker[3]}
    end
    geometry.filters.oilFilter = point(side, engineZ - config.FILTER_LONGITUDINAL_OFFSET, config.FILTER_HEIGHT_RADIUS_RATIO)
    geometry.filters.fuelFilter = point(-side, engineZ + config.FILTER_LONGITUDINAL_OFFSET, config.FILTER_HEIGHT_RADIUS_RATIO)
    geometry.filters.transmissionHydraulicOilFilter = {side,
        axleY + radius * config.FILTER_HEIGHT_RADIUS_RATIO, transmissionZ}
    return geometry
end

local function inferTruckGeometry(vehicle)
    local config = ADS_Config.SERVICE_POINTS.TRUCK_GEOMETRY
    local wheels = vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels or {}
    if #wheels < 4 then return nil end
    local frontZ, rearZ, axleY, radius, halfTrack
    for _, wheel in ipairs(wheels) do
        local physics = wheel.physics
        if physics ~= nil and physics.positionZ ~= nil and physics.radius ~= nil and physics.radius > 0
            and wheel.node ~= nil and wheel.node ~= 0 then
            local x, y, z = localToLocal(wheel.node, vehicle.rootNode,
                physics.positionX, physics.positionY, physics.positionZ)
            if frontZ == nil or z > frontZ then frontZ, axleY, radius = z, y, physics.radius end
            rearZ = math.min(rearZ or z, z)
            if math.abs(x) > 0.01 then halfTrack = math.min(halfTrack or math.huge, math.abs(x)) end
        end
    end
    if frontZ == nil or halfTrack == nil or frontZ - rearZ < config.MIN_WHEELBASE then return nil end
    local size = vehicle.size or {}
    local bodyFront = (size.length or config.DEFAULT_LENGTH) * 0.5 + (size.lengthOffset or 0) - config.BODY_INSET
    local frontLimit = math.min(bodyFront, frontZ + config.ENGINE_FRONT_METERS)
    local rearLimit = math.max(rearZ, frontZ - config.TRANSMISSION_REAR_METERS)
    local function clamp(z) return math.max(rearLimit, math.min(z, frontLimit)) end
    local engineMinZ = math.max(rearLimit, frontZ - config.ENGINE_REAR_METERS)
    local _, _, engineZ = ADS_VehicleProfile.getRoadServicePosition(vehicle, "engine", engineMinZ, frontLimit, config)
    local _, _, coolingZ = ADS_VehicleProfile.getRoadServicePosition(vehicle, "cooling", engineMinZ, bodyFront, config)
    engineZ = math.max(engineMinZ, math.min(engineZ or frontZ - config.ENGINE_AXLE_REAR_METERS,
        frontLimit - config.MIN_POINT_SEPARATION))
    coolingZ = math.min(frontLimit, math.max((coolingZ or bodyFront) - config.COOLANT_INSET,
        engineZ + config.MIN_POINT_SEPARATION))
    local _, _, transmissionZ = ADS_VehicleProfile.getRoadServicePosition(vehicle, "transmission", rearLimit, engineZ, config)
    transmissionZ = math.max(rearLimit, math.min(transmissionZ or frontZ - config.TRANSMISSION_AXLE_REAR_METERS,
        engineZ - config.MIN_POINT_SEPARATION))
    local hydraulicX, _, hydraulicZ = ADS_VehicleProfile.getRoadServicePosition(vehicle, "hydraulic", rearLimit, engineMinZ, config)
    hydraulicZ = clamp(hydraulicZ or frontZ - config.HYDRAULIC_AXLE_REAR_METERS)
    local side = math.min(halfTrack * config.FILTER_HALF_TRACK_RATIO, config.FILTER_SIDE_MAX)
    local tankSide = math.min(halfTrack * config.HYDRAULIC_SIDE_HALF_TRACK_RATIO,
        (size.width or config.DEFAULT_WIDTH) * 0.5 - config.BODY_INSET)
    if hydraulicX ~= nil and hydraulicX < 0 then tankSide = -tankSide end
    local function point(x, z, heightRatio)
        return {x, axleY + radius * heightRatio, clamp(z)}
    end
    local geometry = {drains = {}, markers = {}, filters = {}}
    geometry.markers.motorOil = point(0, engineZ, config.SERVICE_HEIGHT_RADIUS_RATIO)
    geometry.markers.coolant = point(0, coolingZ, config.SERVICE_HEIGHT_RADIUS_RATIO)
    geometry.markers.transmissionHydraulicOil = point(0, transmissionZ, config.SERVICE_HEIGHT_RADIUS_RATIO)
    geometry.markers.hydraulicOil = point(tankSide, hydraulicZ, config.SERVICE_HEIGHT_RADIUS_RATIO)
    for key, marker in pairs(geometry.markers) do
        geometry.drains[key] = {marker[1], marker[2] - config.REACH_HEIGHT_OFFSET, marker[3]}
    end
    geometry.filters.oilFilter = point(side, engineZ - config.FILTER_LONGITUDINAL_OFFSET, config.FILTER_HEIGHT_RADIUS_RATIO)
    geometry.filters.fuelFilter = point(-side, engineZ + config.FILTER_LONGITUDINAL_OFFSET, config.FILTER_HEIGHT_RADIUS_RATIO)
    geometry.filters.transmissionHydraulicOilFilter = point(side, transmissionZ, config.FILTER_HEIGHT_RADIUS_RATIO)
    geometry.filters.hydraulicOilFilter = point(tankSide, hydraulicZ, config.FILTER_HEIGHT_RADIUS_RATIO)
    return geometry
end

local function inferLoaderGeometry(vehicle, references)
    local config = ADS_Config.SERVICE_POINTS.LOADER_GEOMETRY
    local root = references and references[vehicle.rootNode] or vehicle.rootNode
    local rearZ, rearNode, rearLocalZ
    for _, wheel in ipairs(vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels or {}) do
        local physics = wheel.physics
        if physics ~= nil and physics.positionZ ~= nil and physics.radius ~= nil and physics.radius > 0
            and wheel.node ~= nil and wheel.node ~= 0 and (references == nil or references[wheel.node] ~= nil) then
            local _, _, z = localToLocal(references and references[wheel.node] or wheel.node, root,
                physics.positionX, physics.positionY, physics.positionZ)
            if rearZ == nil or z < rearZ then rearZ, rearNode, rearLocalZ = z, wheel.node, physics.positionZ end
        end
    end
    -- The rear axle identifies the engine frame, never the oscillating axle or
    -- front boom on a rigid skid steer. Tracked loaders use their chassis root.
    local node = references and rearNode or vehicle.rootNode
    if references ~= nil and rearNode ~= nil then
        local steering = vehicle.spec_articulatedAxis.componentJoint
        local first, second = vehicle.components[steering.componentIndices[1]].node,
            vehicle.components[steering.componentIndices[2]].node
        if rearNode ~= first and rearNode ~= second then
            -- Rear wheels can belong to a third, oscillating axle component.
            -- Keep service on its parent frame, not on that rolling axle.
            for _, joint in ipairs(vehicle.componentJoints or {}) do
                if joint ~= steering then
                    local a, b = vehicle.components[joint.componentIndices[1]].node,
                        vehicle.components[joint.componentIndices[2]].node
                    local frame = a == rearNode and b or (b == rearNode and a or nil)
                    if frame == first or frame == second then
                        local _, _, z = localToLocal(references[rearNode], references[frame], 0, 0, rearLocalZ)
                        rearLocalZ = z
                        node = frame
                        break
                    end
                end
            end
            if node == rearNode then return nil end
        end
    end
    if node == nil then return nil end
    local size = vehicle.size or {}
    local length, width, height = size.length or config.DEFAULT_LENGTH,
        size.width or config.DEFAULT_WIDTH, size.height or config.DEFAULT_HEIGHT
    local axleZ = references and rearLocalZ or rearZ or length * config.FALLBACK_AXLE_LENGTH_RATIO
    local rearLimit = axleZ - config.REAR_AXLE_OVERHANG
    local frontLimit = axleZ + config.BAY_FRONT_AXLE_OFFSET
    local function clamp(z) return math.max(rearLimit, math.min(z, frontLimit)) end
    local function hint(aggregate)
        local _, _, z = ADS_VehicleProfile.getLoaderServicePosition(vehicle, node, aggregate, rearLimit, frontLimit)
        return z
    end
    local engineZ = math.max(rearLimit + config.MIN_POINT_SEPARATION,
        clamp(hint("engine") or axleZ - config.ENGINE_AXLE_REAR_OFFSET))
    local coolingZ = math.min(clamp(hint("cooling") or rearLimit), engineZ - config.MIN_POINT_SEPARATION)
    local transmissionZ = math.max(clamp(hint("transmission") or frontLimit), engineZ + config.MIN_POINT_SEPARATION)
    transmissionZ = clamp(transmissionZ)
    local hydraulicZ = clamp(hint("hydraulic") or axleZ + config.MIN_POINT_SEPARATION)
    local y = math.max(config.MIN_SERVICE_HEIGHT, math.min(height * config.SERVICE_HEIGHT_RATIO, config.MAX_SERVICE_HEIGHT))
    local side = math.max(0, math.min(width * config.HALF_WIDTH_RATIO, config.HALF_WIDTH_MAX,
        width * 0.5 - config.BODY_INSET))
    local function point(x, z, filter)
        return {x, y + (filter and config.FILTER_HEIGHT_OFFSET or 0), clamp(z), node = node}
    end
    local geometry = {drains = {}, markers = {}, filters = {}}
    geometry.markers.motorOil = point(0, engineZ)
    geometry.markers.coolant = point(0, coolingZ)
    geometry.markers.transmissionHydraulicOil = point(-side, transmissionZ)
    geometry.markers.hydraulicOil = point(side, hydraulicZ)
    for key, marker in pairs(geometry.markers) do
        geometry.drains[key] = {marker[1], marker[2] - config.REACH_HEIGHT_OFFSET, marker[3], node = node}
    end
    geometry.filters.oilFilter = point(side, engineZ - config.FILTER_LONGITUDINAL_OFFSET, true)
    geometry.filters.fuelFilter = point(-side, engineZ + config.FILTER_LONGITUDINAL_OFFSET, true)
    geometry.filters.transmissionHydraulicOilFilter = point(-side, transmissionZ, true)
    geometry.filters.hydraulicOilFilter = point(side, hydraulicZ, true)
    return geometry
end

local function inferTelehandlerGeometry(vehicle)
    local config = ADS_Config.SERVICE_POINTS.TELEHANDLER_GEOMETRY
    local size = vehicle.size or {}
    local width, height, length = size.width or config.DEFAULT_WIDTH,
        size.height or config.DEFAULT_HEIGHT, size.length or config.DEFAULT_LENGTH
    local rearZ, frontZ
    for _, wheel in ipairs(vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels or {}) do
        local physics = wheel.physics
        if physics ~= nil and physics.positionZ ~= nil and physics.radius ~= nil and physics.radius > 0
            and wheel.node ~= nil and wheel.node ~= 0 then
            local _, _, z = localToLocal(wheel.node, vehicle.rootNode,
                physics.positionX, physics.positionY, physics.positionZ)
            rearZ, frontZ = math.min(rearZ or z, z), math.max(frontZ or z, z)
        end
    end
    if rearZ == nil or frontZ - rearZ < config.MIN_WHEELBASE then
        rearZ, frontZ = length * config.FALLBACK_REAR_LENGTH_RATIO, length * config.FALLBACK_FRONT_LENGTH_RATIO
    end
    local minZ, maxZ = rearZ + config.AXLE_INSET, frontZ - config.AXLE_INSET
    local function clamp(z) return math.max(minZ, math.min(z, maxZ)) end
    local function hint(aggregate)
        return ADS_VehicleProfile.getLoaderServicePosition(vehicle, vehicle.rootNode, aggregate, minZ, maxZ, config)
    end
    local engineX, _, engineZ = hint("engine")
    local coolingX, _, coolingZ = hint("cooling")
    local _, _, hydraulicZ = hint("hydraulic")
    local _, _, transmissionZ = hint("transmission")
    local sideX = engineX ~= nil and math.abs(engineX) > config.BODY_INSET and engineX or coolingX
    local side = sideX ~= nil and math.abs(sideX) > config.BODY_INSET
        and (sideX > 0 and 1 or -1) or config.DEFAULT_ENGINE_SIDE
    engineZ = clamp(engineZ or rearZ + (frontZ - rearZ) * config.ENGINE_WHEELBASE_RATIO)
    coolingZ = clamp(coolingZ or engineZ - config.MIN_POINT_SEPARATION)
    if math.abs(engineZ - coolingZ) < config.MIN_POINT_SEPARATION then
        engineZ = math.min(maxZ, coolingZ + config.MIN_POINT_SEPARATION)
        coolingZ = math.max(minZ, engineZ - config.MIN_POINT_SEPARATION)
    end
    transmissionZ = clamp(transmissionZ or rearZ + (frontZ - rearZ) * config.TRANSMISSION_WHEELBASE_RATIO)
    hydraulicZ = clamp(hydraulicZ or rearZ + (frontZ - rearZ) * config.HYDRAULIC_WHEELBASE_RATIO)
    if math.abs(transmissionZ - hydraulicZ) < config.MIN_POINT_SEPARATION then
        transmissionZ = math.min(maxZ, hydraulicZ + config.MIN_POINT_SEPARATION)
        hydraulicZ = math.max(minZ, transmissionZ - config.MIN_POINT_SEPARATION)
    end
    local halfWidth = math.max(0, math.min(width * config.HALF_WIDTH_RATIO, config.HALF_WIDTH_MAX,
        width * 0.5 - config.BODY_INSET))
    local y = math.max(config.MIN_SERVICE_HEIGHT, math.min(height * config.SERVICE_HEIGHT_RATIO, config.MAX_SERVICE_HEIGHT))
    local function point(sign, z, filter)
        return {sign * halfWidth, y + (filter and config.FILTER_HEIGHT_OFFSET or 0), clamp(z)}
    end
    local geometry = {drains = {}, markers = {}, filters = {}}
    geometry.markers.motorOil = point(side, engineZ)
    geometry.markers.coolant = point(side, coolingZ)
    geometry.markers.transmissionHydraulicOil = point(-side, transmissionZ)
    geometry.markers.hydraulicOil = point(-side, hydraulicZ)
    for key, marker in pairs(geometry.markers) do
        geometry.drains[key] = {marker[1], marker[2] - config.REACH_HEIGHT_OFFSET, marker[3]}
    end
    geometry.filters.oilFilter = point(side, engineZ, true)
    local fuelZ = math.min(maxZ, engineZ + config.MIN_POINT_SEPARATION)
    local oilZ = math.max(minZ, fuelZ - config.MIN_POINT_SEPARATION)
    geometry.filters.oilFilter[3] = oilZ
    geometry.filters.fuelFilter = point(side, fuelZ, true)
    geometry.filters.transmissionHydraulicOilFilter = point(-side, transmissionZ, true)
    geometry.filters.hydraulicOilFilter = point(-side, hydraulicZ, true)
    return geometry
end

local function inferMachineGeometry(vehicle, kind, forestry)
    local config = ADS_Config.SERVICE_POINTS.MACHINE_GEOMETRY
    local size = vehicle.size or {}
    local width, height, length = size.width or config.DEFAULT_WIDTH,
        size.height or config.DEFAULT_HEIGHT, size.length or config.DEFAULT_LENGTH
    local root = vehicle.rootNode
    local platform
    if forestry then
        -- A visual upper-body node can rotate independently of the physical
        -- chassis component. Do not attach these points to its parent tracks.
        local stack, count = {}, 0
        for _, component in ipairs(vehicle.components or {}) do stack[#stack + 1] = component.node end
        if #stack == 0 then stack[1] = root end
        while #stack > 0 and count < config.MAX_SCAN_NODES do
            local node = table.remove(stack)
            count = count + 1
            local name = string.lower(getName(node) or "")
            if getVisibility(node) and (name == "bodyyrot" or name == "bodymainroty" or name == "upperbody"
                or name == "superstructure" or name == "turntable") then
                platform = node
                break
            end
            if getVisibility(node) and not name:find("interior", 1, true) then
                for i = getNumOfChildren(node) - 1, 0, -1 do stack[#stack + 1] = getChildAt(node, i) end
            end
        end
    end
    local frame = platform or root
    local steering = vehicle.spec_articulatedAxis ~= nil and vehicle.spec_articulatedAxis.componentJoint or nil
    if platform == nil and steering ~= nil then
        local first = vehicle.components[steering.componentIndices[1]].node
        local second = vehicle.components[steering.componentIndices[2]].node
        local function hasAggregate(node, aggregate)
            local _, _, _, reference = ADS_VehicleProfile.getLoaderServicePosition(vehicle, node, aggregate,
                -config.MAX_FRAME_BAY_LENGTH, config.MAX_FRAME_BAY_LENGTH, config)
            return reference ~= nil
        end
        if hasAggregate(first, "engine") then frame = first
        elseif hasAggregate(second, "engine") then frame = second
        elseif kind:find("forwarder", 1, true) or kind:find("skidder", 1, true) then frame = first
        else frame = second end
    end
    local minZ, maxZ, y
    if platform ~= nil then
        minZ, maxZ, y = config.PLATFORM_REAR_LIMIT, config.PLATFORM_FRONT_LIMIT, config.PLATFORM_SERVICE_HEIGHT
    elseif steering ~= nil then
        local centreZ, count = 0, 0
        for _, wheel in ipairs(vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels or {}) do
            local node = wheel.node
            local belongs = node == frame
            if not belongs then
                for _, joint in ipairs(vehicle.componentJoints or {}) do
                    if joint ~= steering then
                    local a, b = vehicle.components[joint.componentIndices[1]].node, vehicle.components[joint.componentIndices[2]].node
                    if (a == frame and b == node) or (b == frame and a == node) then belongs = true; break end
                    end
                end
            end
            local physics = wheel.physics
            if belongs and physics ~= nil and physics.positionZ ~= nil then
                local _, _, z = localToLocal(node, frame, physics.positionX, physics.positionY, physics.positionZ)
                centreZ, count = centreZ + z, count + 1
            end
        end
        centreZ = count > 0 and centreZ / count or 0
        local span = math.max(config.MIN_BAY_LENGTH, math.min(length * config.FRAME_BAY_LENGTH_RATIO, config.MAX_FRAME_BAY_LENGTH))
        minZ, maxZ = centreZ - span * 0.5, centreZ + span * 0.5
        y = math.max(config.MIN_SERVICE_HEIGHT, math.min(height * config.SERVICE_HEIGHT_RATIO, config.MAX_SERVICE_HEIGHT))
    else
        minZ = (size.lengthOffset or 0) - length * 0.5 + config.BODY_INSET
        maxZ = (size.lengthOffset or 0) + length * 0.5 - config.BODY_INSET
        y = math.max(config.MIN_SERVICE_HEIGHT, math.min(height * config.SERVICE_HEIGHT_RATIO, config.MAX_SERVICE_HEIGHT))
    end
    local function clamp(z) return math.max(minZ, math.min(z, maxZ)) end
    local function hint(aggregate)
        return ADS_VehicleProfile.getLoaderServicePosition(vehicle, frame, aggregate, minZ, maxZ, config)
    end
    local ex, _, ez = hint("engine")
    local cx, _, cz = hint("cooling")
    local _, _, tz = hint("transmission")
    local _, _, hz = hint("hydraulic")
    local span = maxZ - minZ
    local frontEngine = kind:find("sprayer", 1, true) or kind:find("manure", 1, true)
        or kind:find("forwarder", 1, true) or kind:find("skidder", 1, true) or kind:find("rice", 1, true)
    ez = clamp(ez or (frontEngine and maxZ - span * config.ENGINE_POSITION_RATIO or minZ + span * config.ENGINE_POSITION_RATIO))
    cz = clamp(cz or ez - config.MIN_POINT_SEPARATION)
    if math.abs(cz - ez) < config.MIN_POINT_SEPARATION then
        ez = math.min(maxZ, cz + config.MIN_POINT_SEPARATION)
        cz = math.max(minZ, ez - config.MIN_POINT_SEPARATION)
    end
    tz, hz = clamp(tz or minZ + span * config.TRANSMISSION_POSITION_RATIO), clamp(hz or minZ + span * config.HYDRAULIC_POSITION_RATIO)
    if math.abs(tz - hz) < config.MIN_POINT_SEPARATION then
        tz = math.min(maxZ, hz + config.MIN_POINT_SEPARATION)
        hz = math.max(minZ, tz - config.MIN_POINT_SEPARATION)
    end
    local sideX = ex ~= nil and math.abs(ex) > config.BODY_INSET and ex or cx
    local sign = (sideX or -1) > 0 and 1 or -1
    local side = math.max(0, math.min(width * config.HALF_WIDTH_RATIO, config.HALF_WIDTH_MAX, width * 0.5 - config.BODY_INSET))
    local function point(s, z, filter)
        return {s * side, y + (filter and config.FILTER_HEIGHT_OFFSET or 0), clamp(z), node = frame}
    end
    local geometry = {drains = {}, markers = {}, filters = {}}
    geometry.markers.motorOil, geometry.markers.coolant = point(sign, ez), point(sign, cz)
    geometry.markers.transmissionHydraulicOil, geometry.markers.hydraulicOil = point(-sign, tz), point(-sign, hz)
    for key, marker in pairs(geometry.markers) do
        geometry.drains[key] = {marker[1], marker[2] - config.REACH_HEIGHT_OFFSET, marker[3], node = frame}
    end
    local fuelZ = math.min(maxZ, ez + config.MIN_POINT_SEPARATION)
    geometry.filters.oilFilter = point(sign, math.max(minZ, fuelZ - config.MIN_POINT_SEPARATION), true)
    geometry.filters.fuelFilter = point(sign, fuelZ, true)
    geometry.filters.transmissionHydraulicOilFilter, geometry.filters.hydraulicOilFilter = point(-sign, tz, true), point(-sign, hz, true)
    return geometry
end

local function getInferredGeometry(vehicle)
    local geometry = inferredGeometry[vehicle]
    if geometry == nil then
        local family = ADS_VehicleProfile.getFluidCapacityFamily(vehicle)
        local joint = vehicle.spec_articulatedAxis ~= nil and vehicle.spec_articulatedAxis.componentJoint or nil
        local capabilities = AdvancedDamageSystem.getVehicleCapabilities(vehicle)
        local loader = AdvancedDamageSystem.hasStoreCategory(capabilities,
            "frontLoaderVehicles", "wheelLoaderVehicles", "skidSteerVehicles")
        local kind = string.lower(tostring(capabilities ~= nil and (capabilities.resolvedVehicleType or capabilities.baseVehicleType)
            or vehicle.typeName or ""))
        local forestry = AdvancedDamageSystem.hasStoreCategory(capabilities, "forestryHarvesters", "forestryForwarders", "forestryExcavators", "forestryMisc")
            or kind:find("excavator", 1, true) or kind:find("woodharvester", 1, true) or kind:find("forwarder", 1, true)
            or kind:find("feller", 1, true) or kind:find("skidder", 1, true)
        if loader then
            if joint ~= nil then
                geometry = inferArticulatedGeometry(vehicle, joint, inferLoaderGeometry, true) or false
            else
                geometry = inferLoaderGeometry(vehicle) or false
            end
        elseif AdvancedDamageSystem.hasStoreCategory(capabilities, "teleLoaderVehicles") then
            geometry = inferTelehandlerGeometry(vehicle)
        elseif forestry then
            geometry = inferMachineGeometry(vehicle, kind, true)
        elseif vehicle.spec_motorized ~= nil and (family == "agricultural"
            or kind:find("selfpropelled", 1, true) or kind:find("balerdrivable", 1, true)) then
            geometry = inferMachineGeometry(vehicle, kind, false)
        elseif family == "harvester" then
            geometry = inferHarvesterGeometry(vehicle)
        elseif family == "light" then
            geometry = inferLightVehicleGeometry(vehicle) or false
        elseif family == "truck" then
            geometry = inferTruckGeometry(vehicle) or false
        elseif joint ~= nil then
            geometry = inferArticulatedGeometry(vehicle, joint, inferGeometry,
                vehicle.spec_crawlers ~= nil and next(vehicle.spec_crawlers.crawlers or {}) ~= nil) or false
        else
            geometry = inferGeometry(vehicle) or (vehicle.spec_motorized ~= nil and inferMachineGeometry(vehicle, kind, false)) or false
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
    marker = {size.widthOffset or 0, (size.heightOffset or 0) + (size.height or 2) * 0.5,
        size.lengthOffset or 0}
    return marker, marker
end

-- Manual inspection only reveals positions; it does not authorize draining.
function M.getInspectionFluidOffset(vehicle, key)
    if not ADS_Consumables.isConsumableApplicable(vehicle, key) then return nil end
    local marker, reach = M.getMarkerOffset(vehicle, key)
    if marker ~= nil then return marker, reach end
    local fallback = ADS_Config.SERVICE_POINTS.INSPECTION_FLUID_OFFSETS[key]
    if fallback == nil then return nil end
    local size = vehicle.size or {}
    marker = {(size.widthOffset or 0) + (size.width or 2) * fallback[1],
        (size.heightOffset or 0) + (size.height or 2) * fallback[2],
        (size.lengthOffset or 0) + (size.length or 3) * fallback[3]}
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

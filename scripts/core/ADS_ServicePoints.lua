-- ==========================================================
--                      SERVICE POINTS
-- ==========================================================
-- Shared geometry and access rules for inspection, drain and filter interactions.
-- Fastener work checks vehicle status, speed and mower engine state throughout the hold.
-- Editor IDs resolve here for both gameplay and server validation. defaultsOnly
-- keeps bundled positions but ignores personal/server edits for the requested role.
-- Saved frames are bound independently of geometry. Separation passes reserve
-- player positions first, in their working frame, without moving the original
-- data used for defaults, physical attachment nodes or separate tool approaches.
-- The same visual readings serve the local inspection and the authoritative record.
-- Engine oil uses its own MIN and near-MIN marks across inspection and service.
-- Implement findings describe exposed tools and leaks; frame wear is read from
-- its deformation effect rather than inferred from a fault or a condition band.
-- Seed drills share one service location per fitted mechanism between the wrench,
-- the point editor and nearby visual findings. Folded wings use transport access.
-- Front hoppers expose their own meter and fan, plus only the fitted packer.
-- Combined implements keep their soil tools and expose the fitted seed kit separately.
-- Test-spawned implements draw the same component-local points used by the grease gun.
-- Detachable front loader grease and inspection points follow the boom mounting frame.
-- Fluid access points for checking and filling sit higher and nearer the side of
-- the same service bay. Drain reach and outlets use their own geometry.
-- The inspection marker uses the vehicle's bounds center, including size offsets.
-- Tractor service regions keep outlets and screw-on filters inside the estimated
-- housings; lower offsets govern reach. Geometry is built once, never per frame.
-- The HUD can preview the same access geometry with a margin before actual reach.
-- Engine diagnostics use the native aggregate or the centre of its inferred bay.
-- The engine offset follows its frame and needs no service-access collision probes.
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
-- Manual-inspection points (air filter, battery, radiator, air intake and the four
-- lubrication units) resolve catalog marker -> inferred geometry.points -> body-size
-- fallback. Inferred and fallback points are kept inside the body, below a hand-reach
-- height and apart from other manual-inspection points; catalog markers are taken
-- as given. Fluid access points avoid these locations. The result is cached per vehicle.
-- The grease gun reads the same lubrication points
-- (getLubricationPointOffset) and the server measures reach from them.
-- Tractor hitch grease follows the fixed lower-link pivot on the rear frame.
-- Tractor PTO grease follows the tractor's output coupling on its own frame.
-- Tractors infer other points from the axle regions (spec section 3); name hints for battery,
-- air filter and air intake choose side and length only. Inferred points are settled
-- (body, height, separation) in construction space, before an articulated tractor's
-- points become half-frame-local, so steering at first use cannot shift them.
-- Harvesters place them in the root frame from the engine-side bank, the steered
-- axle and the front axle (feeder house). Separate harvester grease groups use
-- authored markers or confirmed body panels, with a ground approach per panel.
-- Edited grease points also accept normal hand reach to the saved marker.
-- An unloading auger with a known swivel uses its actual height and 3D reach.
-- The approach follows the signed tyre envelope, including offset duals.
-- Loaders keep their points on the engine frame (boom
-- pins on the front frame of an articulated loader); telehandlers use the root frame.
-- Trucks and light vehicles place them in the root frame around their service bays.
-- Other machines and forestry keep them on the drains' service frame (a rotating
-- platform carries all of its points), bounded in that frame's own box.
-- vehicle.size is authored by the vehicle's modder and may reserve room for a folded
-- auger or an open platform. Automatic points of powered machines are therefore also
-- checked against the machine's own collision (keepOnBody) and pulled back onto it. A
-- visible marker also needs a surface at its own height: beside a recess or under a
-- side panel it moves to the panel instead of hanging in the air.
-- Catalog and player positions, real joints and articulated frames are left alone.
-- The blow gun's air outlet (getAirSupplyOffset) uses the red trailer supply coupling
-- or, without one, the engine-side body side; it exists only on machines with service air.
-- The block heater uses a root-local socket. Only the automatic position needs
-- a client-side chassis probe. Edited positions also determine cable reach.
-- Deep inferred markers follow the panel at their own height, or stay at the
-- inferred part on a miss. Only ground reach follows tyres and the size envelope.
-- Single-offset consumers also get the reach anchor via marker.exteriorReach.
-- Deep inferred points can expose a separate interaction anchor at the accessible
-- side of the machine. On tractors with inferred axle geometry, visual checks keep
-- their marker at the service bay and can also use the side anchor for reach.
-- The underlying service geometry still defines spill and outlet positions.
-- Tillage grease markers use exact I3D mappings when available, otherwise
-- folding/turnover pivots and ground-driven working organs. Folding points
-- prefer reachable pivots on the central frame. Offsets follow the support
-- rather than the rotating part itself.
-- Automatic header points probe the rear frame once per geometry cache.
-- Plugs, filter seats and grease markers share the physical frame geometry.
-- Separate approach points keep the service tools within reach from the ground.
-- Headers keep reachable fill, drain, grease, filter and fastener points on
-- their own frame while the attached combine supplies the inspection menu.
-- Working-part grease follows a mapped shaft support or a catalog position
-- independently of the rotating soil bearings on tillage implements.
-- Inspection requests and simplified header drains share the same bounds check.

ADS_ServicePoints = ADS_ServicePoints or {}
local M = ADS_ServicePoints
local RATCHET_TYPE = (g_currentModName or "") .. ".adsRatchet"
M.MOTOR_OIL = "motorOil"
M.DRAIN_KEYS = {"motorOil", "coolant", "transmissionHydraulicOil", "hydraulicOil"}
M.HEADER_FLUID_KEYS = {"gearOil", "hydraulicOil"}
M.HAND_KEYS = {"inspection"}
M.IMPLEMENT_FASTENERS_KEY = "implementFasteners"
M.IMPLEMENT_FASTENERS_KEYS = {"implementFasteners"}
M.RATCHET_KEYS = {"motorOil", "coolant", "transmissionHydraulicOil", "hydraulicOil", "gearOil", "implementFasteners"}
-- The grease gun uses these keys across powered vehicles and tillage implements.
M.LUBRICATION_POINT_KEYS = {"chassisLubrication", "hitchLubrication", "loaderLubrication", "workUnitLubrication",
    "implementJointLubrication", "implementBearingLubrication", "implementChainLubrication", "ptoLubrication"}
local standardPointKeys = {"airFilter", "battery", "radiator", "airIntake",
    "chassisLubrication", "hitchLubrication", "loaderLubrication", "workUnitLubrication"}
local harvestGreaseKeys = {"harvestDriveLubrication", "harvestProcessingLubrication", "harvestUnloadingLubrication"}
local harvestGreaseIndex = {}
M.INSPECTION_POINT_KEYS = {unpack(standardPointKeys)}
M.INSPECTION_POINT_KEYS[#M.INSPECTION_POINT_KEYS + 1] = "ptoLubrication"
for index, key in ipairs(harvestGreaseKeys) do
    M.LUBRICATION_POINT_KEYS[#M.LUBRICATION_POINT_KEYS + 1] = key
    M.INSPECTION_POINT_KEYS[#M.INSPECTION_POINT_KEYS + 1] = key
    harvestGreaseIndex[key] = index
end
-- Cooling and intake rows exist only where the machine needs blow-out cleaning,
-- exactly as in the inspection window.
local blowOutPointKeys = {radiator = true, airIntake = true}
local drainCatalogPaths, fluidAccessCatalogPaths = {}, {}
for _, key in ipairs(M.DRAIN_KEYS) do
    drainCatalogPaths[key] = "servicePoints." .. key .. "Drain"
    fluidAccessCatalogPaths[key] = "servicePoints." .. key .. "Fill"
end
drainCatalogPaths.gearOil = "servicePoints.gearOilDrain"
fluidAccessCatalogPaths.gearOil = "servicePoints.gearOilFill"
local pointCatalogPaths = {}
for _, key in ipairs(M.INSPECTION_POINT_KEYS) do
    pointCatalogPaths[key] = "servicePoints." .. key .. "Marker"
end

local inferredGeometry = setmetatable({}, {__mode = "k"})
local exteriorAccessCache = setmetatable({}, {__mode = "k"})

-- Use the root frame to compare an offset with the chassis envelope.
local function getRootPosition(vehicle, offset)
    local node = offset.node
    if node == nil or node == vehicle.rootNode or localToLocal == nil then return offset[1], offset[2], offset[3] end
    return localToLocal(node, vehicle.rootNode, offset[1], offset[2], offset[3])
end

local function isTractor(vehicle, family)
    return family == "tractor" or family == "heavyTractor"
        or AdvancedDamageSystem.hasStoreCategory(AdvancedDamageSystem.getVehicleCapabilities(vehicle),
            "tractorsS", "tractorsM", "tractorsL")
end

local function getTractorPtoOutlet(vehicle, references)
    local spec = vehicle.spec_powerTakeOffs
    local root = vehicle.rootNode
    local outlet, rearZ
    local outputs = vehicle.spec_AdvancedDamageSystem.externalPtoOutputs
    for _, output in ipairs(spec ~= nil and spec.outputPowerTakeOffs or {}) do
        local node = output.outputNode
        if node ~= nil and node ~= 0 and (not outputs or outputs[output]) then
            local component = vehicle.getParentComponent ~= nil and vehicle:getParentComponent(node) or root
            if component ~= nil and component ~= 0 then
                local x, y, z = localToLocal(node, component, 0, 0, 0)
                local ref = references ~= nil and references[component] or nil
                local _, _, rootZ = localToLocal(ref or component, ref ~= nil and references[root] or root, x, y, z)
                if rearZ == nil or rootZ < rearZ then
                    outlet, rearZ = {x, y, z, node = component}, rootZ
                end
            end
        end
    end
    return outlet
end

-- ==========================================================
--          MANUAL INSPECTION POINT PLACEMENT HELPERS
-- ==========================================================

local SEPARATION_STEP = 0.05 -- m, search step when a point has to move apart

local function isPointApplicable(vehicle, key)
    if blowOutPointKeys[key] then
        local spec = vehicle.spec_AdvancedDamageSystem
        return spec and spec.adsVehicleCapabilities and spec.adsVehicleCapabilities.requiresBlowOut == true
    end
    -- Lubrication keys carry their capability inside the consumable rule.
    return ADS_Consumables.isConsumableApplicable(vehicle, key)
end

local function getSavedPositions(vehicle)
    local overrides = ADS_ServicePointOverrides
    if overrides and overrides.getSavedPositions then return overrides.getSavedPositions(vehicle) end
end

local function createConstructionReference(component)
    local node = createTransformGroup("adsServiceReference")
    link(getRootNode(), node)
    setTranslation(node, unpack(component.originalTranslation))
    setRotation(node, unpack(component.originalRotation))
    return node
end

-- Called only while building a layout. Do not query point geometry from here:
-- an automatic marker can depend on the very layout being built. Reserve a
-- finding even while hidden: a fault can appear after layout without a rebuild.
local function reserveSavedPositions(vehicle, occupied, frame, references)
    local saved = getSavedPositions(vehicle)
    if saved == nil then return end
    local zones
    local function applicable(point)
        local family, key = point.family, point.key
        if family == "finding" or (family == "manual" and key == "inspection") then return true end
        if family == "air" then return ADS_VehicleProfile.hasServiceAir and ADS_VehicleProfile.hasServiceAir(vehicle) end
        if family == "electrical" then
            return ADS_VehicleProfile.hasEngineBlockHeater and ADS_VehicleProfile.hasEngineBlockHeater(vehicle)
        end
        if family == "fuel" then
            return ADS_FieldServiceSkid and select(2, ADS_FieldServiceSkid.getDieselTank(vehicle)) ~= nil
        end
        if family == "zone" then
            zones = zones or (ADS_Maintenance and ADS_Maintenance.getInspectionZones(vehicle)) or {}
            for _, zone in ipairs(zones) do if zone.id == key then return true end end
        elseif family ~= nil then
            return isPointApplicable(vehicle, key)
        end
    end
    frame = frame or vehicle.rootNode
    for id, point in pairs(saved) do
        if applicable(point) then
            local node, target = point.node, frame
            local x, y, z = point[1], point[2], point[3]
            if references ~= nil then
                -- Compare half-frames in the straight construction pose, even
                -- when the saved node is a child of a moving component.
                if node ~= point.component then x, y, z = localToLocal(node, point.component, x, y, z) end
                -- A wheeled tractor normally needs only its two half-frames.
                -- Add an independent axle only if an edit actually uses it.
                if references[point.component] == nil then
                    for _, component in ipairs(vehicle.components) do
                        if component.node == point.component and component.originalTranslation and component.originalRotation then
                            references[point.component] = createConstructionReference(component)
                            break
                        end
                    end
                end
                node, target = references[point.component], references[frame]
            end
            if node ~= nil and target ~= nil then
                if node ~= target then x, y, z = localToLocal(node, target, x, y, z) end
                local separation = harvestGreaseIndex[point.key] and ADS_Config.SERVICE_POINTS.HARVEST_LUBRICATION_ACCESS.MIN_GREASE_SEPARATION
                    or ADS_Config.SERVICE_POINTS.POINT_MIN_SEPARATION
                local family = point.family
                local shared = family == "manual" or family == "grease" or family == "fluid" or family == "fasteners"
                occupied[#occupied + 1] = {x, y, z, savedKey = shared and point.key, savedId = id, separation = separation}
            end
        end
    end
    return saved
end

local function hasSavedInspection(saved, key)
    return saved ~= nil and (saved["manual/" .. key .. "/marker"] or saved["grease/" .. key .. "/check"])
end

local function isClearOfPoints(x, y, z, occupied, minSquared, key)
    for _, other in ipairs(occupied) do
        local dx, dy, dz = x - other[1], y - other[2], z - other[3]
        if (key == nil or other.savedKey ~= key) and dx * dx + dy * dy + dz * dz < minSquared then return false end
    end
    return true
end

-- Smallest shift along z, in the body, that clears every occupied point.
local function findClearZ(x, y, z, occupied, minSquared, minZ, maxZ, key)
    if isClearOfPoints(x, y, z, occupied, minSquared, key) then return z, true end
    for step = 1, math.ceil((maxZ - minZ) / SEPARATION_STEP) do
        for sign = 1, -1, -2 do
            local candidate = z + sign * step * SEPARATION_STEP
            if candidate >= minZ and candidate <= maxZ and isClearOfPoints(x, y, candidate, occupied, minSquared, key) then
                return candidate, true
            end
        end
    end
    return z, false
end

-- Body box for manual points in the root frame. vehicle.size is measured in the
-- root frame at load, which is also the construction frame of articulated machines.
local function getPointLimits(vehicle)
    local config = ADS_Config ~= nil and ADS_Config.SERVICE_POINTS or {}
    local size = vehicle.size or {}
    local width, height, length = size.width or 2, size.height or 2, size.length or 3
    local centerX, bottomY, centerZ = size.widthOffset or 0, size.heightOffset or 0, size.lengthOffset or 0
    local inset = config.POINT_BODY_INSET or 0.2
    local limits = {width = width, height = height, length = length,
        centerX = centerX, bottomY = bottomY, centerZ = centerZ,
        minX = centerX - width * 0.5 + inset, maxX = centerX + width * 0.5 - inset,
        minZ = centerZ - length * 0.5 + inset, maxZ = centerZ + length * 0.5 - inset,
        maxY = bottomY + (config.POINT_MAX_HEIGHT_ABOVE_GROUND or 1.8)}
    if limits.minX > limits.maxX then limits.minX, limits.maxX = centerX, centerX end
    if limits.minZ > limits.maxZ then limits.minZ, limits.maxZ = centerZ, centerZ end
    return limits
end

-- Inferring families settle their manual points in construction space, before any
-- conversion to a component frame: inside the body, below hand-reach height and
-- apart from the fluid markers and from each other. Component-local points are not
-- moved again later (that would depend on the current steering pose); root-frame
-- points pass the same rules once more for applicability-aware separation.
local function settleInferredPoints(vehicle, points, occupied, limits, references, frame)
    local saved = reserveSavedPositions(vehicle, occupied, frame, references)
    limits = limits or getPointLimits(vehicle)
    local separation = ADS_Config.SERVICE_POINTS.POINT_MIN_SEPARATION
    local minSquared = separation * separation
    for _, key in ipairs(standardPointKeys) do
        local point = points[key]
        if point ~= nil then
            local x = math.max(limits.minX, math.min(point[1], limits.maxX))
            local y = math.min(point[2], limits.maxY)
            local z = math.max(limits.minZ, math.min(point[3], limits.maxZ))
            local clearZ, clear = findClearZ(x, y, z, occupied, minSquared, limits.minZ, limits.maxZ, key)
            point.shifts = {width = x - point[1], height = y - point[2], length = z - point[3],
                separation = clearZ - z, separationFailed = not clear}
            point[1], point[2], point[3] = x, y, clearZ
            if not hasSavedInspection(saved, key) then occupied[#occupied + 1] = {x, y, clearZ} end
        end
    end
end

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

-- Tractor manual-inspection points (spec section 3), in the same construction space
-- as the drains. Name hints (battery, air filter, air intake) select side and length
-- only; heights always follow the axle regions. f carries the axle estimate.
local function inferTractorPoints(vehicle, references, f)
    local config = ADS_Config.SERVICE_POINTS.TRACTOR_GEOMETRY
    local definitions = config.POINTS
    local regions = f.regions
    local root = vehicle.rootNode
    local refRoot = references and references[root] or root
    local size = vehicle.size or {}
    local bodyFront = (size.length or 6) * 0.5 + (size.lengthOffset or 0)
    local midZ = (f.frontZ + f.rearZ) * 0.5

    -- Scanned on the region's own frame (the half-frame of an articulated tractor),
    -- then expressed in construction space like the cooling reference.
    local function findHint(service, regionName, minZ, maxZ, minHeightRatio)
        if ADS_VehicleProfile.getTractorServicePosition == nil then return nil end
        local node = references and regions[regionName][5] or root
        local refNode = references and references[node] or node
        local _, _, low = localToLocal(refRoot, refNode, 0, f.frontY, minZ)
        local _, _, high = localToLocal(refRoot, refNode, 0, f.frontY, maxZ)
        local x, y, z = ADS_VehicleProfile.getTractorServicePosition(vehicle, node, service,
            math.min(low, high), math.max(low, high), references ~= nil, minHeightRatio)
        if x == nil then return nil end
        return localToLocal(refNode, refRoot, x, y, z)
    end
    local function along(regionName, fraction)
        local region = regions[regionName]
        return region[1] + (region[2] - region[1]) * fraction
    end
    local function above(regionName, ratio)
        local region = regions[regionName]
        return region[3] + region[4] * ratio
    end
    local function sideOf(hintX, fallback)
        if hintX ~= nil and math.abs(hintX) > 0.05 then return hintX > 0 and 1 or -1 end
        return fallback < 0 and -1 or 1
    end

    local points = {}
    -- The engine bay runs from the cab (front edge of the transmission region) to the nose.
    local cabZ = along("transmission", 1)

    local d = definitions.airFilter
    local hintX, _, hintZ = findHint("airFilter", "engine", cabZ, bodyFront)
    local filterSide = sideOf(hintX, d[2])
    points.airFilter = {filterSide * math.abs(d[2]) * f.halfWidth, above("engine", d[4]), hintZ or along("engine", d[3])}

    -- The pre-cleaner sits on the air filter's side unless it has its own hint.
    d = definitions.airIntake
    hintX, _, hintZ = findHint("airIntake", "engine", cabZ, bodyFront)
    points.airIntake = {sideOf(hintX, filterSide) * math.abs(d[2]) * f.halfWidth, above("engine", d[4]),
        hintZ or along("engine", d[3])}

    -- The grille face, a little inside the cooling reference, not the hood centre.
    d = definitions.radiator
    local radiatorY, radiatorZ = above("engine", d[4]), along("engine", d[3])
    if f.coolingZ ~= nil then
        radiatorZ = f.coolingZ
        if f.coolingFound then radiatorY = f.coolingY end
    end
    points.radiator = {0, radiatorY, math.max(regions.engine[1], radiatorZ - config.POINT_RADIATOR_INSET)}

    -- Cab step by default; a hint may put it anywhere along the body (front batteries).
    d = definitions.battery
    hintX, _, hintZ = findHint("battery", "transmission", f.rearZ - f.rearRadius, bodyFront, 0)
    local batterySide = sideOf(hintX, d[2])
    points.battery = {batterySide * math.abs(d[2]) * f.halfWidth, above("transmission", d[4]),
        hintZ or along("transmission", d[3])}
    if hintZ ~= nil and hintZ >= midZ then points.battery.region = "engine" end

    -- Lubrication sits on the real unit; lateral fractions are of the half track.
    d = definitions.chassisLubrication -- front axle kingpin
    points.chassisLubrication = {sideOf(nil, d[2]) * math.abs(d[2]) * f.halfTrack,
        f.frontY + f.frontRadius * d[4], f.frontZ}

    -- The implement coupling is between the moving hook ends. Use it only to
    -- select the rear linkage, then locate the pin in the construction pose.
    local function hitchPosition(node)
        if node == nil or node == 0 then return end
        if references == nil then return localToLocal(node, root, 0, 0, 0) end
        local component = vehicle.getParentComponent and vehicle:getParentComponent(node)
        if references[component] ~= nil then
            return localToLocal(references[component], refRoot, localToLocal(node, component, 0, 0, 0))
        end
    end
    local hitchZ, arm
    local joints = vehicle.spec_attacherJoints ~= nil and vehicle.spec_attacherJoints.attacherJoints or nil
    local implementType = AttacherJoints ~= nil and AttacherJoints.JOINTTYPE_IMPLEMENT or nil
    if type(joints) == "table" and implementType ~= nil then
        for _, joint in ipairs(joints) do
            if joint.jointType == implementType then
                local _, _, z = hitchPosition(joint.jointTransform)
                if z ~= nil and z < midZ and (hitchZ == nil or z < hitchZ) then
                    hitchZ, arm = z, joint.bottomArm
                end
            end
        end
    end
    -- Without reference nodes the game adjusts arm width by translation.
    -- In that case use the common hinge axis and the configured pin spacing.
    local pin
    if arm ~= nil then
        local x, y, z
        if arm.armLeftReferenceNode and arm.armRightReferenceNode then
            x, y, z = hitchPosition(arm.armLeft)
        end
        if z == nil then
            x, y, z = hitchPosition(arm.rotationNode)
            if x ~= nil then x = x + config.POINT_HITCH_SIDE_OFFSET end
        end
        if z ~= nil and z < midZ then pin = {x, y, z, hitchPivot = true, shifts = {}} end
    end
    if pin == nil then
        local z = f.rearZ - f.rearRadius * config.POINT_HITCH_FALLBACK_REAR_RADIUS_RATIO
        points.hitchLubrication = {config.POINT_HITCH_SIDE_OFFSET, f.rearY + f.rearRadius * definitions.hitchLubrication[4],
            hitchZ and math.max(z, hitchZ) or z}
    end

    -- Loader bracket: middle of the wheelbase, on the side away from the battery.
    d = definitions.loaderLubrication
    points.loaderLubrication = {-batterySide * math.abs(d[2]) * f.halfTrack,
        f.frontY + f.frontRadius * d[4], f.rearZ + (f.frontZ - f.rearZ) * d[3]}

    local occupied = {}
    for _, marker in pairs(f.markers) do occupied[#occupied + 1] = {marker[1], marker[2], marker[3]} end
    if pin ~= nil and not hasSavedInspection(getSavedPositions(vehicle), "hitchLubrication") then
        occupied[#occupied + 1] = pin
    end
    settleInferredPoints(vehicle, points, occupied, nil, references)
    if pin ~= nil then points.hitchLubrication = pin end
    return points
end

local function inferGeometry(vehicle, references)
    local family = ADS_VehicleProfile.getFluidCapacityFamily(vehicle)
    if not isTractor(vehicle, family) then return nil end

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
        -- A real cooling mesh gives the radiator its height; the body-nose fallback below does not.
        local coolingFound = coolingZ ~= nil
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
        local constructionCooling = {}
        if coolingZ ~= nil then
            constructionCooling = {localToLocal(references and references[coolingNode] or coolingNode,
                references and references[vehicle.rootNode] or vehicle.rootNode, coolingX, coolingY, coolingZ)}
        end
        geometry.points = inferTractorPoints(vehicle, references, {regions = regions, markers = geometry.markers,
            frontY = frontY, frontZ = frontZ, frontRadius = frontRadius, rearY = rearY, rearZ = rearZ,
            rearRadius = rearRadius, halfTrack = halfTrack, halfWidth = halfWidth,
            coolingY = constructionCooling[2], coolingZ = constructionCooling[3], coolingFound = coolingFound})
        if references ~= nil then
            if frontNode == rearNode then return nil end
            for _, points in pairs(geometry) do
                for key, point in pairs(points) do
                    -- geometry.points (manual-inspection points) has no drain or filter
                    -- definition; config.POINTS gives its region, or this would index nil.
                    local definition = config.DRAINS[key] or config.FILTERS[key] or config.POINTS[key]
                    local node = regions[point.region or definition[1]][5]
                    point[1], point[2], point[3] = localToLocal(references[vehicle.rootNode], references[node],
                        point[1], point[2], point[3])
                    point.node = node
                end
            end
        end
        -- Fillers use the same housing width as the drains and filters. Store it
        -- after the conversion loop, which visits only groups of point offsets.
        local engine = regions.engine
        local engineY = frontY + frontRadius * config.FILTER_HEIGHT_RADIUS_RATIO
        local engineZ = (engine[1] + engine[2]) * 0.5
        if references ~= nil then
            geometry.engine = {localToLocal(references[vehicle.rootNode], references[frontNode], 0, engineY, engineZ)}
            geometry.engine.node = frontNode
        else
            geometry.engine = {0, engineY, engineZ}
        end
        geometry.tractorBodyHalfWidth = halfWidth
        geometry.ptoOutlet = getTractorPtoOutlet(vehicle, references)
        return geometry
    end
end

local function getFluidFallback(vehicle, key)
    local fallback = ADS_Config.SERVICE_POINTS.INSPECTION_FLUID_OFFSETS[key]
    if fallback == nil then return nil end
    local size = vehicle.size or {}
    return {(size.widthOffset or 0) + (size.width or 2) * fallback[1],
        (size.heightOffset or 0) + (size.height or 2) * fallback[2],
        (size.lengthOffset or 0) + (size.length or 3) * fallback[3]}
end

local function buildFluidAccessPoints(vehicle, geometry, references, inspectionPoints)
    local config = ADS_Config.SERVICE_POINTS
    local access = config.FLUID_ACCESS
    local limits = getPointLimits(vehicle)
    local root = vehicle.rootNode
    local points, occupied = {}, {}
    local saved = getSavedPositions(vehicle)
    local reservedByFrame = saved and {}
    local function add(point, fluid)
        if fluid and saved and saved["fluid/" .. fluid .. "/check"] and saved["fluid/" .. fluid .. "/fill"] then return end
        occupied[#occupied + 1] = point
    end
    for _, key in ipairs(standardPointKeys) do
        local entry = inspectionPoints and inspectionPoints[key]
        local offset
        if entry ~= nil then
            if entry.applicable then offset = entry.marker end
        else
            offset = ADS_VehicleProfile.getCatalogValue(vehicle, pointCatalogPaths[key])
                or (geometry and geometry.points and geometry.points[key])
        end
        if offset and not hasSavedInspection(saved, key) then add(offset) end
    end
    for _, key in ipairs(M.DRAIN_KEYS) do
        local offset = ADS_VehicleProfile.getCatalogValue(vehicle, fluidAccessCatalogPaths[key])
        if offset ~= nil then
            points[key] = {marker = offset, source = "catalog"}
            add(offset, key)
        end
    end
    for _, key in ipairs(M.DRAIN_KEYS) do
        if points[key] == nil then
            local seed = geometry and geometry.markers[key]
            local source = seed and "inferred" or "fallback"
            seed = seed or getFluidFallback(vehicle, key)
            local frame = seed.node or root
            local origin = references and references[frame] or frame
            local rootReference = references and references[root] or root
            local frameY = frame == root and 0 or select(2, localToLocal(origin, rootReference, 0, 0, 0))
            local maxY = limits.bottomY + math.max(0, math.min(access.MAX_HEIGHT, limits.height - config.POINT_BODY_INSET)) - frameY
            local targetY = math.min(limits.bottomY + access.TARGET_HEIGHT - frameY, maxY)
            local y = math.min(maxY, math.max(seed[2], math.min(seed[2] + access.MAX_LIFT, targetY)))
            local tractorHalfWidth = geometry and geometry.tractorBodyHalfWidth
            local centerX = frame == root and limits.centerX or 0
            if tractorHalfWidth then
                -- Match the axle-derived housing's centre in the point's own frame.
                centerX = seed[1] - tractorHalfWidth * config.TRACTOR_GEOMETRY.DRAINS[key][2]
            end
            local relativeX = seed[1] - centerX
            local defaultSide = (key == "motorOil" or key == "transmissionHydraulicOil") and 1 or -1
            local side = relativeX == 0 and defaultSide or (relativeX > 0 and 1 or -1)
            local halfWidth = (limits.maxX - limits.minX) * 0.5
            if tractorHalfWidth then halfWidth = math.min(halfWidth, tractorHalfWidth) end
            local x = centerX + side * math.min(halfWidth, math.max(math.abs(relativeX),
                math.min(halfWidth * access.BODY_HALF_WIDTH_RATIO, math.abs(relativeX) + access.MAX_SIDE_SHIFT)))
            local z = seed[3]
            local minZ, maxZ = z - access.MAX_LENGTH_SHIFT, z + access.MAX_LENGTH_SHIFT
            if frame == root then
                z = math.max(limits.minZ, math.min(z, limits.maxZ))
                minZ, maxZ = math.max(limits.minZ, z - access.MAX_LENGTH_SHIFT), math.min(limits.maxZ, z + access.MAX_LENGTH_SHIFT)
            end
            local nearby = {}
            for _, other in ipairs(occupied) do
                local otherFrame = other.node or root
                if otherFrame == frame then
                    nearby[#nearby + 1] = other
                elseif references ~= nil and references[otherFrame] ~= nil and references[frame] ~= nil then
                    nearby[#nearby + 1] = {localToLocal(references[otherFrame], origin, other[1], other[2], other[3])}
                end
            end
            if saved then
                if reservedByFrame[frame] == nil then
                    reservedByFrame[frame] = {}
                    reserveSavedPositions(vehicle, reservedByFrame[frame], frame, references)
                end
                for _, other in ipairs(reservedByFrame[frame]) do nearby[#nearby + 1] = other end
            end
            local clearZ, clear = findClearZ(x, y, z, nearby, config.POINT_MIN_SEPARATION^2, minZ, maxZ, key)
            local offset = {x, y, clearZ, node = seed.node}
            points[key] = {marker = offset, source = source, shifts = {
                width = x - seed[1], height = y - seed[2], separation = clearZ - z, separationFailed = not clear
            }}
            add(offset, key)
        end
    end
    return points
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
            references[component.node] = createConstructionReference(component)
        end
    end
    local geometry = infer(vehicle, references)
    if geometry ~= nil then
        geometry.fluidAccess = buildFluidAccessPoints(vehicle, geometry, references)
        if geometry.ptoOutlet and getSavedPositions(vehicle) then
            geometry.ptoReservations = {}
            reserveSavedPositions(vehicle, geometry.ptoReservations, geometry.ptoOutlet.node, references)
        end
    end
    for _, node in pairs(references) do delete(node) end
    return geometry
end

-- Harvester manual-inspection points (spec section 3). Root frame, like the lower
-- service bank: the engine side carries cooling, intake, air filter and battery; the
-- steered axle and the feeder house carry the grease points. c holds the bank layout.
local function inferHarvesterPoints(vehicle, c, geometry)
    local config = ADS_Config.SERVICE_POINTS.HARVESTER_GEOMETRY
    local points = config.POINTS
    local root = vehicle.rootNode
    local size = vehicle.size or {}
    local maxY = (size.heightOffset or 0) + ADS_Config.SERVICE_POINTS.POINT_MAX_HEIGHT_ABOVE_GROUND
    local upperX = math.max(0, math.min(c.width * points.UPPER_SIDE_WIDTH_RATIO, c.width * 0.5 - config.BODY_INSET_METERS))
    local lowerX = math.max(0, math.min(c.width * config.SERVICE_SIDE_WIDTH_RATIO, config.LOWER_BODY_HALF_WIDTH_MAX,
        c.width * 0.5 - config.BODY_INSET_METERS))
    local function hint(service)
        if ADS_VehicleProfile.getHarvesterServicePosition == nil then return nil end
        local x, _, z = ADS_VehicleProfile.getHarvesterServicePosition(vehicle, service)
        return x, z
    end
    local function sideOf(x, fallback)
        if x ~= nil and math.abs(x) > config.BODY_INSET_METERS then return x > 0 and 1 or -1 end
        return fallback
    end

    local result = {}
    -- Rotary screen high on the engine side; the radiator sits just below it.
    local intakeX, intakeZ = hint("airIntake")
    local intakeSide = sideOf(intakeX, c.side)
    local intakeY = math.min(c.height * points.AIR_INTAKE_HEIGHT_RATIO, maxY)
    result.airIntake = {intakeSide * upperX, intakeY, intakeZ or c.engineZ}
    result.radiator = {intakeSide * upperX, intakeY - points.RADIATOR_BELOW_INTAKE, c.coolantZ}
    local filterX, filterZ = hint("airFilter")
    result.airFilter = {sideOf(filterX, c.side) * upperX, math.min(c.height * points.AIR_FILTER_HEIGHT_RATIO, maxY),
        filterZ or (c.engineZ - points.AIR_FILTER_REAR_OFFSET)}
    -- Low at the front edge of the engine bay, next to the ladder platform.
    local batteryX, batteryZ = hint("battery")
    result.battery = {sideOf(batteryX, c.side) * lowerX,
        math.max(points.MIN_BATTERY_HEIGHT, c.serviceY - points.BATTERY_BELOW_SERVICE_HEIGHT), batteryZ or c.maxZ}

    -- Axles: the steered one (usually rear) carries the kingpins, the front one the feeder house.
    local steered, front
    for _, wheel in ipairs(vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels or {}) do
        local physics = wheel.physics
        if physics ~= nil and physics.positionZ ~= nil and physics.radius ~= nil and physics.radius > 0
            and wheel.node ~= nil and wheel.node ~= 0 then
            local x, y, z = localToLocal(wheel.node, root, physics.positionX, physics.positionY, physics.positionZ)
            local entry = {x = math.abs(x), y = y, z = z, radius = physics.radius}
            if front == nil or z > front.z + 0.01 then front = entry
            elseif math.abs(z - front.z) <= 0.01 and entry.x > 0.01 then front.x = math.min(front.x, entry.x) end
            if (physics.rotSpeed or 0) ~= 0 or (physics.rotMax or 0) ~= 0 then
                if steered == nil or z < steered.z - 0.01 then steered = entry
                elseif math.abs(z - steered.z) <= 0.01 and entry.x > 0.01 then steered.x = math.min(steered.x, entry.x) end
            end
        end
    end
    if steered == nil and c.rearAxleZ ~= nil then
        for _, wheel in ipairs(vehicle.spec_wheels.wheels) do
            local physics = wheel.physics
            if physics ~= nil and physics.positionZ ~= nil and wheel.node ~= nil and wheel.node ~= 0 then
                local x, y, z = localToLocal(wheel.node, root, physics.positionX, physics.positionY, physics.positionZ)
                if math.abs(z - c.rearAxleZ) <= 0.01 and (steered == nil or math.abs(x) < steered.x) then
                    steered = {x = math.abs(x), y = y, z = z, radius = physics.radius}
                end
            end
        end
    end
    if steered ~= nil then
        result.chassisLubrication = {c.side * steered.x * points.KINGPIN_TRACK_RATIO, steered.y, steered.z}
    else
        result.chassisLubrication = {c.side * lowerX, c.serviceY * 0.6, c.minZ}
    end
    local feederX = -c.side * math.max(0, math.min(points.FEEDER_HALF_WIDTH, c.width * 0.5 - config.BODY_INSET_METERS))
    if front ~= nil and (steered == nil or front.z > steered.z) then
        result.workUnitLubrication = {feederX, front.y + front.radius * points.FEEDER_PIVOT_HEIGHT_RADIUS_RATIO,
            front.z + front.radius * points.FEEDER_PIVOT_FRONT_RADIUS_RATIO}
    else
        result.workUnitLubrication = {feederX, c.serviceY, c.length * points.FEEDER_FALLBACK_LENGTH_RATIO}
    end

    local occupied = {}
    for _, marker in pairs(geometry.markers) do
        local node = marker.node
        if node ~= nil and node ~= root then
            occupied[#occupied + 1] = {localToLocal(node, root, marker[1], marker[2], marker[3])}
        else
            occupied[#occupied + 1] = {marker[1], marker[2], marker[3]}
        end
    end
    settleInferredPoints(vehicle, result, occupied)
    return result
end

local function inferHarvesterGeometry(vehicle)
    local config = ADS_Config.SERVICE_POINTS.HARVESTER_GEOMETRY
    local size = vehicle.size or {}
    local width, height, length = size.width or config.DEFAULT_WIDTH,
        size.height or config.DEFAULT_HEIGHT, size.length or config.DEFAULT_LENGTH
    local serviceY = math.max(config.MIN_SERVICE_HEIGHT, math.min(height * config.SERVICE_HEIGHT_RATIO, config.MAX_SERVICE_HEIGHT))
    local engineX, engineY, engineZ, engineNode = ADS_VehicleProfile.getHarvesterServicePosition(vehicle, "engine")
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
    local bayZ = engineZ or length * config.ENGINE_LENGTH_RATIO
    local engineOffset
    if engineY ~= nil or rearAxleZ ~= nil or size.length ~= nil then
        local frame = engineNode or vehicle.rootNode
        local x = engineX or side * width * config.POINTS.UPPER_SIDE_WIDTH_RATIO * 0.5
        local y = engineY or height * config.POINTS.AIR_FILTER_HEIGHT_RATIO
        engineOffset = {localToLocal(vehicle.rootNode, frame, x, y, bayZ)}
        engineOffset.node = frame
    end
    engineZ = clampZ(bayZ)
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
    local geometry = {drains = {}, markers = {}, filters = {}, engine = engineOffset}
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
    geometry.points = inferHarvesterPoints(vehicle, {side = side, width = width, height = height, length = length,
        serviceY = serviceY, engineZ = engineZ, coolantZ = coolantZ, minZ = minZ, maxZ = maxZ,
        rearAxleZ = rearAxleZ}, geometry)
    return geometry
end

-- Road machines (trucks, light vehicles): name hints in the root frame give side and length.
local function getRoadPointHint(vehicle, aggregate, minZ, maxZ, config)
    if ADS_VehicleProfile.getRoadServicePosition == nil then return nil end
    local x, _, z = ADS_VehicleProfile.getRoadServicePosition(vehicle, aggregate, minZ, maxZ, config)
    return x, z
end

local function getHintSide(x, fallback, deadZone)
    if x ~= nil and math.abs(x) > (deadZone or 0.05) then return x > 0 and 1 or -1 end
    return fallback
end

-- Rearmost attacher joint behind midZ (any type: trailer hitch, fifth wheel), root frame.
local function findRearJointPosition(vehicle, midZ)
    local joints = vehicle.spec_attacherJoints ~= nil and vehicle.spec_attacherJoints.attacherJoints or nil
    local bestX, bestY, bestZ
    for _, joint in ipairs(type(joints) == "table" and joints or {}) do
        local transform = joint.jointTransform
        if transform ~= nil and transform ~= 0 then
            local x, y, z = localToLocal(transform, vehicle.rootNode, 0, 0, 0)
            if z < midZ and (bestZ == nil or z < bestZ) then bestX, bestY, bestZ = x, y, z end
        end
    end
    return bestX, bestY, bestZ
end

local function settleRootPoints(vehicle, points, geometry)
    local occupied = {}
    for _, marker in pairs(geometry.markers) do occupied[#occupied + 1] = {marker[1], marker[2], marker[3]} end
    settleInferredPoints(vehicle, points, occupied)
    return points
end

-- Light vehicles (spec section 3): engine-bay corners for battery and air filter, the
-- grille for radiator and intake (shown only where blow-out applies). c is the bay.
local function inferLightVehiclePoints(vehicle, c, geometry)
    local config = ADS_Config.SERVICE_POINTS.LIGHT_VEHICLE_GEOMETRY
    local points = config.POINTS
    local size = vehicle.size or {}
    local corner = math.max(0, math.min(c.halfTrack * points.CORNER_HALF_TRACK_RATIO,
        (size.width or config.DEFAULT_WIDTH) * 0.5 - points.BODY_SIDE_INSET))
    local batteryX, batteryZ = getRoadPointHint(vehicle, "battery", c.minZ, c.maxZ, config)
    local batterySide = getHintSide(batteryX, -1)
    local filterX, filterZ = getRoadPointHint(vehicle, "airFilter", c.minZ, c.maxZ, config)
    local function clampZ(z) return math.max(c.minZ, math.min(z, c.maxZ)) end
    local result = {}
    result.battery = {batterySide * corner, c.axleY + c.radius * points.BATTERY_HEIGHT_RADIUS_RATIO,
        clampZ(batteryZ or c.grilleZ - c.direction * points.CORNER_INSET)}
    result.airFilter = {getHintSide(filterX, -batterySide) * corner, c.axleY + c.radius * points.AIR_FILTER_HEIGHT_RADIUS_RATIO,
        clampZ(filterZ or c.engineZ)}
    result.radiator = {0, c.axleY + c.radius * points.RADIATOR_HEIGHT_RADIUS_RATIO, c.grilleZ}
    result.airIntake = {corner * points.INTAKE_SIDE_RATIO, c.axleY + c.radius * points.INTAKE_HEIGHT_RADIUS_RATIO, c.grilleZ}
    return settleRootPoints(vehicle, result, geometry)
end

-- Trucks (spec section 3): battery box on the frame opposite the hydraulic tank, air
-- filter behind the cab, kingpins of the front axle and the rear coupling.
local function inferTruckPoints(vehicle, c, geometry)
    local config = ADS_Config.SERVICE_POINTS.TRUCK_GEOMETRY
    local points = config.POINTS
    local size = vehicle.size or {}
    local outer = math.max(0, (size.width or config.DEFAULT_WIDTH) * 0.5 - config.BODY_INSET)
    local batteryX, batteryZ = getRoadPointHint(vehicle, "battery", c.rearLimit, c.frontLimit, config)
    local batterySide = getHintSide(batteryX, c.tankSide >= 0 and -1 or 1)
    local filterX, filterZ = getRoadPointHint(vehicle, "airFilter", c.rearLimit, c.frontLimit, config)
    local frameTop = c.axleY + c.radius * points.FRAME_TOP_RADIUS_RATIO
    local result = {}
    result.battery = {batterySide * math.min(math.abs(c.tankSide), outer), frameTop, batteryZ or c.transmissionZ}
    result.airFilter = {getHintSide(filterX, -batterySide) * outer, frameTop + points.AIR_FILTER_ABOVE_FRAME,
        filterZ or (c.engineZ - points.AIR_FILTER_BEHIND_ENGINE)}
    result.chassisLubrication = {c.frontHalfTrack * points.KINGPIN_TRACK_RATIO, c.axleY, c.frontZ}
    local jointX, jointY, jointZ = findRearJointPosition(vehicle, (c.frontZ + c.rearZ) * 0.5)
    if jointZ ~= nil then
        result.hitchLubrication = {jointX + points.HITCH_SIDE_OFFSET, jointY, jointZ}
    else
        result.hitchLubrication = {points.HITCH_SIDE_OFFSET, frameTop, c.rearZ - c.rearRadius * points.HITCH_FALLBACK_REAR_RADIUS_RATIO}
    end
    return settleRootPoints(vehicle, result, geometry)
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
        geometry.engine = rearPoint(0, bayZ, config.FILTER_HEIGHT_RADIUS_RATIO)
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
        -- Rear bay: the grille faces backwards, at the body's rear end.
        geometry.points = inferLightVehiclePoints(vehicle, {halfTrack = halfTrack, axleY = rearY, radius = rearRadius,
            minZ = bodyRear, maxZ = rearZ + wheelbase * 0.5, engineZ = bayZ, grilleZ = bodyRear, direction = -1}, geometry)
        return geometry
    end
    local bodyFront = (size.length or config.DEFAULT_LENGTH) * 0.5 + (size.lengthOffset or 0) - config.BODY_FRONT_INSET
    local minZ = frontZ - wheelbase * config.ENGINE_REAR_WHEELBASE_RATIO
    local maxZ = math.max(minZ + config.MIN_DRAIN_SEPARATION,
        math.min(bodyFront, frontZ + radius * config.FRONT_RADIUS_RATIO))
    local function clampZ(z) return math.max(minZ, math.min(z, maxZ)) end
    local engineX, engineY, engineZ = ADS_VehicleProfile.getRoadServicePosition(vehicle, "engine", minZ, maxZ, config)
    local _, _, coolingZ = ADS_VehicleProfile.getRoadServicePosition(vehicle, "cooling", minZ, maxZ + config.COOLANT_INSET, config)
    local engineOffset = {engineX or 0, engineY or axleY + radius * config.FILTER_HEIGHT_RADIUS_RATIO,
        clampZ(engineZ or frontZ - wheelbase * config.ENGINE_AXLE_REAR_RATIO)}
    engineZ = math.max(minZ, math.min(engineZ or frontZ - wheelbase * config.ENGINE_AXLE_REAR_RATIO,
        maxZ - config.MIN_DRAIN_SEPARATION))
    coolingZ = math.min(maxZ, math.max(clampZ((coolingZ or maxZ + config.COOLANT_INSET) - config.COOLANT_INSET),
        engineZ + config.MIN_DRAIN_SEPARATION))
    local side = math.min(halfTrack * config.FILTER_HALF_TRACK_RATIO, config.FILTER_SIDE_MAX)
    local function point(x, z, heightRatio)
        return {x, axleY + radius * heightRatio, clampZ(z)}
    end
    local geometry = {drains = {}, markers = {}, filters = {}, engine = engineOffset}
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
    geometry.points = inferLightVehiclePoints(vehicle, {halfTrack = halfTrack, axleY = axleY, radius = radius,
        minZ = minZ, maxZ = maxZ, engineZ = engineZ, grilleZ = maxZ, direction = 1}, geometry)
    return geometry
end

local function inferTruckGeometry(vehicle)
    local config = ADS_Config.SERVICE_POINTS.TRUCK_GEOMETRY
    local wheels = vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels or {}
    if #wheels < 4 then return nil end
    local frontZ, rearZ, axleY, radius, halfTrack, rearRadius, frontHalfTrack
    for _, wheel in ipairs(wheels) do
        local physics = wheel.physics
        if physics ~= nil and physics.positionZ ~= nil and physics.radius ~= nil and physics.radius > 0
            and wheel.node ~= nil and wheel.node ~= 0 then
            local x, y, z = localToLocal(wheel.node, vehicle.rootNode,
                physics.positionX, physics.positionY, physics.positionZ)
            if frontZ == nil or z > frontZ + 0.01 then
                frontZ, axleY, radius, frontHalfTrack = z, y, physics.radius, math.abs(x)
            elseif math.abs(z - frontZ) <= 0.01 and math.abs(x) > 0.01 then
                frontHalfTrack = math.min(frontHalfTrack, math.abs(x))
            end
            if rearZ == nil or z < rearZ then rearZ, rearRadius = z, physics.radius end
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
    local engineX, engineY, engineZ = ADS_VehicleProfile.getRoadServicePosition(vehicle, "engine", engineMinZ, frontLimit, config)
    local _, _, coolingZ = ADS_VehicleProfile.getRoadServicePosition(vehicle, "cooling", engineMinZ, bodyFront, config)
    local engineOffset = {engineX or 0, engineY or axleY + radius * config.FILTER_HEIGHT_RADIUS_RATIO,
        math.max(engineMinZ, math.min(engineZ or frontZ - config.ENGINE_AXLE_REAR_METERS, frontLimit))}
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
    local geometry = {drains = {}, markers = {}, filters = {}, engine = engineOffset}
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
    geometry.points = inferTruckPoints(vehicle, {tankSide = tankSide, axleY = axleY, radius = radius,
        frontZ = frontZ, rearZ = rearZ, rearRadius = rearRadius, frontHalfTrack = frontHalfTrack,
        engineZ = engineZ, transmissionZ = transmissionZ, rearLimit = rearLimit, frontLimit = frontLimit}, geometry)
    return geometry
end

-- Loader / skid-steer manual-inspection points (spec section 3). Built in each point's
-- own frame (the engine frame; the front frame for boom pins on articulated loaders),
-- settled in construction space and converted back, so steering cannot move them.
local function inferLoaderPoints(vehicle, references, c, geometry)
    local config = ADS_Config.SERVICE_POINTS.LOADER_GEOMETRY
    local points = config.POINTS
    local rootNode = vehicle.rootNode
    local root = references and references[rootNode] or rootNode
    local size = vehicle.size or {}
    local maxY = (size.heightOffset or 0) + ADS_Config.SERVICE_POINTS.POINT_MAX_HEIGHT_ABOVE_GROUND
    local engineNode = c.node
    local function frameOf(node) return references and references[node] or node end
    local function hint(aggregate)
        if ADS_VehicleProfile.getLoaderServicePosition == nil then return nil end
        local x, _, z = ADS_VehicleProfile.getLoaderServicePosition(vehicle, engineNode, aggregate, c.rearLimit, c.frontLimit)
        return x, z
    end
    local function sideOf(x, fallback)
        if x ~= nil and math.abs(x) > config.BODY_INSET then return x > 0 and 1 or -1 end
        return fallback
    end
    local function clampZ(z) return math.max(c.rearLimit, math.min(z, c.frontLimit)) end
    local result = {}
    local function put(key, node, x, y, z) result[key] = {x, y, z, node = node} end

    -- Rear engine bay: grille at the back, intake on the hood top, filter and battery on opposite sides.
    put("radiator", engineNode, 0, c.y + points.RADIATOR_ABOVE_SERVICE, c.rearLimit + points.RADIATOR_REAR_INSET)
    local intakeX, intakeZ = hint("airIntake")
    put("airIntake", engineNode, intakeX ~= nil and sideOf(intakeX, 1) * c.side or 0,
        math.min(c.height * points.HOOD_TOP_HEIGHT_RATIO, maxY), clampZ(intakeZ or c.engineZ))
    local filterX, filterZ = hint("airFilter")
    local filterSide = sideOf(filterX, 1)
    put("airFilter", engineNode, filterSide * c.side, c.y + points.AIR_FILTER_ABOVE_SERVICE, clampZ(filterZ or c.engineZ))
    local batteryX, batteryZ = hint("battery")
    local batterySide = sideOf(batteryX, -filterSide)
    put("battery", engineNode, batterySide * c.side, c.y,
        clampZ(batteryZ or (c.rearLimit + (c.engineZ - c.rearLimit) * points.BATTERY_REAR_RATIO)))

    if references ~= nil then
        -- Articulated loader: boom pins on the front frame, grease at the frame joint.
        local steering = vehicle.spec_articulatedAxis.componentJoint
        local first = vehicle.components[steering.componentIndices[1]].node
        local second = vehicle.components[steering.componentIndices[2]].node
        local frontFrame = engineNode == first and second or first
        local front, rear
        for _, wheel in ipairs(vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels or {}) do
            local physics = wheel.physics
            if physics ~= nil and physics.positionZ ~= nil and physics.radius ~= nil and physics.radius > 0
                and wheel.node ~= nil and references[wheel.node] ~= nil then
                local x, y, z = localToLocal(references[wheel.node], root, physics.positionX, physics.positionY, physics.positionZ)
                local entry = {x = math.abs(x), y = y, z = z, radius = physics.radius}
                if front == nil or z > front.z then front = entry end
                if rear == nil or z < rear.z then rear = entry end
            end
        end
        if front ~= nil then
            local x, y, z = localToLocal(root, frameOf(frontFrame), batterySide * -1 * front.x * points.BOOM_PIN_TRACK_RATIO,
                front.y + front.radius * points.BOOM_PIN_HEIGHT_RADIUS_RATIO,
                front.z - front.radius * points.BOOM_PIN_BEHIND_FRONT_AXLE_RADIUS_RATIO)
            put("loaderLubrication", frontFrame, x, y, z)
        end
        local jx, jy, jz
        local jointNode = steering.jointNode
        if jointNode ~= nil and jointNode ~= 0 then
            local lx, ly, lz = localToLocal(jointNode, first, 0, 0, 0)
            jx, jy, jz = localToLocal(frameOf(first), root, lx, ly, lz)
        elseif front ~= nil and rear ~= nil then
            jx, jy, jz = 0, (front.y + rear.y) * 0.5, (front.z + rear.z) * 0.5
        end
        if jz ~= nil then
            -- Beside the pivot axis, not in its centre, so the player can reach it.
            local x, y, z = localToLocal(root, frameOf(engineNode), jx + filterSide * points.JOINT_SIDE_OFFSET,
                math.max(jy, c.y), jz)
            put("chassisLubrication", engineNode, x, y, z)
        end
    else
        local capabilities = AdvancedDamageSystem.getVehicleCapabilities(vehicle)
        local skidSteer = AdvancedDamageSystem.hasStoreCategory(capabilities, "skidSteerVehicles")
        local front
        for _, wheel in ipairs(vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels or {}) do
            local physics = wheel.physics
            if physics ~= nil and physics.positionZ ~= nil and physics.radius ~= nil and physics.radius > 0
                and wheel.node ~= nil and wheel.node ~= 0 then
                local x, y, z = localToLocal(wheel.node, rootNode, physics.positionX, physics.positionY, physics.positionZ)
                if front == nil or z > front.z then front = {x = math.abs(x), y = y, z = z, radius = physics.radius} end
            end
        end
        if skidSteer or front == nil then
            -- Skid-steer arms pivot high at the rear, outside the cab.
            put("loaderLubrication", rootNode, -batterySide * ((size.width or c.width) * 0.5),
                math.min(c.height * points.SKID_STEER_BOOM_HEIGHT_RATIO, maxY), c.rearLimit + points.SKID_STEER_BOOM_FORWARD)
        else
            put("loaderLubrication", rootNode, -batterySide * front.x * points.BOOM_PIN_TRACK_RATIO,
                front.y + front.radius * points.BOOM_PIN_HEIGHT_RADIUS_RATIO,
                front.z - front.radius * points.BOOM_PIN_BEHIND_FRONT_AXLE_RADIUS_RATIO)
        end
    end

    -- Settle in construction space, then return each point to its frame. Rigid machines
    -- keep root-frame points without a node so the applicability-aware pass sees them.
    local function toRoot(point)
        if references == nil then return point[1], point[2], point[3] end
        return localToLocal(frameOf(point.node), root, point[1], point[2], point[3])
    end
    local frames, occupied = {}, {}
    for key, point in pairs(result) do
        frames[key] = point.node
        point[1], point[2], point[3] = toRoot(point)
        point.node = nil
    end
    for _, marker in pairs(geometry.markers) do occupied[#occupied + 1] = {toRoot(marker)} end
    settleInferredPoints(vehicle, result, occupied, nil, references)
    if references ~= nil then
        for key, point in pairs(result) do
            point[1], point[2], point[3] = localToLocal(root, frameOf(frames[key]), point[1], point[2], point[3])
            point.node = frames[key]
        end
    end
    return result
end

-- Telehandler manual-inspection points (spec section 3): engine bay on one side between
-- the axles, boom heel at the rear on the other; root frame, boom excluded from hints.
local function inferTelehandlerPoints(vehicle, c, geometry)
    local config = ADS_Config.SERVICE_POINTS.TELEHANDLER_GEOMETRY
    local points = config.POINTS
    local size = vehicle.size or {}
    local maxY = (size.heightOffset or 0) + ADS_Config.SERVICE_POINTS.POINT_MAX_HEIGHT_ABOVE_GROUND
    local function hint(aggregate)
        if ADS_VehicleProfile.getLoaderServicePosition == nil then return nil end
        local x, _, z = ADS_VehicleProfile.getLoaderServicePosition(vehicle, vehicle.rootNode, aggregate, c.minZ, c.maxZ, config)
        return x, z
    end
    local function sideOf(x, fallback)
        if x ~= nil and math.abs(x) > config.BODY_INSET then return x > 0 and 1 or -1 end
        return fallback
    end
    local result = {}
    local intakeX, intakeZ = hint("airIntake")
    local intakeSide = sideOf(intakeX, c.side)
    result.radiator = {intakeSide * c.halfWidth, c.y + points.RADIATOR_ABOVE_SERVICE, c.coolingZ}
    result.airIntake = {intakeSide * c.halfWidth * points.HOOD_TOP_SIDE_RATIO,
        math.min(c.height * points.HOOD_TOP_HEIGHT_RATIO, maxY), c.clamp(intakeZ or c.engineZ)}
    local filterX, filterZ = hint("airFilter")
    result.airFilter = {sideOf(filterX, c.side) * c.halfWidth, c.y + points.AIR_FILTER_ABOVE_SERVICE, c.clamp(filterZ or c.engineZ)}
    local batteryX, batteryZ = hint("battery")
    result.battery = {sideOf(batteryX, -c.side) * c.halfWidth, c.y, c.clamp(batteryZ or c.engineZ)}

    local front, rear
    for _, wheel in ipairs(vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels or {}) do
        local physics = wheel.physics
        if physics ~= nil and physics.positionZ ~= nil and physics.radius ~= nil and physics.radius > 0
            and wheel.node ~= nil and wheel.node ~= 0 then
            local x, y, z = localToLocal(wheel.node, vehicle.rootNode, physics.positionX, physics.positionY, physics.positionZ)
            local entry = {x = math.abs(x), y = y, z = z, radius = physics.radius}
            if front == nil or z > front.z + 0.01 then front = entry
            elseif math.abs(z - front.z) <= 0.01 and entry.x > 0.01 then front.x = math.min(front.x, entry.x) end
            if rear == nil or z < rear.z then rear = entry end
        end
    end
    if front ~= nil then
        result.chassisLubrication = {c.side * front.x * points.KINGPIN_TRACK_RATIO, front.y, front.z}
    end
    local heelY = math.min(c.height * points.BOOM_HEEL_HEIGHT_RATIO, maxY)
    result.loaderLubrication = {-c.side * points.BOOM_HEEL_SIDE, heelY,
        (rear ~= nil and rear.z or c.rearZ) - points.BOOM_HEEL_BEHIND_REAR_AXLE}

    local occupied = {}
    for _, marker in pairs(geometry.markers) do occupied[#occupied + 1] = {marker[1], marker[2], marker[3]} end
    settleInferredPoints(vehicle, result, occupied)
    return result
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
    local engineX, engineY, engineHintZ = ADS_VehicleProfile.getLoaderServicePosition(vehicle, node, "engine", rearLimit, frontLimit)
    local bayZ = clamp(engineHintZ or axleZ - config.ENGINE_AXLE_REAR_OFFSET)
    local engineZ = math.max(rearLimit + config.MIN_POINT_SEPARATION, bayZ)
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
    if engineY ~= nil or rearZ ~= nil or size.length ~= nil then
        geometry.engine = {engineX or 0, engineY or y + config.POINTS.RADIATOR_ABOVE_SERVICE * 0.5, bayZ, node = node}
    end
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
    geometry.points = inferLoaderPoints(vehicle, references, {node = node, rearLimit = rearLimit,
        frontLimit = frontLimit, engineZ = engineZ, y = y, side = side, width = width, height = height}, geometry)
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
    local hasAxleSpan = rearZ ~= nil and frontZ - rearZ >= config.MIN_WHEELBASE
    if not hasAxleSpan then
        rearZ, frontZ = length * config.FALLBACK_REAR_LENGTH_RATIO, length * config.FALLBACK_FRONT_LENGTH_RATIO
    end
    local minZ, maxZ = rearZ + config.AXLE_INSET, frontZ - config.AXLE_INSET
    local function clamp(z) return math.max(minZ, math.min(z, maxZ)) end
    local function hint(aggregate)
        return ADS_VehicleProfile.getLoaderServicePosition(vehicle, vehicle.rootNode, aggregate, minZ, maxZ, config)
    end
    local engineX, engineY, engineZ = hint("engine")
    local coolingX, _, coolingZ = hint("cooling")
    local _, _, hydraulicZ = hint("hydraulic")
    local _, _, transmissionZ = hint("transmission")
    local sideX = engineX ~= nil and math.abs(engineX) > config.BODY_INSET and engineX or coolingX
    local side = sideX ~= nil and math.abs(sideX) > config.BODY_INSET
        and (sideX > 0 and 1 or -1) or config.DEFAULT_ENGINE_SIDE
    engineZ = clamp(engineZ or rearZ + (frontZ - rearZ) * config.ENGINE_WHEELBASE_RATIO)
    local bayZ = engineZ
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
    if engineY ~= nil or hasAxleSpan or size.length ~= nil then
        geometry.engine = {engineX or side * halfWidth * 0.5, engineY or y + config.POINTS.RADIATOR_ABOVE_SERVICE * 0.5, bayZ}
    end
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
    geometry.points = inferTelehandlerPoints(vehicle, {side = side, halfWidth = halfWidth, y = y, height = height,
        engineZ = engineZ, coolingZ = coolingZ, rearZ = rearZ, minZ = minZ, maxZ = maxZ, clamp = clamp}, geometry)
    return geometry
end

-- Other powered machines and forestry (spec section 3): the engine-side rules of the
-- drains, all in the service frame (rotating platform, articulated half-frame or root).
-- c holds the bay; frame-local points are bounded in that frame's own box.
local function inferMachinePoints(vehicle, c, geometry)
    local config = ADS_Config.SERVICE_POINTS.MACHINE_GEOMETRY
    local points = config.POINTS
    local root = vehicle.rootNode
    local frame = c.frame
    local size = vehicle.size or {}
    local function hint(aggregate)
        if ADS_VehicleProfile.getLoaderServicePosition == nil then return nil end
        local x, _, z = ADS_VehicleProfile.getLoaderServicePosition(vehicle, frame, aggregate, c.minZ, c.maxZ, config)
        return x, z
    end
    local function sideOf(x, fallback)
        if x ~= nil and math.abs(x) > config.BODY_INSET then return x > 0 and 1 or -1 end
        return fallback
    end
    local function clampZ(z) return math.max(c.minZ, math.min(z, c.maxZ)) end
    local result = {}
    local intakeX, intakeZ = hint("airIntake")
    local engineSide = sideOf(intakeX, c.sign)
    result.radiator = {engineSide * c.side, c.y + points.RADIATOR_ABOVE_SERVICE, c.coolingZ}
    result.airIntake = {engineSide * c.side, c.y + points.INTAKE_ABOVE_SERVICE, clampZ(intakeZ or c.engineZ)}
    local filterX, filterZ = hint("airFilter")
    result.airFilter = {sideOf(filterX, c.sign) * c.side, c.y + points.AIR_FILTER_ABOVE_SERVICE,
        clampZ(filterZ or (c.engineZ + c.fuelZ) * 0.5)}
    local batteryX, batteryZ = hint("battery")
    result.battery = {sideOf(batteryX, -c.sign) * c.side, c.y, clampZ(batteryZ or c.engineZ)}

    if c.platform then
        -- Slewing ring beside the turntable centre; the crane base at the platform front.
        result.chassisLubrication = {c.sign * points.SLEWING_RING_RADIUS, c.y, 0}
        result.workUnitLubrication = {-c.sign * points.WORK_UNIT_SIDE, c.y + points.WORK_UNIT_ABOVE_SERVICE, c.maxZ}
    else
        -- Grease on the frame's own axle (steered one if any), never a wheel of the other half.
        local axle, steeredAxle
        for _, wheel in ipairs(vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels or {}) do
            local physics = wheel.physics
            if physics ~= nil and physics.positionZ ~= nil and physics.radius ~= nil and physics.radius > 0
                and wheel.node ~= nil and wheel.node ~= 0 and (not c.articulated or c.frameWheels[wheel] == true) then
                local x, y, z = localToLocal(wheel.node, frame, physics.positionX, physics.positionY, physics.positionZ)
                local entry = {x = math.abs(x), y = y, z = z}
                if axle == nil or z > axle.z + 0.01 then axle = entry
                elseif math.abs(z - axle.z) <= 0.01 and entry.x > 0.01 then axle.x = math.min(axle.x, entry.x) end
                if (physics.rotSpeed or 0) ~= 0 or (physics.rotMax or 0) ~= 0 then
                    if steeredAxle == nil or math.abs(z - c.engineZ) > math.abs(steeredAxle.z - c.engineZ) + 0.01 then steeredAxle = entry
                    elseif math.abs(z - steeredAxle.z) <= 0.01 and entry.x > 0.01 then steeredAxle.x = math.min(steeredAxle.x, entry.x) end
                end
            end
        end
        axle = steeredAxle or axle
        if axle ~= nil then
            result.chassisLubrication = {c.sign * axle.x * points.KINGPIN_TRACK_RATIO, axle.y, axle.z}
        end
        -- Work unit (boom mount, crane base) at the bay end away from the engine.
        result.workUnitLubrication = {-c.sign * points.WORK_UNIT_SIDE, c.y + points.WORK_UNIT_ABOVE_SERVICE,
            c.frontEngine and c.minZ or c.maxZ}
    end

    local limits
    if frame ~= root then
        local frameY = select(2, localToLocal(frame, root, 0, 0, 0))
        local halfWidth = math.max(0, (size.width or config.DEFAULT_WIDTH) * 0.5 - ADS_Config.SERVICE_POINTS.POINT_BODY_INSET)
        limits = {minX = -halfWidth, maxX = halfWidth, minZ = c.minZ, maxZ = c.maxZ,
            maxY = (size.heightOffset or 0) + ADS_Config.SERVICE_POINTS.POINT_MAX_HEIGHT_ABOVE_GROUND - frameY}
    end
    local occupied = {}
    for _, marker in pairs(geometry.markers) do occupied[#occupied + 1] = {marker[1], marker[2], marker[3]} end
    settleInferredPoints(vehicle, result, occupied, limits, nil, frame)
    if frame ~= root then
        for _, point in pairs(result) do point.node = frame end
    end
    return result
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
    local minZ, maxZ, y, frameWheels
    if platform ~= nil then
        minZ, maxZ, y = config.PLATFORM_REAR_LIMIT, config.PLATFORM_FRONT_LIMIT, config.PLATFORM_SERVICE_HEIGHT
    elseif steering ~= nil then
        local centreZ, count = 0, 0
        frameWheels = {}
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
                frameWheels[wheel] = true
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
    local ex, ey, ez = hint("engine")
    local cx, _, cz = hint("cooling")
    local _, _, tz = hint("transmission")
    local _, _, hz = hint("hydraulic")
    local span = maxZ - minZ
    local frontEngine = kind:find("sprayer", 1, true) or kind:find("manure", 1, true)
        or kind:find("forwarder", 1, true) or kind:find("skidder", 1, true) or kind:find("rice", 1, true)
    ez = clamp(ez or (frontEngine and maxZ - span * config.ENGINE_POSITION_RATIO or minZ + span * config.ENGINE_POSITION_RATIO))
    local bayZ = ez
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
    if ey ~= nil or platform ~= nil or steering ~= nil or size.length ~= nil then
        local engineX = ex or (sideX ~= nil and sign * side * 0.5 or 0)
        geometry.engine = {engineX, ey or y + config.POINTS.RADIATOR_ABOVE_SERVICE * 0.5, bayZ, node = frame}
    end
    geometry.markers.motorOil, geometry.markers.coolant = point(sign, ez), point(sign, cz)
    geometry.markers.transmissionHydraulicOil, geometry.markers.hydraulicOil = point(-sign, tz), point(-sign, hz)
    for key, marker in pairs(geometry.markers) do
        geometry.drains[key] = {marker[1], marker[2] - config.REACH_HEIGHT_OFFSET, marker[3], node = frame}
    end
    local fuelZ = math.min(maxZ, ez + config.MIN_POINT_SEPARATION)
    geometry.filters.oilFilter = point(sign, math.max(minZ, fuelZ - config.MIN_POINT_SEPARATION), true)
    geometry.filters.fuelFilter = point(sign, fuelZ, true)
    geometry.filters.transmissionHydraulicOilFilter, geometry.filters.hydraulicOilFilter = point(-sign, tz, true), point(-sign, hz, true)
    geometry.points = inferMachinePoints(vehicle, {frame = frame, platform = platform ~= nil,
        articulated = platform == nil and steering ~= nil, frameWheels = frameWheels or {},
        minZ = minZ, maxZ = maxZ, y = y, sign = sign, side = side, engineZ = ez, coolingZ = cz, fuelZ = fuelZ,
        frontEngine = frontEngine and true or false}, geometry)
    return geometry
end

local keepOnBody

local function getInferredGeometry(vehicle, skipBodyCheck)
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
        elseif isTractor(vehicle, family) then
            -- Custom tractor types can retain the agricultural capacity family;
            -- their shop category must win over the generic powered-machine layout.
            if joint ~= nil then
                geometry = inferArticulatedGeometry(vehicle, joint, inferGeometry,
                    vehicle.spec_crawlers ~= nil and next(vehicle.spec_crawlers.crawlers or {}) ~= nil) or false
            else
                geometry = inferGeometry(vehicle) or false
            end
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
    if geometry and not skipBodyCheck and not geometry.bodyChecked then
        -- Engine lookups can build the geometry first. Only service consumers
        -- need its markers fitted to the physical collision.
        if vehicle.spec_articulatedAxis == nil or vehicle.spec_articulatedAxis.componentJoint == nil then
            for _, group in ipairs({geometry.markers, geometry.filters, geometry.points}) do
                for _, offset in pairs(group) do keepOnBody(vehicle, offset) end
            end
            -- Drain plugs belong under the body and keep their height.
            for _, offset in pairs(geometry.drains) do keepOnBody(vehicle, offset, true) end
        end
        geometry.bodyChecked = true
    end
    return geometry
end

-- ==========================================================
--                     EXTERIOR ACCESS
-- ==========================================================

local function isOwnCollisionNode(node, nodes)
    while node ~= nil and node ~= 0 do
        if nodes[node] then return true end
        node = getParent(node)
    end
    return false
end

local function onExteriorHit(probe, actor, x, y, z, distance, nx, ny, nz, subShape, shape)
    if distance >= probe.distance then return true end
    if getHasTrigger ~= nil and ((actor ~= nil and actor ~= 0 and getHasTrigger(actor))
        or (shape ~= nil and shape ~= 0 and getHasTrigger(shape))) then return true end
    if isOwnCollisionNode(actor, probe.nodes) or isOwnCollisionNode(shape, probe.nodes) then
        probe.distance = distance
    end
    return true
end

local function createExteriorProbe(vehicle)
    local root = vehicle.rootNode
    local nodes = {[root] = true}
    for _, component in ipairs(vehicle.components or {}) do nodes[component.node] = true end
    return {nodes = nodes, hit = onExteriorHit}
end

-- Cross-sections of the machine's own collision, in the root frame: how far the body
-- reaches to each side at a given length. Built on demand, once per section.
local bodySections = setmetatable({}, {__mode = "k"})

local function castToBody(vehicle, body, side, y, z)
    local limits = body.limits
    local x = limits.centerX + side * body.startX
    local wx, wy, wz = localToWorld(vehicle.rootNode, x, y, z)
    local dx, dy, dz = localDirectionToWorld(vehicle.rootNode, -side, 0, 0)
    body.probe.distance = math.huge
    raycastAll(wx, wy, wz, dx, dy, dz, body.startX, "hit", body.probe, CollisionFlag.VEHICLE, false, true)
    if body.probe.distance ~= math.huge then return body.startX - body.probe.distance end
end

local function getBodySection(vehicle, body, z)
    local config = ADS_Config.SERVICE_POINTS.BODY_CHECK
    local index = math.floor(z / config.SECTION_STEP + 0.5)
    local section = body.sections[index]
    if section == nil then
        section = {}
        for side = -1, 1, 2 do
            for _, height in ipairs(config.HEIGHTS) do
                local reach = castToBody(vehicle, body, side, body.limits.bottomY + height, index * config.SECTION_STEP)
                if reach ~= nil then section[side] = math.max(section[side] or reach, reach) end
            end
        end
        body.sections[index] = section
    end
    if section[-1] ~= nil or section[1] ~= nil then return section end
end

-- Finds the panel for a point that has no body beside it at its own height: the nearest
-- hand height where the machine is about as wide as anywhere in this cross-section.
local function findPanel(vehicle, body, side, y, z, reach)
    local config = ADS_Config.SERVICE_POINTS.BODY_CHECK
    local bottomY = body.limits.bottomY
    local minY = bottomY + config.HEIGHTS[1]
    local maxY = bottomY + ADS_Config.SERVICE_POINTS.POINT_MAX_HEIGHT_ABOVE_GROUND
    local bestX, bestY
    for step = 1, math.ceil((maxY - minY) / config.HEIGHT_STEP) do
        for direction = 1, -1, -2 do
            local height = y + direction * step * config.HEIGHT_STEP
            if height >= minY and height <= maxY then
                local surface = castToBody(vehicle, body, side, height, z)
                if surface ~= nil then
                    if surface >= reach - config.MAX_RECESS then return surface, height end
                    if bestX == nil or surface > bestX then bestX, bestY = surface, height end
                end
            end
        end
    end
    return bestX, bestY
end

-- Pulls an automatic point back when it hangs beyond the real body. Points on or inside
-- the body, and machines without a usable collision, keep their position. keepHeight
-- skips the surface search and only applies the coarse outline.
-- The table is changed in place: callers pass offsets they own, never catalog values.
keepOnBody = function(vehicle, offset, keepHeight)
    if offset == nil or offset.hitchPivot or raycastAll == nil or localDirectionToWorld == nil
        or getParent == nil or CollisionFlag == nil or CollisionFlag.VEHICLE == nil
        or vehicle.spec_AdvancedDamageSystem == nil or vehicle.size == nil
        or (vehicle.spec_articulatedAxis ~= nil and vehicle.spec_articulatedAxis.componentJoint ~= nil) then return end
    local root, node = vehicle.rootNode, offset.node
    -- Harvester banks follow the chassis even when their aggregate names a component.
    if node ~= nil and node ~= root and ADS_VehicleProfile.getFluidCapacityFamily(vehicle) ~= "harvester" then return end
    local config = ADS_Config.SERVICE_POINTS.BODY_CHECK
    local body = bodySections[vehicle]
    if body == nil then
        local limits = getPointLimits(vehicle)
        body = {limits = limits, sections = {}, probe = createExteriorProbe(vehicle),
            startX = math.max(limits.width * 0.5, config.MIN_HALF_WIDTH) + ADS_Config.SERVICE_POINTS.EXTERIOR_ACCESS.PROBE_MARGIN}
        bodySections[vehicle] = body
    end
    local limits = body.limits
    local x, y, z = getRootPosition(vehicle, offset)
    local inward = z > limits.centerZ and -1 or 1
    local bodyZ = z
    local section = getBodySection(vehicle, body, z)
        or getBodySection(vehicle, body, z + inward * config.END_TOLERANCE)
    while section == nil do
        bodyZ = bodyZ + inward * config.SECTION_STEP
        if (limits.centerZ - bodyZ) * inward < 0 then return end
        section = getBodySection(vehicle, body, bodyZ)
    end

    local side = x < limits.centerX and -1 or 1
    local reach = section[side] or section[-side]
    -- The sections cover hand height only; a higher part has its own surface.
    if y > limits.bottomY + config.HEIGHTS[#config.HEIGHTS] then
        reach = castToBody(vehicle, body, side, y, bodyZ) or reach
    end
    local bodyX, bodyY = x, y
    local depth = (x - limits.centerX) * side
    if depth > reach + config.SIDE_TOLERANCE then bodyX = limits.centerX + side * reach end
    -- Anything above hand height (fan outlets, a roof line) keeps its own level.
    if not keepHeight and y <= limits.bottomY + ADS_Config.SERVICE_POINTS.POINT_MAX_HEIGHT_ABOVE_GROUND then
        local surface = castToBody(vehicle, body, side, y, bodyZ)
        if surface == nil or depth > surface + config.MAX_RECESS then
            local panel, panelY = findPanel(vehicle, body, side, y, bodyZ, reach)
            if panel ~= nil and (surface == nil or panel > surface) then surface, bodyY = panel, panelY end
        end
        if surface ~= nil then bodyX = limits.centerX + side * math.min(depth, surface) end
    end
    if bodyX == x and bodyY == y and bodyZ == z then return end
    if node ~= nil and node ~= root then
        offset[1], offset[2], offset[3] = localToLocal(root, node, bodyX, bodyY, bodyZ)
    else
        offset[1], offset[2], offset[3] = bodyX, bodyY, bodyZ
    end
end

local function findExteriorSurface(vehicle, x, y, z, side, edgeX, limits, config)
    if raycastAll == nil or localDirectionToWorld == nil or getParent == nil or CollisionFlag == nil then return end
    local root = vehicle.rootNode
    local probe = createExteriorProbe(vehicle)
    local startX = edgeX + side * config.PROBE_MARGIN
    local length = (startX - x) * side
    local dx, dy, dz = localDirectionToWorld(root, -side, 0, 0)
    local function measure(height, sampleZ)
        local wx, wy, wz = localToWorld(root, startX, height, sampleZ)
        probe.distance = math.huge
        raycastAll(wx, wy, wz, dx, dy, dz, length, "hit", probe, CollisionFlag.VEHICLE, false, true)
        if probe.distance ~= math.huge then return (startX * side) - probe.distance end
    end

    local panel, best, bestZ
    for _, step in ipairs(config.PROBE_STEPS) do
        local sampleZ = z + step
        if step == 0 or (sampleZ >= limits.minZ and sampleZ <= limits.maxZ) then
            local surface = measure(y, sampleZ)
            if surface ~= nil then
                if step == 0 then panel = surface end
                local lower = measure(limits.bottomY + config.LOWER_PROBE_HEIGHT, sampleZ)
                local approach = math.max(surface, lower or surface)
                -- Keep the original bay position unless a nearby lane clears a protrusion.
                if best == nil or best - approach > ADS_Config.SERVICE_POINTS.POINT_BODY_INSET then
                    best, bestZ = approach, sampleZ
                end
            end
        end
    end
    if best ~= nil then return panel and panel * side, best * side, bestZ end
end

local function buildExteriorOffset(vehicle, marker, heightLimit)
    if vehicle.size == nil or vehicle.size.width == nil then return end
    -- Moving secondary frames have their own service geometry. Harvester banks
    -- use the chassis envelope even when the aggregate supplies a component node.
    if marker.node ~= nil and marker.node ~= vehicle.rootNode
        and ADS_VehicleProfile.getFluidCapacityFamily(vehicle) ~= "harvester" then return end
    local config = ADS_Config.SERVICE_POINTS.EXTERIOR_ACCESS
    local limits = getPointLimits(vehicle)
    local x, y, z = getRootPosition(vehicle, marker)
    local side = x < limits.centerX and -1 or 1
    local edgeX = limits.centerX + side * limits.width * 0.5
    local tooHigh = heightLimit ~= nil and y - limits.bottomY > heightLimit
    if not tooHigh and (edgeX - x) * side < config.MIN_DEPTH then return end
    -- A high filler may overhang the lower body. Probe through the service bay at hand height.
    local probeX = tooHigh and limits.centerX or x
    if tooHigh then z = math.max(limits.minZ, math.min(z, limits.maxZ)) end
    local handY = limits.bottomY + math.max(config.MIN_HEIGHT, math.min(config.MAX_HEIGHT, y - limits.bottomY))
    local panelX, approachX, accessZ = findExteriorSurface(vehicle, probeX, handY, z, side, edgeX, limits, config)
    if not tooHigh and approachX ~= nil and (approachX - x) * side <= ADS_Config.SERVICE_POINTS.POINT_BODY_INSET
        and (panelX == nil or (panelX - x) * side <= ADS_Config.SERVICE_POINTS.POINT_BODY_INSET) then return end
    local geometry = inferredGeometry[vehicle]
    -- Wide tractor tyres can make the size box much wider than its service housing.
    if not tooHigh and approachX == nil and geometry and geometry.tractorBodyHalfWidth ~= nil then return end

    local function offsetAt(ox, oy, oz)
        local offset = {ox, oy, oz, exteriorSide = side}
        if marker.node ~= nil and marker.node ~= vehicle.rootNode then
            offset[1], offset[2], offset[3] = localToLocal(vehicle.rootNode, marker.node, ox, oy, oz)
            offset.node = marker.node
        end
        return offset
    end
    -- Preserve the reach coordinate convention used by existing editor profiles.
    -- Neither a neighbouring lane nor a lower collision locates the actual part.
    local visual = offsetAt(panelX or x, (panelX or tooHigh) and handY or y, z)
    visual.onPanel = panelX ~= nil
    visual.exteriorReach = offsetAt((approachX or edgeX) + side * config.MARKER_CLEARANCE, handY, accessZ or z)
    return visual
end

local function getExteriorOffsets(vehicle, kind)
    local cache = exteriorAccessCache[vehicle]
    if cache == nil then
        cache = {}
        exteriorAccessCache[vehicle] = cache
    end
    local points = cache[kind]
    if points == nil then
        points = {}
        cache[kind] = points
    end
    return points
end

local function keepsTractorInspectionMarker(vehicle)
    local geometry = getInferredGeometry(vehicle)
    return geometry and geometry.tractorBodyHalfWidth ~= nil
end

local function resolveInteractionOffset(vehicle, kind, key, marker, reach, authored, keepMarker)
    if marker == nil or authored then return marker, reach end
    local points = getExteriorOffsets(vehicle, kind)
    local exterior = points[key]
    if exterior == nil then
        exterior = buildExteriorOffset(vehicle, marker) or false
        points[key] = exterior
    end
    if not exterior then return marker, reach end
    return keepMarker and marker or exterior, exterior.exteriorReach
end

local function resolveOverride(vehicle, family, key, role, offset, defaultsOnly)
    local overrides = ADS_ServicePointOverrides
    if offset == nil or overrides == nil then return offset end
    return overrides.resolve(vehicle, overrides.pointId(family, key, role), offset, defaultsOnly)
end

-- A marker moved in the editor takes its reach along. A separately saved reach is kept.
local function resolveMarkerAndReach(vehicle, family, key, marker, reach, defaultsOnly)
    local edited = resolveOverride(vehicle, family, key, "marker", marker, defaultsOnly)
    local editedReach = resolveOverride(vehicle, family, key, "reach", reach, defaultsOnly)
    if edited ~= marker and editedReach == reach then editedReach = edited end
    return edited, editedReach
end

-- The native node still belongs to the original fuel unit. Only the nozzle's aim point moves.
function M.getFuelInteractionOffset(vehicle, node, defaultsOnly)
    local points = getExteriorOffsets(vehicle, "fuel")
    local offset = points[node]
    if offset == nil then
        local root = vehicle.rootNode
        if root ~= nil and root ~= 0 and vehicle.size ~= nil and vehicle.size.width ~= nil then
            local x, y, z = worldToLocal(root, getWorldTranslation(node))
            offset = buildExteriorOffset(vehicle, {x, y, z}, ADS_Config.FIELD_SERVICE_SKID.DIESEL_FILL_REACH)
        end
        offset = offset or {0, 0, 0, node = node}
        points[node] = offset
    end
    return resolveOverride(vehicle, "fuel", "diesel", "fill", offset, defaultsOnly)
end

-- A header's transport wheels and hitch can extend well behind its frame.
-- Probe forward from the rear, stopping before the reel or cutting edge.
local function getHeaderFrameOffset(vehicle, limits, approach, role, side)
    local root = vehicle.rootNode
    local config = ADS_Config.SERVICE_POINTS
    local x, y = approach[1], approach[2]
    -- Flex headers such as the FD250 expose fixed main-frame arm supports.
    -- Keep the root frame used by saved edits even when a support is available.
    local name = side == -1 and "attacherMainArmRightRef" or "attacherMainArmLeftRef"
    local mappings = vehicle.i3dMappings
    local support = side ~= nil and mappings and mappings[name] or nil
    local node = support and support.nodeId
    local frameY, frameZ
    if node ~= nil and node ~= 0 and localToLocal ~= nil and (entityExists == nil or entityExists(node)) then
        x, frameY, frameZ = localToLocal(node, root, 0, 0, 0)
    end
    if role == "Hinge" and frameZ ~= nil then return {x, frameY, frameZ} end
    if raycastAll and localDirectionToWorld and getParent and CollisionFlag and CollisionFlag.VEHICLE then
        local probe = createExteriorProbe(vehicle)
        local startZ = limits.minZ - config.POINT_BODY_INSET - config.EXTERIOR_ACCESS.PROBE_MARGIN
        local dx, dy, dz = localDirectionToWorld(root, 0, 0, 1)
        local function panelAt(height)
            local wx, wy, wz = localToWorld(root, x, height, startZ)
            probe.distance = math.huge
            raycastAll(wx, wy, wz, dx, dy, dz, limits.centerZ - startZ, "hit", probe, CollisionFlag.VEHICLE, false, true)
            if probe.distance ~= math.huge then
                return {x, height, startZ + probe.distance + config.POINT_BODY_INSET}
            end
        end
        -- A low plug may be below the frame. Look up for its housing, while
        -- higher service points search down from the original working height.
        local retryY = role == "Drain" and math.min(y + config.POINT_MIN_SEPARATION, limits.maxY)
            or (y + (frameY or limits.bottomY)) * 0.5
        local panel = panelAt(y) or panelAt(retryY)
        if panel ~= nil then return panel end
    end
    -- A filter shares the hydraulic circuit, but should not collapse onto
    -- the lower arm pin when a flex header has a separate hydraulic support.
    local hydraulic = role == "Body" and mappings and mappings.attacherHydraulicRef or nil
    node = hydraulic and hydraulic.nodeId
    if node ~= nil and node ~= 0 and localToLocal ~= nil and (entityExists == nil or entityExists(node)) then
        local hx, hy, hz = localToLocal(node, root, 0, 0, 0)
        approach[1] = hx
        return {hx, hy, hz}
    end
    if frameZ ~= nil then return {x, frameY, frameZ} end
    -- Without collision geometry, bias the estimate towards the central frame.
    return {x, y, (limits.minZ + limits.centerZ) * 0.5}
end

-- Header fill and drain points stay near the drive or hydraulic reservoir.
-- Explicit model nodes take precedence over the central-frame estimates.
local function getHeaderServiceOffset(vehicle, key, role)
    if ADS_Headers == nil or ADS_Headers.getProfile(vehicle) == nil or vehicle.isDeleted
        or vehicle.rootNode == nil or vehicle.rootNode == 0
        or (vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded())
        or not ADS_Consumables.isConsumableApplicable(vehicle, key) then return nil end

    local points = getExteriorOffsets(vehicle, role)
    if points[key] ~= nil then return points[key] end
    local mapping = vehicle.i3dMappings and vehicle.i3dMappings["ads" .. key:sub(1, 1):upper()
        .. key:sub(2) .. role]
    local node = mapping and mapping.nodeId
    if node ~= nil and node ~= 0 and (entityExists == nil or entityExists(node)) then
        points[key] = {0, 0, 0, node = node}
        return points[key]
    end
    local limits = getPointLimits(vehicle)
    local side = key == "gearOil" and -1 or 1
    local height = role == "Drain" and 0.18 or role == "Body" and 0.38 or 0.58
    local x = limits.centerX + side * math.min(limits.width * 0.3, 1.5)
    -- Keep chain grease away from the central hinges and hydraulic filler.
    if role == "Grease" then x = limits.centerX + limits.width * 0.4 end
    local approach = {x, limits.bottomY + math.min(limits.height * height, 1.25), limits.minZ}
    local marker = getHeaderFrameOffset(vehicle, limits, approach, role, role ~= "Grease" and side or nil)
    marker.headerReach = approach
    points[key] = marker
    return marker
end

-- Mower anchors use the native drive housing and hinge mappings where known.
-- Keep moving assemblies in their own frame so markers follow folding.
local mowerPoints = {
    housingKey = "servicePoints.implementBearingLubricationNode",
    jointKey = "servicePoints.implementJointLubricationNode",
    heights = {drain = 0.18, fill = 0.5, filter = 0.40, joint = 0.60, bearing = 0.45, chain = 0.65, fasteners = 0.72},
    sideShares = {drain = -0.22, fill = -0.22, filter = 0.15, joint = 0.2, bearing = -0.42, chain = 0.42, fasteners = 0.36}
}

function mowerPoints.has(vehicle)
    return ADS_Mowers ~= nil and ADS_Mowers.getProfile(vehicle) ~= nil
end

function mowerPoints.hasFluid(vehicle, key)
    return mowerPoints.has(vehicle) and (key == "gearOil"
        or vehicle.spec_AdvancedDamageSystemImplement ~= nil and (key == "hydraulicOil" or key == "hydraulicOilFilter"))
end

-- Timed work on a working unit keeps its original mounting and access.
function M.getWorkingUnitServiceMount(vehicle)
    if mowerPoints.has(vehicle) then
        return vehicle.getAttacherVehicle ~= nil and vehicle:getAttacherVehicle() or vehicle
    end
    return ADS_Headers ~= nil and ADS_Headers.getServiceMount(vehicle) or nil
end

function M.isWorkingUnitServiceMountCurrent(vehicle, mount)
    if mowerPoints.has(vehicle) then return M.getWorkingUnitServiceMount(vehicle) == mount end
    return ADS_Headers ~= nil and ADS_Headers.isServiceMountCurrent(vehicle, mount)
end

function mowerPoints.get(vehicle, key, role)
    if not mowerPoints.has(vehicle) or vehicle.isDeleted or vehicle.rootNode == nil or vehicle.rootNode == 0
        or not ADS_Consumables.isConsumableApplicable(vehicle, key) then return nil end
    local points = getExteriorOffsets(vehicle, "mower:" .. role)
    local point = points[key]
    if point ~= nil then return point end
    local catalogNode = role == "joint" and mowerPoints.jointKey or mowerPoints.housingKey
    local names = vehicle.i3dMappings or {}
    local authored
    local hydraulic = key == "hydraulicOil" or key == "hydraulicOilFilter"
    if role == "fill" then authored = hydraulic and names.adsHydraulicOilFill or (not hydraulic and names.adsGearOilFill)
    elseif role == "drain" then authored = hydraulic and names.adsHydraulicOilDrain or (not hydraulic and names.adsGearOilDrain)
    elseif role == "filter" then authored = names.adsHydraulicOilFilterBody
    elseif role == "joint" then authored = names.adsGreaseFrameJoints
    elseif role == "fasteners" then authored = names.adsFasteners
    elseif role == "chain" then authored = names.adsImplementChainLubricationGrease
    else authored = names.adsGreaseToolBearings end
    if authored and authored.nodeId ~= nil and authored.nodeId ~= 0
        and (entityExists == nil or entityExists(authored.nodeId)) then
        point = {0, 0, 0, node = authored.nodeId}
    else
        local markerPath = role == "fill" and fluidAccessCatalogPaths[key] or role == "drain" and drainCatalogPaths[key]
        point = markerPath and ADS_VehicleProfile.getObjectCatalogValue(vehicle, markerPath) or nil
        if role == "filter" then
            local filler = ADS_VehicleProfile.getObjectCatalogValue(vehicle, fluidAccessCatalogPaths.hydraulicOil)
            if filler ~= nil then point = {filler[1] - 0.43, filler[2] - 0.14, filler[3]} end
        end
        local mappingName = not hydraulic and ADS_VehicleProfile.getObjectCatalogValue(vehicle, catalogNode)
        local mapping = mappingName and names[mappingName]
        local anchor = mapping and mapping.nodeId
        if point == nil and anchor ~= nil and anchor ~= 0
            and (entityExists == nil or entityExists(anchor)) and localToLocal ~= nil then
            local x, y, z = localToLocal(anchor, vehicle.rootNode, 0, 0, 0)
            local displacement = (role == "bearing" and -0.48) or (role == "fasteners" and 0.48)
                or (role == "chain" and 0.85) or 0
            local height = role == "drain" and -0.20 or (role == "fill" and 0.22 or 0.1)
            local px, py, pz = localToLocal(vehicle.rootNode, anchor, x + displacement, y + height, z)
            point = {px, py, pz, node = anchor}
        end
        if point == nil then
            local limits = getPointLimits(vehicle)
            local x = limits.centerX + (hydraulic and math.min(limits.width * 0.15, role == "filter" and 0.3 or 0.75)
                or limits.width * mowerPoints.sideShares[role])
            local y = limits.bottomY + math.min(limits.height * mowerPoints.heights[role], 1.2)
            local z = vehicle.spec_AdvancedDamageSystem ~= nil and limits.maxZ or limits.minZ
            point = {x, y, z}
        end
    end
    points[key] = point
    return point
end

local function getBaseDrainOffset(vehicle, key)
    key = key or M.MOTOR_OIL
    if mowerPoints.hasFluid(vehicle, key) then return mowerPoints.get(vehicle, key, "drain") end
    if ADS_Headers ~= nil and ADS_Headers.getProfile(vehicle) ~= nil then
        return drainCatalogPaths[key] ~= nil and getHeaderServiceOffset(vehicle, key, "Drain") or nil
    end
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

local function getBaseDrainMarker(vehicle, key)
    key = key or M.MOTOR_OIL
    local drain = getBaseDrainOffset(vehicle, key)
    if drain == nil then return nil end
    if mowerPoints.hasFluid(vehicle, key)
        or ADS_Headers ~= nil and ADS_Headers.getProfile(vehicle) ~= nil then return drain, drain end
    local marker = ADS_VehicleProfile.getCatalogValue(vehicle, "servicePoints." .. key .. "Marker")
    if marker == nil then
        local geometry = getInferredGeometry(vehicle)
        marker = geometry and geometry.markers[key] or drain
    end
    return marker, drain
end

function M.getDrainOffset(vehicle, key, defaultsOnly)
    key = key or M.MOTOR_OIL
    return resolveOverride(vehicle, "drain", key, "plug", getBaseDrainOffset(vehicle, key), defaultsOnly)
end

function M.getMarkerOffset(vehicle, key, defaultsOnly)
    key = key or M.MOTOR_OIL
    local marker, drain = getBaseDrainMarker(vehicle, key)
    return resolveOverride(vehicle, "drain", key, "outlet", marker, defaultsOnly),
        resolveOverride(vehicle, "drain", key, "plug", drain, defaultsOnly)
end

function M.getDrainInteractionOffset(vehicle, key, defaultsOnly)
    key = key or M.MOTOR_OIL
    local marker, drain = getBaseDrainMarker(vehicle, key)
    if marker == nil then return end
    if mowerPoints.hasFluid(vehicle, key) then
        return resolveMarkerAndReach(vehicle, "drain", key, marker, drain, defaultsOnly)
    end
    local authored = (ADS_Headers ~= nil and ADS_Headers.getProfile(vehicle) ~= nil)
        or ADS_VehicleProfile.getCatalogValue(vehicle, drainCatalogPaths[key]) ~= nil
        or ADS_VehicleProfile.getCatalogValue(vehicle, "servicePoints." .. key .. "Marker") ~= nil
    marker, drain = resolveInteractionOffset(vehicle, "drain", key, marker, marker.headerReach or drain, authored)
    return resolveMarkerAndReach(vehicle, "drain", key, marker, drain, defaultsOnly)
end

local function getBaseFilterOffset(vehicle, key)
    if key == "hydraulicOilFilter" and mowerPoints.hasFluid(vehicle, key) then
        return mowerPoints.get(vehicle, key, "filter")
    end
    if ADS_Headers ~= nil and ADS_Headers.getProfile(vehicle) ~= nil then
        return key == "hydraulicOilFilter" and getHeaderServiceOffset(vehicle, key, "Body") or nil
    end
    local fallback = ADS_Config.SERVICE_POINTS.FILTER_FALLBACK[key]
    if fallback == nil or vehicle == nil or vehicle.isDeleted or vehicle.rootNode == nil or vehicle.rootNode == 0
        or (vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded())
        or not ADS_Consumables.isConsumableApplicable(vehicle, key) then return nil end

    local geometry = getInferredGeometry(vehicle)
    if geometry and geometry.filters[key] ~= nil then return geometry.filters[key] end

    local size = vehicle.size or {}
    return {(size.width or 2) * fallback[1], (size.height or 2) * fallback[2], (size.length or 3) * fallback[3]}
end

function M.getFilterOffset(vehicle, key, defaultsOnly)
    return resolveOverride(vehicle, "filter", key, "body", getBaseFilterOffset(vehicle, key), defaultsOnly)
end

function M.getFilterInteractionOffset(vehicle, key, defaultsOnly)
    local body = getBaseFilterOffset(vehicle, key)
    if key == "hydraulicOilFilter" and mowerPoints.hasFluid(vehicle, key) then
        return resolveMarkerAndReach(vehicle, "filter", key, body, body, defaultsOnly)
    end
    local authored = ADS_Headers ~= nil and ADS_Headers.getProfile(vehicle) ~= nil
    local marker, reach = resolveInteractionOffset(vehicle, "filter", key, body, body and body.headerReach or body, authored)
    return resolveMarkerAndReach(vehicle, "filter", key, marker, reach, defaultsOnly)
end

function M.getOffsetPosition(vehicle, offset)
    return localToWorld(offset.node or vehicle.rootNode, offset[1], offset[2], offset[3])
end

-- The cached offset belongs to the vehicle's geometry and is read-only to callers.
function M.getEngineOffset(vehicle)
    if vehicle == nil or vehicle.isDeleted or vehicle.rootNode == nil or vehicle.rootNode == 0
        or vehicle.spec_motorized == nil or vehicle.spec_AdvancedDamageSystem == nil
        or (vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded()) then return nil end
    local geometry = getInferredGeometry(vehicle, true)
    return geometry and geometry.engine or nil
end

function M.getDrainPosition(vehicle, key)
    local offset = M.getDrainOffset(vehicle, key)
    if offset ~= nil then return M.getOffsetPosition(vehicle, offset) end
end

-- The original body point governs both collection and the visible stream.
function M.getDrainOutletOffset(vehicle, key, defaultsOnly)
    return M.getMarkerOffset(vehicle, key, defaultsOnly)
end

function M.isExteriorWithinReach(vehicle, offset, px, py, pz, tolerance)
    offset = offset.exteriorReach or offset
    tolerance = tolerance or 0
    local config = ADS_Config.SERVICE_POINTS.EXTERIOR_ACCESS
    local lx, ly, lz = worldToLocal(vehicle.rootNode, px, py, pz)
    local x, y, z = getRootPosition(vehicle, offset)
    local outward = (lx - x) * offset.exteriorSide + config.MARKER_CLEARANCE
    return outward >= -tolerance and outward^2 + (lz - z)^2 <= (config.USE_DISTANCE + tolerance)^2
        and math.abs(ly - y) <= ADS_Config.SERVICE_POINTS.POINT_MAX_HEIGHT_ABOVE_GROUND + tolerance
end

local function isOffsetWithinReach(vehicle, offset, px, py, pz, distance, tolerance)
    if offset.exteriorSide ~= nil then
        if M.isExteriorWithinReach(vehicle, offset, px, py, pz, tolerance) then return true end
        -- A saved point can be on the nose or tail. For a separate side
        -- approach, measure normal hand distance to the actual edited marker.
        offset = offset.editedMarker or offset
        if not offset.edited then return false end
    end
    local x, y, z = M.getOffsetPosition(vehicle, offset)
    return (px - x)^2 + (py - y)^2 + (pz - z)^2 <= (distance + (tolerance or 0))^2
end

function M.isDrainWithinReach(vehicle, offset, px, py, pz, distance, tolerance)
    return isOffsetWithinReach(vehicle, offset, px, py, pz, distance or ADS_Config.SERVICE_POINTS.USE_DISTANCE, tolerance)
end

-- Same one-metre position-lag allowance as the impact-wrench zone request.
function M.isWithinInspectionReach(vehicle, player, combine)
    local x, y, z = getWorldTranslation(player.rootNode)
    local distance = ADS_Utils.getDistanceToVehicleBounds(vehicle, x, y, z)
    local maxDistance = ADS_Config.SERVICE_POINTS.INSPECTION_USE_DISTANCE + 1
    if (distance == nil or distance > maxDistance) and combine ~= nil then
        distance = ADS_Utils.getDistanceToVehicleBounds(combine, x, y, z)
    end
    return distance ~= nil and distance <= maxDistance
end

-- Inspections keep the existing access policy, including sale vehicles and
-- repair contracts whose hands-on service is still locked.
function M.canInspect(vehicle, player)
    local combine = ADS_Headers ~= nil and ADS_Headers.getCombine(vehicle) or nil
    if combine ~= nil then
        return M.canInspect(combine, player) and M.canAccess(vehicle, player)
    end
    if ADS_ImplementState ~= nil and ADS_ImplementState.isStandaloneServiceImplement(vehicle) then
        if ADS_Evacuation ~= nil and ADS_Evacuation.getPending(vehicle) ~= nil then return false end
        if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then return true end
        return M.canAccess(vehicle, player)
            or (ADS_Workshop ~= nil and ADS_Workshop.canUseServiceTools(vehicle, player))
    end
    if vehicle == nil or vehicle.isDeleted or vehicle.spec_AdvancedDamageSystem == nil
        or vehicle:getIsADSExcluded() then return false end
    if ADS_Evacuation ~= nil and ADS_Evacuation.getPending(vehicle) ~= nil then return false end
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then return true end
    local access = g_currentMission ~= nil and g_currentMission.accessHandler or nil
    return access == nil
        or (ADS_Workshop ~= nil and ADS_Workshop.canUseServiceTools ~= nil
            and ADS_Workshop.canUseServiceTools(vehicle, player))
        or access:canPlayerAccess(vehicle, player)
end

-- Bare-hand pre-shift inspection shares the main radial point's access rules.
function M.canOpenVehicleMenu(vehicle, player)
    if ADS_Headers ~= nil and ADS_Headers.getCombine(vehicle) ~= nil then return false end
    if ADS_ImplementState ~= nil and ADS_ImplementState.isStandaloneServiceImplement(vehicle) then
        if ADS_Evacuation ~= nil and ADS_Evacuation.getPending(vehicle) ~= nil then return false end
        if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then return true end
        return M.canAccess(vehicle, player)
    end
    return M.canInspect(vehicle, player)
end

function M.getInspectionOffset(vehicle, defaultsOnly)
    local marker = ADS_VehicleProfile.getCatalogValue(vehicle, "servicePoints.inspectionMarker")
    if marker == nil then
        local size = vehicle.size or {}
        marker = {size.widthOffset or 0, (size.heightOffset or 0) + (size.height or 2) * 0.5,
            size.lengthOffset or 0}
    end
    marker = resolveOverride(vehicle, "manual", "inspection", "marker", marker, defaultsOnly)
    return marker, marker
end

local fluidAccessCache = setmetatable({}, {__mode = "k"})
local getPointEntry

local function getFluidAccessInfo(vehicle, key)
    if mowerPoints.hasFluid(vehicle, key) then
        local point = mowerPoints.get(vehicle, key, "fill")
        return point and {marker = point, source = "mower"} or nil
    end
    if fluidAccessCatalogPaths[key] ~= nil and ADS_Headers ~= nil and ADS_Headers.getProfile(vehicle) ~= nil then
        local points = fluidAccessCache[vehicle]
        if points == nil then
            points = {}
            fluidAccessCache[vehicle] = points
        end
        if points[key] == nil then
            local marker = getHeaderServiceOffset(vehicle, key, "Fill")
            if marker == nil then return nil end
            points[key] = {marker = marker, source = "header"}
        end
        return points[key]
    end
    if fluidAccessCatalogPaths[key] == nil or vehicle == nil or vehicle.isDeleted
        or vehicle.rootNode == nil or vehicle.rootNode == 0 or vehicle.spec_AdvancedDamageSystem == nil
        or (vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded()) then return nil end
    local points = fluidAccessCache[vehicle]
    if points == nil then
        local geometry = getInferredGeometry(vehicle)
        points = geometry and geometry.fluidAccess or buildFluidAccessPoints(vehicle, geometry, nil, getPointEntry(vehicle))
        for _, point in pairs(points) do
            if point.source ~= "catalog" then keepOnBody(vehicle, point.marker) end
        end
        fluidAccessCache[vehicle] = points
    end
    return points[key]
end

-- The filler geometry also locates overfill spill effects.
function M.getFluidAccessOffset(vehicle, key, defaultsOnly)
    if fluidAccessCatalogPaths[key] == nil or not ADS_Consumables.isConsumableApplicable(vehicle, key) then return nil end
    local point = getFluidAccessInfo(vehicle, key)
    if point ~= nil then
        local marker = resolveOverride(vehicle, "fluid", key, "opening", point.marker, defaultsOnly)
        return marker, marker
    end
end

-- Pouring uses the accessible filler. A visual tractor check keeps its original marker.
local function getBaseInspectionFluidOffset(vehicle, key, forInspection)
    if fluidAccessCatalogPaths[key] == nil or not ADS_Consumables.isConsumableApplicable(vehicle, key) then return nil end
    local point = getFluidAccessInfo(vehicle, key)
    if point ~= nil then
        if point.source == "header" or point.source == "mower" then
            return point.marker, point.marker.headerReach or point.marker
        end
        return resolveInteractionOffset(vehicle, "fluid", key, point.marker, point.marker, point.source == "catalog",
            forInspection and keepsTractorInspectionMarker(vehicle))
    end
end

function M.getInspectionFluidOffset(vehicle, key, forInspection, defaultsOnly)
    local marker, reach = getBaseInspectionFluidOffset(vehicle, key, forInspection)
    local role = forInspection and "check" or "fill"
    local edited = resolveOverride(vehicle, "fluid", key, role, marker, defaultsOnly)
    -- A moved side marker takes its reach along; the old approach may be on the other side.
    if edited ~= marker and (not forInspection or edited.exteriorSide ~= nil) then return edited, edited end
    return edited, reach
end

function M.isFluidAccessWithinReach(vehicle, key, player)
    if player == nil or player.isDeleted or player.rootNode == nil or player.rootNode == 0
        or player:getIsInVehicle() then return false end
    local _, offset = M.getInspectionFluidOffset(vehicle, key)
    if offset == nil then return false end
    local px, py, pz = getWorldTranslation(player.rootNode)
    return isOffsetWithinReach(vehicle, offset, px, py, pz, ADS_Config.SERVICE_POINTS.FLUID_ACCESS.POUR_DISTANCE)
end

-- ==========================================================
--                 VISUAL INSPECTION READINGS
-- ==========================================================

local DIPSTICK_MAX_LEVEL = 1.0
-- Retain the public default marks when this module is loaded standalone.
M.DIPSTICK_MIN_LEVEL = ADS_Config and ADS_Config.CONSUMABLES.DIPSTICK_MIN_LEVEL or 0.80
M.DIPSTICK_NEAR_MIN_LEVEL = ADS_Config and ADS_Config.CONSUMABLES.DIPSTICK_NEAR_MIN_LEVEL or 0.85
M.DIPSTICK_MAX_LEVEL = DIPSTICK_MAX_LEVEL

local function clamp01(value, default)
    return math.clamp(tonumber(value) or default, 0, 1)
end

local function getConditionKey(value, goodKey, warningKey, overdueKey, bands)
    value = clamp01(value, 1)
    if value > (bands and bands.CONSUMABLE_STATUS_NORMAL_CONDITION or 0.65) then
        return goodKey
    elseif value > (bands and bands.CONSUMABLE_STATUS_CRITICAL_CONDITION or 0.50) then
        return warningKey
    end
    return overdueKey
end

local FLUID_CONDITION_KEYS = {
    motorOil = {"ads_inspection_status_oil_darkened", "ads_inspection_status_oil_degraded"},
    gearOil = {"ads_inspection_status_oil_darkened", "ads_inspection_status_oil_degraded"},
    transmissionHydraulicOil = {"ads_inspection_status_hydraulic_fluid_cloudy", "ads_inspection_status_hydraulic_fluid_contaminated"},
    hydraulicOil = {"ads_inspection_status_hydraulic_fluid_cloudy", "ads_inspection_status_hydraulic_fluid_contaminated"},
    coolant = {"ads_inspection_status_coolant_inhibitors_low", "ads_inspection_status_coolant_depleted"}
}

function M.getDipstickLevelKey(level, consumableKey)
    if level <= 0 then return "ads_inspection_status_absent" end
    local minLevel, nearMinLevel = ADS_Config.getDipstickLevelThresholds(consumableKey)
    if level < minLevel then return "ads_inspection_status_below_minimum" end
    if level < nearMinLevel then return "ads_inspection_status_near_minimum" end
    if level > DIPSTICK_MAX_LEVEL then return "ads_ws_detail_dipstick_above_maximum" end
    return "ads_ws_detail_dipstick_in_range"
end

-- The local plaque retains the combined warning, but shared knowledge stores
-- only the dipstick band and the separately visible quality class.
function M.getVisualFluidReading(vehicle, key)
    local spec = vehicle.spec_AdvancedDamageSystem or vehicle.spec_AdvancedDamageSystemImplement
    local state = (spec and spec.consumables or {})[key] or {}
    local keys = FLUID_CONDITION_KEYS[key]
    if keys == nil then return nil end
    local level = tonumber(state.level) or 1
    local qualityKey = getConditionKey(state.quality, "ads_inspection_status_serviceable", keys[1], keys[2])
    local levelKey = M.getDipstickLevelKey(level, key)
    local status = qualityKey
    if level <= 0 or (levelKey == "ads_inspection_status_below_minimum" and qualityKey ~= keys[2])
        or (levelKey == "ads_inspection_status_near_minimum" and qualityKey == "ads_inspection_status_serviceable") then
        status = levelKey
    end
    -- A low level can mask the milder quality warning in the plaque. Do not
    -- confirm wording the player did not see, or infer quality from an empty tank.
    return status, level, levelKey, level > 0 and status == qualityKey and qualityKey or nil
end

function M.getLubricationCondition(level)
    return getConditionKey(
        level,
        "ads_inspection_status_lubricated",
        "ads_inspection_status_lubricant_low",
        "ads_inspection_status_lubrication_required",
        ADS_Config.MAINTENANCE
    )
end

function M.getFastenersCondition(level)
    return getConditionKey(
        level,
        "ads_inspection_status_fasteners_tight",
        "ads_inspection_status_fasteners_slightly_loose",
        "ads_inspection_status_fasteners_loose",
        ADS_Config.MAINTENANCE
    )
end

function M.getCloggingCondition(clogging)
    local cleanliness = 1 - clamp01(clogging, 0)
    if cleanliness >= 0.75 then
        return "ads_inspection_status_clean"
    elseif cleanliness >= 0.50 then
        return "ads_inspection_status_slightly_dirty"
    elseif cleanliness >= 0.25 then
        return "ads_inspection_status_dirty"
    end
    return "ads_inspection_status_critically_clogged"
end

function M.getVisualPointCondition(vehicle, key, opened)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if key == M.IMPLEMENT_FASTENERS_KEY and ADS_Consumables.isConsumableApplicable(vehicle, key) then
        return M.getFastenersCondition(ADS_Consumables.getConsumableState(vehicle, key).level)
    end
    if spec == nil then
        if mowerPoints.has(vehicle) or ADS_Headers ~= nil and ADS_Headers.getProfile(vehicle) ~= nil then
            if FLUID_CONDITION_KEYS[key] ~= nil then
                local condition, level = M.getVisualFluidReading(vehicle, key)
                return condition, level, "dipstick"
            end
            if key == "hydraulicOilFilter" and ADS_Consumables.isConsumableApplicable(vehicle, key) then
                return ADS_Consumables.getVisualConditionKey(key, ADS_Consumables.getConsumableState(vehicle, key) or {})
            end
        end
        if M.isLubricationPointKey(key) and M.getLubricationPointOffset(vehicle, key) ~= nil
            and ADS_Consumables ~= nil and ADS_Consumables.getLubricationLevel ~= nil then
            return M.getLubricationCondition(ADS_Consumables.getLubricationLevel(vehicle, {key}))
        end
        return nil
    end
    if FLUID_CONDITION_KEYS[key] ~= nil then
        local condition, level = M.getVisualFluidReading(vehicle, key)
        return condition, level, "dipstick"
    end
    local consumables = spec.consumables or {}
    if key == "airFilter" or key == "battery" then
        return ADS_Consumables.getVisualConditionKey(key, consumables[key] or {})
    elseif opened and consumables[key] ~= nil then
        return ADS_Consumables.getVisualConditionKey("airFilter", consumables[key])
    elseif key == "radiator" then
        return M.getCloggingCondition(spec.radiatorClogging)
    elseif key == "airIntake" then
        return M.getCloggingCondition(spec.airIntakeClogging)
    elseif M.isLubricationPointKey(key) then
        return M.getLubricationCondition((consumables[key] or {}).level)
    end
end

-- External symptoms (the window's findings panel), one per component:
-- {componentId, textKey, componentNameKey?}. A component fault from the registry,
-- past the finding's startProgress and applicable to this vehicle; the furthest stage wins.
-- The manual inspection shows each as its own point. An implement frame has one
-- point even when both wear deformation and a crack are visible.
function M.getVisualFindings(vehicle)
    local findings = {}
    if vehicle == nil or vehicle.getActiveBreakdowns == nil or ADS_VehiclePerformance == nil then
        return findings
    end
    local implement = vehicle.spec_AdvancedDamageSystem == nil and vehicle.spec_AdvancedDamageSystemImplement ~= nil
    if implement and (ADS_ImplementState == nil or not ADS_ImplementState.isSupportedImplement(vehicle)) then
        return findings
    end
    local registry = ADS_VehiclePerformance.ConditionRegistry or {}
    local byComponent = {}
    for breakdownId, breakdown in pairs(vehicle:getActiveBreakdowns() or {}) do
        local entry = registry[breakdownId]
        if entry ~= nil and entry.kind == ADS_VehiclePerformance.CONDITION_KINDS.COMPONENT then
            local componentId = breakdown.componentId or entry.componentId or tostring(breakdownId)
            local progress = math.clamp(tonumber(breakdown.breakdownProgress) or 0, 0, 1)
            for _, finding in ipairs(entry.inspection or {}) do
                local start = tonumber(finding.startProgress) or 0
                if finding.additional ~= nil and progress >= start
                    and ADS_VehiclePerformance.isEntryApplicable(vehicle, finding) then
                    local current = byComponent[componentId]
                    if current == nil or start >= current.startProgress then
                        if current == nil then
                            current = {componentId = componentId}
                            byComponent[componentId] = current
                            findings[#findings + 1] = current
                        end
                        local definition = finding.showComponentName and ADS_Components.getComponentDefinition(componentId)
                        current.componentNameKey = definition and definition.name or nil
                        current.textKey, current.startProgress = finding.additional, start
                    end
                end
            end
        end
    end
    if implement and ADS_VehiclePerformance.resolveEffect ~= nil then
        local effect = ADS_VehiclePerformance.resolveEffect(vehicle, "IMPLEMENT_WORK_AREA_SKIP")
        for _, contribution in ipairs(effect ~= nil and effect.contributions or {}) do
            local source = contribution.source
            -- A larger skip from another fault can win the effect without erasing
            -- the underlying deformation. Debug skips are not physical damage.
            if source ~= nil and source.kind == "wear" and source.componentId == "implementFrame"
                and contribution.value > 0 then
                local frameFinding = byComponent.implementFrame
                if frameFinding ~= nil then
                    frameFinding.textKey = "ads_inspection_finding_implement_frame_cracked_and_deformed"
                else
                    findings[#findings + 1] = {componentId = "implementFrame",
                        textKey = "ads_inspection_finding_implement_frame_deformed"}
                end
                break
            end
        end
    end
    -- Stable order, so point placement does not depend on table iteration.
    table.sort(findings, function(a, b) return a.componentId < b.componentId end)
    return findings
end

-- ==========================================================
--                MANUAL INSPECTION POINTS
-- ==========================================================

local pointCache = setmetatable({}, {__mode = "k"})
local debugVehicle

local function isPointVehicleReady(vehicle)
    if vehicle == nil or vehicle.isDeleted or vehicle.rootNode == nil or vehicle.rootNode == 0 then return false end
    local spec = vehicle.spec_AdvancedDamageSystem
    return spec ~= nil and spec.consumables ~= nil and spec.adsVehicleCapabilities ~= nil
        and not (vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded())
end

local function buildTractorPtoPoint(vehicle, geometry, hitch, saved)
    if not isPointApplicable(vehicle, "ptoLubrication") then return nil end
    local marker = ADS_VehicleProfile.getCatalogValue(vehicle, pointCatalogPaths.ptoLubrication)
    local source, shifts = "catalog", {}
    if marker == nil then
        local outlet = geometry and geometry.ptoOutlet or getTractorPtoOutlet(vehicle)
        if outlet == nil then return nil end
        marker = {outlet[1], outlet[2], outlet[3], node = outlet.node}
        source = "inferred"
        local occupied = geometry and geometry.ptoReservations
        if not occupied then
            occupied = {}
            if saved then reserveSavedPositions(vehicle, occupied, marker.node) end
        end
        if hitch.applicable and not hasSavedInspection(saved, "hitchLubrication") then
            occupied[#occupied + 1] = {localToLocal(hitch.marker.node or vehicle.rootNode, marker.node,
                hitch.marker[1], hitch.marker[2], hitch.marker[3])}
        end
        -- Stay at shaft height. The nearest free lateral position is on the
        -- edge of a neighbour's clearance radius, at most one gap from the PTO.
        local gap = ADS_Config.SERVICE_POINTS.POINT_MIN_SEPARATION
        local x, y, z = marker[1], marker[2], marker[3]
        local function clear(at)
            return isClearOfPoints(at, y, z, occupied, gap * gap - 1e-9, "ptoLubrication")
        end
        if not clear(x) then
            for _, other in ipairs(occupied) do
                local span = gap * gap - (y - other[2])^2 - (z - other[3])^2
                if span > 0 and other.savedKey ~= "ptoLubrication" then
                    for side = -1, 1, 2 do
                        local candidate = other[1] + side * math.sqrt(span)
                        local distance = math.abs(candidate - x)
                        if distance <= gap + 1e-9 and (not shifts.separation or distance < shifts.separation
                            or (distance == shifts.separation and candidate < marker[1])) and clear(candidate) then
                            marker[1], shifts.separation = candidate, distance
                        end
                    end
                end
            end
            shifts.separationFailed = shifts.separation == nil
        end
    end
    return {marker = marker, reach = marker, source = source, applicable = true, shifts = shifts}
end

-- Built once per vehicle. Retain the original service-bay anchors for the spacing
-- of non-fluid points, so a relocated filler cannot move a grease or cleaning point.
local function buildPointEntry(vehicle)
    local config = ADS_Config.SERVICE_POINTS
    local limits = getPointLimits(vehicle)
    local width, height, length = limits.width, limits.height, limits.length
    local centerX, bottomY, centerZ = limits.centerX, limits.bottomY, limits.centerZ
    local minX, maxX, minZ, maxZ, maxY = limits.minX, limits.maxX, limits.minZ, limits.maxZ, limits.maxY
    local minSquared = config.POINT_MIN_SEPARATION * config.POINT_MIN_SEPARATION
    local geometry = getInferredGeometry(vehicle)

    local occupied = {}
    local saved = reserveSavedPositions(vehicle, occupied)
    for _, key in ipairs(M.DRAIN_KEYS) do
        if ADS_Consumables.isConsumableApplicable(vehicle, key) then
            local marker = getBaseDrainMarker(vehicle, key) or getFluidFallback(vehicle, key)
            occupied[#occupied + 1] = {getRootPosition(vehicle, marker)}
        end
    end

    local entry = {}
    for _, key in ipairs(standardPointKeys) do
        local source = "catalog"
        local marker = ADS_VehicleProfile.getCatalogValue(vehicle, pointCatalogPaths[key])
        if marker == nil then
            source = "inferred"
            marker = geometry and geometry.points and geometry.points[key] or nil
        end
        if marker == nil then
            source = "fallback"
            local fallback = config.POINT_FALLBACK[key] or {0, 0.5, 0}
            marker = {centerX + width * fallback[1], bottomY + height * fallback[2], centerZ + length * fallback[3]}
        end
        local resolved = {marker[1], marker[2], marker[3], node = marker.node}
        -- Inferred points arrive already settled by their family; report those shifts too.
        local inferred = source == "inferred" and marker.shifts or {}
        local shifts = {width = inferred.width, height = inferred.height, length = inferred.length,
            separation = inferred.separation, separationFailed = inferred.separationFailed}
        -- Catalog markers are authored positions. Component-local inferred points are
        -- bounded by the inferring family in their own frame; both skip the passes below.
        if source ~= "catalog" and not marker.hitchPivot and resolved.node == nil then
            keepOnBody(vehicle, resolved)
            local x = math.max(minX, math.min(resolved[1], maxX))
            local y = math.min(resolved[2], maxY)
            local z = math.max(minZ, math.min(resolved[3], maxZ))
            shifts.width = (shifts.width or 0) + x - resolved[1]
            shifts.height = (shifts.height or 0) + y - resolved[2]
            shifts.length = (shifts.length or 0) + z - resolved[3]
            local clearZ, clear = findClearZ(x, y, z, occupied, minSquared, minZ, maxZ, key)
            shifts.separation = (shifts.separation or 0) + clearZ - z
            shifts.separationFailed = shifts.separationFailed or not clear
            resolved[1], resolved[2], resolved[3] = x, y, clearZ
            if clearZ ~= z then keepOnBody(vehicle, resolved) end
        end
        local applicable = isPointApplicable(vehicle, key)
        if applicable and not hasSavedInspection(saved, key) then
            occupied[#occupied + 1] = {getRootPosition(vehicle, resolved)}
        end
        entry[key] = {marker = resolved, reach = resolved, source = source, applicable = applicable, shifts = shifts}
    end
    entry.ptoLubrication = buildTractorPtoPoint(vehicle, geometry, entry.hitchLubrication, saved)
    if geometry then geometry.ptoReservations = nil end
    return entry
end

function getPointEntry(vehicle)
    if not isPointVehicleReady(vehicle) then return nil end
    local entry = pointCache[vehicle]
    if entry == nil then
        entry = buildPointEntry(vehicle)
        pointCache[vehicle] = entry
    end
    return entry
end

-- Pure geometry, no mode or applicability checks: marker, then the point reach is
-- measured from (the marker itself unless a family needs a separate reach point).
function M.getPointOffset(vehicle, key)
    if harvestGreaseIndex[key] ~= nil then return M.getLubricationPointOffset(vehicle, key) end
    local entry = pointCatalogPaths[key] ~= nil and getPointEntry(vehicle) or nil
    local point = entry ~= nil and entry[key] or nil
    if point ~= nil then return point.marker, point.reach end
end

function M.isHarvestLubricationPointKey(key)
    return harvestGreaseIndex[key] ~= nil
end

local buildHarvestGreasePoints, getHarvestGreaseApproach

do
    local function getHitFrame(node, probe)
        while node ~= nil and node ~= 0 do
            if probe.moving[node] then return nil, true end
            if probe.frames[node] then return node end
            node = getParent(node)
        end
    end

    local function onPanelHit(probe, actor, x, y, z, distance, nx, ny, nz, subShape, shape)
        if distance >= probe.distance then return true end
        if getHasTrigger ~= nil and ((actor ~= nil and actor ~= 0 and getHasTrigger(actor))
            or (shape ~= nil and shape ~= 0 and getHasTrigger(shape))) then return true end
        local frame, moving = getHitFrame(shape, probe)
        if frame == nil and not moving then frame = getHitFrame(actor, probe) end
        if frame ~= nil then probe.distance, probe.frame = distance, frame end
        return true
    end

    local function rayToPanel(vehicle, probe, side, y, z)
        if raycastAll == nil or localDirectionToWorld == nil or getParent == nil
            or CollisionFlag == nil or CollisionFlag.VEHICLE == nil then return end
        local root, limits = vehicle.rootNode, probe.limits
        local startX = limits.centerX + side * (probe.outerWidth + ADS_Config.SERVICE_POINTS.EXTERIOR_ACCESS.PROBE_MARGIN)
        local wx, wy, wz = localToWorld(root, startX, y, z)
        local dx, dy, dz = localDirectionToWorld(root, -side, 0, 0)
        probe.distance, probe.frame = math.huge, nil
        raycastAll(wx, wy, wz, dx, dy, dz, probe.outerWidth, "hit", probe, CollisionFlag.VEHICLE, false, true)
        if probe.frame ~= nil then return startX - side * probe.distance, probe.frame end
    end

    local function makeOffset(vehicle, frame, x, y, z)
        if frame == nil or frame == vehicle.rootNode then return {x, y, z} end
        local offset = {localToLocal(vehicle.rootNode, frame, x, y, z)}
        offset.node = frame
        return offset
    end

    local function approachX(vehicle, probe, side, x, y, z)
        local exterior = ADS_Config.SERVICE_POINTS.EXTERIOR_ACCESS
        local panel = rayToPanel(vehicle, probe, side, y, z)
        local lower = rayToPanel(vehicle, probe, side, probe.limits.bottomY + exterior.LOWER_PROBE_HEIGHT, z)
        local outer = math.max(x * side, (panel or x) * side, (lower or x) * side)
        -- Wheel shapes are not included in every vehicle collision ray. Use their
        -- physical dimensions for the approach only, including the outer duals.
        for _, wheel in ipairs(probe.wheels) do
            local centerX = wheel.shapeX or wheel.x
            if centerX * side > probe.limits.centerX * side and math.abs(z - (wheel.shapeZ or wheel.z)) <= wheel.radius then
                outer = math.max(outer, centerX * side + wheel.halfWidth)
            end
        end
        return outer * side
    end

    local function makeReach(vehicle, marker, side, x, y, z)
        local clearance = ADS_Config.SERVICE_POINTS.EXTERIOR_ACCESS.MARKER_CLEARANCE
        local reach = makeOffset(vehicle, marker.node, x + side * clearance, y, z)
        reach.exteriorSide = side
        return reach
    end

    getHarvestGreaseApproach = function(vehicle, marker, probe)
        local x, y, z = getRootPosition(vehicle, marker)
        local side = x < probe.limits.centerX and -1 or 1
        return makeReach(vehicle, marker, side, approachX(vehicle, probe, side, x, y, z), y, z)
    end

    local function createProbe(vehicle, limits, header)
        local probe = {frames = {[vehicle.rootNode] = true}, moving = {}, wheels = {},
            limits = limits, outerWidth = limits.width * 0.5, hit = onPanelHit}
        for _, component in ipairs(vehicle.components or {}) do probe.frames[component.node] = true end
        if header ~= nil and header.rootNode ~= nil and header.rootNode ~= 0 then
            probe.frames[header.rootNode] = "header"
            for _, component in ipairs(header.components or {}) do probe.frames[component.node] = "header" end
            local x = localToLocal(header.rootNode, vehicle.rootNode, 0, 0, 0)
            probe.outerWidth = math.max(probe.outerWidth, math.abs(x - limits.centerX) + ((header.size or {}).width or 0) * 0.5)
        end
        local pipe = vehicle.spec_pipe or {}
        local animated = vehicle.spec_animatedVehicle
        local animation = animated ~= nil and (animated.animations or {})[pipe.animation and pipe.animation.name]
        for _, list in ipairs({pipe.nodes or {}, animation and animation.parts or {}}) do
            for _, part in ipairs(list) do
                if part.node ~= nil and part.node ~= 0 and not probe.frames[part.node] then
                    probe.moving[part.node] = true
                end
            end
        end
        local wheelRegions = {}
        for _, wheel in ipairs(vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels or {}) do
            if wheel.repr ~= nil and not probe.frames[wheel.repr] then probe.moving[wheel.repr] = true end
            local physics = wheel.physics
            if physics ~= nil and physics.positionZ ~= nil and physics.radius ~= nil and wheel.node ~= nil and wheel.node ~= 0 then
                local px, py, pz = physics.positionX or 0, physics.positionY or 0, physics.positionZ
                local x, _, z = localToLocal(wheel.node, vehicle.rootNode, px, py, pz)
                local halfWidth = (physics.wheelShapeWidth or physics.width or 0) * 0.5
                local region = {x = x, z = z, halfWidth = halfWidth, radius = physics.radius}
                -- FS25 already mirrors this offset along the wheel axle. Keep the
                -- drive node as the reference for crawler links and the feeder house.
                local offset = physics.wheelShapeWidthOffset or 0
                if offset ~= 0 then
                    region.shapeX, _, region.shapeZ = localToLocal(wheel.node, vehicle.rootNode,
                        px + offset * (physics.axleX or 1), py + offset * (physics.axleY or 0),
                        pz + offset * (physics.axleZ or 0))
                end
                probe.wheels[#probe.wheels + 1] = region
                wheelRegions[wheel] = region
                probe.outerWidth = math.max(probe.outerWidth, math.abs((region.shapeX or x) - limits.centerX) + halfWidth)
            end
        end
        for _, crawler in ipairs(vehicle.spec_crawlers ~= nil and vehicle.spec_crawlers.crawlers or {}) do
            if crawler.linkNode ~= nil and not probe.frames[crawler.linkNode] then probe.moving[crawler.linkNode] = true end
            local minZ, maxZ, x, halfWidth
            for _, entry in ipairs(crawler.wheels or {}) do
                local wheel = wheelRegions[entry.wheel]
                if wheel ~= nil then
                    minZ = math.min(minZ or math.huge, wheel.z - wheel.radius)
                    maxZ = math.max(maxZ or -math.huge, wheel.z + wheel.radius)
                    x = wheel.x
                    halfWidth = math.max(halfWidth or 0, wheel.halfWidth)
                end
            end
            if minZ ~= nil then
                halfWidth = math.max(halfWidth, (crawler.trackWidth or 1) * 0.5)
                probe.wheels[#probe.wheels + 1] = {x = x, z = (minZ + maxZ) * 0.5,
                    halfWidth = halfWidth, radius = (maxZ - minZ) * 0.5}
                probe.outerWidth = math.max(probe.outerWidth, math.abs(x - limits.centerX) + halfWidth)
            end
        end
        return probe
    end

    local function findPanel(vehicle, probe, z, side, occupied, key)
        local config = ADS_Config.SERVICE_POINTS.HARVEST_LUBRICATION_ACCESS
        local limits = probe.limits
        for _, step in ipairs(config.LONGITUDINAL_STEPS) do
            local candidateZ = z + step
            if candidateZ >= limits.minZ and candidateZ <= limits.maxZ then
                for _, height in ipairs(config.HEIGHTS) do
                    local y = limits.bottomY + height
                    local x, frame = rayToPanel(vehicle, probe, side, y, candidateZ)
                    if x ~= nil and probe.frames[frame] == true then
                        local clear = true
                        for _, point in ipairs(occupied) do
                            if point.savedKey ~= key and
                                (x - point[1])^2 + (y - point[2])^2 + (candidateZ - point[3])^2 < point.separation^2 then
                                clear = false
                                break
                            end
                        end
                        if clear then
                            local outer = approachX(vehicle, probe, side, x, y, candidateZ)
                            if (outer - x) * side <= config.MAX_APPROACH_OVERHANG then
                                local marker = makeOffset(vehicle, frame, x - side * config.PANEL_INSET, y, candidateZ)
                                marker.onBodyPanel = true
                                return marker, makeReach(vehicle, marker, side, outer, y, candidateZ)
                            end
                        end
                    end
                end
            end
        end
    end

    -- Pipe animations may also move a latch, a folding extension and a flap.
    -- Prefer the largest rotation on the fixed frame, excluding downstream joints.
    local function getAugerPivot(vehicle, pipe, probe)
        local animated = vehicle.spec_animatedVehicle
        local animation = animated and (animated.animations or {})[pipe.animation and pipe.animation.name]
        local rotations, order = {}, {}
        local function record(node, dx, dy, dz)
            local swing = math.max(math.abs(dx), math.abs(dy), math.abs(dz))
            if swing == 0 then return end
            if not rotations[node] then order[#order + 1] = node end
            rotations[node] = math.max(rotations[node] or 0, swing)
        end
        for _, part in ipairs(animation and animation.parts or {}) do
            for _, value in ipairs(part.animationValues or {}) do
                local node, first, last = value.node, value.startValue, value.endValue
                if value.name == "rotation" and node and node ~= 0 and first and last then
                    record(node, last[1] - first[1], last[2] - first[2], last[3] - first[3])
                end
            end
        end
        for node, curve in pairs(animation and animation.curvesByNode or {}) do
            if curve.hasRotation then
                local first = curve.keyframes[1]
                for _, last in ipairs(curve.keyframes) do
                    record(node, last.rx - first.rx, last.ry - first.ry, last.rz - first.rz)
                end
            end
        end
        local pivot, largest = nil, 0
        for _, node in ipairs(order) do
            local swing = rotations[node]
            local parent = getParent(node)
            while parent and parent ~= 0 and not probe.frames[parent] and not rotations[parent] do
                parent = getParent(parent)
            end
            if probe.frames[parent] == true and swing > largest then
                pivot, largest = node, swing
            end
        end
        local base = pipe.nodes and pipe.nodes[1]
        pivot = pivot or (base and base.node)
        if not pivot or pivot == 0 or pivot == vehicle.rootNode then return end
        local x, y, z = localToLocal(pivot, vehicle.rootNode, 0, 0, 0)
        local side = x < probe.limits.centerX and -1 or 1
        return {x + side * ADS_Config.SERVICE_POINTS.HARVEST_LUBRICATION_ACCESS.AUGER_PIVOT_RADIUS, y, z}
    end

    buildHarvestGreasePoints = function(vehicle, cache, header)
        local config = ADS_Config.SERVICE_POINTS
        local limits = getPointLimits(vehicle)
        local root = vehicle.rootNode
        local probe = createProbe(vehicle, limits, header)
        local layout = config.HARVEST_LUBRICATION_ACCESS
        local caps = vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities
        local profile = caps.harvestProfile or {}
        local positions = layout.SEARCH_POSITIONS[profile.id] or layout.SEARCH_POSITIONS.generic
        local engineX
        if ADS_VehicleProfile.getHarvesterServicePosition ~= nil then
            engineX = ADS_VehicleProfile.getHarvesterServicePosition(vehicle, "engine")
        end
        local bank = (engineX or 0) > limits.centerX and -1 or 1
        local pipe = vehicle.spec_pipe or {}
        local pipeX, pipeZ
        -- Use only an outer pivot attached directly to the stationary component;
        -- the downstream tip changes position as the auger or spout moves.
        if getParent ~= nil then
            local animated = vehicle.spec_animatedVehicle
            local animation = animated ~= nil and (animated.animations or {})[pipe.animation and pipe.animation.name]
            for _, list in ipairs({animation and animation.parts or {}, pipe.nodes or {}}) do
                for _, part in ipairs(list) do
                    if part.node ~= nil and part.node ~= 0 and probe.frames[getParent(part.node)] == true then
                        local x, _, z = localToLocal(part.node, root, 0, 0, 0)
                        pipeX, pipeZ = x, z
                        break
                    end
                end
                if pipeX ~= nil then break end
            end
        end
        local frontAxleZ
        for _, wheel in ipairs(probe.wheels) do frontAxleZ = math.max(frontAxleZ or wheel.z, wheel.z) end
        local feederZ
        if AttacherJoints ~= nil and vehicle.spec_attacherJoints ~= nil then
            for _, joint in ipairs(vehicle.spec_attacherJoints.attacherJoints or {}) do
                if joint.jointType ~= nil and (joint.jointType == AttacherJoints.JOINTTYPE_CUTTER
                    or joint.jointType == AttacherJoints.JOINTTYPE_CUTTERHARVESTER)
                    and joint.jointTransform ~= nil and joint.jointTransform ~= 0 then
                    local _, _, z = localToLocal(joint.jointTransform, root, 0, 0, 0)
                    feederZ = math.max(feederZ or z, z)
                end
            end
        end
        local occupied, points = {}, {}
        local saved = reserveSavedPositions(vehicle, occupied)
        local function occupy(marker, key)
            if marker == nil or (key and saved and saved["grease/" .. key .. "/marker"]) then return end
            local point = {getRootPosition(vehicle, marker)}
            point.separation = key and layout.MIN_GREASE_SEPARATION or config.POINT_MIN_SEPARATION
            occupied[#occupied + 1] = point
        end
        for _, key in ipairs(standardPointKeys) do occupy((M.getInspectionPointOffset(vehicle, key, true))) end
        for _, key in ipairs(M.DRAIN_KEYS) do
            occupy((M.getInspectionFluidOffset(vehicle, key, true)))
            occupy((M.getInspectionFluidOffset(vehicle, key, false)))
        end
        for _, key in ipairs(ADS_Consumables.FIELD_FILTER_KEYS or {}) do occupy((M.getFilterInteractionOffset(vehicle, key))) end
        for _, key in ipairs(harvestGreaseKeys) do
            if isPointApplicable(vehicle, key) then
                local authored = ADS_VehicleProfile.getCatalogValue(vehicle, pointCatalogPaths[key])
                local auger = key == "harvestUnloadingLubrication" and profile.unloading == "auger"
                if authored ~= nil then
                    local marker = {authored[1], authored[2], authored[3], node = authored.node, onBodyPanel = true}
                    local reach = auger and marker or getHarvestGreaseApproach(vehicle, marker, probe)
                    points[key] = {marker = marker, reach = reach, source = "catalog"}
                    occupy(marker, key)
                elseif auger and getParent ~= nil then
                    local marker = getAugerPivot(vehicle, pipe, probe)
                    if marker then
                        points[key] = {marker = marker, reach = marker, source = "augerPivot"}
                        occupy(marker, key)
                    end
                end
            end
        end
        for index, key in ipairs(harvestGreaseKeys) do
            if points[key] == nil and isPointApplicable(vehicle, key) then
                local categoryZ = limits.centerZ + positions[index] * limits.length
                local hintZ, side = categoryZ, bank
                if index == 1 then
                    hintZ = feederZ and (feederZ - 0.45) or (frontAxleZ and math.max(categoryZ, frontAxleZ + 0.45) or categoryZ)
                elseif index == 2 and frontAxleZ ~= nil then
                    hintZ = math.min(categoryZ, frontAxleZ - 0.75)
                elseif index == 3 and pipeX ~= nil then
                    hintZ = pipeZ
                    if math.abs(pipeX - limits.centerX) > config.POINT_BODY_INSET then
                        side = pipeX < limits.centerX and -1 or 1
                    end
                end
                hintZ = math.max(limits.minZ, math.min(hintZ, limits.maxZ))
                local marker, reach = findPanel(vehicle, probe, hintZ, side, occupied, key)
                if marker == nil and categoryZ ~= hintZ then
                    marker, reach = findPanel(vehicle, probe, categoryZ, side, occupied, key)
                end
                if marker == nil and index == 2 and points.harvestDriveLubrication ~= nil
                    and points.harvestDriveLubrication.marker ~= nil then
                    local x, _, z = getRootPosition(vehicle, points.harvestDriveLubrication.marker)
                    local driveSide = x < limits.centerX and -1 or 1
                    marker, reach = findPanel(vehicle, probe, z - layout.MIN_GREASE_SEPARATION, driveSide, occupied, key)
                end
                if marker == nil then marker, reach = findPanel(vehicle, probe, categoryZ, -side, occupied, key) end
                local editorAnchor = {limits.centerX + side * limits.width * 0.4,
                    limits.bottomY + layout.HEIGHTS[1], hintZ, onBodyPanel = true}
                keepOnBody(vehicle, editorAnchor)
                points[key] = {marker = marker, reach = reach, editorAnchor = editorAnchor, source = "panel"}
                occupy(marker, key)
            end
        end
        cache.points, cache.probe = points, probe
    end
end

local function getHarvestGreaseOffset(vehicle, key, defaultsOnly, forEditor)
    if not isPointVehicleReady(vehicle) or vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities.harvestProfile == nil
        or not isPointApplicable(vehicle, key) then return nil end
    local cache = getExteriorOffsets(vehicle, "harvestGrease")
    if cache.base == nil then
        -- The editor's saved frame must stay the same when a cutter is added
        -- or removed, even if the automatic marker moves to another section.
        cache.base = {}
        buildHarvestGreasePoints(vehicle, cache.base)
    end
    local point = cache.base.points[key]
    if point == nil then return nil end
    local marker = point.marker or point.editorAnchor
    local edited = resolveOverride(vehicle, "grease", key, "marker", marker, defaultsOnly)
    if forEditor then return edited end
    if edited ~= marker and key == "harvestUnloadingLubrication"
        and vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities.harvestProfile.unloading == "auger" then
        return edited, edited, "override"
    end

    local cutters = vehicle.spec_combine and vehicle.spec_combine.attachedCutters
    local header = cutters ~= nil and next(cutters) or nil
    if header == vehicle then header = nil end
    local headerNode = header ~= nil and header.rootNode or nil
    if cache.headerNode ~= headerNode then
        -- Recheck the approach when a mounted cutter changes the front service bay.
        cache.headerNode = headerNode
        cache.mounted, cache.editedReach = nil, nil
        if headerNode ~= nil then
            cache.mounted = {}
            buildHarvestGreasePoints(vehicle, cache.mounted, header)
        end
    end
    local geometry = cache.mounted or cache.base
    if edited ~= marker then
        if cache.editedReach == nil then cache.editedReach = {} end
        if cache.editedReach[edited] == nil then
            local reach = getHarvestGreaseApproach(vehicle, edited, geometry.probe)
            reach.editedMarker = edited
            cache.editedReach[edited] = reach
        end
        return edited, cache.editedReach[edited], "override"
    end
    point = geometry.points[key]
    if point ~= nil then return point.marker, point.reach, point.source end
end

function M.getEditableHarvestGreaseOffset(vehicle, key, defaultsOnly)
    if harvestGreaseIndex[key] ~= nil then return getHarvestGreaseOffset(vehicle, key, defaultsOnly, true) end
end

-- Applicable service points, with the original tractor marker for visual checks.
function M.getInspectionPointOffset(vehicle, key, forInspection, defaultsOnly)
    if mowerPoints.has(vehicle) then
        if key == M.IMPLEMENT_FASTENERS_KEY then return M.getImplementFastenersOffset(vehicle, defaultsOnly) end
        if key == "hydraulicOilFilter" and mowerPoints.hasFluid(vehicle, key) then
            return M.getFilterInteractionOffset(vehicle, key, defaultsOnly)
        end
        if mowerPoints.greaseRoles[key] then
            local marker = mowerPoints.get(vehicle, key, mowerPoints.greaseRoles[key])
            if marker == nil then return nil end
            marker = resolveOverride(vehicle, "grease", key, "marker", marker, defaultsOnly)
            if forInspection then marker = resolveOverride(vehicle, "grease", key, "check", marker, defaultsOnly) end
            return marker, marker
        end
    end
    if vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement ~= nil then
        if key == M.IMPLEMENT_FASTENERS_KEY then
            return M.getImplementFastenersOffset(vehicle, defaultsOnly)
        end
        if key == "hydraulicOilFilter" and ADS_Headers ~= nil and ADS_Headers.getProfile(vehicle) ~= nil then
            return M.getFilterInteractionOffset(vehicle, key, defaultsOnly)
        end
        return M.getLubricationPointOffset(vehicle, key, defaultsOnly)
    end
    if harvestGreaseIndex[key] ~= nil then return getHarvestGreaseOffset(vehicle, key, defaultsOnly) end
    local entry = pointCatalogPaths[key] ~= nil and getPointEntry(vehicle) or nil
    local point = entry ~= nil and entry[key] or nil
    if point ~= nil and point.applicable then
        local marker, reach = resolveInteractionOffset(vehicle, "manual", key, point.marker, point.reach,
            point.source == "catalog" or key == "ptoLubrication"
                or (key == "hitchLubrication" and keepsTractorInspectionMarker(vehicle)))
        if M.isLubricationPointKey(key) then
            -- A tractor can have a separate, accessible grease nipple beside the
            -- inspection marker. The gun and the reach check must use the same edit.
            local grease = resolveOverride(vehicle, "grease", key, "marker", marker, defaultsOnly)
            if grease ~= marker then reach = grease end
            if not forInspection then return grease, reach end
            if keepsTractorInspectionMarker(vehicle) then marker = point.marker end
            local check = resolveOverride(vehicle, "grease", key, "check", marker, defaultsOnly)
            if check ~= marker and check.exteriorSide ~= nil then reach = check end
            return check, reach
        end
        if forInspection and keepsTractorInspectionMarker(vehicle) then marker = point.marker end
        local edited = resolveOverride(vehicle, "manual", key, "marker", marker, defaultsOnly)
        if edited ~= marker then return edited, edited end
        return marker, reach
    end
end

-- Grease gun: shared inspection points on powered machines and dedicated anchors on implements.
local lubricationPointKeys = {}
for _, key in ipairs(M.LUBRICATION_POINT_KEYS) do lubricationPointKeys[key] = true end

function M.isLubricationPointKey(key)
    return lubricationPointKeys[key] == true
end

local implementGreaseKeys = {implementJointLubrication = true, implementBearingLubrication = true, implementChainLubrication = true}
local implementGreasePoints = setmetatable({}, {__mode = "k"})
local implementFastenersPoints = setmetatable({}, {__mode = "k"})

local function getImplementAnimationPivot(vehicle, animationNames, preferCentral)
    local animated = vehicle.spec_animatedVehicle
    if animated == nil or animated.animations == nil then return nil end

    local config = ADS_Config.SERVICE_POINTS.IMPLEMENT_GREASE
    local rotations, moving, translating = {}, {}, {}
    local function recordRotation(node, x, y, z)
        if node == nil or node == 0 then return end
        local swing = math.max(math.abs(x), math.abs(y), math.abs(z))
        if swing > 0 then moving[node] = true end
        if swing >= config.MIN_HINGE_ROTATION then
            -- Wing hinges and turnover axes usually rotate around Z.
            rotations[node] = math.max(rotations[node] or 0, swing + math.abs(z))
        end
    end
    for _, animationName in ipairs(animationNames) do
        local animation = animated.animations[animationName]
        if animation ~= nil then
            for _, part in ipairs(animation.parts or {}) do
                for _, value in ipairs(part.animationValues or {}) do
                    if value.name == "rotation" and value.startValue ~= nil and value.endValue ~= nil then
                        local first, last = value.startValue, value.endValue
                        recordRotation(value.node, last[1] - first[1], last[2] - first[2], last[3] - first[3])
                    elseif value.name == "translation" and value.node ~= nil then
                        moving[value.node], translating[value.node] = true, true
                    end
                end
            end
            for node, curve in pairs(animation.curvesByNode or {}) do
                if curve.hasTranslation then moving[node], translating[node] = true, true end
                if curve.hasRotation then
                    local first = curve.keyframes[1]
                    for _, last in ipairs(curve.keyframes) do
                        recordRotation(node, last.rx - first.rx, last.ry - first.ry, last.rz - first.rz)
                    end
                end
            end
        end
    end

    local root = vehicle.rootNode
    local limits = preferCentral and getPointLimits(vehicle) or nil
    local bestNode, bestRank, bestScore, bestName
    local function consider(node, score)
        if node == root then return end
        local name = getName(node):lower()
        if name:find("wheel", 1, true) or name:find("hydraulic", 1, true) or name:find("lock", 1, true)
            or name:find("marker", 1, true) or name:find("foliage", 1, true) then return end

        local stable = not translating[node]
        local parent = getParent(node)
        while parent ~= 0 and parent ~= root do
            -- A separate animation driver group can be far from the visible frame.
            if getName(parent):lower() == "animations" then return end
            stable = stable and not moving[parent]
            parent = getParent(parent)
        end

        local rank = 0
        -- Secondary physics components can also move while folding. Only
        -- compare measured positions on the central, stationary hierarchy so
        -- the selected hinge doesn't depend on the pose at first use.
        if limits ~= nil and stable and parent == root then
            local x, y = localToLocal(node, root, 0, 0, 0)
            rank = y + config.MARKER_HEIGHT_OFFSET <= limits.bottomY + config.MAX_HEIGHT_ABOVE_GROUND and 2 or 1
            -- Symmetrical hinges should tie despite transform rounding.
            local lateralDistance = math.floor(math.abs(x - limits.centerX) * 10 + 0.5) * 0.1
            score = score / (1 + lateralDistance / math.max(limits.width, 1))
        end
        if bestRank == nil or rank > bestRank
            or (rank == bestRank and (score > bestScore or (score == bestScore and name < bestName))) then
            bestNode, bestRank, bestScore, bestName = node, rank, score, name
        end
    end
    for node, score in pairs(rotations) do consider(node, score) end
    return bestNode
end

local function getImplementHingeOffset(vehicle, capabilities)
    if capabilities == nil or capabilities.hasJointLubrication == false then return nil end
    if capabilities.header ~= nil then
        local mappings = vehicle.i3dMappings or {}
        local mapping = mappings.adsGreaseFrameJoints or mappings.adsImplementJointLubricationGrease
        local node = mapping and mapping.nodeId
        if node ~= nil and node ~= 0 and (entityExists == nil or entityExists(node)) then
            return {0, 0, 0, node = node}
        end
    end
    local plow = vehicle.spec_plow
    local turn = plow ~= nil and plow.rotationPart ~= nil and plow.rotationPart.turnAnimation or nil
    local foldable = vehicle.spec_foldable
    local catalogNode = ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getObjectCatalogValue ~= nil
        and ADS_VehicleProfile.getObjectCatalogValue(vehicle, "servicePoints.implementJointLubricationNode") or nil
    local mapping = catalogNode ~= nil and vehicle.i3dMappings ~= nil and vehicle.i3dMappings[catalogNode] or nil
    local pivot = mapping ~= nil and mapping.nodeId ~= 0 and mapping.nodeId or nil
    if pivot == nil and turn ~= nil then pivot = getImplementAnimationPivot(vehicle, {turn}, false) end
    if pivot == nil and capabilities.hasFoldable then
        local foldingAnimations = {}
        for _, part in ipairs(foldable ~= nil and foldable.foldingParts or {}) do
            if part.animationName ~= nil then foldingAnimations[#foldingAnimations + 1] = part.animationName end
        end
        pivot = getImplementAnimationPivot(vehicle, foldingAnimations, true)
    end

    if pivot == nil and turn ~= nil then
        local attachable = vehicle.spec_attachable
        local joint = attachable ~= nil and attachable.inputAttacherJoints ~= nil and attachable.inputAttacherJoints[1] or nil
        pivot = joint ~= nil and joint.node ~= 0 and joint.node or nil
    end

    local config = ADS_Config.SERVICE_POINTS.IMPLEMENT_GREASE
    if pivot == nil then
        if turn == nil and not capabilities.hasFoldable and capabilities.hasJointLubrication ~= true then return nil end
        local limits = getPointLimits(vehicle)
        if capabilities.header ~= nil then
            local approach = {limits.centerX, limits.bottomY + math.min(limits.height * 0.6,
                config.MAX_HEIGHT_ABOVE_GROUND), limits.minZ}
            local marker = getHeaderFrameOffset(vehicle, limits, approach, "Hinge", 1)
            approach[1], approach[2] = marker[1], marker[2]
            marker.headerReach = approach
            return marker
        end
        local z = turn ~= nil and limits.maxZ or limits.centerZ
        return {limits.centerX, limits.bottomY + math.min(limits.height * 0.6,
            config.MAX_HEIGHT_ABOVE_GROUND), z}
    end
    local x, y, z = getTranslation(pivot)
    if capabilities.header ~= nil then return {x, y, z, node = getParent(pivot)} end
    local side = x < 0 and -1 or 1
    return {x + side * config.HINGE_SIDE_OFFSET, y + config.MARKER_HEIGHT_OFFSET, z, node = getParent(pivot)}
end

local function getImplementBearingOffset(vehicle, capabilities)
    if capabilities == nil or capabilities.hasRotatingSoilBearings == false then return nil end
    if ADS_VehicleProfile ~= nil and ADS_VehicleProfile.resolveComponentPresence ~= nil
        and not ADS_VehicleProfile.resolveComponentPresence(vehicle, "implementToolBearings", true) then
        return nil
    end

    local node, authored = ADS_ImplementState.findBearingGreaseNode(vehicle, true)
    if authored then return {0, 0, 0, node = node} end

    if capabilities.seeding and capabilities.seeding.isFrontHopper then
        local marker = ADS_VehicleProfile.getObjectCatalogValue(vehicle, "servicePoints.implementBearingLubricationMarker")
        if marker ~= nil then return marker end
    end
    local config = ADS_Config.SERVICE_POINTS.IMPLEMENT_GREASE
    if node == nil then
        if capabilities.tillageProfile ~= "roller" and capabilities.hasRotatingSoilBearings ~= true then return nil end
        local limits = getPointLimits(vehicle)
        return {limits.centerX + limits.width * 0.35, limits.bottomY + math.min(limits.height * 0.55,
            config.MAX_HEIGHT_ABOVE_GROUND), limits.minZ}
    end

    local x, y, z = getTranslation(node)
    return {x, y + config.MARKER_HEIGHT_OFFSET, z - config.BEARING_REAR_OFFSET, node = getParent(node)}
end

local function getFrontLoaderGreaseOffset(vehicle, spec)
    local mapping = vehicle.i3dMappings ~= nil and vehicle.i3dMappings.adsGreaseFrameJoints or nil
    if mapping ~= nil and mapping.nodeId ~= nil and mapping.nodeId ~= 0
        and (entityExists == nil or entityExists(mapping.nodeId)) then
        return {0, 0, 0, node = mapping.nodeId}
    end

    local limits = getPointLimits(vehicle)
    local config = ADS_Config.SERVICE_POINTS.IMPLEMENT_GREASE
    local tool = spec.frontLoaderPivotTool
    local pivot
    if tool ~= nil then
        pivot = tool.delayedNode
        if pivot == nil or pivot == 0 then pivot = tool.node end
    end
    local x, y, z = limits.centerX, limits.bottomY + limits.height * 0.6, limits.centerZ
    local frame = vehicle.rootNode
    if pivot ~= nil and pivot ~= 0 then
        x, y, z = getRootPosition(vehicle, {0, 0, 0, node = pivot})
        local parent = getParent(pivot)
        if parent ~= nil and parent ~= 0 then frame = parent end
    end
    -- Centered axes span both boom arms. The size box can include the carrier
    -- or support legs, so its full width does not locate the end of the pin.
    local side = x < 0 and -1 or 1
    if math.abs(x) < config.HINGE_SIDE_OFFSET then
        x = side * math.min(limits.width * 0.5, config.FRONT_LOADER_HINGE_MAX_HALF_WIDTH)
    end
    x, y = x + side * config.HINGE_SIDE_OFFSET, y + config.MARKER_HEIGHT_OFFSET
    if frame ~= vehicle.rootNode then
        x, y, z = localToLocal(vehicle.rootNode, frame, x, y, z)
    end
    return {x, y, z, node = frame}
end

local function getHeaderBearingOffset(vehicle)
    local mappings = vehicle.i3dMappings or {}
    local authored = mappings.adsGreaseToolBearings or mappings.adsImplementBearingLubricationGrease
    local node = authored and authored.nodeId
    if node ~= nil and node ~= 0 and (entityExists == nil or entityExists(node)) then
        return {0, 0, 0, node = node}
    end

    local name = ADS_VehicleProfile.getObjectCatalogValue(vehicle, "servicePoints.implementBearingLubricationNode")
    local pivot = name and mappings[name]
    node = pivot and pivot.nodeId
    if node ~= nil and node ~= 0 and (entityExists == nil or entityExists(node)) then
        -- Keep the shaft centre in its carrier frame. Editor adjustments then
        -- follow reel lift or wing flex without spinning with the shaft.
        local x, y, z = getTranslation(node)
        return {x, y, z, node = getParent(node)}
    end
    local marker = ADS_VehicleProfile.getObjectCatalogValue(vehicle, "servicePoints.implementBearingLubricationMarker")
    if marker ~= nil then return marker end

    -- Unmapped implements: use the outer side of the frame, away from the
    -- central hitch and the rear row of chain and fluid service points.
    local limits = getPointLimits(vehicle)
    local approach = {limits.centerX - limits.width * 0.42, limits.bottomY + math.min(limits.height * 0.45,
        ADS_Config.SERVICE_POINTS.IMPLEMENT_GREASE.MAX_HEIGHT_ABOVE_GROUND), limits.minZ}
    local offset = getHeaderFrameOffset(vehicle, limits, approach, "Bearing")
    offset.headerReach = approach
    return offset
end

local function getImplementGreaseOffset(vehicle, key, defaultsOnly)
    local spec = vehicle.spec_AdvancedDamageSystemImplement
    local capabilities = spec.implementCapabilities
    if not implementGreaseKeys[key] or spec.isExcludedByPlayer or capabilities == nil
        or vehicle.rootNode == nil or vehicle.rootNode == 0 then return nil end
    if capabilities.header ~= nil then
        if not ADS_Consumables.isConsumableApplicable(vehicle, key) then return nil end
        local offsets = implementGreasePoints[vehicle]
        if offsets == nil then
            offsets = {
                implementJointLubrication = getImplementHingeOffset(vehicle, capabilities),
                implementBearingLubrication = getHeaderBearingOffset(vehicle),
                implementChainLubrication = getHeaderServiceOffset(vehicle, "implementChainLubrication", "Grease")
            }
            implementGreasePoints[vehicle] = offsets
        end
        local offset = resolveOverride(vehicle, "grease", key, "marker", offsets[key], defaultsOnly)
        return offset, offset and offset.headerReach or offset
    end
    if capabilities.isTractorFrontLoader == true then
        if key ~= "implementJointLubrication" then return nil end
        local offsets = implementGreasePoints[vehicle]
        if offsets == nil then
            offsets = {implementJointLubrication = getFrontLoaderGreaseOffset(vehicle, spec)}
            implementGreasePoints[vehicle] = offsets
        end
        local offset = resolveOverride(vehicle, "grease", key, "marker", offsets[key], defaultsOnly)
        return offset, offset
    end
    if capabilities.seeding == nil and (capabilities.tillageProfile == nil or capabilities.tillageProfile == "none") then return nil end

    local offsets = implementGreasePoints[vehicle]
    if offsets == nil then
        local mapping = capabilities.hasJointLubrication ~= false
            and vehicle.i3dMappings ~= nil and vehicle.i3dMappings.adsGreaseFrameJoints or nil
        local node = mapping ~= nil and mapping.nodeId or nil
        offsets = {
            implementJointLubrication = node ~= nil and node ~= 0 and {0, 0, 0, node = node}
                or getImplementHingeOffset(vehicle, capabilities),
            implementBearingLubrication = getImplementBearingOffset(vehicle, capabilities)
        }
        if capabilities.seeding ~= nil and capabilities.seeding.meterDrive == "mechanical" then
            local limits = getPointLimits(vehicle)
            local chain = ADS_VehicleProfile.getObjectCatalogValue(vehicle, "servicePoints.seedMeterDriveMarker")
            offsets.implementChainLubrication = chain or {limits.minX + 0.15,
                limits.bottomY + math.min(limits.height * 0.35, 1), limits.centerZ}
        end
        implementGreasePoints[vehicle] = offsets
    end
    local offset = resolveOverride(vehicle, "grease", key, "marker", offsets[key], defaultsOnly)
    return offset, offset
end

mowerPoints.greaseRoles = {
    implementJointLubrication = "joint",
    implementBearingLubrication = "bearing",
    workUnitLubrication = "bearing",
    implementChainLubrication = "chain"
}

function M.getLubricationPointOffset(vehicle, key, defaultsOnly)
    if mowerPoints.has(vehicle) and mowerPoints.greaseRoles[key] ~= nil then
        return M.getInspectionPointOffset(vehicle, key, false, defaultsOnly)
    end
    if vehicle ~= nil and not vehicle.isDeleted and vehicle.spec_AdvancedDamageSystemImplement ~= nil then
        return getImplementGreaseOffset(vehicle, key, defaultsOnly)
    end
    if harvestGreaseIndex[key] ~= nil then return getHarvestGreaseOffset(vehicle, key, defaultsOnly) end
    if not lubricationPointKeys[key] or not isPointVehicleReady(vehicle)
        or AdvancedDamageSystem.getVehicleCapability(vehicle, "requiresLubrication") ~= true then
        return nil
    end
    return M.getInspectionPointOffset(vehicle, key, false, defaultsOnly)
end

-- Server: whether the player stands within hand reach of the point. Each side builds its
-- point cache once, so the server allows HAND_TOOLS.GREASE_POINT_SERVER_TOLERANCE of slack.
function M.isLubricationPointWithinReach(vehicle, key, px, py, pz, tolerance)
    local _, reach = M.getLubricationPointOffset(vehicle, key)
    if reach == nil or px == nil then return false end
    return isOffsetWithinReach(vehicle, reach, px, py, pz, ADS_Config.SERVICE_POINTS.USE_DISTANCE,
        math.max(tonumber(tolerance) or 0, 0))
end

local function isImplementFastenersReady(vehicle)
    if mowerPoints.has(vehicle) then
        return not vehicle.isDeleted and vehicle.rootNode ~= nil and vehicle.rootNode ~= 0
            and ADS_Consumables.isConsumableApplicable(vehicle, M.IMPLEMENT_FASTENERS_KEY)
    end
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil or vehicle.isDeleted or spec.isExcludedByPlayer == true
        or vehicle.rootNode == nil or vehicle.rootNode == 0 then
        return false
    end
    if spec.implementCapabilities and (spec.implementCapabilities.seeding or spec.implementCapabilities.header) then return true end
    if ADS_ImplementState ~= nil and ADS_ImplementState.isSupportedTillageImplement ~= nil then
        return ADS_ImplementState.isSupportedTillageImplement(vehicle) == true
    end
    local caps = spec.implementCapabilities
    return caps ~= nil and caps.tillageProfile ~= nil and caps.tillageProfile ~= "none"
end

function M.getImplementFastenersOffset(vehicle, defaultsOnly)
    if not isImplementFastenersReady(vehicle) then return nil end

    local base = implementFastenersPoints[vehicle]
    if base == nil and mowerPoints.has(vehicle) then
        base = mowerPoints.get(vehicle, M.IMPLEMENT_FASTENERS_KEY, "fasteners")
    end
    if base == nil then
        local mapping = vehicle.i3dMappings ~= nil and vehicle.i3dMappings.adsFasteners or nil
        local node = mapping ~= nil and mapping.nodeId or nil
        if node == nil or node == 0 then
            local catalogNode = ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getObjectCatalogValue ~= nil
                and ADS_VehicleProfile.getObjectCatalogValue(vehicle, "servicePoints.implementFastenersNode") or nil
            local catalogMapping = catalogNode ~= nil and vehicle.i3dMappings ~= nil
                and vehicle.i3dMappings[catalogNode] or nil
            node = catalogMapping ~= nil and catalogMapping.nodeId or nil
        end
        if node ~= nil and node ~= 0 then
            base = {0, 0, 0, node = node}
        else
            local servicePointsCfg = ADS_Config ~= nil and ADS_Config.SERVICE_POINTS or nil
            local cfg = servicePointsCfg ~= nil and servicePointsCfg.FASTENERS or {}
            local minSeparation = servicePointsCfg ~= nil and tonumber(servicePointsCfg.POINT_MIN_SEPARATION) or 0.45
            local limits = getPointLimits(vehicle)
            local x = limits.centerX - math.min(limits.width * 0.25, 0.45)
            local y = limits.bottomY + math.min(limits.height * 0.55 + (cfg.MARKER_HEIGHT_OFFSET or 0.12),
                cfg.MAX_HEIGHT_ABOVE_GROUND or 1.35)
            local z = limits.centerZ + limits.length * 0.15
            local occupied = {{getRootPosition(vehicle, M.getInspectionOffset(vehicle))}}
            reserveSavedPositions(vehicle, occupied)
            local joint = M.getLubricationPointOffset(vehicle, "implementJointLubrication")
            if joint ~= nil then occupied[#occupied + 1] = {getRootPosition(vehicle, joint)} end
            local clearZ = findClearZ(x, y, z, occupied, minSeparation^2,
                limits.minZ, limits.maxZ, M.IMPLEMENT_FASTENERS_KEY)
            base = {x, y, clearZ}
        end
        implementFastenersPoints[vehicle] = base
    end
    local resolved = resolveOverride(vehicle, "fasteners", M.IMPLEMENT_FASTENERS_KEY, "marker", base, defaultsOnly)
    return resolved, resolved
end

function M.isFastenersPointWithinReach(vehicle, px, py, pz, tolerance)
    local _, reach = M.getImplementFastenersOffset(vehicle)
    if reach == nil or px == nil then return false end
    local useDistance = ADS_Config ~= nil and ADS_Config.SERVICE_POINTS ~= nil
        and ADS_Config.SERVICE_POINTS.USE_DISTANCE or 2.5
    return isOffsetWithinReach(vehicle, reach, px, py, pz, useDistance,
        math.max(tonumber(tolerance) or 0, 0))
end

local function isFastenersTool(tool)
    return M.isDrainTool(tool)
        or (ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isImpactWrench ~= nil
            and ADS_PlayerWorkshop.isImpactWrench(tool))
end

-- Shared by the prompt and both sides of an active hold. Reach tolerance
-- and the starting tightness threshold differ between those checks.
function M.getFastenersVehicleBlockKey(vehicle)
    if vehicle.getCurrentStatus ~= nil and vehicle:getCurrentStatus() ~= AdvancedDamageSystem.STATUS.READY then
        return "ads_ws_work_status_active"
    end
    local cfg = ADS_Config ~= nil and ADS_Config.SERVICE_POINTS ~= nil and ADS_Config.SERVICE_POINTS.FASTENERS or {}
    local maxSpeed = tonumber(cfg.MAX_SPEED_KMH) or 1.0
    local speedKmh = vehicle.getLastSpeed ~= nil and math.abs(tonumber(vehicle:getLastSpeed()) or 0) or 0
    if speedKmh >= maxSpeed then
        return "ads_fasteners_moving"
    end
    if mowerPoints.has(vehicle) and ADS_Maintenance.isServiceTargetRunning(vehicle) then
        return "ads_service_point_park_and_stop"
    end
    return nil
end

function M.getFastenersBlockKey(vehicle, player, handTool)
    if player == nil or player.isDeleted or player.rootNode == nil or player.rootNode == 0
        or player:getIsInVehicle() or vehicle == nil or not isImplementFastenersReady(vehicle) then
        return "ads_service_point_unavailable"
    end
    if ADS_RepairContracts ~= nil and ADS_RepairContracts.isWorkLocked ~= nil
        and ADS_RepairContracts.isWorkLocked(vehicle) then
        return ADS_RepairContracts.WORK_LOCK_TEXT_KEY or "ads_ws_error_contractNotAuthorized"
    end
    if not M.canAccess(vehicle, player) then
        return "ads_service_point_unavailable"
    end
    local tool = handTool or (player.getHeldHandTool ~= nil and player:getHeldHandTool() or nil)
    if not isFastenersTool(tool) then
        return "ads_service_point_unavailable"
    end
    local px, py, pz = getWorldTranslation(player.rootNode)
    if not M.isFastenersPointWithinReach(vehicle, px, py, pz) then
        return "ads_service_point_unavailable"
    end
    local blockKey = M.getFastenersVehicleBlockKey(vehicle)
    if blockKey ~= nil then return blockKey end
    local state = ADS_Consumables ~= nil and ADS_Consumables.getConsumableState ~= nil
        and ADS_Consumables.getConsumableState(vehicle, M.IMPLEMENT_FASTENERS_KEY) or nil
    if state == nil then
        return "ads_service_point_unavailable"
    end
    local cfg = ADS_Config ~= nil and ADS_Config.SERVICE_POINTS ~= nil and ADS_Config.SERVICE_POINTS.FASTENERS or {}
    if (tonumber(state.level) or 1.0) >= (tonumber(cfg.FULL_LEVEL) or 0.99) then
        return "ads_fasteners_already_tight"
    end
    return nil
end

-- ==========================================================
--                   BLOCK HEATER SOCKET
-- ==========================================================

-- Both ends of the connection use this geometry. The editor and server check
-- installation separately so removing the heater never erases a profile.
local heaterSockets = setmetatable({}, {__mode = "k"})

function M.getHeaterSocketOffset(vehicle, defaultsOnly)
    local cached = heaterSockets[vehicle]
    if cached == nil or cached.configurations ~= vehicle.configurations or cached.size ~= vehicle.size then
        local base = {ADS_Cables.getVehicleClipOffset(vehicle, ADS_Config.HAND_TOOLS.MOBILE_CHARGER)}
        cached = {base = base, configurations = vehicle.configurations, size = vehicle.size}
        heaterSockets[vehicle] = cached
    end
    -- Connected visuals read this every frame. Profile saves and network
    -- snapshots invalidate it through resetGeometryCache.
    local offset = cached.current
    if defaultsOnly or offset == nil then
        offset = resolveOverride(vehicle, "electrical", "blockHeater", "socket", cached.base, defaultsOnly)
        if not defaultsOnly then cached.current = offset end
    end
    return offset, offset == cached.base
end

-- ==========================================================
--                      AIR SUPPLY OUTLET
-- ==========================================================
-- Where the shop blow gun connects to a machine's own compressed air
-- (ADS_VehicleProfile.hasServiceAir). The red trailer supply coupling is the real outlet:
-- the rear-most native airDoubleRed hose target, on its own node so it follows an
-- articulated frame. Without one (a factory compressor with no coupling, or the workshop
-- kit), the outlet sits on the engine-side body side at the radiator point's length,
-- AIR_SUPPLY_POINT_HEIGHT above the body bottom; a component-local radiator point is used
-- as is. Built once per vehicle; applicability is checked on every call, so a kit fitted
-- later shows the point at once.

local airSupplyCache = setmetatable({}, {__mode = "k"})

local function findTrailerAirCoupling(vehicle)
    local hoses = vehicle.spec_connectionHoses
    local targets = hoses ~= nil and hoses.targetNodesByType ~= nil and hoses.targetNodesByType.airDoubleRed or nil
    local best, bestZ
    for _, target in ipairs(targets or {}) do
        local node = target.node
        if node ~= nil and node ~= 0 and entityExists(node) then
            local _, _, z = localToLocal(node, vehicle.rootNode, 0, 0, 0)
            if bestZ == nil or z < bestZ then best, bestZ = node, z end
        end
    end
    return best
end

local function buildAirSupplyOffset(vehicle)
    local coupling = findTrailerAirCoupling(vehicle)
    if coupling ~= nil then
        return {0, 0, 0, node = coupling, source = "airDoubleRed"}
    end
    local limits = getPointLimits(vehicle)
    local radiator = M.getPointOffset(vehicle, "radiator")
    if radiator ~= nil and radiator.node ~= nil and radiator.node ~= vehicle.rootNode then
        return {radiator[1], radiator[2], radiator[3], node = radiator.node, source = "radiator"}
    end
    local z = radiator ~= nil and radiator[3] or limits.centerZ
    local x = radiator ~= nil and radiator[1] or limits.centerX
    -- The body side nearer the radiator point; +x is the machine's left side.
    local sideX = x >= limits.centerX and limits.maxX or limits.minX
    local y = math.min(limits.bottomY + (tonumber(ADS_Config.SERVICE_POINTS.AIR_SUPPLY_POINT_HEIGHT) or 1.2), limits.maxY)
    local offset = {sideX, y, math.max(limits.minZ, math.min(z, limits.maxZ)), source = "body"}
    keepOnBody(vehicle, offset)
    return offset
end

--- The air outlet point, or nil where the machine has no compressed air for the blow gun.
function M.getAirSupplyOffset(vehicle, defaultsOnly)
    if not isPointVehicleReady(vehicle) or ADS_VehicleProfile.hasServiceAir == nil
        or not ADS_VehicleProfile.hasServiceAir(vehicle) then
        return nil
    end
    local offset = airSupplyCache[vehicle]
    if offset == nil then
        offset = buildAirSupplyOffset(vehicle)
        airSupplyCache[vehicle] = offset
    end
    offset = resolveOverride(vehicle, "air", "supply", "marker", offset, defaultsOnly)
    return offset, offset
end


-- ==========================================================
--                     BLOW-OUT ZONES
-- ==========================================================
-- Where the compressor's blow gun reaches the radiator and the air intake. A zone is a
-- list of spheres {offset = {x, y, z, node = frame}, radius}: one around the manual-
-- inspection point (only where the machine needs blowing out) and, for the radiator, one
-- per reversible-fan dust outlet (ADS_VehicleProfile.getRadiatorFanDustEmitters
-- placements), so the zone covers the grille the fan blows dust out of. Radii are
-- deliberately tolerant (SERVICE_POINTS.BLOW_OUT_ZONES). Built once per vehicle with the
-- point cache; hit tests measure in world space each call, so steering follows.

M.BLOW_OUT_ZONE_KEYS = {"radiator", "airIntake"}
local blowOutZoneCache = setmetatable({}, {__mode = "k"})

local function getBlowOutRadius(vehicle, key)
    local config = ADS_Config.SERVICE_POINTS.BLOW_OUT_ZONES
    local zone = config[key]
    local width = tonumber(vehicle.size ~= nil and vehicle.size.width) or 2
    local radius = math.max(zone.MIN, math.min(width * zone.WIDTH_RATIO, zone.MAX))
    return radius + (tonumber(config.TOLERANCE) or 0)
end

local function buildBlowOutZones(vehicle, defaultsOnly)
    local zones = {}
    for _, key in ipairs(M.BLOW_OUT_ZONE_KEYS) do
        local point = M.getPointInfo(vehicle, key)
        local marker = point ~= nil and point.applicable and point.marker or nil
        if marker ~= nil then
            local radius = getBlowOutRadius(vehicle, key)
            local spheres = {{offset = marker, radius = radius, source = "point"}}
            local config = ADS_Config.SERVICE_POINTS.BLOW_OUT_ZONES[key]
            if config.USE_FAN_PLACEMENTS and ADS_VehicleProfile.getRadiatorFanDustEmitters ~= nil then
                local _, _, placements = ADS_VehicleProfile.getRadiatorFanDustEmitters(vehicle)
                for _, placement in ipairs(placements or {}) do
                    local offset = placement.offset
                    if offset ~= nil and placement.node ~= nil and placement.node ~= 0 then
                        -- Dust is born beside the grille; the place to aim at is on it.
                        local outlet = {offset[1], offset[2], offset[3], node = placement.node}
                        keepOnBody(vehicle, outlet)
                        spheres[#spheres + 1] = {offset = outlet, radius = radius, source = "fan"}
                    end
                end
            end
            -- Resolve each sphere before deriving the aim hint. Keep its radius,
            -- source and fan placement independent of the inspection marker.
            for index, sphere in ipairs(spheres) do
                sphere.offset = resolveOverride(vehicle, "blowOut", key, tostring(index), sphere.offset, defaultsOnly)
            end
            zones[key] = spheres
        end
    end
    -- Where the zones sit on the body, for the "aim at ..." message: front, rear, left,
    -- right or top of each zone's own point (radiator first), without repeats.
    local size = vehicle.size or {}
    local width, height, length = tonumber(size.width) or 2, tonumber(size.height) or 2, tonumber(size.length) or 3
    local sides, seen = {}, {}
    for _, key in ipairs(M.BLOW_OUT_ZONE_KEYS) do
        local sphere = zones[key] ~= nil and zones[key][1] or nil
        if sphere ~= nil then
            local x, y, z = getRootPosition(vehicle, sphere.offset)
            local dx = (x - (tonumber(size.widthOffset) or 0)) / math.max(width * 0.5, 0.01)
            local dz = (z - (tonumber(size.lengthOffset) or 0)) / math.max(length * 0.5, 0.01)
            local side
            if y - (tonumber(size.heightOffset) or 0) > height * 0.75 and math.abs(dz) < 0.6 then
                side = "top"
            elseif math.abs(dz) >= math.abs(dx) then
                side = dz >= 0 and "front" or "rear"
            else
                side = dx >= 0 and "left" or "right"
            end
            if not seen[side] then seen[side] = true; sides[#sides + 1] = side end
        end
    end
    zones.sides = sides
    return zones
end

--- Blow-out zones of the vehicle: {radiator = {sphere, ...}, airIntake = {...}}; a key is
--- missing where the machine has no such part to blow out. Cached per vehicle.
function M.getBlowOutZones(vehicle, defaultsOnly)
    if not isPointVehicleReady(vehicle) then return nil end
    if defaultsOnly then return buildBlowOutZones(vehicle, true) end
    local zones = blowOutZoneCache[vehicle]
    if zones == nil then
        zones = buildBlowOutZones(vehicle)
        blowOutZoneCache[vehicle] = zones
    end
    return zones
end

--- The blow-out zone a world position lies in ("radiator" / "airIntake"), with the distance to
--- that zone's nearest sphere centre; nil outside every zone. The nearer zone wins an overlap.
function M.getBlowOutZoneAt(vehicle, x, y, z)
    local zones = x ~= nil and M.getBlowOutZones(vehicle) or nil
    if zones == nil then return nil end
    local bestKey, bestShare, bestDistance
    for _, key in ipairs(zones.keys or M.BLOW_OUT_ZONE_KEYS) do
        for _, sphere in ipairs(zones[key] or {}) do
            local cx, cy, cz = M.getOffsetPosition(vehicle, sphere.offset)
            local distance = math.sqrt((x - cx)^2 + (y - cy)^2 + (z - cz)^2)
            local share = distance / sphere.radius
            if share <= 1 and (bestShare == nil or share < bestShare) then
                bestKey, bestShare, bestDistance = key, share, distance
            end
        end
    end
    return bestKey, bestDistance
end

--- Distance from a world position to the nearest blow-out zone surface (0 inside one);
--- nil when the vehicle has no zone. The server uses it to check a remote blow gun's reach.
function M.getBlowOutZoneDistance(vehicle, x, y, z)
    local zones = x ~= nil and M.getBlowOutZones(vehicle) or nil
    if zones == nil then return nil end
    local best
    for _, key in ipairs(zones.keys or M.BLOW_OUT_ZONE_KEYS) do
        for _, sphere in ipairs(zones[key] or {}) do
            local cx, cy, cz = M.getOffsetPosition(vehicle, sphere.offset)
            local distance = math.max(math.sqrt((x - cx)^2 + (y - cy)^2 + (z - cz)^2) - sphere.radius, 0)
            if best == nil or distance < best then best = distance end
        end
    end
    return best
end

-- Debug: applicability, source (catalog / inferred / fallback), the point and the
-- shifts the body, height and separation rules applied.
function M.getPointInfo(vehicle, key)
    if harvestGreaseIndex[key] ~= nil then
        local marker, reach, source = getHarvestGreaseOffset(vehicle, key)
        if marker ~= nil then return {applicable = true, marker = marker, reach = reach, source = source} end
        return nil
    end
    local entry = pointCatalogPaths[key] ~= nil and getPointEntry(vehicle) or nil
    return entry ~= nil and entry[key] or nil
end

function M.getFluidPointInfo(vehicle, key)
    if drainCatalogPaths[key] == nil or not isPointVehicleReady(vehicle) then return nil end
    local point = getFluidAccessInfo(vehicle, key)
    if point == nil then return nil end
    local applicable = ADS_Consumables.isConsumableApplicable(vehicle, key)
    return {applicable = applicable, source = point.source, marker = applicable and point.marker or nil, shifts = point.shifts}
end

-- Forget the inferred geometry and the cached points of one vehicle (or all), so
-- a changed config value or catalog entry applies without reloading the game.
-- ==========================================================
--                VISUAL FINDING POINTS
-- ==========================================================

-- External symptoms of component faults get a rough spot near a point of the vehicle
-- family (ADS_Config.SERVICE_POINTS.FINDING_ANCHORS). Built on first request per vehicle
-- and component, in the anchor's own frame, then moved apart from the visible points.
-- Implements use their native work areas, hose fittings and cylinder bodies when available.
local findingCache = setmetatable({}, {__mode = "k"})
local implementFindingAnchors = {
    {"implementBearingLubrication", 0.30, 0},
    {"implementJointLubrication", 0.35, 0},
    {"inspection", 0.50, 0}
}
local implementFrameFindingAnchors = {
    {"implementJointLubrication", 0.35, 0},
    {"inspection", 0.50, 0}
}
local implementHoseFindingAnchors = {{"implementHose", 0.35, 0}, {"implementHitch", 0.35, 0}, {"inspection", 0.50, 0}}
local implementCylinderFindingAnchors = {{"implementCylinder", 0.35, 0}, {"implementJointLubrication", 0.35, 0},
    {"implementHitch", 0.35, 0}, {"inspection", 0.50, 0}}
local implementToolFindingAnchors = {{"implementWorkingTools", 0.55, 0}, {"implementBearingLubrication", 0.30, 0},
    {"inspection", 0.50, 0}}
local implementChainFindingAnchors = {
    {"implementChainLubrication", 0.35, 0},
    {"implementJointLubrication", 0.35, 0},
    {"inspection", 0.50, 0}
}
local implementFindingAnchorsByComponent = {
    implementFrame = implementFrameFindingAnchors,
    implementHydraulicHoses = implementHoseFindingAnchors,
    implementHydraulicCylinders = implementCylinderFindingAnchors,
    plowShares = implementToolFindingAnchors,
    subsoilerShanks = implementToolFindingAnchors,
    cultivatorTines = implementToolFindingAnchors,
    harrowDiscs = implementToolFindingAnchors,
    rollerDrums = implementToolFindingAnchors,
    seedOpeners = implementToolFindingAnchors,
    seedRowUnits = implementToolFindingAnchors,
    seedMeter = implementFrameFindingAnchors,
    seedMechanicalMeterDrive = implementChainFindingAnchors,
    seedElectricMeterDrive = implementFrameFindingAnchors,
    seedHydraulicMeterDrive = implementHoseFindingAnchors,
    seedMechanicalFan = implementFrameFindingAnchors,
    seedHydraulicFan = implementHoseFindingAnchors,
    seedDistribution = implementFrameFindingAnchors
}

local function isFindingNodeValid(node)
    return type(node) == "number" and node ~= 0 and (entityExists == nil or entityExists(node))
end

local function getImplementHoseOffset(vehicle)
    local hoses = vehicle.spec_connectionHoses
    for _, hose in ipairs(hoses ~= nil and hoses.hoseNodes or {}) do
        -- The source node stays on the implement, unlike a connected coupler.
        if (hose.type == "hydraulicIn" or hose.type == "hydraulicOut") and isFindingNodeValid(hose.node) then
            return {0, 0, 0, node = hose.node}
        end
    end
end

local function getImplementCylinderOffset(vehicle)
    local cylindered = vehicle.spec_cylindered
    local limits = getPointLimits(vehicle)
    for _, part in ipairs(cylindered ~= nil and cylindered.movingParts or {}) do
        if part.translatingParts ~= nil and #part.translatingParts > 0 and isFindingNodeValid(part.node) then
            local _, y = localToLocal(part.node, vehicle.rootNode, 0, 0, 0)
            if y <= limits.maxY then return {0, 0, 0, node = part.node} end
        end
    end
end

local function getImplementHitchOffset(vehicle)
    local attachable = vehicle.spec_attachable
    local joint = attachable ~= nil and attachable.inputAttacherJoints ~= nil and attachable.inputAttacherJoints[1] or nil
    if joint ~= nil and isFindingNodeValid(joint.node) then return {0, 0, 0, node = joint.node} end
end

local function getImplementWorkingToolsOffset(vehicle)
    local caps = vehicle.spec_AdvancedDamageSystemImplement.implementCapabilities
    local profile = caps.tillageProfile
    local process = caps.seeding ~= nil and (profile == nil or profile == "none") and "processSowingMachineArea"
        or profile == "plow" and "processPlowArea"
        or profile == "roller" and "processRollerArea"
        or vehicle.spec_weeder ~= nil and "processWeederArea"
        or vehicle.spec_ridgeFormer ~= nil and "processRidgeFormerArea"
        or "processCultivatorArea"
    local spec = vehicle.spec_workArea
    local limits = getPointLimits(vehicle)
    local bestNode, bestDistance
    for _, area in ipairs(spec ~= nil and spec.workAreas or {}) do
        if area.functionName == process and (WorkAreaType == nil or area.type ~= WorkAreaType.PLOW_SHARE) then
            for _, node in ipairs({area.start or 0, area.width or 0}) do
                if isFindingNodeValid(node) then
                    local x, y, z = localToLocal(node, vehicle.rootNode, 0, 0, 0)
                    -- Prefer a reachable end of the tool bank, not the centre of a wide implement.
                    if y <= limits.maxY and math.abs(z - limits.centerZ) <= limits.length * 0.5 then
                        local distance = math.abs(x - limits.centerX)
                        if bestDistance == nil or distance > bestDistance then bestNode, bestDistance = node, distance end
                    end
                end
            end
        end
    end
    if bestNode ~= nil then return {0, 0, 0, node = bestNode} end
end

-- Only use sowing areas. On combined drills the start edge can be at the
-- cultivator, several metres ahead of the actual seed boots. The opposite
-- edge is formed by height and height + width - start.
local function getSowingEdge(vehicle, limits)
    local bestX, bestZ
    local function consider(x, z)
        local span = math.abs(x - limits.centerX)
        if span > 0.1 and math.abs(z - limits.centerZ) <= limits.length * 0.5 + 2
            and (bestX == nil or span > math.abs(bestX - limits.centerX)) then
            bestX, bestZ = x, z
        end
    end
    for _, area in ipairs(vehicle.spec_workArea and vehicle.spec_workArea.workAreas or {}) do
        if area.functionName == "processSowingMachineArea"
            or (WorkAreaType ~= nil and WorkAreaType.SOWINGMACHINE ~= nil and area.type == WorkAreaType.SOWINGMACHINE) then
            if isFindingNodeValid(area.start) and isFindingNodeValid(area.width) then
                local x, _, z = localToLocal(area.start, vehicle.rootNode, 0, 0, 0)
                local wx, _, wz = localToLocal(area.width, vehicle.rootNode, 0, 0, 0)
                if isFindingNodeValid(area.height) then
                    local hx, _, hz = localToLocal(area.height, vehicle.rootNode, 0, 0, 0)
                    consider(hx, hz)
                    consider(hx + wx - x, hz + wz - z)
                else
                    consider(x, z)
                    consider(wx, wz)
                end
            end
        end
    end
    return bestX or limits.maxX, bestZ or limits.minZ
end

-- Build once per working/transport pose. The size box is usually transport
-- width. Use the working span when deployed, with a reachable service row.
local function buildSeedMarkers(vehicle, seeding, folded)
    local limits = getPointLimits(vehicle)
    local function catalog(key)
        return ADS_VehicleProfile.getObjectCatalogValue(vehicle, "servicePoints." .. key .. "Marker")
    end
    -- Wrench sessions are authorized from the vehicle bounds, even if a
    -- mod's unfolded working width is much larger. Leave room to stand by
    -- a representative inner row without extending the server work radius.
    local margin = folded and 0 or ADS_Config.MAINTENANCE.PLAYER_WORKSHOP.WORK_ZONE * 0.5
    local function bound(point)
        local halfWidth = folded and limits.maxX - limits.centerX or limits.width * 0.5 + margin
        local halfLength = folded and limits.maxZ - limits.centerZ or limits.length * 0.5 + margin
        return {math.clamp(point[1], limits.centerX - halfWidth, limits.centerX + halfWidth), point[2],
            math.clamp(point[3], limits.centerZ - halfLength, limits.centerZ + halfLength)}
    end
    local markers = {}
    if not seeding.isCombined or seeding.meterDrive ~= "none" then
        local meter = catalog("seedMeter")
        if meter == nil then
            local sowing = vehicle.spec_sowingMachine
            local fill = sowing and sowing.fillUnitIndex and vehicle.getFillUnitExactFillRootNode
                and vehicle:getFillUnitExactFillRootNode(sowing.fillUnitIndex)
            local z = limits.centerZ
            if isFindingNodeValid(fill) then
                local _, _, fillZ = localToLocal(fill, vehicle.rootNode, 0, 0, 0)
                z = math.clamp(fillZ, limits.minZ, limits.maxZ)
            end
            meter = {limits.minX, limits.bottomY + 1.0, z}
        end
        meter = bound(meter)
        local drive = seeding.meterDrive == "mechanical" and M.getLubricationPointOffset(vehicle, "implementChainLubrication")
        markers.seedMeter = meter
        markers.seedMeterDrive = drive or {meter[1], meter[2] + 0.40, meter[3] + 0.18}
    end
    if not seeding.isCombined or seeding.fanDrive ~= "none" then
        local meterZ = markers.seedMeter and markers.seedMeter[3] or limits.centerZ
        local fan = catalog("seedFan") or {limits.maxX, limits.bottomY + 1.30,
            math.clamp(meterZ + limits.length * 0.15, limits.minZ, limits.maxZ)}
        markers.seedFan = bound(fan)
    end
    if seeding.isFrontHopper then return markers end
    if seeding.isCombined then
        if seeding.delivery == "pneumatic" then
            local distribution = catalog("seedDistribution")
            if distribution == nil then
                local x, z = getSowingEdge(vehicle, limits)
                distribution = {x, limits.bottomY + 0.85, z}
            end
            markers.seedDistribution = bound(distribution)
        end
        return markers
    end
    local opener = catalog("seedOpeners")
    if opener == nil then
        local x, z = getSowingEdge(vehicle, limits)
        opener = {x, limits.bottomY + 0.43, z}
    end
    opener = bound(opener)
    local row = {opener[1], opener[2] + 0.48, opener[3] + 0.26}
    local distribution = catalog("seedDistribution") or {row[1], row[2] + 0.47, row[3] + 0.15}
    markers.seedOpeners = opener
    markers.seedRowUnits = bound(row)
    markers.seedDistribution = bound(distribution)
    return markers
end

-- The second result marks a size-ratio position of a point this machine does not have,
-- such as a tractor hitch on a combine.
local function getAnchorMarker(vehicle, key)
    if key == "inspection" then return M.getInspectionOffset(vehicle) end
    if implementGreaseKeys[key] then return M.getLubricationPointOffset(vehicle, key) end
    if key == "implementHose" then return getImplementHoseOffset(vehicle) end
    if key == "implementCylinder" then return getImplementCylinderOffset(vehicle) end
    if key == "implementHitch" then return getImplementHitchOffset(vehicle) end
    if key == "implementWorkingTools" then return getImplementWorkingToolsOffset(vehicle) end
    if pointCatalogPaths[key] ~= nil then
        local info = M.getPointInfo(vehicle, key)
        if info == nil then return nil end
        return info.marker, not info.applicable and info.source == "fallback"
    end
    local marker = getBaseDrainMarker(vehicle, key)
    if marker ~= nil then return marker end
    return getFluidFallback(vehicle, key)
end

-- Places a point beside the first anchor of the list ({point key, lift m, shift along m})
-- the vehicle has, in the anchor's own frame, then moves it apart from the visible manual
-- points and from the points placed before in the same cache (placed.list).
local function placeBesideAnchor(vehicle, anchors, placed, id, keepMarker)
    local config = ADS_Config.SERVICE_POINTS
    local anchor, base = anchors[1], nil
    for _, candidate in ipairs(anchors) do
        local marker, assumed = placed.seedMarkers and placed.seedMarkers[candidate[1]] or nil, false
        if marker == nil then marker, assumed = getAnchorMarker(vehicle, candidate[1]) end
        -- An assumed position serves only when no later anchor is real.
        if marker ~= nil and (base == nil or not assumed) then anchor, base = candidate, marker end
        if marker ~= nil and not assumed then break end
    end
    local offset
    if base ~= nil then
        offset = {base[1], base[2], base[3], node = base.node}
    else
        local size = vehicle.size or {}
        offset = {size.widthOffset or 0, (size.heightOffset or 0) + (size.height or 2) * 0.5, size.lengthOffset or 0}
    end
    local limits = getPointLimits(vehicle)
    local lift = anchor[2] or 0
    local _, rootY = getRootPosition(vehicle, offset)
    if rootY + lift > limits.maxY then lift = -math.abs(lift) end
    offset[2], offset[3] = offset[2] + lift, offset[3] + (anchor[3] or 0)
    keepOnBody(vehicle, offset)
    local seedPoint = placed.seedMarkers ~= nil and placed.seedMarkers[anchor[1]] ~= nil
    local anchorOffset = offset
    if not keepMarker and not seedPoint then offset = buildExteriorOffset(vehicle, offset) or offset end

    -- Apart from the visible points and the points placed before, by moving up or down.
    local occupied = {}
    if placed.reserved == nil then
        placed.reserved = {}
        placed.saved = reserveSavedPositions(vehicle, placed.reserved)
    end
    for _, other in ipairs(placed.reserved) do
        if other.savedId ~= id then occupied[#occupied + 1] = other end
    end
    if placed.seedMarkers == nil then
        for _, key in ipairs(M.DRAIN_KEYS) do
            if not placed.saved or not placed.saved["fluid/" .. key .. "/check"] then
                local marker = getBaseInspectionFluidOffset(vehicle, key, true)
                if marker ~= nil then occupied[#occupied + 1] = {getRootPosition(vehicle, marker)} end
            end
        end
        for _, key in ipairs(M.INSPECTION_POINT_KEYS) do
            local marker = M.getInspectionPointOffset(vehicle, key, true)
            if marker ~= nil then occupied[#occupied + 1] = {getRootPosition(vehicle, marker)} end
        end
    end
    if vehicle.spec_AdvancedDamageSystemImplement ~= nil then
        for _, candidate in ipairs(implementFindingAnchors) do
            local marker = getAnchorMarker(vehicle, candidate[1])
            if marker ~= nil then occupied[#occupied + 1] = {getRootPosition(vehicle, marker)} end
        end
    end
    if placed.seedMarkers ~= nil then
        occupied[#occupied + 1] = {getRootPosition(vehicle, M.getInspectionOffset(vehicle))}
        local chain = M.getLubricationPointOffset(vehicle, "implementChainLubrication")
        local fasteners = M.getImplementFastenersOffset(vehicle)
        if chain ~= nil then occupied[#occupied + 1] = {getRootPosition(vehicle, chain)} end
        if fasteners ~= nil then occupied[#occupied + 1] = {getRootPosition(vehicle, fasteners)} end
    end
    for _, other in ipairs(placed.list) do occupied[#occupied + 1] = {getRootPosition(vehicle, other)} end
    local minSquared = config.POINT_MIN_SEPARATION * config.POINT_MIN_SEPARATION
    local baseX, baseY, step = offset[1], offset[2], config.FINDING_SEPARATION_STEP
    local side = config.FINDING_SIDE_STEP or 0
    local lateralSteps, minY, maxY = {0, side, -side}, -math.huge, limits.maxY
    local baseZ = offset[3]
    if seedPoint then
        -- Keep the same side of the row or hopper. Search along the bank
        -- as well as vertically when several faults coexist.
        minY, maxY = limits.bottomY + 0.32, limits.bottomY + config.EXTERIOR_ACCESS.MAX_HEIGHT
        baseY = math.clamp(baseY, minY, maxY)
        local gap = config.POINT_MIN_SEPARATION + 0.06
        lateralSteps = {0, gap, -gap, 2 * gap, -2 * gap}
    elseif offset.exteriorSide ~= nil then
        local access = config.EXTERIOR_ACCESS
        if offset.onPanel then lateralSteps = {0} end
        minY, maxY = limits.bottomY + access.MIN_HEIGHT, limits.bottomY + access.MAX_HEIGHT
    end
    local found = false
    for _, lateral in ipairs(lateralSteps) do
        if seedPoint then offset[3] = baseZ + lateral else offset[1] = baseX + lateral end
        for attempt = 0, 8 do
            local direction = attempt % 2 == 1 and 1 or -1
            offset[2] = baseY + math.ceil(attempt / 2) * step * direction
            local x, y, z = getRootPosition(vehicle, offset)
            local limitsX = seedPoint or offset.exteriorSide ~= nil or (x >= limits.minX - 1e-6 and x <= limits.maxX + 1e-6)
            if limitsX and y >= minY - 1e-6 and y <= maxY + 1e-6 and isClearOfPoints(x, y, z, occupied, minSquared) then
                found = true
                break
            end
        end
        if found then break end
    end
    if not found then offset[1], offset[2], offset[3] = baseX, baseY, baseZ end
    -- A sloping panel may have a different depth after vertical separation.
    -- Re-probe from the original part only for a moved, projected point.
    if offset.onPanel and offset[2] ~= baseY then
        anchorOffset[2] = offset[2]
        offset = buildExteriorOffset(vehicle, anchorOffset) or anchorOffset
    end
    if not placed.saved or not placed.saved[id] then placed.list[#placed.list + 1] = offset end
    local exterior = keepMarker and buildExteriorOffset(vehicle, offset) or offset
    return offset, exterior.exteriorReach or offset
end

local findingAnchorLists = {}
local zoneCache = setmetatable({}, {__mode = "k"})

-- A change of pose invalidates just these two point sets, not the whole
-- machine. Never rebuild geometry on intermediate animation ticks.
local function isSeedBarFolded(vehicle)
    return vehicle.spec_foldable ~= nil and vehicle.getIsUnfolded ~= nil and not vehicle:getIsUnfolded()
end

local function getBaseFindingOffset(vehicle, componentId)
    local implement = ADS_ImplementState ~= nil and ADS_ImplementState.isSupportedImplement(vehicle)
    if componentId == nil or (not implement and not isPointVehicleReady(vehicle)) then return nil end
    if vehicle.rootNode == nil or vehicle.rootNode == 0 then return nil end
    local caps = implement and vehicle.spec_AdvancedDamageSystemImplement.implementCapabilities
    local seeding = caps and caps.seeding
    local folded = seeding and isSeedBarFolded(vehicle)
    local placed = findingCache[vehicle]
    if placed == nil or placed.folded ~= folded then
        placed = {byId = {}, list = {}, folded = folded}
        -- Findings and wrench zones can be on screen together. Reserve the
        -- actual zones (including editor overrides) before placing findings.
        if seeding and ADS_Maintenance and ADS_Maintenance.getInspectionZones then
            placed.seedMarkers = {}
            for _, zone in ipairs(ADS_Maintenance.getInspectionZones(vehicle)) do
                local marker = M.getInspectionZoneOffset(vehicle, zone.id)
                if marker ~= nil then
                    placed.list[#placed.list + 1] = marker
                    if zone.components[1].assemblyId == "implementSeeding" then
                        placed.seedMarkers[zone.id] = marker
                    end
                end
            end
        end
        findingCache[vehicle] = placed
    end
    local point = placed.byId[componentId]
    if point ~= nil then return point.marker, point.reach end

    local list
    if implement then
        local zoneId = placed.seedMarkers and ADS_Maintenance.getInspectionZoneId(componentId)
        if zoneId and placed.seedMarkers[zoneId] then
            list = {{zoneId, 0, -0.38}}
        else
            list = implementFindingAnchorsByComponent[componentId] or implementFindingAnchors
        end
    else
        local anchors = ADS_Config.SERVICE_POINTS.FINDING_ANCHORS
        local anchor = anchors[componentId] or anchors.DEFAULT
        list = findingAnchorLists[anchor]
        if list == nil then
            list = {anchor, anchor.fallback}
            findingAnchorLists[anchor] = list
        end
    end
    local marker, reach = placeBesideAnchor(vehicle, list, placed, "finding/" .. componentId .. "/marker",
        not implement and keepsTractorInspectionMarker(vehicle))
    placed.byId[componentId] = {marker = marker, reach = reach}
    return marker, reach
end

function M.getFindingOffset(vehicle, componentId, defaultsOnly)
    local marker, reach = getBaseFindingOffset(vehicle, componentId)
    local edited = resolveOverride(vehicle, "finding", componentId, "marker", marker, defaultsOnly)
    if edited ~= marker then return edited, edited end
    return marker, reach
end

-- ==========================================================
--                 INSPECTION ZONE POINTS
-- ==========================================================

-- The impact wrench inspects by zones (ADS_Maintenance, FIELD ZONE INSPECTION).
-- A zone point sits beside the first service point of its anchor list
-- (PLAYER_WORKSHOP.INSPECTION_ZONES), with the engine oil point as the last
-- resort, and apart from the manual points and the zones placed before. Built
-- on first request per vehicle and zone, in configuration order.
local ZONE_LAST_ANCHOR = {"motorOil", 0.50, 0}
local zoneAnchorLists = {}

local function getZoneAnchors(definition)
    local list = zoneAnchorLists[definition]
    if list == nil then
        list = {}
        for _, anchor in ipairs(definition.anchors or {}) do list[#list + 1] = anchor end
        list[#list + 1] = ZONE_LAST_ANCHOR
        zoneAnchorLists[definition] = list
    end
    return list
end

--- The point of an inspection zone, or nil when the vehicle has no such zone.
function M.getInspectionZoneOffset(vehicle, zoneId, defaultsOnly)
    local loader = ADS_ImplementState ~= nil and ADS_ImplementState.isSupportedFrontLoader ~= nil
        and ADS_ImplementState.isSupportedFrontLoader(vehicle)
    local implement = loader or (ADS_ImplementState ~= nil and ADS_ImplementState.isSupportedImplement(vehicle))
    if zoneId == nil or ADS_Maintenance == nil or (not implement and not isPointVehicleReady(vehicle)) then return nil end
    local caps = implement and vehicle.spec_AdvancedDamageSystemImplement.implementCapabilities
    local seeding = caps and caps.seeding
    local folded = seeding and isSeedBarFolded(vehicle)
    local placed = zoneCache[vehicle]
    if placed == nil or placed.folded ~= folded then
        placed = {byId = {}, list = {}, folded = folded}
        if seeding then placed.seedMarkers = buildSeedMarkers(vehicle, seeding, folded) end
        zoneCache[vehicle] = placed
        -- Every zone of the vehicle at once, so the result never depends on
        -- which zone was asked for first.
        for _, zone in ipairs(ADS_Maintenance.getInspectionZones(vehicle)) do
            -- The detachable boom has its own hinge, unlike a motorized loader.
            local anchors = loader and implementFrameFindingAnchors or getZoneAnchors(zone.definition)
            placed.byId[zone.id] = placeBesideAnchor(vehicle, anchors, placed,
                "zone/" .. zone.id .. "/marker")
        end
    end
    local marker = resolveOverride(vehicle, "zone", zoneId, "marker", placed.byId[zoneId], defaultsOnly)
    if marker ~= nil then return marker, marker.exteriorReach or marker end
end

-- Resolve a persisted ID against the actual vehicle. Server requests cannot
-- supply their own model, applicability or anchor.
-- Default to unedited positions for callers inspecting the base layout.
function M.getEditableOffset(vehicle, id, defaultsOnly)
    if defaultsOnly == nil then defaultsOnly = true end
    local family, key, role = id:match("^([^/]+)/([^/]+)/([^/]+)$")
    if family == "fluid" then
        if role == "opening" then return M.getFluidAccessOffset(vehicle, key, defaultsOnly) end
        if role == "check" or role == "fill" then
            return M.getInspectionFluidOffset(vehicle, key, role == "check", defaultsOnly)
        end
    elseif family == "drain" then
        if role == "outlet" then return M.getDrainOutletOffset(vehicle, key, defaultsOnly) end
        if role == "plug" then return M.getDrainOffset(vehicle, key, defaultsOnly) end
        local marker, reach = M.getDrainInteractionOffset(vehicle, key, defaultsOnly)
        if role == "marker" then return marker end
        if role == "reach" then return reach end
    elseif family == "filter" then
        if role == "body" then return M.getFilterOffset(vehicle, key, defaultsOnly) end
        local marker, reach = M.getFilterInteractionOffset(vehicle, key, defaultsOnly)
        if role == "marker" then return marker end
        if role == "reach" then return reach end
    elseif family == "fasteners" and role == "marker" and key == M.IMPLEMENT_FASTENERS_KEY then
        return M.getImplementFastenersOffset(vehicle, defaultsOnly)
    elseif family == "manual" and role == "marker" then
        if key == "inspection" then return M.getInspectionOffset(vehicle, defaultsOnly) end
        if pointCatalogPaths[key] ~= nil and not M.isLubricationPointKey(key) then
            return M.getInspectionPointOffset(vehicle, key, true, defaultsOnly)
        end
    elseif family == "grease" and M.isLubricationPointKey(key) then
        if harvestGreaseIndex[key] ~= nil then
            if role == "marker" then return M.getEditableHarvestGreaseOffset(vehicle, key, defaultsOnly) end
            return nil
        end
        if role == "marker" then return M.getLubricationPointOffset(vehicle, key, defaultsOnly) end
        if role == "check" and pointCatalogPaths[key] ~= nil then
            return M.getInspectionPointOffset(vehicle, key, true, defaultsOnly)
        end
    elseif family == "fuel" and key == "diesel" and role == "fill" then
        local _, node = ADS_FieldServiceSkid.getDieselTank(vehicle)
        if node ~= nil then return M.getFuelInteractionOffset(vehicle, node, defaultsOnly) end
    elseif family == "electrical" and key == "blockHeater" and role == "socket" then
        if ADS_VehicleProfile.hasEngineBlockHeater(vehicle) then return M.getHeaterSocketOffset(vehicle, defaultsOnly) end
    elseif family == "air" and key == "supply" and role == "marker" then
        return M.getAirSupplyOffset(vehicle, defaultsOnly)
    elseif family == "blowOut" and blowOutPointKeys[key] and role:match("^[1-9]%d*$") then
        local zones = M.getBlowOutZones(vehicle, defaultsOnly)
        local spheres = zones and zones[key]
        local sphere = spheres and spheres[tonumber(role)]
        if sphere ~= nil then return sphere.offset end
    elseif family == "finding" and role == "marker" then
        -- A placement fallback exists for arbitrary component names, but only
        -- findings currently exposed by this machine are editable.
        for _, finding in ipairs(M.getVisualFindings(vehicle)) do
            if finding.componentId == key then return M.getFindingOffset(vehicle, key, defaultsOnly) end
        end
    elseif family == "zone" and role == "marker" then
        return M.getInspectionZoneOffset(vehicle, key, defaultsOnly)
    end
end

function M.resetGeometryCache(vehicle)
    if ADS_ServicePointOverrides ~= nil and ADS_ServicePointOverrides.resetAnchors ~= nil then
        ADS_ServicePointOverrides.resetAnchors(vehicle)
    end
    if vehicle ~= nil then
        inferredGeometry[vehicle], pointCache[vehicle], findingCache[vehicle] = nil, nil, nil
        implementGreasePoints[vehicle] = nil
        implementFastenersPoints[vehicle] = nil
        exteriorAccessCache[vehicle] = nil
        bodySections[vehicle] = nil
        zoneCache[vehicle] = nil
        fluidAccessCache[vehicle] = nil
        blowOutZoneCache[vehicle] = nil
        heaterSockets[vehicle] = nil
        airSupplyCache[vehicle] = nil
        return
    end
    for key in pairs(implementGreasePoints) do implementGreasePoints[key] = nil end
    for key in pairs(implementFastenersPoints) do implementFastenersPoints[key] = nil end
    for key in pairs(blowOutZoneCache) do blowOutZoneCache[key] = nil end
    for key in pairs(heaterSockets) do heaterSockets[key] = nil end
    for key in pairs(airSupplyCache) do airSupplyCache[key] = nil end
    for key in pairs(inferredGeometry) do inferredGeometry[key] = nil end
    for key in pairs(exteriorAccessCache) do exteriorAccessCache[key] = nil end
    for key in pairs(bodySections) do bodySections[key] = nil end
    for key in pairs(fluidAccessCache) do fluidAccessCache[key] = nil end
    for key in pairs(pointCache) do pointCache[key] = nil end
    for key in pairs(findingCache) do findingCache[key] = nil end
    for key in pairs(zoneCache) do zoneCache[key] = nil end
end

function M.setDebugDraw(vehicle, enabled)
    debugVehicle = enabled and vehicle or nil
end

local function drawPointGizmo(vehicle, offset, text)
    local x, y, z = M.getOffsetPosition(vehicle, offset)
    DebugUtil.drawDebugGizmoAtWorldPos(x, y, z, 0, 0, 1, 0, 1, 0, text, false)
end

-- Three world-axis rings per blow-out sphere: red radiator, cyan air intake.
local ZONE_COLORS = {radiator = {1, 0.2, 0.1}, airIntake = {0.1, 0.8, 1}}
local ZONE_SEGMENTS = 20

local function drawZoneSphere(vehicle, sphere, color)
    local cx, cy, cz = M.getOffsetPosition(vehicle, sphere.offset)
    local r = sphere.radius
    for plane = 1, 3 do
        local px, py, pz
        for i = 0, ZONE_SEGMENTS do
            local a = i / ZONE_SEGMENTS * 2 * math.pi
            local u, v = math.cos(a) * r, math.sin(a) * r
            local x, y, z
            if plane == 1 then x, y, z = cx + u, cy + v, cz
            elseif plane == 2 then x, y, z = cx + u, cy, cz + v
            else x, y, z = cx, cy + u, cz + v end
            if px ~= nil then drawDebugLine(px, py, pz, color[1], color[2], color[3], x, y, z, color[1], color[2], color[3], false) end
            px, py, pz = x, y, z
        end
    end
end

-- Gizmos must be redrawn every frame; this runs only while the debug command is on.
function M.drawDebugPoints()
    local vehicle = debugVehicle
    if vehicle == nil then return end
    if vehicle.isDeleted or vehicle.markedForDeletion then
        debugVehicle = nil
        return
    end
    if vehicle.spec_AdvancedDamageSystemImplement ~= nil then
        if ADS_ImplementState ~= nil and ADS_ImplementState.isSupportedImplement(vehicle) then
            local marker = M.getInspectionOffset(vehicle)
            drawPointGizmo(vehicle, marker, "inspection")
            for key in pairs(implementGreaseKeys) do
                local grease = M.getLubricationPointOffset(vehicle, key)
                if grease ~= nil then drawPointGizmo(vehicle, grease, key) end
            end
            local fasteners = M.getImplementFastenersOffset(vehicle)
            if fasteners ~= nil then drawPointGizmo(vehicle, fasteners, M.IMPLEMENT_FASTENERS_KEY) end
            for _, finding in ipairs(M.getVisualFindings(vehicle)) do
                local findingMarker = M.getFindingOffset(vehicle, finding.componentId)
                if findingMarker ~= nil then drawPointGizmo(vehicle, findingMarker, "finding " .. finding.componentId) end
            end
            if ADS_Maintenance ~= nil and ADS_Maintenance.getInspectionZones ~= nil then
                for _, zone in ipairs(ADS_Maintenance.getInspectionZones(vehicle)) do
                    local zoneMarker = M.getInspectionZoneOffset(vehicle, zone.id)
                    if zoneMarker ~= nil then
                        drawPointGizmo(vehicle, zoneMarker, string.format("zone %s (%d)", zone.id, #zone.components))
                    end
                end
            end
        end
        return
    end
    if not isPointVehicleReady(vehicle) then
        debugVehicle = nil
        return
    end
    for _, key in ipairs(M.DRAIN_KEYS) do
        local marker = M.getInspectionFluidOffset(vehicle, key, true)
        local filler = M.getInspectionFluidOffset(vehicle, key)
        if marker ~= nil then
            drawPointGizmo(vehicle, marker, key .. (marker == filler and " [check/fill]" or " [check]"))
        end
        if filler ~= nil and filler ~= marker then drawPointGizmo(vehicle, filler, key .. " [fill access]") end
        local interaction = M.getDrainInteractionOffset(vehicle, key)
        if interaction ~= nil and interaction.exteriorSide ~= nil then
            drawPointGizmo(vehicle, interaction, key .. " [drain access]")
        end
        local outlet = M.getDrainOutletOffset(vehicle, key)
        if outlet ~= nil then drawPointGizmo(vehicle, outlet, key .. " [drain]") end
    end
    local entry = getPointEntry(vehicle)
    for _, key in ipairs(M.INSPECTION_POINT_KEYS) do
        local point = entry ~= nil and entry[key] or nil
        if point ~= nil then
            local marker = M.getInspectionPointOffset(vehicle, key, true) or point.marker
            drawPointGizmo(vehicle, marker, string.format("%s [%s]%s", key, point.source,
                point.applicable and "" or " n/a"))
        end
    end
    for _, key in ipairs(harvestGreaseKeys) do
        local marker, reach = M.getLubricationPointOffset(vehicle, key)
        if marker ~= nil then drawPointGizmo(vehicle, marker, key) end
        if reach ~= nil then drawPointGizmo(vehicle, reach, key .. " [reach]") end
    end
    local airSupply = M.getAirSupplyOffset(vehicle)
    if airSupply ~= nil then drawPointGizmo(vehicle, airSupply, "airSupply [" .. tostring(airSupply.source) .. "]") end
    local zones = M.getBlowOutZones(vehicle)
    for _, key in ipairs(M.BLOW_OUT_ZONE_KEYS) do
        for _, sphere in ipairs(zones ~= nil and zones[key] or {}) do
            drawZoneSphere(vehicle, sphere, ZONE_COLORS[key])
        end
    end
    for _, finding in ipairs(M.getVisualFindings(vehicle)) do
        local marker = M.getFindingOffset(vehicle, finding.componentId)
        if marker ~= nil then drawPointGizmo(vehicle, marker, "finding " .. finding.componentId) end
    end
    if ADS_Maintenance ~= nil and ADS_Maintenance.getInspectionZones ~= nil then
        for _, zone in ipairs(ADS_Maintenance.getInspectionZones(vehicle)) do
            local marker = M.getInspectionZoneOffset(vehicle, zone.id)
            if marker ~= nil then
                drawPointGizmo(vehicle, marker, string.format("zone %s (%d)", zone.id, #zone.components))
            end
        end
    end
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
    if ADS_DrainHose ~= nil and ADS_DrainHose.hasHose(vehicle, key) then return "ads_service_point_unavailable" end
    if player == nil or player.isDeleted or player.rootNode == nil or player.rootNode == 0
        or player:getIsInVehicle() or vehicle == nil or not M.canAccess(vehicle, player)
        or not player:getIsHoldingHandTool() or not M.isDrainTool(player:getHeldHandTool()) then
        return "ads_service_point_unavailable"
    end

    local _, drain = M.getDrainInteractionOffset(vehicle, key)
    if drain == nil then return "ads_service_point_unavailable" end
    local px, py, pz = getWorldTranslation(player.rootNode)
    if not M.isDrainWithinReach(vehicle, drain, px, py, pz) then
        return "ads_service_point_unavailable"
    end
    -- An open plug: the ratchet screws it back in (ADS_FieldDrain.beginPlugServer).
    if ADS_FieldDrain ~= nil and ADS_FieldDrain.isActive(vehicle, key) then return nil end
    local blockKey = M.getDrainVehicleBlockKey(vehicle, key)
    if blockKey ~= nil then return blockKey end
    local _, capacity, level = ADS_Consumables.getFluidRoomLiters(vehicle, key)
    if capacity * level < 0.05 then return "ads_drain_nothing" end
end

-- Also checked while an open plug is draining, independently of the player.
function M.getDrainVehicleBlockKey(vehicle, key)
    local header = ADS_Headers ~= nil and ADS_Headers.getProfile(vehicle) ~= nil
    local poweredTool = header or mowerPoints.hasFluid(vehicle, key)
    if poweredTool and vehicle.spec_attachable ~= nil and vehicle.spec_attachable.detachingInProgress then
        return "ads_service_point_unavailable"
    end
    if math.abs(vehicle:getLastSpeed()) > ADS_Config.SERVICE_POINTS.MAX_DRAIN_SPEED_KMH
        or (vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted())
        or (poweredTool and ADS_Maintenance.isServiceTargetRunning(vehicle)) then
        return "ads_service_point_park_and_stop"
    end
    if ADS_PlayerWorkshop.hasActiveWork(vehicle) then return "ads_ws_work_status_active" end
end

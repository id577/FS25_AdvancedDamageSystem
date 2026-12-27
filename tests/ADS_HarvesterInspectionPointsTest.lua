-- Stage 2: harvester manual-inspection points (engine-side bank, steered axle, feeder house).
-- Run: python tests/run_tests.py ADS_HarvesterInspectionPointsTest.lua
g_currentModDirectory, g_currentModName, g_time = "", "ADS_TEST", 0
dofile("scripts/ADS_Config.lua")
function localToLocal(_, _, x, y, z) return x, y, z end
function localToWorld(_, x, y, z) return x, y, z end
AdvancedDamageSystem = {getVehicleCapabilities = function() return {} end, hasStoreCategory = function() return false end}
local hints = {}
ADS_VehicleProfile = {
    getFluidCapacityFamily = function() return "harvester" end,
    getCatalogValue = function() return nil end,
    getHarvesterServicePosition = function(_, aggregate)
        local hint = hints[aggregate]
        if hint ~= nil then return hint[1], hint[2], hint[3], nil end
    end
}
ADS_Consumables = {isConsumableApplicable = function() return true end}
dofile("scripts/core/ADS_ServicePoints.lua")
local S = ADS_ServicePoints
local config = ADS_Config.SERVICE_POINTS
local H = config.HARVESTER_GEOMETRY.POINTS

local function wheel(x, y, z, r, rotMax)
    return {node = 1, physics = {positionX = x, positionY = y, positionZ = z, radius = r, rotMax = rotMax or 0, rotSpeed = 0}}
end
local function combine(steeredRear)
    local steer = steeredRear and 0.6 or 0
    return {rootNode = 1, size = {width = 3.4, height = 3.9, length = 8.5, widthOffset = 0, heightOffset = 0, lengthOffset = 0},
        spec_motorized = {}, getIsADSExcluded = function() return false end,
        spec_AdvancedDamageSystem = {consumables = {}, adsVehicleCapabilities = {requiresBlowOut = true}},
        spec_wheels = {wheels = {wheel(-1.4, 0.9, 1.0, 0.9), wheel(1.4, 0.9, 1.0, 0.9),
            wheel(-1.2, 0.6, -2.8, 0.6, steer), wheel(1.2, 0.6, -2.8, 0.6, steer)}}}
end
local function apart(v, label)
    local list = {}
    for _, key in ipairs(S.DRAIN_KEYS) do
        local m = S.getInspectionFluidOffset(v, key)
        if m then list[#list + 1] = {key, {S.getOffsetPosition(v, m)}} end
    end
    for _, key in ipairs(S.INSPECTION_POINT_KEYS) do
        local m = S.getInspectionPointOffset(v, key)
        if m then list[#list + 1] = {key, {S.getOffsetPosition(v, m)}} end
    end
    for i = 1, #list do for j = i + 1, #list do
        local a, b = list[i][2], list[j][2]
        local d = math.sqrt((a[1]-b[1])^2 + (a[2]-b[2])^2 + (a[3]-b[3])^2)
        assert(d >= config.POINT_MIN_SEPARATION - 1e-6, string.format("%s: %s/%s %.3f m", label, list[i][1], list[j][1], d))
    end end
end

hints.engine = {1.2, 2.5, -3.4}
local engine = assert(S.getEngineOffset(combine(true)))
assert(engine[1] == 1.2 and engine[2] == 2.5 and engine[3] == -3.4, "upper engine follows its native position beyond the lower service bank")
hints.engine = {1.2, 2.5, -2.0}
local v = combine(true)
local function p(key) return S.getPointInfo(v, key) end
for _, key in ipairs({"airFilter", "battery", "radiator", "airIntake", "chassisLubrication", "workUnitLubrication"}) do
    assert(p(key).source == "inferred", key .. " inferred on a harvester, got " .. tostring(p(key).source))
end
assert(p("hitchLubrication").source == "fallback" and p("loaderLubrication").source == "fallback", "no harvester hitch/loader rules")
for _, key in ipairs({"airIntake", "radiator", "airFilter", "battery", "chassisLubrication"}) do
    assert(p(key).marker[1] > 0, key .. " on the engine side")
end
assert(p("workUnitLubrication").marker[1] < 0, "feeder pivot beside the feeder, away from the engine-side bank")
assert(math.abs(p("airIntake").marker[2] - config.POINT_MAX_HEIGHT_ABOVE_GROUND) < 1e-6, "rotary screen capped to hand reach")
assert(math.abs(p("radiator").marker[2] - (p("airIntake").marker[2] - H.RADIATOR_BELOW_INTAKE)) < 1e-6, "radiator under the screen")
assert(p("airFilter").marker[3] < p("airIntake").marker[3], "air filter behind the engine reference")
local kingpin = p("chassisLubrication").marker
assert(math.abs(kingpin[3] - -2.8) < 0.31 and math.abs(kingpin[1] - 1.2 * H.KINGPIN_TRACK_RATIO) < 1e-6
    and math.abs(kingpin[2] - 0.6) < 1e-6, "chassis grease at the steered rear axle kingpin")
local feeder = p("workUnitLubrication").marker
assert(math.abs(feeder[3] - (1.0 + 0.9 * H.FEEDER_PIVOT_FRONT_RADIUS_RATIO)) < 0.31
    and math.abs(feeder[2] - (0.9 + 0.9 * H.FEEDER_PIVOT_HEIGHT_RADIUS_RATIO)) < 1e-6, "feeder pivot ahead of and above the front axle")
for _, key in ipairs(S.INSPECTION_POINT_KEYS) do
    if key == "ptoLubrication" then
        assert(p(key) == nil, "a harvester does not expose a tractor PTO point")
    elseif not S.isHarvestLubricationPointKey(key) then
        assert(p(key).marker[2] <= config.POINT_MAX_HEIGHT_ABOVE_GROUND + 1e-9, key .. " within hand reach")
    end
end
apart(v, "combine")

-- Hints choose side and length; the battery may sit on the other side.
hints.battery, hints.airIntake = {-1.0, 1.2, 1.5}, {1.5, 3.3, -1.2}
v = combine(true)
assert(p("battery").marker[1] < 0 and math.abs(p("battery").marker[3] - 1.5) < 0.31, "battery follows its hint")
assert(math.abs(p("airIntake").marker[3] - -1.2) < 0.31, "rotary screen follows its hint's length")
apart(v, "hints")
hints.battery, hints.airIntake = nil, nil

-- Without steering data the rear axle carries the chassis grease.
v = combine(false)
assert(math.abs(p("chassisLubrication").marker[3] - -2.8) < 0.31, "rear axle fallback for the kingpin")

-- A wide combine provides a separate place to aim and stand beside the service bay.
do
    v = combine(true)
    v.size.width, v.size.widthOffset = 8, 0.4
    local outlet = assert(S.getDrainOutletOffset(v, "motorOil"))
    local probes, hitsAvailable = 0, true
    local panelX, continuousTyre, adjacentOnly = 2.7, false, false
    CollisionFlag = {VEHICLE = 1}
    getParent = function() return 0 end
    worldToLocal = localToWorld
    localDirectionToWorld = localToWorld
    raycastAll = function(x, y, z, dx, _, _, length, callback, probe)
        probes = probes + 1
        local function hit(actor, surfaceX)
            local distance = (surfaceX - x) / dx
            if distance >= 0 and distance <= length then probe[callback](probe, actor, surfaceX, y, z, distance) end
        end
        hit(99, x + dx * 0.01) -- A different vehicle must not define this combine's side.
        if not hitsAvailable then return end
        local side = -dx
        -- A tyre sticks out on the direct approach at leg height.
        if adjacentOnly and math.abs(z - outlet[3]) < 0.1 then return end
        if (continuousTyre or math.abs(z - outlet[3]) < 0.1) and y < 0.5 then hit(v.rootNode, side * 4.1) end
        hit(v.rootNode, side * panelX)
    end

    local marker, reach = S.getDrainInteractionOffset(v, "motorOil")
    local access = config.EXTERIOR_ACCESS
    assert(marker ~= reach and math.abs(marker[1] - panelX) < 1e-6 and marker[3] == outlet[3])
    assert(reach[3] < outlet[3], "choose an adjacent approach around the tyre")
    assert(S.getDrainOutletOffset(v, "motorOil") == outlet, "the access marker leaves the drain outlet in place")
    assert(S.isDrainWithinReach(v, reach, panelX + 1.49, 0, reach[3]), "the point is reachable from beside the hull")
    assert(not S.isDrainWithinReach(v, reach, panelX + 1.51, 0, reach[3]), "the outside distance is measured from the hull")
    assert(not S.isDrainWithinReach(v, reach, panelX - 0.2, 0, reach[3]), "the interaction area stays outside")
    local afterFirstLookup = probes
    assert(S.getDrainInteractionOffset(v, "motorOil") == marker and probes == afterFirstLookup,
        "repeated lookups do not cast more rays")

    local rawFiller = S.getFluidAccessOffset(v, "motorOil")
    local filler, fillerReach = S.getInspectionFluidOffset(v, "motorOil")
    assert(filler.exteriorSide == 1
        and S.getFluidAccessOffset(v, "motorOil") == rawFiller, "liquid access is separate from the spill origin")
    local playerX = panelX + 1.49
    getWorldTranslation = function() return playerX, 0, fillerReach[3] end
    local player = {rootNode = 2, getIsInVehicle = function() return false end}
    assert(S.isFluidAccessWithinReach(v, "motorOil", player), "pour validation uses the exterior filler")
    playerX = panelX + 1.51
    assert(not S.isFluidAccessWithinReach(v, "motorOil", player), "pour validation uses the same reach as the marker")
    assert(S.getFilterInteractionOffset(v, "oilFilter").exteriorSide == 1, "the filter is reachable from the engine side")
    local driveMarker = S.getDrainInteractionOffset(v, "transmissionHydraulicOil")
    assert(driveMarker.exteriorSide == -1 and math.abs(driveMarker[1] + panelX) < 1e-6, "opposite-bank points keep their side")
    assert(S.isDrainWithinReach(v, driveMarker, -panelX - 1.49, 0, driveMarker[3]), "reach is symmetric on the left side")
    ADS_Maintenance = {getInspectionZones = function()
        return {{id = "engine", definition = {anchors = {{"motorOil", 0.5, 0}}}}}
    end}
    local zone = assert(S.getInspectionZoneOffset(v, "engine"))
    assert(zone.exteriorSide == 1 and math.abs(zone[1] - panelX) < 1e-6, "wrench inspection zones are accessible from the same side")
    do
        -- A point moved to the nose works from both sides of the centre line.
        local moved = {0.05, 1.2, 3, exteriorSide = 1}
        assert(not S.isDrainWithinReach(v, moved, -0.6, 0, 3.8), "an automatic side marker keeps its side")
        moved.edited = true
        assert(S.isDrainWithinReach(v, moved, -0.6, 0, 3.8), "a moved point is reachable from either side")
        assert(not S.isDrainWithinReach(v, moved, -0.6, 0, 6), "a moved point keeps the usual reach distance")
        -- Checking a filler moved to the opposite bank must not require the old approach.
        ADS_ServicePointOverrides = {
            pointId = function(family, key, role) return family .. "/" .. key .. "/" .. role end,
            resolve = function(_, id, offset)
                if id == "fluid/motorOil/check" then return {-1.5, 1.2, 0, exteriorSide = -1, edited = true} end
                return offset
            end
        }
        local check, checkReach = S.getInspectionFluidOffset(v, "motorOil", true)
        assert(check == checkReach and check[1] == -1.5, "a moved fluid check takes its reach along")
        ADS_ServicePointOverrides = nil
    end

    continuousTyre = true
    S.resetGeometryCache(v)
    marker, reach = S.getDrainInteractionOffset(v, "motorOil")
    assert(math.abs(marker[1] - panelX) < 1e-6 and reach[1] > 4.1, "a continuous tyre only affects reach")
    assert(S.isDrainWithinReach(v, marker, 5.59, 0, reach[3]), "single-offset checks use the approach")
    assert(not S.isDrainWithinReach(v, reach, 5.61, 0, reach[3]))
    local fillMarker, fillReach = S.getInspectionFluidOffset(v, "motorOil")
    assert(math.abs(fillMarker[1] - panelX) < 1e-6 and fillReach[1] > 4.1)
    playerX, fillerReach = 5.59, fillReach
    assert(S.isFluidAccessWithinReach(v, "motorOil", player), "pouring is validated beside the tyre")
    local filter, filterReach = S.getFilterInteractionOffset(v, "oilFilter")
    assert(math.abs(filter[1] - panelX) < 1e-6 and filterReach[1] > 4.1)
    local finding, findingReach = S.getFindingOffset(v, "engine")
    assert(finding ~= findingReach and math.abs(math.abs(finding[1]) - panelX) < 1e-6)
    local grease, greaseReach = S.getInspectionPointOffset(v, "chassisLubrication")
    assert(math.abs(math.abs(grease[1]) - panelX) < 1e-6 and math.abs(greaseReach[1]) > 4.1)
    adjacentOnly = true
    S.resetGeometryCache(v)
    marker, reach = S.getDrainInteractionOffset(v, "motorOil")
    assert(marker[1] == outlet[1] and marker[3] == outlet[3] and reach[3] ~= marker[3],
        "an adjacent panel is not the surface of the part")
    hitsAvailable = false
    S.resetGeometryCache(v)
    marker, reach = S.getDrainInteractionOffset(v, "motorOil")
    assert(marker[1] == outlet[1] and marker[2] == outlet[2] and marker[3] == outlet[3],
        "a missed probe preserves the inferred part")
    assert(math.abs(reach[1] - 4.4 - access.MARKER_CLEARANCE) < 1e-6, "only reach uses the bounds")
    local authored = {2.1, 1.2, -1.4}
    ADS_VehicleProfile.getCatalogValue = function(_, path)
        if path == "servicePoints.airFilterMarker" or path == "servicePoints.motorOilFill" then return authored end
    end
    S.resetGeometryCache(v)
    -- Measure the body for the remaining automatic points first.
    S.getInspectionPointOffset(v, "battery")
    S.getInspectionFluidOffset(v, "coolant")
    afterFirstLookup = probes
    assert(S.getInspectionPointOffset(v, "airFilter")[1] == authored[1]
        and S.getInspectionFluidOffset(v, "motorOil") == authored and probes == afterFirstLookup,
        "explicit catalog coordinates are used directly")
end

-- Harvester-specific grease uses independently placed body panels. Authoring remains
-- possible when a custom model has no matching chassis collision.
do
    local driveKey = "harvestDriveLubrication"
    local processKey = "harvestProcessingLubrication"
    local unloadKey = "harvestUnloadingLubrication"
    local points = {[driveKey] = true, [processKey] = true, [unloadKey] = true}
    ADS_Consumables.isConsumableApplicable = function(_, key) return points[key] == true end
    ADS_VehicleProfile.getCatalogValue = function() return nil end
    v = combine(true)
    v.spec_AdvancedDamageSystem.adsVehicleCapabilities = {harvestProfile = {id = "grain"}}
    v.spec_combine = {attachedCutters = {}}
    v.spec_pipe = {nodes = {{node = 3}}}
    v.components = {{node = 1}, {node = 2}}
    getParent = function(node) return ({[3] = 1, [21] = 2, [30] = 3})[node] or 0 end
    local probes, ownSurface, header = 0, true, {rootNode = 4, size = {width = 6}}
    raycastAll = function(x, y, z, dx, _, _, length, callback, probe)
        probes = probes + 1
        local side = -dx
        local function hit(actor, shape, surfaceX)
            local distance = (surfaceX - x) / dx
            if distance >= 0 and distance <= length then
                probe[callback](probe, actor, surfaceX, y, z, distance, dx, 0, 0, 0, shape)
            end
        end
        hit(99, 99, side * 1.9) -- Nearby vehicles never place the point.
        hit(1, 30, side * 1.6) -- The pipe is moving and cannot hold a grease panel.
        if v.spec_combine.attachedCutters[header] ~= nil and z > 1.9 then hit(4, 4, side * 2.3) end
        if ownSurface then
            if y < 0.6 then hit(2, 21, side * 1.45) end
            hit(2, 21, side * 1.3)
        end
    end
    local drive, reach = S.getLubricationPointOffset(v, driveKey)
    assert(drive ~= nil and drive.node == 2, "auto panel follows the supporting frame")
    assert(S.getInspectionPointOffset(v, driveKey, true) == drive, "inspection and grease share the same marker")
    assert(drive.onBodyPanel and math.abs(math.abs(drive[1]) - 1.29) < 1e-6,
        "marker is just inside the chassis panel, independent of the lower overhang")
    assert(reach ~= nil and math.abs(reach[1]) > 1.45)
    assert(S.isLubricationPointWithinReach(v, driveKey, reach[1], 0, reach[3]))
    assert(not S.isLubricationPointWithinReach(v, driveKey, -reach[1], 0, reach[3]))
    local processing = assert(S.getLubricationPointOffset(v, processKey))
    local unloading = assert(S.getLubricationPointOffset(v, unloadKey))
    assert(drive[3] > processing[3] and processing[3] > unloading[3])
    assert(processing ~= drive and unloading ~= processing)
    do
        local profile = v.spec_AdvancedDamageSystem.adsVehicleCapabilities.harvestProfile
        local originalParent, originalTransform, originalPipe = getParent, localToLocal, v.spec_pipe
        local function rotation(node, angle)
            return {animationValues = {{name = "rotation", node = node,
                startValue = {0, 0, 0}, endValue = {0, math.rad(angle), 0}}}}
        end
        getParent = function(node)
            return ({[40] = 1, [41] = 40, [42] = 40, [43] = 42, [44] = 43})[node] or originalParent(node)
        end
        localToLocal = function(node, root, x, y, z)
            if node == 42 then return 1.074617, 3.148076, 0.69258 end
            return originalTransform(node, root, x, y, z)
        end
        profile.unloading = "auger"
        v.spec_pipe = {animation = {name = "foldPipe"}}
        -- S7 latch precedes the swivel. A folding tip can have an even longer stroke.
        v.spec_animatedVehicle = {animations = {foldPipe = {parts = {
            rotation(41, 34), rotation(42, -106), rotation(44, 130)
        }}}}
        S.resetGeometryCache(v)
        local pivot, access = S.getLubricationPointOffset(v, unloadKey)
        assert(pivot == access and pivot[2] == 3.148076 and pivot[3] == 0.69258)
        assert(pivot[1] == 1.074617 + config.HARVEST_LUBRICATION_ACCESS.AUGER_PIVOT_RADIUS)
        assert(S.getInspectionPointOffset(v, unloadKey, true) == pivot)
        assert(not S.isLubricationPointWithinReach(v, unloadKey, pivot[1], 0, pivot[3]))
        assert(S.isLubricationPointWithinReach(v, unloadKey, pivot[1], 2.5, pivot[3]))
        profile.unloading = "blower"
        S.resetGeometryCache(v)
        local blower, ground = S.getLubricationPointOffset(v, unloadKey)
        assert(blower.onBodyPanel and ground.exteriorSide and blower[2] < pivot[2])
        profile.unloading = "auger"
        v.spec_pipe, v.spec_animatedVehicle = {nodes = {{node = 42}}}, nil
        S.resetGeometryCache(v)
        assert(S.getLubricationPointOffset(v, unloadKey)[2] == pivot[2])
        getParent, localToLocal, v.spec_pipe, profile.unloading = originalParent, originalTransform, originalPipe, nil
        S.resetGeometryCache(v)
        drive = S.getLubricationPointOffset(v, driveKey)
    end
    local initialProbes = probes
    assert(S.getLubricationPointOffset(v, driveKey) == drive and probes == initialProbes, "lookup uses cached geometry")

    v.spec_combine.attachedCutters[header] = header
    local attached = assert(S.getLubricationPointOffset(v, driveKey))
    assert(attached ~= drive and attached[3] <= 1.9 and probes > initialProbes,
        "a mounted cutter relocates the blocked drive marker to a body panel")
    assert(S.getEditableHarvestGreaseOffset(v, driveKey) == drive,
        "the player's edit keeps the same original anchor across cutter changes")
    v.spec_combine.attachedCutters[header] = nil
    points[unloadKey] = false
    S.resetGeometryCache(v)
    assert(S.getLubricationPointOffset(v, unloadKey) == nil)
    assert(S.getEditableOffset(v, "grease/" .. unloadKey .. "/marker") == nil, "inapplicable mechanisms are not editable")

    ownSurface = false
    S.resetGeometryCache(v)
    assert(S.getLubricationPointOffset(v, driveKey) == nil, "a box edge or moving pipe is never a runtime panel")
    local id = "grease/" .. driveKey .. "/marker"
    assert(S.getEditableOffset(v, id) ~= nil, "the editor still offers a starting coordinate")
    assert(S.getEditableOffset(v, "grease/" .. driveKey .. "/check") == nil, "inspection shares the edited marker")
    ADS_VehicleProfile.getCatalogValue = function(_, path)
        if path == "servicePoints." .. driveKey .. "Marker" then return {-1.25, 1.4, 2.65} end
    end
    S.resetGeometryCache(v)
    assert(S.getLubricationPointOffset(v, driveKey)[1] == -1.25, "model-supplied marker takes precedence over probing")
    ADS_ServicePointOverrides = {
        pointId = function(family, key, role) return family .. "/" .. key .. "/" .. role end,
        resolve = function(_, editId, offset, defaultsOnly)
            if editId == id and not defaultsOnly then return {-1.22, 1.35, 2.3, onBodyPanel = true} end
            return offset
        end
    }
    local edited, editedReach = S.getLubricationPointOffset(v, driveKey)
    assert(edited[1] == -1.22 and editedReach[3] == edited[3],
        "the player's single edit overrides the catalog and moves the separate approach")
    assert(S.getInspectionPointOffset(v, driveKey, true)[1] == edited[1])

    -- CR11 TWIN_FRONT: two 710 mm tyres with a 200 mm gap. The tyre
    -- envelope is offset from the drive node, mirrored on the opposite side.
    ADS_ServicePointOverrides = nil
    ownSurface = true
    for _, side in ipairs({1, -1}) do
        local front = v.spec_wheels.wheels[side == 1 and 2 or 1]
        local physics = front.physics
        ADS_VehicleProfile.getCatalogValue = function(_, path)
            if path == "servicePoints." .. driveKey .. "Marker" then return {side * 1.29, 1.35, 1} end
        end
        local function checkAccess(edge, label)
            S.resetGeometryCache(v)
            local panel, access = S.getLubricationPointOffset(v, driveKey)
            assert(panel[1] == side * 1.29 and panel[3] == 1, label .. " preserves the body marker")
            assert(math.abs(access[1] * side - edge - config.EXTERIOR_ACCESS.MARKER_CLEARANCE) < 1e-6,
                label .. " approach follows the outer edge on side " .. side)
            local count = probes
            local limit = edge + config.EXTERIOR_ACCESS.USE_DISTANCE
            assert(S.isLubricationPointWithinReach(v, driveKey, side * (limit - 0.01), 0, 1), label .. " inside")
            assert(not S.isLubricationPointWithinReach(v, driveKey, side * (limit + 0.01), 0, 1), label .. " outside")
            assert(probes == count, "reach checks reuse cached geometry")
        end
        physics.width = 0.71
        checkAccess(1.755, "single tyre")
        physics.wheelShapeWidth, physics.wheelShapeWidthOffset = 1.62, side * 0.455
        checkAccess(2.665, "dual tyres")
        physics.axleX, physics.wheelShapeWidthOffset = -1, -side * 0.455
        checkAccess(2.665, "reversed axle")
        physics.axleX = nil
        physics.wheelShapeWidthOffset = -side * 0.1
        checkAccess(2.11, "inward offset")
        physics.wheelShapeWidth, physics.wheelShapeWidthOffset = 0.76, 0
        v.spec_crawlers = {crawlers = {{wheels = {{wheel = front}}, trackWidth = 1.3}}}
        checkAccess(2.05, "crawler")
        physics.wheelShapeWidthOffset = side * 0.1
        checkAccess(2.05, "crawler belt stays centred on the drive node")
        v.spec_crawlers = nil
    end
end
-- FS25_JS_S700_crossplay S770: the shop size (6 x 13 m) includes the folded auger and
-- the ladder, while the body is 3.8 m wide and ends 1.6 m before the size box does.
do
    local originalInspectionZones = ADS_Maintenance
    ADS_Consumables.isConsumableApplicable = function(_, key) return key ~= "hitchLubrication" and key ~= "loaderLubrication" end
    ADS_VehicleProfile.getCatalogValue = function() return nil end
    ADS_VehicleProfile.hasServiceAir = function() return true end
    ADS_VehicleProfile.getRadiatorFanDustEmitters = function(vehicle)
        return {}, "test", {{node = vehicle.rootNode, offset = {-2.88, 3.27, -1.80}}}
    end
    ADS_Maintenance = {getInspectionZones = function()
        local list = {}
        for _, zone in ipairs(ADS_Config.MAINTENANCE.PLAYER_WORKSHOP.INSPECTION_ZONES.LIST) do
            if zone.id == "engine" or zone.id == "rearAxle" or zone.id == "transmission" then
                list[#list + 1] = {id = zone.id, definition = zone}
            end
        end
        return list
    end}
    getParent = function() return 0 end
    local halfWidth, rearZ, frontZ, hasCollision, casts = 1.9, -6.7, 3.9, true, 0
    raycastAll = function(x, y, z, dx, _, _, length, callback, probe)
        casts = casts + 1
        local function hit(surfaceX)
            local distance = (surfaceX - x) / dx
            if distance >= 0 and distance <= length then probe[callback](probe, v.rootNode, surfaceX, y, z, distance) end
        end
        if not hasCollision then return end
        if z >= rearZ and z <= frontZ and y <= 4 then hit(-dx * halfWidth) end
        if dx < 0 and y > 3 and z < 1 then hit(1.3) end -- The folded auger overhangs the tail.
    end
    local function s770()
        local machine = combine(true)
        machine.size = {width = 6, height = 4, length = 13, widthOffset = 0, heightOffset = 0, lengthOffset = -1.8}
        machine.spec_wheels.wheels = {wheel(-2.25, 1.05, 1.84, 1.05), wheel(2.25, 1.05, 1.84, 1.05),
            wheel(-1.56, 0.80, -1.69, 0.8, 0.6), wheel(1.56, 0.80, -1.69, 0.8, 0.6)}
        return machine
    end
    local function check(label, offset)
        local x, _, z = S.getOffsetPosition(v, assert(offset, label))
        assert(math.abs(x) <= halfWidth + config.BODY_CHECK.SIDE_TOLERANCE + 1e-6
            and z >= rearZ - config.BODY_CHECK.END_TOLERANCE - config.BODY_CHECK.SECTION_STEP
            and z <= frontZ + config.BODY_CHECK.END_TOLERANCE + config.BODY_CHECK.SECTION_STEP,
            string.format("%s is outside the body: %.2f, %.2f", label, x, z))
    end
    v = s770()
    for _, zone in ipairs(ADS_Maintenance.getInspectionZones()) do
        check("zone " .. zone.id, S.getInspectionZoneOffset(v, zone.id))
    end
    local axle = S.getInspectionZoneOffset(v, "rearAxle")
    assert(axle[3] > -4, "the rear axle zone does not hang on a tractor hitch")
    for _, sphere in ipairs(S.getBlowOutZones(v).radiator) do check("radiator " .. sphere.source, sphere.offset) end
    check("air supply", (S.getAirSupplyOffset(v)))
    for _, key in ipairs(S.DRAIN_KEYS) do
        check("fluid " .. key, (S.getInspectionFluidOffset(v, key)))
        check("drain " .. key, (S.getDrainInteractionOffset(v, key)))
    end
    for _, key in ipairs(S.INSPECTION_POINT_KEYS) do
        local marker = S.getInspectionPointOffset(v, key)
        if marker ~= nil then check("point " .. key, marker) end
    end
    check("unapplicable hitch fallback", S.getPointInfo(v, "hitchLubrication").marker)
    check("finding with that anchor", (S.getFindingOffset(v, "unloadingConveyor")))
    local built = casts
    S.getInspectionZoneOffset(v, "rearAxle"); S.getBlowOutZones(v); S.getAirSupplyOffset(v)
    assert(casts == built, "the body is measured once")

    -- Side panels end 1.45 m above the ground, with only a narrow chassis below them.
    -- The drive oil markers used to hang under the panel or up to 0.25 m beside it.
    local bodyRaycast = raycastAll
    local function surfaceAt(y) return y >= 1.45 and 1.40 or 0.60 end
    raycastAll = function(x, y, z, dx, _, _, length, callback, probe)
        local surfaceX = -dx * surfaceAt(y)
        local distance = (surfaceX - x) / dx
        if z >= rearZ and z <= frontZ and distance >= 0 and distance <= length then
            probe[callback](probe, v.rootNode, surfaceX, y, z, distance)
        end
    end
    v = s770()
    local function checkSurface(label, offset)
        local x, y = S.getOffsetPosition(v, assert(offset, label))
        assert(math.abs(x) <= surfaceAt(y) + 1e-6, string.format("%s hangs in the air: %.2f, %.2f", label, x, y))
        assert(y <= config.POINT_MAX_HEIGHT_ABOVE_GROUND + 1e-6, label .. " is out of hand reach")
        return x, y
    end
    for _, key in ipairs(S.DRAIN_KEYS) do
        checkSurface("fluid " .. key, (S.getInspectionFluidOffset(v, key)))
        checkSurface("fluid check " .. key, (S.getInspectionFluidOffset(v, key, true)))
        checkSurface("drain " .. key, (S.getDrainInteractionOffset(v, key)))
    end
    for _, key in ipairs(S.INSPECTION_POINT_KEYS) do
        local marker = S.getInspectionPointOffset(v, key)
        if marker ~= nil then checkSurface("point " .. key, marker) end
    end
    local panelX, panelY = checkSurface("hydraulic oil", (S.getInspectionFluidOffset(v, "hydraulicOil")))
    assert(math.abs(math.abs(panelX) - 1.40) < 1e-6 and panelY >= 1.45, "the marker sits on the panel, not on the hidden chassis")
    raycastAll = bodyRaycast

    -- A drain or filter marker moved in the editor is worked at its new place.
    local movedId, reachId
    ADS_ServicePointOverrides = {
        pointId = function(family, key, role) return family .. "/" .. key .. "/" .. role end,
        resolve = function(_, id, offset, defaultsOnly)
            if defaultsOnly then return offset end
            if id == movedId then return {0.5, 1, 3.5, edited = true} end
            if id == reachId then return {0.7, 1, 3.5, edited = true} end
            return offset
        end
    }
    for _, case in ipairs({{"drain", "motorOil", S.getDrainInteractionOffset},
        {"filter", "oilFilter", S.getFilterInteractionOffset}}) do
        movedId, reachId = case[1] .. "/" .. case[2] .. "/marker", nil
        local marker, reach = case[3](v, case[2])
        assert(marker[3] == 3.5 and reach == marker, "a moved " .. case[1] .. " marker takes its reach along")
        local _, automatic = case[3](v, case[2], true)
        assert(automatic[3] ~= 3.5, "the default reach stays available to the editor")
        reachId = case[1] .. "/" .. case[2] .. "/reach"
        marker, reach = case[3](v, case[2])
        assert(marker[1] == 0.5 and reach[1] == 0.7, "a separately saved reach is kept")
    end
    ADS_ServicePointOverrides = nil

    -- A deliberate player position is not limited, even far outside the body.
    ADS_ServicePointOverrides = {
        pointId = function(family, key, role) return family .. "/" .. key .. "/" .. role end,
        resolve = function(_, id, offset, defaultsOnly)
            if id == "zone/rearAxle/marker" and not defaultsOnly then return {5, 1, -9} end
            return offset
        end
    }
    assert(S.getInspectionZoneOffset(v, "rearAxle")[1] == 5, "the player's point stays where it was put")
    ADS_ServicePointOverrides = nil

    -- Without a usable collision nothing is moved.
    hasCollision, v = false, s770()
    assert(math.abs(S.getBlowOutZones(v).radiator[2].offset[1] + 2.88) < 1e-6, "no collision, no correction")
    ADS_Maintenance = originalInspectionZones
end
-- A later point edit can force the automatic drive search onto a different component.
do
    local driveKey, processKey = "harvestDriveLubrication", "harvestProcessingLubrication"
    local machine = combine(true)
    machine.spec_AdvancedDamageSystem.adsVehicleCapabilities = {harvestProfile = {id = "grain"}}
    machine.spec_combine = {attachedCutters = {}}
    machine.components = {{node = 1}, {node = 2}}
    local model = "test:combine.xml"
    ADS_VehicleProfile.getCatalogKey = function() return model end
    ADS_Consumables.isConsumableApplicable = function(_, key)
        return key == "battery" or key == driveKey or key == processKey
    end
    g_currentMission = {getIsServer = function() return false end, vehicleSystem = {vehicles = {machine}}}
    function fileExists() return false end
    function getRootNode() return 0 end
    function getName(node) return node == 2 and "lowerPanel" or "root" end
    function getParent() return 0 end
    function raycastAll(x, y, z, dx, _, _, length, callback, probe)
        if dx == 0 then return end
        local surfaceX = -dx * 1.3
        local distance = (surfaceX - x) / dx
        local frame = y < 1.5 and 2 or 1
        if distance >= 0 and distance <= length then
            probe[callback](probe, frame, surfaceX, y, z, distance, dx, 0, 0, 0, frame)
        end
    end
    dofile("scripts/core/ADS_ServicePointOverrides.lua")
    local overrides = ADS_ServicePointOverrides
    local driveId = overrides.pointId("grease", driveKey, "marker")
    local batteryId = overrides.pointId("manual", "battery", "marker")
    local originalDrive = assert(S.getEditableOffset(machine, driveId))
    local originalProcessing = assert(S.getLubricationPointOffset(machine, processKey))
    assert(S.isDrainWithinReach(machine, originalDrive, 0, 0, originalDrive[3]))
    assert(not S.isLubricationPointWithinReach(machine, driveKey, 0, 0, originalDrive[3]),
        "an automatic panel still requires its outside approach even within hand distance")
    local driveAnchor = overrides.getAnchor(machine, originalDrive.node)
    assert(originalDrive.node == 2 and driveAnchor == "component/2/lowerPanel")
    assert(originalProcessing.node == 2)

    local function assertSavedDrive(record)
        local drive = assert(S.getLubricationPointOffset(machine, driveKey))
        local editable = assert(S.getEditableHarvestGreaseOffset(machine, driveKey))
        local inspection = assert(S.getInspectionPointOffset(machine, driveKey, true))
        for _, marker in ipairs({drive, editable, inspection}) do
            assert(marker.edited and marker.node == 2, "the saved drive marker stays on the lower panel")
            for i = 1, 3 do assert(marker[i] == record[i], "the saved drive marker keeps its coordinates") end
        end
        return drive
    end
    local driveRecord = {unpack(originalProcessing)}
    driveRecord.anchor = driveAnchor
    overrides.applyProfile(model, "", 1, {[driveId] = driveRecord})
    assertSavedDrive(driveRecord)

    local batteryRecord = {unpack(originalDrive)}
    local batteryDefault = assert(S.getEditableOffset(machine, batteryId))
    batteryRecord.anchor = overrides.getAnchor(machine, batteryDefault.node or machine.rootNode)
    assert(batteryRecord.anchor == "root")
    overrides.applyProfile(model, "", 2, {[driveId] = driveRecord, [batteryId] = batteryRecord})
    S.resetGeometryCache(machine)
    local drive = assertSavedDrive(driveRecord)
    local battery = assert(S.getInspectionPointOffset(machine, "battery"))
    assert(battery.edited and (battery.node or machine.rootNode) == machine.rootNode)
    for i = 1, 3 do assert(battery[i] == originalDrive[i], "the battery keeps the former automatic drive position") end
    local processing = assert(S.getLubricationPointOffset(machine, processKey))
    local dx, dy, dz = processing[1] - drive[1], processing[2] - drive[2], processing[3] - drive[3]
    local separation = config.HARVEST_LUBRICATION_ACCESS.MIN_GREASE_SEPARATION
    assert(dx^2 + dy^2 + dz^2 >= (separation - 1e-6)^2, "automatic processing grease avoids the edited drive marker")

    -- Stand in front of a saved drive point and behind a saved processing
    -- point. The HUD receives the approach, while the server resolves the ID.
    local tolerance = ADS_Config.HAND_TOOLS.GREASE_POINT_SERVER_TOLERANCE
    for index, key in ipairs({driveKey, processKey}) do
        local sign = index == 1 and 1 or -1
        local id = overrides.pointId("grease", key, "marker")
        overrides.applyProfile(model, "", 2 + index, {[id] = {0, 1.35, sign * 4, anchor = driveAnchor}})
        local marker, approach = S.getLubricationPointOffset(machine, key)
        local z = sign * 4.5
        assert(marker.edited and marker.node == 2 and approach ~= marker)
        assert(not S.isExteriorWithinReach(machine, approach, 0, 0, z, tolerance))
        assert(S.isDrainWithinReach(machine, approach, 0, 0, z), "HUD accepts the saved end position")
        assert(S.isLubricationPointWithinReach(machine, key, 0, 0, z, tolerance), "server accepts the same point")

        local sideX = approach[1] + approach.exteriorSide * (config.EXTERIOR_ACCESS.USE_DISTANCE
            - config.EXTERIOR_ACCESS.MARKER_CLEARANCE - 0.01)
        assert(not S.isDrainWithinReach(machine, marker, sideX, 0, marker[3]))
        assert(S.isDrainWithinReach(machine, approach, sideX, 0, marker[3]))
        assert(S.isLubricationPointWithinReach(machine, key, sideX, 0, marker[3]), "side access is still usable")

        local limit = marker[3] + sign * config.USE_DISTANCE
        assert(not S.isDrainWithinReach(machine, approach, 0, marker[2], limit + sign * 0.01))
        assert(S.isLubricationPointWithinReach(machine, key, 0, marker[2], limit + sign * (tolerance - 0.01), tolerance))
        assert(not S.isLubricationPointWithinReach(machine, key, 0, marker[2], limit + sign * (tolerance + 0.01), tolerance))
    end
end
print("ADS harvester inspection points: engine bank, hints, steered axle and feeder house passed")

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
    assert(p(key).marker[2] <= config.POINT_MAX_HEIGHT_ABOVE_GROUND + 1e-9, key .. " within hand reach")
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
    local panelX = 2.7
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
        if math.abs(z - outlet[3]) < 0.1 and y < 0.5 then hit(v.rootNode, side * 4.1) end
        hit(v.rootNode, side * panelX)
    end

    local marker, reach = S.getDrainInteractionOffset(v, "motorOil")
    local access = config.EXTERIOR_ACCESS
    assert(marker == reach and math.abs(marker[1] - panelX - access.MARKER_CLEARANCE) < 1e-6)
    assert(marker[3] < outlet[3], "choose an adjacent approach around the tyre")
    assert(S.getDrainOutletOffset(v, "motorOil") == outlet, "the access marker leaves the drain outlet in place")
    assert(S.isDrainWithinReach(v, reach, panelX + 1.49, 0, marker[3]), "the point is reachable from beside the hull")
    assert(not S.isDrainWithinReach(v, reach, panelX + 1.51, 0, marker[3]), "the outside distance is measured from the hull")
    assert(not S.isDrainWithinReach(v, reach, panelX - 0.2, 0, marker[3]), "the interaction area stays outside")
    local afterFirstLookup = probes
    assert(S.getDrainInteractionOffset(v, "motorOil") == marker and probes == afterFirstLookup,
        "repeated lookups do not cast more rays")

    local rawFiller = S.getFluidAccessOffset(v, "motorOil")
    local filler = S.getInspectionFluidOffset(v, "motorOil")
    assert(filler.exteriorSide == 1
        and S.getFluidAccessOffset(v, "motorOil") == rawFiller, "liquid access is separate from the spill origin")
    local playerX = panelX + 1.49
    getWorldTranslation = function() return playerX, 0, filler[3] end
    local player = {rootNode = 2, getIsInVehicle = function() return false end}
    assert(S.isFluidAccessWithinReach(v, "motorOil", player), "pour validation uses the exterior filler")
    playerX = panelX + 1.51
    assert(not S.isFluidAccessWithinReach(v, "motorOil", player), "pour validation uses the same reach as the marker")
    assert(S.getFilterInteractionOffset(v, "oilFilter").exteriorSide == 1, "the filter is reachable from the engine side")
    local driveMarker = S.getDrainInteractionOffset(v, "transmissionHydraulicOil")
    assert(driveMarker.exteriorSide == -1 and driveMarker[1] < -panelX, "opposite-bank points keep their side")
    assert(S.isDrainWithinReach(v, driveMarker, -panelX - 1.49, 0, driveMarker[3]), "reach is symmetric on the left side")
    ADS_Maintenance = {getInspectionZones = function()
        return {{id = "engine", definition = {anchors = {{"motorOil", 0.5, 0}}}}}
    end}
    local zone = assert(S.getInspectionZoneOffset(v, "engine"))
    assert(zone.exteriorSide == 1 and zone[1] > panelX, "wrench inspection zones are accessible from the same side")

    hitsAvailable = false
    S.resetGeometryCache(v)
    marker = S.getDrainInteractionOffset(v, "motorOil")
    assert(math.abs(marker[1] - 4.4 - access.MARKER_CLEARANCE) < 1e-6, "bounds are the fallback for missing collision")
    local authored = {2.1, 1.2, -1.4}
    ADS_VehicleProfile.getCatalogValue = function(_, path)
        if path == "servicePoints.airFilterMarker" or path == "servicePoints.motorOilFill" then return authored end
    end
    S.resetGeometryCache(v)
    afterFirstLookup = probes
    assert(S.getInspectionPointOffset(v, "airFilter")[1] == authored[1]
        and S.getInspectionFluidOffset(v, "motorOil") == authored and probes == afterFirstLookup,
        "explicit catalog coordinates are used directly")
end
print("ADS harvester inspection points: engine bank, hints, steered axle and feeder house passed")

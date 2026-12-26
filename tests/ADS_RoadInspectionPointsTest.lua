-- Stage 4: truck and light-vehicle manual-inspection points.
-- Run: python tests/run_tests.py ADS_RoadInspectionPointsTest.lua
g_currentModDirectory, g_currentModName, g_time = "", "ADS_TEST", 0
dofile("scripts/ADS_Config.lua")
local positions = {}
function localToLocal(from, _, x, y, z)
    local p = positions[from]
    if p then return p[1] + x, p[2] + y, p[3] + z end
    return x, y, z
end
function localToWorld(_, x, y, z) return x, y, z end
AdvancedDamageSystem = {getVehicleCapabilities = function() return {} end, hasStoreCategory = function() return false end}
local hints = {}
ADS_VehicleProfile = {
    getFluidCapacityFamily = function(v) return v.family end,
    getCatalogValue = function() return nil end,
    getRoadServicePosition = function(_, aggregate)
        local h = hints[aggregate]
        if h then return h[1], h[2], h[3] end
    end
}
ADS_Consumables = {isConsumableApplicable = function() return true end}
dofile("scripts/core/ADS_ServicePoints.lua")
local S = ADS_ServicePoints
local config = ADS_Config.SERVICE_POINTS
local TP = config.TRUCK_GEOMETRY.POINTS
local function wheel(x, y, z, r) return {node = 1, physics = {positionX = x, positionY = y, positionZ = z, radius = r}} end
local function vehicle(family, size, wheels, blowOut)
    return {rootNode = 1, family = family, size = size, spec_motorized = {}, getIsADSExcluded = function() return false end,
        spec_AdvancedDamageSystem = {consumables = {}, adsVehicleCapabilities = {requiresBlowOut = blowOut}},
        spec_wheels = {wheels = wheels}}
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

-- Truck with a fifth wheel: no radiator/intake (no blow-out), battery opposite the tank.
local truckSize = {width = 2.55, height = 3.8, length = 7.2, widthOffset = 0, heightOffset = 0, lengthOffset = 0.2}
local truck = vehicle("truck", truckSize, {wheel(-1.0, 0.55, 2.4, 0.55), wheel(1.0, 0.55, 2.4, 0.55),
    wheel(-0.9, 0.55, -1.4, 0.55), wheel(0.9, 0.55, -1.4, 0.55)}, false)
positions[50] = {0, 1.15, -1.2}
truck.spec_attacherJoints = {attacherJoints = {{jointType = 1, jointTransform = 50}}}
local function p(v, key) return S.getPointInfo(v, key) end
for _, key in ipairs({"battery", "airFilter", "chassisLubrication", "hitchLubrication"}) do
    assert(p(truck, key).source == "inferred", key .. " inferred on a truck")
end
assert(S.getInspectionPointOffset(truck, "radiator") == nil and S.getInspectionPointOffset(truck, "airIntake") == nil,
    "trucks without blow-out show no radiator or intake")
local tank = S.getInspectionFluidOffset(truck, "hydraulicOil")
assert(p(truck, "battery").marker[1] * tank[1] < 0, "battery box opposite the hydraulic tank")
assert(p(truck, "airFilter").marker[1] * p(truck, "battery").marker[1] < 0, "air filter on the other side")
assert(math.abs(p(truck, "chassisLubrication").marker[3] - 2.4) < 0.31
    and math.abs(p(truck, "chassisLubrication").marker[1] - 0.8) < 1e-6, "front axle kingpin")
assert(math.abs(p(truck, "hitchLubrication").marker[3] - -1.2) < 0.31
    and math.abs(p(truck, "hitchLubrication").marker[2] - 1.15) < 1e-6, "grease at the fifth wheel")
apart(truck, "truck")
truck.spec_attacherJoints = nil
S.resetGeometryCache(truck)
assert(math.abs(p(truck, "hitchLubrication").marker[3] - (-1.4 - 0.55 * TP.HITCH_FALLBACK_REAR_RADIUS_RATIO)) < 0.31,
    "hitch fallback behind the rear axle")

-- Car with a front engine bay and blow-out: battery and air filter in opposite corners, grille points.
local carSize = {width = 1.9, height = 1.6, length = 4.6, widthOffset = 0, heightOffset = 0, lengthOffset = 0}
local car = vehicle("light", carSize, {wheel(-0.8, 0.33, 1.4, 0.33), wheel(0.8, 0.33, 1.4, 0.33),
    wheel(-0.8, 0.33, -1.3, 0.33), wheel(0.8, 0.33, -1.3, 0.33)}, true)
do
    -- Room diagnostics reuse native geometry without triggering service collision queries.
    local probes = 0
    CollisionFlag = {VEHICLE = 1}
    getParent = function() return 0 end
    localDirectionToWorld = function(_, x, y, z) return x, y, z end
    raycastAll = function() probes = probes + 1 end
    hints.engine = {0.15, 0.65, 1.2}
    local engine = assert(S.getEngineOffset(car))
    assert(engine[1] == 0.15 and engine[2] == 0.65 and engine[3] == 1.2, "native engine mesh retained")
    hints.engine = nil
    assert(S.getEngineOffset(car) == engine and probes == 0, "engine point cached without service raycasts")
    assert(S.getDrainOffset(car, "motorOil") ~= nil and probes > 0, "first service lookup still probes the body")
    local serviceProbes = probes
    S.getDrainOffset(car, "motorOil")
    assert(probes == serviceProbes and S.getEngineOffset(car) == engine, "service checks and engine point stay cached")
    CollisionFlag, getParent, localDirectionToWorld, raycastAll = nil, nil, nil, nil
    S.resetGeometryCache(car)
    local fallback = assert(S.getEngineOffset(car))
    assert(fallback ~= engine and fallback[1] == 0 and fallback[3] > 0.8, "reset rebuilds the front bay estimate")
    assert(S.getEngineOffset({rootNode = 1, spec_AdvancedDamageSystem = {}}) == nil, "unpowered machines have no engine point")
    assert(S.getEngineOffset(vehicle("light", carSize, {}, false)) == nil, "unresolved engine has no pivot fallback")
end
for _, key in ipairs({"battery", "airFilter", "radiator", "airIntake"}) do
    assert(p(car, key).source == "inferred", key .. " inferred on a light vehicle")
end
assert(p(car, "battery").marker[1] * p(car, "airFilter").marker[1] < 0, "battery and air filter in opposite corners")
assert(p(car, "radiator").marker[3] > p(car, "airFilter").marker[3], "grille at the front of the bay")
assert(p(car, "airIntake").marker[2] > p(car, "radiator").marker[2], "intake above the radiator")
apart(car, "car")
hints.battery = {0.6, 0.8, 1.0}
S.resetGeometryCache(car)
assert(p(car, "battery").marker[1] > 0 and p(car, "airFilter").marker[1] < 0, "battery hint flips both sides")
hints.battery = nil

-- Ape-like tricycle: rear engine bay, grille at the body's rear end.
local apeSize = {width = 1.3, height = 1.7, length = 3.0, widthOffset = 0, heightOffset = 0, lengthOffset = 0}
local ape = vehicle("light", apeSize, {wheel(0, 0.25, 1.0, 0.25), wheel(-0.55, 0.25, -0.8, 0.25), wheel(0.55, 0.25, -0.8, 0.25)}, true)
local apeEngine = assert(S.getEngineOffset(ape))
assert(apeEngine[1] == 0 and apeEngine[3] < 0, "tricycle engine sits in the middle of the rear bay")
for _, key in ipairs({"battery", "airFilter", "radiator", "airIntake"}) do
    assert(p(ape, key).source == "inferred", key .. " inferred on a tricycle")
    assert(p(ape, key).marker[3] < 0.2, key .. " in the rear bay")
end
assert(p(ape, "radiator").marker[3] < -1.2, "tricycle grille at the rear")
apart(ape, "tricycle")
print("ADS road inspection points: truck, car and tricycle passed")

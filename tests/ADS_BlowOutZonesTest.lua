-- Compressor blow-out zones: radiator and air intake spheres around the manual-inspection
-- points, the radiator also around the reversible fan's dust outlets; tolerant radii,
-- applicability, nearest-zone hit test and cache reset.
-- Run: python tests/run_tests.py ADS_BlowOutZonesTest.lua
g_currentModDirectory, g_currentModName, g_time = "", "ADS_TEST", 0
dofile("scripts/ADS_Config.lua")
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
AdvancedDamageSystem = {hasStoreCategory = function() return false end, getVehicleCapabilities = function() return {} end}
local catalog, placements, fanCalls = {}, {}, 0
ADS_VehicleProfile = {
    getCatalogValue = function(_, path) return catalog[path] end,
    getFluidCapacityFamily = function() return "other" end,
    getRadiatorFanDustEmitters = function() fanCalls = fanCalls + 1; return {}, "test", placements end
}
ADS_Consumables = {isConsumableApplicable = function() return true end}
localToLocal = function(_, _, x, y, z) return x, y, z end
-- A fan placement's node 7 sits 10 m along x in the world; the root is at the origin.
localToWorld = function(node, x, y, z) if node == 7 then return x + 10, y, z end; return x, y, z end
dofile("scripts/core/ADS_ServicePoints.lua")
local S = ADS_ServicePoints
local Z = ADS_Config.SERVICE_POINTS.BLOW_OUT_ZONES

local function newVehicle(width, requiresBlowOut)
    return {rootNode = 1, size = {width = width, height = 3, length = 5, widthOffset = 0, heightOffset = 0, lengthOffset = 0},
        getIsADSExcluded = function() return false end,
        spec_AdvancedDamageSystem = {consumables = {}, adsVehicleCapabilities = {requiresBlowOut = requiresBlowOut}}}
end
local function near(a, b) return math.abs(a - b) <= 1e-6 end

-- No blow-out: no zones at all, nothing is hit.
local plain = newVehicle(2.4, false)
local zones = S.getBlowOutZones(plain)
assert(zones ~= nil and zones.radiator == nil and zones.airIntake == nil, "machines without blow-out have no zones")
assert(S.getBlowOutZoneAt(plain, 0, 0, 0) == nil)
assert(S.getBlowOutZones({rootNode = 1, spec_AdvancedDamageSystem = {}}) == nil, "a vehicle not ready has none")

-- Radii follow the body width, clamped, plus the tolerance.
catalog["servicePoints.radiatorMarker"] = {0, 1.0, 2.4}
catalog["servicePoints.airIntakeMarker"] = {-0.4, 2.0, 1.6}
placements[1] = {node = 7, offset = {0, 1.2, 2.6}}
placements[2] = {offset = {0, 0, 0}} -- no node: ignored
local tractor = newVehicle(2.4, true)
zones = S.getBlowOutZones(tractor)
assert(#zones.radiator == 2 and zones.radiator[1].source == "point" and zones.radiator[2].source == "fan",
    "the radiator zone covers the point and the fan outlet")
assert(#zones.airIntake == 1, "the air intake zone is the point only")
local radiatorRadius = math.max(Z.radiator.MIN, math.min(2.4 * Z.radiator.WIDTH_RATIO, Z.radiator.MAX)) + Z.TOLERANCE
local intakeRadius = math.max(Z.airIntake.MIN, math.min(2.4 * Z.airIntake.WIDTH_RATIO, Z.airIntake.MAX)) + Z.TOLERANCE
assert(near(zones.radiator[1].radius, radiatorRadius) and near(zones.airIntake[1].radius, intakeRadius))
assert(zones.radiator[1].radius > Z.radiator.MIN and zones.airIntake[1].radius > Z.airIntake.MIN, "zones are tolerant")
local huge = newVehicle(20, true)
assert(near(S.getBlowOutZones(huge).radiator[1].radius, Z.radiator.MAX + Z.TOLERANCE), "radius is capped")

-- Hit test: inside each sphere, just outside, and the fan outlet's own frame.
local key, distance = S.getBlowOutZoneAt(tractor, 0, 1.0, 2.4 + radiatorRadius - 0.01)
assert(key == "radiator" and near(distance, radiatorRadius - 0.01))
assert(S.getBlowOutZoneAt(tractor, 0, 1.0, 2.4 + radiatorRadius + 0.3) == nil, "outside the tolerance nothing is hit")
assert(S.getBlowOutZoneAt(tractor, 10, 1.2, 2.6) == "radiator", "the fan outlet sphere follows its node")
assert(S.getBlowOutZoneAt(tractor, -0.4, 2.0, 1.6) == "airIntake")
-- Overlap: the zone whose centre is relatively nearer wins.
assert(S.getBlowOutZoneAt(tractor, -0.35, 1.9, 1.65) == "airIntake")
assert(S.getBlowOutZoneAt(tractor, 0, 1.05, 2.35) == "radiator")
assert(S.getBlowOutZoneAt(tractor, nil, nil, nil) == nil)

-- Sides for the "aim at" message: radiator and intake are both at the front here.
assert(#zones.sides == 1 and zones.sides[1] == "front", "the zones' side of the body, without repeats")
catalog["servicePoints.airIntakeMarker"] = {0.2, 2.6, 0.3}
catalog["servicePoints.radiatorMarker"] = {0, 1.0, -2.3}
local loader = newVehicle(2.4, true)
local loaderSides = S.getBlowOutZones(loader).sides
assert(loaderSides[1] == "rear" and loaderSides[2] == "top", "rear radiator, intake on top")
catalog["servicePoints.radiatorMarker"] = {1.1, 1.0, 0.2}
local telehandler = newVehicle(2.4, true)
assert(S.getBlowOutZones(telehandler).sides[1] == "left", "side grille on the +x side reads left")
catalog["servicePoints.radiatorMarker"] = {0, 1.0, 2.4}
catalog["servicePoints.airIntakeMarker"] = {-0.4, 2.0, 1.6}

-- Cached per vehicle; the debug reset rebuilds.
local calls = fanCalls
S.getBlowOutZones(tractor); S.getBlowOutZoneAt(tractor, 0, 1, 2.4)
assert(fanCalls == calls, "zones are built once")
S.resetGeometryCache(tractor)
S.getBlowOutZones(tractor)
assert(fanCalls == calls + 1, "reset rebuilds the zones")
print("ADS blow-out zones: applicability, tolerant radii, fan outlets, hit test and cache passed")

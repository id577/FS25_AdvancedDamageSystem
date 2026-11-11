-- Compressor blow gun and the radiator / air intake zones: the server accepts a remote
-- carrier's target only near a zone, and the zone distance helper.
-- Run: python tests/run_tests.py ADS_AirBlowerZoneTest.lua
g_currentModName, g_currentModDirectory = "ADS", "/mod/"
dofile("scripts/ADS_Config.lua")
ADS_Config.DEBUG = false
local key = "spec_ADS.adsHandTools"
local capabilities = {requiresBlowOut = true}
AdvancedDamageSystem = {getVehicleCapability = function(_, name) return capabilities[name] == true end,
    hasStoreCategory = function() return false end, getVehicleCapabilities = function() return {} end}
local zoneDistance = 0
ADS_ServicePoints = {getBlowOutZoneDistance = function(_, x) assert(x ~= nil); return zoneDistance end}
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
dofile("scripts/events/ADS_HandToolSyncEvent.lua")
dofile("scripts/items/ADS_HandTools.lua")
local M = adsHandTools
getWorldTranslation = function() return 0, 0, 0 end
local player = {rootNode = 1}
local connection = {getIsServer = function() return false end}
g_currentMission = {connectionsToPlayer = {[connection] = player}}
local tool = {isServer = true, [key] = {toolKind = "airBlower"},
    getCarryingPlayer = function() return player end}
local vehicle = {spec_AdvancedDamageSystem = {radiatorClogging = 0.5, airIntakeClogging = 0.2}}

local limit = ADS_Config.HAND_TOOLS.RAYCAST_DISTANCE + ADS_Config.SERVICE_POINTS.BLOW_OUT_ZONES.SERVER_TOLERANCE
zoneDistance = limit - 0.1
assert(M.setAirBlowerTargetServer(tool, vehicle, connection) and tool[key].serverTargetVehicle == vehicle,
    "a carrier near a zone may blow it out")
zoneDistance = limit + 0.1
assert(not M.setAirBlowerTargetServer(tool, vehicle, connection) and tool[key].serverTargetVehicle == nil,
    "a carrier far from every zone is refused")
zoneDistance = nil
assert(not M.setAirBlowerTargetServer(tool, vehicle, connection), "a vehicle without zones is refused")

-- The zone distance helper itself (real ADS_ServicePoints).
ADS_ServicePoints = nil
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
ADS_VehicleProfile = {getCatalogValue = function(_, path)
        if path == "servicePoints.radiatorMarker" then return {0, 1, 2} end
        if path == "servicePoints.airIntakeMarker" then return {0, 2, 1} end
    end,
    getFluidCapacityFamily = function() return "other" end,
    getRadiatorFanDustEmitters = function() return {}, "test", {} end}
ADS_Consumables = {isConsumableApplicable = function() return true end}
localToLocal = function(_, _, x, y, z) return x, y, z end
localToWorld = function(_, x, y, z) return x, y, z end
dofile("scripts/core/ADS_ServicePoints.lua")
local truck = {rootNode = 1, size = {width = 2.4, height = 3, length = 5},
    getIsADSExcluded = function() return false end,
    spec_AdvancedDamageSystem = {consumables = {}, adsVehicleCapabilities = {requiresBlowOut = true}}}
local radius = ADS_ServicePoints.getBlowOutZones(truck).radiator[1].radius
assert(ADS_ServicePoints.getBlowOutZoneDistance(truck, 0, 1, 2) == 0, "inside a zone the distance is zero")
assert(math.abs(ADS_ServicePoints.getBlowOutZoneDistance(truck, 0, 1, 2 + radius + 1) - 1) < 1e-6,
    "outside, the distance to the nearest zone surface")
truck.spec_AdvancedDamageSystem.adsVehicleCapabilities.requiresBlowOut = false
ADS_ServicePoints.resetGeometryCache(truck)
assert(ADS_ServicePoints.getBlowOutZoneDistance(truck, 0, 1, 2) == nil, "no blow-out, no zone")
print("ADS_AirBlowerZoneTest: PASS")

-- Real service-point selection for the ratchet, filter pliers and loose filter.
g_currentModDirectory, g_currentModName, g_time, g_screenAspectRatio = "", "ADS_TEST", 0, 16 / 9
local function no() return false end
local function owner() return 1 end

AdvancedDamageSystem = {
    STATUS = {READY = 1, INSPECTION = 2, MAINTENANCE = 3, REPAIR = 4, BROKEN = 5},
    WORKSHOP = {DEALER = 1}
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/core/ADS_Mowers.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
dofile("scripts/items/ADS_Canisters.lua")
dofile("scripts/core/ADS_FieldFilters.lua")
dofile("gui/hud/ADS_ServicePointHud.lua")

local hud, points, consumables = ADS_ServicePointHud, ADS_ServicePoints, ADS_Consumables
ADS_Workshop = {hasServicePartner = no}
ADS_PlayerWorkshop = {hasActiveWork = no}
ADS_VehicleProfile = {getCatalogValue = function() end, getObjectCatalogValue = function() end}

local tractor = {rootNode = 1, spec_AdvancedDamageSystem = {consumables = {}}, getOwnerFarmId = owner,
    getIsMotorStarted = function(self) return self.running == true end}
local function mower(root, profile)
    local vehicle = {
        rootNode = root, size = {width = 4, length = 3, height = 2}, getOwnerFarmId = owner,
        spec_AdvancedDamageSystemImplement = {implementCapabilities = {mower = profile}},
        i3dMappings = {
            adsGearOilDrain = {nodeId = root * 10 + 1},
            adsHydraulicOilDrain = {nodeId = root * 10 + 2},
            adsHydraulicOilFilterBody = {nodeId = root * 10 + 3}
        },
        getAttacherVehicle = function() return tractor end,
        getRootVehicle = function() return tractor end,
        getLastSpeed = function() return 0 end
    }
    consumables.initializeImplementState(vehicle)
    return vehicle
end
local hydraulic = mower(2, {gearOilLiters = 8, hydraulicOilLiters = 22,
    hasOwnHydraulicDrive = true, hasHydraulicFilter = true})
local plain = mower(3, {gearOilLiters = 3})

local player = {
    rootNode = "player", farmId = 1, isControlled = true,
    getHeldHandTool = function(self) return self.held end,
    getIsHoldingHandTool = function(self) return self.held ~= nil end,
    getLookRay = function() return 0, 1, 1, 0, 0, -1 end,
    getAreHandsHoldingObject = no, getIsInVehicle = no
}
local nodes = {[1] = tractor, [2] = hydraulic, [3] = plain}
g_localPlayer = player
g_currentMission = {getNodeObject = function(_, node) return nodes[node] end}
g_cameraManager = {getActiveCamera = function() return "camera" end}
g_gui = {getIsGuiVisible = no}
CollisionFlag = {STATIC_OBJECT = 1, BUILDING = 2, TERRAIN = 4, TREE = 8, VEHICLE = 16}
raycastAll = function() end
local aimedVehicle, aimedX
RaycastUtil = {raycastClosest = function() return aimedVehicle and aimedVehicle.rootNode end}
getWorldTranslation = function() return aimedX, 0, 1 end
getNearClip = function() return 0.1 end
localToWorld = function(node, x, y, z)
    return node > 10 and x + node % 10 - 2 or x, y, z
end
worldToLocal = function(node, x, y, z)
    return x, y, node == "camera" and -1 or z
end
project = function(x) return 0.5 + (x - aimedX) * 0.15, 0.5, 0.5 end

local ratchet = {typeName = "ADS_TEST.adsRatchet"}
local hand = ADS_Canisters.HAND_TOOL_SPEC_NAME
local pliers = {typeName = "ADS_TEST.adsFilterPliers", [hand] = {}}
local filter = {[hand] = {filterGripNode = 1, vehicle = {}}}
local filterKey = "hydraulicOilFilter"
local filterState = {componentId = filterKey, vehicleModel = "mower", tier = "OEM"}
ADS_SparePartsBox = {isLooseFilter = function() return true end, isReserved = no,
    getState = function() return filterState end, getVehicleModelKey = function() return "mower" end}

local function aim(target, x, tool, viaNearby)
    aimedVehicle, aimedX, player.held = not viaNearby and target or nil, x, tool
    g_currentMission.vehicleSystem = {vehicles = {tractor, target}}
    g_time = g_time + ADS_Config.SERVICE_POINTS.NEARBY_LOOK_INTERVAL_MS
    hud.update(player, tool, true)
    return hud.getFocus()
end

local function expect(target, x, tool, label, expectedBlock, viaNearby)
    local focus, block, action = aim(target, x, tool, viaNearby)
    assert(focus == target and action == label and block == expectedBlock,
        string.format("expected mower point %s, got %s (%s)", label, tostring(action), tostring(block)))
end

expect(hydraulic, -1, ratchet, "ads_service_point_drain_gear_oil")
expect(hydraulic, 0, ratchet, "ads_service_point_drain_hydraulic_oil")
assert(aim(plain, 0, ratchet) == nil, "a mower without a reservoir has no hydraulic plug")
expect(plain, -1, ratchet, "ads_service_point_drain_gear_oil")

expect(hydraulic, 1, pliers, "ads_field_filter_remove")
expect(hydraulic, 1, filter, "ads_field_filter_install", "ads_field_filter_remove_first")
tractor.running = true
expect(hydraulic, -1, ratchet, "ads_service_point_drain_gear_oil", "ads_service_point_park_and_stop")
expect(hydraulic, 1, pliers, "ads_field_filter_remove", "ads_service_point_park_and_stop")
consumables.getConsumableState(hydraulic, filterKey).installed = false
expect(hydraulic, 1, filter, "ads_field_filter_install", "ads_service_point_park_and_stop")
tractor.running = false
expect(hydraulic, 1, pliers, "ads_field_filter_remove", "ads_ws_additional_not_installed")
expect(hydraulic, 1, filter, "ads_field_filter_install", nil, true)
assert(aim(plain, 1, pliers) == nil and aim(plain, 1, filter) == nil,
    "without independent hydraulics, the mower has no filter seat")
assert(points.getFilterInteractionOffset(tractor, filterKey) == nil)

print("ADS_MowerServiceHudTest passed")

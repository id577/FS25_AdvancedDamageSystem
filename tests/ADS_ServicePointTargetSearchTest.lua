-- Nearby HUD searches on a ray miss. Count bounds queries independently
-- from the camera transforms used for projection and the final focus check.
g_currentModDirectory, g_currentModName, g_time, g_screenAspectRatio = "", "ADS_TEST", 0, 16/9
local function noop() end
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
dofile("scripts/items/ADS_VehicleToolBox.lua")
ADS_Workshop = {SITE_TYPE_MODULE = "siteType", SERVICE_PARTNERS_MODULE = "servicePartners",
    invalidateContexts = noop}
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
dofile("scripts/core/workshop/ADS_Evacuation.lua")
dofile("gui/hud/ADS_ServicePointHud.lua")

local hud, config = ADS_ServicePointHud, ADS_Config.SERVICE_POINTS
local held, direct
local player = {rootNode = "player", farmId = 1, isControlled = true,
    getHeldHandTool = function() return held end,
    getAreHandsHoldingObject = function() return false end,
    getIsInVehicle = function() return false end,
    getLookRay = function() return 0, 1, 1, 0, 0, -1 end}
local fleet = {}
for i = 1, 300 do fleet[i] = {rootNode = i, uniqueId = tostring(i), size = {}} end
local tractor, other = fleet[150], fleet[300]
for _, v in ipairs({tractor, other}) do
    v.spec_AdvancedDamageSystem = {serverUniqueId = "server" .. v.uniqueId}
    v.spec_motorized = {}
    v.getIsADSExcluded = function(self) return self.excluded == true end
    v.getOwnerFarmId = function() return 1 end
end
g_localPlayer = player
g_currentMission = {vehicleSystem = {vehicles = fleet}, getFarmId = function() return player.farmId end,
    getNodeObject = function(_, node) return fleet[node] end}
g_cameraManager = {getActiveCamera = function() return "camera" end}
g_gui = {getIsGuiVisible = function() return false end}
g_i18n = {getText = function(_, key)
    return key == "ads_vehicle_toolbox_store" and "Store %d/%d" or key
end}
CollisionFlag = {STATIC_OBJECT = 1, BUILDING = 2, TERRAIN = 4, TREE = 8, VEHICLE = 16}
RaycastUtil = {raycastClosest = function() return direct end}
raycastAll = noop
getWorldTranslation = function() return 0, 1, 1 end
getNearClip = function() return 0.1 end
localToWorld = function(node, x, y, z) return x, y, z end
worldToLocal = function(node, x, y, z)
    if node == "camera" then return x, y, -1 end
    return x, y, z
end
project = function() return 0.5, 0.5, 0.5 end
ADS_VehicleProfile = {getCatalogValue = noop}
ADS_Consumables = {}
ADS_ToolCase = {getAimedCase = noop, getMarker = noop, isCase = function() return false end}

local distance, checks = ADS_Utils.getDistanceToVehicleBounds, {}
ADS_Utils.getDistanceToVehicleBounds = function(v, ...)
    checks[v] = (checks[v] or 0) + 1
    return distance(v, ...)
end
local function advance()
    g_time, checks = g_time + config.NEARBY_LOOK_INTERVAL_MS, {}
end
local function onlyChecked(expected)
    assert(checks[expected] ~= nil, "the eligible target still needs a distance check")
    for candidate in pairs(checks) do
        assert(candidate == expected, "unexpected bounds check on " .. candidate.uniqueId)
    end
end

-- The tool box can become unavailable between two scans.
local canister = {getOwnerFarmId = tractor.getOwnerFarmId}
local proxy = {getCanisterVehicle = function() return canister end}
held = proxy
ADS_Canisters = {isCanisterHandTool = function(tool) return tool == proxy end}
ADS_VehicleToolBox.getItemKind = function() return "canister" end
ADS_VehicleToolBox.getUsedCount = function(v) return v == tractor and 0 or 1, 4 end
other.excluded = true
advance()
hud.updateCase(player)
assert(hud.getCaseChoice(player) == "Store 1/4")
onlyChecked(tractor)
tractor.excluded, other.excluded = true, false
advance()
hud.updateCase(player)
assert(hud.getCaseChoice(player) == "Store 2/4", "a newly eligible machine can be selected")
ADS_UsedVehicles = {isVehicleForSale = function(v) return v == other end}
advance()
hud.updateCase(player)
assert(hud.getCaseChoice(player) == nil, "listing the vehicle removes access to its box")
ADS_UsedVehicles = nil
tractor.excluded, held = false, nil

-- A remote client has different local and server keys for the same vehicle.
local state = ADS_WorkshopState
local function syncOrder(target, data)
    assert(state.applySync("evacuation", "vehicle", target.spec_AdvancedDamageSystem.serverUniqueId,
        state.getModule("evacuation").version, assert(state.serializeData(data))))
end
syncOrder(other, {farmId = 1, dueHours = 10})
advance()
assert(hud.getCancelEvacuationTarget(player, "camera") == other)
onlyChecked(other)
player.farmId = 2
assert(hud.getCancelEvacuationTarget(player, "camera") == nil, "a different farm cannot cancel the order")
player.farmId = 1
syncOrder(other, {})
assert(hud.getCancelEvacuationTarget(player, "camera") == nil, "the cancelled order cannot stay selected")

-- A held hose can only go back to its own vehicle, even through a gap.
local spec = {vehicle = tractor, key = "motorOil"}
local hose = {}
held = hose
ADS_DrainHose = {
    getSpec = function(tool) if tool == hose then return spec end end,
    hasHoses = function(v) return v == spec.vehicle end,
    getOffset = function() return {0, 1, 0} end,
    getReturnBlockKey = noop
}
ADS_ServicePoints.canAccess = function() return true end
advance()
hud.update(player, held, true)
assert(hud.getFocus() == tractor)
onlyChecked(tractor)
spec.vehicle, direct = other, tractor.rootNode
advance()
hud.update(player, held, true)
assert(hud.getFocus() == other, "a body hit on the wrong vehicle must not override hose ownership")
held, direct, other.excluded = nil, nil, true
advance()
hud.update(player, nil, true)
assert(hud.isInspectionTarget(tractor), "putting the hose away restores regular bare-hand targeting")

print("ADS_ServicePointTargetSearchTest passed")

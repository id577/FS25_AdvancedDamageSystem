-- Grease gun on lubrication points: the HUD shows the nearby machine's points
-- with the gun in hand, names the aimed point and passes reachable targets to
-- the gun. Point geometry and server reach are owned by ADS_ServicePoints.
-- Run: python tests/run_tests.py ADS_GreaseGunPointsTest.lua
g_currentModDirectory, g_currentModName, g_time, g_screenAspectRatio = "", "ADS_TEST", 0, 16/9
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
Class = function(class) return {__index = class} end
MessageDialog = {}
dofile("gui/elements/ADS_ConsumableTooltip.lua")
dofile("gui/dialogs/ADS_InspectionDialog.lua")
dofile("scripts/core/ADS_ServicePoints.lua")

local SP = ADS_ServicePoints
local capabilities = {requiresLubrication = true}
AdvancedDamageSystem = {
    STATUS = {READY = "ready"},
    getVehicleCapability = function(_, name) return capabilities[name] == true end,
    hasStoreCategory = function() return false end,
    getVehicleCapabilities = function() return {} end
}
localToWorld = function(_, x, y, z) return x, y, z end

-- ADS_ServicePoints: gate and reach on top of the manual-inspection points.
local geometry = {
    chassisLubrication = {0, 0.8, 1.0},
    hitchLubrication = {0.6, 0.8, 1.0},
    loaderLubrication = {-0.6, 0.8, 1.0}
}
local realInspectionOffset = SP.getInspectionPointOffset
SP.getInspectionPointOffset = function(_, key)
    local marker = geometry[key]
    if marker ~= nil then return marker, marker end
end
local vehicle = {rootNode = 1, spec_AdvancedDamageSystem = {consumables = {}, adsVehicleCapabilities = {}},
    size = {height = 2, length = 4}, propertyState = 1,
    getIsADSExcluded = function() return false end, getOwnerFarmId = function() return 1 end,
    getCurrentStatus = function() return "ready" end}
assert(SP.isLubricationPointKey("hitchLubrication") and not SP.isLubricationPointKey("motorOil"))
assert(SP.getLubricationPointOffset(vehicle, "chassisLubrication") == geometry.chassisLubrication)
assert(SP.getLubricationPointOffset(vehicle, "motorOil") == nil, "fluids are not grease points")
assert(SP.getLubricationPointOffset(vehicle, "workUnitLubrication") == nil, "inapplicable points stay hidden")
capabilities.requiresLubrication = false
assert(SP.getLubricationPointOffset(vehicle, "chassisLubrication") == nil, "machines without greasing show none")
capabilities.requiresLubrication = true
local excluded = setmetatable({getIsADSExcluded = function() return true end}, {__index = vehicle})
assert(SP.getLubricationPointOffset(excluded, "chassisLubrication") == nil, "excluded vehicles show none")
local use = ADS_Config.SERVICE_POINTS.USE_DISTANCE
assert(SP.isLubricationPointWithinReach(vehicle, "chassisLubrication", 0, 0.8, 1 + use - 0.01, 0))
assert(not SP.isLubricationPointWithinReach(vehicle, "chassisLubrication", 0, 0.8, 1 + use + 0.5, 0),
    "reach is measured from the point, not from the vehicle")
assert(SP.isLubricationPointWithinReach(vehicle, "chassisLubrication", 0, 0.8, 1 + use + 0.5, 1.0),
    "the server tolerance extends the reach")
assert(not SP.isLubricationPointWithinReach(vehicle, "motorOil", 0, 0.8, 1, 1.0))
assert(not SP.isLubricationPointWithinReach(vehicle, "chassisLubrication", nil, nil, nil, 1.0))
SP.getInspectionPointOffset = realInspectionOffset
SP.getLubricationPointOffset = function(_, key)
    local marker = geometry[key]
    if marker ~= nil then return marker, marker end
end

-- HUD in grease mode.
local gun = {typeName = "ADS_TEST.adsGreaseGun"}
local tier, full = "ORIGINAL", {}
adsHandTools = {
    isGreaseGun = function(tool) return tool == gun end,
    getGunGrease = function() return 100, 400, tier end,
    getGreaseReloadPoint = function() end
}
local names = {chassisLubrication = "front_axle", hitchLubrication = "hitch", loaderLubrication = "loader"}
ADS_Consumables = {
    isConsumableApplicable = function() return true end,
    getConsumableNameKey = function(_, _, key) return key end,
    canAcceptGrease = function(_, keys, greaseType)
        assert(#keys == 1 and greaseType == tier)
        return not full[keys[1]]
    end,
    getLubricationPointsName = function(keys) return names[keys[1]] end,
    isConsumableInstalled = function() return true end
}
ADS_VehicleProfile = {getCatalogValue = function() return nil end}
ADS_Workshop = {hasServicePartner = function() return false end}
ADS_PlayerWorkshop = {isLocalWorking = function() return false end}
ADS_Audio = {play2D = function() end}
ADS_Hud = {hideNotification = function() end, showNotification = function() end}
local texts = {ads_grease_gun_point_full = "%s: full"}
g_i18n = {getText = function(_, key) return texts[key] or key end}
g_gui = {getIsGuiVisible = function() return false end}
g_cameraManager = {getActiveCamera = function() return 3 end}
CollisionFlag = {STATIC_OBJECT = 1, BUILDING = 2, TERRAIN = 4, TREE = 8, VEHICLE = 16}
RaycastUtil = {raycastClosest = function() return 1 end}
local player = {rootNode = 2, farmId = 1, isOwner = true, isControlled = true,
    getHeldHandTool = function() return gun end, getIsHoldingHandTool = function() return true end,
    getAreHandsHoldingObject = function() return false end, getIsInVehicle = function() return false end,
    getLookRay = function() return 0, 1.6, 2.5, 0, 0, -1 end}
g_localPlayer = player
g_currentMission = {getNodeObject = function() return vehicle end, vehicleSystem = {vehicles = {}},
    accessHandler = {canPlayerAccess = function() return true end}}
getWorldTranslation = function(node) if node == 2 then return 0, 0.8, 2.5 end; return 0, 1.6, 2.5 end
worldToLocal = function() return 0, 0, -1 end
getNearClip = function() return 0.1 end
-- The crosshair sits at screen x = 0.5 + aimX; a point projects by its own x.
local aimX = 0
project = function(x) return 0.5 + x * 0.2 - aimX, 0.5 end
raycastAll = function() end
local labels, renderedIcons = {}, {}
Overlay = {new = function(path)
    return {setUVs = function() end, setDimension = function() end, setPosition = function() end,
        setRotation = function() end, setColor = function() end, delete = function() end,
        render = function() renderedIcons[path] = true end}
end}
GuiUtils = {getUVs = function(value) return value end}
RenderText = {ALIGN_CENTER = 1, ALIGN_LEFT = 0}
getTextWidth = function() return 0.1 end
local textColor
setTextAlignment, setTextBold = function() end, function() end
setTextColor = function(r, g, b) textColor = {r, g, b} end
renderText = function(_, y, size, text) labels[#labels + 1] = {text = text, color = textColor, y = y, size = size} end
dofile("gui/hud/ADS_ServicePointHud.lua")
local H = ADS_ServicePointHud

local function tick()
    g_time = g_time + 100
    H.update(player, gun, true)
end
tick()
local target, blockKey, label = H.getFocus()
assert(target == vehicle and blockKey == nil and label == "ads_hint_lubricate_front_axle",
    "the aimed lubrication point is named by its grease action")
local greaseVehicle, greaseKey = H.getGreaseTarget(gun)
assert(greaseVehicle == vehicle and greaseKey == "chassisLubrication", "the gun receives the aimed point")
assert(H.getGreaseTarget({}) == nil, "another tool has no grease target")

aimX = 0.6 * 0.2
tick()
greaseVehicle, greaseKey = H.getGreaseTarget(gun)
assert(greaseKey == "hitchLubrication", "aiming selects the point, not the side of the vehicle")

full.hitchLubrication = true
g_time = g_time + ADS_Config.SERVICE_POINTS.OCCLUSION_INTERVAL_MS
tick()
target, blockKey = H.getFocus()
assert(blockKey == "ads_grease_gun_point_full", "a point full of the gun's grease is marked")
labels = {}
H.draw()
local action, fullLine
for _, item in ipairs(labels) do
    if item.text == "ads_hint_lubricate_hitch" then action = item end
    if item.text == "ads_lubrication_point_hitch: full" then
        assert(fullLine == nil, "the full text is drawn once"); fullLine = item
    end
end
assert(action ~= nil and fullLine ~= nil, "the full caption names the point")
assert(fullLine.y < action.y and fullLine.size < action.size, "smaller line below the action")
assert(fullLine.color[1] == 1 and fullLine.color[2] == 0.5 and fullLine.color[3] == 0, "full text is orange")
full.hitchLubrication = nil

-- Starting the action through the HUD never greases: the gun's own held action does.
H.startAction(player)
assert(H.getGreaseTarget(gun) == vehicle)

-- Out of reach: the point stays visible but cannot be aimed for greasing.
getWorldTranslation = function(node) if node == 2 then return 0, 0.8, 1 + use + 0.4 end; return 0, 1.6, 2.5 end
aimX = 0
tick()
assert(H.getGreaseTarget(gun) == nil, "points beyond hand reach are not targets")

-- Putting the gun away leaves grease mode.
H.update(player, nil, true)
assert(H.getGreaseTarget(gun) == nil)
-- Tillage implements are targetable directly and through empty space near a marker.
vehicle.spec_AdvancedDamageSystem = nil
vehicle.spec_AdvancedDamageSystemImplement = {}
geometry = {
    implementJointLubrication = {0, 0.8, 1},
    implementBearingLubrication = {0.6, 0.8, 1}
}
names.implementJointLubrication = "implement_joints"
names.implementBearingLubrication = "implement_bearings"
getWorldTranslation = function(node) if node == 2 then return 0, 0.8, 2.5 end; return 0, 1.6, 2.5 end
tick()
greaseVehicle, greaseKey = H.getGreaseTarget(gun)
assert(greaseVehicle == vehicle and greaseKey == "implementJointLubrication")
assert(select(3, H.getFocus()) == "ads_hint_lubricate_implement_joints")
H.clear()
g_currentMission.vehicleSystem.vehicles = {vehicle}
RaycastUtil.raycastClosest = function() return nil end
aimX = 0.6 * 0.2
tick()
greaseVehicle, greaseKey = H.getGreaseTarget(gun)
assert(greaseVehicle == vehicle and greaseKey == "implementBearingLubrication")
assert(select(3, H.getFocus()) == "ads_hint_lubricate_implement_bearings")

-- Look at one end of a long implement. The opposite point stays visible
-- beyond the previous per-point cutoff, but it does not become actionable.
local jointIcon = "images/icons/service/consumables/implementJointLubrication.dds"
local bearingIcon = "images/icons/service/consumables/implementBearingLubrication.dds"
local playerZ = 2.5
vehicle.size.length, vehicle.size.lengthOffset = 14, -4
getWorldTranslation = function(node) if node == 2 then return 0, 0.8, playerZ end; return 0, 1.6, playerZ end
worldToLocal = function(node, x, y, z) if node == 1 then return x, y, z end; return 0, 0, -1 end
geometry.implementBearingLubrication[3] = -8
RaycastUtil.raycastClosest = function() return 1 end
aimX = 0
tick()
renderedIcons = {}
H.draw()
assert(renderedIcons[jointIcon] and renderedIcons[bearingIcon], "all framed points on the looked-at implement draw")

-- Aiming toward the distant marker through a gap retains the nearby implement.
RaycastUtil.raycastClosest = function() return nil end
aimX = 0.6 * 0.2
tick()
renderedIcons = {}
H.draw()
assert(renderedIcons[bearingIcon], "a distant marker stays visible while standing near the implement")
assert(H.getGreaseTarget(gun) == nil, "display range never extends the grease gun's reach")

playerZ = 3 + ADS_Config.SERVICE_POINTS.DISPLAY_DISTANCE + 1
tick()
renderedIcons = {}
H.draw()
assert(not renderedIcons[jointIcon] and not renderedIcons[bearingIcon], "looking toward an anchor cannot retain a distant implement")
print("ADS_GreaseGunPointsTest: PASS")

-- Grease gun on lubrication points: the HUD shows the nearby machine's points
-- with the gun in hand, names the aimed point and passes reachable targets to
-- the gun. Point geometry and server reach are owned by ADS_ServicePoints.
-- Run: python tests/run_tests.py ADS_GreaseGunPointsTest.lua
g_currentModDirectory, g_currentModName, g_time, g_screenAspectRatio = "", "ADS_TEST", 0, 16/9
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_ImplementState.lua")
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
    return {setUVs = function() end, setDimension = function(self, w, h) self.h = h end, setPosition = function() end,
        setRotation = function() end, setColor = function() end, delete = function() end,
        render = function(self)
            renderedIcons[path] = true
            if path == "images/textures/ui/servicePointMarker.dds" and self.h <= 11 / 1080 then renderedIcons.dot = true end
        end}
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
assert(fullLine.color[1] == 1 and fullLine.color[2] == 0.46 and fullLine.color[3] == 0.38, "a full grease point uses the coral blocked caption")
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

-- On the same implement the two tools must never pick each other's target.
local oiler = {typeName = "ADS_TEST.adsGreaseGunHand"}
geometry.implementChainLubrication = {-0.6, 0.8, 1}
names.implementChainLubrication = "seed_chain"
adsHandTools.isGreaseGun = function(tool) return tool == gun or tool == oiler end
adsHandTools.isLeverOiler = function(tool) return tool == oiler end
aimX = -0.6 * 0.2
RaycastUtil.raycastClosest = function() return 1 end
H.clear()
tick()
assert(H.getGreaseTarget(gun) == nil, "the cartridge gun has no chain target")
player.getHeldHandTool = function() return oiler end
g_time = g_time + 100
H.update(player, oiler, true)
greaseVehicle, greaseKey = H.getGreaseTarget(oiler)
assert(greaseVehicle == vehicle and greaseKey == "implementChainLubrication")
assert(select(3, H.getFocus()) == "ads_hint_lubricate_seed_chain")
local implement = vehicle.spec_AdvancedDamageSystemImplement
implement.implementCapabilities = {seeding={meterDrive="mechanical"}}
implement.operatingState = {speedRatio=0.5, hasWorkContact=true}
g_time = g_time + 250
H.update(player, oiler, true)
assert(select(3, H.getGreaseTarget(oiler)) == "ads_oiler_stop_drive")
implement.operatingState.speedRatio = 0
g_time = g_time + 250
H.update(player, oiler, true)
assert(select(3, H.getGreaseTarget(oiler)) == nil)
aimX = 0.6 * 0.2
g_time = g_time + 100
H.update(player, oiler, true)
assert(H.getGreaseTarget(oiler) == nil, "the oiler has no bearing target")
renderedIcons = {}
H.draw()
assert(renderedIcons.dot and not renderedIcons["images/icons/service/consumables/oilChain.dds"],
    "a single off-axis chain target folds into a dot")
aimX = -0.6 * 0.2
g_time = g_time + 100
H.update(player, oiler, true)
renderedIcons = {}
H.draw()
assert(renderedIcons["images/icons/service/consumables/oilChain.dds"], tostring(next(renderedIcons)))
assert(not renderedIcons["images/icons/service/consumables/implementBearingLubrication.dds"])
player.getHeldHandTool = function() return gun end
geometry.implementChainLubrication = nil
H.clear()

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
assert(renderedIcons[jointIcon] and renderedIcons.dot and not renderedIcons[bearingIcon],
    "the near joint opens and the rear bearing stays a dot")

-- Aiming toward the distant marker through a gap retains the nearby implement.
RaycastUtil.raycastClosest = function() return nil end
aimX = 0.6 * 0.2
tick()
renderedIcons = {}
H.draw()
assert(renderedIcons.dot and not renderedIcons[bearingIcon], "even under the reticle a distant bearing stays a dot")
assert(H.getGreaseTarget(gun) == nil, "display range never extends the grease gun's reach")

playerZ = 3 + ADS_Config.SERVICE_POINTS.DISPLAY_DISTANCE + 1
tick()
renderedIcons = {}
H.draw()
assert(not next(renderedIcons), "looking toward an anchor cannot retain a distant implement")

-- A body hit on either part of a tractor and loader selects the same group.
AttacherJoints = {JOINTTYPE_ATTACHABLEFRONTLOADER = 9}
vehicle.spec_AdvancedDamageSystem = {}
vehicle.spec_AdvancedDamageSystemImplement = nil
vehicle.size.length, vehicle.size.lengthOffset = 4, nil
local loader = {rootNode = 4, size = {width = 1.4, length = 3, height = 2},
    spec_AdvancedDamageSystemImplement = {implementCapabilities = {isTractorFrontLoader = true}},
    getOwnerFarmId = vehicle.getOwnerFarmId, getName = function() return "MX U410" end}
vehicle.spec_attacherJoints = {attacherJoints = {{jointType = 9}},
    attachedImplements = {{jointDescIndex = 1, object = loader}}}
loader.getAttacherVehicle = function()
    if #vehicle.spec_attacherJoints.attachedImplements > 0 then return vehicle end
end
g_currentMission.vehicleSystem.vehicles = {vehicle, loader}
local objects = {[1] = vehicle, [4] = loader}
g_currentMission.getNodeObject = function(_, node) return objects[node] end
local bodyHit = 1
RaycastUtil.raycastClosest = function() return bodyHit end
getParent = function() return 0 end
localToWorld = function(node, x, y, z) return node == loader.rootNode and x + 1 or x, y, z end
local tractorPoint, loaderPoint = {0, 0.8, 1}, {-0.3, 0.8, 1}
SP.getLubricationPointOffset = function(target, key)
    if target == vehicle and key == "chassisLubrication" then return tractorPoint, tractorPoint end
    if target == loader and key == "implementJointLubrication" then return loaderPoint, loaderPoint end
end
local greaseCheck = ADS_Consumables.canAcceptGrease
ADS_Consumables.canAcceptGrease = function(target, keys, greaseType)
    if keys[1] == "implementJointLubrication" then assert(target == loader, "only the loader's grease level applies") end
    return greaseCheck(target, keys, greaseType)
end
ADS_Consumables.getLubricationPointsName = function(keys, target)
    if target == loader then return "loader" end
    return names[keys[1]]
end

H.clear()
playerZ, aimX = 2.5, 0
-- The tractor's own collision can stand between the camera and the loader point.
raycastAll = function(_, _, _, _, _, _, _, callback, probe) probe[callback](probe, 1) end
tick()
renderedIcons = {}
H.draw()
local chassisIcon = "images/icons/service/consumables/chassisLubrication.dds"
assert(renderedIcons[chassisIcon] and renderedIcons.dot and not renderedIcons[jointIcon],
    "looking at the tractor leaves the loader's off-axis point folded")
assert(H.getGreaseTarget(gun) == vehicle)

aimX = (loaderPoint[1] + 1) * 0.2
full.implementJointLubrication = true
tick()
greaseVehicle, greaseKey, blockKey = H.getGreaseTarget(gun)
assert(greaseVehicle == loader and greaseKey == "implementJointLubrication"
    and blockKey == "ads_grease_gun_point_full", "the grouped marker services the loader and uses its state")
assert(select(3, H.getFocus()) == "ads_hint_lubricate_loader")
labels = {}
H.draw()
local hasLoaderBadge = false
for _, item in ipairs(labels) do
    if item.text == "MX U410" then hasLoaderBadge = true end
end
assert(hasLoaderBadge, "the model name beside the grouped marker comes from the loader")

bodyHit, aimX = 4, 0
tick()
assert(H.getGreaseTarget(gun) == vehicle, "a hit on the attached loader also shows the tractor's grease points")

aimX = (loaderPoint[1] + 1) * 0.2
tick()
assert(H.getGreaseTarget(gun) == loader)
vehicle.spec_attacherJoints.attachedImplements = {}
assert(H.getGreaseTarget(gun) == nil, "detaching invalidates stale focus before the next look check")
bodyHit, raycastAll = 1, function() end
aimX = 0
tick()
renderedIcons = {}
H.draw()
assert(renderedIcons[chassisIcon] and not renderedIcons[jointIcon], "the tractor drops the removed marker")
aimX = (loaderPoint[1] + 1) * 0.2
bodyHit = 4
tick()
assert(H.getGreaseTarget(gun) == loader, "the detached loader still has its own point")
print("ADS_GreaseGunPointsTest: PASS")

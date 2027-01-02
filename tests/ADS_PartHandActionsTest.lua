-- Held parts install only at their projected, reachable service point.
-- Run: python tests/run_tests.py ADS_PartHandActionsTest.lua
 g_currentModName, g_currentModDirectory, g_time, g_screenAspectRatio = "ADS", "", 0, 16/9
dofile("scripts/ADS_Config.lua")
local shown, installed, spawned, held = {}, 0, nil, nil
local partId, slot, reason, reachable, aimed, occluded = "battery", true, nil, true, true, false
local px, markerKey = 0, nil
local vehicle = {rootNode = 1, spec_AdvancedDamageSystem = {}, isServer = true,
    getFullName = function() return "Tractor" end}
local player = {rootNode = 2, isControlled = true,
    getIsInVehicle = function() return false end, getAreHandsHoldingObject = function() return false end,
    getHeldHandTool = function() return held end, getLookRay = function() return 0, 1, 3, 0, 0, -1 end}
g_localPlayer, g_server = player, {}
g_i18n = {getText = function(_, key) return key end}
g_currentMission = {vehicleSystem = {vehicles = {vehicle}}, getNodeObject = function() return vehicle end,
    showBlinkingWarning = function(_, text) shown[#shown + 1] = text end}
dofile("scripts/ADS_Utils.lua")
ADS_Utils.getDistanceToVehicleBounds = function() return 1 end
ADS_ServicePoints = {isDrainTool = function() return false end, canAccess = function(v) return v == vehicle end,
    getInspectionPointOffset = function(_, key)
        markerKey = key
        local offset = {key == "battery" and 0.5 or -0.5, 1, 0}
        return offset, offset
    end,
    getOffsetPosition = function(_, o) return unpack(o) end,
    isDrainWithinReach = function(_, _, x) return reachable and x < 2 end}
ADS_Consumables = {PART_BLOCK_REASONS = {NOT_APPLICABLE = 1},
    getPartBlockTextKey = function(r) return r == 2 and "ads_part_install_wrong_grade" or "block_" .. r end,
    getPartInstallBlockReason = function() return reason end,
    isConsumableInstalled = function() return slot end,
    extractPartState = function() return {health = 0.2, quality = "LIZARD"} end,
    installPart = function() installed = installed + 1; return true end}
ADS_ConsumablePack = {getPartTargetId = function() return partId end,
    getPartState = function() return {targetId = partId, grade = "M", quality = "PREMIUM"} end,
    spawnPartIntoHandsServer = function(_, _, _, state) spawned = state end}
ADS_PlayerWorkshop = {hasActiveWork = function() return false end}
ADS_ServiceMaterial = {consumeCost = function() return 0 end}
ADS_Maintenance = {PROCEDURE_TYPES = {REPLACE_CONSUMABLE = "replace"}, recordManualService = function() end}
ADS_CanisterEvent = {sendFeedback = function() end}
ADS_FieldFilters = {getPointKeys = function() error("parts must not use screw-on filter points") end}
ADS_ToolCase = {getMarker = function() return nil end}
ADS_Hud = {setHandActivity = function() error("part progress belongs on its point") end,
    showHandActionContext = function() error("no native bottom replacement hint") end}
g_gui = {getIsGuiVisible = function() return false end}
g_cameraManager = {getActiveCamera = function() return 3 end}
CollisionFlag = {STATIC_OBJECT = 1, BUILDING = 2, TERRAIN = 4, TREE = 8, VEHICLE = 16}
RaycastUtil = {raycastClosest = function() return 1 end}
getWorldTranslation = function(node) if node == 2 then return px, 1, 1 end; return 0, 1, 3 end
worldToLocal = function() return 0, 0, -1 end
getNearClip = function() return 0.1 end
project = function() return aimed and 0.5 or 0.8, 0.5 end
raycastAll = function(_, _, _, _, _, _, callback, object)
    if occluded then object[callback](object, 99) end
end
local draws, captionBottom, labels, textColor = {}, nil, {}
Overlay = {new = function(path) return {setUVs = function() end, setDimension = function() end,
    setPosition = function(self, _, y) self.y = y end, setColor = function() end, setRotation = function() end,
    render = function() draws[path] = true end,
    delete = function() end} end}
drawFilledRect = function(_, y, _, _, r, g, b)
    if r == 0.012 and g == 0.015 and b == 0.014 then
        captionBottom = captionBottom == nil and y or math.min(captionBottom, y)
    end
end
GuiUtils = {getUVs = function(value) return value end}
RenderText = {ALIGN_LEFT = 0, ALIGN_CENTER = 1}
setTextAlignment, setTextBold = function() end, function() end
setTextColor = function(r, g, b) textColor = {r, g, b} end
getTextWidth = function() return 0.1 end
renderText = function(_, y, size, text) labels[text] = {y = y, size = size, color = textColor} end
dofile("scripts/items/ADS_Canisters.lua")
dofile("gui/hud/ADS_ServicePointHud.lua")
local M, H = ADS_Canisters, ADS_ServicePointHud
local function proxy()
    local item = {delete = function(self) self.isDeleted = true end}
    held = {[M.HAND_TOOL_SPEC_NAME] = {vehicle = item, canPour = false},
        getCarryingPlayer = function() return player end, getIsHeld = function() return true end,
        raiseActive = function() end, delete = function(self) self.isDeleted = true end}
    return held, item
end
local function look()
    g_time = g_time + 250
    H.update(player, held, true)
end
for _, key in ipairs({"battery", "airFilter"}) do
    partId = key
    local tool, item = proxy()
    aimed, reachable, occluded, px, reason, slot = false, true, false, 0, nil, true
    look()
    assert(markerKey == key and M.findInstallTarget(tool) == nil, "body aim does not select replacement")
    M.requestInstall(tool)
    assert(not M.isInstallInProgress(), "clicking the body cannot start work")
    aimed = true; look()
    assert(M.findInstallTarget(tool) == vehicle, "held part selects its own point even with bare-hand markers hidden")
    H.startAction(player)
    assert(M.isInstallInProgress(tool))
    M.updateInstallClient(tool, 3000)
    assert(M.getInstallProgress(tool) == 0.5 and installed == (key == "battery" and 0 or 1))
    draws = {}; H.draw()
    assert(draws["images/textures/ui/servicePointProgress.dds"], "timed replacement renders progress on the point")
    aimed = false
    M.updateInstallClient(tool, 200)
    assert(not M.isInstallInProgress(), "looking off the point cancels even when still beside the machine")
    aimed = true; look(); H.startAction(player)
    H.startAction(player)
    assert(not M.isInstallInProgress(), "second click cancels work")
    look(); H.startAction(player)
    reason = 3; M.updateInstallClient(tool, 200)
    assert(not M.isInstallInProgress() and shown[#shown] == "block_3", "changed safety rule cancels")
    reason = nil; look(); H.startAction(player)
    M.updateInstallClient(tool, 6000)
    assert(item.isDeleted and spawned.health == 0.2, "completed replacement consumes new item and returns old condition")
    H.clear()
end
partId = "battery"
local tool = proxy()
look()
px = 3
assert(not M.installServer(player, tool, vehicle), "server rejects a distant point regardless of body distance")
px, reachable = 0, false
assert(not M.installServer(player, tool, vehicle), "server requires point reach")
reachable, reason = true, 2
assert(not M.installServer(player, tool, vehicle), "server rejects incompatible part")
look()
captionBottom, labels = nil, {}
H.draw()
local action = assert(labels.ads_part_install_action)
local warning = assert(labels.ads_part_install_wrong_grade)
assert(captionBottom ~= nil and warning.y > captionBottom, "the wrong-size warning shares the install plaque")
assert(warning.y < action.y and warning.size < action.size, "the warning is smaller and below the action")
assert(warning.color[1] == 1 and warning.color[2] == 0.46 and warning.color[3] == 0.38, "incompatible parts use the coral blocked caption")
reason, slot, spawned = nil, false, nil
look(); H.startAction(player); M.updateInstallClient(tool, 6000)
assert(installed == 3 and spawned == nil, "empty slot installs without spawning a removed part")
print("ADS held-part points: body rejection, per-part anchors, progress, cancellation, swap and server reach passed")

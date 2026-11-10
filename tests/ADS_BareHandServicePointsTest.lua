-- Bare hands use nil from getHeldHandTool, not the native hands object.
-- Run: python tests/run_tests.py ADS_BareHandServicePointsTest.lua
g_currentModDirectory, g_currentModName, g_time, g_screenAspectRatio = "", "ADS_TEST", 0, 16/9
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
local events = {}
local pressedKeys = {}
Input = {KEY_lalt = 1, KEY_r = 2, KEY_lshift = 3, KEY_g = 4,
    isKeyPressed = function(key) return pressedKeys[key] == true end}
local pointBinding = {axisNames = {"KEY_lalt", "KEY_r"}}
local inspectionBinding = {axisNames = {"KEY_r"}}
InputAction = {ADS_TOGGLE_SERVICE_POINTS = "points", ADS_FIELD_INSPECTION = "inspection",
    ADS_CANISTER_GRIP = "grip", ADS_ITEM_HANDOVER = "handover", ACTIVATE_HANDTOOL = "primary"}
GS_PRIO_NORMAL, GS_PRIO_HIGH = 1, 2
Utils = {
    overwrittenFunction = function(old, fn) return function(self, ...) return fn(self, old, ...) end end,
    appendedFunction = function(old, fn) return function(...) old(...); return fn(...) end end
}
PlayerInputComponent = {INPUT_CONTEXT_NAME = "player", update = function() end,
    registerActionEvents = function() end, registerGlobalPlayerActionEvents = function() end}
HandTool = {registerActionEvents = function() end}
g_inputBinding = {
    getContextName = function() return "player" end,
    beginActionEventsModification = function() end, endActionEventsModification = function() end,
    registerActionEvent = function(_, name, target, callback, up, down, always, active)
        events[name] = {callback = function(v, binding) callback(target, name, v, nil, false, false, nil, binding) end,
            active = active, visible = true,
            up = up, down = down, always = always}
        return true, name
    end,
    setActionEventActive = function(_, id, value) events[id].active = value end,
    setActionEventText = function(_, id, value) events[id].text = value end,
    setActionEventTextVisibility = function(_, id, value) events[id].visible = value end,
    setActionEventTextPriority = function(_, id, value) events[id].priority = value end
}
local hands = {spec_hands = {}}
local player = {rootNode = 2, isOwner = true, isControlled = true, currentHandTool = hands,
    getHeldHandTool = function(self) if self.currentHandTool ~= hands then return self.currentHandTool end end,
    getIsHoldingHandTool = function(self) return self:getHeldHandTool() ~= nil end,
    getAreHandsHoldingObject = function() return false end, getIsInVehicle = function() return false end,
    getLookRay = function() return 0, 1, 3, 0, 0, -1 end}
local inspections = 0
local vehicle = {rootNode = 1, spec_AdvancedDamageSystem = {}, size = {height = 2, length = 4},
    getIsADSExcluded = function() return false end, getCurrentStatus = function() return "ready" end,
    startFieldVisualInspectionProcess = function() inspections = inspections + 1; return false end}
local aimed = false
player.targeter = {getClosestTargetedNodeFromType = function() if aimed then return 1 end end}
g_localPlayer, g_currentMission = player, {getNodeObject = function() return vehicle end,
    vehicleSystem = {vehicles = {}}, accessHandler = {canPlayerAccess = function() return true end}}
ADS_VehicleProfile = {getCatalogValue = function() return nil end}
ADS_PlayerWorkshop = {isLocalWorking = function() return false end}
AdvancedDamageSystem = {STATUS = {READY = "ready"}}
g_i18n = {getText = function(_, key) return key end}
ADS_Hud = {hideNotification = function() end, showNotification = function() end}
g_gui = {getIsGuiVisible = function() return false end}
g_cameraManager = {getActiveCamera = function() return 3 end}
CollisionFlag = {STATIC_OBJECT = 1, BUILDING = 2, TERRAIN = 4, TREE = 8, VEHICLE = 16}
RaycastUtil = {raycastClosest = function() if aimed then return 1 end end}
getWorldTranslation = function(node) if node == 2 then return 0, 0.8, 3 end; return 0, 1, 3 end
localToWorld = function(_, x, y, z) return x, y, z end
worldToLocal = function() return 0, 0, -1 end
getNearClip = function() return 0.1 end
project = function() return 0.5, 0.5 end
raycastAll = function() end
local markerDraws = 0
Overlay = {new = function(path)
    return {setUVs = function() end, setDimension = function() end, setPosition = function() end,
        setColor = function() end, render = function()
            if path:find("workshop_log_inspection.dds", 1, true) then markerDraws = markerDraws + 1 end
        end}
end}
GuiUtils = {getUVs = function(value) return value end}
RenderText = {ALIGN_CENTER = 1, ALIGN_LEFT = 0}
getTextWidth = function() return 0.1 end
setTextAlignment, setTextColor, renderText = function() end, function() end, function() end
dofile("gui/hud/ADS_ServicePointHud.lua")
dofile("scripts/input/ADS_PlayerInput.lua")
local input = {player = player}
PlayerInputComponent.registerActionEvents(input)
local previousChord, previousR = false, false
local function tick()
    g_time, g_currentDt = g_time + 100, 100
    -- The engine can report the chord once both keys are down in either order.
    local chordPressed = true
    for _, axis in ipairs(pointBinding.axisNames) do
        chordPressed = chordPressed and pressedKeys[Input[axis]] == true
    end
    if chordPressed and not previousChord then events.points.callback(1, pointBinding) end
    previousChord = chordPressed

    -- Model an inspection event also reaching the player, even while toggling.
    if events.inspection.active and (pressedKeys[Input.KEY_r] or previousR) then
        events.inspection.callback(pressedKeys[Input.KEY_r] and 1 or 0, inspectionBinding)
    end
    previousR = pressedKeys[Input.KEY_r] == true
    PlayerInputComponent.update(input, 100)
end
local function key(keyId, down)
    pressedKeys[keyId] = down
    ADS_PlayerInput.onKeyEvent(keyId, down)
    tick()
end
tick()
assert(events.points.active and events.points.visible and events.points.text == "ads_service_points_show",
    "disabled mode offers Show")
assert(events.points.down and not events.points.up and not events.points.always,
    "the full binding uses a native press event")
aimed = true
key(Input.KEY_r, true)
key(Input.KEY_lalt, true)
tick()
assert(events.points.text == "ads_service_points_show", "R then Alt must not toggle")
key(Input.KEY_r, false)
key(Input.KEY_lalt, false)
key(Input.KEY_lalt, true)
tick()
assert(events.points.text == "ads_service_points_show", "Alt alone does not switch modes")
key(Input.KEY_r, true)
key(Input.KEY_r, true) -- OS key repeat must not toggle twice.
tick()
ADS_ServicePointHud.draw()
assert(markerDraws == 1 and ADS_ServicePointHud.getFocus() == vehicle,
    "Alt+R draws and targets the marker with native hands selected")
assert(events.points.active and events.points.visible and events.points.text == "ads_service_points_hide",
    "looking at a vehicle retains Hide")
key(Input.KEY_r, false)
tick()
assert(events.points.text == "ads_service_points_hide", "R release does not toggle")
key(Input.KEY_r, true)
key(Input.KEY_r, true)
key(Input.KEY_r, false)
key(Input.KEY_lalt, false)
tick()
ADS_ServicePointHud.draw()
assert(markerDraws == 1 and ADS_ServicePointHud.getFocus() == nil, "second press hides the marker")
assert(events.points.text == "ads_service_points_show", "disabled mode restores Show")
aimed = false
tick()
assert(events.points.active and events.points.visible and events.points.text == "ads_service_points_show",
    "looking away retains Show")
key(Input.KEY_lalt, true)
key(Input.KEY_r, true)
assert(not events.inspection.visible and events.points.text == "ads_service_points_hide",
    "toggling without a target shows Hide but no inspection hint")
key(Input.KEY_r, false)
key(Input.KEY_lalt, false)
aimed = true
tick()
assert(events.inspection.active and events.inspection.visible, "aiming at a vehicle restores the inspection hint")
-- Releasing the modifier first must consume R until its physical release,
-- including holds longer than the inspection release timeout.
key(Input.KEY_lalt, true)
key(Input.KEY_r, true)
key(Input.KEY_lalt, false)
for _ = 1, 12 do tick() end
assert(inspections == 0, "releasing Alt cannot start a pre-shift inspection")
key(Input.KEY_r, false)
-- A fresh unmodified R still performs the existing hold action.
for _ = 1, 3 do tick() end
key(Input.KEY_r, true)
for _ = 1, 8 do tick() end
key(Input.KEY_r, false)
assert(inspections == 1, "plain R inspection remains functional")
-- Rebinding can replace both parts of the shortcut.
pointBinding.axisNames = {"KEY_lshift", "KEY_g"}
local beforeRemap = ADS_ServicePointHud.getHandsEnabled()
key(Input.KEY_lalt, true)
key(Input.KEY_r, true)
assert(ADS_ServicePointHud.getHandsEnabled() == beforeRemap, "the old shortcut is no longer hardcoded")
key(Input.KEY_r, false)
key(Input.KEY_lalt, false)
key(Input.KEY_lshift, true)
key(Input.KEY_g, true)
assert(ADS_ServicePointHud.getHandsEnabled() ~= beforeRemap, "rebound shortcut toggles")
key(Input.KEY_g, false)
key(Input.KEY_lshift, false)
pointBinding.axisNames = {"KEY_g"}
key(Input.KEY_g, true)
assert(ADS_ServicePointHud.getHandsEnabled() == beforeRemap, "a single-key binding also toggles")
key(Input.KEY_g, false)
assert(inspections == 1, "rebinding does not start inspection")
print("ADS bare-hand points: marker rendering, focus, toggle and contextual help transitions passed")

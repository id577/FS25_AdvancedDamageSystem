dofile("scripts/ADS_Units.lua")
-- Bare hands use nil from getHeldHandTool, not the native hands object.
-- Run: python tests/run_tests.py ADS_BareHandServicePointsTest.lua
g_currentModDirectory, g_currentModName, g_time, g_screenAspectRatio = "", "ADS_TEST", 0, 16/9
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
-- Exercise enabling from an explicitly hidden preference, independent of the initial default.
ADS_Config.HUD.SHOW_SERVICE_POINTS = false
-- The ALT+R choice is written to this player's HUD preferences on every toggle.
local hudSaves = 0
ADS_Config.saveHudSettings = function() hudSaves = hudSaves + 1 end
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
Class = function(class) return {__index = class} end
MessageDialog = {}
dofile("gui/elements/ADS_ConsumableTooltip.lua")
dofile("gui/dialogs/ADS_InspectionDialog.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
local events = {}
local pressedKeys = {}
Input = {KEY_lalt = 1, KEY_r = 2, KEY_lshift = 3, KEY_g = 4,
    isKeyPressed = function(key) return pressedKeys[key] == true end}
local hiddenTips = 0
ADS_Tutorial = {onServicePointsHidden = function(_, binding)
    assert(not ADS_ServicePointHud.getHandsEnabled() and binding.axisNames ~= nil)
    hiddenTips = hiddenTips + 1
end}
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
local headY, bodyY = 1, 0
local player = {rootNode = 2, isOwner = true, isControlled = true, currentHandTool = hands,
    getHeldHandTool = function(self) if self.currentHandTool ~= hands then return self.currentHandTool end end,
    getIsHoldingHandTool = function(self) return self:getHeldHandTool() ~= nil end,
    getAreHandsHoldingObject = function() return false end, getIsInVehicle = function() return false end,
    getLookRay = function() return 0, headY, 3, 0, 0, -1 end}
local inspections = 0
local vehicle = {rootNode = 1, spec_AdvancedDamageSystem = {}, size = {height = 2, length = 4},
    getIsADSExcluded = function() return false end, getCurrentStatus = function() return "ready" end,
    startFieldVisualInspectionProcess = function() inspections = inspections + 1; return false end}
local aimed = false
player.targeter = {getClosestTargetedNodeFromType = function() if aimed then return 1 end end}
g_localPlayer, g_currentMission = player, {getNodeObject = function() return vehicle end,
    vehicleSystem = {vehicles = {}}, accessHandler = {canPlayerAccess = function() return true end}}
ADS_VehicleProfile = {getCatalogValue = function() return nil end}
ADS_Consumables = {
    isConsumableApplicable = function(_, key) return key ~= "hydraulicOil" end,
    getConsumableNameKey = function(_, _, key) return key end,
    getFieldVisualInspection = function(target) return target.spec_AdvancedDamageSystem.fieldInspection end
}
ADS_VehicleProfile.getFluidCapacityFamily = function() return "other" end
AdvancedDamageSystem = {hasStoreCategory = function() return false end, getVehicleCapabilities = function() return {} end}
ADS_PlayerWorkshop = {isLocalWorking = function() return false end}
AdvancedDamageSystem.STATUS = {READY = "ready"}
local menuSounds = {}
ADS_Audio = {play2D = function(id) menuSounds[id] = (menuSounds[id] or 0) + 1 end}
g_i18n = {getText = function(_, key) return key end}
ADS_Hud = {hideNotification = function() end, showNotification = function() end}
function ADS_Hud.showToolNotice(text, duration, kind)
    ADS_Hud.lastToolNotice = {text = text, kind = kind or "warning"}
end
g_gui = {getIsGuiVisible = function() return false end}
g_cameraManager = {getActiveCamera = function() return 3 end}
CollisionFlag = {STATIC_OBJECT = 1, BUILDING = 2, TERRAIN = 4, TREE = 8, VEHICLE = 16}
RaycastUtil = {raycastClosest = function() if aimed then return 1 end end}
local playerX, playerY, playerZ = 0, 0.8, 2
getWorldTranslation = function(node) if node == 2 then return playerX, playerY, playerZ end; return 0, 1, 3 end
localToWorld = function(_, x, y, z) return x, y + bodyY, z end
worldToLocal = function(node, x, y, z)
    if node == vehicle.rootNode then return x, y - bodyY, z end
    return 0, 0, -1
end
getNearClip = function() return 0.1 end
local projectedX, projectedY, projectedZ
local aimX, aimY = 0.5, 0.5
local projectedFluids = {}
project = function(x, y, z)
    projectedX, projectedY, projectedZ = x, y, z
    if x ~= 0 or z ~= 0 then projectedFluids[x .. ":" .. z] = true end
    return aimX, aimY
end
raycastAll = function() end
local markerDraws = 0
local automaticIconDraws, manualIconDraws = 0, 0
local rendered = {}
local function findRendered(suffix)
    for index, item in ipairs(rendered) do
        if item.path:sub(-#suffix) == suffix then return item, index end
    end
end
Overlay = {new = function(path)
    return {setUVs = function(self, uv) self.uv = uv end,
        setDimension = function(self, width, height) self.width, self.height = width, height end,
        setPosition = function(self, x, y) self.x, self.y = x, y end,
        setRotation = function(self, angle) self.rotation = angle end,
        setColor = function(self, r, g, b, a) self.color = {r, g, b, a} end,
        delete = function() end, render = function(self)
            rendered[#rendered + 1] = {path = path, x = self.x, y = self.y, width = self.width, height = self.height,
                color = self.color, uv = self.uv, rotation = self.rotation}
            if path:find("images/icons/vehicles/tractor_medium.dds", 1, true) then markerDraws = markerDraws + 1 end
            if path:find("images/icons/service/radial/automaticInspection.dds", 1, true) then
                automaticIconDraws = automaticIconDraws + 1
            end
            if path:find("images/icons/service/radial/manualInspection.dds", 1, true) then
                manualIconDraws = manualIconDraws + 1
            end
        end}
end}
GuiUtils = {getUVs = function(value) return value end}
RenderText = {ALIGN_CENTER = 1, ALIGN_LEFT = 0}
getTextWidth = function() return 0.1 end
setTextAlignment, setTextColor, renderText = function() end, function() end, function() end
setTextBold = function() end
drawFilledRect = function() end -- pill buttons (Back, Stow in Vehicle Toolbox)
dofile("gui/hud/ADS_ServicePointHud.lua")
-- The back of the SU-400 can be the first visible target after loading.
-- Its locator must initialize the shared overlays and let the next icon draw.
do
    local hud = ADS_ServicePointHud
    hud.drawStationMarker(0.5, 0.5, false, nil, nil, true, {previewOnly = true})
    assert(findRendered("servicePointMarker.dds") and not findRendered("servicePointFocus.dds"))
    hud.drawStationMarker(0.52, 0.5, false, "stationHolder.dds", nil, true, {reachable = true})
    assert(findRendered("stationHolder.dds"), "SU-400 locator must not interrupt the HUD draw pass")
    rendered = {}
end
assert(ADS_ServicePointHud.getPointIconPath("implementChainLubrication") ==
    "images/icons/service/consumables/oilChain.dds", "chain service shows an oiler over a chain")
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
tick()
key(Input.KEY_r, true)
key(Input.KEY_r, false)
key(Input.KEY_r, true)
for _ = 1, 8 do tick() end
key(Input.KEY_r, false)
assert(inspections == 1, "holding R with hidden points starts the timed field inspection")
inspections = 0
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
ADS_ServicePointHud.draw()
assert(markerDraws == 1 and ADS_ServicePointHud.getFocus() == vehicle,
    "Alt+R draws and targets the marker with native hands selected")
local closedBadge = assert(findRendered("tractor_medium.dds"))
local function vehicleRims()
    local inner, outer
    for _, layer in ipairs(rendered) do
        if layer.path:find("servicePointVehicle.dds", 1, true) then
            assert(layer.uv[2] == 0 and layer.uv[3] == 256 and layer.uv[4] == 256)
            if layer.uv[1] == 0 then
                assert(not inner)
                inner = layer
            else
                assert(layer.uv[1] == 256 and not outer)
                outer = layer
            end
        end
    end
    if outer then
        assert(inner and inner.height == outer.height and inner.x == outer.x and inner.y == outer.y,
            "both concentric outlines share the same bounds")
    end
    return inner, outer
end
do
    local inner, outer = vehicleRims()
    assert(inner and outer and inner.color[1] == outer.color[1] and outer.color[1] > 0.9,
        "two cream outlines in the world")
    assert(math.abs(closedBadge.height - 0.039 * 1.10 * 0.59) < 1e-6,
        "the vehicle icon is ten percent larger than an ordinary point icon")
end
assert(ADS_Config.HUD.SHOW_SERVICE_POINTS == true and hudSaves == 1, "Alt+R stores the marker mode in the HUD preferences")
key(Input.KEY_r, true) -- OS key repeat must not toggle twice.
tick()
rendered = {}
ADS_ServicePointHud.draw()
do
    local hub = assert(findRendered("tractor_medium.dds"), "vehicle stays in the opening wheel")
    local inner, outer = vehicleRims()
    assert(hub.height < closedBadge.height and inner and outer, "the double rim contracts into the hub")
    assert(inner.color[1] > 0.9 and outer.color[2] > 0.7 and outer.color[3] < 0.1,
        "only the outer rim turns lime in the menu")
end
assert(manualIconDraws == 1 and ADS_ServicePointHud.getFocus() == vehicle,
    "the expanded inspection wheel draws the pre-shift inspection icon")
assert(events.points.active and events.points.visible and events.points.text == "ads_service_points_hide",
    "looking at a vehicle retains Hide")
-- Reach must use the displayed point, not the unreachable center of a tall body.
vehicle.size.height = 8
tick()
assert(projectedY == headY and ADS_ServicePointHud.getFocus() == vehicle,
    "a tall vehicle's marker stays at head height and remains reachable")
headY = 0.5
tick()
assert(projectedY == headY, "lowering the player's head lowers the marker on the next frame")
vehicle.size.height = 0.4
tick()
assert(projectedY == 0.2, "a center below the head must not be raised")
bodyY, vehicle.size.height = 2, 8
tick()
assert(projectedY == headY and projectedX == 0 and projectedZ == 0,
    "height is capped in world space without moving the horizontal center")
bodyY, headY, vehicle.size.height = 0, 1, 2
tick()
key(Input.KEY_r, false)
tick()
assert(events.points.text == "ads_service_points_hide", "R release does not toggle")
key(Input.KEY_r, true)
key(Input.KEY_r, true)
key(Input.KEY_r, false)
key(Input.KEY_lalt, false)
tick()
rendered = {}
ADS_ServicePointHud.draw()
assert(not findRendered("tractor_medium.dds") and not findRendered("servicePointVehicle.dds") and manualIconDraws == 1
    and ADS_ServicePointHud.getFocus() == nil, "second press hides the inspection HUD")
assert(hiddenTips == 1, "only hiding points triggers the tutorial, once per press")
ADS_Tutorial = nil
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
assert(menuSounds["ui.radial.select"] == nil, "releasing Alt cannot start a pre-shift inspection")
key(Input.KEY_r, false)
-- A fresh unmodified R starts Auto-inspect when the points are enabled.
if not ADS_ServicePointHud.getHandsEnabled() then ADS_ServicePointHud.toggleHands() end
for _ = 1, 3 do tick() end
key(Input.KEY_r, true)
for _ = 1, 8 do tick() end
key(Input.KEY_r, false)
assert(menuSounds["ui.radial.select"] == 1 and inspections == 0,
    "holding R with visible points starts pre-shift Auto-inspect")
ADS_ServicePointHud.clear()
menuSounds["ui.radial.select"] = nil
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
assert(menuSounds["ui.radial.select"] == nil, "rebinding does not start inspection")
-- The hub is not an implicit automatic action; a sector must be selected.
if not ADS_ServicePointHud.getHandsEnabled() then ADS_ServicePointHud.toggleHands() end
aimed, aimX, aimY = true, 0.5, 0.5
do
    local hud = ADS_ServicePointHud
    local original = hud.getOpenCase
    hud.getOpenCase = function() return vehicle end
    hud.update(player, nil, true)
    assert(hud.hasExclusiveWheel(player) and hud.getFocus() == nil,
        "the neutral hub of an open case keeps the vehicle behind it out of focus")
    hud.getOpenCase = original
end
tick(); tick(); tick()
ADS_ServicePointHud.startAction(player)
assert(menuSounds["ui.radial.select"] == nil, "clicking the hub cannot start an inspection")
local opened = menuSounds["ui.radial.open"]
tick()
assert(menuSounds["ui.radial.open"] == opened, "an expanded inspection wheel does not replay open")
assert(menuSounds["ui.radial.select"] == nil, "clicking the neutral hub has no selection sound")
local wheelLabels = {"ads_inspection_preshift", "ads_inspection_call_mobile_service",
    "ads_ingame_menu_header_vehicle", "ads_parts_button", "ads_service_points_dismantle_parts"}
local function aimAtChoice(index, count)
    local angle = (index - 1) * 2 * math.pi / count
    aimX, aimY = 0.5 + math.sin(angle) * 0.092 / g_screenAspectRatio, 0.5 - math.cos(angle) * 0.092
end
for degrees = 0, 359 do
    local angle = math.rad(degrees + 0.25)
    aimX, aimY = 0.5 + math.sin(angle) * 0.092 / g_screenAspectRatio, 0.5 - math.cos(angle) * 0.092
    tick()
    local _, _, choice = ADS_ServicePointHud.getFocus()
    local expected = wheelLabels[math.floor((degrees + 0.25) / (360 / #wheelLabels) + 0.5) % #wheelLabels + 1]
    assert(choice == expected, "all vehicle actions stay selectable throughout their full angular extent")
end
-- Pre-shift inspection stays at the top of the expanded menu and enters manual point mode.
aimX, aimY = 0.5, 0.5 - 0.092
tick()
local target, _, label = ADS_ServicePointHud.getFocus()
assert(target == vehicle and label == "ads_inspection_preshift", "pre-shift sector exposes its action")
local hovered = menuSounds["ui.radial.hover"]
tick()
assert(menuSounds["ui.radial.hover"] == hovered, "a stationary inspection choice sounds only once")
rendered = {}
ADS_ServicePointHud.draw()
local fullWheel = assert(findRendered("servicePointWheel.dds")).height
ADS_ServicePointHud.startAction(player)
rendered = {}
ADS_ServicePointHud.draw()
assert(findRendered("servicePointWheel.dds").height == fullWheel, "manual selection starts closing without a visual jump")
g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS / 2
ADS_ServicePointHud.update(player, nil, true)
rendered = {}
ADS_ServicePointHud.draw()
assert(findRendered("servicePointWheel.dds").height < fullWheel, "manual selection reverses the wheel expansion")
assert(ADS_ServicePointHud.getFocus() == nil, "a closing wheel cannot accept a second choice")
tick()
rendered = {}
ADS_ServicePointHud.draw()
assert(findRendered("servicePointWheel.dds") == nil, "manual wheel disappears once its reverse animation finishes")
local fluidCount = 0
for _ in pairs(projectedFluids) do fluidCount = fluidCount + 1 end
assert(fluidCount == 3, "manual mode projects all applicable fluids and excludes the absent separate hydraulic circuit")
-- Looking away keeps manual inspection while the player stays near the body.
local keepProjection, keepAimed = project, aimed
aimed = false
project = function(x, y, z)
    if x ~= 0 or z ~= 0 then projectedFluids[x .. ":" .. z] = true end
    return 0.02, 0.02
end
for _ = 1, 5 do tick() end
projectedFluids = {}
for _ = 1, 3 do tick() end
assert(next(projectedFluids) ~= nil, "looking away does not end manual inspection near the vehicle")
project, aimed = keepProjection, keepAimed
assert(inspections == 0, "manual mode does not run the automatic inspection")
assert(menuSounds["ui.radial.select"] == 1, "entering manual inspection plays one selection sound")
-- Standalone fluid markers use the same hover sound without a submenu.
aimX, aimY = 0.8, 0.8
tick()
local projectWheel = project
vehicle.spec_AdvancedDamageSystem.consumables = {
    motorOil = {quality = 0.6, level = 0.81}, coolant = {quality = 0.4, level = 0.7},
    transmissionHydraulicOil = {quality = 1, level = 0.82}
}
project = function(x, y, z)
    if x == 0 and z == 0 then return 0.8, 0.8 end
    if x < 0 or z < 0 then return 0.7, 0.7 end
    return 0.5, 0.5
end
local texts, bars = {}, {}
getTextWidth = function(size, text) return #text * size * 0.25 end
local textAlpha
setTextColor = function(_, _, _, alpha) textAlpha = alpha end
renderText = function(x, y, _, text) texts[text] = {x = x, y = y, alpha = textAlpha} end
-- The quiet Back button under the vehicle marker (its edge and the marker background) is not part
-- of a point's plaque; only the plaque's shapes count as bars.
local function isBackButtonColor(r, g, b)
    return (r == 0.11 and g == 0.12 and b == 0.105) or (r == 0.012 and g == 0.015 and b == 0.014)
        or (r == 0 and g == 0 and b == 0)
end
drawFilledRect = function(x, y, width, height, r, g, b, alpha)
    if isBackButtonColor(r, g, b) then return end
    bars[#bars + 1] = {x = x, y = y, width = width, height = height, color = {r, g, b}, alpha = alpha}
end
hovered = menuSounds["ui.radial.hover"]
tick()
assert(menuSounds["ui.radial.hover"] == hovered + 1, "entering a standalone fluid point plays hover")
tick()
assert(menuSounds["ui.radial.hover"] == hovered + 1, "a stationary standalone point does not repeat hover")
assert(ADS_ServicePointHud.getFocus() == vehicle, "manual fluid markers expose the primary click action")
do
    rendered = {}
    ADS_ServicePointHud.draw()
    local icon = assert(findRendered("consumables/motorOil.dds"))
    local lime = false
    for _, draw in ipairs(rendered) do
        if draw.path:find("servicePointMarker.dds", 1, true) and draw.uv[1] == 0
            and math.abs(draw.x + draw.width / 2 - 0.5) < 0.001 and draw.color[2] > 0.7 then
            lime = true
        end
    end
    assert(lime and icon.color[1] < 0.05, "manual focus uses lime fill and dark ink without a held tool")
end
ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_POINT_MS = 100
ADS_ServicePointHud.startAction(player)
local inspectionStarted = g_time
g_time = inspectionStarted + 99
ADS_ServicePointHud.update(player, nil, true)
rendered, texts, bars = {}, {}, {}
ADS_ServicePointHud.draw()
assert(not texts.ads_inspection_status_oil_darkened and not texts.MIN and not texts.MAX,
    "condition and level remain hidden just before the configured duration")
assert(menuSounds["ui.radial.result"] == nil, "the scan has not completed at 99 ms")
g_time = inspectionStarted + 100
ADS_ServicePointHud.update(player, nil, true)
assert(menuSounds["ui.radial.result"] == 1, "the direct scan completes at 100 ms")
ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_POINT_MS = 1000
rendered, texts, bars = {}, {}, {}
ADS_ServicePointHud.draw()
assert(not texts.ads_inspection_status_oil_darkened and not texts.MIN and not texts.MAX,
    "a result starts with the title plaque before the card fades in")
g_time = g_time + ADS_Config.SERVICE_POINTS.MANUAL_INSPECTION_EXPAND_MS / 2
ADS_ServicePointHud.update(player, nil, true)
rendered, texts, bars = {}, {}, {}
ADS_ServicePointHud.draw()
assert(texts.ads_inspection_status_oil_darkened and #bars > 0,
    "completed fluid inspection reveals the dialog condition and dipstick")
assert(texts.ads_ws_detail_level and texts.MIN and texts.MAX, "the revealed card labels the fluid gauge")
local barColor = ADS_InspectionDialog.getDipstickBarColor(0.81, "motorOil")
-- Rounded shapes are drawn as rows: the widest rectangle of a colour spans the whole shape.
local function widestOf(color)
    local found
    for _, bar in ipairs(bars) do
        if bar.color[1] == color[1] and bar.color[2] == color[2] and bar.color[3] == color[3]
            and (found == nil or bar.width > found.width) then found = bar end
    end
    return found
end
local function shapeOf(color)
    local box
    for _, bar in ipairs(bars) do
        if bar.color[1] == color[1] and bar.color[2] == color[2] and bar.color[3] == color[3] then
            box = box or {left = bar.x, right = bar.x + bar.width, bottom = bar.y, top = bar.y + bar.height, rows = 0}
            box.left, box.right = math.min(box.left, bar.x), math.max(box.right, bar.x + bar.width)
            box.bottom, box.top = math.min(box.bottom, bar.y), math.max(box.top, bar.y + bar.height)
            box.rows = box.rows + 1
        end
    end
    return box
end
do
    local track = assert(shapeOf({0.037, 0.044, 0.037}))
    local pointer = assert(findRendered("servicePointMetrics.dds"))
    local current = pointer.x + pointer.width * 0.5
    assert(track.rows > 3 and pointer.y > track.top and math.abs(shapeOf(barColor).right - current) < 1e-9,
        "the arrow points at the exact end of the coloured fill on a rounded track")
    local span = (texts.MAX.x - texts.MIN.x) / (ADS_InspectionDialog.DIPSTICK_MAX_POSITION
        - ADS_InspectionDialog.getDipstickMinPosition("motorOil"))
    local expected = texts.MAX.x + span * (ADS_InspectionDialog.getDipstickBarPosition(0.81)
        - ADS_InspectionDialog.DIPSTICK_MAX_POSITION)
    assert(math.abs(current - expected) < 1e-9 and math.abs(track.right - track.left - span) < 1 / 1920,
        "the motor oil limits and pointer use the same nonlinear scale")
    local bracket
    for _, bar in ipairs(bars) do
        if bar.y > texts.MIN.y and bar.y < track.bottom and math.abs(bar.x - texts.MIN.x) < 1e-9
            and math.abs(bar.x + bar.width - texts.MAX.x) < 1e-9 then bracket = bar end
    end
    assert(bracket, "a bracket below the track connects the two limits")
end
local fluidProjection = project
do
    local _, index = findRendered("consumables/motorOil.dds")
    local rim = rendered[index - 1]
    assert(rim.path:find("servicePointFocus.dds", 1, true), "aimed reading keeps its focus arc")
    local condition = rendered[index - 2].color
    project = function(x, y, z)
        if fluidProjection(x, y, z) == 0.5 then return 0.5, 0.74 end
        return fluidProjection(x, y, z)
    end
    ADS_ServicePointHud.update(player, nil, true)
    rendered = {}
    ADS_ServicePointHud.draw()
    assert(findRendered("consumables/motorOil.dds"), "losing focus starts the fold at full size")
    g_time, rendered = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS, {}
    ADS_ServicePointHud.draw()
    local core
    for _, draw in ipairs(rendered) do
        if draw.path:find("servicePointMarker.dds", 1, true) and draw.height < 0.01
            and math.abs(draw.y + draw.height / 2 - 0.74) < 1e-6 then core = draw.color end
    end
    assert(core and core[1] == condition[1] and core[2] == condition[2] and core[3] == condition[3],
        "a peripheral oil reading keeps its exact known condition colour")
    project = fluidProjection
end
-- An unchanged fluid keeps its result and shows why it cannot be checked again.
tick()
texts, bars = {}, {}
ADS_ServicePointHud.draw()
assert(texts.ads_inspection_point_unchanged, "the unchanged notice sits in the fluid result card")
local fluidTitle = texts.ads_ws_consumable_motor_oil
local fluidStatus = texts.ads_inspection_status_oil_darkened
assert(fluidTitle and fluidTitle.x == fluidStatus.x and fluidTitle.y > fluidStatus.y,
    "the name and condition share the same left edge")
-- The finished look also brings the window's grade badge and the hours since replacement.
ADS_Consumables.getStateTier = function(state) return state.tier end
local oilState = vehicle.spec_AdvancedDamageSystem.consumables.motorOil
oilState.tier, oilState.lastReplacementOperatingHours = "premium", 100
vehicle.spec_AdvancedDamageSystem.realOperatingTime = 112.5 * 3600000
local oilDetails = ADS_InspectionDialog.getInspectionPointDetails(vehicle, "motorOil")
assert(#oilDetails.badges == 1 and oilDetails.badges[1].text == "Premium",
    "a fluid carries its quality tier and no size grade")
assert(oilDetails.replacement == "12.5 ads_ws_hours_unit", "a fluid carries its hours since replacement")
ADS_ServicePointHud.startAction(player)
g_time = g_time + ADS_Config.SERVICE_POINTS.MANUAL_INSPECTION_MS
ADS_ServicePointHud.update(player, nil, true)
g_time = g_time + ADS_Config.SERVICE_POINTS.MANUAL_INSPECTION_EXPAND_MS
ADS_ServicePointHud.update(player, nil, true)
texts, bars = {}, {}
ADS_ServicePointHud.draw()
assert(texts.ads_inspection_status_oil_darkened and #bars > 0, "a changed reading can be checked again")
assert(texts.PREMIUM and texts["12.5 ads_ws_hours_unit"],
    "the open plaque shows the tier badge after the name and the hours after the condition")
local premium = ADS_Utils.TIER_BADGES.consumable.PREMIUM.color
local chipShape = shapeOf(premium)
assert(chipShape ~= nil and chipShape.rows > 3,
    "the rounded badge chip, in the tier colour, comes before the dipstick")
assert(texts.PREMIUM and not texts.Premium, "the badge text is upper case, as in the window")
local resultSounds = menuSounds["ui.radial.result"]
tick()
ADS_ServicePointHud.startAction(player)
g_time = g_time + ADS_Config.SERVICE_POINTS.MANUAL_INSPECTION_MS * 0.5
ADS_ServicePointHud.update(player, nil, true)
project = function() return 0.8, 0.8 end
ADS_ServicePointHud.update(player, nil, true)
g_time = g_time + 1000
project = fluidProjection
ADS_ServicePointHud.update(player, nil, true)
texts, bars = {}, {}
ADS_ServicePointHud.draw()
assert(texts.ads_inspection_status_oil_darkened and #bars > 0, "an unchanged check keeps the prior result")
assert(menuSounds["ui.radial.result"] == resultSounds, "an unchanged check does not reveal a new result")
assert(texts.PREMIUM and texts["12.5 ads_ws_hours_unit"], "the cache keeps the badge and hours")
do
    local function readOil(level, quality)
        oilState.level, oilState.quality = level, quality
        tick()
        ADS_ServicePointHud.startAction(player)
        g_time = g_time + ADS_Config.SERVICE_POINTS.MANUAL_INSPECTION_MS
        ADS_ServicePointHud.update(player, nil, true)
        tick()
        texts, rendered, bars = {}, {}, {}
        ADS_ServicePointHud.draw()
        local arrow = assert(findRendered("servicePointMetrics.dds"))
        return arrow.x + arrow.width * 0.5 - texts.MAX.x
    end
    assert(math.abs(readOil(1, 1)) < 1e-9 and texts.ads_inspection_status_serviceable)
    assert(not texts.ads_inspection_problem_points, "no panel for a healthy reading")
    assert(readOil(1.12, 1) > 0 and texts.ads_ws_detail_dipstick_above_maximum
        and not texts.ads_inspection_status_serviceable, "overfill replaces the healthy label above MAX")
    assert(texts.ads_inspection_problem_points and texts["1"], "a red dipstick counts even with healthy oil")
    readOil(1.12, 0.6)
    local overfill, quality
    for line in pairs(texts) do
        overfill = overfill or line:find("ads_ws_detail_dipstick_above_maximum", 1, true)
        quality = quality or line:find("ads_inspection_status_oil_darkened", 1, true)
    end
    assert(overfill and quality, "overfill does not suppress a quality warning")
    readOil(0.1, 1)
    assert(texts.ads_inspection_problem_points and texts["1"], "a confirmed low level counts once")
    local function drawPeripheral(y, elapsed)
        project = function(x, h, z)
            if fluidProjection(x, h, z) == 0.5 then return 0.5, y end
            return fluidProjection(x, h, z)
        end
        g_time = g_time + elapsed
        ADS_ServicePointHud.update(player, nil, true)
        texts, rendered, bars = {}, {}, {}
        ADS_ServicePointHud.draw()
        local mark, flash
        for _, item in ipairs(rendered) do
            if math.abs(item.y + item.height * 0.5 - y) < 1e-6 then
                if item.path:find("servicePointMarker.dds", 1, true) and math.abs(item.height - 24/1080) < 1e-6 then mark = item end
                if item.path:find("servicePointRing.dds", 1, true) then flash = item end
            end
        end
        return mark, flash
    end
    local _, firstWave = drawPeripheral(0.74, 0)
    local mark, flash = drawPeripheral(0.74, ADS_Config.SERVICE_POINTS.MENU_OPEN_MS)
    assert(mark and flash and not findRendered("consumables/motorOil.dds"),
        "a red point folds into a compact alert and its discovery wave survives the fold")
    assert(firstWave and flash.height > firstWave.height, "the wave expands even as its marker shrinks")
    local left = texts.ads_inspection_problem_points.x
    local oldHud = g_currentMission.hud
    g_currentMission.hud = {inputHelp = {lineBg = {width = 0.2}, getVisible = function() return true end}}
    mark, flash = drawPeripheral(0.74, 1000)
    assert(mark and not flash and texts.ads_inspection_problem_points.x >= left + 0.2,
        "the pulse ends and the counter clears the visible F1 panel")
    g_currentMission.hud = oldHud
    drawPeripheral(1.1, 100)
    assert(texts.ads_inspection_problem_points and texts["1"], "off-screen results stay in the total")
    ADS_Config.HUD.SOFT_FOCUS_CONE = false
    assert(not drawPeripheral(0.74, 100) and findRendered("consumables/motorOil.dds") and texts["1"],
        "classic mode keeps the expanded glyph and the same count")
    ADS_Config.HUD.SOFT_FOCUS_CONE = true
    project = fluidProjection
    readOil(0.81, 0.6)
    assert(not texts.ads_inspection_problem_points, "rechecking a noncritical point clears the alert")
end
-- Starting the engine drops the cached results, like the pre-shift cache.
vehicle.getIsMotorStarted = function() return true end
g_time = g_time + 1000
ADS_ServicePointHud.update(player, nil, true)
texts, bars = {}, {}
ADS_ServicePointHud.draw()
assert(not texts.ads_inspection_status_oil_darkened and not texts.MIN and not texts.MAX,
    "an engine start clears the manual results")
vehicle.getIsMotorStarted = nil
-- With the cache off, looking away cancels a partial check without revealing stale values.
ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_CACHE_ENABLED = false
ADS_ServicePointHud.startAction(player)
g_time = g_time + 500
ADS_ServicePointHud.update(player, nil, true)
project = function() return 0.8, 0.8 end
ADS_ServicePointHud.update(player, nil, true)
g_time = g_time + 1000
project = fluidProjection
ADS_ServicePointHud.update(player, nil, true)
texts, bars = {}, {}
ADS_ServicePointHud.draw()
assert(not texts.ads_inspection_status_oil_darkened and not texts.MIN and not texts.MAX,
    "looking away cancels a partial check without revealing stale condition or level")
ADS_ServicePointHud.startAction(player)
g_time = g_time + 1000
ADS_ServicePointHud.update(player, nil, true)
g_time = g_time + ADS_Config.SERVICE_POINTS.MANUAL_INSPECTION_EXPAND_MS
ADS_ServicePointHud.update(player, nil, true)
texts, bars = {}, {}
ADS_ServicePointHud.draw()
assert(texts.ads_inspection_status_oil_darkened and #bars > 0, "a new click can complete after an interrupted check")
ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_CACHE_ENABLED = true
-- Visual findings: a grey "?" point until looked at, then the component, its name and the finding.
setTextBold = setTextBold or function() end
vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities = {}
ADS_VehiclePerformance = {CONDITION_KINDS = {COMPONENT = "component"}, isEntryApplicable = function() return true end,
    ConditionRegistry = {TURBO = {kind = "component", componentId = "turbocharger",
        inspection = {{startProgress = 0.25, additional = "ads_inspection_finding_turbocharger"}}}}}
ADS_Components = {getComponentDefinition = function(id) return {name = "ads_component_" .. id} end}
local breakdowns = {TURBO = {breakdownProgress = 0.5}}
vehicle.getActiveBreakdowns = function() return breakdowns end
local findingOffset = assert(ADS_ServicePoints.getFindingOffset(vehicle, "turbocharger"), "a finding gets a spot")
local findingProjected, findingX = false, 0.63
project = function(x, y, z)
    if math.abs(x - findingOffset[1]) < 1e-6 and math.abs(z - findingOffset[3]) < 1e-6 then
        findingProjected = true
        return findingX, 0.5
    end
    if x == 0 and z == 0 then return 0.8, 0.8 end
    return 0.7, 0.7
end
for _ = 1, 3 do g_time = g_time + 600; ADS_ServicePointHud.update(player, nil, true) end
texts, rendered = {}, {}
ADS_ServicePointHud.draw()
do
    -- Move just the draw camera. The uninspected finding and the main marker
    -- stay on screen throughout, without affecting input or disclosing a fault.
    local function findingDot()
        local disks = {}
        for _, draw in ipairs(rendered) do
            if draw.path:find("servicePointMarker.dds", 1, true) and draw.uv[1] == 0
                and math.abs(draw.x + draw.width / 2 - findingX) < 1e-6 then
                disks[#disks + 1] = draw
            end
        end
        assert(#disks == 2 and math.abs(disks[1].height - 11 / 1080) < 1e-6)
        assert(disks[2].height < disks[1].height and disks[2].color[1] > 0.9 and disks[2].color[3] > 0.7,
            "an unknown point has a neutral core and a dark rim")
        assert(not findRendered("servicePointFinding.dds") and not findRendered("turbocharger.dds"))
        assert(not findRendered("servicePointVehicle.dds"), "the peripheral main marker also folds")
    end
    findingDot()
    do
        -- The rear point stays directly under the reticle as the player
        -- approaches. The preview must not grant an early click.
        local hud, cfg = ADS_ServicePointHud, ADS_Config.SERVICE_POINTS
        local oldOffset, oldFinding, oldX = ADS_ServicePoints.getFindingOffset, findingOffset, findingX
        local oldSize, px, py, pz = vehicle.size, playerX, playerY, playerZ
        local approach
        vehicle.size = {width = 8, length = 10, height = 4}
        findingOffset, findingX = {0.15, 1, -3}, 0.5
        ADS_ServicePoints.getFindingOffset = function() return findingOffset, approach end
        local function atPosition(x, z)
            playerX, playerY, playerZ = x, 1, z
            g_time = g_time + cfg.LOOK_INTERVAL_MS + 1
            hud.update(player, nil, true)
            rendered = {}
            hud.draw()
            return findRendered("servicePointFinding.dds")
        end
        local function settled(x, z)
            atPosition(x, z)
            g_time = g_time + cfg.MENU_OPEN_MS
            return atPosition(x, z)
        end
        local limit = cfg.USE_DISTANCE + cfg.CONE_PREVIEW_MARGIN
        settled(0.15, 5)
        findingDot()
        ADS_Config.HUD.SOFT_FOCUS_CONE = false
        assert(atPosition(0.15, 5) and not hud.getFocus(),
            "disabling the cone shows even distant icons without extending interaction reach")
        ADS_Config.HUD.SOFT_FOCUS_CONE = true
        assert(not settled(0.15, -3 + limit + 0.01))
        assert(settled(0.15, -3 + limit - 0.01) and not hud.getFocus(),
            "a distant marker expands before the action is reachable")
        assert(atPosition(0.15, -3 + cfg.USE_DISTANCE - 0.01) and hud.getFocus() == vehicle)
        -- A buried marker on a wide combine has a separate side approach.
        local side = cfg.EXTERIOR_ACCESS
        approach = {4 + side.MARKER_CLEARANCE, 1, -3, exteriorSide = 1}
        local outer = 4 + side.USE_DISTANCE + cfg.CONE_PREVIEW_MARGIN
        assert(not settled(outer + 0.01, -3))
        assert(settled(outer - 0.01, -3) and not hud.getFocus(),
            "a deep point expands early relative to the exterior access, not its centre")
        assert(atPosition(4 + side.USE_DISTANCE - 0.01, -3) and hud.getFocus() == vehicle,
            "the separate approach remains usable beyond direct hand reach")
        -- A header has an approach behind the frame, not at the projected icon.
        approach = {0.15, 1, 2}
        findingOffset.headerReach = approach
        assert(settled(0.15, 2 + limit - 0.01) and not hud.getFocus())
        assert(atPosition(0.15, 2 + cfg.USE_DISTANCE - 0.01) and hud.getFocus() == vehicle)
        ADS_ServicePoints.getFindingOffset, findingOffset, findingX = oldOffset, oldFinding, oldX
        vehicle.size, playerX, playerY, playerZ = oldSize, px, py, pz
        g_time = g_time + cfg.LOOK_INTERVAL_MS + 1
        hud.update(player, nil, true)
    end
    local originalAspect = g_screenAspectRatio
    for _, aspect in ipairs({4/3, 16/9, 21/9}) do
        g_screenAspectRatio = aspect
        local function drawAt(radius, elapsed)
            g_time = g_time + (elapsed or 0)
            findingX, rendered = 0.5 + radius / aspect, {}
            ADS_ServicePointHud.draw()
            return findRendered("servicePointFinding.dds")
        end
        local duration = ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
        drawAt(0.19)
        drawAt(0.19, duration)
        drawAt(0.1799)
        local half = assert(drawAt(0.1799, duration / 2))
        local inside = assert(drawAt(0.1799, duration / 2))
        local full = assert(drawAt(0.12))
        assert(half.height < inside.height and half.color[4] < inside.color[4],
            "crossing the threshold animates the glyph and its opacity")
        assert(inside.height == full.height and inside.color[4] == full.color[4],
            "holding just inside the cone completes the entrance without further camera movement")
        assert(drawAt(0.1801).height == full.height)
        local shrinking = assert(drawAt(0.1801, duration / 2))
        assert(shrinking.height == half.height and drawAt(0.1799).height == shrinking.height,
            "turning back midway reverses the transition without a size jump")
        assert(drawAt(0.1799, duration / 2).height == full.height)
        drawAt(0.1801)
        drawAt(0.1801, duration)
        findingDot()
        ADS_Config.HUD.SOFT_FOCUS_CONE = false
        assert(drawAt(0.19).height == full.height, "disabling the cone restores full icons immediately")
        ADS_Config.HUD.SOFT_FOCUS_CONE = true
    end
    g_screenAspectRatio, findingX = originalAspect, 0.55
    local function findingAt(time)
        g_time = time
        ADS_ServicePointHud.update(player, nil, true)
        texts, rendered = {}, {}
        ADS_ServicePointHud.draw()
        local mark, index = findRendered("servicePointFinding.dds")
        assert(findingProjected and mark and not texts["?"] and not findRendered("turbocharger.dds"),
            "an unknown finding uses its own icon without exposing the component")
        local corners = rendered[index + 1]
        assert(corners.path == mark.path and corners.uv[1] > mark.uv[1])
        return mark, corners
    end
    local start = g_time + 3200 - g_time % 3200
    local idle, rest = findingAt(start)
    local bright, pulse = findingAt(start + 2480)
    assert(idle.height == bright.height and idle.color[4] < bright.color[4] and rest.width > pulse.width,
        "only the corners move when the unknown icon pulses")
    findingX = 0.5
    findingAt(start + 3200)
    local aimed, still = findingAt(start + 3200 + 2480)
    assert(aimed.width == still.width and aimed.color[1] < 0.1, "focus stops the pulse and uses dark ink")
end
local _, _, findingLabel = ADS_ServicePointHud.getFocus()
assert(findingLabel == "ads_inspection_tip_title_findings", "an unlooked finding does not name its component")
local resultsBefore = menuSounds["ui.radial.result"]
ADS_ServicePointHud.startAction(player)
do
    local started = g_time
    local duration = ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_POINT_MS
    for _, step in ipairs({0, 1, 30, 60, 90, 119}) do
        g_time = started + duration * (step + 0.25) / 120
        ADS_ServicePointHud.update(player, nil, true)
        rendered = {}
        ADS_ServicePointHud.draw()
        assert(findRendered("servicePointFinding.dds") and not findRendered("turbocharger.dds"))
        local track, index = findRendered("servicePointProgress.dds")
        assert(track and track.uv[1] == 1024 and track.uv[2] == 896, "shared graphite track")
        local fill, tip = rendered[index + 1], rendered[index + 2]
        if step == 0 then
            assert(not fill or fill.path ~= track.path, "progress starts without an arc or tip")
        else
            assert(fill.uv[1] == (step - 1) % 16 * 128 and fill.uv[2] == math.floor((step - 1) / 16) * 128)
            local angle = step * 2 * math.pi / 120
            local dx = (tip.x + tip.width / 2 - track.x) / track.width - 0.5
            local dy = (tip.y + tip.height / 2 - track.y) / track.height - 0.5
            assert(tip.path == track.path and tip.color[1] > 0.9
                and math.abs(dx - math.sin(angle) * 41 / 96) < 1e-8
                and math.abs(dy - math.cos(angle) * 41 / 96) < 1e-8, "tip follows the arc clockwise")
        end
    end
    g_time = started + duration
end
ADS_ServicePointHud.update(player, nil, true)
g_time = g_time + ADS_Config.SERVICE_POINTS.MANUAL_INSPECTION_EXPAND_MS
ADS_ServicePointHud.update(player, nil, true)
texts, rendered, bars = {}, {}, {}
ADS_ServicePointHud.draw()
assert(findRendered("turbocharger.dds") and not findRendered("servicePointFinding.dds")
    and texts.ads_inspection_finding_turbocharger and not texts.MIN and not texts.MAX,
    "a looked-at finding shows its component icon and text, without a dipstick")
_, _, findingLabel = ADS_ServicePointHud.getFocus()
assert(findingLabel == "ads_component_turbocharger", "a looked-at finding names its component")
assert(menuSounds["ui.radial.result"] == resultsBefore + 1, "revealing a finding plays the result sound")
-- Repaired: the point goes away.
breakdowns = {}
findingProjected = false
for _ = 1, 3 do g_time = g_time + 600; ADS_ServicePointHud.update(player, nil, true) end
findingProjected = false
ADS_ServicePointHud.update(player, nil, true)
g_time = g_time + 100
ADS_ServicePointHud.update(player, nil, true)
assert(not findingProjected, "a repaired fault removes its finding point")
vehicle.getActiveBreakdowns, vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities = nil, nil
ADS_VehiclePerformance, ADS_Components = nil, nil
-- A battery uses the same header with size/quality badges and replacement hours, without a scale.
local batteryOffset = {0.5, 1, 0}
local getInspectionPointOffset = ADS_ServicePoints.getInspectionPointOffset
ADS_ServicePoints.getInspectionPointOffset = function(target, key)
    if target == vehicle and key == "battery" then return batteryOffset, batteryOffset end
    return getInspectionPointOffset(target, key)
end
local prevProfile = ADS_VehicleProfile
local prevGetConsumableGrade = ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getConsumableGrade or nil
ADS_VehicleProfile = ADS_VehicleProfile or {}
ADS_VehicleProfile.getConsumableGrade = function(_, key) return key == "battery" and "M" or nil end
ADS_Consumables.getVisualConditionKey = function() return "ads_inspection_status_serviceable" end
vehicle.spec_AdvancedDamageSystem.consumables.battery = {tier = "premium", lastReplacementOperatingHours = 100}
project = function(x, _, z)
    if math.abs(x - batteryOffset[1]) < 1e-6 and math.abs(z - batteryOffset[3]) < 1e-6 then return 0.5, 0.5 end
    return 0.8, 0.8
end
for _ = 1, 3 do tick() end
assert(select(3, ADS_ServicePointHud.getFocus()) == "ads_inspection_section_battery")
ADS_ServicePointHud.startAction(player)
g_time = g_time + ADS_Config.SERVICE_POINTS.MANUAL_INSPECTION_MS
ADS_ServicePointHud.update(player, nil, true)
g_time = g_time + ADS_Config.SERVICE_POINTS.MANUAL_INSPECTION_EXPAND_MS
ADS_ServicePointHud.update(player, nil, true)
texts, rendered, bars = {}, {}, {}
ADS_ServicePointHud.draw()
local batteryTitle = texts.ads_inspection_section_battery
local batteryStatus = texts.ads_inspection_status_serviceable
assert(batteryTitle and batteryStatus and batteryTitle.x == batteryStatus.x,
    "the battery card places the title and status on the same left edge")
assert(not texts.MIN and not texts.MAX, "the battery card has no dipstick scale")
assert(texts.M and texts.PREMIUM and texts["12.5 ads_ws_hours_unit"],
    "the battery card shows its size grade, quality tier and hours since replacement")
local stripe = false
for _, shape in ipairs(bars) do
    if math.abs(shape.width * g_screenAspectRatio - 0.004) < 1e-8
        and shape.x < batteryStatus.x - 0.05 / g_screenAspectRatio
        and shape.y < batteryStatus.y and shape.y + shape.height > batteryTitle.y then stripe = shape end
end
assert(stripe, "the condition stripe runs down the outer edge, beyond the icon and both header rows")
g_time = g_time + ADS_Config.SERVICE_POINTS.MANUAL_INSPECTION_EXPAND_MS
bars = {}
ADS_ServicePointHud.draw()
assert(stripe.alpha < 1 and widestOf(stripe.color).alpha == 1, "the focused result settles at full opacity")
if prevProfile ~= nil then
    prevProfile.getConsumableGrade = prevGetConsumableGrade
end
ADS_VehicleProfile = prevProfile
ADS_ServicePoints.getInspectionPointOffset = getInspectionPointOffset
-- In manual mode the centre marker is a back button, not the wheel; it returns to the wheel.
project = function(x, _, z)
    if x == 0 and z == 0 then return 0.5, 0.5 end
    return 0.7, 0.7
end
g_time = g_time + 1000
ADS_ServicePointHud.update(player, nil, true)
g_time = g_time + 1000
ADS_ServicePointHud.update(player, nil, true)
rendered = {}
ADS_ServicePointHud.draw()
assert(findRendered("servicePointWheel.dds") == nil and findRendered("workshop_collapse.dds") ~= nil,
    "manual mode shows a back marker instead of the inspection wheel")
local _, backBlock, backLabel = ADS_ServicePointHud.getFocus()
assert(backLabel ~= nil and backBlock == nil, "the back marker takes focus and is never locked")
assert(findRendered("workshop_collapse.dds").color[1] < 0.05 and findRendered("tractor_medium.dds").color[1] < 0.05,
    "Back and the main marker share the same dark icon on lime focus")
ADS_ServicePointHud.startAction(player)
projectedFluids = {}
g_time = g_time + 1000
ADS_ServicePointHud.update(player, nil, true)
g_time = g_time + 1000
ADS_ServicePointHud.update(player, nil, true)
assert(next(projectedFluids) == nil, "back leaves manual mode")
-- The wheel is usable again right away: it opens under the cursor and accepts a choice.
for _ = 1, 10 do g_time = g_time + 100; ADS_ServicePointHud.update(player, nil, true) end
rendered = {}
ADS_ServicePointHud.draw()
assert(findRendered("servicePointWheel.dds") ~= nil, "after back the wheel opens under the cursor")
project = function(x, _, z)
    if x == 0 and z == 0 then return 0.5, 0.5 - 0.092 end
    return 0.7, 0.7
end
for _ = 1, 10 do g_time = g_time + 100; ADS_ServicePointHud.update(player, nil, true) end
local _, _, wheelLabel = ADS_ServicePointHud.getFocus()
assert(wheelLabel == "ads_inspection_preshift",
    "after back a wheel option takes focus")
local selectsBefore = menuSounds["ui.radial.select"]
ADS_ServicePointHud.startAction(player)
assert(menuSounds["ui.radial.select"] == selectsBefore + 1,
    "after back a wheel option is clickable")
project = projectWheel
ADS_ServicePointHud.clear()
projectedFluids = {}
aimX, aimY = 0.5, 0.5
tick()
-- Large machines use their own size box, not a larger global tool radius.
vehicle.size = {width = 8, length = 18, height = 5, widthOffset = 1, lengthOffset = -2}
playerX, playerZ = 6, -2
aimX, aimY = 0.5, 0.5
ADS_ServicePointHud.clear()
tick(); tick(); tick()
assert(ADS_ServicePointHud.getFocus() == vehicle, "the center is reachable beside a wide combine")
-- Head-height presentation must not consume the body-relative use radius.
headY, bodyY, playerY, playerX = 2.5, 1, 0, 6.5
tick(); tick(); tick()
assert(ADS_ServicePointHud.getFocus() == vehicle,
    "the high central marker activates at 1.5 meters from a combine body")
playerX = 6.51
tick()
assert(ADS_ServicePointHud.getFocus() == nil,
    "the central marker does not activate beyond 1.5 meters from the body")
headY, bodyY, playerY = 1, 0, 0.8
playerX, playerZ = 1, 8
tick(); tick(); tick()
assert(ADS_ServicePointHud.getFocus() == vehicle, "a long vehicle center stays visible and reachable beyond the old display radius")
playerZ = 9.5
tick()
assert(ADS_ServicePointHud.getFocus() == nil, "the same reach limit still applies outside the body")
vehicle.size = {width = 2, length = 4, height = 2}
playerX, playerZ = 0, 5
tick()
assert(ADS_ServicePointHud.getFocus() == nil, "a compact vehicle does not inherit combine-sized reach")
playerX, playerZ = 0, 2
projectedFluids = {}
ADS_ServicePointHud.clear()
tick(); tick(); tick()
assert(next(projectedFluids) == nil, "clearing interaction state exits manual mode")
tick(); tick()
-- R-hold shortcut starts pre-shift Auto-inspect and opens the report on completion.
local reportShown = 0
local submitted = {}
ADS_PreShiftInspectionEvent = {send = function(v, key)
    assert(v == vehicle)
    submitted[#submitted + 1] = key
end}
ADS_InspectionDialog.show = function(v) if v == vehicle then reportShown = reportShown + 1 end end
ADS_Hud.setHandActivity, ADS_Hud.clearHandActivity = function() end, function() end
local remainingPoints = ADS_ServicePointHud.getRemainingPreShiftPointCount(vehicle)
assert(remainingPoints > 1, "the test vehicle has multiple points to inspect")
ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_POINT_MS = 100
assert(ADS_ServicePointHud.startPreShiftAutoInspect(vehicle, player),
    "R-hold pre-shift auto-inspect starts cleanly")
for _ = 1, remainingPoints - 1 do tick() end
assert(reportShown == 0, "the report waits for the last point")
do
    local oldProject = project
    project = function(x, _, z)
        if x == 0 and z == 0 then return 0.5, 0.5 end
        return 0.8, 0.5
    end
    rendered = {}
    ADS_ServicePointHud.draw()
    assert(findRendered("tractor_medium.dds") and findRendered("servicePointProgress.dds"),
        "automatic inspection retains the vehicle icon and shows progress")
    local inner, outer = vehicleRims()
    assert(inner and not outer, "progress replaces the outer rim only")
    local ring, dot
    for _, draw in ipairs(rendered) do
        if math.abs(draw.x + draw.width / 2 - 0.8) < 1e-6 then
            if draw.path:find("servicePointProgress.dds", 1, true) and draw.height > 0.05 then ring = true end
            if draw.path:find("servicePointMarker.dds", 1, true) and draw.height < 0.01 then dot = true end
        end
    end
    assert(ring and dot, "active auto-inspection stays full size among peripheral dots")
    project = oldProject
end
tick()
assert(reportShown == 1, "auto-inspect opens the report after 100 ms per point")
assert(#submitted == remainingPoints, "every finished pre-shift point submits one observation")
assert(ADS_ServicePointHud.getRemainingPreShiftPointCount(vehicle) == 0,
    "the completed scan leaves no unchanged points to recheck")
;(function()
    local oldImplementState, oldJoints = ADS_ImplementState, AttacherJoints
    dofile("scripts/core/ADS_ImplementState.lua")
    AttacherJoints = {JOINTTYPE_ATTACHABLEFRONTLOADER = 5}
    local key = "implementJointLubrication"
    local loader = {rootNode = 7, spec_AdvancedDamageSystemImplement = {
        implementCapabilities = {isTractorFrontLoader = true},
        consumables = {[key] = {level = 0.1}}
    }}
    function loader:getFullName() return "MX U410" end
    local attachment = {object = loader, jointDescIndex = 1}
    vehicle.spec_attacherJoints = {attacherJoints = {{jointType = 5}}, attachedImplements = {attachment}}
    local getOffset, getLevel = ADS_ServicePoints.getInspectionPointOffset, ADS_Consumables.getLubricationLevel
    local oldLocalToWorld, oldEvent = localToWorld, ADS_PreShiftInspectionEvent
    local loaderProjected, submittedLoader = false, nil
    ADS_ServicePoints.getInspectionPointOffset = function(target, point, ...)
        if point == key then
            assert(target == attachment.object, "attached marker geometry comes from the current loader")
            return {1, 1, 0}, {1, 1, 0}
        end
        return getOffset(target, point, ...)
    end
    local getLubricationOffset = ADS_ServicePoints.getLubricationPointOffset
    ADS_ServicePoints.getLubricationPointOffset = function(target, point, ...)
        if point == key then return ADS_ServicePoints.getInspectionPointOffset(target, point, ...) end
        return getLubricationOffset(target, point, ...)
    end
    ADS_Consumables.getLubricationLevel = function(target) return target.spec_AdvancedDamageSystemImplement.consumables[key].level end
    localToWorld = function(node, x, y, z)
        if node == 7 then loaderProjected = true end
        return oldLocalToWorld(node, x, y, z)
    end
    ADS_PreShiftInspectionEvent = {send = function(target, point)
        assert(point == key, "cached tractor points do not rescan")
        submittedLoader = target
    end}
    assert(ADS_ServicePointHud.getRemainingPreShiftPointCount(vehicle) == 1, "mounting a loader adds one inspection point")
    assert(ADS_ServicePointHud.startPreShiftAutoInspect(vehicle, player), "the loader point can start a tractor scan")
    tick(); tick()
    assert(loaderProjected, "pre-shift mode projects the mark in the loader's coordinates")
    assert(submittedLoader == loader, "a completed scan sends the real loader object")
    assert(ADS_ServicePointHud.getRemainingPreShiftPointCount(vehicle) == 0, "the current loader's reading is cached")
    local other = setmetatable({}, {__index = loader})
    attachment.object = other
    assert(ADS_ServicePointHud.getRemainingPreShiftPointCount(vehicle) == 1,
        "another loader with the same reading and model does not inherit the cached scan")
    local oldProject, oldX, oldZ = project, playerX, playerZ
    playerX, playerZ = 1, 0.7
    project = function(x, _, z)
        if x == 1 and z == 0 then return 0.5, 0.5 end
        return 0.7, 0.7
    end
    g_time = g_time + 500
    ADS_ServicePointHud.update(player, nil, true)
    local subject, block, label = ADS_ServicePointHud.getFocus()
    assert(subject == vehicle and block == nil and label == "ads_inspection_lubrication_loader",
        "the physical loader marker can be aimed at in the tractor's manual inspection")
    ADS_ServicePointHud.startAction(player)
    g_time = g_time + 100
    ADS_ServicePointHud.update(player, nil, true)
    assert(submittedLoader == other, "manual inspection submits the point on the replacement loader")
    project, playerX, playerZ = oldProject, oldX, oldZ
    attachment.object = nil
    assert(ADS_ServicePointHud.getRemainingPreShiftPointCount(vehicle) == 0, "detaching the loader removes its point")
    ADS_ServicePoints.getInspectionPointOffset, ADS_ServicePoints.getLubricationPointOffset = getOffset, getLubricationOffset
    ADS_Consumables.getLubricationLevel = getLevel
    localToWorld, ADS_PreShiftInspectionEvent = oldLocalToWorld, oldEvent
    vehicle.spec_attacherJoints = nil
    ADS_ImplementState, AttacherJoints = oldImplementState, oldJoints
end)()
ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_CACHE_ENABLED = false
assert(ADS_ServicePointHud.getRemainingPreShiftPointCount(vehicle) == remainingPoints,
    "disabling the cache counts every applicable point again")
ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_CACHE_ENABLED = true
ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_POINT_MS = 1000
-- The native cab interaction point may be distant or report infinity here.
vehicle.size = {width = 8, length = 18, height = 5, widthOffset = 1, lengthOffset = -2}
vehicle.getDistanceToNode = function() return math.huge end
playerX, playerZ = 1, 8
vehicle.startFieldVisualInspectionProcess = function(self)
    self.spec_AdvancedDamageSystem.fieldInspection = {isActive = true, elapsedTime = 0, duration = 1000}
    return true
end
ADS_Consumables.advanceFieldVisualInspection = function(self, dt)
    local inspection = self.spec_AdvancedDamageSystem.fieldInspection
    inspection.elapsedTime = inspection.elapsedTime + dt
    return inspection.elapsedTime, inspection.duration, inspection.elapsedTime >= inspection.duration
end
ADS_Consumables.completeFieldVisualInspection = function(self)
    self.spec_AdvancedDamageSystem.fieldInspection.isActive = false
end
ADS_Consumables.cancelFieldVisualInspection = function(self)
    self.spec_AdvancedDamageSystem.fieldInspection.isActive = false
end
ADS_Hud.setFieldInspectionActivity, ADS_Hud.clearFieldInspectionActivity = function() end, function() end
ADS_ServicePointHud.clear()
assert(ADS_PlayerInput.startInspection(vehicle), "direct field inspection still starts")
tick()
assert(ADS_PlayerInput.getInspectionProgress(vehicle) == 0.1,
    "an inspection continues beside a long combine even outside its cab interaction radius")
playerZ = 14
tick()
assert(ADS_PlayerInput.getInspectionProgress(vehicle) == nil,
    "walking beyond the body-relative inspection distance still cancels the process")
assert(ADS_Hud.lastToolNotice.kind == "stopped" and ADS_Hud.lastToolNotice.text == "ads_field_inspection_cancelled")
playerZ = 8
assert(ADS_PlayerInput.startInspection(vehicle), "hidden-marker inspection can restart")
for _ = 1, 10 do tick() end
assert(submitted[#submitted] == "", "hidden-marker timer submits a complete sweep")
ADS_PreShiftInspectionEvent = nil
-- The dismantle sector exposes only the two part anchors and a way back.
ADS_ServicePointHud.clear()
vehicle.size = {width = 2, height = 2, length = 4}
playerX, playerZ, aimX, aimY = 0, 1, 0.5, 0.5
local originalPointOffset = ADS_ServicePoints.getInspectionPointOffset
ADS_ServicePoints.getInspectionPointOffset = function(_, key)
    local offset = {key == "airFilter" and -0.5 or 0.5, 1, 0}
    return offset, offset
end
local present = {airFilter = true, battery = true}
ADS_Consumables.isConsumableInstalled = function(_, key) return present[key] end
local removed, removalBlock = {}, nil
ADS_ConsumablePack = {
    getDismantlePointBlockKey = function(_, _, key)
        return not present[key] and "ads_inspection_status_absent" or removalBlock
    end,
    requestDismantleToHand = function(target, key, atPoint)
        assert(target == vehicle and atPoint, "the point uses server-validated removal")
        removed[#removed + 1], present[key] = key, false
        return true
    end
}
project = projectWheel
for _ = 1, 5 do tick() end
aimAtChoice(5, #wheelLabels)
tick()
assert(select(3, ADS_ServicePointHud.getFocus()) == "ads_service_points_dismantle_parts")
ADS_ServicePointHud.startAction(player)
local projectedParts = {}
project = function(x, _, z)
    projectedParts[x .. ":" .. z] = true
    return x < 0 and 0.5 or 0.8, x < 0 and 0.5 or 0.8
end
for _ = 1, 5 do tick() end
assert(projectedParts["-0.5:0"] and projectedParts["0.5:0"] and projectedParts["0:0"],
    "dismantle mode projects both part points and the back marker")
local partPointCount = 0
for _ in pairs(projectedParts) do partPointCount = partPointCount + 1 end
assert(partPointCount == 3, "no fluid, lubrication or finding points in dismantle mode")
assert(select(3, ADS_ServicePointHud.getFocus()) == "ads_inspection_action_remove", "the point offers removal, not inspection")
removalBlock = "ads_part_install_engine_running"
tick(); ADS_ServicePointHud.startAction(player)
assert(#removed == 0, "unsafe removal is blocked")
removalBlock = nil
tick(); ADS_ServicePointHud.startAction(player)
-- Removal first fills the ring for DISMANTLE_HOLD_MS; looking away cancels it.
assert(#removed == 0, "removal waits for the hold")
assert(ADS_Config.SERVICE_POINTS.DISMANTLE_HOLD_MS >= 1000, "the hold lasts at least a second")
local holdStarted = g_time
g_time = holdStarted + ADS_Config.SERVICE_POINTS.DISMANTLE_HOLD_MS - 1
ADS_ServicePointHud.update(player, nil, true)
assert(#removed == 0, "nothing comes off before the hold ends")
do
    rendered = {}
    ADS_ServicePointHud.draw()
    local track, index = findRendered("servicePointProgress.dds")
    assert(track and track.color[1] < 0.08 and rendered[index + 1].color[2] > 0.7,
        "work progress uses a dark track and lime fill")
    assert(findRendered("consumables/airFilter.dds").color[1] > 0.85, "working icon stays light")
end
g_time = holdStarted + ADS_Config.SERVICE_POINTS.DISMANTLE_HOLD_MS
ADS_ServicePointHud.update(player, nil, true)
assert(removed[1] == "airFilter", "filter point removes only the air filter")
assert(#removed == 1, "one hold removes one part")
projectedParts = {}
for _ = 1, 3 do tick() end
assert(projectedParts["-0.5:0"] and projectedParts["0.5:0"], "absent part keeps its point visible")
rendered = {}
ADS_ServicePointHud.draw()
local missingIcon = assert(findRendered("consumables/airFilter.dds"))
assert(missingIcon.color[1] > missingIcon.color[2] and missingIcon.color[2] > missingIcon.color[3],
    "absent part keeps its cream icon")
assert(missingIcon.color[4] < 0.5, "absent part fades its icon like an empty slot")
local missingOutline, redOutline
for _, item in ipairs(rendered) do
    if item.path:find("servicePointFocus.dds", 1, true) and item.uv[1] == 256 and item.uv[2] == 0 then
        local r, g, bl = item.color[1], item.color[2], item.color[3]
        if r > 0.25 and math.abs(r - g) < 0.05 and math.abs(g - bl) < 0.05 then missingOutline = item end
        if r > 0.7 and g < 0.1 and bl < 0.1 then redOutline = item end
    end
end
assert(missingOutline and not redOutline, "absent part has a dashed grey outline; red is left to bad condition")
ADS_ServicePointHud.startAction(player)
assert(#removed == 1, "absent part cannot be removed twice")
project = function(x) return x > 0 and 0.5 or 0.8, x > 0 and 0.5 or 0.8 end
tick(); ADS_ServicePointHud.startAction(player)
g_time = g_time + ADS_Config.SERVICE_POINTS.DISMANTLE_HOLD_MS * 0.5
ADS_ServicePointHud.update(player, nil, true)
project = function(x) return x < 0 and 0.5 or 0.8, x < 0 and 0.5 or 0.8 end
ADS_ServicePointHud.update(player, nil, true)
g_time = g_time + ADS_Config.SERVICE_POINTS.DISMANTLE_HOLD_MS
ADS_ServicePointHud.update(player, nil, true)
assert(#removed == 1, "looking away cancels the hold")
project = function(x) return x > 0 and 0.5 or 0.8, x > 0 and 0.5 or 0.8 end
tick(); ADS_ServicePointHud.startAction(player)
g_time = g_time + ADS_Config.SERVICE_POINTS.DISMANTLE_HOLD_MS
ADS_ServicePointHud.update(player, nil, true)
assert(removed[2] == "battery", "battery point removes only the battery")
project = function(x) return x == 0 and 0.5 or 0.8, x == 0 and 0.5 or 0.8 end
tick(); ADS_ServicePointHud.startAction(player)
project = projectWheel
aimX, aimY = 0.5, 0.5
for _ = 1, 5 do tick() end
aimAtChoice(5, #wheelLabels)
tick()
assert(select(3, ADS_ServicePointHud.getFocus()) == "ads_service_points_dismantle_parts", "back restores the main wheel")
ADS_ServicePoints.getInspectionPointOffset = originalPointOffset
local openedHub
ADS_VehicleHubDialog = {show = function(target) openedHub = target end}
vehicle.getIsMotorStarted = function() return true end
aimAtChoice(3, #wheelLabels)
tick()
assert(select(3, ADS_ServicePointHud.getFocus()) == "ads_ingame_menu_header_vehicle")
rendered = {}
ADS_ServicePointHud.draw()
assert(findRendered("radial/vehicle.dds"), "the vehicle sector uses the icon of the fleet button")
ADS_ServicePointHud.startAction(player)
assert(openedHub == vehicle, "the hub opens for the aimed vehicle even with its engine running")
vehicle.getIsMotorStarted = nil
ADS_ServicePointHud.clear()
-- A new mission takes the stored choice, whichever way it was left.
ADS_Config.HUD.SHOW_SERVICE_POINTS = true
ADS_ServicePointHud.delete()
assert(ADS_ServicePointHud.getHandsEnabled() == true, "the next mission restores markers shown")
ADS_Config.HUD.SHOW_SERVICE_POINTS = false
ADS_ServicePointHud.delete()
assert(ADS_ServicePointHud.getHandsEnabled() == false, "the next mission restores markers hidden")

-- Hidden markers preserve direct pouring. Showing them again highlights only the matching filler.
ADS_Workshop = {canUseServiceTools = function() return true end}
ADS_Canisters = {
    isPartHandTool = function() return false end,
    getHeldPourKey = function(tool) return tool and tool.fluid end,
    getPourPointBlockKey = function() end
}
local canister = {fluid = "motorOil", getCarryingPlayer = function() return player end}
player.currentHandTool = canister
local oil = ADS_ServicePoints.getFluidAccessOffset(vehicle, "motorOil")
local coolant = ADS_ServicePoints.getFluidAccessOffset(vehicle, "coolant")
playerX, playerY, playerZ = oil[1], 0, oil[3] + 0.4
aimed = true
project = function(x, _, z)
    if x == oil[1] and z == oil[3] then return 0.5, 0.5 end
    return 0.8, 0.5
end
ADS_ServicePointHud.update(player, canister, true, canister.fluid)
assert(ADS_ServicePointHud.getPourTarget(canister) == vehicle, "aiming at the matching filler selects the vehicle")
rendered = {}
ADS_ServicePointHud.draw()
assert(#rendered == 0, "hidden mode also hides held-tool markers")
ADS_ServicePointHud.toggleHands()
ADS_ServicePointHud.update(player, canister, true, canister.fluid)
ADS_ServicePointHud.draw()
assert(findRendered("consumables/motorOil.dds") and not findRendered("consumables/coolant.dds"),
    "only the fluid in the tool is highlighted")
canister.fluid = "coolant"
ADS_ServicePointHud.update(player, canister, true, canister.fluid)
assert(ADS_ServicePointHud.getPourTarget(canister) == nil, "aiming at another fluid's filler cannot start a pour")
project = function(x, _, z)
    if x == coolant[1] and z == coolant[3] then return 0.5, 0.5 end
    return 0.8, 0.5
end
ADS_ServicePointHud.update(player, canister, true, canister.fluid)
assert(ADS_ServicePointHud.getPourTarget(canister) == vehicle, "retargeting the matching filler enables pouring")
playerZ = playerZ + ADS_Config.SERVICE_POINTS.FLUID_ACCESS.POUR_DISTANCE
assert(ADS_ServicePointHud.getPourTarget(canister) == nil, "looking at a filler from too far away cannot start a pour")

-- Selection uses the machine bounds, while a ratchet action still needs its own plug.
do
    local hud = ADS_ServicePointHud
    local oldRay, oldLookup, oldProject = RaycastUtil.raycastClosest, g_currentMission.getNodeObject, project
    local oldVehicles, oldSize = g_currentMission.vehicleSystem.vehicles, vehicle.size
    local oldCanAccess, oldOffset = ADS_ServicePoints.canAccess, ADS_ServicePoints.getDrainInteractionOffset
    local oldBlock, oldStart = ADS_ServicePoints.getDrainBlockKey, ADS_PlayerWorkshop.startDrainRatchet
    local ratchet = {typeName = "ADS_TEST.adsRatchet"}
    local other = {rootNode = 4, spec_AdvancedDamageSystem = {}, size = {width = 2, length = 2}}
    local direct, screenOffset, startCount = vehicle.rootNode, 0, 0
    local front, rear, otherPlug = {0, 0.8, 3}, {1, 0.8, -8}, {-1, 0.8, 3}
    local originalTransform = worldToLocal
    worldToLocal = function(node, x, y, z)
        if node == other.rootNode then return x + 3, y, z - 3 end
        return originalTransform(node, x, y, z)
    end
    vehicle.size = {width = 2, length = 14, lengthOffset = -3}
    g_currentMission.vehicleSystem.vehicles = {vehicle, other}
    g_currentMission.getNodeObject = function(_, node) return node == vehicle.rootNode and vehicle or other end
    RaycastUtil.raycastClosest = function() return direct end
    project = function(x) return 0.5 + x * 0.18 + screenOffset, 0.5, 0.5 end
    ADS_ServicePoints.canAccess = function(target) return target.authorized ~= false end
    ADS_ServicePoints.getDrainInteractionOffset = function(target, key)
        local offset
        if key == "motorOil" then offset = target == vehicle and front or otherPlug
        elseif key == "coolant" and target == vehicle then offset = rear end
        return offset, offset
    end
    ADS_ServicePoints.getDrainBlockKey = function() end
    ADS_PlayerWorkshop.startDrainRatchet = function() startCount = startCount + 1; return false end

    local function drawRatchet()
        g_time = g_time + ADS_Config.SERVICE_POINTS.NEARBY_LOOK_INTERVAL_MS
        hud.update(player, ratchet, true)
        rendered = {}
        hud.draw()
    end
    hud.clear()
    player.currentHandTool = ratchet
    playerX, playerY, playerZ = 0, 0.8, 3.5
    drawRatchet()
    assert(findRendered("consumables/motorOil.dds") and not findRendered("consumables/coolant.dds"),
        "the cone also folds the far plug of a pair")
    ADS_Config.HUD.SOFT_FOCUS_CONE = false
    drawRatchet()
    assert(findRendered("consumables/motorOil.dds") and findRendered("consumables/coolant.dds"),
        "both framed drain plugs draw while selecting a long machine at its front")
    do
        local oil, coolant = findRendered("consumables/motorOil.dds"), findRendered("consumables/coolant.dds")
        -- The camera turns after input and before the HUD pass.
        screenOffset, rendered = 0.06, {}
        hud.draw()
        assert(math.abs(findRendered("consumables/motorOil.dds").x - oil.x - 0.06) < 1e-6
            and math.abs(findRendered("consumables/coolant.dds").x - coolant.x - 0.06) < 1e-6,
            "focused and nearby markers follow the draw camera together")
        screenOffset, rendered = 1, {}
        hud.draw()
        assert(not findRendered("consumables/motorOil.dds"), "offscreen marker leaves no stale icon")
        screenOffset = 0
        local oldProject = project
        project = function(x) return 0.5 + x * 0.01, 0.5, x == 0 and 0.7 or 0.2 end
        rendered = {}
        hud.draw()
        local _, frontIndex = findRendered("consumables/coolant.dds")
        local _, rearIndex = findRendered("consumables/motorOil.dds")
        assert(frontIndex and rearIndex and frontIndex > rearIndex,
            "both round markers draw, with the nearer one over the focused rear marker")
        project = oldProject
        hud.draw()
    end
    assert(hud.getFocus() == vehicle, "the near plug is actionable")
    do
        local oldDrain, oldVolume, oldText = ADS_FieldDrain, ADS_Units.volume, g_i18n.getText
        local status, room = "spill", 0
        ADS_FieldDrain = {isActive = function() return false end, getCatchForecast = function() return status, 14, room end}
        ADS_Units.volume = function(n) return tostring(n) end
        g_i18n.getText = function(self, key)
            if key == "ads_drain_forecast_no_room" then return "%s of %s" end
            return oldText(self, key)
        end
        local function forecast()
            rendered, texts = {}, {}
            hud.draw()
            return assert(findRendered("servicePointStatus.dds"))
        end
        local risk = forecast()
        assert(risk.uv[1] == 0 and risk.color[2] > risk.color[3], "spill gets a warning triangle")
        status, room = "noRoom", 8
        g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
        assert(forecast().uv[1] == 0 and texts["8 of 14"], "partial catch keeps warning and free capacity")
        room = 6
        g_time = g_time + 16
        assert(forecast().color[4] == 1 and texts["6 of 14"], "changing readings do not replay entry")
        status, room = "cart", 20
        local ok = forecast()
        assert(ok.uv[1] == 128 and ok.color[2] > ok.color[1], "complete catch gets a green check")
        ADS_FieldDrain, ADS_Units.volume, g_i18n.getText = oldDrain, oldVolume, oldText
    end
    hud.startAction(player)
    assert(startCount == 1)

    direct, screenOffset = nil, 0.27
    drawRatchet()
    assert(findRendered("consumables/motorOil.dds") and findRendered("consumables/coolant.dds")
        and hud.getFocus() == nil, "the points stay in view when the player aims at empty space")
    screenOffset = -0.18
    drawRatchet()
    assert(findRendered("consumables/coolant.dds") and hud.getFocus() == nil,
        "an aimed distant plug has a marker but no focus")
    hud.startAction(player)
    assert(startCount == 1, "an aimed distant plug cannot start the tool")

    direct, screenOffset = other.rootNode, 0.18
    other.authorized = false
    drawRatchet()
    assert(findRendered("consumables/coolant.dds"), "another machine without access cannot take priority")
    other.authorized = true
    drawRatchet()
    assert(hud.getFocus() == other and not findRendered("consumables/coolant.dds"),
        "looking at another eligible machine takes priority over a retained target")

    hud.clear()
    direct, screenOffset = nil, 0
    drawRatchet()
    assert(hud.getFocus() == vehicle, "aiming through a gap at the plug can acquire a nearby machine")
    playerZ = 9
    drawRatchet()
    assert(not findRendered("consumables/motorOil.dds") and not findRendered("consumables/coolant.dds"),
        "the old machine loses its markers after the player leaves its bounds range")
    ADS_Config.HUD.SOFT_FOCUS_CONE = true

    hud.clear()
    RaycastUtil.raycastClosest, g_currentMission.getNodeObject, project = oldRay, oldLookup, oldProject
    g_currentMission.vehicleSystem.vehicles, vehicle.size = oldVehicles, oldSize
    ADS_ServicePoints.canAccess, ADS_ServicePoints.getDrainInteractionOffset = oldCanAccess, oldOffset
    ADS_ServicePoints.getDrainBlockKey, ADS_PlayerWorkshop.startDrainRatchet = oldBlock, oldStart
    worldToLocal = originalTransform
    player.currentHandTool = canister
end

-- A component zone cannot take focus through the open wheel of another zone.
do
    local impactWrench = {}
    local zones = {
        {id = "engine", definition = {}, components = {{id = "starterMotor"}}},
        {id = "drive", definition = {}, components = {{id = "gearbox"}}}
    }
    ADS_PlayerWorkshop.isImpactWrench = function(tool) return tool == impactWrench end
    ADS_Maintenance = {
        isServiceTargetRunning = function(target)
            return target.getIsMotorStarted ~= nil and target:getIsMotorStarted() == true
        end,
        getInspectionZones = function() return zones end,
        getInspectionZoneBlock = function() end,
        getConfirmedData = function() return {} end,
        getConfirmedComponentCoverage = function() return {level = 1} end,
        getOpenZoneInspectionScope = function() return nil end
    }
    ADS_WorkshopDialog = {getComponentStatusView = function() return {statusId = "normal"} end}
    ADS_ServicePoints.getInspectionZoneOffset = function(_, id)
        return {0.75, 1, id == "engine" and 0.25 or -0.25}
    end
    ADS_ServicePointHud.clear()
    player.currentHandTool = impactWrench
    playerX, playerY, playerZ = 0, 0, 1
    local function updateWrench()
        g_time = g_time + 200
        ADS_ServicePointHud.update(player, impactWrench, true)
    end
    aimY = 0.5
    project = function() return 0.5, aimY end
    updateWrench()
    aimY = 0.408
    updateWrench()
    assert(select(3, ADS_ServicePointHud.getFocus()) == "ads_spec_inspection_visual")
    ADS_ServicePointHud.startAction(player)

    local engineY = 0.5
    project = function(x, _, z)
        if x == 0.75 then return 0.5, z > 0 and engineY or engineY + 0.095 end
        return 0.8, 0.8
    end
    updateWrench()
    local _, blockKey, label = ADS_ServicePointHud.getFocus()
    assert(label == "ads_inspection_zone_engine")
    assert(blockKey == nil, "a previously covered zone stays available for a new performance measurement")
    engineY = 0.405 -- The drive marker sits under the reticle, inside the engine wheel.
    updateWrench()
    assert(select(3, ADS_ServicePointHud.getFocus()) == "ads_inspection_zone_engine",
        "an open component wheel keeps focus over an overlapping zone marker")
    engineY = 0.36 -- Outside the engine wheel, the drive marker is still in aiming range.
    updateWrench()
    assert(select(3, ADS_ServicePointHud.getFocus()) == "ads_inspection_zone_drive",
        "leaving the wheel allows the adjacent zone to take focus")
    do
        local oldY = engineY
        engineY, rendered = 0.30, {}
        ADS_ServicePointHud.draw()
        assert(not findRendered("components/starterMotor.dds") and findRendered("components/gearbox.dds"),
            "a peripheral wrench zone collapses while the selected wheel stays open")
        local function drawEngine(y, elapsed)
            engineY, rendered, g_time = y, {}, g_time + elapsed
            ADS_ServicePointHud.draw()
            return findRendered("components/starterMotor.dds")
        end
        local half = ADS_Config.SERVICE_POINTS.MENU_OPEN_MS / 2
        drawEngine(0.321, 0)
        local mid = assert(drawEngine(0.321, half))
        local full = assert(drawEngine(0.321, half))
        assert(mid.height < full.height and full.height == drawEngine(oldY, 0).height,
            "a wrench zone expands fully even if the camera stops just inside the cone")
        drawEngine(0.30, 0)
        assert(not drawEngine(0.30, half * 2), "the wrench zone finishes shrinking outside the cone")
        ADS_Config.HUD.SOFT_FOCUS_CONE, rendered = false, {}
        ADS_ServicePointHud.draw()
        assert(findRendered("components/starterMotor.dds"), "classic mode restores the other zone immediately")
        engineY, ADS_Config.HUD.SOFT_FOCUS_CONE = oldY, true
    end

    do
        local oldView, oldScope = ADS_WorkshopDialog.getComponentStatusView, ADS_Maintenance.getOpenZoneInspectionScope
        local inspected = {}
        zones[1].components[2] = {id = "alternator"}
        ADS_Maintenance.getOpenZoneInspectionScope = function() return inspected end
        ADS_WorkshopDialog.getComponentStatusView = function() return {statusId = "fault"} end
        local function refreshProblems()
            g_time, texts, rendered = g_time + 1100, {}, {}
            updateWrench()
            ADS_ServicePointHud.draw()
            return texts.ads_inspection_problem_points
        end
        assert(refreshProblems() and texts["1"], "a confirmed coolant warning follows the vehicle into wrench inspection")
        inspected.starterMotor, inspected.alternator = true, true
        assert(refreshProblems() and texts["2"], "two confirmed red components in one zone add one point")
        inspected.gearbox = true
        assert(refreshProblems() and texts["3"], "a second inspected zone adds one alert")
        ADS_WorkshopDialog.getComponentStatusView = oldView
        assert(refreshProblems() and texts["1"], "a fresh healthy report removes only the zone alerts")
        ADS_Maintenance.getOpenZoneInspectionScope = oldScope
        zones[1].components[2] = nil
        refreshProblems()
    end

    -- The mounted boom is a separate scan target inside the tractor's wrench session.
    do
        local boom = {rootNode = 7, spec_AdvancedDamageSystemImplement = {}}
        local oldWork = ADS_PlayerWorkshop.setLocalInspectionWork
        ADS_PlayerWorkshop.setLocalInspectionWork = function(target) ADS_PlayerWorkshop.localInspectionWork = target end
        local active, observed, submitted, carrierSubmitted = boom, nil, nil, false
        local showLoaderMarker = true
        local carrierZones = zones
        local oldEvent, oldOffset = ADS_InspectionZoneEvent, ADS_ServicePoints.getInspectionZoneOffset
        local oldZones, oldView = ADS_Maintenance.getInspectionZones, ADS_WorkshopDialog.getComponentStatusView
        ADS_Maintenance.getWorkshopFrontLoader = function(target) if target == vehicle then return active end end
        ADS_Maintenance.getInspectionZones = function(target)
            if target == vehicle then return carrierZones end
            assert(target == active)
            return {{id = "workEquipment", definition = {}, components = {{id = "workEquipmentPinsBushings"}}}}
        end
        ADS_ServicePoints.getInspectionZoneOffset = function(target, id)
            if id ~= "workEquipment" then return oldOffset(target, id) end
            assert(target == active, "the hinge belongs to the mounted loader")
            if showLoaderMarker then return {1, 1, 0} end
        end
        ADS_WorkshopDialog.getComponentStatusView = function(target, report, id)
            if id == "workEquipmentPinsBushings" then observed = target end
            return oldView(target, report, id)
        end
        ADS_Maintenance.getInspectionZoneScan = function(target, id)
            if target == vehicle then
                assert(id == "engine")
                return {duration = 300, steps = {{componentId = "starterMotor", finishMs = 300}}}
            end
            assert(target == active and id == "workEquipment")
            return {duration = 300, steps = {{componentId = "workEquipmentPinsBushings", finishMs = 300}}}
        end
        ADS_InspectionZoneEvent = {send = function(target, id, level, count)
            if target == vehicle then
                assert(id == "engine" and level == 1 and count == 1)
                carrierSubmitted = true
                return
            end
            assert(id == "workEquipment" and level == 1 and count == 1)
            submitted = target
        end}
        project = function(x)
            if x == 1 then return 0.5, 0.5 end
            return 0.8, 0.8
        end
        updateWrench()
        assert(observed == boom, "HUD reads component condition from the boom")
        assert(select(3, ADS_ServicePointHud.getFocus()) == "ads_inspection_zone_workEquipment")
        ADS_ServicePointHud.startAction(player)
        updateWrench()
        do
            rendered = {}
            ADS_ServicePointHud.draw()
            local small, large = false, false
            for _, glyph in ipairs(rendered) do
                if glyph.path:find("servicePointProgress.dds", 1, true) and glyph.color[2] > 0.7 then
                    if glyph.height < 0.06 then small = true else large = true end
                end
            end
            assert(small and large, "the current component and its zone each show scan progress")
        end
        active = {rootNode = 8, spec_AdvancedDamageSystemImplement = {}}
        updateWrench()
        assert(not submitted and observed == active, "a swap cancels the reading and refreshes the zone")
        ADS_ServicePointHud.startAction(player)
        updateWrench()
        updateWrench()
        assert(submitted == active, "a fresh scan sends the current loader, not its tractor")
        active = nil
        updateWrench()
        assert(select(3, ADS_ServicePointHud.getFocus()) ~= "ads_inspection_zone_workEquipment",
            "an open wheel releases focus on detachment")
        active, carrierZones = boom, {}
        local hud, oldZone = ADS_ServicePointHud, ADS_PlayerWorkshop.getWorkZone
        local oldBox, oldCase = ADS_VehicleToolBox, ADS_ToolCase
        ADS_VehicleToolBox = {isLocker = function() return false end, getHeldItem = function() end}
        ADS_ToolCase = {getAimedCase = function() end, getMarker = function() end}
        ADS_PlayerWorkshop.getWorkZone = function() return 5 end
        project = function() return 0.5, 0.586 end
        submitted = nil
        updateWrench()
        updateWrench()
        hud.updateCase(player)
        assert(hud.getCaseChoice(player) == "ads_wrench_auto_inspect", "the new loader zone can be auto-inspected")
        hud.selectCaseChoice(player)
        local oldBlock = ADS_Maintenance.getInspectionZoneBlock
        local loaderBlockChecks = 0
        local function busyLoaderBlock(target)
            if target == active then
                loaderBlockChecks = loaderBlockChecks + 1
                return "ads_ws_work_status_active"
            end
        end
        ADS_Maintenance.getInspectionZoneBlock = busyLoaderBlock
        updateWrench()
        updateWrench()
        assert(not submitted, "auto-inspection stops when the loader becomes busy")

        -- With no other pending work, the pill shows why the scan cannot start.
        local oldFilterOffset = ADS_ServicePoints.getFilterOffset
        local oldPointOffset = ADS_ServicePoints.getInspectionPointOffset
        local oldFluidOffset = ADS_ServicePoints.getInspectionFluidOffset
        ADS_ServicePoints.getFilterOffset = function() end
        ADS_ServicePoints.getInspectionPointOffset = function() end
        ADS_ServicePoints.getInspectionFluidOffset = function() end
        hud.updateCase(player)
        local checked = loaderBlockChecks
        g_time = g_time + 1
        hud.updateCase(player)
        assert(loaderBlockChecks == checked, "consecutive frames reuse the loader eligibility check")
        texts = {}
        hud.draw()
        assert(texts.ads_wrench_auto_inspect and texts.ads_ws_work_status_active,
            "a busy loader is explained on the disabled Auto-inspect pill")
        assert(hud.getCaseChoice(player) == nil, "the disabled pill is not an input action")
        hud.selectCaseChoice(player)
        hud.updateCase(player)
        assert(hud.getCaseChoice(player) == nil and not submitted,
            "clicking the disabled pill does not start a scan")

        ADS_Maintenance.getInspectionZoneBlock = oldBlock
        showLoaderMarker = false
        updateWrench()
        hud.updateCase(player)
        texts = {}
        hud.draw()
        assert(hud.getCaseChoice(player) == nil and texts.ads_service_point_unavailable,
            "a loader with no usable zone marker also shows an unavailable pill")

        ADS_Maintenance.getInspectionZoneBlock = busyLoaderBlock
        showLoaderMarker = true
        carrierZones = {zones[1]}
        for i = 1, 3 do updateWrench() end
        hud.updateCase(player)
        assert(hud.getCaseChoice(player) == "ads_wrench_auto_inspect",
            "a carrier zone remains scannable while the loader is busy")
        hud.selectCaseChoice(player)
        updateWrench()
        updateWrench()
        assert(carrierSubmitted and not submitted, "the scan completes the carrier zone and skips the busy loader")

        carrierZones = {}
        ADS_ServicePoints.getFilterOffset = oldFilterOffset
        ADS_ServicePoints.getInspectionPointOffset = oldPointOffset
        ADS_ServicePoints.getInspectionFluidOffset = oldFluidOffset
        ADS_Maintenance.getInspectionZoneBlock = oldBlock
        for i = 1, 3 do updateWrench() end
        hud.updateCase(player)
        hud.selectCaseChoice(player)
        for i = 1, 30 do
            updateWrench()
            if submitted ~= nil then break end
        end
        assert(submitted == active, "auto-inspection also submits the loader's own components")
        ADS_PlayerWorkshop.getWorkZone, ADS_VehicleToolBox, ADS_ToolCase = oldZone, oldBox, oldCase
        ADS_InspectionZoneEvent, ADS_ServicePoints.getInspectionZoneOffset = oldEvent, oldOffset
        ADS_Maintenance.getInspectionZones, ADS_WorkshopDialog.getComponentStatusView = oldZones, oldView
        ADS_Maintenance.getWorkshopFrontLoader, ADS_Maintenance.getInspectionZoneScan = nil, nil
        ADS_PlayerWorkshop.setLocalInspectionWork = oldWork
    end

    ADS_PlayerWorkshop.getRunningSelfServiceOrder = function() end
    ADS_ServicePointHud.clear()
    local motorStarted = true
    vehicle.getIsMotorStarted = function() return motorStarted end
    aimX, aimY = 0.5, 0.5
    project = function() return aimX, aimY end
    updateWrench()
    aimAtChoice(4, 6)
    updateWrench()
    local _, repairBlock, repairLabel = ADS_ServicePointHud.getFocus()
    assert(repairLabel == "ads_ws_detail_repair", "the wrench repair sector is selected")
    assert(repairBlock == "ads_part_install_engine_running", "the repair sector requires the engine to be stopped")

    motorStarted = false
    updateWrench()
    assert(select(2, ADS_ServicePointHud.getFocus()) == nil, "stopping the engine unlocks the repair sector")
    motorStarted = true
    ADS_ServicePointHud.startAction(player)
    updateWrench()
    assert(select(3, ADS_ServicePointHud.getFocus()) == "ads_ws_detail_repair",
        "starting the engine between HUD updates still prevents entering repair mode")

    motorStarted = false
    ADS_ServicePointHud.startAction(player)
    project = function(x, _, z)
        if x == 0.75 and z > 0 then return 0.5, 0.5 end
        return 0.8, 0.8
    end
    updateWrench()
    assert(select(3, ADS_ServicePointHud.getFocus()) == "ads_inspection_zone_engine",
        "repair zones are available after stopping the engine")

    -- A zone moved in the point editor keeps its side but has no automatic
    -- approach. The machine's own body must not hide it in repair mode.
    do
        local oldRaycast, oldOffset = raycastAll, ADS_ServicePoints.getInspectionZoneOffset
        local oldLookup, blocker = g_currentMission.getNodeObject, vehicle.rootNode
        g_currentMission.getNodeObject = function(_, node) return node == vehicle.rootNode and vehicle or nil end
        raycastAll = function(_, _, _, _, _, _, _, callback, probe) probe[callback](probe, blocker) end
        local oldParent, zoneOffset = getParent, nil
        getParent = function() return 0 end
        ADS_ServicePoints.getInspectionZoneOffset = function(_, id)
            if id == "engine" then return zoneOffset, zoneOffset end
        end
        local function focusedZone()
            updateWrench()
            return select(3, ADS_ServicePointHud.getFocus()) == "ads_inspection_zone_engine"
        end
        for _, moved in ipairs({
            {0.75, 1, 0.25, exteriorSide = 1, edited = true},
            {0.75, 1, 0.25, onBodyPanel = true, edited = true}
        }) do
            zoneOffset, blocker = moved, vehicle.rootNode
            assert(focusedZone(), "a moved point stays visible through its own machine")
            blocker = 999
            assert(not focusedZone(), "a foreign obstacle still hides a moved point")
        end
        blocker = vehicle.rootNode
        zoneOffset = {0.75, 1, 0.25, onBodyPanel = true}
        assert(not focusedZone(), "an automatic panel marker is still hidden by the body")
        raycastAll, ADS_ServicePoints.getInspectionZoneOffset = oldRaycast, oldOffset
        g_currentMission.getNodeObject, getParent = oldLookup, oldParent
    end
    -- Place the vehicle's normal Cancel work button over the bottom bolt.
    -- The case action updates before the wrench, just as in ADS_PlayerInput.
    do
        local hud, workshop = ADS_ServicePointHud, ADS_PlayerWorkshop
        local oldBox, oldCase = ADS_VehicleToolBox, ADS_ToolCase
        local oldFarm, oldManager = g_currentMission.getFarmId, FarmManager
        local oldStatus = ADS_WorkshopDialog.getComponentStatusView
        local order = {id = 32, status = "running", procedures = {{type = "dismantle", targetId = "starterMotor"}}}
        local view = {vehicle = vehicle, componentId = "starterMotor", mode = "dismantle", bolts = {}}
        for i = 1, 8 do view.bolts[i] = {status = "pending", greenMin = 0.4, greenMax = 0.7} end
        local active, owner, cancelled, automatic = false, 1
        ADS_Maintenance.WORK_ORDER_STATUS = {RUNNING = "running"}
        ADS_Maintenance.PROCEDURE_TYPES = {DISMANTLE_COMPONENT = "dismantle", INSTALL_COMPONENT = "install",
            REPAIR_COMPONENT = "repair"}
        ADS_Maintenance.getInspectionZoneId = function(id) if id == "starterMotor" then return "engine" end end
        ADS_WorkshopDialog.getComponentStatusView = function() return {statusId = "normal", color = {1, 1, 1}} end
        ADS_WorkshopDialog.cancelWorkOrderNow = function(target, _, id)
            assert(target == vehicle and cancelled == nil)
            cancelled = id
            return true
        end
        ADS_Workshop.getServiceFarmId = function() return owner end
        FarmManager, g_currentMission.getFarmId = {SPECTATOR_FARM_ID = 0}, function() return 1 end
        ADS_ToolCase = {getAimedCase = function() end, getMarker = function() end}
        ADS_VehicleToolBox = {isLocker = function() return false end, getHeldItem = function() end}
        vehicle.getWorkOrder = function() return order end
        workshop.getRunningSelfServiceOrder = vehicle.getWorkOrder
        workshop.isMiniGameActive = function() return active end
        workshop.getMiniGameConfig = function() return ADS_Config.MAINTENANCE.PLAYER_WORKSHOP.MINIGAME end
        workshop.getMiniGameView = function() if active then return view end end
        workshop.setMiniGameAimedBolt = function(i) view.aimedIndex = i end
        workshop.setMiniGameSeatAimed = function(aim) view.seatAimed = aim end
        workshop.requestAutoDismantle = function(target, enabled) assert(enabled); automatic = target end
        local zoneY = 0.606
        project = function(x, _, z)
            if x == 0.75 then return 0.5, z > 0 and zoneY or 0.5 end
            return 0.5, 0.586
        end
        local function frame()
            hud.updateCase(player)
            updateWrench()
            rendered, texts, bars = {}, {}, {}
            hud.draw()
        end
        frame()
        frame()
        assert(hud.getCaseChoice(player) == "ads_ws_cancel_work" and findRendered("gearbox.dds")
            and findRendered("workshop_collapse.dds"))
        do
            local danger = assert(findRendered("workshop_status_fault.dds"))
            assert(danger.color[1] < 0.05, "focused cancellation uses dark ink")
            local coral = false
            for _, rect in ipairs(bars) do
                if rect.color[1] == 0.90 and rect.color[2] == 0.23 and rect.color[3] == 0.16 then coral = true end
            end
            assert(coral, "the current work can be cancelled with a coral action button")
        end
        active = true
        assert(hud.getCaseChoice(player) == nil, "the previous case action is disabled as soon as manual work starts")
        hud.selectCaseChoice(player)
        frame()
        assert(view.aimedIndex == 5 and not cancelled and not hud.clickMiniGameAction())
        assert(hud.getFocus() == nil and not findRendered("gearbox.dds") and findRendered("repairHexNut.dds"))
        assert(not texts.ads_parts_button and not findRendered("workshop_collapse.dds"))
        do
            local function gaugeBands(low, high, danger)
                local green = assert(widestOf({0.25, 0.54, 0.125}))
                local red = assert(widestOf({0.57, 0.13, 0.09}))
                local width = red.width / (1 - danger)
                assert(math.abs(green.width - width * (high - low)) < 1e-8)
                assert(math.abs(red.x - green.x - width * (danger - low)) < 1e-8)
                assert(green.y > texts["ads_minigame_auto_" .. view.mode].y + 0.02,
                    "the tolerance band stays clear of the automatic action")
            end
            view.gauge, view.bolts[1].status = 0.70, "removed"
            -- A projected anchor moves by fractions of a pixel. Simulate the HUD's
            -- floor-snapped rectangle origins and sample down the centre of all three fills.
            do
                local rect, oldW, oldH, oldY = drawFilledRect, g_screenWidth, g_screenHeight, zoneY
                local covered
                drawFilledRect = function(x, y, w, h, r, g, b, a)
                    if r == 0.012 and g == 0.015 and b == 0.014 and x < 0.5 and x + w > 0.5 then
                        local first = math.floor(y / (1 / g_screenHeight))
                        for line = first, first + math.floor(h * g_screenHeight + 0.5) - 1 do
                            assert(not covered[line], "overlapping manual work panel rows")
                            covered[line] = true
                        end
                    end
                end
                for _, height in ipairs({1440, 1080, 2160}) do
                    g_screenWidth, g_screenHeight = height * 16 / 9, height
                    for phase = 0, 9 do
                        zoneY, covered = oldY + phase * 0.1 / height, {}
                        frame()
                        local runs = 0
                        for line in pairs(covered) do
                            if not covered[line - 1] then runs = runs + 1 end
                        end
                        assert(runs == 3, "gauge and both buttons must have unbroken fills at " .. height .. "p")
                    end
                end
                drawFilledRect, g_screenWidth, g_screenHeight, zoneY = rect, oldW, oldH, oldY
            end
            frame()
            gaugeBands(0.4, 0.7, 0.7)
            assert(findRendered("repairNodeCheck.dds"), "completed bolts use a check mark")
            assert(widestOf({0.33, 0.72, 0.20}), "the upper torque limit is still inside tolerance")
            view.gauge = 0.71
            frame()
            assert(widestOf({1, 0.46, 0.38}), "overtorque changes the gauge accent")
            view.mode, order.procedures[1].type = "repair", "repair"
            view.adjustIndex, view.repairZoneMin, view.repairZoneMax, view.repairRedThreshold = 5, 0.31, 0.48, 0.82
            local node = view.bolts[5]
            node.inspected, node.faulty, node.holdProgress = true, true, 0.35
            view.gauge = 0.82
            frame()
            gaugeBands(0.31, 0.48, 0.82)
            assert(findRendered("repairNodeExclam.dds") and widestOf({1, 0.46, 0.38}))
            local hold = widestOf({0.33, 0.72, 0.20})
            assert(hold and math.abs(hold.width / widestOf({0.08, 0.09, 0.08}).width - 0.35) < 1e-8,
                "adjustment hold time is independent of the needle")
            view.mode, order.procedures[1].type, view.phase = "install", "install", "seat"
            view.adjustIndex, view.gauge, view.seatState, view.seatRingDiam = nil, 0, "active", 0.322
            view.seatZoneStep = 5
            frame()
            local stop = assert(texts.ads_minigame_action_seat_stop)
            local ring = assert(findRendered("seatMoveRing.dds"))
            assert(ring.y > stop.y + 0.02 and ring.height == view.seatRingDiam)
            local zone = assert(findRendered("seatTargetZone.dds"))
            assert(zone.uv[1] == 256 and zone.uv[2] == 256, "the current seating tolerance selects its atlas tile")
            view.seatRingDiam, view.seatInZone = 0.14, true
            frame()
            assert(texts.ads_minigame_action_seat_stop.y == stop.y, "seating controls stay still while the ring moves")
            view.seatState, view.seatInZone, view.phase = "ready", false, "bolts"
            view.nextBoltIndex, view.gauge = 5, 0.57
            view.feedbackKey, view.feedbackKind, view.feedbackAlpha = "ads_minigame_feedback_perfect", "perfect", 1
            frame()
            local firstY = assert(texts.ads_minigame_feedback_perfect).y
            assert(firstY > zoneY + 0.106 + 0.02, "result clears the top of the bolt ring")
            local activeCount, dimCount = 0, 0
            for _, item in ipairs(rendered) do
                if item.path:find("repairHexNut.dds", 1, true) then
                    if item.color[4] < 0.5 then dimCount = dimCount + 1
                    elseif item.color[1] < 0.05 then activeCount = activeCount + 1 end
                end
            end
            assert(activeCount == 1 and dimCount == 6, "only the next cross-pattern bolt is highlighted")
            g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
            frame()
            assert(texts.ads_minigame_feedback_perfect.y > firstY, "the same feedback rises once")
            view.feedbackKey, view.feedbackKind, view.feedbackAlpha = nil, nil, 0
            view.nextBoltIndex, view.gauge = nil, 0
            view.bolts[1].status = "pending"
            node.inspected, node.faulty, node.holdProgress = nil, nil, nil
        end
        for _, mode in ipairs({"dismantle", "install", "repair"}) do
            view.mode, order.procedures[1].type = mode, mode
            view.phase = mode == "install" and "seat" or "bolts"
            zoneY = 0.5
            frame()
            if mode == "install" then assert(view.seatAimed, "seating keeps the central target") end
            local key = "ads_minigame_auto_" .. mode
            local auto, cancel = assert(texts[key]), assert(texts.ads_ws_cancel_work)
            assert(cancel.y < auto.y - 0.03 and auto.y < zoneY - 0.106, "separate rows below the bolt ring")
            zoneY = 1 - auto.y
            frame()
            assert(hud.getMiniGameAction() == key and hud.clickMiniGameAction() and automatic == vehicle)
            automatic = nil
            zoneY = 1 - cancel.y
            frame()
            assert(hud.getMiniGameAction() == "ads_ws_cancel_work" and not view.aimedIndex and not view.seatAimed)
            order.id = order.id + 1
            assert(hud.clickMiniGameAction() and cancelled == order.id - 1, "cancel only the displayed order")
            cancelled = nil
        end
        zoneY = 0.606
        frame()
        assert(view.aimedIndex == 5 and not hud.clickMiniGameAction(), "moving back to the ring leaves no stale button")
        owner = 2
        frame()
        frame()
        assert(not texts.ads_ws_cancel_work and not hud.clickMiniGameAction() and texts.ads_minigame_auto_repair)
        active, owner = false, 1
        frame()
        frame()
        assert(hud.getCaseChoice(player) == "ads_ws_cancel_work" and findRendered("gearbox.dds"),
            "ordinary markers and cancellation return after leaving manual work")
        ADS_VehicleToolBox, ADS_ToolCase = oldBox, oldCase
        g_currentMission.getFarmId, FarmManager = oldFarm, oldManager
        ADS_WorkshopDialog.getComponentStatusView, ADS_WorkshopDialog.cancelWorkOrderNow = oldStatus, nil
        ADS_Workshop.getServiceFarmId, vehicle.getWorkOrder = nil, nil
        workshop.getRunningSelfServiceOrder = function() end
        workshop.isMiniGameActive, workshop.getMiniGameView, workshop.requestAutoDismantle = nil, nil, nil
        workshop.getMiniGameConfig = nil
        workshop.setMiniGameSeatAimed, workshop.setMiniGameAimedBolt = nil, nil
    end
    ADS_ServicePointHud.clear()
    aimX, aimY = 0.5, 0.5
    project = function() return aimX, aimY end
    updateWrench()
    aimAtChoice(6, 6)
    motorStarted = true
    updateWrench()
    local _, preShiftBlock, preShiftLabel = ADS_ServicePointHud.getFocus()
    assert(preShiftLabel == "ads_inspection_preshift", "the wrench wheel offers pre-shift inspection")
    assert(preShiftBlock == "ads_field_inspection_engine_must_be_stopped",
        "pre-shift inspection with the wrench requires the engine to be stopped")
    assert(not ADS_ServicePointHud.startPreShiftAutoInspect(vehicle, player))
    assert(ADS_Hud.lastToolNotice.kind == "warning" and ADS_Hud.lastToolNotice.text == preShiftBlock)
    vehicle.getIsMotorStarted = nil
end

-- The held drain hose keeps its own pickup marker as a return target, even
-- with bare-hand markers disabled. Its click returns instead of opening it.
do
    local hose = {}
    local spec = {vehicle = vehicle, key = "motorOil"}
    local returned = 0
    function hose:getCarryingPlayer() return player end
    ADS_DrainHose = {
        getSpec = function(tool) return tool == hose and spec or nil end,
        hasHoses = function(target) return target == vehicle end,
        getOffset = function(_, key) if key == "motorOil" then return {0, 1, 0} end end,
        getReturnBlockKey = function() end,
        handleReturnInput = function(owner, value)
            if owner:getHeldHandTool() ~= hose then return false end
            if value > 0 then returned = returned + 1 end
            return true
        end
    }
    ADS_DrainHoseEvent = {send = function(target, key, action)
        assert(target == vehicle and key == "motorOil" and action == "return")
        returned = returned + 1
    end}
    ADS_ServicePoints.canAccess = function() return true end
    ADS_Config.HUD.SHOW_SERVICE_POINTS = false
    ADS_Canisters.isCanisterHandTool = function() return false end
    player.currentHandTool = hose
    playerX, playerY, playerZ, headY = 0, 0.8, 1, 1.6
    aimed = true
    local hoseX = 0.575
    project = function() return hoseX, 0.5 end
    ADS_ServicePointHud.clear()
    for i = 1, 3 do
        g_time = g_time + 200
        ADS_ServicePointHud.update(player, hose, true)
    end
    local period = ADS_Config.SERVICE_POINTS.OUTLINE_PULSE_PERIOD_MS
    local function wave(elapsed)
        g_time = g_time + elapsed
        rendered = {}
        ADS_ServicePointHud.draw()
        return findRendered("servicePointRing.dds")
    end
    local start = assert(wave(0))
    local middle = assert(wave(period / 2))
    assert(middle.height > start.height and middle.color[4] < start.color[4], "tool wave grows and fades")
    assert(not wave(period / 4) and wave(period / 4), "quiet interval before the next wave")
    hoseX = 0.5
    ADS_ServicePointHud.update(player, hose, true)
    assert(ADS_ServicePointHud.isDrainHoseReturnFocused(hose) and not ADS_ServicePointHud.isDrainHoseReturnFocused({}))
    local target, block, label = ADS_ServicePointHud.getFocus()
    assert(target == vehicle and block == nil and label == "ads_drain_hose_return",
        "the held hose shows its return marker")
    rendered = {}
    ADS_ServicePointHud.draw()
    local function hoseFocus()
        local fill = assert(findRendered("servicePointMarker.dds"))
        local arc
        for _, draw in ipairs(rendered) do
            if draw.path:find("servicePointFocus.dds", 1, true) and draw.uv[1] == 0 and draw.uv[2] == 256 then
                arc = draw
            end
        end
        assert(arc and fill.color[2] > fill.color[1] and fill.color[3] < 0.1, "focused hose has lime fill and focus arc")
        assert(not findRendered("servicePointRing.dds"), "focused hose emits no wave")
        return fill.height, arc.color[4], fill.color[2]
    end
    local initial, initialOpacity, initialGreen = hoseFocus()
    wave(ADS_Config.SERVICE_POINTS.MENU_OPEN_MS)
    local height, opacity, green = hoseFocus()
    assert(initialGreen < green and green > 0.7 and initialOpacity < opacity and opacity == 1,
        "the hose takes focus immediately and reaches full brightness with its arc")
    assert(math.abs(height / initial - 1.12) < 0.001, "focus grows by 12% over the menu transition")
    g_time = g_time + ADS_Config.SERVICE_POINTS.OUTLINE_PULSE_PERIOD_MS / 2
    rendered = {}
    ADS_ServicePointHud.draw()
    local settled, steady = hoseFocus()
    assert(settled == height and steady == opacity, "focus stays steady after the entry animation")
    assert(ADS_ServicePointHud.handleDrainHoseClick(hose) and returned == 1,
        "the primary click on that marker returns the matching hose")
    g_time = g_time + 100
    PlayerInputComponent.update(input, 100)
    assert(events.inspection.active, "the existing R action stays active with the hose held")
    events.inspection.callback(1, inspectionBinding)
    assert(returned == 2, "R reaches the hose return action")
    ADS_ServicePointHud.clear()
end
-- World pickup points reuse firm-grip eligibility and requests. The reticle
-- can select a projected point without hitting the object's pickup collider.
do
    dofile("scripts/items/ADS_Canisters.lua")
    dofile("scripts/items/ADS_GreaseBox.lua")
    dofile("scripts/items/ADS_VehicleToolBox.lua")
    VehiclePropertyState = {OWNED = 1, SHOP_CONFIG = 2}
    CollisionFlag.DYNAMIC_OBJECT = 32
    MathUtil = {vector3Length = function(x, y, z) return math.sqrt(x*x + y*y + z*z) end}
    function fileExists(path)
        local file = io.open(path, "rb")
        if file == nil then return false end
        file:close()
        return true
    end
    ADS_Workshop = {canUseServiceTools = function(item) return item.access ~= false end}

    local canisters = {rootNode = 101, cargo = "canister", count = 4, x = 0}
    local filters = {rootNode = 102, cargo = "airFilter", count = 3, x = 0.4}
    local batteries = {rootNode = 103, cargo = "battery", count = 1, x = 0.8}
    local box = {rootNode = 104, x = 1.2, getFillUnitFillLevel = function() return 400 end,
        ["spec_ADS_TEST.adsGreaseBox"] = {gramsPerCartridge = 400, slotCount = 5}}
    local distant = {rootNode = 105, cargo = "canister", count = 3, x = 2.5}
    local loose = {rootNode = 106, x = -0.5, loose = true, cargo = "battery"}
    local items = {canisters, filters, batteries, box, distant, loose}
    local byNode = {}
    for _, item in ipairs(items) do byNode[item.rootNode] = item end
    ADS_ConsumablePack = {
        isPack = function(item) return item ~= nil and item.cargo ~= nil end,
        isExtractablePallet = function(item) return item.count ~= nil and item.count > 0 end,
        isGrippable = function(item) return item.loose == true end,
        isCanisterPallet = function(item) return item.cargo == "canister" end,
        getPartTargetId = function(item) return item.cargo end,
        getPartState = function(item) return {targetId = item.cargo} end
    }
    g_currentMission.getNodeObject = function(_, node) return byNode[node] end
    getWorldTranslation = function(node)
        if byNode[node] ~= nil then return byNode[node].x, 0, 0 end
        if node == player.rootNode then return 0, 0, 0 end
        return 0, 1.6, 1
    end
    getParent = function() return 0 end
    local scans = 0
    overlapSphere = function(_, _, _, radius, callback, target)
        assert(radius == 1.5)
        scans = scans + 1
        for _, item in ipairs(items) do target[callback](target, item.rootNode) end
        target[callback](target, filters.rootNode)
    end
    local wall = false
    raycastAll = function(_, _, _, _, _, _, _, callback, probe)
        if wall then probe[callback](probe, 999) end
    end
    local aimedX = filters.x
    project = function(x) return 0.5 + (x - aimedX) * 0.15, 0.5, 0.5 end
    local requests = {}
    ADS_CanisterEvent = {sendGripRequest = function(item) requests[#requests + 1] = item end}
    player.currentHandTool = hands
    local hud = ADS_ServicePointHud
    hud.clear(true)
    if hud.getHandsEnabled() then hud.toggleHands() end
    hud.updatePickupPoints(player)
    rendered = {}
    hud.draw()
    assert(#rendered == 0 and hud.getPickupFocus(player) == nil and scans == 0,
        "hidden pickup points neither scan nor intercept clicks")
    local oldSkid, oldBox = ADS_FieldServiceSkid, ADS_VehicleToolBox
    local holderCalls = 0
    ADS_FieldServiceSkid = {getHolderPoints = function(_, _, positionsOnly)
        holderCalls = holderCalls + 1
        local points = {{x = aimedX, y = 0, z = 0, icon = "stationHolder.dds", title = "Nozzle", reachable = true}}
        if positionsOnly then return points end
        return points, hud.selectStationMarker(points)
    end}
    hud.draw()
    assert(hud.getSkidHolderPoints(player) == nil and holderCalls == 0 and #rendered == 0,
        "hidden station holders skip drawing and targeting")
    hud.toggleHands()
    hud.updatePickupPoints(player)
    ADS_VehicleToolBox = {getLockerDisplayMarker = function() end}
    hud.draw()
    assert(findRendered("stationHolder.dds") and texts.Nozzle and not findRendered("airFilter.dds"),
        "station primary action keeps the foreground when a pickup shares its projected centre")
    do
        local previous, tick = ADS_DailyShutters, g_updateLoopIndex
        local shutter = {truck = {}, screenX = 0.5, screenY = 0.51, title = "Open bay", icon = "bay40.dds"}
        ADS_DailyShutters = {collectHudPoints = function() return {shutter}, shutter end}
        g_updateLoopIndex = 33
        hud.getSkidHolderPoints(player, true, true)
        local calls = holderCalls
        rendered, texts = {}, {}
        hud.draw()
        assert(holderCalls == calls, "hands hint and draw reuse one station layout")
        assert(texts["Open bay"] and texts["Open bay"].y > shutter.screenY and not texts.Nozzle)
        local _, front = findRendered(shutter.icon)
        local _, behind = findRendered("stationHolder.dds")
        assert(front and (not behind or behind < front), "shutter primary wins across providers")
        ADS_DailyShutters = nil
        local inputProjection = project
        project = function() return 0.503, 0.498, 0.5 end
        rendered = {}
        hud.draw()
        local icon = findRendered("stationHolder.dds")
        assert(icon and math.abs(icon.x + icon.width / 2 - 0.503) < 0.0001
            and math.abs(icon.y + icon.height / 2 - 0.498) < 0.0001,
            "station follows the render camera even when the hands hint cached the world points")
        project = function() return 1.1, 0.5, 0.5 end
        rendered, texts = {}, {}
        hud.draw()
        -- The caption fades independently, but the marker must disappear immediately.
        assert(not findRendered("stationHolder.dds") and holderCalls == calls,
            "an offscreen station leaves no stale foreground marker and needs no new scan")
        project = inputProjection
        hud.getSkidHolderPoints(player)
        hud.getSkidHolderPoints(player)
        assert(holderCalls == calls + 2, "both edges of a press still query the live controls")
        ADS_DailyShutters, g_updateLoopIndex = previous, tick
    end
    ADS_FieldServiceSkid, ADS_VehicleToolBox = oldSkid, oldBox
    rendered, texts = {}, {}
    hud.draw()
    assert(not texts.Nozzle, "the previous station caption is replaced immediately on pickup focus")
    assert(findRendered("badge_used_fluids.dds") and findRendered("airFilter.dds")
        and findRendered("battery.dds") and not findRendered("greaseCartridge.dds"),
        "pickup icons beyond the current cone fold independently")
    assert(hud.getPickupFocus(player) == filters and scans == 1)

    do
        local mount = {screenX = 0.5, screenY = 0.47, reachable = true, icon = "neighbour39.dds"}
        local start, half = g_time, ADS_Config.SERVICE_POINTS.MENU_OPEN_MS / 2
        ADS_FieldServiceSkid = {getHolderPoints = function() return {mount} end}
        local function drawNearby(dt)
            g_time, rendered, texts = g_time + dt, {}, {}
            hud.draw()
            return findRendered(mount.icon)
        end
        assert(not drawNearby(0) and findRendered("airFilter.dds"))
        local _, label = next(texts)
        assert(label and label.y > 0.5, "a lower station neighbour moves the pickup caption above")
        mount.screenY = 0.58
        assert(not drawNearby(0), "the released neighbour starts at dot size")
        local opening, back = drawNearby(half)
        local _, front = findRendered("airFilter.dds")
        assert(opening and back < front and opening.height < drawNearby(half).height)
        mount.screenY = 0.53
        local full = drawNearby(0)
        local closing = drawNearby(half)
        assert(closing.height < full.height and not drawNearby(half))
        _, label = next(texts)
        assert(label.y < 0.5 and hud.getPickupFocus(player) == filters,
            "the label returns below without changing the usable target")
        g_time, ADS_FieldServiceSkid = start, oldSkid
    end

    do
        local oldOil, oldInfo, oldTypes, oldText = ADS_OilBarrels, ADS_Canisters.getFluidInfo, g_fillTypeManager, g_i18n.getText
        local liters, capacity, reads = 95, 140, 0
        local station = {
            getFillUnitCapacity = function(_, tank) assert(tank == 12); reads = reads + 1; return capacity end,
            getFillUnitFillLevel = function(_, tank) assert(tank == 12); return liters end,
            getFillUnitFillType = function() assert(liters > 0); return 42 end
        }
        ADS_OilBarrels = {MIN_DISPENSABLE_LITERS = 0.01}
        ADS_Canisters.getFluidInfo = function() return {tier = "PREMIUM"} end
        g_fillTypeManager = {getFillTypeTitleByIndex = function() return "Fluid" end}
        g_i18n.getText = function(self, key)
            if key == "ads_activity_amount_liters" then return "%s / %s %s" end
            if key == "ads_vs_unit_l" then return "L" end
            return oldText(self, key)
        end
        local mount = {tank = 12, take = true, holder = {parent = station}}
        local function drawStation(focus, x)
            rendered, texts, bars = {}, {}, {}
            hud.drawStationMarker(x or 0.5, 0.5, focus, "stationHolder.dds", "Gun", true, mount)
        end
        drawStation(false, 0.8)
        assert(not findRendered("stationHolder.dds") and findRendered("servicePointMarker.dds"),
            "a mobile station holder outside the cone folds even without neighbours")
        mount.distance, mount.reach = 3.21, 2.2
        drawStation(false)
        assert(not findRendered("stationHolder.dds"), "distant holders stay folded under the reticle")
        mount.distance = 3.19
        drawStation(false)
        assert(findRendered("stationHolder.dds"), "a holder opens one metre before its own reach")
        mount.motion = 0.4
        drawStation(false, 0.8)
        assert(findRendered("stationHolder.dds") and findRendered("servicePointProgress.dds"),
            "a moving control keeps its progress even off axis")
        mount.motion, mount.distance, mount.reach = nil, nil, nil
        drawStation(false)
        assert(reads == 0, "nearby holders do not query their tanks")
        drawStation(true)
        assert(texts.Premium and texts["95 / 140 L"] and not findRendered("vehicle_setup_undo.dds"))
        do
            local holder = mount.holder
            g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
            mount = {tank = 12, take = true, holder = holder}
            drawStation(true)
            assert(texts.Gun.alpha == 1, "a rebuilt display record still describes the same holder")
            liters = 90
            drawStation(true)
            assert(texts.Gun.alpha == 1 and texts["90 / 140 L"], "a live reading changes without a new entrance")
            mount.holder, liters = {parent = station}, 95
            drawStation(true)
            assert(texts.Gun.alpha == 0.25, "another holder with the same title gets a new entrance")
        end
        local oldSystem = ADS_Config.HUD.UNIT_SYSTEM
        ADS_Config.HUD.UNIT_SYSTEM = 2
        drawStation(true)
        local converted = ADS_Units.number(95, "l", 1, true) .. " / " .. ADS_Units.number(140, "l", 0)
        assert(texts[converted .. " " .. ADS_Units.label("l")] and not texts["95 / 140 L"])
        ADS_Config.HUD.UNIT_SYSTEM = oldSystem
        mount.take, liters = false, 0
        drawStation(true)
        assert(texts.ads_skid_gun_tank_empty and texts["0 / 140 L"] and findRendered("vehicle_setup_undo.dds"))
        mount.take, mount.waste, capacity = true, true, 40
        drawStation(true)
        assert(texts.ads_ingame_menu_inv_detail_empty and not texts.ads_skid_gun_tank_empty)
        liters = 40
        drawStation(true)
        assert(texts.ads_skid_waste_tank_full and texts["40 / 40 L"])
        mount.waste, mount.diesel = nil, true
        drawStation(true)
        assert(texts.Fluid and not texts.ads_skid_waste_tank_full and not texts.Premium)
        mount.tank = nil
        drawStation(true)
        assert(texts.Gun and not texts.Fluid and not texts["40 / 40 L"])
        ADS_OilBarrels, ADS_Canisters.getFluidInfo, g_fillTypeManager, g_i18n.getText = oldOil, oldInfo, oldTypes, oldText
    end

    -- Both providers pass projected centres to the drawing layer. The selected control gets
    -- the top layer without moving the hit area of a folded neighbour.
    do
        local bay = {truck = {}, screenX = 0.5, screenY = 0.5, title = "Close", icon = "shutter35.dds"}
        local tray = {truck = bay.truck, screenX = 0.5, screenY = 0.47, title = "Stow", icon = "tray35.dds"}
        local points = {bay, tray, {previewOnly = true}}
        local function drawGroup(selected)
            rendered, texts, bars = {}, {}, {}
            hud.drawStationMarkers(points, selected)
        end
        drawGroup(bay)
        assert(findRendered(bay.icon) and not findRendered(tray.icon) and findRendered("servicePointMarker.dds"))
        assert(texts.Close.y > bay.screenY and not texts.Stow, "crowded controls shift the action above the marker")
        drawGroup(tray)
        assert(findRendered(tray.icon) and not findRendered(bay.icon) and texts.Stow.y < tray.screenY)
        assert(tray.screenY == 0.47 and bay.screenY == 0.5, "switching focus retains both projected centres")
        tray.guided, bay.blockText = true, "Stow first"
        drawGroup(bay)
        local compact, guideIndex = findRendered(tray.icon)
        local _, focusIndex = findRendered(bay.icon)
        assert(compact and guideIndex < focusIndex and texts["Stow first"].y > bay.screenY,
            "the prerequisite stays visible behind the selected control with its reason above")
        tray.screenY = 0.42
        drawGroup(bay)
        assert(findRendered(tray.icon).height > compact.height and texts["Stow first"].y > bay.screenY,
            "separate icons still need room for the second line of the blocked caption")
        points[3].screenX, points[3].screenY = 0.5, 0.55
        drawGroup(bay)
        assert(texts["Stow first"].y > points[3].screenY, "the raised caption clears the locator above as well")
        points[3].screenX, points[3].screenY = nil, nil
        tray.screenX = 0.85
        drawGroup(bay)
        local guideRing = false
        for _, layer in ipairs(rendered) do
            if layer.x > 0.8 and layer.height > 0.017 and layer.color[2] > layer.color[3] then guideRing = true end
        end
        assert(guideRing and not findRendered(tray.icon), "a peripheral prerequisite retains the green guide ring")
        tray.screenX = 0.5
        tray.guided, bay.blockText, tray.screenY, tray.motion = nil, nil, 0.47, 0.5
        drawGroup(bay)
        assert(findRendered("servicePointProgress.dds") and findRendered(tray.icon) and not texts.Stow,
            "a close moving control keeps its progress ring without a second caption")
        tray.motion, tray.screenX, tray.screenY = nil, 0.5 + 0.064 / g_screenAspectRatio, 0.5
        drawGroup(bay)
        assert(findRendered(tray.icon) and texts.Close.y < bay.screenY, "unobstructed controls retain the usual layout")
        drawGroup(nil)
        assert(findRendered(tray.icon) and findRendered(bay.icon) and not texts.Close)
    end

    for index, item in ipairs({filters, batteries, canisters, box}) do
        aimedX = item.x
        hud.updatePickupPoints(player)
        assert(hud.takeAtPickupPoint(player) and requests[index] == item)
    end
    aimedX = loose.x
    assert(ADS_Canisters.isGrippable(loose), "the loose battery still supports firm grip")
    hud.updatePickupPoints(player)
    assert(hud.getPickupFocus(player) == nil, "a nearby loose marker does not take over primary input")
    hud.updatePickupPoints(player, loose)
    assert(not hud.takeAtPickupPoint(player) and #requests == 4, "aiming directly at a loose item preserves native pickup")
    do
        local oldText, original = g_i18n.getText, ADS_VehicleToolBox.getGroundCaption
        local reads = 0
        ADS_VehicleToolBox.getGroundCaption = function(item)
            assert(item == loose)
            reads = reads + 1
            return original(item)
        end
        g_i18n.getText = function(self, key)
            if key == "ads_vehicle_toolbox_take" then return "Take: %s" end
            if key == "ads_ws_consumable_battery" then return "Battery" end
            return oldText(self, key)
        end
        texts, rendered = {}, {}
        hud.draw()
        assert(texts["Take: Battery"] and findRendered("battery.dds"), "native target gets a descriptive caption")
        hud.updatePickupPoints(player, loose)
        hud.draw()
        assert(reads == 1, "an unchanged ground caption is formatted once per scan")
        hud.updatePickupPoints(player)
        hud.draw()
        g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
        rendered = {}
        hud.draw()
        local locator
        for _, draw in ipairs(rendered) do
            if math.abs(draw.x + draw.width / 2 - project(loose.x)) < 0.001 then
                assert(not draw.path:find("battery.dds", 1, true), "only the distant pallet can still show a battery icon")
                if draw.path:find("servicePointMarker.dds", 1, true) then locator = true end
            end
        end
        assert(locator and reads == 1, "away from the item only the locator remains")
        g_i18n.getText, ADS_VehicleToolBox.getGroundCaption = oldText, original
    end
    assert(scans == 1, "moving the reticle does not rescan nearby physics objects")
    do
        local oldFluid, oldText, oldManager = ADS_Canisters.getCanisterFluid, g_i18n.getText, g_fillTypeManager
        local diesel, liters = {consumableKey = "diesel"}, 6
        local can = {rootNode = 107, x = 2.2, customEnvironment = "ADS_TEST"}
        byNode[can.rootNode] = can
        ADS_Canisters.getCanisterFluid = function(item)
            if item == can then return 42, liters, 20, diesel, liters == 0 end
            return oldFluid(item)
        end
        g_fillTypeManager = {getFillTypeByIndex = function() return {title = "Diesel"} end}
        g_i18n.getText = function(self, key)
            if key == "ads_vehicle_toolbox_take" then return "Take: %s" end
            if key == "ads_canister_title" then return "Can" end
            if key == "ads_vs_value_diesel" then return "Diesel" end
            if key == "ads_activity_amount_liters" then return "%s / %s %s" end
            if key == "ads_vs_unit_l" then return "L" end
            return oldText(self, key)
        end
        local function lookAtCan()
            aimedX, g_time = can.x, g_time + ADS_Config.SERVICE_POINTS.NEARBY_LOOK_INTERVAL_MS
            hud.updatePickupPoints(player, can)
            texts, rendered = {}, {}
            hud.draw()
            assert(not hud.takeAtPickupPoint(player))
        end
        lookAtCan()
        assert(texts["Take: Diesel"] and texts["Can · 6 / 20 L"], "a loose FC20 uses direct firm-grip reach")
        liters = 4
        lookAtCan()
        assert(texts["Can · 4 / 20 L"], "a changed amount refreshes without looking away")
        can.access = false
        lookAtCan()
        assert(not texts["Take: Diesel"], "loss of access invalidates the focused item")
        ADS_Canisters.getCanisterFluid, g_i18n.getText, g_fillTypeManager = oldFluid, oldText, oldManager
    end
    aimedX = distant.x
    hud.updatePickupPoints(player)
    assert(hud.getPickupFocus(player) == nil, "distant items require a direct look target")
    hud.updatePickupPoints(player, distant)
    assert(hud.getPickupFocus(player) == distant, "an aimed item uses the full firm-grip reach")

    -- Two identical items, no empty frame between them. The old fill may
    -- linger briefly, but only the new object may own the caption and click.
    do
        local originalX = distant.x
        distant.x = -1
        local function aimAt(item, ms)
            aimedX, g_time = item.x, g_time + ms
            hud.updatePickupPoints(player)
            assert(hud.getPickupFocus(player) == item, "input follows the new marker immediately")
            rendered, texts = {}, {}
            hud.draw()
            return assert(texts.ads_canister_take_in_hand)
        end
        local function green(item)
            local x = project(item.x)
            for _, draw in ipairs(rendered) do
                if draw.path:find("servicePointMarker.dds", 1, true) and draw.uv[1] == 0
                    and math.abs(draw.x + draw.width / 2 - x) < 0.001 then return draw.color[2] end
            end
            error("missing pickup fill")
        end
        local cfg = ADS_Config.SERVICE_POINTS
        aimAt(canisters, cfg.NEARBY_LOOK_INTERVAL_MS)
        assert(aimAt(canisters, cfg.MENU_OPEN_MS).alpha == 1)
        local idle, full = green(distant), green(canisters)
        local start = aimAt(distant, 16)
        local old, new = green(canisters), green(distant)
        assert(start.alpha == 0.25 and idle < old and old < new and new < full)
        local mid = aimAt(distant, 40)
        assert(mid.alpha > start.alpha and mid.alpha < 1 and mid.y > start.y)
        assert(green(canisters) < old and green(canisters) > idle and green(distant) > new)
        aimAt(distant, 40)
        assert(green(canisters) == idle and green(distant) < full, "old tint ends at 80 ms")
        assert(aimAt(distant, 20).alpha < 1 and green(distant) == full, "new tint settles at 100 ms")
        assert(aimAt(distant, 15).alpha == 1, "caption settles at 115 ms")
        hud.clearPickupPoints()
        assert(aimAt(distant, 16).alpha == 1, "rebuilding the pickup list preserves continuous focus")
        assert(aimAt(canisters, 16).alpha == 0.25 and aimAt(distant, 16).alpha == 0.25,
            "rapidly changing targets restarts the entrance only on actual switches")
        distant.x = originalX
    end

    aimedX = filters.x
    hud.updatePickupPoints(player)
    wall = true
    assert(hud.takeAtPickupPoint(player) and #requests == 4, "a new obstacle blocks a previously focused click")
    wall = false
    filters.count = 0
    g_time = g_time + ADS_Config.SERVICE_POINTS.NEARBY_LOOK_INTERVAL_MS
    hud.updatePickupPoints(player)
    assert(hud.getPickupFocus(player) == nil, "empty pallets have no extraction point")
    player.currentHandTool = canister
    hud.updatePickupPoints(player)
    assert(not hud.takeAtPickupPoint(player), "held tools keep their own primary input")

    do
        -- Another mod's pouring tool answers through getHeldPourFluid and only
        -- knows vehicles as targets; the ADS gun is also offered open drums.
        do
            local drums, socket = {rootNode = 120, x = 0}, {node = 121, index = 1}
            byNode[120], byNode[121] = drums, {x = 0}
            items[#items + 1] = drums
            local oldPallet, oldBarrels = ADS_BarrelPallet, ADS_OilBarrels
            local getKey, getFluid, getBlock = ADS_Canisters.getHeldPourKey, ADS_Canisters.getHeldPourFluid, ADS_Canisters.getDrumPourBlockKey
            local gun = {getCarryingPlayer = function() return player end}
            local foreign = {typeName = "OTHER_MOD.oilCan", getCarryingPlayer = gun.getCarryingPlayer}
            ADS_OilBarrels = {isGun = function(tool) return tool == gun end}
            ADS_BarrelPallet = {getPumpSockets = function(item) if item == drums then return {socket} end end,
                hasPump = function() return false end, canReachPump = function() return true end,
                getDrumLiters = function() return 0 end, getDrumCapacity = function() return 200 end}
            drums.getFillUnitFillLevel, drums.getFillUnitCapacity = function() return 0 end, function() return 200 end
            local canReach, getNeck = ADS_Canisters.canReachPourTarget, ADS_Canisters.getPourNeck
            ADS_Canisters.canReachPourTarget = function() return true end
            ADS_Canisters.getHeldPourKey = function(tool) return (tool == gun or tool == foreign) and "motorOil" or nil end
            ADS_Canisters.getHeldPourFluid = function() return 1, 5 end
            ADS_Canisters.getDrumPourBlockKey = function() end
            aimedX = 0
            for _, tool in ipairs({gun, foreign}) do
                player.currentHandTool = tool
                g_time = g_time + ADS_Config.SERVICE_POINTS.NEARBY_LOOK_INTERVAL_MS
                hud.updatePickupPoints(player)
                assert((hud.getDrumPourTarget(tool) == drums) == (tool == gun), "only the ADS gun targets a drum")
            end
            -- A standing canister offers its neck to the same tools, until it is full.
            local neck, level = {node = 121, index = 1, isNeck = true}, 0
            drums.getFillUnitFillLevel = function() return level end
            ADS_BarrelPallet.getPumpSockets = function() end
            ADS_Canisters.getPourNeck = function(item) return item == drums and neck or nil end
            local function aim(tool)
                player.currentHandTool = tool
                g_time = g_time + ADS_Config.SERVICE_POINTS.NEARBY_LOOK_INTERVAL_MS
                hud.updatePickupPoints(player)
                return hud.getDrumPourTarget(tool)
            end
            assert(aim(foreign) == nil and select(2, aim(gun)) == 1 and aim(gun) == drums)
            level = 200
            assert(aim(gun) == nil, "a full canister has no point")
            -- The same physical generator offers its key to empty hands,
            -- and a separate index-1 tank to a diesel canister only.
            local previousDG, previousContent = ADS_DieselGenerator, ADS_Canisters.getHeldContentKey
            local oldSocket, oldText = ADS_Canisters.getPourSocket, ADS_Canisters.getDrumPourTextKey
            local oldI18n, oldSystem = g_i18n.getText, ADS_Config.HUD.UNIT_SYSTEM
            g_i18n.getText = function(self, key)
                if key == "ads_activity_amount_liters" then return "%s / %s %s" end
                if key == "ads_vs_unit_l" then return "L" end
                if key == "ads_unit_gal" then return "gal" end
                return oldI18n(self, key)
            end
            ADS_Config.HUD.UNIT_SYSTEM = 1
            local function drawGenerator()
                texts, rendered, bars = {}, {}, {}
                hud.draw()
            end
            local function tankGauge()
                local track, fill
                for _, bar in ipairs(bars) do
                    if bar.color[2] == 0.77 then fill = bar end
                    if bar.alpha < 0.2 and bar.color[1] > 0.9 then track = bar end
                end
                return track, fill
            end
            local activated, contents = nil, "diesel"
            ADS_BarrelPallet.getHeldDrum = function() end
            ADS_BarrelPallet.isCarryable = function() return false end
            local fc = {[ADS_Canisters.HAND_TOOL_SPEC_NAME] = {canPour = true}, getCarryingPlayer = gun.getCarryingPlayer}
            ADS_DieselGenerator = {
                getStarter = function(item) if item == drums then return 121 end end,
                getControlKey = function()
                    if ADS_DieselGenerator.phase then return nil, ADS_DieselGenerator.phase, ADS_DieselGenerator.progress end
                    if ADS_DieselGenerator.running then return "ads_generator_stop" end
                    return level > 0 and "ads_generator_start" or "ads_generator_empty"
                end,
                request = function(item, user, label)
                    assert(item == drums and user == player)
                    activated = label
                end
            }
            ADS_Canisters.getPourSocket = function(item, index)
                assert(item == drums and index == 1)
                return neck
            end
            ADS_Canisters.getHeldContentKey = function() return contents end
            ADS_Canisters.getDrumPourTextKey = function() return "ads_canister_fill_generator" end
            level = 50
            local fuel = "50.0 / 200 L"
            assert(aim(gun) == nil and aim(foreign) == nil)
            assert(aim(fc) == drums and select(2, aim(fc)) == 1)
            assert(hud.getWorldControlFocus(player).icon == "images/icons/service/consumables/diesel.dds")
            drawGenerator()
            assert(texts.ads_canister_fill_generator and texts[fuel] and findRendered("diesel.dds"),
                "the valid refill point also displays the generator's tank")
            do
                local track, fill = tankGauge()
                assert(track and fill and math.abs(fill.width / track.width - 0.25) < 1e-6,
                    "the lime tank gauge uses the actual fill ratio")
            end
            contents = "motorOil"
            assert(aim(fc) == nil)
            -- Separate the key from the pallet at x=0 when empty hands
            -- make that pallet selectable again.
            byNode[121].x, aimedX = -1.1, -1.1
            player.currentHandTool = hands
            hud.updatePickupPoints(player)
            local starter = hud.getWorldControlFocus(player, true)
            assert(starter and starter.kind == "generator" and starter.node == 121)
            drawGenerator()
            local fuelIcon = findRendered("diesel.dds")
            assert(texts.ads_generator_start and texts[fuel] and texts[fuel].y < texts.ads_generator_start.y
                and fuelIcon and fuelIcon.y < texts.ads_generator_start.y,
                "the starter caption shows one fuel reading with a diesel icon below the action")
            ADS_Config.HUD.UNIT_SYSTEM = 2
            drawGenerator()
            assert(texts["13.2 / 52.8 gal"] and not texts[fuel],
                "both quantities and the unit refresh when switching to US gallons")
            ADS_Config.HUD.UNIT_SYSTEM = 1
            wall = true
            hud.activateWorldControl(player, starter, starter.label, nil, false)
            assert(activated == nil)
            wall = false
            hud.activateWorldControl(player, starter, starter.label, nil, false)
            assert(activated == "ads_generator_start")
            activated = nil
            ADS_DieselGenerator.phase, ADS_DieselGenerator.progress = "ads_generator_starting", 0.5
            hud.activateWorldControl(player, starter, "ads_generator_start", nil, false)
            assert(activated == nil, "the starter cannot be pressed again during startup")
            hud.updatePickupPoints(player)
            texts, rendered = {}, {}
            hud.draw()
            assert(not hud.getWorldControlFocus(player, true) and texts.ads_generator_starting and not texts[fuel])
            assert(findRendered("generatorSwitch.dds") and findRendered("servicePointProgress.dds"))
            ADS_DieselGenerator.phase, ADS_DieselGenerator.progress = "ads_generator_stopping", false
            g_time = g_time + 1875 - g_time % 1500
            hud.updatePickupPoints(player)
            texts, rendered = {}, {}
            hud.draw()
            assert(not hud.getWorldControlFocus(player, true) and texts.ads_generator_stopping
                and findRendered("servicePointProgress.dds"), "late join shows a non-interactive transition")
            do
                local _, track = findRendered("servicePointProgress.dds")
                assert(math.abs(rendered[track + 1].rotation + math.pi / 2) < 1e-6)
                aimedX = byNode[121].x + 0.3
                g_time = g_time + 500 -- allow the previous caption to fade out
                hud.updatePickupPoints(player)
                texts, rendered = {}, {}
                hud.draw()
                assert(findRendered("servicePointProgress.dds").rotation == 0 and not texts.ads_generator_stopping,
                    "the ring stays visible off aim and its shared track is never rotated")
                aimedX = byNode[121].x
            end
            ADS_DieselGenerator.phase = nil
            hud.updatePickupPoints(player)
            assert(hud.getWorldControlFocus(player, true).label == "ads_generator_start")
            ADS_DieselGenerator.running = true
            hud.updatePickupPoints(player)
            drawGenerator()
            assert(texts.ads_generator_stop and texts[fuel] and findRendered("diesel.dds"))
            ADS_DieselGenerator.running, level = false, 0
            hud.updatePickupPoints(player)
            drawGenerator()
            do
                local track, fill = tankGauge()
                assert(texts.ads_generator_empty and texts["0.0 / 200 L"] and track and not fill
                    and findRendered("servicePointStatus.dds"), "empty retains the warning and shows an empty tank gauge")
            end
            ADS_DieselGenerator, ADS_Canisters.getHeldContentKey = previousDG, previousContent
            do
                local oldStation, oldPower = ADS_WasteOilGenerator, ADS_FarmGeneration
                local state = {liters = 248}
                local station = {rootNode = drums.rootNode, adsWasteOilGenerator = state}
                ADS_WasteOilGenerator = {instances = {[station] = state}, getControlKey = function(_, _, action)
                    if action == "switch" then
                        return state.running and "ads_generator_stop" or "ads_generator_start", 121, false, "diesel.dds"
                    end
                end}
                ADS_FarmGeneration = {rate = function(kw) return kw == 0 and 0.4 or 3 end}
                hud.clearPickupPoints()
                hud.updatePickupPoints(player)
                drawGenerator()
                local track, fill = tankGauge()
                assert(texts["248 / 400 L"] and texts.ads_filltype_used_oil and findRendered("usedOil.dds"))
                assert(track and fill and math.abs(fill.width / track.width - 0.62) < 0.001)
                ADS_Config.HUD.UNIT_SYSTEM = 2
                drawGenerator()
                assert(texts["65.5 / 105.7 gal"] and not texts["248 / 400 L"])
                ADS_Config.HUD.UNIT_SYSTEM = 1
                local previousFormat = g_i18n.formatNumber
                g_i18n.formatNumber = function(_, n, decimals) return string.format("%." .. decimals .. "f", n) end
                state.running, state.outputKW = true, 6
                drawGenerator()
                local output = "6.00 " .. g_i18n:getText("ads_unit_kilowatt") .. " · " .. ADS_Units.format(3, "l/h", nil, 1)
                assert(texts[output] and texts[output].y < texts["248 / 400 L"].y)
                g_i18n.formatNumber = previousFormat
                state.liters, state.running, state.outputKW = 20, true, 0
                drawGenerator()
                local idle = g_i18n:getText("ads_wo8_idle") .. " · " .. ADS_Units.format(0.4, "l/h", nil, 1)
                assert(not texts[output] and texts[idle] and texts["20 / 400 L"] and texts.ads_wo8_low_level.y < texts[idle].y)
                state.liters, state.running = 21, false
                drawGenerator()
                assert(not texts.ads_wo8_low_level and not texts[idle] and texts["21 / 400 L"])
                ADS_WasteOilGenerator, ADS_FarmGeneration = oldStation, oldPower
            end
            ADS_Canisters.getPourSocket, ADS_Canisters.getDrumPourTextKey = oldSocket, oldText
            g_i18n.getText, ADS_Config.HUD.UNIT_SYSTEM = oldI18n, oldSystem
            hud.clearPickupPoints()
            ADS_Canisters.canReachPourTarget, ADS_Canisters.getPourNeck = canReach, getNeck
            ADS_BarrelPallet, ADS_OilBarrels = oldPallet, oldBarrels
            ADS_Canisters.getHeldPourKey, ADS_Canisters.getHeldPourFluid, ADS_Canisters.getDrumPourBlockKey = getKey, getFluid, getBlock
            items[#items], byNode[120], byNode[121] = nil, nil, nil
        end
        local jack = {rootNode = 110, x = -0.5}
        local anchorPoint, adapterPoint = {node = 111, action = 0}, {node = 112, action = 2}
        local pumpPoint = {node = 113, action = 1}
        local controls = {anchorPoint, adapterPoint, pumpPoint}
        local actions, access, anchored, pumping = {}, true, false, false
        local anchorKey, lowerKey = "ads_tractor_jack_anchor", "ads_tractor_jack_lower"
        local fitKey, pumpKey = "ads_tractor_jack_fit_adapter", "ads_tractor_jack_pump"
        local oldJack = ADS_TractorJack
        ADS_TractorJack = {
            getControlPoints = function(item) if item == jack and access then return controls end end,
            getActionKey = function(item, action)
                assert(item == jack)
                if action == anchorPoint.action then return anchored and lowerKey or anchorKey end
                if action == adapterPoint.action and not anchored then return fitKey end
                if action == pumpPoint.action and anchored then
                    if pumping then return nil, pumpKey, "ads_tractor_jack_wait" end
                    return pumpKey
                end
            end,
            request = function(p, item, action)
                assert(p == player and item == jack)
                actions[#actions + 1] = action
                if action == anchorPoint.action then anchored = not anchored end
                if action == pumpPoint.action then pumping = true end
            end
        }
        byNode[110], byNode[111], byNode[112], byNode[113] = jack, {x = -0.8}, {x = -1.2}, {x = -1.6}
        items[#items + 1] = jack
        player.currentHandTool = hands
        g_time = g_time + ADS_Config.SERVICE_POINTS.NEARBY_LOOK_INTERVAL_MS
        aimedX = byNode[112].x
        hud.updatePickupPoints(player)
        rendered = {}
        hud.draw()
        local adapterGlyph = findRendered("jack/fitAdapter.dds")
        assert(findRendered("jack/anchor.dds") and adapterGlyph and not findRendered("jack/pump.dds"))
        assert(math.abs(adapterGlyph.height - 0.039 * 0.62) < 1e-6 and adapterGlyph.color[1] < 0.05,
            "focused jack uses dark ink without enlarging a grouped marker")
        local point = hud.getWorldControlFocus(player, true)
        assert(point ~= nil and point.control == adapterPoint and not hud.takeAtPickupPoint(player))
        aimedX = byNode[112].x + 0.023 / (0.15 * g_screenAspectRatio)
        assert(hud.getWorldControlFocus(player, true) == nil, "a click outside the small circle is excluded immediately")
        aimedX = byNode[112].x
        hud.activateWorldControl(player, point, fitKey)
        assert(actions[1] == adapterPoint.action)
        wall = true
        hud.activateWorldControl(player, point, fitKey)
        assert(#actions == 1, "an obstacle blocks the active jack point")
        wall = false
        g_time = g_time + ADS_Config.SERVICE_POINTS.OCCLUSION_INTERVAL_MS
        aimedX = byNode[111].x
        hud.updatePickupPoints(player)
        hud.activateWorldControl(player, point, fitKey)
        assert(#actions == 1, "release on a different point must not activate it")
        point = hud.getWorldControlFocus(player, true)
        assert(point ~= nil and point.control == anchorPoint)
        hud.activateWorldControl(player, point, anchorKey)
        assert(actions[2] == anchorPoint.action)
        hud.activateWorldControl(player, point, anchorKey)
        assert(#actions == 2, "stale anchor intent must not lower a newly anchored jack")
        aimedX = byNode[112].x
        hud.updatePickupPoints(player)
        assert(hud.getWorldControlFocus(player) == nil, "the adapter point is hidden while anchored")
        aimedX = byNode[113].x
        hud.updatePickupPoints(player)
        point = hud.getWorldControlFocus(player, true)
        assert(point ~= nil and point.control == pumpPoint and point.label == pumpKey)
        hud.activateWorldControl(player, point, pumpKey)
        assert(actions[3] == pumpPoint.action)
        hud.activateWorldControl(player, point, pumpKey)
        assert(#actions == 3, "the pump point rechecks stroke readiness on release")
        rendered, texts = {}, {}
        hud.updatePickupPoints(player)
        hud.draw()
        assert(findRendered("jack/lower.dds") and findRendered("jack/pump.dds") and hud.getWorldControlFocus(player) == nil,
            "the pump icon stays visible between strokes without claiming the click")
        assert(texts[pumpKey] and texts.ads_tractor_jack_wait and texts.ads_tractor_jack_wait.y < texts[pumpKey].y)
        assert(findRendered("jack/pump.dds").color[1] < 0.05 and findRendered("servicePointStatus.dds").uv[1] == 64,
            "an aimed, unavailable handle uses dark ink with a coral prohibition symbol")
        byNode[111].x = byNode[113].x
        hud.updatePickupPoints(player)
        assert(hud.getWorldControlFocus(player, true).label == lowerKey, "an overlapping action outranks the preview")
        byNode[111].x = -0.8
        aimedX = byNode[111].x
        hud.updatePickupPoints(player)
        rendered, texts = {}, {}
        hud.draw()
        assert(not texts.ads_tractor_jack_wait and texts[lowerKey], "the reason clears when aiming elsewhere")
        pumping = false
        aimedX = byNode[111].x
        hud.updatePickupPoints(player)
        assert(hud.getWorldControlFocus(player, true).label == lowerKey)
        access = false
        assert(hud.getWorldControlFocus(player, true) == nil, "clicking rechecks jack permissions")
        ADS_TractorJack = oldJack
        byNode[110], byNode[111], byNode[112], byNode[113], items[#items] = nil, nil, nil, nil, nil
        player.currentHandTool = canister
        hud.clearPickupPoints()
    end

    do
        local cart = {rootNode = 114, x = -0.5}
        local compressor = {rootNode = 117, x = -1.4}
        local charger = {rootNode = 119, x = -1.85}
        local dispenser = {rootNode = 121, x = -2.3}
        local take = {takeText = "Take %s", storeText = "Return %s"}
        local holders = {
            [compressor] = {holderNode = 118, icon = "airGun", tool = {typeDesc = "airGun"}, activatable = take},
            [charger] = {holderNode = 120, icon = "jumperCables", tool = {typeDesc = "jumperCables"}, activatable = take},
            [dispenser] = {holderNode = 122, icon = "oilGun", tool = {typeDesc = "oilGun"}, activatable = take}
        }
        local previousCart, previousHands = ADS_OilDrainCart, adsHandTools
        local folded, docked, taken = false, true, nil
        local drainHolder = {parent = cart}
        local drainGun = {spec_tethered = {attachedHolder = drainHolder}}
        for item, holder in pairs(holders) do holder.parent = item end
        ADS_OilDrainCart = {
            getControlPositions = function(item) if item == cart then return 115, 116 end end,
            getControlKey = function(item, p, gun)
                assert(item == cart and p == player)
                if gun and not docked and p:getHeldHandTool() == drainGun then
                    return "ads_oil_drain_cart_return_gun", drainGun
                end
                if not docked then return end
                if gun then return "ads_oil_drain_cart_take_gun" end
                return folded and "ads_oil_drain_cart_retract" or "ads_oil_drain_cart_insert"
            end,
            activateControlPoint = function(item, p, gun, key, expected)
                assert(item == cart and p == player and key == ADS_OilDrainCart.getControlKey(item, p, gun))
                if gun then
                    if docked then docked = false else docked = expected == drainGun end
                else
                    folded = not folded
                end
            end
        }
        adsHandTools = {
            getEquipmentPickupHolder = function(item)
                local holder = holders[item]
                if holder ~= nil then return holder, holder.icon end
            end,
            getEquipmentControlTool = function(holder, p)
                assert(p == player)
                local held = p:getHeldHandTool()
                if held ~= nil then
                    if held.spec_tethered.attachedHolder == holder then return held, true end
                    return
                end
                return holder.tool, false
            end,
            activateEquipmentControl = function(holder, p, expected, returning)
                assert(p == player)
                if returning then holder.tool = expected
                elseif holder.tool ~= nil and holder.tool == expected then taken, holder.tool = holder, nil end
            end,
            getGreaseReloadPoint = function() end
        }
        for _, item in ipairs({cart, compressor, charger, dispenser}) do
            items[#items + 1] = item
            byNode[item.rootNode] = item
        end
        local coordinates = {[115] = -0.5, [116] = -0.95, [118] = -1.4, [120] = -1.85, [122] = -2.3}
        for id, x in pairs(coordinates) do byNode[id] = {x = x} end
        player.currentHandTool = hands
        aimedX = coordinates[115]
        hud.updatePickupPoints(player)
        rendered = {}
        hud.draw()
        assert(findRendered("portableEquipment/unfoldHandle.dds") and not findRendered("portableEquipment/jumperCables.dds"),
            "looking at the cart leaves the charger cables folded")
        ADS_Config.HUD.SOFT_FOCUS_CONE, rendered = false, {}
        hud.draw()
        ADS_Config.HUD.SOFT_FOCUS_CONE = true
        for _, icon in ipairs({"unfoldHandle", "wasteGun", "airGun", "jumperCables", "oilGun"}) do
            local glyph = findRendered("portableEquipment/" .. icon .. ".dds")
            assert(glyph ~= nil and math.abs(glyph.height - 0.039 * 0.62) < 1e-6, icon)
        end
        hud.updatePickupPoints(player, nil, cart)
        rendered = {}
        hud.draw()
        assert(findRendered("portableEquipment/unfoldHandle.dds") and not findRendered("portableEquipment/airGun.dds"))
        local point = hud.getWorldControlFocus(player, true)
        assert(point ~= nil and point.kind == "drainHandle")
        hud.activateWorldControl(player, point, "ads_oil_drain_cart_insert")
        hud.activateWorldControl(player, point, "ads_oil_drain_cart_insert")
        assert(folded, "a stale unfold click does not fold the handle back")
        rendered = {}
        hud.draw()
        assert(findRendered("portableEquipment/foldHandle.dds"))
        aimedX = coordinates[116]
        hud.updatePickupPoints(player, nil, cart)
        point = hud.getWorldControlFocus(player, true)
        assert(point ~= nil and point.kind == "drainGun")
        hud.activateWorldControl(player, point, point.label)
        assert(not docked)
        aimedX = coordinates[118]
        hud.updatePickupPoints(player)
        point = hud.getWorldControlFocus(player, true)
        assert(point ~= nil and point.kind == "holder" and point.label == "Take airGun")
        local tool = point.tool
        holders[compressor].tool = {typeDesc = "airGun"}
        hud.activateWorldControl(player, point, "Take airGun", tool)
        assert(taken == nil, "the native point must not equip another tool after a stale press")
        hud.activateWorldControl(player, point, point.label, point.tool)
        assert(taken == holders[compressor])
        local held = {typeDesc = "airGun", spec_tethered = {attachedHolder = taken}}
        player.currentHandTool = held
        hud.updatePickupPoints(player)
        point = hud.getWorldControlFocus(player, true)
        assert(point ~= nil and point.returning and point.label == "Return airGun" and point.tool == held)
        rendered = {}
        hud.draw()
        assert(findRendered("portableEquipment/airGun.dds") and not findRendered("portableEquipment/jumperCables.dds"),
            "while holding the gun only its own rack is marked")
        hud.activateWorldControl(player, point, point.label, held, false)
        assert(taken.tool == nil)
        hud.activateWorldControl(player, point, point.label, held, true)
        assert(taken.tool == held)
        player.currentHandTool = drainGun
        aimedX = coordinates[116]
        hud.updatePickupPoints(player, nil, cart)
        point = hud.getWorldControlFocus(player, true)
        assert(point ~= nil and point.returning and point.label == "ads_oil_drain_cart_return_gun" and point.tool == drainGun)
        hud.activateWorldControl(player, point, point.label, drainGun, true)
        assert(docked)
        ADS_OilDrainCart, adsHandTools = previousCart, previousHands
        for id = 114, 122 do byNode[id] = nil end
        for _ = 1, 4 do items[#items] = nil end
        player.currentHandTool = canister
        hud.clearPickupPoints()
    end

    do
        local previousBarrels, previousTransform = ADS_BarrelPallet, localToWorld
        ADS_OilBarrels = {getPointTransfer = function() end, isGun = function() return false end}
        local pallet, socket = {rootNode = 130, x = -0.75}, {node = 131, index = 2}
        local oldTypes, oldText = g_fillTypeManager, g_i18n.getText
        g_fillTypeManager = {getFillTypeTitleByIndex = function(_, id) assert(id == 7); return "Oil" end}
        g_i18n.getText = function(self, key)
            if key == "ads_activity_amount_liters" then return "%s / %s %s" end
            if key == "ads_vs_unit_l" then return "L" end
            return oldText(self, key)
        end
        ADS_OilBarrels.isTrolley = function() return false end
        local function drawPump()
            rendered, texts, bars = {}, {}, {}
            hud.draw()
        end
        local pump = {[ADS_Canisters.HAND_TOOL_SPEC_NAME] = {isDrumPump = true}}
        local mounted, calls = false, 0
        localToWorld = function(node, x, y, z)
            if node == socket.node then return pallet.x, 1 + y, 0 end
            return previousTransform(node, x, y, z)
        end
        ADS_BarrelPallet = {
            getPumpSockets = function(item) if item == pallet then return {{index = 1, node = 132}, socket} end end,
            hasPump = function(_, index) return index == 2 and mounted end,
            getHeldDrum = function() end,
            isCarryable = function() return false end,
            isDrumPresent = function() return true end,
            canTakeDrum = function() return false end,
            canReachPump = function(_, index) return index == 2 end,
            getDrumFillType = function(item, index) assert(item == pallet and index == 2); return 7 end,
            getDrumLiters = function(_, index) assert(index == 2); return 146 end,
            getDrumCapacity = function() return 200 end,
            requestPump = function(item, index, p, mounting)
                assert(item == pallet and index == 2 and p == player and mounting ~= mounted)
                mounted, calls = mounting, calls + 1
            end
        }
        items[#items + 1], byNode[130] = pallet, pallet
        aimedX, player.currentHandTool = pallet.x, pump
        hud.updatePickupPoints(player)
        local point = hud.getWorldControlFocus(player, true)
        assert(point and point.tool == pump and point.returning and point.label == "ads_drum_pump_mount")
        drawPump()
        assert(texts.Oil and texts["146 / 200 L"] and texts.ads_drum_pump_mount)
        wall = true
        hud.activateWorldControl(player, point, point.label, pump, true)
        assert(calls == 0, "occluded mounting point rejects release")
        wall = false
        hud.activateWorldControl(player, point, point.label, pump, true)
        assert(mounted and calls == 1 and hud.getWorldControlFocus(player, true) == nil)
        local oldPump, refusal = ADS_DrumPump, nil
        ADS_DrumPump = {getBlockKey = function() return refusal end}
        player.currentHandTool = {[ADS_Canisters.HAND_TOOL_SPEC_NAME] = {canPour = true}}
        hud.updatePickupPoints(player)
        point = hud.getWorldControlFocus(player, true)
        assert(point and point.kind == "pumpFill" and point.tool == player.currentHandTool and point.control == socket)
        assert(point.label == "ads_drum_pump_fill" and not point.returning)
        local level = 3.2
        point.tool[ADS_Canisters.HAND_TOOL_SPEC_NAME].vehicle = {
            getFillUnitFillLevel = function() return level end, getFillUnitCapacity = function() return 10 end
        }
        drawPump()
        assert(texts["146 / 200 L"] and not findRendered("servicePointProgress.dds"))
        socket.operatorId = 12
        g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
        drawPump()
        assert(texts.ads_drum_pump_progress and texts["3.2 / 10 L"] and not texts.Oil and findRendered("servicePointProgress.dds"))
        level = 5.4
        drawPump()
        assert(texts["5.4 / 10 L"] and not texts["3.2 / 10 L"])
        assert(texts.ads_drum_pump_progress.alpha == 1, "progress and litres never replay the pump caption")
        refusal = "ads_drum_pump_busy"
        hud.getWorldControlFocus(player, true)
        drawPump()
        assert(texts[refusal] and not findRendered("servicePointProgress.dds"), "another player's pump has no local progress")
        socket.operatorId = nil
        level, refusal = 10, "ads_drum_pump_full"
        assert(hud.getWorldControlFocus(player, true).fillBlock == refusal)
        drawPump()
        assert(texts[refusal] and texts["10.0 / 10 L"] and findRendered("servicePointProgress.dds"))
        local fullTrack, fullIndex = findRendered("servicePointProgress.dds")
        assert(rendered[fullIndex + 1].path == fullTrack.path
            and (not rendered[fullIndex + 2] or rendered[fullIndex + 2].path ~= fullTrack.path),
            "the tip disappears when the ring closes")
        refusal = "ads_drum_pump_mismatch"
        assert(hud.getWorldControlFocus(player, true).fillBlock == refusal, "blocked pump retains primary focus")
        drawPump()
        assert(texts.ads_drum_pump_fill and texts[refusal] and not texts.Oil)
        g_fillTypeManager, g_i18n.getText = oldTypes, oldText
        wall = true
        assert(hud.getWorldControlFocus(player, true) == nil)
        wall, ADS_DrumPump = false, oldPump
        player.currentHandTool = hands
        hud.updatePickupPoints(player)
        point = hud.getWorldControlFocus(player, true)
        assert(point and not point.returning and point.label == "ads_drum_pump_remove")
        socket.operatorId = 12
        hud.activateWorldControl(player, point, point.label, nil, false)
        hud.updatePickupPoints(player)
        drawPump()
        assert(mounted and calls == 1 and not hud.getWorldControlFocus(player, true))
        assert(texts.ads_drum_pump_remove and texts.ads_drum_pump_busy and not findRendered("servicePointProgress.dds"))
        socket.operatorId = nil
        hud.updatePickupPoints(player)
        point = hud.getWorldControlFocus(player, true)
        hud.activateWorldControl(player, point, point.label, nil, false)
        assert(not mounted and calls == 2)
        ADS_BarrelPallet, ADS_OilBarrels, localToWorld = previousBarrels, nil, previousTransform
    end

    -- Drum places: free hands choose a drum or place for the nearby trolley and
    -- take empty drums off; a drum in the hands goes on a vacant place.
    do
        local previousBarrels, previousOil, previousTransform = ADS_BarrelPallet, ADS_OilBarrels, localToWorld
        local pallet = {rootNode = 133, x = -1.0}
        local sockets, present = {}, {true, false}
        for index = 1, 2 do
            sockets[index] = {index = index, node = 133 + index, placeNode = 135 + index,
                trolleyPoint = {index = index}, handPoint = {index = index}}
        end
        local held, trolley, mode, empty, standing = nil, {}, 1, false, false
        local transfers, handled = {}, {}
        localToWorld = function(node, x, y, z)
            for index, socket in ipairs(sockets) do
                -- The aim is a line along x: keep the points of one place apart by z.
                if node == socket.placeNode then return pallet.x - (index - 1) - z, y, 0 end
            end
            return previousTransform(node, x, y, z)
        end
        ADS_BarrelPallet = {
            getPumpSockets = function(item) if item == pallet then return sockets end end,
            hasPump = function() return false end,
            getHeldDrum = function() return held end,
            isCarryable = function() return false end,
            isDrumPresent = function(_, index) return present[index] end,
            canReachPlace = function() return true end,
            canTakeDrum = function(_, index) return empty and present[index] end,
            canPlaceDrum = function(_, index) return (held ~= nil or standing) and not present[index] end,
            requestDrum = function(item, index, p, placing)
                assert(item == pallet and p == player)
                handled[#handled + 1] = {index, placing}
            end
        }
        ADS_OilBarrels = {
            MODE_LOAD = 1, MODE_UNLOAD = 2, isGun = function() return false end,
            isTrolley = function(item) return item.trolleySpec ~= nil end,
            getPointTransfer = function(_, index)
                if trolley ~= nil and present[index] == (mode == 1) then return mode, trolley end
            end,
            getTransferContents = function() return 7, 140.4 end,
            getDrumText = function(fillType, liters) return fillType .. ", " .. liters end,
            requestTransfer = function(...) transfers[#transfers + 1] = {...} end
        }
        items[#items + 1], byNode[133] = pallet, pallet
        local function focus(x, tool)
            aimedX, player.currentHandTool = x, tool or hands
            hud.clearPickupPoints()
            hud.updatePickupPoints(player)
            return hud.getWorldControlFocus(player, true)
        end
        local function click(point)
            hud.activateWorldControl(player, point, point.label, point.tool, point.returning)
        end
        local lid = pallet.x - 0.2 -- the trolley point sits at the bung
        local point = focus(lid)
        assert(point and point.kind == "drumTrolley" and point.text == "ads_barrel_load_action: 7, 140")
        local oldTypes, oldText = g_fillTypeManager, g_i18n.getText
        g_fillTypeManager = {getFillTypeTitleByIndex = function(_, id) assert(id == 7); return "Oil" end}
        g_i18n.getText = function(self, key)
            if key == "ads_activity_amount_liters" then return "%s / %s %s" end
            return oldText(self, key)
        end
        ADS_BarrelPallet.getDrumCapacity = function(item) assert(item == pallet); return 200 end
        texts = {}
        hud.draw()
        assert(texts.ads_barrel_load_action and texts.Oil and texts["140 / 200 " .. ADS_Units.label("l")])
        click(point)
        assert(transfers[1][1] == pallet and transfers[1][2] == trolley and transfers[1][3] == 1 and transfers[1][4] == 1)
        assert(focus(pallet.x + 0.2) == nil, "a filled drum is not carried by hand")
        assert(focus(pallet.x - 1) == nil, "a vacant place has no drum for the trolley")
        mode = 2
        point = focus(pallet.x - 1)
        assert(point and point.label == "ads_barrel_unload_action")
        ADS_OilBarrels.DISPENSER_SPEC = "trolleySpec"
        trolley.trolleySpec = {fillUnitIndex = 3}
        trolley.getFillUnitCapacity = function(_, index) assert(index == 3); return 180 end
        texts = {}
        hud.draw()
        assert(texts.ads_barrel_unload_action and texts["140 / 180 " .. ADS_Units.label("l")],
            "unloading shows the source trolley, not the vacant pallet slot")
        g_fillTypeManager, g_i18n.getText = oldTypes, oldText
        click(point)
        assert(transfers[2][3] == 2 and transfers[2][4] == 2, "the chosen vacant place is sent")
        assert(focus(lid) == nil)
        trolley, empty = nil, true
        assert(focus(lid) == nil, "no trolley, no trolley points")
        point = focus(pallet.x + 0.2)
        assert(point and point.kind == "drumTake" and not point.returning)
        click(point)
        assert(handled[1][1] == 1 and not handled[1][2])
        -- A light drum stands beside the pallet: its vacant place offers to put it on.
        assert(focus(pallet.x - 1) == nil)
        standing = true
        point = focus(pallet.x - 1)
        assert(point and point.kind == "drumPut" and point.label == "ads_drum_put" and not point.returning and point.tool == nil)
        click(point)
        assert(handled[2][1] == 2 and handled[2][2])
        trolley = {}
        assert(focus(pallet.x - 1).kind == "drumTrolley", "both points fit on the place")
        assert(focus(pallet.x - 0.6).kind == "drumPut")
        standing, handled[2] = false, nil
        trolley, held = {}, {}
        local grip = {[ADS_Canisters.HAND_TOOL_SPEC_NAME] = {isDrumProxy = true}}
        assert(focus(lid, grip) == nil, "a held drum has no use for an occupied place")
        point = focus(pallet.x - 1, grip)
        assert(point and point.kind == "drumPut" and point.returning and point.tool == grip)
        click(point)
        assert(handled[2][1] == 2 and handled[2][2])
        items[#items], byNode[133] = nil, nil

        -- The drum on a standing trolley has its own point, on foot with free hands.
        local cart = {rootNode = 140, x = -1.0, trolleySpec = {drum = {}, handPoint = {index = 1}}}
        local canChoose, placing = true, nil
        ADS_OilBarrels.DISPENSER_SPEC, ADS_OilBarrels.MODE_GROUND = "trolleySpec", 6
        ADS_OilBarrels.canChooseGround = function(item)
            assert(item == cart)
            return canChoose
        end
        ADS_DrumPlacement = {start = function(item) placing = item end}
        local palletTransform = localToWorld
        localToWorld = function(node, x, y, z)
            if node == 140 then return cart.x + x, y, 0 end
            return palletTransform(node, x, y, z)
        end
        items[#items + 1], byNode[140] = cart, cart
        held, empty = nil, false
        point = focus(cart.x)
        assert(point and point.kind == "drumGround" and point.text == "ads_barrel_ground_action: 7, 140")
        click(point)
        assert(placing == cart, "the click starts the choice of the place")
        canChoose = false
        assert(focus(cart.x) == nil, "a rolling trolley has no point")

        -- A light drum is also taken by hand, a held one goes on the empty trolley.
        local requested
        canChoose = true
        ADS_BarrelPallet.canTakeDrum = function(item) return item == cart and held == nil end
        ADS_BarrelPallet.canPlaceDrum = function(item) return item == cart and held or nil end
        ADS_BarrelPallet.requestDrum = function(item, index, _, isPlacing) requested = {item, index, isPlacing} end
        assert(focus(cart.x - 0.2).kind == "drumGround")
        point = focus(cart.x + 0.2)
        assert(point.kind == "drumTake" and not point.returning)
        click(point)
        assert(requested[1] == cart and requested[2] == 1 and not requested[3])
        held = {}
        point = focus(cart.x, grip)
        assert(point.kind == "drumPut" and point.returning and point.tool == grip)
        click(point)
        assert(requested[1] == cart and requested[3])
        held = nil
        ADS_DrumPlacement = nil
        items[#items], byNode[140] = nil, nil
        player.currentHandTool = hands
        hud.clearPickupPoints()
        ADS_BarrelPallet, ADS_OilBarrels, localToWorld = previousBarrels, previousOil, previousTransform
        items[#items], byNode[130], player.currentHandTool = nil, nil, canister
        hud.clearPickupPoints()
    end

    -- The wrench adds an offset installation marker. Neither bare hands nor
    -- other tools offer it, and clicking rechecks that carton.
    local mountPackages = {
        {"boxMount", "ads_thermometer_mount", "adsInstallationBox", "ADS_InstallationBox"},
        {"heaterMount", "ads_heater_delivery_install", "adsHeaterDelivery", "ADS_HeaterDelivery"},
        {"wo8Mount", "ads_wo8_delivery_install", "adsWasteOilDelivery", "ADS_WasteOilDelivery"}
    }
    for _, product in ipairs(mountPackages) do
        local kind, label, spec, module = unpack(product)
        local carton = {rootNode = 230, x = -1}
        carton[spec] = {node = 231}
        items[#items + 1], byNode[230], byNode[231] = carton, carton, carton
        local oldProject, oldHolder = project, ADS_Canisters.getHeldByPlayer
        local available, started = true, nil
        local originalTool, originalWorkshop = player.currentHandTool, ADS_PlayerWorkshop
        local mountingWrench = {}
        ADS_PlayerWorkshop = {isImpactWrench = function(tool) return tool == mountingWrench end}
        local placement = {
            isActive = function() return started ~= nil end,
            ICON = "images/icons/service/radial/installComponent.dds",
            getControlKey = function(item, p)
                assert(item == carton and p == player)
                if available then return label end
            end,
            start = function(item) started = item end
        }
        local oldMount, oldPlacement = ADS_WallMount, _G[module]
        if kind == "wo8Mount" then
            ADS_WallMount = {packages = {}}
            placement.packages = {[carton] = true}
            placement.getGroundBlock = function(item) return item.groundBlock end
        end
        _G[module] = placement
        ADS_Canisters.getHeldByPlayer = function() end
        local offset = hud.getStationMarkerDiameter() * 1.25
        project = function(x) return 0.5 + (x + 1) * 0.15, 0.5 - offset, 0.5 end
        hud.clearPickupPoints()
        for _, tool in ipairs({hands, originalTool}) do
            player.currentHandTool = tool
            hud.updatePickupPoints(player)
            assert(hud.getWorldControlFocus(player, true) == nil)
            rendered = {}
            hud.draw()
            assert(not findRendered("radial/installComponent.dds"))
        end
        player.currentHandTool = mountingWrench
        offset = 0
        hud.updatePickupPoints(player)
        assert(hud.getWorldControlFocus(player, true) == nil)
        offset = hud.getStationMarkerDiameter() * 1.25
        hud.updatePickupPoints(player)
        local point = hud.getWorldControlFocus(player, true)
        assert(point and point.kind == kind and point.item == carton and point.node == 231)
        texts, rendered = {}, {}
        hud.draw()
        assert(texts[label] and findRendered("radial/installComponent.dds"))
        local target, blockKey, action = hud.getFocus()
        assert(target == carton and blockKey == nil and action == label)
        if kind == "wo8Mount" then
            carton.groundBlock = "ads_wo8_lower"
            hud.updatePickupPoints(player)
            texts, rendered = {}, {}
            hud.draw()
            assert(texts[label] and texts[carton.groundBlock] and not hud.getWorldControlFocus(player, true))
            carton.groundBlock = nil
            hud.updatePickupPoints(player)
        end
        available = false
        hud.startAction(player)
        assert(started == nil)
        available = true
        hud.updatePickupPoints(player)
        assert(hud.startAction(player))
        assert(started == carton)
        texts, rendered = {}, {}
        hud.draw()
        assert(not findRendered("radial/installComponent.dds"), "markers hide as soon as the preview starts")
        player.currentHandTool, ADS_PlayerWorkshop = originalTool, originalWorkshop
        items[#items], byNode[230], byNode[231] = nil, nil, nil
        project, ADS_Canisters.getHeldByPlayer = oldProject, oldHolder
        ADS_WallMount, _G[module] = oldMount, oldPlacement
        hud.clearPickupPoints()
    end

    -- Only the wall outlet has a marker. Aiming at the machine selects the other end.
    dofile("scripts/items/ADS_Cables.lua")
    dofile("scripts/items/ADS_PowerOutlet.lua")
    local power = ADS_PowerOutlet
    local outlet = {rootNode = 107, isServer = true, adsPowerOutlet = {node = 108},
        getIsSynchronized = function() return true end, raiseDirtyFlags = function() end}
    local tractor = {rootNode = 109, spec_AdvancedDamageSystem = {}, getLastSpeed = function() return 0 end,
        getIsMotorStarted = function() return false end, getIsADSExcluded = function() return false end,
        getIsSynchronized = function() return true end}
    local oldProfile, oldThermal = ADS_VehicleProfile, ADS_Thermal
    local oldAccess = g_currentMission.accessHandler
    g_currentMission.accessHandler = {canPlayerAccess = function() return true end}
    ADS_VehicleProfile = {hasEngineBlockHeater = function(item) return item.fitted end}
    ADS_Thermal = {
        connectEngineBlockHeater = function(item, source) item.source = source return true end,
        disconnectEngineBlockHeater = function(item, source) assert(item.source == source) item.source = nil end
    }
    byNode[108], byNode[109] = {x = -1}, tractor
    local oldTargeter, oldWarning = player.targeter, g_currentMission.showBlinkingWarning
    local oldRay, hit, warning = RaycastUtil.raycastClosest
    local occluded, probes = false, 0
    RaycastUtil.raycastClosest = function()
        probes = probes + 1
        if not occluded then return hit end
    end
    player.targeter = {getClosestTargetedNodeFromType = function() return hit end}
    g_currentMission.showBlinkingWarning = function(_, message) warning = message end
    overlapSphere = function()
        assert(power.getHeldOutlet(player) == nil, "no pickup overlap scan while carrying the lead")
    end
    power.onFinalizePlacement(outlet)
    hud.clear(true)
    player.currentHandTool, aimedX = hands, -1
    local function expectFocus(item, key)
        hud.updatePickupPoints(player)
        local focused, label = hud.getPickupFocus(player)
        assert(focused == item and label == key, tostring(key))
    end
    do
        local function drawSocket(x, dt)
            aimedX, g_time = x, g_time + dt
            hud.updatePickupPoints(player)
            rendered = {}
            hud.draw()
            return findRendered("powerPlug.dds")
        end
        assert(not drawSocket(0, 0) and findRendered("servicePointMarker.dds"),
            "even a single wall outlet starts as a dot away from the reticle")
        ADS_Config.HUD.SOFT_FOCUS_CONE = false
        assert(drawSocket(0, 0) and not hud.getPickupFocus(player), "classic HUD restores the plug without activating it")
        local transform, side = worldToLocal, -1
        outlet.adsPowerOutlet.exterior = true
        worldToLocal = function(node, ...)
            if node == 108 then return 0, 0, side end
            return transform(node, ...)
        end
        hud.clearPickupPoints()
        assert(not drawSocket(-1, 0) and findRendered("servicePointMarker.dds"),
            "wrong-side locator stays a dot even under the reticle with the cone off")
        assert(not hud.getPickupFocus(player) and not hud.takeAtPickupPoint(player))
        side = 1
        assert(drawSocket(-1, 0) and hud.getPickupFocus(player) == outlet, "the usable side restores input between scans")
        side = -1
        assert(not drawSocket(-1, 0) and not hud.getPickupFocus(player))
        outlet.adsPowerOutlet.exterior, worldToLocal = nil, transform
        hud.clearPickupPoints()
        ADS_Config.HUD.SOFT_FOCUS_CONE = true
        assert(not drawSocket(0, 0))
        local half = ADS_Config.SERVICE_POINTS.MENU_OPEN_MS / 2
        drawSocket(-0.7, 0)
        local mid = assert(drawSocket(-0.7, half))
        local full = assert(drawSocket(-0.7, half))
        assert(full.height > mid.height and not hud.getPickupFocus(player), "a nearby plug grows before it can be clicked")
        aimedX = -1
    end
    expectFocus(outlet, "ads_outlet_take")
    assert(hud.takeAtPickupPoint(player) and power.getHeldOutlet(player) == outlet)
    expectFocus(outlet, "ads_outlet_return")
    assert(hud.takeAtPickupPoint(player) and power.getHeldOutlet(player) == nil)
    expectFocus(outlet, "ads_outlet_take")
    assert(hud.takeAtPickupPoint(player) and power.getHeldOutlet(player) == outlet)
    aimedX = 1
    expectFocus(nil, nil)
    hit = tractor.rootNode
    expectFocus(tractor, "ads_outlet_connect")
    expectFocus(tractor, "ads_outlet_connect")
    assert(probes == 1, "unchanged aim reuses visibility until the next scan")
    assert(warning == nil, "aim alone never shows a warning")
    occluded = true
    assert(hud.takeAtPickupPoint(player) and warning == nil, "a wall blocks the click")
    occluded = false
    assert(hud.takeAtPickupPoint(player) and warning == "ads_outlet_no_heater")
    assert(tractor.source == nil and power.getHeldOutlet(player) == outlet)
    tractor.fitted = true
    aimedX = 6 -- outlet off-screen, body targeted away from the geometrical center
    expectFocus(tractor, "ads_outlet_connect")
    rendered = {}
    hud.draw()
    assert(not findRendered("powerPlug.dds"), "vehicle never gets a plug marker")
    hit = nil
    assert(hud.takeAtPickupPoint(player) and tractor.source == nil, "stale focus cannot connect")
    hit = tractor.rootNode
    expectFocus(tractor, "ads_outlet_connect")
    assert(hud.takeAtPickupPoint(player) and tractor.source == outlet and power.getHeldOutlet(player) == nil)
    expectFocus(tractor, "ads_outlet_disconnect")
    assert(hud.takeAtPickupPoint(player) and tractor.source == nil)

    local replacement = {rootNode = 110, fitted = true, spec_AdvancedDamageSystem = {},
        getLastSpeed = tractor.getLastSpeed, getIsMotorStarted = tractor.getIsMotorStarted,
        getIsADSExcluded = tractor.getIsADSExcluded, getIsSynchronized = tractor.getIsSynchronized}
    byNode[replacement.rootNode] = replacement
    assert(power.request(outlet, "take") and power.request(outlet, "connect", tractor))
    hit, aimedX = nil, -1
    expectFocus(outlet, "ads_outlet_disconnect")
    assert(power.request(outlet, "disconnect", tractor, true))
    assert(power.request(outlet, "take") and power.request(outlet, "connect", replacement))
    assert(hud.takeAtPickupPoint(player) and replacement.source == outlet, "stale socket focus cannot disconnect a different vehicle")
    expectFocus(outlet, "ads_outlet_disconnect")
    assert(hud.takeAtPickupPoint(player) and replacement.source == nil)
    byNode[replacement.rootNode] = nil

    local otherOutlet = {rootNode = outlet.rootNode, isServer = true, adsPowerOutlet = {node = 108},
        getIsSynchronized = outlet.getIsSynchronized, raiseDirtyFlags = outlet.raiseDirtyFlags}
    power.onFinalizePlacement(otherOutlet)
    assert(power.request(outlet, "take") and power.request(outlet, "connect", tractor))
    hit, aimedX = tractor.rootNode, 6
    expectFocus(tractor, "ads_outlet_disconnect")
    assert(power.request(outlet, "disconnect", tractor, true))
    assert(power.request(otherOutlet, "take") and power.request(otherOutlet, "connect", tractor))
    assert(hud.takeAtPickupPoint(player) and tractor.source == otherOutlet, "stale vehicle focus cannot disconnect a different outlet")
    expectFocus(tractor, "ads_outlet_disconnect")
    assert(hud.takeAtPickupPoint(player) and tractor.source == nil)
    power.onDelete(otherOutlet)

    -- An appliance's own plug (mobile charger or air compressor): taken at its cup, put into the outlet, pulled there.
    local charger = {rootNode = 109}
    local heldBy, socket, request
    local oldCord = ADS_MainsCord
    ADS_MainsCord = {appliances = {[charger] = true},
        getPlugPoint = function() return 108 end,
        getHeld = function() return heldBy end, getOutlet = function() return socket end,
        canRequest = function(_, _, action, target) return (action == "plug" or action == "unplug") == (target ~= nil) end,
        request = function(item, action, target)
            assert(item == charger)
            request = action
            heldBy = action == "take" and charger or nil
            socket = action == "plug" and target or nil
            outlet.adsPowerOutlet.appliance = socket ~= nil and charger or nil
        end}
    hit = nil
    local oldCan = power.canRequest
    power.canRequest = function() return false end
    hud.clear(true)
    aimedX = -1
    expectFocus(charger, "ads_mainsCord_take")
    assert(hud.takeAtPickupPoint(player) and request == "take")
    hit = tractor.rootNode
    ADS_MainsCord.canRequest = function(_, _, action, target) return target ~= nil and action ~= "store" end -- at the outlet now
    expectFocus(outlet, "ads_mainsCord_plug")
    assert(hud.takeAtPickupPoint(player) and request == "plug")
    hit = nil
    expectFocus(outlet, "ads_mainsCord_unplug")
    assert(hud.takeAtPickupPoint(player) and request == "unplug" and outlet.adsPowerOutlet.appliance == nil)
    ADS_MainsCord, power.canRequest = oldCord, oldCan
    power.onDelete(outlet)
    hud.clear(true)

    -- Five adjacent markers overlap at this distance. Keep the owner for
    -- access checks, but take and return the lead at the nearest socket.
    local sockets = {}
    local bank = {rootNode = 107, isServer = true, adsPowerOutlet = {sockets = sockets},
        getIsSynchronized = outlet.getIsSynchronized, raiseDirtyFlags = outlet.raiseDirtyFlags}
    for i = 1, 5 do
        byNode[200 + i] = {x = -1 + (i - 3) * 0.076}
        sockets[i] = {isServer = true, adsPowerOutlet = {
            bank = bank, bankSlot = i, node = 200 + i, dirtyFlag = 2^(i - 1)}}
    end
    power.onFinalizePlacement(bank)
    for i, socketPoint in ipairs(sockets) do
        aimedX = byNode[200 + i].x + 0.02
        expectFocus(bank, "ads_outlet_take")
        rendered, texts = {}, {}
        hud.draw()
        assert(texts.ads_outlet_take and texts[i .. "/5"] and texts[i .. "/5"].x > texts.ads_outlet_take.x,
            "the focused socket number has its own badge")
        assert(texts.ads_outlet_take.alpha == 0.25, "each socket on the same bank gets a separate entrance")
        local focused = 0
        for _, glyph in ipairs(rendered) do
            if glyph.path:find("powerPlug.dds", 1, true) and glyph.color[1] < 0.05 then focused = focused + 1 end
        end
        assert(focused == 1 and not findRendered("servicePointRing.dds"), "socket banks stay quiet with one highlighted plug")
        assert(findRendered("powerPlug.dds").height < 0.076 * 0.15 * g_screenAspectRatio)
        assert(hud.takeAtPickupPoint(player) and power.getHeldOutlet(player) == socketPoint)
        expectFocus(bank, "ads_outlet_return")
        assert(hud.takeAtPickupPoint(player) and power.getHeldOutlet(player) == nil)
    end
    power.onDelete(bank)
    hud.clear(true)

    -- One switch opens the heater and timer wheels.
    do
        local fahrenheit = false
        GameSettings = {SETTING = {USE_FAHRENHEIT = "useFahrenheit"}}
        g_gameSettings = {getValue = function(_, name) return name == "useFahrenheit" and fahrenheit end}
        local oldInitEventClass = InitEventClass
        InitEventClass = function() end
        dofile("scripts/events/ADS_WallHeaterEvent.lua")
        InitEventClass = oldInitEventClass
        local heater = {rootNode = 211, isServer = true,
            getName = function() return "ADS W03 (3 kW)" end,
            adsWallHeater = {switch = 212, thermostat = 216, enabled = false, power = 3, mode = 3, target = 15},
            getIsSynchronized = outlet.getIsSynchronized}
        ADS_WallHeater = {instances = {[heater] = true}, setEnabled = function(item, enabled)
            assert(item == heater)
            item.adsWallHeater.enabled = enabled
        end, setMode = function(item, mode)
            assert(item == heater)
            item.adsWallHeater.mode = mode
        end, setTarget = function(item, target)
            assert(item == heater)
            item.adsWallHeater.target = target
        end, selectedPower = function(state)
            return state.power * (state.mode - 1) / 2
        end}
        local state = heater.adsWallHeater
        state.startHour, state.stopHour, state.timerEnabled = 23, 8, false
        ADS_WallHeater.setTimerEnabled = function(_, value) state.timerEnabled = value; return true end
        ADS_WallHeater.setStartHour = function(_, value) state.startHour = value; return true end
        ADS_WallHeater.setStopHour = function(_, value) state.stopHour = value; return true end
        ADS_WallHeater.isInSchedule = function() return false end
        local oldTranslation, oldWorldToLocal = getWorldTranslation, worldToLocal
        getWorldTranslation = function(node)
            if node == 212 or node == 217 then return -1, 3, 0 end
            if node == 216 then return -0.96, 3, 0 end
            return oldTranslation(node)
        end
        worldToLocal = function(node, x, y, z)
            if node == 211 then return x + 1, y - 3, z + 1 end
            return oldWorldToLocal(node, x, y, z)
        end

        local oldProjection, oldGetText = project, g_i18n.getText
        local diameter = hud.getStationMarkerDiameter()
        local aimedY, baseY = 3, 0
        project = function(x, y) return 0.5 + (x - aimedX) * 0.15, 0.5 + (y - aimedY) * 0.15, 0.5 end
        g_i18n.getText = function(_, key)
            if key == "ads_unit_kilowatt" then return "kW" end
            return key == "ads_roomHeater_status" and "%s  ·  %s (%.3g kW)  ·  %+d °%s" or key
        end
        local function aimHeater(dx, dy)
            aimedX = -1 + dx / (0.15 * g_screenAspectRatio)
            aimedY = 3 + (baseY + (dy or 0)) / 0.15
            hud.updatePickupPoints(player)
            return hud.getWorldControlFocus(player, true)
        end
        local function clickHeater(control)
            hud.activateWorldControl(player, control, control.label, nil, nil, control.expected)
            g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
        end
        local function rightClickHeater()
            hud.onHeaterRightClick(true, false)
            hud.onHeaterRightClick(false, true)
        end
        -- A localized caption may wrap at any word boundary. Check the complete text in reading order.
        local function hasCaption(text)
            if texts[text] then return true end
            for first, last in text:gmatch("()%s+()") do
                local a, b = texts[text:sub(1, first - 1)], texts[text:sub(last)]
                if a and b and a.y > b.y then return true end
            end
            return false
        end
        local function drawHeater()
            rendered, texts, bars = {}, {}, {}
            hud.draw()
        end
        local r = 0.092
        local point = aimHeater(0)
        assert(point and point.kind == "wallHeater" and point.label == "ads_roomHeater_controls")
        rightClickHeater()
        assert(aimHeater(0).label == "ads_roomHeater_controls")
        drawHeater()
        assert(findRendered("roomHeater.dds") and not findRendered("coolingFanDrive.dds"))
        assert(not findRendered("generatorSwitch.dds"))
        assert(not findRendered("servicePointWheel.dds") and not texts["15°"])
        assert(hasCaption("ads_roomHeater_off  ·  ads_roomHeater_full (3 kW)  ·  +15 °C"))
        wall = true
        clickHeater(point)
        wall = false
        assert(aimHeater(0).label == "ads_roomHeater_controls", "an obstacle during the click blocks opening")
        clickHeater(point)
        assert(not state.enabled and aimHeater(0).label == "ads_vs_button_close")
        drawHeater()
        assert(findRendered("servicePointWheel.dds") and findRendered("workshop_collapse.dds"))
        assert(findRendered("generatorSwitch.dds") and findRendered("workshop_work_time.dds") and texts["15°"])
        assert(texts["3 kW"] and texts.ads_roomHeater_target)
        assert(#aimHeater(0).page == 4 and not findRendered("removeComponent.dds"),
            "wall heater controls have four sectors with no packing action")
        fahrenheit = true
        drawHeater()
        assert(texts["59°"] and hasCaption("ads_roomHeater_off  ·  ads_roomHeater_full (3 kW)  ·  +59 °F"))
        fahrenheit = false
        point = aimHeater(0, r)
        assert(point.label == "ads_roomHeater_turnOn")
        rightClickHeater()
        assert(not state.enabled)
        clickHeater(point)
        assert(state.enabled and aimHeater(0, r).label == "ads_roomHeater_turnOff")
        drawHeater()
        assert(texts["ADS W03"] and texts.ads_ws_hold_player_pause, "enabled is distinct from heating")
        state.working = true
        drawHeater()
        assert(texts.ads_room_heating and not texts.ads_ws_hold_player_pause)
        state.working = false
        for _, issue in ipairs({"ads_roomHeater_noRoom", "ads_roomHeater_roomLimit"}) do
            state.roomIssue = issue
            drawHeater()
            assert(hasCaption(issue .. "  ·  ads_roomHeater_full (3 kW)  ·  +15 °C"))
        end
        state.roomIssue = nil
        point = aimHeater(-r)
        assert(point.label == "ads_roomHeater_changeMode")
        local previousMode = point.expected
        state.mode = 2
        drawHeater()
        assert(texts["1.5 kW"] and not texts["3 kW"])
        hud.activateWorldControl(player, point, point.label, nil, nil, previousMode)
        assert(state.mode == 2, "release does not cycle a setting changed during the press")
        clickHeater(point)
        assert(state.mode == 3)
        clickHeater(aimHeater(-r))
        drawHeater()
        assert(state.mode == 1 and findRendered("coolingFanDrive.dds"))
        assert(not texts["3 kW"] and not texts["0 kW"])
        rightClickHeater()
        assert(state.mode == 3, "reverse wraps from fan to full power")
        state.external = true
        assert(aimHeater(r).label == "ads_roomHeater_external")
        assert(aimHeater(0, -r).label == "ads_roomHeater_external")
        assert(aimHeater(-r).label == "ads_roomHeater_changeMode")
        state.external = false
        point = aimHeater(r)
        assert(point.label == "ads_roomHeater_changeTarget")
        clickHeater(point)
        drawHeater()
        assert(state.target == 20 and math.abs(texts["20°"].x - 0.5) < 1e-6)
        rightClickHeater()
        assert(state.target == 15)
        clickHeater(aimHeater(r))
        local aspect = g_screenAspectRatio
        g_screenAspectRatio = 21/9
        assert(aimHeater(-r).label == "ads_roomHeater_changeMode")
        assert(aimHeater(r).label == "ads_roomHeater_changeTarget")
        g_screenAspectRatio = aspect
        point = aimHeater(0.59*r, -0.81*r)
        assert(point.label == "ads_roomHeater_timer")
        clickHeater(point)
        assert(aimHeater(0).label == "button_back")
        rightClickHeater()
        assert(aimHeater(0).label == "button_back")
        drawHeater()
        assert(texts["23:00"] and texts["08:00"] and not texts["20°"])
        clickHeater(aimHeater(-r, -r/2))
        assert(state.startHour == 0 and state.stopHour == 8)
        rightClickHeater()
        assert(state.startHour == 23, "right click reverses the midnight transition")
        hud.onHeaterRightClick(true, false)
        aimHeater(r, -r/2)
        hud.onHeaterRightClick(false, true)
        assert(state.startHour == 23 and state.stopHour == 8, "switching sectors cancels a right click")
        hud.onHeaterRightClick(true, false)
        state.stopHour = 10
        hud.onHeaterRightClick(false, true)
        assert(state.stopHour == 10, "a remote update cancels the observed step")
        rightClickHeater()
        rightClickHeater()
        assert(state.stopHour == 8)
        clickHeater(aimHeater(r, -r/2))
        assert(state.stopHour == 9)
        clickHeater(aimHeater(0, r))
        assert(state.timerEnabled and aimHeater(0, r).label == "ads_roomHeater_disableTimer")
        clickHeater(aimHeater(0))
        assert(aimHeater(0).label == "ads_vs_button_close")
        drawHeater()
        assert(hasCaption("ads_roomHeater_waitTimer  ·  ads_roomHeater_full (3 kW)  ·  +20 °C"))
        aimHeater(r)
        drawHeater()
        assert(texts["23:00"] and texts.ads_roomHeater_from, "timer wait shows the next start across midnight")
        clickHeater(aimHeater(0))
        assert(aimHeater(0).label == "ads_roomHeater_controls")
        clickHeater(aimHeater(0))
        assert(aimHeater(0.2) == nil and aimHeater(0).label == "ads_roomHeater_controls", "looking away closes the wheel")

        -- The portable plug remains separate from the shared marker.
        heater.adsWallHeater.portable = true
        local oldCord = ADS_MainsCord
        local plugTaken = false
        ADS_MainsCord = {appliances = {[heater] = true}, getPlugPoint = function() return 217 end,
            getHeld = function() end, getOutlet = function() end, getIsPowered = function() return false end,
            canRequest = function(_, _, action) return action == "take" end,
            request = function(_, action) plugTaken = action == "take" end}
        hud.clearPickupPoints()
        assert(aimHeater(0, 0) == nil and hud.getPickupFocus(player) == heater)
        assert(hud.takeAtPickupPoint(player) and plugTaken)
        baseY = diameter * 1.20
        assert(aimHeater(0).label == "ads_roomHeater_controls")
        texts = {}
        hud.draw()
        assert(hasCaption("ads_roomHeater_noPower  ·  ads_roomHeater_full (3 kW)  ·  +20 °C"))
        heater.adsWallHeater.roomIssue = "ads_roomHeater_noRoom"
        texts = {}
        hud.draw()
        assert(hasCaption("ads_roomHeater_noPower  ·  ads_roomHeater_full (3 kW)  ·  +20 °C"))
        clickHeater(aimHeater(0))
        assert(aimHeater(0, -r).label == "ads_roomHeater_timer" and not hud.getPickupFocus(player))
        assert(#aimHeater(0).page == 4 and aimHeater(-0.59*r, -0.81*r).label == "ads_roomHeater_timer")
        drawHeater()
        assert(texts["!"] and hasCaption("23:00 – 09:00  ·  ads_roomHeater_noPower"),
            "loss of supply takes precedence over timer wait and room issues")
        local held = player.currentHandTool
        player.currentHandTool = {}
        hud.updatePickupPoints(player)
        assert(hud.getWorldControlFocus(player) == nil, "held tools keep their primary action")
        player.currentHandTool = held
        ADS_MainsCord, project, g_i18n.getText = oldCord, oldProjection, oldGetText
        getWorldTranslation, worldToLocal = oldTranslation, oldWorldToLocal
        ADS_WallHeater, ADS_WallHeaterEvent = nil, nil
        hud.clear(true)
    end

    -- A static T20M projects a reset marker at its button. A T10 has no action.
    do
        local oldInitEventClass = InitEventClass
        InitEventClass = function() end
        dofile("scripts/events/ADS_ThermometerResetEvent.lua")
        InitEventClass = oldInitEventClass
        local t20 = {rootNode = 213, isServer = true, adsThermometer = {reset = 214, current = 12.5},
            getIsSynchronized = outlet.getIsSynchronized}
        local t10 = {rootNode = 215, isServer = true, adsThermometer = {},
            getIsSynchronized = outlet.getIsSynchronized}
        local resets = 0
        ADS_Thermometer = {instances = {[t20] = true, [t10] = true}, reset = function(item)
            assert(item == t20)
            resets = resets + 1
            return true
        end}
        local oldTranslation, oldWorldToLocal = getWorldTranslation, worldToLocal
        getWorldTranslation = function(node)
            if node == 214 then return -1, 2, 0 end
            return oldTranslation(node)
        end
        worldToLocal = function(node, x, y, z)
            if node == 213 or node == 215 then return x + 1, y - 2, z + 1 end
            return oldWorldToLocal(node, x, y, z)
        end

        aimedX = -1
        hud.updatePickupPoints(player)
        local point = hud.getWorldControlFocus(player, true)
        local label = "ads_thermometer_reset"
        assert(point ~= nil and point.item == t20 and point.kind == "thermometerReset"
            and point.node == 214 and point.label == label)
        texts, rendered = {}, {}
        hud.draw()
        assert(texts[label], "the focused reset marker shows the action label")
        assert(findRendered("workshop/vehicle_setup_undo.dds"), "the T-20M reset marker draws the reset arrow")
        wall = true
        hud.activateWorldControl(player, point, label)
        assert(resets == 0, "an obstacle appearing during the click blocks the reset")
        wall = false
        hud.activateWorldControl(player, point, label)
        assert(resets == 1)

        local held = player.currentHandTool
        player.currentHandTool = {}
        hud.updatePickupPoints(player)
        assert(hud.getWorldControlFocus(player) == nil, "held tools keep their primary action")
        player.currentHandTool = held
        hud.updatePickupPoints(player)
        point = hud.getWorldControlFocus(player, true)
        assert(point ~= nil and point.item == t20)
        ADS_Thermometer.instances[t20] = nil
        hud.activateWorldControl(player, point, label)
        assert(resets == 1, "a removed thermometer cannot receive a stale click")
        hud.updatePickupPoints(player)
        assert(hud.getWorldControlFocus(player) == nil)
        getWorldTranslation, worldToLocal = oldTranslation, oldWorldToLocal
        ADS_Thermometer, ADS_ThermometerResetEvent = nil, nil
        hud.clear(true)
    end

    RaycastUtil.raycastClosest = oldRay
    player.targeter, g_currentMission.showBlinkingWarning = oldTargeter, oldWarning
    ADS_VehicleProfile, ADS_Thermal, g_currentMission.accessHandler = oldProfile, oldThermal, oldAccess
end
-- A supported implement can call out the mobile workshop from its main wheel.
do
    dofile("scripts/core/ADS_ImplementState.lua")
    local hud = ADS_ServicePointHud
    hud.clear(true)
    if not hud.getHandsEnabled() then hud.toggleHands() end
    player.currentHandTool, player.farmId = hands, 1
    playerX, playerY, playerZ = 0, 0.8, 1
    vehicle.spec_AdvancedDamageSystem = nil
    vehicle.spec_AdvancedDamageSystemImplement = {implementCapabilities = {tillageProfile = "plow"}}
    vehicle.getCurrentStatus, vehicle.startFieldVisualInspectionProcess = nil, nil
    vehicle.getOwnerFarmId = function() return 1 end
    g_currentMission = {getNodeObject = function() return vehicle end, vehicleSystem = {vehicles = {vehicle}}}
    RaycastUtil.raycastClosest = function() return 1 end
    project = function() return aimX, aimY end
    raycastAll = function() end
    ADS_Workshop = {hasServicePartner = function() return false end}
    local destination, partsVehicle, inspectedVehicle
    ADS_Evacuation = {getPending = function() return nil end, hasPending = function() return false end}
    local implementReports, completed, observations = 0, 0, {}
    ADS_InspectionDialog.show = function(target)
        assert(target == vehicle)
        inspectedVehicle, implementReports = target, implementReports + 1
    end
    ADS_PreShiftInspectionEvent = {IMPLEMENT_REPORT = "implementReport", send = function(target, token)
        assert(target == vehicle, "pre-shift inspection submits against the target implement")
        if token == "implementReport" then
            completed = completed + 1
        else
            observations[#observations + 1] = token
        end
    end}
    ADS_EvacuationDialog = {show = function(target) destination = target end}
    ADS_PartsDialog = {show = function(target) partsVehicle = target end}
    local mobileTarget, mobileType, callOut
    AdvancedDamageSystem.WORKSHOP = AdvancedDamageSystem.WORKSHOP or {MOBILE = "mobile"}
    ADS_WorkshopDialog = {show = function(target, workshopType, _, options)
        mobileTarget, mobileType, callOut = target, workshopType, options ~= nil and options.callOut == true
    end}
    assert(ADS_ServicePoints.canInspect(vehicle, player), "the owner can enter implement wrench inspection")

    local function step()
        g_time = g_time + 500
        hud.update(player, player:getHeldHandTool(), true)
    end
    aimX, aimY = 0.65, 0.5
    step()
    rendered = {}
    hud.draw()
    assert(not findRendered("vehicles/tillagePlow.dds") and not findRendered("servicePointVehicle.dds"),
        "a lone implement outside the cone has no glyph or double rim")
    aimX = 0.57
    step()
    hud.draw()
    g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
    rendered = {}
    hud.draw()
    assert(findRendered("vehicles/tillagePlow.dds"), "main point uses its own plow icon")
    local idleIcon = findRendered("vehicles/tillagePlow.dds")
    local _, idleRim = vehicleRims()
    assert(idleRim and not findRendered("servicePointRing.dds"), "the idle implement has no wave")
    g_time = g_time + 700
    rendered = {}
    hud.draw()
    local _, laterRim = vehicleRims()
    assert(not findRendered("servicePointRing.dds") and laterRim.height == idleRim.height
        and laterRim.color[4] == idleRim.color[4]
        and findRendered("vehicles/tillagePlow.dds").height == idleIcon.height,
        "the idle implement and its outline stay still")

    local function openWheel()
        aimX, aimY = 0.5, 0.5
        step()
        step()
    end
    local labels = {"ads_inspection_preshift", "ads_ws_evacuation", "ads_parts_button",
        "ads_ingame_menu_header_vehicle", "ads_inspection_call_mobile_service"}
    openWheel()
    rendered = {}
    hud.draw()
    assert(findRendered("vehicles/tillagePlow.dds").height < idleIcon.height
        and not findRendered("servicePointRing.dds"), "the implement contracts into the hub without a wave")
    for index, expected in ipairs(labels) do
        aimAtChoice(index, #labels)
        step()
        local subject, block, label = hud.getFocus()
        assert(subject == vehicle and label == expected, "implement sector " .. index)
        assert(block == nil, "available service sector")
    end
    openedHub = nil
    aimAtChoice(4, #labels)
    step()
    hud.startAction(player)
    assert(openedHub == vehicle, "the hub opens for the aimed implement")
    openWheel()
    aimAtChoice(5, #labels)
    step()
    hud.startAction(player)
    assert(mobileTarget == vehicle and mobileType == AdvancedDamageSystem.WORKSHOP.MOBILE and callOut,
        "mobile sector opens the selected implement in the call-out dialog")
    openWheel()
    aimAtChoice(1, #labels)
    step()
    hud.startAction(player)
    assert(inspectedVehicle == nil, "pre-shift sector enters scanning before the report")
    hud.clear()
    openWheel()
    aimAtChoice(2, #labels)
    step()
    hud.startAction(player)
    assert(destination == vehicle, "evacuation opens for the implement")
    openWheel()
    aimAtChoice(3, #labels)
    step()
    hud.startAction(player)
    assert(partsVehicle == vehicle, "parts open for the implement")

    dofile("scripts/core/ADS_Consumables.lua")
    ADS_Audio.play, ADS_Audio.stop = function() return true end, function() end
    local plowFinding = "ads_inspection_finding_plow_shares_chipped"
    ADS_VehiclePerformance = {CONDITION_KINDS = {COMPONENT = "component"}, isEntryApplicable = function() return true end,
        ConditionRegistry = {PLOW_SHARES_FAILURE = {kind = "component", componentId = "plowShares",
            inspection = {{startProgress = 0.25, additional = plowFinding}}}}}
    vehicle.getActiveBreakdowns = function() return breakdowns end
    ADS_ServicePoints.getLubricationPointOffset = function(_, key)
        if key == "implementJointLubrication" then return {0.6, 0.9, 0} end
        if key == "implementBearingLubrication" then return {-0.6, 0.9, 0} end
    end
    ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_POINT_MS = 100
    ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_CACHE_TIMEOUT = 60000
    ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_CACHE_ENABLED = true
    g_currentMission.time = 0
    assert(hud.getRemainingPreShiftPointCount(vehicle) == 3, "implement has its applicable grease and fastener checks")

    hud.clear()
    openWheel()
    aimAtChoice(1, #labels)
    step()
    hud.startAction(player)
    project = function(x)
        if x == 0.6 then return 0.5, 0.5 end
        return 0.8, 0.8
    end
    step()
    assert(select(3, hud.getFocus()) == "ads_lubrication_point_implement_joints",
        "the first grease point can be inspected with bare hands")
    hud.startAction(player)
    step()
    assert(hud.getRemainingPreShiftPointCount(vehicle) == 2 and completed == 0,
        "an individual check is cached without completing the inspection")
    assert(#observations == 1 and observations[1] == "implementJointLubrication",
        "individual implement point observation is sent to the server")
    assert(select(2, hud.getFocus()) == "ads_inspection_point_unchanged", "an unchanged result is not scanned again")

    -- Real R input on a partially cached report scans only the second point.
    project = function() return 0.5, 0.5 end
    aimed = true
    for _ = 1, 4 do tick() end
    key(Input.KEY_r, true)
    for _ = 1, 8 do tick() end
    key(Input.KEY_r, false)
    assert(implementReports == 1 and completed == 1, "holding R completes the remaining point and opens the report")
    assert(hud.getRemainingPreShiftPointCount(vehicle) == 0, "both readings are cached")

    hud.clear()
    assert(hud.startPreShiftAutoInspect(vehicle, player), "an unchanged cached inspection opens on demand")
    assert(implementReports == 2 and completed == 1, "reopening the cached report does not scan again")
    breakdowns.PLOW_SHARES_FAILURE = {breakdownProgress = 0.25}
    assert(hud.getRemainingPreShiftPointCount(vehicle) == 1, "a new visible finding requires a check despite the grease cache")
    assert(ADS_InspectionDialog.getFindingCondition(vehicle, "plowShares") == plowFinding,
        "the in-world implement point uses the specific observation")
    breakdowns.PLOW_SHARES_FAILURE = nil

    g_currentMission.time = 60001
    assert(hud.getRemainingPreShiftPointCount(vehicle) == 3, "implement inspection cache expires on mission time")
    hud.clear()
    hud.toggleHands()
    tick()
    assert(not hud.getHandsEnabled(), "hidden mode selected")
    key(Input.KEY_r, true)
    for _ = 1, 8 do tick() end
    key(Input.KEY_r, false)
    assert(implementReports == 3 and completed == 2,
        "holding R with hidden points completes the timed inspection and opens the report")
    assert(hud.getRemainingPreShiftPointCount(vehicle) == 0, "hidden inspection repopulates the same cache")
    key(Input.KEY_r, true)
    for _ = 1, 8 do tick() end
    key(Input.KEY_r, false)
    assert(implementReports == 4 and completed == 2, "hidden cached report reopens without another inspection")

    hud.toggleHands()
    hud.clear()
    project = function() return aimX, aimY end
    openWheel()
    aimAtChoice(1, #labels)
    step()
    hud.startAction(player)
    aimX, aimY = 0.5, 0.586
    step(); step()
    ADS_ToolCase = {getAimedCase = function() return nil end, getMarker = function() return nil end}
    hud.updateCase(player)
    rendered = {}
    hud.draw()
    assert(findRendered("radial/workshopOverview.dds"), "completed scan offers the View report button")
    assert(hud.getCaseChoice(player) == "ads_wrench_view_report", "View report pill is actionable")
    do
        local depth, shift, markerY = 0.3, 0, 0.5
        local oldProject = project
        project = function(x)
            if x == 0.6 then return 0.5 + shift, markerY, depth end
            if x == -0.6 then return 0.8, 0.8, 0.4 end
            return 0.5, 0.586, 0.5
        end
        local oldClip, oldRender = setTextClipArea, renderText
        local clip, reportClips
        setTextClipArea = function(l, b, r, t)
            clip = {l, b, r, t}
        end
        renderText = function(x, y, size, text)
            if text == "ads_wrench_view_report" then
                reportClips[#reportClips + 1] = clip or {0, 0, 1, 1}
            end
            oldRender(x, y, size, text)
        end
        local function checkOverlap(pointInFront, reportClickable, compact)
            reportClips = {}
            step()
            hud.updateCase(player)
            rendered = {}
            hud.draw()
            if compact then
                reportClips, rendered, g_time = {}, {}, g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
                hud.draw()
            end
            local _, marker = findRendered(hud.getPointIconPath("implementJointLubrication"))
            if compact then
                assert(not marker, "the peripheral grease point no longer draws a full glyph")
                for i, draw in ipairs(rendered) do
                    if draw.path:find("servicePointMarker.dds", 1, true) and draw.height < 0.01
                        and math.abs(draw.x + draw.width / 2 - 0.5 - shift) < 1e-6 then marker = i end
                end
            end
            local _, report = findRendered("radial/workshopOverview.dds")
            assert(marker and report and (marker > report) == pointInFront,
                "both elements draw in camera depth order even on partial overlap")
            assert((hud.getCaseChoice(player) == "ads_wrench_view_report") == reportClickable,
                "only the part behind the nearer marker stops accepting clicks")
            assert(#reportClips > 0, "the exposed part of the caption stays visible")
            if pointInFront then
                local left, right = false, false
                for _, area in ipairs(reportClips) do
                    local dx = math.max(area[1] - 0.5 - shift, 0.5 + shift - area[3], 0) * g_screenAspectRatio
                    local dy = math.max(area[2] - markerY, markerY - area[4], 0)
                    assert(dx * dx + dy * dy >= (0.039 * 0.5)^2 - 1e-8, "clip stays outside the whole marker")
                    if area[2] <= 0.5 and area[4] > 0.5 then
                        assert(area[3] < 0.5 + shift or area[1] > 0.5 + shift,
                            "report text must never paint over the nearer glyph")
                        left = left or area[3] < 0.5 + shift
                        right = right or area[1] > 0.5 + shift
                    end
                end
                if shift == 0 then assert(left and right, "caption survives on both sides of the marker") end
                assert(clip and clip[1] == 0 and clip[2] == 0 and clip[3] == 1 and clip[4] == 1,
                    "restore the full text clip for the following HUD elements")
            else
                assert(#reportClips == 1 and reportClips[1][1] == 0 and reportClips[1][3] == 1,
                    "a nearer button draws its full caption in one call")
            end
        end
        checkOverlap(true, false)
        markerY = 0.489 -- lower than the caption, as on the service van
        checkOverlap(true, false)
        markerY = 0.5
        shift = 0.04 -- intersects the end of the pill, away from its centre
        checkOverlap(true, true)
        depth = 0.7
        checkOverlap(false, true)
        shift = 0
        checkOverlap(false, true)
        shift = 0.25
        checkOverlap(false, true, true)
        ADS_Config.HUD.SOFT_FOCUS_CONE = false
        checkOverlap(false, true)
        ADS_Config.HUD.SOFT_FOCUS_CONE = true
        setTextClipArea, renderText = oldClip, oldRender
        project = oldProject
    end
    hud.selectCaseChoice(player)
    assert(implementReports == 5 and completed == 2, "View report opens the cached report without rescanning")
    ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_CACHE_ENABLED = false
    assert(hud.getRemainingPreShiftPointCount(vehicle) == 3, "disabling the cache counts every implement point again")

    -- Full manual scan with cache disabled finishes on the last point and opens the report without resending.
    hud.clear()
    project = function() return aimX, aimY end
    openWheel()
    aimAtChoice(1, #labels)
    step()
    hud.startAction(player)
    project = function(x)
        if x == 0.6 then return 0.5, 0.5 end
        return 0.8, 0.8
    end
    step()
    hud.startAction(player)
    step()
    assert(completed == 2, "first manual point does not finish the implement inspection")
    project = function(x)
        if x == -0.6 then return 0.5, 0.5 end
        return 0.8, 0.8
    end
    step()
    hud.startAction(player)
    step()
    assert(completed == 2, "second manual point does not finish while fasteners remain")
    local fastenersOffset = ADS_ServicePoints.getImplementFastenersOffset(vehicle)
    project = function(x)
        if math.abs(x - fastenersOffset[1]) < 0.01 then return 0.5, 0.5 end
        return 0.8, 0.8
    end
    step()
    hud.startAction(player)
    step()
    assert(completed == 3, "finishing the last manual point submits the implement inspection")
    project = function() return aimX, aimY end
    aimX, aimY = 0.5, 0.586
    step(); step()
    hud.updateCase(player)
    assert(hud.getCaseChoice(player) == "ads_wrench_view_report", "completed manual scan offers View report")
    hud.selectCaseChoice(player)
    assert(implementReports == 6 and completed == 3, "View report after manual completion sends no duplicate event")

    -- Zero-point implement offers View report immediately and submits on opening it.
    local getLubricationPointOffset = ADS_ServicePoints.getLubricationPointOffset
    local getFastenersOffset = ADS_ServicePoints.getImplementFastenersOffset
    ADS_ServicePoints.getLubricationPointOffset = function() return nil end
    ADS_ServicePoints.getImplementFastenersOffset = function() return nil end
    fault = false
    hud.clear()
    project = function() return aimX, aimY end
    openWheel()
    aimAtChoice(1, #labels)
    step()
    hud.startAction(player)
    aimX, aimY = 0.5, 0.586
    step(); step()
    hud.updateCase(player)
    assert(hud.getCaseChoice(player) == "ads_wrench_view_report", "zero-point implement immediately offers View report")
    hud.selectCaseChoice(player)
    assert(implementReports == 7 and completed == 4, "opening zero-point View report submits the inspection")

    -- Hidden wheels must not intercept clicks. Re-enabling restores wrench inspection.
    ADS_ServicePoints.getLubricationPointOffset = getLubricationPointOffset
    ADS_ServicePoints.getImplementFastenersOffset = getFastenersOffset
    ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_CACHE_ENABLED = true
    g_currentMission.time = g_currentMission.time + ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_CACHE_TIMEOUT + 1
    local impactWrench = {}
    ADS_PlayerWorkshop.isImpactWrench = function(tool) return tool == impactWrench end
    player.currentHandTool = impactWrench
    hud.toggleHands()
    step()
    hud.updateCase(player)
    assert(hud.getFocus() == nil and hud.getCaseChoice(player) == nil)
    hud.toggleHands()
    hud.clear()
    openWheel()
    aimAtChoice(6, 6)
    step()
    assert(select(3, hud.getFocus()) == "ads_inspection_preshift")
    hud.startAction(player)
    project = function(x)
        if x == 0.6 then return 0.5, 0.5 end
        return 0.8, 0.8
    end
    step()
    assert(select(3, hud.getFocus()) == "ads_lubrication_point_implement_joints")
    hud.startAction(player)
    step()
    assert(hud.getRemainingPreShiftPointCount(vehicle) == 2, "manual check with the wrench uses the pre-shift cache")

    project = function() return 0.5, 0.586 end
    step()
    hud.updateCase(player)
    assert(hud.getCaseChoice(player) == "ads_wrench_auto_inspect", "auto-inspect is available with the wrench held")
    hud.selectCaseChoice(player)
    step(); step()
    assert(completed == 5 and hud.getRemainingPreShiftPointCount(vehicle) == 0,
        "auto-inspect checks the remaining point and records the completed pre-shift inspection")
    hud.updateCase(player)
    assert(hud.getCaseChoice(player) == "ads_wrench_view_report")
    hud.selectCaseChoice(player)
    assert(implementReports == 8 and completed == 5, "the wrench opens the pre-shift report")
end
do
    local hud = ADS_ServicePointHud
    hud.clear()
    if not hud.getHandsEnabled() then hud.toggleHands() end
    player.currentHandTool, player.farmId = hands, 1
    local carrier
    vehicle.spec_AdvancedDamageSystemImplement.implementCapabilities = {isTractorFrontLoader = true}
    vehicle.spec_AdvancedDamageSystemImplement.consumables = {implementJointLubrication = {level = 0.4}}
    function vehicle:getAttacherVehicle() return carrier end
    playerX, playerY, playerZ = 0, 0.8, 1
    ADS_UsedVehicles = nil
    ADS_ServicePoints.getLubricationPointOffset = function(_, key)
        if key == "implementJointLubrication" then return {0.6, 1, 0} end
    end
    local opened, callOut, observations, reports = {}, false, {}, 0
    ADS_PartsDialog = {show = function(target) opened.parts = target end}
    ADS_EvacuationDialog = {show = function(target) opened.recovery = target end}
    ADS_WorkshopDialog = {show = function(target, _, _, options)
        opened.mobile, callOut = target, options.callOut == true
    end}
    ADS_VehicleHubDialog = {show = function(target) opened.hub = target end}
    ADS_ServicePointOverrides = {
        isLocalAdmin = function() return true end,
        pointId = function(family, key, role) return family .. "/" .. key .. "/" .. role end,
        resolve = function(_, _, offset) return offset end
    }
    ADS_PointEditor = {isUsable = function() return true end}
    ADS_InspectionDialog.show = function(target) opened.report = target; reports = reports + 1 end
    ADS_PreShiftInspectionEvent = {IMPLEMENT_REPORT = "implementReport", send = function(target, key)
        assert(target == vehicle, "detached loader inspection belongs to the loader")
        observations[#observations + 1] = key
    end}
    local function step()
        g_time = g_time + 500
        hud.update(player, nil, true)
    end
    project = function() return aimX, aimY end
    local function choose(index, label)
        aimX, aimY = 0.5, 0.5
        step(); step()
        aimAtChoice(index, 5)
        step()
        assert(select(3, hud.getFocus()) == label, "detached loader radial sector " .. label)
        hud.startAction(player)
    end
    choose(2, "ads_ws_evacuation")
    assert(opened.recovery == vehicle, "recovery opens for the detached loader")
    choose(3, "ads_parts_button")
    assert(opened.parts == vehicle, "parts open for the detached loader's model")
    choose(5, "ads_inspection_call_mobile_service")
    assert(opened.mobile == vehicle and callOut, "mobile workshop is called out to the detached loader")
    choose(4, "ads_ingame_menu_header_vehicle")
    assert(opened.hub == vehicle, "the hub opens for the detached loader")
    hud.clear()
    assert(hud.getRemainingPreShiftPointCount(vehicle) == 1, "the only detached loader check is boom grease")
    assert(hud.startPreShiftAutoInspect(vehicle, player), "the detached loader starts a short inspection")
    step(); step()
    assert(reports == 1 and opened.report == vehicle and #observations == 2
        and observations[1] == "implementJointLubrication" and observations[2] == "implementReport",
        "one grease check records the detached loader report and opens it")
    carrier = {}
    hud.clear()
    aimX, aimY = 0.5, 0.5
    step(); step()
    assert(hud.getFocus() == nil and not hud.startPreShiftAutoInspect(vehicle, player),
        "mounting a loader removes its standalone wheel and inspection")
end
-- Shared pre-shift inspection caches the selected header by identity.
do
    local hud = ADS_ServicePointHud
    local combine = {spec_AdvancedDamageSystem = {}, getIsMotorStarted = function() return false end}
    local function makeHeader()
        return {spec_AdvancedDamageSystemImplement = {implementCapabilities = {header = {kind = "auger"}}}}
    end
    local header, spare = makeHeader(), makeHeader()
    local attached = header
    ADS_Headers = {getProfile = function(target) return target.spec_AdvancedDamageSystemImplement ~= nil end}
    ADS_Maintenance.getWorkshopHeader = function(target) if target == combine then return attached end end
    ADS_ServicePoints.getInspectionFluidOffset = function(target, key)
        if target == attached and key == "gearOil" then return {0, 0, 0} end
    end
    ADS_ServicePoints.getInspectionPointOffset = function(target, key)
        if target == attached and (key == "hydraulicOilFilter" or key == "implementBearingLubrication"
            or key == "implementFasteners") then return {0, 0, 0} end
    end
    ADS_InspectionDialog.getVisualFindings = function(target)
        return target == attached and {{componentId = "headerKnife"}} or {}
    end
    ADS_InspectionDialog.getInspectionPointCondition = function() return "visible" end
    ADS_InspectionDialog.getInspectionPointDetails = function() return nil end
    ADS_InspectionDialog.getFindingCondition = function() return "finding" end
    ADS_Utils.getVehicleNameBadge = function() return {text = "Test header"} end
    ADS_PreShiftInspectionEvent = nil
    ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_CACHE_ENABLED = true
    assert(hud.getRemainingPreShiftPointCount(combine) == 5,
        "head fluids, filter, grease, fasteners and finding add five timed checks")
    hud.revealManualPoints(combine)
    assert(hud.getRemainingPreShiftPointCount(combine) == 0, "combined checks are cached")
    attached = spare
    assert(hud.getRemainingPreShiftPointCount(combine) == 5, "a different cutter never inherits the cached readings")
    attached = nil
    assert(hud.getRemainingPreShiftPointCount(combine) == 0, "detaching removes all cutter checks")
end

-- Installed appliances use the wrench's registered primary action and retain the aimed item on press.
do
    local hud = ADS_ServicePointHud
    hud.clear(true)
    if not hud.getHandsEnabled() then hud.toggleHands() end
    local wrench = {typeName = "ADS_TEST.adsImpactWrench",
        getCarryingPlayer = function() return player end,
        getIsHeld = function(self) return player.currentHandTool == self end,
        addActionEvent = function(_, action, ...) return g_inputBinding:registerActionEvent(action, ...) end}
    wrench.getIsActiveForInput = wrench.getIsHeld
    local mounted = {
        {rootNode = 250, adsWallHeater = {}},
        {rootNode = 251, adsElectricityMeter = {}},
        {rootNode = 252, adsThermometer = {}},
        {rootNode = 253, adsPowerOutlet = {}, adsWallMount = {}},
        {rootNode = 254, adsPowerOutlet = {}},
        {rootNode = 255, adsWasteOilGenerator = {}}
    }
    local targetNode, blocked, working, miniInputs, requests = nil, false, false, 0, {}
    local repacking
    ADS_WallMount = {
        instances = {},
        getActiveDismantle = function() return repacking, 0.5 end,
        getDismantleNode = function(item, who)
            if who:getHeldHandTool() == wrench and ADS_WallMount.instances[item] then return item.rootNode end
        end,
        canSeeControl = function() return not blocked end,
        requestDismantle = function(item, who)
            assert(who == player)
            requests[#requests + 1] = item
            return true
        end
    }
    local wo8 = mounted[#mounted]
    ADS_WasteOilGenerator = {instances = {[wo8] = wo8.adsWasteOilGenerator}, getControlKey = function() end}
    ADS_WasteOilDelivery = {
        PACK = "ads_wo8_delivery_pack",
        packages = {},
        isActive = function() return false end,
        isBusy = function() return false end,
        getDismantleNode = function(item, who, showBlocked)
            assert(item == wo8 and who == player)
            if who:getHeldHandTool() == wrench and (showBlocked or not item.reason) then return item.rootNode, item.reason end
        end,
        requestDismantle = function(item, who)
            assert(item == wo8 and who == player)
            requests[#requests + 1] = item
            return true
        end
    }
    for _, item in ipairs(mounted) do
        if item ~= wo8 then ADS_WallMount.instances[item] = {node = item.rootNode} end
    end
    ADS_PlayerWorkshop = {
        isImpactWrench = function(tool) return tool == wrench end,
        isLocalWorking = function() return working end,
        isMiniGameActive = function() return working end,
        onMiniGameInput = function() miniInputs = miniInputs + 1 end,
        findWorkVehicle = function() end,
        setLocalInspectionWork = function() end
    }
    ADS_ToolCase.getLookAction = function() end
    player.currentHandTool, player.inputComponent, aimed = wrench, input, false
    g_currentMission.vehicleSystem.vehicles = {}
    RaycastUtil.raycastClosest = function() end
    local oldTranslation = getWorldTranslation
    getWorldTranslation = function(node)
        if node >= 250 and node <= 255 then return node, 1, 0 end
        return oldTranslation(node)
    end
    project = function(x) return x == targetNode and 0.5 or 0.75, 0.5 end
    HandTool.registerActionEvents(wrench)
    local function step()
        g_time = g_time + ADS_Config.SERVICE_POINTS.NEARBY_LOOK_INTERVAL_MS
        PlayerInputComponent.update(input, ADS_Config.SERVICE_POINTS.NEARBY_LOOK_INTERVAL_MS)
    end
    for index, item in ipairs(mounted) do
        targetNode = item.rootNode
        step()
        local label = item == wo8 and ADS_WasteOilDelivery.PACK or "ads_wallMount_pack"
        assert(hud.getFocus() == item and events.primary.active and events.primary.text == label)
        rendered = {}
        hud.draw()
        assert(findRendered("radial/removeComponent.dds"))
        events.primary.callback(1)
        events.primary.callback(0)
        assert(#requests == index and requests[index] == item, "press requests the aimed item's carton exactly once")
    end
    wo8.reason = "ads_wo8_stop_first"
    step()
    texts, rendered = {}, {}
    hud.draw()
    assert(select(2, hud.getFocus()) == wo8.reason and texts[wo8.reason] and findRendered("radial/removeComponent.dds"))
    events.primary.callback(1)
    events.primary.callback(0)
    assert(#requests == #mounted, "a disabled WO-8 marker is descriptive only")
    wo8.reason = nil
    step()
    assert(select(2, hud.getFocus()) == nil)

    targetNode = mounted[1].rootNode
    events.primary.callback(1)
    assert(#requests == #mounted, "moving to another item before the click cannot repack either item")
    repacking = mounted[2]
    step()
    rendered = {}
    hud.draw()
    assert(findRendered("servicePointProgress.dds") and findRendered("radial/removeComponent.dds"))
    assert(not events.primary.active and hud.getFocus() == nil, "the running wrench owns the action")
    events.primary.callback(1)
    assert(#requests == #mounted, "only one installation at a time")
    repacking = nil
    step()
    blocked = true
    events.primary.callback(1)
    assert(#requests == #mounted, "an obstacle appearing before the click blocks the cached marker")
    step()
    rendered = {}
    hud.draw()
    assert(hud.getFocus() == nil and not events.primary.active and not findRendered("radial/removeComponent.dds"))
    blocked, working = false, true
    step()
    events.primary.callback(1)
    assert(hud.getFocus() == nil and miniInputs == 1 and #requests == #mounted, "vehicle work retains wrench input")

    working = false
    hud.toggleHands()
    step()
    assert(hud.getFocus() == nil and not events.primary.active, "hidden service points have no wrench action")
    hud.toggleHands()
    player.currentHandTool = hands
    step()
    assert(hud.getFocus() == nil, "empty hands have no appliance dismantle action")
end
print("ADS bare-hand points: marker rendering, focus, toggle and contextual help transitions passed")

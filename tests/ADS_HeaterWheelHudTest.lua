g_currentModDirectory, g_currentModName, g_time, g_screenAspectRatio = "", "ADS_TEST", 0, 16 / 9
dofile("scripts/ADS_Config.lua")
ADS_Config.HUD.SHOW_SERVICE_POINTS = true
ADS_Config.HUD.SOFT_FOCUS_CONE = false

local player = {rootNode = 1, isControlled = true,
    getHeldHandTool = function() end,
    getAreHandsHoldingObject = function() return false end,
    getIsInVehicle = function() return false end}
local heater = {rootNode = 3, adsWallHeater = {mode = 1, target = 20, startHour = 8, stopHour = 17}}
local screenX, screenY, accessible = 0.5, 0.5, true
g_localPlayer, g_currentMission = player, {}
g_cameraManager = {getActiveCamera = function() return 2 end}
g_gui = {getIsGuiVisible = function() return false end}
g_i18n = {getText = function(_, key)
    return key == "ads_roomHeater_status" and "%s %s %.1f %d %s" or key
end}
ADS_Canisters = {HAND_TOOL_SPEC_NAME = "proxy", canUsePickupPoint = function() return false end}
ADS_Utils = {getDisplayTemperature = function(value) return value, "C" end}
ADS_WallHeater = {instances = {[heater] = true}, selectedPower = function() return 3 end}
local requests, lastAction, lastSound = 0, nil, nil
ADS_Audio = {play2D = function(sound) lastSound = sound end}
ADS_WallHeaterEvent = {
    ACTION = {POWER = "power", MODE = "mode", TARGET = "target", TIMER = "timer", START = "start", STOP = "stop"},
    getAccessibleNode = function() if accessible then return 3 end end,
    getSetting = function(_, action) return action, 1 end,
    canStepBack = function(action) return action == "target" end,
    request = function(_, _, action, expected)
        assert((action == "power" or action == "mode") and expected == 1)
        requests, lastAction = requests + 1, action
        return true
    end
}
function getWorldTranslation(node) return 0, node == 3 and 1 or 0, 0 end
function project() return screenX, screenY, 0.5 end
function raycastAll() end
function overlapSphere() end
CollisionFlag = {STATIC_OBJECT = 1, BUILDING = 2, TERRAIN = 4, TREE = 8, VEHICLE = 16, DYNAMIC_OBJECT = 32}
GuiUtils = {getUVs = function() return {} end}
RenderText = {ALIGN_CENTER = 1, ALIGN_LEFT = 2}
function setTextAlignment() end
function setTextBold() end
function setTextColor() end
local drawn
function renderText(_, _, _, text) drawn[text] = true end
function getTextWidth() return 0.1 end
function drawFilledRect() end

Overlay = {new = function(path)
    return {setUVs = function() end, setRotation = function() end, setPosition = function() end,
        setColor = function(self, r, g, b, alpha) self.r, self.g, self.b, self.alpha = r, g, b, alpha end,
        setDimension = function(self, _, height) self.height = height end,
        render = function(self)
            if path == "images/textures/ui/servicePointWheel.dds" then
                drawn.wheelHeight = self.height
                drawn.wheelAlpha = math.max(drawn.wheelAlpha or 0, self.alpha)
            elseif path == "images/icons/service/portableEquipment/roomHeater.dds" then
                drawn.markerAlpha = self.alpha
            elseif path == "images/textures/ui/servicePointWheelArc.dds" then
                drawn.rim = {self.r, self.g, self.b}
            elseif path:match("generatorSwitch%.dds$") or path:match("workshop_work_time%.dds$") then
                drawn[path:match("[^/]+$")] = self.r
            end
        end}
end}

dofile("gui/hud/ADS_ServicePointHud.lua")
local hud = ADS_ServicePointHud
local duration = ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
local bounds = {}
local function draw()
    drawn = {}
    bounds.count = 0
    hud.draw(bounds)
    return drawn
end
local function update(elapsed)
    g_time = g_time + (elapsed or 0)
    hud.updatePickupPoints(player)
    return draw()
end
local function click(label)
    local point = assert(hud.getWorldControlFocus(player, true))
    assert(point.label == label, tostring(point.label) .. " expected " .. label)
    hud.activateWorldControl(player, point, point.label, nil, nil, point.expected)
end
local function almostEqual(a, b)
    return a ~= nil and b ~= nil and math.abs(a - b) < 1e-8
end

assert(update().markerAlpha == 1)
click("ads_roomHeater_controls")
local opening = update(duration / 2)
assert(opening.markerAlpha > 0 and opening.markerAlpha < 1 and opening.wheelHeight)
local opened = update(duration / 2)
assert(opened.wheelHeight > opening.wheelHeight and not opened.markerAlpha)

-- The top sector remains usable and the timer's Back control returns to the main wheel.
screenY = 0.408
update()
assert(bounds.count == 2 and almostEqual(bounds[1].top - bounds[1].bottom, opened.wheelHeight),
    "one warning exclusion for all sectors, plus the active caption")
assert(bounds[2].top < bounds[1].bottom and bounds[2].bottom < bounds[2].top)
click("power")
assert(requests == 1)
screenY = 0.592
update()
click("ads_roomHeater_timer")
screenY = 0.5
update(duration)
click("button_back")
update(duration)

click("ads_vs_button_close")
assert(hud.getWorldControlFocus(player) == nil, "the fold releases radial input immediately")
assert(almostEqual(draw().wheelHeight, opened.wheelHeight), "closing starts at the displayed size")
local folding = update(duration / 2)
assert(almostEqual(folding.wheelHeight, opening.wheelHeight))
assert(almostEqual(folding.wheelAlpha, opening.wheelAlpha))
assert(almostEqual(folding.markerAlpha, opening.markerAlpha), "closing reverses the opening cross-fade")

click("ads_roomHeater_controls")
local reopened = draw()
assert(almostEqual(reopened.wheelHeight, folding.wheelHeight), "reopening reverses the fold in place")
assert(almostEqual(update(duration / 2).wheelHeight, opened.wheelHeight))
click("ads_vs_button_close")
local closed = update(duration)
assert(not closed.wheelHeight and closed.markerAlpha == 1)

heater.adsWallHeater.external = true
click("ads_roomHeater_controls")
local neutral = update(duration)
assert(not neutral.rim and neutral["generatorSwitch.dds"] == 0.62 and neutral["workshop_work_time.dds"] == 0.62,
    "external controls are muted before hover and have no warning rim")
local function aimHeaterSector(index)
    local angle = (index - 1) * math.pi / 2
    screenX = 0.5 + math.sin(angle) * 0.092 / g_screenAspectRatio
    screenY = 0.5 - math.cos(angle) * 0.092
    return update()
end
for _, index in ipairs({1, 3, 4}) do
    local blocked = aimHeaterSector(index)
    assert(blocked.ads_roomHeater_external and blocked.rim[1] == 1 and blocked.rim[2] == 0.46,
        "each external control explains the block and shows a warning rim on hover")
    lastSound = nil
    click("ads_roomHeater_external")
    assert(requests == 1 and lastSound == "ui.radial.denied", "blocked controls refuse without sending a request")
end
local mode = aimHeaterSector(2)
assert(not mode.ads_roomHeater_external and mode.rim[2] ~= 0.46, "MODE keeps its regular selection styling")
click("mode")
assert(requests == 2 and lastAction == "mode", "MODE remains available under external control")
screenX, screenY = 0.5, 0.5
update()
click("ads_vs_button_close")
heater.adsWallHeater.external = nil
update(duration)

click("ads_roomHeater_controls")
update(duration)
screenY = 0.7
assert(update(duration / 2).wheelHeight and hud.getWorldControlFocus(player) == nil,
    "looking away releases interaction while the visible heater starts folding")
assert(update(duration / 2).wheelHeight < opened.wheelHeight)
assert(not update(duration / 2).wheelHeight)

screenY = 0.5
update()
click("ads_roomHeater_controls")
update(duration)
click("ads_vs_button_close")
accessible = false
assert(not update().wheelHeight, "access loss clears a closing wheel immediately")
accessible = true
local restored = update(ADS_Config.SERVICE_POINTS.NEARBY_LOOK_INTERVAL_MS)
assert(restored.markerAlpha == 1 and not restored.wheelHeight)

click("ads_roomHeater_controls")
update(duration)
click("ads_vs_button_close")
hud.clearPickupPoints()
assert(not draw().wheelHeight and not update().wheelHeight, "pickup cleanup discards the transition")

-- Hidden idle hands need no registry walk. Primary input can still resolve
-- a wall control and revealing the HUD restores normal scanning immediately.
local probes = 0
local accessibleNode = ADS_WallHeaterEvent.getAccessibleNode
ADS_WallHeaterEvent.getAccessibleNode = function(...)
    probes = probes + 1
    return accessibleNode(...)
end
g_currentMission.hud = {isVisible = false}
for i = 1, 3 do
    g_time = g_time + ADS_Config.SERVICE_POINTS.NEARBY_LOOK_INTERVAL_MS
    hud.updatePickupPoints(player)
end
assert(probes == 0 and hud.hasDeferredControls(player))
hud.resolveDeferredControls(player)
assert(probes > 0 and hud.getWorldControlFocus(player).item == heater)
hud.updatePickupPoints(player)
g_currentMission.hud.isVisible = true
assert(update().markerAlpha == 1 and not hud.hasDeferredControls(player))
click("ads_roomHeater_controls")
local queries = 0
ADS_FieldServiceSkid = {getHolderPoints = function() queries = queries + 1 end}
ADS_DailyShutters = {collectHudPoints = function() queries = queries + 1 end}
screenY = 0.408
update(duration)
assert(hud.hasExclusiveWheel(player) and hud.getSkidHolderPoints(player) == nil)
assert(queries == 0 and hud.getWorldControlFocus(player, true).label == "power",
    "a station cannot steal the heater sector or draw behind the open dial")
hud.clearPickupPoints()
assert(not hud.hasExclusiveWheel(player))

print("ADS_HeaterWheelHudTest passed")

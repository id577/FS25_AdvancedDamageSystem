-- Run the real ADS layout and timing against a scaled HUD without an FS25 renderer.
local function noop() end
g_currentModDirectory, g_currentModName, g_time = "", "ADS", 100
g_screenWidth, g_screenHeight = 1920, 1080
g_hudAnchorRight, g_hudAnchorBottom = 0.965, 0.03
Class = function(class) return {__index = class} end
InputHelpDisplay, Vehicle, SpeedMeterDisplay = {drawInputHelpElement = noop}, {showInfo = noop}, {draw = noop}
Utils = {appendedFunction = noop, overwrittenFunction = noop}
RenderText = {ALIGN_LEFT = 1, VERTICAL_ALIGN_BOTTOM = 2, VERTICAL_ALIGN_MIDDLE = 3}
setTextBold, setTextColor, setTextVerticalAlignment, setTextAlignment, drawFilledRect = noop, noop, noop, noop, noop
local native = {notificationQueue = {{}}, bgRight = {height = 25 / 1080}, notificationOffsetY = 6 / 1080,
    progressBars = {}, getPosition = function() return g_hudAnchorRight, 0.9 end}
local legacy = 0
g_currentMission = {hud = {sideNotifications = native}, showBlinkingWarning = function() legacy = legacy + 1 end}
local scale, measures, labels, frame, icons = 1, 0, {}, nil, {}
local function width(size, text) return #text * size * 0.52 * g_screenHeight / g_screenWidth end
function getTextWidth(size, text)
    measures = measures + 1
    return width(size, text)
end
function renderText(x, y, size, text)
    local pad = 1 / g_screenWidth
    assert(x >= frame.left - pad and x + width(size, text) <= frame.right + pad, text)
    assert(y > frame.bottom and y < frame.top, text)
    labels[text] = (labels[text] or 0) + 1
end
local function icon(path)
    return {setPosition = noop, setDimension = noop, setColor = noop, render = function() icons[path] = true end}
end
Overlay = {new = function(path)
    assert(io.open(path, "rb")):close()
    return icon(path)
end}
g_overlayManager = {createOverlay = function(_, path) return icon(path) end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("gui/hud/ADS_Hud.lua")
local hud = setmetatable({modDirectory = "", activityIcons = {}}, {__index = ADS_Hud})
function hud:scalePixelValuesToScreenVector(w, h) return w * scale / g_screenWidth, h * scale / g_screenHeight end
function hud:scalePixelToScreenHeight(n) return n * scale / g_screenHeight end
function hud:scalePixelToScreenWidth(n) return n * scale / g_screenWidth end
function hud:drawPanelBackground() end
function hud:drawActivityFrame(x, y, w, h, color, alpha, bounds)
    ADS_Hud.drawActivityFrame(self, x, y, w, h, color, alpha, bounds)
    assert(bounds.left >= 0 and bounds.right <= 1 and bounds.bottom > 0 and bounds.top < 1)
    frame = bounds
    frame.tone, frame.opacity = color, alpha
end
local function draw(ms)
    g_time, labels, icons, measures = g_time + ms, {}, {}, 0
    hud:drawEventNotices()
end
ADS_Utils.showWarning("Before HUD", 2000)
assert(legacy == 1 and not ADS_Hud.showSideNotice("Tractor", "No HUD"))
ADS_Main = {hud = hud}
ADS_Utils.showWarning("Engine stalled", 5000, "ads_breakdowns_engine_stalled_message")
draw(90)
local center = hud.centerWarnings
assert(center.opacity > 0 and center.opacity < 1 and center.top < 0.5 and icons["ads_DashboardHud.engine"])
local entered = center[1].started
draw(500)
assert(measures == 0 and center.opacity == 1 and center.tone[2] == 0.36)
ADS_Utils.showWarning("Engine stalled", 5000, "ads_breakdowns_engine_stalled_message")
ADS_Utils.showWarning("PTO off", 4000, "ads_breakdowns_pto_auto_disengage_message")
draw(200)
assert(#center == 2 and center[1].started == entered and center.opacity == 1)
assert(labels["PTO off"] == 1 and labels["Engine stalled"] == 1 and legacy == 1)
assert(icons["images/icons/workshop/workshop_performance_pto_torque.dds"])
g_currentMission.hud.warningDisplay = {warnings = {{text = "Game warning"}},
    getPosition = function() return 0.5, 0.4 end}
draw(0)
assert(center.top < 0.4 - 31 / 1080)
g_currentMission.hud.warningDisplay = nil
hud.workBounds = {left = 0.3, right = 0.7, top = 0.37, bottom = 0.05}
hud.notificationPanel = {left = 0.32, right = 0.68, top = 0.54, bottom = 0.38}
draw(16)
assert(center.bottom > 0.54 and hud.workBounds.top == 0.37)
hud.workBounds, hud.notificationPanel = nil, nil
draw(3800)
assert(#center == 1 and labels["Engine stalled"] and not labels["PTO off"])
draw(900)
assert(center.opacity < 1 and center.opacity > 0)
draw(100)
assert(not hud.centerWarnings)
ADS_Utils.showWarning("Hydraulic pressure has dropped", 3600, "ads_symptom_pressure")
draw(300)
assert(hud.centerWarnings.tone[2] == 0.36 and hud.centerWarnings[1].icon == "warning",
    "critical pressure alert must not identify the failed hose")
draw(3600)
assert(not hud.centerWarnings)
g_i18n = {getText = function(_, key) return key end}
for i = 1, 10 do
    ADS_Utils.showWarningKey("ads_battery_terminals_disconnected_warning", 300)
    draw(100)
    assert(icons["ads_DashboardHud.battery"] and #hud.centerWarnings == 1 and (i == 1 or hud.centerWarnings.opacity == 1))
end
draw(210)
assert(not hud.centerWarnings)

-- A stop and an unpaid follow-up can both arrive during the same tutorial.
hud.notificationPanel = {persistentDurationMs = 60000}
assert(ADS_Hud.showNotification("Inspect the tractor", 0, "Repair"))
local tip = hud.notificationPanel
local deadline, started = tip.endTime, tip.startedAt
tip.left, tip.right, tip.bottom, tip.top = 0.34, 0.66, 0.05, 0.28
assert(ADS_Hud.showNotification("Too far away", 3000, nil, nil, "stopped"))
assert(ADS_Hud.showNotification("Insufficient funds", 6000, nil, nil, "funds"))
ADS_Hud.hideNotification(true)
draw(200)
local notices = hud.centerWarnings
local function close(a, b) return math.abs(a - b) <= 1 / g_screenHeight end
assert(#notices == 2 and close(notices.bottom, tip.top + 10 / g_screenHeight))
assert(icons["images/icons/workshop/workshop_status_fault.dds"] and icons["images/icons/workshop/workshop_total_cost.dds"])
assert(tip.isPersistent and tip.title == "Repair" and tip.text == "Inspect the tractor" and tip.startedAt == started)
draw(2800)
assert(#notices == 1 and labels["Insufficient funds"] and not labels["Too far away"])
draw(3000)
assert(not hud.centerWarnings and tip.isVisible and tip.endTime == deadline and tip.text == "Inspect the tractor")
hud.notificationPanel = nil

-- Each pass must use the current wheel and caption, even when the previous
-- frame had a longer label. Horizontal neighbours leave the original anchor free.
ADS_Utils.showWarning("Engine stalled", 5000, "ads_breakdowns_engine_stalled_message")
g_time = g_time + 200
local wheel = {bottom = 0.366, top = 0.634, left = 0.42, right = 0.58}
local caption = {bottom = 0.295, top = 0.363, left = 0.4, right = 0.6}
local visible = true
ADS_ServicePointHud = {draw = function(bounds)
    assert(bounds.count == 0)
    if visible then bounds[1], bounds[2], bounds.count = caption, wheel, 2 end
end}
ADS_DebugPanel = {getIsCursorActive = function() return true end, draw = noop}
g_currentMission.hud.isVisible = true
hud.drawCanisterPour, hud.drawFieldInspectionActivity, hud.drawHandActivity = noop, noop, noop
hud.drawHandActionHint, hud.drawHeldSupply, hud.drawNotificationPanel = noop, noop, noop
hud:draw()
assert(close(hud.centerWarnings.top, caption.bottom - 10 / g_screenHeight))
scale = 1.4
hud:draw()
assert(close(hud.centerWarnings.top, caption.bottom - 14 / g_screenHeight))
hud.notificationPanel = tip
hud:draw()
assert(close(hud.centerWarnings.bottom, wheel.top + 14 / g_screenHeight), "no space between the wheel and the tutorial")
hud.notificationPanel, scale = nil, 1
wheel.left, caption.left, wheel.right, caption.right = 0.8, 0.8, 0.95, 0.95
hud:draw()
assert(close((frame.top + frame.bottom) / 2, 0.36))
visible = false
wheel.left, caption.left = 0.42, 0.4
hud:draw()
assert(close((frame.top + frame.bottom) / 2, 0.36))
ADS_ServicePointHud = nil

-- Native boxes are centred on the first row, not on the entire stack.
local heights, wrapping = 0, 0
function setTextWrapWidth(value) wrapping = value end
function getTextHeight(size, text)
    heights = heights + 1
    assert(wrapping == 0.4)
    return text == "Long" and size * 3 or size
end
local display = {warnings = {{text = "Short"}}, textSize = 16 / 1080, maxTextWidth = 0.4,
    getPosition = function() return 0.5, 0.4 end}
g_currentMission.hud.warningDisplay = display
hud.workBounds = {left = 0.32, right = 0.68, bottom = 0.04, top = 0.39}
draw(16)
assert(close(frame.bottom, 0.4 + (18 + 28 + 10) / 1080) and wrapping == 0)
draw(16)
assert(heights == 2, "unchanged native warning uses cached text heights")
display.warnings[1].text = "Long"
draw(16)
assert(close(frame.bottom, 0.4 + (34 + 34 + 10) / 1080) and heights == 4)
g_currentMission.hud.warningDisplay, hud.workBounds = nil, nil
draw(5000)

assert(ADS_Hud.showSideNotice("Vector 620", "Hydraulic hose burst", "warning", "hose"))
draw(0)
local queue = hud.sideNotices
draw(500)
assert(queue[1].top < 0.9 - 31 / 1080 and #native.notificationQueue == 1)
assert(ADS_Hud.showSideNotice("DG7500", "Generator shut down due to overload", "critical", "power"))
assert(ADS_Hud.showSideNotice("Fendt 720 Vario", "Repair completed", "success", "done"))
draw(0)
draw(200)
assert(labels.ADS == 2 and labels.DG7500 and not labels["Fendt 720 Vario"] and not queue[3].started)
assert(queue[1].bottom > queue[2].top and queue[2].tone[2] == 0.36)
native.isSaving, native.progressBars[1] = true, {isVisible = true}
local before = queue[1].top
draw(16)
assert(queue[1].top < before - 80 / 1080 and measures == 0)
native.isSaving, native.progressBars[1], native.notificationQueue[1] = false, nil, nil
draw(250)
assert(queue[1].top > before)
scale = 1.4
draw(16)
assert(measures > 0 and queue[1].bottom > queue[2].top)
draw(4100)
assert(#queue == 2 and queue[1].title == "DG7500" and queue[2].started == g_time)
assert(queue[1].bottom > queue[2].top and labels["Fendt 720 Vario"])
draw(500)
assert(#queue == 1 and labels.ADS == 1 and labels["Repair completed"])
draw(4550)
assert(not hud.sideNotices)
-- The two EV panels already sit below the vanilla queue. Their screen
-- positions, including custom offsets, are authoritative at any HUD scale.
ADS_Compat = {register = noop}
dofile("scripts/compat/ADS_Compat_EnhancedVehicle.lua")
local function panel(left, bottom, top)
    return {bottomleft = {getPosition = function() return left, bottom end},
        topright = {getPosition = function() return left + 0.06, top - 0.01 end,
            getHeight = function() return 0.01 end, getWidth = function() return 0.01 end}}
end
local vehicle = {["spec_FS25_EnhancedVehicle.EnhancedVehicle"] = {}, spec_wearable = {}, spec_fillUnit = {}}
local evHud = {vehicle = vehicle, isCalculated = true, speedMeter = {vehicle = vehicle, isVehicleDrawSafe = true},
    dmgBox = panel(0.89, 0.79, 0.86), fuelBox = panel(0.90, 0.71, 0.78)}
local settings = {dmg = {enabled = true}, fuel = {enabled = true}}
ADS_Compat_EnhancedVehicle.ev = {ui_hud = evHud, hud = settings}
scale, native.notificationQueue[1] = 1, {}
assert(ADS_Hud.showSideNotice("Tractor", "Repair completed", "success", "done"))
draw(0)
local notice = hud.sideNotices[1]
draw(200)
assert(close(notice.top, 0.71 - 7 / 1080), "clear both EV panels without counting vanilla twice")
settings.fuel.enabled = false
local lowerTop = notice.top
draw(16)
assert(notice.top > lowerTop and notice.top < 0.79 - 7 / 1080, "ease upward through free space")
draw(250)
assert(close(notice.top, 0.79 - 7 / 1080))
evHud.dmgBox = panel(0.12, 0.79, 0.86)
draw(250)
assert(close(notice.top, 0.9 - 38 / 1080), "custom horizontal offset frees the ADS column")
evHud.dmgBox, evHud.fuelBox, settings.fuel.enabled = evHud.fuelBox, panel(0.89, 0.79, 0.86), true
draw(16)
assert(close(notice.top, 0.71 - 7 / 1080), "custom order still clears both panels immediately")
evHud.vehicle = nil
draw(250)
assert(close(notice.top, 0.9 - 38 / 1080), "no stale vehicle panels on foot")
draw(5000)

g_screenWidth, g_screenHeight, scale = 1280, 1024, 1.5
local sy = scale / g_screenHeight
native.bgRight.height, native.notificationOffsetY = 25 * sy, 6 * sy
native.notificationQueue = {{}, {}, {}}
evHud.vehicle = vehicle
evHud.dmgBox, evHud.fuelBox = panel(0.89, 0.60, 0.73), panel(0.90, 0.46, 0.59)
ADS_Utils.showWarning("The engine has overheated. Stop the vehicle and let it cool down.", 1000)
assert(ADS_Hud.showSideNotice("Tractor", "Repair completed", "success", "done"))
assert(ADS_Hud.showSideNotice("Generator", "Shut down", "critical", "power"))
draw(0)
draw(200)
center, queue = hud.centerWarnings, hud.sideNotices
assert(center.right > queue[1].left and center.top > 0.46 - 63 * sy,
    "test layout overlaps horizontally and would overlap after clearing EV alone")
assert(close(queue[1].top, center.bottom - 7 * sy) and queue[2].top < queue[1].bottom,
    "both side cards clear the center stack after clearing EV")
draw(5000)

evHud.dmgBox, settings.fuel.enabled = panel(0.89, 0.57, 0.70), false
assert(ADS_Hud.showSideNotice("Tractor", "Repair completed", "success", "done"))
draw(0)
draw(200)
notice = hud.sideNotices[1]
assert(close(notice.top, 0.57 - 7 * sy))
native.notificationQueue = {}
draw(16)
assert(close(notice.top, 0.9 - 7 * sy) and notice.bottom > 0.70,
    "jump immediately to the free slot above the custom EV box")
draw(5000)
g_isDedicatedServer = true
ADS_Utils.showWarning("Server", 100)
assert(ADS_Hud.showSideNotice("Server", "Hidden") and not hud.centerWarnings and not hud.sideNotices and legacy == 1)

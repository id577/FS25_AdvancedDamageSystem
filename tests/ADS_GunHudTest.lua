-- Exercise the real activity layout with native input glyphs and with only the ADS atlas.
local function noop() end
Class = function(class) return {__index = class} end
InputHelpDisplay, Vehicle, SpeedMeterDisplay = {drawInputHelpElement = noop}, {showInfo = noop}, {draw = noop}
Utils = {appendedFunction = noop, overwrittenFunction = noop}
RenderText = {ALIGN_LEFT = 1, ALIGN_RIGHT = 2, VERTICAL_ALIGN_MIDDLE = 3}
g_screenWidth, g_screenHeight = 1920, 1080
math.clamp = function(n, lo, hi) return math.max(lo, math.min(hi, n)) end
getTextWidth = function(size, text) return #text * size * 0.53 * 1080 / 1920 end
setTextBold, setTextColor, setTextVerticalAlignment, setTextAlignment, drawFilledRect = noop, noop, noop, noop, noop
g_i18n = {getText = function(_, key) return key == "ads_gun_flow" and "Flow" or key end}
GuiUtils = {getUVs = function(rect) return rect end}
local labels, cells, height, native, wheel, deleted = {}, {}, 0, nil, 0, 0
local panelOverlays = 0
function renderText(x, y, size, text) labels[text] = {x = x, y = y, size = size} end
Overlay = {new = function(path, x, y, w, h)
    if path == "panelRounded" then
        panelOverlays = panelOverlays + 1
        return {setPosition = noop, setColor = noop, setUVs = noop, render = noop, setDimension = noop,
            delete = function() deleted = deleted + 1 end}
    end
    return {setPosition = noop, setDimension = noop, setColor = noop, render = noop,
        delete = function() deleted = deleted + 1 end,
        setUVs = function(_, uv) cells[uv[1] / 64 + 1] = true end}
end}
InputAction = {ACTIVATE_HANDTOOL = "primary", ADS_GUN_LOCK = "lock"}
g_inputBinding = {getInputHelpMode = function() return 1 end}
g_inputDisplayManager = {controllerSymbols = {mouse_MOUSE_BUTTON_WHEEL_UPmouse_MOUSE_BUTTON_WHEEL_DOWN = {
    overlay = {renderCustom = function() wheel = wheel + 1 end}}}}
local iconRight, iconCenter, keyboard
InputGlyphElement = {new = function(_, w, h)
    return {baseWidth = w, baseHeight = h, getGlyphWidth = function() return w end,
        getPositionOffset = function() return w, -h * 0.1 end,
        setPosition = function(self, x, y) self.x, self.y = x, y end,
        setAction = function(self, action)
            self.action, self.hasButtonOverlays = action, not keyboard
            self.buttonOverlays = {[action] = {{renderCustom = function(_, x, y, width, height)
                native, iconRight, iconCenter = action, x + width, y + height / 2
            end}}}
        end,
        draw = function(self)
            assert(keyboard and self.isLeftAligned, "mouse buttons must use the explicit footer slot")
            local dx, dy = self:getPositionOffset()
            native, iconRight, iconCenter = self.action, self.x + dx + w, self.y + dy + h / 2
        end,
        delete = function() deleted = deleted + 1 end}
end}
dofile("gui/hud/ADS_Hud.lua")
local hud = setmetatable({modDirectory = "", panelBackgroundRounded = "panelRounded", activityIcons = {}}, {__index = ADS_Hud})
function hud:scalePixelToScreenHeight(n) return n / 1080 end
function hud:scalePixelToScreenWidth(n) return n / 1920 end
function hud:drawActivityFrame(x, y, w, h)
    height = h
    ADS_Hud.drawActivityFrame(self, x, y, w, h)
end
local gun = {actionText = "Lock trigger", wheelText = "Adjust flow", expansion = 0, percent = 80, maximum = 125,
    rateText = "3.20 L/s"}
local function draw(locked, expansion)
    labels, cells = {}, {}
    gun.locked, gun.expansion = locked, expansion
    gun.actionText, gun.badgeText = locked and "Stop" or "Lock trigger", locked and "LOCKED" or nil
    hud:drawActivityPanel("Refueling...", 0.25, "test", false, nil, {gun = gun, valueText = "22.1 / 88.0 gal",
        source = {label = "Station", valueText = "89.9 gal", fraction = 0.5}})
    local left, right = labels[gun.actionText], labels[gun.wheelText]
    assert(left.y == right.y and left.x + getTextWidth(left.size, gun.actionText) < 0.5 and right.x > 0.5)
    assert(left.y < labels.Station.y)
    if g_inputDisplayManager then
        assert(math.abs(left.x - iconRight - 5 / 1920) < 1e-8, "five pixels between bound icon and label")
        assert(math.abs(left.y - iconCenter) < 1e-8, "icon and label share a center line")
    end
    if locked then
        local badge = labels.LOCKED
        assert(cells[4] and badge.y == labels["Refueling..."].y)
        assert(badge.x + getTextWidth(badge.size, "LOCKED") < labels["22.1 / 88.0 gal"].x - getTextWidth(13/1080, "22.1 / 88.0 gal"))
    else
        assert(not labels.LOCKED and not cells[4])
    end
    return height
end
local normal = draw(false, 0)
assert(native == "lock" and wheel == 1 and not cells[1] and not cells[3])
assert(draw(true, 0) == normal and native == "primary" and wheel == 2)
assert(draw(true, 1) > normal and labels.Flow.y > labels.Stop.y and labels.Flow.y < labels.Station.y)
assert(panelOverlays == 9, "frame and lock badge must reuse the same nine overlay slices")
keyboard = true
draw(false, 0)
g_inputDisplayManager = nil
draw(true, 0)
assert(cells[2] and cells[3])
draw(false, 0)
assert(cells[1] and cells[3])

-- Adjacent grease types meet at a physical pixel at fractional HUD scales.
local greaseRects, amber, blue = {}, {0.937, 0.624, 0.153, 1}, {0.431, 0.561, 0.710, 1}
function drawFilledRect(x, y, w, h, r)
    if r == amber[1] or r == blue[1] then
        greaseRects[#greaseRects + 1] = {left = x, right = x + w, y = y}
    end
end
function hud:scalePixelToScreenHeight(n) return n * 0.83 / 1080 end
function hud:scalePixelToScreenWidth(n) return n * 0.83 / 1920 end
hud:drawActivityPanel("Greasing", 0.76, "test", false, nil, {
    segments = {{amount = 0.37, color = amber}, {amount = 0.39, color = blue}},
    legend = {{color = amber, text = "LIZARD 49%"}, {color = blue, text = "ORIGINAL 51%"}}
})
assert(#greaseRects == 4 and greaseRects[1].y == greaseRects[2].y)
assert(math.abs(greaseRects[1].right - greaseRects[2].left) < 1e-8, "grease segments meet without a seam")
assert(greaseRects[3].y < greaseRects[1].y and greaseRects[4].y == greaseRects[3].y)

-- Real inspection geometry, with the gun controls open at fractional HUD scale.
g_currentModDirectory, g_currentModName, g_screenAspectRatio = "", "ADS", 16/9
MessageDialog = {}
dofile("scripts/ADS_Config.lua")
dofile("gui/elements/ADS_ConsumableTooltip.lua")
dofile("gui/dialogs/ADS_InspectionDialog.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
dofile("gui/hud/ADS_ServicePointHud.lua")
local tip, accent
local createOverlay = Overlay.new
function Overlay.new(path, ...)
    if not path:find("servicePointMetrics.dds", 1, true) then return createOverlay(path, ...) end
    return {setColor = noop, setUVs = noop, render = noop, setPosition = function(_, x) tip = x end,
        setDimension = function(_, w) tip = tip + w / 2 end}
end
function hud:drawActivityFrame(x, y, w, h, color) accent = color end
local statusText = {
    ads_inspection_status_below_minimum = "Below minimum", ads_inspection_status_near_minimum = "Near minimum",
    ads_ws_detail_dipstick_in_range = "In range", ads_activity_level_maximum = "Maximum",
    ads_ws_detail_dipstick_above_maximum = "Above maximum"
}
function g_i18n:getText(key) return statusText[key] or key end
local function topUp(key, level, status)
    status = statusText[status]
    labels, tip = {}, nil
    hud:drawActivityPanel("Top up", level, "test", true, nil, {consumableKey = key, valueText = "12 L",
        source = {label = "Station", valueText = "89.9 gal", fraction = 0.5}, gun = gun})
    assert(labels[status] and labels[status].y == labels.MIN.y and labels.MIN.y > labels.Station.y)
    assert(labels[status].x + getTextWidth(labels[status].size, status) < labels.MIN.x)
    assert(labels.Station.y > labels[gun.actionText].y and accent == ADS_InspectionDialog.getDipstickBarColor(level, key))
    return tip, labels.MIN.x, labels.MAX.x
end
local low, minOil = topUp("motorOil", 0.70, "ads_inspection_status_below_minimum")
assert(low < minOil)
local near, minCoolant = topUp("coolant", 0.81, "ads_inspection_status_near_minimum")
assert(near > minCoolant and minCoolant > minOil)
local normalTip, min, max = topUp("motorOil", 0.90, "ads_ws_detail_dipstick_in_range")
assert(normalTip > min and normalTip < max)
assert(math.abs(topUp("motorOil", 1, "ads_activity_level_maximum") - max) < 1e-8)
assert(topUp("motorOil", 1.12, "ads_ws_detail_dipstick_above_maximum") > max)
hud:releaseGunControls()
hud:releaseGunControls()
assert(deleted == 12 and hud.activityPanelSlices == nil and next(hud.activityIcons) == nil,
    "release controls, shared icon and nine slices once")

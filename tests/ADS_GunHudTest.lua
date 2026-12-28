-- Exercise the real activity layout with native input glyphs and with only the ADS atlas.
local function noop() end
Class = function(class) return {__index = class} end
InputHelpDisplay, Vehicle, SpeedMeterDisplay = {drawInputHelpElement = noop}, {showInfo = noop}, {draw = noop}
Utils = {appendedFunction = noop, overwrittenFunction = noop}
RenderText = {ALIGN_LEFT = 1, ALIGN_RIGHT = 2, VERTICAL_ALIGN_MIDDLE = 3}
math.clamp = function(n, lo, hi) return math.max(lo, math.min(hi, n)) end
getTextWidth = function(size, text) return #text * size * 0.53 * 1080 / 1920 end
setTextBold, setTextColor, setTextVerticalAlignment, setTextAlignment, drawFilledRect = noop, noop, noop, noop, noop
g_i18n = {getText = function(_, key) return key == "ads_gun_flow" and "Flow" or key end}
GuiUtils = {getUVs = function(rect) return rect end}
local labels, cells, height, native, wheel, deleted = {}, {}, 0, nil, 0, 0
function renderText(x, y, size, text) labels[text] = {x = x, y = y, size = size} end
Overlay = {new = function()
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
local hud = setmetatable({modDirectory = "", panelBackgroundRounded = "", activityIcons = {}}, {__index = ADS_Hud})
function hud:scalePixelToScreenHeight(n) return n / 1080 end
function hud:scalePixelToScreenWidth(n) return n / 1920 end
function hud:drawPanelBackground(_, x, y, w, h)
    if w > 0.1 then height = h end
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
keyboard = true
draw(false, 0)
g_inputDisplayManager = nil
draw(true, 0)
assert(cells[2] and cells[3])
draw(false, 0)
assert(cells[1] and cells[3])
hud:releaseGunControls()
assert(deleted == 2)

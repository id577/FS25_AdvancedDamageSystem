-- Exercise the throttle panel draw path with a simulated HUD clock and scale.
g_currentModDirectory = ""
g_screenWidth, g_screenHeight = 1920, 1080
HUDDisplay, SpeedMeterDisplay = {}, {}
Vehicle, InputHelpDisplay = {showInfo = function() end}, {drawInputHelpElement = function() end}
Utils = {appendedFunction = function(first) return first end,
    overwrittenFunction = function(first) return first end}
function Class() return {} end
function math.clamp(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

RenderText = {ALIGN_CENTER = 1, ALIGN_LEFT = 0, VERTICAL_ALIGN_BOTTOM = 0}
local panels, labels, rects, icons
local textAlpha
function setTextAlignment() end
function setTextVerticalAlignment() end
function setTextBold() end
function setTextColor(_, _, _, alpha) textAlpha = alpha end
function renderText(x, y, size, value)
    labels[#labels + 1] = {x = x, y = y, size = size, value = value, alpha = textAlpha}
end
function drawFilledRect(x, y, width, height, red, green, blue, alpha)
    rects[#rects + 1] = {width = width, height = height, red = red, green = green, blue = blue, alpha = alpha}
end

dofile("scripts/ADS_Config.lua")
dofile("gui/hud/ADS_Hud.lua")

local spec = {}
local vehicle = {spec_AdvancedDamageSystem = spec}
AdvancedDamageSystem = {hasCVTAddon = function(target) return target.hasCVT == true end}
local speedBg = {x = 0.75, y = 0.06, height = 0.22}
g_currentMission = {hud = {speedMeter = {speedBg = speedBg}}}

local hud = setmetatable({vehicle = vehicle, scale = 1}, {__index = ADS_Hud})
function hud:scalePixelToScreenWidth(value) return value * self.scale / g_screenWidth end
function hud:scalePixelToScreenHeight(value) return value * self.scale / g_screenHeight end
function hud:drawPanelBackground(_, x, y, width, height, color)
    panels[#panels + 1] = {x = x, y = y, width = width, height = height, alpha = color[4]}
end
local icon = {
    setPosition = function() end,
    setDimension = function() end,
    setColor = function(self, _, _, _, alpha) self.alpha = alpha end,
    render = function(self) icons[#icons + 1] = self.alpha end
}
function hud:getActivityIcon() return icon end

local function draw(time)
    g_time = time
    panels, labels, rects, icons = {}, {}, {}, {}
    hud:drawThrottlePedalLimit()
end

local function near(actual, expected, message)
    assert(math.abs(actual - expected) < 0.000001, message .. ": got " .. tostring(actual))
end

local function assertLabel(value)
    assert(#labels == 1 and labels[1].value == value, "expected a single " .. value .. " label")
end

local function assertFill(fraction)
    local fill
    for _, rect in ipairs(rects) do
        if rect.red == 0.64 and rect.green == 0.77 and rect.blue == 0.074 then
            assert(fill == nil, "the vertical gauge has one fill rectangle")
            fill = rect
        end
    end
    if fraction == 0 then
        assert(fill == nil, "zero throttle leaves the track empty")
    else
        assert(fill ~= nil, "positive throttle fills the gauge")
        near(fill.width, hud:scalePixelToScreenWidth(10), "gauge fill width")
        assert(math.abs(fill.height - hud:scalePixelToScreenHeight(152 * fraction)) <= 1 / g_screenHeight,
            "gauge fill height follows throttle")
    end
    return fill
end

local function assertHidden()
    assert(#panels == 0 and #labels == 0 and #rects == 0 and #icons == 0,
        "inactive throttle HUD leaves no visible elements")
end

draw(0)
assertHidden()

spec.throttleAdjustmentModeActive = true
for _, example in ipairs({
    {0, "0%", 0},
    {0.7875, "79%", 0.7875},
    {1, "100%", 1},
    {-0.1, "0%", 0},
    {1.1, "100%", 1}
}) do
    spec.acceleratorPedalLimit = example[1]
    draw(100)
    assertLabel(example[2])
    assertFill(example[3])
end

local normalPanel = assert(panels[1], "the percentage has a panel")
local normalLabel = labels[1]
near(normalPanel.width, hud:scalePixelToScreenWidth(55), "panel width in HUD pixels")
assert(#icons == 1, "the panel draws one pedal icon")

vehicle.hasCVT = true
draw(100)
near(panels[1].x, normalPanel.x - hud:scalePixelToScreenWidth(70), "CVTAddon clearance")
near(panels[1].y, normalPanel.y, "CVTAddon preserves vertical alignment")
vehicle.hasCVT = false

hud.scale = 1.5
draw(100)
assert(math.abs(panels[1].width - normalPanel.width * hud.scale) <= 1 / g_screenWidth,
    "HUD scale changes panel width within one pixel")
assert(math.abs(panels[1].height - normalPanel.height * hud.scale) <= 1 / g_screenHeight,
    "HUD scale changes panel height within one pixel")
near(labels[1].size, normalLabel.size * hud.scale, "HUD scale changes label size")

spec.acceleratorPedalLimit = 0.79
draw(3000)
assertLabel("79%")
near(labels[1].alpha, 1, "label stays opaque while adjustment is active")

spec.throttleAdjustmentModeActive = false
spec.acceleratorPedalLimit = 1
draw(4750)
assertLabel("79%")
near(labels[1].alpha, 1, "label stays opaque through the start of the fade")
local panelAlpha = panels[1].alpha
local fillAlpha = assertFill(0.79).alpha
local iconAlpha = icons[1]
draw(4875)
assertLabel("79%")
near(labels[1].alpha, 0.5, "label fades halfway in the final 250 ms")
near(panels[1].alpha, panelAlpha * 0.5, "panel fades with its label")
near(assertFill(0.79).alpha, fillAlpha * 0.5, "fill fades with its label")
near(icons[1], iconAlpha * 0.5, "icon fades with its label")
draw(4999)
assertLabel("79%")
assert(labels[1].alpha > 0 and labels[1].alpha < 0.5, "label remains visible just before expiry")
draw(5000)
assertHidden()
draw(6000)
assertHidden()

print("ADS throttle HUD tests passed")

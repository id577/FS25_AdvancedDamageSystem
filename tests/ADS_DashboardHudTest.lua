dofile("scripts/ADS_Units.lua")
-- Exercise the actual HUD constructor, scaled cells and drawing together.
-- Mocked rendering verifies geometry/state only; game rendering is separate.
unpack = table.unpack or unpack
math.clamp = function(v, lo, hi) return math.min(math.max(v, lo), hi) end
g_currentModDirectory = ""
g_screenWidth, g_screenHeight = 1920, 1080
HUDDisplay = {}
HUD = {COLOR = {ACTIVE = {0.529, 0.706, 0, 1}}}
function Class() return {} end
Vehicle = {showInfo = function() end}
SpeedMeterDisplay = {draw = function() end}
InputHelpDisplay = {drawInputHelpElement = function() end}
Utils = {appendedFunction = function(first) return first end, overwrittenFunction = function(first) return first end}
RenderText = {ALIGN_LEFT = 0, ALIGN_CENTER = 1, ALIGN_RIGHT = 2, VERTICAL_ALIGN_BOTTOM = 0,
    VERTICAL_ALIGN_TOP = 1, VERTICAL_ALIGN_MIDDLE = 2}
local draws, texts, captions, maxTexts, currentColor, widthChecks = {}, {}, {}, {}, {}, 0
local currentBold = false
local currentAlignment, separatorDraws = RenderText.ALIGN_LEFT, {}
local dotDraws = {}
function setTextAlignment(value) currentAlignment = value end
function setTextVerticalAlignment() end
function setTextBold(value) currentBold = value end
function setTextColor(...) currentColor = {...} end
function getTextWidth(size, text) widthChecks = widthChecks + 1; return size * #text * 0.5 * 1080 / 1920 end
function renderText(x, y, size, text)
    texts[#texts + 1] = {x = x, y = y, size = size, text = text, color = currentColor,
        bold = currentBold, alignment = currentAlignment}
end
function drawFilledRect() end
local function overlay(name)
    return {name = name, width = 0, height = 0, visible = true, a = 1, color = {1, 1, 1, 1},
        setUVs = function(self, uvs) self.uvs = uvs end,
        setColor = function(self, r, g, b, a)
            self.color = {r or self.color[1], g or self.color[2], b or self.color[3], a or self.a}
            self.a = a or self.a
        end,
        setVisible = function(self, value) self.visible = value end,
        setPosition = function(self, x, y) self.x, self.y = x, y end,
        getPosition = function(self) return self.x, self.y end,
        setDimension = function(self, w, h) self.width, self.height = w, h end,
        render = function(self)
            if self.visible then
                draws[#draws + 1] = self
                if self.name:find("dashboardSeparator.dds", 1, true) then
                    separatorDraws[#separatorDraws + 1] = {x = self.x,
                        y = self.y + self.height * 4 / 6, width = self.width, height = 1 / g_screenHeight}
                end
                if self.name == "gui.gearBg" then
                    dotDraws[#dotDraws + 1] = {x = self.x, y = self.y, width = self.width, height = self.height}
                end
            end
        end}
end
Overlay = {new = function(name) return overlay(name) end}
Overlay.render = overlay("").render
g_overlayManager = {addTextureConfigFile = function() end, createOverlay = function(_, name) return overlay(name) end}
GuiUtils = {getUVs = function(uvs) return uvs end}
ADS_DebugPanel = {initialize = function() end}
local fahrenheit, electric, manual, cvt = false, false, false, false
GameSettings = {SETTING = {USE_FAHRENHEIT = 1}}
g_gameSettings = {getValue = function() return fahrenheit end}
g_i18n = {languageShort = "ru",
    formatNumber = function(_, value, decimals) return string.format("%." .. decimals .. "f", value) end,
    getText = function(_, key) error("Instrument captions must stay in English: " .. key) end}
ADS_VehiclePerformance = {COLORS = {DEFAULT = {0.1, 0.1, 0.1, 1},
    WARNING = {1, 0.7, 0, 1}, CRITICAL = {1, 0, 0, 1}, COOL = {0, 0, 1, 1}}}
AdvancedDamageSystem = {TRANSMISSION_TYPES = {MANUAL = 1}, hasCVTAddon = function() return false end,
    hasCVTTransmission = function() return cvt end, getIsElectricVehicle = function() return electric end}
ADS_VehicleProfile = {getTransmissionType = function() return manual and 1 or 2 end}
local temperatureState, highFlow, highPressure, pumpResolutions = nil, false, false, 0
local sampleTemperature, sampleFlow, samplePressure = 40, 60, 140
-- nil keeps the demand overlay off for the layout checks; see the demand block.
local sampleDemand = nil
ADS_Hydraulic = {getReadings = function(v)
    if v.spec_AdvancedDamageSystem.hydraulicReadings == nil then return nil end
    return sampleTemperature, sampleFlow, samplePressure, false, highFlow, highPressure, temperatureState
end, getDemandReading = function(v)
    if v.spec_AdvancedDamageSystem.hydraulicReadings == nil then return nil end
    return sampleDemand
end, resolvePump = function() pumpResolutions = pumpResolutions + 1; return {maxFlow = 120, relief = 210} end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/input/ADS_ThrottleControl.lua")
Drivable = {CRUISECONTROL_STATE_OFF = 0}
dofile("gui/hud/ADS_Hud.lua")
ADS_Hud.superClass = function() return {new = function() return setmetatable({}, {__index = ADS_Hud}) end} end
local hud = ADS_Hud:new()
local scale = 1
function hud:scalePixelToScreenWidth(v) return v * scale / 1920 end
function hud:scalePixelToScreenHeight(v) return v * scale / 1080 end
function hud:scalePixelValuesToScreenVector(x, y) return self:scalePixelToScreenWidth(x), self:scalePixelToScreenHeight(y) end
local activations = {}
function hud:syncIndicatorActivation(id, active) activations[id] = active end
function hud:applyIndicatorBlink(_, color) return color end
local spec = {year = 2020, engineTemperature = 91, transmissionTemperature = 76, systemVoltageV = 14.1,
    dynamicMotorLoad = 0.47, hydraulicReadings = {}, activeIndicators = {}}
local motorState = 4
local vehicle = {spec_AdvancedDamageSystem = spec, getIsADSExcluded = function() return false end,
    getMotorState = function() return motorState end, getServiceIntervalElapsedHours = function() return 0 end,
    getServiceInterval = function() return 0 end}
hud.vehicle = vehicle
local gear = overlay("gearHeader")
gear:setPosition(0.8, 0.2); gear:setDimension(0.02, 0.03)
local background = overlay("speedBg")
background:setPosition(0.5, 0.1)
background:setColor(0, 0, 0, 0.58)
g_currentMission = {hud = {speedMeter = {gearIcon = gear, speedBg = background,
    speedGaugeCenterOffsetX = 0.1, speedGaugeCenterOffsetY = 0.15}}}
local meter = g_currentMission.hud.speedMeter
meter.vehicle = vehicle
meter.repairIcon, meter.fuelIcon = overlay("repairHeader"), overlay("fuelHeader")
meter.repairIcon:setPosition(0.83, 0.2); meter.repairIcon:setDimension(0.02, 0.03)
meter.fuelIcon:setPosition(0.86, 0.2); meter.fuelIcon:setDimension(0.02, 0.03)
function meter:scalePixelValuesToScreenVector(x, y) return hud:scalePixelValuesToScreenVector(x, y) end
function meter:scalePixelToScreenWidth(value) return hud:scalePixelToScreenWidth(value) end
local statusText, demandTexts, pedalText
local localizedPreheat, localizedPreheatReady, localizedNotNeeded = "PREHEATING", "READY TO START", "NOT NEEDED"
local function draw()
    draws, texts, captions, maxTexts, dotDraws, demandTexts = {}, {}, {}, {}, {}, {}
    statusText, pedalText = nil, nil
    hud:drawDashboard()
    local allTexts = texts
    texts = {}
    for _, text in ipairs(allTexts) do
        local isStatus = text.text == localizedPreheat or text.text == localizedPreheatReady
            or text.text == localizedNotNeeded
        for _, label in pairs(ADS_Hud.DASHBOARD_STATUS.labels) do
            if text.text == label then isStatus = true; break end
        end
        if isStatus then
            assert(statusText == nil, "exactly one status label")
            statusText = text
        elseif text.text == "°C" or text.text == "°F" or text.text == "V" then
            assert(not spec.instrumentsOff and spec.systemVoltageV ~= 0, "unpowered units must dim with the digits")
            local digits = texts[#texts]
            assert(text.color[4] == 1 and text.y == digits.y, "inline units retain full opacity")
            assert(math.abs(text.x - digits.x - getTextWidth(digits.size, digits.text)) < 0.000001)
            digits.text = digits.text .. text.text
        elseif not text.bold and text.text:sub(-1) == "%" then
            pedalText = text
        elseif text.alignment == RenderText.ALIGN_CENTER then
            demandTexts[#demandTexts + 1] = text
        else
            local target = text.bold and texts or (text.text:sub(1, 3) == " / " and maxTexts or captions)
            target[#target + 1] = text
        end
    end
    for i = 2, #captions do
        assert(captions[i].size == captions[1].size, "all captions share the same size")
    end
    assert(#captions == #texts, "only displayed readings have captions")
end
-- Flow keeps its tenth only below 10 l/min, where the "/max" suffix leaves room.
local expected = {"47", "91°C", "76°C", "14.1V", "40°C", "60", "140"}
local expectedCaptions = {"load", "celsius", "celsius", "volts", "celsius", "litres/min", "bars"}
local function wasRendered(overlay)
    for _, drawn in ipairs(draws) do if drawn == overlay then return true end end
    return false
end
for _, factor in ipairs({0.75, 1, 1.5}) do
    scale = factor
    hud:storeScaledValues()
    spec.dynamicMotorLoad, spec.acceleratorPedalLimit = 1, 0.65
    draw()
    assert(pedalText.text == " / 65%" and pedalText.size < texts[1].size and texts[1].text == "100")
    assert(math.abs(pedalText.x - texts[1].x - getTextWidth(texts[1].size, texts[1].text)) < 0.000001)
    local checks = widthChecks
    draw()
    assert(widthChecks == checks, "unchanged pedal readout reuses width measurements")
    vehicle.spec_drivable = {cruiseControl = {state = 0}, axisForward = 0}
    spec.fullThrottleOverridePressed = true
    draw()
    assert(pedalText.text == " / 100%" and pedalText.color[2] == ADS_Hud.COLOR_GAME_GREEN[2])
    assert(spec.acceleratorPedalLimit == 0.65, "override leaves the saved limit intact")
    vehicle.spec_drivable.cruiseControl.state = 1
    draw()
    assert(pedalText.text == " / 65%", "cruise acceleration ignores the manual override")
    vehicle.spec_drivable.axisForward = 1
    draw()
    assert(pedalText.text == " / 100%", "manual input takes over from cruise")
    spec.fullThrottleOverridePressed = false
    draw()
    assert(pedalText.text == " / 65%", "releasing Ctrl restores the setting")
    vehicle.spec_drivable = nil
    spec.acceleratorPedalLimit = 0.20
    draw()
    assert(pedalText.color[2] == ADS_Hud.DASHBOARD_ARC.pedalTextColor[2], "20% stays neutral")
    for _, percent in ipairs({15, 5, 0}) do
        spec.acceleratorPedalLimit = percent / 100
        draw()
        local colors = ADS_Hud.DASHBOARD_ARC.ringColors
        assert(pedalText.color[2] == (percent == 0 and colors.critical or colors.warning)[2])
    end
    spec.acceleratorPedalLimit, spec.throttleAdjustmentModeActive = 1, true
    draw()
    assert(pedalText.text == " / 100%" and pedalText.color[2] == ADS_Hud.COLOR_GAME_GREEN[2])
    assert(pedalText.x + getTextWidth(pedalText.size, pedalText.text)
        <= texts[1].x + hud.indicators.engine.textWidth + 0.000001, "both 100% readings fit")
    spec.throttleAdjustmentModeActive = false
    hud.throttlePedalLimitEndTime = (g_time or 0) + 1
    draw()
    assert(pedalText.color[2] == ADS_Hud.COLOR_GAME_GREEN[2], "highlight follows the adjustment bar")
    hud.throttlePedalLimitEndTime = 0
    spec.dynamicMotorLoad = 0.47
    draw()
    assert(pedalText.text == " / 100%" and pedalText.color[2] == ADS_Hud.DASHBOARD_ARC.pedalTextColor[2])
    separatorDraws = {}
    hud:drawDashboardSeparators(meter)
    assert(#separatorDraws == 8, "seven cells are framed by six interior rules and two outer rules")
    for i, rule in ipairs(separatorDraws) do
        local x = (rule.x + rule.width - 0.6) * 1920 / scale
        local y = (rule.y - 0.25) * 1080 / scale
        local innerY = math.max(math.abs(y) - ADS_Hud.DASHBOARD_ARC.separatorBelow, 0)
        assert(math.sqrt(x * x + innerY * innerY) >= ADS_Hud.DASHBOARD_ARC.separatorInnerRadius,
            "every rule and its full shadow quad stay outside the dial gradient")
        local leftX = (rule.x - 0.6) * 1920 / scale
        assert(math.abs(math.sqrt(leftX * leftX + y * y) - ADS_Hud.DASHBOARD_ARC.separatorOuterRadius)
            <= 1 / scale,
            "the fading left end meets the inner edge of the segmented arc")
    end
    draws = {}
    hud:drawSpeedMeterDepth(meter)
    assert(wasRendered(hud.speedMeterDepth), "depth material is drawn for ADS vehicles")
    assert(math.abs(hud.speedMeterDepth.x + hud:scalePixelToScreenWidth(188) - 0.6) < 0.000001
        and math.abs(hud.speedMeterDepth.y + hud:scalePixelToScreenHeight(116) - 0.25) < 0.000001,
        "depth follows the live dial centre and HUD scale")
    assert(math.abs(hud.speedMeterDepth.width - hud:scalePixelToScreenWidth(188 + 128)) < 0.000001
        and math.abs(hud.speedMeterDepth.height - hud:scalePixelToScreenHeight(232)) < 0.000001,
        "material covers the crescent and both sides of the dial surround")
    local topLine, bottomLine = separatorDraws[1], separatorDraws[8]
    assert(math.abs(topLine.width - bottomLine.width) < 0.000001, "top and bottom rules have balanced widths")
    assert(math.abs(topLine.width - separatorDraws[2].width) < 0.000001
        and math.abs(bottomLine.width - separatorDraws[7].width) < 0.000001,
        "outer rules match the length of their adjacent interior rules")
    for i = 2, 8 do
        local spacing = separatorDraws[i-1].y - separatorDraws[i].y
        assert(math.abs(spacing - hud:scalePixelToScreenHeight(220 / 7)) <= 1 / 1080,
            "all seven cell heights match after pixel snapping")
    end
    draw()
    assert(wasRendered(hud.dashboardStatusPanel) and statusText.text == "GENERAL", "default status panel is always visible")
    local backgroundIndex, iconIndex, borderIndex
    for index, overlay in ipairs(draws) do
        if overlay == hud.dashboardStatusPanel then backgroundIndex = index end
        if overlay == hud.indicators.warning.icon then iconIndex = index end
        if overlay == hud.dashboardStatusBorder then borderIndex = index end
    end
    assert(borderIndex ~= nil and borderIndex > backgroundIndex and borderIndex > iconIndex,
        "the complete status contour is drawn after its fill and icon")
    assert(hud.dashboardStatusBorder.x == hud.dashboardStatusPanel.x
        and hud.dashboardStatusBorder.y == hud.dashboardStatusPanel.y
        and hud.dashboardStatusBorder.width == hud.dashboardStatusPanel.width
        and hud.dashboardStatusBorder.height == hud.dashboardStatusPanel.height,
        "all four contour edges use the same unclipped panel rectangle")
    assert(math.abs(hud.dashboardStatusPanel.x - gear.x) < 0.000001
        and math.abs(hud.dashboardStatusPanel.width - (meter.fuelIcon.x + meter.fuelIcon.width - gear.x)) < 0.000001,
        "status panel spans all three live header icons")
    assert(statusText.x > hud.indicators.warning.icon.x + hud.indicators.warning.icon.width,
        "horizontal panel places the label after its icon")
    assert(statusText.x + getTextWidth(statusText.size, statusText.text)
        <= hud.dashboardStatusPanel.x + hud.dashboardStatusPanel.width,
        "status text fits the header span at every HUD scale")
    assert(#texts == 7, "seven telemetry readings, no separate warning cells")
    assert(#captions == 7, "each cell has a unit caption")
    local previousY
    for i, name in ipairs(ADS_Hud.DASHBOARD_ARC.order) do
        local indicator = hud.indicators[name] or hud.hydraulicIndicators[name]
        local text = texts[i]
        assert(text.text == expected[i], "fixed top-to-bottom order and correct units: " .. text.text)
        assert(previousY == nil or text.y < previousY, "cells run from top to bottom")
        previousY = text.y
        local bounds = ADS_Hud.DASHBOARD_ARC.iconBounds[name]
        local visibleRight = indicator.icon.x + (bounds[1] + bounds[3]) / 72 * indicator.icon.width
        local visibleCenterY = indicator.icon.y + (72 - bounds[2] - bounds[4] * 0.5) / 72 * indicator.icon.height
        local valueBoundary = visibleRight
        if indicator.ring then
            local ring, rb = indicator.ring, ADS_Hud.DASHBOARD_RING.bounds
            local tile = ADS_Hud.DASHBOARD_RING.tileSize
            local ringRight = ring.x + (rb[1] + rb[3]) / tile * ring.width
            local ringWidth, ringHeight = rb[3] / tile * ring.width, rb[4] / tile * ring.height
            local ringCenterX = ringRight - ringWidth * 0.5
            local ringCenterY = ring.y + (tile - rb[2] - rb[4] * 0.5) / tile * ring.height
            local iconCenterX = visibleRight - bounds[3] / 72 * indicator.icon.width * 0.5
            if not ADS_Hud.DASHBOARD_ARC.withoutIcon[name] then
                assert(math.abs(ringCenterX - iconCenterX) < 0.000001 and math.abs(ringCenterY - visibleCenterY) < 0.000001,
                    "reduced glyphs are centred inside their progress rings")
            end
            assert(math.abs(ringCenterY - visibleCenterY) < 0.000001, "rings are centred between the rules")
            local ringSize = ADS_Hud.DASHBOARD_ARC.ringSizes[name] or 18
            assert(math.abs(ringWidth * 1920 - ringSize * scale) < 0.000001
                and math.abs(ringHeight * 1080 - ringSize * scale) < 0.000001,
                "visible ring diameter matches its configured size and remains circular")
            valueBoundary = ringRight
        end
        assert(math.abs(text.x - valueBoundary - hud:scalePixelToScreenWidth(6)) < 0.000001,
            "values retain the 6 px gap from the visible icon or ring")
        local upperLine, lowerLine = separatorDraws[i], separatorDraws[i+1]
        assert(math.abs(visibleCenterY - (upperLine.y + lowerLine.y) * 0.5) <= 0.5 / 1080,
            "visible icon artwork is centred between the two rules")
        local visibleWidth, visibleHeight = bounds[3] / 72 * indicator.icon.width, bounds[4] / 72 * indicator.icon.height
        local glyphSize = indicator.ring and 9 or 18
        assert(math.abs(math.max(visibleWidth * 1920, visibleHeight * 1080) - glyphSize * scale) < 0.000001,
            "only the two glyphs inside rings are reduced, retaining their aspect ratios")
        assert(getTextWidth(text.size, text.text) <= indicator.textWidth + 0.000001, "long values fit the cell")
        assert(indicator.textWidth > 0, "all cells have usable text width")
        local caption = captions[i]
        assert(caption.text == expectedCaptions[i], "caption matches its instrument")
        assert(caption.size < text.size and caption.color[4] == 0.35, "captions are smaller and grey")
        assert(caption.size == hud:scalePixelToScreenHeight(7.5), "captions are 2 px larger without font shrinking")
        assert(getTextWidth(caption.size, caption.text) <= indicator.captionWidth + 0.000001,
            "English captions fit inside the curved cell")
        assert(caption.alignment == RenderText.ALIGN_RIGHT, "captions align by their right edge")
        assert(caption.x <= lowerLine.x + lowerLine.width + hud:scalePixelToScreenWidth(1),
            "captions retain their reserved space below the fading rules")
        assert(caption.y > lowerLine.y + lowerLine.height, "caption sits above the cell's lower rule")
        assert(caption.y + caption.size < text.y - text.size * 0.5, "caption stays below its value")
        local visibleBottom = indicator.icon.y + (72 - bounds[2] - bounds[4]) / 72 * indicator.icon.height
        local visibleTop = indicator.icon.y + (72 - bounds[2]) / 72 * indicator.icon.height
        assert(visibleTop < upperLine.y, "icon stays below the upper rule")
        local upperMargin = upperLine.y - visibleTop
        local lowerMargin = visibleBottom - lowerLine.y
        assert(math.abs(upperMargin - lowerMargin) <= 1 / 1080, "icon margins above and below are equal")
    end
    assert(#maxTexts == 2 and maxTexts[1].text == " / 120" and maxTexts[2].text == " / 210",
        "flow and pressure append their nominal maximum")
    for index, name in ipairs({"hydraulicFlow", "hydraulicPressure"}) do
        local indicator, value, suffix = hud.hydraulicIndicators[name], texts[5 + index], maxTexts[index]
        assert(suffix.size < value.size and suffix.size <= hud:scalePixelToScreenHeight(7.5) + 0.000001
            and suffix.color[4] == 0.5, "the maximum is smaller and grey")
        assert(suffix.size >= hud:scalePixelToScreenHeight(5.5) - 0.000001, "the maximum stays legible")
        assert(math.abs(suffix.x - value.x - getTextWidth(value.size, value.text)) < 0.000001,
            "the maximum follows the value directly")
        assert(math.abs(suffix.y - (value.y - value.size * 0.5)) < 0.000001, "both texts share the bottom line")
        assert(suffix.x + getTextWidth(suffix.size, suffix.text) <= value.x + indicator.textWidth + 0.000001,
            "value and maximum fit the cell together")
    end
    local rings = 0
    for _, indicator in pairs(hud.indicators) do if indicator.ring then rings = rings + 1 end end
    for _, indicator in pairs(hud.hydraulicIndicators) do if indicator.ring then rings = rings + 1 end end
    assert(rings == 2 and hud.indicators.engine.ring == nil, "only flow and pressure have circular bars")
    for _, name in ipairs({"hydraulicFlow", "hydraulicPressure"}) do
        local indicator = hud.hydraulicIndicators[name]
        assert(wasRendered(indicator.ring) and wasRendered(indicator.ringFill), "live hydraulic readings render their rings")
    end
end
for _, text in ipairs(texts) do
    assert(math.abs(text.size - hud:scalePixelToScreenHeight(10.5)) < 0.000001,
        "ordinary readings keep the shared base value size")
end
ADS_Config.HUD.UNIT_SYSTEM = 2
sampleDemand = 30
draw()
assert(texts[6].text == "16" and maxTexts[1].text == " / 32" and captions[6].text == "GPM")
assert(texts[7].text == "2031" and maxTexts[2].text == " / 3046" and captions[7].text == "psi")
assert(demandTexts[1].text == "7.9", "demand shares the US scale")
for index, name in ipairs({"hydraulicFlow", "hydraulicPressure"}) do
    local cell = hud.hydraulicIndicators[name]
    local geometry = cell.fractionGeometry
    assert(geometry.mainWidth + getTextWidth(geometry.suffixSize, geometry.maxText) <= cell.textWidth + 0.000001,
        "reading and maximum fit together in " .. name)
end
ADS_Config.HUD.UNIT_SYSTEM = 3
draw()
assert(texts[6].text == "13" and maxTexts[1].text == " / 26" and demandTexts[1].text == "6.6")
assert(texts[7].text == "2031" and hud.hydraulicIndicators.hydraulicFlow.ringFrame == 24)
ADS_Config.HUD.UNIT_SYSTEM = 1
sampleDemand = nil
sampleFlow = 8.5; draw()
assert(texts[6].text == "8.5" and maxTexts[1].text == " / 120", "small flows keep their tenth beside the maximum")
sampleFlow = 60; draw()
local checks, resolutions = widthChecks, pumpResolutions
draw()
assert(widthChecks == checks and pumpResolutions == resolutions, "unchanged frames reuse text fitting and pump scales")
-- Colour follows raw percentage, independently of server warning flags or the
-- quantized texture frame. The default sample flags remain false here.
local function checkRingColours(ratio, expectedColor)
    sampleFlow, samplePressure = 120 * ratio, 210 * ratio
    draw()
    for _, name in ipairs({"hydraulicFlow", "hydraulicPressure"}) do
        local indicator = hud.hydraulicIndicators[name]
        assert(wasRendered(indicator.ring), "zero/negative percentages still show an empty track")
        if ratio <= 0 then
            assert(not wasRendered(indicator.ringFill), "zero percentage has no coloured fill")
        else
            assert(wasRendered(indicator.ringFill), "positive percentage renders a fill")
            for channel = 1, 4 do
                assert(indicator.ringFill.color[channel] == expectedColor[channel], "ring threshold colour: " .. name)
            end
            assert(indicator.ringFrame == (ratio >= 1 and 48 or math.min(math.floor(ratio * 48 + 0.5), 47)),
                "full frame is reserved for actual full scale; excess pressure clamps safely")
        end
    end
    assert(texts[6].color[2] == 1 and texts[7].color[2] == 1, "new ring colours do not change numeric warning rules")
end
for _, ratio in ipairs({-0.1, 0, 0.5, 0.85}) do checkRingColours(ratio, ADS_Hud.DASHBOARD_ARC.ringColors.normal) end
for _, ratio in ipairs({0.8501, 0.99, 0.999}) do checkRingColours(ratio, ADS_Hud.DASHBOARD_ARC.ringColors.warning) end
for _, ratio in ipairs({1, 1.2}) do checkRingColours(ratio, ADS_Hud.DASHBOARD_ARC.ringColors.critical) end
sampleFlow, samplePressure = 60, 140
-- Demand: number inside the flow ring, a radial tick at demand / max flow and
-- the fill green while the pump covers the demand, orange when it falls short.
do
    local rects, rawTexts = {}, {}
    local originalRect, originalText = drawFilledRect, renderText
    drawFilledRect = function(x, y, w, h, r, g, b, a) rects[#rects + 1] = {x = x, y = y, w = w, h = h} end
    renderText = function(x, y, size, text)
        rawTexts[#rawTexts + 1] = {x = x, y = y, size = size, text = text, alignment = currentAlignment}
    end
    local flowIndicator = hud.hydraulicIndicators.hydraulicFlow
    local function drawDemand(flow, demand)
        sampleFlow, sampleDemand = flow, demand
        rects, rawTexts, draws = {}, {}, {}
        hud:drawDashboard()
    end
    local function demandText(text)
        for _, entry in ipairs(rawTexts) do if entry.text == text then return entry end end
    end
    drawDemand(60, 30)
    local entry = assert(demandText("30"), "demand is written inside the flow ring")
    assert(entry.alignment == RenderText.ALIGN_CENTER, "demand is centred")
    local ring, rb = flowIndicator.ring, ADS_Hud.DASHBOARD_RING.bounds
    local centerX = ring.x + 0.5 * ring.width
    local centerY = ring.y + 0.5 * ring.height
    assert(math.abs(entry.x - centerX) < 0.000001 and math.abs(entry.y - centerY) < 0.000001,
        "demand sits at the ring centre")
    assert(not wasRendered(flowIndicator.icon), "the flow icon is removed")
    assert(#rects > 0, "the demand tick is drawn")
    -- 30 of 120 l/min: a quarter turn clockwise from the top, i.e. to the right of the centre.
    for _, rect in ipairs(rects) do
        assert(rect.x + rect.w * 0.5 > centerX and math.abs(rect.y + rect.h * 0.5 - centerY) < 0.001,
            "tick points to the demand ratio on the scale")
    end
    for channel = 1, 4 do
        assert(flowIndicator.ringFill.color[channel] == ADS_Hud.DASHBOARD_ARC.flowColors.covered[channel],
            "covered demand keeps the flow ring green")
    end
    drawDemand(40, 90)
    for channel = 1, 4 do
        assert(flowIndicator.ringFill.color[channel] == ADS_Hud.DASHBOARD_ARC.flowColors.short[channel],
            "demand above the delivered flow turns the ring orange")
    end
    drawDemand(89, 90)
    assert(flowIndicator.ringFill.color[2] == ADS_Hud.DASHBOARD_ARC.flowColors.covered[2],
        "within the 2% margin the demand counts as covered")
    drawDemand(60, 4.5)
    assert(demandText("4.5"), "small demands keep a tenth")
    drawDemand(60, 0)
    assert(demandText("0") and #rects > 0, "idle pump shows zero demand with the tick at the top")
    local pressureRing = hud.hydraulicIndicators.hydraulicPressure.ringFill
    assert(pressureRing.color[2] == ADS_Hud.DASHBOARD_ARC.ringColors.normal[2], "pressure ring colours are unchanged")
    local arc = ADS_Hud.DASHBOARD_ARC
    local flowSection = hud.dashboardSegments[arc.slotOf.hydraulicFlow].segment
    local pressureSection = hud.dashboardSegments[arc.slotOf.hydraulicPressure].segment
    local function isRed(color) return color[1] == 1 and color[2] == 0 and color[3] == 0 end
    assert(not isRed(flowSection.color), "a covered demand leaves the flow section unlit")
    drawDemand(100, 130)
    assert(isRed(flowIndicator.ringFill.color) and isRed(flowSection.color),
        "demand above the maximum flow turns the ring and its section red")
    local savedPressure, savedHigh = samplePressure, highPressure
    samplePressure, highPressure = 210 * 0.9, true
    drawDemand(60, 30)
    assert(pressureRing.color[2] == arc.ringColors.warning[2] and not isRed(pressureSection.color)
        and pressureSection.color[2] ~= ADS_Hud.COLOR_HINT_WARNING[2],
        "pressure above the warning ratio turns only the ring orange")
    samplePressure = 210
    drawDemand(60, 30)
    assert(isRed(pressureRing.color) and isRed(pressureSection.color),
        "pressure at the relief setting turns the ring and its section red")
    assert(not wasRendered(hud.dashboardHalo), "lit ring cells draw no halo under the ring")
    -- Display smoothing: a first-order lag with tau 500 ms on flow, demand and pressure.
    g_time = 1000; drawDemand(60, 30)
    g_time = 1500; drawDemand(120, 90)
    local expectedDemand = 30 + 60 * (1 - math.exp(-1))
    assert(demandText(string.format("%.0f", expectedDemand)), "demand follows with the configured lag")
    assert(not demandText("90"), "a jump in demand is not shown at once")
    g_time = 20000; drawDemand(120, 90)
    assert(demandText("90"), "the lag converges to the raw reading")
    g_time = nil
    samplePressure, highPressure = savedPressure, savedHigh
    drawFilledRect, renderText = originalRect, originalText
    sampleFlow, sampleDemand = 60, nil
end
sampleFlow, samplePressure = 6553.5, 65535; draw()
assert(texts[6].text == "6554" and texts[7].text == "65535", "hydraulic values have no inline unit suffix")
for i, name in ipairs(ADS_Hud.DASHBOARD_ARC.order) do
    local indicator = hud.indicators[name] or hud.hydraulicIndicators[name]
    assert(getTextWidth(texts[i].size, texts[i].text) <= indicator.textWidth + 0.000001,
        "every numeric reading fits its cell even at maximum hydraulic samples")
    if i <= 5 then
        assert(math.abs(texts[i].size - hud:scalePixelToScreenHeight(10.5)) < 0.000001,
            "extreme hydraulic samples do not shrink the remaining dashboard numbers")
    end
end
do
    sampleFlow, samplePressure = 120, 140
    draw()
    local baseSize = hud:scalePixelToScreenHeight(10.5)
    assert(texts[6].text == "120" and texts[6].size < baseSize,
        "three-digit hydraulic flow shrinks within its own narrow cell")
    for _, idx in ipairs({1, 2, 3, 4, 5, 7}) do
        assert(math.abs(texts[idx].size - baseSize) < 0.000001,
            "shrinking hydraulic flow leaves all other ADS dashboard numbers at full size")
    end
end
sampleFlow, samplePressure = 60, 140
-- Missing sensors leave centred dots with no unit caption, including both
-- outer cells whose rule lengths differ from the original circular band.
for _, factor in ipairs({0.75, 1, 1.5}) do
    scale = factor
    hud:storeScaledValues()
    separatorDraws = {}
    hud:drawDashboardSeparators(meter)
    spec.year, spec.hydraulicReadings = 1900, nil
    draw()
    assert(#texts == 2 and #captions == 2 and captions[1].text == "celsius" and captions[2].text == "volts",
        "unavailable engine, transmission and hydraulic readings have no captions")
    assert(#dotDraws == 5, "each unavailable sensor retains one placeholder")
    for _, name in ipairs({"hydraulicFlow", "hydraulicPressure"}) do
        local indicator = hud.hydraulicIndicators[name]
        assert(not wasRendered(indicator.ring) and not wasRendered(indicator.ringFill),
            "missing hydraulic data keeps dots without stale rings")
    end
    table.sort(dotDraws, function(a, b) return a.y > b.y end)
    for index, slot in ipairs({1, 3, 5, 6, 7}) do
        local dot = dotDraws[index]
        local upper, lower = separatorDraws[slot], separatorDraws[slot+1]
        local centerX = (upper.x + upper.width * 0.5 + lower.x + lower.width * 0.5) * 0.5
        local centerY = (upper.y + lower.y) * 0.5
        assert(math.abs(dot.x + dot.width * 0.5 - centerX) < 0.000001,
            "placeholder is centred in the actual framed cell, including the first and last")
        assert(math.abs(dot.y + dot.height * 0.5 - centerY) <= 0.5 / 1080,
            "placeholder is vertically centred between the actual rules")
    end
end
spec.year, spec.hydraulicReadings = 2020, {}
sampleTemperature, sampleFlow, samplePressure = 0, 0, 0; draw()
assert(#texts == 7 and #captions == 7 and #dotDraws == 0,
    "zero temperature, flow and pressure retain their numeric readings and captions")
assert(texts[5].text == "0°C" and texts[6].text == "0.0" and texts[7].text == "0")
sampleTemperature = nil; draw()
assert(#texts == 6 and #captions == 6 and #dotDraws == 1,
    "a missing oil temperature does not hide valid zero flow or pressure")
sampleTemperature, sampleFlow, samplePressure = 40, 60, 140
g_i18n.languageShort = "de"; draw()
for i, text in ipairs(expectedCaptions) do
    assert(captions[i].text == text, "changing game language leaves instrument captions in English")
end
local function checkIconColours(expected)
    for _, name in ipairs(ADS_Hud.DASHBOARD_ARC.order) do
        local indicator = hud.indicators[name] or hud.hydraulicIndicators[name]
        if ADS_Hud.DASHBOARD_ARC.withoutIcon[name] then
            assert(not wasRendered(indicator.icon), "the flow ring has no icon")
        else for channel = 1, 4 do
            assert(indicator.icon.color[channel] == expected[channel], "instrument icon colour: " .. name)
        end end
    end
end
checkIconColours(ADS_Hud.DASHBOARD_ARC.inactiveColor)
-- Each arc segment follows its cell's lamp; only lit cells glow.
local function checkSegments(litColor, litSlots)
    for slotIndex, cell in ipairs(hud.dashboardSegments) do
        assert(wasRendered(cell.segment), "every cell draws its arc segment")
        local expectedColor = litSlots[slotIndex] and litColor or ADS_Hud.SPEEDMETER_EXTENSION.lineColor
        for channel = 1, 4 do
            assert(cell.segment.color[channel] == expectedColor[channel], "segment colour follows its lamp")
        end
        assert(wasRendered(cell.glow) == (litSlots[slotIndex] == true), "only lit segments glow")
    end
end
assert(#hud.dashboardSegments == 7, "one arc segment per cell")
checkSegments(nil, {})
assert(not wasRendered(hud.dashboardHalo), "unlit cells have no icon halo")
-- Exercise the actual background hook with the opacity boost: the layer is
-- drawn once with the alpha of the former stacked passes, shading lands on top
-- of it exactly once and never becomes a solid backplate.
ADS_Main = {hud = hud}
meter.bar = overlay("bar")
SpeedMeterDisplay.draw(meter)
draws = {}
gear:render(); meter.repairIcon:render(); meter.fuelIcon:render()
assert(#draws == 0, "status panel replaces all three header icons without rendering duplicates")
local savedBoost = ADS_Config.HUD.BACKGROUND_OPACITY_BOOST
local speedBg = meter.speedBg
local savedAlpha = speedBg.a
local originalBgRender = speedBg.adsOriginalRender
local renderedAlpha = nil
speedBg.adsOriginalRender = function(self, ...)
    renderedAlpha = self.a
    return originalBgRender(self, ...)
end
speedBg:setColor(nil, nil, nil, 0.5)
-- 2.5 = two full passes plus a half pass over the base draw.
for boost, expectedAlpha in pairs({[0] = 0.5, [2.5] = 1 - 0.5 ^ 3 * (1 - 0.5 * 0.5)}) do
    ADS_Config.HUD.BACKGROUND_OPACITY_BOOST = boost
    draws = {}
    speedBg:render()
    local materialCount, backgroundCount = 0, 0
    for _, rendered in ipairs(draws) do
        if rendered == hud.speedMeterDepth then materialCount = materialCount + 1 end
        if rendered == speedBg then
            assert(materialCount == 0, "the background precedes the depth material")
            backgroundCount = backgroundCount + 1
        end
    end
    assert(backgroundCount == 1, "the background is drawn once; the boost raises its alpha")
    assert(math.abs(renderedAlpha - expectedAlpha) < 0.000001, "boosted alpha matches the stacked passes")
    assert(speedBg.a == 0.5, "the layer keeps its own alpha after drawing")
    assert(materialCount == 1 and draws[#draws] == hud.speedMeterDepth,
        "the depth material is drawn once after the background")
end
speedBg.adsOriginalRender = originalBgRender
speedBg:setColor(nil, nil, nil, savedAlpha)
ADS_Config.HUD.BACKGROUND_OPACITY_BOOST = savedBoost
draw()
motorState = 3; draw()
checkSegments(ADS_VehiclePerformance.COLORS.WARNING, {true, true, true, true, true, true, true})
assert(wasRendered(hud.dashboardHalo), "lit icons get a halo")
motorState = 4
temperatureState = "WARNING"; draw()
checkSegments(ADS_VehiclePerformance.COLORS.WARNING, {[5] = true})
temperatureState = nil
for _, state in ipairs({1, 2, 3, 4}) do
    motorState = state; draw()
    checkIconColours((state == 2 or state == 3) and ADS_VehiclePerformance.COLORS.WARNING
        or ADS_Hud.DASHBOARD_ARC.inactiveColor)
end
-- The lamp test selects GENERAL and sweeps only the ring graphics; numeric
-- telemetry and its warning rules remain the real sensor values.
g_time, motorState = 10000, 2; draw()
assert(statusText.text == "GENERAL" and wasRendered(hud.indicators.warning.icon), "startup tests GENERAL instead of oil")
assert(hud.dashboardStartupProgress == 0, "startup begins with empty rings")
local warningColor = ADS_VehiclePerformance.COLORS.WARNING
local savedVoltage = spec.systemVoltageV
spec.systemVoltageV = 11.5; draw()
for _, index in ipairs({2, 3, 5}) do
    for channel = 1, 4 do
        assert(texts[index].color[channel] == 1, "temperature digits stay white during the ignition check")
    end
end
for channel = 1, 4 do
    assert(texts[4].color[channel] == warningColor[channel], "low battery voltage stays orange during the ignition check")
end
spec.systemVoltageV = savedVoltage
g_time, motorState = 10000 + ADS_Hud.DASHBOARD_ARC.startupSweepDuration * 0.5, 3; draw()
assert(math.abs(hud.dashboardStartupProgress - 0.5) < 0.000001, "startup sweep reaches half scale at half its duration")
for _, id in ipairs({"hydraulicFlow", "hydraulicPressure"}) do
    local indicator = hud.hydraulicIndicators[id]
    assert(indicator.ringFrame == 24 and wasRendered(indicator.ringFill), "both test rings sweep together")
    assert(indicator.ringFill.color[2] == ADS_VehiclePerformance.COLORS.WARNING[2], "test uses the ignition lamp colour")
end
do
    -- The demand number follows the sweep from 0 to the maximum flow (120 l/min).
    local found, savedDemand, originalText = false, sampleDemand, renderText
    renderText = function(_, _, _, text)
        if text == "60" and currentAlignment == RenderText.ALIGN_CENTER then found = true end
    end
    sampleDemand = 15
    hud:drawDashboard()
    renderText, sampleDemand = originalText, savedDemand
    assert(found, "startup sweep shows half of the maximum flow as demand at half the duration")
end
g_time = 10000 + math.ceil(ADS_Hud.DASHBOARD_ARC.startupSweepDuration); draw()
assert(hud.dashboardStartupProgress == 1 and hud.hydraulicIndicators.hydraulicFlow.ringFrame == 48,
    "startup fills the rings in the configured test duration")
motorState = 4; draw()
assert(hud.dashboardStartupProgress == nil and hud.hydraulicIndicators.hydraulicPressure.ringFrame == 32,
    "running engine restores actual pressure and discards the test timer")
g_time, motorState = 14000, 2; draw()
assert(hud.dashboardStartupProgress == 0, "a repeated start restarts the sweep")
g_time = 24000; draw()
assert(hud.dashboardStartupProgress == nil and #texts > 0, "holding ignition finishes one lamp check")
draw()
assert(hud.dashboardStartupProgress == nil, "lamp check does not restart with the key held")
spec.instrumentsOff = true; draw()
assert(statusText == nil and #texts == 7 and not wasRendered(hud.dashboardHalo), "only faint faces without power")
motorState = 4; draw()
assert(#texts == 7 and texts[2].text == "0°C" and texts[2].color[4] == 0.20, "engine alone cannot power instruments")
spec.instrumentsOff = false; draw()
assert(hud.dashboardStartupProgress == 0, "power recovery reboots a running cluster")
g_time = 30000; draw()
assert(hud.dashboardStartupProgress == nil and #texts > 0, "recovery test ends")
motorState, g_time = 4, nil; draw()
spec.engineTemperature = 20; draw()
assert(hud.indicators.coolant.icon.color[3] == ADS_VehiclePerformance.COLORS.COOL[3],
    "cold-engine indication keeps its existing colour")
assert(texts[2].color[1] == 1 and texts[2].color[2] == 1, "cold coolant keeps white digits")
spec.engineTemperature = 91; spec.transmissionTemperature = 40; cvt = true; draw()
assert(hud.indicators.coolant.icon.color[2] == ADS_Hud.DASHBOARD_ARC.inactiveColor[2],
    "a cold CVT does not colour the warm coolant icon")
cvt = false
spec.engineTemperature = 110; draw()
assert(hud.indicators.coolant.icon.color[1] == ADS_VehiclePerformance.COLORS.CRITICAL[1]
    and hud.indicators.coolant.icon.color[2] == ADS_VehiclePerformance.COLORS.CRITICAL[2],
    "engine coolant lamp turns critical at 110 C without a boundary gap")
assert(texts[2].color[2] == ADS_VehiclePerformance.COLORS.CRITICAL[2], "critical coolant digits match the lamp")
spec.engineTemperature = 91; spec.transmissionTemperature = 95; draw()
assert(hud.indicators.transmission.icon.color[2] == ADS_VehiclePerformance.COLORS.WARNING[2]
    and hud.indicators.coolant.icon.color[2] == ADS_Hud.DASHBOARD_ARC.inactiveColor[2],
    "transmission overheat lights the transmission lamp yellow first without lighting coolant")
assert(texts[3].color[2] == ADS_VehiclePerformance.COLORS.WARNING[2], "hot transmission digits match the lamp")
spec.transmissionTemperature = 110; draw()
assert(hud.indicators.transmission.icon.color[1] == ADS_VehiclePerformance.COLORS.CRITICAL[1]
    and hud.indicators.transmission.icon.color[2] == ADS_VehiclePerformance.COLORS.CRITICAL[2]
    and hud.indicators.coolant.icon.color[2] == ADS_Hud.DASHBOARD_ARC.inactiveColor[2],
    "transmission overheat escalates to critical red on the transmission lamp at 110 C")
assert(texts[3].color[2] == ADS_VehiclePerformance.COLORS.CRITICAL[2], "critical transmission digits match the lamp")
spec.transmissionTemperature = 76
fahrenheit = true; draw()
assert(texts[2].text == "196°F" and texts[3].text == "169°F" and texts[5].text == "104°F",
    "all three temperatures respect the Fahrenheit preference")
assert(captions[2].text == "fahrenheit" and captions[3].text == "fahrenheit" and captions[5].text == "fahrenheit",
    "temperature captions follow Fahrenheit instead of claiming Celsius")
fahrenheit = false
for _, state in ipairs({"COOL", "WARNING", "CRITICAL"}) do
    temperatureState = state; draw()
    local expected = ADS_VehiclePerformance.COLORS[state]
    for channel = 1, 4 do
        assert(hud.hydraulicIndicators.hydraulicTemperature.icon.color[channel] == expected[channel],
            "hydraulic icon follows the temperature state")
        assert(texts[5].color[channel] == (state == "COOL" and 1 or expected[channel]),
            "hydraulic temperature digits follow hot colours and stay white when cold")
    end
end
highFlow, highPressure = true, true; draw()
for i = 6, 7 do assert(texts[i].color[2] == ADS_Hud.COLOR_HINT_WARNING[2], "flow and pressure warnings stay orange") end
assert(hud.hydraulicIndicators.hydraulicPressure.icon.color[2] == ADS_Hud.COLOR_HINT_WARNING[2],
    "pressure icon stays orange")
do
    local savedPressure, savedDemand = samplePressure, sampleDemand
    samplePressure, sampleDemand = 210, 140
    motorState = 1
    for _, state in ipairs({"COOL", "WARNING", "CRITICAL"}) do
        temperatureState = state; draw()
        checkIconColours(ADS_Hud.DASHBOARD_ARC.inactiveColor)
        checkSegments(ADS_VehiclePerformance.COLORS.WARNING, {})
        assert(#texts == 7 and #captions == 7 and #demandTexts == 1 and #maxTexts == 0 and statusText == nil)
        assert(wasRendered(hud.hydraulicIndicators.hydraulicFlow.ring) and demandTexts[1].text == "0")
        for i, value in ipairs({"0", "91°C", "76°C", "14.1V", "40°C", "0.0", "0"}) do
            local alpha = (i == 1 or i >= 6) and 0.20 or 0.70
            assert(captions[i].color[4] == ADS_Hud.DASHBOARD_ARC.captionColor[4])
            assert(texts[i].text == value and texts[i].color[4] == alpha, "dim preview of " .. value)
        end
        assert(not wasRendered(hud.hydraulicIndicators.hydraulicFlow.ringFill)
            and not wasRendered(hud.hydraulicIndicators.hydraulicPressure.ringFill), "pump rings go dark after shutdown")
    end
    spec.systemVoltageV = 0; draw()
    assert(#texts == 7 and #captions == 7 and statusText == nil)
    for _, reading in ipairs(texts) do
        assert(reading.color[4] == 0.20 and not reading.text:find("[1-9]"), "no live data on a dead bus")
    end
    spec.systemVoltageV = 11.5
    spec.instrumentsOff = true; draw()
    assert(texts[4].text == "0.0V" and texts[4].color[4] == 0.20, "instrument cutoff overrides the preview")
    fahrenheit = true; draw()
    assert(texts[2].text == "0°F" and texts[2].color[4] == 0.20, "Fahrenheit dims with the unpowered gauge")
    assert(captions[2].color[4] == ADS_Hud.DASHBOARD_ARC.captionColor[4], "caption contrast stays unchanged")
    spec.instrumentsOff = false; fahrenheit = true; draw()
    assert(texts[2].text == "196°F" and texts[5].text == "104°F" and hud.dashboardStartupProgress == nil)
    assert(texts[4].text == "11.5V" and texts[4].color[2] == warningColor[2] and texts[4].color[4] == 0.70)
    spec.systemVoltageV, fahrenheit = savedVoltage, false
    motorState = 2; draw()
    assert(#texts == 7 and texts[1].color[4] == 1 and texts[2].color[4] == 1,
        "ignition restores the full cluster and normal brightness")
    samplePressure, sampleDemand = savedPressure, savedDemand
end
motorState = 3; draw()
checkIconColours(ADS_VehiclePerformance.COLORS.WARNING)
motorState = 4
spec.acceleratorPedalLimit = 0
ADS_Config.HUD.HIDE_ENGINE_LOAD = true; draw()
assert(pedalText == nil, "hidden load also hides pedal limit")
spec.acceleratorPedalLimit = 1
assert(#texts == 6 and texts[1].text == "91°C", "personal engine-load preference remains effective")
ADS_Config.HUD.HIDE_ENGINE_LOAD = false
ADS_Config.HUD.READINGS_REPLACE_UNLIT_LAMPS = true; draw()
assert(hud.indicators.engine.icon.visible and #texts == 7, "legacy compact preference does not hide inline icons")
manual = true; draw()
assert(#texts == 6 and texts[3].text == "14.1V", "manual gearbox retains its previous temperature visibility")
manual = false; electric = true; draw()
assert(#texts == 3 and texts[1].text == "40°C", "electric vehicle keeps hydraulic instruments without combustion readings")
electric = false; spec.hydraulicReadings = nil; draw()
assert(#texts == 4, "missing hydraulic sample leaves no invented or stale readings")
for _, state in ipairs({1, 2, 3, 4}) do
    motorState = state
    for _, cutoff in ipairs({false, true}) do
        spec.instrumentsOff = cutoff
        draw()
        assert(#dotDraws == 3 and #captions == 4, "missing hydraulics always leave three dots")
        for _, gauge in pairs(hud.hydraulicIndicators) do
            assert(not wasRendered(gauge.icon) and not wasRendered(gauge.ring), "no hydraulic artwork over dots")
        end
    end
end
-- Restore power with the key off so the reboot sweep cannot mask later warning tests.
spec.instrumentsOff, motorState = false, 1
draw()
motorState = 4
spec.hydraulicReadings = {}; draw()
assert(#texts == 7 and pumpResolutions > resolutions, "a new hydraulic sample refreshes nominal scales")
-- The profile's 2000 fallback is not a production year: no year threshold applies.
spec.year, spec.isYearKnown = 2000, false; draw()
assert(#texts == 7, "unknown production year keeps engine load and transmission temperature")
spec.year, spec.isYearKnown = 1955, true; draw()
assert(#texts == 5, "a known early year still hides engine load and transmission temperature")
spec.year = 1965; draw()
assert(#texts == 6, "power shift transmission temperature is fitted from 1960")
spec.year, spec.isYearKnown = 2020, nil
-- Every empty slot must stay in the same position throughout a power cycle.
do
    local function checkSlots(expected)
        local reference
        for _, state in ipairs({4, 1, 2, 3, 4}) do
            motorState = state
            for _, cutoff in ipairs({false, true}) do
                spec.instrumentsOff = cutoff
                draw()
                assert(#dotDraws == expected, "dot count changed at motor state " .. state .. ", cutoff " .. tostring(cutoff))
                table.sort(dotDraws, function(a, b) return a.y > b.y end)
                reference = reference or dotDraws
                for i, dot in ipairs(dotDraws) do
                    assert(dot.x == reference[i].x and dot.y == reference[i].y, "empty gauge changed position")
                end
            end
        end
    end
    spec.year, spec.isYearKnown = 1955, true
    checkSlots(2)
    spec.year, spec.isYearKnown = 2020, nil
    ADS_VehicleProfile.getHasElectronicEngineControl = function() return false end
    checkSlots(1)
    manual = true
    checkSlots(2)
    spec.hydraulicReadings = nil
    checkSlots(5)
    manual, spec.hydraulicReadings = false, {}
    ADS_VehicleProfile.getHasElectronicEngineControl = nil
    electric = true
    draw()
    checkSlots(#dotDraws)
    electric = false
    ADS_Config.HUD.HIDE_ENGINE_LOAD = true
    checkSlots(0)
    ADS_Config.HUD.HIDE_ENGINE_LOAD = false
    sampleTemperature = nil
    checkSlots(1)
    sampleTemperature, sampleFlow = 40, nil
    checkSlots(1)
    sampleFlow, samplePressure = 60, nil
    checkSlots(1)
    samplePressure, spec.instrumentsOff, motorState = 140, false, 1
    draw()
    motorState = 4
end
local C = ADS_VehiclePerformance.COLORS
do
    local getType, hasAddon = ADS_VehicleProfile.getTransmissionType, AdvancedDamageSystem.hasCVTAddon
    local types, addons, warningColor = 0, 0, nil
    ADS_VehicleProfile.getTransmissionType = function(v)
        types = types + 1
        return getType(v)
    end
    AdvancedDamageSystem.hasCVTAddon = function(v)
        addons = addons + 1
        return v.spec_CVTaddon ~= nil
    end
    local blink = hud.applyIndicatorBlink
    function hud:applyIndicatorBlink(id, color)
        if id == "warning" then warningColor = color end
        return blink(self, id, color)
    end
    vehicle.spec_CVTaddon = {forDBL_warnheat = 1, forDBL_critheat = 1}
    draw()
    assert(types == 1 and addons == 1, "one transmission and CVT check per running dashboard frame")
    assert(activations.warning and warningColor == C.CRITICAL, "CVT warning escalates in the same frame")
    vehicle.spec_CVTaddon.forDBL_critheat = 0
    draw()
    assert(activations.warning and warningColor == C.WARNING)
    vehicle.spec_CVTaddon = nil
    draw()
    assert(not activations.warning and warningColor == C.DEFAULT, "CVT state is read again next frame")
    AdvancedDamageSystem.hasCVTAddon = function() return true end
    draw()
    assert(not activations.warning and warningColor == C.DEFAULT, "a missing CVT specialization supplies no warnings")
    hud.applyIndicatorBlink = blink
    ADS_VehicleProfile.getTransmissionType, AdvancedDamageSystem.hasCVTAddon = getType, hasAddon
end
for _, id in ipairs({"oil", "brakes", "warning"}) do
    spec.activeIndicators[id] = {color = C.WARNING, switchOn = function() return true end, switchOff = function() return false end}
end
local function sharedDrawCount()
    local count, shown = 0, nil
    for _, icon in ipairs(draws) do
        if icon == hud.indicators.oil.icon or icon == hud.indicators.brakes.icon or icon == hud.indicators.warning.icon then
            count, shown = count + 1, icon
        end
    end
    return count, shown
end
draw()
local count, shown = sharedDrawCount()
assert(count == 1 and shown == hud.indicators.oil.icon, "equal warnings share one slot with stable priority")
assert(activations.oil and activations.brakes and activations.warning, "hidden warnings still activate their sound state")
spec.activeIndicators.warning.color = C.CRITICAL; draw()
count, shown = sharedDrawCount()
assert(count == 1 and shown == hud.indicators.oil.icon and statusText.text == "OIL",
    "fixed indication priority keeps oil ahead of a critical general warning")
local originalBlink = hud.applyIndicatorBlink
hud.applyIndicatorBlink = function() return C.DEFAULT end
draw()
assert(statusText.text == "OIL", "dark blink phase keeps the selected indication and its label")
hud.applyIndicatorBlink = originalBlink
for _, id in ipairs({"oil", "brakes", "warning"}) do
    spec.activeIndicators[id] = nil
    draw()
    local expected = id == "oil" and "BRAKES" or "GENERAL"
    assert(statusText.text == expected, "status panel falls through its fixed priority order")
end
for channel = 1, 4 do
    assert(statusText.color[channel] == ADS_Hud.DASHBOARD_STATUS.inactiveColor[channel],
        "normal state is a grey GENERAL indicator")
end
assert(not wasRendered(hud.dashboardStatusGlow) and not wasRendered(hud.dashboardStatusHalo),
    "inactive GENERAL has no warning glow")
spec.activeIndicators.service = {color = C.WARNING, switchOn = function() return true end, switchOff = function() return false end}
draw()
assert(statusText.text == "SERVICE" and wasRendered(hud.indicators.service.icon),
    "service has a triangle icon and label in the status panel")
assert(hud.indicators.service.icon.name == hud.indicators.warning.icon.name, "service uses the general warning glyph")
spec.activeIndicators.warning = {color = C.WARNING, switchOn = function() return true end, switchOff = function() return false end}
draw()
assert(statusText.text == "GENERAL", "general warning precedes service")
local originalFanLamp = hud.updateFanReversalLamp
hud.updateFanReversalLamp = function() return C.COOL end
spec.activeIndicators.oil = {color = C.CRITICAL, switchOn = function() return true end, switchOff = function() return false end}
draw()
assert(statusText.text == "FAN REVERSE" and wasRendered(hud.fanReversalIcon), "fan reversal precedes the warning lamps")
assert(wasRendered(hud.dashboardStatusGlow) and wasRendered(hud.dashboardStatusHalo), "active status lights its frame and icon halo")
for channel = 1, 4 do
    assert(hud.dashboardStatusPanel.color[channel] == C.COOL[channel], "frame tint matches the selected icon")
end
assert(activations.oil and activations.warning, "fan priority preserves hidden warning sounds")
hud.updateFanReversalLamp = originalFanLamp

local getText, previousTime = g_i18n.getText, g_time
g_i18n.getText = function(_, key)
    if key == "ads_hud_preheat_ready" then return localizedPreheatReady end
    if key == "ads_hud_preheat_not_needed" then return localizedNotNeeded end
    assert(key == "ads_hud_preheating")
    return localizedPreheat
end
local isPreheating, isPreheatReady, preheatSignals, isNotNeeded = true, false, 0, false
ADS_GlowPlugs = {
    isActive = function(v) return v == vehicle and (isPreheating or isPreheatReady) end,
    isReady = function(v) return v == vehicle and isPreheatReady end,
    isNotNeeded = function(v) return v == vehicle and isNotNeeded end
}
ADS_Audio = {play = function(v, sample)
    assert(v == vehicle and sample == "vehicle.fanReversalSignal")
    preheatSignals = preheatSignals + 1
end}
motorState, g_time = 1, 2000
draw()
assert(statusText.text == localizedPreheat and wasRendered(hud.preheatIcon),
    "the preheat lamp and localized label appear with the ignition off")
assert(statusText.color[1] == 1 and statusText.color[2] == 0.65 and statusText.color[4] == 1
    and preheatSignals == 1, "the first tone and full-bright amber flash start together")
g_time = 2540; draw()
assert(statusText.text == localizedPreheat and statusText.color[4] < 1 and preheatSignals == 1,
    "the label and lamp dim together between tones")
g_time = 3100; draw()
assert(preheatSignals == 2 and statusText.color[4] == 1, "the next flash and tone start together")
draw()
assert(preheatSignals == 2, "repeated draws of the same flash play one tone")
g_time = 4200; draw()
assert(preheatSignals == 3 and statusText.color[4] == 1, "shortest cycle includes a third flash and tone")
g_time = 4999; draw()
assert(preheatSignals == 3 and statusText.color[4] < 1, "last tone finishes before three seconds")
isPreheating = false; draw()
assert(statusText == nil and not wasRendered(hud.preheatIcon), "the preheat panel clears when the cycle ends")
isPreheating = true; draw()
assert(preheatSignals == 4 and statusText.color[4] == 1, "a new cycle starts with a new signal")
motorState, g_time = 3, 6200; draw()
assert(statusText.text == "GENERAL" and not wasRendered(hud.preheatIcon) and preheatSignals == 4,
    "a stale active bit during cranking cannot play a hidden preheat signal")
motorState, isPreheating, isPreheatReady = 1, false, true
draw()
assert(statusText.text == localizedPreheatReady and wasRendered(hud.preheatIcon) and preheatSignals == 4,
    "first observing an already-ready cycle shows the lamp silently")
isPreheating, isPreheatReady = true, false
draw()
assert(statusText.text == localizedPreheat and preheatSignals == 5, "heating starts with the amber flash and tone")
isPreheating, isPreheatReady = false, true
g_time = 9200; draw()
assert(statusText.text == localizedPreheatReady and wasRendered(hud.preheatIcon) and preheatSignals == 6,
    "observing heating become ready plays the completion tone")
for channel = 1, 4 do
    assert(statusText.color[channel] == ADS_Hud.COLOR_GAME_GREEN[channel], "the ready text is green")
    assert(hud.preheatIcon.color[channel] == ADS_Hud.COLOR_GAME_GREEN[channel], "the ready lamp is green")
end
g_time = 10300; draw()
assert(statusText.text == localizedPreheatReady and statusText.color[4] == 1 and preheatSignals == 6,
    "the ready lamp remains steady and the completion tone plays only once")
motorState = 3; draw()
assert(statusText.text == "GENERAL" and not wasRendered(hud.preheatIcon) and preheatSignals == 6,
    "cranking suppresses the ready lamp and tone")
motorState = 1; draw()
assert(statusText.text == localizedPreheatReady and preheatSignals == 6, "returning to readiness stays silent")
isPreheatReady = false
draw()
assert(statusText == nil and not wasRendered(hud.preheatIcon) and preheatSignals == 6,
    "the ready lamp clears when readiness expires")
isNotNeeded = true
draw()
assert(statusText.text == localizedNotNeeded and wasRendered(hud.preheatIcon) and preheatSignals == 6,
    "a warm engine flashes the lamp silently with the ignition off")
assert(statusText.color[1] == 1 and statusText.color[2] < 0.3 and statusText.color[4] == 1,
    "the warm-engine flash is a deeper orange than the heating amber")
motorState = 3; draw()
assert(statusText.text == "GENERAL" and not wasRendered(hud.preheatIcon), "cranking hides the warm-engine flash")
motorState, isNotNeeded = 1, false; draw()
assert(statusText == nil and not wasRendered(hud.preheatIcon), "the warm-engine flash clears by itself")
ADS_GlowPlugs = nil
g_i18n.getText, motorState, g_time = getText, 4, previousTime

hud.syncIndicatorActivation = nil
spec.activeIndicators = {}
local played = 0
ADS_Audio = {play = function(_, sample)
    assert(sample == "vehicle.warning")
    played = played + 1
    return true
end}
local batteryLit = true
local batteryIndicator = {color = C.CRITICAL, switchOn = function() return batteryLit end,
    switchOff = function() return not batteryLit end}
spec.activeIndicators.battery = batteryIndicator
g_currentMission.time = 5000
draw()
assert(hud.indicatorRuntime.battery.isLit and played == 0, "low voltage still lights the lamp silently")
batteryIndicator.breakdownSoundSeverity = 2
draw()
assert(played == 1, "a component fault is audible even when the lamp is already on")
batteryLit = false; draw()
g_currentMission.time = 10000
batteryLit = true; draw()
assert(hud.indicatorRuntime.battery.isLit and played == 1, "another dip during the same fault stays silent")
batteryIndicator.breakdownSoundSeverity = 3
draw()
assert(played == 2, "a critical component fault still triggers its sound")
batteryIndicator.breakdownSoundSeverity = nil
draw()
assert(played == 2, "remaining undervoltage stays silent after a fault clears")
g_currentMission.time = 15000
batteryIndicator.breakdownSoundSeverity = 2
draw()
assert(played == 3, "a new component fault can sound again")

vehicle.getIsADSExcluded = function() return true end; draw()
hud:drawSpeedMeterDepth(meter)
assert(#texts == 0 and #draws == 0, "excluded vehicles retain their native HUD")
gear:render(); meter.repairIcon:render(); meter.fuelIcon:render()
assert(#draws == 3, "excluded vehicle restores all native header icons")
local lamp, releases = hud.preheatIcon, 0
lamp.delete = function() releases = releases + 1 end
hud:releasePreheatLamp()
hud:releasePreheatLamp()
assert(hud.preheatIcon == nil and releases == 1, "map cleanup releases the preheat overlay once")

-- A visible notification keeps drawing every frame, but only reflows when
-- the text or the dimensions used to measure it change.
do
    g_time, utf8ToUpper = 1000, string.upper
    local bottom, top
    hud.drawPanelBackground = function(_, _, _, y, _, height)
        bottom, top = y, y + height
    end
    hud.drawNotificationDivider = function() end
    hud.getNotificationCloseGlyph = function() end
    local panel = hud.notificationPanel
    local message = "one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen"
    local function drawNotice()
        texts, widthChecks = {}, 0
        hud:drawNotificationPanel()
        local lines = {}
        for i, t in ipairs(texts) do
            lines[i] = (t.bold and "title " or "body ") .. t.text
        end
        return table.concat(lines, "|")
    end
    assert(hud:setNotification(message, 0, "This is a title"))
    local first = drawNotice()
    assert(widthChecks == 18 and first:find("title THIS IS A TITLE", 1, true) and first:find("body one", 1, true))
    local center = panel.y + panel.padding + panel.lineHeight * 0.5
    assert(math.abs((bottom + top) * 0.5 - center) < 1e-6, "short hints keep their usual position")
    for i = 2, 60 do
        assert(drawNotice() == first and widthChecks == 0, "unchanged notification reuses its line breaks")
    end
    panel.width = panel.width * 0.6
    assert(drawNotice() ~= first and widthChecks > 0, "narrower panel wraps again")
    hud.text.normalSize = hud.text.normalSize * 1.25
    drawNotice()
    assert(widthChecks > 0, "a larger font invalidates the layout")
    scale = scale + 0.25
    drawNotice()
    assert(widthChecks > 0, "HUD scaling invalidates the layout")
    assert(hud:setNotification("other message", 0))
    assert(drawNotice() == "body other message", "a replacement without a title has no stale lines")
    assert(hud:closePersistentNotification() and drawNotice() == "")
    assert(hud:setNotification(message, 10, "New title"))
    assert(drawNotice():find("title NEW TITLE", 1, true))
    g_time = panel.endTime
    assert(drawNotice() == "" and not panel.isVisible and widthChecks == 0, "expiry still precedes layout")

    -- A long translation must lift the whole panel, including the close prompt.
    local glyph = overlay("close")
    glyph.getGlyphWidth = function() return hud:scalePixelToScreenWidth(panel.closeGlyphSize) end
    glyph.draw = function() end
    hud.getNotificationCloseGlyph = function() return glyph end
    g_hudAnchorBottom = 0.04
    assert(hud:setNotification(string.rep(message .. " ", 6), 0, "Self-service maintenance"))
    drawNotice()
    assert(bottom == g_hudAnchorBottom and top < 1, "long hints stop at the HUD margin")
    assert(glyph.y >= bottom and texts[#texts].text == "OK" and texts[#texts].y > bottom)
    assert(texts[1].y < top and texts[#texts - 1].y > glyph.y, "title and body move with the panel")
    g_hudAnchorBottom = nil
    assert(hud:setNotification("Done", 1000))
    drawNotice()
    assert(math.abs(bottom - panel.y) < 1e-6, "a long hint does not move later notifications")
end

print("ADS dashboard layout, inline readings, units, visibility and shared warnings passed")

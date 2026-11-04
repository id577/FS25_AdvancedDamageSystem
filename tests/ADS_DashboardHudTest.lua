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
function drawFilledRect(x, y, width, height)
    separatorDraws[#separatorDraws + 1] = {x = x, y = y, width = width, height = height}
end
local function overlay(name)
    return {name = name, width = 0, height = 0, visible = true,
        setUVs = function(self, uvs) self.uvs = uvs end,
        setColor = function(self, ...) self.color = {...} end,
        setVisible = function(self, value) self.visible = value end,
        setPosition = function(self, x, y) self.x, self.y = x, y end,
        getPosition = function(self) return self.x, self.y end,
        setDimension = function(self, w, h) self.width, self.height = w, h end,
        render = function(self)
            if self.visible then
                draws[#draws + 1] = self
                if self.name == "gui.gearBg" then
                    dotDraws[#dotDraws + 1] = {x = self.x, y = self.y, width = self.width, height = self.height}
                end
            end
        end}
end
Overlay = {new = function(name) return overlay(name) end}
g_overlayManager = {addTextureConfigFile = function() end, createOverlay = function(_, name) return overlay(name) end}
GuiUtils = {getUVs = function(uvs) return uvs end}
ADS_DebugPanel = {initialize = function() end}
local fahrenheit, electric, manual = false, false, false
GameSettings = {SETTING = {USE_FAHRENHEIT = 1}}
g_gameSettings = {getValue = function() return fahrenheit end}
g_i18n = {languageShort = "ru",
    formatNumber = function(_, value, decimals) return string.format("%." .. decimals .. "f", value) end,
    getText = function(_, key) error("Instrument captions must stay in English: " .. key) end}
ADS_VehiclePerformance = {COLORS = {DEFAULT = {0.1, 0.1, 0.1, 1},
    WARNING = {1, 0.7, 0, 1}, CRITICAL = {1, 0, 0, 1}, COOL = {0, 0, 1, 1}}}
AdvancedDamageSystem = {TRANSMISSION_TYPES = {MANUAL = 1}, hasCVTAddon = function() return false end,
    hasCVTTransmission = function() return false end, getIsElectricVehicle = function() return electric end}
ADS_VehicleProfile = {getTransmissionType = function() return manual and 1 or 2 end}
local hot, highFlow, highPressure, pumpResolutions = false, false, false, 0
local sampleTemperature, sampleFlow, samplePressure = 40, 60, 140
ADS_Hydraulic = {getReadings = function(v)
    if v.spec_AdvancedDamageSystem.hydraulicReadings == nil then return nil end
    return sampleTemperature, sampleFlow, samplePressure, hot, highFlow, highPressure
end, resolvePump = function() pumpResolutions = pumpResolutions + 1; return {maxFlow = 120, relief = 210} end}
dofile("scripts/ADS_Config.lua")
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
g_currentMission = {hud = {speedMeter = {gearIcon = gear, speedBg = {x = 0.5, y = 0.1,
    getPosition = function(self) return self.x, self.y end},
    speedGaugeCenterOffsetX = 0.1, speedGaugeCenterOffsetY = 0.15}}}
local meter = g_currentMission.hud.speedMeter
function meter:scalePixelValuesToScreenVector(x, y) return hud:scalePixelValuesToScreenVector(x, y) end
function meter:scalePixelToScreenWidth(value) return hud:scalePixelToScreenWidth(value) end
local function draw()
    draws, texts, captions, maxTexts, dotDraws = {}, {}, {}, {}, {}
    hud:drawDashboard()
    local allTexts = texts
    texts = {}
    for _, text in ipairs(allTexts) do
        local target = text.bold and texts or (text.text:sub(1, 3) == " / " and maxTexts or captions)
        target[#target + 1] = text
    end
    for _, tier in ipairs({texts, captions}) do
        for i = 2, #tier do assert(tier[i].size == tier[1].size, "all text in a tier uses the same size") end
    end
    assert(#captions == #texts, "only displayed readings have captions")
end
-- Flow keeps its tenth only below 10 l/min, where the "/max" suffix leaves room.
local expected = {"47%", "91°C", "76°C", "14.1V", "40°C", "60", "140"}
local expectedCaptions = {"load", "celsius", "celsius", "volts", "celsius", "litres/min", "bars"}
local function wasRendered(overlay)
    for _, drawn in ipairs(draws) do if drawn == overlay then return true end end
    return false
end
for _, factor in ipairs({0.75, 1, 1.5}) do
    scale = factor
    hud:storeScaledValues()
    separatorDraws = {}
    hud:drawDashboardSeparators(meter)
    assert(#separatorDraws == 8, "seven cells are framed by six interior rules and two outer rules")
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
            local ringRight = ring.x + (rb[1] + rb[3]) / 32 * ring.width
            local ringWidth, ringHeight = rb[3] / 32 * ring.width, rb[4] / 32 * ring.height
            local ringCenterX = ringRight - ringWidth * 0.5
            local ringCenterY = ring.y + (32 - rb[2] - rb[4] * 0.5) / 32 * ring.height
            local iconCenterX = visibleRight - bounds[3] / 72 * indicator.icon.width * 0.5
            assert(math.abs(ringCenterX - iconCenterX) < 0.000001 and math.abs(ringCenterY - visibleCenterY) < 0.000001,
                "reduced glyphs are centred inside their progress rings")
            assert(math.abs(ringWidth * 1920 - 18 * scale) < 0.000001
                and math.abs(ringHeight * 1080 - 18 * scale) < 0.000001,
                "visible ring diameter matches the other 18 px icons and remains circular")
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
        assert(math.abs(lowerLine.x + lowerLine.width - caption.x - hud:scalePixelToScreenWidth(2)) < 0.000001,
            "captions end 2 px before their actual lower separator ends")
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
assert(math.abs(texts[1].size - hud:scalePixelToScreenHeight(10.5)) < 0.000001,
    "the maximum suffix does not shrink the shared value size for ordinary readings")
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
for _, ratio in ipairs({-0.1, 0, 0.5, 0.85}) do checkRingColours(ratio, HUD.COLOR.ACTIVE) end
for _, ratio in ipairs({0.8501, 0.99, 0.999}) do checkRingColours(ratio, ADS_VehiclePerformance.COLORS.WARNING) end
for _, ratio in ipairs({1, 1.2}) do checkRingColours(ratio, ADS_VehiclePerformance.COLORS.CRITICAL) end
sampleFlow, samplePressure = 60, 140
sampleFlow, samplePressure = 6553.5, 65535; draw()
assert(texts[6].text == "6554" and texts[7].text == "65535", "hydraulic values have no inline unit suffix")
for i, name in ipairs(ADS_Hud.DASHBOARD_ARC.order) do
    local indicator = hud.indicators[name] or hud.hydraulicIndicators[name]
    assert(getTextWidth(texts[i].size, texts[i].text) <= indicator.textWidth + 0.000001,
        "one shared numeric font size fits even the maximum hydraulic samples")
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
        for channel = 1, 4 do
            assert(indicator.icon.color[channel] == expected[channel], "instrument icon colour: " .. name)
        end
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
motorState = 3; draw()
checkSegments(ADS_VehiclePerformance.COLORS.WARNING, {true, true, true, true, true, true, true})
assert(wasRendered(hud.dashboardHalo), "lit icons get a halo")
motorState = 4
hot = true; draw()
checkSegments(ADS_Hud.COLOR_HINT_WARNING, {[5] = true})
hot = false
for _, state in ipairs({1, 2, 3, 4}) do
    motorState = state; draw()
    checkIconColours((state == 2 or state == 3) and ADS_VehiclePerformance.COLORS.WARNING
        or ADS_Hud.DASHBOARD_ARC.inactiveColor)
end
spec.engineTemperature = 20; draw()
assert(hud.indicators.coolant.icon.color[3] == ADS_VehiclePerformance.COLORS.COOL[3],
    "cold-engine indication keeps its existing colour")
spec.engineTemperature = 91
fahrenheit = true; draw()
assert(texts[2].text == "196°F" and texts[3].text == "169°F" and texts[5].text == "104°F",
    "all three temperatures respect the Fahrenheit preference")
assert(captions[2].text == "fahrenheit" and captions[3].text == "fahrenheit" and captions[5].text == "fahrenheit",
    "temperature captions follow Fahrenheit instead of claiming Celsius")
fahrenheit = false
hot, highFlow, highPressure = true, true, true; draw()
for i = 5, 7 do assert(texts[i].color[2] == ADS_Hud.COLOR_HINT_WARNING[2], "hydraulic warning colours preserved") end
for _, name in ipairs({"hydraulicTemperature", "hydraulicFlow", "hydraulicPressure"}) do
    assert(hud.hydraulicIndicators[name].icon.color[2] == ADS_Hud.COLOR_HINT_WARNING[2],
        "hydraulic warning icons retain their warning colour")
end
motorState = 3; draw()
checkIconColours(ADS_VehiclePerformance.COLORS.WARNING)
motorState = 4
ADS_Config.HUD.HIDE_ENGINE_LOAD = true; draw()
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
spec.hydraulicReadings = {}; draw()
assert(#texts == 7 and pumpResolutions > resolutions, "a new hydraulic sample refreshes nominal scales")
local C = ADS_VehiclePerformance.COLORS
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
assert(count == 1 and shown == hud.indicators.warning.icon, "critical signal wins the shared slot")
vehicle.getIsADSExcluded = function() return true end; draw()
assert(#texts == 0 and #draws == 0, "excluded vehicles retain their native HUD")
print("ADS dashboard layout, inline readings, units, visibility and shared warnings passed")

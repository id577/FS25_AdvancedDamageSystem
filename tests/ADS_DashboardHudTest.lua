dofile("scripts/ADS_Units.lua")
-- Exercise the actual HUD constructor, scaled cells and drawing together.
-- Mocked rendering verifies geometry/state only; game rendering is separate.
unpack = table.unpack or unpack
math.clamp = function(v, lo, hi) return math.min(math.max(v, lo), hi) end
g_currentModDirectory = ""
g_screenWidth, g_screenHeight = 1920, 1080
g_screenAspectRatio = g_screenWidth / g_screenHeight
HUDDisplay = {}
HUD = {COLOR = {ACTIVE = {0.529, 0.706, 0, 1}}}
function Class() return {} end
Vehicle = {showInfo = function() end}
SpeedMeterDisplay = {draw = function(self) if self.nativeDraw then self:nativeDraw() end end}
InputHelpDisplay = {drawInputHelpElement = function() end}
Utils = {appendedFunction = function(first) return first end, overwrittenFunction = function(first) return first end}
RenderText = {ALIGN_LEFT = 0, ALIGN_CENTER = 1, ALIGN_RIGHT = 2, VERTICAL_ALIGN_BOTTOM = 0,
    VERTICAL_ALIGN_TOP = 1, VERTICAL_ALIGN_MIDDLE = 2}
local draws, texts, captions, currentColor, widthChecks = {}, {}, {}, {}, 0
local currentBold = false
local currentAlignment, separatorDraws = RenderText.ALIGN_LEFT, {}
local dotDraws, backingDraws = {}, {}
function setTextAlignment(value) currentAlignment = value end
function setTextVerticalAlignment() end
function setTextBold(value) currentBold = value end
function setTextColor(...) currentColor = {...} end
function getTextHeight(size) return size end
function getTextWidth(size, text) widthChecks = widthChecks + 1; return size * #text * 0.5 * 1080 / 1920 end
function renderText(x, y, size, text)
    texts[#texts + 1] = {x = x, y = y, size = size, text = text, color = currentColor,
        bold = currentBold, alignment = currentAlignment}
end
function drawFilledRect() end
local previewOverlays
local function overlay(name)
    if previewOverlays then previewOverlays[name] = (previewOverlays[name] or 0) + 1 end
    return {name = name, delete = function(self)
            assert(not self.deleted, self.name)
            self.deleted = true
            if previewOverlays then previewOverlays[self.name] = previewOverlays[self.name] - 1 end
        end, width = 0, height = 0, visible = true, r = 1, g = 1, b = 1, a = 1, color = {1, 1, 1, 1},
        setRotation = function(self, angle, x, y)
            local branded = self.name:match("johnDeereSpeedMeter%.dds$") or self.name:match("fendtSpeedMeter%.dds$")
                or self.name:match("claasSpeedMeter%.dds$") or self.name:match("caseIHSpeedMeter%.dds$")
                or self.name:match("newHollandSpeedMeter%.dds$") or self.name:match("masseyFergusonSpeedMeter%.dds$")
                or self.name:match("valtraSpeedMeter%.dds$") or self.name:match("deutzFahrSpeedMeter%.dds$")
                or self.name:match("kubotaSpeedMeter%.dds$") or self.name:match("jcbSpeedMeter%.dds$")
            if self.name:match("framedRpmArc%.dds$") or (branded and #self.uvs == 8) then
                assert(x == self.width and y < 0, "TFT fill pivots below its right edge")
            elseif self.name:match("modernSpeedMeter%.dds$") or branded then
                assert(x == self.width * 0.5)
                assert(math.abs(y + self.height * 1.5) < 1e-8, "light masks pivot below the cropped sprite")
            else
                assert(x == self.width * 0.5 and y == self.height * 0.5)
            end
            self.pivotX, self.pivotY = x, y
            self.rotation = angle
        end,
        setUVs = function(self, uvs) self.uvs = uvs end,
        setColor = function(self, r, g, b, a)
            self.color = {r or self.color[1], g or self.color[2], b or self.color[3], a or self.a}
            self.r, self.g, self.b = unpack(self.color)
            self.a = a or self.a
        end,
        setVisible = function(self, value) self.visible = value end,
        setPosition = function(self, x, y) self.x, self.y = x, y end,
        getPosition = function(self) return self.x, self.y end,
        setDimension = function(self, w, h)
            self.width, self.height = w or self.width, h or self.height
            -- FS25 calls setAlignment on every resize, including unchanged dimensions.
            self.offsetX, self.offsetY = 0, 0
        end,
        render = function(self, x1, y1, x2, y2)
            if self.visible then
                if self.record then
                    backingDraws[#backingDraws + 1] = {x1 or self.x, y1 or self.y, x2 or self.x + self.width,
                        y2 or self.y + self.height, self.a}
                end
                self.renderAlpha, self.renderRed = self.a, self.r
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
GuiUtils = {getUVs = function(uvs, textureSize)
    uvs.texW, uvs.texH = textureSize[1], textureSize[2]
    return uvs
end}
ADS_DebugPanel = {initialize = function() end}
local fahrenheit, electric, manual, cvt = false, false, false, false
GameSettings = {SETTING = {USE_FAHRENHEIT = 1}}
g_gameSettings = {getValue = function() return fahrenheit end}
g_i18n = {languageShort = "ru",
    formatNumber = function(_, value, decimals) return string.format("%." .. decimals .. "f", value) end,
    getText = function(_, key) error("Instrument captions must stay in English: " .. key) end}
AdvancedDamageSystem = {TRANSMISSION_TYPES = {MANUAL = 1}, hasCVTAddon = function() return false end,
    hasCVTTransmission = function() return cvt end, getIsElectricVehicle = function() return electric end}
ADS_VehicleProfile = {getTransmissionType = function() return manual and 1 or 2 end}
local temperatureState, highFlow, highPressure, pumpResolutions = nil, false, false, 0
local sampleTemperature, sampleFlow, samplePressure = 40, 60, 140
-- nil keeps the demand overlay off for the layout checks; see the demand block.
local sampleDemand = nil
ADS_Hydraulic = {getReadings = function(v)
    if v.spec_AdvancedDamageSystem.hydraulicReadings == nil then return nil end
    local pressureWarning = highPressure or samplePressure ~= nil and samplePressure > 210 * 0.85
    return sampleTemperature, sampleFlow, samplePressure, false, highFlow, pressureWarning, temperatureState
end, getDemandReading = function(v)
    if v.spec_AdvancedDamageSystem.hydraulicReadings == nil then return nil end
    return sampleDemand
end, resolvePump = function() pumpResolutions = pumpResolutions + 1; return {maxFlow = 120, relief = 210} end}
dofile("scripts/ADS_Config.lua")
do
    local oldManager, calls = g_brandManager, 0
    local deere, other = {name = "JOHNDEERE"}, {name = "LIZARD"}
    g_brandManager = {getBrandByIndex = function(_, id) return ({deere, other})[id] end}
    local profile = {isYearKnown = true, year = 2010}
    local machine = {spec_AdvancedDamageSystem = profile, brand = other, configuredBrand = 1}
    function machine:getBrand()
        calls = calls + 1
        return self.configuredBrand
    end
    local selected = ADS_Config.getIsJohnDeereHud
    ADS_Config.setModelHudStyles(profile, "auto", "auto", "auto")
    assert(not selected(machine, "dashboard"))
    profile.year, profile.isYearKnown = 2021, false
    assert(not selected(machine, "speedMeter") and calls == 0)
    profile.isYearKnown = true
    for i = 1, 10 do
        assert(selected(machine, "dashboard") and selected(machine, "speedMeter") and selected(machine, "lights"))
    end
    assert(calls == 1, "all parts share the configured brand lookup")
    ADS_Config.setModelHudStyles(profile, "modern", "auto", "off")
    assert(not selected(machine, "dashboard") and selected(machine, "speedMeter") and not selected(machine, "lights"))
    ADS_Config.setModelHudStyles(profile, "auto", "vanilla", "auto")
    assert(selected(machine, "dashboard") and not selected(machine, "speedMeter") and selected(machine, "lights"))
    machine.configuredBrand, machine.brand, profile.year = 2, deere, 2026
    ADS_Config.setModelHudStyles(profile, "auto", "auto", "auto")
    assert(not selected(machine, "dashboard"), "a configuration may change the manufacturer's brand")
    machine.getBrand = nil
    ADS_Config.setModelHudStyles(profile, "auto", "auto", "auto")
    assert(selected(machine, "dashboard"), "the native brand is available even without a configuration resolver")
    g_brandManager = oldManager
end
Lights = {TURNLIGHT_LEFT = 1, TURNLIGHT_RIGHT = 2, TURNLIGHT_HAZARD = 3,
    LIGHT_TYPE_DEFAULT = 0, LIGHT_TYPE_WORK_FRONT = 1, LIGHT_TYPE_WORK_BACK = 2, LIGHT_TYPE_HIGHBEAM = 3}
bit32 = {band = function(mask, bit) return math.floor(mask / bit) % 2 * bit end}
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehiclePerformance.lua")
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
local spec = {year = 2020, engineTemperature = 91, engineOilPressureBar = 3.5, engineOilPressureSampled = true,
    transmissionTemperature = 76, systemVoltageV = 14.1,
    dynamicMotorLoad = 0.47, hydraulicReadings = {}, activeIndicators = {}, activeBreakdowns = {}}
-- Vary the server alarm independently of the client's pressure and gauge.
local function serverOilPressure(ratio)
    spec.activeBreakdowns.LOW_ENGINE_OIL_PRESSURE = ratio < 1 and {breakdownProgress = 1 - ratio} or nil
end
MotorState = {ON = 4}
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
local statusText, demandTexts, pedalText, flowUnit, maximums, harvestLossText
local localizedPreheat, localizedPreheatReady, localizedNotNeeded = "PREHEATING", "READY TO START", "NOT NEEDED"
-- Record matrix strings alongside native text while exercising the real glyph overlays.
function hud:drawMatrixText(text, x, y, size, tint, alignment, alpha, width, field)
    local drawn = ADS_Hud.drawMatrixText(self, text, x, y, size, tint, alignment, alpha, width, field)
    if drawn then
        texts[#texts + 1] = {x = x, y = y, size = size, text = text, color = tint,
            bold = true, alignment = alignment, matrix = true}
    end
    return drawn
end
local function draw()
    draws, texts, captions, dotDraws, demandTexts = {}, {}, {}, {}, {}
    statusText, pedalText, flowUnit, maximums, harvestLossText = nil, nil, nil, 0, nil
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
            if hud.stackedReadings then
                assert(text.size < digits.size and text.x > digits.x)
                if hud.readingStyle == ADS_Config.DASHBOARD_INDEX.framed or hud.readingStyle == ADS_Config.DASHBOARD_INDEX.modern then
                    assert(text.y == digits.y, "compact TFT and 2021+ units align with the digits")
                else
                    assert(text.y < digits.y)
                end
                digits.unit = text
            else
                assert(text.color[4] == 1 and text.y == digits.y, "inline units retain full opacity")
                assert(math.abs(text.x - digits.x - getTextWidth(digits.size, digits.text)) < 0.000001)
            end
            digits.text = digits.text .. text.text
        elseif text.alignment ~= RenderText.ALIGN_RIGHT and (text.text:match("^%s*L/min$") or text.text:match("^%s*GPM$")) then
            assert(flowUnit == nil, "at most one inline flow unit")
            text.fullText = text.text
            text.text = text.text:match("%S+")
            flowUnit = text
        elseif not text.bold and text.text:match("^%-%d+%%$") then
            assert(harvestLossText == nil, "at most one harvest loss")
            harvestLossText = text
        elseif not text.bold and text.text:sub(-1) == "%" then
            pedalText = text
        elseif text.alignment == RenderText.ALIGN_CENTER and not hud.stackedReadings
            and (not hud.centeredReadings or text.field == "demand") then
            demandTexts[#demandTexts + 1] = text
        elseif text.text:match("^%s*/") then
            maximums = maximums + 1
        else
            local target = text.bold and texts or captions
            target[#target + 1] = text
        end
    end
    for i = 2, #captions do
        if hud.centeredReadings then
            assert(captions[i].size <= hud.indicatorCaptionTextSize, "long captions fit within the dial")
        else
            assert(captions[i].size == captions[1].size, "all captions share the same size")
        end
    end
    assert(#captions <= #texts, "only displayed readings have captions")
end
local expected = {"47", "91°C", "3.5", "76°C", "14.1V", "40°C", "60"}
local expectedCaptions = {"load", "celsius", "bar", "celsius", "volts", "celsius", "140 bar"}
local function getIndicator(name)
    if name == "oilPressure" then
        return hud.oilPressureIndicator
    end
    return hud.indicators[name] or hud.hydraulicIndicators[name]
end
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
    local border = hud.modernStatus.border
    assert(wasRendered(border) and not wasRendered(hud.dashboardStatusPanel) and statusText.text == "GENERAL")
    local iconIndex, borderIndex
    for index, overlay in ipairs(draws) do
        if overlay == hud.indicators.warning.icon then iconIndex = index end
        if overlay == border then borderIndex = index end
    end
    assert(borderIndex > iconIndex, "the status contour is drawn after its icon")
    assert(math.abs(border.x + border.width * 0.5 - (meter.fuelIcon.x + meter.fuelIcon.width
        - hud:scalePixelToScreenWidth(54.5))) < 0.000001
        and math.abs(border.width - hud:scalePixelToScreenWidth(92)) < 0.000001,
        "compact status is four HUD pixels left of the header centre")
    assert(math.abs(border.y + border.height / 2 - gear.y - gear.height / 2
        - hud:scalePixelToScreenHeight(1)) < 0.000001, "status moves down four HUD pixels")
    local inset = hud.modernStatus.panel
    assert(wasRendered(inset) and inset.x == border.x and inset.y == border.y
        and inset.width == border.width and inset.height == border.height)
    for channel = 1, 3 do
        assert(border.color[channel] == ADS_Hud.DASHBOARD_STATUS.idleContour[channel])
    end
    assert(statusText.x > hud.indicators.warning.icon.x + hud.indicators.warning.icon.width,
        "horizontal panel places the label after its icon")
    assert(statusText.x + getTextWidth(statusText.size, statusText.text)
        <= border.x + border.width,
        "status text fits the header span at every HUD scale")
    assert(#texts == 7, "seven telemetry readings, no separate warning cells")
    assert(#captions == 7, "each cell has a unit caption")
    local previousY
    for i, name in ipairs(ADS_Hud.DASHBOARD_ARC.order) do
        local indicator = getIndicator(name)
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
            "ring glyphs are reduced, retaining their aspect ratios")
        assert(getTextWidth(text.size, text.text) <= indicator.textWidth + 0.000001, "long values fit the cell")
        assert(indicator.textWidth > 0, "all cells have usable text width")
        local caption = captions[i]
        assert(caption.text == expectedCaptions[i], "caption matches its instrument")
        local expectedAlpha = i == 7 and ADS_Hud.DASHBOARD_ARC.pressureCaptionColor[4] or 0.35
        assert(caption.size < text.size and caption.color[4] == expectedAlpha, "captions have the assigned size and opacity")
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
    local flow, value = hud.hydraulicIndicators.hydraulicFlow, texts[7]
    assert(maximums == 0 and flowUnit.text == "L/min", "only the flow unit follows the primary number")
    assert(flowUnit.size < value.size
        and math.abs(flowUnit.x - value.x - getTextWidth(value.size, value.text)) < 0.000001,
        "the smaller unit aligns with the right edge of the flow digits")
    assert(flowUnit.x + getTextWidth(flowUnit.size, flowUnit.fullText) <= value.x + flow.textWidth + 0.000001,
        "flow and its unit fit the cell together")
    assert(wasRendered(flow.ring) and wasRendered(flow.ringFill))
    assert(not wasRendered(hud.hydraulicIndicators.hydraulicPressure.ring), "the combined cell draws just one flow ring")
end
for _, text in ipairs(texts) do
    assert(math.abs(text.size - hud:scalePixelToScreenHeight(10.5)) < 0.000001,
        "ordinary readings keep the shared base value size")
end
ADS_Config.HUD.UNIT_SYSTEM = 2
sampleDemand = 30
draw()
assert(texts[3].text == "51" and captions[3].text == "psi", "engine oil pressure rounds to whole psi")
assert(texts[7].text == "16" and flowUnit.text == "GPM" and captions[7].text == "2031 psi" and maximums == 0)
assert(demandTexts[1].text == "7.9", "demand shares the US scale")
ADS_Config.HUD.UNIT_SYSTEM = 3
draw()
assert(texts[7].text == "13" and flowUnit.text == "GPM" and demandTexts[1].text == "6.6")
assert(captions[7].text == "2031 psi" and hud.hydraulicIndicators.hydraulicFlow.ringFrame == 24)
ADS_Config.HUD.UNIT_SYSTEM = 1
sampleDemand = nil
sampleFlow = 8.5; draw()
assert(texts[7].text == "8.5" and flowUnit.text == "L/min", "small flows keep their tenth")
sampleFlow = 60; draw()
local checks, resolutions = widthChecks, pumpResolutions
draw()
assert(widthChecks == checks and pumpResolutions == resolutions, "unchanged frames reuse text fitting and pump scales")
do
    local rows = hud.dashboardFrame.rows
    local engine, flow = rows[1], rows[7]
    draw()
    assert(hud.dashboardFrame.rows == rows and rows[1] == engine and rows[7] == flow,
        "digital instruments reuse their reading storage")
    electric, sampleDemand = true, 12
    draw()
    assert(#rows == 2 and rows[2].demand == 12 and rows[1].maxText == nil,
        "hydraulics replace combustion readings without the old pedal suffix")
    electric, sampleDemand = false, nil
    draw()
    assert(#rows == 7 and rows[2].demand == nil and rows[2].maxText == nil and rows[2].caption == nil,
        "coolant never inherits a pressure caption, demand or flow suffix")
end
-- Ring length follows delivered flow, even with no demand reading.
local function checkRingFrame(ratio)
    sampleFlow = 120 * ratio
    draw()
    local flow = hud.hydraulicIndicators.hydraulicFlow
    assert(wasRendered(flow.ring), "zero flow still shows an empty track")
    if ratio <= 0 then
        assert(not wasRendered(flow.ringFill), "zero flow has no coloured fill")
    else
        assert(wasRendered(flow.ringFill), "positive flow renders a fill")
        assert(flow.ringFrame == (ratio >= 1 and 48 or math.min(math.floor(ratio * 48 + 0.5), 47)),
            "full frame is reserved for full scale and excessive flow clamps safely")
    end
end
for _, ratio in ipairs({0, 0.5, 0.85, 0.999, 1, 1.2}) do checkRingFrame(ratio) end
sampleFlow, samplePressure = 60, 140
-- Demand: number inside the flow ring, a radial tick at demand / max flow and
-- the fill green while the pump covers the demand, orange when it falls short.
do
    local rects, rawTexts = {}, {}
    local originalRect, originalText = drawFilledRect, renderText
    drawFilledRect = function(x, y, w, h, r, g, b, a) rects[#rects + 1] = {x = x, y = y, w = w, h = h} end
    renderText = function(x, y, size, text)
        rawTexts[#rawTexts + 1] = {x = x, y = y, size = size, text = text, alignment = currentAlignment,
            color = currentColor}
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
    drawDemand(0, 90)
    assert(demandText("90").color[2] == ADS_Hud.DASHBOARD_ARC.flowColors.short[2]
        and not wasRendered(flowIndicator.ringFill), "zero supply keeps unmet demand visible on the empty ring")
    drawDemand(89, 90)
    assert(flowIndicator.ringFill.color[2] == ADS_Hud.DASHBOARD_ARC.flowColors.covered[2],
        "within the 2% margin the demand counts as covered")
    drawDemand(60, 4.5)
    assert(demandText("4.5"), "small demands keep a tenth")
    drawDemand(60, 0)
    assert(demandText("0.0") and #rects > 0, "idle pump shows zero demand with the tick at the top")
    local arc = ADS_Hud.DASHBOARD_ARC
    local flowSection = hud.dashboardSegments[arc.slotOf.hydraulicFlow].segment
    local function isRed(color) return color[1] == 1 and color[2] == 0 and color[3] == 0 end
    assert(not isRed(flowSection.color), "a covered demand leaves the flow section unlit")
    drawDemand(100, 130)
    assert(isRed(flowIndicator.ringFill.color) and not isRed(flowSection.color),
        "excess demand turns the flow ring red without triggering the pressure arc")
    local savedPressure, savedHigh = samplePressure, highPressure
    for _, test in ipairs({
        {pressure = 178.5, color = arc.pressureCaptionColor},
        {pressure = 189, color = ADS_VehiclePerformance.COLORS.WARNING, lit = true},
        {pressure = 210, color = arc.sectionCriticalColor, lit = true}
    }) do
        samplePressure = test.pressure
        drawDemand(60, 30)
        local pressureText = assert(demandText(string.format("%.0f bar", test.pressure)),
            "combined cell shows measured pressure")
        for channel = 1, 3 do
            assert(pressureText.color[channel] == test.color[channel],
                "pressure colour follows the simulation value before display rounding")
            if test.lit then
                assert(flowSection.color[channel] == test.color[channel], "the shared arc reflects pressure severity")
            end
        end
        assert(isRed(flowSection.color) == (test.pressure >= 210), "only relief pressure lights the shared arc red")
        assert(flowIndicator.ringFill.color[2] == arc.flowColors.covered[2],
            "pressure warning leaves the covered flow ring green")
    end
    assert(not wasRendered(hud.dashboardHalo), "lit ring cells draw no halo under the ring")
    -- Display smoothing: a first-order lag with tau 500 ms on flow, demand and pressure.
    samplePressure, g_time = 84, 1000; drawDemand(60, 30)
    samplePressure, g_time = 168, 1500; drawDemand(120, 90)
    local expectedDemand = 30 + 60 * (1 - math.exp(-1))
    local expectedPressure = 84 + 84 * (1 - math.exp(-1))
    assert(demandText(string.format("%.0f", expectedDemand)), "demand follows with the configured lag")
    assert(demandText(string.format("%.0f bar", expectedPressure)), "secondary pressure follows the same display lag")
    assert(not demandText("90"), "a jump in demand is not shown at once")
    g_time = 20000; drawDemand(120, 90)
    assert(demandText("90"), "the lag converges to the raw reading")
    g_time = nil
    samplePressure, highPressure = savedPressure, savedHigh
    drawFilledRect, renderText = originalRect, originalText
    sampleFlow, sampleDemand = 60, nil
end
sampleFlow, samplePressure = 6553.5, 65535; draw()
assert(texts[7].text == "6554" and flowUnit.text == "L/min" and captions[7].text == "65535 bar")
for i, name in ipairs(ADS_Hud.DASHBOARD_ARC.order) do
    local indicator = getIndicator(name)
    assert(getTextWidth(texts[i].size, texts[i].text) <= indicator.textWidth + 0.000001,
        "every numeric reading fits its cell even at maximum hydraulic samples")
    if i <= 6 then
        assert(math.abs(texts[i].size - hud:scalePixelToScreenHeight(10.5)) < 0.000001,
            "extreme hydraulic samples do not shrink the remaining dashboard numbers")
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
    assert(#texts == 3 and #captions == 3 and captions[1].text == "celsius"
        and captions[2].text == "bar" and captions[3].text == "volts",
        "unavailable engine, transmission and hydraulic readings have no captions")
    assert(#dotDraws == 4, "each unavailable sensor retains one placeholder")
    for _, name in ipairs({"hydraulicFlow", "hydraulicPressure"}) do
        local indicator = hud.hydraulicIndicators[name]
        assert(not wasRendered(indicator.ring) and not wasRendered(indicator.ringFill),
            "missing hydraulic data keeps dots without stale rings")
    end
    table.sort(dotDraws, function(a, b) return a.y > b.y end)
    for index, slot in ipairs({1, 4, 6, 7}) do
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
assert(texts[6].text == "0°C" and texts[7].text == "0.0" and captions[7].text == "0.0 bar")
do
    local units, separator, demand = ADS_Config.HUD.UNIT_SYSTEM, g_i18n.decimalSeparator, sampleDemand
    ADS_Config.HUD.UNIT_SYSTEM, g_i18n.decimalSeparator, sampleDemand = 2, ",", 0
    draw()
    assert(captions[7].text == "0,0 psi" and texts[7].text == "0,0" and demandTexts[1].text == "0,0")
    ADS_Config.HUD.UNIT_SYSTEM, g_i18n.decimalSeparator, sampleDemand = units, separator, demand
end
sampleTemperature = nil; draw()
assert(#texts == 6 and #captions == 6 and #dotDraws == 1,
    "a missing oil temperature does not hide valid zero flow or pressure")
sampleTemperature, sampleFlow, samplePressure = 40, nil, 140; draw()
assert(texts[7].text == "140" and captions[7].text == "bars" and flowUnit == nil and #dotDraws == 0,
    "available pressure uses the slot when flow is missing")
assert(not wasRendered(hud.hydraulicIndicators.hydraulicFlow.ring))
sampleFlow, samplePressure = 60, nil; draw()
assert(texts[7].text == "60" and #captions == 6 and flowUnit.text == "L/min" and #dotDraws == 0,
    "a missing pressure sample leaves live flow and its unit")
sampleTemperature, sampleFlow, samplePressure = 40, 60, 140
g_i18n.languageShort = "de"; draw()
for i, text in ipairs(expectedCaptions) do
    assert(captions[i].text == text, "changing game language leaves instrument captions in English")
end
local function checkIconColours(expected)
    for _, name in ipairs(ADS_Hud.DASHBOARD_ARC.order) do
        local indicator = getIndicator(name)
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
    local idle = ADS_Config.HUD.ROTATE_DASHBOARD_ARCS and ADS_Hud.DASHBOARD_ARC.matrixGreen
        or ADS_Hud.SPEEDMETER_EXTENSION.lineColor
    for slotIndex, cell in ipairs(hud.dashboardSegments) do
        assert(wasRendered(cell.segment), "every cell draws its arc segment")
        local expectedColor = litSlots[slotIndex] and litColor or idle
        for channel = 1, 4 do
            assert(cell.segment.color[channel] == expectedColor[channel], "segment colour follows its lamp")
        end
        assert(wasRendered(cell.glow) == (litSlots[slotIndex] == true), "only lit segments glow")
    end
end
assert(#hud.dashboardSegments == 7, "one arc segment per cell")
do
    local section = hud.dashboardSegments[1].segment
    local rotated = ADS_Config.HUD.ROTATE_DASHBOARD_ARCS
    assert(section.name:find(rotated and "dashboardArcVariants.dds" or "speedMeterExtensionSegmented.dds", 1, true))
    assert(section.uvs[1] == (rotated and 128 or 256))
end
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
-- Retain the native dial call (including chained mods) and the left panel
-- when switching just the central instrument. The base draw is a test double.
do
    local originalOverwrite = Utils.overwrittenFunction
    Utils.overwrittenFunction = function(base, wrapper)
        return function(self, ...) return wrapper(self, base, ...) end
    end
    local custom, fail, calls, rpm = true, false, 0, 1500
    local cruiseSpeed, showCruise = 40, true
    local oldSpeed, oldUnit = g_i18n.getSpeed, g_i18n.getSpeedMeasuringUnit
    g_i18n.getSpeed = function(_, speed) return speed * 0.621371 end
    g_i18n.getSpeedMeasuringUnit = function() return "mph" end
    vehicle.getOperatingTime = function() return 124.6 * 3600000 end
    vehicle.getCruiseControlDisplayInfo = function() return cruiseSpeed, true end
    meter.workingHours, meter.cruiseControl = overlay("hours icon"), overlay("mod cruise icon")
    meter.workingHoursTextSize, meter.cruiseControlTextSize, meter.seperatorWidth = 17, 17, 78
    local originalCruise = meter.cruiseControl.render
    local segment = overlay("stock rpm")
    local originalSegmentRender = segment.render
    local stockAlpha
    speedBg.adsOriginalRender = function(self)
        stockAlpha = self.a
        if stockAlpha > 0 then originalBgRender(self) end
    end
    local cx, cy = 0.6, 0.25
    local nativeCalls, nativeLayouts = 0, 0
    SpeedMeterDisplay.drawSpeedMeter = function(self, x, y)
        if self.adsPreviewHud then
            nativeCalls = nativeCalls + 1
            assert(self ~= meter and self.speedBg ~= meter.speedBg)
            assert(math.abs(self.speedBg.x + self.speedGaugeCenterOffsetX - x) < 1e-8)
            assert(math.abs(self.speedBg.y + self.speedGaugeCenterOffsetY - y) < 1e-8)
            assert(self.vehicle:getLastSpeed() == 26 and self.vehicle:getOperatingTime() == 74.2 * 3600000)
            assert(self.vehicle:getMotor().lastMotorRpm == 2500 * 0.58)
            assert((self.workingHoursTextSize == 0) == ADS_Config.HUD.SHOW_ODOMETER)
            self.workingHours:render()
            self.cruiseControl:render()
            self.speedIndicatorBg:render()
            return
        end
        calls = calls + 1
        assert(x == cx and y == cy and self.workingHoursOffsetY == -73 and self.cruiseControlOffsetY == -100)
        local digital = self.adsVintageDial and self.adsVintageDial.digital
        local dark = self.adsVintageDial and self.adsVintageDial.lcd and self.adsVintageDial.lostPower
        local paired = ADS_Config.HUD.SHOW_ODOMETER and vehicle.spec_drivable and vehicle.spec_drivable.odometerMilage
        local printedSpeed = self.adsVintageDial and self.adsVintageDial.font and self.vehicle.getLastSpeed
        local fixedSpeed = digital and (self.adsVintageDial.claas or self.adsVintageDial.caseIH or self.adsVintageDial.newHolland or self.adsVintageDial.masseyFerguson or self.adsVintageDial.valtra or self.adsVintageDial.deutzFahr or self.adsVintageDial.kubota or self.adsVintageDial.jcb)
        local deere, fendt = digital and self.adsVintageDial.johnDeere, digital and self.adsVintageDial.fendt
        assert(math.abs(self.speedTextSize - ((dark or printedSpeed) and 0 or fixedSpeed and (self.adsVintageDial.jcb and 44 or self.adsVintageDial.kubota and 48 or self.adsVintageDial.deutzFahr and 46 or self.adsVintageDial.newHolland and 52 or self.adsVintageDial.valtra and 51 or self.adsVintageDial.masseyFerguson and 54 or 60) or fendt and 61 or deere and 46 or digital and 40 or custom and 16 or 52) / 1080) < 1e-8)
        if custom then
            assert(math.abs(self.speedTextOffsetY * 1080 + (digital and self.adsVintageDial.jcb and 13.5 or digital and self.adsVintageDial.kubota and 4 or digital and self.adsVintageDial.deutzFahr and 16 or fixedSpeed and 17 or fendt and 18 or deere and 17 or digital and 14 or 20.5)) < 1e-8)
        end
        assert(self.speedUnitTextSize == ((custom or paired) and 0 or 15/1080))
        assert(self.speedUnitTextOffsetY == -27/1080, "native ODO gap is untouched")
        assert(self.workingHoursTextSize == ((custom or paired) and 0 or 17))
        assert(self.cruiseControlTextSize == (custom and 0 or 17))
        self.workingHours:render()
        if showCruise then self.cruiseControl:render() end
        assert(self.gaugeUnitTextSize == (custom and 0 or 9) / 1080)
        if fail then error("test hook failure") end
        self.speedIndicatorBg:render()
        return "chained"
    end
    SpeedMeterDisplay.drawGearText = function(self, x, y)
        return self:nativeGears(x, y)
    end
    dofile("gui/hud/ADS_SpeedMeter.lua")
    -- As with the matrix display, expose each composite reading to the layout
    -- checks as one text run, after checking the actual sprites and native parts.
    do
        local drawReading = ADS_SpeedMeter.drawModernReading
        function ADS_SpeedMeter.drawModernReading(owner, key, text, x, y, size, tint, alpha, alignment, vertical, style)
            local before, count = #texts, #draws
            local printed = drawReading(owner, key, text, x, y, size, tint, alpha, alignment, vertical, style)
            if not printed then
                assert(#texts == before and #draws == count, "native fallback must not print twice")
                return false
            end
            local vehicle = owner.vehicle
            local selected = ADS_Config.resolveHudStyle(vehicle, ADS_Config.getDashboardIndex(vehicle.spec_AdvancedDamageSystem))
            local framed = selected == ADS_Config.DASHBOARD_INDEX.framed
            assert(style == selected and (framed or selected == ADS_Config.DASHBOARD_INDEX.modern))
            local atlas = framed and "framedDigits%.dds$" or "modernDigits%.dds$"
            local line = (framed and owner.framedReadings or owner.modernReadings).printedLines[key]
            assert(#draws == count + line.count and currentAlignment == alignment)
            local width = size * #text * 0.5 * 1080 / 1920
            local left = x - (alignment == RenderText.ALIGN_CENTER and width * 0.5
                or alignment == RenderText.ALIGN_RIGHT and width or 0)
            local height = getTextHeight(size, text)
            local bottom = y - (vertical == RenderText.VERTICAL_ALIGN_TOP and height
                or vertical == RenderText.VERTICAL_ALIGN_MIDDLE and height * 0.5 or 0)
            for i = 1, line.count do
                local digit = draws[count + i]
                assert(digit == line[i] and digit.name:match(atlas))
                assert(digit.x >= left - 1e-8 and digit.x + digit.width <= left + width + 1e-8)
                assert(digit.y >= bottom - 1e-8 and digit.y + digit.height <= bottom + height + 1e-8)
                assert(digit.r == currentColor[1] and digit.g == currentColor[2] and digit.b == currentColor[3]
                    and digit.a == currentColor[4], "readings follow the live text colour and opacity")
            end
            local native = ""
            for i = before + 1, #texts do
                native = native .. texts[i].text
                texts[i] = nil
            end
            local first, last = text:find(line.text, 1, true)
            assert(native == text:sub(1, first - 1) .. text:sub(last + 1), "keep signs and units")
            texts[before + 1] = {x = x, y = y, size = size, text = text, color = currentColor,
                bold = currentBold, alignment = alignment, readingStyle = style, field = key}
            return true
        end
    end
    -- Setup draws into its own meter even when another vehicle owns the live HUD.
    do
        local oldText, oldAudio, previewTime = g_i18n.getText, ADS_Audio, g_time
        g_time = 1000
        g_i18n.getText = function(_, key) return key end
        ADS_Audio = {play = function() error("setup preview must be silent") end}
        local oldNew = SpeedMeterDisplay.new
        SpeedMeterDisplay.new = function()
            local native = setmetatable({}, {__index = SpeedMeterDisplay})
            for _, key in ipairs({"speedBg", "speedBgScale", "speedBgRight", "speedIndicatorBg",
                    "workingHours", "cruiseControl"}) do native[key] = overlay(key) end
            function native:storeScaledValues()
                nativeLayouts = nativeLayouts + 1
                self.speedGaugeCenterOffsetX, self.speedGaugeCenterOffsetY = self:scalePixelValuesToScreenVector(117, 116)
                self.workingHoursTextSize = self:scalePixelToScreenHeight(17)
                self.speedUnitTextSize = self:scalePixelToScreenHeight(15)
            end
            return native
        end
        local source = setmetatable({spec_lights = {}, spec_motorized = {motor = {
            lastMotorRpm = 0, getMaxRpm = function() return 2500 end}}, spec_AdvancedDamageSystem = {
            year = 1950, hudPreview = {era = 2, speedMeter = 2}, hydraulicReadings = {},
            activeBreakdowns = {}, systemVoltageV = 0}}, {__index = vehicle})
        previewOverlays = {}
        local preview = ADS_Hud.newSetupPreview()
        local function checkHeaders(first, expected, style)
            local gear, fuel = false, false
            for i = first, #draws do
                gear = gear or draws[i] == preview.gearIcon
                fuel = fuel or draws[i] == preview.fuelIcon
            end
            assert(gear == expected and fuel == expected, "unexpected preview headers for " .. style)
        end
        local liveSize = meter.speedTextSize
        for _, panel in ipairs(ADS_Config.HUD_DASHBOARDS) do
            local first = #draws + 1
            preview:setSetupPreview(source, 2012, true, panel.id, panel.id, panel.id)
            preview:drawSetupPreview(0.5, 0.4, 292 / 1080)
            if panel.id ~= "auto" and not panel.brand then
                local drive = preview.speedMeterSkins[panel.id].dial.gearLabels.printedLines[2]
                assert(drive.text == "D" and wasRendered(drive[1]) and drive[1].name:match("gearLabels%.dds$"))
            end
            if panel.id == "matrix" or panel.id == "framed" or panel.id == "modern" then
                checkHeaders(first, false, panel.id)
            elseif panel.id == "ivory" then
                checkHeaders(first, true, panel.id)
            end
            assert(preview.speedBg ~= meter.speedBg and meter.speedTextSize == liveSize)
            assert(preview.vehicle.spec_AdvancedDamageSystem.hudPreview == nil)
        end
        local first = #draws + 1
        preview:setSetupPreview(source, 2012, true, "auto", "ivory", "off")
        preview:drawSetupPreview(0.5, 0.4, 232 / 1080)
        checkHeaders(first, false, "2012 with ivory speedometer")
        assert(preview.matrixDisplay and not ADS_Hud.getHasLightArc(preview.vehicle))
        assert(ADS_Config.getSpeedMeterIndex(preview.vehicle.spec_AdvancedDamageSystem) == 2)
        local odometer = ADS_Config.HUD.SHOW_ODOMETER
        ADS_Config.HUD.SHOW_ODOMETER = false
        preview:setSetupPreview(source, 2000, false, "auto", "vanilla", "modern")
        preview:drawSetupPreview(0.5, 0.4, 232 / 1080)
        assert(not preview.matrixDisplay and ADS_Hud.getHasLightArc(preview.vehicle))
        assert(nativeCalls == 1 and nativeLayouts == 1)
        local native, stock = preview.previewSpeedMeter, preview.speedMeterPreviewParts
        assert(not stock.speedGaugeBg and stock.icon_usage ~= native.workingHours)
        ADS_Config.HUD.SHOW_ODOMETER = true
        preview:setSetupPreview(source, 1979, true, "amber", "vanilla", "hud")
        preview:drawSetupPreview(0.5, 0.4, 292 / 1080)
        preview:drawSetupPreview(0.5, 0.4, 292 / 1080)
        assert(nativeCalls == 3 and nativeLayouts == 2 and native == preview.previewSpeedMeter)
        assert(native.workingHoursTextSize > 0 and preview.stockRegisters ~= nil)
        assert(source.spec_motorized.motor.lastMotorRpm == 0 and source.lastSpeed == nil)
        ADS_Config.HUD.SHOW_ODOMETER = odometer
        assert(stock.gearBg.r == HUD.COLOR.ACTIVE[1] and stock.gearBg.g == HUD.COLOR.ACTIVE[2])
        assert(source.spec_AdvancedDamageSystem.year == 1950 and source.spec_AdvancedDamageSystem.hudPreview.era == 2)
        assert(source.spec_lights.lightsTypesMask == nil and source.spec_AdvancedDamageSystem.systemVoltageV == 0)
        -- Reuse one preview while switching model years, parts and brands.
        -- The overlay leak check below must cover the extra textures too.
        source.brand = {name = "JOHNDEERE"}
        source.spec_AdvancedDamageSystem.adsVehicleCapabilities = {hydraulicsEnabled = true}
        local function checkDeerePreview(year, dashboard, dial, lights, expectedPanels, expectedDial)
            local start, firstText = #draws + 1, #texts + 1
            preview:setSetupPreview(source, year, true, dashboard, dial, lights)
            preview:drawSetupPreview(0.5, 0.4, 292 / 1080)
            local panels, hasDial, shield = 0, false, false
            for i = start, #draws do
                local name = draws[i].name
                if draws[i] == preview.johnDeereShield then shield = true end
                if name:match("johnDeereDashboard%.dds$") then panels = panels + 1 end
                if name:match("johnDeereSpeedMeter%.dds$") then hasDial = true end
            end
            assert(shield == (expectedPanels > 0 and lights == "auto"), "shield belongs to the light strip")
            assert(panels == expectedPanels and hasDial == expectedDial,
                string.format("%s %d: %d John Deere panels, dial %s", source.brand.name, year, panels, tostring(hasDial)))
            if expectedDial then
                local face = preview.speedMeterSkins.johnDeere.dial
                local function checkRow(item, offset)
                    local center = item.y + item.height * 0.5
                    assert(math.abs((center - face.y) * 232 / face.height - offset) < 1e-5, item.name)
                end
                if shield then checkRow(preview.johnDeereShield, 0) end
                checkRow(face.printedLines.engineRpm[1], 33)
                checkRow(face.printedLines.hours[1], -60)
                checkRow(face.printedLines.cruise[1], -86)
                if ADS_Config.HUD.SHOW_ODOMETER then
                    checkRow(face.odometer.icon, -34)
                    checkRow(face.printedLines.distance[1], -34)
                else
                    assert(not face.distance, "reserve the ODO/Trip row for Enhanced Vehicle")
                end
            end
            if preview.brandedDashboard then
                local values = {}
                for i = firstText, #texts do values[texts[i].text] = true end
                assert(values["140 bar"] and values["60 L/min"], "pressure and delivery must use their own units")
            end
        end
        checkDeerePreview(2010, "auto", "auto", "auto", 0, false)
        checkDeerePreview(2011, "auto", "auto", "auto", 2, true)
        checkDeerePreview(2016, "auto", "auto", "auto", 2, true)
        ADS_Config.HUD.SHOW_ODOMETER = true
        checkDeerePreview(2021, "auto", "auto", "auto", 2, true)
        ADS_Config.HUD.SHOW_ODOMETER = false
        checkDeerePreview(2022, "modern", "auto", "off", 0, true)
        ADS_Config.HUD.SHOW_ODOMETER = odometer
        checkDeerePreview(2022, "auto", "modern", "off", 1, false)
        checkDeerePreview(2022, "modern", "modern", "auto", 1, false)
        for _, brand in ipairs({"fendt", "claas", "caseIH", "newHolland", "masseyFerguson", "valtra", "deutzFahr", "kubota", "jcb"}) do
            source.brand = {name = string.upper(brand)}
            local function checkProfile(year, dashboard, dial, lights, instruments, speed, strip)
                local first = #draws + 1
                preview:setSetupPreview(source, year, true, dashboard, dial, lights)
                preview:drawSetupPreview(0.5, 0.4, 292 / 1080)
                local gauges, face, logo = false, false, false
                for i = first, #draws do
                    local item = draws[i]
                    if item.name:match(brand .. "Gauges%.dds$") and item.brandFrame ~= (brand == "fendt" and 219 or 11) then gauges = true end
                    if item.name:match(brand .. "SpeedMeter%.dds$") then face = true end
                    if item == preview[brand .. "Logo"] then logo = true end
                end
                assert(gauges == instruments and face == speed and logo == strip,
                    string.format(brand .. " %d: instruments %s, speed %s, lights %s", year, tostring(gauges), tostring(face), tostring(logo)))
            end
            checkProfile(2010, "auto", "auto", "auto", false, false, false)
            for _, year in ipairs({2011, 2015, 2016, 2020, 2021, 2026}) do
                checkProfile(year, "auto", "auto", "auto", true, true, true)
            end
            if brand == "caseIH" or brand == "newHolland" or brand == "masseyFerguson" or brand == "valtra" or brand == "deutzFahr" or brand == "kubota" or brand == "jcb" then
                for _, enabled in ipairs({true, false}) do
                    ADS_Config.HUD.SHOW_ODOMETER = enabled
                    local first = #draws + 1
                    checkProfile(2011, "claas", "auto", "fendt", false, true, false)
                    local dial = preview.speedMeterSkins[brand].dial
                    local road, hours, cruise = false, false, false
                    for i = first, #draws do
                        road = road or draws[i] == dial.roadSymbol
                        hours = hours or draws[i] == dial.hoursSymbol
                        cruise = cruise or draws[i] == dial.cruiseSymbol
                    end
                    assert(road == enabled and hours and cruise, brand .. " keeps the external odometer row free")
                end
                ADS_Config.HUD.SHOW_ODOMETER = odometer
            end
            ADS_Config.HUD.BRANDED_DASHBOARDS = false
            checkProfile(2011, "auto", "auto", "auto", false, false, false)
            checkProfile(2019, "auto", "auto", "auto", false, false, false)
            checkProfile(2021, "auto", "auto", "auto", false, false, false)
            source.brand = {name = "LIZARD"}
            checkProfile(1980, brand, "johnDeere", "off", true, false, false)
            checkProfile(2014, "matrix", brand, "off", false, true, false)
            checkProfile(2014, "matrix", "modern", brand, false, false, true)
            ADS_Config.HUD.BRANDED_DASHBOARDS = true
        end
        checkDeerePreview(2022, "auto", "auto", "auto", 0, false)

        -- Reuse the same dial and scale. The right housing follows equipment,
        -- independently of the light arc and the vehicle's production year.
        local function checkRightColumn(brand, height)
            local previousRect = drawFilledRect
            local top, bottom, originalColor
            local py = height / 232
            drawFilledRect = function(x, y, w, h, r, g, b, a)
                if x > preview.speedBg.x + 210 * preview.pixelWidth and w > 50 * preview.pixelWidth and h < py then
                    if y > 0.4 then
                        top = y + h
                        if originalColor then
                            assert(r == originalColor[1] and g == originalColor[2] and b == originalColor[3] and a == originalColor[4])
                        else
                            originalColor = {r, g, b, a}
                        end
                    else
                        bottom = (y + h * 0.5 - 0.4) / py
                    end
                end
            end
            for _, panel in ipairs({"modern", "color", "framed", "color", "amber"}) do
                top, bottom = nil, nil
                preview:setSetupPreview(source, 2022, true, panel, brand, "off")
                preview:drawSetupPreview(0.5, 0.4, height)
                local dial = preview.speedMeterSkins[brand].dial
                assert(bottom and math.abs(bottom + 78) < 1e-6, "the lower rule stays above the AI status")
                if panel == "color" then
                    local plate = preview.analogLamps.colorHousing
                    assert(wasRendered(plate) and not top, "the separator must not cross a two-row plate")
                    local test = {adsVintageDial = dial, vehicle = {}, gearTextSize = 12 * py,
                        gearBg = {width = 26 * preview.pixelWidth}, gearTexts = {}, gearGroupTextOffsetY = 102 * py,
                        gearTextOffsetY = {9 * py, 37 * py, 65 * py}}
                    function test.vehicle:getGearInfoToDisplay() return "1", "III", true, false, nil, "2" end
                    function test:nativeGears()
                        self.vehicle:getGearInfoToDisplay()
                        self.gearTexts = {"1", "2", "3"}
                    end
                    SpeedMeterDisplay.drawGearText(test, dial.x + 129 * preview.pixelWidth, dial.y - 69 * py)
                    local lines = dial.gearLabels.printedLines
                    local range, upper = lines[4][1], lines[3][1]
                    assert(range.y + range.height <= plate.y - 2 * py, "range clears the lower lamps")
                    assert(upper.y + upper.height <= range.y - 2 * py, "third gear clears the range")
                else
                    assert(top and top <= preview.adsRightHeaderBottom - 2 * py + 1e-8, "upper rule clears the frame")
                    assert(dial.rangeY == 65 and dial.gearStep == 27, "the dial recovers its normal spacing")
                end
            end
            drawFilledRect = previousRect
        end
        checkRightColumn("johnDeere", 232 / 1080)
        checkRightColumn("fendt", 292 / 1080)
        source.brand = nil
        source.spec_AdvancedDamageSystem.adsVehicleCapabilities = nil
        electric = true
        source.spec_lights = nil
        preview:setSetupPreview(source, 1980, true, "auto", "matrix", "modern")
        preview:drawSetupPreview(0.5, 0.4, 232 / 1080)
        assert(not ADS_Hud.getHasLightArc(preview.vehicle) and not preview.matrixDisplay)
        assert(preview.fuelIcon.name == "gui.icon_electricCharge")
        assert(nativeCalls == 4 and nativeLayouts == 3, "EV uses the native dial")
        SpeedMeterDisplay.new = oldNew
        electric = false
        preview:deleteSetupPreview()
        for name, count in pairs(previewOverlays) do assert(count == 0, name .. ": " .. count) end
        previewOverlays = nil
        g_i18n.getText, ADS_Audio, g_time = oldText, oldAudio, previewTime
    end
    Utils.overwrittenFunction = originalOverwrite
    local year, known, oldTime = spec.year, spec.isYearKnown, g_time
    local oldScale = scale
    scale = 1
    local oldX, oldY = meter.speedGaugeCenterOffsetX, meter.speedGaugeCenterOffsetY
    local oldW, oldH = speedBg.width, speedBg.height
    local oldBgX, oldBgY = speedBg:getPosition()
    spec.year, spec.isYearKnown, g_time = 1959, true, 1000
    meter.drawSpeedMeter = SpeedMeterDisplay.drawSpeedMeter
    meter.speedGaugeCenterOffsetX, meter.speedGaugeCenterOffsetY = 117/1920, 116/1080
    speedBg:setDimension(232/1920, 232/1080)
    speedBg:setPosition(cx - 117/1920, cy - 116/1080)
    meter.speedIndicatorBg, meter.rpmUnitText = segment, "rpm"
    meter.speedTextSize, meter.speedUnitTextSize = 52/1080, 15/1080
    meter.speedTextOffsetY, meter.speedUnitTextOffsetY = -12/1080, -27/1080
    meter.gaugeUnitTextSize, meter.gaugeFactorTextSize = 9/1080, 9/1080
    meter.gaugeUnitOffsetX, meter.gaugeFactorOffsetX = -64/1920, 64/1920
    meter.gaugeUnitOffsetY, meter.gaugeFactorOffsetY = -50/1080, -50/1080
    meter.workingHoursOffsetY, meter.cruiseControlOffsetY = -73, -100
    vehicle.spec_motorized = {motor = {getMaxRpm = function() return 2800 end, getLastMotorRpm = function() return rpm end}}
    local oldBar, oldFuelX, oldFuelY = meter.bar, meter.fuelIcon:getPosition()
    meter.bar = overlay("shared bar")
    meter.bar.setMiddlePart = function() end
    meter.barMaxScaleWidth = 118/1920
    meter.fuelIconOffsetX, meter.fuelIconOffsetY = -16/1920, 144/1080
    meter.fuelBarOffsetX, meter.fuelBarOffsetY = 0, 0
    meter.speedBgScale, meter.speedBgRight = overlay("strip"), overlay("cap")
    meter.speedBgScale:setPosition(cx+115/1920, speedBg.y)
    meter.speedBgScale:setDimension(51/1920, speedBg.height)
    meter.speedBgRight:setPosition(cx+166/1920, speedBg.y)
    meter.speedBgRight:setDimension(23/1920, speedBg.height)
    meter.getPosition = function() return cx+189/1920, speedBg.y end
    meter.aiSeperatorOffsetX, meter.aiSeperatorOffsetY, meter.aiSeperatorWidth = -114/1920, 34/1080, 100/1920
    meter.aiIconOffsetX = -109/1920
    vehicle.getAIAutomaticSteeringState = function() return 0 end
    meter.gearBg = overlay("gear button")
    meter.gearBg:setPosition(cx+125/1920, cy)
    meter.gearBg:setDimension(26/1920,26/1080)
    SpeedMeterDisplay.draw(meter)
    local gearRender = meter.gearBg.render
    meter.gearBg:setColor(nil, nil, nil, 0.5)
    meter.gearBg:render()
    assert(meter.gearBg.renderAlpha == 0.5 * ADS_Hud.getDashboardAlpha(true) and meter.gearBg.a == 0.5)
    meter.gearBg:setColor(nil, nil, nil, 1)
    local fuelFraction, fuelX = 0.5, 168
    local function nativePanel()
        speedBg:render()
        meter.speedBgScale:render()
        meter.speedBgRight:render()
        assert(meter:drawSpeedMeter(cx, cy) == "chained")
        if custom then
            assert(meter.aiSeperatorWidth == 0)
            local x, y = cx+fuelX/1920, cy-69/1080
            meter.fuelIcon:setPosition(x+meter.fuelIconOffsetX, y+meter.fuelIconOffsetY)
            meter.fuelIcon:render()
            local function bar(offset, fraction)
                meter.bar:setMiddlePart(nil, meter.barMaxScaleWidth * fraction, nil)
                meter.bar:setPosition(x + offset, y)
                meter.bar:render()
            end
            bar(0, 1)
            if fuelFraction > 0 then bar(0, fuelFraction) end
            assert(not wasRendered(meter.bar))
            bar(-21/1920, 1)
            assert(wasRendered(meter.bar), "DEF still uses the shared native bar")
        end
        meter.gearBg:render()
        return "panel"
    end
    local function frame()
        local before, speedSize = calls, meter.speedTextSize
        draws = {}
        meter.adsAnalogHeaders = ADS_Config.usesClassicDashboard(vehicle)
        assert(ADS_SpeedMeter.drawPanel(meter, nativePanel) == "panel")
        assert(calls == before + 1, "the native meter runs once per frame")
        if meter.adsAnalogHeaders then hud:drawDashboard() end
        assert(meter.gearBg.render == gearRender and meter.aiSeperatorWidth == 100/1920)
        assert(wasRendered(segment) == not custom)
        assert(meter.speedTextSize == speedSize and meter.speedTextOffsetY == -12/1080)
        assert(meter.speedUnitTextSize == 15/1080 and meter.speedUnitTextOffsetY == -27/1080)
        assert(meter.gaugeUnitTextSize == 9/1080 and segment.render == originalSegmentRender)
        assert(meter.cruiseControl.render == originalCruise and meter.seperatorWidth == 78)
    end
    local oldInterval = vehicle.getServiceInterval
    vehicle.getServiceInterval = function() return 50 end
    frame()
    local dial, backing = hud.speedMeterSkins.ivory.dial, hud.speedMeterSkins.ivory
    local frameIndex, needleIndex
    for i, item in ipairs(draws) do
        if item == hud.serviceDrums.frame then
            assert(not frameIndex, "the late dashboard pass must not cover the needle")
            frameIndex = i
        elseif item == dial.needle then
            needleIndex = i
        end
    end
    assert(frameIndex and needleIndex and frameIndex < needleIndex, "tachometer needle passes above the service register")
    vehicle.getServiceInterval = oldInterval
    assert(wasRendered(meter.cruiseControl) and wasRendered(meter.workingHours))
    assert(dial.hours.value == 1246 and dial.cruise.value == 25 and dial.cruise.count == 2)
    assert(dial.hours.frame.y + dial.hours.frame.height < cy - 43/1080, "leave ODO row free")
    assert(dial.hours.mark.x + dial.hours.mark.width < cx + 40/1920, "leave temperature column free")
    assert(dial.hours.frame.x > cx - 40/1920, "leave RPM column free")
    assert(dial.needle.rotation == 0 and wasRendered(backing.face) and not wasRendered(speedBg))
    assert(stockAlpha == 0 and speedBg.a == savedAlpha and backing.face.x == speedBg.x)
    assert(wasRendered(backing.strip) and wasRendered(backing.cap) and wasRendered(dial.gear))
    assert(wasRendered(dial.glass) and wasRendered(dial.float) and math.abs(dial.liquid.height*1080-59)<1e-6)
    assert(wasRendered(dial.rule) and dial.rule.x > cx + 86/1920, "rule clears the dial")
    local function checkSpeedCells(dial, name)
        local oldSpeed = vehicle.getLastSpeed
        local mph
        vehicle.getLastSpeed = function() return mph / 0.621371 end
        local groups = (dial.sevenSegment or dial.kubota or dial.jcb) and {{0, 9, 10, 21, 22, 99, 100, 122, 111, 222, 19, 1, 0}}
            or {{2, 1, 4}, {22, 21, 20, 24, 28, 29, 12, 42}, {122, 121, 111, 144, 222}}
        for _, values in ipairs(groups) do
            local centers, widths, right = {}, {}, nil
            for _, value in ipairs(values) do
                mph = value
                frame()
                local line = dial.printedLines.speed
                assert(line.text == ((dial.sevenSegment or dial.kubota or dial.jcb) and string.format("%3d", value) or tostring(value)))
                assert(line.count == #line.text)
                right = right or line.right
                assert(math.abs(line.right - right) < 1e-8, name .. " moving speed unit anchor")
                for i = 1, line.count do
                    local sprite, digit = line[i], line.text:sub(i, i)
                    if dial.sevenSegment or dial.kubota or dial.jcb then
                        assert(wasRendered(sprite) and sprite.uvs == dial.speedFont.glyphs[digit:byte()].uvs)
                    end
                    local center = sprite.x + sprite.width / 2
                    centers[i] = centers[i] or center
                    widths[digit] = widths[digit] or sprite.width
                    assert(math.abs(center - centers[i]) < 1e-8 and math.abs(sprite.width - widths[digit]) < 1e-8,
                        name .. " unstable speed cell " .. i .. " at " .. value)
                end
            end
        end
        vehicle.getLastSpeed = oldSpeed
    end
    local function checkRpmCells(dial, name)
        local savedRpm, widths = rpm, {}
        local groups = (dial.sevenSegment or dial.kubota or dial.jcb) and {{0, 850, 999, 1000, 1111, 1511, 1522, 1999, 2000, 2400, 850, 0}}
            or {{0, 1}, {811, 888, 999}, {1000, 1111, 1511, 1522, 1544, 1999, 2000, 2400}}
        for _, values in ipairs(groups) do
            local centers = {}
            for _, value in ipairs(values) do
                rpm = value
                frame()
                local line = dial.printedLines.engineRpm
                assert(line.text == ((dial.sevenSegment or dial.kubota or dial.jcb) and string.format("%4d", value) or tostring(value)))
                assert(line.count == #line.text)
                for i = 1, line.count do
                    local sprite, digit = line[i], line.text:sub(i, i)
                    if dial.sevenSegment or dial.kubota or dial.jcb then
                        assert(wasRendered(sprite) and sprite.uvs == dial.rpmFont.glyphs[digit:byte()].uvs)
                    end
                    local center = sprite.x + sprite.width / 2
                    centers[i] = centers[i] or center
                    widths[digit] = widths[digit] or sprite.width
                    assert(wasRendered(sprite) and math.abs(center - centers[i]) < 1e-8
                        and math.abs(sprite.width - widths[digit]) < 1e-8,
                        name .. " unstable RPM cell " .. i .. " at " .. value)
                end
                assert(math.abs(centers[1] + centers[line.count] - 2 * line.x) < 1e-8)
                assert(line[line.count].x + line[line.count].width <= line.x + line.slotWidth / 2 + 1e-8)
            end
        end
        rpm = savedRpm
    end
    local function checkPrintedDial(dial, atlas, speedAtlas)
        do
            local queries, automatic, failGear = 0, false, false
            local function info()
                queries = queries + 1
                return "3H", "III", true, automatic, "2H", "4H", nil, "5H", true, false
            end
            local owner = setmetatable({}, {__index = {getGearInfoToDisplay = info}})
            local size = 12/1080
            local test = {adsVintageDial = dial, vehicle = owner, gearTextSize = size, gearBg = meter.gearBg,
                gearTexts = {}, gearTextOffsetY = {9/1080, 37/1080, 65/1080}, gearGroupTextOffsetY = 102/1080}
            function test:nativeGears()
                local current, group, _, auto, prev, nextGear, _, last, shifting = self.vehicle:getGearInfoToDisplay()
                assert(group == "III" and last == "5H" and shifting and self.gearTextSize == 0)
                if failGear then error("gear test failure") end
                self.gearTexts[1], self.gearTexts[2], self.gearTexts[3] = prev, current, nextGear
                if auto then self.gearTexts[1], self.gearTexts[2], self.gearTexts[3] = "R", "N", "D" end
                return "native"
            end
            local function gears()
                draws = {}
                assert(SpeedMeterDisplay.drawGearText(test, cx, cy) == "native")
                assert(test.gearTextSize == size and rawget(owner, "getGearInfoToDisplay") == nil)
            end
            gears()
            local lines = dial.gearLabels.printedLines
            for i, value in ipairs({"2H", "3H", "4H", "III"}) do
                local line = lines[i]
                assert(line.text == value and wasRendered(line[1]) and line[1].name:match("gearLabels%.dds$"))
                assert(line[1].height <= size and line[line.count].x + line[line.count].width - line[1].x <= 22/1920 + 1e-8)
                assert(line[1].uvs[2] == 7 + (ADS_Config.DASHBOARD_INDEX[dial.id] - 2) * 42)
            end
            local checks = widthChecks
            gears()
            assert(queries == 2 and checks == widthChecks, "one query per frame, no refitting unchanged labels")
            automatic = true
            gears()
            assert(lines[1].text == "R" and lines[2].text == "N" and lines[3].text == "D")
            assert(not wasRendered(lines[4][1]) and not wasRendered(lines[1][2]))
            failGear = true
            assert(not pcall(gears) and test.gearTextSize == size and rawget(owner, "getGearInfoToDisplay") == nil)
        end
        local oldSpeed, oldRpm, oldUnit = vehicle.getLastSpeed, meter.rpmUnitText, g_i18n.getSpeed
        local kmh = 0
        vehicle.getLastSpeed = function() return kmh end
        local function checkBounds(line, size)
            local first, last = line[1], line[line.count]
            assert(wasRendered(first) and wasRendered(last))
            local expected = line == dial.printedLines.speed and speedAtlas or atlas
            assert(first.name:find(expected, 1, true) and last.name:find(expected, 1, true))
            assert(last.x + last.width - first.x <= getTextWidth(size / 1080, line.text) + 1e-8)
            assert(first.height <= getTextHeight(size / 1080, line.text) + 1e-8)
            if line == dial.printedLines.speed then
                -- Narrow glyphs are centred in their own cells.
                assert(math.abs(first.x + first.width / 2 + last.x + last.width / 2 - 2 * line.x) < 1e-8)
            else
                assert(math.abs(first.x + last.x + last.width - 2 * line.x) < 1e-8)
            end
        end
        checkSpeedCells(dial, atlas)
        for _, speed in ipairs({0, 29, 71, 180, 715, 7}) do -- includes 44 and 444 mph
            kmh = speed
            frame()
            local line = dial.printedLines.speed
            assert(line.text == tostring(math.floor(speed * 0.621371 + 0.5)))
            checkBounds(line, dial.digital and 40 or 16)
            if dial.digital then
                assert(math.abs(line[1].y + line[1].height / 2 - cy) < 1e-8, "digital speed stays centred")
                assert(math.abs(line.size * 1080 - 40) < 1e-8, "use the full digital speed slot")
            end
            for i = 1, 7 do
                if dial.matrix then
                    local scale = hud.matrixLines[dial.labels[i]]
                    assert(not dial.printedLines[i] and wasRendered(scale[1]) and scale[1].name:match("matrixReadings%.dds$"))
                else
                    checkBounds(dial.printedLines[i], dial.digital and 11.5 or 13)
                end
            end
            checkBounds(dial.printedLines.rpm, 9)
            checkBounds(dial.printedLines.factor, 9)
        end
        assert(not wasRendered(dial.printedLines.speed[2]) and not wasRendered(dial.printedLines.speed[3]))
        local measured = widthChecks
        frame()
        assert(widthChecks == measured, "stable printed glyphs keep their measurements")
        meter.rpmUnitText, kmh = "об/мин", 18.6
        g_i18n.getSpeed = function(_, speed) return speed end
        texts = {}
        frame()
        assert(dial.printedLines.speed.text == "19" and not wasRendered(dial.printedLines.rpm[1]))
        local localized = false
        for _, item in ipairs(texts) do localized = localized or item.text == meter.rpmUnitText end
        assert(localized, "localized RPM retains the native text")
        meter.speedTextSize = 10 / 1080
        frame()
        checkBounds(dial.printedLines.speed, 10)
        meter.speedTextSize = 0
        frame()
        assert(not wasRendered(dial.printedLines.speed[1]), "respect a hidden speed readout")
        meter.speedTextSize = 52 / 1080
        vehicle.getLastSpeed, meter.rpmUnitText, g_i18n.getSpeed = oldSpeed, oldRpm, oldUnit
        -- Refresh the cruise register after restoring the original speed units.
        frame()
    end
    checkPrintedDial(dial, "ivoryDigits.dds")
    ADS_Config.HUD.BACKGROUND_OPACITY_BOOST = 2
    fuelFraction = 0.08
    rpm = 3000
    showCruise = false
    frame()
    assert(not wasRendered(dial.cruise.frame), "no reading when native cruise row is suppressed")
    assert(not wasRendered(dial.cruise.bezel), "no empty bezel when cruise is suppressed")
    assert(dial.liquid.color[2] < 0.2 and backing.face.a == backing.strip.a and backing.cap.a == backing.face.a)
    do
        local saved = spec.fuelReadings
        spec.fuelReadings = {redDiesel = true}
        frame()
        assert(dial.liquid.color[2] < 0.05 and dial.liquid.color[4] == math.abs(math.cos(g_time / 300)))
        spec.fuelReadings = saved
    end
    spec.instrumentsOff = true
    frame()
    assert(wasRendered(dial.float) and dial.float.color[4] == 1 and dial.liquid.color[2] == 1,
        "the mechanical float stays visible without a powered reserve warning")
    spec.instrumentsOff = false
    assert(backing.face.a > 0.9 and dial.glass.renderAlpha == backing.face.a)
    assert(dial.ticks.renderAlpha == backing.face.a and dial.rim.renderAlpha == hud.speedMeterDepth.renderAlpha)
    assert(dial.gear.renderAlpha == dial.rim.renderAlpha and dial.rim.renderAlpha < backing.face.a)
    ADS_Config.HUD.BACKGROUND_OPACITY_BOOST = savedBoost
    fuelFraction = 0
    assert(dial.needle.rotation == 0, "a second draw at the same time does not advance the needle")
    g_time = 1100
    showCruise, cruiseSpeed = true, 165
    vehicle.getOperatingTime = function() return 12345.6 * 3600000 end
    frame()
    assert(dial.hours.count == 6 and dial.hours.value == 123456)
    assert(wasRendered(dial.glass) and not wasRendered(dial.liquid) and not wasRendered(dial.float))
    assert(math.abs(dial.hours.frame.width * 1920 - 46) < 1e-6, "long readings stay within the same socket")
    assert(dial.cruise.count == 3 and dial.cruise.value == 103 and not dial.cruise.start)
    assert(dial.needle.rotation < 0 and dial.needle.rotation > math.rad(-120))
    fail = true
    assert(not pcall(frame))
    assert(not meter.adsVintageDial and meter.gearBg.render == gearRender and meter.aiSeperatorWidth == 100/1920)
    assert(meter.cruiseControl.render == originalCruise and meter.workingHoursTextSize == 17)
    assert(segment.render == originalSegmentRender and meter.speedTextSize == 52/1080)
    local vintageAlpha = backing.face.a
    fail, custom, ADS_Config.HUD.CUSTOM_SPEED_METER = false, false, false
    frame()
    assert(wasRendered(speedBg) and wasRendered(hud.analogPanel) and not wasRendered(backing.face))
    ADS_Config.HUD.CUSTOM_SPEED_METER, spec.year, custom = true, 1960, true
    frame()
    local chrome = hud.speedMeterSkins.sector.dial
    assert(not wasRendered(speedBg) and not wasRendered(backing.face))
    assert(not wasRendered(dial.printedLines.factor[1]), "Sector must not reuse Ivory sprites")
    checkPrintedDial(chrome, "sectorDigits.dds")
    for _, part in ipairs({chrome.backing.face, chrome.backing.strip, chrome.backing.cap,
            chrome.ticks, chrome.needle, chrome.glass, chrome.gear, chrome.rule}) do
        assert(wasRendered(part) and part.name:match("sectorSpeedMeter%.dds$"))
    end
    for _, key in ipairs({"ticks", "needle", "glass", "gear", "rule"}) do
        local a, b = dial[key], chrome[key]
        assert(a.x == b.x and a.y == b.y and a.width == b.width and a.height == b.height, key)
    end
    assert(chrome.hours.frame.x == dial.hours.frame.x and chrome.hours.frame.y == dial.hours.frame.y)
    assert(chrome.cruise.frame.x == dial.cruise.frame.x and chrome.cruise.frame.y == dial.cruise.frame.y)
    assert(chrome.backing.face.a == vintageAlpha and chrome.backing.strip.a == vintageAlpha and chrome.backing.cap.a == vintageAlpha)
    do
        local clock, getHours = g_time, vehicle.getOperatingTime
        local duration, cruise = ADS_Config.HUD.CRUISE_DRUM_ROLL_MS, chrome.cruise
        vehicle.getOperatingTime = function() return 124.625 * 3600000 end
        cruiseSpeed = 160 -- 99 mph
        frame()
        assert(chrome.hours.wheels[1].digit == 6.25 and chrome.hours.wheels[2].digit == 4)
        g_time = g_time + duration
        frame()
        assert(cruise.count == 2 and cruise.wheels[1].digit == 9 and cruise.wheels[2].digit == 9)
        cruiseSpeed = 161 -- 100 mph
        frame()
        g_time = g_time + duration / 2
        frame()
        local middle = cruise.wheels[1].digit
        assert(cruise.count == 3 and middle > 9 and middle < 10 and cruise.wheels[2].digit == middle
            and cruise.wheels[3].digit == middle - 9, "roll through 99 to 100 inside the same window")
        cruiseSpeed = 160
        frame()
        assert(cruise.wheels[1].digit == middle, "reversing mid-roll must not jump")
        g_time = g_time + duration / 2
        frame()
        assert(cruise.wheels[1].digit < middle and cruise.wheels[1].digit > 9 and cruise.count == 3)
        g_time = g_time + duration / 2
        frame()
        assert(cruise.count == 2 and not wasRendered(cruise.wheels[3].overlay) and not cruise.start)
        assert(chrome.hours.wheels[1].digit == 6.25, "wall time alone cannot advance the hour meter")
        vehicle.getOperatingTime, g_time, cruiseSpeed = getHours, clock, 165
        local callback = ADS_DebugPanel.onVehicleChanged
        ADS_DebugPanel.onVehicleChanged = function() end
        ADS_Hud.setVehicle({speedMeterSkins = hud.speedMeterSkins}, vehicle)
        ADS_DebugPanel.onVehicleChanged = callback
        frame()
        assert(not cruise.start and cruise.wheels[1].digit == 3 and cruise.wheels[3].digit == 1,
            "a newly selected vehicle does not roll from the previous vehicle's speed")
    end
    spec.year = 1970
    frame()
    assert(wasRendered(chrome.needle) and wasRendered(chrome.printedLines.factor[1]))
    spec.year = 1971
    cruiseSpeed, fuelFraction = 52, 0.5
    frame()
    local lampsDial = hud.speedMeterSkins.lamps.dial
    assert(wasRendered(lampsDial.needle) and not wasRendered(chrome.needle))
    assert(not wasRendered(chrome.printedLines.factor[1]), "Lamps must not reuse Sector sprites")
    checkPrintedDial(lampsDial, "lampsDigits.dds")
    assert(lampsDial.cruise.value == 32 and lampsDial.cruise.frame.uvs[3] < lampsDial.hours.frame.uvs[3],
        "the compact cruise frame does not squeeze the wide hour register's highlight")
    for _, key in ipairs({"ticks", "needle", "glass", "gear", "rule", "liquid", "float"}) do
        local part = lampsDial[key]
        assert(wasRendered(part) and part.name:match("lampsSpeedMeter%.dds$"), key)
    end
    for _, key in ipairs({"hours", "cruise"}) do
        local a, b = dial[key].frame, lampsDial[key].frame
        assert(a.x == b.x and a.y == b.y and a.width == b.width and a.height == b.height, key)
    end
    assert(wasRendered(hud.analogLamps.battery) and wasRendered(hud.analogLamps.brakes),
        "the 1971 panel keeps the warning lamps above the fuel and gear displays")
    do
        local clock, lights, voltage = g_time, vehicle.spec_lights, spec.systemVoltageV
        local battery, lamp = hud.classicInstruments.battery, hud.analogLamps.battery
        local fuel = lampsDial.float.y
        vehicle.spec_lights = {lightsTypesMask = 1, maxLightStateMask = 1}
        motorState, spec.batteryTerminalVoltageV = 3, 10.6
        spec.starterVoice = {phase = 0.25, loopPitch = 0}
        g_time = clock + 600
        frame()
        local low, dim, volts = lampsDial.position, lampsDial.ticks.renderRed, battery.position
        assert(low > 0 and low < 0.15 and dim < 0.6 and lamp.renderRed < lamp.r * 0.6)
        local labels = lampsDial.printedLines
        assert(labels[1][1].renderRed == lampsDial.backing.ink[1] * dim
            and labels.rpm[1].renderRed == labels[1][1].renderRed and labels.factor[1].renderRed == labels[1][1].renderRed,
            "printed scale and legends dim with the ticks")
        assert(lampsDial.ticks.r == 1 and spec.systemVoltageV == voltage and lampsDial.float.y == fuel)
        spec.starterVoice.phase, g_time = 0.75, g_time + 73
        frame()
        assert(lampsDial.position > low and lampsDial.ticks.renderRed > dim and battery.position > volts,
            "tachometer, voltmeter and backlight recover on the same beat")
        spec.batteryTerminalVoltageV, g_time = 8.5, g_time + 145
        frame()
        assert(lampsDial.ticks.renderRed < dim, "weak supply produces a deeper dip")
        do
            local electrical, consumers = ADS_Electrical, spec.electricalConsumers
            ADS_Electrical = {getCrankRpm = function(v) assert(v == 8.4) return 130 end}
            spec.electricalConsumers = {STARTER = {voltageV = 8.4, isProspective = true}}
            spec.starterVoice.phase, spec.starterVoice.loopPitch = 0, -0.65
            g_time = g_time + 16
            frame()
            assert(hud.starterHud.rpm == 130, "shaft speed takes precedence over sample tuning")
            ADS_Electrical, spec.electricalConsumers = electrical, consumers
        end
        spec.starterVoice, vehicle.spec_lights.lightsTypesMask = nil, 2
        g_time = g_time + 35
        frame()
        assert(lampsDial.ticks.renderRed == 1 and lamp.renderRed < lamp.r,
            "signal bits alone cannot light the scale, warning lamps still pulse")
        local phase = hud.starterHud.phase
        frame()
        assert(hud.starterHud.phase == phase, "two HUD passes cannot advance the fallback beat")
        g_time = g_time + 35
        frame()
        assert(hud.starterHud.phase > phase)
        motorState, g_time = 2, g_time + 50
        frame()
        assert(not lampsDial.starterRpm and hud.starterHud.lamp < 1)
        g_time = g_time + ADS_Config.HUD.STARTER_HUD.RECOVERY_MS
        frame()
        assert(not hud.starterHud and lamp.renderRed == lamp.r, "failed start releases the lamp tint")
        motorState, g_time = 3, g_time + 50
        frame()
        assert(hud.starterHud and lampsDial.starterRpm)
        spec.instrumentsOff = true
        frame()
        assert(not hud.starterHud and not lampsDial.starterRpm, "power cutoff overrides the visual ripple")
        spec.instrumentsOff, g_time = false, g_time + 50
        frame()
        motorState, spec.isCranking = 4, true
        frame()
        assert(not lampsDial.starterRpm, "engine catch overrides a stale crank snapshot")
        spec.isCranking, spec.batteryTerminalVoltageV, vehicle.spec_lights, g_time = nil, nil, lights, clock
        frame()
        assert(not hud.starterHud, "resetting the clock discards the old attempt")
    end
    do
        local clock, missionTime, savedRpm = g_time, g_currentMission.time, rpm
        local motorized = vehicle.spec_motorized
        local function advance(ms)
            g_time, g_currentMission.time = g_time + ms, g_currentMission.time + ms
            frame()
        end
        motorized.motor.getMinRpm = function() return 800 end
        rpm, g_currentMission.time = 0, 10000
        for _, times in ipairs({{1000, 300}, {3500, 1050}, {4700, 1200}}) do
            motorState, spec.isCranking = 2, true
            advance(1800)
            assert(lampsDial.starterRpm, "ADS cranking is not limited by the native window")
            motorState = 3
            motorized.motorStartDuration, motorized.motorStartTime = times[1], g_currentMission.time + times[1]
            frame()
            advance(times[2] - 1)
            assert(lampsDial.starterRpm and hud.starterHud.volts)
            advance(1)
            assert(not lampsDial.starterRpm and not hud.starterHud.volts and lampsDial.runningUp)
            advance(300)
            assert(not hud.starterHud and lampsDial.position > 0.20 and lampsDial.position < 800 / 3000,
                "during STARTING the needle approaches idle without further ripple")
            assert(spec.isCranking and rpm == 0 and motorState == 3)
            motorState, spec.isCranking = 4, nil
            advance(500)
            assert(not lampsDial.runningUp and lampsDial.position < 0.03, "ON restores live RPM")
        end
        -- A replica with a release deadline must not estimate the catch
        -- again from the native duration or a slightly late sample.
        local server, release = vehicle.isServer, spec.starterReleaseMs
        vehicle.isServer, spec.starterReleaseMs = false, g_currentMission.time + 730
        motorState, spec.isCranking = 3, true
        motorized.motorStartDuration, motorized.motorStartTime = 6000, g_currentMission.time + 6000
        frame()
        advance(729)
        assert(lampsDial.starterRpm)
        advance(1)
        assert(lampsDial.runningUp and not lampsDial.starterRpm, "replica uses the shared starter release")
        vehicle.isServer, spec.starterReleaseMs = server, release
        motorState, spec.isCranking = 4, nil
        advance(500)
        -- A slowed cold roll outlasts the normal 30% window and is already
        -- underway when native STARTING begins. Its clock belongs to the clip.
        motorState = 3
        motorized.motorStartDuration, motorized.motorStartTime = 3000, g_currentMission.time + 3000
        local smoke = spec.exhaustSmoke
        spec.exhaustSmoke = {coldCatch = {elapsedMs = 491, speed = 0.8}}
        frame()
        advance(1249)
        assert(lampsDial.starterRpm)
        advance(1)
        assert(lampsDial.runningUp and not lampsDial.starterRpm)
        spec.exhaustSmoke = smoke
        advance(400)
        assert(not hud.starterHud and lampsDial.runningUp, "ending the catch sample cannot retrigger the starter")
        motorState = 2
        frame()
        motorState, motorized.motorStartTime = 3, g_currentMission.time + 1000
        frame()
        assert(lampsDial.runningUp and not lampsDial.starterRpm, "entering mid-start respects mission time")
        motorized.motorStartDuration, motorized.motorStartTime, motorized.motor.getMinRpm = nil, nil, nil
        motorState, g_time, g_currentMission.time, rpm = 4, clock, missionTime, savedRpm
        frame()
    end
    spec.year = 1979
    frame()
    assert(wasRendered(lampsDial.needle) and lampsDial.backing.face.a == vintageAlpha)
    assert(wasRendered(lampsDial.printedLines.factor[1]))
    spec.year = 1980
    frame()
    local four = hud.speedMeterSkins.four.dial
    assert(not wasRendered(lampsDial.printedLines.factor[1]), "Four must not reuse Lamps sprites")
    checkPrintedDial(four, "fourDigits.dds")
    assert(#hud.analogGauges == 4 and wasRendered(four.needle) and not wasRendered(lampsDial.needle))
    assert(four.backing.face.a == vintageAlpha and not wasRendered(speedBg))
    for _, key in ipairs({"ticks", "needle", "glass", "gear", "rule", "liquid", "float"}) do
        local a, b = lampsDial[key], four[key]
        assert(wasRendered(b) and b.name:match("fourSpeedMeter%.dds$"), key)
        assert(a.x == b.x and a.y == b.y and a.width == b.width and a.height == b.height, key)
    end
    spec.year, manual = 1984, true
    frame()
    assert(#hud.analogGauges == 3 and wasRendered(four.needle), "manual gearbox keeps the same 1980 dial")
    assert(wasRendered(four.printedLines.factor[1]) and wasRendered(four.printedLines.rpm[1]))
    assert(four.hours.frame.x == dial.hours.frame.x and four.hours.frame.y == dial.hours.frame.y)
    assert(four.cruise.frame.x == dial.cruise.frame.x and four.cruise.frame.y == dial.cruise.frame.y)
    ADS_Config.HUD.CUSTOM_SPEED_METER, custom = false, false
    frame()
    assert(wasRendered(speedBg) and not wasRendered(four.needle))
    ADS_Config.HUD.CUSTOM_SPEED_METER, spec.year, manual, custom = true, 1985, false, true
    frame()
    local bars = hud.speedMeterSkins.bars.dial
    assert(not wasRendered(four.printedLines.factor[1]), "Bars must not reuse Four sprites")
    checkPrintedDial(bars, "barsDigits.dds")
    assert(#hud.analogGauges == 4 and wasRendered(hud.analogGauges[1].bar))
    assert(wasRendered(bars.needle) and not wasRendered(four.needle) and not wasRendered(speedBg))
    assert(bars.backing.face.a == vintageAlpha and bars.float == nil)
    for _, key in ipairs({"ticks", "needle", "glass", "gear", "rule"}) do
        local a, b = four[key], bars[key]
        assert(wasRendered(b) and b.name:match("barsSpeedMeter%.dds$"), key)
        assert(a.x == b.x and a.y == b.y and a.width == b.width and a.height == b.height, key)
    end
    for _, key in ipairs({"hours", "cruise"}) do
        local a, b = four[key].frame, bars[key].frame
        assert(a.x == b.x and a.y == b.y and a.width == b.width and a.height == b.height, key)
    end
    for _, sample in ipairs({{0.5, 5}, {0.01, 1}, {0.1, 1}, {0.11, 1}, {0.61, 6}, {1, 10}, {0, 0}}) do
        fuelFraction = sample[1]
        local lit = sample[2]
        frame()
        assert(wasRendered(bars.glass) and wasRendered(bars.liquid) == (lit > 0))
        if lit > 0 then
            assert(bars.liquid.uvs == bars.fuelUVs[lit] and bars.liquid.uvs[4] == 32 * lit)
            assert(math.abs(bars.liquid.height * 1080 - 11.8 * lit) < 1e-6)
            assert((bars.liquid.color[2] < 0.2) == (fuelFraction <= 0.1), "reserve uses the actual fuel level")
        end
    end
    spec.instrumentsOff = true
    frame()
    assert(not wasRendered(bars.liquid) and wasRendered(bars.needle) and wasRendered(bars.hours.frame))
    spec.instrumentsOff = false
    spec.year, manual = 1989, true
    frame()
    assert(#hud.analogGauges == 3 and wasRendered(bars.needle))
    assert(wasRendered(bars.printedLines.factor[1]) and wasRendered(bars.printedLines.rpm[1]))
    spec.year, manual, fuelFraction = 1990, false, 0.6
    local oldLights, oldPower, oldVoltage = vehicle.spec_lights, spec.instrumentsOff, spec.systemVoltageV
    vehicle.getServiceInterval = function() return 50 end
    spec.instrumentsOff, spec.systemVoltageV = false, 14
    frame()
    local lcdDial = hud.speedMeterSkins.lcd.dial
    assert(not wasRendered(bars.printedLines.factor[1]), "LCD must not reuse Bars sprites")
    checkPrintedDial(lcdDial, "lcdDigits.dds", "inverseReadings.dds")
    assert(wasRendered(lcdDial.needle) and not wasRendered(bars.needle) and not wasRendered(speedBg))
    assert(lcdDial.backing.face.a == vintageAlpha and lcdDial.lit == 6)
    assert(wasRendered(lcdDial.liquid) and lcdDial.glass.uvs == lcdDial.dayGlass)
    do
        local saved = spec.fuelReadings
        spec.fuelReadings = {redDiesel = true}
        frame()
        assert(wasRendered(lcdDial.redSegments) and not wasRendered(lcdDial.liquid))
        assert(lcdDial.redSegments.uvs == lcdDial.fuelUVs[6] and lcdDial.redSegments.color[2] < 0.05)
        lcdDial.defWidth = 26 / 1920
        ADS_SpeedMeter.drawDefGauge(meter, lcdDial, 0.4)
        lcdDial.defWidth = nil
        assert(wasRendered(lcdDial.liquid) and lcdDial.liquid.color[2] == 1)
        spec.fuelReadings = saved
        frame()
        assert(wasRendered(lcdDial.liquid) and not wasRendered(lcdDial.redSegments) and lcdDial.lit == 6)
    end
    assert(lcdDial.hours.value == 123456 and lcdDial.hours.count == 6)
    assert(wasRendered(lcdDial.hours.dot) and wasRendered(lcdDial.hours.hours))
    assert(lcdDial.cruise.value == 32 and not lcdDial.cruise.dot)
    for _, key in ipairs({"hours", "cruise"}) do
        local a, b = bars[key].frame, lcdDial[key].frame
        assert(a.x == b.x and a.y == b.y and a.width == b.width and a.height == b.height, key)
        assert(wasRendered(b) and b.uvs == b.dayUVs)
    end
    frameIndex, needleIndex = nil, nil
    for i, item in ipairs(draws) do
        if item == hud.serviceLcd.frame then
            assert(not frameIndex, "the LCD service register must be drawn exactly once")
            frameIndex = i
        elseif item == lcdDial.needle then
            needleIndex = i
        end
    end
    assert(frameIndex and needleIndex and frameIndex < needleIndex and not wasRendered(hud.serviceDrums.frame))
    local savedSpeed = vehicle.getLastSpeed
    vehicle.getLastSpeed = function() return 29 end -- 18 mph
    vehicle.spec_lights = {lightsTypesMask = 64, maxLightStateMask = 15}
    frame()
    assert(not lcdDial.backlit and not lcdDial.hours.backlit)
    local lcdLines = lcdDial.printedLines
    assert(lcdLines.speed.text == "18" and lcdLines.speed[1].uvs[3] == 7 and lcdLines.speed[2].uvs == lcdDial.hours.digitUVs[8])
    assert(lcdLines[1][1].g == lcdDial.backing.ink[2] and lcdLines.speed[1].g == 1)
    vehicle.spec_lights.lightsTypesMask = 65
    frame()
    assert(lcdDial.backlit and lcdDial.hours.backlit and lcdDial.cruise.backlit and hud.serviceLcd.backlit)
    assert(lcdLines[1][1].g == 0.79 and lcdLines.speed[1].g == 1, "amber scale keeps the white speed readout")
    assert(lcdDial.glass.uvs == lcdDial.nightGlass and lcdDial.hours.frame.uvs == lcdDial.hours.frame.nightUVs)
    spec.systemVoltageV = 0
    frame()
    assert(not lcdDial.backlit and not wasRendered(lcdDial.liquid) and wasRendered(lcdDial.glass))
    assert(not wasRendered(lcdLines.speed[1]) and wasRendered(lcdLines.factor[1]), "power loss leaves only the printed scale")
    assert(wasRendered(lcdDial.hours.frame) and not wasRendered(lcdDial.hours.digits[1]))
    assert(lcdDial.position == 0 and not wasRendered(meter.workingHours) and not wasRendered(meter.cruiseControl))
    assert(not wasRendered(hud.serviceLcd.track) and not wasRendered(lcdDial.cruise.digits[1]))
    spec.year, spec.systemVoltageV, manual = 1994, 14, true
    vehicle.spec_lights = oldLights
    frame()
    assert(#hud.analogGauges == 3 and wasRendered(lcdDial.hours.digits[1]) and wasRendered(lcdDial.needle))
    assert(wasRendered(lcdLines.speed[1]) and wasRendered(lcdLines.rpm[1]), "1994 speed returns with power")
    vehicle.getLastSpeed = savedSpeed
    ADS_Config.HUD.CUSTOM_SPEED_METER, custom = false, false
    frame()
    assert(wasRendered(speedBg) and not wasRendered(lcdDial.needle))
    ADS_Config.HUD.CUSTOM_SPEED_METER, spec.year, manual, custom = true, 1995, false, true
    -- The consumption screen reopens the native 21 px repair slot.
    fuelX = 189
    meter.speedBgScale:setDimension(72/1920, speedBg.height)
    meter.speedBgRight:setPosition(cx+187/1920, speedBg.y)
    frame()
    local numericDial = hud.speedMeterSkins.numeric.dial
    assert(not wasRendered(lcdLines.factor[1]), "Numeric must not reuse LCD sprites")
    checkPrintedDial(numericDial, "numericDigits.dds", "inverseReadings.dds")
    vehicle.getLastSpeed = function() return 29 end
    frame()
    assert(numericDial.printedLines[1][1].g == numericDial.backing.ink[2] and numericDial.printedLines.speed[1].g == 1)
    assert(#hud.analogGauges == 5 and wasRendered(numericDial.needle) and not wasRendered(lcdDial.needle))
    assert(numericDial.needle.name:match("numericSpeedMeter%.dds$") and not wasRendered(speedBg))
    assert(numericDial.backing.strip.width == meter.speedBgScale.width and numericDial.backing.face.a == vintageAlpha)
    assert(numericDial.glass.x == cx + fuelX/1920 - 9/1920 and numericDial.glass.uvs == numericDial.dayGlass)
    assert(numericDial.lit == 6 and wasRendered(numericDial.liquid))
    for _, gauge in ipairs(hud.analogGauges) do
        assert(gauge.icon.name:match("numericSymbols%.dds$") and wasRendered(gauge.icon), gauge.id)
    end
    do
        local oil, symbols = hud.numericInstruments.oil, numericDial.lcdSymbols
        assert(oil.icon.width == hud:scalePixelToScreenWidth(22.9))
        assert(math.abs(oil.icon.x + oil.icon.width / 2 - oil.lcdBar.x - oil.lcdBar.width / 2) < 1e-8)
        assert(wasRendered(symbols.cruise) and symbols.cruise.color[2] == 0.42)
        assert(wasRendered(symbols.hourglass) and symbols.hourglass.color[2] == numericDial.backing.trim[2])
    end
    for _, key in ipairs({"hours", "cruise"}) do
        local a, b = lcdDial[key].frame, numericDial[key].frame
        assert(a.x == b.x and a.y == b.y and a.width == b.width and a.height == b.height, key)
        assert(wasRendered(b) and b.uvs == b.dayUVs)
    end
    spec.year, manual = 1999, true
    vehicle.spec_lights = {lightsTypesMask = 65, maxLightStateMask = 15}
    frame()
    assert(#hud.analogGauges == 4 and wasRendered(numericDial.needle))
    assert(numericDial.glass.uvs == numericDial.nightGlass and numericDial.hours.backlit
        and numericDial.cruise.backlit and hud.serviceLcd.backlit)
    assert(numericDial.printedLines.factor[1].g == 0.79 and numericDial.printedLines.speed[1].g == 1)
    assert(wasRendered(hud.numericInstruments.coolant.icon) and hud.numericInstruments.coolant.icon.color[2] == 0.09)
    spec.systemVoltageV = 0
    frame()
    assert(not wasRendered(numericDial.printedLines.speed[1]) and wasRendered(numericDial.printedLines.rpm[1]))
    spec.systemVoltageV = 14
    frame()
    assert(wasRendered(numericDial.printedLines.speed[1]))
    vehicle.getLastSpeed = savedSpeed
    g_time = g_time + ADS_Config.HUD.SEGMENT_CHECK_MS -- allow the previous power-up check to finish
    spec.year, manual, vehicle.spec_lights = 2000, false, nil
    frame()
    local amber = hud.speedMeterSkins.amber.dial
    assert(not wasRendered(numericDial.printedLines.factor[1]), "Amber must not reuse Numeric sprites")
    checkPrintedDial(amber, "amberDigits.dds")
    vehicle.getLastSpeed = function() return 29 end -- 18 mph
    frame()
    assert(amber.printedLines.speed[1].uvs[3] == 12 and amber.printedLines.speed[2].uvs[3] == 42)
    assert(amber.printedLines[1][1].g == amber.tint[2] and amber.printedLines.speed[1].g == 1)
    assert(not wasRendered(numericDial.lcdSymbols.hourglass) and not wasRendered(numericDial.lcdSymbols.cruise))
    assert(#hud.analogGauges == 5 and wasRendered(amber.needle) and not wasRendered(numericDial.needle))
    assert(amber.needle.name:match("amberSpeedMeter%.dds$") and not wasRendered(speedBg))
    assert(amber.backing.face.a == vintageAlpha and amber.backing.strip.width == meter.speedBgScale.width)
    assert(amber.glass.x == numericDial.glass.x and amber.glass.uvs == amber.dayGlass and amber.lit == 6)
    assert(amber.hours.count == 6 and amber.cruise.count == 2 and not wasRendered(hud.serviceLcd.frame))
    assert(amber.cruise.path == amber.hours.path and amber.cruise.frame.name:match("registerBezels%.dds$"))
    assert(amber.cruise.frame.uvs[3] == 96 and amber.cruise.frame.uvs[4] == 76)
    for _, gauge in ipairs(hud.analogGauges) do
        assert(gauge.icon.name:match("amberSymbols%.dds$") and wasRendered(gauge.icon), gauge.id)
    end
    do
        local oil = hud.inverseInstruments.oil
        assert(math.abs(oil.icon.width * 1920 - 1.25 * oil.icon.height * 1080) < 1e-6)
        assert(oil.icon.x + oil.icon.width < oil.digits[oil.count].x)
        assert(oil.digits[1].x + oil.digits[1].width < oil.suffix.x)
        local symbols, native = amber.lcdSymbols, meter.cruiseControl
        local oldInfo, oldUVs, oldSlice = vehicle.getCruiseControlDisplayInfo, native.uvs, g_overlayManager.getSliceInfoById
        assert(wasRendered(symbols.cruise) and symbols.cruise.color[2] == 0.42)
        assert(wasRendered(symbols.hourglass) and symbols.hourglass.color[2] == amber.tint[2])
        assert(not wasRendered(native) and not wasRendered(meter.workingHours))
        local stock = {uvs = {}}
        g_overlayManager.getSliceInfoById = function() return stock end
        vehicle.getCruiseControlDisplayInfo = function() return cruiseSpeed, false end
        native.uvs = {}
        frame()
        assert(wasRendered(native) and not wasRendered(symbols.cruise), "retain alternate steering symbols")
        native.uvs = stock.uvs
        native:setColor(nil, nil, nil, 0.65)
        frame()
        assert(wasRendered(symbols.cruise) and symbols.cruise.color[2] == amber.tint[2])
        assert(symbols.cruise.renderAlpha == 0.65)
        native:setColor(nil, nil, nil, 1)
        vehicle.getCruiseControlDisplayInfo, native.uvs, g_overlayManager.getSliceInfoById = oldInfo, oldUVs, oldSlice
        frame()
    end
    for _, key in ipairs({"hours", "cruise"}) do
        local a, b = numericDial[key].frame, amber[key].frame
        assert(a.x == b.x and a.y == b.y and a.width == b.width and a.height == b.height, key)
        assert(wasRendered(b) and b.uvs == b.inverseUVs)
    end
    frameIndex, needleIndex = nil, nil
    for i, item in ipairs(draws) do
        if item == hud.inverseServiceLcd.frame then
            assert(not frameIndex)
            frameIndex = i
        elseif item == amber.needle then
            needleIndex = i
        end
    end
    assert(frameIndex and needleIndex and frameIndex < needleIndex)
    local dayLight, time, fuel = amber.hours.digits[1].color[2], g_time, fuelFraction
    motorState, fuelFraction = 1, 0
    frame()
    assert(not amber.check and not wasRendered(amber.liquid))
    motorState = 2
    frame()
    assert(amber.check and amber.hours.value == 88888 and amber.cruise.value == 888)
    assert(amber.lit == 10 and wasRendered(amber.liquid) and wasRendered(hud.inverseServiceLcd.mark))
    assert(not wasRendered(hud.inverseServiceLcd.track) and hud.inverseServiceLcd.mark.color[2] == dayLight,
        "the self-test lights the SERVICE legend in the same amber as the digits")
    assert(hud.segmentCheckStart == time and hud.inverseServiceLcd.value == 88888)
    g_time, motorState = time + ADS_Config.HUD.SEGMENT_CHECK_MS, 4
    frame()
    assert(not amber.check and not wasRendered(amber.liquid))
    assert(amber.hours.value == 123456 and amber.cruise.value == 32 and hud.inverseServiceLcd.value ~= 88888)
    spec.year, manual, fuelFraction = 2005, true, fuel
    vehicle.spec_lights = {lightsTypesMask = 65, maxLightStateMask = 15}
    frame()
    assert(#hud.analogGauges == 4 and wasRendered(amber.needle) and amber.glass.uvs == amber.nightGlass)
    assert(amber.printedLines.rpm[1].g == amber.tint[2] and amber.printedLines.speed[1].g == 1)
    for _, part in ipairs({amber.hours.digits[1], amber.cruise.digits[1], hud.inverseServiceLcd.digits[1], amber.liquid,
        amber.lcdSymbols.hourglass, hud.inverseInstruments.coolant.icon}) do
        assert(wasRendered(part) and part.color[2] < dayLight and part.color[2] == amber.tint[2])
    end
    spec.systemVoltageV = 0
    frame()
    assert(not wasRendered(amber.hours.digits[1]) and not wasRendered(amber.liquid) and not wasRendered(hud.inverseServiceLcd.track))
    assert(not wasRendered(amber.printedLines.speed[1]) and wasRendered(amber.printedLines.factor[1]))
    vehicle.getLastSpeed = savedSpeed
    g_time = time
    local oldReadings = spec.hydraulicReadings
    spec.year, manual, vehicle.spec_lights = 2006, false, nil
    spec.systemVoltageV, spec.hydraulicReadings = 14, {}
    frame()
    local colorDial = hud.speedMeterSkins.color.dial
    assert(not wasRendered(amber.printedLines.factor[1]), "Color must not reuse Amber sprites")
    assert(not wasRendered(amber.lcdSymbols.cruise) and not wasRendered(amber.lcdSymbols.hourglass))
    for _, gauge in ipairs(hud.analogGauges) do
        assert(gauge.icon.name:match("colorSymbols%.dds$") and wasRendered(gauge.icon), gauge.id)
    end
    assert(wasRendered(colorDial.lcdSymbols.cruise) and colorDial.lcdSymbols.cruise.color[2] == 0.42)
    assert(wasRendered(colorDial.lcdSymbols.hourglass) and colorDial.lcdSymbols.hourglass.color[2] == colorDial.tint[2])
    assert(colorDial.check and colorDial.lit == 10, "restoring supply starts one complete test")
    g_time = g_time + ADS_Config.HUD.SEGMENT_CHECK_MS
    checkPrintedDial(colorDial, "colorDigits.dds")
    vehicle.getLastSpeed = function() return 29 end -- 18 mph
    frame()
    assert(colorDial.printedLines.speed[1].uvs[3] == 24 and colorDial.printedLines.speed[2].uvs[3] == 42)
    assert(colorDial.printedLines[1][1].g == ADS_Hud.getColorLcdTint(false)[2] and colorDial.printedLines.speed[1].g == 1)
    assert(#hud.analogGauges == 6 and wasRendered(colorDial.needle) and not wasRendered(amber.needle))
    assert(colorDial.needle.name:match("colorSpeedMeter%.dds$") and not wasRendered(speedBg))
    assert(colorDial.backing.face.a == vintageAlpha and colorDial.glass.x == amber.glass.x)
    assert(colorDial.lit == 6 and colorDial.liquid.color[2] > colorDial.liquid.color[1])
    for _, key in ipairs({"hours", "cruise"}) do
        local a, b = amber[key].frame, colorDial[key].frame
        assert(a.x == b.x and a.y == b.y and a.width == b.width and a.height == b.height, key)
        assert(wasRendered(b) and b.name == colorDial.needle.name and colorDial[key].path == hud.inverseServiceLcd.path)
        local counter = colorDial[key]
        assert(counter.value == amber[key].value and counter.digits[1].color[2] == hud.analogGauges[1].digits[1].color[2])
        assert(counter.digits[counter.count].x > b.x + 3/1920 and counter.digits[1].x + counter.digits[1].width < b.x + b.width - 3/1920)
    end
    assert(colorDial.hours.frame.uvs ~= colorDial.cruise.frame.uvs)
    local cruiseUVs = colorDial.cruise.frame.uvs
    spec.year, manual, spec.hydraulicReadings = 2010, true, nil
    vehicle.spec_lights = {lightsTypesMask = 65, maxLightStateMask = 15}
    fuelFraction, cruiseSpeed = 0.08, 165 -- 103 mph, with a new digit allocated after dimming.
    frame()
    assert(#hud.analogGauges == 4 and wasRendered(colorDial.needle) and colorDial.backlit)
    assert(colorDial.lit == 1 and colorDial.liquid.color[1] > colorDial.liquid.color[2])
    assert(colorDial.cruise.count == 3 and colorDial.cruise.frame.uvs == cruiseUVs)
    assert(colorDial.cruise.digits[3].color[2] == hud.analogGauges[1].digits[1].color[2])
    assert(colorDial.lcdSymbols.hourglass.color[2] == ADS_Hud.getColorLcdTint(true)[2])
    assert(colorDial.printedLines.rpm[1].g == ADS_Hud.getColorLcdTint(true)[2] and colorDial.printedLines.speed[1].g == 1)
    spec.systemVoltageV = 0
    frame()
    assert(not wasRendered(colorDial.printedLines.speed[1]) and wasRendered(colorDial.printedLines.factor[1]))
    spec.systemVoltageV = 14
    frame()
    assert(wasRendered(colorDial.printedLines.speed[1]))
    vehicle.getLastSpeed = savedSpeed
    spec.hydraulicReadings, fuelFraction, cruiseSpeed = oldReadings, fuel, 52
    ADS_Config.HUD.CUSTOM_SPEED_METER, custom = false, false
    frame()
    assert(wasRendered(speedBg) and not wasRendered(colorDial.needle))
    ADS_Config.HUD.CUSTOM_SPEED_METER = true
    spec.year, manual, custom, vehicle.spec_lights = 2011, false, true, nil
    frame()
    local matrixDial = hud.speedMeterSkins.matrix.dial
    assert(not wasRendered(colorDial.printedLines.factor[1]), "Matrix must not reuse Color sprites")
    checkPrintedDial(matrixDial, "matrixDigits.dds")
    vehicle.getLastSpeed = function() return 29 end -- 18 mph
    frame()
    assert(matrixDial.printedLines.rpm[1].g == ADS_Hud.getColorLcdTint(false)[2] and matrixDial.printedLines.speed[1].g == 1)
    assert(meter.adsDashboardNeedle == matrixDial.needle and not wasRendered(matrixDial.needle))
    assert(not meter.adsAnalogHeaders and wasRendered(matrixDial.liquid) and matrixDial.glass.x == colorDial.glass.x)
    assert(matrixDial.hours.text == "12345.6 h" and matrixDial.cruise.text == "32")
    do
        local symbols, native = hud.matrixSymbols, meter.cruiseControl
        local originalInfo, originalSlice = vehicle.getCruiseControlDisplayInfo, g_overlayManager.getSliceInfoById
        local stock = {uvs = {}}
        g_overlayManager.getSliceInfoById = function(_, id) assert(id == "gui.icon_tempomat"); return stock end
        local oldUVs, oldLights = native.uvs, vehicle.spec_lights
        native.uvs = stock.uvs
        native:setColor(nil, nil, nil, 0.65)
        meter.workingHours:setColor(nil, nil, nil, 0.8)
        for _, night in ipairs({false, true}) do
            vehicle.spec_lights = night and {lightsTypesMask = 65, maxLightStateMask = 15} or nil
            for _, active in ipairs({false, true}) do
                vehicle.getCruiseControlDisplayInfo = function() return cruiseSpeed, active end
                frame()
                local tint = ADS_Hud.getColorLcdTint(night)
                local cruise = active and {1, 0.42, 0.045} or tint
                assert(wasRendered(symbols.cruise) and wasRendered(symbols.hourglass))
                assert(not wasRendered(native) and not wasRendered(meter.workingHours))
                for i = 1, 3 do
                    assert(symbols.hourglass.color[i] == tint[i] and symbols.cruise.color[i] == cruise[i])
                end
                assert(symbols.hourglass.renderAlpha == 0.8 and symbols.cruise.renderAlpha == 0.65)
            end
        end
        native.uvs = {}
        frame()
        assert(wasRendered(native) and not wasRendered(symbols.cruise), "retain a steering mod's alternate cruise slice")
        showCruise = false
        frame()
        assert(not wasRendered(symbols.cruise) and not wasRendered(matrixDial.cruise.frame))
        showCruise, native.uvs, vehicle.spec_lights = true, oldUVs, oldLights
        native:setColor(nil, nil, nil, 1)
        meter.workingHours:setColor(nil, nil, nil, 1)
        vehicle.getCruiseControlDisplayInfo, g_overlayManager.getSliceInfoById = originalInfo, originalSlice
        frame()
    end
    assert(matrixDial.backing.face.a == vintageAlpha and not wasRendered(speedBg))
    for _, key in ipairs({"hours", "cruise"}) do
        local a, b = colorDial[key].frame, matrixDial[key].frame
        assert(a.x == b.x and a.y == b.y and a.width == b.width and a.height == b.height, key)
        assert(b.name:match("matrixSpeedMeter%.dds$") and wasRendered(b))
    end
    local oldGetText = g_i18n.getText
    g_i18n.getText = function(_, key)
        assert(key == "ads_ws_hours_unit")
        return "h"
    end
    hud:drawDashboard()
    g_i18n.getText = oldGetText
    frameIndex, needleIndex = nil, nil
    for i, item in ipairs(draws) do
        if item == hud.serviceHousing then
            assert(not frameIndex)
            frameIndex = i
        elseif item == matrixDial.needle then
            assert(not needleIndex)
            needleIndex = i
        end
    end
    assert(frameIndex and needleIndex and frameIndex < needleIndex and meter.adsDashboardNeedle == nil)
    assert(hud.serviceHousing.styleIndex == ADS_Config.DASHBOARD_INDEX.matrix and not wasRendered(hud.inverseServiceLcd.frame))
    spec.year, cruiseSpeed = 2015, 165
    vehicle.spec_lights = {lightsTypesMask = 65, maxLightStateMask = 15}
    vehicle.getServiceInterval = function() return 0 end
    frame()
    hud:drawDashboard()
    assert(matrixDial.cruise.text == "103" and matrixDial.backlit and not wasRendered(hud.serviceHousing))
    assert(wasRendered(matrixDial.needle) and meter.adsDashboardNeedle == nil)
    assert(matrixDial.printedLines.factor[1].g == ADS_Hud.getColorLcdTint(true)[2] and matrixDial.printedLines.speed[1].g == 1)
    spec.systemVoltageV = 0
    frame()
    hud:drawDashboard()
    assert(not wasRendered(matrixDial.printedLines.speed[1]) and wasRendered(matrixDial.printedLines.rpm[1]))
    spec.systemVoltageV = 14
    frame()
    hud:drawDashboard()
    assert(wasRendered(matrixDial.printedLines.speed[1]))
    vehicle.getLastSpeed = savedSpeed
    ADS_Config.HUD.CUSTOM_SPEED_METER, custom = false, false
    frame()
    assert(wasRendered(speedBg) and not wasRendered(matrixDial.hours.frame) and meter.adsDashboardNeedle == nil)
    ADS_Config.HUD.CUSTOM_SPEED_METER, cruiseSpeed = true, 52
    do
        local oldRpm, oldClock = rpm, g_time
        g_i18n.getText = function(_, key)
            assert(key == "ads_ws_hours_unit")
            return "ч"
        end
        spec.year, manual, custom, vehicle.spec_lights = 2016, false, true, nil
        vehicle.getServiceInterval = function() return 50 end
        do
            local clock, state, voice = g_time, motorState, spec.starterVoice
            vehicle.spec_lights = {lightsTypesMask = 65, maxLightStateMask = 15}
            motorState = 2
            for _, year in ipairs({2011, 2015, 2016, 2020}) do
                spec.year, spec.starterVoice = year, {phase = 0.25, loopPitch = 0}
                g_time = g_time + 600
                frame()
                local mixed = hud.speedMeterSkins[year < 2016 and "matrix" or "framed"].dial
                local low, ticks = mixed.position, mixed.ticks.renderRed
                assert(mixed.starterRpm and hud.starterHud.backlight < 1 and not hud.starterHud.lamp)
                spec.starterVoice.phase, g_time = 0.75, g_time + 73
                frame()
                assert(mixed.position > low and not mixed.starterLight and mixed.ticks.renderRed == ticks,
                    "steady display with a moving needle on " .. year)
            end
            spec.year, vehicle.spec_lights, g_time, motorState, spec.starterVoice = 2016, nil, clock, state, voice
        end
        rpm = 0
        texts = {}
        frame()
        local tft = hud.speedMeterSkins.framed.dial
        assert(not wasRendered(matrixDial.printedLines.factor[1]), "TFT must not reuse Matrix sprites")
        assert(tft.needle.name:match("framedSpeedMeter%.dds$") and not wasRendered(speedBg))
        assert(tft.glass.x == matrixDial.glass.x and tft.backing.face.a == vintageAlpha)
        assert(tft.hours.text == "12345.6" and tft.hours.unit == " ч" and tft.cruise.text == "32")
        for _, key in ipairs({"hours", "cruise"}) do
            local a, b = matrixDial[key].frame, tft[key].frame
            assert(wasRendered(b) and a.x == b.x and a.y == b.y and a.width == b.width and a.height == b.height)
            assert(tft[key].offset >= 3.49 / 1920, "fit long values inside the TFT bezel")
            assert(math.abs(2 * tft[key].offset + tft[key].textWidth - b.width) < 1e-8)
            local line = tft.printedLines[key]
            local first, last = line[1], line[line.count]
            assert(wasRendered(first) and wasRendered(last) and first.name:match("framedDigits%.dds$"))
            assert(line.text == tft[key].text and first.r == tft.tint[1])
            assert(first.height <= tft[key].size and last.x + last.width - first.x <= tft[key].numberWidth + 1e-8)
            assert(math.abs(first.y + first.height * 0.5 - b.y - b.height * 0.5) < 1e-8)
            local units = 0
            for _, item in ipairs(texts) do
                assert(item.text ~= tft[key].text, "TFT counter digits are drawn once")
                if item.text == tft[key].unit then
                    local center = item.y - 0.15 * item.size
                    assert(math.abs(center - b.y - b.height * 0.5) < 1e-8, "center TFT digits and unit independently")
                    units = units + 1
                end
            end
            assert(units == (key == "hours" and 1 or 0))
        end
        assert(not wasRendered(tft.arc[1].overlay) and meter.adsDashboardNeedle == tft.needle)
        hud:drawDashboard()
        assert(wasRendered(tft.needle) and hud.serviceHousing.styleIndex == ADS_Config.DASHBOARD_INDEX.framed)
        assert(meter.adsDashboardNeedle == nil and not wasRendered(matrixDial.needle))
        do
            local readings = hud.framedReadings.printedLines
            assert(wasRendered(readings.coolant[1]) and wasRendered(readings.battery[1]))
            local service = hud.framedServiceDigits.printedLines
            for _, line in ipairs({service.elapsed, service.interval}) do
                assert(wasRendered(line[1]) and line[1].name:match("framedDigits%.dds$"))
                assert(line[line.count].x + line[line.count].width - line[1].x <= line.slotWidth + 1e-8)
                assert(line[1].height <= getTextHeight(line.size, line.text))
            end
            for _, hours in ipairs({1.2, 49.5, 65.3}) do
                hud:drawServiceIntervalReadout(cx, cy, hours, 50.5, 0.4)
                local ink = ADS_Utils.getServiceIntervalColor(hours, 50.5)
                local first = service.elapsed[1]
                assert(first.r == ink[1] and first.g == ink[2] and first.b == ink[3] and first.a == (ink[4] or 1) * 0.4)
                assert(service.interval.text == "50.5" and service.interval[1].a == ADS_Hud.SERVICE_INTERVAL_READOUT.secondaryColor[4])
            end
        end
        checkPrintedDial(tft, "framedDigits.dds")
        vehicle.getLastSpeed = function() return 29 end -- 18 mph
        frame()
        assert(tft.printedLines.speed[1].uvs[3] == 28 and tft.printedLines.speed[2].uvs[4] == 64)
        assert(tft.printedLines[1][1].r == tft.tint[1] and tft.printedLines.speed[1].r == 1)
        local function checkArc(target)
            g_time, rpm = g_time + 5000, target
            frame()
            local remaining = target / 3000 * 240
            local tip
            for i, section in ipairs(tft.arc) do
                local part = section.overlay
                assert(wasRendered(part) == (remaining > 0))
                if remaining > 0 then
                    tip = part
                    assert(math.abs(part.x + part.pivotX - tft.x) < 1e-8)
                    assert(math.abs(part.y + part.pivotY - tft.y) < 1e-8)
                    local fill = math.rad(math.min(remaining, 80))
                    local u, v = part.uvs[7] * 512, (1 - part.uvs[8]) * 512
                    assert(math.abs(u - (i == 3 and 288 or 32) - 214 * math.sin(fill)) < 1e-8)
                    assert(math.abs(v - 400 + 214 * math.cos(fill)) < 1e-8)
                end
                remaining = remaining - 80
            end
            assert(not tip or math.abs(tip.rotation - tft.needle.rotation) < 1e-8, "TFT fill must end along the needle")
        end
        for _, target in ipairs({0, 501, 750, 999, 1000, 1001, 1063, 1500, 1999, 2000, 2001, 2500, 2800, 3000, 1000}) do
            checkArc(target)
        end
        local measured = widthChecks
        frame()
        assert(widthChecks == measured, "stable TFT counters do not measure text again")
        spec.year, cruiseSpeed = 2020, 165
        vehicle.spec_lights = {lightsTypesMask = 65, maxLightStateMask = 15}
        frame()
        assert(tft.backlit and tft.cruise.text == "103" and tft.cruise.offset >= 3.49 / 1920)
        assert(tft.tint[1] < ADS_Hud.DASHBOARD_ARC.digitalWhite[1])
        assert(tft.printedLines.rpm[1].r == tft.tint[1] and tft.printedLines.speed[1].r == 1)
        assert(tft.printedLines.cruise.text == "103" and tft.printedLines.cruise[1].r == tft.tint[1])
        assert(tft.printedLines.hours[1].r == tft.tint[1])
        spec.systemVoltageV = 0
        frame()
        assert(not wasRendered(tft.arc[1].overlay) and not wasRendered(tft.liquid))
        assert(not wasRendered(tft.printedLines.speed[1]) and wasRendered(tft.printedLines.factor[1]))
        assert(not wasRendered(tft.printedLines.hours[1]) and not wasRendered(tft.printedLines.cruise[1]))
        hud:drawDashboard()
        assert(not wasRendered(hud.framedServiceDigits.printedLines.elapsed[1]))
        assert(wasRendered(tft.needle))
        assert(tft.position == 0, "the electronic needle parks when the supply is cut")
        spec.systemVoltageV, rpm, cruiseSpeed = 14, oldRpm, 52
        frame()
        hud:drawDashboard()
        assert(wasRendered(tft.arc[1].overlay) and hud.dashboardStartupProgress ~= nil)
        assert(wasRendered(tft.printedLines.speed[1]))
        g_time = g_time + math.ceil(ADS_Hud.DASHBOARD_ARC.startupSweepDuration) + 1
        frame()
        hud:drawDashboard()
        assert(hud.dashboardStartupProgress == nil)
        vehicle.getLastSpeed = savedSpeed
        g_time = oldClock
        ADS_Config.HUD.CUSTOM_SPEED_METER, custom = false, false
        frame()
        assert(wasRendered(speedBg) and not wasRendered(tft.hours.frame))
        ADS_Config.HUD.CUSTOM_SPEED_METER = true
    end
    local dashboard = spec.dashboardIndex
    do
        local oldRpm, oldTime, oldState = rpm, g_time, motorState
        local tft = hud.speedMeterSkins.framed.dial
        spec.year, manual, custom, vehicle.spec_lights = 2021, false, true, nil
        vehicle.getServiceInterval = function() return 50 end
        meter.workingHours:setDimension(30/1920, 30/1080)
        meter.workingHours:setPosition(cx-45/1920, cy-73/1080)
        meter.cruiseControl:setDimension(30/1920, 30/1080)
        meter.cruiseControl:setPosition(cx-30/1920, cy-100/1080)
        rpm, motorState, g_time = 0, 1, 2000
        frame()
        local digital = hud.speedMeterSkins.modern.dial
        assert(not wasRendered(tft.printedLines.factor[1]), "Digital must not reuse TFT sprites")
        checkPrintedDial(digital, "modernDigits.dds")
        vehicle.getLastSpeed = function() return 169 end -- 105 mph
        frame()
        assert(digital.printedLines.speed.text == "105" and digital.printedLines.speed[1].r == 1)
        assert(digital.printedLines[1][1].r == digital.tint[1] and digital.printedLines.rpm[1].r == digital.tint[1])
        assert(digital.needle == nil and digital.tip.name:match("modernSpeedMeter%.dds$"))
        assert(meter.adsDigitalDial == digital and meter.adsDashboardNeedle == nil and not wasRendered(speedBg))
        assert(digital.backing.face.a == vintageAlpha and digital.glass.x == tft.glass.x)
        assert(digital.hours.text == "12345.6" and digital.cruise.text == "32")
        for _, key in ipairs({"hours", "cruise"}) do
            local line = digital.printedLines[key]
            assert(line.text == digital[key].text and wasRendered(line[1]) and line[1].name:match("modernDigits%.dds$"))
            assert(line[line.count].x + line[line.count].width - line[1].x <= digital[key].numberWidth + 1e-8)
            assert(line[1].height <= digital[key].size and line[1].r == digital.tint[1])
            assert(not digital[key].frame and not wasRendered(tft[key].frame))
            local icon = key == "hours" and meter.workingHours or meter.cruiseControl
            assert(wasRendered(icon))
            assert(icon.width == 30/1920 and icon.height == 30/1080)
            assert(icon.x == cx - (key == "hours" and 45 or 30)/1920)
            assert(icon.y == cy - (key == "hours" and 73 or 100)/1080)
        end
        assert(wasRendered(digital.rim) and not digital.rule)
        assert(digital.rim.name == hud.speedMeterDepth.name and digital.rim.x == cx)
        assert(digital.rim.y == hud.speedMeterDepth.y and digital.rim.height == hud.speedMeterDepth.height)
        assert(digital.rim.uvs[1] == 188 and digital.rim.uvs[3] == -128, "mirror only the circular relief")
        hud:drawDashboard()
        assert(meter.adsDigitalDial == nil and not wasRendered(digital.tip))
        assert(not wasRendered(hud.serviceHousing) and not digital.service)
        do
            local readings = hud.modernReadings.printedLines
            assert(wasRendered(readings.coolant[1]) and wasRendered(readings.battery[1]))
            local service = hud.modernServiceDigits.printedLines
            assert(wasRendered(service.elapsed[1]) and wasRendered(service.interval[1]))
            local secondary = ADS_Hud.SERVICE_INTERVAL_READOUT.secondaryColor
            for _, value in ipairs({1.2, 49.5, 65.3}) do
                hud:drawServiceIntervalReadout(cx, cy, value, 50.5, 0.4)
                local color = ADS_Utils.getServiceIntervalColor(value, 50.5)
                local first = service.elapsed[1]
                assert(first.r == color[1] and first.g == color[2] and first.b == color[3])
                assert(first.a == (color[4] or 1) * 0.4 and service.interval[1].a == secondary[4])
                assert(service.interval.text == "50.5" and service.elapsed.text == tostring(value))
                assert(first.y == service.interval[1].y and first.x >= cx - hud.serviceIntervalReadoutGeometry.width / 2 - 1e-8)
            end
            local measured = widthChecks
            hud:drawServiceIntervalReadout(cx, cy, 65.3, 50.5, 1)
            assert(widthChecks == measured and service.elapsed[1].a > 0.4, "opacity changes reuse fitted service digits")
        end
        local status = hud.modernStatus
        assert(wasRendered(status.border) and not wasRendered(hud.dashboardStatusPanel))
        do
            local border = status.border
            assert(math.abs(border.width * 1920 - 92) < 1e-6 and math.abs(border.height * 1080 - 23) < 1e-6)
            local icon = hud.indicators.warning.icon
            local general
            for _, text in ipairs(texts) do
                if text.text == "GENERAL" then general = text end
            end
            assert(general and math.abs(general.size * 1080 - 12) < 1e-6)
            assert(math.abs((general.y - icon.y - icon.height * 0.5) * 1080 - 1) < 1e-6,
                "optical alignment raises native capitals one HUD pixel")
        end
        do
            local getHours = vehicle.getOperatingTime
            local previous
            for _, hours in ipairs({0.1, 123.4, 1234.5, 12345.6}) do
                vehicle.getOperatingTime = function() return hours * 3600000 end
                frame()
                local left = digital.hoursLeft
                assert(not previous or left <= previous, "longer readings move the icon left")
                assert(left - 22/1920 >= -39.001/1920 and left + digital.hours.textWidth <= 39/1920)
                assert(math.abs(left + digital.hours.textWidth / 2 - 10/1920) < 1e-8)
                local line = separatorDraws[#separatorDraws]
                assert(math.abs(line.x + line.width / 2 - cx) < 1e-8 and line.width <= 78/1920)
                assert(math.abs(line.y - (cy - 72/1080)) < 1e-8)
                previous = left
            end
            vehicle.getOperatingTime = getHours
        end
        do
            local format, language = g_i18n.formatNumber, g_i18n.languageShort
            for _, separator in ipairs({" ", "\194\160", "\226\128\175", "’"}) do
                g_i18n.languageShort = separator
                g_i18n.formatNumber = function() return "12" .. separator .. "345,6" end
                frame()
                local line = digital.printedLines.hours
                assert(line.count == 8 and line.text == digital.hours.text and wasRendered(line[8]))
                assert(line[7].uvs[1] == 34 and line[8].x + line[8].width <= cx + digital.hoursLeft + digital.hours.numberWidth + 1e-8)
            end
            g_i18n.formatNumber, g_i18n.languageShort = format, language
            frame()
        end
        do
            local config = ADS_Config.HUD
            local left = config.BACKGROUND_OPACITY_BOOST
            local panel = hud.speedMeterExtensionPanel
            local oldFill = drawFilledRect
            local fills
            drawFilledRect = function(x, y, w, h, r, g, b, a)
                if x == status.left and y == status.bottom then
                    assert(math.abs(x + w - status.right) < 1e-8 and math.abs(y + h - status.top) < 1e-8)
                    fills = fills + 1
                end
            end
            local base = panel.a
            speedBg:setColor(nil, nil, nil, 1) -- native transparency is baked into the texture
            for percent = 60, 100, 5 do
                local speedAlpha = percent / 100
                local boost = ADS_Config.getHudOpacityBoost(speedAlpha)
                config.BACKGROUND_OPACITY_BOOST = boost
                local x, y, width, height
                for _, enabled in ipairs({true, false}) do
                    config.CUSTOM_SPEED_METER, custom = enabled, enabled
                    fills = 0
                    frame()
                    hud:drawDashboard()
                    meter.speedTextSize = 52/1080
                    assert(wasRendered(speedBg) == not enabled and wasRendered(digital.rim) == enabled)
                    assert(wasRendered(panel) and wasRendered(status.border) and not wasRendered(hud.dashboardStatusPanel))
                    assert(not wasRendered(hud.serviceHousing) and not digital.cells)
                    local border = status.border
                    if enabled then
                        x, y, width, height = border.x, border.y, border.width, border.height
                        assert(math.abs(digital.backing.face.a - speedAlpha) < 1e-8)
                    else
                        assert(x == border.x and y == border.y and width == border.width and height == border.height)
                        assert(stockAlpha == 1, "stock background callbacks see the original opacity")
                    end
                    assert(math.abs(panel.renderAlpha - ADS_Hud.getBoostedAlpha(base, boost)) < 1e-8)
                    assert(fills == 0, "the status window shares the existing backing")
                    assert(math.abs(panel.renderAlpha - speedAlpha) < 1e-8)
                end
            end
            config.CUSTOM_SPEED_METER, custom = true, true
            speedBg:setColor(nil, nil, nil, savedAlpha)
            drawFilledRect = oldFill
            config.BACKGROUND_OPACITY_BOOST = left
        end
        local savedFraction = fuelFraction
        fuelFraction, showCruise = 0.375, false
        frame()
        assert(not wasRendered(meter.cruiseControl) and digital.setpoint == nil and digital.showHours)
        local assist = separatorDraws[#separatorDraws]
        assert(assist.x > cx + 86/1920 and assist.width > 72/1920, "wide steering divider clears the rim")
        assert(assist.x + assist.width < meter:getPosition())
        assert(math.abs(assist.y - (speedBg.y + meter.aiSeperatorOffsetY)) < 1e-8)
        assert(separatorDraws[#separatorDraws - 1].x < cx - 100/1920, "no centre divider without cruise")
        assert(math.abs(digital.liquid.height * 1080 - 118 * fuelFraction) < 1e-6, "continuous fuel level")
        fuelFraction, showCruise = savedFraction, true
        local function digitalFrame(time)
            g_time = time
            frame()
            hud:drawDashboard()
            assert(not wasRendered(tft.needle) and meter.adsDigitalDial == nil and meter.adsDashboardNeedle == nil)
        end
        motorState = 1
        digitalFrame(2000)
        motorState = 2
        local duration = ADS_Hud.DASHBOARD_ARC.startupSweepDuration
        digitalFrame(2100)
        assert(wasRendered(digital.tip) and digital.position == 0 and not wasRendered(digital.arc[1].overlay))
        digitalFrame(2100 + duration / 2)
        assert(hud.dashboardStartupProgress > 0 and digital.position == 0, "ignition tests the lamps only")
        local oldCranking = spec.isCranking
        spec.isCranking = true
        digitalFrame(3400)
        digitalFrame(4400)
        assert(digital.position == 0 and not digital.sweepStart, "no movement during an unsuccessful attempt")
        assert(not digital.starterRpm and not digital.starterLight and not hud.starterHud.lamp,
            "the digital dial and on-screen indicators ignore compression pulses")
        spec.isCranking, motorState = false, 1
        digitalFrame(4500)
        spec.isCranking, motorState = true, 2
        local savedPanel = spec.dashboardIndex
        spec.dashboardIndex = ADS_Config.DASHBOARD_INDEX.lamps
        digitalFrame(4600)
        assert(hud.starterHud.lamp < 1 and not digital.starterLight and digital.position == 0,
            "older lamps may pulse independently of the digital tachometer")
        spec.dashboardIndex = savedPanel
        digitalFrame(4600 + duration / 2)
        assert(digital.position == 0 and not wasRendered(digital.arc[1].overlay))
        digitalFrame(19600)
        assert(hud.dashboardStartupProgress == nil and digital.position == 0, "15 second cold crank")
        spec.isCranking, motorState, rpm = false, 3, 800
        digitalFrame(19700)
        assert(not digital.sweepStart and digital.position == 0, "ignore native RPM until ON")
        spec.isCranking, motorState, rpm = oldCranking, 4, 2400
        digitalFrame(20000)
        assert(digital.position == 0 and digital.sweepStart == 20000)
        digitalFrame(20300)
        digitalFrame(20400)
        assert(digital.position > 0 and digital.position < 0.8)
        assert(wasRendered(digital.trail) and digital.trail.uvs == digital.rising)
        assert(digital.tip.rotation == digital.trail.rotation)
        for _, light in ipairs({digital.tip, digital.trail}) do
            assert(light.width < digital.width / 2 and light.height < digital.height / 4)
            assert(math.abs(light.x + light.pivotX - cx) < 1e-8 and math.abs(light.y + light.pivotY - cy) < 1e-8)
        end
        digitalFrame(20000 + duration / 2)
        assert(math.abs(digital.position - 1) < 1e-8 and wasRendered(digital.arc[3].overlay))
        digitalFrame(20000 + duration)
        assert(math.abs(digital.position - 0.8) < 1e-8, "one full sweep returns to live RPM")
        digitalFrame(23000)
        assert(not wasRendered(digital.trail) and wasRendered(digital.tip))
        rpm = 300
        digitalFrame(23100)
        assert(wasRendered(digital.trail) and digital.trail.uvs == digital.falling)
        digitalFrame(26100)
        assert(not wasRendered(digital.trail) and math.abs(digital.position - 0.1) < 0.00001)
        spec.systemVoltageV = 0
        digitalFrame(26200)
        assert(not wasRendered(digital.tip) and not wasRendered(digital.arc[1].overlay) and not wasRendered(digital.liquid))
        assert(not wasRendered(digital.printedLines.speed[1]) and not wasRendered(digital.printedLines.factor[1]))
        assert(not wasRendered(digital.printedLines.hours[1]) and not wasRendered(digital.printedLines.cruise[1]))
        assert(not wasRendered(hud.modernServiceDigits.printedLines.elapsed[1]))
        spec.systemVoltageV, vehicle.spec_lights = 14, {lightsTypesMask = 65, maxLightStateMask = 15}
        digitalFrame(26300)
        assert(digital.backlit and math.abs(digital.position - 0.1) < 1e-8 and hud.dashboardStartupProgress == 0)
        assert(wasRendered(digital.printedLines.speed[1]) and digital.printedLines.speed[1].r == 1)
        assert(digital.printedLines.factor[1].r == digital.tint[1] and digital.printedLines[1][1].r == digital.tint[1])
        assert(digital.printedLines.hours[1].r == digital.tint[1] and digital.printedLines.cruise[1].r == digital.tint[1])
        digitalFrame(26300 + duration / 2)
        assert(not digital.sweepStart and digital.position < 0.2, "power recovery alone does not start the motor")
        digitalFrame(29300)
        assert(hud.dashboardStartupProgress == nil and wasRendered(digital.tip))
        motorState, rpm = 1, 0
        digitalFrame(29310)
        motorState, rpm = 4, 300
        digitalFrame(29320)
        assert(digital.sweepStart == 29320, "a quick successful start can skip the ignition frame")
        digitalFrame(29320 + duration / 2)
        assert(digital.position == 1)
        digitalFrame(29320 + duration + 1)
        assert(not digital.sweepStart)
        spec.year, spec.isYearKnown = 1960, false
        digitalFrame(32400)
        assert(wasRendered(digital.tip), "unknown year follows the modern dashboard")
        for _, name in ipairs({"johnDeere", "fendt", "claas", "caseIH", "newHolland", "masseyFerguson", "valtra", "deutzFahr", "kubota", "jcb"}) do
            local prior = spec.speedMeterIndex
            spec.speedMeterIndex = ADS_Config.DASHBOARD_INDEX[name]
            local mph = 22
            vehicle.getLastSpeed = function() return mph / 0.621371 end
            digitalFrame(32400)
            local face = hud.speedMeterSkins[name].dial
            local speed = face.printedLines.speed
            assert(speed.text == ((face.sevenSegment or face.kubota or face.jcb) and " 22" or "22"))
            local width = speed[1].width
            checkSpeedCells(face, name)
            checkRpmCells(face, name)
            mph = 2
            digitalFrame(32400)
            assert(math.abs(speed[1].width - width) < 1e-8)
            mph = 122
            local beforeUnits = #texts
            digitalFrame(32400)
            assert(speed[3].x + speed[3].width - speed[1].x <= (face.deutzFahr and 90 or face.newHolland and 68 or (face.sevenSegment or face.kubota) and 72 or 84) * face.width / 232 + 1e-8)
            if face.deutzFahr or face.kubota or face.jcb then
                local rpmDigit = face.printedLines.engineRpm[1]
                assert(wasRendered(face.tip) and wasRendered(rpmDigit))
                if face.kubota then
                    assert(rpmDigit.r < 0.3 and speed[3].r == face.ticks.r, "match the LCD backlight")
                elseif face.jcb then
                    assert(rpmDigit.r > rpmDigit.g and rpmDigit.g > rpmDigit.b)
                else
                    assert(rpmDigit.g > rpmDigit.r)
                end
                local unit
                for i = beforeUnits + 1, #texts do
                    local item = texts[i]
                    if item.text == "mph" and item.size > 0 and math.abs(item.y - face.y) < face.height * 0.06 then
                        unit = item
                    end
                end
                assert(unit, name .. " speed unit missing")
                local inset = unit.alignment == RenderText.ALIGN_CENTER and getTextWidth(unit.size, unit.text) / 2 or 0
                assert(speed.right < unit.x - inset, name .. " speed overlaps the unit at 122 mph")
                if face.kubota then
                    local lights = vehicle.spec_lights.lightsTypesMask
                    vehicle.spec_lights.lightsTypesMask = 0
                    digitalFrame(32400)
                    assert(not face.backlit and speed[3].r == face.ticks.r and speed[3].r == 1)
                    vehicle.spec_lights.lightsTypesMask = lights
                    digitalFrame(32400)
                    assert(face.backlit and speed[3].r == face.ticks.r and speed[3].r < 1)
                end
            end
            if face.valtra or face.jcb then
                -- The joins fall between whole cells. Full throttle must leave
                -- the final amber and red cells visible under the pointer.
                local savedTarget = face.target
                local count, limit = face.jcb and 48 or 80, face.jcb and 40 or 67
                local pitch = 240 / count
                for cells = 0, count do
                    draws, face.time, face.target = {}, nil, cells / count
                    ADS_SpeedMeter.drawDigitalArc(face)
                    local total = 0
                    for _, part in ipairs(face.arc) do
                        if wasRendered(part.overlay) then
                            assert(math.abs(part.current % pitch) < 1e-6 or math.abs(part.current % pitch - pitch) < 1e-6)
                            total = total + part.current
                        end
                    end
                    assert(math.abs(total - pitch * math.min(cells, limit)) < 1e-6 and wasRendered(face.tip))
                end
                face.target, face.time = savedTarget, nil
            end
            if face.sevenSegment or face.deutzFahr or face.kubota or face.jcb then
                local selected, manualGear = "D", false
                local test = {adsVintageDial = face, vehicle = {}, gearTextSize = 12/1080, gearBg = meter.gearBg,
                    gearTexts = {}, gearTextOffsetY = {9/1080, 37/1080, 65/1080}, gearGroupTextOffsetY = 102/1080}
                function test.vehicle:getGearInfoToDisplay()
                    return selected, manualGear and "III" or "", true, not manualGear, "2H", "4H"
                end
                function test:nativeGears()
                    local current, _, _, auto, prev, following = self.vehicle:getGearInfoToDisplay()
                    if not current then return end
                    self.gearTexts = auto and {"R", "N", "D"} or {prev, current, following}
                end
                for _, value in ipairs({"D", "N", "R", "3H", false}) do
                    selected, manualGear = value or nil, value == "3H"
                    draws = {}
                    SpeedMeterDisplay.drawGearText(test, cx, cy)
                    assert(wasRendered(face.gear) == (selected ~= nil), "stale gear selection")
                    if selected then
                        local row = selected == "D" and 3 or selected == "R" and 1 or 2
                        local label = face.gearLabels.printedLines[row]
                        assert(label.text == selected and wasRendered(label[1]))
                        assert(math.abs(label[1].y + label[1].height / 2 - face.gear.y - face.gear.height / 2) < 1e-8)
                        if manualGear then assert(face.gearLabels.printedLines[4].text == "III") end
                    end
                end
            end
            spec.speedMeterIndex = prior
        end
        vehicle.getLastSpeed = savedSpeed
        spec.isYearKnown, spec.dashboardIndex = true, ADS_Config.DASHBOARD_INDEX.modern
        frame()
        assert(meter.adsDashboardNeedle == chrome.needle, "automatic dial follows 1960 despite modern dashboard")
        hud:drawDashboard()
        assert(wasRendered(chrome.needle) and not wasRendered(digital.tip))
        electric, custom = true, false
        frame()
        assert(wasRendered(speedBg) and meter.adsDigitalDial == nil)
        electric, ADS_Config.HUD.CUSTOM_SPEED_METER = false, false
        frame()
        assert(wasRendered(speedBg) and not wasRendered(digital.rim))
        ADS_Config.HUD.CUSTOM_SPEED_METER, rpm, g_time, motorState = true, oldRpm, oldTime, oldState
    end
    vehicle.spec_lights = oldLights
    spec.instrumentsOff, spec.systemVoltageV = oldPower, oldVoltage
    spec.year = 2021
    -- A model override selects the gauges only. The dial still follows
    -- the model year until a separate fixed choice is made.
    spec.dashboardIndex, custom = ADS_Config.DASHBOARD_INDEX.framed, true
    frame()
    assert(meter.adsDigitalDial == hud.speedMeterSkins.modern.dial)
    hud:drawDashboard()
    assert(hud.framedDigital and wasRendered(hud.digitalCluster.status))
    g_i18n.getText = oldGetText
    for i = ADS_Config.DASHBOARD_INDEX.ivory, ADS_Config.DASHBOARD_INDEX.framed do
        ADS_Config.HUD.SPEED_METER_STYLE = i
        spec.dashboardIndex = ADS_Config.DASHBOARD_INDEX.sector
        frame()
        local selected = hud.speedMeterSkins[ADS_Config.HUD_DASHBOARDS[i].id].dial
        assert(wasRendered(selected.needle) and wasRendered(hud.serviceDrums.frame))
    end
    do
        local oldState, now = motorState, g_time
        local styles = ADS_Config.DASHBOARD_INDEX
        for _, style in ipairs({styles.amber, styles.modern}) do
            ADS_Config.HUD.SPEED_METER_STYLE = style
            motorState = 1
            frame()
            motorState, g_time = 2, g_time + 50
            frame()
            g_time = g_time + 100
            frame()
            if style == styles.amber then
                assert(amber.check, "LCD segment check continues on a mechanical dashboard")
            else
                local modern = hud.speedMeterSkins.modern.dial
                assert(wasRendered(modern.tip) and not modern.sweepStart)
            end
            motorState, g_time = 4, g_time + 3000
            frame()
            assert(not amber.check and hud.dashboardStartupProgress == nil)
            if style == styles.modern then
                assert(hud.speedMeterSkins.modern.dial.sweepStart == g_time, "the selected dial owns the sweep")
            end
        end
        motorState, g_time = oldState, now
    end
    do
        local config, styles = ADS_Config.HUD, ADS_Config.DASHBOARD_INDEX
        local units, previousState, oldServer = config.UNIT_SYSTEM, ADS_VehicleState, vehicle.isServer
        local oldOff, oldDrivable = spec.instrumentsOff, vehicle.spec_drivable
        local oldOperatingTime = vehicle.getOperatingTime
        local elapsed = 124.6
        vehicle.getOperatingTime = function() return elapsed * 3600000 end
        dofile("scripts/core/ADS_VehicleState.lua")
        vehicle.isServer, vehicle.spec_drivable = true, {odometerMilage = 319.425}
        config.UNIT_SYSTEM, spec.instrumentsOff = 1, false
        g_i18n.getText = function(_, key)
            if key == "ads_unit_km" then return "km" end
            if key == "ads_unit_mi" then return "mi" end
            if key == "ads_ws_hours_unit" then return "h" end
            return oldGetText(_, key)
        end
        local icon, original = meter.workingHours, meter.workingHours.render
        local iconX, iconY, iconSize, iconColor
        local function traceHourglass(self, ...)
            iconColor = self.color
            iconX, iconY, iconSize = self.x + self.width / 2, self.y + self.height / 2, self.width
            return original(self, ...)
        end
        icon.render = traceHourglass
        local function reading(label)
            for _, item in ipairs(texts) do
                if item.text == label then return item end
            end
        end
        local function checkDigitalSeparators(...)
            local count = 0
            for _, line in ipairs(separatorDraws) do
                if math.abs(line.x + line.width / 2 - cx) < 1e-8 then
                    count = count + 1
                    local offset = select(count, ...)
                    assert(offset and math.abs(line.y - (cy - offset/1080)) < 1e-8)
                    assert(math.abs(line.width - 72/1920) < 1e-8)
                end
            end
            assert(count == select("#", ...), "only visible digital readings get dividers")
        end
        local function checkFrames(selected, hours, odo)
            local lower = hours.bezel or hours.pairFrame or hours.frame
            local upper = odo.bezel or odo.frame
            assert(wasRendered(lower) and wasRendered(upper))
            assert(lower.height == upper.height and lower.width == upper.width)
            assert(math.abs(lower.x - upper.x) < 1e-8, "readings share a vertical axis")
            assert(math.abs(upper.x + upper.width / 2 - cx) < 1e-8, "centred under speed")
            assert(lower.y + lower.height < upper.y and upper.y + upper.height < cy - 20.5/1080)
            if not selected.stock then
                local label = reading("×100")
                local left = selected.printedLines and selected.printedLines.factor[1].x or label.x - label.size
                assert(upper.x + upper.width < left, "clear of RPM labels")
                local cruise = selected.cruise.bezel or selected.cruise.frame
                if cruise then assert(cruise.y + cruise.height < lower.y, "clear of cruise") end
            end
            assert(iconX - iconSize / 2 >= lower.x and iconX + iconSize / 2 < lower.x + lower.width)
            local tolerance = selected.matrix and 0.501 / g_screenHeight or 1e-8
            assert(math.abs(iconY - lower.y - lower.height / 2) < tolerance)
            assert(math.abs(odo.icon.y + odo.icon.height / 2 - upper.y - upper.height / 2) < tolerance)
        end
        local function checkPair(selected)
            local hours, odo = selected.hours, selected.odometer
            local road = odo.icon
            if selected.matrix then
                assert(road == hud.matrixSymbols.road and wasRendered(road))
                assert(wasRendered(hud.matrixSymbols.hourglass) and not wasRendered(icon))
            elseif selected.id == "numeric" or selected.id == "amber" or selected.id == "color" then
                assert(wasRendered(road) and road.name:match(selected.id .. "Symbols%.dds$"))
                assert(wasRendered(selected.lcdSymbols.hourglass) and not wasRendered(icon))
            else
                assert(wasRendered(road) and road.name:match("odometerRoad%.dds$"))
            end
            assert(road.width == iconSize and math.abs(road.x + road.width / 2 - iconX) < 1e-8)
            if selected.digital then
                assert(not hours.pairFrame and not hours.frame and not odo.frame)
                assert(math.abs(iconY - (cy - 60/1080)) < 1e-8)
                assert(math.abs(road.y + road.height / 2 - (cy - 34/1080)) < 1e-8)
                checkDigitalSeparators(47, 73)
            else
                checkFrames(selected, hours, odo)
            end
            for i = 1, 4 do assert(road.color[i] == iconColor[i], "road matches hourglass tint and opacity") end
            if hours.wheels then
                assert(hours.count == 4 and odo.count == 4, "three whole digits and tenths on mechanical dials")
                assert(hours.wheels[1].overlay.x == odo.wheels[1].overlay.x)
            elseif hours.digits and hours.count == odo.count then
                assert(hours.digits[1].x == odo.digits[1].x)
            end
            assert(icon.x == cx - 45/1920 and icon.y == cy - 73/1080 and icon.width == 30/1920)
            assert(not reading("mph") and icon.render == traceHourglass and icon.adsRegisterRender == nil)
        end
        for i = styles.ivory, styles.modern do
            config.SPEED_METER_STYLE, texts, separatorDraws = i, {}, {}
            frame()
            local selected = hud.speedMeterSkins[ADS_Config.HUD_DASHBOARDS[i].id].dial
            checkPair(selected)
            assert(wasRendered(hud.serviceDrums.frame))
            if selected.matrix then
                assert(reading("319.4 KM").matrix)
            elseif selected.tft then
                local line = selected.printedLines.distance
                assert(line.text == "319.4" and wasRendered(line[1]) and not reading("319.4") and not reading(" km").bold)
                assert(line[1].name:find(selected.id .. "Digits.dds", 1, true))
                assert(math.abs(line.y - (cy - 34/1080)) < 1e-8 and line[1].r == selected.tint[1])
                assert(not wasRendered(hud.modernServiceDigits.printedLines.elapsed[1]), "classic panel keeps service drums")
                assert(not wasRendered(hud.framedServiceDigits.printedLines.elapsed[1]))
            else
                local odo = selected.odometer
                assert(not odo.hours and not odo.mark and reading("km"))
                if selected.lcd then
                    assert(odo.value == (selected.check and 88888 or 3194))
                else
                    assert(odo.wheels[1].digit == 4.25 and odo.wheels[2].digit == 9,
                        "319.425 km leaves the tenths drum a quarter turn past 4")
                end
            end
            if selected.digital then
                showCruise, separatorDraws = false, {}
                frame()
                checkDigitalSeparators(47)
                showCruise = true
            end
            spec.instrumentsOff, texts, separatorDraws = true, {}, {}
            frame()
            if selected.digital then checkDigitalSeparators() end
            assert(wasRendered(icon) == not selected.lcd, "only mechanical hours survive power loss")
            assert(wasRendered(selected.odometer.icon) == wasRendered(icon))
            if selected.matrix then
                assert(not wasRendered(hud.matrixSymbols.hourglass) and not wasRendered(hud.matrixSymbols.cruise))
            end
            if selected.lcd then
                assert(not reading("319.4") and not reading("319.4 KM") and not reading("km"))
            else
                assert(reading("km") and wasRendered(selected.odometer.bezel))
            end
            spec.instrumentsOff = false
            config.SHOW_ODOMETER, texts, separatorDraws = false, {}, {}
            frame()
            if selected.digital then checkDigitalSeparators(72) end
            if selected.hours.wheels then assert(selected.hours.count == 4) end
            assert(reading("mph") and not wasRendered(selected.odometer.frame))
            assert(not wasRendered(selected.odometer.icon))
            if selected.matrix then
                assert(wasRendered(hud.matrixSymbols.hourglass) and not wasRendered(icon))
                assert(math.abs(iconX - icon.x - icon.width / 2) <= 0.501 / g_screenWidth)
            else
                assert(iconX == icon.x + icon.width / 2 or selected.digital)
            end
            config.SHOW_ODOMETER = true
        end
        do
            config.SPEED_METER_STYLE = styles.bars
            local mechanical = hud.speedMeterSkins.bars.dial
            local hours, odo = mechanical.hours, mechanical.odometer
            local now = g_time
            elapsed, vehicle.spec_drivable.odometerMilage = 99.99, 99.99
            frame()
            for i = 1, 4 do
                assert(odo.wheels[i].digit == hours.wheels[i].digit, "distance and hours use the same carry")
            end
            assert(odo.wheels[2].digit == 9.5 and odo.wheels[4].digit == 0.5)
            g_time = now + 3000
            frame()
            assert(odo.wheels[2].digit == 9.5 and not odo.start, "stationary drums hold their partial turn")
            g_time = now
            for system = 2, 3 do
                config.UNIT_SYSTEM = system
                vehicle.spec_drivable.odometerMilage = 0.15 * 1.609344
                frame()
                assert(odo.wheels[1].digit == 1.5, "imperial drums turn continuously in miles")
            end
            config.UNIT_SYSTEM = 1
            elapsed = 999.91
            vehicle.spec_drivable.odometerMilage = 999.999
            frame()
            assert(hours.count == 4 and odo.count == 4 and math.abs(odo.value - 9999.99) < 1e-8)
            local width = odo.wheels[1].overlay.width
            vehicle.spec_drivable.odometerMilage = 1000
            frame()
            assert(odo.count == 5 and odo.wheels[5].digit == 1 and hours.count == 4)
            assert(odo.wheels[1].overlay.width < width and hours.wheels[1].overlay.width == width)
            elapsed, config.UNIT_SYSTEM = 1000, 2
            frame()
            assert(hours.count == 5 and hours.wheels[5].digit == 1)
            assert(odo.count == 4 and not wasRendered(odo.wheels[5].overlay), "1000 km is below 1000 mi")
            vehicle.spec_drivable.odometerMilage = 1609.344
            frame()
            assert(odo.count == 5 and odo.value == 10000 and odo.wheels[5].digit == 1)
            elapsed, vehicle.spec_drivable.odometerMilage = 0, 0
            frame()
            assert(hours.count == 4 and odo.count == 4 and not wasRendered(hours.wheels[5].overlay))
            assert(odo.wheels[1].overlay.width == width and hud.serviceDrums.count == 5)
            elapsed, vehicle.spec_drivable.odometerMilage = 124.6, 319.425
        end
        config.CUSTOM_SPEED_METER, custom = false, false
        for system = 1, 3 do
            config.UNIT_SYSTEM, texts = system, {}
            frame()
            checkPair(hud.stockRegisters)
            assert(reading(system == 1 and "319.4" or "198.4") and reading(system == 1 and " km" or " mi"))
        end
        fail = true
        assert(not pcall(frame))
        fail = false
        assert(icon.render == traceHourglass and meter.workingHoursTextSize == 17 and meter.speedUnitTextSize == 15/1080)
        assert(meter.gaugeUnitOffsetY == -50/1080 and meter.gaugeFactorOffsetY == -50/1080 and meter.seperatorWidth == 78)
        vehicle.spec_drivable.odometerMilage, icon.visible, texts = 0, false, {}
        frame()
        local solo = hud.stockRegisters.odometer.frame
        assert(reading("0.0") and math.abs(solo.x + solo.width * 0.5 - cx) < 1e-8, "centre distance if native hours are hidden")
        icon.visible, config.SHOW_ODOMETER = true, false
        frame()
        assert(not wasRendered(solo) and iconX == icon.x + icon.width / 2)
        config.SHOW_ODOMETER = true
        icon.render = original
        config.CUSTOM_SPEED_METER, custom, config.UNIT_SYSTEM = true, true, units
        spec.instrumentsOff, vehicle.spec_drivable = oldOff, oldDrivable
        vehicle.getOperatingTime = oldOperatingTime
        ADS_VehicleState, vehicle.isServer, g_i18n.getText = previousState, oldServer, oldGetText
    end
    ADS_Config.HUD.SPEED_METER_STYLE, vehicle.getServiceInterval = 1, oldInterval

    -- Exercise the real SpeedMeterDisplay.draw hooks, including transitions on
    -- the same vehicle. Only the native drawing commands are simulated here.
    do
        local config, styles = ADS_Config.HUD, ADS_Config.DASHBOARD_INDEX
        local oldLeft = config.BACKGROUND_OPACITY_BOOST
        local oldMotor, oldManual, oldGetText, oldReadings = motorState, manual, g_i18n.getText, spec.fuelReadings
        local oldRepairX, oldRepairY = meter.repairIcon:getPosition()
        local oldHeight = getTextHeight
        local oldGearX, oldGearY = gear:getPosition()
        local fuelWidth, fuelHeight = meter.fuelIcon.width, meter.fuelIcon.height
        meter.fuelIcon:setDimension(30/1920, 30/1080)
        meter.sectionOffsetX, meter.sectionOffsetY = 9/1920, 47/1080
        meter.fuelOffsetX, meter.fuelOffsetY, meter.repairOffsetX = -30/1920, 0, -30/1920
        local capX = meter.speedBgRight.x + meter.speedBgRight.width
        getTextHeight = function(size) return size * 0.75 end
        g_i18n.getText = function(_, key) return key == "ads_ws_hours_unit" and "h" or "unit" end
        vehicle.rootVehicle, meter.isVehicleDrawSafe = vehicle, true
        vehicle.getServiceInterval = function() return 50 end
        spec.fuelReadings = {current = 2.4, average = 12.8, perHectare = 5}
        motorState, manual, spec.dashboardIndex = 4, false, 1
        meter.scalePixelToScreenHeight = hud.scalePixelToScreenHeight
        meter.repairIconOffsetX, meter.repairIconOffsetY = meter.fuelIconOffsetX, meter.fuelIconOffsetY
        meter.repairBarOffsetX, meter.repairBarOffsetY = 0, 0
        speedBg:setColor(nil, nil, nil, 1)
        meter.nativeDraw = function(self)
            speedBg:render()
            self.speedBgScale:render()
            self.speedBgRight:render()
            self:drawSpeedMeter(cx, cy)
            local x = capX + self.sectionOffsetX + self.fuelOffsetX + self.fuelIconOffsetX
            gear:setPosition(x-64/1920, cy+75/1080)
            self.fuelIcon:setPosition(x, cy+75/1080)
            self.fuelIcon:render()
            self.bar:setColor(0, 0, 0, 1)
            self.bar:setMiddlePart(nil, self.barMaxScaleWidth, nil)
            self.bar:setPosition(x - self.fuelIconOffsetX, cy-69/1080)
            self.bar:render()
            if not self.adsVintageDial then
                assert(self.bar.renderAlpha == ADS_Hud.getDashboardAlpha(true))
                self.bar:setColor(1, 0.1233, 0, 0.34)
                assert(self.bar.a == 0.34, "the native low fuel flash keeps its own alpha")
                self.bar:setColor(0, 0, 0, 1)
                assert(self.bar.a == 1, "the shared repair bar is unaffected")
            end
            self.repairIcon:setPosition(x + self.repairOffsetX, cy+75/1080)
            self.repairIcon:render()
        end
        local function checkBacking(x, y, expected, label)
            local opacity = custom and 0 or 0.58
            for _, clip in ipairs(backingDraws) do
                if x >= clip[1] and x < clip[3] and y >= clip[2] and y < clip[4] then
                    opacity = opacity + (1 - opacity) * clip[5]
                end
            end
            assert(math.abs(opacity - expected) < 1e-8, spec.year .. " wrong backing under " .. label .. " " .. opacity .. " vs " .. expected)
        end
        local function checkLayer(item, expected, label)
            local count = 0
            for _, overlay in ipairs(draws) do
                if overlay == item then count = count + 1 end
            end
            assert(count == 1, spec.year .. " " .. label .. " draws: " .. count)
            local alpha = label == "panel" and expected or 1 - math.sqrt(1 - expected)
            assert(math.abs(item.renderAlpha - alpha) < 1e-8, spec.year .. " wrong opacity on " .. label)
            if label ~= "panel" then
                checkBacking(item.x + item.width / 2, item.y + item.height / 2, expected, label)
            end
            return table.concat({item.x, item.y, item.width, item.height, unpack(item.uvs or {})}, ",")
        end
        for index = styles.ivory, styles.modern do
            local era = ADS_Config.HUD_DASHBOARDS[index]
            spec.year = era.year
            hud:storeScaledValues()
            local reference
            for _, boost in ipairs({0, ADS_Config.getHudOpacityBoost(0.60), ADS_Config.getHudOpacityBoost(0.90),
                ADS_Config.getHudOpacityBoost(1)}) do
                config.BACKGROUND_OPACITY_BOOST = boost
                local left = ADS_Hud.getBoostedAlpha(0.58, boost)
                local main = left
                for _, enabled in ipairs({false, true}) do
                    config.CUSTOM_SPEED_METER, custom = enabled, enabled
                    meter.speedTextSize = 52/1080
                    draws, texts, backingDraws = {}, {}, {}
                    local backing = hud.speedMeterSkins[enabled and era.id or "ivory"]
                    backing.face.record, backing.strip.record, backing.cap.record = true, true, true
                    SpeedMeterDisplay.draw(meter)
                    backing.face.record, backing.strip.record, backing.cap.record = nil, nil, nil
                    hud:drawDashboard()
                    checkBacking(cx, cy, main, "speed")
                    checkBacking(capX - 21/1920, cy, enabled and main < 1 and 0 or main, "fuel gauge")
                    checkBacking(capX - 31/1920, cy, main, "alongside fuel gauge")
                    if enabled then
                        local dial = backing.dial
                        assert(dial.glass.renderAlpha == main and dial.ticks.renderAlpha == main)
                        assert(dial.rim.renderAlpha == hud.speedMeterDepth.renderAlpha)
                    end
                    local panel = index < styles.bars and hud.analogPanel or index < styles.amber and hud.earlyDigitalPanel
                        or index < styles.framed and hud.digitalPanel or index == styles.framed and hud.digitalCluster.panel
                        or hud.speedMeterExtensionPanel
                    local layout = checkLayer(panel, left, "panel")
                    if index < styles.modern then
                        layout = layout .. checkLayer(hud.serviceHousing, left, "service")
                        assert(hud.serviceHousing.styleIndex == index)
                    else
                        assert(not wasRendered(hud.serviceHousing))
                    end
                    if index == styles.modern then
                        assert(wasRendered(hud.modernStatus.border) and panel.renderAlpha == left)
                    elseif index >= styles.lamps then
                        local status = index == styles.framed and hud.digitalCluster.status
                            or index == styles.matrix and hud.matrixCluster.status
                            or index == styles.lamps and hud.analogLamps.squareHousing
                            or index == styles.four and hud.analogLamps.arrowHousing
                            or index == styles.bars and hud.analogLamps.rockerHousing
                            or index == styles.lcd and hud.analogLamps.lcdHousing
                            or index == styles.numeric and hud.analogLamps.numericHousing
                            or index == styles.amber and hud.analogLamps.amberHousing
                            or index == styles.color and hud.analogLamps.colorHousing or hud.dashboardStatusPanel
                        layout = layout .. checkLayer(status, left, "status")
                        if index == styles.color then
                            assert(status.y > hud.fuelLcd.y + hud.fuelLcd.height, "lower lamp row clears fuel display")
                            checkBacking(status.x + 2/1920, status.y + 2/1080, left, "lower colour lamp rim")
                        elseif index == styles.matrix or index == styles.framed then
                            local mid = status.y + status.height / 2
                            checkBacking(status.x + 1/1920, mid, left, "message inner edge")
                            checkBacking(status.x - 1/1920, mid, main, "outside the message window")
                        end
                    else
                        assert(not wasRendered(hud.dashboardStatusPanel))
                    end
                    if index >= styles.numeric and index < styles.modern then
                        layout = layout .. checkLayer(hud.fuelLcd, left, "consumption")
                    else
                        assert(not wasRendered(hud.fuelLcd))
                    end
                    local consumption = 0
                    for _, reading in ipairs(texts) do
                        if reading.text == "2.4" or reading.text == "12.8" or reading.text == "5.0" then
                            consumption = consumption + 1
                            assert(reading.readingStyle == (index >= styles.framed and index or nil))
                            layout = layout .. table.concat({reading.x, reading.y, reading.size, reading.text}, ",")
                        end
                    end
                    local rows = index < styles.numeric and 0 or index < styles.amber and 1 or index < styles.framed and 2 or 3
                    assert(consumption == rows, era.id .. " consumption row count " .. consumption)
                    assert(not reference or layout == reference, era.id .. " shared geometry changed")
                    reference = layout
                    assert(wasRendered(speedBg) == not enabled and wasRendered(segment) == not enabled)
                    local skin = hud.speedMeterSkins[era.id]
                    local rim = skin.dial.rim
                    for _, key in ipairs({"hours", "cruise"}) do
                        local bezel = skin.dial[key].bezel
                        if index <= styles.numeric then
                            assert(bezel.uvs[2] == 16 + 128 * (index - styles.ivory))
                            assert(wasRendered(bezel) == enabled, era.id .. " " .. key .. " bezel belongs to the ADS dial")
                            if enabled then
                                assert(bezel.y + bezel.height < cy - 43/1080, "keep the odometer row clear")
                            end
                        else
                            assert(not bezel, "no second bezel on newer displays")
                        end
                    end
                    assert(wasRendered(rim) == enabled, era.id .. " reflected relief belongs to the ADS dial")
                    if enabled then
                        assert(skin.face.a == main and skin.strip.a == main and skin.cap.a == main)
                        assert(rim.x == cx and rim.y == hud.speedMeterDepth.y and rim.height == hud.speedMeterDepth.height)
                        assert(rim.uvs[1] == 188 and rim.uvs[3] == -128 and math.abs(rim.width * 1920 - 128) < 1e-6)
                        local count = 0
                        for pos, item in ipairs(draws) do
                            if item == rim then
                                count = count + 1
                                assert(draws[pos + 1] == skin.dial.ticks, era.id .. " relief must sit below the scale")
                            elseif item == skin.strip or item == skin.cap then
                                assert(count == 0, era.id .. " housing would cover the relief")
                            end
                        end
                        assert(count == 1, era.id .. " repeated relief")
                    elseif boost > 0 then
                        local mask = hud.speedMeterSkins.ivory
                        assert(wasRendered(mask.face) and math.abs(0.58 + 0.42 * mask.face.a - main) < 1e-8)
                    end
                    if index == styles.matrix or index == styles.framed or index == styles.modern then
                        local caps, activity = spec.adsVehicleCapabilities, spec.harvestState
                        spec.adsVehicleCapabilities = {harvestProfile = {processing = "rootCropCleaning", unloading = "conveyor"}}
                        spec.harvestState = {throughputTph = 113.1, harvestEfficiency = 1, areaHaH = 3.2, unloadingLps = 210}
                        meter.speedTextSize = 52/1080
                        draws, texts, backingDraws = {}, {}, {}
                        backing.face.record, backing.strip.record, backing.cap.record = true, true, true
                        SpeedMeterDisplay.draw(meter)
                        backing.face.record, backing.strip.record, backing.cap.record = nil, nil, nil
                        hud:drawDashboard()
                        checkLayer(panel, left, "panel")
                        if index == styles.modern then
                            assert(wasRendered(hud.modernStatus.border) and panel.renderAlpha == left)
                        else
                            checkLayer(index == styles.matrix and hud.matrixCluster.status or hud.digitalCluster.status,
                                left, "status")
                        end
                        checkBacking(cx, cy, main, "speed")
                        assert(wasRendered(speedBg) == not enabled)
                        assert(wasRendered(hud.harvestIcons.crop) and wasRendered(hud.harvestIcons.unload))
                        assert(not wasRendered(hud.hydraulicIndicators.hydraulicPressure.icon))
                        if index >= styles.framed then
                            assert(wasRendered(hud.workRing.ring) and wasRendered(hud.workRing.ringFill))
                            assert(not wasRendered(hud.hydraulicIndicators.hydraulicFlow.ring))
                        end
                        spec.adsVehicleCapabilities, spec.harvestState = caps, activity
                    end
                end
            end
        end
        -- A warning may change even while the rounded consumption stays constant.
        do
            local function drawFuel()
                hud:drawFuelReadings(meter, cx + 158/1920, cy - 69/1080, 130/1080)
            end
            -- Switch just the panel before the side gauges redraw. Consumption
            -- must immediately use the matching atlas, even at the same value.
            local previous = spec.dashboardIndex
            for _, index in ipairs({styles.framed, styles.modern}) do
                spec.dashboardIndex, draws = index, {}
                drawFuel()
                local cache = index == styles.framed and hud.framedReadings or hud.modernReadings
                local digit = cache.printedLines[1][1]
                assert(wasRendered(digit))
                local checks = widthChecks
                hud.fuelReadingRows[1].isWarning = true
                drawFuel()
                assert(digit.g == ADS_Hud.COLOR_HINT_WARNING[2] and digit.b == ADS_Hud.COLOR_HINT_WARNING[3])
                hud.fuelReadingRows[1].isWarning = nil
                drawFuel()
                assert(digit.g == 1 and digit.b == 1 and widthChecks == checks, "recolour without refitting fuel")
            end
            spec.dashboardIndex = previous
        end
        -- Both native and custom dials leave the early light plates to the dashboard.
        local function checkVintageLights(year, key, style)
            local rockers = style == styles.bars or style == styles.lcd
            local windows = style == styles.numeric or style == styles.amber or style == styles.color
            local seven = rockers or windows
            local arrows = seven or style == styles.lamps or style == styles.four
            local oldCustom, oldPanel = custom, config.BACKGROUND_OPACITY_BOOST
            local oldSymbols, oldLights = config.SHOW_LIGHT_SYMBOLS, vehicle.spec_lights
            local oldConstants, oldTime, oldBits = Lights, getShaderTimeSec, bit32
            local oldYear, oldIndex, oldOff = spec.year, spec.dashboardIndex, spec.instrumentsOff
            local phase = 0.05
            getShaderTimeSec = function() return phase end
            bit32 = {band = function(mask, bit) return math.floor(mask / bit) % 2 * bit end}
            Lights = {TURNLIGHT_LEFT = 1, TURNLIGHT_RIGHT = 2, TURNLIGHT_HAZARD = 3,
                LIGHT_TYPE_DEFAULT = 0, LIGHT_TYPE_WORK_FRONT = 1, LIGHT_TYPE_WORK_BACK = 2, LIGHT_TYPE_HIGHBEAM = 3}
            local lights = {turnLightState = 1, lightsTypesMask = 8}
            vehicle.spec_lights, config.SHOW_LIGHT_SYMBOLS = lights, true
            local function render()
                draws, texts, separatorDraws = {}, {}, {}
                SpeedMeterDisplay.draw(meter)
                hud:drawDashboard()
            end
            spec.year, spec.dashboardIndex, spec.instrumentsOff = year, 1, false
            hud:storeScaledValues()
            for _, enabled in ipairs({true, false}) do
                config.CUSTOM_SPEED_METER, custom = enabled, enabled
                for _, boost in ipairs({0, 2}) do
                    config.BACKGROUND_OPACITY_BOOST = boost
                    render()
                    local lamps = hud[key]
                    assert(wasRendered(speedBg) == not enabled and wasRendered(lamps.panel))
                    assert(not wasRendered(hud.lightExtensionPanel) and not wasRendered(hud.lightSymbols[1].icon))
                    local housing = (style == styles.amber or style == styles.color) and hud.digitalPanel
                        or seven and hud.earlyDigitalPanel or hud.analogPanel
                    assert(#separatorDraws == 0 and lamps.panel.renderAlpha == housing.renderAlpha)
                    assert(math.abs(lamps.panel.x - ADS_Hud.getSpeedMeterLeftEdge(meter)) < 1e-8)
                    assert(lamps.panel.height == housing.height and lamps.panel.y == housing.y)
                    backingDraws, lamps.panel.record = {}, true
                    render()
                    lamps.panel.record = nil
                    assert(#backingDraws == 1 + 3 * #lamps.panel.sockets)
                    -- Check repeated draws against the actual curved strip, not just
                    -- against the neighbouring lamps (which could all move together).
                    for name, lamp in pairs(lamps) do
                        if name ~= "panel" then
                            local midX = lamp.x + lamp.width * 0.5
                            local midY = lamp.y + lamp.height - (seven and 15 or 20) / 1080
                            for _, clip in ipairs(backingDraws) do
                                assert(midX < clip[1] or midX >= clip[3] or midY < clip[2] or midY >= clip[4],
                                    key .. "." .. name .. " has a second background")
                            end
                            local dx = (midX - cx) * 1920
                            local dy = (midY - cy) * 1080
                            local mid = -math.sqrt(188 * 188 - dy * dy) - 24
                            assert(math.abs(dx - mid) < 1e-5, key .. "." .. name .. " left the light strip")
                        end
                    end
                    if seven then
                        if windows then
                            local column = style - styles.numeric
                            assert(lamps.panel.uvs[1] == 4 + column * 156 and not wasRendered(hud.rockerLights.panel))
                            assert(lamps.left.uvs[1] == 564 + column * 184 and lamps.low.uvs[1] == 472 + column * 184)
                        else
                            assert(lamps.panel.uvs == (style == styles.lcd and lamps.panel.lcdUVs or lamps.panel.barsUVs))
                        end
                        assert(not wasRendered(hud.arrowLights.panel))
                        local above = lamps.high
                        for _, button in ipairs({lamps.workFront, lamps.workBack, lamps.beacon, lamps.right}) do
                            assert(wasRendered(button) and not button.lit and button.renderAlpha == lamps.panel.renderAlpha)
                            assert(above.y > button.y + button.height, "light indicators must not overlap")
                            above = button
                        end
                    end
                    local top = arrows and lamps.left or lamps.turn
                    assert(wasRendered(top) and wasRendered(lamps.high) and top.lit and lamps.high.lit)
                    assert(top.renderAlpha == lamps.panel.renderAlpha and lamps.high.renderAlpha == lamps.panel.renderAlpha)
                    assert((lamps.low ~= nil) == (style ~= styles.ivory))
                    if arrows then
                        assert(not lamps.turn and not wasRendered(hud.sectorLights.panel))
                        assert(wasRendered(lamps.right) and not lamps.right.lit and lamps.right.renderAlpha == lamps.panel.renderAlpha)
                        assert(lamps.high.y > lamps.right.y + lamps.right.height)
                    end
                    if lamps.low then
                        assert(wasRendered(lamps.low) and not lamps.low.lit and lamps.low.renderAlpha == lamps.panel.renderAlpha)
                        assert(top.y > lamps.low.y + lamps.low.height and lamps.low.y > lamps.high.y + lamps.high.height)
                        assert(not wasRendered(hud.ivoryLights.panel))
                    end
                end
            end
            local lamps = hud[key]
            for state = 0, 3 do
                phase, lights.turnLightState, lights.lightsTypesMask = 0.05, state, 7
                render()
                if arrows then
                    assert(lamps.left.lit == (state == 1 or state == 3))
                    assert(lamps.right.lit == (state == 2 or state == 3))
                else
                    assert(lamps.turn.lit == (state ~= 0))
                end
                assert(not lamps.high.lit)
                if lamps.low then assert(lamps.low.uvs == lamps.low.onUVs) end
                phase, lights.lightsTypesMask = 0.5, 9
                render()
                local top = lamps.turn or lamps.left
                assert(top.uvs == top.offUVs and lamps.high.uvs == lamps.high.onUVs)
                if arrows then assert(lamps.right.uvs == lamps.right.offUVs) end
                if lamps.low then assert(lamps.low.uvs == lamps.low.offUVs, "high beam supersedes low beam") end
            end
            if lamps.low then
                spec.year, lights.lightsTypesMask = ADS_Config.HUD_DASHBOARDS[style + 1].year - 1, 6
                render()
                assert(wasRendered(lamps.low) and not lamps.low.lit and not lamps.high.lit, "work lights only")
                lights.lightsTypesMask = 1
                render()
                assert(lamps.low.lit and not lamps.high.lit)
            end
            if seven then
                lights.lightsTypesMask, lights.beaconLightsActive = 2, true
                render()
                assert(lamps.workFront.lit and not lamps.workBack.lit and lamps.beacon.lit)
                lights.lightsTypesMask, lights.beaconLightsActive = 4, false
                render()
                assert(not lamps.workFront.lit and lamps.workBack.lit and not lamps.beacon.lit)
                lights.lightsTypesMask, lights.beaconLightsActive = 15, true
            end
            if style == styles.bars then
                local caps, wasManual = spec.adsVehicleCapabilities, manual
                local oldLoad, oldAir, oldTemp = spec.dynamicMotorLoad, spec.engineAirSupplyLevel, spec.transmissionTemperature
                spec.dynamicMotorLoad, spec.engineAirSupplyLevel, spec.transmissionTemperature = 1, 0.1, 110
                local function road(yr, kind, stick, gauges, width, gearbox, air)
                    spec.year, manual = yr, stick
                    spec.adsVehicleCapabilities = {resolvedVehicleType = kind}
                    render()
                    local bank = hud.analogLamps
                    assert(wasRendered(bank.battery) and wasRendered(bank.brakes))
                    assert(wasRendered(hud.airRestrictionIcon) == air, kind .. " filter " .. yr)
                    assert(wasRendered(bank.transmission) == gearbox, kind .. " gearbox " .. yr)
                    assert(#hud.analogGauges == gauges)
                    if yr >= 2006 then
                        assert(wasRendered(bank.oil) and wasRendered(bank.battery) and wasRendered(bank.brakes))
                        local oil = hud.analogGauges[gauges == 3 and 2 or 3]
                        assert(oil.id == "oil" and wasRendered(oil.icon) and wasRendered(oil.digits[1]))
                    else
                        assert(hud.analogGauges[gauges].id == "battery")
                    end
                    local housing = yr < 1980 and bank.squareHousing or yr < 1985 and bank.arrowHousing
                        or yr < 1990 and bank.rockerHousing or yr < 1995 and bank.lcdHousing
                        or yr < 2000 and bank.numericHousing or yr < 2006 and bank.amberHousing or bank.colorHousing
                    assert(wasRendered(housing) and not wasRendered(hud.dashboardStatusPanel))
                    assert(math.abs(housing.width * 1920 - width) < 0.01)
                    assert(math.abs(bank.battery.width * 1920 - 16) < 0.01)
                    if yr >= 2006 then
                        assert(math.abs((bank.oil.x - bank.battery.x) * 1920 - 21) < 0.001)
                    end
                    if yr >= 1995 and gauges == 3 then
                        local panel = yr >= 2006 and hud.carColorPanel or yr >= 2000 and hud.carInversePanel or hud.carNumericPanel
                        assert(wasRendered(panel) and not wasRendered(hud.earlyDigitalPanel) and not wasRendered(hud.digitalPanel))
                        assert(panel.uvs[3] == 320 and panel.uvs[4] == 512)
                        local windows = hud.analogGauges
                        assert(windows[1].id == "coolant" and windows[2].id == "oil" and windows[3].id == "battery")
                        for i, gauge in ipairs(windows) do
                            local bar = gauge.lcdBar
                            assert(wasRendered(bar) and wasRendered(gauge.icon))
                            if yr >= 2000 then
                                local digit, icon = gauge.digits[1], gauge.icon
                                local amber = yr < 2006
                                assert(math.abs(digit.height * 1080 - 14) < 0.001)
                                assert(math.abs(icon.width * 1920 - (i == 2 and 22 or 20)) < 0.001)
                                if amber and i == 2 then assert(math.abs(icon.height * 1080 - 17.6) < 0.001) end
                                assert(icon.y > digit.y + digit.height and digit.y > bar.y + bar.height)
                                assert(math.abs(bar.width * 1920 - (amber and 54 or 52)) < 0.001 and math.abs(bar.height * 1080 - 6) < 0.001)
                                local mid = (2 - i) * 220 / 3
                                assert(math.abs(gauge.y * 1080 - (mid - (amber and 19 or 10) - 3)) < 0.001)
                            else
                                local icon = gauge.icon
                                assert(math.abs(bar.width * 1920 - 49) < 0.001 and math.abs(bar.height * 1080 - 46) < 0.001)
                                assert(math.abs(icon.x + icon.width / 2 - bar.x - bar.width / 2) < 1e-6)
                                assert(icon.y + icon.height < bar.y + bar.height)
                                if i == 2 then
                                    assert(not gauge.digits and math.abs(icon.width * 1920 - 28) < 0.001)
                                else
                                    local digit = gauge.digits[1]
                                    assert(wasRendered(digit) and math.abs(digit.height * 1080 - 13) < 0.001)
                                    assert(icon.y > digit.y + digit.height and digit.y > bar.y + 10 / 1080)
                                    assert(gauge.suffix.x + gauge.suffix.width < bar.x + bar.width)
                                end
                            end
                            if i > 1 then
                                local pitch = yr < 2000 and 67 or 220 / 3
                                assert(math.abs((windows[i - 1].lcdBar.y - bar.y) * 1080 - pitch) < 0.001)
                            end
                        end
                    elseif yr >= 2006 then
                        assert(wasRendered(hud.digitalPanel) and not wasRendered(hud.carColorPanel))
                        assert(hud.analogGauges[1].id == "engine")
                        assert(not hud.colorInstruments.oil.centerReading and hud.colorInstruments.oil.digits[1].height == 11 / 1080)
                    elseif yr >= 2000 then
                        assert(wasRendered(hud.digitalPanel) and hud.digitalPanel.adsTile == 5 - gauges)
                        assert(not wasRendered(hud.carInversePanel) and hud.analogGauges[1].id == "engine")
                        assert(not hud.inverseInstruments.oil.centerReading and hud.inverseInstruments.oil.digits[1].height == 11 / 1080)
                    elseif yr >= 1985 and yr < 2000 then
                        local column = yr >= 1995 and 2 or yr >= 1990 and 1 or 0
                        assert(wasRendered(hud.earlyDigitalPanel))
                        assert(hud.earlyDigitalPanel.adsTile == column + (gearbox and 0 or 3))
                    end
                end
                road(1971, "car", true, 3, 48, false, false)
                road(1979, "carFillable", false, 3, 48, false, false)
                road(1979, "truck", false, 3, 69, true, false)
                road(1980, "car", false, 3, 48, false, false)
                road(1984, "truck", false, 4, 69, true, false)
                road(1985, "truck", true, 3, 48, false, false)
                road(1989, "car", false, 3, 48, false, false)
                assert(wasRendered(lamps.left) and wasRendered(lamps.low) and wasRendered(lamps.high) and wasRendered(lamps.right))
                assert(not wasRendered(lamps.workFront) and not wasRendered(lamps.workBack) and not wasRendered(lamps.beacon))
                assert(math.abs((lamps.left.y - lamps.low.y) * 1080 - 52) < 0.001)
                lights.lightStates, lights.beaconLights = {{0}, {0, 2}}, {{}}
                lights.lightsTypesMask, lights.beaconLightsActive = 0, false
                road(1989, "truck", false, 4, 69, true, false)
                assert(not wasRendered(lamps.workFront) and wasRendered(lamps.workBack) and wasRendered(lamps.beacon))
                assert(not lamps.workBack.lit and not lamps.beacon.lit, "fitted rockers stay visible when off")
                lights.lightsTypesMask, lights.beaconLightsActive = 4, true
                render()
                assert(lamps.workBack.lit and lamps.beacon.lit)
                vehicle.spec_lights = {turnLightState = 0, lightsTypesMask = 2,
                    realLights = {high = {defaultLights = {{lightTypes = {1}}}}}}
                render()
                assert(wasRendered(lamps.workFront) and lamps.workFront.lit and not wasRendered(lamps.workBack)
                    and not wasRendered(lamps.beacon), "new truck equipment replaces previous layout")
                vehicle.spec_lights = {turnLightState = 0, lightsTypesMask = 0,
                    alwaysActiveBeaconLights = {{}}, lastIsActiveForLights = true}
                render()
                assert(wasRendered(lamps.beacon) and lamps.beacon.lit and not wasRendered(lamps.workFront))
                vehicle.spec_lights.lastIsActiveForLights = false
                render()
                assert(wasRendered(lamps.beacon) and not lamps.beacon.lit)
                vehicle.spec_lights, lights.lightStates, lights.beaconLights = lights, nil, nil
                road(1990, "car", false, 3, 48, false, false)
                assert(lamps.panel.uvs == lamps.panel.lcdUVs and wasRendered(lamps.panel))
                assert(not wasRendered(lamps.workFront) and not wasRendered(lamps.workBack) and not wasRendered(lamps.beacon))
                road(1994, "carFillable", false, 3, 48, false, false)
                road(1994, "truck", false, 4, 69, true, false)
                road(1994, "truck", true, 3, 48, false, false)
                road(1995, "car", false, 3, 48, false, false)
                local windows = hud.numericLights
                assert(wasRendered(windows.left) and wasRendered(windows.low) and wasRendered(windows.high) and wasRendered(windows.right))
                assert(not wasRendered(windows.workFront) and not wasRendered(windows.workBack) and not wasRendered(windows.beacon))
                lights.lightStates, lights.beaconLights = {{0}, {0, 2}}, {{}}
                road(1995, "truck", false, 5, 69, true, false)
                assert(hud.analogGauges[1].id == "engine" and hud.analogGauges[4].id == "transmission")
                assert(not wasRendered(hud.carNumericInstruments.coolant.lcdBar) and hud.numericInstruments.coolant.lcdBar.width == 56 / 1920)
                assert(not wasRendered(windows.workFront) and wasRendered(windows.workBack) and wasRendered(windows.beacon))
                road(1999, "truck", true, 4, 48, false, false)
                assert(hud.analogGauges[1].id == "engine" and wasRendered(hud.numericInstruments.engine.lcdBar))
                road(1999, "carFillable", true, 3, 48, false, false)
                assert(not wasRendered(hud.numericInstruments.engine.lcdBar) and not wasRendered(windows.beacon))
                lights.lightStates, lights.beaconLights = nil, nil
                road(1999, "tractor", false, 5, 90, true, true)
                assert(wasRendered(windows.workFront) and wasRendered(windows.beacon))
                road(2000, "car", false, 3, 48, false, false)
                local amber = hud.amberLights
                assert(wasRendered(amber.left) and wasRendered(amber.low) and wasRendered(amber.high) and wasRendered(amber.right))
                assert(not wasRendered(amber.workFront) and not wasRendered(amber.workBack) and not wasRendered(amber.beacon))
                lights.lightStates, lights.beaconLights = {{0}, {0, 2}}, {{}}
                road(2000, "truck", false, 5, 69, true, false)
                assert(hud.analogGauges[4].id == "transmission")
                assert(not wasRendered(amber.workFront) and wasRendered(amber.workBack) and wasRendered(amber.beacon))
                road(2005, "truck", true, 4, 48, false, false)
                road(2005, "carFillable", true, 3, 48, false, false)
                assert(not wasRendered(hud.inverseInstruments.engine.lcdBar) and not wasRendered(amber.beacon))
                lights.lightStates, lights.beaconLights = nil, nil
                road(2005, "tractor", false, 5, 90, true, true)
                assert(wasRendered(amber.workFront) and wasRendered(amber.beacon))
                local previousReadings = spec.hydraulicReadings
                spec.hydraulicReadings = nil
                road(2006, "car", false, 3, 69, false, false)
                local color = hud.colorLights
                assert(wasRendered(color.left) and wasRendered(color.low) and wasRendered(color.high) and wasRendered(color.right))
                assert(not wasRendered(color.workFront) and not wasRendered(color.workBack) and not wasRendered(color.beacon))
                lights.lightStates, lights.beaconLights = {{0}, {0, 2}}, {{}}
                road(2006, "truck", true, 4, 69, false, false)
                assert(not wasRendered(color.workFront) and wasRendered(color.workBack) and wasRendered(color.beacon))
                road(2010, "truck", false, 5, 90, true, false)
                assert(hud.analogGauges[4].id == "transmission" and hud.analogGauges[5].id == "battery")
                spec.hydraulicReadings = {}
                road(2010, "truck", false, 6, 90, true, false)
                assert(hud.analogGauges[6].id == "hydraulicTemperature")
                road(2010, "carFillable", true, 3, 69, false, false)
                assert(not wasRendered(hud.colorInstruments.engine.lcdBar) and not wasRendered(color.beacon))
                lights.lightStates, lights.beaconLights = nil, nil
                spec.year, manual, spec.adsVehicleCapabilities = 2010, false, {resolvedVehicleType = "tractor"}
                render()
                assert(wasRendered(hud.airRestrictionIcon) and wasRendered(hud.analogLamps.transmission))
                assert(wasRendered(color.workFront) and wasRendered(color.beacon))
                spec.hydraulicReadings = previousReadings
                road(1989, "tractor", false, 4, 90, true, true)
                spec.adsVehicleCapabilities, manual = caps, wasManual
                spec.dynamicMotorLoad, spec.engineAirSupplyLevel, spec.transmissionTemperature = oldLoad, oldAir, oldTemp
            end
            phase, spec.instrumentsOff = 0.05, true
            render()
            assert(wasRendered(lamps.panel))
            for name, lamp in pairs(lamps) do
                if name ~= "panel" then assert(wasRendered(lamp) and not lamp.lit) end
            end
            spec.instrumentsOff, spec.year = false, 2011
            render()
            assert(not wasRendered(lamps.panel) and wasRendered(hud.lightExtensionPanel))
            assert(wasRendered(hud.lightSymbols[7].icon) and #separatorDraws == 6)
            -- Restore the stock fixture after the matrix dashboard's text sizing.
            meter.speedTextSize = 52/1080
            spec.dashboardIndex = style
            render()
            assert(not wasRendered(lamps.panel) and wasRendered(hud.lightExtensionPanel))
            local oldStyle = config.LIGHT_SYMBOL_STYLE
            config.LIGHT_SYMBOL_STYLE = style >= styles.four and style - 1 or style
            render()
            assert(wasRendered(lamps.panel) and not wasRendered(hud.lightExtensionPanel))
            config.SHOW_LIGHT_SYMBOLS = false
            render()
            for _, overlay in pairs(lamps) do assert(not wasRendered(overlay)) end
            config.LIGHT_SYMBOL_STYLE = oldStyle
            config.SHOW_LIGHT_SYMBOLS, vehicle.spec_lights = oldSymbols, oldLights
            config.CUSTOM_SPEED_METER, custom = oldCustom, oldCustom
            config.BACKGROUND_OPACITY_BOOST = oldPanel
            spec.year, spec.dashboardIndex, spec.instrumentsOff = oldYear, oldIndex, oldOff
            Lights, getShaderTimeSec, bit32 = oldConstants, oldTime, oldBits
        end
        local function checkThreshingLamp()
            local year, index, state, time, gearbox = spec.year, spec.dashboardIndex, motorState, g_time, manual
            local oldCustom, panel = custom, config.BACKGROUND_OPACITY_BOOST
            local caps, activity, faults = spec.adsVehicleCapabilities, spec.harvestState, spec.activeBreakdowns
            local off = spec.instrumentsOff
            local fault = {}
            spec.adsVehicleCapabilities = {harvestProfile = {processing = "threshingSeparation"}}
            spec.harvestState = {isProcessing = true}
            spec.activeBreakdowns = {HARVEST_PROCESSING_SYSTEM_WEAR = fault}
            spec.year, spec.dashboardIndex, spec.instrumentsOff, motorState = 1971, 1, false, MotorState.ON
            local function render(progress, expected, driveExpected)
                fault.breakdownProgress = progress
                draws, texts, separatorDraws, backingDraws = {}, {}, {}, {}
                local skin = custom and ADS_Config.HUD_DASHBOARDS[ADS_Config.resolveHudStyle(vehicle, 1)].id or "ivory"
                local backing = hud.speedMeterSkins[skin]
                backing.face.record, backing.strip.record, backing.cap.record = true, true, true
                SpeedMeterDisplay.draw(meter)
                backing.face.record, backing.strip.record, backing.cap.record = nil, nil, nil
                hud:drawDashboard()
                local lamp = hud.analogLamps.threshing
                local drive = hud.analogLamps.harvestDrive
                assert((drive ~= nil and wasRendered(drive)) == (driveExpected ~= nil), "wrong drive lamp fit for " .. spec.year)
                assert(wasRendered(lamp) == (expected ~= nil), "wrong threshing lamp fit for " .. spec.year)
                if expected == nil then
                    if driveExpected ~= nil then
                        local plate = hud.analogLamps.colorHousing
                        checkLayer(plate, hud.digitalPanel.renderAlpha, "combine alarms")
                        checkBacking(plate.x + 2/1920, plate.y + 2/1080, hud.digitalPanel.renderAlpha, "combine lamp rim")
                        assert(wasRendered(speedBg) == not custom)
                        assert((drive.color[1] ~= 0.60) == driveExpected)
                        if wasRendered(hud.fuelLcd) then assert(plate.y > hud.fuelLcd.y + hud.fuelLcd.height) end
                    end
                    return
                end
                local function checkLamp(icon, phase)
                    local color = phase == "red" and ADS_VehiclePerformance.COLORS.CRITICAL
                        or phase and ADS_VehiclePerformance.COLORS.WARNING
                    for channel = 1, 3 do
                        assert(icon.color[channel] == (color and color[channel] or 0.60),
                            "wrong harvest lamp phase at " .. spec.year .. " / " .. progress .. " / " .. tostring(phase))
                    end
                end
                checkLamp(lamp, expected)
                local year = ADS_Config.getDashboardYear(spec)
                local plate = year < 1980 and hud.analogLamps.squareHousing
                    or year < 1985 and hud.analogLamps.arrowHousing
                    or manual and hud.dashboardStatusPanel or hud.analogLamps.housing
                local alpha = hud.analogPanel.renderAlpha
                if driveExpected ~= nil then
                    checkLamp(drive, driveExpected)
                    assert(drive.x > lamp.x + lamp.width and drive.y == lamp.y)
                    alpha = (spec.year >= 2000 and hud.digitalPanel or hud.earlyDigitalPanel).renderAlpha
                    plate = year >= 2000 and year < 2006 and hud.analogLamps.amberHousing
                        or year >= 1995 and year < 2000 and hud.analogLamps.numericHousing
                        or year >= 1990 and year < 1995 and hud.analogLamps.lcdHousing
                        or manual and hud.analogLamps.housing
                        or hud.analogLamps.barDriveHousing
                end
                assert(wasRendered(plate) and wasRendered(speedBg) == not custom)
                checkLayer(plate, alpha, "threshing lamps")
                checkBacking(plate.x + 2/1920, plate.y + 2/1080, alpha, "lower lamp rim")
                if driveExpected ~= nil and spec.year >= 1995 and wasRendered(hud.fuelLcd) then
                    assert(plate.y > hud.fuelLcd.y + hud.fuelLcd.height, "combine lamps clear fuel display")
                end
                assert(lamp.x + lamp.width < plate.x + plate.width)
            end
            for _, yr in ipairs({1971, 1979, 1980, 1984}) do
                spec.year = yr
                for _, enabled in ipairs({true, false}) do
                    config.CUSTOM_SPEED_METER, custom = enabled, enabled
                    for _, mech in ipairs({false, true}) do
                        manual = mech
                        config.BACKGROUND_OPACITY_BOOST = mech and 0 or 2
                        hud:storeScaledValues()
                        render(0.2499, false)
                        render(0.25, true)
                        g_time = g_time + config.THRESHING_BLINK_MS
                        render(0.7499, true)
                        render(0.75, true)
                        g_time = g_time + config.THRESHING_BLINK_MS
                        render(0.75, false)
                        g_time = g_time + config.THRESHING_BLINK_MS
                        render(0.75, true)
                        spec.harvestState.isProcessing = false
                        render(0.99, false)
                        render(1, true)
                        spec.instrumentsOff = true
                        render(1, false)
                        spec.instrumentsOff, spec.harvestState.isProcessing = false, true
                    end
                end
            end
            spec.activeBreakdowns = {HARVEST_DRIVE_FAILURE = fault, UNLOADING_AUGER_MALFUNCTION = fault}
            render(1, false)
            local audio, switch, engaged = ADS_Audio, vehicle.getIsTurnedOn, true
            local driveFault, sounds = {}, {}
            vehicle.getIsTurnedOn = function() return engaged end
            ADS_Audio = {play = function(_, name) sounds[#sounds + 1] = name end}
            spec.activeBreakdowns = {HARVEST_PROCESSING_SYSTEM_WEAR = fault, HARVEST_DRIVE_FAILURE = driveFault}
            for _, yr in ipairs({1985, 1989, 1990, 1994, 1995, 1999}) do
                spec.year = yr
                local sound = yr >= 1995 and "vehicle.clusterDouble" or yr >= 1990 and "vehicle.clusterPiezo" or "vehicle.clusterBuzzer"
                for _, enabled in ipairs({true, false}) do
                    config.CUSTOM_SPEED_METER, custom = enabled, enabled
                    for _, mech in ipairs({false, true}) do
                        manual, sounds, engaged = mech, {}, true
                        config.BACKGROUND_OPACITY_BOOST = mech and 0 or 2
                        hud:storeScaledValues()
                        driveFault.breakdownProgress = 0.74999
                        render(0.25, true, false)
                        driveFault.breakdownProgress, spec.harvestState.isProcessing = 0.75, false
                        render(0.75, false, true)
                        engaged = false
                        render(0.75, false, false)
                        assert(#sounds == 0)
                        engaged, spec.harvestState.isProcessing = true, true
                        render(0.75, true, true)
                        g_time = g_time + config.THRESHING_BLINK_MS
                        render(0.75, false, true)
                        spec.harvestState.isProcessing = false
                        render(0.75, false, true)
                        spec.harvestState.isProcessing = true
                        render(0.75, true, true)
                        assert(#sounds == 1 and sounds[1] == sound, "one drum alert across headlands")
                        driveFault.breakdownProgress, engaged = 1, false
                        local fanIndicator = hud.updateFanReversalLamp
                        hud.updateFanReversalLamp = function() return ADS_Hud.COLOR_GAME_GREEN end
                        render(0.25, true, true)
                        g_time = g_time + config.THRESHING_BLINK_MS
                        render(0.25, true, false)
                        hud.updateFanReversalLamp = fanIndicator
                        assert(#sounds == 2 and sounds[2] == sound, "drive stoppage sounds once")
                        driveFault.breakdownProgress = 0
                        render(0, false, false)
                        driveFault.breakdownProgress = 1
                        render(1, true, true)
                        assert(#sounds == 3 and sounds[3] == sound, "simultaneous failures share one tone")
                        spec.instrumentsOff = true
                        render(1, false, false)
                        spec.instrumentsOff = false
                    end
                end
            end
            for _, yr in ipairs({2000, 2005}) do
                spec.year = yr
                for _, enabled in ipairs({true, false}) do
                    config.CUSTOM_SPEED_METER, custom = enabled, enabled
                    for _, mech in ipairs({false, true}) do
                        manual, sounds, engaged = mech, {}, true
                        config.BACKGROUND_OPACITY_BOOST = mech and 0 or 2
                        hud:storeScaledValues()
                        driveFault.breakdownProgress = 0.74999
                        motorState = 2
                        render(0, true, true)
                        local lamps = hud.analogLamps
                        for _, icon in ipairs({hud.airRestrictionIcon, lamps.brakes, lamps.threshing, lamps.harvestDrive,
                                not mech and lamps.transmission or nil}) do
                            assert(wasRendered(icon))
                            for channel = 1, 4 do
                                assert(icon.color[channel] == lamps.battery.color[channel], "uniform lamp check colour")
                            end
                        end
                        assert(#sounds == 0, "lamp check is silent")
                        g_time, motorState = g_time + config.SEGMENT_CHECK_MS + 1, MotorState.ON
                        render(0.24999, false, false)
                        sounds = {}
                        render(0.25, true, false)
                        spec.harvestState.isProcessing = false
                        render(0.25, false, false)
                        spec.harvestState.isProcessing = true
                        render(0.74999, true, false)
                        assert(#sounds == 1 and sounds[1] == "vehicle.clusterWarning")
                        driveFault.breakdownProgress = 0.75
                        render(0.75, "red", true)
                        g_time = g_time + config.THRESHING_BLINK_MS
                        render(0.99999, "red", true)
                        assert(#sounds == 2 and sounds[2] == "vehicle.clusterCritical", "one highest-priority alarm")
                        spec.harvestState.isProcessing, engaged = false, false
                        render(0.75, false, false)
                        spec.harvestState.isProcessing, engaged = true, true
                        render(0.75, "red", true)
                        render(1, "red", true)
                        g_time = g_time + config.THRESHING_BLINK_MS
                        render(1, false, true)
                        assert(#sounds == 2, "no repeat on restart of intake or red blink")
                        driveFault.breakdownProgress = 0
                        render(0, false, false)
                        spec.harvestState.isProcessing = false
                        driveFault.breakdownProgress = 0.75
                        render(0, false, true)
                        assert(#sounds == 3 and sounds[3] == "vehicle.clusterWarning")
                        driveFault.breakdownProgress, engaged = 1, false
                        render(1, "red", "red")
                        g_time = g_time + config.THRESHING_BLINK_MS
                        render(1, false, false)
                        assert(#sounds == 4 and sounds[4] == "vehicle.clusterCritical")
                        spec.instrumentsOff = true
                        render(1, false, false)
                        spec.instrumentsOff, spec.harvestState.isProcessing = false, true
                    end
                end
            end
            local hydraulics = spec.hydraulicReadings
            local function checkThroughput()
                local state = spec.harvestState
                engaged, driveFault.breakdownProgress = true, 0
                spec.hydraulicReadings = {}
                spec.instrumentsOff = true
                render(0, nil, false)
                spec.instrumentsOff, motorState, sounds = false, 2, {}
                render(0, nil, true)
                local flow = hud.analogGauges[4]
                assert(flow.id == "throughput" and flow.value == 888 and flow.lcdFrame == 21 and #sounds == 0)
                assert(flow.icon.name:match("colorSymbols%.dds$"))
                assert(hud.analogGauges[5].id == "battery" and hud.analogGauges[6].id == "hydraulicTemperature")
                assert(wasRendered(hud.analogLamps.transmission) == not manual)
                motorState, g_time = MotorState.ON, g_time + config.SEGMENT_CHECK_MS + 1
                render(0, nil, false)
                sounds = {}
                for _, reading in ipairs({{30, 1, 0, 10}, {26, 0.867, 1, 20}, {21, 0.70, 2, 29},
                        {125.6, 1, 0, 10}, {5.4, 1, 0, 10}, {0, 0, 0, 0}}) do
                    state.throughputTph, state.harvestEfficiency, state.lossStage = reading[1], reading[2], reading[3]
                    render(0, nil, false)
                    assert(flow.unit == "tph" and flow.value == math.floor(reading[1] * 10 + 0.5))
                    assert(flow.lcdFrame == reading[4] and wasRendered(flow.point) and wasRendered(flow.suffix))
                    assert(flow.count == (reading[1] >= 100 and 4 or reading[1] >= 10 and 3 or 2))
                    assert(flow.icon.x + flow.icon.width < flow.digits[flow.count].x, "rate clears the drum icon")
                    assert(flow.digits[1].x + flow.digits[1].width < flow.suffix.x)
                end
                assert(#sounds == 0, "loss bar does not announce a mechanical failure")
                driveFault.breakdownProgress = 0.75
                render(0, nil, true)
                assert(#sounds == 1 and sounds[1] == "vehicle.clusterColorWarning")
                driveFault.breakdownProgress, engaged = 1, false
                state.throughputTph, state.harvestEfficiency = 22, 1
                render(1, nil, true)
                assert(flow.value == 0 and flow.lcdFrame == 0 and flow.icon.color[1] == ADS_VehiclePerformance.COLORS.CRITICAL[1])
                g_time = g_time + config.THRESHING_BLINK_MS
                render(1, nil, false)
                assert(flow.icon.color[1] ~= ADS_VehiclePerformance.COLORS.CRITICAL[1] and #sounds == 2)
                assert(sounds[2] == "vehicle.clusterColorCritical")
                spec.hydraulicReadings = nil
                render(1, nil, false)
                assert(#hud.analogGauges == 5 and hud.analogGauges[4].id == "throughput")
                spec.instrumentsOff = true
                render(1, nil, false)
                assert(not wasRendered(flow.icon) and not wasRendered(flow.digits[1]))
                spec.instrumentsOff = false
            end
            for _, yr in ipairs({2006, 2010}) do
                spec.year = yr
                for _, enabled in ipairs({true, false}) do
                    config.CUSTOM_SPEED_METER, custom = enabled, enabled
                    for _, mech in ipairs({false, true}) do
                        manual = mech
                        config.BACKGROUND_OPACITY_BOOST = mech and 0 or 2
                        hud:storeScaledValues()
                        checkThroughput()
                    end
                end
            end
            for _, item in ipairs({
                    {"forageChopping", "FORAGE_CHOPPING_UNIT_FAILURE"},
                    {"rootCropCleaning", "ROOT_CROP_CLEANING_UNIT_FAILURE"},
                    {"vegetableHarvesting", "VEGETABLE_HARVESTING_UNIT_FAILURE"},
                    {"sugarcaneChopping", "SUGARCANE_CHOPPING_UNIT_FAILURE"},
                    {"vineShaking", "VINE_SHAKING_UNIT_FAILURE"},
                    {"cottonPicking", "COTTON_PICKING_INTERNAL_FAILURE"}}) do
                spec.adsVehicleCapabilities.harvestProfile.processing = item[1]
                spec.activeBreakdowns = {[item[2]] = fault, HARVEST_DRIVE_FAILURE = driveFault}
                for _, enabled in ipairs({true, false}) do
                    config.CUSTOM_SPEED_METER, custom = enabled, enabled
                    config.BACKGROUND_OPACITY_BOOST = enabled and 0 or 2
                    hud:storeScaledValues()
                    spec.year, manual, engaged, driveFault.breakdownProgress = 1971, false, true, 0.75
                    render(0.25, true)
                    spec.year = 1985
                    render(0.25, true, true)
                    spec.year = 2005
                    render(0.75, "red", true)
                    spec.year = 2010
                    checkThroughput()
                end
            end
            spec.adsVehicleCapabilities.harvestProfile.processing = "threshingSeparation"
            spec.hydraulicReadings = hydraulics
            vehicle.getIsTurnedOn, ADS_Audio = switch, audio
            spec.activeBreakdowns = {}
            spec.year, spec.dashboardIndex, manual = 2021, styles.color, false
            render(0, nil, true)
            g_time = g_time + config.SEGMENT_CHECK_MS + 1
            render(0, nil, false)
            assert(hud.analogGauges[4].id == "throughput", "personal 2006 preset on a newer combine")
            spec.adsVehicleCapabilities.harvestProfile.processing = "unknown"
            render(0, nil)
            assert(hud.analogGauges[4].id == "transmission", "unknown processor restores the thermometer")
            spec.adsVehicleCapabilities.harvestProfile.processing = "threshingSeparation"
            spec.year, spec.dashboardIndex = 2021, styles.lamps
            render(1, false)
            spec.adsVehicleCapabilities.harvestProfile.processing = "forageChopping"
            render(1, false)
            spec.adsVehicleCapabilities.harvestProfile.processing = "unknown"
            render(1, nil)
            spec.adsVehicleCapabilities, spec.harvestState, spec.activeBreakdowns = caps, activity, faults
            spec.year, spec.dashboardIndex, motorState, g_time, manual = year, index, state, time, gearbox
            config.CUSTOM_SPEED_METER, custom, spec.instrumentsOff = oldCustom, oldCustom, off
            config.BACKGROUND_OPACITY_BOOST = panel
            hud:storeScaledValues()
        end
        checkThreshingLamp()
        checkVintageLights(1959, "ivoryLights", styles.ivory)
        checkVintageLights(1960, "sectorLights", styles.sector)
        checkVintageLights(1971, "squareLights", styles.lamps)
        checkVintageLights(1980, "arrowLights", styles.four)
        checkVintageLights(1985, "rockerLights", styles.bars)
        checkVintageLights(1990, "rockerLights", styles.lcd)
        checkVintageLights(1995, "numericLights", styles.numeric)
        checkVintageLights(2000, "amberLights", styles.amber)
        checkVintageLights(2006, "colorLights", styles.color)
        -- The same segment overlay is drawn twice, first for the exterior lights,
        -- then for the gauge. Capture both positions before the second draw overwrites them.
        local function checkModernLights()
            local oldSymbols, oldLights = config.SHOW_LIGHT_SYMBOLS, vehicle.spec_lights
            local oldCustom, oldPanel = custom, config.BACKGROUND_OPACITY_BOOST
            local oldYear, oldIndex, oldOff = spec.year, spec.dashboardIndex, spec.instrumentsOff
            local oldConstants, oldTime, oldBits = Lights, getShaderTimeSec, bit32
            local phase = 0.05
            getShaderTimeSec = function() return phase end
            bit32 = {band = function(mask, bit) return math.floor(mask / bit) % 2 * bit end}
            Lights = {TURNLIGHT_LEFT = 1, TURNLIGHT_RIGHT = 2, TURNLIGHT_HAZARD = 3,
                LIGHT_TYPE_DEFAULT = 0, LIGHT_TYPE_WORK_FRONT = 1, LIGHT_TYPE_WORK_BACK = 2, LIGHT_TYPE_HIGHBEAM = 3}
            local lights = {}
            vehicle.spec_lights, config.SHOW_LIGHT_SYMBOLS = lights, true
            local strip, symbols = hud.lightExtensionPanel, hud.lightSymbols
            local function render()
                meter.speedTextSize = 52/1080
                draws, texts, separatorDraws, backingDraws = {}, {}, {}, {}
                SpeedMeterDisplay.draw(meter)
                hud:drawDashboard()
            end
            local function checkLamps(pattern)
                for i, symbol in ipairs(symbols) do
                    local lit = pattern:sub(i, i) == "1"
                    local tint = lit and symbol.color or ADS_Hud.LIGHT_SYMBOLS.inactiveColor
                    assert(wasRendered(symbol.icon) and symbol.icon.renderAlpha == 1)
                    for j = 1, 3 do assert(symbol.icon.color[j] == tint[j], "wrong light " .. i) end
                end
                assert(wasRendered(hud.lightHalo) == (pattern:find("1") ~= nil))
            end
            for _, year in ipairs({2011, 2016, 2021}) do
                spec.year, spec.dashboardIndex, spec.instrumentsOff = year, 1, false
                hud:storeScaledValues()
                local cells = year == 2011 and hud.matrixCluster.segments
                    or year == 2016 and hud.digitalCluster.segments or hud.dashboardSegments
                local panel = year == 2011 and hud.digitalPanel
                    or year == 2016 and hud.digitalCluster.panel or hud.speedMeterExtensionPanel
                for _, enabled in ipairs({true, false}) do
                    config.CUSTOM_SPEED_METER, custom = enabled, enabled
                    phase, lights.turnLightState, lights.lightsTypesMask, lights.beaconLightsActive = 0.05, 1, 13, true
                    for _, boost in ipairs({0, 2}) do
                        config.BACKGROUND_OPACITY_BOOST = boost
                        cells[1].segment.record = true
                        render()
                        cells[1].segment.record = nil
                        assert(wasRendered(speedBg) == not enabled and wasRendered(strip) and wasRendered(panel))
                        assert(strip.renderAlpha == panel.renderAlpha and math.abs(strip.renderAlpha - ADS_Hud.getBoostedAlpha(0.58, boost)) < 1e-8)
                        assert(math.abs(strip.x - ADS_Hud.getSpeedMeterLeftEdge(meter)) < 1e-8)
                        assert(strip.y == panel.y and strip.height == panel.height)
                        assert(strip.uvs[1] == (year == 2011 and 328 or year == 2016 and 140 or 0))
                        assert(strip.color[1] == 1)
                        assert(math.abs(strip.width * 1920 - 100) < 0.001)
                        local rules = 0
                        for _, rule in ipairs(separatorDraws) do
                            if rule.x < panel.x then rules = rules + 1 end
                        end
                        if year == 2021 then
                            assert(rules == 8, "turn signals need both outer dividers on the modern strip")
                            for i = 1, 8 do
                                local main, light = separatorDraws[i], separatorDraws[i + 8]
                                assert(light.y == main.y and math.abs(main.x - light.x - 48/1920) < 1e-8)
                                assert(light.x + light.width < main.x, "rules leave the instrument arc clear")
                            end
                        else
                            assert(rules == 6, "framed light strips retain their six inner dividers")
                        end
                        assert(#backingDraws == 2 and math.abs(backingDraws[2][1] - backingDraws[1][1] - 48/1920) < 1e-8)
                        for i, symbol in ipairs(symbols) do
                            local dx = (symbol.icon.x + symbol.icon.width / 2 - cx) * 1920
                            local dy = (symbol.icon.y + symbol.icon.height / 2 - cy) * 1080
                            assert(symbol.segment == cells[i].segment and math.abs(dy - (4 - i) * 220/7) < 1e-5)
                            assert(math.abs(dx + math.sqrt(188^2 - dy^2) + 19) < 1)
                        end
                        checkLamps("1010110")
                    end
                    -- No sound sample and no repetition counter. Both hazard arrows
                    -- must still blink together, without flashing the work lights.
                    lights.turnLightState, lights.lightsTypesMask, lights.beaconLightsActive = 3, 3, false
                    render()
                    checkLamps("1101001")
                    phase = 0.5
                    render()
                    checkLamps("0101000")
                    phase, lights.turnLightState, lights.lightsTypesMask = 0.9, 2, 0
                    render()
                    checkLamps("0000001")
                    lights.turnLightState = 0
                    render()
                    checkLamps("0000000")
                end
            end
            do
                local capabilities = spec.adsVehicleCapabilities
                local function getRenderedLightOrder()
                    local icons = {}
                    for _, symbol in ipairs(symbols) do
                        if wasRendered(symbol.icon) then icons[#icons + 1] = symbol.icon end
                    end
                    table.sort(icons, function(a, b) return a.y + a.height / 2 > b.y + b.height / 2 end)
                    local names = {}
                    for i, icon in ipairs(icons) do names[i] = icon.name:match("[^.]+$") end
                    return table.concat(names, " ")
                end
                local function checkRoadLights(kind, front, rear, beacon, expected)
                    spec.adsVehicleCapabilities = {resolvedVehicleType = kind}
                    vehicle.spec_lights = {
                        turnLightState = Lights.TURNLIGHT_HAZARD,
                        lightsTypesMask = 15,
                        lightStates = {{0}, front and {0, 1} or {0}, rear and {0, 2} or {0}},
                        beaconLights = beacon and {{}} or nil,
                        beaconLightsActive = beacon
                    }
                    render()
                    local actual = getRenderedLightOrder()
                    assert(actual == expected, kind .. " light order on " .. spec.year .. " (" .. actual .. ")")
                    local strips = ADS_Hud.SPEEDMETER_EXTENSION.arcStrips
                    local pattern = spec.year < 2016 and strips.blocks or spec.year < 2021 and strips.bevel or strips.solid
                    if not config.ROTATE_DASHBOARD_ARCS then
                        pattern = spec.year < 2016 and strips.solid or spec.year < 2021 and strips.blocks or strips.bevel
                    end
                    for _, band in ipairs({hud.roadLights, hud.activeRoadGauges}) do
                        local u = #band.order == 7 and pattern.fixedU or pattern.roadU
                        for i = 1, #band.order do
                            local segment = band.segments[i].segment
                            assert(wasRendered(segment) and segment.name:find("dashboardArcVariants.dds", 1, true))
                            assert(segment.uvs[1] == u and segment.uvs[3] == 96,
                                kind .. " matches the tractor arc style on " .. spec.year)
                        end
                    end
                end
                local function lightIsOn(index)
                    local symbol = symbols[index]
                    for i = 1, 3 do
                        if symbol.icon.color[i] ~= symbol.color[i] then return false end
                    end
                    return true
                end
                local base = "blink_left low high"
                for _, year in ipairs({2011, 2015, 2016, 2020, 2021}) do
                    spec.year = year
                    checkRoadLights("car", true, true, true, base .. " blink_right")
                    checkRoadLights("carFillable", true, true, true, base .. " blink_right")
                    checkRoadLights("truck", false, false, false, base .. " blink_right")
                    checkRoadLights("truck", true, false, false, base .. " work_front blink_right")
                    checkRoadLights("truck", false, true, false, base .. " work_back blink_right")
                    checkRoadLights("truck", false, false, true, base .. " beacon blink_right")
                    checkRoadLights("truck", false, true, true, base .. " work_back beacon blink_right")
                    local fitted = base .. " work_front work_back beacon blink_right"
                    checkRoadLights("truck", true, true, true, fitted)
                    assert(lightIsOn(4) and lightIsOn(5) and lightIsOn(6), "all fitted truck lights can turn on")
                    vehicle.spec_lights.lightsTypesMask, vehicle.spec_lights.beaconLightsActive = 2, false
                    render()
                    assert(lightIsOn(4) and not lightIsOn(5) and not lightIsOn(6), "front work light switches independently")
                    vehicle.spec_lights.lightsTypesMask, vehicle.spec_lights.beaconLightsActive = 0, false
                    render()
                    assert(getRenderedLightOrder() == fitted and not lightIsOn(4) and not lightIsOn(5) and not lightIsOn(6),
                        "fitted truck lights stay visible while off on " .. year)
                end
                local brand, known, lightStyle = vehicle.brand, spec.isYearKnown, spec.lightSymbolIndex
                for name, key in pairs({JOHNDEERE = "johnDeereShield", FENDT = "fendtLogo", CLAAS = "claasLogo", CASEIH = "caseIHLogo",
                    NEWHOLLAND = "newHollandLogo", MASSEYFERGUSON = "masseyFergusonLogo", VALTRA = "valtraLogo",
                    DEUTZFAHR = "deutzFahrLogo", KUBOTA = "kubotaLogo", JCB = "jcbLogo"}) do
                    vehicle.brand, spec.isYearKnown, spec.lightSymbolIndex = {name = name}, true, styles.auto
                    spec.hudBrandName = nil
                    for _, lamps in ipairs({
                        {false, false, false, ""}, {true, false, false, " work_front"},
                        {false, true, false, " work_front"}, {false, false, true, " beacon"},
                        {true, true, true, " work_front beacon"}
                    }) do
                        spec.adsVehicleCapabilities = {resolvedVehicleType = "truck"}
                        vehicle.spec_lights = {lightStates = {{0, lamps[1] and 1 or 0, lamps[2] and 2 or 0}},
                            beaconLights = lamps[3] and {{}} or nil}
                        for _, mask in ipairs({0, 2, 4, 6}) do
                            vehicle.spec_lights.lightsTypesMask = mask
                            render()
                            assert(getRenderedLightOrder() == base .. lamps[4] .. " blink_right")
                            local logo = hud[key]
                            assert(wasRendered(logo))
                            if name == "NEWHOLLAND" then
                                local leaf = hud.newHollandLeaf
                                assert(wasRendered(leaf) and leaf.y > logo.y + logo.height)
                                assert(math.abs(logo.x + logo.width / 2 - leaf.x - leaf.width / 2) < 1e-6)
                                assert(logo.y < cy and leaf.y + leaf.height > cy)
                            else
                                assert(math.abs(logo.y + logo.height / 2 - cy) < 1e-6)
                            end
                            if lamps[1] or lamps[2] then assert(lightIsOn(4) == (mask ~= 0)) end
                        end
                    end
                end
                vehicle.brand, spec.isYearKnown, spec.lightSymbolIndex = brand, known, lightStyle
                spec.hudBrandName = nil
                spec.adsVehicleCapabilities, vehicle.spec_lights = capabilities, lights
            end
            -- The strip selects its own masks and dividers on a
            -- mechanical panel, even when the centre is fully digital.
            spec.dashboardIndex, spec.year = styles.ivory, 2006
            config.CUSTOM_SPEED_METER, custom, config.SPEED_METER_STYLE = true, true, styles.modern
            hud:storeScaledValues()
            local oldStyle = config.LIGHT_SYMBOL_STYLE
            for choice, index in ipairs(ADS_Config.HUD_LIGHT_STYLES) do
                if index >= styles.matrix and index <= styles.modern then
                    config.LIGHT_SYMBOL_STYLE = choice
                    render()
                    local cells = index == styles.matrix and hud.matrixCluster.segments
                        or index == styles.framed and hud.digitalCluster.segments or hud.modernSegments
                    assert(symbols[1].segment == cells[1].segment and wasRendered(symbols[1].icon))
                    assert(strip.renderAlpha == hud.analogPanel.renderAlpha and wasRendered(hud.speedMeterSkins.modern.face))
                    assert(strip.uvs[1] == (index == styles.matrix and 328 or index == styles.framed and 140 or 0))
                    assert(wasRendered(hud.serviceDrums.frame) and meter.adsDigitalDial == nil)
                    local rules = 0
                    for _, line in ipairs(separatorDraws) do
                        if line.x < cx - 130/1920 then rules = rules + 1 end
                    end
                    assert(rules == (index == styles.modern and 8 or 6))
                end
            end
            spec.year, spec.dashboardIndex = 2021, 1
            config.LIGHT_SYMBOL_STYLE, config.SPEED_METER_STYLE = oldStyle, 1
            -- Switch between forced, suppressed and inherited skins without rebuilding the HUD.
            config.CUSTOM_SPEED_METER, config.SHOW_LIGHT_SYMBOLS, custom = false, false, true
            spec.speedMeterIndex, spec.lightSymbolIndex = styles.sector, styles.amber
            render()
            assert(wasRendered(hud.speedMeterSkins.sector.dial.needle) and not wasRendered(speedBg))
            assert(wasRendered(hud.amberLights.panel) and not wasRendered(strip))
            assert(hud.amberLights.panel.renderAlpha == hud.speedMeterExtensionPanel.renderAlpha)
            config.CUSTOM_SPEED_METER, config.SHOW_LIGHT_SYMBOLS, custom = true, true, false
            spec.speedMeterIndex, spec.lightSymbolIndex = 0, 0
            render()
            assert(wasRendered(speedBg) and not wasRendered(strip) and not wasRendered(hud.amberLights.panel))
            local function checkHudCommands()
                local registered = {}
                local previousCommands, previousCallback = AdvancedDamageSystem.ConsoleCommands, ADS_DebugPanel.onVehicleChanged
                function addConsoleCommand(name, _, handler, commands)
                    registered[name] = function(...) return commands[handler](commands, ...) end
                end
                dofile("scripts/ADS_ConsoleCommands.lua")
                addConsoleCommand = nil
                local toggle, advance = registered.ads_toggleSpeedMeter, registered.ads_nextDashboardEra
                g_localPlayer = {getCurrentVehicle = function() return vehicle end}
                g_isDedicatedServer = true
                toggle()
                advance()
                assert(spec.hudPreview == nil)
                g_isDedicatedServer = nil
                electric = true
                toggle()
                assert(spec.hudPreview == nil)
                electric = false
                toggle()
                custom = true
                render()
                assert(wasRendered(hud.speedMeterSkins.modern.face) and not wasRendered(strip))
                toggle()
                custom = false
                render()
                assert(wasRendered(speedBg))

                -- Visit all brands after Modern, then wrap to the oldest panel.
                custom = true
                for step = 1, #ADS_Config.HUD_DASHBOARDS - 1 do
                    local i = 2 + (styles.modern - 2 + step) % (#ADS_Config.HUD_DASHBOARDS - 1)
                    advance()
                    render()
                    assert(ADS_Config.getDashboardIndex(spec) == i and ADS_Config.getLightSymbolIndex(spec) == i)
                    assert(wasRendered(hud.speedMeterSkins[ADS_Config.HUD_DASHBOARDS[i].id].face))
                    assert(spec.year == 2021 and spec.dashboardIndex == 1 and spec.speedMeterIndex == 0 and spec.lightSymbolIndex == 0)
                    if i == styles.amber then
                        toggle()
                        custom = false
                        render()
                        assert(wasRendered(speedBg) and wasRendered(hud.amberLights.panel) and wasRendered(hud.digitalPanel))
                        toggle()
                        custom = true
                        render()
                        assert(wasRendered(hud.speedMeterSkins.amber.face) and wasRendered(hud.amberLights.panel))
                    end
                end
                advance("reset")
                custom = false
                render()
                assert(wasRendered(speedBg) and not wasRendered(strip) and spec.hudPreview == nil)
                spec.dashboardIndex = styles.color
                -- The preview changes the era without giving an older tractor extra sensors.
                local oldYear, oldCaps, oldManual = spec.year, spec.adsVehicleCapabilities, manual
                spec.year, spec.adsVehicleCapabilities, manual = 1985, {resolvedVehicleType = "tractor"}, true
                custom = true
                for _, style in ipairs({styles.matrix, styles.framed, styles.modern}) do
                    advance()
                    render()
                    local rows, slots = hud.dashboardFrame.rows, hud.activeRoadGauges.slotOf
                    assert(ADS_Config.getDashboardIndex(spec) == style)
                    assert((hud.matrixDisplay and styles.matrix or hud.readingStyle) == style)
                    assert(hud.centeredReadings and #rows >= 4 and #rows < 7,
                        "console preview uses the selected era on a tractor with fewer than seven gauges")
                    assert(not slots.transmission and rows[slots.coolant].unit == "" and rows[slots.battery].unit == "")
                end
                spec.year, spec.adsVehicleCapabilities, manual = oldYear, oldCaps, oldManual
                ADS_DebugPanel.onVehicleChanged = function() end
                ADS_Hud.setVehicle({vehicle = vehicle}, nil)
                assert(ADS_Config.getDashboardIndex(spec) == styles.color and ADS_Config.getSpeedMeterIndex(spec) == 0)
                AdvancedDamageSystem.ConsoleCommands, ADS_DebugPanel.onVehicleChanged = previousCommands, previousCallback
                spec.dashboardIndex, g_localPlayer = 1, nil
                hud:storeScaledValues()
            end
            checkHudCommands()
            spec.speedMeterIndex, spec.lightSymbolIndex, custom = nil, nil, true
            render()
            assert(not wasRendered(speedBg) and wasRendered(strip) and wasRendered(hud.speedMeterSkins.modern.face))
            config.CUSTOM_SPEED_METER, custom = false, false
            spec.instrumentsOff, lights.lightsTypesMask = true, 15
            render()
            assert(not wasRendered(hud.lightHalo) and not wasRendered(symbols[1].icon))
            spec.instrumentsOff, config.SHOW_LIGHT_SYMBOLS = false, false
            render()
            assert(not wasRendered(strip) and not wasRendered(symbols[3].icon))
            config.SHOW_LIGHT_SYMBOLS, vehicle.spec_lights = true, nil
            render()
            assert(not wasRendered(strip) and not wasRendered(symbols[3].icon))
            config.SHOW_LIGHT_SYMBOLS, vehicle.spec_lights = oldSymbols, oldLights
            config.CUSTOM_SPEED_METER, custom = oldCustom, oldCustom
            config.BACKGROUND_OPACITY_BOOST = oldPanel
            spec.year, spec.dashboardIndex, spec.instrumentsOff = oldYear, oldIndex, oldOff
            Lights, getShaderTimeSec, bit32 = oldConstants, oldTime, oldBits
            meter.speedTextSize = 52/1080
        end
        checkModernLights()
        -- Reuse the native speedometer fixture for the optional DEF design.
        local function checkDefDashboard()
            local native, level, capacity, fallbacks = meter.nativeDraw, 6, 20, 0
            config.BACKGROUND_OPACITY_BOOST = ADS_Config.getHudOpacityBoost(0.60)
            local getPosition = meter.getPosition
            meter.getPosition = function() return capX, speedBg.y end
            local api = {
                DESIGNS = {}, currentDesignIndex = 1, activeDisplay = meter,
                TRIANGLE_LEFT_SIZE = {width = 8},
                getVehicleAdBlueLevelAndCapacity = function(v)
                    assert(v == vehicle)
                    return level, capacity
                end,
                getTriangleOffsets = function() return "floating" end,
                getHudHitBox = function() return 0.3 end,
                drawModernStyle = function() fallbacks = fallbacks + 1 end
            }
            for i = 1, 12 do api.DESIGNS[i] = {settings = {}} end
            api.DESIGNS[5].settings = {DESIGN_STYLE = "g_bar", SHOW_WARNING_TACHO_BACKGROUND = true}
            api.loadSavedPosition = function()
                api.currentDesignIndex = api.DESIGNS[13] and 13 or 1
            end
            meter.adBlueIconsInitialized, meter.admOverlaysOk, meter.customImage = true, true, {}
            meter.admOverlays = {icon = overlay("DEF icon"), banner = overlay("DEF empty")}
            meter.warningExtraImage = overlay("DEF arc")
            meter.warningExtraImage:setDimension(205/1920, 152/1080)
            meter.customImageOffsetX, meter.customImageOffsetY = -450/1920, 0
            meter.fuelBarScaleWidth = 21/1920
            dofile("scripts/compat/ADS_Compat.lua")
            dofile("scripts/compat/ADS_Compat_DefModPack.lua")
            local env = {SpeedMeterDisplayExt = api}
            local module = ADS_Compat_DefModPack
            g_isDedicatedServer = true
            assert(module.install(env) and #api.DESIGNS == 12)
            g_isDedicatedServer = nil
            assert(module.install(env) and module.install(env) and #api.DESIGNS == 13)
            assert(api.currentDesignIndex == 13 and api.DESIGNS[5].settings.SHOW_WARNING_TACHO_BACKGROUND)
            local expected = 26
            meter.nativeDraw = function(self)
                assert(math.abs(self.fuelBarScaleWidth*1920 - 21 - expected) < 1e-6)
                native(self)
                local x = self.fuelIcon.x - self.fuelIconOffsetX
                self.bar:setMiddlePart(nil, self.barMaxScaleWidth * 0.75, nil)
                self.bar:setPosition(x, cy-69/1080)
                self.bar:render()
            end
            local function render()
                draws, texts = {}, {}
                SpeedMeterDisplay.draw(meter)
                assert(meter.fuelBarScaleWidth == 21/1920 and meter.fuelOffsetX == -30/1920)
                if capacity > 0 then api.drawModernStyle(meter, level, capacity) end
            end
            g_time = g_time + ADS_Config.HUD.SEGMENT_CHECK_MS
            for i = styles.ivory, styles.modern do
                spec.dashboardIndex, config.SPEED_METER_STYLE = i, i
                local skin = hud.speedMeterSkins[ADS_Config.HUD_DASHBOARDS[i].id]
                backingDraws = {}
                skin.face.record, skin.strip.record, skin.cap.record = true, true, true
                render()
                local dial = skin.dial
                skin.face.record, skin.strip.record, skin.cap.record = nil, nil, nil
                checkBacking(dial.fuelX, cy, 0, "fuel socket")
                checkBacking(dial.fuelX + dial.defWidth, cy, 0, "DEF socket")
                checkBacking(dial.fuelX + dial.defWidth / 2, cy, skin.face.a, "between tanks")
                assert(dial.glass.renderAlpha == skin.face.a)
                assert(meter.adsDefDial == dial and not wasRendered(meter.admOverlays.icon))
                assert(math.abs((dial.glass.x - dial.fuelX)*1920 - 17) < 1e-6)
                assert(math.abs((dial.glass.x - capX)*1920 + 30) < 1e-6)
                assert(math.abs(dial.liquid.height*1080 - 118*0.3) < 1e-6)
                local count = 0
                for _, item in ipairs(draws) do if item == dial.glass then count = count + 1 end end
                assert(count == 2 and fallbacks == 0)
                hud:drawDashboard()
            end
            local oldBrand, previousYear, previousKnown = vehicle.brand, spec.year, spec.isYearKnown
            vehicle.brand, spec.year, spec.isYearKnown = {name = "JOHNDEERE"}, 2021, true
            ADS_Config.setModelHudStyles(spec, "auto", "auto", "auto")
            render()
            local deere = hud.speedMeterSkins.johnDeere.dial
            assert(meter.adsDefDial == deere and deere.signature == nil)
            assert(wasRendered(deere.fuelScale) and wasRendered(deere.fuelSymbol) and fallbacks == 0)
            assert(math.abs(deere.defWidth * 1920 - 26) < 1e-6)
            hud:drawDashboard()
            -- DEF shifts the tank slots horizontally but must leave the lamp reservation intact.
            local oldManual, oldCaps = manual, spec.adsVehicleCapabilities
            manual, spec.adsVehicleCapabilities = false, {resolvedVehicleType = "tractor"}
            ADS_Config.setModelHudStyles(spec, "color", "johnDeere", "off")
            render()
            hud:drawDashboard()
            assert(deere.rangeY == 54 and meter.adsDefDial == deere)
            assert(math.abs(meter.adsRightHeaderBottom - hud.analogLamps.colorHousing.y) < 1e-7)
            manual, spec.adsVehicleCapabilities = oldManual, oldCaps
            vehicle.brand, spec.year, spec.isYearKnown = oldBrand, previousYear, previousKnown
            ADS_Config.setModelHudStyles(spec, "modern", "hud", "hud")
            render()
            assert(meter.adsDefDial ~= deere and not meter.adsBrandedCenterY)
            hud:drawDashboard()
            local leftArrow, rightArrow = api.getTriangleOffsets()
            assert(api.getHudHitBox(meter) == -1 and math.abs(leftArrow.x - 416) < 1e-6
                and math.abs(rightArrow.x - 434) < 1e-6)
            level = 2
            render()
            assert(wasRendered(meter.warningExtraImage) and not wasRendered(meter.admOverlays.banner))
            level = 0
            render()
            assert(wasRendered(meter.admOverlays.banner) and not wasRendered(meter.admOverlays.icon))
            capacity, expected = 0, 0
            render()
            assert(not meter.adsDefDial and not wasRendered(meter.admOverlays.icon))
            capacity, level, api.currentDesignIndex = 20, 10, 5
            render()
            assert(fallbacks == 1 and api.getHudHitBox(meter) == 0.3 and api.getTriangleOffsets() == "floating")
            assert(meter.customImageOffsetX == -450/1920)
            meter.nativeDraw, meter.fuelBarScaleWidth = native, nil
            meter.getPosition = getPosition
            meter.adBlueIconsInitialized, meter.admOverlaysOk, meter.customImage = nil, nil, nil
            meter.admOverlays, meter.warningExtraImage = nil, nil
            meter.customImageOffsetX, meter.customImageOffsetY = nil, nil
        end
        checkDefDashboard()
        config.SPEED_METER_STYLE = 1
        -- The last classic layout was the six-row colour LCD. Returning to a
        -- mechanical panel must also clear the old hydraulic temperature row.
        spec.year, spec.dashboardIndex = 1980, 1
        vehicle.getServiceInterval = function() return 0 end
        config.BACKGROUND_OPACITY_BOOST = 2
        draws, backingDraws = {}, {}
        local face = hud.speedMeterSkins.four.face
        face.record = true
        SpeedMeterDisplay.draw(meter)
        face.record = nil
        hud:drawDashboard()
        assert(not hud.analogGauges[6] and not wasRendered(hud.serviceHousing))
        checkBacking(cx, cy + 36/1080, ADS_Hud.getBoostedAlpha(0.58, 2), "disabled service")
        meter.nativeDraw, meter.isVehicleDrawSafe, vehicle.rootVehicle = nil, nil, nil
        meter.repairIcon:setPosition(oldRepairX, oldRepairY)
        meter.sectionOffsetX, meter.sectionOffsetY = nil, nil
        meter.fuelOffsetX, meter.fuelOffsetY, meter.repairOffsetX = nil, nil, nil
        meter.repairIconOffsetX, meter.repairIconOffsetY, meter.repairBarOffsetX, meter.repairBarOffsetY = nil, nil, nil, nil
        meter.fuelIcon:setDimension(fuelWidth, fuelHeight)
        gear:setPosition(oldGearX, oldGearY)
        meter.adsFuelColumnX, meter.adsAnalogHeaders, meter.adsModernStatus = nil, false, nil
        meter.scalePixelToScreenHeight, getTextHeight = nil, oldHeight
        vehicle.getServiceInterval = oldInterval
        motorState, manual, g_i18n.getText, spec.fuelReadings = oldMotor, oldManual, oldGetText, oldReadings
        config.BACKGROUND_OPACITY_BOOST = oldLeft
        speedBg:setColor(nil, nil, nil, savedAlpha)
    end
    spec.dashboardIndex = dashboard
    meter.bar, meter.speedBgScale, meter.speedBgRight, meter.gearBg = oldBar, nil, nil, nil
    meter.fuelIcon:setPosition(oldFuelX, oldFuelY)
    meter.adsAnalogHeaders, meter.adsVintagePanel, meter.adsFuelHeader = false, false, false
    vehicle.getAIAutomaticSteeringState = nil
    vehicle.spec_motorized = nil
    vehicle.getOperatingTime, vehicle.getCruiseControlDisplayInfo = nil, nil
    g_i18n.getSpeed, g_i18n.getSpeedMeasuringUnit = oldSpeed, oldUnit
    spec.year, spec.isYearKnown, g_time = year, known, oldTime
    scale = oldScale
    meter.speedGaugeCenterOffsetX, meter.speedGaugeCenterOffsetY = oldX, oldY
    speedBg:setDimension(oldW, oldH)
    speedBg:setPosition(oldBgX, oldBgY)
    speedBg.adsOriginalRender = originalBgRender
end
g_time, motorState = 1000, 1; draw()
motorState = 3; draw()
checkSegments(ADS_VehiclePerformance.COLORS.WARNING, {true, true, true, true, true, true, true})
assert(wasRendered(hud.dashboardHalo), "lit icons get a halo")
motorState, g_time = 4, 4000
temperatureState = "WARNING"; draw()
checkSegments(ADS_VehiclePerformance.COLORS.WARNING, {[6] = true})
temperatureState = nil
for _, state in ipairs({1, 2, 3, 4}) do
    if state == 4 then g_time = 7000 end
    motorState = state; draw()
    checkIconColours((state == 2 or state == 3) and ADS_VehiclePerformance.COLORS.WARNING
        or ADS_Hud.DASHBOARD_ARC.inactiveColor)
end
-- The lamp test selects GENERAL and sweeps only the ring graphics; numeric
-- telemetry and its warning rules remain the real sensor values.
motorState = 1; draw()
g_time, motorState = 10000, 2; draw()
assert(statusText.text == "GENERAL" and wasRendered(hud.indicators.warning.icon), "startup tests GENERAL instead of oil")
assert(hud.dashboardStartupProgress == 0, "startup begins with empty rings")
local warningColor = ADS_VehiclePerformance.COLORS.WARNING
local savedVoltage = spec.systemVoltageV
spec.systemVoltageV = 11.5; draw()
for _, index in ipairs({2, 4, 6}) do
    for channel = 1, 4 do
        assert(texts[index].color[channel] == 1, "temperature digits stay white during the ignition check")
    end
end
for channel = 1, 4 do
    assert(texts[5].color[channel] == warningColor[channel], "low battery voltage stays orange during the ignition check")
end
spec.systemVoltageV = savedVoltage
g_time, motorState = 10000 + ADS_Hud.DASHBOARD_ARC.startupSweepDuration * 0.5, 3; draw()
assert(math.abs(hud.dashboardStartupProgress - 0.5) < 0.000001, "startup sweep reaches half scale at half its duration")
local flowGauge = hud.hydraulicIndicators.hydraulicFlow
assert(flowGauge.ringFrame == 24 and wasRendered(flowGauge.ringFill), "only the flow ring sweeps")
assert(flowGauge.ringFill.color[2] == ADS_VehiclePerformance.COLORS.WARNING[2], "test uses the ignition lamp colour")
assert(not wasRendered(hud.hydraulicIndicators.hydraulicPressure.ringFill))
do
    local savedDemand = sampleDemand
    sampleDemand = 15
    draw()
    assert(#demandTexts == 1 and demandTexts[1].text == "0.0", "the test never fabricates pump demand")
    sampleDemand = savedDemand
end
g_time = 10000 + math.ceil(ADS_Hud.DASHBOARD_ARC.startupSweepDuration); draw()
assert(hud.dashboardStartupProgress == 1 and hud.hydraulicIndicators.hydraulicFlow.ringFrame == 48,
    "startup fills the flow ring in the configured test duration")
motorState, g_time = 4, 13000; draw()
assert(hud.dashboardStartupProgress == nil and flowGauge.ringFrame == 24
    and texts[3].text == "3.5" and captions[7].text == "140 bar",
    "running engine restores actual readings and discards the test timer")
g_time, motorState = 14000, 2; draw()
assert(hud.dashboardStartupProgress == nil and texts[3].text == "0.0" and texts[7].text == "0.0"
    and captions[7].text == "0.0 bar", "a stall with ignition on stops the pump without rebooting the cluster")
motorState = 1; draw()
motorState = 2; draw()
assert(hud.dashboardStartupProgress == 0, "a fresh key cycle restarts the sweep")
g_time = 24000; draw()
assert(hud.dashboardStartupProgress == nil and #texts > 0, "holding ignition finishes one lamp check")
assert(statusText.text == "OIL" and statusText.color[2] == ADS_VehiclePerformance.COLORS.CRITICAL[2]
    and not activations.oil, "after the self-test, ignition alone gives a silent red oil warning")
draw()
assert(hud.dashboardStartupProgress == nil, "lamp check does not restart with the key held")
spec.instrumentsOff = true; draw()
assert(statusText == nil and #texts == 0 and not wasRendered(hud.dashboardHalo), "no electronic data without power")
motorState = 4; draw()
assert(#texts == 0 and #captions == 0, "engine alone cannot power instruments")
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
assert(texts[4].color[2] == ADS_VehiclePerformance.COLORS.WARNING[2], "hot transmission digits match the lamp")
spec.transmissionTemperature = 110; draw()
assert(hud.indicators.transmission.icon.color[1] == ADS_VehiclePerformance.COLORS.CRITICAL[1]
    and hud.indicators.transmission.icon.color[2] == ADS_VehiclePerformance.COLORS.CRITICAL[2]
    and hud.indicators.coolant.icon.color[2] == ADS_Hud.DASHBOARD_ARC.inactiveColor[2],
    "transmission overheat escalates to critical red on the transmission lamp at 110 C")
assert(texts[4].color[2] == ADS_VehiclePerformance.COLORS.CRITICAL[2], "critical transmission digits match the lamp")
spec.transmissionTemperature = 76
fahrenheit = true; draw()
assert(texts[2].text == "196" and texts[4].text == "169" and texts[6].text == "104",
    "all three temperatures respect the Fahrenheit preference")
assert(captions[2].text == "fahrenheit" and captions[4].text == "fahrenheit" and captions[6].text == "fahrenheit",
    "temperature captions follow Fahrenheit instead of claiming Celsius")
fahrenheit = false
for _, state in ipairs({"COOL", "WARNING", "CRITICAL"}) do
    temperatureState = state; draw()
    local expected = ADS_VehiclePerformance.COLORS[state]
    for channel = 1, 4 do
        assert(hud.hydraulicIndicators.hydraulicTemperature.icon.color[channel] == expected[channel],
            "hydraulic icon follows the temperature state")
        assert(texts[6].color[channel] == (state == "COOL" and 1 or expected[channel]),
            "hydraulic temperature digits follow hot colours and stay white when cold")
    end
end
highFlow, highPressure = true, true; draw()
assert(texts[7].color[2] == ADS_Hud.COLOR_HINT_WARNING[2], "delivered flow keeps its numeric warning")
do
    local savedPressure, savedDemand = samplePressure, sampleDemand
    samplePressure, sampleDemand = 210, 140
    motorState = 1
    for _, state in ipairs({"COOL", "WARNING", "CRITICAL"}) do
        temperatureState = state; draw()
        checkIconColours(ADS_Hud.DASHBOARD_ARC.inactiveColor)
        checkSegments(ADS_VehiclePerformance.COLORS.WARNING, {})
        assert(#texts == 7 and #captions == 7 and #demandTexts == 1 and maximums == 0)
        assert(statusText.text == "GENERAL" and wasRendered(hud.indicators.warning.icon)
            and not wasRendered(hud.dashboardStatusGlow), "powered key-off preview keeps the inactive GENERAL panel")
        assert(wasRendered(hud.hydraulicIndicators.hydraulicFlow.ring) and demandTexts[1].text == "0.0")
        for i, value in ipairs({"0.0", "91", "0.0", "76", "14.1", "40", "0.0"}) do
            local alpha = (i == 1 or i == 3 or i == 7) and 0.20 or 0.70
            if i < 7 then assert(captions[i].color[4] == ADS_Hud.DASHBOARD_ARC.captionColor[4]) end
            assert(texts[i].text == value and texts[i].color[4] == alpha, "dim preview of " .. value)
        end
        assert(not wasRendered(hud.hydraulicIndicators.hydraulicFlow.ringFill)
            and not wasRendered(hud.hydraulicIndicators.hydraulicPressure.ringFill), "pump rings go dark after shutdown")
    end
    spec.systemVoltageV = 0; draw()
    assert(#texts == 0 and #captions == 0 and #demandTexts == 0 and statusText == nil)
    spec.systemVoltageV = 11.5
    spec.instrumentsOff = true; draw()
    assert(#texts == 0 and #captions == 0, "instrument cutoff overrides the preview")
    fahrenheit = true; draw()
    assert(#texts == 0 and #captions == 0, "no unpowered Fahrenheit digits or units")
    spec.instrumentsOff = false; fahrenheit = true; draw()
    assert(texts[2].text == "196" and texts[6].text == "104" and hud.dashboardStartupProgress == nil)
    assert(texts[5].text == "11.5" and texts[5].color[2] == warningColor[2] and texts[5].color[4] == 0.70)
    spec.systemVoltageV, fahrenheit = savedVoltage, false
    motorState = 2; draw()
    assert(#texts == 7 and texts[1].color[4] == 1 and texts[2].color[4] == 1,
        "ignition restores the full cluster and normal brightness")
    samplePressure, sampleDemand = savedPressure, savedDemand
end
highFlow, highPressure = false, false
motorState = 3; draw()
checkIconColours(ADS_VehiclePerformance.COLORS.WARNING)
motorState = 4
ADS_Config.HUD.READINGS_REPLACE_UNLIT_LAMPS = true; draw()
assert(hud.indicators.engine.icon.visible and #texts == 7, "legacy compact preference does not hide inline icons")
manual = true; draw()
assert(#texts == 6 and texts[4].text == "14.1" and captions[4].text == "volts", "manual gearbox omits the transmission temperature")
manual = false; electric = true; draw()
assert(#texts == 2 and texts[1].text == "40°C", "electric vehicle keeps hydraulic instruments without combustion readings")
electric = false; spec.hydraulicReadings = nil; draw()
assert(#texts == 5, "missing hydraulic sample leaves no invented or stale readings")
for _, state in ipairs({1, 2, 3, 4}) do
    motorState = state
    for _, cutoff in ipairs({false, true}) do
        spec.instrumentsOff = cutoff
        draw()
        assert(#dotDraws == (cutoff and 0 or 2) and #captions == (cutoff and 0 or 5),
            "missing hydraulics leave dots only while powered")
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
do
    local previousTime = g_time
    spec.isYearKnown = true
    for _, year in ipairs({1971, 1936, 1971, 1939}) do
        spec.year = year
        draw()
        local face = hud.analogGauges[1].face
        local ivory = face.name:find("vintageGauges.dds", 1, true) ~= nil and face.uvs[2] == 0
        assert(wasRendered(face) and ivory == (year < 1960), "automatic panel after year change: " .. year)
    end
    spec.year = 1970
    spec.engineTemperature, spec.engineLubricationLevel, spec.systemVoltageV = 110, 1, 12
    spec.engineOilPressureBar = 1.5
    g_time = 100
    draw()
    hud:drawSpeedMeterExtension(meter)
    hud:drawSpeedMeterDepth(meter)
    local gauges = hud.analogGauges
    assert(#draws == 11 and #texts == 0 and wasRendered(hud.analogPanel)
        and wasRendered(hud.speedMeterDepth), "three analog gauges on the common surround")
    assert(gauges[1].position == 0.8 and gauges[2].position == 0.25 and gauges[3].position == 0.25)
    assert(gauges[1].needle.rotation < 0 and gauges[2].needle.rotation > 0)
    do
        assert(gauges[1].face.uvs[2] == 256 and gauges[1].needle.y < gauges[1].face.y)
        assert(math.abs(gauges[2].needle.rotation - math.rad(104 * 0.25)) < 0.00001)
        spec.year = 1959
        draw()
        assert(gauges[1].face.name:find("vintageGauges.dds", 1, true) and gauges[1].face.uvs[2] == 0)
        assert(gauges[1].needle.y == gauges[1].face.y and gauges[1].icon.color[1] < 0.1)
        assert(math.abs(gauges[2].needle.rotation - math.rad(164 * 0.25)) < 0.00001)
        assert(gauges[2].read({engineOilPressureBar = 3}) == 0.5, "3 bar is the centre of the printed scale")
        local oldElectrical, oldUnit = ADS_Electrical, fahrenheit
        ADS_Electrical, fahrenheit = {toDisplayVoltage = function(_, v) return 2 * v end}, true
        draw()
        assert(gauges[1].face.uvs[2] == 512 and gauges[2].face.uvs[2] == 0 and gauges[3].face.uvs[2] == 512)
        ADS_Electrical, fahrenheit, spec.year = oldElectrical, oldUnit, 1970
        draw()
        assert(gauges[1].face.uvs[2] == 256 and gauges[3].face.uvs[2] == 256)
    end
    assert(gauges[1].x == gauges[3].x and gauges[2].x < gauges[1].x)
    local function checkDialSpacing(diameter, gap)
        local face = ADS_Hud.SPEEDMETER_EXTENSION
        local px, py = hud:scalePixelValuesToScreenVector(1, 1)
        local r = diameter * 0.5
        for i, gauge in ipairs(gauges) do
            assert(math.abs(gauge.face.width / px - diameter) < 0.01)
            local x, y = gauge.x / px + r, gauge.y / py + r
            local orbit = math.sqrt(x * x + y * y)
            assert(math.abs(y) + r <= face.halfHeight - 5, "end dials clear the panel trim")
            assert(orbit + r <= face.outerRadius - 4 and orbit - r >= face.gaugeRadius + 3,
                "dial bezels fit between the two arcs")
            if i > 1 then
                local dx, dy = (gauge.x - gauges[i-1].x) / px, (gauge.y - gauges[i-1].y) / py
                assert(math.abs(math.sqrt(dx * dx + dy * dy) - diameter - gap) < 0.01,
                    "radial divider clearance between consecutive dials")
            end
        end
    end
    checkDialSpacing(61.2, 14)
    local function checkExtraAnalogPanel(year)
        local panel = hud.loaderAnalogPanel
        local x = (year >= 1960 and year < 1971 or year >= 1980) and 512 or 0
        local y = year >= 1971 and 512 or 0
        assert(wasRendered(panel) and not wasRendered(hud.analogPanel), "four-dial background for " .. year)
        local uvs = panel.uvs
        assert(uvs[1] == x and uvs[2] == y and uvs[3] == 384 and uvs[4] == 512,
            "matching four-dial relief for " .. year)
        assert(uvs.texW == 1024 and uvs.texH == 1024,
            "four-dial relief uses the complete atlas dimensions")
    end
    do
        local oldCaps, oldState, oldTime = spec.adsVehicleCapabilities, ADS_VehicleState, g_time
        local oldSwitch, oldMotor, oldIndex = vehicle.getIsTurnedOn, motorState, spec.dashboardIndex
        dofile("scripts/core/ADS_VehicleState.lua")
        local applying = true
        local params = {sprayFillLevel = 10, usagePerMin = 437.4}
        vehicle.getIsTurnedOn = function() return applying end
        vehicle.spec_sprayer = {workAreaParameters = params}
        spec.adsVehicleCapabilities = {isSelfPropelledSprayer = true}
        motorState = MotorState.ON
        spec.year = 1949
        draw()
        hud:drawSpeedMeterExtension(meter)
        assert(#gauges == 3 and wasRendered(hud.analogPanel) and hud.analogPanel.adsColumn == 0
            and not wasRendered(hud.loaderAnalogPanel), "no spray pressure before 1950")
        for _, year in ipairs({1950, 1959, 1960, 1970}) do
            spec.year, params.lastSprayTime = year, g_time
            draw()
            hud:drawSpeedMeterExtension(meter)
            local gauge = gauges[3]
            assert(#gauges == 4 and gauges[4].id == "battery")
            checkExtraAnalogPanel(year)
            assert(gauge.id == "sprayPressure" and wasRendered(gauge.icon) and wasRendered(gauge.needle))
            assert(gauge.icon.name:find("sprayPressure.dds", 1, true) and gauge.face.uvs[1] == 256)
            assert(gauge.face.uvs[2] == (year < 1960 and 0 or 256))
            assert(gauge.position == 0.5 and gauges[2].position == 0.25, "independent solution and oil pressures")
            checkDialSpacing(50, 9)
        end
        local gauge = gauges[3]
        params.usagePerMin = 218.7
        assert(ADS_VehicleState.getSprayPressureBar(vehicle) == 3, "fewer sections still hold pressure")
        params.usagePerMin = 0
        assert(ADS_VehicleState.getSprayPressureBar(vehicle) == 0, "no application at zero dose")
        params.usagePerMin, params.sprayFillLevel = 437.4, 0
        assert(ADS_VehicleState.getSprayPressureBar(vehicle) == 0, "empty source despite requested flow")
        params.sprayFillLevel, applying = 1, false
        assert(ADS_VehicleState.getSprayPressureBar(vehicle) == 0, "switch off overrides recent application")
        applying, g_time = true, g_time + ADS_Config.HUD.SPRAY_LINE_ACTIVE_MS
        assert(ADS_VehicleState.getSprayPressureBar(vehicle) == 0, "stale request after leaving work area")
        draw()
        local falling = gauge.position
        assert(falling > 0 and falling < 0.5, "damped return")
        g_time = g_time + 50
        params.lastSprayTime = g_time
        draw()
        assert(gauge.position > falling and gauge.position < 0.5, "damped recovery")
        local rising = gauge.position
        motorState, g_time = 1, g_time + 20
        draw()
        assert(gauge.position < rising and gauge.position > 0, "mechanical gauge settles after shutdown")
        spec.year, spec.dashboardIndex, motorState = 2018, ADS_Config.DASHBOARD_INDEX.ivory, MotorState.ON
        draw()
        hud:drawSpeedMeterExtension(meter)
        assert(gauges[3] == gauge and gauge.face.uvs[2] == 0, "manual selection follows the panel year")
        checkExtraAnalogPanel(1959)
        local oldManual, oldTemperature = manual, spec.transmissionTemperature
        spec.dashboardIndex, manual, spec.transmissionTemperature = ADS_Config.DASHBOARD_INDEX.lamps, false, 110
        spec.adsVehicleCapabilities.usesLoaderDashboard = true
        draw()
        hud:drawSpeedMeterExtension(meter)
        checkExtraAnalogPanel(1971)
        local pressure = gauges[3]
        assert(pressure.id == "sprayPressure" and pressure ~= gauge and pressure.position == 0.5)
        assert(pressure.face.name:find("analogGauges.dds", 1, true) and pressure.face.uvs[1] == 256
            and pressure.face.uvs[2] == 0 and pressure.needle.rotation == 0, "coloured dial centres at 3 bar")
        spec.dashboardIndex = oldIndex
        for _, year in ipairs({1971, 1979}) do
            for _, gearboxManual in ipairs({true, false}) do
                spec.year, manual = year, gearboxManual
                draw()
                hud:drawSpeedMeterExtension(meter)
                assert(#gauges == 4 and gauges[3] == pressure and gauges[4].id == "battery")
                assert(wasRendered(pressure.icon) and wasRendered(pressure.needle))
                checkExtraAnalogPanel(year)
                assert(wasRendered(hud.analogLamps.transmission) == not manual, "gearbox keeps its own lamp")
                assert(pressure.icon.color[1] == 1 and pressure.icon.color[2] == 1, "hot gearbox leaves nozzle white")
                checkDialSpacing(50, 9)
            end
        end
        local green = ADS_Hud.COLOR_GAME_GREEN
        for _, year in ipairs({1980, 1984}) do
            spec.year = year
            draw()
            hud:drawSpeedMeterExtension(meter)
            assert(#gauges == 4 and gauges[3] == pressure and wasRendered(pressure.needle))
            assert(pressure.icon.color[1] == green[1] and pressure.position == 0.5)
            assert(wasRendered(hud.analogLamps.transmission))
            checkExtraAnalogPanel(year)
            checkDialSpacing(50, 9)
        end
        local oldAudio, oldCoolant, buzzes = ADS_Audio, spec.engineTemperature, 0
        ADS_Audio = {play = function(owner, sound)
            assert(owner == vehicle and sound == "vehicle.clusterBuzzer")
            buzzes = buzzes + 1
        end}
        spec.year, spec.engineTemperature, spec.transmissionTemperature = 1985, 87, 62
        draw()
        hud:drawSpeedMeterExtension(meter)
        assert(#gauges == 4 and gauges[3] == pressure and wasRendered(pressure.bar) and not wasRendered(pressure.needle))
        assert(wasRendered(hud.barsLegends.sprayPressure) and hud.barsLegends.sprayPressure.uvs[2] == 196
            and not wasRendered(hud.barsLegends.transmission), "SPRAY replaces TRANS above the pressure bar")
        assert(pressure.frame == 5 and pressure.bar.uvs[1] == gauges[2].bar.uvs[1])
        assert(wasRendered(hud.earlyDigitalPanel) and not wasRendered(hud.loaderAnalogPanel)
            and hud.earlyDigitalPanel.adsTile == 0 and pressure.icon.color[1] == green[1])
        params.usagePerMin = 0
        draw()
        assert(pressure.frame == 0 and pressure.icon.color[1] == green[1], "enabled sprayer without delivery")
        applying = false
        draw()
        assert(pressure.frame == 0 and pressure.icon.color[1] == 1 and buzzes == 0, "switch off is silent")
        applying, params.usagePerMin, spec.year, spec.transmissionTemperature = true, 218.7, 1989, 110
        draw()
        draw()
        assert(buzzes == 1 and pressure.frame == 5 and pressure.icon.color[1] == green[1],
            "gearbox overheat still sounds once without a gearbox bar")
        manual = true
        draw()
        hud:drawSpeedMeterExtension(meter)
        assert(not wasRendered(hud.analogLamps.transmission) and wasRendered(pressure.bar)
            and hud.earlyDigitalPanel.adsTile == 0 and #gauges == 4)
        ADS_Audio, spec.engineTemperature = oldAudio, oldCoolant
        spec.adsVehicleCapabilities.usesLoaderDashboard = nil
        local oldHydraulics, oldConsumables = ADS_Hydraulic, ADS_Consumables
        local oldTank, oldLights = spec.hydraulicOilTemperature, vehicle.spec_lights
        local pump = true
        ADS_Hydraulic = {}
        dofile("scripts/core/ADS_Hydraulic.lua")
        ADS_Hydraulic.hasWorkHydraulics = function() return pump end
        ADS_Consumables = {getHydraulicOilKey = function() return "hydraulicOil" end}
        spec.transmissionTemperature, spec.hydraulicOilTemperature = 60, 64
        vehicle.spec_lights = {lightsTypesMask = 0, maxLightStateMask = 15}
        for _, year in ipairs({1990, 1994, 1995, 1999, 1990}) do
            local numeric = year >= 1995
            spec.year, manual, params.lastSprayTime, params.usagePerMin = year, false, g_time, 437.4
            draw()
            hud:drawSpeedMeterExtension(meter)
            local window, lamps = gauges[3], hud.analogLamps
            assert(#gauges == 5 and window == hud.sprayLcd and gauges[4].id == "hydraulicTemperature")
            assert(not hud.activeGaugeLegends, "five-window sprayers have no printed legends")
            assert(gauges[5].id == "battery" and gauges[2].id == (numeric and "coolant" or "oil"))
            assert(wasRendered(window.icon) and window.icon.color[1] < 0.1 and not wasRendered(pressure.icon))
            assert(window.icon.name:find(numeric and "numericSymbols.dds" or "sprayPressure.dds", 1, true))
            assert(window.flow.value == 437 and window.lcdFrame == (numeric and 22 or 5))
            assert(wasRendered(lamps.transmission) and wasRendered(lamps.oil) == numeric)
            if numeric then
                assert(window.pressure.value == 30 and gauges[4].value == 64 and wasRendered(lamps.numericHousing) and lamps.numericHousing.atlasSlot == 5)
                assert(not wasRendered(hud.numericInstruments.oil.icon) and hud.earlyDigitalPanel.adsTile == 2)
            else
                assert(hud.sprayLcdPanel.adsTile == 5 and wasRendered(hud.sprayLcdPanel))
            end
            vehicle.spec_lights.lightsTypesMask, params.usagePerMin = 1, 1200
            draw()
            assert(window.lcdFrame == (numeric and 23 or 16) and window.flow.count == 4)
            assert(window.flow.digits[4].x >= window.icon.x + window.icon.width, "flow clears the nozzle")
            vehicle.spec_lights.lightsTypesMask, applying = 0, false
            draw()
            assert(window.flow.value == 0 and window.flow.count == 1)
            if numeric then assert(window.pressure.value == 0) else assert(window.lcdFrame == 0) end
            applying = true
        end
        spec.year, manual, pump = 1990, true, false
        draw()
        hud:drawSpeedMeterExtension(meter)
        assert(#gauges == 4 and gauges[3] == hud.sprayLcd and hud.sprayLcdPanel.adsTile == 4)
        assert(wasRendered(hud.lcdLegends.coolant) and wasRendered(hud.lcdLegends.oil)
            and wasRendered(hud.lcdLegends.battery) and not hud.lcdLegends.sprayPressure,
            "L/H marks flank standalone icons only")
        spec.year = 1995
        draw()
        hud:drawSpeedMeterExtension(meter)
        assert(#gauges == 4 and gauges[4].id == "battery" and hud.earlyDigitalPanel.adsTile == 5)
        assert(wasRendered(hud.numericLegends.sprayPressure) and hud.numericLegends.sprayPressure.uvs[2] == 208)
        assert(not wasRendered(hud.lcdLegends.coolant), "1995 captions replace the earlier L/H marks")
        assert(not wasRendered(hud.numericLegends.transmission), "SPRAY replaces TRANS on the combined window")
        assert(not wasRendered(hud.analogLamps.transmission) and wasRendered(hud.analogLamps.oil))
        buzzes = 0
        ADS_Audio = {play = function(owner, sound)
            assert(owner == vehicle and sound == "vehicle.clusterDouble")
            buzzes = buzzes + 1
        end}
        serverOilPressure(0.6)
        draw()
        draw()
        assert(hud.analogLamps.oil.color[2] == ADS_VehiclePerformance.COLORS.CRITICAL[2] and buzzes == 1,
            "oil switch and one pressure alarm without headlights or a pressure gauge")
        serverOilPressure(1)
        draw()
        assert(hud.analogLamps.oil.color[2] == 0.6)
        spec.instrumentsOff = true
        draw()
        assert(not wasRendered(hud.sprayLcd.icon) and not wasRendered(hud.sprayLcd.flow.digits[1])
            and not wasRendered(hud.sprayLcd.pressure.digits[1]), "unpowered spray window")
        assert(wasRendered(hud.numericLegends.sprayPressure), "printed legends remain visible without power")
        spec.instrumentsOff = false
        local function checkSplitSprayer()
            local units, read = ADS_Config.HUD.UNIT_SYSTEM, ADS_VehicleState.getSprayPressureBar
            local reads = 0
            ADS_VehicleState.getSprayPressureBar = function(v)
                reads = reads + 1
                return read(v)
            end
            ADS_Audio, pump, manual = oldAudio, true, false
            spec.year = 2000
            draw()
            assert(gauges[3].value == 88 and gauges[4].value == 888, "spray LCD self-test after power loss")
            g_time = g_time + ADS_Config.HUD.SEGMENT_CHECK_MS + 1
            for _, year in ipairs({2000, 2005, 2006, 2010, 2000}) do
                spec.year, params.lastSprayTime, params.usagePerMin = year, g_time, 437.4
                ADS_Config.HUD.UNIT_SYSTEM, vehicle.spec_lights.lightsTypesMask, reads = 1, 0, 0
                draw()
                hud:drawSpeedMeterExtension(meter)
                local line, flow, lamps = gauges[3], gauges[4], hud.analogLamps
                assert(reads == 1 and #gauges == 6)
                local recessed = year < 2006
                assert(wasRendered(hud.loaderInversePanel) == recessed)
                assert(wasRendered(hud.digitalPanel) ~= recessed and (recessed or hud.digitalPanel.adsTile == 4))
                for _, gauge in ipairs(gauges) do
                    assert(gauge.lcdBar.width == hud:scalePixelToScreenWidth(recessed and 50 or 52)
                        and gauge.lcdBar.height == hud:scalePixelToScreenHeight(recessed and 5 or 6))
                end
                assert(gauges[1].id == "engine" and gauges[2].id == "coolant")
                assert(line.id == "sprayPressure" and line.value == 30 and line.unit == "bar" and line.lcdFrame == 5)
                assert(flow.id == "sprayFlow" and flow.value == 437 and flow.unit == "lpm" and flow.lcdFrame == 7)
                local atlas = recessed and "amberSymbols.dds" or "colorSymbols.dds"
                assert(flow.icon.name:find(atlas, 1, true) and wasRendered(flow.suffix))
                assert(line.icon.name:find(atlas, 1, true))
                assert(gauges[5].id == "battery" and gauges[6].id == "hydraulicTemperature" and gauges[6].value == 64)
                assert(wasRendered(lamps.oil) and wasRendered(lamps.transmission))
                assert((line.icon.color[1] == green[1]) == (year >= 2006))
                ADS_Config.HUD.UNIT_SYSTEM, vehicle.spec_lights.lightsTypesMask = 2, 1
                draw()
                assert(line.value == 44 and line.unit == "psi" and not wasRendered(line.point))
                assert(flow.value == 116 and flow.unit == "gpm" and flow.lcdFrame == 7 and flow.suffix.uvs[2] == 72)
                ADS_Config.HUD.UNIT_SYSTEM, params.usagePerMin = 1, 1200
                draw()
                assert(flow.count == 4 and flow.value == 1200 and flow.lcdFrame == 10)
                assert(flow.icon.x + flow.icon.width <= flow.digits[4].x and
                    flow.digits[1].x + flow.digits[1].width <= flow.suffix.x, "four-digit flow fits")
                params.usagePerMin = 218.7
                draw()
                assert(flow.value == 219 and flow.lcdFrame == 4 and line.value == 30 and wasRendered(line.point))
                params.sprayFillLevel = 0
                draw()
                assert(flow.value == 0 and line.value == 0 and flow.lcdFrame == 0 and line.lcdFrame == 0)
                assert((line.icon.color[1] == green[1]) == (year >= 2006), "switch stays on without delivery")
                applying, params.sprayFillLevel = false, 10
                draw()
                assert(line.icon.color[1] ~= green[1] and flow.value == 0 and line.value == 0)
                applying, vehicle.spec_lights.lightsTypesMask = true, 0
                serverOilPressure(0.6)
                draw()
                assert(activations.oil and lamps.oil.color[2] == ADS_VehiclePerformance.COLORS.CRITICAL[2])
                serverOilPressure(1)
                pump, manual = false, true
                draw()
                hud:drawSpeedMeterExtension(meter)
                assert(#gauges == 5 and gauges[5].id == "battery" and not wasRendered(lamps.transmission))
                assert(wasRendered(lamps.oil) and not activations.oil and hud.digitalPanel.adsTile == (year < 2006 and 0 or 2))
                pump, manual = true, false
            end
            ADS_Config.HUD.UNIT_SYSTEM, ADS_VehicleState.getSprayPressureBar = units, read
        end
        checkSplitSprayer()
        do
            local ecu, oldIndex = ADS_VehicleProfile.getHasElectronicEngineControl, spec.dashboardIndex
            local oldBar, sampled = spec.engineOilPressureBar, spec.engineOilPressureSampled
            local fitted = false
            ADS_VehicleProfile.getHasElectronicEngineControl = function() return fitted end
            spec.year, spec.engineOilPressureBar, spec.engineOilPressureSampled = 1985, 4.2, true
            params.lastSprayTime, params.usagePerMin = g_time, 437.4
            local styles = ADS_Config.DASHBOARD_INDEX
            for _, index in ipairs({styles.numeric, styles.amber, styles.color}) do
                spec.dashboardIndex, fitted = index, false
                draw()
                local oil, line = gauges[1], gauges[3]
                assert(oil.id == "oil" and wasRendered(oil.icon) and oil.iconY > gauges[2].iconY)
                assert(line.id == "sprayPressure" and wasRendered(line.icon) and wasRendered(hud.analogLamps.oil))
                if index == styles.numeric then
                    assert(line.flow.value == 437 and line.pressure.value == 30 and #gauges == 5)
                    assert(not wasRendered(hud.numericLegends.sprayPressure), "five-window sprayer stays unlabelled")
                    pump = false
                    draw()
                    assert(#gauges == 4 and wasRendered(hud.numericLegends.oil) and wasRendered(hud.numericLegends.sprayPressure))
                    fitted = true
                    draw()
                    assert(wasRendered(hud.numericLegends.engine) and not wasRendered(hud.numericLegends.oil),
                        "LOAD replaces OIL without a change in window count")
                    fitted, pump = false, true
                    draw()
                else
                    assert(line.value == 30 and gauges[4].value == 437 and #gauges == 6)
                end
                if index == styles.amber or index == styles.color then
                    assert(oil.value == 42 and oil.unit == "bar")
                else
                    assert(not oil.digits and oil.lcdFrame > 0 and oil.lcdFrame < 11)
                end
                serverOilPressure(0.6)
                draw()
                assert(hud.analogLamps.oil.color[2] == ADS_VehiclePerformance.COLORS.CRITICAL[2])
                serverOilPressure(1)
                fitted = true
                draw()
                assert(gauges[1].id == "engine" and not wasRendered(oil.icon) and gauges[3] == line)
            end
            ADS_VehicleProfile.getHasElectronicEngineControl, spec.dashboardIndex = ecu, oldIndex
            spec.engineOilPressureBar, spec.engineOilPressureSampled = oldBar, sampled
        end
        spec.year = 1995
        spec.adsVehicleCapabilities.isSelfPropelledSprayer = false
        manual = false
        draw()
        assert(#gauges == 5 and gauges[3].id == "oil" and gauges[4].id == "transmission"
            and not wasRendered(hud.analogLamps.oil), "return to standard oil gauge and lamp bank")
        ADS_Audio, motorState = oldAudio, oldMotor
        ADS_Hydraulic, ADS_Consumables = oldHydraulics, oldConsumables
        spec.hydraulicOilTemperature, vehicle.spec_lights = oldTank, oldLights
        manual, spec.transmissionTemperature = oldManual, oldTemperature
        spec.year, g_time = 1970, oldTime
        spec.adsVehicleCapabilities, ADS_VehicleState = oldCaps, oldState
        vehicle.getIsTurnedOn, vehicle.spec_sprayer = oldSwitch, nil
        draw()
    end
    do
        local oldCaps, oldConsumables = spec.adsVehicleCapabilities, ADS_Consumables
        local oldModule, oldManual = ADS_Hydraulic, manual
        ADS_Hydraulic = {}
        dofile("scripts/core/ADS_Hydraulic.lua")
        local oldTransmission, oldHydraulic = spec.transmissionTemperature, spec.hydraulicOilTemperature
        local oldElectrical, oldUnit = ADS_Electrical, fahrenheit
        local pump, separate = true, true
        ADS_Hydraulic.hasWorkHydraulics = function(v) return v == vehicle and pump end
        ADS_Consumables = {getHydraulicOilKey = function(v)
            assert(v == vehicle)
            return separate and "hydraulicOil" or "transmissionHydraulicOil"
        end}
        spec.adsVehicleCapabilities = {usesLoaderDashboard = true}
        spec.transmissionTemperature, spec.hydraulicOilTemperature, manual = 60, 100, true
        local previousSample, resolvePump = spec.hydraulicReadings, ADS_Hydraulic.resolvePump
        local relief = 180
        ADS_Hydraulic.resolvePump = function() return {relief = relief} end
        spec.hydraulicReadings = {pressure = 140}
        for _, year in ipairs({1960, 1965, 1970}) do
            spec.year = year
            draw()
            hud:drawSpeedMeterExtension(meter)
            assert(#gauges == 5 and gauges[5].id == "battery")
            local panel, pressure = hud.loaderSectorPanel, gauges[4]
            assert(wasRendered(panel) and not wasRendered(hud.loaderAnalogPanel) and not wasRendered(hud.analogPanel))
            assert(panel.a == hud.speedMeterExtensionPanel.a and panel.uvs[3] == 384 and panel.uvs[4] == 512)
            assert(pressure.id == "hydraulicPressure" and pressure.position == 0.7 and pressure.maxBar == 200)
            assert(pressure.face.name == panel.name and pressure.face.uvs[1] == 616)
            assert(wasRendered(pressure.needle) and wasRendered(pressure.icon))
            assert(math.abs(pressure.icon.rotation - math.rad(-41.6)) < 1e-6)
            assert(math.abs(pressure.icon.y - pressure.needle.y) < 1e-8, "mark and needle share the same pivot")
            assert(gauges[3].id == "hydraulicTemperature" and wasRendered(gauges[3].needle))
            assert(gauges[3].face.uvs[1] == 768 and gauges[3].face.uvs[2] == 512)
            assert(gauges[3].icon.uvs[1] == 64 and gauges[3].icon.uvs[2] == 64)
            assert(gauges[3].position == 0.8, "manual loader reads the separate oil at the red mark")
            checkDialSpacing(40, 8)
        end
        for _, limit in ipairs({90, 200, 210, 350, 500}) do
            relief, spec.hydraulicReadings = limit, {pressure = limit}
            draw()
            local pressure = gauges[4]
            assert(pressure.maxBar == math.ceil(limit / 100) * 100)
            assert(math.abs(pressure.needle.rotation - pressure.icon.rotation) < 1e-6,
                "pointer reaches the printed relief mark at " .. limit .. " bar")
        end
        local motor = motorState
        motorState, hud.analogTime = 1, nil
        draw()
        assert(gauges[4].position == 0 and wasRendered(gauges[4].icon), "no pump pressure after shutdown")
        motorState, spec.hydraulicReadings, hud.analogTime = motor, nil, nil
        draw()
        assert(gauges[4].position == 0 and gauges[4].maxBar == 500, "calibration before the first sample")
        separate, manual = false, false
        ADS_Electrical, fahrenheit = {toDisplayVoltage = function(_, v) return 2 * v end}, true
        draw()
        assert(#gauges == 5 and gauges[3].face.uvs[2] == 768 and gauges[5].face.uvs[1] == 512
            and gauges[5].face.uvs[2] == 768, "shared oil, Fahrenheit and 24 V")
        assert(gauges[3].position == 0.4, "shared oil ignores stale separate tank readings")
        separate, spec.hydraulicOilTemperature = true, nil
        ADS_Electrical, fahrenheit = oldElectrical, oldUnit
        draw()
        assert(#gauges == 5 and gauges[3].position == 0, "missing hydraulic sample never shows gearbox heat")
        ADS_Hydraulic.resolvePump, spec.hydraulicReadings = resolvePump, previousSample
        spec.year = 1959
        draw()
        hud:drawSpeedMeterExtension(meter)
        assert(#gauges == 3 and wasRendered(hud.analogPanel) and hud.analogPanel.adsColumn == 0
            and not wasRendered(hud.loaderSectorPanel), "no hydraulic instruments before 1960")
        local colors = ADS_VehiclePerformance.COLORS
        local function oilDial(year, own, hydraulic, gearbox, expected, color)
            spec.year, separate = year, own
            spec.hydraulicOilTemperature, spec.transmissionTemperature = hydraulic, gearbox
            hud.analogTime = nil
            draw()
            hud:drawSpeedMeterExtension(meter)
            local gauge = gauges[3]
            local panelYear = ADS_Config.getDashboardYear(spec)
            assert(gauge.id == "hydraulicTemperature" and gauges[#gauges].id == "battery")
            local panel, pressure = hud.loaderLampPanel, gauges[4]
            assert(#gauges == 5 and wasRendered(panel) and not wasRendered(hud.loaderSectorPanel)
                and not wasRendered(hud.loaderAnalogPanel) and not wasRendered(hud.analogPanel))
            assert(panel.uvs[1] == (panelYear >= 1980 and 384 or 0) and panel.uvs[2] == 0,
                "match the loader plate to the selected dashboard year")
            assert(panel.uvs[3] == 384 and panel.uvs[4] == 512 and panel.a == hud.speedMeterExtensionPanel.a)
            assert(pressure.id == "hydraulicPressure" and pressure.icon.name == panel.name
                and pressure.icon.uvs[1] == 832 and pressure.icon.uvs[2] == 320)
            if panelYear >= 1980 then
                assert(pressure.face.name == gauge.face.name and pressure.face.uvs[1] == 816 and pressure.face.uvs[2] == 304)
                assert(pressure.needle.uvs[1] == 704 and gauge.needle.uvs[1] == 704)
            else
                assert(pressure.face.name == panel.name and pressure.face.uvs[1] == 768)
                assert(pressure.needle.uvs[1] == 256 and gauge.needle.uvs[1] == 256)
            end
            assert(wasRendered(pressure.needle) and wasRendered(pressure.icon)
                and pressure.needle.name == gauge.needle.name and pressure.icon.rotation == nil)
            checkDialSpacing(40, 8)
            assert(gauge.face.name:find("analogGauges.dds", 1, true) and wasRendered(gauge.needle))
            assert(math.abs(gauge.position - expected) < 0.00001, "loader oil dial " .. year)
            assert(gauge.icon.color[2] == (color and color[2] or 1) and not hud.buzzerFaults)
            assert(wasRendered(hud.analogLamps.transmission) == not manual)
        end
        local oldReadings = spec.hydraulicReadings
        spec.hydraulicReadings, manual = nil, true
        oilDial(1971, true, nil, 110, 0)
        assert(gauges[4].position == 0, "pressure rests until the first pump reading")
        oilDial(1971, true, 30, 60, 0.25)
        oilDial(1975, true, 80, 60, 0.70, colors.WARNING)
        ADS_Hydraulic.resolvePump = function() return {relief = relief} end
        for _, reading in ipairs({{180, 20}, {180, 140}, {200, 170}, {200, 190}, {160, 180}}) do
            relief, spec.hydraulicReadings = reading[1], {pressure = reading[2], flow = 0}
            local fraction = math.min(1, reading[2] / relief)
            for _, year in ipairs({1975, 1982}) do
                oilDial(year, true, 80, 60, 0.70, colors.WARNING)
                assert(math.abs(gauges[4].needle.rotation - math.rad(210 * (0.5 - fraction))) < 1e-6,
                    "pump gauge follows rated pressure even at zero flow")
            end
        end
        motorState, hud.analogTime = 1, nil
        draw()
        assert(gauges[4].position == 0, "pump gauge returns to zero after shutdown")
        motorState, ADS_Hydraulic.resolvePump, spec.hydraulicReadings = motor, resolvePump, oldReadings
        manual = false
        oilDial(1979, true, 104, 60, 0.84, colors.CRITICAL)
        assert(hud.analogLamps.transmission.color[4] < 1, "hot hydraulics leave a cool gearbox lamp dark")
        oilDial(1979, true, 60, 110, 0.52)
        assert(hud.analogLamps.transmission.color[2] == colors.CRITICAL[2], "independent transmission lamp")
        oilDial(1979, false, 110, 95, 0.70, colors.WARNING)
        oilDial(1979, false, nil, 100, 0.80, colors.CRITICAL)
        assert(hud.analogLamps.transmission.color[2] == colors.WARNING[2], "shared oil keeps transmission thresholds")
        oilDial(1980, true, nil, 110, 0)
        assert(hud.analogLamps.transmission.color[2] == colors.CRITICAL[2], "gearbox lamp while waiting for tank temperature")
        oilDial(1982, true, 85, 62, 0.725, colors.WARNING)
        assert(hud.analogLamps.transmission.color[4] < 1, "hot tank, cool gearbox")
        oilDial(1984, false, 60, 95, 0.70, colors.WARNING)
        oilDial(1984, false, nil, 100, 0.80, colors.CRITICAL)
        assert(hud.analogLamps.transmission.color[2] == colors.WARNING[2], "shared oil keeps both warning scales")
        manual = true
        oilDial(1984, true, 100, 62, 0.80, colors.CRITICAL)
        do
            local config = ADS_Config.HUD
            local left = config.BACKGROUND_OPACITY_BOOST
            local panel, base = hud.loaderLampPanel, hud.speedMeterExtensionPanel.a
            for _, boost in ipairs({0, 2}) do
                config.BACKGROUND_OPACITY_BOOST = boost
                draw()
                hud:drawSpeedMeterExtension(meter)
                local alpha = ADS_Hud.getBoostedAlpha(base, boost)
                assert(wasRendered(panel) and math.abs(panel.renderAlpha - alpha) < 1e-8 and panel.a == base,
                    "five-dial background uses the shared opacity boost")
            end
            config.BACKGROUND_OPACITY_BOOST = left
        end
        pump = false
        draw()
        hud:drawSpeedMeterExtension(meter)
        assert(#gauges == 3 and gauges[3].id == "battery" and wasRendered(hud.analogPanel)
            and hud.analogPanel.adsColumn == 4 and not wasRendered(hud.loaderLampPanel))
        manual = false
        draw()
        hud:drawSpeedMeterExtension(meter)
        assert(wasRendered(hud.analogPanel) and hud.analogPanel.adsColumn == 3 and not wasRendered(hud.loaderLampPanel))
        assert(#gauges == 4 and gauges[3].id == "transmission", "gearbox thermometer without work hydraulics")
        pump = true
        oilDial(1984, true, 80, 62, 0.70, colors.WARNING)
        local function checkLoaderBars(firstYear)
            local audio, coolant, sounds = ADS_Audio, spec.engineTemperature, 0
            local lights = vehicle.spec_lights
            local lcd, numeric = firstYear >= 1990, firstYear == 1995
            local sound = numeric and "vehicle.clusterDouble" or lcd and "vehicle.clusterPiezo" or "vehicle.clusterBuzzer"
            local oilIndex, tile = numeric and 4 or 3, numeric and 2 or lcd and 1 or 0
            local ecu, fitted = ADS_VehicleProfile.getHasElectronicEngineControl, true
            if numeric then ADS_VehicleProfile.getHasElectronicEngineControl = function() return fitted end end
            if lcd then vehicle.spec_lights = {lightsTypesMask = 0, maxLightStateMask = 15} end
            spec.engineTemperature = 87
            ADS_Audio = {play = function(owner, name)
                assert(owner == vehicle and name == sound)
                sounds = sounds + 1
            end}
            local function bars(hydraulic, gearbox, segments, color, expectedSounds)
                spec.hydraulicOilTemperature, spec.transmissionTemperature = hydraulic, gearbox
                draw()
                draw()
                hud:drawSpeedMeterExtension(meter)
                local gauge = gauges[oilIndex]
                local bar = lcd and "lcdBar" or "bar"
                assert(gauge.id == "hydraulicTemperature" and gauges[#gauges].id == "battery")
                if numeric then
                    assert(#gauges == oilIndex + 2 and not wasRendered(hud.loaderBarsPanel) and not wasRendered(hud.loaderLcdPanel))
                    assert(wasRendered(hud.loaderNumericPanel) == fitted and wasRendered(hud.earlyDigitalPanel) == not fitted)
                    local panel = fitted and hud.loaderNumericPanel or hud.earlyDigitalPanel
                    assert(panel.a == hud.speedMeterExtensionPanel.a and (fitted and panel.uvs.texW == 512 or panel.adsTile == tile))
                    local pressure = gauges[oilIndex + 1]
                    assert(pressure.id == "hydraulicPressure" and wasRendered(pressure.icon) and wasRendered(pressure.lcdBar))
                    assert(pressure.icon.name:match("numericSymbols%.dds$") and pressure.suffix.color[1] < 0.1)
                    assert(gauge.icon.name:match("numericSymbols%.dds$"))
                    local px, py = hud:scalePixelValuesToScreenVector(1, 1)
                    for i, item in ipairs(gauges) do
                        assert(math.abs(item.lcdBar.width / px - 56) < 0.01)
                        if i > 1 then assert(math.abs((gauges[i-1].y - item.y) / py - 220 / #gauges) < 0.01) end
                    end
                else
                    local panel, pressure = lcd and hud.loaderLcdPanel or hud.loaderBarsPanel, gauges[4]
                    assert(#gauges == 5 and wasRendered(panel) and not wasRendered(hud.earlyDigitalPanel))
                    assert(not hud.activeGaugeLegends, "five-gauge loaders keep their original face")
                    assert(panel.uvs[3] == 320 and panel.uvs[4] == 512 and panel.a == hud.speedMeterExtensionPanel.a)
                    assert(pressure.id == "hydraulicPressure" and pressure[bar].name == panel.name
                        and wasRendered(pressure[bar]) and wasRendered(pressure.icon) and not wasRendered(pressure.needle))
                    if lcd then
                        assert(not wasRendered(hud.loaderBarsPanel) and panel.uvs.texW == 1024)
                        local column = vehicle.spec_lights.lightsTypesMask == 1 and 900 or 772
                        assert(pressure.lcdBar.uvs[1] == column and pressure.lcdBar.uvs.texW == 1024)
                    else
                        assert(pressure.bar.uvs[1] == 386 and pressure.bar.uvs.texW == 512)
                    end
                    local px, py = hud:scalePixelValuesToScreenVector(1, 1)
                    local width, height = lcd and 54 or 43, lcd and 14 or 10
                    for i, item in ipairs(gauges) do
                        assert(math.abs(item[bar].width / px - width) < 0.01 and math.abs(item[bar].height / py - height) < 0.01)
                        if i > 1 then
                            assert(math.abs((gauges[i-1].y - item.y) / py - 44) < 0.01, "evenly spaced bar windows")
                        end
                    end
                end
                local coolantGauge = gauges[oilIndex - 2]
                assert(wasRendered(gauge[bar]) and gauge[bar].uvs[1] == coolantGauge[bar].uvs[1], "cold band on both thermometers")
                if numeric then
                    assert((gauges[1].id == "engine") == fitted and coolantGauge.id == "coolant")
                    assert(gauges[oilIndex - 1].id == "oil" and gauges[oilIndex - 1].digits == nil)
                    if separate and hydraulic == nil then
                        assert(wasRendered(gauge.minus) and not wasRendered(gauge.digits[1]), "no stale oil digits")
                    else
                        local celsius = separate and hydraulic or gearbox
                        assert(gauge.unit == (fahrenheit and "F" or "C") and wasRendered(gauge.digits[1]))
                        assert(gauge.value == (fahrenheit and celsius * 1.8 + 32 or celsius))
                        assert(wasRendered(gauge.minus) == (gauge.value < 0))
                    end
                end
                if lcd then
                    assert(gauge.lcdFrame == segments + (vehicle.spec_lights.lightsTypesMask == 1 and 11 or 0))
                else
                    assert(gauge.frame == segments + (color == colors.CRITICAL and 11 or 0))
                end
                assert(gauge.icon.color[2] == (color and color[2] or numeric and 0.09 or 1))
                assert(wasRendered(hud.analogLamps.transmission) == not manual)
                assert(sounds == expectedSounds, "unexpected loader buzzer count: " .. sounds)
            end
            spec.year = firstYear
            if numeric then
                local units, sample, resolve = ADS_Config.HUD.UNIT_SYSTEM, spec.hydraulicReadings, ADS_Hydraulic.resolvePump
                ADS_Hydraulic.resolvePump = function() return {relief = relief} end
                for _, hasEcu in ipairs({true, false, true}) do
                    fitted, oilIndex = hasEcu, hasEcu and 4 or 3
                    spec.hydraulicReadings = nil
                    bars(60, 62, 5, nil, 0)
                    local pressure = gauges[oilIndex + 1]
                    assert(pressure.lcdFrame == 0 and wasRendered(pressure.minus) and not wasRendered(pressure.digits[1]))
                    assert(wasRendered(hud.numericInstruments.engine.icon) == fitted, "no stale engine load")
                    for _, reading in ipairs({{180, 20, 1}, {180, 140, 8}, {200, 140, 7}, {180, 180, 10}}) do
                        relief = reading[1]
                        spec.hydraulicReadings = {pressure = reading[2], flow = 0, pressureWarning = reading[3] == 10}
                        for light = 0, 1 do
                            vehicle.spec_lights.lightsTypesMask = light
                            bars(60, 62, 5, nil, 0)
                            assert(pressure.value == reading[2] and pressure.unit == "bar" and wasRendered(pressure.suffix))
                            assert(pressure.lcdFrame == reading[3] + 11 * light)
                        end
                    end
                    local width = pressure.digits[1].width
                    vehicle.spec_lights.lightsTypesMask, ADS_Config.HUD.UNIT_SYSTEM = 0, 2
                    draw()
                    assert(pressure.value == 2611 and pressure.unit == "psi" and wasRendered(pressure.digits[4]))
                    assert(pressure.digits[4].x > pressure.icon.x + pressure.icon.width and pressure.digits[1].width < width)
                    assert(pressure.suffix.x + pressure.suffix.width < pressure.lcdBar.x + pressure.lcdBar.width)
                    ADS_Config.HUD.UNIT_SYSTEM = units
                    draw()
                    assert(pressure.value == 180 and pressure.digits[1].width == width and not wasRendered(pressure.digits[4]))
                end
                ADS_Hydraulic.resolvePump, spec.hydraulicReadings = resolve, sample
            else
                local frame = lcd and "lcdFrame" or "frame"
                local sample, resolve = spec.hydraulicReadings, ADS_Hydraulic.resolvePump
                ADS_Hydraulic.resolvePump = function() return {relief = relief} end
                spec.hydraulicReadings = nil
                bars(60, 62, 5, nil, 0)
                assert(gauges[4][frame] == 0, "no pressure before the first pump sample")
                for _, reading in ipairs({{180, 20, 1}, {180, 140, 8}, {200, 140, 7}, {180, 180, 10}}) do
                    relief, spec.hydraulicReadings = reading[1], {pressure = reading[2], flow = 0, pressureWarning = reading[3] == 10}
                    bars(60, 62, 5, nil, 0)
                    assert(gauges[4][frame] == reading[3], "pressure follows nominal relief without a buzzer")
                    if lcd then
                        local row = reading[3] * 34 + 2
                        assert(gauges[4].lcdBar.uvs[2] == row)
                        vehicle.spec_lights.lightsTypesMask = 1
                        bars(60, 62, 5, nil, 0)
                        assert(gauges[4].lcdFrame == reading[3] + 11 and gauges[4].lcdBar.uvs[2] == row,
                            "backlighting preserves the pump reading")
                        vehicle.spec_lights.lightsTypesMask = 0
                    else
                        assert(gauges[4].bar.uvs[2] == reading[3] * 20)
                    end
                end
                local time, checkStart = g_time, hud.segmentCheckStart
                motorState = 1
                draw()
                assert(gauges[4][frame] == 0 and sounds == 0, "no residual pressure after shutdown")
                motorState = 2
                draw()
                assert(gauges[4][frame] == 10 and sounds == 0, "pressure bar joins the silent ignition check")
                g_time = g_time + ADS_Config.HUD.SEGMENT_CHECK_MS + 1
                draw()
                assert(gauges[4][frame] == 0, "pressure stays at zero with the key on and pump stopped")
                g_time, hud.segmentCheckStart = time, checkStart
                motorState, ADS_Hydraulic.resolvePump, spec.hydraulicReadings = motor, resolve, sample
            end
            if numeric then
                fahrenheit = true
                bars(-20, 62, 0, nil, 0)
                bars(85, 62, 7, colors.WARNING, 0)
                fahrenheit = false
            end
            bars(30, 62, 3, nil, 0)
            bars(80, 62, 7, colors.WARNING, 0)
            bars(100, 62, 8, colors.CRITICAL, 1)
            if lcd then
                vehicle.spec_lights.lightsTypesMask = 1
                bars(100, 62, 8, colors.CRITICAL, 1) -- backlighting cannot re-arm a fault
            end
            assert(hud.analogLamps.transmission.color[4] < 1)
            bars(100, 110, 8, colors.CRITICAL, 2)
            bars(nil, 110, 0, nil, 2)
            assert(hud.analogLamps.transmission.color[2] == colors.CRITICAL[2])
            bars(60, 62, 5, nil, 2)
            bars(100, 110, 8, colors.CRITICAL, 3) -- simultaneous faults
            spec.year, separate = firstYear + 2, false
            bars(110, 95, 7, colors.WARNING, 3)
            bars(nil, 100, 8, colors.CRITICAL, 4)
            bars(nil, 110, 9, colors.CRITICAL, 4) -- same oil, no second alarm
            assert(hud.analogLamps.transmission.color[2] == colors.CRITICAL[2])
            spec.year, separate, manual = firstYear + 4, true, true
            bars(60, 110, 5, nil, 4)
            bars(100, 110, 8, colors.CRITICAL, 5)
            pump = false
            draw()
            hud:drawSpeedMeterExtension(meter)
            assert(#gauges == oilIndex and hud.earlyDigitalPanel.adsTile == tile + 3
                and wasRendered(hud.earlyDigitalPanel) and not wasRendered(hud.loaderBarsPanel) and not wasRendered(hud.loaderLcdPanel))
            manual, spec.transmissionTemperature = false, 62
            draw()
            assert(gauges[oilIndex].id == "transmission" and wasRendered(gauges[oilIndex][lcd and "lcdBar" or "bar"]))
            if numeric then
                fitted = false
                draw()
                hud:drawSpeedMeterExtension(meter)
                assert(#gauges == 4 and gauges[1].id == "coolant" and gauges[3].id == "transmission")
                assert(not wasRendered(hud.loaderNumericPanel) and not wasRendered(hud.numericInstruments.hydraulicPressure.icon))
            end
            pump = true
            if numeric then
                oilIndex = 3
                bars(60, 62, 5, nil, 5)
                ADS_VehicleProfile.getHasElectronicEngineControl = ecu
            end
            ADS_Audio, spec.engineTemperature, vehicle.spec_lights = audio, coolant, lights
        end
        checkLoaderBars(1985)
        checkLoaderBars(1990)
        checkLoaderBars(1995)
        local function checkInverseLoader()
            local audio, coolant, time = ADS_Audio, spec.engineTemperature, g_currentMission.time
            local sync, blink, runtime = hud.syncIndicatorActivation, hud.applyIndicatorBlink, hud.indicatorRuntime
            local units, readings = ADS_Config.HUD.UNIT_SYSTEM, spec.hydraulicReadings
            local level, resolve = spec.activeIndicators.transmission, ADS_Hydraulic.resolvePump
            local ecu, fitted = ADS_VehicleProfile.getHasElectronicEngineControl, true
            ADS_VehicleProfile.getHasElectronicEngineControl = function() return fitted end
            local samples, resolutions = {}, 0
            ADS_Audio = {play = function(owner, id)
                assert(owner == vehicle)
                samples[#samples + 1] = id
                return true
            end}
            ADS_Hydraulic.resolvePump = function(v)
                assert(v == vehicle)
                resolutions = resolutions + 1
                return {relief = 200}
            end
            hud.syncIndicatorActivation, hud.applyIndicatorBlink, hud.indicatorRuntime = nil, nil, {}
            spec.year, spec.engineTemperature, spec.transmissionTemperature = 2000, 87, 62
            spec.hydraulicReadings, spec.hydraulicOilTemperature = nil, nil
            g_currentMission.time = 30000
            draw()
            hud:drawSpeedMeterExtension(meter)
            local tank, pressure = gauges[4], gauges[5]
            local housing = hud.loaderInversePanel
            assert(#gauges == 6 and gauges[6].id == "battery")
            assert(wasRendered(housing) and housing.name:match("loaderInversePanel%.dds$") and not wasRendered(hud.digitalPanel),
                "six separate amber sockets, not the later colour lens")
            assert(tank.id == "hydraulicTemperature" and pressure.id == "hydraulicPressure")
            assert(pressure.icon.name:match("amberSymbols%.dds$") and tank.icon.name:match("amberSymbols%.dds$"))
            assert(wasRendered(tank.minus) and wasRendered(pressure.minus) and #samples == 0)
            local load = gauges[1]
            fitted = false
            draw()
            hud:drawSpeedMeterExtension(meter)
            assert(#gauges == 5 and gauges[1].id == "coolant" and gauges[2].id == "oil"
                and gauges[3] == tank and gauges[4] == pressure and gauges[5].id == "battery")
            assert(wasRendered(hud.digitalPanel) and hud.digitalPanel.adsTile == 0 and not wasRendered(housing))
            assert(wasRendered(pressure.minus) and not wasRendered(load.icon) and not wasRendered(load.lcdBar))
            fitted = true
            spec.hydraulicReadings, spec.hydraulicOilTemperature = {pressure = 155, flow = 80}, 80
            for phase = 0, 4 do
                g_currentMission.time = 30000 + 600 * phase
                draw()
                assert((tank.icon.color[4] < 0.1) == (phase == 1 or phase == 3))
                assert(tank.value == 80 and tank.digits[1].color[4] == 1 and wasRendered(tank.digits[1]))
                assert(pressure.lcdFrame == 8 and pressure.value == 155 and pressure.unit == "bar")
                assert(#samples == 1 and samples[1] == "vehicle.clusterWarning")
            end
            assert(resolutions == 1, "unchanged pressure sample reuses pump calibration")
            assert(#gauges == 6 and gauges[1] == load and wasRendered(load.icon) and gauges[5] == pressure)
            ADS_Config.HUD.UNIT_SYSTEM, spec.hydraulicOilTemperature = 2, 100
            draw()
            assert(pressure.value == 2248 and pressure.unit == "psi" and wasRendered(pressure.digits[4]))
            assert(tank.lcdFrame == 19 and tank.icon.color[2] == colors.CRITICAL[2])
            assert(#samples == 2 and samples[2] == "vehicle.clusterCritical")
            ADS_Config.HUD.UNIT_SYSTEM, spec.hydraulicOilTemperature, spec.transmissionTemperature = units, 62, 110
            draw()
            assert(pressure.value == 155 and not wasRendered(pressure.digits[4]))
            assert(#samples == 3 and samples[3] == "vehicle.clusterCritical", "independent hot gearbox")
            separate, spec.transmissionTemperature = false, 62
            draw()
            for _, degrees in ipairs({95, 100, 110}) do
                g_currentMission.time = g_currentMission.time + 3000
                spec.transmissionTemperature = degrees
                draw()
                assert(tank.value == degrees)
            end
            assert(#samples == 5 and samples[4] == "vehicle.clusterWarning" and samples[5] == "vehicle.clusterCritical",
                "shared oil does not repeat the temperature alarm at the gearbox red mark")
            spec.activeIndicators.transmission = {color = colors.WARNING, switchOn = function() return true end,
                switchOff = function() return false end}
            draw()
            assert(#samples == 6 and samples[6] == "vehicle.clusterWarning", "low oil level remains audible")
            spec.activeIndicators.transmission = level
            spec.year, separate, manual, spec.transmissionTemperature = 2005, true, true, 62
            fitted = false
            draw()
            hud:drawSpeedMeterExtension(meter)
            assert(#gauges == 5 and gauges[4] == pressure and pressure.value == 155 and pressure.lcdFrame == 8)
            assert(wasRendered(pressure.icon) and wasRendered(pressure.suffix) and not wasRendered(load.icon))
            assert(not wasRendered(housing) and hud.digitalPanel.adsTile == 0 and wasRendered(hud.digitalPanel))
            fitted = true
            motorState = 2
            draw()
            hud:drawSpeedMeterExtension(meter)
            assert(wasRendered(housing) and not wasRendered(hud.digitalPanel))
            assert(#gauges == 6 and gauges[4] == tank and pressure.value == 0 and pressure.lcdFrame == 0)
            motorState, pump = MotorState.ON, false
            fitted = false
            draw()
            hud:drawSpeedMeterExtension(meter)
            assert(#gauges == 3 and wasRendered(hud.carInversePanel) and not wasRendered(pressure.icon))
            fitted = true
            draw()
            hud:drawSpeedMeterExtension(meter)
            assert(#gauges == 4 and hud.digitalPanel.adsTile == 1 and not wasRendered(housing))
            manual = false
            draw()
            assert(#gauges == 5 and gauges[4].id == "transmission")
            pump, spec.year, spec.hydraulicReadings = true, 2006, {pressure = 140, flow = 0}
            local function colorLoader(ecuFitted, separateTank, mechanical, count)
                fitted, separate, manual = ecuFitted, separateTank, mechanical
                draw()
                hud:drawSpeedMeterExtension(meter)
                assert(#gauges == count and not wasRendered(housing))
                assert(wasRendered(hud.loaderColorPanel) == (count == 7))
                if count == 7 then
                    assert(not wasRendered(hud.digitalPanel) and hud.loaderColorPanel.uvs[3] == 320)
                else
                    assert(wasRendered(hud.digitalPanel) and hud.digitalPanel.adsTile == (count == 6 and 4 or 2))
                end
                assert(gauges[1].id == (fitted and "engine" or "coolant"))
                assert(wasRendered(hud.colorInstruments.engine.icon) == fitted)
                assert(wasRendered(hud.colorInstruments.transmission.icon) == (separate and not manual))
                assert(wasRendered(hud.analogLamps.transmission) == not manual)
                local oil, pumpGauge = gauges[count - 1], gauges[count]
                assert(gauges[count - 2].id == "battery" and oil.id == "hydraulicTemperature")
                assert(oil.value == (separate and spec.hydraulicOilTemperature or spec.transmissionTemperature))
                assert(pumpGauge.id == "hydraulicPressure" and pumpGauge.value == 140 and pumpGauge.unit == "bar")
                assert(pumpGauge.lcdFrame == 7 and wasRendered(pumpGauge.lcdBar) and wasRendered(pumpGauge.icon))
                local px, py = hud:scalePixelValuesToScreenVector(1, 1)
                for i, item in ipairs(gauges) do
                    assert(math.abs(item.lcdBar.width / px - (count == 7 and 50 or 52)) < 0.01)
                    if i > 1 then assert(math.abs((gauges[i-1].y - item.y) / py - 220 / count) < 0.01) end
                end
            end
            spec.hydraulicOilTemperature = 64
            colorLoader(true, true, false, 7)
            colorLoader(false, true, false, 6)
            colorLoader(true, false, false, 6) -- same row count, different instruments
            colorLoader(false, false, false, 5)
            colorLoader(false, true, true, 5)
            colorLoader(true, true, true, 6)
            spec.year = 2010
            colorLoader(true, true, false, 7)
            local outlet, oil, baseline = gauges[7], gauges[6], #samples
            spec.hydraulicReadings, spec.hydraulicOilTemperature = nil, nil
            draw()
            assert(#gauges == 7 and wasRendered(outlet.minus) and wasRendered(oil.minus))
            assert(not wasRendered(outlet.digits[1]) and not wasRendered(oil.digits[1]))
            ADS_Config.HUD.UNIT_SYSTEM = 2
            spec.hydraulicReadings = {pressure = 200, flow = 0, pressureWarning = true}
            draw()
            assert(outlet.unit == "psi" and outlet.value == 2901 and outlet.lcdFrame == 10 and wasRendered(outlet.digits[4]))
            assert(#samples == baseline, "pump pressure is silent on the colour LCD")
            ADS_Config.HUD.UNIT_SYSTEM, spec.hydraulicOilTemperature = units, 64
            -- Let the previous amber dashboard's gearbox warning cooldown expire.
            g_currentMission.time = g_currentMission.time + 3000
            spec.transmissionTemperature = 110
            draw()
            assert(gauges[4].lcdFrame >= 22 and oil.lcdFrame < 11 and samples[baseline + 1] == "vehicle.clusterColorCritical")
            separate, spec.transmissionTemperature = false, 62
            draw()
            for _, degrees in ipairs({95, 100, 110}) do
                g_currentMission.time = g_currentMission.time + 3000
                spec.transmissionTemperature = degrees
                draw()
                assert(#gauges == 6 and gauges[5] == oil and oil.value == degrees)
            end
            assert(#samples == baseline + 3 and samples[baseline + 2] == "vehicle.clusterColorWarning"
                and samples[baseline + 3] == "vehicle.clusterColorCritical", "shared temperature is signalled once per threshold")
            spec.activeIndicators.transmission = {color = colors.WARNING, switchOn = function() return true end,
                switchOff = function() return false end}
            draw()
            assert(#samples == baseline + 4 and samples[baseline + 4] == "vehicle.clusterColorWarning",
                "shared oil keeps the independent transmission level warning")
            spec.activeIndicators.transmission = level
            spec.transmissionTemperature, pump, fitted = 62, false, false
            draw()
            assert(#gauges == 4 and gauges[3].id == "transmission" and not wasRendered(outlet.icon))
            pump = true
            spec.hydraulicReadings = {pressure = 140, flow = 0}
            colorLoader(true, true, false, 7)
            spec.year, spec.hydraulicReadings = 2000, {pressure = 25, flow = 0}
            draw()
            assert(#gauges == 6 and gauges[5] == pressure and pressure.value == 25 and pressure.lcdFrame == 1,
                "running pump retains standby pressure at zero flow")
            ADS_VehicleProfile.getHasElectronicEngineControl = ecu
            ADS_Hydraulic.resolvePump, spec.hydraulicReadings = resolve, readings
            hud.syncIndicatorActivation, hud.applyIndicatorBlink, hud.indicatorRuntime = sync, blink, runtime
            ADS_Audio, spec.engineTemperature, g_currentMission.time = audio, coolant, time
        end
        checkInverseLoader()
        local oldIndex = spec.dashboardIndex
        spec.dashboardIndex = ADS_Config.DASHBOARD_INDEX.four
        oilDial(1985, true, 85, 62, 0.725, colors.WARNING)
        spec.dashboardIndex = oldIndex
        oilDial(1979, false, nil, 95, 0.70, colors.WARNING)
        pump = false
        draw()
        hud:drawSpeedMeterExtension(meter)
        assert(#gauges == 3 and hud.analogPanel.adsColumn == 2 and not wasRendered(hud.loaderLampPanel),
            "no hydraulic dials without working hydraulics")
        spec.year, pump = 1970, false
        draw()
        hud:drawSpeedMeterExtension(meter)
        assert(#gauges == 3 and gauges[3].id == "battery" and hud.analogPanel.adsColumn == 1)
        pump, spec.adsVehicleCapabilities.usesLoaderDashboard = true, false
        spec.year = 1982
        draw()
        hud:drawSpeedMeterExtension(meter)
        assert(#gauges == 4 and gauges[3].id == "transmission" and wasRendered(hud.analogPanel)
            and not wasRendered(hud.loaderAnalogPanel), "non-loader keeps the four-dial gearbox panel")
        for _, year in ipairs({1979, 1970}) do
            spec.year = year
            draw()
            assert(#gauges == 3, "other vehicles with work hydraulics keep their original panel")
        end
        spec.adsVehicleCapabilities, ADS_Consumables = oldCaps, oldConsumables
        ADS_Hydraulic, manual = oldModule, oldManual
        spec.transmissionTemperature, spec.hydraulicOilTemperature = oldTransmission, oldHydraulic
    end
    meter.adsAnalogHeaders = true
    gear:render()
    meter.fuelIcon:render()
    draw()
    assert(wasRendered(gear) and wasRendered(meter.fuelIcon) and not wasRendered(meter.repairIcon))
    meter.adsAnalogHeaders = false
    assert(math.abs(math.min(hud.analogPanel.x, background.x) - ADS_Hud.getSpeedMeterLeftEdge(meter)) < 0.000001)
    spec.engineTemperature, spec.engineOilPressureBar, spec.systemVoltageV = 91, 6, 14.1
    g_time = 150
    draw()
    assert(gauges[2].position > 0.25 and gauges[2].position < 1, "needle damping with unchanged lubrication")
    g_time = 3000
    draw()
    assert(gauges[2].position > 0.99 and gauges[3].position > 0.5 and gauges[3].position < 0.8)
    spec.instrumentsOff, g_time = true, 6000
    draw()
    assert(gauges[1].position > 0.6 and gauges[2].position < 0.001 and gauges[3].position < 0.001,
        "1970 mechanical coolant needle survives loss of instrument power")
    motorState, spec.instrumentsOff, spec.systemVoltageV = 1, false, 0
    for _, year in ipairs({1959, 1970, 1971}) do
        spec.year, spec.engineTemperature = year, 100
        draw()
        assert(gauges[1].position == (year <= 1970 and 0.7 or 0), "unpowered thermometer by era")
        spec.engineTemperature, g_time = 50, g_time + 2000
        draw()
        assert(math.abs(gauges[1].position - (year <= 1970 and 0.25 or 0)) < 0.001,
            "mechanical thermometer follows cooling with no battery")
    end
    spec.year, spec.systemVoltageV, spec.engineTemperature = 1970, 12.5, 91
    draw()
    assert(gauges[1].position > 0.6 and gauges[3].position == 0, "key off leaves only the thermometer active")
    spec.instrumentsOff, motorState, g_time = true, 4, 6000
    local oldInterval, oldElapsed = vehicle.getServiceInterval, vehicle.getServiceIntervalElapsedHours
    local hours = 9.9
    vehicle.getServiceInterval = function() return 10 end
    vehicle.getServiceIntervalElapsedHours = function() return hours end
    draw()
    local drums = hud.serviceDrums
    assert(wasRendered(drums.frame) and drums.value == 99 and drums.mark.uvs == drums.hoursUV)
    assert(drums.wheels[1].digit == 9 and drums.wheels[2].digit == 9 and drums.wheels[3].digit == 0)
    assert(math.abs(drums.frame.x - (0.6 - hud:scalePixelToScreenWidth(23.1))) < 0.000001)
    assert(drums.frame.y > 0.25 + hud:scalePixelToScreenHeight(ADS_Hud.SERVICE_INTERVAL_READOUT.barY))
    do
        local housing = hud.serviceHousing
        local oldIndex = spec.dashboardIndex
        local config = ADS_Config.HUD
        local left = config.BACKGROUND_OPACITY_BOOST
        for index = ADS_Config.DASHBOARD_INDEX.ivory, ADS_Config.DASHBOARD_INDEX.color do
            spec.dashboardIndex = index
            config.BACKGROUND_OPACITY_BOOST = index % 2
            draws = {}
            if index < ADS_Config.DASHBOARD_INDEX.lcd then
                hud:drawServiceDrums(vehicle, 0.6, 0.25, g_time)
            else
                hud:drawServiceLcd(vehicle, 0.6, 0.25, false, false, index >= ADS_Config.DASHBOARD_INDEX.amber, true)
            end
            assert(draws[1] == housing and housing.styleIndex == index, "one period bezel behind each register")
            assert(math.abs(housing.x + housing.width / 2 - 0.6) < 1e-6, "bezel centred on tachometer")
            assert(housing.a == ADS_Hud.getDashboardAlpha(true),
                "service trim follows the shared opacity")
        end
        spec.dashboardIndex = oldIndex
        config.BACKGROUND_OPACITY_BOOST = left
    end
    hours, g_time = 9.95, 6100
    draw()
    assert(drums.wheels[1].digit == 9.5 and drums.wheels[2].digit == 9 and drums.wheels[3].digit == 0,
        "only the tenths drum moves before the carry engages")
    local wheel = drums.wheels[1]
    assert(wheel.uv[4] == 1 - (4 + 9.5 * 44) / 512 and wheel.uv[4] - wheel.uv[2] == 44 / 512)
    do
        local writes, setUVs = 0, wheel.overlay.setUVs
        wheel.overlay.setUVs = function(...)
            writes = writes + 1
            return setUVs(...)
        end
        draw()
        hours = hours + 0.1 / 3600
        draw()
        assert(writes == 0, "stationary and subpixel changes reuse the current strip")
        hours = 9.96
        draw()
        assert(writes == 1)
        wheel.overlay.setUVs = setUVs
    end
    hours = 9.99
    draw()
    assert(math.abs(wheel.digit - 9.9) < 0.002 and drums.wheels[2].digit == 9.5 and drums.wheels[3].digit == 0.5)
    hours = 10
    draw()
    assert(wheel.digit == 0 and drums.wheels[2].digit == 0 and drums.wheels[3].digit == 1)
    assert(drums.wheels[4].digit == 0 and drums.mark.uvs == drums.hoursUV, "exact interval is not overdue")
    hours, g_time = 10.001, 6600
    draw()
    assert(wheel.digit > 0 and wheel.digit < 0.02 and drums.wheels[3].digit == 1 and drums.mark.uvs == drums.overdueUV,
        "the red h shutter follows actual elapsed time even before the next displayed tenth")
    hours = 10000
    draw()
    assert(drums.count == 6 and drums.wheels[6].digit == 1, "long counters fit without wrapping")
    hours = 0
    draw()
    assert(not drums.start and drums.value == 0 and not drums.overdue and not wasRendered(drums.wheels[6].overlay))
    assert(drums.mark.uvs == drums.hoursUV, "service restores the plain h")
    vehicle.getServiceInterval, vehicle.getServiceIntervalElapsedHours = oldInterval, oldElapsed
    draw()
    assert(not wasRendered(drums.frame) and not wasRendered(drums.mark) and not wasRendered(hud.serviceHousing),
        "disabled interval hides the drums and their housing")
    spec.instrumentsOff, g_time = false, previousTime
    spec.year, motorState = 1971, 2
    spec.engineOilPressureBar = 0
    meter.adsAnalogHeaders, meter.adsGearHeader, meter.adsFuelHeader = true, true, true
    draw()
    local lamps, colors = hud.analogLamps, ADS_VehiclePerformance.COLORS
    assert(gauges[2].position == 0, "ignition test lights the oil icon without creating pressure")
    assert(gauges[2].read({engineOilPressureBar = 1}) == 0.35, "one bar ends the red sector")
    assert(gauges[2].read({engineOilPressureBar = 7}) == 1, "overrange stops at full travel")
    assert(gauges[2].read({engineLubricationLevel = 1}) == 0, "missing pressure never reads as oil condition")
    assert(wasRendered(gauges[1].face) and not wasRendered(gear) and not wasRendered(meter.fuelIcon))
    assert(lamps.battery.color[2] == colors.CRITICAL[2] and gauges[2].icon.color[2] == colors.CRITICAL[2])
    assert(lamps.battery.x < lamps.transmission.x and lamps.transmission.x < hud.airRestrictionIcon.x and hud.airRestrictionIcon.x < lamps.brakes.x)
    local iconSize = lamps.battery.width * g_screenWidth / scale
    local lens = lamps.squareHousing
    local lensWidth, lensHeight = lens.width * g_screenWidth / scale, lens.height * g_screenHeight / scale
    assert(math.abs(lensWidth - 90) < 0.001 and math.abs(lensHeight - 27) < 0.001)
    assert(math.abs(iconSize - 16) < 0.001)
    assert(math.abs(lamps.battery.height * g_screenHeight / scale - iconSize) < 0.001)
    assert(math.abs((lamps.transmission.x - lamps.battery.x) * g_screenWidth / scale - 21) < 0.001)
    assert(math.abs(lamps.battery.x - lens.x - (lens.x + lens.width - lamps.brakes.x - lamps.brakes.width)) < 0.000001,
        "the outer lamp margins are equal")
    assert(math.abs(lamps.brakes.y + lamps.brakes.height * 0.5 - lens.y - lens.height * 0.5) < 0.000001)
    do
        -- Replay both native header widths, including a colour LCD without a fuel column.
        local originalScale, oldYear, oldCaps, oldColumn = scale, spec.year, spec.adsVehicleCapabilities, meter.adsFuelColumnX
        local cx, cy = meter.speedBg.x + meter.speedGaugeCenterOffsetX, meter.speedBg.y + meter.speedGaugeCenterOffsetY
        local headers = {gear, meter.repairIcon, meter.fuelIcon}
        local saved = {}
        for i, icon in ipairs(headers) do saved[i] = {icon.x, icon.y, icon.width, icon.height} end
        for _, factor in ipairs({0.75, 1, 1.25, 1.5}) do
            scale = factor
            local dx, dy = scale / g_screenWidth, scale / g_screenHeight
            for i, offset in ipairs({113, 122, 152}) do
                headers[i]:setPosition(cx + offset * dx, cy + 75 * dy)
                headers[i]:setDimension((i == 2 and 25 or 30) * dx, 30 * dy)
            end
            local function checkLamps(year, fitted, combine, wide, slot, names)
                spec.year = year
                spec.adsVehicleCapabilities = combine and {harvestProfile = {processing = "threshingSeparation"}} or nil
                meter.adsFuelColumnX = wide and cx + 165 * dx or nil
                headers[3]:setPosition(cx + (wide and 173 or 152) * dx, cy + 75 * dy)
                draws = {}
                hud:drawAnalogLamps(vehicle, meter, false, nil, false, fitted)
                local plate = year < 1980 and lamps.squareHousing or year < 1985 and lamps.arrowHousing
                    or year < 1990 and #names <= 4 and lamps.rockerHousing
                    or year >= 1990 and year < 1995 and lamps.lcdHousing
                    or year >= 1995 and year < 2000 and lamps.numericHousing
                    or year >= 2000 and year < 2006 and lamps.amberHousing
                    or year >= 2006 and lamps.colorHousing or lamps.housing
                if #names == 6 and year < 1990 then
                    plate = lamps.barDriveHousing
                end
                assert(wasRendered(plate) and (not slot or plate.atlasSlot == slot))
                local radius = math.sqrt(((plate.x - cx) / dx)^2 + ((plate.y - cy) / dy)^2)
                local lowered = #names <= 4
                local clearance = lowered and #names == 4 and 2.8 or 5
                assert(radius > ADS_Hud.SPEEDMETER_EXTENSION.gaugeRadius + clearance, "entire lamp housing clears the dial")
                local expectedY = lowered and 91 or year < 1985 and 97 or 95
                assert(math.abs((lamps.battery.y + lamps.battery.height / 2 - cy) / dy - expectedY) < 0.001,
                    "only single rows through 2010 move down four HUD pixels")
                assert(plate.y > cy + 60 * dy and plate.x + plate.width <= cx + (wide and 203.001 or 182.001) * dx)
                local columns = #names > 4 and 3 or #names
                local pitch = (year < 1985 or lowered) and 21 or 19
                local size = pitch - 5
                assert(math.abs(plate.width / dx - (columns * pitch + 6)) < 0.001)
                assert(math.abs(plate.height / dy - (pitch * (#names > columns and 2 or 1) + 6)) < 0.001)
                for i, name in ipairs(names) do
                    local icon = name == "air" and hud.airRestrictionIcon or lamps[name]
                    local bottom = i > columns
                    local x = 3 + pitch * (bottom and i - (#names == 6 and 3.5 or 3) or i - 0.5)
                    local y = 3 + pitch * (bottom and 1.5 or 0.5)
                    assert(wasRendered(icon) and math.abs(icon.width / dx - size) < 0.001 and math.abs(icon.height / dy - size) < 0.001)
                    assert(math.abs((icon.x + icon.width / 2 - plate.x) / dx - x) < 0.001, name)
                    assert(math.abs((plate.y + plate.height - icon.y - icon.height / 2) / dy - y) < 0.001, name)
                end
            end
            checkLamps(1971, false, false, false, 3, {"battery", "air", "brakes"})
            checkLamps(1971, true, false, false, 4, {"battery", "transmission", "air", "brakes"})
            checkLamps(1979, false, true, false, 4, {"battery", "air", "brakes", "threshing"})
            checkLamps(1979, true, true, false, 5, {"battery", "transmission", "air", "brakes", "threshing"})
            checkLamps(1980, false, false, false, 3, {"battery", "air", "brakes"})
            checkLamps(1984, true, false, false, 4, {"battery", "transmission", "air", "brakes"})
            checkLamps(1980, false, true, false, 4, {"battery", "air", "brakes", "threshing"})
            checkLamps(1980, true, true, false, 5, {"battery", "transmission", "air", "brakes", "threshing"})
            checkLamps(1985, false, false, false, 3, {"battery", "air", "brakes"})
            checkLamps(1989, true, false, false, 4, {"battery", "transmission", "air", "brakes"})
            checkLamps(1989, false, true, false, nil, {"battery", "air", "brakes", "threshing", "harvestDrive"})
            checkLamps(1990, true, false, false, 4, {"battery", "transmission", "air", "brakes"})
            checkLamps(1985, true, true, false, nil, {"battery", "transmission", "air", "brakes", "threshing", "harvestDrive"})
            checkLamps(1994, true, true, false, 6, {"battery", "transmission", "air", "brakes", "threshing", "harvestDrive"})
            checkLamps(1990, false, true, false, 5, {"battery", "air", "brakes", "threshing", "harvestDrive"})
            checkLamps(1995, true, false, true, 4, {"battery", "transmission", "air", "brakes"})
            checkLamps(1999, false, true, true, 5, {"battery", "air", "brakes", "threshing", "harvestDrive"})
            checkLamps(1995, true, true, true, 6, {"battery", "transmission", "air", "brakes", "threshing", "harvestDrive"})
            checkLamps(2000, true, false, true, 4, {"battery", "transmission", "air", "brakes"})
            checkLamps(2000, true, true, true, 6, {"battery", "transmission", "air", "brakes", "threshing", "harvestDrive"})
            checkLamps(2005, false, true, true, 5, {"battery", "air", "brakes", "threshing", "harvestDrive"})
            checkLamps(2006, true, true, true, 6, {"battery", "oil", "transmission", "air", "brakes", "harvestDrive"})
            checkLamps(2010, false, true, false, 5, {"battery", "oil", "air", "brakes", "harvestDrive"})
            checkLamps(2006, true, false, false, 5, {"battery", "oil", "transmission", "air", "brakes"})
            checkLamps(2006, false, false, true, 4, {"battery", "oil", "air", "brakes"})
            checkLamps(2006, true, false, true, 5, {"battery", "oil", "transmission", "air", "brakes"})
            checkLamps(2010, true, false, true, 5, {"battery", "oil", "transmission", "air", "brakes"})
        end
        for i, icon in ipairs(headers) do
            local old = saved[i]
            icon:setPosition(old[1], old[2])
            icon:setDimension(old[3], old[4])
        end
        scale, spec.year, spec.adsVehicleCapabilities, meter.adsFuelColumnX = originalScale, oldYear, oldCaps, oldColumn
    end
    local oldLoad = spec.dynamicMotorLoad
    spec.dynamicMotorLoad, spec.engineAirSupplyLevel = 1, 0.4
    draw()
    assert(hud.airRestrictionIcon.color[4] < 1, "no intake warning with ignition only")
    spec.year, motorState = 1979, 4
    spec.engineOilPressureBar, spec.engineOilPressureFactor, spec.engineOilPressureSampled = 3.5, 1, true
    local oldTemp, oldIndicators = spec.transmissionTemperature, spec.activeIndicators
    spec.transmissionTemperature = 110
    spec.activeIndicators = {brakes = {color = colors.CRITICAL,
        switchOn = function() return true end, switchOff = function() return false end}}
    draw()
    assert(lamps.battery.color[4] < 1 and gauges[2].icon.color[2] == 1, "ignition check clears after start")
    spec.engineOilPressureBar = 1.5
    serverOilPressure(0.6)
    draw()
    assert(gauges[2].icon.color[2] == colors.CRITICAL[2], "1.5 bar is low at rated speed")
    serverOilPressure(1)
    draw()
    assert(gauges[2].icon.color[2] == 1, "the same pressure is sufficient at idle")
    spec.engineOilPressureBar = 3.5
    assert(lamps.transmission.color[2] == colors.CRITICAL[2] and hud.airRestrictionIcon.color[2] == colors.WARNING[2]
        and lamps.brakes.color[2] == colors.CRITICAL[2], "multiple warnings light independently")
    for _, sample in ipairs({
        {1.15, 0.451, false}, {1, 0.450000006, true}, {0.75, 0.351, false},
        {0.75, 0.35, true}, {0.5, 0.251, false}, {0.5, 0.25, true},
        {0.25, 0.151, false}, {0.25, 0.15, true}, {0.1, 0.2, false}, {0, 0, false}
    }) do
        spec.dynamicMotorLoad, spec.engineAirSupplyLevel = sample[1], sample[2]
        draw()
        assert((hud.airRestrictionIcon.color[4] == 1) == sample[3], "intake warning follows load and air supply")
        local analogIndicators = spec.activeIndicators
        spec.year, spec.activeIndicators = 2020, {}
        draw()
        assert((statusText.text == "AIR FILTER") == sample[3] and wasRendered(hud.airRestrictionIcon) == sample[3],
            "both dashboard generations share the same intake threshold")
        spec.year, spec.activeIndicators = 1979, analogIndicators
    end
    spec.dynamicMotorLoad = oldLoad
    spec.engineAirSupplyLevel, spec.transmissionTemperature = 0.5, ADS_Config.FACTORS.TRANSMISSION_OVERHEAT.TEMPERATURE_THRESHOLD
    draw()
    assert(lamps.transmission.color[2] == colors.WARNING[2] and hud.airRestrictionIcon.color[4] < 1)
    manual = true
    draw()
    assert(not wasRendered(lamps.transmission) and wasRendered(hud.airRestrictionIcon) and wasRendered(lamps.brakes))
    manual, spec.instrumentsOff = false, true
    draw()
    for _, lamp in ipairs({lamps.battery, lamps.transmission, hud.airRestrictionIcon, lamps.brakes}) do
        assert(wasRendered(lamp) and lamp.color[4] < 1, "no lit lamps without power")
    end
    spec.activeIndicators, spec.transmissionTemperature, spec.engineAirSupplyLevel = oldIndicators, oldTemp, nil
    meter.adsAnalogHeaders, spec.instrumentsOff, spec.year = false, false, 1980
    local oldAudio, buzzes, expectedSignal = ADS_Audio, 0, "vehicle.clusterBuzzer"
    ADS_Audio = {play = function(owner, name)
        assert(owner == vehicle and name == expectedSignal, "wrong generation of dashboard sound: " .. tostring(name))
        buzzes = buzzes + 1
        return true
    end}
    local beforeTemp = spec.transmissionTemperature
    spec.transmissionTemperature = 110
    vehicle.getServiceInterval = function() return 5 end
    draw()
    assert(#gauges == 4 and gauges[3].id == "transmission" and gauges[4].id == "battery")
    checkDialSpacing(50, 9)
    assert(wasRendered(gauges[3].needle) and gauges[3].position == 0.8 and wasRendered(drums.frame))
    assert(wasRendered(lamps.transmission) and lamps.transmission.color[2] == colors.CRITICAL[2])
    assert(math.abs(ADS_Hud.getSpeedMeterLeftEdge(meter) - math.min(background.x, hud.analogPanel.x)) < 0.000001)
    spec.year, manual = 1984, true
    draw()
    hud:drawSpeedMeterExtension(meter)
    assert(hud.analogPanel.uvs[1] == 4 * 384, "three-socket plate without a transmission sensor")
    assert(#gauges == 3 and not wasRendered(lamps.transmission) and gauges[3].id == "battery")
    checkDialSpacing(61.2, 14)
    manual = false
    draw()
    assert(#gauges == 4 and wasRendered(gauges[3].face))
    assert(buzzes == 0, "analog clusters are silent")
    spec.year, spec.engineTemperature, g_time = 1985, 91, 10000
    draw()
    separatorDraws = {}
    hud:drawSpeedMeterExtension(meter)
    hud:drawSpeedMeterDepth(meter)
    assert(#separatorDraws == 0 and wasRendered(hud.earlyDigitalPanel) and wasRendered(hud.speedMeterDepth))
    assert(math.abs(ADS_Hud.getSpeedMeterLeftEdge(meter) - hud.earlyDigitalPanel.x) < 0.000001)
    assert(wasRendered(lamps.transmission) and wasRendered(drums.frame) and #texts == 0)
    for i, gauge in ipairs(gauges) do
        assert(wasRendered(gauge.bar) and gauge.strip == nil and not wasRendered(gauge.face))
        local offset = gauge.icon.x + gauge.icon.width / 2 - gauge.bar.x - gauge.bar.width / 2
        assert((i <= 2 and offset > 0) or (i > 2 and offset < 0), "icons and windows follow the dial curve")
        local legend = hud.barsLegends[gauge.id]
        assert(wasRendered(legend) and legend.uvs[2] == 4 + (i - 1) * 48)
        -- The caption has a 1 px transparent border. The gearbox symbol
        -- has the smallest top inset of the three smaller icons (3 of 64 px).
        local topInset = gauge.id == "oil" and 25 / 88 or 3 / 64
        assert(legend.y + legend.height / 8 > gauge.icon.y + gauge.icon.height * (1 - topInset))
        assert(legend.adsY + legend.height < hud:scalePixelToScreenHeight((2.5 - i) * 55 + 22),
            "striped caption clears the raised edge")
        assert(gauge.icon.y > gauge.bar.y + gauge.bar.height)
        if i > 1 then assert(gauge.icon.y + gauge.icon.height < gauges[i-1].bar.y) end
    end
    assert(gauges[3].frame == 19 and gauges[3].icon.color[2] == colors.CRITICAL[2])
    assert(not wasRendered(hud.barsLegends.sprayPressure) and hud.barsLegends.transmission.g == 1
        and hud.barsLegends.transmission.a == ADS_Hud.getDashboardAlpha(), "gearbox alert leaves TRANS untinted")
    assert(gauges[2].frame == 7, "3.5 bar fills seven segments")
    draw()
    assert(buzzes == 1, "persistent transmission overheat sounds once")
    spec.year, spec.engineLubricationLevel, spec.transmissionTemperature = 1989, 0.3, 60
    spec.activeIndicators.oil = {color = colors.CRITICAL, switchOn = function() return true end,
        switchOff = function() return false end}
    draw()
    assert(gauges[2].frame == 7 and buzzes == 1, "neither oil level nor lubrication can trip a pressure gauge")
    spec.activeIndicators.oil = nil
    spec.engineLubricationLevel, spec.engineOilPressureBar = 1, 1.5
    serverOilPressure(0.6)
    draw()
    draw()
    assert(gauges[2].frame == 15 and gauges[3].frame < 11, "low pressure turns four segments red")
    assert(buzzes == 2, "a persistent pressure deficit sounds once")
    motorState = 1
    draw()
    for i, gauge in ipairs(gauges) do
        assert(gauge.frame == 0 and gauge.bar.uvs[1] == (i - 1) * 64 + 2, "printed scales remain visible")
        assert(wasRendered(hud.barsLegends[gauge.id]), "striped labels remain visible with the key off")
    end
    motorState = 2
    draw()
    for _, gauge in ipairs(gauges) do assert(gauge.frame == 10, "brief amber segment check") end
    g_time = g_time + ADS_Config.HUD.SEGMENT_CHECK_MS + 1
    draw()
    assert(gauges[1].frame < 10, "held ignition does not restart the check")
    motorState = 3
    draw()
    assert(buzzes == 2, "no buzzer on shutdown, lamp check or cranking")
    manual, motorState = true, 4
    serverOilPressure(1)
    spec.engineOilPressureBar, spec.engineOilPressureFactor, spec.engineOilPressureSampled = 0, 0, false
    spec.engineLubricationLevel, spec.engineTemperature, spec.systemVoltageV = 1, 104, 12
    draw()
    assert(gauges[2].icon.color[2] == colors.CRITICAL[2], "silent oil control stays on pending a sample")
    assert(buzzes == 2 and gauges[3].bar.uvs[1] == 194, "warning only, battery keeps its printed scale")
    assert(gauges[1].icon.color[2] == colors.WARNING[2], "coolant warning remains visible without a side strip")
    spec.engineTemperature, spec.systemVoltageV = 110, 11.8
    draw()
    draw()
    assert(buzzes == 3, "simultaneous critical readings share one sound")
    spec.engineTemperature, spec.systemVoltageV = 91, 14.1
    draw()
    spec.systemVoltageV = 11.8
    draw()
    assert(buzzes == 4, "voltage recovery re-arms the buzzer")
    spec.systemVoltageV, spec.engineLubricationLevel = 14.1, nil
    draw()
    assert(buzzes == 4, "a missing reading is not a measured zero")
    spec.engineLubricationLevel = 1
    separatorDraws = {}
    hud:drawSpeedMeterExtension(meter)
    assert(#gauges == 3 and #separatorDraws == 0 and not wasRendered(lamps.transmission))
    assert(wasRendered(hud.earlyDigitalPanel) and gauges[3].strip == nil)
    -- Check the three windows against the pressed sockets in the striped face.
    assert(not hud.activeGaugeLegends and not wasRendered(hud.barsLegends.oil),
        "three-gauge panel already has its own printed legends")
    assert(hud.earlyDigitalPanel.adsTile == 3)
    for i, gauge in ipairs(gauges) do
        local cx = gauge.x + gauge.bar.width * 0.5
        local cy = gauge.y + gauge.bar.height * 0.5
        local mid = (2 - i) * 220 / 3
        assert(math.abs(cx - hud:scalePixelToScreenWidth(({-139, -151, -122})[i])) < 1e-7)
        assert(math.abs(cy - hud:scalePixelToScreenHeight(mid - 17)) < 1e-7)
        -- The oil can has 25 transparent rows at the top of its 88 px tile.
        local topInset = gauge.id == "oil" and gauge.icon.height * 25 / 88 or 0
        assert(gauge.iconY > gauge.y + gauge.bar.height
            and gauge.iconY + gauge.icon.height - topInset < hud:scalePixelToScreenHeight(mid + 16.7),
            "1985 symbol fits between the bar and its printed caption")
    end
    manual = false
    vehicle.getServiceIntervalElapsedHours = function() return hours end
    hours, spec.year, spec.systemVoltageV = 4.9, 1990, 14.1
    spec.engineOilPressureBar = 1.5
    spec.engineOilPressureFactor, spec.engineOilPressureSampled = 1, true
    expectedSignal = "vehicle.clusterPiezo"
    draw()
    hud:drawSpeedMeterExtension(meter)
    local lcd = hud.serviceLcd
    assert(wasRendered(hud.earlyDigitalPanel)
        and not wasRendered(drums.frame) and #texts == 0)
    assert(math.abs(ADS_Hud.getSpeedMeterLeftEdge(meter) - hud.earlyDigitalPanel.x) < 0.000001,
        "the common surround defines the classic HUD's left edge")
    assert(#gauges == 4 and gauges[3].id == "transmission" and wasRendered(lamps.transmission))
    assert(gauges[2].lcdFrame == 4, "warm idle shows four LCD segments")
    for _, gauge in ipairs(gauges) do
        local mark = hud.lcdLegends[gauge.id]
        assert(wasRendered(mark) and mark.uvs[2] == (gauge.id == "oil" and 198 or 150))
        assert(mark.x < gauge.icon.x and mark.x + mark.width > gauge.icon.x + gauge.icon.width
            and mark.y > gauge.lcdBar.y + gauge.lcdBar.height, "L/H flanks the icon above its bar")
    end
    serverOilPressure(0.6)
    draw()
    assert(gauges[2].lcdFrame == 4 and gauges[2].icon.color[2] == colors.CRITICAL[2],
        "passive LCD keeps the measured pressure and lights the oil warning")
    assert(hud.lcdLegends.oil.g == hud.lcdLegends.battery.g and hud.lcdLegends.oil.a == ADS_Hud.getDashboardAlpha(),
        "oil warning does not recolour printed marks")
    serverOilPressure(1)
    draw()
    for _, gauge in ipairs(gauges) do
        assert(wasRendered(gauge.lcdBar) and not wasRendered(gauge.bar) and not wasRendered(gauge.face))
    end
    assert(wasRendered(lcd.frame) and wasRendered(lcd.track) and not wasRendered(lcd.mark))
    assert(wasRendered(lcd.digits[1]), "elapsed service hours are displayed on the LCD")
    local elapsedTenths = table.concat(lcd.digits[1].uvs, ",")
    local daylightBar = table.concat(gauges[1].lcdBar.uvs, ",")
    vehicle.spec_lights = {lightsTypesMask = 1, maxLightStateMask = 15}
    draw()
    assert(table.concat(gauges[1].lcdBar.uvs, ",") ~= daylightBar, "headlights switch the LCD palette")
    for _, signals in ipairs({0, 64, 128, 1024, 64 + 1024}) do
        vehicle.spec_lights.lightsTypesMask = signals
        draw()
        assert(not lcd.backlit and table.concat(gauges[1].lcdBar.uvs, ",") == daylightBar,
            "brakes, turn signals and reverse alone leave both LCDs unlit")
        vehicle.spec_lights.lightsTypesMask = signals + 1
        draw()
        assert(lcd.backlit and table.concat(gauges[1].lcdBar.uvs, ",") ~= daylightBar,
            "headlights keep both LCDs lit during automatic signals")
    end
    vehicle.spec_lights = nil
    hours = 5
    draw()
    assert(wasRendered(lcd.track) and lcd.bars == 10 and not wasRendered(lcd.mark)
        and table.concat(lcd.digits[1].uvs, ",") ~= elapsedTenths, "the exact interval still shows a full bar")
    do
        local fullHeight = lcd.digits[1].height
        hours = 5.001
        draw()
        assert(wasRendered(lcd.mark) and not wasRendered(lcd.track) and lcd.digits[1].height < fullHeight,
            "SERVICE replaces the bar even before the next displayed tenth")
        assert(lcd.mark.x >= lcd.frame.x and lcd.mark.x + lcd.mark.width <= lcd.frame.x + lcd.frame.width
            and lcd.mark.y >= lcd.frame.y and lcd.mark.y + lcd.mark.height < math.min(lcd.digits[1].y, lcd.hours.y, lcd.dot.y),
            "SERVICE stays inside the window below the hours")
        hours = 0
        draw()
        assert(not wasRendered(lcd.mark) and wasRendered(lcd.track) and lcd.bars == 0 and lcd.digits[1].height == fullHeight,
            "service restores the normal digits and empty bar")
        hours = 5.001
        draw()
    end
    local buzzesBeforeLCD = buzzes
    spec.engineTemperature = 110
    draw()
    draw()
    assert(buzzes == buzzesBeforeLCD + 1, "an LCD cluster sounds once for a persistent critical reading")
    spec.engineTemperature = 91
    draw()
    motorState = 1
    draw()
    local blankBar = table.concat(gauges[1].lcdBar.uvs, ",")
    assert(blankBar ~= daylightBar and wasRendered(lcd.digits[1]),
        "engine off blanks the gauge while the powered hour meter stays visible")
    spec.engineTemperature = 110
    draw()
    assert(table.concat(gauges[1].lcdBar.uvs, ",") == blankBar and buzzes == buzzesBeforeLCD + 1,
        "hot readings cannot fill the parked gauge or re-trigger the buzzer")
    spec.instrumentsOff = true
    draw()
    assert(not wasRendered(lcd.digits[1]) and not wasRendered(lcd.mark),
        "losing instrument power blanks the service display")
    assert(wasRendered(hud.lcdLegends.oil), "printed marks remain visible without power")
    spec.instrumentsOff, spec.engineTemperature, motorState = false, 91, 4
    spec.year, manual = 1994, true
    draw()
    assert(#gauges == 3 and gauges[3].id == "battery"
        and wasRendered(gauges[3].lcdBar) and not wasRendered(lamps.transmission))
    assert(wasRendered(lcd.digits[1]), "restoring power restores the LCD hours")
    for i, gauge in ipairs(gauges) do
        local caption = hud.lcdLegends[gauge.id]
        assert(wasRendered(caption) and caption.uvs[2] == 6 + (i - 1) * 48
            and caption.y + caption.height < gauge.lcdBar.y, "1994 three-window captions sit below their bars")
    end
    assert(not wasRendered(hud.lcdLegends.transmission), "no stale L/H after removing the transmission gauge")
    g_time = g_time + ADS_Config.HUD.SEGMENT_CHECK_MS
    spec.year, manual, expectedSignal = 1995, false, "vehicle.clusterDouble"
    spec.engineOilPressureBar = 3.5
    local previousLoad = spec.dynamicMotorLoad
    spec.dynamicMotorLoad, spec.transmissionTemperature = 0.47, 69
    draw()
    hud:drawSpeedMeterExtension(meter)
    assert(wasRendered(hud.earlyDigitalPanel))
    assert(#gauges == 5 and gauges[1].value == 47 and gauges[2].value == 91)
    assert(gauges[3].id == "oil" and gauges[3].digits == nil and wasRendered(gauges[3].lcdBar))
    assert(gauges[3].lcdFrame % 11 == 7, "numeric dashboard retains its pressure bar")
    spec.engineOilPressureBar = 0.99
    serverOilPressure(0.99)
    draw()
    assert(gauges[3].lcdFrame % 11 == 3 and gauges[3].icon.color[2] == colors.CRITICAL[2],
        "below one bar lights the numeric LCD oil alarm")
    spec.engineOilPressureBar = 1
    serverOilPressure(1)
    draw()
    assert(gauges[3].lcdFrame % 11 == 4 and gauges[3].icon.color[2] ~= colors.CRITICAL[2],
        "the first segment beyond the printed red zone clears the idle alarm")
    assert(gauges[4].value == 69 and gauges[5].value == 141 and wasRendered(gauges[5].point))
    assert(wasRendered(lcd.frame) and wasRendered(lamps.transmission))
    vehicle.spec_lights = {maxLightStateMask = 63, lightsTypesMask = 256 + 4096}
    draw()
    assert(not lcd.backlit and gauges[1].lcdFrame < 11, "numeric LCD ignores automatic bits on a wider light mask")
    vehicle.spec_lights.lightsTypesMask = 256 + 4096 + 32
    draw()
    assert(lcd.backlit and gauges[1].lcdFrame >= 11, "vehicle-specific selectable lights still work")
    vehicle.spec_lights = nil
    local oldElectrical = ADS_Electrical
    ADS_Electrical = {toDisplayVoltage = function(_, v) return 2 * v end}
    spec.engineTemperature, fahrenheit = -30, true
    draw()
    assert(gauges[2].value == -22 and gauges[2].unit == "F" and wasRendered(gauges[2].minus))
    assert(gauges[5].value == 282 and gauges[5].unit == "V")
    ADS_Electrical, fahrenheit = oldElectrical, false
    local beforeDouble = buzzes
    spec.engineTemperature = 112
    draw()
    draw()
    assert(buzzes == beforeDouble + 1 and gauges[2].value == 112)
    spec.year, manual, spec.engineTemperature = 1999, true, 91
    draw()
    hud:drawSpeedMeterExtension(meter)
    assert(#gauges == 4 and gauges[4].id == "battery" and not wasRendered(lamps.transmission))
    assert(wasRendered(hud.earlyDigitalPanel) and not wasRendered(gauges[2].minus))
    spec.instrumentsOff = true
    draw()
    assert(not wasRendered(gauges[1].digits[1]) and not wasRendered(lcd.digits[1]))
    spec.instrumentsOff, spec.year = false, 2000
    spec.engineOilPressureBar = 6
    draw()
    assert(gauges[3].lcdFrame == 10, "cold pressure reaches full scale on the inverse dashboard")
    assert(gauges[3].value == 888 and gauges[3].icon.x + gauges[3].icon.width < gauges[3].digits[3].x,
        "the full amber segment test clears the oil can")
    spec.engineOilPressureBar = 0
    serverOilPressure(0)
    draw()
    assert(gauges[3].lcdFrame == 12 and activations.oil, "measured zero pressure lights a red segment and sounds")
    assert(gauges[3].value == 0 and wasRendered(gauges[3].point) and wasRendered(gauges[3].digits[2]))
    assert(gauges[1].value == 888, "a real pressure fault overrides the test only where needed")
    g_time = g_time + ADS_Config.HUD.SEGMENT_CHECK_MS
    spec.engineOilPressureBar = 2.5
    serverOilPressure(1)
    draw()
    assert(gauges[3].lcdFrame == 5 and not activations.oil, "reaching the rated minimum clears the warning")
    do
        local oil, units = gauges[3], ADS_Config.HUD.UNIT_SYSTEM
        assert(oil.value == 25 and oil.unit == "bar" and wasRendered(oil.point))
        assert(oil.suffix.name:match("colorReadings%.dds$") and oil.suffix.uvs[1] == 312)
        ADS_Config.HUD.UNIT_SYSTEM = 2
        draw()
        assert(oil.value == 36 and oil.unit == "psi" and not wasRendered(oil.point) and oil.suffix.uvs[1] == 364)
        ADS_Config.HUD.UNIT_SYSTEM, spec.engineOilPressureSampled = units, false
        draw()
        assert(wasRendered(oil.minus) and wasRendered(oil.suffix) and not wasRendered(oil.digits[1]))
        spec.engineOilPressureSampled = true
        draw()
        assert(wasRendered(oil.digits[1]) and not wasRendered(oil.minus))
    end
    assert(#gauges == 4 and gauges[1].value == 47 and wasRendered(hud.inverseServiceLcd.digits[1]))
    assert(not wasRendered(lcd.frame) and gauges[2].lcdFrame < 11)
    local function checkDigitalPanel(u, v, barWidth)
        hud:drawSpeedMeterExtension(meter)
        local panel = hud.digitalPanel
        assert(wasRendered(panel) and panel.uvs[1] == u and panel.uvs[2] == v, "matching digital surround")
        assert(panel.a == hud.speedMeterExtensionPanel.a and not wasRendered(hud.speedMeterExtensionPanel))
        if barWidth then
            for _, gauge in ipairs(gauges) do
                assert(math.abs(gauge.lcdBar.width - hud:scalePixelToScreenWidth(barWidth)) < 0.000001,
                    "segment strip fits its recess")
            end
        end
    end
    checkDigitalPanel(320, 0, 54)
    manual, spec.year = false, 2005
    vehicle.spec_lights = {maxLightStateMask = 15, lightsTypesMask = 1}
    draw()
    assert(#gauges == 5 and gauges[2].barDim and gauges[2].lcdFrame < 11)
    assert(gauges[3].digits[1].color[2] == ADS_Hud.getInverseColor(true)[2]
        and gauges[3].suffix.color[2] == gauges[3].digits[1].color[2])
    checkDigitalPanel(0, 0, 54)
    local beforeCritical = buzzes
    spec.engineTemperature = 112
    draw()
    assert(gauges[2].lcdFrame >= 11 and buzzes == beforeCritical, "red hot bar without the 1995 double tone")
    motorState = 1; draw()
    assert(gauges[2].digits[1].renderAlpha < 0.25 and gauges[2].value == 888,
        "unlit electrodes do not retain the hot coolant reading")
    motorState = 2
    draw()
    assert(buzzes == beforeCritical and gauges[2].digits[1].renderAlpha == 1)
    expectedSignal = "vehicle.clusterWarning"
    assert(gauges[2].lcdFrame == 10 and gauges[2].value == 888 and not activations.coolant)
    g_time, motorState = g_time + ADS_Config.HUD.SEGMENT_CHECK_MS, 4
    draw()
    assert(gauges[2].value == 112 and gauges[2].lcdFrame >= 11)
    vehicle.spec_lights, spec.engineTemperature = nil, 91
    spec.instrumentsOff, spec.dynamicMotorLoad = false, previousLoad
    spec.year, manual = 1994, false
    draw()
    assert(#gauges == 4 and gauges[1].id == "coolant" and gauges[3].id == "transmission")
    manual = true
    spec.year = 1989
    draw()
    hud:drawSpeedMeterExtension(meter)
    assert(wasRendered(hud.earlyDigitalPanel)
        and wasRendered(gauges[3].bar) and not wasRendered(gauges[3].lcdBar) and wasRendered(drums.frame),
        "switching back restores the segment cluster and mechanical service drums")
    manual, spec.transmissionTemperature = false, beforeTemp
    vehicle.getServiceInterval, vehicle.getServiceIntervalElapsedHours = oldInterval, oldElapsed
    ADS_Audio, spec.year = oldAudio, 2006
    do
        local previousTemp, previousState, previousReadings = sampleTemperature, temperatureState, spec.hydraulicReadings
        local previousBar, previousSample = spec.engineOilPressureBar, spec.engineOilPressureSampled
        spec.hydraulicReadings, sampleTemperature, temperatureState = {}, 64, nil
        spec.engineOilPressureBar, spec.engineOilPressureSampled = 3.5, true
        draw()
        checkDigitalPanel(320, 512, 52)
        assert(#gauges == 6 and gauges[1].id == "engine" and gauges[2].id == "coolant" and gauges[3].id == "oil"
            and gauges[4].id == "transmission" and gauges[5].id == "battery"
            and gauges[6].id == "hydraulicTemperature" and gauges[6].value == 64)
        local oil = gauges[3]
        assert(oil.value == 35 and oil.unit == "bar" and wasRendered(oil.point) and wasRendered(oil.suffix))
        assert(wasRendered(lamps.oil) and gauges[6].lcdFrame < 11)
        serverOilPressure(0.5)
        draw()
        assert(activations.oil and oil.value == 35, "the oil lamp does not replace the measured pressure")
        serverOilPressure(1)
        ADS_Config.HUD.UNIT_SYSTEM = 2
        draw()
        assert(oil.value == 51 and oil.unit == "psi" and not wasRendered(oil.point) and wasRendered(oil.suffix))
        ADS_Config.HUD.UNIT_SYSTEM = 1
        spec.engineOilPressureSampled = false
        draw()
        assert(not wasRendered(oil.digits[1]) and wasRendered(oil.minus) and wasRendered(oil.suffix),
            "the fitted gauge shows a dash and unit until its first sample")
        spec.engineOilPressureBar, spec.engineOilPressureSampled = 0, true
        draw()
        assert(oil.value == 0 and wasRendered(oil.digits[1]) and wasRendered(oil.point), "zero is a measured pressure")
        spec.engineOilPressureBar = 3.5
        motorState = 1
        draw()
        assert(wasRendered(oil.digits[1]) and oil.value == 888 and oil.digits[1].renderAlpha < 0.25
            and oil.point.renderAlpha == oil.digits[1].renderAlpha and oil.suffix.renderAlpha == oil.point.renderAlpha,
            "key-off retains only the faint segment pattern, decimal and unit")
        motorState = 2
        draw()
        assert(oil.value == 888 and wasRendered(oil.point) and oil.point.renderAlpha == 1,
            "ignition test lights the pressure digits at full brightness")
        motorState, g_time = 4, g_time + ADS_Config.HUD.SEGMENT_CHECK_MS
        draw()
        assert(oil.value == 35)
        temperatureState = "WARNING"
        draw()
        assert(gauges[6].lcdFrame >= 11 and gauges[6].lcdFrame < 22)
        temperatureState = "CRITICAL"
        draw()
        assert(gauges[6].lcdFrame >= 22)
        spec.year, manual = 2010, true
        draw()
        assert(#gauges == 5 and gauges[3].id == "oil" and gauges[4].id == "battery" and gauges[5].id == "hydraulicTemperature")
        checkDigitalPanel(640, 0, 52)
        manual, spec.hydraulicReadings = false, nil
        draw()
        assert(#gauges == 5 and gauges[3].id == "oil" and gauges[4].id == "transmission" and gauges[5].id == "battery")
        checkDigitalPanel(640, 0, 52)
        manual = true
        draw()
        checkDigitalPanel(0, 512, 52)
        assert(#gauges == 4 and gauges[3].id == "oil" and gauges[4].id == "battery")
        sampleTemperature, temperatureState, spec.hydraulicReadings = previousTemp, previousState, previousReadings
        spec.engineOilPressureBar, spec.engineOilPressureSampled = previousBar, previousSample
        spec.year, manual, g_time = 2011, false, previousTime
    end
    draw()
    assert(not wasRendered(gauges[1].face) and not wasRendered(gauges[1].bar)
        and not wasRendered(gauges[1].lcdBar) and #texts > 0)
    do
        local cluster = hud.matrixCluster
        local function checkStatusLamp(group, matrix)
            local layout, colors = ADS_Hud.DASHBOARD_STATUS, ADS_VehiclePerformance.COLORS
            local lamp = group.statusLamp
            assert(lamp.uvs[4] == (matrix and 184 or 216))
            for _, tint in ipairs({layout.inactiveColor, colors.WARNING, colors.CRITICAL,
                    layout.blinkOffColor, colors.CRITICAL, colors.COOL, layout.inactiveColor}) do
                draws = {}
                hud:drawDashboardStatus(meter, "warning", tint)
                local lit = tint ~= layout.inactiveColor and tint ~= layout.blinkOffColor
                assert(wasRendered(lamp) == lit and wasRendered(hud.dashboardStatusHalo) == lit)
                if lit then
                    assert(lamp.x == group.status.x and lamp.y == group.status.y and lamp.height == group.status.height)
                    assert(lamp.width == hud:scalePixelToScreenWidth(12))
                    for channel = 1, 4 do
                        assert(lamp.color[channel] == tint[channel] and lamp.color[channel] == group.border.color[channel])
                    end
                end
            end
            draws = {}
            hud:drawDashboardStatus(meter, nil)
            assert(wasRendered(group.status) and not wasRendered(lamp))
            draw()
        end
        checkStatusLamp(cluster, true)
        checkDigitalPanel(640, 512)
        do
            local symbols, colors = hud.matrixSymbols, ADS_VehiclePerformance.COLORS
            for _, name in ipairs(ADS_Hud.DASHBOARD_ARC.matrixOrder) do
                local icon = symbols[name]
                assert(icon.name == "images/icons/hud/matrixSymbols.dds" and wasRendered(icon), name)
                assert(getIndicator(name).icon == icon and not wasRendered(icon.adsOriginal))
            end
            assert(wasRendered(symbols.warning) and not wasRendered(hud.indicators.warning.icon))
            local function checkTint(icon, expected)
                for channel = 1, 4 do assert(icon.color[channel] == expected[channel]) end
            end
            for _, id in ipairs({"oil", "warning", "fanReversal"}) do
                hud:drawDashboardStatus(meter, id, colors.WARNING)
                local icon = symbols[id]
                local center = icon.x + icon.width / 2 - cluster.status.x
                assert(math.abs(center - hud:scalePixelToScreenWidth(17.5)) <= 0.501 / g_screenWidth, "matrix icon stays in its own cell")
                assert(icon.x + icon.width < cluster.status.x + hud:scalePixelToScreenWidth(27))
                local line = hud.matrixLines.status
                assert(line.text == ADS_Hud.DASHBOARD_STATUS.labels[id] and line.count > 0)
                assert(line[1].x >= cluster.status.x + hud:scalePixelToScreenWidth(29))
                assert(line[line.count].x + line[line.count].width <= cluster.status.x + cluster.status.width
                    - hud:scalePixelToScreenWidth(3), "matrix label fits beside the divider")
            end
            local originalState = temperatureState
            for _, state in ipairs({"COOL", "WARNING", "CRITICAL"}) do
                temperatureState = state
                draw()
                checkTint(symbols.hydraulicTemperature, colors[state])
            end
            temperatureState = originalState
            for _, tint in ipairs({colors.WARNING, colors.CRITICAL, ADS_Hud.DASHBOARD_STATUS.blinkOffColor}) do
                hud:drawDashboardStatus(meter, "warning", tint)
                checkTint(symbols.warning, tint)
            end
            draw()
        end
        assert(wasRendered(cluster.status) and wasRendered(cluster.border))
        assert(#cluster.segments == 7 and cluster.slotOf.oilPressure == 3
            and cluster.slotOf.hydraulicPressure == 7 and not cluster.slotOf.hydraulicFlow)
        assert(statusText.matrix and texts[1].matrix and texts[1].text:sub(-1) == "%")
        assert(math.abs(cluster.border.width - hud:scalePixelToScreenWidth(89)) < 1e-8)
        assert(math.abs(cluster.border.height - hud:scalePixelToScreenHeight(23)) < 1e-8)
        assert(statusText.size <= hud:scalePixelToScreenHeight(9))
        assert(not wasRendered(hud.hydraulicIndicators.hydraulicPressure.ring)
            and not wasRendered(hud.hydraulicIndicators.hydraulicFlow.ring) and maximums == 0)
        assert(#texts == 7 and texts[3].matrix and captions[3].text == "bar"
            and captions[7].text == "bars" and #demandTexts == 0)
        local function checkPairedRings(ring, hydraulic)
            local atlas = ADS_Hud.DASHBOARD_RING
            local diameter = ring.ring.width * atlas.bounds[3] / atlas.tileSize
            assert(math.abs(diameter - hud:scalePixelToScreenWidth(20)) < 1e-8)
            assert(ring.ring.width == hydraulic.ring.width and ring.ring.height == hydraulic.ring.height
                and ring.ringFill.width == hydraulic.ringFill.width and ring.ringFill.height == hydraulic.ringFill.height,
                "work and hydraulic gauges use equal tracks and fills")
        end

        local function checkDigitalSprayer()
            local caps, state, oldTemp = spec.adsVehicleCapabilities, ADS_VehicleState, spec.transmissionTemperature
            local units, colors = ADS_Config.HUD.UNIT_SYSTEM, ADS_VehiclePerformance.COLORS
            local reads, bar, switchedOn, flow = 0, 3, true, 437.4
            ADS_VehicleState = {getSprayPressureBar = function(v)
                assert(v == vehicle)
                reads = reads + 1
                return bar, switchedOn, flow
            end}
            spec.adsVehicleCapabilities = {isSelfPropelledSprayer = true}
            ADS_Config.HUD.UNIT_SYSTEM = 1
            draw()
            local icons = hud.sprayIcons
            assert(icons.pressure == hud.matrixSymbols.sprayPressure and icons.flow == hud.matrixSymbols.sprayFlow)
            assert(reads == 1 and #texts == 7 and #captions == 7)
            assert(texts[3].text == "3.0" and captions[3].text == "bar" and texts[3].matrix)
            assert(texts[4].text == "437" and captions[4].text == "L/min" and texts[4].matrix)
            assert(captions[6].text == "celsius" and captions[7].text == "bars")
            assert(wasRendered(icons.pressure) and wasRendered(icons.flow) and icons.pressure.color[1] == ADS_Hud.COLOR_GAME_GREEN[1])
            assert(not wasRendered(hud.oilPressureIndicator.icon) and not wasRendered(hud.indicators.transmission.icon))
            serverOilPressure(0.6)
            draw()
            assert(activations.oil and statusText.text == "OIL" and statusText.color == colors.CRITICAL)
            assert(texts[3].text == "3.0" and texts[3].color == ADS_Hud.DASHBOARD_ARC.matrixWhite)
            serverOilPressure(1)
            spec.transmissionTemperature = 110
            draw()
            assert(activations.transmission and statusText.text == "GENERAL" and statusText.color == colors.CRITICAL)
            assert(texts[4].text == "437" and not wasRendered(hud.indicators.transmission.icon))
            spec.transmissionTemperature, spec.year, manual = oldTemp, 2015, true
            ADS_Config.HUD.UNIT_SYSTEM = 2
            draw()
            assert(texts[3].text == "44" and captions[3].text == "psi")
            assert(texts[4].text == "116" and captions[4].text == "GPM" and #dotDraws == 0)
            ADS_Config.HUD.UNIT_SYSTEM, bar, flow = 1, 1.5, 1200
            draw()
            assert(texts[3].text == "1.5" and texts[4].text == "1200")
            bar, flow = 0, 0
            draw()
            assert(texts[3].text == "0.0" and texts[4].text == "0.0" and icons.pressure.color[1] == ADS_Hud.COLOR_GAME_GREEN[1])
            switchedOn = false
            draw()
            assert(icons.pressure.color[1] == ADS_Hud.DASHBOARD_ARC.matrixIcon[1])
            spec.instrumentsOff, reads = true, 0
            draw()
            assert(reads == 0 and #texts == 0 and not wasRendered(icons.flow) and not wasRendered(icons.pressure))
            spec.instrumentsOff, manual = false, false
            draw()
            g_time = (g_time or 0) + math.ceil(ADS_Hud.DASHBOARD_ARC.startupSweepDuration) + 1
            local steps = ADS_Hud.DASHBOARD_RING.steps
            local hydraulic = hud.hydraulicIndicators.hydraulicFlow
            for _, year in ipairs({2016, 2020, 2021, 2026}) do
                spec.year, manual = year, year == 2020 or year == 2026
                bar, switchedOn, flow, reads = 3, true, 150, 0
                draw()
                local ring = hud.workRing
                assert(icons.pressure ~= hud.matrixSymbols.sprayPressure and icons.flow ~= hud.matrixSymbols.sprayFlow)
                checkPairedRings(ring, hydraulic)
                assert(reads == 1 and #texts == 7 and #captions == 7 and #dotDraws == 0)
                assert(wasRendered(icons.pressure) and wasRendered(icons.flow))
                assert(not wasRendered(hud.oilPressureIndicator.icon) and not wasRendered(hud.indicators.transmission.icon))
                assert(texts[3].text == "3.0" and captions[3].text == "bar")
                assert(texts[4].text == "150" and captions[4].text == "L/min")
                assert(wasRendered(ring.ringFill) and ring.ringFrame == steps / 4)
                assert(wasRendered(hydraulic.ringFill) and captions[7].text == "140 bar" and flowUnit.text == "L/min")
                local hydraulicFrame = hydraulic.ringFrame
                ADS_Config.HUD.UNIT_SYSTEM = 2
                draw()
                assert(texts[3].text == "44" and captions[3].text == "psi")
                assert(texts[4].text == "40" and captions[4].text == "GPM" and ring.ringFrame == steps / 4)
                ADS_Config.HUD.UNIT_SYSTEM, flow = 1, 1200
                draw()
                assert(texts[4].text == "1200" and ring.ringFrame == steps and hydraulic.ringFrame == hydraulicFrame)
                if not manual then
                    spec.transmissionTemperature = 110
                    draw()
                    assert(activations.transmission and statusText.text == "GENERAL" and statusText.color[2] == colors.CRITICAL[2])
                    spec.transmissionTemperature = oldTemp
                    serverOilPressure(0.6)
                    draw()
                    assert(activations.oil and statusText.text == "OIL" and statusText.color[2] == colors.CRITICAL[2])
                    serverOilPressure(1)
                end
                bar, flow = 0, 0
                draw()
                assert(texts[4].text == "0.0" and wasRendered(ring.ring) and not wasRendered(ring.ringFill))
                assert(icons.pressure.color[1] == ADS_Hud.COLOR_GAME_GREEN[1] and hydraulic.ringFrame == hydraulicFrame)
                local separator = g_i18n.decimalSeparator
                g_i18n.decimalSeparator, flow = ",", 0.4
                draw()
                assert(texts[4].text == "0,4")
                g_i18n.decimalSeparator, flow = separator, 10
                draw()
                assert(texts[4].text == "10")
                spec.adsVehicleCapabilities.isSelfPropelledSprayer, manual = false, false
                draw()
                assert(wasRendered(hud.oilPressureIndicator.icon) and wasRendered(hud.indicators.transmission.icon))
                assert(not wasRendered(ring.ring) and not wasRendered(icons.flow) and wasRendered(hydraulic.ring))
                assert(ring.ring.width < hydraulic.ring.width, "restore regular ring sizes on the same dashboard era")
                spec.adsVehicleCapabilities.isSelfPropelledSprayer = true
            end
            local ecu, oldIndex = ADS_VehicleProfile.getHasElectronicEngineControl, spec.dashboardIndex
            local oldBar, sampled = spec.engineOilPressureBar, spec.engineOilPressureSampled
            local fitted = false
            ADS_VehicleProfile.getHasElectronicEngineControl = function() return fitted end
            spec.year, bar, flow = 1985, 3, 437.4
            local styles = ADS_Config.DASHBOARD_INDEX
            for _, index in ipairs({styles.matrix, styles.framed, styles.modern}) do
                spec.dashboardIndex, fitted, reads = index, false, 0
                spec.engineOilPressureBar, spec.engineOilPressureSampled = 4.2, true
                draw()
                assert(reads == 1 and #texts == 7 and #dotDraws == 0 and not pedalText)
                assert(wasRendered(hud.oilPressureIndicator.icon) and not wasRendered(hud.indicators.engine.icon))
                assert(texts[1].text == "4.2" and captions[1].text == "bar" and texts[1].y > texts[2].y)
                assert(texts[3].text == "3.0" and texts[4].text == "437" and captions[4].text == "L/min")
                local lineY = texts[3].y
                ADS_Config.HUD.UNIT_SYSTEM = 2
                draw()
                assert(texts[1].text == "61" and captions[1].text == "psi" and texts[3].text == "44")
                ADS_Config.HUD.UNIT_SYSTEM, spec.engineOilPressureSampled = 1, false
                draw()
                assert(texts[1].text == "-" and texts[3].text == "3.0")
                spec.engineOilPressureSampled, spec.engineOilPressureBar = true, 0
                serverOilPressure(0.6)
                draw()
                assert(texts[1].text == "0.0" and texts[1].color[2] == colors.CRITICAL[2])
                assert(statusText.text == "OIL" and activations.oil and texts[3].color[2] ~= colors.CRITICAL[2])
                serverOilPressure(1)
                fitted = true
                draw()
                assert(captions[1].text == "load" and not wasRendered(hud.oilPressureIndicator.icon))
                assert(texts[3].y == lineY and #texts == 7 and #dotDraws == 0)
            end
            -- The gearbox lamp is independent of the fourth (spray flow) cell.
            -- Exercise the same vehicle as its equipment and readings change.
            local sample, hasPump = spec.hydraulicReadings, ADS_Hydraulic.hasWorkHydraulics
            local enabled, pump = ADS_Config.HYDRAULICS.SIMULATION.ENABLED, false
            ADS_Hydraulic.hasWorkHydraulics = function(v) return v == vehicle and pump end
            spec.engineOilPressureBar, spec.engineOilPressureSampled = 4.2, true
            for _, index in ipairs({styles.matrix, styles.framed, styles.modern}) do
                spec.dashboardIndex = index
                for _, mech in ipairs({false, true}) do
                    for _, ecuFitted in ipairs({true, false}) do
                        manual, fitted, pump, spec.hydraulicReadings = mech, ecuFitted, false, nil
                        spec.transmissionTemperature = 110
                        hud:drawSpeedMeterExtension(meter)
                        draw()
                        local band = hud.activeRoadGauges
                        assert(band and band.kind == "sprayer" and #band.order == 5)
                        assert(#texts == 5 and #captions == 5 and #dotDraws == 0)
                        assert(captions[1].text == (fitted and "load" or "bar") and captions[5].text == "volts")
                        assert(texts[3].text == "3.0" and texts[4].text == "437" and captions[4].text == "L/min")
                        assert(wasRendered(icons.pressure) and wasRendered(icons.flow))
                        assert(not wasRendered(hud.indicators.transmission.icon) and not wasRendered(hud.hydraulicIndicators.hydraulicTemperature.icon))
                        assert(not wasRendered(hud.hydraulicIndicators.hydraulicFlow.ring))
                        assert((activations.transmission == true) == not mech)
                        assert((statusText.color[2] == colors.CRITICAL[2]) == not mech)
                        for i = 1, 5 do
                            assert(wasRendered(band.segments[i].segment) and (i == 1 or texts[i].y < texts[i - 1].y))
                        end
                        spec.transmissionTemperature, pump = oldTemp, true
                        draw()
                        assert(not hud.activeRoadGauges and #texts == 7 and #dotDraws == 0)
                        assert(texts[6].text == "-" and captions[6].text == "celsius" and texts[7].text == "-", "waiting for pump telemetry")
                        local y = texts[4].y
                        spec.hydraulicReadings = sample
                        draw()
                        assert(#texts == 7 and #dotDraws == 0 and texts[4].y == y and texts[7].text ~= "-")
                    end
                end
                ADS_Config.HYDRAULICS.SIMULATION.ENABLED = false
                draw()
                assert(#texts == 5 and #dotDraws == 0, "disabling hydraulics hides the last pump sample")
                ADS_Config.HYDRAULICS.SIMULATION.ENABLED = enabled
                spec.adsVehicleCapabilities.hydraulicsEnabled = false
                draw()
                assert(#texts == 5 and not hud.hydraulicSmoothing, "removing the circuit discards stale readings")
                spec.adsVehicleCapabilities.hydraulicsEnabled = nil
            end
            manual, ADS_Hydraulic.hasWorkHydraulics = false, hasPump
            ADS_VehicleProfile.getHasElectronicEngineControl, spec.dashboardIndex = ecu, oldIndex
            spec.engineOilPressureBar, spec.engineOilPressureSampled = oldBar, sampled
            spec.year, spec.adsVehicleCapabilities, ADS_VehicleState, ADS_Config.HUD.UNIT_SYSTEM = 2011, caps, state, units
            draw()
            g_time = (g_time or 0) + math.ceil(ADS_Hud.DASHBOARD_ARC.startupSweepDuration) + 1
            draw()
            assert(wasRendered(hud.indicators.transmission.icon) and not wasRendered(icons.flow))
        end
        checkDigitalSprayer()
        local function checkLoaderPanel(firstYear)
            local modern, hasRing = firstYear >= 2021, firstYear >= 2016
            local arc = ADS_Hud.DASHBOARD_ARC
            local idle = modern and not ADS_Config.HUD.ROTATE_DASHBOARD_ARCS and ADS_Hud.SPEEDMETER_EXTENSION.lineColor
                or arc.matrixGreen
            spec.year = firstYear
            local caps, sample, previousOil = spec.adsVehicleCapabilities, spec.hydraulicReadings, ADS_Consumables
            local ecu, hasPump = ADS_VehicleProfile.getHasElectronicEngineControl, ADS_Hydraulic.hasWorkHydraulics
            local temp, flow, pressure, demand = sampleTemperature, sampleFlow, samplePressure, sampleDemand
            local gearbox, transTemp, units, state = manual, spec.transmissionTemperature, ADS_Config.HUD.UNIT_SYSTEM, motorState
            local fitted, separate = true, true
            ADS_VehicleProfile.getHasElectronicEngineControl = function() return fitted end
            ADS_Hydraulic.hasWorkHydraulics = function() return true end
            ADS_Consumables = {getHydraulicOilKey = function(v)
                assert(v == vehicle)
                return separate and "hydraulicOil" or "transmissionHydraulicOil"
            end}
            spec.adsVehicleCapabilities = {usesLoaderDashboard = true, resolvedVehicleType = "wheelLoader"}
            spec.hydraulicReadings, spec.transmissionTemperature, ADS_Config.HUD.UNIT_SYSTEM = {}, 52, 1
            sampleFlow, samplePressure, sampleDemand = 80, 140, 78
            local pump = hud.hydraulicIndicators
            local gauge, delivery = pump.hydraulicPressure, pump.hydraulicFlow
            local fullGlow
            local function checkRows(load, split, mechanical, count)
                fitted, separate, manual = load, split, mechanical
                sampleTemperature = split and 64 or 52
                hud.hydraulicSmoothing = nil
                draw()
                local band = hud.activeRoadGauges
                assert(band.kind == "loader" and #band.order == count and #texts == count and #dotDraws == 0)
                assert((band.slotOf.engine ~= nil) == load and (band.slotOf.transmission ~= nil) == (split and not mechanical))
                assert(texts[count-2].text == (split and "64" or "52") and captions[count-2].text == "celsius")
                assert(not texts[band.slotOf.battery].text:find("V") and captions[band.slotOf.battery].text == "volts")
                assert(texts[count-1].text == "140" and captions[count-1].text == "bar")
                assert(texts[count].text == "80" and captions[count].text == "L/min" and not flowUnit)
                assert(wasRendered(gauge.icon) and wasRendered(delivery.icon) == not hasRing)
                assert(wasRendered(delivery.ring) == hasRing and wasRendered(gauge.ring) == modern)
                if modern then
                    assert(gauge.ring.width == delivery.ring.width and gauge.ring.height == delivery.ring.height)
                    assert(gauge.ringFill.width == delivery.ringFill.width and gauge.ringFill.height == delivery.ringFill.height)
                    local bounds = arc.iconBounds.hydraulicPressure
                    local iconWidth = gauge.icon.width * bounds[3] / 72
                    local iconX = gauge.icon.x + gauge.icon.width * (bounds[1] + bounds[3] / 2) / 72
                    assert(iconWidth < hud:scalePixelToScreenWidth(gauge.ringInnerRadius * 2))
                    assert(math.abs(iconX - gauge.ring.x - gauge.ring.width / 2) < 1e-8)
                    local glow = band.segments[count - 1].glow
                    assert(glow.uvs.texW == (count == 8 and 128 or 512))
                    assert(glow.uvs[1] == (count == 8 and 0 or (count - 1) * 72))
                    if count == 8 then
                        assert(not fullGlow or fullGlow == glow, "switching layouts reuses the full mask")
                        fullGlow = glow
                    end
                end
                if hasRing then
                    assert(not texts[count].matrix and demandTexts[1].text == "78" and wasRendered(pump.hydraulicFlow.ringFill))
                    assert(band.slotOf.hydraulicPressure == count - 1 and band.slotOf.hydraulicFlow == count)
                else
                    assert(texts[count].matrix and #demandTexts == 0)
                end
                for i = 1, count do assert(wasRendered(band.segments[i].segment)) end
                if count < 8 then assert(not wasRendered(band.segments[8].segment)) end
            end
            checkRows(true, true, false, 8)
            checkRows(false, true, false, 7)
            checkRows(true, false, false, 7)
            checkRows(false, false, false, 6)
            spec.transmissionTemperature = 110
            draw()
            assert(activations.transmission and statusText.text == "GENERAL" and not wasRendered(hud.indicators.transmission.icon))
            for channel = 1, 3 do
                assert(statusText.color[channel] == ADS_VehiclePerformance.COLORS.CRITICAL[channel])
            end
            spec.transmissionTemperature = 52
            checkRows(true, true, true, 7)
            checkRows(false, true, true, 6)
            spec.year, spec.adsVehicleCapabilities.resolvedVehicleType = firstYear + 4, "forwarder"
            checkRows(true, true, false, 8)
            if hasRing then
                local segments = hud.activeRoadGauges.segments
                local function operatingPoint(bar, lpm, requested, color)
                    samplePressure, sampleFlow, sampleDemand = bar, lpm, requested
                    hud.hydraulicSmoothing = nil
                    draw()
                    assert(demandTexts[1].text == tostring(requested))
                    for channel = 1, 3 do
                        assert(pump.hydraulicFlow.ringFill.color[channel] == color[channel])
                        assert(segments[8].segment.color[channel] == idle[channel])
                        local strip = bar >= 210 and arc.sectionCriticalColor or idle
                        assert(segments[7].segment.color[channel] == strip[channel])
                    end
                    if modern then
                        assert(gauge.ringFrame == math.floor(ADS_Hud.DASHBOARD_RING.steps * bar / 210 + 0.5))
                        local tint = bar >= 210 and arc.ringColors.critical or arc.ringColors.normal
                        for channel = 1, 3 do assert(gauge.ringFill.color[channel] == tint[channel]) end
                        assert(wasRendered(segments[7].glow) == (bar >= 210) and not wasRendered(segments[8].glow))
                    end
                end
                operatingPoint(140, 80, 110, arc.flowColors.short)
                assert((modern or not activations.hydraulicPressure) and texts[7].text == "140")
                operatingPoint(210, 80, 78, arc.flowColors.covered)
                assert((modern or activations.hydraulicPressure) and texts[7].text == "210")
                operatingPoint(140, 8.5, 130, arc.flowColors.overMax)
                assert(texts[8].text == "8.5" and (modern or not activations.hydraulicPressure))
                operatingPoint(140, 80, 78, arc.flowColors.covered)
                if modern then
                    -- An early server warning must not rescale the nominal pressure dial.
                    highPressure = true
                    draw()
                    assert(gauge.ringFrame == 32 and gauge.ringFill.color[2] == arc.ringColors.warning[2])
                    assert(delivery.ringFill.color[2] == arc.flowColors.covered[2])
                    highPressure = false
                end
            end
            highFlow = true
            draw()
            local white = modern and {1, 1, 1} or hasRing and arc.digitalWhite or arc.matrixWhite
            for channel = 1, 3 do
                assert(texts[8].color[channel] == ADS_Hud.COLOR_HINT_WARNING[channel] and texts[7].color[channel] == white[channel])
            end
            highFlow, ADS_Config.HUD.UNIT_SYSTEM = false, 2
            draw()
            assert(texts[7].text == "2031" and captions[7].text == "psi" and texts[8].text == "21" and captions[8].text == "GPM")
            if hasRing then assert(demandTexts[1].text == "21") end
            if modern then assert(gauge.ringFrame == 32) end
            ADS_Config.HUD.UNIT_SYSTEM, motorState = 1, 1
            draw()
            local face = hasRing and delivery.ring or delivery.icon
            assert(texts[7].text == "0.0" and texts[8].text == "0.0" and wasRendered(face))
            if hasRing then assert(demandTexts[1].text == "0.0" and not wasRendered(delivery.ringFill)) end
            if modern then assert(wasRendered(gauge.ring) and not wasRendered(gauge.ringFill)) end
            motorState, spec.hydraulicReadings = 4, nil
            draw()
            assert(texts[7].text == "-" and texts[8].text == "-" and wasRendered(face) and #demandTexts == 0)
            -- Let the key-on sweep finish before checking the live flow ring.
            g_time = (g_time or 0) + math.ceil(arc.startupSweepDuration) + 1
            spec.hydraulicReadings, sampleFlow, samplePressure, sampleDemand = {}, 0, 0, 0
            draw()
            assert(texts[7].text == "0.0" and texts[8].text == "0.0", "running loader with a measured zero")
            if hasRing then assert(demandTexts[1].text == "0.0") end
            samplePressure, hud.hydraulicSmoothing = 25, nil
            draw()
            assert(texts[7].text == "25" and texts[8].text == "0.0")
            if modern then
                assert(gauge.ringFrame == 6 and not wasRendered(delivery.ringFill))
                spec.year = 2020
                draw()
                assert(#texts == 8 and not wasRendered(gauge.ring) and wasRendered(delivery.ring))
                assert(wasRendered(gauge.icon) and not flowUnit)
                spec.year = 2021
                draw()
                assert(wasRendered(gauge.ring) and wasRendered(delivery.ring))
            end
            spec.adsVehicleCapabilities.hydraulicsEnabled = false
            draw()
            assert(#texts == 5 and not wasRendered(face) and not wasRendered(gauge.icon) and not wasRendered(gauge.ring))
            spec.adsVehicleCapabilities, spec.hydraulicReadings, ADS_Consumables = caps, sample, previousOil
            ADS_VehicleProfile.getHasElectronicEngineControl, ADS_Hydraulic.hasWorkHydraulics = ecu, hasPump
            sampleTemperature, sampleFlow, samplePressure, sampleDemand = temp, flow, pressure, demand
            manual, spec.transmissionTemperature, ADS_Config.HUD.UNIT_SYSTEM, motorState = gearbox, transTemp, units, state
            spec.year = 2011
            draw()
            assert(#texts == 7 and not wasRendered(pump.hydraulicFlow.icon))
        end
        checkLoaderPanel(2011)
        checkLoaderPanel(2016)
        checkLoaderPanel(2021)
        local function checkMatrixHarvest()
            local caps, activity, faults = spec.adsVehicleCapabilities, spec.harvestState, spec.activeBreakdowns
            local pressure, temp, oldManual = samplePressure, spec.transmissionTemperature, manual
            local profile = {processing = "threshingSeparation", unloading = "auger"}
            local state = {throughputTph = 30.2, areaHaH = 5.4, lossStage = 0, workSpeedStage = 0}
            local colors = ADS_VehiclePerformance.COLORS
            spec.adsVehicleCapabilities, spec.harvestState, spec.activeBreakdowns = {harvestProfile = profile}, state, {}
            spec.transmissionTemperature, samplePressure = 76, 140
            for _, processor in ipairs({"threshingSeparation", "forageChopping", "rootCropCleaning",
                    "vegetableHarvesting", "sugarcaneChopping", "vineShaking", "cottonPicking"}) do
                profile.processing = processor
                for _, mech in ipairs({true, false}) do
                    manual = mech
                    draw()
                    assert(#texts == 7 and texts[4].text == "30.2" and captions[4].text == "t/h")
                    assert(texts[7].text == "5.4" and captions[7].text == "ha/h")
                    assert(wasRendered(hud.harvestIcons.area) and wasRendered(hud.harvestIcons.crop))
                    assert(not wasRendered(hud.indicators.transmission.icon)
                        and not wasRendered(hud.hydraulicIndicators.hydraulicPressure.icon))
                end
            end
            profile.processing, manual = "threshingSeparation", false
            state.areaHaH, state.lossStage = 2.7, 1
            draw()
            assert(texts[4].color == colors.WARNING and texts[7].color == ADS_Hud.DASHBOARD_ARC.matrixWhite)
            assert(wasRendered(hud.matrixSymbols.crop) and hud.matrixSymbols.crop.color[2] == colors.WARNING[2])
            state.lossStage, state.workSpeedStage = 0, 2
            draw()
            assert(texts[7].color == colors.CRITICAL and texts[4].color == ADS_Hud.DASHBOARD_ARC.matrixWhite)
            assert(wasRendered(hud.matrixSymbols.area) and hud.matrixSymbols.area.color[2] == colors.CRITICAL[2])
            state.unloadingLps, state.unloadingStage = 84, 1
            draw()
            assert(wasRendered(hud.harvestIcons.unload) and not wasRendered(hud.harvestIcons.area))
            assert(texts[7].text == "84.0" and texts[7].color == colors.WARNING and captions[7].text == "L/s")
            assert(texts[4].text == "30.2" and captions[4].text == "t/h")
            ADS_Config.HUD.UNIT_SYSTEM = 2
            draw()
            assert(captions[7].text == "gal/s" and texts[7].text == "22.2")
            state.unloadingLps, state.workSpeedStage = nil, 0
            draw()
            assert(captions[7].text == "ac/h" and texts[7].text == "6.7")
            ADS_Config.HUD.UNIT_SYSTEM = 1
            state.areaHaH = nil
            draw()
            assert(texts[7].text == "-" and captions[7].text == "ha/h")
            state.unloadingCycle = true
            draw()
            assert(#texts == 6 and wasRendered(hud.harvestIcons.unload) and not wasRendered(hud.harvestIcons.area))
            state.unloadingCycle = false
            spec.transmissionTemperature = 110
            draw()
            assert(statusText.text == "GENERAL" and statusText.color == colors.CRITICAL)
            spec.transmissionTemperature, samplePressure = 76, 190
            draw()
            assert(statusText.text == "GENERAL" and statusText.color == colors.WARNING)
            samplePressure = 140
            spec.activeBreakdowns.UNLOADING_AUGER_MALFUNCTION = {breakdownProgress = 1}
            state.unloadingLps, state.unloadingStage = 0, 2
            draw()
            assert(statusText.text == "GENERAL" and statusText.color == colors.CRITICAL)
            assert(texts[7].text == "0.0" and texts[7].color == colors.CRITICAL)
            local formatNumber, decimalSeparator = g_i18n.formatNumber, g_i18n.decimalSeparator
            g_i18n.formatNumber = function(_, value) return tostring(value) end
            g_i18n.decimalSeparator = ","
            state.throughputTph = 0
            draw()
            assert(texts[4].text == "0,0" and texts[7].text == "0,0",
                "matrix harvest readings keep their localized tenth when the game drops it")
            state.unloadingLps, state.areaHaH = nil, 0
            draw()
            assert(texts[7].text == "0,0" and captions[7].text == "ha/h")
            g_i18n.formatNumber, g_i18n.decimalSeparator = formatNumber, decimalSeparator
            spec.instrumentsOff = true
            draw()
            assert(#texts == 0 and not wasRendered(hud.harvestIcons.unload))
            spec.instrumentsOff = false
            spec.adsVehicleCapabilities, spec.harvestState, spec.activeBreakdowns = caps, activity, faults
            samplePressure, spec.transmissionTemperature, manual = pressure, temp, oldManual
            draw()
            g_time = (g_time or 0) + math.ceil(ADS_Hud.DASHBOARD_ARC.startupSweepDuration) + 1
            draw()
            assert(not wasRendered(hud.harvestIcons.crop) and captions[7].text == "bars")
        end
        checkMatrixHarvest()
        for i, cell in ipairs(cluster.segments) do
            assert(wasRendered(cell.segment) and not wasRendered(hud.dashboardSegments[i].segment))
        end
        local beforeScale, beforeTemp = scale, spec.engineTemperature
        local coolant = cluster.segments[2].segment
        assert(coolant.name:find(ADS_Config.HUD.ROTATE_DASHBOARD_ARCS and "dashboardArcVariants.dds" or "matrixCluster.dds", 1, true))
        assert(coolant.uvs[1] == (ADS_Config.HUD.ROTATE_DASHBOARD_ARCS and 0 or 256))
        for _, factor in ipairs({0.75, 1, 1.5}) do
            scale = factor
            hud:storeScaledValues()
            spec.engineTemperature = 87
            draw()
            assert(coolant.color[2] == ADS_Hud.DASHBOARD_ARC.matrixGreen[2])
            assert(math.abs(coolant.height * 1080 / scale - 220 / 7) < 0.00001)
            assert(hud.hydraulicIndicators.hydraulicPressure.textWidth > 0)
            spec.engineTemperature = 103
            draw()
            assert(coolant.color[2] == ADS_VehiclePerformance.COLORS.WARNING[2])
            spec.engineTemperature = 114
            draw()
            assert(coolant.color[2] == ADS_VehiclePerformance.COLORS.CRITICAL[2])
        end
        scale, spec.engineTemperature = beforeScale, beforeTemp
        hud:storeScaledValues()
        ADS_Config.HUD.UNIT_SYSTEM, fahrenheit = 2, true
        draw()
        for _, reading in ipairs(texts) do assert(reading.size == hud.indicatorValueTextSize) end
        assert(captions[3].text == "psi" and captions[7].text == "psi"
            and captions[2].text == "fahrenheit" and not texts[2].text:find("°") and texts[2].matrix)
        ADS_Config.HUD.UNIT_SYSTEM, fahrenheit = 1, false
        spec.year = 2015
        motorState = 1
        draw()
        assert(#texts == 7 and texts[3].text == "0.0" and texts[7].text == "0.0"
            and not wasRendered(hud.hydraulicIndicators.hydraulicPressure.ring))
        motorState, spec.year = 4, 2016
        draw()
        assert(hud.dashboardStartupProgress == 0, "a quick start can skip the ignition frame")
        g_time = (g_time or 0) + math.ceil(ADS_Hud.DASHBOARD_ARC.startupSweepDuration) + 1
        draw()
        assert(not hud.matrixDisplay and #texts == 7 and not texts[1].matrix and not wasRendered(cluster.status))
        local digital = hud.digitalCluster
        checkStatusLamp(digital, false)
        local rotated = ADS_Config.HUD.ROTATE_DASHBOARD_ARCS
        local strip = digital.segments[2].segment
        assert(strip.name:find(rotated and "speedMeterExtensionSegmented.dds" or "digitalCluster.dds", 1, true))
        local idle = ADS_Hud.DASHBOARD_ARC.matrixGreen
        for _, year in ipairs({2016, 2020}) do
            spec.year = year
            draw()
            hud:drawSpeedMeterExtension(meter)
            hud:drawSpeedMeterDepth(meter)
            assert(hud.centeredReadings and hud.centeredValueSize == hud:scalePixelToScreenHeight(13))
            for i = 2, 6 do
                assert(texts[i].size == hud.centeredValueSize and texts[i].x == captions[i].x,
                    "ordinary TFT readings share their caption centre")
            end
            assert(flowUnit.text == "L/min" and flowUnit.size <= hud:scalePixelToScreenHeight(7.5))
            assert(hud.framedCluster == digital and wasRendered(digital.panel) and wasRendered(digital.status))
            assert(not wasRendered(hud.speedMeterExtensionPanel) and digital.panel.a == hud.speedMeterExtensionPanel.a)
            assert(digital.panel.uvs[1] == 0 and digital.panel.uvs[3] == 256, "TFT background uses the left atlas half")
            assert(not statusText.matrix and wasRendered(hud.speedMeterDepth) and #digital.segments == 7)
            assert(statusText.x >= digital.status.x + hud:scalePixelToScreenWidth(33) - 1e-8)
            assert(statusText.x + getTextWidth(statusText.size, statusText.text)
                <= digital.status.x + digital.status.width - hud:scalePixelToScreenWidth(5) + 1e-8)
            assert(math.abs(statusText.y - digital.border.y - digital.border.height * 0.5
                - hud:scalePixelToScreenHeight(1)) < 1e-8, "TFT capitals align with the warning icon")
            for channel = 1, 4 do
                assert(strip.color[channel] == idle[channel], "healthy TFT strip stays green with either arc style")
            end
            assert(not wasRendered(hud.hydraulicIndicators.hydraulicPressure.ring)
                and wasRendered(hud.hydraulicIndicators.hydraulicFlow.ring))
            for i, cell in ipairs(digital.segments) do
                assert(wasRendered(cell.segment) and not wasRendered(hud.dashboardSegments[i].segment))
                assert(math.abs(cell.segment.height * 1080 / scale - 220 / 7) < 0.00001)
            end
        end
        local oldTemperature = sampleTemperature
        sampleTemperature = 110
        draw()
        assert(texts[6].text == "110" and captions[6].text == "celsius" and texts[6].size == hud.centeredValueSize)
        assert(getTextWidth(texts[6].size, texts[6].text) <= getIndicator("hydraulicTemperature").centered.textWidth + 1e-8)
        assert(texts[5].size == hud.centeredValueSize and captions[5].text == "volts")
        sampleTemperature = oldTemperature
        samplePressure = 189
        draw()
        assert(activations.hydraulicPressure, "TFT requests the hydraulic alarm at high pressure")
        samplePressure = 140
        draw()
        assert(not activations.hydraulicPressure, "TFT resets the hydraulic alarm after pressure recovers")
        ADS_Config.HUD.UNIT_SYSTEM, fahrenheit = 2, true
        draw()
        local previousPressure, previousSmoothing = samplePressure, hud.hydraulicSmoothing
        local stableSize = texts[7].size
        for _, psi in ipairs({0, 999, 1000, 2901}) do
            samplePressure, hud.hydraulicSmoothing = psi / ADS_Units.convert(1, "bar"), nil
            draw()
            assert(captions[7].text == (psi == 0 and "0.0" or psi) .. " psi" and flowUnit.text == "GPM" and maximums == 0)
            assert(texts[7].size == stableSize, "pressure captions do not resize the flow reading")
            assert(texts[3].size == hud.centeredValueSize, "changing units preserves short readings")
        end
        samplePressure, hud.hydraulicSmoothing = previousPressure, previousSmoothing
        ADS_Config.HUD.UNIT_SYSTEM, fahrenheit = 1, false
        local function checkDigitalHarvest(modern)
            local config, colors, arc = ADS_Config.HUD, ADS_VehiclePerformance.COLORS, ADS_Hud.DASHBOARD_ARC
            local caps, activity = spec.adsVehicleCapabilities, spec.harvestState
            local year, preset, gearbox = spec.year, config.DASHBOARD, manual
            local switch, oldDemand = vehicle.getIsTurnedOn, sampleDemand
            local temperature = spec.transmissionTemperature
            local engaged = true
            local profile = {}
            local state = {throughputTph = 30.2, harvestEfficiency = 1, areaHaH = 5.4, lossStage = 0, workSpeedStage = 0}
            local flow = hud.hydraulicIndicators.hydraulicFlow
            local transmission = hud.indicators.transmission
            local boundaries = modern and {2021, 2026} or {2016, 2020}
            spec.adsVehicleCapabilities, spec.harvestState = {harvestProfile = profile}, state
            vehicle.getIsTurnedOn = function() return engaged end
            draw()
            g_time = (g_time or 0) + math.ceil(arc.startupSweepDuration) + 1
            for _, item in ipairs({
                    {"grain", "threshingSeparation", "auger"},
                    {"rice", "threshingSeparation", "auger"},
                    {"forage", "forageChopping", "blower"},
                    {"rootCrop", "rootCropCleaning", "conveyor"},
                    {"vegetable", "vegetableHarvesting", "conveyor"},
                    {"sugarcane", "sugarcaneChopping", "conveyor"},
                    {"vine", "vineShaking", "unknown"},
                    {"cotton", "cottonPicking", "module"}}) do
                profile.id, profile.processing, profile.unloading = unpack(item)
                for _, boundary in ipairs(boundaries) do
                    spec.year = boundary
                    for _, mech in ipairs({true, false}) do
                        manual = mech
                        draw()
                        assert(#texts == 7 and texts[4].text == "30.2" and captions[4].text == "t/h", profile.id)
                        assert(texts[7].text == "5.4" and captions[7].text == "ha/h", profile.id)
                        assert(wasRendered(hud.harvestIcons.crop) and wasRendered(hud.harvestIcons.area))
                        assert(wasRendered(hud.workRing.ring) and wasRendered(hud.workRing.ringFill)
                            and hud.workRing.ringFrame == ADS_Hud.DASHBOARD_RING.steps)
                        assert(not wasRendered(transmission.icon) and not wasRendered(flow.ring))
                        assert(harvestLossText == nil, "healthy throughput has no loss suffix")
                        if modern then
                            assert(not hud.framedCluster and wasRendered(hud.modernStatus.border))
                            assert(wasRendered(hud.dashboardSegments[4].segment) and wasRendered(hud.dashboardSegments[7].segment))
                        end
                    end
                end
            end

            local ring = hud.workRing
            for _, stage in ipairs({
                    {0, 0.951, arc.ringColors.normal}, {1, 0.95, colors.WARNING, "-5%"},
                    {1, 0.867, colors.WARNING, "-13%"}, {2, 0.70, colors.CRITICAL, "-30%"},
                    {0, 1, arc.ringColors.normal}}) do
                state.lossStage, state.harvestEfficiency = stage[1], stage[2]
                draw()
                assert(ring.ringFrame == math.floor(stage[2] * ADS_Hud.DASHBOARD_RING.steps + 0.5))
                for channel = 1, 3 do
                    assert(ring.ringFill.color[channel] == stage[3][channel], "loss stage sets the crop fill color")
                end
                local suffix = modern and stage[4] or nil
                if suffix then
                    assert(harvestLossText and harvestLossText.text == suffix
                        and harvestLossText.size < texts[4].size, "modern throughput shows the rounded loss as small text")
                else
                    assert(harvestLossText == nil, "the loss suffix clears after recovery and stays absent on TFT")
                end
            end
            state.workSpeedStage = 2
            draw()
            assert(texts[7].color[2] == colors.CRITICAL[2] and not wasRendered(flow.ring),
                "work speed warning colors the area reading without a second ring")
            state.workSpeedStage = 0
            state.throughputTph, state.areaHaH, state.harvestEfficiency, state.lossStage = 0, 0, 0.867, 1
            state.isProcessing = false
            local formatNumber, decimalSeparator = g_i18n.formatNumber, g_i18n.decimalSeparator
            g_i18n.formatNumber = function(_, value) return tostring(value) end
            g_i18n.decimalSeparator = ","
            draw()
            assert(texts[4].text == "0,0" and texts[7].text == "0,0" and captions[7].text == "ha/h",
                "an engaged header keeps the area rate on a headland with no crop intake")
            assert(wasRendered(ring.ring) and not wasRendered(ring.ringFill), "empty throughput leaves the ring empty")
            assert(harvestLossText == nil, "zero throughput suppresses an otherwise active loss suffix")
            state.harvestEfficiency, state.lossStage = 1, 0
            g_i18n.formatNumber, g_i18n.decimalSeparator = formatNumber, decimalSeparator

            sampleDemand, engaged = 30, false
            draw()
            checkPairedRings(ring, flow)
            assert(texts[4].text == "0.0" and captions[4].text == "t/h" and wasRendered(ring.ring))
            assert(captions[7].text == "140 bar" and flowUnit.text == "L/min" and demandTexts[1].text == "30")
            assert(wasRendered(flow.ring) and wasRendered(flow.ringFill) and flow.demandTick.ratio == 0.25)
            assert(not wasRendered(hud.harvestIcons.area) and not wasRendered(hud.harvestIcons.unload))
            local oldFlow, oldSmoothing = sampleFlow, hud.hydraulicSmoothing
            sampleFlow, hud.hydraulicSmoothing = 0, nil
            draw()
            assert(texts[7].text == "0.0" and flowUnit.text == "L/min")
            sampleFlow, hud.hydraulicSmoothing = oldFlow, oldSmoothing
            if modern then
                config.UNIT_SYSTEM = 2
                draw()
                assert(captions[7].text == "2031 psi" and flowUnit.text == "GPM")
                engaged, state.areaHaH = true, 5.4
                draw()
                assert(texts[7].text == "13.3" and captions[7].text == "ac/h" and flowUnit == nil)
                config.UNIT_SYSTEM = 1
            end
            local oldPressure = samplePressure
            samplePressure, engaged, state.areaHaH = 190, true, nil
            draw()
            assert(statusText.text == "GENERAL" and statusText.color[2] == colors.WARNING[2],
                "a hidden hydraulic pressure alarm remains visible during harvesting")
            assert(texts[7].text == "-" and captions[7].text == "ha/h" and not wasRendered(flow.ring))
            if modern then
                spec.transmissionTemperature = 110
                draw()
                assert(statusText.text == "GENERAL" and statusText.color[2] == colors.CRITICAL[2]
                    and captions[4].text == "t/h", "hidden transmission heat takes priority over high pressure")
                spec.transmissionTemperature, samplePressure = temperature, oldPressure
                draw()
                assert(statusText.text == "GENERAL" and statusText.color[2] == ADS_Hud.DASHBOARD_STATUS.inactiveColor[2],
                    "hidden gauge alarms clear after both readings recover")
            end
            samplePressure, engaged, state.unloadingLps, state.unloadingStage = oldPressure, false, 0, 2
            draw()
            assert(texts[7].text == "0.0" and captions[7].text == "L/s" and texts[7].color[2] == colors.CRITICAL[2],
                "a blocked outlet with the drive off still reports a measured zero")
            engaged, state.unloadingLps, state.unloadingStage = true, 84, 1
            draw()
            assert(texts[7].text == "84.0" and captions[7].text == "L/s")
            assert(texts[7].color[2] == colors.WARNING[2])
            assert(wasRendered(hud.harvestIcons.unload) and not wasRendered(hud.harvestIcons.area))
            assert(not wasRendered(flow.ring) and #demandTexts == 0 and flowUnit == nil)
            engaged, state.unloadingCycle = false, true
            draw()
            assert(#texts == 6 and #captions == 6 and wasRendered(hud.harvestIcons.unload)
                and not wasRendered(flow.ring) and #demandTexts == 0, "discrete unloading takes priority over continuous flow")

            engaged, state.unloadingCycle, state.unloadingLps = true, false, 1267
            state.throughputTph, state.harvestEfficiency, state.lossStage = 6553.4, 0.867, 1
            config.UNIT_SYSTEM = 2
            draw()
            assert(captions[7].text == "gal/s" and texts[7].text == "335")
            assert(texts[3].size == hud.indicatorValueTextSize, "harvest values do not shrink other rows")
            for _, slot in ipairs({{4, transmission}, {7, flow}}) do
                local reading, indicator = texts[slot[1]], slot[2]
                assert(getTextWidth(reading.size, reading.text) <= indicator.textWidth, "large harvest readings fit their cell")
            end
            if modern then
                local reading, loss, unit = texts[4], harvestLossText, captions[4]
                assert(reading.text == "6553" and loss.text == "-13%" and unit.text == "t/h")
                local lossWidth = getTextWidth(loss.size, loss.text)
                local lossRight = loss.alignment == RenderText.ALIGN_RIGHT and loss.x or loss.x + lossWidth
                local unitLeft = unit.x - getTextWidth(unit.size, unit.text)
                local ringBounds = ADS_Hud.DASHBOARD_RING.bounds
                local ringRight = ring.ring.x + (ringBounds[1] + ringBounds[3])
                    * ring.ring.width / ADS_Hud.DASHBOARD_RING.tileSize
                assert(lossRight - lossWidth > ringRight and lossRight < unitLeft,
                    "the loss fits between the crop ring and throughput unit with a gap")
                assert(loss.y == unit.y and loss.y + loss.size < reading.y - reading.size * 0.5,
                    "the loss and unit share a line below the throughput digits")
                state.lossStage = 0
                draw()
                assert(harvestLossText == nil and texts[4].size == reading.size and texts[4].y == reading.y,
                    "the loss label does not shrink or move the throughput digits")
                state.lossStage = 1
            end
            config.UNIT_SYSTEM = 1
            state.unloadingLps = nil
            spec.instrumentsOff = true
            draw()
            assert(#texts == 0 and harvestLossText == nil
                and not wasRendered(hud.harvestIcons.crop) and not wasRendered(ring.ring))
            spec.instrumentsOff = false

            if modern then
                spec.year, config.DASHBOARD = 2021, ADS_Config.DASHBOARD_INDEX.framed
                draw()
                assert(hud.framedDigital and captions[4].text == "t/h" and captions[7].text == "ha/h"
                    and harvestLossText == nil, "manual TFT selection uses TFT readings on a newer machine")
                config.DASHBOARD = preset
                draw()
                assert(harvestLossText and harvestLossText.text == "-13%", "the modern panel restores the loss suffix")
            end

            spec.adsVehicleCapabilities, spec.harvestState = caps, activity
            spec.year, manual = modern and 2021 or year, gearbox
            vehicle.getIsTurnedOn, sampleDemand = switch, oldDemand
            draw()
            assert(captions[4].text == "celsius" and captions[7].text == "140 bar" and harvestLossText == nil
                and wasRendered(flow.ring) and not wasRendered(ring.ring), "a tractor retains both regular gauges")
            spec.year = year
        end
        checkDigitalHarvest(false)
        checkDigitalHarvest(true)
        spec.year = 2021
        draw()
        hud:drawSpeedMeterExtension(meter)
        hud:drawSpeedMeterDepth(meter)
        assert(not hud.framedCluster and wasRendered(hud.speedMeterExtensionPanel) and wasRendered(hud.speedMeterDepth))
        assert(not wasRendered(digital.panel), "modern panel drops the TFT surround")
        assert(wasRendered(hud.modernStatus.border) and not wasRendered(digital.status))
        assert(wasRendered(hud.dashboardSegments[7].segment) and wasRendered(hud.hydraulicIndicators.hydraulicFlow.ring))
    end
    spec.year = 1994
    draw()
    hud:drawSpeedMeterExtension(meter)
    assert(wasRendered(hud.earlyDigitalPanel) and not wasRendered(lcd.frame), "disabled interval hides the LCD hour meter")
    electric = true
    draw()
    hud:drawSpeedMeterExtension(meter)
    assert(wasRendered(hud.speedMeterExtensionPanel) and #texts > 0, "electric vehicles retain the modern panel")
    electric = false
    spec.year, spec.isYearKnown = 1960, false
    draw()
    assert(#texts == 7, "unknown year must keep digital readings")
end
-- Switch panels on the same machine, including the first and last
-- generations, without changing its real production year or its sensors.
do
    local function checkWindowClearance(year)
        local face = ADS_Hud.SPEEDMETER_EXTENSION
        local cx, cy = meter.speedBg:getPosition()
        cx, cy = cx + meter.speedGaugeCenterOffsetX, cy + meter.speedGaugeCenterOffsetY
        for _, gauge in ipairs(hud.analogGauges) do
            local window = year == 1985 and gauge.bar or gauge.lcdBar
            local left = (cx - window.x) / hud:scalePixelToScreenWidth(1)
            local right = left - window.width / hud:scalePixelToScreenWidth(1)
            local bottom = (window.y - cy) / hud:scalePixelToScreenHeight(1)
            local top = bottom + window.height / hud:scalePixelToScreenHeight(1)
            -- Leave room for the moulded lip at both curved edges.
            assert(left^2 + math.max(bottom^2, top^2) <= (face.outerRadius - 4)^2, "outer rim " .. year)
            assert(right^2 + math.max(0, bottom, -top)^2 >= (face.gaugeRadius + 4)^2, "inner rim " .. year)
        end
    end
    spec.year, spec.isYearKnown = 1955, true
    for index, year in ipairs({1959, 1960, 1971, 1980, 1985, 1990, 1995, 2000, 2006, 2011, 2016, 2021}) do
        ADS_Config.HUD.DASHBOARD = index + 1
        hud:storeScaledValues()
        draw()
        separatorDraws = {}
        hud:drawSpeedMeterExtension(meter)
        hud:drawSpeedMeterDepth(meter)
        assert(wasRendered(hud.speedMeterDepth))
        assert(wasRendered(hud.speedMeterExtensionPanel) == (year >= 2021))
        assert(wasRendered(hud.digitalCluster.panel) == (year == 2016))
        assert(wasRendered(hud.digitalPanel) == (year >= 2000 and year <= 2015))
        assert(wasRendered(hud.earlyDigitalPanel) == (year >= 1985 and year < 2000))
        if year >= 1985 and year < 2000 then
            local plate = hud.earlyDigitalPanel
            assert(plate.uvs[1] == (index - 5) * 320 and plate.uvs[2] == 0)
            assert(plate.a == hud.speedMeterExtensionPanel.a)
            checkWindowClearance(year)
            manual = true
            draw()
            checkWindowClearance(year)
            hud:drawSpeedMeterExtension(meter)
            assert(plate.uvs[2] == 512, "relief without transmission window")
            manual = false
        end
        assert(wasRendered(hud.analogPanel) == (year < 1985))
        if year < 1985 then
            assert(hud.analogPanel.uvs[1] == (index - 1) * 384, "matching analog relief for " .. year)
            assert(hud.analogPanel.a == hud.speedMeterExtensionPanel.a, "same base opacity")
        end
        assert(#separatorDraws == (year >= 2021 and 8 or 0), "separator count for " .. year)
        assert(spec.year == 1955 and spec.isYearKnown and ADS_Config.getDashboardYear(spec) == year)
        if year < 1985 then
            assert(wasRendered(hud.analogGauges[1].face) and #hud.analogGauges == (year == 1980 and 4 or 3))
            assert(wasRendered(hud.analogLamps.battery) == (year >= 1971))
        elseif year < 2011 then
            assert(hud.segmentDisplay and hud.lcdDisplay == (year >= 1990) and hud.numericDisplay == (year >= 1995))
            assert(hud.inverseDisplay == (year >= 2000) and hud.colorDisplay == (year >= 2006))
        else
            assert(hud.matrixDisplay == (year == 2011) and hud.framedDigital == (year == 2016))
            if year == 2021 then assert(#texts == 7, "modern override unlocks all supported readings") end
        end
    end
    spec.dashboardIndex = ADS_Config.DASHBOARD_INDEX.ivory
    draw()
    assert(wasRendered(hud.analogGauges[1].face) and hud.analogGauges[1].face.uvs[2] == 0,
        "an individual model can replace the modern HUD with ivory gauges")
    spec.dashboardIndex = nil
    draw()
    assert(#texts == 7, "model reset restores the modern HUD")
    spec.year, spec.isYearKnown, electric = 1960, false, true
    ADS_Config.HUD.DASHBOARD = 6
    hud:storeScaledValues()
    draw()
    assert(hud.segmentDisplay and hud.analogGauges[2].frame == 0, "EV leaves oil gauge idle")
    ADS_Config.HUD.DASHBOARD, electric = 1, false
    hud:storeScaledValues()
    draw()
    assert(#texts == 7, "automatic restores the unknown-year fallback")
end
-- Check the existing year-dependent digital layout with analog gauges disabled.
local analogCutoff = ADS_Config.HUD.CLASSIC_LAST_YEAR
ADS_Config.HUD.CLASSIC_LAST_YEAR = 0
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
                assert(#dotDraws == (cutoff and 0 or expected), "wrong dot count at motor state " .. state)
                table.sort(dotDraws, function(a, b) return a.y > b.y end)
                if not cutoff then reference = reference or dotDraws end
                for i, dot in ipairs(dotDraws) do
                    assert(dot.x == reference[i].x and dot.y == reference[i].y, "empty gauge changed position")
                end
            end
        end
    end
    spec.year, spec.isYearKnown = 1955, true
    checkSlots(2)
    ADS_Config.HUD.CLASSIC_LAST_YEAR = analogCutoff
    spec.year, spec.isYearKnown = 2020, nil
    ADS_VehicleProfile.getHasElectronicEngineControl = function() return false end
    checkSlots(1)
    manual = true
    checkSlots(2)
    spec.hydraulicReadings = nil
    checkSlots(4)
    manual, spec.hydraulicReadings = false, {}
    ADS_VehicleProfile.getHasElectronicEngineControl = nil
    spec.instrumentsOff, electric = false, true
    draw()
    checkSlots(#dotDraws)
    electric = false
    checkSlots(0)
    sampleTemperature = nil
    checkSlots(1)
    sampleTemperature, sampleFlow = 40, nil
    checkSlots(0)
    sampleFlow, samplePressure = 60, nil
    checkSlots(0)
    sampleFlow = nil
    checkSlots(1)
    sampleFlow, samplePressure, spec.instrumentsOff, motorState = 60, 140, false, 1
    draw()
    motorState = 4
    draw()
    g_time = (g_time or 0) + math.ceil(ADS_Hud.DASHBOARD_ARC.startupSweepDuration) + 1
    draw()
end
local C = ADS_VehiclePerformance.COLORS
do
    local oldYear, oldKnown, oldLube = spec.year, spec.isYearKnown, spec.engineLubricationLevel
    local oldBar, oldSampled = spec.engineOilPressureBar, spec.engineOilPressureSampled
    spec.isYearKnown, spec.engineOilPressureSampled, spec.engineLubricationLevel = true, true, 0
    spec.engineOilPressureBar = 2.8
    for _, year in ipairs({2011, 2016, 2021}) do
        spec.year, spec.engineOilPressureFactor = year, 1
        draw()
        assert(not activations.oil and texts[3].text == "2.8" and captions[3].text == "bar",
            "measured pressure and low lubrication are independent on " .. year)
        local normalPressureGreen = texts[3].color[2]
        spec.engineOilPressureSampled = false
        motorState = 1; draw()
        motorState = 2; draw()
        g_time = g_time + math.ceil(ADS_Hud.DASHBOARD_ARC.startupSweepDuration) + 1
        draw()
        assert(texts[3].text == "0.0" and statusText.text == "OIL" and not activations.oil)
        assert(hud.indicators.battery.icon.color[2] == C.CRITICAL[2] and not activations.battery,
            "no charging before start is a silent control lamp")
        motorState = 3; draw()
        assert(texts[3].text == "-" and captions[3].text == "bar" and not activations.oil)
        motorState = 4
        draw()
        assert(statusText.text == "OIL" and not activations.oil, "waiting for oil pressure is silent")
        assert(#dotDraws == 0 and texts[3].text == "-" and captions[3].text == "bar"
            and wasRendered(hud.oilPressureIndicator.icon), "fitted sensor pending on " .. year)
        spec.hydraulicReadings = nil
        ADS_Hydraulic.hasWorkHydraulics = function() return true end
        draw()
        assert(#dotDraws == 0 and texts[6].text == "-" and captions[6].text == "celsius" and texts[7].text == "-",
            "fitted hydraulic gauges wait in place for their first packet")
        ADS_Hydraulic.hasWorkHydraulics, spec.hydraulicReadings = nil, {}
        serverOilPressure(0.9976)
        draw()
        assert(activations.oil and statusText.text == "OIL" and statusText.color[2] == C.CRITICAL[2],
            "server warning precedes the first local pressure sample on " .. year)
        assert(texts[3].text == "-" and wasRendered(hud.oilPressureIndicator.icon),
            "server alarm lights the icon without inventing a pressure reading")
        spec.engineOilPressureSampled = true
        spec.activeIndicators.oil = {color = C.CRITICAL, switchOn = function() return true end,
            switchOff = function() return false end}
        draw()
        assert(statusText.color[2] == C.CRITICAL[2], "pressure takes priority over quantity")
        local originalTime = g_time
        spec.engineOilPressureFactor = 0.5025
        serverOilPressure(0.4975)
        draw()
        g_time = (originalTime or 0) + ADS_Config.HUD.OIL_CRITICAL_BLINK_MS
        draw()
        assert(activations.oil and statusText.color[2] ~= C.CRITICAL[2], "critical flash keeps the sound latched")
        g_time = (originalTime or 0) + 2 * ADS_Config.HUD.OIL_CRITICAL_BLINK_MS
        draw()
        assert(activations.oil and statusText.color[2] == C.CRITICAL[2], "critical lamp continues flashing")
        g_time = originalTime
        serverOilPressure(1)
        spec.engineOilPressureFactor = 0.49
        draw()
        assert(hud.oilFlashStart == nil, "recovery stops flashing despite stale low client pressure")
        assert(statusText.text == "OIL" and statusText.color[2] == C.WARNING[2]
            and texts[3].text == "2.8" and texts[3].color[2] == normalPressureGreen,
            "quantity stays amber independently of the pressure gauge on " .. year)
        electric = true
        draw()
        assert(not activations.oil and statusText.text ~= "OIL" and not wasRendered(hud.oilPressureIndicator.icon),
            "EV has no engine oil warning or pressure gauge")
        electric, spec.activeIndicators.oil = false, nil
        draw()
        assert(not activations.oil and statusText.text ~= "OIL", "refill clears the lamp")
    end
    spec.engineOilPressureFactor = 1
    spec.year, spec.isYearKnown, spec.engineLubricationLevel = oldYear, oldKnown, oldLube
    spec.engineOilPressureBar, spec.engineOilPressureSampled = oldBar, oldSampled
end
do
    local oldYear, oldKnown, oldManual = spec.year, spec.isYearKnown, manual
    local oldCaps, oldHydraulics = spec.adsVehicleCapabilities, spec.hydraulicReadings
    local oldBar, oldAir, oldEngine = spec.engineOilPressureBar, spec.engineAirSupplyLevel, spec.activeIndicators.engine
    local oldIndex, oldEcu = spec.dashboardIndex, ADS_VehicleProfile.getHasElectronicEngineControl
    local woodTrucks = {
        {resolvedVehicleType = "woodTruck", primaryStoreCategory = "woodHarvesting"},
        {resolvedVehicleType = "modLoggingTruck", primaryStoreCategory = "woodHarvesting",
            vehicleTypeHierarchy = {woodTruck = true}}
    }
    spec.engineAirSupplyLevel = 0.1
    spec.isYearKnown, spec.engineOilPressureBar = true, 3.5
    local function hasReading(value)
        for _, reading in ipairs(texts) do
            if reading.text == value then return true end
        end
        return false
    end
    local function checkStackedMatrix()
        local oldScale, temp, imperial, voltage = scale, spec.engineTemperature, fahrenheit, spec.systemVoltageV
        scale, spec.engineTemperature, fahrenheit, spec.systemVoltageV = 1, 112, true, 11.4
        hud:storeScaledValues()
        draw()
        assert(texts[1].text == "234°F" and captions[1].text == "fahrenheit")
        assert(texts[#texts].text == "11.4" and captions[#texts].text == "volts")
        for i, id in ipairs(hud.activeRoadGauges.order) do
            local icon, line = hud.matrixSymbols[id], hud.matrixLines[id]
            local first, last = line[1], line[line.count]
            assert(wasRendered(icon) and math.abs(icon.width * g_screenWidth - 21) < 0.001)
            assert(texts[i].matrix and line.alignment == RenderText.ALIGN_CENTER)
            assert(math.abs(first.height * g_screenHeight - 13) < 0.001)
            assert(math.abs(first.width * g_screenWidth - 9) < 0.001, "keep full-width digits on the matrix panel")
            assert(math.abs((first.x + last.x + last.width) / 2 - captions[i].x) * g_screenWidth <= 0.501)
            assert(math.abs(icon.x + icon.width / 2 - captions[i].x) * g_screenWidth <= 0.501)
            assert(icon.y > first.y + first.height and first.y > captions[i].y)
            local tint = id == "coolant" and C.CRITICAL or id == "battery" and C.WARNING or ADS_Hud.DASHBOARD_ARC.matrixWhite
            for channel = 1, 3 do assert(first.color[channel] == tint[channel]) end
        end
        scale, spec.engineTemperature, fahrenheit, spec.systemVoltageV = oldScale, temp, imperial, voltage
        hud:storeScaledValues()
        draw()
    end
    for _, year in ipairs({2011, 2015, 2016, 2020, 2021}) do
        spec.year, manual, spec.hydraulicReadings = year, false, {}
        local voltage = year < 2016 and "14.1" or "14.1V"
        for _, kind in ipairs({"car", "carFillable"}) do
            spec.adsVehicleCapabilities = {resolvedVehicleType = kind}
            draw()
            assert(#texts == 2 and hasReading("91°C") and hasReading(voltage) and captions[2].text == "volts",
                kind .. " shows coolant and battery only on " .. year)
            if year >= 2016 then
                for i, id in ipairs({"coolant", "battery"}) do
                    local icon, bounds = hud.indicators[id].icon, ADS_Hud.DASHBOARD_ARC.iconBounds[id]
                    local value, unit, caption = texts[i], texts[i].unit, captions[i]
                    local center = icon.x + icon.width * (bounds[1] + bounds[3] / 2) / 72
                    local right = unit.x + getTextWidth(unit.size, unit.text)
                    assert(icon.y > value.y and value.y > caption.y and caption.alignment == RenderText.ALIGN_CENTER)
                    assert(math.abs(center - caption.x) < 1e-8 and math.abs((right + value.x) / 2 - center) < 1e-8)
                    assert(value.size == hud:scalePixelToScreenHeight(15) and unit.size < value.size)
                    assert(math.abs(icon.width * bounds[3] / 72 - hud:scalePixelToScreenWidth(22)) < 1e-8)
                    if year < 2021 then
                        for channel, tint in ipairs(ADS_Hud.DASHBOARD_ARC.digitalWhite) do
                            assert(value.color[channel] == tint and unit.color[channel] == tint)
                            assert(icon.color[channel] == ADS_Hud.DASHBOARD_ARC.matrixIcon[channel])
                        end
                    end
                end
                local checks = widthChecks
                draw()
                assert(widthChecks == checks, "unchanged stacked readings reuse both font measurements")
                local temperature, voltage, imperial = spec.engineTemperature, spec.systemVoltageV, fahrenheit
                spec.engineTemperature, spec.systemVoltageV, fahrenheit = 112, 11.4, true
                draw()
                assert(hasReading("234°F") and captions[1].text == "fahrenheit" and hasReading("11.4V"))
                for i, color in ipairs({C.CRITICAL, C.WARNING}) do
                    local value = texts[i]
                    for channel = 1, 3 do
                        assert(value.color[channel] == color[channel] and value.unit.color[channel] == color[channel],
                            "stacked units follow the temperature and voltage warning colours")
                    end
                end
                spec.engineTemperature, spec.systemVoltageV, fahrenheit = temperature, voltage, imperial
            else
                checkStackedMatrix()
            end
            assert(#dotDraws == 0 and not wasRendered(hud.oilPressureIndicator.icon)
                and not wasRendered(hud.airRestrictionIcon), "removed car gauges leave no placeholders")
            spec.activeIndicators.engine = {color = C.WARNING, switchOn = function() return true end,
                switchOff = function() return false end}
            draw()
            assert(statusText.text == "GENERAL" and statusText.color[2] == C.WARNING[2] and activations.engine,
                "engine faults stay visible without the load gauge")
            serverOilPressure(0.9)
            draw()
            assert(#texts == 2 and statusText and statusText.text == "OIL"
                and statusText.color[2] == C.CRITICAL[2] and activations.oil,
                kind .. " keeps the red low-pressure warning on " .. year)
            serverOilPressure(1)
            spec.activeIndicators.engine = oldEngine
        end
        spec.adsVehicleCapabilities = {resolvedVehicleType = "truck"}
        spec.hydraulicReadings = nil
        draw()
        assert(not hud.stackedReadings and captions[1].alignment == RenderText.ALIGN_CENTER)
        assert(#texts == 5 and hasReading(year < 2016 and "47%" or "47")
            and hasReading("91") and hasReading("3.5") and hasReading("76") and hasReading("14.1"),
            "automatic truck shows five engine and electrical readings on " .. year)
        assert(#dotDraws == 0 and not wasRendered(hud.airRestrictionIcon), "truck hides absent gauges and filter alert")
        spec.hydraulicReadings = {}
        draw()
        assert(#texts == 7 and hud.activeRoadGauges.kind == "truck")
        assert(hud.centeredReadings and texts[2].text == "91" and texts[5].text == "14.1",
            "seven-gauge trucks also show units only in the captions on " .. year)
        assert(captions[2].text == "celsius" and captions[5].text == "volts")
        assert(texts[2].x == captions[2].x and texts[5].x == captions[5].x)
        spec.hydraulicReadings = nil
        manual = true
        draw()
        assert(#texts == 4 and not hasReading("76"), "manual truck omits transmission temperature on " .. year)
        spec.hydraulicReadings = {}
        draw()
        assert(#texts == 6 and hasReading("40") and hasReading(year < 2016 and "140" or "60"),
            "truck keeps the crane hydraulic readings on " .. year)
        for _, caps in ipairs(woodTrucks) do
            spec.adsVehicleCapabilities = caps
            draw()
            assert(hud.activeRoadGauges and hud.activeRoadGauges.kind == "truck" and #texts == 6,
                caps.resolvedVehicleType .. " uses the truck dashboard on " .. year)
            assert(#dotDraws == 0 and not wasRendered(hud.airRestrictionIcon) and not activations.air,
                caps.resolvedVehicleType .. " suppresses the filter alert and empty slots on " .. year)
        end
    end
    local styles = ADS_Config.DASHBOARD_INDEX
    local oldUpdate, hasEcu, checks = g_updateLoopIndex, true, 0
    local function checkGaugeGlow(rows)
        if spec.dashboardIndex ~= styles.modern then return end
        assert((hud.activeRoadGauges and #hud.activeRoadGauges.order or 7) == rows)
        local cells = hud.activeRoadGauges and hud.activeRoadGauges.segments or hud.modernSegments
        for i = 1, rows do
            local glow, segment = cells[i].glow, cells[i].segment
            local uv = glow.uvs
            assert(uv.texW == 512 and uv.texH == 512 and uv[1] == (rows - 1) * 72 and uv[3] == 72,
                "glow follows the current instrument count, including reused overlays")
            assert(uv[2] == segment.uvs[2] and uv[4] == segment.uvs[4] and glow.height == segment.height)
            assert(math.abs(glow.width - hud:scalePixelToScreenWidth(188 * 72 / 256)) < 1e-8)
        end
    end
    ADS_VehicleProfile.getHasElectronicEngineControl = function()
        checks = checks + 1
        return hasEcu
    end
    spec.year, manual, spec.hydraulicReadings = 1985, false, nil
    for _, index in ipairs({styles.matrix, styles.framed, styles.modern}) do
        spec.dashboardIndex = index
        spec.adsVehicleCapabilities = {resolvedVehicleType = "truck"}
        g_updateLoopIndex, checks = index * 10, 0
        hud:drawSpeedMeterExtension(meter)
        draw()
        assert(checks == 1, "truck backing and readings share one ECU check per update")
        local engineY, coolantY = texts[1].y, texts[2].y
        assert(#texts == 5 and #dotDraws == 0 and hud.activeRoadGauges.slotOf.engine == 1)
        hasEcu, g_updateLoopIndex = false, g_updateLoopIndex + 1
        draw()
        assert(#texts == 4 and #dotDraws == 0 and texts[1].text == "91" and texts[1].y > coolantY,
            "fitting a digital dashboard to a truck without an ECU closes up the engine slot")
        assert(hud.activeRoadGauges.slotOf.engine == nil and hud.activeRoadGauges.slotOf.coolant == 1)
        hasEcu, g_updateLoopIndex = true, g_updateLoopIndex + 1
        draw()
        assert(#texts == 5 and #dotDraws == 0 and texts[1].y == engineY and texts[2].y == coolantY,
            "restoring the ECU restores the original gauge layout on the same truck")

        spec.adsVehicleCapabilities, spec.hydraulicReadings = {resolvedVehicleType = "tractor"}, {}
        hasEcu, g_updateLoopIndex, checks = false, g_updateLoopIndex + 1, 0
        hud:drawSpeedMeterExtension(meter)
        draw()
        local band = hud.activeRoadGauges
        assert(checks == 1 and band.kind == "tractor" and #band.order == 6 and band.slotOf.engine == nil)
        if index == styles.matrix then
            -- The fifth row sits close to the dial on six-instrument tractors.
            local oldWidth, oldHeight, oldScale = g_screenWidth, g_screenHeight, scale
            scale = 1
            for _, resolution in ipairs({{1920, 1080, 5}, {2560, 1440, 9}, {3840, 2160, 14}}) do
                g_screenWidth, g_screenHeight = resolution[1], resolution[2]
                hud:storeScaledValues()
                draw()
                for _, id in ipairs({"coolant", "transmission", "hydraulicTemperature"}) do
                    local line = hud.matrixLines[id]
                    assert(math.abs(line[1].width * g_screenWidth - resolution[3]) < 0.001, id .. " full-width digits")
                    assert(line.alignment == RenderText.ALIGN_CENTER)
                    assert(line[1].x >= line.x - line.maxWidth * 0.5 - 0.51 / g_screenWidth)
                    assert(line[line.count].x + line[line.count].width <= line.x + line.maxWidth * 0.5 + 0.51 / g_screenWidth)
                    local icon = hud.matrixSymbols[id]
                    assert(math.abs(icon.x * g_screenWidth - math.floor(icon.x * g_screenWidth + 0.5)) < 0.001)
                    assert(icon.x + icon.width < line[1].x)
                end
            end
            g_screenWidth, g_screenHeight, scale = oldWidth, oldHeight, oldScale
            hud:storeScaledValues()
            draw()
        else
            assert(hud.indicators.coolant.icon ~= hud.matrixSymbols.coolant and wasRendered(hud.indicators.coolant.icon))
        end
        assert(#dotDraws == 0 and #texts == 6 and texts[1].text == "91" and activations.air,
            "a tractor without engine control closes up the row and keeps the air filter warning")
        do
            local caps, oldHydraulics = spec.adsVehicleCapabilities, ADS_Hydraulic.hasWorkHydraulics
            local simulation = ADS_Config.HYDRAULICS.SIMULATION
            local enabled, state = simulation.ENABLED, motorState
            ADS_Hydraulic.hasWorkHydraulics = function() return caps.hydraulicsEnabled end
            local function tractorRows(count)
                g_updateLoopIndex, checks = g_updateLoopIndex + 1, 0
                hud:drawSpeedMeterExtension(meter)
                draw()
                local layout = hud.activeRoadGauges
                assert(#dotDraws == 0 and #texts == count, "tractor readings on dashboard " .. index .. ": " .. #texts)
                assert(checks == 1, "tractor backing and gauges share the equipment check")
                checkGaugeGlow(count)
                assert((hud.stackedReadings ~= nil) == (count == 3))
                if count == 7 then
                    assert(not layout, "all seven instruments retain the original tractor panel")
                    if index == styles.framed or index == styles.modern then
                        assert(hud.centeredReadings and texts[2].text == "91" and texts[5].text == "14.1")
                        assert(captions[2].text == "celsius" and captions[5].text == "volts")
                        for i = 2, 6 do
                            local value, caption = texts[i], captions[i]
                            assert(value.alignment == RenderText.ALIGN_CENTER and value.x == caption.x)
                            assert(value.size == hud:scalePixelToScreenHeight(13))
                            assert(value.y - value.size * 0.375 > caption.y + caption.size * 0.375)
                        end
                        assert(flowUnit.text == "L/min" and captions[7].text:match(" bar$"))
                    else
                        assert(hud.centeredReadings and texts[2].matrix and texts[2].text == "91")
                        assert(texts[2].x == captions[2].x and captions[2].text == "celsius")
                    end
                else
                    assert(layout.kind == "tractor" and #layout.order == count)
                    if count >= 4 then
                        local coolant, battery = layout.slotOf.coolant, layout.slotOf.battery
                        assert(hud.centeredReadings and texts[coolant].text == "91" and texts[battery].text == "14.1")
                        assert(texts[coolant].x == captions[coolant].x and texts[battery].x == captions[battery].x)
                    else
                        assert(not hud.centeredReadings)
                    end
                    assert((layout.slotOf.engine ~= nil) == hasEcu)
                    assert((layout.slotOf.transmission ~= nil) == not manual)
                    assert((layout.slotOf.hydraulicTemperature ~= nil) == (caps.hydraulicsEnabled and simulation.ENABLED))
                    assert(layout.segments[1].segment.name:find("dashboardArcVariants.dds", 1, true))
                end
            end
            for _, ecu in ipairs({true, false}) do
                for _, mech in ipairs({false, true}) do
                    for _, pump in ipairs({true, false}) do
                        hasEcu, manual, caps.hydraulicsEnabled = ecu, mech, pump
                        spec.hydraulicReadings = pump and {} or nil
                        local count = 3 + (ecu and 1 or 0) + (mech and 0 or 1) + (pump and 2 or 0)
                        motorState = 1
                        tractorRows(count)
                        local firstY = texts[1].y
                        motorState = 4
                        tractorRows(count)
                        assert(texts[1].y == firstY, "starting the tractor does not move its instruments")
                    end
                end
            end
            -- The last combination has coolant, oil pressure and voltage only.
            if index == styles.matrix then
                checkStackedMatrix()
                assert(texts[2].text == "3.5" and captions[2].text == "bar")
            else
                for i, id in ipairs({"coolant", "oilPressure", "battery"}) do
                    local icon, bounds = getIndicator(id).icon, ADS_Hud.DASHBOARD_ARC.iconBounds[id]
                    local value, caption = texts[i], captions[i]
                    local center = icon.x + icon.width * (bounds[1] + bounds[3] / 2) / 72
                    local right = value.unit and value.unit.x + getTextWidth(value.unit.size, value.unit.text)
                        or value.x + getTextWidth(value.size, value.text)
                    assert(math.abs(center - caption.x) < 1e-8 and math.abs((right + value.x) / 2 - center) < 1e-8)
                    assert(icon.y > value.y and value.y > caption.y and caption.alignment == RenderText.ALIGN_CENTER)
                    assert(value.size == hud:scalePixelToScreenHeight(14))
                    assert(math.abs(icon.width * bounds[3] / 72 - hud:scalePixelToScreenWidth(i == 2 and 22 or 20)) < 1e-8)
                end
                assert(texts[2].text == "3.5" and not texts[2].unit and captions[2].text == "bar")
                local units, temperature, imperial = ADS_Config.HUD.UNIT_SYSTEM, spec.engineTemperature, fahrenheit
                ADS_Config.HUD.UNIT_SYSTEM, spec.engineTemperature, fahrenheit = 2, 112, true
                serverOilPressure(0.8)
                tractorRows(3)
                assert(texts[1].text == "234°F" and captions[1].text == "fahrenheit")
                assert(texts[2].text == "51" and captions[2].text == "psi" and texts[2].color[2] == C.CRITICAL[2])
                assert(activations.oil and statusText.text == "OIL")
                serverOilPressure(1)
                ADS_Config.HUD.UNIT_SYSTEM, spec.engineTemperature, fahrenheit = units, temperature, imperial
            end
            hasEcu, manual, caps.hydraulicsEnabled = true, true, true
            tractorRows(6)
            assert(texts[5].text == "-" and texts[6].text == "-", "waiting for a fitted pump preserves both rows")
            spec.hydraulicReadings = {}
            local temp, flow, pressure = sampleTemperature, sampleFlow, samplePressure
            sampleTemperature, sampleFlow, samplePressure = nil, nil, nil
            tractorRows(6)
            assert(texts[5].text == "-" and texts[6].text == "-", "a partial sample cannot create tractor dots")
            sampleTemperature, sampleFlow, samplePressure = temp, flow, pressure
            simulation.ENABLED = false
            tractorRows(4)
            simulation.ENABLED, manual = enabled, false
            tractorRows(7)
            caps.isElectricVehicle, electric = true, true
            g_updateLoopIndex = g_updateLoopIndex + 1
            draw()
            assert(not hud.stackedReadings, "electric hydraulic instruments keep their standard layout")
            assert(#dotDraws == 0 and #texts == 2 and not hud.activeRoadGauges.slotOf.oilPressure)
            caps.hydraulicsEnabled, g_updateLoopIndex = false, g_updateLoopIndex + 1
            draw()
            checkGaugeGlow(2)
            manual, g_updateLoopIndex = true, g_updateLoopIndex + 1
            draw()
            checkGaugeGlow(1)
            manual, caps.hydraulicsEnabled = false, true
            caps.isElectricVehicle, electric = nil, false
            ADS_Hydraulic.hasWorkHydraulics, motorState, hasEcu = oldHydraulics, state, false
            g_time = g_time + math.ceil(ADS_Hud.DASHBOARD_ARC.startupSweepDuration) + 1
        end
        local activity, drive = spec.harvestState, vehicle.getIsTurnedOn
        spec.adsVehicleCapabilities = {harvestProfile = {processing = "threshingSeparation", unloading = "auger"}}
        spec.harvestState = {throughputTph = 30.2, areaHaH = 5.4, harvestEfficiency = 1, lossStage = 0}
        vehicle.getIsTurnedOn = function() return true end
        manual, g_updateLoopIndex = true, g_updateLoopIndex + 1
        draw()
        assert(#dotDraws == 0 and #texts == 6 and texts[3].text == "30.2" and captions[3].text == "t/h")
        assert(texts[6].text == "5.4" and captions[6].text == "ha/h" and wasRendered(hud.harvestIcons.area))
        assert(index == styles.matrix or wasRendered(hud.workRing.ring))
        spec.harvestState.unloadingLps, g_updateLoopIndex = 105, g_updateLoopIndex + 1
        draw()
        assert(#dotDraws == 0 and texts[6].text == "105" and captions[6].text == "L/s")
        spec.harvestState.unloadingLps, spec.hydraulicReadings = nil, nil
        spec.harvestState.lossStage, spec.harvestState.harvestEfficiency = 1, 0.87
        vehicle.getIsTurnedOn = function() return false end
        g_updateLoopIndex = g_updateLoopIndex + 1
        draw()
        assert(#dotDraws == 0 and #texts == 5 and captions[5].text == "ha/h",
            "the work gauge remains available when there is no hydraulic instrument")
        checkGaugeGlow(5)
        if index == styles.modern then assert(harvestLossText and harvestLossText.text == "-13%") end
        spec.hydraulicReadings = {}
        vehicle.getIsTurnedOn = function() return true end
        hasEcu, g_updateLoopIndex = true, g_updateLoopIndex + 1
        draw()
        assert(hud.activeRoadGauges == nil and #texts == 7 and texts[4].text == "30.2" and #dotDraws == 0)
        spec.harvestState, vehicle.getIsTurnedOn = activity, drive
        spec.hydraulicReadings, manual = nil, false
    end
    for _, index in ipairs({styles.numeric, styles.amber, styles.color}) do
        spec.dashboardIndex = index
        for _, mech in ipairs({false, true}) do
            manual = mech
            for _, fitted in ipairs({false, true}) do
                hasEcu, g_updateLoopIndex = fitted, g_updateLoopIndex + 1
                hud:drawSpeedMeterExtension(meter)
                draw()
                local gauges = hud.analogGauges
                local first = fitted and 2 or 1
                assert(gauges[first].id == "coolant" and gauges[first + 1].id == "oil")
                if fitted then assert(gauges[1].id == "engine") end
                if index == styles.color then
                    assert(gauges[first + 2].id == "throughput" and gauges[first + 3].id == "battery")
                else
                    assert(#gauges == first + (mech and 2 or 3) and gauges[#gauges].id == "battery")
                end
            end
        end
    end
    spec.year, spec.isYearKnown, manual = oldYear, oldKnown, oldManual
    spec.adsVehicleCapabilities, spec.hydraulicReadings = oldCaps, oldHydraulics
    spec.engineOilPressureBar, spec.engineAirSupplyLevel = oldBar, oldAir
    spec.dashboardIndex, ADS_VehicleProfile.getHasElectronicEngineControl = oldIndex, oldEcu
    g_updateLoopIndex = oldUpdate
end
-- From 2011 an absent sensor closes up its row on every self-propelled type.
do
    local profile, styles = ADS_VehicleProfile, ADS_Config.DASHBOARD_INDEX
    local ecu, caps, index = profile.getHasElectronicEngineControl, spec.adsVehicleCapabilities, spec.dashboardIndex
    local gearbox, readings, harvest = manual, spec.hydraulicReadings, spec.harvestState
    local turnedOn, state, update = vehicle.getIsTurnedOn, motorState, g_updateLoopIndex
    local fitted, working, processing = true, false, next(ADS_Config.HARVEST_PROCESSING_FAULTS)
    profile.getHasElectronicEngineControl = function() return fitted end
    vehicle.getIsTurnedOn = function() return working end
    electric, g_updateLoopIndex = false, 1000000
    local function rows(count, label)
        for _, engineState in ipairs({1, 2, 3, 4}) do
            for _, isWorking in ipairs({false, true}) do
                motorState, working, g_updateLoopIndex = engineState, isWorking, g_updateLoopIndex + 1
                draw()
                assert(#dotDraws == 0 and #texts == count, label .. " rows: " .. #texts .. ", dots: " .. #dotDraws)
            end
        end
    end
    for _, style in ipairs({styles.matrix, styles.framed, styles.modern}) do
        spec.dashboardIndex, spec.harvestState = style, nil
        for _, kind in ipairs({"selfPropelledMower", "balerDrivable", "mod.customMachine"}) do
            for _, hasEcu in ipairs({true, false}) do
                for _, isManual in ipairs({false, true}) do
                    for _, hydraulic in ipairs({true, false}) do
                        fitted, manual = hasEcu, isManual
                        spec.hydraulicReadings = hydraulic and {} or nil
                        spec.adsVehicleCapabilities = {resolvedVehicleType = kind, hydraulicsEnabled = hydraulic}
                        rows(7 - (hasEcu and 0 or 1) - (isManual and 1 or 0) - (hydraulic and 0 or 2), kind)
                    end
                end
            end
        end
        fitted, manual, spec.hydraulicReadings = true, true, nil
        spec.adsVehicleCapabilities = {resolvedVehicleType = "motorbike", hydraulicsEnabled = false}
        rows(2, "motorbike")
        -- A modded car type outside the car category is recognised by its parents.
        for _, parent in ipairs({"car", "carFillable", "motorbike"}) do
            local machine = {resolvedVehicleType = "mod.pickup", vehicleTypeHierarchy = {["mod.pickup"] = true, [parent] = true}}
            spec.adsVehicleCapabilities = machine
            rows(2, "derived " .. parent)
            machine.primaryStoreCategory = "tractorsS"
            rows(4, "tractor built on " .. parent)
            machine.primaryStoreCategory, machine.resolvedVehicleType = "trucks", "truck"
            rows(4, "truck built on " .. parent)
        end
        -- The work reading keeps the last slot whether or not the drive runs.
        spec.harvestState = {throughputTph = 30, areaHaH = 3, lossStage = 0}
        spec.adsVehicleCapabilities = {resolvedVehicleType = "combineDrivable", hydraulicsEnabled = false,
            harvestProfile = {processing = processing}}
        rows(6, "harvester without work hydraulics")
        assert(texts[1].text:match("^47") and captions[6].text == "ha/h")
    end
    -- Reuse one HUD across all brands and changing sensor lists. Each
    -- relayout must return borrowed icons before binding the next set.
    motorState, working = 3, true
    local function checkBrandLayout(count)
        for _, style in ipairs({styles.fendt, styles.claas, styles.caseIH, styles.newHolland, styles.masseyFerguson, styles.valtra, styles.deutzFahr, styles.kubota, styles.jcb, styles.johnDeere}) do
            spec.dashboardIndex, g_updateLoopIndex = style, g_updateLoopIndex + 1
            draws, texts, dotDraws = {}, {}, {}
            hud:drawDashboard()
            local fendt = style == styles.fendt
            assert(hud.brandedDashboard and hud.fendtDashboard == fendt)
            assert(#hud.activeRoadGauges.order == count, "branded equipment count " .. count)
            local gauge = hud.indicators.coolant
            assert((gauge.icon.name:match("fendtGauges%.dds$") ~= nil) == fendt)
            local claas = style == styles.claas
            assert((gauge.icon.name:match("claasGauges%.dds$") ~= nil) == claas)
            local caseIH = style == styles.caseIH
            assert((gauge.icon.name:match("caseIHGauges%.dds$") ~= nil) == caseIH)
            local nh = style == styles.newHolland
            assert((gauge.icon.name:match("newHollandGauges%.dds$") ~= nil) == nh)
            local mf = style == styles.masseyFerguson
            assert((gauge.icon.name:match("masseyFergusonGauges%.dds$") ~= nil) == mf)
            local valtra = style == styles.valtra
            assert((gauge.icon.name:match("valtraGauges%.dds$") ~= nil) == valtra)
            local df = style == styles.deutzFahr
            assert((gauge.icon.name:match("deutzFahrGauges%.dds$") ~= nil) == df)
            local kubota = style == styles.kubota
            assert((gauge.icon.name:match("kubotaGauges%.dds$") ~= nil) == kubota)
            local jcb = style == styles.jcb
            assert((gauge.icon.name:match("jcbGauges%.dds$") ~= nil) == jcb)
            local flat = nh or mf or valtra or kubota or jcb
            if claas or caseIH or flat or df then
                local symbols = hud[hud.gaugeStyle.symbolsKey]
                assert(gauge.brandStack == (count <= 3) and wasRendered(symbols.coolantTrack))
                assert(gauge.arcWidth == hud:scalePixelToScreenWidth((flat or df) and count <= 3 and 38 or 36))
                assert(gauge.arcHeight == hud:scalePixelToScreenHeight(df and 5.5 or flat and 4 or caseIH and 6 or 3))
                assert(symbols.coolantTrack.brandFrame == 12)
                if (caseIH or flat or df) and count == 8 then
                    -- Drive the bar directly so the ignition sweep cannot mask the test value.
                    local reading = {indicator = gauge, name = "coolant", text = "84 °C", color = ADS_Hud.DASHBOARD_ARC.digitalWhite}
                    for _, fill in ipairs({ADS_Hud.BRANDED.green, ADS_VehiclePerformance.COLORS.WARNING}) do
                        draws = {}
                        ADS_Hud.BRANDED.drawProfileReading(hud, reading, 0, 0, 1, 0.5, fill)
                        local mask = symbols.fillMask
                        local normal = fill == ADS_Hud.BRANDED.green
                        local expectedRow = df and (normal and 176 or 216) or flat and (normal and 164 or 192) or (normal and 168 or 200)
                        assert(wasRendered(mask) and mask.uvs[2] == expectedRow and mask.uvs[3] == (df and 120 or valtra and 96 or jcb and 80 or 72))
                        if nh or kubota then
                            local marker = symbols.marker
                            assert(wasRendered(marker) and math.abs(marker.x + marker.width / 2 - mask.x - mask.width) < 1e-8)
                        end
                        assert(math.abs(mask.width - gauge.arcWidth * (jcb and 5/9 or 0.5)) < 1e-8)
                    end
                    if nh or kubota then
                        draws = {}
                        ADS_Hud.BRANDED.drawProfileReading(hud, reading, 0, 0, 1, nil, ADS_Hud.BRANDED.green)
                        assert(not wasRendered(symbols.marker) and not wasRendered(symbols.fillMask))
                        for _, ratio in ipairs({0, 1}) do
                            draws = {}
                            ADS_Hud.BRANDED.drawProfileReading(hud, reading, 0, 0, 1, ratio, ADS_Hud.BRANDED.green)
                            local marker = symbols.marker
                            assert(wasRendered(symbols.fillMask) == (ratio > 0) and wasRendered(marker))
                            assert(math.abs(marker.x + marker.width / 2 - gauge.arcX - gauge.arcWidth * ratio) < 1e-8)
                        end
                    end
                end
            elseif fendt then
                assert(gauge.brandStack == (count <= 3) and wasRendered(hud.fendtSymbols.coolantTrack))
                assert(gauge.arcWidth == hud:scalePixelToScreenWidth(count <= 3 and 36 or count == 4 and 26 or 24))
            end
            if count == 8 and hud.gaugeStyle then
                local delivery = hud.hydraulicIndicators.hydraulicFlow
                local sweep = hud.dashboardStartupProgress
                hud.dashboardStartupProgress = nil
                local flow = {indicator = delivery, name = "hydraulicFlow", text = "38 L/min",
                    color = ADS_Hud.DASHBOARD_ARC.digitalWhite, maxValue = 120}
                for _, demand in ipairs({0, 38, 90, 150, 0}) do
                    draws, texts = {}, {}
                    flow.demand = demand
                    flow.value = demand == 150 and 0 or 38
                    flow.progress = flow.value / flow.maxValue
                    flow.text = tostring(flow.value) .. " L/min"
                    local colors = ADS_Hud.DASHBOARD_ARC.flowColors
                    flow.fillColor = demand > 120 and colors.overMax or demand > 38 and colors.short or colors.covered
                    ADS_Hud.BRANDED.drawReading(hud, flow, 0, 0, 1)
                    assert(wasRendered(delivery.icon), "flow icon disappears under hydraulic load")
                    assert(#texts == 1 and texts[1].text == flow.text, "demand duplicated as a second numeric reading")
                    if nh or kubota then
                        assert(wasRendered(hud[hud.gaugeStyle.symbolsKey].marker) == (demand == 0),
                            "A gauge must show only one white cursor")
                    end
                    if demand > 38 then assert(delivery.icon.r == flow.fillColor[1] and delivery.icon.g == flow.fillColor[2]) end
                end
                hud.dashboardStartupProgress = sweep
            end
        end
    end
    checkBrandLayout(6)
    spec.harvestState = nil
    for _, hydraulic in ipairs({false, true}) do
        for _, withEngine in ipairs({false, true}) do
            for _, mech in ipairs({true, false}) do
                fitted, manual = withEngine, mech
                spec.adsVehicleCapabilities = {resolvedVehicleType = "tractor", hydraulicsEnabled = hydraulic}
                spec.hydraulicReadings = hydraulic and {flow = 60, demand = 75, pressure = 140} or nil
                checkBrandLayout(3 + (withEngine and 1 or 0) + (mech and 0 or 1) + (hydraulic and 3 or 0))
            end
        end
    end
    spec.hydraulicReadings = nil
    spec.adsVehicleCapabilities = {resolvedVehicleType = "car"}
    checkBrandLayout(2)
    profile.getHasElectronicEngineControl, spec.adsVehicleCapabilities, spec.dashboardIndex = ecu, caps, index
    manual, spec.hydraulicReadings, spec.harvestState = gearbox, readings, harvest
    vehicle.getIsTurnedOn, motorState, g_updateLoopIndex = turnedOn, state, update
    -- Finish the startup check triggered by the last engine state.
    draw()
    g_time = (g_time or 0) + math.ceil(ADS_Hud.DASHBOARD_ARC.startupSweepDuration) + 1
    draw()
end
-- Engine load follows the ECU on the 1995-2010 panels of every vehicle type.
do
    local function checkLegends(expected)
        local n = 0
        for _, legend in pairs(hud.numericLegends) do
            if wasRendered(legend) then n = n + 1 end
        end
        assert(n == #expected, "only the three- and four-window passive numeric panels have legends")
        for i, id in ipairs(expected) do
            local label, window = hud.numericLegends[id], hud.analogGauges[i].lcdBar
            assert(wasRendered(label) and label.y + label.height < window.y and label.a == ADS_Hud.getDashboardAlpha())
            local below = hud.analogGauges[i + 1]
            assert(not below or label.y > below.lcdBar.y + below.lcdBar.height, "legend clears the next LCD")
        end
    end
    local profile, styles = ADS_VehicleProfile, ADS_Config.DASHBOARD_INDEX
    local ecu, caps, index = profile.getHasElectronicEngineControl, spec.adsVehicleCapabilities, spec.dashboardIndex
    local gearbox, hydraulics, fitted = manual, ADS_Hud.hasDashboardHydraulics, true
    profile.getHasElectronicEngineControl = function() return fitted end
    ADS_Hud.hasDashboardHydraulics = function() return false end
    local readings, temperature = spec.hydraulicReadings, sampleTemperature
    spec.hydraulicReadings, sampleTemperature = nil, nil
    electric = false
    for _, kind in ipairs({"truck", "selfPropelledMower", "tractor"}) do
        spec.adsVehicleCapabilities = {resolvedVehicleType = kind}
        for _, style in ipairs({styles.numeric, styles.amber, styles.color}) do
            for _, isManual in ipairs({false, true}) do
                spec.dashboardIndex, manual = style, isManual
                local rows = isManual and 3 or 4
                fitted = true
                draw()
                assert(#hud.analogGauges == rows + 1 and hud.analogGauges[1].id == "engine", kind .. " load with an ECU")
                checkLegends(style == styles.numeric and isManual and {"engine", "coolant", "oil", "battery"} or {})
                fitted = false
                draw()
                assert(#hud.analogGauges == rows and hud.analogGauges[1].id == "coolant", kind .. " no load without an ECU")
                checkLegends(style ~= styles.numeric and {} or isManual and {"coolant", "oil", "battery"}
                    or {"coolant", "oil", "transmission", "battery"})
                if (style == styles.amber or style == styles.color) and rows == 3 then
                    local oil = hud.analogGauges[2]
                    local units, pressure, sampled = ADS_Config.HUD.UNIT_SYSTEM, spec.engineOilPressureBar, spec.engineOilPressureSampled
                    spec.engineOilPressureBar, spec.engineOilPressureSampled = 3.1, true
                    for _, system in ipairs({1, 2}) do
                        ADS_Config.HUD.UNIT_SYSTEM = system
                        draw()
                        local center = (oil.digits[oil.count].x + oil.suffix.x + oil.suffix.width) / 2
                        assert(math.abs(center - oil.icon.x - oil.icon.width / 2) < 1e-8)
                        assert(wasRendered(oil.point) == (system == 1) and oil.unit == (system == 1 and "bar" or "psi"))
                    end
                    spec.engineOilPressureSampled = false
                    draw()
                    assert(wasRendered(oil.minus) and wasRendered(oil.suffix) and not wasRendered(oil.digits[1]))
                    ADS_Config.HUD.UNIT_SYSTEM, spec.engineOilPressureBar, spec.engineOilPressureSampled = units, pressure, sampled
                end
            end
        end
    end
    profile.getHasElectronicEngineControl, spec.adsVehicleCapabilities, spec.dashboardIndex = ecu, caps, index
    manual, ADS_Hud.hasDashboardHydraulics = gearbox, hydraulics
    spec.hydraulicReadings, sampleTemperature = readings, temperature
end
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
assert(count == 1 and shown == hud.indicators.warning.icon and statusText.text == "GENERAL",
    "critical faults take precedence over an amber oil quantity warning")
spec.activeIndicators.warning.color = C.WARNING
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
    "service has a wrench and label in the status panel")
do
    local function checkLamp(icon, x, y)
        assert(icon.name:find("dashboardLamps.dds", 1, true) and icon.uvs[1] == x and icon.uvs[2] == y)
    end
    checkLamp(hud.indicators.transmission.icon, 64, 0)
    checkLamp(hud.indicators.engine.icon, 0, 64)
    checkLamp(hud.hydraulicIndicators.hydraulicTemperature.icon, 64, 64)
    checkLamp(hud.indicators.service.icon, 128, 64)
    checkLamp(hud.fanReversalIcon, 192, 64)
    assert(hud.indicators.warning.icon.name == "ads_DashboardHud.warning", "GENERAL retains the triangle")
end
spec.engineAirSupplyLevel = 0.1
draw()
assert(statusText.text == "AIR FILTER" and statusText.color[2] == C.WARNING[2], "air warning precedes service")
electric = true
draw()
assert(not wasRendered(hud.airRestrictionIcon), "electric vehicles have no intake warning")
electric = false
spec.activeIndicators.warning = {color = C.WARNING, switchOn = function() return true end, switchOff = function() return false end}
draw()
assert(statusText.text == "GENERAL", "general warning precedes intake and service")
for channel = 1, 4 do
    assert(hud.modernStatus.border.color[channel] == C.WARNING[channel])
end
spec.engineAirSupplyLevel = nil
local originalFanLamp = hud.updateFanReversalLamp
hud.updateFanReversalLamp = function() return C.COOL end
spec.activeIndicators.oil = {color = C.CRITICAL, switchOn = function() return true end, switchOff = function() return false end}
draw()
assert(statusText.text == "FAN REVERSE" and wasRendered(hud.fanReversalIcon), "fan reversal precedes the warning lamps")
assert(wasRendered(hud.dashboardStatusGlow) and wasRendered(hud.dashboardStatusHalo), "active status lights its frame and icon halo")
for channel = 1, 4 do
    assert(hud.modernStatus.border.color[channel] == C.COOL[channel], "lit contour matches the selected icon")
end
assert(activations.oil and activations.warning, "fan priority preserves hidden warning sounds")
serverOilPressure(0.35)
draw()
assert(statusText.text == "OIL" and activations.oil, "low pressure cannot be hidden behind fan reversal")
for channel = 1, 4 do
    assert(hud.modernStatus.border.color[channel] == C.CRITICAL[channel])
end
serverOilPressure(1)
draw()
assert(statusText.text == "FAN REVERSE", "the active fan cycle returns when pressure recovers")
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
assert(statusText.text == "GENERAL" and not wasRendered(hud.preheatIcon), "GENERAL returns after preheating")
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
assert(statusText.text == "GENERAL" and not wasRendered(hud.preheatIcon) and preheatSignals == 6,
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
assert(statusText.text == "GENERAL" and not wasRendered(hud.preheatIcon), "GENERAL returns after the warm-engine flash")
do
    local caps = spec.adsVehicleCapabilities
    for _, kind in ipairs({"car", "carFillable"}) do
        spec.adsVehicleCapabilities = {resolvedVehicleType = kind}
        isPreheating = true; draw()
        assert(statusText.text == localizedPreheat and wasRendered(hud.preheatIcon) and preheatSignals == 6)
        isPreheating, isPreheatReady = false, true; draw()
        assert(statusText.text == localizedPreheatReady and wasRendered(hud.preheatIcon) and preheatSignals == 6)
        isPreheatReady = false; draw()
    end
    spec.adsVehicleCapabilities = caps
end
do
    local oldFan = hud.updateFanReversalLamp
    hud.updateFanReversalLamp = function() return C.COOL end
    spec.isYearKnown = true
    meter.adsAnalogHeaders, meter.adsGearHeader, meter.adsFuelHeader = true, true, true
    for _, year in ipairs({1959, 1960, 1970}) do
        spec.year = year
        for phase = 1, 4 do
            motorState = phase == 4 and 4 or 1
            isPreheating, isPreheatReady, isNotNeeded = phase == 1, phase == 2, phase == 3
            draw()
            assert(wasRendered(gear) and wasRendered(meter.fuelIcon), "vintage fuel and gear icons stay visible")
            assert(not statusText and not wasRendered(hud.preheatIcon) and not wasRendered(hud.fanReversalIcon))
            assert(not wasRendered(hud.dashboardStatusPanel) and preheatSignals == 6)
        end
    end
    spec.year, isPreheating, motorState = 1971, true, 1
    draw()
    assert(statusText.text == localizedPreheat and preheatSignals == 6)
    isPreheating, isPreheatReady = false, true
    draw()
    assert(statusText.text == localizedPreheatReady and preheatSignals == 6)
    isPreheatReady, motorState = false, 4
    draw()
    assert(statusText.text == "FAN REVERSE")
    meter.adsAnalogHeaders, hud.updateFanReversalLamp = false, oldFan
end
spec.year, spec.isYearKnown = 2020, nil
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
spec.year, spec.isYearKnown, batteryIndicator.breakdownSoundSeverity = 1960, true, 3
spec.activeIndicators.oil = {color = C.WARNING, switchOn = function() return true end,
    switchOff = function() return false end, breakdownSoundSeverity = 3}
g_currentMission.time = 20000
draw()
for _, year in ipairs({1960, 1959}) do
    spec.year = year
    draw()
    local gauges = hud.analogGauges
    assert(played == 3 and gauges[2].icon.color[2] == gauges[1].icon.color[2]
        and gauges[3].icon.color[2] == gauges[1].icon.color[2], "printed symbols stay silent and unlit")
end
spec.activeIndicators = {}
spec.year, spec.engineAirSupplyLevel = 1975, 0.1
draw()
assert(wasRendered(hud.airRestrictionIcon) and hud.airRestrictionIcon.color[4] == 1 and played == 3,
    "analog intake warning stays silent")
spec.year, spec.isYearKnown = 2020, nil
draw()
assert(statusText.text == "AIR FILTER" and played == 4, "digital intake warning uses vehicle.warning")
g_currentMission.time = 23000
draw()
assert(played == 4, "persistent restriction does not repeat after cooldown")
spec.engineAirSupplyLevel = 1
draw()
spec.engineAirSupplyLevel = 0.1
draw()
assert(played == 5, "a new intake warning can sound again")
spec.engineAirSupplyLevel = 1
draw()
g_currentMission.time, spec.engineAirSupplyLevel = 23500, 0.1
draw()
assert(played == 5, "rapid load changes respect the warning cooldown")
spec.engineAirSupplyLevel = nil

do
    local samples, previousAudio = {}, ADS_Audio
    ADS_Audio = {play = function(_, id) samples[#samples + 1] = id; return true end}
    spec.year, spec.isYearKnown, spec.engineTemperature = 2000, true, 91
    spec.engineLubricationLevel, spec.transmissionTemperature = 1, 60
    g_currentMission.time = 30000
    draw()
    assert(#samples == 0, "healthy inverse cluster is silent")
    do
        local caps, activity, faults, indicators = spec.adsVehicleCapabilities, spec.harvestState,
            spec.activeBreakdowns, spec.activeIndicators
        local getFaults = vehicle.getActiveBreakdowns
        local runtime, hydraulicState = hud.indicatorRuntime, temperatureState
        hud.indicatorRuntime, temperatureState = {}, nil
        vehicle.getActiveBreakdowns = ADS_VehiclePerformance.getActiveBreakdowns
        spec.adsVehicleCapabilities = {harvestProfile = {processing = "threshingSeparation", unloading = "auger"}}
        spec.harvestState = {isProcessing = false, throughputTph = 25, areaHaH = 4, harvestEfficiency = 1}
        for _, row in ipairs({
            {2011, "vehicle.clusterMatrixWarning", "vehicle.clusterMatrixCritical"},
            {2016, "vehicle.clusterFramedWarning", "vehicle.clusterFramedCritical"},
            {2021, "vehicle.warning", "vehicle.warning"}
        }) do
            spec.year = row[1]
            local fault = {}
            spec.activeBreakdowns = {HARVEST_PROCESSING_SYSTEM_WEAR = fault}
            for stage = 1, 2 do
                g_currentMission.time = g_currentMission.time + 2000
                spec.syncedThreshingWarning = stage
                fault.breakdownProgress = stage == 1 and 0.25 or 0.75
                ADS_VehiclePerformance.recalculateAndApplyIndicators(vehicle)
                draw()
                draw()
                local expected = stage == 1 and C.WARNING or C.CRITICAL
                assert(statusText.text == "GENERAL" and statusText.color[2] == expected[2],
                    "remote threshing warning on " .. spec.year)
                assert(#samples == stage and samples[stage] == row[stage + 1], "one remote tone per severity on " .. spec.year)
            end
            fault.breakdownProgress = 1
            g_currentMission.time = g_currentMission.time + 3000
            ADS_VehiclePerformance.recalculateAndApplyIndicators(vehicle)
            draw()
            assert(statusText.text == "GENERAL" and statusText.color[2] == C.CRITICAL[2] and #samples == 2,
                "full stoppage keeps the critical warning without a second tone")
            spec.syncedThreshingWarning, spec.activeBreakdowns = nil, {}
            ADS_VehiclePerformance.recalculateAndApplyIndicators(vehicle)
            draw()
            assert(not hud.indicatorRuntime.warning.isLit and #samples == 2, "repair clears the warning silently")
            samples = {}
        end
        vehicle.getActiveBreakdowns = getFaults
        hud.indicatorRuntime, temperatureState = runtime, hydraulicState
        spec.adsVehicleCapabilities, spec.harvestState, spec.activeBreakdowns, spec.activeIndicators = caps, activity, faults, indicators
        spec.year, g_currentMission.time = 2000, 30000
        draw()
    end
    do
        local caps, activity, gearbox, fan = spec.adsVehicleCapabilities, spec.harvestState, manual, hud.updateFanReversalLamp
        local oldHydraulicState = temperatureState
        temperatureState = nil
        spec.adsVehicleCapabilities = {harvestProfile = {processing = "threshingSeparation"}}
        spec.harvestState = {throughputTph = 26, harvestEfficiency = 0.867, lossStage = 1}
        hud.updateFanReversalLamp = function() return C.COOL end
        spec.year, manual, spec.transmissionTemperature = 2006, false, 94.9
        draw()
        assert(#samples == 0 and hud.analogGauges[4].value == 260 and statusText ~= nil)
        for i, t in ipairs({95, 110}) do
            spec.transmissionTemperature = t
            g_currentMission.time = g_currentMission.time + 100
            draw()
            draw()
            local lamp = hud.analogLamps.transmission
            local color = i == 1 and C.WARNING or C.CRITICAL
            assert(statusText == nil and wasRendered(lamp) and lamp.color[2] == color[2])
            assert(#samples == i and samples[i] == (i == 1 and "vehicle.clusterColorWarning" or "vehicle.clusterColorCritical"))
            assert(hud.analogGauges[4].value == 260, "transmission alarm does not displace grain rate")
        end
        spec.transmissionTemperature = 60
        draw()
        assert(statusText ~= nil and #samples == 2, "fan message returns after cooling")
        spec.adsVehicleCapabilities, spec.harvestState, manual, hud.updateFanReversalLamp = caps, activity, gearbox, fan
        temperatureState = oldHydraulicState
        spec.year, g_currentMission.time, samples = 2000, 30000, {}
        draw()
    end
    do
        local caps, faults, indicators = spec.adsVehicleCapabilities, spec.activeBreakdowns, spec.activeIndicators
        spec.adsVehicleCapabilities = {harvestProfile = {processing = "threshingSeparation"}}
        spec.activeBreakdowns = {HARVEST_PROCESSING_SYSTEM_WEAR = {breakdownProgress = 0.75}}
        local general = {color = C.CRITICAL, withoutHarvest = false, switchOn = function() return true end,
            switchOff = function() return false end}
        spec.activeIndicators = {warning = general}
        spec.syncedThreshingWarning = 2
        draw()
        spec.syncedThreshingWarning, spec.activeIndicators.warning = 0, nil
        draw()
        g_currentMission.time = 33000
        spec.syncedThreshingWarning, spec.activeIndicators.warning = 2, general
        draw()
        assert(#samples == 1 and samples[1] == "vehicle.clusterCritical", "no second general alarm after a turn")
        general.withoutHarvest = C.WARNING
        draw()
        assert(#samples == 2 and samples[2] == "vehicle.clusterWarning", "unrelated alarm during a drum fault")
        spec.adsVehicleCapabilities, spec.activeBreakdowns, spec.activeIndicators = caps, faults, indicators
        spec.syncedThreshingWarning, g_currentMission.time, samples = nil, 30000, {}
        draw()
    end
    spec.engineTemperature = 102
    draw()
    draw()
    assert(#samples == 1 and samples[1] == "vehicle.clusterWarning")
    g_currentMission.time = 30500
    spec.engineTemperature = 112
    draw()
    draw()
    assert(#samples == 2 and samples[2] == "vehicle.clusterCritical", "escalation bypasses warning cooldown once")
    spec.year, spec.engineTemperature = 2005, 91
    draw()
    g_currentMission.time = 35000
    spec.engineAirSupplyLevel = 0.1
    spec.activeIndicators.warning = {color = C.CRITICAL, switchOn = function() return true end,
        switchOff = function() return false end}
    draw()
    draw()
    assert(#samples == 3 and samples[3] == "vehicle.clusterCritical", "critical alarm takes priority over air warning")
    spec.activeIndicators, spec.engineAirSupplyLevel = {}, nil
    spec.year, g_currentMission.time, temperatureState = 2006, 40000, nil
    draw()
    spec.engineTemperature = 102
    draw()
    draw()
    assert(#samples == 4 and samples[4] == "vehicle.clusterColorWarning")
    spec.engineTemperature, g_currentMission.time = 112, 40500
    draw()
    draw()
    assert(#samples == 5 and samples[5] == "vehicle.clusterColorCritical", "colour LCD escalates once")
    spec.year, spec.engineTemperature, g_currentMission.time = 2010, 91, 45000
    draw()
    local oldFan = hud.updateFanReversalLamp
    hud.updateFanReversalLamp = function() return C.COOL end
    draw()
    assert(statusText.text == "FAN REVERSE")
    spec.engineAirSupplyLevel = 0.1
    serverOilPressure(0)
    draw()
    draw()
    assert(wasRendered(hud.analogLamps.oil) and statusText == nil, "the lamp strip preempts fan reversal")
    assert(#samples == 6 and samples[6] == "vehicle.clusterColorCritical", "oil alarm takes priority over air warning")
    spec.engineAirSupplyLevel = 1
    serverOilPressure(1)
    draw()
    assert(statusText.text == "FAN REVERSE" and #samples == 6, "return to the fan without replaying the alarm")
    hud.updateFanReversalLamp = oldFan
    spec.hydraulicReadings, temperatureState = {}, "WARNING"
    draw()
    assert(#samples == 7 and samples[7] == "vehicle.clusterColorWarning")
    temperatureState = "CRITICAL"
    draw()
    assert(#samples == 8 and samples[8] == "vehicle.clusterColorCritical")
    temperatureState, highPressure, spec.year, g_currentMission.time = nil, false, 2011, 50000
    draw()
    spec.engineAirSupplyLevel = 0.1
    draw()
    assert(#samples == 9 and samples[9] == "vehicle.clusterMatrixWarning")
    spec.engineAirSupplyLevel, spec.engineTemperature = 1, 103
    g_currentMission.time = 55000
    draw()
    assert(#samples == 10 and samples[10] == "vehicle.clusterMatrixWarning")
    spec.engineTemperature, g_currentMission.time = 112, 55500
    draw()
    draw()
    assert(#samples == 11 and samples[11] == "vehicle.clusterMatrixCritical", "matrix escalation sounds once")
    spec.year, spec.engineTemperature, g_currentMission.time = 2015, 91, 60000
    draw()
    spec.engineAirSupplyLevel, temperatureState = 0.1, "CRITICAL"
    draw()
    draw()
    assert(#samples == 12 and samples[12] == "vehicle.clusterMatrixCritical", "matrix critical suppresses simultaneous warning")
    spec.engineAirSupplyLevel, temperatureState, highPressure, g_currentMission.time = 1, nil, true, 62000
    draw()
    draw()
    assert(#samples == 13 and samples[13] == "vehicle.clusterMatrixWarning", "pressure warning plays once")
    highPressure, spec.year, g_currentMission.time = false, 2016, 65000
    draw()
    spec.engineAirSupplyLevel = 0.1
    draw()
    assert(#samples == 14 and samples[14] == "vehicle.clusterFramedWarning", "2016 has its own warning tone")
    spec.engineAirSupplyLevel, spec.year, g_currentMission.time = 1, 2020, 70000
    draw()
    temperatureState = "WARNING"
    draw()
    assert(#samples == 15 and samples[15] == "vehicle.clusterFramedWarning")
    temperatureState, spec.engineTemperature = "CRITICAL", 112
    draw()
    draw()
    assert(#samples == 16 and samples[16] == "vehicle.clusterFramedCritical", "2020 plays one buzzer sequence for simultaneous faults")
    temperatureState, spec.engineTemperature, spec.year, g_currentMission.time = nil, 91, 2021, 75000
    draw()
    spec.engineAirSupplyLevel = 0.1
    draw()
    assert(#samples == 17 and samples[17] == "vehicle.warning", "2021 retains its standard sound")
    spec.engineAirSupplyLevel = nil
    -- Check both orders: a long crank outlasts the test, a fast start
    -- leaves a running engine waiting for the last frame of the sweep.
    local oldTime, starterLoop = g_time, false
    g_time = g_time or 0
    local oldManager, oldSamples = g_soundManager, spec.samples
    ADS_Audio = nil
    dofile("scripts/core/ADS_Audio.lua")
    spec.samples = {}
    for _, name in ipairs({"clusterBuzzer", "clusterDouble", "clusterWarning", "clusterColorWarning", "clusterMatrixWarning",
        "clusterFramedWarning", "clusterModernStartup", "starterCranking", "clusterColorCritical", "clusterPiezo"}) do
        spec.samples[name] = {name = name, loops = 1}
    end
    local loops
    g_soundManager = {
        getIsSamplePlaying = function(_, sample) return sample == spec.samples.starterCranking and starterLoop end,
        playSample = function(_, sample)
            samples[#samples + 1], loops = "vehicle." .. sample.name, sample.loops
        end
    }
    local beforeStart = #samples
    spec.year, motorState = 1994, 1; draw()
    motorState = 4; draw()
    g_time = g_time + ADS_Config.HUD.SEGMENT_CHECK_MS; draw()
    assert(#samples == beforeStart, "no automatic start confirmation before 1995")
    spec.year, motorState = 1995, 1; draw()
    spec.engineTemperature, motorState = 112, 4; draw()
    spec.engineTemperature, g_time = 91, g_time + ADS_Config.HUD.SEGMENT_CHECK_MS; draw()
    assert(#samples == beforeStart + 1 and samples[#samples] == "vehicle.clusterDouble" and loops == 1,
        "1995 fault sound replaces the start confirmation")
    for _, year in ipairs({1995, 1999, 2000, 2005, 2006, 2010, 2011, 2015, 2016, 2020, 2021}) do
        spec.year = year
        local before = #samples
        local expected = year < 2000 and "clusterDouble" or year < 2006 and "clusterWarning"
            or year < 2011 and "clusterColorWarning" or year < 2016 and "clusterMatrixWarning"
            or year <= 2020 and "clusterFramedWarning" or "clusterModernStartup"
        local function checkPair()
            assert(samples[#samples] == "vehicle." .. expected, "wrong startup sound for " .. year)
            assert(loops == (year < 2000 and 1 or 2), "exactly two pulses for " .. year)
            assert(spec.samples[expected].loops == 1, "normal warning count restored for " .. year)
        end
        local checkMs = year <= 2010 and ADS_Config.HUD.SEGMENT_CHECK_MS
            or math.ceil(ADS_Hud.DASHBOARD_ARC.startupSweepDuration) + 1
        motorState = 1; draw()
        if year <= 2010 then
            local load = hud.analogGauges[1]
            assert(load.value == 888 and load.digits[3].renderAlpha < 0.25)
            spec.instrumentsOff = true; draw()
            assert(not wasRendered(load.digits[1]) and not wasRendered(load.suffix))
            spec.instrumentsOff = false; draw()
        end
        motorState = 2; draw(); draw()
        if year <= 2010 then assert(hud.analogGauges[1].digits[1].renderAlpha == 1) end
        assert(#samples == before, "silent key-on for " .. year)
        local runningVoltage = spec.systemVoltageV
        motorState, spec.systemVoltageV = 3, 10.5; draw()
        spec.instrumentsOff = true; draw()
        spec.instrumentsOff = false; draw()
        g_time = g_time + checkMs; draw()
        motorState, spec.isCranking = 4, true; draw()
        spec.isCranking, starterLoop = false, true; draw()
        assert(#samples == before, "silent throughout cranking for " .. year)
        starterLoop, spec.systemVoltageV = false, runningVoltage; draw(); draw()
        assert(#samples == before + 1, "one confirmation after starter release for " .. year)
        checkPair()
        motorState = 2; draw()
        motorState = 4; draw()
        spec.instrumentsOff = true; draw()
        spec.instrumentsOff = false; draw()
        g_time = g_time + checkMs; draw()
        hud.dashboardStartState = nil; draw()
        assert(#samples == before + 1, "no repeat after stall, reboot or entry for " .. year)
        motorState = 1; draw()
        motorState = 3; draw()
        g_time = g_time + checkMs; draw()
        motorState = 1; draw()
        assert(#samples == before + 1, "cancelled start for " .. year)
        motorState = 4; draw()
        motorState = 2; draw()
        g_time = g_time + checkMs; draw()
        assert(#samples == before + 1, "stalled during self-test for " .. year)
        motorState = 1; draw()
        motorState = 4; draw()
        g_time = g_time + checkMs - 1; draw()
        assert(#samples == before + 1, "wait for the self-test on " .. year)
        g_time = g_time + 1; draw(); draw()
        assert(#samples == before + 2, "direct start on " .. year)
        checkPair()
        local caps = spec.adsVehicleCapabilities
        for _, kind in ipairs({"car", "carFillable", "truck"}) do
            spec.adsVehicleCapabilities = {resolvedVehicleType = kind}
            motorState = 1; draw()
            motorState = 2; draw()
            motorState = 4; draw()
            g_time = g_time + checkMs; draw()
            assert(#samples == before + (kind == "truck" and 3 or 2), kind .. " start confirmation " .. year)
        end
        checkPair()
        spec.adsVehicleCapabilities = caps
    end
    local oldCaps = spec.adsVehicleCapabilities
    -- The first running frame can still carry the starter load, even after
    -- a long crank outlasts the lamp check. The 1995 alarm and start share a sample.
    local oldVoltage = spec.systemVoltageV
    for _, year in ipairs({1987, 1990, 1995}) do
        local signal = year == 1987 and "vehicle.clusterBuzzer" or year == 1990 and "vehicle.clusterPiezo" or "vehicle.clusterDouble"
        for _, kind in ipairs({"car", "carFillable", "truck", "tractor"}) do
            spec.adsVehicleCapabilities = {resolvedVehicleType = kind}
            local before = #samples
            spec.year, motorState, spec.systemVoltageV = year, 1, 12.6; draw()
            motorState, spec.systemVoltageV = 3, 10.5; draw()
            g_time = g_time + ADS_Config.HUD.SEGMENT_CHECK_MS + 100; draw()
            motorState = 4; draw()
            assert(#samples == before, kind .. " starter voltage dip sounded on " .. year)
            g_time, spec.systemVoltageV = g_time + 250, 14.1; draw(); draw()
            local confirms = year == 1995 and (kind == "truck" or kind == "tractor")
            assert(#samples == before + (confirms and 1 or 0) and (not confirms or samples[#samples] == signal),
                kind .. " start confirmation after voltage recovery on " .. year)
            before = #samples
            spec.systemVoltageV = 11.8; draw(); draw()
            assert(#samples == before + 1 and samples[#samples] == signal, "a new dip after recovery sounds once")

            before = #samples
            motorState = 1; draw()
            motorState = 4; draw()
            g_time = g_time + ADS_Config.ELECTRICAL.START_GATE_MS - 1; draw()
            assert(#samples == before, "no premature voltage alarm or success tone")
            g_time = g_time + 1; draw(); draw()
            assert(#samples == before + 1 and samples[#samples] == signal, "persistent undervoltage sounds once")
            spec.systemVoltageV = 14.1; draw()
            assert(#samples == before + 1, "no success tone after a voltage alarm")
        end
    end
    spec.adsVehicleCapabilities = {resolvedVehicleType = "car"}
    spec.year, motorState, spec.systemVoltageV = 1987, 3, 10.5; draw()
    local beforeOil = #samples
    serverOilPressure(0)
    motorState = 4; draw()
    assert(#samples == beforeOil + 1 and samples[#samples] == "vehicle.clusterBuzzer" and hud.buzzerFaults.oil,
        "a pressure fault still sounds during starter voltage recovery")
    serverOilPressure(1)
    spec.systemVoltageV = oldVoltage
    spec.year, motorState = 2006, 1
    draw()
    local countBeforeFault = #samples
    serverOilPressure(0)
    motorState, g_currentMission.time = 4, 85000
    draw()
    assert(#samples == countBeforeFault + 1 and samples[#samples] == "vehicle.clusterColorCritical",
        "a real pressure fault replaces the start confirmation")
    serverOilPressure(1)
    g_time = g_time + ADS_Config.HUD.SEGMENT_CHECK_MS; draw()
    assert(#samples == countBeforeFault + 1, "no delayed success tone after an alarm")
    spec.adsVehicleCapabilities = oldCaps
    g_time, g_soundManager, spec.samples = oldTime, oldManager, oldSamples
    spec.year, spec.isYearKnown, ADS_Audio = 2020, nil, previousAudio
end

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
    local bottom, top, cardAlpha
    local iconPath, button, textLookup = nil, {}, g_i18n.getText
    g_i18n.getText = function(_, key)
        assert(key == "ads_notification_confirm")
        return "Got it"
    end
    hud.getActivityIcon = function(_, path)
        iconPath = path
        return overlay(path)
    end
    hud.drawPanelBackground = function(_, _, x, y, w, height, color, _, inset)
        if height > hud:scalePixelToScreenHeight(40) then
            if not inset then bottom, top, cardAlpha = y, y + height, color[4] end
        elseif inset then
            button.x, button.y, button.color = x + w / 2, y + height / 2, color
        end
    end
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
    do
        local fallback, old = 0, g_currentMission.showBlinkingWarning
        g_currentMission.showBlinkingWarning = function() fallback = fallback + 1 end
        ADS_Hud.showToolNotice("Blocked", 2200)
        assert(panel.isPersistent and panel.text == message and fallback == 0 and hud.centerWarnings[1].text == "Blocked",
            "tool feedback cannot discard a tutorial or trigger vanilla blinking")
        local dedicated = g_isDedicatedServer
        g_isDedicatedServer = true
        ADS_Hud.showToolNotice("Stopped", 2200, "stopped")
        g_isDedicatedServer = dedicated
        assert(panel.text == message and fallback == 0 and #hud.centerWarnings == 1, "a dedicated host must not dispatch tool feedback")
        hud.centerWarnings = nil
        g_currentMission.showBlinkingWarning = old
    end
    g_time = g_time + 200
    local first = drawNotice()
    assert(widthChecks > 0 and first:find("title This is a title", 1, true) and first:find("body one", 1, true))
    assert(iconPath == "images/icons/mod/hudInfo.dds" and texts[#texts].text == "Got it")
    local binding = g_inputBinding
    g_inputBinding = {getShowMouseCursor = function() return true end}
    panel.mouseX, panel.mouseY = button.x, button.y
    drawNotice()
    assert(button.color[1] == 0.64 and button.color[2] == 0.77, "hover highlights the confirmation button")
    panel.mouseX, panel.mouseY = nil, nil
    g_inputBinding = binding
    local center = panel.y + 0.018
    assert(math.abs((bottom + top) * 0.5 - center) < 1 / g_screenHeight, "short hints keep their usual position")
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
    assert(drawNotice() == "", "the entrance starts at zero opacity")
    g_time = g_time + ADS_Config.HUD.NOTIFICATION_FADE_IN_MS
    assert(drawNotice() == "body other message|title Got it", "a replacement without a title has no stale lines")
    assert(hud:closePersistentNotification() and not hud:hasClosableNotification())
    local deadline = panel.endTime
    g_time = g_time + ADS_Config.HUD.NOTIFICATION_FADE_OUT_MS / 2
    assert(drawNotice() ~= "" and texts[1].color[4] == 0.5 and widthChecks == 0)
    hud:clearNotification()
    assert(not hud:closePersistentNotification() and panel.endTime == deadline, "closing twice never restarts the exit")
    g_time = deadline
    assert(drawNotice() == "" and not panel.isVisible)
    assert(hud:setNotification(message, 10, "New title"))
    g_time = g_time + 5
    assert(drawNotice():find("title New title", 1, true))
    g_time = panel.endTime
    assert(drawNotice() == "" and not panel.isVisible and widthChecks == 0, "expiry still precedes layout")

    -- A long translation must lift the whole panel, including the close prompt.
    local glyph = overlay("close")
    glyph.setKeyboardGlyphColor = function(self, ink, bg) self.keyAlpha, self.bgAlpha = ink[4], bg[4] end
    glyph.setButtonGlyphColor = function(self, color) self.buttonColor = color end
    glyph.getGlyphWidth = function() return hud:scalePixelToScreenWidth(panel.closeGlyphSize) end
    glyph.draw = function() end
    hud.getNotificationCloseGlyph = function() return glyph end
    g_hudAnchorBottom = 0.04
    assert(hud:setNotification(string.rep(message .. " ", 6), 0, "Self-service maintenance"))
    g_time = g_time + ADS_Config.HUD.NOTIFICATION_FADE_IN_MS / 2
    drawNotice()
    assert(cardAlpha == 0.5 and glyph.keyAlpha == 0.5 and glyph.bgAlpha == 0.5 and glyph.buttonColor[4] == 0.5)
    assert(texts[1].color[4] == 0.5 and texts[#texts].color[4] == 0.5, "title and footer fade with the panel")
    g_time = g_time + ADS_Config.HUD.NOTIFICATION_FADE_IN_MS / 2
    drawNotice()
    assert(cardAlpha == 1 and glyph.keyAlpha == 1 and glyph.buttonColor[4] == 1)
    assert(math.abs(bottom - g_hudAnchorBottom) < 1 / g_screenHeight and top < 1, "long hints stop at the HUD margin")
    assert(glyph.y >= bottom and texts[#texts].text == "Got it" and texts[#texts].y > bottom)
    assert(texts[1].y < top and texts[#texts - 1].y > glyph.y, "title and body move with the panel")
    -- Vehicle entry can happen before or after a tutorial appears. Let the native
    -- label fade and move without rewrapping the tutorial or detaching its footer.
    do
        local native = g_currentMission.hud
        local name = {text = "CASE IH IH 955", visible = false, alpha = 1, screenTextSize = 0.036,
            x = 0.5, y = 0.025, textAlignment = RenderText.ALIGN_CENTER}
        function name:getVisible() return self.visible end
        function name:getAlpha() return self.alpha end
        function name:getPosition() return self.x, self.y end
        function name:getDimension() return 0.18, 0.030 end
        native.vehicleNameDisplay, native.currentVehicleName, native.vehicleNameTextTime = name, name.text, 3000
        scale, panel.width, hud.text.normalSize = 1, 410, 0.010
        g_time = g_time + 200
        drawNotice()
        assert(math.abs(panel.layout.width - hud:scalePixelToScreenWidth(490)) < 1e-6,
            "long tutorial gets more width before growing taller")
        local base, footer, key, heading = bottom, button.y, glyph.y, texts[1].y
        local px = 1 / g_screenHeight
        assert(math.abs(base - g_hudAnchorBottom) < px, "a hidden label reserves no space despite its timer")
        name.visible, name.alpha = true, 0
        drawNotice()
        assert(bottom == base, "a transparent label is not an obstruction")
        name.alpha, name.x = 0.5, 0.12
        drawNotice()
        assert(bottom == base, "a label to the side leaves centre notifications alone")
        name.x = 0.5
        name.y = 0.85
        drawNotice()
        assert(bottom == base, "a vehicle label relocated above the card does not push it up")
        name.y = 0.025
        native.contextActionDisplay = {getVisible = function() return true end}
        drawNotice()
        assert(bottom == base, "a suppressed vehicle name reserves no space")
        native.contextActionDisplay = nil
        drawNotice()
        local raised = bottom
        assert(raised >= name.y + name.screenTextSize + 9 * px and top < 1 and widthChecks == 0,
            "clear the visible vehicle name without reflow")
        assert(math.abs(button.y - footer - (raised - base)) < 2 * px
            and math.abs(glyph.y - key - (raised - base)) < 2 * px
            and math.abs(texts[1].y - heading - (raised - base)) < 2 * px, "the entire card moves together")
        name.visible = false
        g_time = g_time + 80
        drawNotice()
        assert(bottom > base and bottom < raised, "settle smoothly as the vehicle name disappears")
        g_time = g_time + 100
        drawNotice()
        assert(bottom == base and widthChecks == 0, "return to the original anchor after the fade")
        native.vehicleNameDisplay = nil
        drawNotice()
        assert(bottom > base, "an active native name timer is a fallback when the display is unavailable")
        native.vehicleNameTextTime = 0
        g_time = g_time + 200
        drawNotice()
        assert(bottom == base, "an expired timer cannot keep a notification raised")
        native.currentVehicleName, native.vehicleNameTextTime = nil, nil
        native.vehicleNameDisplay, name.visible = name, true
        drawNotice()
        assert(bottom == raised, "switching vehicles can raise the same hint again")
        for _, factor in ipairs({0.85, 1.25, 1.5}) do
            scale = factor
            name.screenTextSize = hud:scalePixelToScreenHeight(36)
            assert(hud:setNotification(string.rep(message .. " ", 6), 0, "Urgent Lubrication Required"))
            g_time = g_time + 200
            drawNotice()
            local minY = name.y + name.screenTextSize + hud:scalePixelToScreenHeight(10)
            assert(bottom >= minY - px and top < 1 and button.y > bottom,
                "entry label and confirmation fit together at UI scale " .. factor)
        end
        scale = 1
        assert(hud:closePersistentNotification())
        g_time = panel.endTime
        drawNotice()
        assert(hud:setNotification("Short", 1000))
        g_time = g_time + 200
        drawNotice()
        assert(math.abs((bottom + top) * 0.5 - center) < px, "a short new message already clears the name")
        native.vehicleNameDisplay = nil
    end
    g_hudAnchorBottom = nil
    panel.width, scale = 410, 1
    ADS_Hud.showToolNotice("Blocked", 1000)
    assert(not panel.isPersistent and panel.kind == "warning" and panel.text == "Blocked")
    g_time = g_time + 200
    ADS_Hud.showToolNotice("Blocked", 1000)
    assert(panel.endTime == g_time + 800, "the held tool cannot restart the same visible warning")
    drawNotice()
    assert(iconPath:find("workshop_status_attention.dds", 1, true) and #texts == 1)
    assert(math.abs(panel.layout.width - hud:scalePixelToScreenWidth(410)) < 1e-6, "short notices stay compact")
    assert(math.abs((bottom + top) * 0.5 - center) < 1 / g_screenHeight, "a long hint does not move later notifications")
    g_time = panel.endTime - ADS_Config.HUD.NOTIFICATION_FADE_OUT_MS / 2
    drawNotice()
    assert(cardAlpha == 0.5 and texts[1].color[4] == 0.5, "automatic fade fits inside the original duration")
    ADS_Hud.showToolNotice("Stopped", 3000, "stopped")
    g_time = g_time + ADS_Config.HUD.NOTIFICATION_FADE_IN_MS / 2
    drawNotice()
    assert(iconPath:find("workshop_status_fault.dds", 1, true))
    hud:clearNotification()
    drawNotice()
    assert(cardAlpha == 0.5, "closing during the entrance must not flash to full opacity")
    g_time = g_time + ADS_Config.HUD.NOTIFICATION_FADE_OUT_MS / 4
    drawNotice()
    assert(cardAlpha > 0 and cardAlpha < 0.5, "partial entrance reverses smoothly")
    do
        local oldInput, oldGui, oldPad = Input, g_gui, hud.getNotificationGamepadState
        local mouse, pad = false, false
        Input = {MOUSE_BUTTON_LEFT = 1, isMouseButtonPressed = function() return mouse end}
        g_gui = nil
        hud.getNotificationGamepadState = function() return pad end
        for i = 1, 2 do
            assert(hud:setNotification("Message", 0, "Tutorial"))
            g_time = g_time + ADS_Config.HUD.NOTIFICATION_FADE_IN_MS
            mouse, pad = i == 1, i == 2
            hud:updateNotificationMouseInput()
            assert(not hud:hasClosableNotification() and panel.endTime == g_time + ADS_Config.HUD.NOTIFICATION_FADE_OUT_MS,
                "mouse and gamepad dismiss immediately while the card fades out")
            mouse, pad = false, false
            hud:updateNotificationMouseInput()
            g_time = panel.endTime
            assert(drawNotice() == "" and not panel.isVisible)
        end
        Input, g_gui, hud.getNotificationGamepadState = oldInput, oldGui, oldPad
    end
    assert(hud:setNotification("  Уровень\nмасла  ", 0, "  Проверка\tмасла "))
    assert(panel.text == "Уровень масла" and panel.title == "Проверка масла")
    -- Run the actual draw order. A previous frame's panel must never reserve
    -- space on its own, and the footer follows the same motion as the text.
    do
        local native = g_currentMission.hud
        local held, occupied = false, 0
        g_i18n.getText = function(_, key) return key == "ads_notification_confirm" and "Got it" or key end
        local function noop() end
        hud.vehicle, native.isVisible = nil, true
        ADS_DebugPanel.getIsCursorActive, ADS_DebugPanel.draw = function() return true end, noop
        hud.drawCanisterPour = noop
        g_gui = {getIsGuiVisible = function() return false end}
        g_localPlayer = {getHeldHandTool = function() return held and {} or nil end, getIsInVehicle = function() return false end}
        adsCanisterHandTool = {getHeldSupply = function(tool) if tool then return "canister", 6.4, 10, 1 end end}
        g_fillTypeManager = {getFillTypeByIndex = function() return {title = "Oil"} end}
        native.infoDisplay = {getDisplayHeight = function() return occupied end}
        g_hudAnchorBottom, g_hudAnchorRight = 0.02, 0.98
        local function frame(ms)
            g_time, texts = g_time + ms, {}
            hud:draw()
            return bottom
        end
        local px = 1 / g_screenHeight
        scale = 1
        assert(hud:setNotification(string.rep(message .. " ", 4), 0, "Inspection"))
        local base = frame(200)
        local footer, key, cached = button.y, glyph.y, panel.layout
        hud.fieldInspectionActivityTitle, hud.fieldInspectionActivityProgress = "Inspect", 0
        local raised = frame(16)
        assert(math.abs(raised - (0.02 + (90 + 57 + 12) * px)) < 2 * px, "clear inspection on its first frame")
        assert(math.abs(button.y - footer - raised + base) < 2 * px and math.abs(glyph.y - key - raised + base) < 2 * px)
        hud.fieldInspectionActivityProgress = 0.65
        assert(frame(16) == raised and panel.layout == cached, "progress does not restart motion or rewrap a hint")
        hud.fieldInspectionActivityProgress = nil
        local mid = frame(90)
        assert(mid > base and mid < raised and frame(90) == base, "return to the anchor in 180 ms")
        hud.handActivity = {title = "Repair", progress = 0.45}
        assert(frame(16) == raised, "hand work reserves the same area")
        hud.handActivity = nil
        assert(frame(60) < raised)
        hud.fieldInspectionActivityProgress = 0.8
        assert(frame(16) == raised, "a new job interrupts the return without covering its progress")
        hud.fieldInspectionActivityProgress = nil
        held = true
        frame(16)
        assert(frame(200) == base, "a supply to the side leaves the hint at its anchor")

        -- Reproduce a 5:4 screen at a large interface scale.
        g_screenWidth, g_screenHeight, scale = 1280, 1024, 1.5
        hud.scalePixelToScreenWidth = function(_, v) return v * scale * g_screenHeight / (1080 * g_screenWidth) end
        getTextWidth = function(size, text) return size * #text * 0.5 * g_screenHeight / g_screenWidth end
        local gap = hud:scalePixelToScreenHeight(12)
        frame(16)
        assert(bottom >= hud.heldSupply.top + gap - 1 / g_screenHeight, "a wide hint must clear the held canister")
        occupied = 0.12
        hud.handActivity = {title = "Repair", progress = 0.5}
        frame(16)
        assert(hud.heldSupply.bottom >= hud.workBounds.top + gap - 1 / g_screenHeight)
        assert(bottom >= hud.heldSupply.top + gap - 1 / g_screenHeight and top <= 1, "all three panels fit")
        held, hud.handActivity = false, nil
        frame(16)
        frame(200)
        assert(not hud.heldSupply and not hud.workBounds.top)
        hud.drawCanisterPour = function(self)
            self:drawActivityPanel("Oil", 0.5, "oil", false, nil,
                {source = {label = "Canister", fraction = 0.64, valueText = "6.4 L", color = {1, 1, 1, 1}}})
        end
        assert(hud:setNotification(string.rep(message .. " ", 12), 0, "Long translation"))
        frame(200)
        assert(top < 1 and bottom >= hud.workBounds.top + gap - 1 / g_screenHeight, "fit long translations above the source row")
        local wide = panel.layout
        assert(wide.width > hud:scalePixelToScreenWidth(490), "use extra width only when vertical room runs out")
        frame(16)
        assert(wide == panel.layout, "a tall translated hint must not reflow each frame")
        local high = bottom
        hud.drawCanisterPour = noop
        hud.handActivity = {title = "Repair", progress = 0.55}
        frame(60)
        assert(bottom < high and bottom > hud.workBounds.top + gap, "ease down towards a shorter job")
        frame(120)
        assert(math.abs(bottom - hud.workBounds.top - gap) < 1 / g_screenHeight)
    end
    g_i18n.getText = textLookup
end

print("ADS dashboard layout, inline readings, units, visibility and shared warnings passed")

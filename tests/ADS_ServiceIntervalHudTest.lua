-- The interval layout stays fixed across service warnings, ignition checks,
-- overdue reminders and IOT scaling. SERVICE moves into the status panel.
unpack = table.unpack or unpack
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
g_currentModDirectory = ""
HUDDisplay = {}
function Class() return {} end
Vehicle = {showInfo = function() end}
SpeedMeterDisplay = {draw = function() end}
InputHelpDisplay = {drawInputHelpElement = function() end}
Utils = {appendedFunction = function(first) return first end,
    overwrittenFunction = function(first) return first end}
RenderText = {ALIGN_LEFT = 0, ALIGN_CENTER = 1, ALIGN_RIGHT = 2,
    VERTICAL_ALIGN_BOTTOM = 0, VERTICAL_ALIGN_TOP = 1}
g_screenHeight = 1000
g_screenWidth = 1600
GameSettings = {SETTING = {USE_FAHRENHEIT = 1}}
g_gameSettings = {getValue = function() return false end}
local texts, bars, color, bold, measurements = {}, {}, {}, false, 0
function setTextAlignment() end
function setTextVerticalAlignment() end
function setTextColor(...) color = {...} end
function setTextBold(value) bold = value end
function getTextWidth(size, text)
    measurements = measurements + 1
    return size * #text * (bold and 0.55 or 0.5)
end
function renderText(x, y, size, text)
    texts[#texts + 1] = {x = x, y = y, size = size, text = text, color = color, bold = bold}
end
function drawFilledRect(x, y, width, height, ...)
    bars[#bars + 1] = {x = x, y = y, width = width, height = height, color = {...}}
end
local hourUnit = "h"
g_i18n = {getText = function(_, key) assert(key == "ads_ws_hours_unit"); return hourUnit end}
AdvancedDamageSystem = {
    TRANSMISSION_TYPES = {MANUAL = 1},
    hasCVTAddon = function() return false end,
    hasCVTTransmission = function() return false end,
    getIsElectricVehicle = function() return true end
}
ADS_VehicleProfile = {getTransmissionType = function() return 1 end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Units.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehiclePerformance.lua")
dofile("gui/hud/ADS_Hud.lua")

MotorState = {ON = 4}
local elapsed, interval, motorState, serviceActive = 3.6, 5, 4, false
local lampRenders, blinkOff = 0, false
local vehicle = {spec_AdvancedDamageSystem = {year = 2020, engineTemperature = 80,
    transmissionTemperature = 80, activeIndicators = {service = {
        color = ADS_VehiclePerformance.COLORS.WARNING,
        switchOn = function() return serviceActive end,
        switchOff = function() return not serviceActive end}}},
    getIsADSExcluded = function() return false end,
    getMotorState = function() return motorState end,
    getServiceIntervalElapsedHours = function() return elapsed end,
    getServiceInterval = function() return interval end}
local meter = {speedBg = {getPosition = function() return 0.4, 0.1 end},
    speedGaugeCenterOffsetX = 0.1, speedGaugeCenterOffsetY = 0.15,
    speedTextOffsetX = 0.012, speedTextOffsetY = 0.013}
g_currentMission = {hud = {speedMeter = meter}, missionInfo = {timeScale = 1}}
local hud = setmetatable({vehicle = vehicle, indicators = {}}, {__index = ADS_Hud})
local statusId
function hud:drawDashboardStatus(_, id) statusId = id end
function hud:scalePixelToScreenWidth(value) return value / 1000 end
function hud:scalePixelToScreenHeight(value) return value / 1000 end
function hud:scalePixelValuesToScreenVector(x, y) return x / 1000, y / 1000 end
function hud:syncIndicatorActivation() end
function hud:applyIndicatorBlink(_, target) return blinkOff and ADS_VehiclePerformance.COLORS.DEFAULT or target end
for _, name in ipairs({"engine", "transmission", "brakes", "battery", "coolant", "warning", "service", "oil"}) do
    local icon = {setPosition = function() end, setVisible = function() end, setColor = function() end,
        render = function() if name == "service" then lampRenders = lampRenders + 1 end end}
    hud.indicators[name] = {name = name, year = name == "service" and 1970 or 1900,
        icon = icon, offsetX = 0, offsetY = 0}
end
local function near(actual, expected)
    assert(math.abs(actual - expected) < 0.000001, tostring(actual) .. " ~= " .. tostring(expected))
end
local function sameColor(actual, expected)
    for index = 1, 4 do near(actual[index], expected[index]) end
end
local glyphs, overlays, deletes, frames = {}, 0, 0, 0
local glyphUVs, glyphLayouts = 0, 0
GuiUtils = {getUVs = function(rect) return rect end}
Overlay = {new = function(path)
    local frame = path == "images/textures/ui/serviceBezels.dds"
    assert(frame or path == "images/textures/ui/matrixReadings.dds")
    overlays = overlays + 1
    return {
        setUVs = function(self, uvs)
            if not frame then glyphUVs = glyphUVs + 1 end
            self.uvs = uvs
        end,
        setDimension = function(self, width, height)
            if not frame then glyphLayouts = glyphLayouts + 1 end
            self.width, self.height = width, height
        end,
        setPosition = function(self, x, y) self.x, self.y = x, y end,
        setColor = function(self, ...) self.color = {...} end,
        render = function(self)
            if frame then
                frames = frames + 1
                assert(#texts == 0 and #bars == 0 and #glyphs == 0, "bezel is behind the reading and track")
                return
            end
            glyphs[#glyphs + 1] = {x = self.x, y = self.y, width = self.width, height = self.height,
                color = self.color, uvs = self.uvs}
        end,
        delete = function(self)
            assert(not self.deleted, "each overlay is released once")
            self.deleted = true
            deletes = deletes + 1
        end
    }
end}

local function draw()
    texts, bars, lampRenders = {}, {}, 0
    hud:drawDashboard()
    near(meter.speedTextSize, 0.043)
    near(meter.speedGaugeCenterOffsetX, 0.1)
    near(meter.speedGaugeCenterOffsetY, 0.15)
    near(meter.speedTextOffsetX, 0.012)
    near(meter.speedTextOffsetY, 0.013)
end
local function checkLarge()
    assert(lampRenders == 0 and #texts == 2 and #bars >= 1, "service always leaves the interval layout unchanged")
    assert(texts[1].size > texts[2].size and texts[1].bold and not texts[2].bold)
    near(texts[1].y, texts[2].y)
    assert(bars[1].y + bars[1].height < texts[1].y, "bar stays below the hours")
    local rightEdge = texts[2].x + texts[2].size * #texts[2].text * 0.5
    assert(texts[1].x >= bars[1].x - 0.000001 and rightEdge <= bars[1].x + bars[1].width + 0.000001,
        "both values fit between the tachometer labels")
    near((texts[1].x + rightEdge) * 0.5, 0.5)
end
draw()
checkLarge()
assert(texts[1].text == "3.6" and texts[2].text == " / 5 h")
sameColor(texts[1].color, {1, 1, 1, 1})
sameColor(bars[2].color, ADS_Hud.COLOR_GAME_GREEN)
near(bars[2].width / bars[1].width, 0.72)
local previousMeasurements = measurements
draw()
assert(measurements == previousMeasurements, "text geometry is reused between frames")

elapsed = 4.5
draw()
checkLarge()
sameColor(texts[1].color, ADS_VehiclePerformance.COLORS.WARNING)
sameColor(bars[2].color, ADS_VehiclePerformance.COLORS.WARNING)
elapsed = 5.1
draw()
checkLarge()
assert(statusId == "service", "overdue service appears in the status panel")
sameColor(texts[1].color, ADS_VehiclePerformance.COLORS.CRITICAL)

-- Service warnings retain both the interval layout and their priority while blinking.
elapsed, serviceActive, blinkOff = 1, true, true
draw()
checkLarge()
assert(statusId == "service", "dark blink phase retains SERVICE in the panel")
serviceActive, blinkOff, motorState = false, false, 2
draw()
checkLarge()
motorState = 3
draw()
checkLarge()
-- Ignition alone must not light SERVICE; genuine warnings still show at startup.
serviceActive, motorState = true, 2
draw()
checkLarge()
serviceActive, elapsed, motorState = false, 5.1, 3
draw()
checkLarge()
near(bars[2].width / bars[1].width, 1)
sameColor(texts[1].color, ADS_VehiclePerformance.COLORS.CRITICAL)
motorState, elapsed = 1, 5.1
draw()
checkLarge()
near(texts[1].color[4], 0.70)
sameColor(bars[2].color, ADS_VehiclePerformance.COLORS.CRITICAL)
sameColor(texts[2].color, ADS_Hud.SERVICE_INTERVAL_READOUT.secondaryColor)
vehicle.spec_AdvancedDamageSystem.instrumentsOff = true
draw()
assert(#texts == 0 and #bars == 0, "an unpowered service display cannot report a false reset")
vehicle.spec_AdvancedDamageSystem.instrumentsOff = false

motorState, elapsed = 4, 0
draw()
checkLarge()
assert(#bars == 1, "fresh interval has an empty bar")
g_modIsLoaded = {FS25_ingameTimeOperatingHours = true}
g_currentMission.missionInfo.timeScale, elapsed = 360, 3.6
draw()
checkLarge()
assert(texts[1].text == "1296.0" and texts[2].text == " / 1800 h")
near(bars[2].width / bars[1].width, 0.72)
local oldGeometry = hud.serviceIntervalReadoutGeometry
hud.scalePixelToScreenWidth = function(_, value) return value / 1500 end
draw()
checkLarge()
assert(hud.serviceIntervalReadoutGeometry ~= oldGeometry, "HUD rescaling updates text fitting")

local previousFrames = frames
interval = 0
draw()
assert(frames == previousFrames, "no empty bezel when service intervals are disabled")
assert(#texts == 0 and #bars == 0, "disabled interval has no readout")
interval, vehicle.spec_AdvancedDamageSystem.year = 5, 1960
draw()
assert(#texts == 0 and #bars == 0, "vehicles without the service lamp keep their old visibility rules")

AdvancedDamageSystem.getIsElectricVehicle = function() return false end
vehicle.spec_AdvancedDamageSystem.isYearKnown = true
for _, year in ipairs({2016, 2020, 2021}) do
    vehicle.spec_AdvancedDamageSystem.year = year
    local before = frames
    texts, bars = {}, {}
    hud:drawServiceIntervalReadout(0.5, 0.25, 3.6, 5, 1)
    assert(#texts == 2 and #glyphs == 0 and #bars == 2)
    near(texts[1].size / texts[2].size, 13.3 / 7.7)
    checkLarge()
    if year == 2021 then
        assert(frames == before, "the modern dashboard has an unboxed service readout even on the stock dial")
    else
        local frame = hud.serviceHousing
        assert(frames == before + 1 and frame.styleIndex == ADS_Config.DASHBOARD_INDEX.framed)
        near(frame.x + frame.width * 0.5, 0.5)
        assert(frame.x < bars[1].x and frame.x + frame.width > bars[1].x + bars[1].width)
        assert(frame.y < bars[1].y and frame.y + frame.height > texts[1].y)
    end
    near(bars[#bars].width / bars[#bars - 1].width, 0.72)
end
vehicle.spec_AdvancedDamageSystem.year = 2011
texts, bars = {}, {}
hud:drawServiceIntervalReadout(0.5, 0.25, 3.6, 5, 0.7)
assert(#glyphs == 6 and #texts == 0 and #bars == 2 and overlays == 7,
    "matrix interval draws six visible glyphs, a dark inset, a track and a fill")
sameColor(glyphs[1].color, {1, 1, 1, 0.7})
sameColor(bars[2].color, ADS_Hud.COLOR_GAME_GREEN)
near(bars[2].width / bars[1].width, 0.72)
near((glyphs[1].x + glyphs[6].x + glyphs[6].width) * 0.5, 0.5)
assert(bars[1].y + bars[1].height < glyphs[1].y, "matrix track stays under the glyphs")
glyphs, bars = {}, {}
hud:drawServiceIntervalReadout(0.5, 0.25, 3.6, 5, 1)
assert(#glyphs == 6 and overlays == 7 and glyphUVs == 6 and glyphLayouts == 6,
    "a change of opacity draws every digit without rebuilding its layout")
sameColor(glyphs[6].color, {1, 1, 1, 1})

vehicle.spec_AdvancedDamageSystem.year = 2015
hourUnit, glyphs, texts, bars = "ч", {}, {}, {}
hud:drawServiceIntervalReadout(0.5, 0.25, 1296, 1800, 1)
assert(#glyphs == 11 and #texts == 1 and texts[1].text == " ч", "localized unit stays visible with matrix digits")
assert(glyphs[1].x > bars[1].x and texts[1].x + getTextWidth(texts[1].size, texts[1].text)
    < bars[1].x + bars[1].width, "long interval fits inside the inset")
assert(overlays == 12 and hud.serviceHousing.styleIndex == ADS_Config.DASHBOARD_INDEX.matrix,
    "a longer interval only adds the five missing glyph slots")

glyphs = {}
assert(hud:drawMatrixText("-6,5°F", 0.5, 0.25, 0.01, {1, 1, 1}, RenderText.ALIGN_RIGHT, 1, 0.012))
assert(#glyphs == 6, "degree signs and punctuation occupy one glyph each")
for _, glyph in ipairs(glyphs) do near(glyph.height * g_screenHeight, 9) end
near(glyphs[1].x * g_screenWidth, 800 - 19)
near(glyphs[6].x + glyphs[6].width, 0.5)
assert(not hud:drawMatrixText("6" .. string.char(194), 0.5, 0.25, 0.01, {1, 1, 1}, RenderText.ALIGN_CENTER)
    and #glyphs == 6, "unsupported text falls back before drawing any characters")
local previousUVs, previousCount = glyphUVs, overlays
glyphs = {}
hud:drawMatrixText("-6,4°F", 0.5, 0.25, 0.01, {1, 1, 1}, RenderText.ALIGN_RIGHT, 1, 0.012)
assert(glyphUVs == previousUVs + 1 and #glyphs == 6, "one changed digit updates one atlas region")
glyphs = {}
hud:drawMatrixText("1", 0.5, 0.25, 0.01, {1, 0, 0}, RenderText.ALIGN_RIGHT)
assert(#glyphs == 1, "shorter readings hide the old trailing glyphs")
glyphs = {}
hud:drawMatrixText("-6,4°F", 0.6, 0.25, 0.01, {1, 0, 0}, RenderText.ALIGN_RIGHT, 1, 0.02)
assert(overlays == previousCount and #glyphs == 6)
assert(glyphs[1].x >= 0.6 - 0.02, "condensed text stays inside the window")
near(glyphs[6].x + glyphs[6].width, 0.6)
sameColor(glyphs[6].color, {1, 0, 0, 1})
-- A two-pixel dot pitch survives only if the glyph starts on a pixel edge.
-- Switch resolutions on the same HUD and exercise both normal and narrow banks.
for _, sample in ipairs({
    {720, 5, 3}, {1080, 9, 5, 3}, {1440, 13, 9, 5}, {2160, 20, 14, 9}
}) do
    g_screenHeight, g_screenWidth = sample[1], sample[1] * 16 / 9
    for _, width in ipairs({sample[3], sample[4]}) do
        glyphs = {}
        local limit = (width * 2 + 1) / g_screenWidth
        assert(hud:drawMatrixText("88", 0.5013, 0.2473, 9 / 1080, {1, 1, 1}, RenderText.ALIGN_CENTER, 1, limit))
        assert(#glyphs == 2 and overlays == previousCount)
        for _, glyph in ipairs(glyphs) do
            near(glyph.x * g_screenWidth, math.floor(glyph.x * g_screenWidth + 0.5))
            near(glyph.y * g_screenHeight, math.floor(glyph.y * g_screenHeight + 0.5))
            near(glyph.width * g_screenWidth, width)
            near(glyph.height * g_screenHeight, sample[2])
            assert(glyph.uvs[3] == width and glyph.uvs[4] == sample[2], "no resampling of the dot mask")
        end
        near((glyphs[2].x - glyphs[1].x - glyphs[1].width) * g_screenWidth, 1)
    end
end
hud:releaseDashboardInstruments()
assert(deletes == overlays and not hud.serviceHousing and not hud.matrixLines,
    "all glyph slots and the bezel are released with the HUD")
print("ADS service interval HUD tests passed")

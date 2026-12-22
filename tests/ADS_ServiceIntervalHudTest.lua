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
RenderText = {ALIGN_LEFT = 0, ALIGN_CENTER = 1, VERTICAL_ALIGN_BOTTOM = 0, VERTICAL_ALIGN_TOP = 1}
g_screenHeight = 1000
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
g_i18n = {getText = function(_, key) assert(key == "ads_ws_hours_unit"); return "h" end}
ADS_VehiclePerformance = {COLORS = {
    DEFAULT = {0.1, 0.1, 0.1, 1}, WARNING = {1, 0.7, 0, 1}, CRITICAL = {1, 0, 0, 1}, COOL = {0, 0, 1, 1}}}
AdvancedDamageSystem = {
    TRANSMISSION_TYPES = {MANUAL = 1},
    hasCVTAddon = function() return false end,
    hasCVTTransmission = function() return false end,
    getIsElectricVehicle = function() return true end
}
ADS_VehicleProfile = {getTransmissionType = function() return 1 end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("gui/hud/ADS_Hud.lua")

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
assert(texts[1].text == "0.0" and #bars == 1, "unpowered service display has no live hours or progress")
near(texts[1].color[4], 0.20)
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

interval = 0
draw()
assert(#texts == 0 and #bars == 0, "disabled interval has no readout")
interval, vehicle.spec_AdvancedDamageSystem.year = 5, 1960
draw()
assert(#texts == 0 and #bars == 0, "vehicles without the service lamp keep their old visibility rules")
print("ADS service interval HUD tests passed")

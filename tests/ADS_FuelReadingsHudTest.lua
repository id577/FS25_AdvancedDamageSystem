-- Exercise the shared vanilla bar with fuel/DEF before and after damage,
-- column shifts, vehicle switches and formatting inside the reserved slot.
unpack = table.unpack or unpack
g_currentModDirectory = ""
HUDDisplay = {}
function Class() return {} end
Vehicle = {showInfo = function() end}
InputHelpDisplay = {drawInputHelpElement = function() end}
Utils = {appendedFunction = function(first) return first end,
    overwrittenFunction = function(first) return first end}
RenderText = {ALIGN_CENTER = 1, ALIGN_LEFT = 0, VERTICAL_ALIGN_BOTTOM = 0, VERTICAL_ALIGN_TOP = 1}
g_screenHeight = 1080
local textDraws, barDraws, iconDraws, separators = {}, {}, 0, 0
local separatorDraws = {}
local measuredHeights = 0
local bold = false
local textColor
function setTextAlignment() end
function setTextVerticalAlignment() end
function setTextColor(...) textColor = {...} end
function setTextBold(value) bold = value end
function getTextWidth(size, text) return size * #text * (bold and 0.55 or 0.5) end
function getTextHeight(size)
    measuredHeights = measuredHeights + 1
    return size * 0.75
end
function renderText(x, y, size, text)
    assert(getTextWidth(size, text) <= 0.026001, "readout stays within reserved column")
    textDraws[#textDraws + 1] = {x = x, y = y, text = text, height = size * 0.75, color = textColor}
end
function drawFilledRect(_, y, _, height)
    separators = separators + 1
    separatorDraws[#separatorDraws + 1] = {y = y, height = height}
end
local texts = {ads_hud_fuel_instant_short = "NOW", ads_hud_fuel_average_short = "AVG",
    ads_hud_fuel_hectare_short = "/HA", ads_hud_fuel_unit_hour = "l/h",
    ads_hud_fuel_unit_hectare = "l/ha", ads_hud_fuel_unavailable = "-"}
g_i18n = {
    getText = function(_, key) return assert(texts[key]) end,
    formatNumber = function(_, value, decimals) return string.format("%." .. decimals .. "f", value):gsub("%.", ",") end
}

local function overlay()
    return {x = 0, y = 0, width = 0.025,
        getPosition = function(self) return self.x, self.y end,
        setPosition = function(self, x, y) self.x, self.y = x, y end,
        render = function() iconDraws = iconDraws + 1 end}
end
SpeedMeterDisplay = {draw = function(self)
    self.drawRepairWidth, self.drawGearOffset = self.repairBarScaleWidth, self.gearOffsetX
    if self.warningExtraImage ~= nil then self.warningExtraImage:setPosition(0.7, 0.1) end
    local shift = self.shift or 0
    local function drawBar(name, x)
        self.bar:setPosition(x + shift, 0.047 + (name == "fuel" and (self.fuelShiftY or 0) or 0))
        self.bar.name = name
        self.bar:render()
    end
    drawBar("fuel", 0.90)
    self.fuelIcon:setPosition(0.884 + shift, 0.191 + (self.fuelShiftY or 0))
    if self.defBefore then drawBar("DEF", 0.88) end
    self.repairIcon:setPosition(0.84 + shift, 0.191)
    self.repairIcon:render()
    drawBar("damage-background", 0.856)
    drawBar("damage-fill", 0.856)
    if not self.defBefore then drawBar("DEF", 0.88) end
    return "drawn"
end}
dofile("gui/hud/ADS_Hud.lua")
ADS_Main = {hud = setmetatable({}, {__index = ADS_Hud})}
local damageMethod = function() return 0.5 end
local vehicle = {spec_AdvancedDamageSystem = {fuelReadings = {current = 2.4, average = 12.8}},
    getIsADSExcluded = function(self) return self.excluded == true end, getDamageAmount = damageMethod}
vehicle.rootVehicle = {childVehicles = {}}
local meter = {vehicle = vehicle, isVehicleDrawSafe = true, repairIcon = overlay(), fuelIcon = overlay(),
    repairIconOffsetX = -0.016, repairIconOffsetY = 0.144, repairBarOffsetX = 0, repairBarOffsetY = 0,
    fuelIconOffsetY = 0.144, fuelBarOffsetY = 0, barMaxScaleWidth = 0.118,
    scalePixelToScreenWidth = function(_, value) return value / 1000 end,
    scalePixelToScreenHeight = function(_, value) return value / 1000 end}
setmetatable(meter, {__index = SpeedMeterDisplay})
meter.bar = overlay()
meter.bar.render = function(self) barDraws[#barDraws + 1] = self.name end

local function checkVerticalLayout(baseY, height)
    local function near(actual, expected, message)
        assert(math.abs(actual - expected) < 0.000001, message)
    end
    local columnTop = textDraws[1].y
    local columnBottom = textDraws[8].y - textDraws[8].height
    near((columnTop + columnBottom) * 0.5, baseY + height * 0.5, "column stays centred beside fuel bar")
    assert(columnTop < baseY + height and columnBottom > baseY, "compact column fits within fuel bar height")
    local referenceGap = nil
    for index, line in ipairs(separatorDraws) do
        local above = textDraws[(index - 1) * 3 + 2]
        local below = textDraws[index * 3 + 1]
        local gapAbove = above.y - above.height - line.y - line.height
        local gapBelow = line.y - below.y
        assert(gapAbove > 0, "separator gaps are positive")
        referenceGap = referenceGap or gapAbove
        near(gapAbove, referenceGap, "all gaps above separators match")
        near(gapBelow, referenceGap, "all gaps below separators match")
    end
    local contentHeight = 6 * meter:scalePixelToScreenHeight(ADS_Hud.FUEL_READINGS_LAYOUT.textGap)
    for _, text in ipairs(textDraws) do contentHeight = contentHeight + text.height end
    local fullHeightGap = (height - contentHeight - 2 * separatorDraws[1].height) / 4
    near(referenceGap, fullHeightGap * 0.5, "separator gaps are half of full-height layout")
end

for _, defBefore in ipairs({false, true}) do
    for _, shift in ipairs({0, -0.03}) do
        textDraws, barDraws, iconDraws, separators = {}, {}, 0, 0
        separatorDraws = {}
        meter.shift, meter.defBefore = shift, defBefore
        assert(meter:draw() == "drawn", "native draw result is preserved")
        assert(#barDraws == 2 and barDraws[1] == "fuel" and barDraws[2] == "DEF",
            "fuel and DEF render, damage alone is suppressed")
        assert(iconDraws == 0 and #textDraws == 9 and separators == 2,
            "repair icon becomes three readouts and two separators")
        assert(textDraws[3].text == "2,4" and textDraws[6].text == "12,8"
            and textDraws[9].text == "-", "localized values and unavailable area")
        assert(math.abs(textDraws[1].x - (0.8585 + shift)) < 0.000001,
            "readouts follow the live repair column position")
        assert(vehicle.getDamageAmount == damageMethod, "presentation never overrides damage methods")
        checkVerticalLayout(0.047, 0.130)
    end
end

local previousMeasurements = measuredHeights
textDraws, separatorDraws = {}, {}
meter:draw()
assert(measuredHeights == previousMeasurements, "unchanged text geometry is reused between frames")
meter.barMaxScaleWidth, meter.fuelShiftY = 0.148, 0.010
textDraws, separatorDraws = {}, {}
meter:draw()
checkVerticalLayout(0.057, 0.160)
assert(measuredHeights > previousMeasurements, "changing native bar height invalidates geometry")
vehicle.spec_AdvancedDamageSystem.fuelReadings = {current = 999.9, average = 10000, perHectare = 8.6}
meter.scalePixelToScreenWidth = function(_, value) return value / 1500 end
meter.barMaxScaleWidth = 118 / 1500
textDraws, separatorDraws = {}, {}
meter:draw()
checkVerticalLayout(0.057, 0.130)
for _, excluded in ipairs({false, true}) do
    vehicle.excluded = excluded
    if not excluded then vehicle.spec_AdvancedDamageSystem = nil end
    barDraws, iconDraws, textDraws = {}, 0, {}
    meter:draw()
    assert(#barDraws == 4 and iconDraws == 1 and #textDraws == 0,
        "non-ADS and excluded vehicles retain native damage display")
    vehicle.spec_AdvancedDamageSystem = {fuelReadings = {}}
end
print("ADS fuel HUD tests passed")

-- The driver's hydraulic column is independent of the selected damage column.
texts.ads_hud_hydraulic_temperature_short = "TEMP"
texts.ads_hud_hydraulic_flow_short = "FLOW"
texts.ads_hud_hydraulic_pressure_short = "PRESS"
texts.ads_hud_hydraulic_unit_temperature = "C"
texts.ads_hud_hydraulic_unit_flow = "l/min"
texts.ads_hud_hydraulic_unit_pressure = "bar"
ADS_Hydraulic = {getReadings = function() return -12, 152.4, 210 end}
vehicle.excluded = false
vehicle.spec_AdvancedDamageSystem = {fuelReadings = {}, hydraulicReadings = {}}
meter.repairBarScaleWidth, meter.gearOffsetX = 0.021, -0.030
meter.scalePixelToScreenWidth = function(_, value) return value / 1000 end
meter.customImageOffsetX = -0.450
meter.warningExtraImage = overlay()
local columnPitch = 38 * 2 / 3 / 1000
local panelShift = columnPitch + 5 / 1000
for _, defBefore in ipairs({true, false}) do
    meter.defBefore = defBefore
    textDraws, separatorDraws, barDraws = {}, {}, {}
    meter:draw()
    assert(#textDraws == 18 and #separatorDraws == 4, "both columns show three readings")
    assert(textDraws[1].text == "TEMP" and textDraws[4].text == "FLOW"
        and textDraws[7].text == "PRESS", "hydraulic labels have a stable order")
    assert(textDraws[3].text == "-12" and textDraws[6].text == "152,4"
        and textDraws[9].text == "210", "hydraulic values use localized formatting")
    assert(math.abs(textDraws[10].x - textDraws[1].x - columnPitch) < 0.000001,
        "hydraulics sit to the left of consumption with enough clearance")
    assert(math.abs(meter.drawRepairWidth - 0.021 - panelShift) < 0.000001
        and math.abs(meter.drawGearOffset + 0.030 + panelShift) < 0.000001,
        "background and gears include the extra 5 px gap before hydraulics")
    assert(meter.repairBarScaleWidth == 0.021 and meter.gearOffsetX == -0.030,
        "native settings are restored without accumulating offsets")
    assert(#barDraws == 2, "fuel and DEF survive both render orders with hydraulics")
    assert(math.abs(meter.customImageOffsetX + 0.450 + panelShift) < 0.000001
        and math.abs(meter.warningExtraImage.x - 0.7 + panelShift) < 0.000001,
        "standalone DEF designs and gauge warning follow the expanded gauge")
end
meter.customImageOffsetX = -0.550
meter:draw()
assert(meter.customImageOffsetX == -0.550, "dragged DEF position remains user-controlled")
meter.customImageOffsetX = -0.450
meter:draw()
vehicle.spec_AdvancedDamageSystem.hydraulicReadings = nil
textDraws = {}
meter:draw()
assert(#textDraws == 9 and meter.drawRepairWidth == 0.021 and meter.drawGearOffset == -0.030,
    "switching to a vehicle without hydraulics restores native width")
assert(meter.customImageOffsetX == -0.450 and meter.warningExtraImage.x == 0.7,
    "DEF anchors return to native positions without the hydraulic column")
print("ADS hydraulic HUD layout tests passed")

local hot, highFlow, highPressure = true, false, true
ADS_Hydraulic.getReadings = function() return -12, 152.4, 210, hot, highFlow, highPressure end
vehicle.spec_AdvancedDamageSystem.hydraulicReadings = {}
local function checkWarningColours()
    textDraws = {}
    meter:draw()
    for index, warning in ipairs({hot, highFlow, highPressure}) do
        local color = textDraws[index * 3].color
        local expected = warning and ADS_Hud.COLOR_HINT_WARNING or {1, 1, 1, 1}
        for channel = 1, 4 do assert(color[channel] == expected[channel], "only high hydraulic values turn orange") end
        assert(textDraws[(index - 1) * 3 + 1].color[4] == 0.5, "labels remain muted")
        assert(textDraws[9 + index * 3].color[2] == 1, "consumption values retain their original colour")
    end
end
checkWarningColours()
local beforeColourChange = measuredHeights
hot, highFlow, highPressure = false, true, false
checkWarningColours()
assert(measuredHeights == beforeColourChange, "warning colour updates without invalidating unchanged text geometry")
print("ADS hydraulic HUD warning colours passed")

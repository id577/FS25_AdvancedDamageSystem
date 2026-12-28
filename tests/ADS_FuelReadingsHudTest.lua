dofile("scripts/ADS_Units.lua")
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
    ads_hud_fuel_unit_mpg = "mpg",
    ads_hud_fuel_unit_km_per_100l = "km/100 l",
    ads_hud_fuel_unit_hectare = "l/ha", ads_hud_fuel_unavailable = "-",
    ads_unit_gal_acre = "gal/ac", ads_hud_fuel_acre_short = "/AC", ads_unit_gal_hour = "gal/h",
    ads_unit_lb_hour = "lb/h", ads_unit_lb_ac = "lb/ac", ads_unit_mi_lb = "mi/lb"}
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
dofile("scripts/ADS_Config.lua")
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
local readings = vehicle.spec_AdvancedDamageSystem.fuelReadings
readings.currentKmPerLiter, readings.averageKmPerLiter, readings.perHectare = 2, 1, 5
local expectedUnits = {
    {"gal/h", "0,6", "3,4", "gal/ac", "0,53", 2, 1},
    {"mpg", "4,7", "2,4", "gal/ac", "0,53", 2, 2},
    {"lb/h", "5,3", "28,2", "lb/ac", "4,5", 2, 1, true},
    {"mi/lb", "0,6", "0,3", "lb/ac", "4,5", 2, 2, true},
    {"mpg", "5,6", "2,8", "gal/ac", "0,45", 3, 2},
    {"gal/h", "0,5", "2,8", "gal/ac", "0,45", 3, 1},
    {"km/100 l", "200,0", "100,0", "l/ha", "5,0", 1, 2},
    {"l/h", "2,4", "12,8", "l/ha", "5,0", 1, 1}
}
for _, expected in ipairs(expectedUnits) do
    ADS_Config.HUD.UNIT_SYSTEM, ADS_Config.HUD.FUEL_MODE = expected[6], expected[7]
    readings.byMass = expected[8]
    textDraws, separatorDraws = {}, {}
    meter:draw()
    assert(textDraws[7].text == (expected[6] == 1 and "/HA" or "/AC"))
    assert(textDraws[2].text == expected[1] and textDraws[5].text == expected[1], "both units update live")
    assert(textDraws[3].text == expected[2] and textDraws[6].text == expected[3], "both values use the selected unit")
    assert(textDraws[8].text == expected[4] and textDraws[9].text == expected[5],
        "area consumption follows the selected fuel volume unit")
    checkVerticalLayout(0.047, 0.130)
end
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

-- Moving hydraulics into the arc must leave fuel/DEF and native anchors alone.
ADS_Hydraulic = {getReadings = function() error("No right-side hydraulic column") end}
vehicle.excluded = false
vehicle.spec_AdvancedDamageSystem = {fuelReadings = {}, hydraulicReadings = {}}
meter.repairBarScaleWidth, meter.gearOffsetX = 0.021, -0.030
meter.scalePixelToScreenWidth = function(_, value) return value / 1000 end
meter.customImageOffsetX = -0.450
meter.warningExtraImage = overlay()
for _, defBefore in ipairs({true, false}) do
    meter.defBefore = defBefore
    textDraws, separatorDraws, barDraws = {}, {}, {}
    meter:draw()
    assert(#textDraws == 9 and #separatorDraws == 2, "only fuel readings remain on the right")
    assert(meter.drawRepairWidth == 0.021 and meter.drawGearOffset == -0.030,
        "moving hydraulics left restores native right-side geometry")
    assert(meter.repairBarScaleWidth == 0.021 and meter.gearOffsetX == -0.030,
        "native settings remain unchanged across draws")
    assert(#barDraws == 2, "fuel and DEF survive both render orders")
    assert(meter.customImageOffsetX == -0.450 and meter.warningExtraImage.x == 0.7,
        "DEF anchors keep their native positions")
end
vehicle.spec_AdvancedDamageSystem.hydraulicReadings = nil
textDraws = {}
meter:draw()
assert(#textDraws == 9 and meter.drawRepairWidth == 0.021 and meter.drawGearOffset == -0.030,
    "hydraulic availability no longer changes the right-side panel")
print("ADS fuel/DEF layout without the hydraulic column passed")

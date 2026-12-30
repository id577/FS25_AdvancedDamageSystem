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
local separatorDraws, fuelGlyph = {}, nil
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
    textDraws[#textDraws + 1] = {x = x, y = y, text = text, height = size * 0.75, color = textColor,
        width = getTextWidth(size, text)}
end
function drawFilledRect(x, y, width, height)
    separators = separators + 1
    separatorDraws[#separatorDraws + 1] = {x = x, y = y, width = width, height = height}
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
    return {x = 0, y = 0, width = 0.025, height = 0.030, r = 1, g = 1, b = 1, a = 1,
        getPosition = function(self) return self.x, self.y end,
        setPosition = function(self, x, y) self.x, self.y = x, y end,
        setDimension = function(self, width, height) self.width, self.height = width, height end,
        setColor = function(self, r, g, b, a) self.r, self.g, self.b, self.a = r, g, b, a end,
        render = function() iconDraws = iconDraws + 1 end}
end
GuiUtils = {getUVs = function(uv) return uv end}
Overlay = {new = function()
    local part = overlay()
    function part:setUVs(uv) self.uv = uv end
    function part:render() self.drawn = true end
    return part
end}
SpeedMeterDisplay = {draw = function(self)
    self.drawRepairWidth, self.drawGearOffset = self.repairBarScaleWidth, self.gearOffsetX
    if self.drawLayout then return self:drawLayout() end
    if self.warningExtraImage ~= nil then self.warningExtraImage:setPosition(0.7, 0.1) end
    local shift = self.shift or 0
    local function drawBar(name, x)
        self.bar:setPosition(x + shift, 0.047 + (name == "fuel" and (self.fuelShiftY or 0) or 0))
        self.bar.name = name
        self.bar:render()
    end
    drawBar("fuel", 0.90)
    self.fuelIcon:setPosition(0.884 + shift, 0.191 + (self.fuelShiftY or 0))
    self.fuelIcon:render()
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
local hud = ADS_Main.hud
local damageMethod = function() return 0.5 end
local vehicle = {spec_AdvancedDamageSystem = {fuelReadings = {current = 2.4, average = 12.8}},
    getIsADSExcluded = function(self) return self.excluded == true end, getDamageAmount = damageMethod}
vehicle.rootVehicle = {childVehicles = {}}
local meter = {vehicle = vehicle, isVehicleDrawSafe = true, repairIcon = overlay(), fuelIcon = overlay(),
    repairIconOffsetX = -0.016, repairIconOffsetY = 0.144, repairBarOffsetX = 0, repairBarOffsetY = 0,
    fuelIconOffsetX = -0.016, fuelIconOffsetY = 0.144, fuelBarOffsetX = 0, fuelBarOffsetY = 0,
    barMaxScaleWidth = 0.118,
    scalePixelToScreenWidth = function(_, value) return value / 1000 end,
    scalePixelToScreenHeight = function(_, value) return value / 1000 end}
setmetatable(meter, {__index = SpeedMeterDisplay})
meter.fuelIcon.render = function(self)
    iconDraws = iconDraws + 1
    fuelGlyph = {x = self.x, y = self.y, width = self.width, height = self.height, r = self.r, b = self.b}
end
meter.bar = overlay()
meter.bar.render = function(self) barDraws[#barDraws + 1] = self.name end

local function checkFuelFrame(baseY, height, centerX)
    local frame = hud.fuelLcd
    assert(frame.drawn, "the vertical fuel display renders with the instrument cluster")
    assert(math.abs(frame.x + frame.width * 0.5 - centerX) < 0.000001,
        "the vertical frame follows the native repair slot")
    assert(math.abs(frame.y - baseY) < 0.000001 and math.abs(frame.height - height) < 0.000001,
        "the vertical frame tracks the native fuel bar height and base")
    assert(math.abs(frame.width - meter:scalePixelToScreenWidth(34)) < 0.000001,
        "the frame has the vertical slot width")
    frame.drawn = false
    return frame
end

local function checkVerticalLayout(baseY, height)
    assert(not hud.fuelLcd, "modern fallback reads directly on the stock panel")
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
    for _, text in ipairs(textDraws) do
        assert(text.width <= 0.026001, "readout stays within reserved column")
        contentHeight = contentHeight + text.height
    end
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
    assert(#barDraws == 4 and iconDraws == 2 and #textDraws == 0,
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

AdvancedDamageSystem = {getIsElectricVehicle = function() return false end}
vehicle.spec_AdvancedDamageSystem.year, vehicle.spec_AdvancedDamageSystem.isYearKnown = 1965, true
meter.gearIcon = overlay()
meter.sectionOffsetX = 0.009
textDraws, barDraws, iconDraws = {}, {}, 0
meter:draw()
assert(#textDraws == 0 and #barDraws == 2 and barDraws[1] == "fuel" and barDraws[2] == "DEF")
assert(meter.drawRepairWidth == 0.021 and math.abs(meter.drawGearOffset + 0.009) < 0.000001)
assert(meter.repairBarScaleWidth == 0.021 and meter.gearOffsetX == -0.030)
meter.gearIcon:render()
meter.fuelIcon:render()
assert(meter.adsGearHeader and meter.adsFuelHeader and not meter.adsRepairHeader and iconDraws == 0)
vehicle.spec_AdvancedDamageSystem.year = 1979
meter:draw()
assert(#textDraws == 0 and meter.adsAnalogHeaders, "lamp-equipped tractors retain analog fuel layout")
for _, year in ipairs({1980, 1984, 1985, 1989, 1990, 1994}) do
    vehicle.spec_AdvancedDamageSystem.year = year
    textDraws, barDraws = {}, {}
    meter:draw()
    assert(#textDraws == 0 and not hud.fuelLcd and meter.adsAnalogHeaders and not meter.adsFuelColumnX,
        "pre-1995 clusters omit the consumption readout")
    assert(#barDraws == 2 and barDraws[1] == "fuel" and barDraws[2] == "DEF",
        "classic clusters retain the native fuel and DEF bars")
end
-- Mirror the native right-to-left layout, including the optional attached DEF slot.
do
    local oldExtension, oldDepth = hud.drawSpeedMeterExtension, hud.drawSpeedMeterDepth
    function hud:drawSpeedMeterExtension(display) display.leftEdge = ADS_Hud.getSpeedMeterLeftEdge(display) end
    function hud:drawSpeedMeterDepth() end
    meter.speedBg, meter.speedBgScale, meter.speedBgRight = overlay(), overlay(), overlay()
    meter.speedGaugeCenterOffsetX, meter.speedGaugeCenterOffsetY = 0.117, 0.116
    meter.speedBg.width, meter.speedBgRight.width = 0.232, 0.023
    meter.aiSeperatorOffsetX, meter.aiIconOffsetX, meter.aiTextOffsetX = -0.114, -0.109, -0.049
    function meter:scalePixelValuesToScreenVector(w, h) return w/1000, h/1000 end
    function meter:drawLayout()
        local right = 0.94
        local strip, cap = self.speedBgScale, self.speedBgRight
        cap:setPosition(right - cap.width, 0.1)
        local repair = self.vehicle:getDamageAmount() ~= nil and self.repairBarScaleWidth or 0
        strip:setDimension(0.030 + 0.021 + self.defWidth + repair, 0.232)
        strip:setPosition(cap.x - strip.width, cap.y)
        self.speedBg:setPosition(strip.x - self.speedBg.width, cap.y)
        self.speedBg:render()
        strip:render()
        cap:render()
        self.fuelX = right + self.sectionOffsetX - 0.030 - self.defWidth
        self.gearX = self.fuelX - (repair > 0 and 0.030 or 0) + self.gearOffsetX
        self.aiX = right + self.aiIconOffsetX
    end
    local function near(x, expected) assert(math.abs(x - expected) < 1e-8, x .. " ~= " .. expected) end
    for _, defWidth in ipairs({0, 0.026}) do
        meter.defWidth = defWidth
        for _, year in ipairs({1995, 1994, 1965, 1995}) do
            vehicle.spec_AdvancedDamageSystem.year = year
            meter:draw()
            local inset = year < 1995 and 0.021 or 0
            local cap, strip = meter.speedBgRight, meter.speedBgScale
            near(meter.speedBg.x, 0.94 - 0.023 - 0.072 - defWidth - 0.232)
            near(meter.leftEdge, meter.speedBg.x + 0.117 - ADS_Hud.SPEEDMETER_EXTENSION.outerRadius/1000)
            near(meter.gearX, 0.94 + 0.009 - 0.090 - defWidth)
            near(strip.x, meter.speedBg.x + meter.speedBg.width)
            near(strip.x + strip.width, cap.x)
            near(cap.x + cap.width, 0.94 - inset)
            near(meter.fuelX + defWidth, 0.94 - 0.021 - inset)
            near(meter.aiX, 0.94 - 0.109 - inset)
            assert(meter.sectionOffsetX == 0.009 and meter.gearOffsetX == -0.030 and meter.aiIconOffsetX == -0.109)
        end
    end
    vehicle.spec_AdvancedDamageSystem.year = 1994
    vehicle.getDamageAmount = function() return nil end
    meter:draw()
    near(meter.speedBgRight.x + meter.speedBgRight.width, 0.94)
    near(meter.speedBgScale.width, 0.051 + meter.defWidth)
    vehicle.getDamageAmount = damageMethod
    meter.drawLayout, meter.speedBg, meter.speedBgScale, meter.speedBgRight = nil, nil, nil, nil
    hud.drawSpeedMeterExtension, hud.drawSpeedMeterDepth = oldExtension, oldDepth
end
vehicle.spec_AdvancedDamageSystem.fuelReadings = readings
meter.fuelIcon:setColor(0.1, 0.2, 0.3, 0.4)
hud.scalePixelToScreenWidth, hud.scalePixelToScreenHeight = meter.scalePixelToScreenWidth, meter.scalePixelToScreenHeight
function hud:scalePixelValuesToScreenVector(w, h) return w / 1000, h / 1000 end
math.clamp = function(v, lo, hi) return math.min(math.max(v, lo), hi) end
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehiclePerformance.lua")
g_overlayManager = {createOverlay = function() return Overlay.new() end}
function hud:syncIndicatorActivation(_, active) assert(not active, "lamp checks stay silent") end
hud.dashboardStatusPanel = Overlay.new()
hud.dashboardStatusHalo = Overlay.new()
local function drawLateCluster(hasTransmission, backlit, check)
    textDraws, separatorDraws, barDraws, iconDraws = {}, {}, {}, 0
    meter:draw()
    meter.gearIcon:setPosition(0.815 + meter.shift, meter.fuelIcon.y)
    hud:drawAnalogLamps(vehicle, meter, true, nil, false, hasTransmission, nil, backlit, check)
    assert(meter.adsAnalogHeaders and meter.drawRepairWidth == 0.021 and meter.drawGearOffset == -0.030,
        "late classic clusters keep their lamps and the modern right-hand slot")
    assert(#barDraws == 2 and barDraws[1] == "fuel" and barDraws[2] == "DEF", "fuel and DEF bars survive")

    local frame = checkFuelFrame(0.047 + meter.fuelShiftY, meter.barMaxScaleWidth + 0.012, 0.8585 + meter.shift)
    local year = vehicle.spec_AdvancedDamageSystem.year
    local expectedSlot = year >= 2006 and 3 or year >= 2000 and 2 or backlit and 1 or 0
    assert(frame.atlasSlot == expectedSlot, "the vertical frame follows the era and backlight")
    return frame
end

local function checkLateReadings(frame, value, unit, average)
    assert(textDraws[1].text == value and textDraws[2].text == unit,
        "current fuel consumption has a value and a separate unit")
    assert(iconDraws == 1 and fuelGlyph.y > textDraws[1].y and textDraws[1].y > textDraws[2].y,
        "the fuel glyph, value and unit stack vertically")
    if average == nil then
        assert(#textDraws == 2 and #separatorDraws == 1, "one reading fills the early LCD")
        local divider = separatorDraws[1]
        assert(fuelGlyph.y > divider.y + divider.height and divider.y > textDraws[1].y,
            "the divider separates the fuel glyph from its reading")
    else
        assert(#textDraws == 5 and #separatorDraws == 1, "two readings share the vertical column")
        assert(textDraws[3].text == "Ø" and textDraws[4].text == average and textDraws[5].text == unit,
            "average consumption has its own symbol, value and unit")
        local divider = separatorDraws[1]
        assert(textDraws[2].y > divider.y + divider.height and divider.y > textDraws[3].y
            and textDraws[3].y > textDraws[4].y and textDraws[4].y > textDraws[5].y,
            "the separator divides the two vertically stacked readings")
    end
    local center = frame.x + frame.width * 0.5
    for _, draw in ipairs(textDraws) do
        assert(math.abs(draw.x - center) < 0.000001 and draw.width <= frame.width,
            "text remains centered within the reserved column")
        assert(draw.y > frame.y and draw.y < frame.y + frame.height, "text fits vertically inside the frame")
    end
    assert(math.abs(fuelGlyph.x + fuelGlyph.width * 0.5 - center) < 0.000001
        and fuelGlyph.y + fuelGlyph.height < frame.y + frame.height, "the fuel glyph fits within the frame")
    assert(math.abs(meter.fuelIcon.x - (0.884 + meter.shift)) < 0.000001
        and math.abs(meter.fuelIcon.y - (0.191 + meter.fuelShiftY)) < 0.000001
        and meter.fuelIcon.width == 0.025 and meter.fuelIcon.height == 0.030 and meter.fuelIcon.r == 0.1,
        "the original fuel icon position, size and color are restored")
end

for _, year in ipairs({1995, 1996, 1997, 1998, 1999}) do
    vehicle.spec_AdvancedDamageSystem.year = year
    local frame = drawLateCluster(year ~= 1996, year == 1998)
    checkLateReadings(frame, "2,4", "l/h")
    assert(fuelGlyph.r < 0.1, "the glyph uses the classic LCD tint")
end
for _, expected in ipairs(expectedUnits) do
    ADS_Config.HUD.UNIT_SYSTEM, ADS_Config.HUD.FUEL_MODE = expected[6], expected[7]
    readings.byMass = expected[8]
    checkLateReadings(drawLateCluster(true, false), expected[2], expected[1])
end
local distanceReading = readings.currentKmPerLiter
readings.currentKmPerLiter = nil
ADS_Config.HUD.FUEL_MODE = 2
checkLateReadings(drawLateCluster(true, false), "-", "km/100 l")
readings.currentKmPerLiter = distanceReading
ADS_Config.HUD.FUEL_MODE = 1
vehicle.spec_AdvancedDamageSystem.systemVoltageV = 0
drawLateCluster(true, false)
assert(#textDraws == 0 and iconDraws == 0, "the compact reading is blank on loss of instrument power")
vehicle.spec_AdvancedDamageSystem.systemVoltageV = nil
for _, year in ipairs({2000, 2005, 1999, 2000}) do
    vehicle.spec_AdvancedDamageSystem.year = year
    local frame = drawLateCluster(year ~= 2000, false)
    checkLateReadings(frame, "2,4", "l/h", year >= 2000 and "12,8" or nil)
    assert(fuelGlyph.r > 0.6 or year == 1999, "the inverse display has an amber fuel glyph")
end
for _, expected in ipairs(expectedUnits) do
    ADS_Config.HUD.UNIT_SYSTEM, ADS_Config.HUD.FUEL_MODE = expected[6], expected[7]
    readings.byMass = expected[8]
    checkLateReadings(drawLateCluster(false, true), expected[2], expected[1], expected[3])
end
previousMeasurements = measuredHeights
drawLateCluster(false, true)
assert(measuredHeights == previousMeasurements, "unchanged inverse fuel geometry is reused")
local current, average = readings.current, readings.average
readings.current, readings.average = 9999.9, 10000
meter.barMaxScaleWidth, meter.fuelShiftY = 0.148, 0.02
checkLateReadings(drawLateCluster(false, false), "9999,9", "l/h", "10000,0")
meter.barMaxScaleWidth, meter.fuelShiftY = 0.118, 0.01
readings.current, readings.average = current, average
ADS_Config.HUD.FUEL_MODE = 2
readings.currentKmPerLiter = nil
checkLateReadings(drawLateCluster(true, false), "-", "km/100 l", "100,0")
readings.currentKmPerLiter = distanceReading
ADS_Config.HUD.FUEL_MODE = 1
checkLateReadings(drawLateCluster(true, false, true), "88,8", "l/h", "88,8")
vehicle.spec_AdvancedDamageSystem.systemVoltageV = 0
drawLateCluster(true, false, true)
assert(#textDraws == 0 and #separatorDraws == 0 and iconDraws == 0, "power loss clears the entire newer readout")
vehicle.spec_AdvancedDamageSystem.systemVoltageV = nil
vehicle.spec_AdvancedDamageSystem.year = 2005
drawLateCluster(true, false)
local amberBlue = textDraws[1].color[3]
for _, year in ipairs({2006, 2010}) do
    vehicle.spec_AdvancedDamageSystem.year = year
    checkLateReadings(drawLateCluster(true, year == 2010), "2,4", "l/h", "12,8")
    assert(textDraws[1].color[3] > amberBlue and fuelGlyph.b == textDraws[1].color[3],
        "the fuel text and glyph use the warm-white tint")
end
local oilIcon = hud.analogLamps.oil
local spec = vehicle.spec_AdvancedDamageSystem
local colors = ADS_VehiclePerformance.COLORS
spec.activeIndicators = {}
hud:drawAnalogLamps(vehicle, meter, false, nil, false, true, nil, false, true)
assert(oilIcon.drawn and oilIcon.r == colors.CRITICAL[1] and oilIcon.g == colors.CRITICAL[2],
    "the oil pressure lamp is red during the ignition check")
local oilSound
function hud:syncIndicatorActivation(id, active, color)
    if id == "oil" then oilSound = active and color end
end
spec.engineLubricationLevel = 0
spec.engineOilPressureSampled, spec.engineOilPressureFactor = true, 1
hud:drawAnalogLamps(vehicle, meter, false, nil, false, true, nil, false, false)
assert(oilSound == false and oilIcon.g == colors.CRITICAL[2], "held ignition keeps a silent red oil lamp")
hud:drawAnalogLamps(vehicle, meter, false, nil, true, true, nil, false, false)
assert(oilSound == false and oilIcon.r == oilIcon.g and oilIcon.a < 1, "poor lubrication alone is not a pressure warning")
spec.activeIndicators.oil = {color = colors.CRITICAL, switchOn = function() return true end,
    switchOff = function() return false end}
hud:drawAnalogLamps(vehicle, meter, false, nil, true, true, nil, false, false)
assert(oilSound == colors.WARNING and oilIcon.g == colors.WARNING[2], "low quantity alone stays amber")
spec.activeBreakdowns = {LOW_ENGINE_OIL_PRESSURE = {breakdownProgress = 0.1}}
hud:drawAnalogLamps(vehicle, meter, false, nil, true, true, nil, false, false)
assert(oilSound == colors.CRITICAL and oilIcon.r == colors.CRITICAL[1] and oilIcon.g == colors.CRITICAL[2],
    "low pressure takes priority over quantity and activates the critical signal")
hud:drawAnalogLamps(vehicle, meter, true, nil, false, true, nil, false, false)
assert(oilSound == false and oilIcon.r == oilIcon.g and oilIcon.a < 1, "the oil lamp and signal clear when the cluster switches off")
spec.engineLubricationLevel, spec.engineOilPressureSampled, spec.engineOilPressureFactor = nil, nil, nil
spec.activeIndicators.oil, spec.activeBreakdowns = nil, nil
do
    local config = ADS_Config.HUD
    local saved = config.BACKGROUND_OPACITY_BOOST
    for _, boost in ipairs({0, 1, 2.5}) do
        config.BACKGROUND_OPACITY_BOOST = boost
        local expected = 1 - math.sqrt(1 - ADS_Hud.getBoostedAlpha(ADS_Hud.SPEEDMETER_EXTENSION.panelColor[4], boost))
        for _, fitted in ipairs({true, false}) do
            local frame = drawLateCluster(fitted, false)
            local housing = hud.analogLamps.colorHousing
            assert(housing.atlasSlot == (fitted and 5 or 4))
            assert(frame.a == expected and housing.a == expected,
                "both right housings use shared trim opacity")
        end
    end
    config.BACKGROUND_OPACITY_BOOST = saved
end
local matrixDraws = {}
local originalDrawMatrixText = ADS_Hud.drawMatrixText
local matrixAvailable = true
function hud:drawMatrixText(text, x, y, size, _, alignment, _, maxWidth)
    if not matrixAvailable then return false end
    matrixDraws[#matrixDraws + 1] = {
        text = text, x = x, y = y, size = size, alignment = alignment, maxWidth = maxWidth
    }
    return true
end
for _, year in ipairs({2011, 2016, 2021}) do
    spec.year = year
    for _, key in ipairs({"systemVoltageV", "instrumentsOff"}) do
        local saved = spec[key]
        spec[key] = key == "systemVoltageV" and 0 or true
        textDraws, matrixDraws, separatorDraws = {}, {}, {}
        meter:draw()
        assert(#textDraws == 0 and #matrixDraws == 0 and #separatorDraws == 0,
            "trip readouts must go dark with the instrument supply on " .. year)
        spec[key] = saved
    end
end
for _, year in ipairs({2011, 2015, 2016, 2011}) do
    spec.year = year
    textDraws, matrixDraws, separatorDraws, barDraws = {}, {}, {}, {}
    hud.fuelLcd.drawn = false
    meter:draw()
    assert(not meter.adsAnalogHeaders and meter.drawRepairWidth == 0.021 and meter.drawGearOffset == -0.030,
        "the native right-hand slot is retained")
    checkFuelFrame(0.057, 0.130, 0.8585 + meter.shift)
    assert(#barDraws == 2 and barDraws[1] == "fuel" and barDraws[2] == "DEF", "fuel and DEF bars survive")
    if year == 2016 then
        assert(#textDraws == 9 and #matrixDraws == 0 and #separatorDraws == 2, "2016 keeps all three modern readings")
        assert(textDraws[7].text == "/HA" and textDraws[9].text == "5,0", "the area readout returns")
    else
        assert(#textDraws == 4 and #matrixDraws == 2 and #separatorDraws == 1, "two matrix readings use one separator")
        assert(textDraws[1].text == "NOW" and textDraws[2].text == "l/h"
            and textDraws[3].text == "AVG" and textDraws[4].text == "l/h", "matrix readings retain labels and units")
        assert(matrixDraws[1].text == "2,4" and matrixDraws[2].text == "12,8", "both numbers use the matrix display")
        for index, value in ipairs(matrixDraws) do
            local label, unit = textDraws[index * 2 - 1], textDraws[index * 2]
            assert(value.size == getTextHeight(meter:scalePixelToScreenHeight(9)), "compact matrix consumption digits")
            assert(value.x == label.x and value.alignment == RenderText.ALIGN_CENTER and value.maxWidth == 0.026,
                "matrix figures fit the reserved column")
            assert(value.y > unit.y and value.y + value.size < label.y - label.height,
                "matrix figures fit between their label and unit")
        end
    end
end
for _, expected in ipairs(expectedUnits) do
    ADS_Config.HUD.UNIT_SYSTEM, ADS_Config.HUD.FUEL_MODE = expected[6], expected[7]
    readings.byMass = expected[8]
    textDraws, matrixDraws = {}, {}
    meter:draw()
    assert(textDraws[2].text == expected[1] and textDraws[4].text == expected[1],
        "both matrix readout units follow the selected setting")
    assert(matrixDraws[1].text == expected[2] and matrixDraws[2].text == expected[3],
        "both matrix readings follow the selected setting")
end
do
    local normalHeight = matrixDraws[1].size
    readings.current, readings.average = 123.4, 9.8
    matrixDraws = {}
    meter:draw()
    assert(#matrixDraws == 2 and matrixDraws[1].size == normalHeight and matrixDraws[2].size == normalHeight,
        "matrix glyphs keep a common height when the number of digits changes")
    readings.current, readings.average = 2.4, 12.8
end
do
    local oldYear, oldCaps = spec.year, spec.adsVehicleCapabilities
    local vehicleTypes = {
        {resolvedVehicleType = "car"}, {resolvedVehicleType = "carFillable"}, {resolvedVehicleType = "truck"},
        {resolvedVehicleType = "woodTruck", primaryStoreCategory = "woodHarvesting"},
        {resolvedVehicleType = "modLoggingTruck", primaryStoreCategory = "woodHarvesting",
            vehicleTypeHierarchy = {woodTruck = true}},
        {resolvedVehicleType = "tractor"}
    }
    for _, year in ipairs({2011, 2015, 2016, 2020, 2021}) do
        spec.year = year
        for _, caps in ipairs(vehicleTypes) do
            local kind = caps.resolvedVehicleType
            spec.adsVehicleCapabilities = caps
            textDraws, matrixDraws, separatorDraws = {}, {}, {}
            meter:draw()
            local matrix = year < 2016
            local fieldsPerRow = matrix and 2 or 3
            local rowCount = kind == "tractor" and not matrix and 3 or 2
            assert(#textDraws == rowCount * fieldsPerRow and #separatorDraws == rowCount - 1,
                kind .. " trip computer row count on " .. year)
            assert(textDraws[1].text == "NOW" and textDraws[fieldsPerRow + 1].text == "AVG")
            local values = matrix and matrixDraws or {textDraws[3], textDraws[6]}
            assert(#values == 2 and values[1].text == "2,4" and values[2].text == "12,8",
                kind .. " keeps current and average readings on " .. year)
            if rowCount == 3 then
                assert(textDraws[7].text == "/HA" and textDraws[9].text == "5,0",
                    "the tractor retains its area reading on " .. year)
            end
        end
    end
    spec.year, spec.adsVehicleCapabilities = oldYear, oldCaps
end
matrixAvailable = false
textDraws, matrixDraws = {}, {}
meter:draw()
assert(#textDraws == 6 and #matrixDraws == 0 and textDraws[3].text == "2,4" and textDraws[6].text == "12,8",
    "values fall back to native text when matrix drawing fails")
assert(textDraws[3].height == textDraws[6].height, "matrix fallback values have one native font size")
hud.drawMatrixText = originalDrawMatrixText
do
    for _, year in ipairs({2016, 2020, 2021}) do
        spec.year, readings.current = year, 2.4
        textDraws = {}
        meter:draw()
        local normalHeight = getTextHeight(meter:scalePixelToScreenHeight(13))
        local averageHeight = textDraws[6].height
        assert(textDraws[3].height == normalHeight and textDraws[9].height == normalHeight)
        for _, current in ipairs({123.4, 123456.7}) do
            readings.current, textDraws = current, {}
            meter:draw()
            assert(textDraws[3].width <= 0.026001 and textDraws[3].height < averageHeight
                and textDraws[6].height == averageHeight and textDraws[9].height == normalHeight,
                "wide fuel readings only shrink their own row on " .. year)
        end
    end
    readings.current = 2.4
    textDraws, separatorDraws, hud.fuelLcd.drawn = {}, {}, false
    hud:drawFuelReadings(meter, 0.7, 0.1, 0.13)
    local stock = textDraws
    assert(#stock == 9 and #separatorDraws == 2 and not hud.fuelLcd.drawn)
    meter.adsVintageDial = {digital = true}
    textDraws, separatorDraws, hud.fuelLcd.drawn = {}, {}, false
    hud:drawFuelReadings(meter, 0.7, 0.1, 0.13)
    assert(#textDraws == 9 and #separatorDraws == 2 and not hud.fuelLcd.drawn,
        "digital consumption values keep their separators without a black housing")
    for i, item in ipairs(stock) do
        local other = textDraws[i]
        assert(item.x == other.x and item.y == other.y and item.height == other.height and item.text == other.text,
            "changing only the speedometer preserves consumption layout and values")
    end
    meter.adsVintageDial = nil
end
vehicle.spec_AdvancedDamageSystem.year, vehicle.spec_AdvancedDamageSystem.isYearKnown = 1994, false
textDraws = {}
meter:draw()
assert(#textDraws == 9 and not meter.adsAnalogHeaders, "an unknown model year keeps the modern fuel readouts")
vehicle.spec_AdvancedDamageSystem.isYearKnown = true
AdvancedDamageSystem.getIsElectricVehicle = function() return true end
textDraws = {}
meter:draw()
assert(not meter.adsAnalogHeaders, "electric vehicles with a 1990s year still use modern headers")

dofile("scripts/ADS_Units.lua")
-- Run against the supplied DamageBarSelection source, in either load order.
-- Check selection mode, real wear, the appended draw and shared fuel/DEF bars.
unpack = table.unpack or unpack
g_currentModDirectory = ""
HUDDisplay = {}
Vehicle = {showInfo = function() end}
InputHelpDisplay = {drawInputHelpElement = function() end}
RenderText = {ALIGN_CENTER = 1, ALIGN_LEFT = 0, VERTICAL_ALIGN_BOTTOM = 0, VERTICAL_ALIGN_TOP = 1}
g_screenHeight = 1080
g_modIsLoaded = {FS25_DamageBarSelection = true}
math.clamp = function(value, low, high) return math.min(math.max(value, low), high) end
function Class() return {} end
Utils = {overwrittenFunction = function(first) return first end, appendedFunction = function(first, second)
    return function(...)
        local result = first(...)
        second(...)
        return result
    end
end}
function setTextAlignment() end
function setTextVerticalAlignment() end
function setTextBold() end
function setTextColor() end
function getTextWidth(size, text) return size * #text * 0.5 end
function getTextHeight(size) return size * 0.75 end
local drawnBars, drawnTexts, drawnRepairIcons = {}, {}, 0
function renderText(_, _, _, text) drawnTexts[#drawnTexts + 1] = text end
function drawFilledRect() end
g_i18n = {getText = function(_, key) return key end,
    formatNumber = function(_, value) return string.format("%.1f", value) end}

local function overlay()
    return {x = 0, y = 0, width = 0.025,
        getPosition = function(self) return self.x, self.y end,
        setPosition = function(self, x, y) self.x, self.y = x, y end,
        render = function() drawnRepairIcons = drawnRepairIcons + 1 end}
end
-- The vertical trip computer has its own textured housing, separate from the shared bar.
GuiUtils = {getUVs = function(uv) return uv end}
Overlay = {new = function()
    local frame = overlay()
    function frame:setUVs(uv) self.uv = uv end
    function frame:setColor(_, _, _, alpha) self.a = alpha end
    function frame:setDimension(w, h) self.width, self.height = w, h end
    function frame:render() self.drawn = true end
    return frame
end}
SpeedMeterDisplay = {draw = function(self)
    local function paint(x, value)
        self.bar:setMiddlePart(nil, value, nil)
        self.bar:setPosition(x, 0.047)
        self.bar:render()
    end
    self.fuelIcon:setPosition(0.884, 0.191)
    paint(0.90, self.barMaxScaleWidth)
    if not self.defAfterDamage then paint(0.88, self.barMaxScaleWidth) end
    self.repairIcon:setPosition(0.84, 0.191)
    self.repairIcon:render()
    paint(0.856, self.barMaxScaleWidth)
    local wear = 0
    for _, object in ipairs(self.vehicle.rootVehicle.childVehicles) do
        wear = math.max(wear, object:getDamageAmount())
    end
    paint(0.856, self.barMaxScaleWidth * (1 - wear))
    if self.defAfterDamage then paint(0.88, self.barMaxScaleWidth) end
end}
local nativeDraw = SpeedMeterDisplay.draw
if DAMAGE_BAR_SELECTION_LOAD_FIRST then
    dofile("1_other_data/FS25_DamageBarSelection/DamageBarSelection.lua")
end
dofile("scripts/ADS_Config.lua")
dofile("gui/hud/ADS_Hud.lua")
if not DAMAGE_BAR_SELECTION_LOAD_FIRST then
    dofile("1_other_data/FS25_DamageBarSelection/DamageBarSelection.lua")
end
ADS_Main = {hud = setmetatable({}, {__index = ADS_Hud})}

local selected
local function object(wear, ads, excluded)
    local result = {wear = wear, excluded = excluded}
    if ads then result.spec_AdvancedDamageSystem = {fuelReadings = {current = 999}} end
    function result:getDamageAmount() return self.wear end
    function result:getIsADSExcluded() return self.excluded == true end
    function result:getIsSelected() return selected == self end
    function result:getDamageShowOnHud() return true end
    return result
end
local driver = object(0.4, true)
driver.spec_AdvancedDamageSystem.fuelReadings = {current = 2.4, average = 12.8, perHectare = 5}
local nonAdsTool = object(0.6, false)
local adsTool = object(0.95, true)
local excludedTool = object(0.7, true, true)
driver.rootVehicle = driver
driver.childVehicles = {driver, nonAdsTool, adsTool, excludedTool}
function driver:getSelectedImplement() return selected ~= self and {object = selected} or nil end
local meter = {vehicle = driver, isVehicleDrawSafe = true, repairIcon = overlay(), fuelIcon = overlay(),
    repairIconOffsetX = -0.016, repairIconOffsetY = 0.144, repairBarOffsetX = 0, repairBarOffsetY = 0,
    fuelIconOffsetY = 0.144, fuelBarOffsetY = 0, barMaxScaleWidth = 0.118,
    scalePixelToScreenWidth = function(_, value) return value / 1000 end,
    scalePixelToScreenHeight = function(_, value) return value / 1000 end}
setmetatable(meter, {__index = SpeedMeterDisplay})
meter.bar = overlay()
function meter.bar:setMiddlePart(_, width) self.middleWidth = width end
function meter.bar:setColor(r, g, b, a) self.color = {r, g, b, a} end
function meter.bar:render()
    drawnBars[#drawnBars + 1] = {x = self.x, y = self.y, width = self.middleWidth, color = self.color}
end
local originalMethods = {}
for _, item in ipairs(driver.childVehicles) do originalMethods[item] = item.getDamageAmount end

local function checkSelection(item, showFuel)
    selected = item
    drawnBars, drawnTexts, drawnRepairIcons = {}, {}, 0
    meter:draw()
    if showFuel then
        local frame = ADS_Main.hud.fuelLcd
        if ADS_Config.usesFramedDigitalDashboard(driver) then
            assert(frame.drawn, "the vertical trip computer housing follows the selected ADS vehicle")
            frame.drawn = false
        else
            assert(not frame or not frame.drawn, "modern trip readings stay unboxed")
        end
        assert(#drawnBars == 2 and #drawnTexts == 9 and drawnRepairIcons == 0,
            "ADS selection shows fuel readings with no appended damage paint")
        assert(drawnTexts[3] == "2.4" and drawnTexts[6] == "12.8",
            "selected ADS implement uses the driver's consumption")
    else
        local expectedIcons = driver.excluded and 1 or 0
        assert(#drawnBars == 5 and #drawnTexts == 0 and drawnRepairIcons == expectedIcons,
            "non-ADS/excluded tool retains its damage bar under the driver's status panel")
        local last = drawnBars[#drawnBars]
        assert(math.abs(last.x - 0.856) < 0.000001 and math.abs(last.y - 0.047) < 0.000001,
            "DamageBarSelection's appended paint stays in repair slot, never DEF")
        local expected = item.wear < 1 and 0.118 * (1 - item.wear) or 0.118
        assert(math.abs(last.width - expected) < 0.000001,
            "selected tool wear wins over the most worn tool in the chain")
    end
    local fuel, def = 0, 0
    for _, bar in ipairs(drawnBars) do
        if bar.x == 0.90 then fuel = fuel + 1 end
        if bar.x == 0.88 then def = def + 1 end
    end
    assert(fuel == 1 and def == 1, "fuel and DEF each draw once without damage overlay")
    for vehicle, method in pairs(originalMethods) do
        assert(vehicle.getDamageAmount == method, "temporary presentation getters are restored")
    end
end

for _, defAfter in ipairs({false, true}) do
    meter.defAfterDamage = defAfter
    driver.spec_AdvancedDamageSystem.dashboardIndex = defAfter and ADS_Config.DASHBOARD_INDEX.framed or nil
    checkSelection(driver, true)
    checkSelection(nonAdsTool, false)
    checkSelection(adsTool, true)
    checkSelection(excludedTool, false)
    driver.excluded = true
    checkSelection(driver, false)
    driver.excluded = false
    local cachedSelection = driver.getSelectedImplement
    driver.getSelectedImplement = nil
    checkSelection(nonAdsTool, false)
    checkSelection(adsTool, true)
    driver.getSelectedImplement = cachedSelection
    nonAdsTool.wear = 1
    checkSelection(nonAdsTool, false)
    nonAdsTool.wear = 0.6
end
driver.spec_AdvancedDamageSystem.dashboardIndex = nil

-- Presence of the supplied files does not activate compatibility. With no
-- loaded third-party wrapper, a selected non-ADS tool leaves ADS fuel intact.
SpeedMeterDisplay.draw = nativeDraw
dofile("gui/hud/ADS_Hud.lua")
ADS_Main.hud = setmetatable({}, {__index = ADS_Hud})
for _, loaded in ipairs({{}, {FS25_DamageBarSelection = false}}) do
    g_modIsLoaded = loaded
    selected = nonAdsTool
    drawnBars, drawnTexts, drawnRepairIcons = {}, {}, 0
    meter:draw()
    assert(#drawnBars == 2 and #drawnTexts == 9 and drawnRepairIcons == 0,
        "without active DamageBarSelection the original ADS display is preserved")
end
print("ADS DamageBarSelection tests passed (other mod first: " .. tostring(DAMAGE_BAR_SELECTION_LOAD_FIRST == true) .. ")")

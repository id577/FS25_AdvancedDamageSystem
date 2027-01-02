local function assertEqual(actual, expected)
    assert(actual == expected, string.format("expected %s, got %s", tostring(expected), tostring(actual)))
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

local formatArgs = {
    labor_price = "%s|%s", work_duration = "%s|%s", clogging = "%s|%s", lubrication = "%s|%s",
    dealer_hours = "%s|%s", workshop_hours = "%s|%s", salary = "%s|%s", equipment_price = "%s|%s",
    upgrade_duration = "%s|%s", self_repair = "%s", electricity_cost = "%s",
}
g_i18n = {
    getText = function(_, key)
        if key == "ads_ws_hours_unit" then return "h" end
        local example = key:match("^ads_settings_example_(.+)$")
        if not example then return key end
        return example .. (formatArgs[example] ~= nil and "|" .. formatArgs[example] or "")
    end,
    formatNumber = function(_, value, decimals) return string.format("%." .. decimals .. "f", value) end,
    formatMoney = function(self, value, decimals) return "$" .. self:formatNumber(value, decimals) end,
}

AdvancedDamageSystem = {}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/workshop/ADS_PlayerWorkshop.lua")
dofile("gui/pages/ADS_SettingsPage.lua")

local pending = {
    globalPriceMultiplier = 1.5, globalTimeMultiplier = 0.6, cloggingSpeed = 2, lubricationDryingSpeed = 0.5,
    headerSkipsEnabled = true, mowerSkipsEnabled = false, dealerAlwaysAvailable = false,
    openHour = 8, closeHour = 19, ownWorkshopSalary = 1.25, ownWorkshopEquipmentPrice = 0.71,
    ownWorkshopUpgradeDuration = 1.5, selfRepairSecondsPerNormHour = 45,
    electricityEnabled = true, electricityDualRate = false, electricityDayPrice = 0.29, electricityNightPrice = 0.14,
}
local example = ADS_SettingsPage.getSettingsExample

assertEqual(example("ads_unknown", pending), nil)
assertEqual(example("ads_maintenancePrice", nil), nil)
assertEqual(example("ads_maintenancePrice", pending), "labor_price|$1000|$1500")
assertEqual(example("ads_maintenanceDuration", pending), "work_duration|2 h|1.2 h")
assertEqual(example("ads_cloggingSpeed", pending), "clogging|10%|20%")
pending.cloggingSpeed = 15
assertEqual(example("ads_cloggingSpeed", pending), "clogging|10%|100%")
assertEqual(example("ads_lubricationDryingSpeed", pending), "lubrication|10%|5%")

local function assertConsequence(id, expected)
    local line, openHour, closeHour, consequence = example(id, pending)
    assertEqual(line, expected)
    assertEqual(openHour, nil)
    assertEqual(closeHour, nil)
    assertEqual(consequence, true)
end
assertConsequence("ads_headerSkips", "header_skips_on")
assertConsequence("ads_mowerSkips", "mower_skips_off")
pending.headerSkipsEnabled, pending.mowerSkipsEnabled = false, true
assertConsequence("ads_headerSkips", "header_skips_off")
assertConsequence("ads_mowerSkips", "mower_skips_on")

local function assertSchedule(id, expected, expectedOpen, expectedClose)
    local line, openHour, closeHour = example(id, pending)
    assertEqual(line, expected)
    assertEqual(openHour, expectedOpen)
    assertEqual(closeHour, expectedClose)
end
assertSchedule("ads_dealerWorkshopAvailable", "dealer_hours|08:00|19:00", 8, 19)
pending.dealerAlwaysAvailable = true
assertSchedule("ads_dealerWorkshopAvailable", "dealer_all_day", 0, 24)
assertSchedule("ads_workshopOpenHour", "workshop_hours|08:00|19:00", 8, 19)
pending.openHour, pending.closeHour = 22, 6
assertSchedule("ads_workshopCloseHour", "workshop_hours|22:00|06:00", 22, 6)
pending.openHour = 6
assertSchedule("ads_workshopCloseHour", "workshop_all_day", 0, 24)

assertEqual(example("ads_ownWorkshopSalary", pending), "salary|$600|$750")
assertEqual(example("ads_ownWorkshopEquipmentPrice", pending), "equipment_price|$12000|$8500")
assertEqual(example("ads_ownWorkshopUpgradeDuration", pending), "upgrade_duration|24 h|36 h")
assertEqual(example("ads_selfRepairDuration", pending), "self_repair|1:30")
assertEqual(example("ads_electricityDayPrice", pending), "electricity_cost|$2.90")
assertEqual(example("ads_electricityNightPrice", pending), nil)
pending.electricityDualRate = true
assertEqual(example("ads_electricityNightPrice", pending), "electricity_cost|$1.40")
pending.electricityEnabled = false
assertEqual(example("ads_electricityDayPrice", pending), nil)
assertEqual(example("ads_electricityNightPrice", pending), nil)

-- Exercise the card without rendering or opening a game session.
local measures = 0
local function element()
    return {
        setVisible = function(self, v) self.visible = v end,
        setText = function(self, v) self.text = v end,
        setAlpha = function(self, v) self.alpha = v end,
        setPosition = function(self, x, y) self.x, self.y = x, y end,
        setSize = function(self, w, h) self.width, self.height = w or self.width, h or self.height end,
        setImageFilename = function(self, v) self.filename = v end,
        getTextWidth = function(self) return #self.text * 9 end,
        getTextHeight = function(self)
            measures = measures + 1
            return 20 * math.ceil(self:getTextWidth() / self.width)
        end
    }
end
GuiUtils = {
    getNormalizedScreenValues = function() return {1, 1} end,
    checkOverlayOverlap = function(x, y, l, b, w, h) return x >= l and x <= l+w and y >= b and y <= b+h end
}
local page = {settingsHelp = element(), settingsLayout = {visible = true, absPosition = {0, 0}, absSize = {815, 775}}}
for _, key in ipairs({"Frame","Surface","Accent","Icon","Section","Title","Value","Body","Divider","ExampleLabel",
    "Example","Track","Hours","Overnight","Start","Noon","End","Scope"}) do page["help" .. key] = element() end
local function entry(id, y)
    local control = {state = 1, texts = {"100%", "150%"}}
    local item = {id = id, control = control, section = "Workshop", mark = element(), title = id, body = "Description",
        row = {absPosition = {0,y}, absSize = {815,37}}}
    control.ads_helpEntry = item
    return item
end
local price, shift, personal = entry("ads_maintenancePrice", 90), entry("ads_workshopOpenHour", 50), entry("ads_hudDashboard", 10)
personal.personal = true
personal.control.texts[1] = string.rep("Long ", 10)
page.ads_helpRows = {price, shift, personal}
local settings = ADS_SettingsPage
settings.pendingConfig, settings.modDirectory = pending, ""
pending.openHour, pending.closeHour = 8, 19
FocusManager = {currentFocusData = {}}
settings.updateHelp(page, 16)
assert(not page.settingsHelp.visible and measures == 0, "no default tooltip on opening")
FocusManager.currentFocusData.focusElement = price.control
settings.updateHelp(page, 16)
assert(price.mark.visible and page.settingsHelp.alpha < 1 and page.helpExampleLabel.visible)
local before = measures
settings.updateHelp(page, 200)
assert(measures == before and page.settingsHelp.alpha == 1)
price.control.state, pending.globalPriceMultiplier = 2, 1.5
settings.updateHelp(page, 16)
assert(page.helpValue.text == "150%" and page.helpExample.text == "labor_price|$1000|$1500")
settings.settingsPointer(page, 4, 55)
settings.updateHelp(page, 16)
assert(not price.mark.visible and shift.mark.visible and page.helpTrack.visible)
assertEqual(page.helpHours.width, 516 * 11 / 24)
assert(page.helpExample.text:find("11 h"))
assert(not page.helpExampleLabel.visible)
pending.openHour, pending.closeHour, page.ads_helpDirty = 20, 6, true
settings.updateHelp(page, 16)
assert(page.helpOvernight.visible and page.helpOvernight.width == 516 * 6 / 24)
assert(page.helpExample.text:find("10 h"))
FocusManager.currentFocusData.focusElement = personal.control
settings.updateHelp(page, 16)
assert(personal.mark.visible and not page.helpOvernight.visible and not page.helpExample.visible)
assert(page.helpScope.text:find("ads_help_personal") and page.helpValue.y < page.helpTitle.y)
price.control.disabled = true
FocusManager.currentFocusData.focusElement = {ads_helpEntry = price}
settings.updateHelp(page, 16)
assert(page.helpScope.text:find("ads_help_admin"))
settings.settingsPointer(page, 4, 95)
settings.updateHelp(page, 16)
settings.settingsPointer(page, 900, 95)
settings.updateHelp(page, 16)
settings.updateHelp(page, 200)
assert(not page.settingsHelp.visible and not price.mark.visible, "old focus must not restore a dismissed card")
settings.settingsPointer(page, 4, 55)
settings.updateHelp(page, 16)
assert(shift.mark.visible and page.settingsHelp.visible)
settings.settingsPointer(page, 4, 89)
settings.updateHelp(page, 16)
assert(not page.settingsHelp.visible and not shift.mark.visible, "gap between rows")
FocusManager.currentFocusData.focusElement = personal.control
settings.updateHelp(page, 16)
assert(personal.mark.visible)
FocusManager.currentFocusData.focusElement = nil
settings.updateHelp(page, 16)
assert(not page.settingsHelp.visible and not personal.mark.visible, "focus left the settings")

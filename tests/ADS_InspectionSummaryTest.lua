-- The pre-shift headline summarizes visible report rows, not hidden diagnosis.
Class = function(class) return {__index = class} end
MessageDialog = {}
getNormalizedScreenValues = function(x, y) return x / 1920, y / 1080 end
g_currentModDirectory = ""
g_i18n = {getText = function(_, key) return "[" .. key .. "]" end}
ADS_ConsumableTooltip = {COLORS = {
    OK = {0.5, 0.8, 0, 1}, WARN = {1, 0.8, 0, 1}, SEVERE = {1, 0.4, 0, 1},
    CRITICAL = {1, 0, 0, 1}, MUTED = {0.4, 0.4, 0.4, 1}
}}

dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
dofile("gui/elements/ADS_VehicleSummaryTooltip.lua")
dofile("gui/dialogs/ADS_InspectionDialog.lua")

local report = setmetatable({}, {__index = ADS_InspectionDialog})
local function label()
    return {
        setPosition = function(self, x) self.x = x * 1920 end,
        setSize = function(self, width) self.width = width * 1920 end,
        getTextWidth = function(self) return self.shownWidth or #self.text * 6 / 1920 end,
        -- The game cuts a text to the element and measures the cut text.
        setText = function(self, text)
            self.text = text
            self.shownWidth = math.min(#text * 6, self.width or 1000) / 1920
        end,
        setTextColor = function(self, ...) self.color = {...} end
    }
end
report.coolingAndAirData = {{title = "Radiator", condition = "Clean"}, {title = "Air intake", condition = "Clean"}}
report.coolingAndAirSectionElement = label()
report.inspectionSummaryDivider = label()
report.coolingAndAirList = label()
report.coolingAndAirList.listItemSpacing = 16 / 1920
report.coolingAndAirList.cellDatabase = {coolingAndAirRowTemplate = label(), airIntakeRowTemplate = label()}
for _, template in pairs(report.coolingAndAirList.cellDatabase) do
    template.getAttribute = function() return label() end
end
report.inspectionSummaryTitle = label()
report.inspectionSummaryDetail = label()
report.inspectionSummaryFindings = label()
report.inspectionSummaryFindings.setDisabled = function(self, value) self.disabled = value end
report.inspectionSummaryPlate = {}
report.inspectionSummaryIcon = {
    setImageFilename = function(self, path) self.path = path end,
    setImageColor = function(self, state, ...) self.color = {...} end
}
local function checkSummary(expectedLevel, expectedDetail)
    local level, detail = report:getInspectionSummary()
    assert(level == expectedLevel, level .. " ~= " .. expectedLevel)
    assert(detail == expectedDetail, detail .. " ~= " .. expectedDetail)
    report:updateInspectionSummary()
    assert(report.inspectionSummaryTitle.text == "[ads_inspection_summary_" .. expectedLevel .. "]")
    assert(report.inspectionSummaryDetail.text == (detail ~= "" and detail or "[ads_ws_component_status_normal]"))
    local accent = report.inspectionSummaryIcon.color
    local expected = ADS_VehicleSummaryTooltip.getStatusPlateColor(accent)
    for channel = 1, 4 do
        assert(report.inspectionSummaryPlate.color[channel] == expected[channel])
        assert(report.inspectionSummaryTitle.color[channel] == accent[channel])
    end
end

report.filtersData = {
    {title = "Internal filter", conditionStatusKey = "ads_inspection_status_requires_disassembly"},
    {title = "Unsupported part", conditionStatusKey = "ads_inspection_status_dismantled", supported = false}
}
report.lubricationData = {
    {title = "Hidden reading", conditionStatusKey = "ads_inspection_status_critically_dry", showCondition = false}
}
report.findingsData = {{text = "No suspicious signs", hasSuspiciousSymptoms = false}}
checkSummary("ok", "")
assert(report.inspectionSummaryTitle.width >= #report.inspectionSummaryTitle.text * 6)
do
    local section, divider = report.coolingAndAirSectionElement, report.inspectionSummaryDivider
    local button, list = report.inspectionSummaryFindings, report.coolingAndAirList
    local start = section.x
    local function verifySpacing()
        assert(math.abs(button.x + button.width - 1370) < 0.001)
        assert(math.abs(section.x + divider.x + 20 - button.x) < 0.001)
        assert(math.abs(list.width + 20 - divider.x) < 0.001)
        assert(report.inspectionSummaryDetail.x + report.inspectionSummaryDetail.width <= section.x - 15)
    end
    verifySpacing()
    report.coolingAndAirData[1].condition = "Partially clogged"
    report:updateInspectionSummary()
    assert(section.x < start and list.cellDatabase.coolingAndAirRowTemplate.width > list.cellDatabase.airIntakeRowTemplate.width)
    verifySpacing()
    local translate = g_i18n.getText
    g_i18n.getText = function() return string.rep("X", 80) end
    report.coolingAndAirData[2].condition = string.rep("Y", 60)
    report:updateInspectionSummary()
    verifySpacing()
    assert(report.inspectionSummaryDetail.width >= 0)
    g_i18n.getText = translate
    report.coolingAndAirData = {{title = "Radiator", condition = "Clean"}, {title = "Air intake", condition = "Clean"}}
    report:updateInspectionSummary()
    assert(section.x == start)
end
assert(report.inspectionSummaryFindings.text:match("0$") and report.inspectionSummaryFindings.disabled)
assert(report.inspectionSummaryIcon.path:find("workshop_status_normal.dds", 1, true))

report.lubricationData[1] = {
    title = "Hitch grease", conditionStatusKey = "ads_inspection_status_lubricant_low", supported = true
}
checkSummary("warn", "Hitch grease – [ads_inspection_status_lubricant_low]")

report.findingsData[1] = {text = "Oil film on the fittings", hasSuspiciousSymptoms = true}
checkSummary("warn", "Oil film on the fittings")
assert(report.inspectionSummaryFindings.text:match("1$") and not report.inspectionSummaryFindings.disabled)

local oil = {
    title = "Engine oil", consumableKey = "motorOil",
    conditionStatusKey = "ads_inspection_status_oil_degraded", supported = true,
    showBar = true, barMode = "dipstick", value = 0.749
}
report.technicalFluidsData = {oil}
checkSummary("critical", "Engine oil – [ads_inspection_status_below_minimum]")
assert(report.inspectionSummaryTitle.width >= #report.inspectionSummaryTitle.text * 6,
    "a longer headline is not cut to the width of the previous one")

oil.value = ADS_ServicePoints.DIPSTICK_MAX_LEVEL
checkSummary("warn", "Engine oil – [ads_inspection_status_oil_degraded]")

oil.conditionStatusKey = "ads_inspection_status_serviceable"
oil.value = ADS_ServicePoints.DIPSTICK_MAX_LEVEL + 0.01
checkSummary("warn", "Engine oil – [ads_ws_detail_dipstick_above_maximum]")

report.findingsData, report.lubricationData = {}, {}
oil.value = 0.75
checkSummary("warn", "Engine oil – [ads_inspection_status_near_minimum]")
oil.value = 0.799
checkSummary("warn", "Engine oil – [ads_inspection_status_near_minimum]")
oil.value = 0.80
checkSummary("ok", "")

local minPosition = ADS_InspectionDialog.DIPSTICK_MIN_POSITION
local oilMin = ADS_InspectionDialog.getDipstickMinPosition("motorOil")
assert(oilMin < minPosition and oilMin == ADS_InspectionDialog.getDipstickBarPosition(0.75))
assert(math.abs(ADS_InspectionDialog.getDipstickMinPosition("coolant") - minPosition) < 1e-9)
assert(ADS_InspectionDialog.getDipstickBarColor(0.749, "motorOil")
    == ADS_InspectionDialog.getDipstickBarColor(0.75, "coolant"))
assert(ADS_InspectionDialog.getDipstickBarColor(0.75, "motorOil")
    == ADS_InspectionDialog.getDipstickBarColor(0.80, "coolant"))
assert(ADS_InspectionDialog.getDipstickBarColor(0.80, "motorOil")
    == ADS_InspectionDialog.getDipstickBarColor(0.85, "coolant"))

oil.title, oil.consumableKey, oil.value = "Coolant", "coolant", 0.799
checkSummary("critical", "Coolant – [ads_inspection_status_below_minimum]")
oil.value = 0.80
checkSummary("warn", "Coolant – [ads_inspection_status_near_minimum]")
oil.value = 0.85
checkSummary("ok", "")

report.filtersData[1].conditionStatusKey = "ads_inspection_status_dismantled"
checkSummary("critical", "Internal filter – [ads_inspection_status_dismantled]")

-- The calculation also tolerates a report with no fluid or filter rows.
report.technicalFluidsData, report.filtersData = nil, nil
report.lubricationData = {{title = "Hitch grease", conditionStatusKey = "ads_inspection_status_fasteners_loose"}}
checkSummary("warn", "Hitch grease – [ads_inspection_status_fasteners_loose]")

print("ADS inspection summary checks passed")

-- Maintenance log cell population tests. The list can repopulate a cached cell
-- without asking for its type again, so a row whose type changed (expanded vs.
-- compact) can land in a cell built from another template. Filling a cell must
-- write the attributes the cell has and skip the rest instead of indexing nil.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_MaintenanceLogCellTest.lua")

local function assertEqual(actual, expected, message)
    if actual ~= expected then
        error(string.format(
            "%s: expected %s, got %s",
            message,
            tostring(expected),
            tostring(actual)
        ))
    end
end

local function assertTrue(value, message)
    if value ~= true then
        error(message)
    end
end

local function assertNil(value, message)
    if value ~= nil then
        error(string.format(
            "%s: expected nil, got %s",
            message,
            tostring(value)
        ))
    end
end

local function assertContains(haystack, needle, message)
    if type(haystack) ~= "string"
        or string.find(haystack, needle, 1, true) == nil then
        error(string.format(
            "%s: expected %q to contain %q",
            message,
            tostring(haystack),
            tostring(needle)
        ))
    end
end

unpack = unpack or table.unpack

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

Class = function()
    return {}
end

MessageDialog = {}
g_currentModDirectory = ""

g_i18n = {
    getText = function(_, key)
        return key
    end,
    formatMoney = function(_, value)
        return tostring(value)
    end,
    formatPeriod = function(_, month)
        return "M" .. tostring(month)
    end
}

GuiUtils = {
    getNormalizedScreenValues = function()
        return {0, 0}
    end
}

dofile("scripts/ADS_Utils.lua")
ADS_Maintenance = {WORKER_SERVICE_LOG_LOCATION = "WORKER"}
dofile("gui/dialogs/ADS_MaintenanceLogDialog.lua")

-- Attribute set of the "detailRowTemplate" in ADS_MaintenanceLogDialog.xml:
-- the compact row carries no metric block.
local COMPACT_ATTRIBUTES = {
    "partIcon", "partName", "tierBadge", "tierBadgeText",
    "statusIcon", "partStatus", "expandIcon"
}

-- Attribute set of the "detailExpandedRowTemplate".
local EXPANDED_ATTRIBUTES = {
    "partIcon", "partName", "tierBadge", "tierBadgeText",
    "statusIcon", "partStatus", "expandIcon",
    "currentConditionTitle", "conditionHistoryTitle", "conditionDescription",
    "metricOneLabel", "metricOneValue",
    "metricTwoLabel", "metricTwoValue",
    "metricThreeLabel", "metricThreeValue"
}

-- Attribute set of the "worksTotalTemplate": a cell from a foreign template.
local FOREIGN_ATTRIBUTES = {"worksTotalIcon", "worksTotalValue"}

local function newElement()
    local element = {position = {0, 0}, size = {1, 1}}
    function element:setText(value) self.text = value end
    function element:setTextColor() end
    function element:setImageFilename(value) self.imageFilename = value end
    function element:setImageColor() end
    function element:setVisible(value) self.visible = value end
    function element:setPosition() end
    function element:setSize() end
    return element
end

local function newCell(attributeNames)
    local cell = {attributes = {}}
    for _, name in ipairs(attributeNames) do
        cell.attributes[name] = newElement()
    end
    function cell:getAttribute(name)
        return self.attributes[name]
    end
    return cell
end

local function makeRow()
    return {
        icon = "part.dds",
        name = "Radiator",
        status = "Attention",
        statusIcon = "status.dds",
        statusColor = {0.95, 0.78, 0.02, 1},
        description = "Coolant leak",
        metrics = {
            {label = "Condition", value = "80%", barValue = 0.8, badWhenHigh = false},
            {label = "Stress", value = "20%", barValue = 0.2, badWhenHigh = true}
        }
    }
end

local function makeDialog(row)
    local dialog = {
        selectedTab = 1,
        expandedRows = {[row] = true},
        consumableSections = {{title = "Cooling", items = {row}}},
        componentSections = {},
        workSections = {},
        logTable = {},
        vehicleSpecsList = {},
        detailsList = {}
    }
    dialog.getCurrentSections = ADS_MaintenanceLogDialog.getCurrentSections
    return dialog
end

-- Regression for "attempt to index nil with 'setText'": a compact cell arrives
-- for an expanded row. The compact part of the row is still filled.
local row = makeRow()
local dialog = makeDialog(row)
local cell = newCell(COMPACT_ATTRIBUTES)
ADS_MaintenanceLogDialog.populateCellForItemInSection(dialog, dialog.detailsList, 1, 1, cell)
assertEqual(cell.attributes.partName.text, "Radiator", "the name is written into the compact cell")
assertEqual(cell.attributes.partStatus.text, "Attention", "the status is written into the compact cell")
assertContains(
    cell.attributes.expandIcon.imageFilename or "",
    "workshop_collapse.dds",
    "an expanded row shows the collapse glyph"
)

-- A cell that provides the metric block keeps receiving the metric rows.
row = makeRow()
dialog = makeDialog(row)
cell = newCell(EXPANDED_ATTRIBUTES)
ADS_MaintenanceLogDialog.populateCellForItemInSection(dialog, dialog.detailsList, 1, 1, cell)
assertEqual(cell.attributes.metricOneLabel.text, "Condition", "the first metric label is written")
assertEqual(cell.attributes.metricOneValue.text, "80%", "the first metric value is written")
assertEqual(cell.attributes.metricTwoLabel.text, "Stress", "the second metric label is written")
assertEqual(cell.attributes.metricThreeLabel.text, "", "unused metric rows are cleared")
assertEqual(cell.attributes.conditionDescription.text, "Coolant leak", "the condition text is written")

-- A cell from a foreign template is tolerated: the row stays empty, the list
-- keeps running.
row = makeRow()
dialog = makeDialog(row)
cell = newCell(FOREIGN_ATTRIBUTES)
ADS_MaintenanceLogDialog.populateCellForItemInSection(dialog, dialog.detailsList, 1, 1, cell)
assertNil(cell.attributes.worksTotalValue.text, "a foreign cell is left untouched")

-- The same contract covers the other list rows: each write lands on the
-- attribute its cell provides.
local logCell = newCell({"logEntryIcon", "logDate", "logType", "logHours"})
local logDialog = {
    logTable = {},
    vehicleSpecsList = {},
    detailsList = {},
    logData = {
        {
            categories = {{icon = "service.dds", labelKey = "type_service", fallback = "Service",
                color = {0.4, 0.6, 0.2, 1}}},
            entry = {date = {day = 15, month = 3, year = 2027}, conditionData = {operatingHours = 5.5}},
            totalCost = 1200
        }
    }
}
ADS_MaintenanceLogDialog.populateCellForItemInSection(logDialog, logDialog.logTable, 1, 1, logCell)
assertEqual(logCell.attributes.logType.text, "Service", "the record type is written")
assertContains(logCell.attributes.logDate.text or "", "2027", "the record date is written")
assertContains(logCell.attributes.logHours.text or "", "5.5", "the operating hours are written")
assertContains(logCell.attributes.logHours.text or "", "1200", "the record cost is written")
assertContains(logCell.attributes.logEntryIcon.imageFilename or "", "service.dds", "the category icon is written")
logDialog.logData[1].entry = {
    date = {day = 15, month = 3, year = 2027}, isManualService = true, operatingHours = 6.5
}
ADS_MaintenanceLogDialog.populateCellForItemInSection(logDialog, logDialog.logTable, 1, 1, logCell)
assertContains(logCell.attributes.logHours.text or "", "6.5", "manual operating hours do not require a snapshot")
assertContains(logCell.attributes.logHours.text or "", "1200", "manual receipt cost is written")

local specCell = newCell({"specIcon", "specLabel", "specDescription", "specValue"})
local specDialog = {
    logTable = {},
    vehicleSpecsList = {},
    detailsList = {},
    vehicleSpecRows = {
        {icon = "spec.dds", label = "Power", description = "Rated power", value = "150 hp", ratio = nil}
    }
}
ADS_MaintenanceLogDialog.populateCellForItemInSection(specDialog, specDialog.vehicleSpecsList, 1, 1, specCell)
assertEqual(specCell.attributes.specLabel.text, "Power", "the spec label is written")
assertEqual(specCell.attributes.specValue.text, "150 hp", "the spec value is written")
assertContains(specCell.attributes.specIcon.imageFilename or "", "spec.dds", "the spec icon is written")

local workRow = {icon = "work.dds", name = "Replace radiator", workType = "Repair", price = "1,200"}
local worksDialog = {
    selectedTab = 3,
    expandedRows = {},
    consumableSections = {},
    componentSections = {},
    workSections = {{title = "Completed", items = {workRow, {isTotal = true, totalCost = 1200}}}},
    logTable = {},
    vehicleSpecsList = {},
    detailsList = {}
}
worksDialog.getCurrentSections = ADS_MaintenanceLogDialog.getCurrentSections
local workCell = newCell({"workIcon", "workName", "workType", "workPrice", "tierBadge", "tierBadgeText"})
ADS_MaintenanceLogDialog.populateCellForItemInSection(worksDialog, worksDialog.detailsList, 1, 1, workCell)
assertEqual(workCell.attributes.workName.text, "Replace radiator", "the work name is written")
assertEqual(workCell.attributes.workType.text, "Repair", "the work type is written")
assertEqual(workCell.attributes.workPrice.text, "1,200", "the work price is written")
local totalCell = newCell({"worksTotalIcon", "worksTotalValue"})
ADS_MaintenanceLogDialog.populateCellForItemInSection(worksDialog, worksDialog.detailsList, 1, 2, totalCell)
assertContains(totalCell.attributes.worksTotalValue.text or "", "1200", "the works total is written")

print("ADS_MaintenanceLogCellTest: PASS")

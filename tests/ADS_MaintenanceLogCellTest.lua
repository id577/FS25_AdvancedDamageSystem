-- Maintenance log tests: the header figures, the timeline, the visit card and
-- the population of their cells. The list can repopulate a cached cell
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

local texts = {
    ads_log_header_over_hours = "Over %s h", ads_log_header_last = "Last: %s", ads_log_header_none = "None yet"
}
g_i18n = {
    getText = function(_, key)
        -- A key returned unchanged counts as a missing translation.
        return texts[key] or "#" .. key
    end,
    formatMoney = function(_, value)
        return tostring(math.floor(value + 0.5))
    end,
    formatPeriod = function(_, month)
        return "M" .. tostring(month)
    end
}

GuiUtils = {
    getNormalizedScreenValues = function(value)
        local x, y = value:match("([%-%d.]+)px ([%-%d.]+)px")
        return {tonumber(x) / 1920, tonumber(y) / 1080}
    end,
    checkOverlayOverlap = function(x, y, left, bottom, width, height)
        return x >= left and x <= left + width and y >= bottom and y <= bottom + height
    end
}
g_inputBinding = {getShowMouseCursor = function() return true end}

dofile("scripts/ADS_Utils.lua")
AdvancedDamageSystem = {
    STATUS = {INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair"},
    INSPECTION_TYPES = {STANDARD = "ads_spec_inspection_standard"}
}
ADS_Maintenance = {
    WORKER_SERVICE_LOG_LOCATION = "WORKER",
    PROCEDURE_TYPES = {
        REPLACE_COMPONENT = "replaceComponent", DISMANTLE_COMPONENT = "dismantleComponent",
        INSTALL_COMPONENT = "installComponent", REPAIR_COMPONENT = "repairComponent",
        QUICK_FIX_COMPONENT = "quickFixComponent", INSPECTION = "inspection", REPLACE_CONSUMABLE = "replaceConsumable",
        REPLACE_FLUID = "replaceFluid", TOP_UP_FLUID = "topUpFluid", LUBRICATE = "lubricate",
        REPAINT = "repaint", ADDITIONAL_WORK = "additionalWork"
    },
    PROCEDURE_PRIORITY = {repairComponent = 1, inspection = 2, replaceFluid = 3, additionalWork = 4},
    getVehicleSpec = function(vehicle) return vehicle.spec end,
    getLogRecordKey = function(entry) return entry.workOrderId or entry end,
    getBaselineLogEntry = function(vehicle) return vehicle.spec.maintenanceLog[1] end
}
ADS_Components = {getComponentDefinition = function() return nil end}
ADS_Consumables = {
    getConsumableNameKey = function(_, id) return id end,
    getConsumableIcon = function(_, key) return "consumables/" .. key .. ".dds" end
}
ADS_Workshop = {splitPriceLines = function() return {} end, getAggregatedPriceLines = function() return {} end}
ADS_VehicleSummaryTooltip = {updateStatusCards = function() end}
dofile("gui/dialogs/ADS_MaintenanceLogDialog.lua")
local D = ADS_MaintenanceLogDialog

local function newElement()
    local element = {position = {0, 0}, size = {1, 1}, text = "", visible = true,
        absPosition = {0, 0}, absSize = {1, 1}}
    function element:setText(value)
        -- The game cuts a text to the width of its element.
        self.text = value
        self.drawnWidth = math.min(#value * 7 / 1920, self.size[1])
    end
    function element:getTextWidth() return self.drawnWidth or 0 end
    function element:setTextColor(...) self.textColor = {...} end
    function element:setImageFilename(value) self.imageFilename = value end
    function element:setImageColor() end
    function element:setVisible(value) self.visible = value end
    function element:getIsVisible() return self.visible end
    function element:setPosition(x, y) self.position = {x, y} end
    function element:setSize(w, h) self.size = {w or self.size[1], h or self.size[2]} end
    function element:setDataSource() end
    function element:setDelegate() end
    function element:reloadData() end
    function element:deleteListItems() end
    function element:setSelectedItem(_, index) self.selectedItem = index end
    return element
end

-- Cells and the dialog take their elements from the saved XML.
local xml
do
    local file = assert(io.open("gui/dialogs/ADS_MaintenanceLogDialog.xml", "r"))
    xml = file:read("*a")
    file:close()
end
local function newCell(templateName)
    local cell = {attributes = {}}
    local body = assert(xml:match('<ListItem[^>]-name="' .. templateName .. '"[^>]*>(.-)</ListItem>'))
    for name in body:gmatch('name="([^"]+)"') do cell.attributes[name] = newElement() end
    function cell:getAttribute(name) return self.attributes[name] end
    return cell
end
local function px(value) return value * 1920 end

local function makeRow(name)
    return {
        icon = "part.dds",
        name = name or "Radiator",
        status = "Attention",
        statusColor = {0.95, 0.78, 0.02, 1},
        statusTooltip = {title = "status", text = "leak"},
        componentId = name or "Radiator",
        tierBadge = {text = "OEM", color = {0.1, 0.2, 0.4, 1}},
        metrics = {
            {label = "Condition", value = "80%", barValue = 0.8, badWhenHigh = false},
            {label = "Stress", value = "20%", barValue = 0.2, badWhenHigh = true}
        }
    }
end
local function makeDialog(items)
    local dialog = setmetatable({
        selectedTab = 2, expandedRows = {}, logData = {}, vehicleSpecRows = {}, componentHistory = {},
        consumableSections = {{title = "Cooling", items = items or {}}}, workSections = {},
        componentSections = {{title = "Cooling", items = items or {}}}
    }, {__index = D})
    for id in xml:gmatch('id="([^"]+)"') do dialog[id] = newElement() end
    dialog:rebuildDisplayRows()
    return dialog
end

-- Parts share a row in pairs; an expanded part gets a full row and the other
-- part of its pair stays next to it in the reading order.
local a, b, c = makeRow("Radiator"), makeRow("Fan"), makeRow("Pump")
local dialog = makeDialog({a, b, c})
assertEqual(dialog:getNumberOfItemsInSection(dialog.detailsList, 1), 2, "three parts take two rows")
assertEqual(dialog:getCellTypeForItemInSection(dialog.detailsList, 1, 1), "detailRowTemplate", "a pair uses the compact row")
local cell = newCell("detailRowTemplate")
dialog:populateCellForItemInSection(dialog.detailsList, 1, 1, cell)
assertEqual(cell.attributes.part1Name.text, "Radiator", "the left part is written")
assertEqual(cell.attributes.part2Name.text, "Fan", "the right part is written")
assertEqual(cell.attributes.part2Status.text, "Attention", "the status is written")
assertContains(cell.attributes.part1ExpandIcon.imageFilename, "workshop_expand.dds", "a compact part offers its details")
dialog:populateCellForItemInSection(dialog.detailsList, 1, 2, cell)
assertEqual(cell.attributes.part2Surface.visible, false, "a missing second part leaves no empty plate")
assertEqual(cell.attributes.part2tierBadge.visible, false, "a missing second part leaves no chip")

g_lastMousePosX, g_lastMousePosY = 0.75, 0.5
dialog:onClickDetailRow(dialog.detailsList, 1, 1)
assertEqual(dialog.expandedRows[b], true, "a click on the right half opens the right part")
dialog:rebuildDisplayRows()
assertEqual(dialog:getNumberOfItemsInSection(dialog.detailsList, 1), 3, "the open part has its own row")
assertEqual(dialog:getCellTypeForItemInSection(dialog.detailsList, 1, 1), "detailRowTemplate", "the left part keeps its place")
assertEqual(dialog:getCellTypeForItemInSection(dialog.detailsList, 1, 2), "detailExpandedRowTemplate", "the open part uses the full row")
cell = newCell("detailExpandedRowTemplate")
dialog:populateCellForItemInSection(dialog.detailsList, 1, 2, cell)
assertEqual(cell.attributes.part1Name.text, "Fan", "the open part is named")
assertContains(cell.attributes.part1ExpandIcon.imageFilename, "workshop_collapse.dds", "an open part shows the collapse glyph")
assertEqual(cell.attributes.metricOneValue.text, "80%", "the first reading is written")
assertEqual(cell.attributes.metricThreeLabel.text, "", "unused readings are cleared")
assertEqual(cell.attributes.part1Status.adsTooltipTarget.text, "leak", "the finding explains the status on hover")
assertEqual(cell.attributes.chartEmpty.visible, true, "a part without readings has an empty chart")

-- The chart draws one dot per reading, breaks its line at a new part and
-- writes out the reading under the cursor. Drawing stays inside the clip area.
local lines, rects = {}, 0
icons = 0
drawLine2D = function(x1, y1, x2, y2, _, r, _, b)
    lines[#lines + 1] = {x1, y1, x2, y2, red = r, blue = b}
end
drawFilledRect = function() rects = rects + 1 end
g_screenAspectRatio = 1
-- A strip is written down as the line it stands for.
Overlay = {new = function(path)
    local overlay = {}
    function overlay:setDimension(width, height) self.width, self.height = width, height end
    function overlay:setPosition(x, y) self.x, self.y = x, y end
    function overlay:setRotation(angle) self.angle = angle end
    function overlay:setColor(red, _, blue) self.red, self.blue = red, blue end
    function overlay:render()
        if path:find("chart_line", 1, true) then
            local y = self.y + self.height * 0.5
            lines[#lines + 1] = {self.x, y, self.x + self.width * math.cos(self.angle),
                y + self.width * math.sin(self.angle), red = self.red, blue = self.blue}
        elseif path:find("visit_repair", 1, true) then
            icons = icons + 1
        end
    end
    return overlay
end}
local function day(month) return {day = 1, month = month, year = 1} end
dialog.componentHistory = {Fan = {
    {resource = 1, isResourceExact = true, stressRatio = 0.1, isStressExact = true, operatingHours = 0, date = day(1)},
    {resource = 0.31, isResourceExact = false, operatingHours = 10, date = day(2)},
    {procedureType = "repairComponent", stressRatio = 0.05, isStressExact = true, operatingHours = 10, date = day(2)},
    {procedureType = "replaceComponent", isNewPart = true, resource = 1, isResourceExact = true, operatingHours = 15, date = day(3)},
    {resource = 0.74, isResourceExact = true, operatingHours = 20, date = day(4)}
}}
local savedX, savedY = g_lastMousePosX, g_lastMousePosY
g_lastMousePosX, g_lastMousePosY = nil, nil
local chart = cell.attributes.historyChart
chart.draw, chart.adsDrawsEvents = function() end, nil
dialog:populateCellForItemInSection(dialog.detailsList, 1, 2, cell)
dialog:populateCellForItemInSection(dialog.detailsList, 1, 2, cell)
chart:draw(0, 0, 1, 1)
assertEqual(cell.attributes.chartEmpty.visible, false, "readings replace the empty note")
local resourceLines, loadLines = {}, 0
for _, line in ipairs(lines) do
    if line.red == 0.35 and line.blue == 0.35 then resourceLines[#resourceLines + 1] = line else loadLines = loadLines + 1 end
end
assertEqual(#resourceLines, 2, "a new part starts a new line, and a reused cell draws once")
assertTrue(loadLines > 1, "the load is dashed over a visit that did not measure it")
assertTrue(math.abs(resourceLines[1][4] - 0.3) < 0.0001 or math.abs(resourceLines[1][2] - 0.3) < 0.0001, "a rough reading sits in its band")
assertEqual(icons, 2, "every work on the part has an icon")
assertContains(cell.attributes.chartResource.text, "74%", "the last reading is written by default")
assertEqual(cell.attributes.chartLoad.text, "#ads_ws_detail_accumulated_load -", "an unmeasured load stays unknown")
assertEqual(cell.attributes.chartFirstHours.text, "0.0 #ads_ws_hours_unit", "the scale starts at the first reading")
g_lastMousePosX, g_lastMousePosY = 0.5, 0.3
chart:draw(0, 0, 1, 1)
assertContains(cell.attributes.chartResource.text, "20-40%", "a rough reading shows its band only")
g_lastMousePosX, g_lastMousePosY = 0.5, 1.02
chart:draw(0, 0, 1, 1)
assertContains(cell.attributes.chartReading.text, "#ads_ws_detail_repair", "the work under the cursor is named")
assertContains(cell.attributes.chartLoad.text, "5%", "with the load it left")
lines = {}
chart:draw(0, 0.5, 1, 1)
for _, line in ipairs(lines) do
    assertTrue(math.min(line[2], line[4]) >= 0.4999, "lines stay inside the scrolled list")
end
g_lastMousePosX, g_lastMousePosY = savedX, savedY
dialog:onClickDetailRow(dialog.detailsList, 1, 2)
assertNil(dialog.expandedRows[b], "a click closes the open part")

-- An expanded consumable opens in its own column and leaves its neighbour.
dialog.selectedTab, dialog.expandedRows = 1, {[a] = true}
dialog:rebuildDisplayRows()
assertEqual(dialog:getNumberOfItemsInSection(dialog.detailsList, 1), 2, "an open consumable keeps its row")
assertEqual(dialog:getCellTypeForItemInSection(dialog.detailsList, 1, 1), "detailHalfRowTemplate", "its row is higher")
cell = newCell("detailHalfRowTemplate")
dialog:populateCellForItemInSection(dialog.detailsList, 1, 1, cell)
assertEqual(cell.attributes.part1Body.visible, true, "the open consumable shows its readings")
assertEqual(cell.attributes.part1metricTwoValue.text, "20%", "the reading is written")
assertEqual(cell.attributes.part2Body.visible, false, "its neighbour stays compact")
assertEqual(cell.attributes.part2Surface.visible, true, "its neighbour keeps its plate")
assertEqual(cell.attributes.part2metricOneBarTrack.visible, false, "its neighbour shows no readings")
a.metrics[2] = nil
assertEqual(dialog:getCellTypeForItemInSection(dialog.detailsList, 1, 1), "detailHalfShortRowTemplate", "one reading needs less height")
dialog.selectedTab = 2

-- The list can repopulate a cached cell of another template: the attributes
-- it lacks are skipped instead of indexing nil.
dialog.expandedRows = {[a] = true}
dialog:rebuildDisplayRows()
cell = newCell("detailRowTemplate")
dialog:populateCellForItemInSection(dialog.detailsList, 1, 1, cell)
assertEqual(cell.attributes.part1Name.text, "Radiator", "an open part still fills a compact cell")
dialog:populateCellForItemInSection(dialog.detailsList, 1, 1, newCell("specRowTemplate"))

-- A long name never runs under its chip or the status, and a reused cell
-- measures the next name at full width.
dialog = makeDialog({makeRow(string.rep("Hydraulic ", 6)), makeRow("Pump")})
cell = newCell("detailRowTemplate")
dialog:populateCellForItemInSection(dialog.detailsList, 1, 1, cell)
local name, chip = cell.attributes.part1Name, cell.attributes.part1tierBadge
assertTrue(47 + px(name.size[1]) <= px(chip.position[1]) + 1, "the name ends before its chip")
assertTrue(px(chip.position[1] + chip.size[1]) <= 370 - #"Attention" * 7, "the chip ends before the status")
dialog = makeDialog({makeRow("Transmission oil pump"), makeRow("Pump")})
dialog:populateCellForItemInSection(dialog.detailsList, 1, 1, cell)
assertTrue(math.abs(px(name.drawnWidth) - #"Transmission oil pump" * 7) < 0.01, "the next name is not cut to the old width")

-- One order is one visit of the timeline; its card lists the works, and the
-- header sums up the whole log.
local function date(month) return {day = 14, month = month, year = 2} end
local vehicle = {
    operatingTime = 46.3 * 3600000,
    getFullName = function() return "Tractor" end,
    getImageFilename = function() return "tractor.dds" end,
    spec = {maintenanceLog = {
        {type = "inspection", isVisible = false, date = date(1), price = 0, conditionData = {operatingHours = 6.3}},
        {type = "inspection", procedureType = "inspection", optionOne = "ads_spec_inspection_standard", date = date(2),
            price = 60, conditionData = {operatingHours = 41.7}},
        {type = "maintenance", procedureType = "replaceFluid", targetId = "motorOil", workOrderId = 7, date = date(3),
            price = 240, conditionData = {operatingHours = 46.1}},
        {type = "maintenance", procedureType = "replaceConsumable", targetId = "oilFilter", workOrderId = 7, date = date(3),
            price = 100, conditionData = {operatingHours = 46.1}}
    }}
}
ADS_Utils.getTierBadge = function() return nil end
ADS_Utils.getConsumableSizeBadge = function() return nil end
ADS_Utils.updateMoneyBoxLayout = function() end
g_currentMission = {getMoney = function() return 1000 end}
D.resolveHistoricalEntry = function(_, entry)
    return {conditionData = {}, confirmedData = {items = {consumables = {}, components = {}}}, source = entry}
end
D.buildHistoricalVehicleSpecs = function()
    return {{key = "enginePower", ratio = 0.9, kind = "percent"}, {key = "brakes", ratio = 0.5, kind = "percent"},
        {key = "steering"}}
end
dialog = makeDialog()
dialog.vehicle, dialog.selectedLogIndex = vehicle, 1
dialog:updateScreen()
assertEqual(#dialog.logData, 2, "the initialization record stays out of the timeline")
assertEqual(dialog.totalCostValue.text, "400", "the header sums all expenses")
assertEqual(dialog.costPerHourValue.text, "10", "hours before tracking do not dilute the hourly cost")
assertEqual(dialog.costPerHourNote.text, "Over 40.0 h", "the hourly cost names its hours")
assertEqual(dialog.servicesCompletedValue.text, "2", "services are counted by task")
assertEqual(dialog.servicesCompletedNote.text, "Last: 14 M3 2", "the last service is dated")
assertEqual(dialog.totalBreakdownsCountValue.text, "0", "no fault was repaired")
assertEqual(dialog.totalBreakdownsNote.text, "None yet", "an empty counter says so")
assertEqual(dialog.costSplitText1.text, "#ads_log_type_maintenance", "the split starts with services")
assertEqual(dialog.costSplitText2.text, "#ads_ws_section_other", "inspections join the other expenses")
assertEqual(dialog.costSplitBar3.visible, false, "a kind without expenses has no bar")
-- A bar without a colour stops the drawing of the whole window.
for _, id in ipairs({"costSplitBar1", "costSplitDot1"}) do
    assertEqual(dialog[id].color ~= nil and dialog[id].color[1], 0.482, "services keep their colour: " .. id)
end
assertEqual(dialog.costSplitBar2.color[1], 0.20, "other expenses keep their colour")
assertTrue(math.abs(px(dialog.costSplitBar1.size[1]) - 244 * 0.85) < 0.1, "the bar shows the share of the total")
-- The help of the total lists every kind, also those without expenses.
assertEqual(dialog.costTipValue1.text .. " " .. dialog.costTipShare1.text, "340 85%", "the help names the cost of services")
assertEqual(dialog.costTipValue2.text .. " " .. dialog.costTipShare2.text, "0 0%", "the help names a kind without expenses")
assertEqual(dialog.costTipBar2.visible, false, "a kind without expenses has an empty bar")
assertEqual(dialog.costTipValue4.text .. " " .. dialog.costTipShare4.text, "60 15%", "the help names the other expenses")
for index = 1, 4 do assertTrue(dialog["costTipDot" .. index].color ~= nil, "every kind has its colour") end
assertTrue(dialog:layoutSummaryTooltip({row = "summaryLogCostRow"}, 0.01, 0.05) > 0.1 and dialog.costTipRows.visible,
    "the split stands in the help of the total")
assertEqual(dialog:layoutSummaryTooltip({row = "summaryLogHourlyCostRow"}, 0, 0), 0, "other help takes no room for it")
assertEqual(dialog.costTipRows.visible, false, "other help has no split")
assertEqual(dialog.visitCost.text, "340", "the card shows the cost of its visit")
assertEqual(dialog.visitAccent.color[1], 0.482, "the card is marked with the colour of its visit")
assertContains(dialog.visitDate.text, "46.1", "the card shows the hours of its visit")
assertEqual(dialog.worksTitle.text, "#ads_log_tab_completed_works: 2", "the total is not counted as a work")

local logCell = newCell("logRowTemplate")
dialog:populateCellForItemInSection(dialog.logTable, 1, 1, logCell)
assertEqual(logCell.attributes.logType.text, "#ads_log_type_maintenance", "the visit type is written")
assertEqual(logCell.attributes.logWorks.text, "#motorOil, #oilFilter", "the works of the visit are named")
assertEqual(logCell.attributes.logCost.text, "340", "the visit cost is written")
assertContains(logCell.attributes.logDate.text, "14 M3 2", "the visit date is written")
assertEqual(logCell.attributes.logHours.text, "46.1 #ads_ws_hours_unit", "the operating hours are written")
assertEqual(logCell.attributes.logLineTop.visible, false, "the line starts at the newest visit")
assertEqual(logCell.attributes.logLineBottom.visible, true, "the line leads to the older visit")
dialog:populateCellForItemInSection(dialog.logTable, 1, 2, logCell)
assertEqual(logCell.attributes.logWorks.text, "#ads_spec_inspection_standard", "an inspection names its depth")
assertEqual(logCell.attributes.logLineBottom.visible, false, "the line ends at the oldest visit")

assertEqual(dialog:getNumberOfItemsInSection(dialog.worksList, 1), 1, "two works share a row, the total stands apart")
local workCell = newCell("workRowTemplate")
dialog:populateCellForItemInSection(dialog.worksList, 1, 1, workCell)
assertEqual(workCell.attributes.work2Name.text, "#oilFilter", "the second work is written")
assertEqual(workCell.attributes.work2Type.text, "#ads_ws_detail_replace", "the work type is written")
assertEqual(workCell.attributes.work2Price.text, "100", "the work price is written")
assertEqual(dialog.worksTotalValue.text, "340", "the total stands in its own row")
assertEqual(dialog.worksTotal.visible, true, "works close with their total")

-- The recorded state sits below the works without overlapping them.
local function bottom(element) return element.position[2] end
local function top(element) return element.position[2] + element.size[2] end
assertTrue(top(dialog.worksTitle) <= 552.01 / 1080 and top(dialog.worksList) <= bottom(dialog.worksTitle)
    and top(dialog.worksDivider) < bottom(dialog.worksTitle) and top(dialog.worksList) < bottom(dialog.worksDivider)
    and top(dialog.worksTotal) < bottom(dialog.worksList) and top(dialog.stateTitle) < bottom(dialog.worksTotal)
    and top(dialog.stateDivider) < bottom(dialog.stateTitle) and top(dialog.stateTabs) < bottom(dialog.stateDivider) and top(dialog.stateTabs) <= bottom(dialog.stateTitle)
    and top(dialog.detailsList) < bottom(dialog.stateTabs) and dialog.detailsList.size[2] > 0,
    "the blocks of the card follow each other")
assertEqual(dialog.worksEmptyText.visible, false, "a visit with works has no empty row")
assertEqual(dialog.emptyDetailsText.visible, true, "a visit without recorded parts says so")
assertTrue(dialog.emptyDetailsSurface.visible and top(dialog.emptyDetailsSurface) < bottom(dialog.stateTabs),
    "the note about missing data is a row under the tabs")
dialog:onClickPerformance()
assertNil(dialog:getTitleForSectionHeader(dialog.detailsList, 1), "the performance list needs no second title")
assertEqual(dialog.performanceTabSelection.visible, true, "the performance tab is marked")
assertEqual(dialog:getCellTypeForItemInSection(dialog.detailsList, 1, 1), "specRowTemplate", "readings use their own row")
local specCell = newCell("specRowTemplate")
dialog:populateCellForItemInSection(dialog.detailsList, 1, 1, specCell)
assertEqual(specCell.attributes.spec1Value.text, "90%", "the reading is written")
assertEqual(specCell.attributes.spec2BarFill.visible, true, "both readings have a bar")
dialog:onClickDetailRow(dialog.detailsList, 1, 1)
assertNil(next(dialog.expandedRows), "a performance reading does not expand")
dialog:populateCellForItemInSection(dialog.detailsList, 1, 2, specCell)
assertEqual(specCell.attributes.spec1NoDataPattern.visible, true, "an unknown reading shows the no-data pattern")
assertEqual(specCell.attributes.spec2Surface.visible, false, "an odd reading stands alone")

-- An inspection counts as a work, so the total matches the price of the visit.
vehicle.spec.maintenanceLog[#vehicle.spec.maintenanceLog + 1] = {type = "inspection", procedureType = "inspection",
    optionOne = "ads_spec_inspection_standard", workOrderId = 7, date = date(3), price = 150,
    conditionData = {operatingHours = 46.1}}
dialog:updateScreen()
assertEqual(dialog.worksTitle.text, "#ads_log_tab_completed_works: 3", "the inspection is counted")
assertEqual(dialog.worksTotalValue.text, "490", "the total includes the inspection")
assertEqual(dialog.worksTotalValue.text, dialog.visitCost.text, "the total matches the price of the visit")
workCell = newCell("workRowTemplate")
dialog:populateCellForItemInSection(dialog.worksList, 1, 2, workCell)
assertEqual(workCell.attributes.work1Name.text, "#ads_log_type_inspection", "the inspection is named")
assertEqual(workCell.attributes.work1Type.text, "#ads_spec_inspection_standard", "the inspection names its depth")
assertEqual(workCell.attributes.work1Price.text, "150", "the inspection has its price")
table.remove(vehicle.spec.maintenanceLog)

-- A single work takes the full width of the list.
assertEqual(dialog:getCellTypeForItemInSection(dialog.worksList, 1, 1), "workRowTemplate", "two works share a row")
dialog.selectedLogIndex = 2
dialog:updateScreen()
dialog:updateVisit()
assertEqual(dialog:getCellTypeForItemInSection(dialog.worksList, 1, 1), "workWideRowTemplate", "one work gets the full row")
workCell = newCell("workWideRowTemplate")
dialog:populateCellForItemInSection(dialog.worksList, 1, 1, workCell)
assertEqual(workCell.attributes.work1Name.text, "#ads_log_type_inspection", "the wide row names its work")
assertEqual(workCell.attributes.work1Price.text, "60", "the wide row shows its price")
dialog.selectedLogIndex = 1

-- A self-service receipt has works only and gives them the whole card.
vehicle.spec.maintenanceLog[#vehicle.spec.maintenanceLog + 1] = {type = "maintenance", procedureType = "lubricate",
    targetId = "ptoLubrication", isManualService = true, operatingHours = 46.2, date = date(4), price = 5}
dialog:updateScreen()
assertEqual(dialog.stateTabs.visible, false, "a receipt has no recorded state")
assertEqual(dialog.detailsList.visible, false, "a receipt has no state list")
assertEqual(dialog.emptyDetailsText.visible, false, "a receipt with works is not reported as empty")
assertEqual(dialog.selectedTab, 3, "the chosen tab is kept for the next visit")
assertContains(dialog.visitTitle.text, "#ads_log_type_manual_service", "the receipt is named")

-- A few cents for one stroke can be the entire service history.
do
    local formatMoney = g_i18n.formatMoney
    g_i18n.formatMoney = function(_, amount, decimals) return string.format("%." .. (decimals or 0) .. "f", amount) end
    vehicle.spec.maintenanceLog = {vehicle.spec.maintenanceLog[1], {type = "maintenance", procedureType = "lubricate",
        targetId = "implementChainLubrication", isManualService = true, operatingHours = 46.2, date = date(4), price = 0.064}}
    dialog:updateScreen()
    assertEqual(dialog.totalCostValue.text, "0.06", "the header shows the cost of one stroke")
    assertEqual(dialog.visitCost.text, "0.06", "the visit shows the oil cost")
    assertEqual(dialog.worksTotalValue.text, "0.06", "the work total shows the oil cost")
    assertEqual(dialog.costTipValue1.text, "0.06", "the cost split retains cents")
    assertEqual(dialog.costTipShare1.text, "100%", "the entire expense is oil")
    g_i18n.formatMoney = formatMoney
end

-- Before the first visit the card describes the initialization record.
vehicle.spec.maintenanceLog = {vehicle.spec.maintenanceLog[1]}
dialog:updateScreen()
assertEqual(dialog.emptylogText.visible, true, "an empty timeline says so")
assertEqual(dialog.visitTitle.text, "#ads_log_record_details_title", "the card is titled as a snapshot")
assertEqual(dialog.visitCost.text, "", "the snapshot has no cost")
assertEqual(dialog.worksList.visible, false, "the snapshot has no works")
assertEqual(dialog.worksTotal.visible, false, "without works there is no total")
assertEqual(dialog.worksTitle.text, "#ads_log_tab_completed_works: 0", "the works block stays and counts zero")
assertEqual(dialog.worksEmptyText.visible, true, "the works block says there were none")
assertTrue(top(dialog.worksEmptySurface) <= bottom(dialog.worksTitle)
    and top(dialog.stateTitle) < bottom(dialog.worksEmptySurface), "the empty works row stands between the titles")
assertEqual(dialog.costSplitTrack.visible, true, "an empty bar stays in place without expenses")

print("ADS_MaintenanceLogCellTest: PASS")

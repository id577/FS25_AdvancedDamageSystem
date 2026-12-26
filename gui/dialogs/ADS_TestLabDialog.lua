-- ==========================================================
--                         ADS TEST LAB
-- ==========================================================
-- Console-only tester window. Lists are snapshots rebuilt on explicit
-- refresh, target changes and command results. A draft belongs to one
-- selected row only. The server validates edits against the live object.
-- The component panel compares applied and draft effects for the selected part.
-- The Apply button sends only changed values, including one selected fault.
-- Consumable drafts group the applicable percentages and tier in one request.
-- Consumable badges show applied readings while the editor previews changes.
-- Vehicle editors use section-local selection. Only the selected system
-- polls live readings. A refresh never writes into an active manual draft.
-- Tools group existing console actions by purpose. Opposite actions share
-- one card, and only the active machine can invoke seat-based commands.
-- Only explicitly listed reports run on selection. Their unwrapped lines
-- are kept for console export until the selection or the snapshot changes.
-- One shared cell layout lets SmoothList recycle rows across all tabs.
-- Manual effects share numeric editing with other tabs and use compact component rows.
-- Tabs, list and note plate share the look of ADS_VehicleSetupDialog. Only
-- readings below the green bands and manual states get a coloured badge.
-- Pooled markers follow the selected component or consumable and filter tier.
ADS_TestLabDialog = ADS_TestLabDialog or {}
local M = ADS_TestLabDialog
local dialogMt = Class(M, MessageDialog)
local directory = g_currentModDirectory

local TABS = {
    {"vehicle", "vehicle_reliability"},
    {"components", "components"},
    {"consumables", "consumables"},
    {"effects", "performance_engine_power"},
    {"tools", "visit_repair"}
}

-- Navigation colours of the inventory page.
local TAB_COLOR = {0.8513, 0.8513, 0.8513, 1}
local TAB_ACTIVE_COLOR = {0.02, 0.02, 0.02, 1}

local METRICS = {"resource", "stress", "progress"}
local PERCENT_STEPS = {}
for i = 1, 101 do PERCENT_STEPS[i] = "" end

function M.t(key)
    return g_i18n:getText(key:sub(1, 4) == "ads_" and key or "ads_lab_" .. key)
end
local t = M.t

-- Standing reminders carry an asterisk, results of a command do not.
local function noteText(key)
    return "* " .. t(key)
end

local function number(value)
    return string.format("%.7g", value)
end

local function label(vehicle)
    return vehicle:getFullName()
end

local function keyOf(row)
    return (row.action or "view") .. "/" .. tostring(row.id)
end

local function scale(row)
    return row.unit == "%" and 100 or 1
end

local function componentPercent(fraction)
    return (string.format("%.1f", fraction * 100):gsub("%.0$", "")) .. "%"
end

local function display(row)
    if row.options and row.value then return t(row.options[row.value - row.min + 1]) end
    if type(row.value) == "number" then
        local value = row.value * scale(row)
        local unit = row.unit or ""
        if unit == "%" or unit == "°C" or unit == "h" then
            local decimals = math.abs(value) < 1 and 2 or 1
            local text = string.format("%." .. decimals .. "f", value):gsub("%.?0+$", "")
            if tonumber(text) == 0 and value ~= 0 then text = string.format("%.2g", value) end
            return text .. (unit == "%" and "" or " ") .. unit
        end
        return string.format("%.4g", value) .. (unit == "" and "" or " " .. unit)
    end
    return row.active and t("enabled") or ""
end

local function canTarget(vehicle)
    return vehicle ~= nil and not vehicle.isDeleted and not vehicle.isDeleting
        and not vehicle.markedForDeletion and ADS_TestLabEvent.isTargetAllowed(vehicle, g_localPlayer)
end

-- ----------------------------------------------------------
--                     LOCAL DIAGNOSTICS
-- ----------------------------------------------------------
-- Explicit shortcuts to existing console handlers. Commands which resolve
-- their own target are offered only while driving that exact machine.
-- Nothing from these rows is dispatched through the network event.
local function diagnosticRows(vehicle)
    local rows = {}
    local host = g_currentMission:getIsServer()
    local seated = vehicle.spec_AdvancedDamageSystem ~= nil and g_localPlayer:getCurrentVehicle() == vehicle
    local section = "editors"
    local function add(key, command, argument, options)
        local row = options or {}
        row.name, row.id, row.action = t(key), key, "localTool"
        row.command, row.argument = command, argument
        row.section, row.group = section, t("section_" .. section)
        row.detail = t("tool_" .. key)
        if command then
            row.consoleName = "ads_" .. (command == "spawnTestVehicle" and "spawn" or command)
        end
        rows[#rows + 1] = row
    end
    if ADS_VehicleSetupDialog.getBlockReason(vehicle) == nil then add("setup") end
    if ADS_PointEditor.isUsable(vehicle) then add("points") end
    local function report(key, command, argument, scope)
        add(key, command, argument, {report = true, scope = scope})
    end
    if seated then
        section = "reports"
        report("info", "getDebugVehicleInfo")
        report("profile", "vehicleProfileInfo")
        report("tyres", "tyreInfo")
        report("zones", "inspectionZones", "info")
        report("toolbox", "vehicleToolBox", "info")
        report("implements", "implEffects")
        if host then
            report("hydraulics", "hydraulicInfo")
            report("simulation", "hydraulicSim", "info")
            report("harvest", "harvestInfo")
            report("worker", "aiWorker", "status")
        end
        section = "workshop"
        report("serviceState", "getServiceState")
        report("log", "showServiceLog")
        report("warranty", "warrantyInfo")
        report("queue", "dealerQueueInfo", nil, "dealer")
    end
    section = "checks"
    if seated then
        add("pointMarkers", "inspectionPoints", "draw on", {primary = "draw", secondary = "hide", alternate = "draw off"})
        if host then
            add("starterLog", "starterTrace", "on", {primary = "traceOn", secondary = "traceOff", alternate = "off"})
            add("fanCycle", "reverseFan", "start", {primary = "fanOn", secondary = "fanOff", alternate = "stop"})
        end
    end
    if host then
        add("debug", "debug", nil, {scope = "global", confirm = true, primary = ADS_Config.DEBUG and "disableDebug" or "enableDebug"})
        section = "preparation"
        add("spawn", "spawnTestVehicle", nil, {scope = "session", confirm = true, input = "model"})
        add("spawnNext", "spawnTestVehicle", "next", {scope = "session", confirm = true})
        add("spawnClear", "spawnTestVehicle", "clear", {scope = "session", confirm = true})
        if seated then
            add("parts", "spawnPartsBox", nil, {confirm = true, input = "partId"})
            add("randomParts", "randomizeComponents", nil, {confirm = true})
            add("randomFluids", "randomizeConsumables", nil, {confirm = true})
        end
    end
    return rows
end

-- Keep report scrolling independent of the selected command in the main list.
local Report = {}

function Report:getNumberOfSections()
    return 1
end

function Report:getNumberOfItemsInSection()
    return #self.lines
end

function Report:getCellTypeForItemInSection()
    return "reportLine"
end

function Report:populateCellForItemInSection(_, _, index, cell)
    cell:getAttribute("lineShade"):setVisible(self.shaded[index] == true)
    cell:getAttribute("line"):setText(self.lines[index])
end

local function wrapReport(lines, text, layout)
    local function fits(value)
        return getTextWidth(layout[2], value) <= layout[1]
    end
    for raw in (text .. "\n"):gmatch("([^\n]*)\n") do
        local line = ""
        for word in raw:gmatch("%S+") do
            local candidate = line == "" and word or line .. " " .. word
            if line ~= "" and not fits(candidate) then
                lines[#lines + 1] = line
                line, candidate = "", word
            end
            -- Long XML paths and identifiers may have no whitespace.
            if line == "" and not fits(word) then
                for i = 0, utf8Strlen(word) - 1 do
                    local char = utf8Substr(word, i, 1)
                    if line ~= "" and not fits(line .. char) then
                        lines[#lines + 1] = line
                        line = ""
                    end
                    line = line .. char
                end
            else
                line = candidate
            end
        end
        lines[#lines + 1] = line
    end
end

-- Lines of 20px in the 320px report list.
local REPORT_ROWS = 16

function M:refreshReport(row)
    local vehicle = self.vehicle
    local report = self.report
    report.raw, report.lines, report.shaded = {}, {}, {}
    if not ADS_TestLabEvent.canUse() or not canTarget(vehicle) or g_localPlayer:getCurrentVehicle() ~= vehicle then
        report.lines[1] = t("unavailable")
    else
        local context = {
            getTargetVehicle = function() return vehicle end,
            reportLine = function(line) report.raw[#report.raw + 1] = tostring(line) end
        }
        local ok, err = pcall(AdvancedDamageSystem.ConsoleCommands[row.command], context, row.argument)
        if not ok then
            Logging.error("ADS Test Lab report %s: %s", row.command, tostring(err))
            report.raw = {}
            report.lines[1] = t("reportError")
        elseif #report.raw == 0 then
            report.lines[1] = t("reportEmpty")
        else
            -- Keep wrapped continuations on the same background as their source.
            local layout = GuiUtils.getNormalizedScreenValues("430px 13px")
            for i, line in ipairs(report.raw) do
                local first = #report.lines + 1
                if not line:find("[\r\n]") and getTextWidth(layout[2], line) <= layout[1] then
                    report.lines[first] = line
                else
                    wrapReport(report.lines, line, layout)
                end
                if i % 2 == 1 then
                    for j = first, #report.lines do report.shaded[j] = true end
                end
            end
        end
    end
    self.secondaryButton:setVisible(#report.raw > 0)
    self.reportList:reloadData()
    self.reportSliderBox:setVisible(#report.lines > REPORT_ROWS)
    self.reportList:setSelectedItem(1, 1, true, false)
end

function M:runTool(row, argument)
    local vehicle = self.vehicle
    -- Recheck eligibility after confirmation, including the two editors.
    for _, tool in ipairs(diagnosticRows(vehicle)) do
        if tool.id == row.id then
            if tool.command == nil then
                self:close()
                if tool.id == "setup" then ADS_VehicleSetupDialog.open(vehicle)
                else ADS_PointEditor.open(vehicle) end
                return
            end
            local commands = AdvancedDamageSystem.ConsoleCommands
            commands[tool.command](commands, argument)
            self.statusLine:setText(tool.id == "debug" and t(ADS_Config.DEBUG and "debugEnabled" or "debugDisabled") or t("console"))
            if canTarget(vehicle) then self:reloadRows(keyOf(row)) end
            return
        end
    end
    self.statusLine:setText(t("unavailable"))
end

-- ==========================================================
--                       DIALOG LIFECYCLE
-- ==========================================================

function M.open(targets)
    if ADS_Utils.isHeadlessServer() or not ADS_TestLabEvent.canUse() or not canTarget(targets[1]) then return end
    if rawget(M, "INSTANCE") == nil then
        local dialog = MessageDialog.new(nil, dialogMt)
        dialog.rows, dialog.sections = {}, {}
        g_gui:loadGui(directory .. "gui/dialogs/ADS_TestLabDialog.xml", "ADS_TestLabDialog", dialog)
        M.INSTANCE = dialog
    end
    M.INSTANCE.targets = targets
    g_gui:showDialog("ADS_TestLabDialog")
end

function M:onOpen()
    M:superClass().onOpen(self)
    self.componentTextWidth = GuiUtils.getNormalizedScreenValues("286px 0px")[1]
    self.iconTextWidth = GuiUtils.getNormalizedScreenValues("408px 0px")[1]
    self.iconOffset = GuiUtils.getNormalizedScreenValues("36px 0px")[1]
    self.namePosition = GuiUtils.getNormalizedScreenValues("12px 18px")
    self.vehicleNamePosition = GuiUtils.getNormalizedScreenValues("12px 11px")
    self.detailPosition = GuiUtils.getNormalizedScreenValues("12px 3px")
    self.rowTextWidth = GuiUtils.getNormalizedScreenValues("444px 0px")[1]
    for _, name in ipairs(METRICS) do
        self[name .. "Input"].labMetric = name
        self[name .. "Slider"].labMetric = name
        self[name .. "Slider"]:setTexts(PERCENT_STEPS)
    end
    self.report = self.report or setmetatable({raw = {}, lines = {}, shaded = {}}, {__index = Report})
    self.reportList:setDataSource(self.report)
    self.itemList:setDataSource(self)
    self.itemList:setDelegate(self)
    for i, tab in ipairs(TABS) do
        self["tabButton" .. i].labTab = tab[1]
        self["tabText" .. i]:setText(t(tab[1]))
        self["tabIcon" .. i]:setImageFilename(directory .. "images/icons/workshop/summary/workshop_" .. tab[2] .. ".dds")
    end
    local names = {}
    for i, vehicle in ipairs(self.targets) do names[i] = i .. " / " .. #self.targets .. "    " .. label(vehicle) end
    self.tab = TABS[1][1]
    self.machineOption:setTexts(names)
    self.machineOption:setState(1)
    self:onMachine(1)
end

function M:onClose()
    self.targets, self.vehicle, self.selected, self.pending = nil, nil, nil, nil
    self.report.raw, self.report.lines, self.report.shaded = {}, {}, {}
    self.part, self.consumable, self.submitted, self.refreshDelay = nil, nil, nil, nil
    self.rows, self.allRows, self.matchedFailures, self.sections = {}, {}, nil, {}
    self.sampleRequest, self.sampleDelay = nil, nil
    M:superClass().onClose(self)
end

function M:onClickClose()
    self:close()
end

function M:update(dt)
    M:superClass().update(self, dt)
    local vehicle = self.vehicle
    if vehicle ~= nil and (vehicle.isDeleted or vehicle.isDeleting or vehicle.markedForDeletion) then
        self:close()
    elseif self.refreshDelay ~= nil then
        -- The reply can arrive before the machine's dirty groups. Refresh
        -- once, and only if the tester hasn't started another edit.
        self.refreshDelay = self.refreshDelay - dt
        if self.refreshDelay <= 0 then
            self.refreshDelay = nil
            self:refreshSubmitted()
        end
    end
    if self.sampleDelay then
        self.sampleDelay = self.sampleDelay - dt
        if self.sampleDelay <= 0 then self:sampleSystem() end
    end
end

function M:onMachine(index)
    local vehicle = self.targets[index]
    if self.pending ~= nil or not canTarget(vehicle) then
        self.machineOption:setState(self.machineIndex or 1)
        self.statusLine:setText(t("unavailable"))
        return
    end
    self.vehicle, self.machineIndex = vehicle, index
    self:setTab(self.tab)
end

function M:onTab(button)
    self:setTab(button.labTab)
end

function M:setTab(tab, selection)
    self.tab = tab
    local reset = tab == "vehicle" and self.vehicle.spec_AdvancedDamageSystem ~= nil
    self.resetControlsButton:setVisible(reset)
    self.statusLine:setSize(GuiUtils.getNormalizedScreenValues(reset and "838px 36px" or "1118px 36px")[1])
    if self.pending == nil then self.statusLine:setText(noteText(tab == "tools" and "toolsHint" or "notice")) end
    for i, entry in ipairs(TABS) do
        local active = tab == entry[1]
        local color = active and TAB_ACTIVE_COLOR or TAB_COLOR
        self["tabSelection" .. i]:setVisible(active)
        self["tabText" .. i]:setTextColor(unpack(color))
        self["tabIcon" .. i]:setImageColor(nil, unpack(color))
    end
    self.lifeHeader:setVisible(tab == "components")
    self.valueHeader:setVisible(tab == "components" or tab == "vehicle")
    self.valueHeader:setText(t(tab == "components" and "stress" or "value"))
    self.searchBox:setText("")
    self:reloadRows(selection)
end

-- ==========================================================
--                        CATALOG LIST
-- ==========================================================

-- Workshop service icons use the consumable key except for exterior
-- readings, deposits, frame fasteners and shared grease icons.
local CONSUMABLE_ICONS = {
    radiatorClogging = "components/radiator.dds",
    airIntakeClogging = "consumables/airFilter.dds",
    engineDeposits = "components/cylinderPistonCranktrain.dds",
    implementFasteners = "components/implementFrame.dds",
    implementChainLubrication = "consumables/workUnitLubrication.dds"
}

local function sourceRows(vehicle, tab)
    if tab == "tools" then return diagnosticRows(vehicle) end
    if tab == "components" or tab == "effects" then
        return ADS_TestLabCatalog.rows(vehicle, tab)
    end
    local rows = ADS_TestLabTools.rows(vehicle, tab)
    if tab == "consumables" then
        local loader = ADS_ImplementState.isSupportedFrontLoader(vehicle)
        for _, row in ipairs(rows) do
            local key = loader and row.id == "implementJointLubrication" and "loaderLubrication" or row.id
            if key ~= row.id then row.name = t("ads_ws_consumable_loader_lubrication") end
            row.icon = "images/icons/service/" .. (CONSUMABLE_ICONS[key]
                or ADS_Consumables.getHarvestLubricationIcon(vehicle, key) or "consumables/" .. key .. ".dds")
        end
    elseif tab == "vehicle" then
        for _, row in ipairs(rows) do row.group = t("section_" .. row.section) end
    end
    return rows
end

function M:reloadRows(selection)
    if not canTarget(self.vehicle) then self:close() return end
    local vehicle = self.vehicle
    local hours = ADS_Utils.getOperatingHours(vehicle)
    self.machineInfo:setText(label(vehicle) .. "    /    " .. string.format(t("hours"), hours))
    self.allRows = sourceRows(vehicle, self.tab)
    self:filterRows(selection)
end

function M:onRefresh()
    self:reloadRows(self.selected and keyOf(self.selected))
end

function M:onSearch()
    self:filterRows()
end

function M:onClearSearch()
    self.searchBox:setText("")
    self:filterRows()
end

function M:filterRows(selection)
    local upper = utf8ToUpper or string.upper
    local query = upper(self.searchBox:getText())
    self.searchHint:setVisible(query == "")
    local index, selectedSection = 1, 1
    self.rows, self.sections = {}, {}
    self.matchedFailures = {}
    for _, row in ipairs(self.allRows) do
        local haystack = row.name .. " " .. tostring(row.id) .. " " .. (row.group or "") .. " " .. tostring(row.registryId or "")
        if row.consoleName then
            haystack = haystack .. " " .. row.consoleName .. " " .. (row.primary and t(row.primary) or "")
                .. " " .. (row.secondary and t(row.secondary) or "")
        end
        local matches = query == "" or upper(haystack):find(query, 1, true)
        if not matches and row.fields ~= nil then
            for _, field in ipairs(row.fields) do
                if upper(field.name .. " " .. field.id):find(query, 1, true) then
                    matches = true
                    break
                end
            end
        end
        if not matches and row.failures ~= nil then
            for i, fault in ipairs(row.failures) do
                if upper(fault.name .. " " .. fault.id .. " " .. tostring(fault.registryId)):find(query, 1, true) then
                    matches = true
                    self.matchedFailures[row] = i
                    break
                end
            end
        end
        if matches then
            local section = self.sections[#self.sections]
            if section == nil or section.id ~= row.section then
                section = {id = row.section, offset = #self.rows, count = 0}
                self.sections[#self.sections + 1] = section
            end
            section.count = section.count + 1
            self.rows[#self.rows + 1] = row
            if keyOf(row) == selection then index, selectedSection = #self.rows, #self.sections end
        end
    end
    self.listTitle:setText(t(self.tab) .. "  /  " .. #self.rows)
    self.emptyText:setText(t(self.tab == "tools" and #self.allRows == 0 and "toolsEmpty" or "empty"))
    self.emptyText:setVisible(#self.rows == 0)
    self.reloading = true
    self.itemList:reloadData()
    -- Rows are 41px and headings 30px, both followed by a 3px gap.
    local headings = self.sections[1] ~= nil and self.sections[1].id ~= nil and #self.sections or 0
    self.listSliderBox:setVisible(#self.rows * 44 + headings * 33 > 528)
    if #self.rows > 0 then self.itemList:setSelectedItem(selectedSection, index - self.sections[selectedSection].offset, true, false) end
    self.reloading = false
    self:selectRow(self.rows[index])
end

function M:getNumberOfSections()
    return math.max(1, #self.sections)
end

function M:getTitleForSectionHeader(_, section)
    local group = self.sections[section]
    return group and group.id and t("section_" .. group.id)
end

function M:getNumberOfItemsInSection(_, section)
    local group = self.sections[section or 1]
    return group and group.count or 0
end

local function sectionRow(self, section, index)
    local group = self.sections[section or 1]
    return group and index and index > 0 and index <= group.count and self.rows[group.offset + index] or nil
end

function M:getCellTypeForItemInSection()
    return "testRow"
end

local function consumableBadge(row, tier)
    return ADS_Utils.getTierBadge(row.isGrease and "grease" or "consumable", tier)
end

local function consumableMetric(row)
    if row.lubrication ~= nil then
        return t("ads_ws_detail_lubrication"), row.lubrication
    end
    local field = row.fields[1]
    if row.id == "battery" and row.fields[2] ~= nil then field = row.fields[2] end
    if field == nil then return end
    local label = field.name
    if row.isGrease then label = t("ads_ws_detail_lubrication")
    elseif row.id == "implementFasteners" then label = t("ads_ws_detail_fasteners") end
    return label, field.value, field
end

-- Good readings and plain facts are text only.
local function needsAttention(color)
    local colors = ADS_Utils.VALUE_BADGE_COLORS
    return color ~= colors.ideal and color ~= colors.green and color ~= colors.blue
end

function M:populateCellForItemInSection(_, section, index, cell)
    local row = sectionRow(self, section, index)
    if row == nil then return end
    local colors = ADS_Utils.VALUE_BADGE_COLORS
    -- Visible cells may retain their previous template even after a forced
    -- reload. Always bind both badge slots and the available text width.
    local paired = row.stress ~= nil
    local life, lifeValue = cell:getAttribute("lifeBadge"), cell:getAttribute("lifeValue")
    local badge, value = cell:getAttribute("rowBadge"), cell:getAttribute("rowValue")
    local text
    local subtitle = tostring(row.id)
    if row.fields ~= nil then
        local label, reading, primary = consumableMetric(row)
        local summary = {}
        for _, field in ipairs(row.fields) do
            if field ~= primary then
                summary[#summary + 1] = field.name .. "  " .. componentPercent(field.value)
            end
        end
        if #summary > 0 then subtitle = table.concat(summary, "    /    ") end
        text = ""
        if reading ~= nil then
            local inverted = row.id == "engineDeposits" or (primary ~= nil and primary.id == "clogging")
            badge.color = ADS_Utils.getValueBadgeColor(inverted and 1 - reading or reading, 0.8, 0.6, 0.4, 0.2)
            text = label .. "  " .. componentPercent(reading)
        end
    elseif paired then
        life.color = ADS_Utils.getValueBadgeColor(row.value, 0.8, 0.6, 0.4, 0.2)
        lifeValue:setText(componentPercent(row.value))
        local ratio = ADS_Components.getComponentStressRatio({resource = row.value, stress = row.stress})
        badge.color = ADS_Utils.getValueBadgeColor(1 - ratio, 0.8, 0.6, 0.4, 0.2)
        text = componentPercent(row.stress)
    else
        badge.color = row.action == "resource" and ADS_Utils.getValueBadgeColor(row.value, 0.8, 0.6, 0.4, 0.2)
            or row.active and colors.orange or colors.blue
        text = row.active == false and "" or display(row)
    end
    local manual = row.manual or row.frozen
    if manual then
        life.color = colors.orange
        lifeValue:setText(t("manual"))
    end
    life:setVisible((paired or manual == true) and needsAttention(life.color))
    lifeValue:setVisible(paired or manual == true)
    badge:setVisible(text ~= "" and needsAttention(badge.color))
    value:setVisible(text ~= "")
    value:setText(text)
    local name, detail = cell:getAttribute("rowName"), cell:getAttribute("rowDetail")
    local icon = cell:getAttribute("rowIcon")
    icon:setVisible(row.icon ~= nil)
    if row.icon ~= nil and icon.labFilename ~= row.icon then
        icon:setImageFilename(directory .. row.icon)
        icon.labFilename = row.icon
    end
    local offset = row.icon ~= nil and self.iconOffset or 0
    local namePosition = row.section and self.vehicleNamePosition or self.namePosition
    name:setPosition(namePosition[1] + offset, namePosition[2])
    detail:setVisible(row.section == nil)
    detail:setPosition(self.detailPosition[1] + offset, self.detailPosition[2])
    local width = (paired or manual) and self.componentTextWidth or row.icon ~= nil and self.iconTextWidth or self.rowTextWidth
    name:setSize(width)
    detail:setSize(width)
    name:setText(row.name)
    if row.section == nil and row.group ~= nil and row.group ~= t(self.tab) then subtitle = row.group .. "    /    " .. subtitle end
    if row.failures ~= nil and row.failures[1] ~= nil and row.failures[1].active then
        subtitle = t("faultShort") .. " " .. display(row.failures[1]) .. "    /    " .. subtitle
    end
    if row.defect then subtitle = subtitle .. "    /    " .. t("defect") end
    detail:setText(subtitle)
end

function M:onListSelectionChanged(_, section, index)
    local row = sectionRow(self, section, index)
    if not self.reloading and row and row ~= self.selected then self:selectRow(row) end
end

M.onRow = M.onListSelectionChanged

-- ==========================================================
--                     COMPONENT EDITOR
-- ==========================================================

local function readNumber(input)
    local normalized = input:getText():gsub(",", ".")
    local value = tonumber(normalized)
    if value ~= nil and value == value and math.abs(value) < math.huge then return value end
end

local function setMetric(self, name, value)
    local text = number(value * 100)
    self[name .. "Input"]:setText(text)
    self[name .. "Slider"]:setState(math.min(101, math.floor(value * 100 + 0.5) + 1))
    self.part[name] = value
    self.part[name .. "Original"] = text
end

-- Keep the full original precision if the tester edited a different field.
local function metricValue(self, name)
    local input, draft = self[name .. "Input"], self.part
    if input:getText() == draft[name .. "Original"] then return draft[name] end
    local percent = readNumber(input)
    if percent == nil or percent < 0 or (name ~= "stress" and percent > 100) then return nil end
    return percent / 100
end

local function position(element, x, y)
    local xy = GuiUtils.getNormalizedScreenValues(string.format("%dpx %dpx", x, y))
    element:setPosition(xy[1], xy[2])
end

-- Eight covers the current registry, including combined wear and failures.
local EFFECT_ROWS = 8

local function showNotePage(self, index)
    local changes = (self.part or self.consumable).changes
    local count = math.max(1, math.ceil(#changes / EFFECT_ROWS))
    self.notePage = math.min(index, count)
    self.notePrev:setVisible(count > 1)
    self.noteNext:setVisible(count > 1)
    self.noteCounter:setVisible(count > 1)
    self.noteCounter:setText(self.notePage .. " / " .. count)
    self.currentHeading:setVisible(#changes > 0)
    self.draftHeading:setVisible(#changes > 0)
    self.noEffects:setVisible(#changes == 0)
    for i = 1, EFFECT_ROWS do
        local change = changes[(self.notePage - 1) * EFFECT_ROWS + i]
        self["effectRow" .. i]:setVisible(change ~= nil)
        if change ~= nil then
            self["effectName" .. i]:setText(change.name)
            self["currentValue" .. i]:setText(change.current)
            self["draftValue" .. i]:setText(change.draft)
            local badge = self["changeBadge" .. i]
            badge:setVisible(change.direction ~= 0)
            badge.color = change.direction > 0 and ADS_Utils.VALUE_BADGE_COLORS.orange or ADS_Utils.VALUE_BADGE_COLORS.ideal
        end
    end
end

function M:onNotePage(button)
    local count = math.ceil(#(self.part or self.consumable).changes / EFFECT_ROWS)
    if count < 2 then return end
    local delta = button == self.notePrev and -1 or 1
    showNotePage(self, (self.notePage - 1 + delta) % count + 1)
end

-- Cache the applied snapshot per selection. Moving a slider recalculates
-- only the selected component, without mutating its saved failures.
local function updatePreview(self)
    local part, row = self.part, self.selected
    local resource = metricValue(self, "resource")
    local progress = part.enabled and metricValue(self, "progress") or nil
    if resource == nil or (part.enabled and progress == nil) then return end
    local failures = row.activeFailures
    if part.failure ~= nil and failures[part.failure.id] ~= progress then
        failures = {}
        for id, value in pairs(row.activeFailures) do failures[id] = value end
        failures[part.failure.id] = progress
    end
    local draft = part.current
    if resource ~= row.value or failures ~= row.activeFailures then
        draft = ADS_VehiclePerformance.previewComponentEffects(self.vehicle, row.id, resource, failures)
    end
    part.changes = ADS_TestLabCatalog.effectChanges(part.current, draft)
    showNotePage(self, self.notePage or 1)
end

local function updateFailureControls(self)
    local part = self.part
    self.progressControl:setVisible(part.failure ~= nil)
    self.progressTitle:setDisabled(not part.enabled)
    self.progressInput:setDisabled(not part.enabled)
    self.progressSlider:setDisabled(not part.enabled)
    self.progressUnit:setDisabled(not part.enabled)
    updatePreview(self)
end

local function bindTicks(self, slider, ticks)
    slider.labMarkers = slider.labMarkers or {}
    local markers = slider.labMarkers
    if #ticks > #markers then
        for i = #markers + 1, #ticks do
            markers[i] = self.effectTickTemplate:clone(slider, false, true)
        end
        -- addElement moves an existing child to the end of the draw order.
        -- The track and fill stay behind the ticks, the native thumb above them.
        slider:addElement(slider.sliderElement)
    end
    for i, fraction in ipairs(ticks) do
        local marker = markers[i]
        marker:setPosition(fraction * slider.size[1] - marker.size[1] * 0.5, nil)
        marker:setVisible(true)
    end
    for i = #ticks + 1, #markers do markers[i]:setVisible(false) end
end

local function chooseFailure(self, index)
    local part = self.part
    self.notePage = 1
    part.index, part.failure = index, part.failures[index]
    part.enabled = part.failure ~= nil and part.failure.active == true
    self.failureToggle:setIsChecked(part.enabled, true)
    if part.failure ~= nil then setMetric(self, "progress", part.failure.value or 0) end
    bindTicks(self, self.progressSlider, ADS_TestLabCatalog.effectTicks(self.vehicle, part.failure))
    updateFailureControls(self)
end

function M:selectComponent(row)
    local failures = row.failures
    local matched = self.matchedFailures[row]
    self.part = {failures = failures, defect = row.defect, revision = 0}
    self.part.current = ADS_VehiclePerformance.previewComponentEffects(self.vehicle, row.id, row.value, row.activeFailures)
    position(self.resourceControl, 20, row.isTyre and 502 or 458)
    position(self.componentNotes, 20, row.isTyre and 286 or #failures == 0 and 176 or 66)
    self.stressControl:setVisible(row.stress ~= nil)
    self.defectControl:setVisible(row.stress ~= nil)
    self.failureControl:setVisible(#failures > 0)
    self.failureLabel:setVisible(#failures == 1)
    self.failureOption:setVisible(#failures > 1)
    setMetric(self, "resource", row.value)
    bindTicks(self, self.resourceSlider, ADS_TestLabCatalog.effectTicks(self.vehicle, row))
    if row.stress ~= nil then
        setMetric(self, "stress", row.stress)
        self.defectOption:setIsChecked(row.defect, true)
    end
    if #failures > 1 then
        local names = {}
        for i, failure in ipairs(failures) do
            names[i] = failure.name .. (failure.active and "  /  " .. display(failure) or "")
        end
        self.failureOption:setTexts(names)
        self.failureOption:setState(matched or 1)
    end
    chooseFailure(self, matched or 1)
end

function M:onMetricInput(input)
    local name = input.labMetric
    if self.part == nil or (name == "progress" and not self.part.enabled) then return end
    if name == "stress" then self.part.resetStress = nil end
    local value = metricValue(self, name)
    self.part.revision = self.part.revision + 1
    if value == nil then return end
    self[name .. "Slider"]:setState(math.min(101, math.floor(value * 100 + 0.5) + 1))
    if name ~= "stress" then updatePreview(self) end
end

function M:onMetricSlider(index, slider)
    if self.part == nil or (slider.labMetric == "progress" and not self.part.enabled) then return end
    if slider.labMetric == "stress" then self.part.resetStress = nil end
    self[slider.labMetric .. "Input"]:setText(tostring(index - 1))
    self.part.revision = self.part.revision + 1
    if slider.labMetric ~= "stress" then updatePreview(self) end
end

function M:onDefect()
    self.part.defect = self.defectOption:getIsChecked()
    self.part.revision = self.part.revision + 1
end

function M:onFailureChoice(index)
    local part = self.part
    if part == nil or part.failure == nil then return end
    if part.enabled ~= part.failure.active or (part.enabled and metricValue(self, "progress") ~= part.failure.value) then
        self.failureOption:setState(part.index)
        self.statusLine:setText(t("applyFirst"))
        return
    end
    chooseFailure(self, index)
    part.revision = part.revision + 1
end

function M:onFailureToggle()
    local part = self.part
    part.enabled = self.failureToggle:getIsChecked()
    part.revision = part.revision + 1
    updateFailureControls(self)
    if not part.enabled and part.failure.active and self.selected.stress ~= nil then
        -- Mirror the server's automatic reset, but preserve explicit edits on undo.
        if metricValue(self, "stress") == self.selected.stress then
            part.resetStress = true
            setMetric(self, "stress", 0)
        end
        self.statusLine:setText(t("pendingRemoval"))
    else
        if part.resetStress then
            setMetric(self, "stress", self.selected.stress)
            part.resetStress = nil
        end
        self.statusLine:setText(part.enabled ~= part.failure.active and t("pendingFault") or noteText("notice"))
    end
end

function M:applyComponent()
    local part, row = self.part, self.selected
    local resource = metricValue(self, "resource")
    local stress = row.stress ~= nil and metricValue(self, "stress")
    local progress = part.enabled and metricValue(self, "progress")
    if resource == nil or stress == nil or progress == nil then
        self.statusLine:setText(t("invalid"))
        return
    end
    local failure = part.failure
    local faultChanged = failure ~= nil and (part.enabled ~= failure.active or (part.enabled and progress ~= failure.value))
    local extra = {}
    local removing = failure ~= nil and failure.active and not part.enabled
    if row.stress ~= nil and not part.resetStress and (stress ~= row.stress or removing) then
        extra[#extra + 1] = "stress=" .. tostring(stress)
    end
    if part.defect ~= row.defect then extra[#extra + 1] = "defect=" .. tostring(part.defect) end
    if faultChanged then
        extra[#extra + 1] = "failure=" .. failure.id
        extra[#extra + 1] = "progress=" .. (part.enabled and tostring(progress) or "remove")
    end
    if resource == row.value and #extra == 0 then self.statusLine:setText(t("unchanged")) return end
    self:submit("component", row.id, resource ~= row.value and tostring(resource) or "", table.concat(extra, " "), false, row.name)
end

-- ==========================================================
--                     CONSUMABLE EDITOR
-- ==========================================================

-- One tick per percent, including overfill. Battery health starts just
-- above zero, so the first tick must use its actual lower bound.
local function consumableValue(self, index)
    local field = self.selected.fields[index]
    local input = self["consumableInput" .. index]
    if input:getText() == self.consumable[index] then return field.value end
    local percent = readNumber(input)
    if percent == nil or percent < field.min * 100 or percent > field.max * 100 then return nil end
    return percent / 100
end

local function bindConsumableTicks(self, result)
    local ctx = self.consumable.context
    for i, field in ipairs(self.selected.fields) do
        local marks = {}
        local function collect(values)
            for _, value in ipairs(values or {}) do
                if value > field.min and value <= field.max then
                    marks[#marks + 1] = value / field.max
                end
            end
        end
        collect(ctx.ticks[field.id])
        collect(result.ticks[field.id])
        table.sort(marks)
        local unique = {}
        for _, mark in ipairs(marks) do
            if #unique == 0 or mark - unique[#unique] > 0.00001 then unique[#unique + 1] = mark end
        end
        bindTicks(self, self["consumableSlider" .. i], unique)
    end
end

local function updateConsumablePreview(self, rebind)
    local draft, row = self.consumable, self.selected
    local state = {tier = draft.tier}
    local changed = draft.tier ~= row.tier
    for i, field in ipairs(row.fields) do
        state[field.id] = consumableValue(self, i)
        changed = changed or state[field.id] ~= field.value
        if state[field.id] == nil then
            self.readingControl:setVisible(false)
            self.componentNotes:setVisible(false)
            return
        end
    end
    local result = changed and ADS_TestLabTools.previewConsumable(self.vehicle, row.id, state, draft.context) or draft.current
    if rebind or draft.boundTier ~= draft.tier then
        bindConsumableTicks(self, result)
        draft.boundTier = draft.tier
    end
    self.readingControl:setVisible(result.reading ~= nil)
    if result.reading ~= nil then
        self.readingTitle:setText(t("preview_" .. result.label))
        self.readingValue:setText(componentPercent(draft.current.reading) .. "  →  " .. componentPercent(result.reading))
    end
    draft.changes = ADS_TestLabCatalog.consumableChanges(draft.current, result)
    self.componentNotes:setVisible(true)
    showNotePage(self, self.notePage or 1)
end

-- Permanent dirt is the floor after cleaning. Raising it moves the total
-- with it. Lowering it leaves the current removable dirt in place.
local function syncAirFilter(self)
    local total, permanent = consumableValue(self, 1), consumableValue(self, 2)
    if total ~= nil and permanent ~= nil and total < permanent then
        self.consumableInput1:setText(self.consumableInput2:getText())
        self.consumableSlider1:setState(math.floor(permanent * 100 + 0.5) + 1)
    end
end


function M:selectConsumable(row)
    local draft = {tier = row.tier, revision = 0}
    for i = 1, 2 do
        local field = row.fields[i]
        self["consumableControl" .. i]:setVisible(field ~= nil)
        if field ~= nil then
            local input, slider = self["consumableInput" .. i], self["consumableSlider" .. i]
            input.labIndex, slider.labIndex = i, i
            self["consumableTitle" .. i]:setText(field.name)
            self["consumableRange" .. i]:setText(number(field.min * 100) .. " – " .. number(field.max * 100))
            local steps = PERCENT_STEPS
            if field.max > 1 then
                steps = {}
                for j = 1, math.ceil(field.max * 100) + 1 do steps[j] = "" end
            end
            slider:setTexts(steps)
            slider:setState(math.clamp(math.floor(field.value * 100 + 0.5) + 1, 1, #steps))
            draft[i] = number(field.value * 100)
            input:setText(draft[i])
        end
    end
    local y = 524 - 66 * #row.fields
    self.tierControl:setVisible(row.tiers ~= nil)
    if row.tiers ~= nil then
        position(self.tierControl, 20, y)
        self.tierTitle:setText(t(row.isGrease and "ads_grease_type_title" or "tier"))
        local labels, selected = {}, 1
        for i, tier in ipairs(row.tiers) do
            labels[i] = consumableBadge(row, tier).text
            if tier == row.tier then selected = i end
        end
        self.tierOption:setTexts(labels)
        self.tierOption:setState(selected)
    end
    local original = {tier = row.tier}
    for _, field in ipairs(row.fields) do original[field.id] = field.value end
    draft.context = ADS_TestLabTools.consumablePreviewContext(self.vehicle, row.id)
    draft.current = ADS_TestLabTools.previewConsumable(self.vehicle, row.id, original, draft.context, true)
    local top = y + (row.tiers and -4 or 40)
    if draft.current.reading ~= nil then
        position(self.readingControl, 20, top - 40)
        top = top - 44
    end
    local hint = row.isGrease and "greaseHint" or row.id == "airFilter" and "airFilterHint" or nil
    self.consumableHint:setVisible(hint ~= nil)
    if hint ~= nil then
        position(self.consumableHint, 20, top - 62)
        self.consumableHint:setText(t(hint))
        top = top - 62
    end
    position(self.componentNotes, 20, top - 216)
    self.consumable, self.notePage = draft, 1
    updateConsumablePreview(self, true)
end

function M:onConsumableInput(input)
    local draft = self.consumable
    if draft == nil or draft.syncing then return end
    draft.syncing = true
    draft.revision = draft.revision + 1
    local value = consumableValue(self, input.labIndex)
    if value ~= nil then
        self["consumableSlider" .. input.labIndex]:setState(math.floor(value * 100 + 0.5) + 1)
        if self.selected.id == "airFilter" then syncAirFilter(self) end
    end
    draft.syncing = false
    updateConsumablePreview(self)
end

function M:onConsumableSlider(index, slider)
    local draft = self.consumable
    if draft == nil or draft.syncing then return end
    local field = self.selected.fields[slider.labIndex]
    local percent = math.max(field.min * 100, math.min(field.max * 100, index - 1))
    local input = self["consumableInput" .. slider.labIndex]
    draft.syncing = true
    input:setText(number(percent))
    draft.syncing = false
    self:onConsumableInput(input)
end

function M:onTierChoice(index)
    if self.consumable == nil then return end
    self.consumable.tier = self.selected.tiers[index]
    self.consumable.revision = self.consumable.revision + 1
    updateConsumablePreview(self)
end

function M:applyConsumable()
    local row, draft, changes = self.selected, self.consumable, {}
    local submitted = {tier = draft.tier}
    for i, field in ipairs(row.fields) do
        local value = consumableValue(self, i)
        if value == nil then self.statusLine:setText(t("invalid")) return end
        submitted[field.id] = value
        if value ~= field.value then changes[#changes + 1] = field.id .. "=" .. tostring(value) end
    end
    if draft.tier ~= row.tier then changes[#changes + 1] = "tier=" .. draft.tier end
    if #changes == 0 then self.statusLine:setText(t("unchanged")) return end
    self:submit(row.action, row.id, "", table.concat(changes, " "), false, row.name, submitted)
end

-- ==========================================================
--                         ROW EDITOR
-- ==========================================================

local READINGS = {
    thermal = {
        {"rawEngineTemperature", "°C"}, {"rawTransmissionTemperature", "°C"}, {"rawHydraulicOilTemperature", "°C"},
        {"ambient", "°C", nil, "ambient"}, {"thermostat", "%", 100, "thermostat"}, {"fan", "%", 100, "fan"},
        {"transmissionCooler", "%", 100, "transmissionCooler"}, {"hydraulicCooler", "%", 100, "hydraulicCooler"}, {"heat", ""}, {"cooling", ""}
    },
    electrical = {
        {"batterySoc", "%", 100}, {"batteryChargeAh", "Ah"}, {"batteryTempC", "°C", nil, "batteryTempC"}, {"batteryOpenCircuitV", "V"},
        {"batteryTerminalV", "V"}, {"systemV", "V"}, {"internalResistanceOhm", "mΩ", 1000},
        {"alternatorDeliveredA", "A"}, {"loadA", "A"}, {"batteryCurrentA", "A"}
    },
    hydraulics = {
        {"circuit"}, {"oilTemperatureC", "°C"}, {"demandLpm", "L/min"}, {"availableFlowLpm", "L/min"},
        {"flowLpm", "L/min"}, {"deliveredFlowLpm", "L/min"}, {"internalLeakFlowLpm", "L/min"},
        {"pressureBar", "bar"}, {"loadPercent", "%"}, {"pumpPowerKw", "kW"}
    }
}

function M:showReadings(data)
    local row = self.selected
    local count = 0
    for _, field in ipairs(READINGS[row.section]) do
        local key, unit, factor = field[1], field[2], field[3]
        local value = data[key]
        if value ~= nil then
            count = count + 1
            local text = key == "circuit" and t(value == 1 and "sharedOil" or "separateOil")
                or string.format("%.2f", value * (factor or 1)) .. " " .. unit
            self["readingLabel" .. count]:setText(t(field[4] or "reading_" .. key))
            self["readingValue" .. count]:setText(text)
        end
    end
    for i = 1, 10 do self["reading" .. i]:setVisible(i <= count) end
    if row.manual == false and not row.options and not self.freezeOption:getIsChecked() and data.current ~= nil then
        self.valueInput:setText(number(data.current * scale(row)))
        self:onValueEdited()
    end
end

function M:sampleSystem()
    local row = self.selected
    self.sampleDelay = ADS_Config.TEST_LAB.TELEMETRY_INTERVAL_MS
    if self.vehicle.isServer then
        self:showReadings(ADS_TestLabTools.telemetry(self.vehicle, row.section, row.id) or {})
    elseif not self.sampleRequest then
        local ok, _, request = ADS_TestLabEvent.execute(self.vehicle, "telemetry", row.section, row.id, "")
        if ok then self.sampleRequest = request end
    end
end

function M:onManualMode()
    local locked = self.selected.manual ~= nil and not self.freezeOption:getIsChecked()
    self.valueInput:setDisabled(locked)
    self.valueSlider:setDisabled(locked)
end

function M:selectRow(row)
    if self.selected and self.selected.report then self.report.raw, self.report.lines, self.report.shaded = {}, {}, {} end
    self.selected, self.part, self.consumable = row, nil, nil
    self.sampleRequest, self.sampleDelay = nil, nil
    self.editor:setVisible(row ~= nil)
    if row == nil then
        self.editInput, self.editExtra = self.valueInput, self.extraInput
        return
    end
    local component = self.tab == "components"
    local effect = row.action == "effect"
    local consumable = row.action == "consumables"
    self.componentNotes:setVisible(component or consumable)
    self.consumableEditor:setVisible(consumable)
    local tool = row.action == "localTool"
    self.toolEditor:setVisible(tool)
    self.standardEditor:setVisible(not component and not effect and not consumable and not tool)
    self.freezeControl:setVisible(row.frozen ~= nil or (row.manual ~= nil and not row.options))
    self.modeTitle:setText(t(row.manual ~= nil and "manualMode" or "freezeTemperature"))
    self.freezeOption:setIsChecked(row.frozen == true or row.manual == true, true)
    self.vehicleChoice:setVisible(row.options ~= nil)
    if row.options then
        local names = {}
        if row.manual ~= nil then names[1] = t("automatic") end
        for _, key in ipairs(row.options) do names[#names + 1] = t(key) end
        self.vehicleChoice:setTexts(names)
        self.vehicleChoice:setState(row.manual and row.value - row.min + 2 or 1)
    end
    self:onManualMode()
    local warning = row.id == "ambient" and "ambientWarning" or row.manual ~= nil and "sessionWarning"
        or row.frozen ~= nil and "freezeHint" or nil
    self.vehicleWarning:setVisible(warning ~= nil)
    if warning then self.vehicleWarning:setText(t(warning)) end
    self.telemetryPanel:setVisible(READINGS[row.section] ~= nil)
    self.effectEditor:setVisible(effect)
    self.editInput = effect and self.effectInput or self.valueInput
    self.editSlider = effect and self.effectSlider or self.valueSlider
    self.editExtra = effect and self.effectExtra or self.extraInput
    self.secondaryButton:setVisible(row.secondary ~= nil or (row.active == true and row.action ~= nil and not component))
    self.componentEditor:setVisible(component)
    self.itemName:setText(row.name)
    self.applyButton:setVisible(row.action ~= nil)
    if tool then
        self.toolTarget:setText(row.scope and t("scope_" .. row.scope) or label(self.vehicle))
        self.toolParameters:setVisible(row.input ~= nil)
        self.toolNotes:setVisible(not row.report)
        self.reportPanel:setVisible(row.report == true)
        self.toolWarning:setVisible(not row.report)
        if row.report then
            self.reportHeading:setText(row.consoleName .. (row.argument and " " .. row.argument or ""))
            self.reportSummary:setText(row.detail)
            self.applyButton:setText(t("refreshReport"))
            self.secondaryButton:setText(t("printReport"))
            self:refreshReport(row)
            return
        end
        self.extraInput:setText("")
        self.extraTitle:setText(row.input and t(row.input) or "")
        position(self.toolNotes, 20, row.input and 154 or 220)
        self.toolGroup:setText(row.group)
        self.toolDescription:setText(row.detail)
        self.toolCommand:setText(row.consoleName and (row.consoleName .. (row.argument and " " .. row.argument or "")
            .. (row.alternate and "  /  " .. row.alternate or "")) or "")
        local output = row.command and t("console") or ""
        if row.id == "debug" then output = t(ADS_Config.DEBUG and "debugEnabled" or "debugDisabled") end
        self.toolOutput:setText(output)
        local warning = row.confirm and t(row.scope and "sessionConfirm" or "machineConfirm") or ""
        if row.id == "spawn" and g_localPlayer:getIsInVehicle() then warning = t("spawnOnFoot") end
        self.toolWarning:setText(warning)
        self.secondaryButton:setText(row.secondary and t(row.secondary) or "")
        self.applyButton:setText(row.primary and t(row.primary) or not row.command and t("openTool") or row.name)
        return
    end
    if effect then self.effectId:setText((row.registryId and "#" .. row.registryId .. "    /    " or "") .. tostring(row.id)) end
    if component or consumable then
        self.applyButton:setText(t("apply"))
        if component then self:selectComponent(row) else self:selectConsumable(row) end
        return
    end
    self.secondaryButton:setText(t("remove"))
    self.applyButton:setText(t(effect and not row.active and "inject" or "apply"))
    local extra = row.hasParameters == true
    self.editExtra:setText(row.extra or "")
    if effect then
        self.effectParameters:setVisible(extra)
        self.effectDescription:setText(t("description_" .. row.id:lower()))
        local notice = GuiUtils.getNormalizedScreenValues(row.active and "20px 118px" or "20px 64px")
        self.effectNotice:setPosition(notice[1], notice[2])
        local position = GuiUtils.getNormalizedScreenValues(extra and "20px 120px" or "20px 186px")
        self.effectNotes:setPosition(position[1], position[2])
    else
        local details = READINGS[row.section] and "" or row.detail or ""
        if row.action == nil then
            details = (row.group or "") .. "    /    " .. display(row) .. "\n\n" .. details
        end
        self.itemDetail:setText(details)
        self.detailBlock:setVisible(details ~= "")
    end
    self:setupValue(row)
    if READINGS[row.section] then
        self:showReadings({})
        self:sampleSystem()
    end
end

-- Keep the native slider bounded in size even for fields with millions
-- of possible values. Exact typed values are never rounded to the slider.
function M:setupValue(field)
    local range = self.effectRange
    if field.action ~= "effect" then
        range = self.rangeText
        local editable = field.action ~= nil and field.min ~= nil and not field.options
        self.valueControl:setVisible(editable)
        self.valueUnit:setText(field.unit or "")
        -- Leave 12px between the last setting and the description.
        local top = field.frozen ~= nil and 458 or 502
        local y = editable and top - 12 - 184 or 343
        position(self.detailBlock, 20, y)
        if not editable then return end
    end
    local factor = scale(field)
    local low, high = field.min, field.max or math.max(2, 2 * (field.value or 0))
    local span = high - low
    local steps = math.max(1, math.min(100, math.ceil(span / (field.step or 0.01))))
    local texts, values = {}, {}
    for i = 0, steps do
        local v = low + span * i / steps
        -- A wide interval can have a fractional minimum (e.g. 0.1 minutes).
        if field.step == 1 then v = math.max(low, math.min(high, math.floor(v + 0.5))) end
        values[i + 1] = v
        -- OptionSlider normally draws a second, quantized value below the
        -- track. The adjacent input already shows the precise value.
        texts[i + 1] = ""
    end
    self.sliderValues = values
    self.editSlider:setTexts(texts)
    local initial = field.value or values[math.ceil(#values / 2)]
    if field.value == nil and initial == 0 then initial = high ~= 0 and high or low end
    local limits = number(low * factor) .. "  –  " .. (field.max ~= nil and number(high * factor) or t("unlimited"))
    if field.action == "effect" and field.unit ~= nil then limits = limits .. " " .. field.unit end
    range:setText(limits)
    self.editInput:setText(number(initial * factor))
    self:onValueEdited()
end

function M:onValueEdited()
    local value = readNumber(self.editInput)
    if value == nil or self.sliderValues == nil then return end
    value = value / scale(self.selected)
    local best = 1
    for i, choice in ipairs(self.sliderValues) do
        if math.abs(choice - value) < math.abs(self.sliderValues[best] - value) then best = i end
    end
    self.editSlider:setState(best)
end

function M:onSlider(index)
    self.editInput:setText(number(self.sliderValues[index] * scale(self.selected)))
end

-- ==========================================================
--                     ACTIONS AND RESULTS
-- ==========================================================

local function draftRevision(self)
    if self.selected and self.selected.options then return self.vehicleChoice:getState() end
    local draft = self.part or self.consumable
    return draft and draft.revision
end

function M:submit(action, id, value, extra, confirm, title, consumable)
    if self.pending ~= nil or not ADS_TestLabEvent.canUse() then return end
    local vehicle, row = self.vehicle, self.selected
    local function run(accepted)
        if not accepted or self.vehicle ~= vehicle or self.pending ~= nil or self.selected ~= row then return end
        if not canTarget(vehicle) or not ADS_TestLabEvent.canUse() then
            self.statusLine:setText(t("unavailable"))
            return
        end
        if action == "localTool" then self:runTool(row, extra) return end
        self.refreshDelay = nil
        self.submitted = {row = row, consumable = consumable, revision = draftRevision(self),
            freeze = self.freezeOption:getIsChecked(), title = title, tab = self.tab, vehicle = vehicle,
            value = self.editInput:getText(), extra = self.editExtra:getText()}
        local ok, message, requestId = ADS_TestLabEvent.execute(vehicle, action, id, value, extra)
        if ok and message == "pending" then
            self.pending = requestId
            self.statusLine:setText(t("pending"))
        else
            self:finishAction(ok, message)
        end
    end
    if confirm then
        local question = t("confirm") .. "\n" .. label(vehicle) .. " / " .. title
        if action == "resetOverrides" then
            question = title .. " / " .. label(vehicle) .. "\n" .. t("resetOverridesHint")
        elseif action == "localTool" then
            question = title .. " / " .. (row.scope and t("scope_" .. row.scope) or label(vehicle))
                .. "\n" .. row.detail .. (row.input and ("\n" .. extra) or "")
        end
        YesNoDialog.show(run, nil, question, t("title"))
    else
        run(true)
    end
end

function M:onApply()
    local row = self.selected
    if row == nil or row.action == nil then return end
    if row.report then self:refreshReport(row) return end
    if self.part ~= nil then self:applyComponent() return end
    if self.consumable ~= nil then self:applyConsumable() return end
    local value = ""
    if row.options then
        local index = self.vehicleChoice:getState()
        if row.action == "reinitialize" then
            value = row.options[index]
        elseif index > 1 then
            value = tostring(index - 2 + row.min)
        end
    elseif row.manual ~= nil and not self.freezeOption:getIsChecked() then
        value = ""
    elseif row.min ~= nil then
        local n = readNumber(self.editInput)
        if n ~= nil then n = n / scale(row) end
        if n == nil or n < row.min or (row.max ~= nil and n > row.max) then
            self.statusLine:setText(t("invalid"))
            return
        end
        value = tostring(n)
    end
    local extra = self.editExtra:getText()
    if row.frozen ~= nil then
        local freeze = self.freezeOption:getIsChecked()
        -- With no explicit edit, hold the live server reading at Apply time.
        local untouched = self.editInput:getText() == number(row.value)
        extra = freeze and (untouched and "hold" or "freeze") or "resume"
    end
    -- A slider-only edit should keep omitted optional parameters dynamic.
    if row.originalExtra ~= nil and extra == row.extra then extra = row.originalExtra end
    if row.input and not extra:find("%S") then self.statusLine:setText(t(row.input)) return end
    if row.action == "localTool" then
        -- A model search must not dispatch the spawn handler's cleanup subcommand.
        if row.id == "spawn" then
            if g_localPlayer:getIsInVehicle() then
                self.statusLine:setText(t("spawnOnFoot"))
                return
            end
            local token = extra:lower():match("^%s*(%S+)")
            if token == "clear" or token == "next" or token == "list" or token == "help" then
                self.statusLine:setText(t("model"))
                return
            end
        end
        extra = row.argument or extra
    end
    local title = row.action == "reinitialize" and (row.name .. " / " .. t(value)) or row.name
    self:submit(row.action, row.id, value, extra, row.confirm, title)
end

function M:onSecondary()
    local row = self.selected
    if row == nil then return end
    if row.report then
        if ADS_TestLabEvent.canUse() and #self.report.raw > 0 then
            for _, line in ipairs(self.report.raw) do print(line) end
            self.statusLine:setText(t("console"))
        end
    elseif row.action == "localTool" and row.alternate then
        self:submit(row.action, row.id, "", row.alternate, false, t(row.secondary))
    elseif row.active and (row.action == "effect" or row.action == "breakdown") then
        self:submit(row.action == "effect" and "removeEffect" or "removeBreakdown", row.id, "", "", false, row.name)
    end
end

function M:onResetControls()
    if self.tab == "vehicle" and self.vehicle and self.vehicle.spec_AdvancedDamageSystem then
        self:submit("resetOverrides", "resetOverrides", "", "", true, t("resetOverrides"))
    end
end

function M:onClearEffects()
    self:submit("clearEffects", "", "", "", true, t("clear"))
end

function M:refreshSubmitted()
    local draft = self.submitted
    self.submitted = nil
    if draft == nil or draft.vehicle ~= self.vehicle or draft.tab ~= self.tab or draft.row ~= self.selected
        or (draft.row and (draft.row.frozen ~= nil or draft.row.manual ~= nil) and draft.freeze ~= self.freezeOption:getIsChecked())
        or draft.revision ~= draftRevision(self) or draft.value ~= self.editInput:getText()
        or draft.extra ~= self.editExtra:getText() then return end
    local id = self.part and self.part.failure and self.part.failure.id
    self:onRefresh()
    if self.part ~= nil and id ~= nil and #self.part.failures > 1 then
        for i, fault in ipairs(self.part.failures) do
            if fault.id == id then
                self.failureOption:setState(i)
                chooseFailure(self, i)
                break
            end
        end
    end
end

function M:finishAction(ok, message)
    local remote = self.pending ~= nil
    self.pending = nil
    self.statusLine:setText(t(ok and "done" or "failed") .. "    /    " .. (message or self.submitted.title))
    if not ok then
        self.submitted = nil
    elseif remote then
        -- A second edit may already be in progress. Compare it to the
        -- acknowledged values even before replication refreshes the list.
        local accepted, row = self.submitted.consumable, self.submitted.row
        if accepted and row == self.selected and self.consumable then
            local draft = self.consumable
            row.tier = accepted.tier
            for i, field in ipairs(row.fields) do
                field.value = accepted[field.id]
                draft[i] = number(field.value * 100)
            end
            draft.current = ADS_TestLabTools.previewConsumable(self.vehicle, row.id, accepted, draft.context)
            updateConsumablePreview(self)
        end
        self.refreshDelay = ADS_Config.TEST_LAB.RESULT_REFRESH_MS
    else
        self:refreshSubmitted()
    end
end

function M.onResult(vehicle, ok, message, requestId)
    local dialog = rawget(M, "INSTANCE")
    if dialog and dialog.sampleRequest and requestId == dialog.sampleRequest then
        dialog.sampleRequest = nil
        if ok and vehicle == dialog.vehicle and message then
            local data = {}
            for key, value in message:gmatch("(%w+)=([^ ]+)") do data[key] = tonumber(value) end
            dialog:showReadings(data)
        end
        return
    end
    if dialog ~= nil and dialog.pending ~= nil and requestId == dialog.pending
        and (vehicle == nil or vehicle == dialog.vehicle) then
        dialog:finishAction(ok, message)
    end
end

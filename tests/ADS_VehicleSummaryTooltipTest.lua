-- Shared header help: saved GUI targets, unified row hover, lifecycle and layout.
-- Run: python tests/run_tests.py ADS_VehicleSummaryTooltipTest.lua
local checks = 0
local function check(value, message)
    checks = checks + 1
    assert(value, message)
end
local function read(path)
    local file = assert(io.open(path, "r"))
    local text = file:read("*a")
    file:close()
    return text
end

local dialogs = {
    {"gui/dialogs/ADS_InspectionDialog", "operatingHoursElement", "ADS_InspectionDialog", true},
    {"gui/dialogs/workshop/ADS_WorkshopDialog", "operatingHoursValue", "ADS_WorkshopDialog", true},
    {"gui/dialogs/ADS_MaintenanceLogDialog", "operatingHoursValue", "M"}
}
local metrics = {
    {"summaryValueRow", "vehicleValueIcon", "vehicleValueElement", "ads_ws_label_value", "ads_summary_tip_value"},
    {"summaryAgeRow", "vehicleAgeIcon", "vehicleAgeElement", "ads_ws_label_age", "ads_summary_tip_age"},
    {"summaryHoursRow", "operatingHoursIcon", nil, "ads_ws_label_operating_hours", "ads_summary_tip_hours"},
    {"summaryServiceRow", "serviceIntervalIcon", "serviceIntervalValueElement", "ads_ws_label_service_interval", "ads_summary_tip_service"},
    {"summaryConditionRow", "conditionIcon", "conditionValueElement", "ads_ws_label_overall_condition", "ads_summary_tip_condition"},
    {"summaryReliabilityRow", "reliabilityIcon", "reliabilityValueElement", "ads_ws_label_brand_quality", "ads_summary_tip_reliability"},
    {"summaryMaintainabilityRow", "maintainabilityIcon", "maintainabilityValueElement", "ads_ws_label_maintainability", "ads_summary_tip_maintainability"},
    {"summaryInspectionRow", "lastInspectionIcon", "lastInspectionElement", "ads_ws_label_last_inspection", "ads_summary_tip_inspection"},
    {"summaryLogCostRow", "totalCostIcon", "totalCostValue", "ads_log_total_cost_title", "ads_summary_tip_log_cost"},
    {"summaryLogHourlyCostRow", "costPerHourIcon", "costPerHourValue", "ads_log_cost_per_hour_title", "ads_summary_tip_log_cost_per_hour"},
    {"summaryLogServicesRow", "servicesCompletedIcon", "servicesCompletedValue", "ads_log_services_completed_title", "ads_summary_tip_log_services"},
    {"summaryLogBreakdownsRow", "totalBreakdownsIcon", "totalBreakdownsCountValue", "ads_log_total_breakdowns_count_title", "ads_summary_tip_log_breakdowns"}
}
local tuningSlots = {"Engine", "Transmission", "Body", "Fan", "Air", "Heater", "Throttle", "AntiTheft"}
local function metricsFor(definition)
    local result = {}
    for index, metric in ipairs(metrics) do
        if index <= 4 or (index <= 8 and definition[4]) or (index > 8 and not definition[4]) then
            result[#result + 1] = metric
        end
    end
    return result
end
local loader = read("scripts/ADS_Main.lua")
local controllerPath = "gui/elements/ADS_VehicleSummaryTooltip.lua"
local controllerPosition = assert(loader:find(controllerPath, 1, true))
for _, definition in ipairs(dialogs) do
    local xml = read(definition[1] .. ".xml")
    local ids = {}
    for id in xml:gmatch('id="([^"]+)"') do
        check(not ids[id], "GUI IDs are unique in " .. definition[1] .. ": " .. id)
        ids[id] = true
    end
    for _, metric in ipairs(metricsFor(definition)) do
        local row = assert(xml:match('<GuiElement[^>]-id="' .. metric[1] .. '"[^>]*>(.-)</GuiElement>'))
        for _, name in ipairs({metric[2], metric[3] or definition[2], metric[4]}) do
            check(row:find(name, 1, true), "shared target contains icon, label and complete value: " .. name)
        end
    end
    if not definition[4] then
        check(not ids.summaryConditionRow and not ids.summaryReliabilityRow
            and not ids.summaryMaintainabilityRow and not ids.summaryInspectionRow,
            "maintenance-log statistics retain their own header rows")
    else
        check(not ids.summaryLogCostRow and not ids.summaryLogHourlyCostRow
            and not ids.summaryLogServicesRow and not ids.summaryLogBreakdownsRow,
            "log statistics are not bound to the inspection/workshop header")
    end
    for _, id in ipairs({"vehicleSummaryTooltipBox", "vehicleSummaryTooltipSurface", "vehicleSummaryTooltipTitle",
        "vehicleSummaryTooltipDivider", "vehicleSummaryTooltipInfo", "vehicleSummaryTooltipText",
        "vehicleWarrantyBadge", "vehicleWarrantyBadgeText", "vehicleLeasingBadge", "vehicleLeasingBadgeText",
        "vehicleSummarySpecs", "summaryPumpRow", "summaryPumpValue", "summaryReliefRow", "summaryReliefValue",
        "summaryLiftRow", "summaryLiftValue"}) do
        check(ids[id], "each dialog supplies the saved popup template: " .. id)
    end
    local liftRow = assert(xml:match('<GuiElement[^>]-id="summaryLiftRow"[^>]*>(.-)</GuiElement>'))
    local tuningRow = assert(xml:match('<GuiElement[^>]-id="summaryTuningRow" position="0px 0px">(.-)</GuiElement>'))
    check(tuningRow:find('<Bitmap profile="adsVehicleSummaryIcon" id="summaryTuningIcon"', 1, true)
        and tuningRow:find('profile="adsVehicleSummarySpecLabel"', 1, true)
        and tuningRow:find('$l10n_ads_ws_additional_title', 1, true),
        "tuning shares its label and leading icon profiles with the other summary rows")
    check(tuningRow:match('id="summaryTuningTransmission".-profile="ads_divider".-id="summaryTuningBody"'),
        "a divider separates the two calibrations from equipment")
    for _, suffix in ipairs(tuningSlots) do
        local id = "summaryTuning" .. suffix
        check(tuningRow:match('id="' .. id .. 'Badge"[^>]-visible="false".-id="' .. id .. '"'),
            "each tuning icon has an initially hidden badge behind it: " .. suffix)
    end
    check(liftRow:find('text="$l10n_ads_summary_lift_capacity"', 1, true)
        and liftRow:find('profile="adsVehicleSummarySpecLabel"', 1, true),
        "capacity row uses the same uppercase label profile as the other hydraulic rows")
    if not definition[4] then
        check(xml:match('<GuiElement[^>]-newLayer="true"[^>]*>%s*<RoundCorner[^>]-id="vehicleSummaryTooltipBox"'),
            "the log summary popup has its own rendering layer above header text")
    end
    local source = read(definition[1] .. ".lua")
    check(source:find("ADS_VehicleSummaryTooltip.loadIcons(", 1, true), "dialog loads shared header artwork")
    check(source:find("self.vehicleLeasingBadge, self.vehicleLeasingBadgeText)", 1, true),
        "each header passes both status chips to the shared layout")
    check(source:find("ADS_VehicleSummaryTooltip.update(self, dt)", 1, true), "dialog updates shared hover")
    local _, hides = source:gsub("ADS_VehicleSummaryTooltip.hide%(self, true%)", "")
    check(hides == 2, "dialog resets summary help on both open and close")
    check(controllerPosition < assert(loader:find(definition[1] .. ".lua", 1, true)), "controller loads before its dialogs")
end
local profiles = read("gui/profiles/guiProfiles.xml")
check(profiles:find('name="ads_divider"', 1, true) < profiles:find('name="adsSummaryTooltipDivider"', 1, true),
    "global divider exists before the shared tooltip inherits it")

getNormalizedScreenValues = function(x, y) return x / 1920, y / 1080 end
GuiUtils = {
    getNormalizedScreenValues = function(value)
        local x, y = value:match("([%d.]+)px ([%d.]+)px")
        return {tonumber(x) / 1920, tonumber(y) / 1080}
    end,
    checkOverlayOverlap = function(x, y, left, bottom, width, height)
        return x >= left and x <= left + width and y >= bottom and y <= bottom + height
    end
}
local showCursor = true
g_inputBinding = {getShowMouseCursor = function() return showCursor end}
g_gui = {}
local texts = {
    ads_summary_tip_value = "Current sale value / configured new price.\nComponents, consumables, failures and paint affect the current appraisal.",
    ads_summary_tip_age = "Age in game months.\nCalendar time passes even when the vehicle is unused.",
    ads_summary_tip_hours = "Total operating hours.\nRepairs do not reset this counter.",
    ads_summary_tip_service = "Hours since reset / reminder interval.\n" .. string.rep("Condition may require earlier service. ", 10)
        .. "\nUse %s to adjust or reset the reminder.",
    ads_service_interval_button = "Service interval",
    ads_summary_tip_condition = "Historical condition at the time of inspection.\nOld inspections may no longer reflect reality. %s / %s. Consumables are separate.",
    ads_summary_tip_reliability = "Inherent reliability.\nSlower wear and stress accumulation, independent of present condition.",
    ads_summary_tip_maintainability = "Ease of servicing.\nAffects labor, parts and equipment requirements.",
    ads_summary_tip_inspection = "Date of the last completed recorded inspection.\nOpening the visual-inspection window does not update this date.",
    ads_spec_state_unknown = "Unknown",
    ads_ws_state_outdated = "Outdated",
    ads_summary_tip_log_cost = "Total recorded expenses.\nUnrecorded purchases and fuel are excluded.",
    ads_summary_tip_log_cost_per_hour = "Recorded expenses divided by real hours since tracking began.\nOlder hours are excluded.",
    ads_summary_tip_log_services = "Completed maintenance tasks.\nOne order can include several tasks; recorded self-service also counts.",
    ads_summary_tip_log_breakdowns = "Faults marked resolved by completed repairs.\nThis does not describe present faults."
}
g_i18n = {getText = function(_, key) return texts[key] or key end}
g_currentModDirectory = ""
dofile("scripts/ADS_Config.lua")
dofile(controllerPath)
local M = ADS_VehicleSummaryTooltip
local function checkIcon(filename)
    check(filename:find("images/icons/workshop/summary/", 1, true) == 1, "header uses its own small textures")
    local file = assert(io.open(filename, "rb"))
    local header = file:read(128)
    file:close()
    check(header:sub(1, 4) == "DDS " and header:sub(13, 20) == string.char(64, 0, 0, 0, 64, 0, 0, 0)
        and header:byte(29) >= 3, "summary masks include 64, 32 and 16 pixel levels: " .. filename)
end
for _, definition in ipairs(dialogs) do
    local header = {}
    for id in read(definition[1] .. ".xml"):gmatch('<Bitmap profile="adsVehicleSummaryIcon" id="([^"]+)"') do
        header[id] = {setImageFilename = function(self, filename) self.filename = filename end}
    end
    M.loadIcons(header)
    for id, icon in pairs(header) do
        checkIcon(assert(icon.filename, "missing summary texture for " .. id))
    end
end
local measurements, clones = 0, 0
local function element(x, y, width, height)
    return {
        visible = true, text = "", position = {x, y}, size = {width, height},
        absPosition = {x, y}, absSize = {width, height},
        getIsVisible = function(self) return self.visible end,
        setVisible = function(self, visible) self.visible = visible end,
        setText = function(self, text) self.text = text end,
        setTextColor = function(self, r, g, b, a) self.textColor = {r, g, b, a} end,
        setPosition = function(self, left, bottom) self.position = {left, bottom} end,
        setAbsolutePosition = function(self, left, bottom) self.absPosition = {left, bottom} end,
        setSize = function(self, w, h)
            self.size = {w or self.size[1], h or self.size[2]}
            self.absSize = {w or self.absSize[1], h or self.absSize[2]}
        end,
        getTextWidth = function(self)
            measurements = measurements + 1
            return #self.text * 7 * (self.textBold and 1.1 or 1) / 1920
        end,
        clone = function(self, parent, includeId, suppressOnCreate)
            check(includeId == false and suppressOnCreate == true, "clones do not duplicate XML IDs or callbacks")
            clones = clones + 1
            local copy = element(0, 0, self.size[1], self.size[2])
            copy.parent = parent
            return copy
        end
    }
end

local function newDialog(definition)
    local dialog = {vehicle = {}, isDialogOpen = true}
    dialog.header = element(0, 0, 1, 1)
    for index, metric in ipairs(metrics) do
        if index <= 4 or definition == nil or (index <= 8 and definition[4]) or (index > 8 and not definition[4]) then
            local row = element(index <= 4 and 0.1 or 0.78, 0.94 - ((index - 1) % 4 + 1) * 0.04,
                (index <= 4 and 400 or 480) / 1920, 34 / 1080)
            row.parent = dialog.header
            dialog[metric[1]] = row
        end
    end
    for _, name in ipairs({"Box", "Surface", "Title", "Divider", "Info", "Text"}) do
        dialog["vehicleSummaryTooltip" .. name] = element(0, 0, 600 / 1920, 22 / 1080)
    end
    M.hide(dialog)
    return dialog
end
local function pointAt(dialog, metric, offset)
    local row = dialog[metric[1]]
    g_lastMousePosX, g_lastMousePosY = row.absPosition[1] + (offset or 10) / 1920, row.absPosition[2] + 10 / 1080
    g_gui.currentListener = {target = dialog}
end
local function bodyText(dialog)
    local lines = {}
    for _, line in ipairs(dialog.vehicleSummaryTooltipLines or {}) do
        if line.visible then lines[#lines + 1] = line.text end
    end
    return table.concat(lines, " ")
end
local function normalized(text) return (text:gsub("[ \t\r\n]+", " ")) end
local function open(dialog, metric)
    M.hide(dialog)
    pointAt(dialog, metric)
    M.update(dialog, 16)
    M.update(dialog, 499)
    check(not dialog.vehicleSummaryTooltipBox.visible, "hover delay must elapse")
    M.update(dialog, 1)
    check(dialog.vehicleSummaryTooltipBox.visible, "hover opens header help")
end

for _, definition in ipairs(dialogs) do
    local dialog = newDialog(definition)
    for _, metric in ipairs(metricsFor(definition)) do
        M.hide(dialog)
        pointAt(dialog, metric, 10) -- icon
        M.update(dialog, 16)
        M.update(dialog, 250)
        pointAt(dialog, metric, 55) -- label
        M.update(dialog, 249)
        check(not dialog.vehicleSummaryTooltipBox.visible, "moving within a row keeps the same pending delay")
        pointAt(dialog, metric, 220) -- first value
        M.update(dialog, 1)
        check(dialog.vehicleSummaryTooltipBox.visible, "icon, label and value share one delay")
        local expected = texts[metric[5]]
        if metric[1] == "summaryServiceRow" then expected = string.format(expected, texts.ads_service_interval_button) end
        if metric[1] == "summaryConditionRow" then
            expected = string.format(expected, texts.ads_spec_state_unknown, texts.ads_ws_state_outdated)
        end
        check(normalized(bodyText(dialog)) == normalized(expected), "header text is complete and uses the actual setting name")
        check(dialog.vehicleSummaryTooltipTitle.text == metric[4], "popup heading names the parameter")
        for index, line in ipairs(dialog.vehicleSummaryTooltipLines) do
            if line.visible then
                check(line.textBold == (metric[1] == "summaryConditionRow" and index == 1),
                    "only the historical-condition introduction is emphasized; styles reset on other metrics")
            end
        end
        local before = measurements
        pointAt(dialog, metric, 360) -- second price / far end of the same value
        M.update(dialog, 16)
        check(dialog.vehicleSummaryTooltipBox.visible, "the other price keeps the same popup open")
        check(measurements == before, "visible help does not measure text every frame")
        local popup = dialog.vehicleSummaryTooltipBox
        check(popup.absPosition[1] >= 0 and popup.absPosition[1] + popup.absSize[1] <= 1.00001, "popup fits screen horizontally")
        check(popup.absPosition[2] >= 0 and popup.absPosition[2] + popup.absSize[2] <= 1.00001, "popup fits screen vertically")
        check(dialog.vehicleSummaryTooltipText.position[1] == 20 / 1920, "shared horizontal padding matches inspection help")
    end
    if not definition[4] then
        M.hide(dialog)
        pointAt(dialog, metrics[9])
        M.update(dialog, 16)
        M.update(dialog, 500)
        check(dialog.vehicleSummaryTooltipBox.visible and bodyText(dialog):find(texts.ads_summary_tip_log_cost:match("[^\n]+"), 1, true),
            "maintenance-log statistics open their own expense help")
    end
    local before = clones
    open(dialog, metrics[2])
    check(clones == before, "body elements are reused after a longer tooltip")
    for index, line in ipairs(dialog.vehicleSummaryTooltipLines) do
        if index > 2 then check(not line.visible, "shorter help clears extra body lines") end
    end
    pointAt(dialog, metrics[1])
    M.update(dialog, 16)
    check(not dialog.vehicleSummaryTooltipBox.visible, "changing metric resets the popup")
    M.update(dialog, 500)
    check(dialog.vehicleSummaryTooltipBox.visible, "new metric opens after its own delay")

    local function hidesAfter(change, restore, message)
        open(dialog, metrics[1])
        change()
        M.update(dialog, 16)
        check(not dialog.vehicleSummaryTooltipBox.visible, message)
        restore()
    end
    hidesAfter(function() dialog.header.visible = false end, function() dialog.header.visible = true end, "hidden header has no active targets")
    hidesAfter(function() dialog.summaryValueRow.visible = false end, function() dialog.summaryValueRow.visible = true end, "hidden row has no active target")
    hidesAfter(function() g_gui.currentListener = {target = {}} end, function() g_gui.currentListener = {target = dialog} end, "a modal dialog hides help")
    hidesAfter(function() showCursor = false end, function() showCursor = true end, "hidden cursor hides help")
    hidesAfter(function() dialog.managementOnly = true end, function() dialog.managementOnly = false end, "workshop management hides vehicle help")
    hidesAfter(function() dialog.isDialogOpen = false end, function() dialog.isDialogOpen = true end, "closed dialog hides help")
    hidesAfter(function() g_lastMousePosX = nil end, function() pointAt(dialog, metrics[1]) end, "missing cursor coordinates hide help")
    hidesAfter(function() g_lastMousePosX, g_lastMousePosY = 0, 0 end, function() pointAt(dialog, metrics[1]) end, "leaving the header hides help")
    open(dialog, metrics[1])
    dialog.vehicle = {}
    M.update(dialog, 16)
    check(not dialog.vehicleSummaryTooltipBox.visible, "switching vehicles clears old help")
    M.hide(dialog)
    check(dialog.vehicleSummaryTooltipState == nil, "close/open reset leaves no stale hover state")
end

-- Status chip text and background share one target. Remaining warranty is
-- read from the owning subsystem and only its hours follow IOT display scaling.
do
    local actual = read("translations/l10n_en.xml")
    for key, value in actual:gmatch('<text name="([^"]+)" text="([^"]*)"') do
        if key:find("ads_summary_tip_warranty", 1, true) or key:find("ads_summary_tip_leasing", 1, true)
            or key == "ads_ws_vehicle_under_warranty" or key == "ads_ws_vehicle_leased" then
            texts[key] = value:gsub("&quot;", '"'):gsub("&apos;", "'"):gsub("&amp;", "&")
        end
    end
    local scale, layouts, remainderReads = 1, 0, 0
    ADS_Warranty = {
        isFactoryWarrantyActive = function(v) return v.factoryActive == true end,
        getFactoryWarrantyRemaining = function(v)
            remainderReads = remainderReads + 1
            if not v.factoryActive then return nil end
            return {months = v.remainingMonths, operatingHours = v.remainingOperatingHours}
        end
    }
    ADS_Leasing = {isLeasedVehicle = function(v) return v.leased == true end}
    ADS_Utils = {COLOR_ORANGE = {0.85, 0.5, 0.15, 1},
        getServiceIntervalDisplayScale = function() return scale end,
        applyVehicleWarrantyBadge = function(v, name, warranty, warrantyText, leasing, leasingText)
            layouts = layouts + 1
            warranty:setVisible(v.factoryActive == true); warrantyText:setVisible(v.factoryActive == true)
            leasing:setVisible(v.leased == true); leasingText:setVisible(v.leased == true)
        end}
    for _, definition in ipairs(dialogs) do
        local dialog = newDialog(definition)
        dialog.vehicle = {factoryActive = true, leased = true, remainingMonths = 2.5, remainingOperatingHours = 12.5}
        dialog.vehicleNameValue = element(0.1, 0.95, 0.1, 0.02)
        for _, suffix in ipairs({"Badge", "BadgeText"}) do
            dialog["vehicleWarranty" .. suffix] = element(0.3, 0.95, 0.08, 0.016)
            dialog["vehicleLeasing" .. suffix] = element(0.4, 0.95, 0.08, 0.016)
            dialog["vehicleWarranty" .. suffix].parent = dialog.header
            dialog["vehicleLeasing" .. suffix].parent = dialog.header
        end
        local warranty = {"vehicleWarrantyBadge"}
        local leasing = {"vehicleLeasingBadge"}
        for _, badge in ipairs({warranty, leasing}) do
            open(dialog, badge)
            local isWarranty = badge == warranty
            check(dialog.vehicleSummaryTooltipTitle.text == texts[isWarranty and "ads_ws_vehicle_under_warranty" or "ads_ws_vehicle_leased"],
                "chip tooltip title identifies its actual status")
            check(normalized(bodyText(dialog)):find(normalized(texts[isWarranty and "ads_summary_tip_warranty" or "ads_summary_tip_leasing"]), 1, true),
                "both chip descriptions use complete approved text in every dialog")
            local note = normalized(texts[isWarranty and "ads_summary_tip_warranty_note" or "ads_summary_tip_leasing_note"])
            check(normalized(bodyText(dialog)):find(note, 1, true), "chip help includes its complete caveat")
            local noteStarted = false
            for _, line in ipairs(dialog.vehicleSummaryTooltipLines) do
                if line.visible then
                    if note:sub(1, #line.text) == line.text and line.text ~= "" then noteStarted = true end
                    for channel = 1, 4 do
                        check(line.textColor[channel] == (noteStarted and ADS_Utils.COLOR_ORANGE[channel] or 1),
                            "all wrapped warning lines are orange and earlier paragraphs remain white")
                    end
                    if line.text:find("Remaining:", 1, true) then check(line.textBold, "the actual remaining term is emphasized") end
                end
            end
            local before = measurements
            g_lastMousePosX = dialog[badge[1]].absPosition[1] + 0.05
            M.update(dialog, 16)
            check(dialog.vehicleSummaryTooltipBox.visible and measurements == before,
                "moving across a chip's text and background preserves one popup without remeasurement")
        end
        open(dialog, warranty)
        check(bodyText(dialog):find("2.5 game months / 12.5 operating hours", 1, true), "warranty uses this vehicle's remaining limits")
        local before, reads = measurements, remainderReads
        M.update(dialog, 16)
        check(measurements == before and remainderReads == reads, "visible warranty does no remainder calculations every frame")
        M.update(dialog, ADS_Config.MAINTENANCE.WORKSHOP.HEADER_STATUS_UPDATE_DELAY)
        check(measurements == before, "unchanged remaining values are not rewrapped on timer ticks")
        scale = 2
        M.update(dialog, ADS_Config.MAINTENANCE.WORKSHOP.HEADER_STATUS_UPDATE_DELAY)
        check(bodyText(dialog):find("2.5 game months / 25.0 operating hours", 1, true), "IOT scales remaining hours once and leaves calendar time unchanged")
        dialog.vehicle.remainingMonths, dialog.vehicle.remainingOperatingHours = 1.25, 10
        M.update(dialog, ADS_Config.MAINTENANCE.WORKSHOP.HEADER_STATUS_UPDATE_DELAY)
        check(bodyText(dialog):find("1.2 game months / 20.0 operating hours", 1, true), "remaining term refreshes while the tooltip stays open")
        dialog.vehicle.factoryActive = false
        M.update(dialog, ADS_Config.MAINTENANCE.WORKSHOP.HEADER_STATUS_UPDATE_DELAY)
        check(not dialog.vehicleWarrantyBadge.visible and not dialog.vehicleWarrantyBadgeText.visible
            and dialog.vehicleLeasingBadge.visible and not dialog.vehicleSummaryTooltipBox.visible,
            "expiry hides only warranty and its active help, retaining the leasing chip")
        open(dialog, leasing)
        dialog.vehicle.leased = false
        M.update(dialog, ADS_Config.MAINTENANCE.WORKSHOP.HEADER_STATUS_UPDATE_DELAY)
        check(not dialog.vehicleLeasingBadge.visible and not dialog.vehicleLeasingBadgeText.visible
            and not dialog.vehicleSummaryTooltipBox.visible, "lease status changes clear the chip and stale tooltip")
        local previousLayouts = layouts
        M.update(dialog, ADS_Config.MAINTENANCE.WORKSHOP.HEADER_STATUS_UPDATE_DELAY)
        check(layouts == previousLayouts, "unchanged header status does not remeasure or reposition the name")
        open(dialog, metrics[2])
        for _, line in ipairs(dialog.vehicleSummaryTooltipLines) do
            if line.visible then check(not line.textBold and line.textColor[1] == 1 and line.textColor[2] == 1,
                "returning to ordinary metric help clears status-specific font and color") end
        end
        dialog.vehicle = {factoryActive = true, leased = false, remainingMonths = 4, remainingOperatingHours = 30}
        M.update(dialog, 16)
        check(dialog.vehicleWarrantyBadge.visible and not dialog.vehicleLeasingBadge.visible
            and not dialog.vehicleSummaryTooltipBox.visible, "reused dialog refreshes both statuses when the vehicle changes")
        M.hide(dialog, true)
        check(dialog.vehicleSummaryBadgeState == nil and dialog.vehicleSummaryTooltipState == nil,
            "closing or reopening releases both header and hover state")
        scale = 1
    end
end

-- The same header is reused for vehicles with different hardware on clients.
do
    AdvancedDamageSystem = {
        STATUS = {READY = 1, INSPECTION = 2, MAINTENANCE = 3, REPAIR = 4, BROKEN = 5},
        WORKSHOP = {DEALER = 1}
    }
    dofile("scripts/core/workshop/ADS_Workshop.lua")
    dofile("scripts/core/ADS_Maintenance.lua")
    ADS_Utils.COLOR_WORKSHOP_POSITIVE = {0.482, 0.726, 0.098, 1}
    ADS_VehiclePerformance = {
        getConditionDefinition = function(id)
            return {state = {isApplicable = function(vehicle)
                if id == "SERVICE_AIR_KIT" and vehicle.factoryAir then
                    return false, "additionalWorkAirFactoryFitted"
                elseif id == "HYDRAULIC_AUTO_THROTTLE" and vehicle.factoryThrottle then
                    return false, "additionalWorkAutoThrottleFactoryFitted"
                end
                return true
            end}}
        end
    }
    local dialog = newDialog(dialogs[1])
    local function addElement(name, parent, y)
        local node = element(0.60, y or 0, 0.17, 34 / 1080)
        node.parent = parent
        node.setImageFilename = function(self, filename) self.filename = filename end
        dialog[name] = node
        return node
    end
    local panel = addElement("vehicleSummarySpecs", dialog.header)
    local tuning = addElement("summaryTuningRow", panel, 0.08)
    addElement("summaryTuningIcon", tuning)
    local imageChanges, tintChanges = 0, 0
    for index, suffix in ipairs(tuningSlots) do
        local icon = addElement("summaryTuning" .. suffix, tuning, 0.08)
        addElement("summaryTuning" .. suffix .. "Badge", tuning, 0.08):setVisible(false)
        icon.absPosition[1] = 0.60 + (127 + (index - 1) * 24 + (index > 2 and 10 or 0)) / 1920
        icon.absSize[1] = 18 / 1920
        icon.setImageFilename = function(self, filename)
            checkIcon(filename)
            self.filename = filename
            imageChanges = imageChanges + 1
        end
        icon.setImageColor = function(self, _, r, g, b)
            self.green = g > r and g > b
            tintChanges = tintChanges + 1
        end
    end
    for _, id in ipairs({"vehicleWarrantyBadge", "vehicleWarrantyBadgeText", "vehicleLeasingBadge", "vehicleLeasingBadgeText"}) do
        addElement(id, dialog.header):setVisible(false)
    end
    for index, name in ipairs({"Pump", "Relief", "Lift"}) do
        local row = addElement("summary" .. name .. "Row", panel, (6 - index) * 0.04)
        addElement("summary" .. name .. "Icon", row)
        addElement("summary" .. name .. "Value", row)
    end
    M.loadIcons(dialog)
    g_i18n.formatNumber = function(_, value, decimals) return string.format("%." .. decimals .. "f", value) end
    texts.ads_vs_unit_lpm, texts.ads_vs_unit_bar, texts.ads_vs_unit_kg = "l/min", "bar", "kg"
    texts.ads_vs_unit_rpm = "rpm"
    texts.ads_vs_value_loadSensing, texts.ads_vs_source_estimate = "Load sensing", "Estimate"
    texts.ads_air_blower_zone_front, texts.ads_air_blower_zone_rear = "front", "rear"
    texts.ads_lubrication_point_loader, texts.ads_summary_lift_capacity = "Boom", "Lift capacity"
    local pump = {type = "loadSensing", maxFlow = 165, relief = 200, ratedRpm = 1700,
        frontLift = 3600, rearLift = 7500, boomLift = 2000,
        sharedTransmissionCircuit = false, powerSteering = true, separateSteeringPump = false,
        sources = {relief = "estimate", boomLift = "estimate"}}
    ADS_Hydraulic = {
        hasWorkHydraulics = function(vehicle) return vehicle.hasPump end,
        resolvePump = function() return pump end,
        getOwnHitches = function(vehicle) return {rear = true, front = vehicle.hasFrontHitch} end,
        hasOwnBoom = function(vehicle) return vehicle.hasBoom end
    }
    local clientVehicle = {spec_AdvancedDamageSystem = {}, isServer = false, hasPump = true,
        hasFrontHitch = true, hasBoom = true}
    clientVehicle.getIsADSExcluded = function() return false end
    local fitted = {}
    clientVehicle.hasBreakdown = function(_, id) return fitted[id] == true end
    dialog.vehicle = clientVehicle
    open(dialog, {"summaryPumpRow"})
    check(dialog.summaryPumpValue.text == "Load sensing · 165 l/min"
        and dialog.summaryReliefValue.text == "~200 bar", "client sees nominal pump specs and estimated pressure")
    check(dialog.summaryLiftValue.text == "front 3600 kg · rear 7500 kg · Boom ~2000 kg",
        "all fitted lift points are labeled individually in front, rear and boom order")
    check(bodyText(dialog):find("1700 rpm", 1, true), "nominal rpm is available in pump help")
    local before = measurements
    local tick = ADS_Config.MAINTENANCE.WORKSHOP.HEADER_STATUS_UPDATE_DELAY
    M.update(dialog, tick)
    check(measurements == before, "unchanged vehicle characteristics keep the rendered tooltip")
    pump.ratedRpm = 1850
    M.update(dialog, tick)
    check(bodyText(dialog):find("1850 rpm", 1, true), "updated specs refresh the open tooltip")

    open(dialog, {"summaryLiftRow"})
    check(dialog.vehicleSummaryTooltipTitle.text == "Lift capacity"
        and bodyText(dialog):find("2000 kg (Estimate)", 1, true), "lift help names the capacity and explains estimates")
    clientVehicle.hasFrontHitch, clientVehicle.hasBoom = false, false
    M.update(dialog, tick)
    check(dialog.summaryLiftValue.text == "rear 7500 kg" and not bodyText(dialog):find("2000 kg", 1, true),
        "unfitted lift points disappear from the row and the open tooltip")

    check(imageChanges == #tuningSlots and tintChanges == #tuningSlots, "unchanged header ticks reuse icons and colors")
    check(dialog.summaryTuningIcon.filename == "images/icons/workshop/summary/workshop_additional_works.dds",
        "the tuning label uses the workshop navigation icon")
    for _, suffix in ipairs(tuningSlots) do
        check(dialog["summaryTuning" .. suffix].green == false and not dialog["summaryTuning" .. suffix .. "Badge"].visible,
            "stock or absent option is muted without a badge: " .. suffix)
    end
    open(dialog, {"summaryTuningEngine"})
    check(bodyText(dialog) == "ads_ws_additional_engine_factory_firmware_name", "stock firmware is named")
    fitted.ENGINE_POWER_FIRMWARE, fitted.FIELD_TRANSMISSION_TUNING = true, true
    M.update(dialog, tick)
    check(dialog.summaryTuningEngine.green and dialog.summaryTuningTransmission.green
        and dialog.summaryTuningEngineBadge.visible and dialog.summaryTuningTransmissionBadge.visible
        and bodyText(dialog) == "ads_ws_additional_engine_chip_tuning_name"
        and dialog.summaryTuningTransmission.filename:find("workshop_transmission_field_tuning.dds", 1, true),
        "installed tuning updates both icons and the open tooltip")
    fitted.ENGINE_POWER_FIRMWARE, fitted.FIELD_TRANSMISSION_TUNING = nil, nil
    fitted.ENGINE_ECONOMY_FIRMWARE, fitted.TRANSPORT_TRANSMISSION_TUNING = true, true
    M.update(dialog, tick)
    check(bodyText(dialog) == "ads_ws_additional_engine_economy_firmware_name"
        and dialog.summaryTuningEngine.filename:find("workshop_engine_economy_firmware.dds", 1, true)
        and dialog.summaryTuningTransmission.filename:find("workshop_transmission_transport_tuning.dds", 1, true),
        "switching green variants changes their artwork and name")
    open(dialog, {"summaryTuningTransmission"})
    check(bodyText(dialog) == "ads_ws_additional_transmission_transport_tuning_name", "transport tuning tooltip")
    fitted = {BODY_PROTECTIVE_TREATMENT = true, ENGINE_BLOCK_HEATER = true,
        REVERSIBLE_COOLING_FAN = true, ANTI_THEFT_SYSTEM = true}
    clientVehicle.factoryAir, clientVehicle.factoryThrottle = true, true
    M.update(dialog, tick)
    check(not dialog.summaryTuningEngine.green and not dialog.summaryTuningTransmission.green
        and not dialog.summaryTuningEngineBadge.visible and not dialog.summaryTuningTransmissionBadge.visible
        and bodyText(dialog) == "ads_ws_additional_transmission_factory_reset_name", "factory reset clears both slots")
    for index = 3, #tuningSlots do
        local id = "summaryTuning" .. tuningSlots[index]
        check(dialog[id].green and dialog[id .. "Badge"].visible, "fitted equipment: " .. tuningSlots[index])
    end
    open(dialog, {"summaryTuningAir"})
    check(bodyText(dialog) == "ads_ws_error_additionalWorkAirFactoryFitted", "factory equipment is identified")
    fitted.SERVICE_AIR_OUTLET_DISABLED, fitted.HYDRAULIC_AUTO_THROTTLE_DISABLED = true, true
    M.update(dialog, tick)
    check(bodyText(dialog) == "ads_ws_additional_disabled" and not dialog.summaryTuningAir.green
        and not dialog.summaryTuningThrottleBadge.visible, "disabled factory options lose their active badges")
    fitted.SERVICE_AIR_OUTLET_DISABLED, fitted.HYDRAULIC_AUTO_THROTTLE_DISABLED = nil, nil
    M.update(dialog, tick)
    check(dialog.summaryTuningAir.green and dialog.summaryTuningThrottleBadge.visible,
        "restored factory equipment regains its badges")
    open(dialog, {"summaryTuningHeater"})
    check(dialog.vehicleSummaryTooltipTitle.text == "ads_ws_additional_engine_block_heater_name"
        and bodyText(dialog) == "ads_ws_additional_installed", "upgrade hover names the fitted part")

    dialog.vehicle = {spec_AdvancedDamageSystem = {}, getIsADSExcluded = clientVehicle.getIsADSExcluded,
        hasBreakdown = function() return false end}
    pointAt(dialog, {"summaryPumpRow"})
    M.update(dialog, 16)
    check(not dialog.summaryTuningHeater.green and not dialog.summaryTuningAir.green
        and not dialog.summaryTuningHeaterBadge.visible and not dialog.summaryTuningAirBadge.visible,
        "reusing the dialog clears both workshop and factory equipment")
    check(panel.visible and dialog.summaryLiftRow.visible and dialog.summaryPumpValue.text == "—"
        and dialog.summaryReliefValue.text == "—" and dialog.summaryLiftValue.text == "—",
        "a vehicle without a pump shows three dashes instead of the previous vehicle's specs")
    M.update(dialog, tick)
    check(not dialog.vehicleSummaryTooltipBox.visible, "unavailable specs have no hover details")

    dialog.vehicle = clientVehicle
    open(dialog, {"summaryPumpRow"})
    check(dialog.summaryPumpValue.text == "Load sensing · 165 l/min", "returning to a vehicle with a pump restores the specs")
end

print("ADS_VehicleSummaryTooltipTest: " .. checks .. " checks passed")

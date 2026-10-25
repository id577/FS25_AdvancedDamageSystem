-- Shared vehicle-summary help for inspection, workshop and maintenance log.
-- A whole metric row is one hover target, including its icon, label and values.
-- Saved XML supplies the frame and line template; body lines are cloned once
-- as needed. Text is measured only after the existing workshop hover delay.
ADS_VehicleSummaryTooltip = ADS_VehicleSummaryTooltip or {}
local M = ADS_VehicleSummaryTooltip

-- ====================================================================
-- PRESENTATION
-- ====================================================================

local TARGETS = {
    {row = "summaryValueRow", title = "ads_ws_label_value", text = "ads_summary_tip_value"},
    {row = "summaryAgeRow", title = "ads_ws_label_age", text = "ads_summary_tip_age"},
    {row = "summaryHoursRow", title = "ads_ws_label_operating_hours", text = "ads_summary_tip_hours"},
    {row = "summaryServiceRow", title = "ads_ws_label_service_interval", text = "ads_summary_tip_service",
        setting = "ads_service_interval_button"},
    {row = "summaryConditionRow", title = "ads_ws_label_overall_condition", text = "ads_summary_tip_condition",
        emphasizeIntro = true, labels = {"ads_spec_state_unknown", "ads_ws_state_outdated"}},
    {row = "summaryReliabilityRow", title = "ads_ws_label_brand_quality", text = "ads_summary_tip_reliability"},
    {row = "summaryMaintainabilityRow", title = "ads_ws_label_maintainability", text = "ads_summary_tip_maintainability"},
    {row = "summaryInspectionRow", title = "ads_ws_label_last_inspection", text = "ads_summary_tip_inspection"},
    {row = "summaryLogCostRow", title = "ads_log_total_cost_title", text = "ads_summary_tip_log_cost"},
    {row = "summaryLogHourlyCostRow", title = "ads_log_cost_per_hour_title", text = "ads_summary_tip_log_cost_per_hour"},
    {row = "summaryLogServicesRow", title = "ads_log_services_completed_title", text = "ads_summary_tip_log_services"},
    {row = "summaryLogBreakdownsRow", title = "ads_log_total_breakdowns_count_title", text = "ads_summary_tip_log_breakdowns"}
}

local function isVisible(element)
    while element ~= nil do
        if element:getIsVisible() == false then return false end
        element = element.parent
    end
    return true
end

local function getHoveredTarget(dialog)
    for _, target in ipairs(TARGETS) do
        local row = dialog[target.row]
        if row ~= nil and isVisible(row)
            and GuiUtils.checkOverlayOverlap(g_lastMousePosX, g_lastMousePosY,
                row.absPosition[1], row.absPosition[2], row.absSize[1], row.absSize[2]) then
            return target, row
        end
    end
    return nil
end

local function wrapText(text, width, measure, emphasizeIntro)
    local lines, boldLines = {}, {}
    local firstParagraph = true
    local function appendLine(line)
        lines[#lines + 1] = line
        boldLines[#lines] = measure.textBold
    end
    for paragraph in text:gmatch("[^\r\n]+") do
        measure.textBold = emphasizeIntro == true and firstParagraph
        local line = ""
        -- Explicit whitespace matching preserves UTF-8 under Windows locales.
        for word in paragraph:gmatch("[^ \t\r\n]+") do
            local candidate = line == "" and word or line .. " " .. word
            measure:setText(candidate)
            if line ~= "" and measure:getTextWidth() > width then
                appendLine(line)
                line = word
            else
                line = candidate
            end
        end
        appendLine(line)
        firstParagraph = false
    end
    measure.textBold = false
    return lines, boldLines
end

local function showTooltip(dialog, target, row)
    local popup = dialog.vehicleSummaryTooltipBox
    local measure = dialog.vehicleSummaryTooltipText
    local width = getNormalizedScreenValues(600, 0)
    local padding = GuiUtils.getNormalizedScreenValues("20px 16px")
    local lineHeight = measure.absSize[2]
    local text = g_i18n:getText(target.text)
    if target.setting ~= nil then text = string.format(text, g_i18n:getText(target.setting)) end
    if target.labels ~= nil then
        local labels = {}
        for index, key in ipairs(target.labels) do labels[index] = g_i18n:getText(key) end
        text = string.format(text, unpack(labels))
    end
    local lines, boldLines = wrapText(text, width, measure, target.emphasizeIntro)
    local _, headerHeight = getNormalizedScreenValues(0, 50)
    local popupWidth, popupHeight = width + 2 * padding[1], #lines * lineHeight + 2 * padding[2] + headerHeight
    popup:setSize(popupWidth, popupHeight)
    local inset = GuiUtils.getNormalizedScreenValues("2px 2px")
    dialog.vehicleSummaryTooltipSurface:setSize(popupWidth - 2 * inset[1], popupHeight - 2 * inset[2])
    local iconSize = GuiUtils.getNormalizedScreenValues("24px 24px")
    local titleSize = GuiUtils.getNormalizedScreenValues("0px 28px")
    local titleGap = getNormalizedScreenValues(12, 0)
    dialog.vehicleSummaryTooltipTitle:setText(g_i18n:getText(target.title))
    dialog.vehicleSummaryTooltipTitle:setSize(width - iconSize[1] - titleGap, titleSize[2])
    dialog.vehicleSummaryTooltipTitle:setPosition(padding[1], popupHeight - padding[2] - titleSize[2])
    dialog.vehicleSummaryTooltipInfo:setPosition(popupWidth - padding[1] - iconSize[1], popupHeight - padding[2] - iconSize[2])
    local _, dividerGap = getNormalizedScreenValues(0, 12)
    dialog.vehicleSummaryTooltipDivider:setSize(width, nil)
    dialog.vehicleSummaryTooltipDivider:setPosition(padding[1], popupHeight - padding[2] - titleSize[2] - dividerGap)

    dialog.vehicleSummaryTooltipLines = dialog.vehicleSummaryTooltipLines or {measure}
    local elements = dialog.vehicleSummaryTooltipLines
    for index, line in ipairs(lines) do
        if elements[index] == nil then
            elements[index] = measure:clone(popup, false, true)
        end
        local element = elements[index]
        element.textBold = boldLines[index]
        element:setText(line)
        element:setPosition(padding[1], padding[2] + (#lines - index) * lineHeight)
        element:setVisible(true)
    end
    for index = #lines + 1, #elements do elements[index]:setVisible(false) end

    local _, gap = getNormalizedScreenValues(0, 6)
    popup:setAbsolutePosition(math.max(0, math.min(row.absPosition[1], 1 - popup.absSize[1])),
        math.max(0, math.min(row.absPosition[2] + row.absSize[2] + gap, 1 - popup.absSize[2])))
    popup:setVisible(true)
end

-- ====================================================================
-- HOVER LIFECYCLE
-- ====================================================================

function M.hide(dialog)
    dialog.vehicleSummaryTooltipState = nil
    if dialog.vehicleSummaryTooltipBox ~= nil then dialog.vehicleSummaryTooltipBox:setVisible(false) end
end

function M.update(dialog, dt)
    local popup = dialog.vehicleSummaryTooltipBox
    if popup == nil or dialog.vehicle == nil or dialog.isDialogOpen == false or dialog.managementOnly == true
        or not g_inputBinding:getShowMouseCursor()
        or g_gui.currentListener == nil or g_gui.currentListener.target ~= dialog
        or g_lastMousePosX == nil or g_lastMousePosY == nil then
        M.hide(dialog)
        return
    end
    local target, row = getHoveredTarget(dialog)
    if target == nil then
        M.hide(dialog)
        return
    end
    local state = dialog.vehicleSummaryTooltipState
    if state == nil or state.target ~= target or state.vehicle ~= dialog.vehicle then
        M.hide(dialog)
        dialog.vehicleSummaryTooltipState = {target = target, vehicle = dialog.vehicle, elapsed = 0}
        return
    end
    if popup:getIsVisible() then return end
    state.elapsed = state.elapsed + dt
    if state.elapsed >= ADS_Config.MAINTENANCE.WORKSHOP.EQUIPMENT_TOOLTIP_DELAY then
        showTooltip(dialog, target, row)
    end
end

--- Shared vehicle characteristics and summary help for inspection, workshop and
-- maintenance log. The header shows nominal hydraulic specifications and
-- fitted tuning, with one hover target per upgrade or calibration group.
-- A switched-off accessory keeps its equipment icon but loses the active badge.
-- Only installed upgrades and non-stock calibrations get a green badge.
-- All three dialogs use the same small, prefiltered header icons.
-- A whole metric row is one hover target, including its icon, label and values.
-- Warranty and leasing chips share header layout and a periodic status refresh.
-- Saved XML supplies the frame and line template; body lines are cloned once
-- as needed. Text is measured only after the existing workshop hover delay.
ADS_VehicleSummaryTooltip = ADS_VehicleSummaryTooltip or {}
local M = ADS_VehicleSummaryTooltip
local ICON_DIRECTORY = g_currentModDirectory .. "images/icons/workshop/summary/"

-- ====================================================================
-- PRESENTATION
-- ====================================================================

local TARGETS = {
    {row = "vehicleWarrantyBadge", label = "vehicleWarrantyBadgeText", title = "ads_ws_vehicle_under_warranty",
        text = "ads_summary_tip_warranty", note = "ads_summary_tip_warranty_note", warranty = true},
    {row = "vehicleLeasingBadge", label = "vehicleLeasingBadgeText", title = "ads_ws_vehicle_leased",
        text = "ads_summary_tip_leasing", note = "ads_summary_tip_leasing_note"},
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
    {row = "summaryLogBreakdownsRow", title = "ads_log_total_breakdowns_count_title", text = "ads_summary_tip_log_breakdowns"},
    {row = "summaryPumpRow", title = "ads_vs_tab_hydraulics", details = true},
    {row = "summaryReliefRow", title = "ads_vs_field_hydraulics_reliefPressureBar", details = true},
    {row = "summaryLiftRow", title = "ads_summary_lift_capacity", details = true}
}

-- ====================================================================
-- VEHICLE CHARACTERISTICS
-- ====================================================================

local HEADER_ICONS = {
    vehicleValueIcon = "workshop_total_cost.dds",
    vehicleAgeIcon = "workshop_log_date.dds",
    operatingHoursIcon = "workshop_log_hours.dds",
    serviceIntervalIcon = "workshop_service_interval_monochrome.dds",
    conditionIcon = "workshop_overview.dds",
    reliabilityIcon = "workshop_vehicle_reliability.dds",
    maintainabilityIcon = "workshop_vehicle_maintainability.dds",
    lastInspectionIcon = "workshop_log_date.dds",
    totalCostIcon = "workshop_total_cost.dds",
    costPerHourIcon = "workshop_work_time.dds",
    servicesCompletedIcon = "workshop_completed_work.dds",
    totalBreakdownsIcon = "workshop_repair.dds",
    summaryPumpIcon = "mainHydraulicPump.dds",
    summaryReliefIcon = "hydraulicValveBlock.dds",
    summaryLiftIcon = "workEquipmentHydraulicCylinders.dds",
    summaryTuningIcon = "workshop_additional_works.dds"
}

-- Called once after XML loading. The log has different middle-column metrics.
function M.loadIcons(dialog)
    for name, filename in pairs(HEADER_ICONS) do
        local icon = dialog[name]
        if icon ~= nil then
            icon:setImageFilename(ICON_DIRECTORY .. filename)
        end
    end
end

-- Keep the workshop order. A calibration slot starts with its stock icon.
-- Body protection has a lasting state even though the treatment is repeatable.
local TUNING_SLOTS = {
    {row = "summaryTuningEngine", details = true, work = "engineFactoryFirmware", title = "ads_ws_additional_section_engine"},
    {row = "summaryTuningTransmission", details = true, work = "transmissionFactoryReset", title = "ads_ws_additional_section_transmission"},
    {row = "summaryTuningBody", details = true, work = "bodyProtectiveTreatment"},
    {row = "summaryTuningFan", details = true, work = "reversibleCoolingFan"},
    {row = "summaryTuningAir", details = true, work = "serviceAirKit", icon = "airCompressor.dds"},
    {row = "summaryTuningHeater", details = true, work = "engineBlockHeater"},
    {row = "summaryTuningThrottle", details = true, work = "hydraulicAutoThrottle"},
    {row = "summaryTuningAntiTheft", details = true, work = "antiTheftSystem"}
}
local TUNING_INACTIVE = {0.40, 0.40, 0.40, 1}

local function resolveTuningWork(vehicle, base)
    if base.stateId ~= nil then
        return base, vehicle:hasBreakdown(base.stateId)
    end
    for _, work in ipairs(ADS_Maintenance.getAdditionalWorkDefinitions()) do
        if work.exclusiveGroup == base.exclusiveGroup and work.stateId ~= nil and vehicle:hasBreakdown(work.stateId) then
            return work, true
        end
    end
    return base, false
end

local function updateTuning(dialog, details)
    local vehicle = dialog.vehicle
    for _, slot in ipairs(TUNING_SLOTS) do
        local icon = dialog[slot.row]
        local base = ADS_Maintenance.getAdditionalWorkDefinition(slot.work)
        local work, installed = resolveTuningWork(vehicle, base)
        local reason, args
        if not installed then
            reason, args = ADS_Maintenance.getAdditionalWorkUnavailableReason(vehicle, work.id)
            installed = ADS_Maintenance.isAdditionalWorkInstalledReason(reason)
        end
        local switchedOff = installed and base.disabledState ~= nil and vehicle:hasBreakdown(base.disabledState)
        if switchedOff then installed = false end
        if icon.adsTuningWork ~= work then
            icon:setImageFilename(ICON_DIRECTORY .. (slot.icon or work.icon))
            icon.adsTuningWork = work
        end
        if icon.adsTuningInstalled ~= installed then
            icon:setImageColor(nil, unpack(installed and ADS_Utils.COLOR_WORKSHOP_POSITIVE or TUNING_INACTIVE))
            dialog[slot.row .. "Badge"]:setVisible(installed)
            icon.adsTuningInstalled = installed
        end
        if switchedOff then
            details[slot.row] = g_i18n:getText("ads_ws_additional_disabled")
        elseif reason ~= nil then
            details[slot.row] = ADS_Workshop.formatReason(reason, args)
        elseif base.stateId == nil then
            details[slot.row] = g_i18n:getText(work.nameKey)
        else
            details[slot.row] = g_i18n:getText(installed and "ads_ws_additional_installed" or "ads_ws_additional_not_installed")
        end
    end
end

local LIFT_CHARACTERISTICS = {
    {side = "front", key = "frontLift", shortLabel = "ads_air_blower_zone_front", field = "frontLiftCapacityKg"},
    {side = "rear", key = "rearLift", shortLabel = "ads_air_blower_zone_rear", field = "rearLiftCapacityKg"},
    {side = "boom", key = "boomLift", shortLabel = "ads_lubrication_point_loader", field = "boomLiftCapacityKg"}
}

local function addDetail(lines, label, value, source)
    if source == "estimate" then
        value = string.format("%s (%s)", value, g_i18n:getText("ads_vs_source_estimate"))
    end
    lines[#lines + 1] = g_i18n:getText(label) .. " · " .. value
end

local function booleanText(value)
    return g_i18n:getText(value and "ads_vs_value_true" or "ads_vs_value_false")
end

local function formatSpec(value, unit)
    return g_i18n:formatNumber(value, 0) .. " " .. unit
end

local function markEstimate(value, source)
    return source == "estimate" and "~" .. value or value
end

local function updateHydraulicCharacteristics(vehicle, dialog, details)
    local pump = ADS_Hydraulic.resolvePump(vehicle)
    local sources = pump.sources
    local flow = formatSpec(pump.maxFlow, g_i18n:getText("ads_vs_unit_lpm"))
    local pressure = formatSpec(pump.relief, g_i18n:getText("ads_vs_unit_bar"))
    local pumpType = g_i18n:getText("ads_vs_value_" .. pump.type)
    dialog.summaryPumpValue:setText(markEstimate(pumpType, sources.type) .. " · " .. markEstimate(flow, sources.maxFlow))
    dialog.summaryReliefValue:setText(markEstimate(pressure, sources.relief))

    local pumpLines = {}
    addDetail(pumpLines, "ads_vs_field_hydraulics_pumpType", pumpType, sources.type)
    addDetail(pumpLines, "ads_vs_field_hydraulics_pumpFlowLpm", flow, sources.maxFlow)
    addDetail(pumpLines, "ads_vs_field_hydraulics_ratedRpm",
        formatSpec(pump.ratedRpm, g_i18n:getText("ads_vs_unit_rpm")), sources.ratedRpm)
    addDetail(pumpLines, "ads_vs_field_hydraulics_sharedTransmissionCircuit",
        booleanText(pump.sharedTransmissionCircuit), sources.sharedTransmissionCircuit)
    local oilLabel = pump.sharedTransmissionCircuit and "ads_inspection_hydraulic_fluid" or "ads_inspection_hydraulic_oil"
    pumpLines[#pumpLines + 1] = g_i18n:getText(oilLabel)
    addDetail(pumpLines, "ads_vs_field_hydraulics_powerSteering", booleanText(pump.powerSteering))
    if pump.powerSteering then
        addDetail(pumpLines, "ads_vs_field_hydraulics_separateSteeringPump", booleanText(pump.separateSteeringPump))
    end
    details.summaryPumpRow = table.concat(pumpLines, "\n")

    local pressureLines = {}
    addDetail(pressureLines, "ads_vs_field_hydraulics_reliefPressureBar", pressure, sources.relief)
    details.summaryReliefRow = table.concat(pressureLines, "\n")

    local supportsLift = ADS_Hydraulic.getOwnHitches(vehicle)
    local hasBoom = ADS_Hydraulic.hasOwnBoom(vehicle)
    local liftValues, liftLines = {}, {}
    for _, lift in ipairs(LIFT_CHARACTERISTICS) do
        if supportsLift[lift.side] or (lift.side == "boom" and hasBoom) then
            local capacity = formatSpec(pump[lift.key], g_i18n:getText("ads_vs_unit_kg"))
            liftValues[#liftValues + 1] = g_i18n:getText(lift.shortLabel) .. " " .. markEstimate(capacity, sources[lift.key])
            addDetail(liftLines, "ads_vs_field_hydraulics_" .. lift.field, capacity, sources[lift.key])
        end
    end
    if #liftValues > 0 then
        dialog.summaryLiftValue:setText(table.concat(liftValues, " · "))
        details.summaryLiftRow = table.concat(liftLines, "\n")
    end
end

local function updateVehicleCharacteristics(dialog)
    local panel = dialog.vehicleSummarySpecs
    if panel == nil then return end
    local vehicle = dialog.vehicle
    local visible = vehicle.spec_AdvancedDamageSystem ~= nil and not vehicle:getIsADSExcluded()
    panel:setVisible(visible)
    if not visible then return end

    local details = {}
    updateTuning(dialog, details)
    if ADS_Hydraulic.hasWorkHydraulics(vehicle) then
        updateHydraulicCharacteristics(vehicle, dialog, details)
        dialog.summaryLiftRow:setVisible(details.summaryLiftRow ~= nil)
    else
        dialog.summaryPumpValue:setText("—")
        dialog.summaryReliefValue:setText("—")
        dialog.summaryLiftValue:setText("—")
        dialog.summaryLiftRow:setVisible(true)
    end
    dialog.vehicleSummaryDetails = details
end

-- ====================================================================
-- TOOLTIP PRESENTATION
-- ====================================================================

local function isVisible(element)
    while element ~= nil do
        if element:getIsVisible() == false then return false end
        element = element.parent
    end
    return true
end

local function overlapsCursor(element)
    return GuiUtils.checkOverlayOverlap(g_lastMousePosX, g_lastMousePosY,
        element.absPosition[1], element.absPosition[2], element.absSize[1], element.absSize[2])
end

local function getHoveredTarget(dialog)
    local details = dialog.vehicleSummaryDetails
    local tuningRow = dialog.summaryTuningRow
    if tuningRow ~= nil and details ~= nil and overlapsCursor(tuningRow) and isVisible(tuningRow) then
        for _, slot in ipairs(TUNING_SLOTS) do
            local icon = dialog[slot.row]
            if overlapsCursor(icon) then
                return slot, icon
            end
        end
    end
    for _, target in ipairs(TARGETS) do
        local row = dialog[target.row]
        for _, element in ipairs({row, target.label ~= nil and dialog[target.label] or nil}) do
            if element ~= nil and (not target.details or (details ~= nil and details[target.row] ~= nil))
                and overlapsCursor(element) and isVisible(element) then
                return target, row or element
            end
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

local function getWarrantyRemainingText(vehicle)
    local remaining = ADS_Warranty.getFactoryWarrantyRemaining(vehicle)
    if remaining == nil then return nil end
    return string.format(g_i18n:getText("ads_summary_tip_warranty_remaining"),
        string.format("%.1f", remaining.months),
        string.format("%.1f", remaining.operatingHours * ADS_Utils.getServiceIntervalDisplayScale()))
end

local function showTooltip(dialog, target, row, remainingText)
    local popup = dialog.vehicleSummaryTooltipBox
    local measure = dialog.vehicleSummaryTooltipText
    local width = getNormalizedScreenValues(600, 0)
    local padding = GuiUtils.getNormalizedScreenValues("20px 16px")
    local lineHeight = measure.absSize[2]
    local text = target.details and dialog.vehicleSummaryDetails[target.row] or g_i18n:getText(target.text)
    if target.setting ~= nil then text = string.format(text, g_i18n:getText(target.setting)) end
    if target.labels ~= nil then
        local labels = {}
        for index, key in ipairs(target.labels) do labels[index] = g_i18n:getText(key) end
        text = string.format(text, unpack(labels))
    end
    local lines, boldLines = wrapText(text, width, measure, target.emphasizeIntro)
    local lineColors = {}
    local function appendParagraph(value, bold, color)
        lines[#lines + 1] = ""
        boldLines[#lines] = false
        local extraLines, extraBold = wrapText(value, width, measure, bold)
        for index, line in ipairs(extraLines) do
            lines[#lines + 1] = line
            boldLines[#lines], lineColors[#lines] = extraBold[index], color
        end
    end
    if target.warranty then
        remainingText = remainingText or getWarrantyRemainingText(dialog.vehicle)
        if remainingText ~= nil then appendParagraph(remainingText, true) end
    end
    if target.note ~= nil then
        appendParagraph(g_i18n:getText(target.note), false, ADS_Utils.COLOR_ORANGE)
    end
    local _, headerHeight = getNormalizedScreenValues(0, 50)
    local popupWidth, popupHeight = width + 2 * padding[1], #lines * lineHeight + 2 * padding[2] + headerHeight
    popup:setSize(popupWidth, popupHeight)
    local inset = GuiUtils.getNormalizedScreenValues("2px 2px")
    dialog.vehicleSummaryTooltipSurface:setSize(popupWidth - 2 * inset[1], popupHeight - 2 * inset[2])
    local iconSize = GuiUtils.getNormalizedScreenValues("24px 24px")
    local titleSize = GuiUtils.getNormalizedScreenValues("0px 28px")
    local titleGap = getNormalizedScreenValues(12, 0)
    dialog.vehicleSummaryTooltipTitle:setText(g_i18n:getText(target.title or row.adsTuningWork.nameKey))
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
        element:setTextColor(unpack(lineColors[index] or {1, 1, 1, 1}))
        element:setPosition(padding[1], padding[2] + (#lines - index) * lineHeight)
        element:setVisible(true)
    end
    for index = #lines + 1, #elements do elements[index]:setVisible(false) end

    local _, gap = getNormalizedScreenValues(0, 6)
    popup:setAbsolutePosition(math.max(0, math.min(row.absPosition[1], 1 - popup.absSize[1])),
        math.max(0, math.min(row.absPosition[2] + row.absSize[2] + gap, 1 - popup.absSize[2])))
    popup:setVisible(true)
    return remainingText
end

-- Only status transitions remeasure the vehicle name. Remaining warranty text
-- is checked on this same UI timer, and rewrapped only when its display changes.
local function updateHeaderBadges(dialog, dt)
    if ADS_Utils == nil or ADS_Utils.applyVehicleWarrantyBadge == nil then return false end
    local interval = math.max(tonumber(ADS_Config.MAINTENANCE.WORKSHOP.HEADER_STATUS_UPDATE_DELAY) or 1000, 1)
    local state = dialog.vehicleSummaryBadgeState
    if state == nil or state.vehicle ~= dialog.vehicle then
        state = {vehicle = dialog.vehicle, elapsed = interval}
        dialog.vehicleSummaryBadgeState = state
    end
    state.elapsed = state.elapsed + dt
    if state.elapsed < interval then return false end
    state.elapsed = state.elapsed % interval
    local warranty = ADS_Warranty ~= nil and ADS_Warranty.isFactoryWarrantyActive ~= nil
        and ADS_Warranty.isFactoryWarrantyActive(dialog.vehicle) or false
    local leased = ADS_Leasing ~= nil and ADS_Leasing.isLeasedVehicle ~= nil
        and ADS_Leasing.isLeasedVehicle(dialog.vehicle) or false
    if state.warranty ~= warranty or state.leased ~= leased then
        ADS_Utils.applyVehicleWarrantyBadge(dialog.vehicle, dialog.vehicleNameValue or dialog.vehicleNameElement,
            dialog.vehicleWarrantyBadge, dialog.vehicleWarrantyBadgeText,
            dialog.vehicleLeasingBadge, dialog.vehicleLeasingBadgeText)
        state.warranty, state.leased = warranty, leased
    end
    return true
end

-- ====================================================================
-- HOVER LIFECYCLE
-- ====================================================================

function M.hide(dialog, resetHeader)
    dialog.vehicleSummaryTooltipState = nil
    if resetHeader then
        dialog.vehicleSummaryBadgeState = nil
        if dialog.vehicleSummarySpecs ~= nil then dialog.vehicleSummarySpecs:setVisible(false) end
    end
    if dialog.vehicleSummaryTooltipBox ~= nil then dialog.vehicleSummaryTooltipBox:setVisible(false) end
end

function M.update(dialog, dt)
    local popup = dialog.vehicleSummaryTooltipBox
    if popup == nil or dialog.vehicle == nil or dialog.isDialogOpen == false or dialog.managementOnly == true then
        M.hide(dialog)
        return
    end
    local headerTick = updateHeaderBadges(dialog, dt)
    if headerTick then updateVehicleCharacteristics(dialog) end
    if not g_inputBinding:getShowMouseCursor()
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
    if popup:getIsVisible() then
        if target.warranty and headerTick then
            local remainingText = getWarrantyRemainingText(dialog.vehicle)
            if remainingText ~= state.remainingText then
                state.remainingText = showTooltip(dialog, target, row, remainingText)
            end
        end
        if target.details and state.details ~= dialog.vehicleSummaryDetails[target.row] then
            state.details = dialog.vehicleSummaryDetails[target.row]
            showTooltip(dialog, target, row)
        end
        return
    end
    state.elapsed = state.elapsed + dt
    if state.elapsed >= ADS_Config.MAINTENANCE.WORKSHOP.EQUIPMENT_TOOLTIP_DELAY then
        state.remainingText = showTooltip(dialog, target, row)
        if target.details then state.details = dialog.vehicleSummaryDetails[target.row] end
    end
end

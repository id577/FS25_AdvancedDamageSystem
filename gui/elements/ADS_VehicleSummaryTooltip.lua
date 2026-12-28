--- Shared vehicle characteristics and summary help for inspection, workshop and
-- maintenance log. The header shows nominal hydraulic specifications and
-- fitted tuning, with one hover target per upgrade or calibration group.
-- A switched-off accessory keeps its equipment icon but loses the active badge.
-- Only installed upgrades and non-stock calibrations get a green badge.
-- All three dialogs use the same small, prefiltered header icons.
-- The workshop and inspection share a compact header: key figures, warranty and
-- leasing cards, and tuning as icons only (green installed, amber switched off).
-- Condition keeps five steps there, so a visual check never implies a percentage.
-- The maintenance log adds the split of its total cost to the help of that figure.
-- A whole metric row is one hover target, including its icon, label and values.
-- Warranty and leasing chips or cards share a periodic status refresh.
-- Saved XML supplies the frame and line template; body lines are cloned once
-- as needed. Text is measured only after the existing workshop hover delay.
ADS_VehicleSummaryTooltip = ADS_VehicleSummaryTooltip or {}
local M = ADS_VehicleSummaryTooltip
local ICON_DIRECTORY = g_currentModDirectory .. "images/icons/workshop/summary/"

-- ====================================================================
-- PRESENTATION
-- ====================================================================

-- The workshop and inspection show the overall state on one plate: a dark
-- shade of its accent, green, amber, red or blue at a glance.
function M.getStatusPlateColor(accent)
    local green = accent[2] > accent[1] and 0.012 or 0.004
    return {0.004 + accent[1] * 0.055, green + accent[2] * 0.055, 0.004 + accent[3] * 0.055, 1}
end

local TARGETS = {
    {row = "vehicleWarrantyBadge", label = "vehicleWarrantyBadgeText", title = "ads_ws_vehicle_under_warranty",
        text = "ads_summary_tip_warranty", note = "ads_summary_tip_warranty_note", warranty = true},
    {row = "vehicleLeasingBadge", label = "vehicleLeasingBadgeText", title = "ads_ws_vehicle_leased",
        text = "ads_summary_tip_leasing", note = "ads_summary_tip_leasing_note"},
    -- Cards of the compact header explain a status only while it applies.
    {row = "summaryWarrantyCard", active = "warranty", title = "ads_ws_vehicle_under_warranty",
        text = "ads_summary_tip_warranty", note = "ads_summary_tip_warranty_note", warranty = true},
    {row = "summaryLeasingCard", active = "leased", title = "ads_ws_vehicle_leased",
        text = "ads_summary_tip_leasing", note = "ads_summary_tip_leasing_note"},
    {row = "summaryValueRow", title = "ads_ws_label_value", text = "ads_summary_tip_value"},
    {row = "summaryAgeRow", title = "ads_ws_label_age", text = "ads_summary_tip_age"},
    {row = "summaryHoursRow", title = "ads_ws_label_operating_hours", text = "ads_summary_tip_hours"},
    {row = "summaryServiceRow", active = "service", title = "ads_ws_label_service_interval", text = "ads_summary_tip_service",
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
    summaryWarrantyIcon = "workshop_vehicle_reliability.dds",
    summaryLeasingIcon = "workshop_log_date.dds",
    summaryPumpIcon = "mainHydraulicPump.dds",
    summaryReliefIcon = "hydraulicValveBlock.dds",
    summaryLiftIcon = "workEquipmentHydraulicCylinders.dds",
    summaryTuningIcon = "workshop_additional_works.dds"
}

-- Called once after XML loading.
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
local TUNING_BADGE_INSTALLED = {0.0528, 0.1033, 0.0163, 1}
local TUNING_BADGE_SWITCHED_OFF = {0.1126, 0.0683, 0.0153, 1}

local function setFill(element, color)
    local fill = {color[1], color[2], color[3], color[4] or 1}
    element.color, element.colorDisabled, element.colorFocused = fill, fill, fill
    element.colorHighlighted, element.colorSelected, element.colorPressed = fill, fill, fill
end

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
    local countElement, installedCount = dialog.summaryTuningCount, 0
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
        if installed then installedCount = installedCount + 1 end
        -- Only the compact header marks a switched-off accessory in amber.
        local markedOff = switchedOff and countElement ~= nil
        if icon.adsTuningInstalled ~= installed or icon.adsTuningMarkedOff ~= markedOff then
            local badge = dialog[slot.row .. "Badge"]
            icon:setImageColor(nil, unpack(installed and ADS_Utils.COLOR_WORKSHOP_POSITIVE
                or markedOff and ADS_Utils.COLOR_ORANGE or TUNING_INACTIVE))
            if countElement ~= nil then
                setFill(badge, markedOff and TUNING_BADGE_SWITCHED_OFF or TUNING_BADGE_INSTALLED)
            end
            badge:setVisible(installed or markedOff)
            icon.adsTuningInstalled, icon.adsTuningMarkedOff = installed, markedOff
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
    if countElement ~= nil then
        countElement:setText(string.format("%d / %d", installedCount, #TUNING_SLOTS))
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
    local flow = ADS_Units.format(pump.maxFlow, "l/min", g_i18n:getText("ads_vs_unit_lpm"), 0)
    local pressure = ADS_Units.format(pump.relief, "bar", g_i18n:getText("ads_vs_unit_bar"), 0)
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
            local capacity = ADS_Units.format(pump[lift.key], "kg", g_i18n:getText("ads_vs_unit_kg"), 0)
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
    if dialog.summaryTuningNote ~= nil then
        -- The compact header keeps the block and names the missing option.
        panel:setVisible(true)
        dialog.summaryTuningRow:setVisible(visible)
        dialog.summaryTuningCount:setVisible(visible)
        dialog.summaryTuningValue:setVisible(not visible)
        dialog.summaryTuningNote:setVisible(not visible)
    else
        panel:setVisible(visible)
    end
    if not visible then
        dialog.vehicleSummaryDetails = nil
        return
    end

    local details = {}
    updateTuning(dialog, details)
    if dialog.summaryPumpValue == nil then
        -- The compact header has no hydraulic rows.
        dialog.vehicleSummaryDetails = details
        return
    end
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
-- COMPACT HEADER
-- ====================================================================

local TEXT_NORMAL = {0.8513, 0.8513, 0.8513, 1}
local TEXT_MUTED = {0.40, 0.40, 0.40, 1}
local TEXT_UNKNOWN = {0.65, 0.65, 0.65, 1}
local CONDITION_STEPS = {0, 0.2, 0.4, 0.6, 0.8}
-- Five steps from worst to best in the muted shades of the inspection report.
local CONDITION_COLORS = {
    {0.88, 0.18, 0.10, 1}, {0.95, 0.43, 0.10, 1}, {0.96, 0.68, 0.16, 1}, {0.72, 0.74, 0.12, 1}, {0.482, 0.726, 0.098, 1}
}
local SEGMENT_EMPTY = {0.0945, 0.0945, 0.0945, 1}
local CARD_COLORS = {
    warranty = {border = {0.1224, 0.2424, 0.0331, 1}, surface = {0.0300, 0.0549, 0.0134, 1}},
    leased = {border = {0.0945, 0.2136, 0.4330, 1}, surface = {0.0207, 0.0450, 0.0888, 1}, title = {0.40, 0.58, 0.85, 1}},
    inactive = {border = {0.0707, 0.0707, 0.0707, 1}, surface = {0.0100, 0.0100, 0.0100, 1}}
}

local function setBar(track, fill, share, color)
    fill:setVisible(share > 0)
    fill:setSize(track.size[1] * math.min(math.max(share, 0), 1), nil)
    setFill(fill, color)
end

local function setCard(dialog, prefix, style, titleColor, title, text)
    setFill(dialog[prefix .. "Border"], style.border)
    setFill(dialog[prefix .. "Surface"], style.surface)
    dialog[prefix .. "Icon"]:setImageColor(nil, unpack(titleColor))
    dialog[prefix .. "Title"]:setTextColor(unpack(titleColor))
    dialog[prefix .. "Title"]:setText(title)
    dialog[prefix .. "Text"]:setText(text)
    dialog[prefix .. "Card"]:setVisible(true)
end

-- The game charges a leased vehicle each operating hour. Without a known rate
-- the card names the status only.
local function getLeasingRateText(vehicle)
    local storeItem = g_storeManager ~= nil and g_storeManager:getItemByXMLFilename(vehicle.configFileName) or nil
    local factor = tonumber(storeItem ~= nil and storeItem.runningLeasingFactor or nil)
        or tonumber(EconomyManager.DEFAULT_RUNNING_LEASING_FACTOR)
    local price = vehicle.getPrice ~= nil and tonumber(vehicle:getPrice()) or nil
    if factor == nil or price == nil then return "" end
    return string.format(g_i18n:getText("ads_header_leasing_rate"), g_i18n:formatMoney(price * factor, 0, true, false))
end

local function updateStatusCards(dialog)
    local vehicle = dialog.vehicle
    local remaining = ADS_Warranty.getFactoryWarrantyRemaining(vehicle)
    local leased = ADS_Leasing.isLeasedVehicle(vehicle)
    dialog.vehicleSummaryStatus = {
        warranty = remaining ~= nil,
        leased = leased,
        service = vehicle.spec_AdvancedDamageSystem ~= nil
    }
    dialog.summaryWarrantyBar:setVisible(remaining ~= nil)
    if remaining ~= nil then
        local months, hours = ADS_Warranty.getFactoryWarrantyLimits()
        setCard(dialog, "summaryWarranty", CARD_COLORS.warranty, ADS_Utils.COLOR_WORKSHOP_POSITIVE,
            g_i18n:getText("ads_ws_vehicle_under_warranty"),
            string.format(g_i18n:getText("ads_header_warranty_left"), string.format("%.1f", remaining.months),
                string.format("%.1f", remaining.operatingHours * ADS_Utils.getServiceIntervalDisplayScale())))
        -- Coverage ends at the first limit, so the bar follows the closer one.
        setBar(dialog.summaryWarrantyBar, dialog.summaryWarrantyBarFill,
            math.min(remaining.months / math.max(months, 0.001), remaining.operatingHours / math.max(hours, 0.001)),
            ADS_Utils.COLOR_WORKSHOP_POSITIVE)
    else
        setCard(dialog, "summaryWarranty", CARD_COLORS.inactive, TEXT_MUTED,
            g_i18n:getText("ads_header_no_warranty"), g_i18n:getText("ads_header_no_warranty_note"))
    end
    if leased then
        setCard(dialog, "summaryLeasing", CARD_COLORS.leased, CARD_COLORS.leased.title,
            g_i18n:getText("ads_ws_vehicle_leased"), getLeasingRateText(vehicle))
    elseif VehiclePropertyState ~= nil and vehicle.propertyState == VehiclePropertyState.OWNED then
        setCard(dialog, "summaryLeasing", CARD_COLORS.inactive, TEXT_NORMAL,
            g_i18n:getText("ads_header_owned"), g_i18n:getText("ads_header_owned_note"))
    elseif VehiclePropertyState ~= nil and vehicle.propertyState == VehiclePropertyState.MISSION then
        -- Contract vehicles are neither bought nor leased by the farm.
        setCard(dialog, "summaryLeasing", CARD_COLORS.inactive, TEXT_NORMAL,
            g_i18n:getText("ads_header_contract"), g_i18n:getText("ads_header_contract_note"))
    else
        dialog.summaryLeasingCard:setVisible(false)
    end
end

-- The maintenance log shares the coverage cards and has its own figures.
M.updateStatusCards = updateStatusCards

function M.updateInspectionNote(dialog, date, isStale)
    local text
    -- An empty history reports 0 instead of a date.
    if type(date) ~= "table" then
        text = g_i18n:getText("ads_ws_component_status_not_inspected")
    elseif isStale then
        text = g_i18n:getText("ads_header_inspection_outdated")
    else
        text = string.format(g_i18n:getText("ads_header_inspected"), ADS_Utils.formatVehicleDate(date))
    end
    dialog.conditionNoteElement:setText(text)
end

local function updateConditionMetric(dialog, inspection)
    local condition = tonumber(inspection.condition)
    local color = TEXT_UNKNOWN
    for index, threshold in ipairs(CONDITION_STEPS) do
        if condition ~= nil and condition >= threshold then color = CONDITION_COLORS[index] end
    end
    dialog.conditionValueElement:setText(ADS_Utils.formatCondition(condition, inspection.isComplete))
    dialog.conditionValueElement:setTextColor(unpack(color))
    for index, threshold in ipairs(CONDITION_STEPS) do
        setFill(dialog["conditionSegment" .. index],
            condition ~= nil and condition >= threshold and color or SEGMENT_EMPTY)
    end
    M.updateInspectionNote(dialog, inspection.date, condition ~= nil and inspection.isStale)
end

local function updateServiceMetric(dialog, isImplement)
    if isImplement then
        -- Implements have no service counter: the column says so and keeps its place.
        dialog.serviceIntervalValueElement:setText(g_i18n:getText("ads_inspection_not_applicable"))
        dialog.serviceIntervalValueElement:setTextColor(unpack(TEXT_UNKNOWN))
        dialog.serviceIntervalNoteElement:setText(g_i18n:getText("ads_header_service_none"))
        setBar(dialog.serviceIntervalBar, dialog.serviceIntervalBarFill, 0, SEGMENT_EMPTY)
        return
    end
    local elapsed, interval = ADS_Utils.getServiceIntervalDisplayHours(dialog.vehicle)
    local overdue = elapsed > interval
    local isNormal = interval <= 0 or elapsed / interval < ADS_Config.MAINTENANCE.SERVICE_INTERVAL_WARNING_FRACTION
    local color = isNormal and TEXT_NORMAL or CONDITION_COLORS[overdue and 1 or 2]
    dialog.serviceIntervalValueElement:setText(ADS_Utils.formatServiceInterval(dialog.vehicle))
    dialog.serviceIntervalValueElement:setTextColor(unpack(color))
    dialog.serviceIntervalNoteElement:setText(interval > 0 and string.format(
        g_i18n:getText(overdue and "ads_header_service_overdue" or "ads_header_service_left"),
        string.format("%.1f", math.abs(interval - elapsed))) or "")
    setBar(dialog.serviceIntervalBar, dialog.serviceIntervalBarFill, interval > 0 and elapsed / interval or 0,
        isNormal and ADS_Utils.COLOR_WORKSHOP_POSITIVE or color)
end

local function updateValueMetrics(dialog)
    local vehicle = dialog.vehicle
    local hours = dialog.operatingHoursValue or dialog.operatingHoursElement
    hours:setText(string.format("%s %s", ADS_Utils.formatVehicleOperatingHours(vehicle), g_i18n:getText("ads_ws_hours_unit")))
    dialog.vehicleAgeElement:setText(string.format("%s: %d %s", g_i18n:getText("ads_ws_label_age"),
        math.floor(tonumber(vehicle.age) or 0), g_i18n:getText("ads_ws_age_unit")))

    local sellPrice = vehicle.getSellPrice ~= nil and tonumber(vehicle:getSellPrice()) or 0
    local purchasePrice = vehicle.getPrice ~= nil and tonumber(vehicle:getPrice()) or sellPrice
    dialog.vehicleValueElement:setText(g_i18n:formatMoney(
        math.min(math.floor(sellPrice * EconomyManager.DIRECT_SELL_MULTIPLIER), purchasePrice), 0, true, false))
    local storeItem = g_storeManager ~= nil and g_storeManager:getItemByXMLFilename(vehicle.configFileName) or nil
    local newPrice = storeItem ~= nil and StoreItemUtil.getDefaultPrice(storeItem, vehicle.configurations) or nil
    if storeItem ~= nil and (newPrice == nil or newPrice <= 0) then newPrice = storeItem.price end
    dialog.vehicleNewPriceElement:setText(newPrice ~= nil and newPrice > 0
        and string.format(g_i18n:getText("ads_header_value_new"), g_i18n:formatMoney(newPrice, 0, true, false)) or "")
end

---Fills the compact header. The caller supplies only confirmed inspection data:
---condition, isComplete, isStale and date. Data that does not apply reads "N/A".
function M.updateHeader(dialog, inspection)
    updateConditionMetric(dialog, inspection)
    updateServiceMetric(dialog, dialog.vehicle.spec_AdvancedDamageSystem == nil)
    updateValueMetrics(dialog)
    updateStatusCards(dialog)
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
    -- A dialog can explain its own elements with the same popup.
    if dialog.getHoveredSummaryTarget ~= nil then
        local target, element = dialog:getHoveredSummaryTarget()
        if target ~= nil then return target, element end
    end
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
    local status = dialog.vehicleSummaryStatus
    for _, target in ipairs(TARGETS) do
        local row = dialog[target.row]
        if target.active ~= nil and (status == nil or not status[target.active]) then row = nil end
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
    local bodyHeight = #lines * lineHeight
    -- A dialog can place its own rows between the title and the text.
    if dialog.layoutSummaryTooltip ~= nil then
        bodyHeight = bodyHeight + dialog:layoutSummaryTooltip(target, padding[1], padding[2] + bodyHeight)
    end
    local popupWidth, popupHeight = width + 2 * padding[1], bodyHeight + 2 * padding[2] + headerHeight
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
    if dialog.summaryWarrantyCard ~= nil then
        updateStatusCards(dialog)
        return true
    end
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

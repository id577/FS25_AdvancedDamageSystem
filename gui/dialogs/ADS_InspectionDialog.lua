-- Pre-shift inspection keeps the shared vehicle summary above the fluids,
-- filters/battery and cooling/lubrication panels, with findings in a bottom panel.
-- The findings panel grows to three whole rows before scrolling further entries.
-- Implements reuse the summary and rows in a narrower report with grease and findings only.
-- An attached front loader contributes its own grease reading to the tractor's report.
-- Grease updates refresh the loader row even when the report belongs to its tractor.
-- Separate work hydraulics add an HVLP fluid row and a hydraulic filter row only
-- where they apply; their panels and the dialog grow to fit instead of scrolling.
-- Simplified service adds row actions for draining and removing parts.
-- Internal filters show replacement records only: their condition needs disassembly.
-- Consumable hours since replacement share the service counter's display-only IOT scale.
-- Consumable rows explain purpose, condition, tiers and replacement hours on hover;
-- fluid rows also explain level and volume. Internal filter condition stays hidden.
-- Timed world checks and server observations use the same visual reading rules;
-- this dialog owns only their colors and the presentation of the MIN/MAX scale.
-- Radiator and exterior intake help covers clogging, manual cleaning and CleanFix.
-- Grease points explain suitability and mixtures, with type names colored in prose.
-- Finding icons/text explain the limits of external component inspection.
ADS_InspectionDialog = {}
ADS_InspectionDialog.INSTANCE = nil

local ADS_InspectionDialog_mt = Class(ADS_InspectionDialog, MessageDialog)
local modDirectory = g_currentModDirectory

local BAR_COLOR_OK = ADS_ConsumableTooltip.COLORS.OK
local BAR_COLOR_WARN = ADS_ConsumableTooltip.COLORS.WARN
local BAR_COLOR_SEVERE = ADS_ConsumableTooltip.COLORS.SEVERE
local BAR_COLOR_CRITICAL = ADS_ConsumableTooltip.COLORS.CRITICAL
local BAR_COLOR_DISABLED = ADS_ConsumableTooltip.COLORS.DISABLED
local TEXT_COLOR = ADS_ConsumableTooltip.COLORS.TEXT
local MUTED_TEXT_COLOR = ADS_ConsumableTooltip.COLORS.MUTED
local DIPSTICK_MIN_POSITION = 0.65
local DIPSTICK_MAX_POSITION = 0.85
local DIPSTICK_DISPLAY_MAX_LEVEL = 1.15
local INSPECTION_ROW_HEIGHT = 37
local INSPECTION_ROW_SPACING = 5
local LUBRICATION_LIST_TOP = 97
local LUBRICATION_BASE_ROWS = 2
local FINDINGS_VISIBLE_ROWS = 3
local INSPECTION_NAME_X = 55
local INSPECTION_NAME_PADDING = 8

-- The third summary column starts 1055 px into the 1410 px content area.
local IMPLEMENT_WIDTHS = {
    dialogElement = 1085, vehicleInfoContainer = 1055, infoFrame = 1055,
    vehicleNameElement = 645, summarySeparatorTop = 635, summarySeparatorMiddle = 635,
    summarySeparatorBottom = 635, inspectionLowerLayout = 1055,
    inspectionRightPanel = 1035, rightPanelBorder = 1035, rightPanelSurface = 1031,
    lubricationSectionElement = 1035, lubricationTitleElement = 961, lubricationLineElement = 995,
    lubricationList = 995,
    visualFindingsSectionElement = 1035, findingsPanelBorder = 1035, findingsPanelSurface = 1031,
    visualFindingsTitleElement = 961, visualFindingsLineElement = 995,
    findingsRowElement = 995, findingsList = 995
}

local IMPLEMENT_LUBRICATION_PANEL_HEIGHT = 155
local IMPLEMENT_FINDINGS_TOP_INSET = 8
local IMPLEMENT_FINDINGS_BOTTOM_INSET = 11

local INSPECTION_BADGE_LAYOUT = {
    -- Glyph measurements alone are too tight for the text element's clipping;
    -- leave a small allowance before the first chip, even for short names.
    NAME_X = INSPECTION_NAME_X + INSPECTION_NAME_PADDING,
    MAX_RIGHT = 270,
    HEIGHT = 12,
    PADDING = 4,
    GAP = 6,
    MIN_WIDTH = 18,
    MODEL_BADGE_MAX_WIDTH = 120
}

local IMPLEMENT_INSPECTION_BADGE_LAYOUT = {
    NAME_X = INSPECTION_NAME_X + INSPECTION_NAME_PADDING,
    MAX_RIGHT = 485,
    HEIGHT = 12,
    PADDING = 4,
    GAP = 6,
    MIN_WIDTH = 18
}

local INSPECTION_PARTS = {
    {key = "airFilter", titleKey = "ads_inspection_air_filter"},
    {key = "fuelFilter", titleKey = "ads_ws_consumable_fuel_filter"},
    {key = "oilFilter", titleKey = "ads_ws_consumable_oil_filter"},
    {key = "transmissionHydraulicOilFilter", titleKey = "ads_ws_consumable_transmission_hydraulic_filter"},
    -- Optional rows exist only where they apply (separate work hydraulics).
    {key = "hydraulicOilFilter", titleKey = "ads_ws_consumable_hydraulic_filter", optional = true},
    {key = "battery", titleKey = "ads_inspection_section_battery"}
}

-- Rows the XML lists are sized for; extra rows grow their panels and the dialog.
local FLUID_LIST_BASE_ROWS = 3
local FILTER_LIST_BASE_ROWS = 5

-- Elements that follow a growing list: "size" grows with it, "position" moves
-- up with it (the panels lay out bottom-up). Base values come from the XML.
local FLUIDS_GROWTH = {
    {"inspectionFluidsPanel", "size"}, {"fluidsPanelBorder", "size"}, {"fluidsPanelSurface", "size"},
    {"technicalFluidsSectionElement", "size"}, {"technicalFluidsList", "size"},
    {"technicalFluidsIconElement", "position"}, {"technicalFluidsTitleElement", "position"},
    {"technicalFluidsLineElement", "position"}
}
local FILTERS_GROWTH = {
    {"inspectionLeftPanel", "size"}, {"filtersPanelBorder", "size"}, {"filtersPanelSurface", "size"},
    {"filtersSectionElement", "size"}, {"filtersList", "size"},
    {"filtersAndBatteryIconElement", "position"}, {"filtersTitleElement", "position"},
    {"filtersLineElement", "position"}
}
local RIGHT_PANEL_GROWTH = {
    {"inspectionRightPanel", "size"}, {"rightPanelBorder", "size"}, {"rightPanelSurface", "size"},
    {"coolingAndAirSectionElement", "size"}, {"lubricationSectionElement", "size"},
    {"coolingAndAirIconElement", "position"}, {"coolingAndAirTitleElement", "position"},
    {"coolingAndAirLineElement", "position"}, {"coolingAndAirList", "position"}
}
local LUBRICATION_HEADING_GROWTH = {
    {"lubricationIconElement", "position"}, {"lubricationTitleElement", "position"},
    {"lubricationLineElement", "position"}
}

local SECTION_ICONS = {
    technicalFluidsIconElement = "badge_fluids.dds",
    filtersAndBatteryIconElement = "badge_filters_battery.dds",
    coolingAndAirIconElement = "badge_cooling_air.dds",
    lubricationIconElement = "badge_lubrication.dds",
    visualFindingsIconElement = "badge_visual_findings.dds"
}

local WORKSHOP_ICON_DIRECTORY = "images/icons/workshop/"
local FINDING_ICON_OK = "workshop_status_no_visible_defects.dds"
local FINDING_ICON_ATTENTION = "workshop_status_attention.dds"

local ROW_ICON_DIRECTORY = "images/icons/service/"
local REPLACEMENT_HOURS_ICON = WORKSHOP_ICON_DIRECTORY .. "workshop_edit_value.dds"
local ROW_ICONS = {
    engineOil = "consumables/motorOil.dds",
    hydraulicFluid = "consumables/transmissionHydraulicOil.dds",
    coolant = "consumables/coolant.dds",
    airFilter = "consumables/airFilter.dds",
    fuelFilter = "consumables/fuelFilter.dds",
    oilFilter = "consumables/oilFilter.dds",
    transmissionHydraulicOilFilter = "consumables/transmissionHydraulicOilFilter.dds",
    hydraulicOil = "consumables/hydraulicOil.dds",
    hydraulicOilFilter = "consumables/hydraulicOilFilter.dds",
    battery = "consumables/battery.dds",
    radiator = "components/radiator.dds",
    airIntake = "consumables/airFilter.dds",
    workUnitLubrication = "consumables/workUnitLubrication.dds",
    chassisLubrication = "consumables/chassisLubrication.dds",
    loaderLubrication = "consumables/loaderLubrication.dds",
    hitchLubrication = "consumables/hitchLubrication.dds",
    implementJointLubrication = "consumables/implementJointLubrication.dds",
    implementBearingLubrication = "consumables/implementBearingLubrication.dds",
    implementChainLubrication = "consumables/implementChainLubrication.dds",
    seedMeterCleanliness = "components/seedMeter.dds",
    implementFasteners = "components/implementFrame.dds"
}

local STATUS_PRIORITY = {
    ads_inspection_ok = 0,
    ads_inspection_status_slightly_low = 1,
    ads_inspection_status_near_minimum = 1,
    ads_inspection_status_slightly_darkened = 1,
    ads_inspection_status_oil_darkened = 1,
    ads_inspection_status_hydraulic_fluid_cloudy = 1,
    ads_inspection_status_coolant_inhibitors_low = 1,
    ads_inspection_status_filter_loading = 1,
    ads_inspection_status_lubricant_low = 1,
    ads_inspection_status_fasteners_tight = 0,
    ads_inspection_status_fasteners_slightly_loose = 1,
    ads_inspection_status_fasteners_loose = 4,
    ads_inspection_status_battery_oxidation = 1,
    ads_inspection_status_slight_moisture = 1,
    ads_inspection_status_slightly_dirty = 1,
    ads_inspection_status_slightly_dry = 1,
    ads_inspection_status_low = 2,
    ads_inspection_status_darkened = 2,
    ads_inspection_status_seepage = 2,
    ads_inspection_status_dirty = 3,
    ads_inspection_status_dry = 2,
    ads_inspection_status_very_low = 3,
    ads_inspection_status_below_minimum = 4,
    ads_inspection_status_active_leak = 3,
    ads_inspection_status_heavily_clogged = 3,
    ads_inspection_status_very_dry = 3,
    ads_inspection_status_critically_low = 4,
    ads_inspection_status_critical_condition = 4,
    ads_inspection_status_oil_degraded = 4,
    ads_inspection_status_hydraulic_fluid_contaminated = 4,
    ads_inspection_status_coolant_depleted = 4,
    ads_inspection_status_filter_restricted = 4,
    ads_inspection_status_lubrication_required = 4,
    ads_inspection_status_battery_corrosion = 4,
    ads_inspection_status_severe_leak = 4,
    ads_inspection_status_absent = 5,
    ads_inspection_status_dismantled = 5,
    ads_inspection_status_critically_clogged = 4,
    ads_inspection_status_critically_dry = 4,
    ads_inspection_status_not_required = 0
}

local LUBRICATION_POINTS = {
    {
        capability = "workUnitLubricationEnabled",
        consumableKey = "workUnitLubrication",
        titleKey = "ads_inspection_lubrication_work_unit"
    },
    {
        capability = "frontAxleSteeringLubricationEnabled",
        consumableKey = "chassisLubrication",
        titleKey = "ads_inspection_lubrication_chassis"
    },
    {
        capability = "loaderEquipmentLubricationEnabled",
        consumableKey = "loaderLubrication",
        titleKey = "ads_inspection_lubrication_loader"
    },
    {
        capability = "hitchLubricationEnabled",
        consumableKey = "hitchLubrication",
        titleKey = "ads_inspection_lubrication_hitch"
    },
    {
        attachedFrontLoader = true,
        consumableKey = "implementJointLubrication",
        titleKey = "ads_inspection_lubrication_loader"
    }
}

local function clamp01(value, fallback)
    return math.clamp(tonumber(value) or fallback or 0, 0, 1)
end

local function appendAdditionalLine(lines, textKey, componentNameKey)
    if lines == nil or textKey == nil or textKey == "" then
        return
    end

    local text = g_i18n:getText(textKey)
    if text == nil or text == "" then
        return
    end

    if componentNameKey ~= nil then
        text = g_i18n:getText(componentNameKey) .. " – " .. text
    end

    for _, existing in ipairs(lines) do
        if existing == text then
            return
        end
    end
    table.insert(lines, text)
end

local function buildFindingsData(lines, isImplement)
    local findings = {}
    for _, line in ipairs(lines or {}) do
        table.insert(findings, {
            text = line,
            isImplement = isImplement,
            hasSuspiciousSymptoms = true,
            icon = FINDING_ICON_ATTENTION,
            textColor = BAR_COLOR_WARN,
            iconColor = BAR_COLOR_WARN
        })
    end

    if #findings == 0 then
        table.insert(findings, {
            text = g_i18n:getText("ads_inspection_no_suspicious_symptoms"),
            isImplement = isImplement,
            hasSuspiciousSymptoms = false,
            icon = FINDING_ICON_OK,
            textColor = BAR_COLOR_OK,
            iconColor = BAR_COLOR_OK
        })
    end

    return findings
end

local function getBarColor(value, higherIsBetter, supported)
    if not supported then
        return BAR_COLOR_DISABLED
    end

    local severityValue = higherIsBetter and (1 - value) or value
    if severityValue >= 0.75 then
        return BAR_COLOR_CRITICAL
    elseif severityValue >= 0.40 then
        return BAR_COLOR_WARN
    end
    return BAR_COLOR_OK
end

local function getRowBarColor(row, value)
    if row.barMode == "dipstick" then
        if value < ADS_ServicePoints.DIPSTICK_MIN_LEVEL or value > ADS_ServicePoints.DIPSTICK_MAX_LEVEL then
            return BAR_COLOR_CRITICAL
        elseif value < ADS_ServicePoints.DIPSTICK_NEAR_MIN_LEVEL then
            return BAR_COLOR_WARN
        end
        return BAR_COLOR_OK
    end

    return getBarColor(value, row.higherIsBetter ~= false, true)
end

local function getDipstickBarPosition(value)
    value = math.max(tonumber(value) or 0, 0)
    -- The bar ends at the overfill ceiling, so an overfilled system shows above MAX.
    local displayMaxLevel = math.max(tonumber(ADS_Config.CONSUMABLES.FLUID_OVERFILL_MAX_LEVEL)
        or DIPSTICK_DISPLAY_MAX_LEVEL, ADS_ServicePoints.DIPSTICK_MAX_LEVEL + 0.01)

    if value <= ADS_ServicePoints.DIPSTICK_MIN_LEVEL then
        return DIPSTICK_MIN_POSITION * value / ADS_ServicePoints.DIPSTICK_MIN_LEVEL
    elseif value <= ADS_ServicePoints.DIPSTICK_MAX_LEVEL then
        return DIPSTICK_MIN_POSITION
            + (DIPSTICK_MAX_POSITION - DIPSTICK_MIN_POSITION)
                * (value - ADS_ServicePoints.DIPSTICK_MIN_LEVEL)
                / (ADS_ServicePoints.DIPSTICK_MAX_LEVEL - ADS_ServicePoints.DIPSTICK_MIN_LEVEL)
    end

    return DIPSTICK_MAX_POSITION
        + (1 - DIPSTICK_MAX_POSITION)
            * math.min(
                (value - ADS_ServicePoints.DIPSTICK_MAX_LEVEL)
                    / (displayMaxLevel - ADS_ServicePoints.DIPSTICK_MAX_LEVEL),
                1
            )
end

-- Shared with the canister refill HUD so both show the same dipstick scale.
ADS_InspectionDialog.DIPSTICK_MIN_POSITION = DIPSTICK_MIN_POSITION
ADS_InspectionDialog.DIPSTICK_MAX_POSITION = DIPSTICK_MAX_POSITION

function ADS_InspectionDialog.getDipstickBarPosition(value)
    return getDipstickBarPosition(value)
end

function ADS_InspectionDialog.getDipstickBarColor(value)
    return getRowBarColor({ barMode = "dipstick" }, tonumber(value) or 0)
end

local function getStatusColor(statusKey, fallbackValue)
    if statusKey == "ads_inspection_status_requires_disassembly" then
        return MUTED_TEXT_COLOR
    end

    local priority = STATUS_PRIORITY[statusKey or ""]
    if priority ~= nil then
        if priority >= 4 then
            return BAR_COLOR_CRITICAL
        elseif priority >= 3 then
            return BAR_COLOR_SEVERE
        elseif priority >= 1 then
            return BAR_COLOR_WARN
        end
        return BAR_COLOR_OK
    end
    return getBarColor(clamp01(fallbackValue, 1), true, true)
end

local function getFluidVolumeText(vehicle, fluidKey)
    local _, capacity, level = ADS_Consumables.getFluidRoomLiters(vehicle, fluidKey)
    return string.format("%.1f / %.1f %s", capacity * level, capacity, g_i18n:getText("ads_ws_liters_unit"))
end

local function getConsumableTierBadge(consumables, consumableKey)
    if consumables == nil or consumableKey == nil then
        return nil
    end
    local state = consumables[consumableKey]
    local tier = ADS_Consumables ~= nil
        and ADS_Consumables.getStateTier ~= nil
        and ADS_Consumables.getStateTier(state) or nil
    return ADS_Utils.getTierBadge("consumable", tier, consumableKey)
end

function ADS_InspectionDialog.getFluidCondition(vehicle, key)
    local status, level = ADS_ServicePoints.getVisualFluidReading(vehicle, key)
    return status, getStatusColor(status), level
end

-- Shared with the in-world manual inspection: the window and the point plaques
-- must use the same wording and colours.
function ADS_InspectionDialog.getStatusColor(statusKey, fallbackValue)
    return getStatusColor(statusKey, fallbackValue)
end

function ADS_InspectionDialog.getLubricationCondition(level)
    return ADS_ServicePoints.getLubricationCondition(level)
end

function ADS_InspectionDialog.getCloggingCondition(clogging)
    return ADS_ServicePoints.getCloggingCondition(clogging)
end

--- Condition of one in-world inspection point: conditionKey, color, barValue, barMode.
--- Fluids keep the dipstick (barMode "dipstick", barValue = level). Every other point
--- shows its wording only: barValue and barMode are nil.
--- opened: the impact wrench opened a field filter (ADS_ServicePointHud), so its
--- contamination reads like the air filter's instead of "requires disassembly".
function ADS_InspectionDialog.getInspectionPointCondition(vehicle, key, opened)
    local conditionKey, level, barMode = ADS_ServicePoints.getVisualPointCondition(vehicle, key, opened)
    if conditionKey == nil then return nil end
    return conditionKey, getStatusColor(conditionKey), level, barMode
end

function ADS_InspectionDialog.getVisualFindings(vehicle)
    return ADS_ServicePoints.getVisualFindings(vehicle)
end

-- Condition of one finding point: its text and the panel's warning colour, or the
-- panel's "no suspicious symptoms" when the fault is gone by the time it is looked at.
-- What the window's row adds to a consumable's name and condition, for the in-world
-- manual inspection: badges after the name (size grade where the part has one, then the
-- quality tier or grease type) and the hours since replacement (fluids and parts with a
-- replacement counter; lubrication has none). Nil for points without a consumable.
local FLUID_DETAIL_KEYS = {motorOil = true, transmissionHydraulicOil = true, coolant = true, hydraulicOil = true}
function ADS_InspectionDialog.getInspectionPointDetails(vehicle, key)
    local spec = vehicle ~= nil and (vehicle.spec_AdvancedDamageSystem or vehicle.spec_AdvancedDamageSystemImplement) or nil
    local consumables = spec ~= nil and spec.consumables or nil
    local state = consumables ~= nil and consumables[key] or nil
    if state == nil then return nil end
    -- Like the window's rows: a removed part shows no badges and no hours.
    if state.installed == false then return {badges = {}} end
    local isPart = false
    for _, part in ipairs(INSPECTION_PARTS) do
        if part.key == key then isPart = true end
    end
    local badges = {}
    if isPart then badges[#badges + 1] = ADS_Utils.getConsumableSizeBadge(vehicle, key) end
    badges[#badges + 1] = getConsumableTierBadge(consumables, key)
    local replacement
    if isPart or FLUID_DETAIL_KEYS[key] or key == "implementFasteners" or key == "seedMeterCleanliness" then
        replacement = ADS_Utils.formatConsumableReplacementHours(vehicle, state)
        if replacement == "-" then replacement = nil end
    end
    return {badges = badges, replacement = replacement}
end

function ADS_InspectionDialog.getFindingCondition(vehicle, componentId)
    for _, finding in ipairs(ADS_InspectionDialog.getVisualFindings(vehicle)) do
        if finding.componentId == componentId then return finding.textKey, BAR_COLOR_WARN end
    end
    return "ads_inspection_no_suspicious_symptoms", BAR_COLOR_OK
end

local function getRowByTarget(dialog, target)
    local targetAliases = {
        transmissionOil = "hydraulicFluid"
    }
    target = targetAliases[target] or target

    for _, row in ipairs(dialog.technicalFluidsData or {}) do
        if row.target == target then
            return row
        end
    end
    return nil
end

local function applyBreakdownInspectionFindings(dialog, additionalLines)
    local vehicle = dialog.vehicle
    if vehicle == nil or vehicle.getActiveBreakdowns == nil or ADS_VehiclePerformance == nil then
        return
    end

    local registry = ADS_VehiclePerformance.ConditionRegistry or {}
    for breakdownId, breakdown in pairs(vehicle:getActiveBreakdowns() or {}) do
        local registryEntry = registry[breakdownId]
        local findings = registryEntry ~= nil
            and registryEntry.kind == ADS_VehiclePerformance.CONDITION_KINDS.COMPONENT
            and registryEntry.inspection
            or nil

        for _, finding in ipairs(findings or {}) do
            local breakdownProgress = math.clamp(tonumber(breakdown.breakdownProgress) or 0, 0, 1)
            if breakdownProgress >= (tonumber(finding.startProgress) or 0)
                and ADS_VehiclePerformance.isEntryApplicable(dialog.vehicle, finding) then
            if finding.target ~= nil and finding.status ~= nil then
                local row = getRowByTarget(dialog, finding.target)
                if row ~= nil then
                    local currentPriority = STATUS_PRIORITY[row.conditionStatusKey or ""] or 0
                    local newPriority = STATUS_PRIORITY[finding.status] or 0
                    if newPriority >= currentPriority then
                        row.conditionStatusKey = finding.status
                        row.condition = g_i18n:getText(finding.status)
                    end
                end
            end
            appendAdditionalLine(additionalLines, finding.additional)
            end
        end
    end
end

local function configureBar(cell, row)
    local container = cell:getAttribute("inspectionLevelContainer")
    local showBar = row.showBar == true
    if container ~= nil then
        container:setVisible(showBar)
    end
    if not showBar then
        return
    end

    local track = cell:getAttribute("inspectionLevelTrack")
    local fill = cell:getAttribute("inspectionLevelFill")
    local marker = cell:getAttribute("inspectionLevelMarker")
    if track == nil or fill == nil or marker == nil then
        return
    end

    local supported = row.supported ~= false
    local value = tonumber(row.value) or 0
    local barPosition = row.barMode == "dipstick" and getDipstickBarPosition(value) or clamp01(value, 0)
    fill:setVisible(supported)
    marker:setVisible(supported)

    if supported then
        local trackWidth = track.size[1]
        local fillWidth = trackWidth * barPosition
        fill:setSize(fillWidth, nil)
        marker:setPosition(math.max(fillWidth - marker.size[1] * 0.5, 0), marker.position[2])
        fill.color = getRowBarColor(row, value)
    end
end

local function setColumnPosition(element, x)
    if element ~= nil then
        element:setPosition(getNormalizedScreenValues(x, 0), nil)
    end
end

local function layoutServiceColumns(cell, drainButton, showActions)
    local condition = cell:getAttribute("inspectionCondition")
    local conditionWidth = showActions and 140 or 240
    condition:setSize(getNormalizedScreenValues(conditionWidth, 0), nil)

    local replacementX = showActions and 435 or 535
    setColumnPosition(cell:getAttribute("inspectionReplacement"), replacementX)
    setColumnPosition(cell:getAttribute("inspectionReplacementText"), replacementX)
    setColumnPosition(cell:getAttribute("inspectionHoursAction"), replacementX + 67)

    if drainButton ~= nil then
        local level = cell:getAttribute("inspectionLevelContainer")
        local capacity = cell:getAttribute("inspectionCapacity")
        setColumnPosition(level, showActions and 640 or 720)
        local barRight = level.position[1] + level.size[1]
        local rightEdge = showActions and drainButton.position[1] or cell.size[1]
        local capacityX = (barRight + rightEdge - capacity.size[1]) * 0.5
        capacity:setPosition(capacityX, nil)
        cell:getAttribute("inspectionCapacityText"):setPosition(capacityX, nil)
    end
end

function ADS_InspectionDialog.register()
    local dialog = ADS_InspectionDialog.new()
    g_gui:loadGui(modDirectory .. "gui/dialogs/ADS_InspectionDialog.xml", "ADS_InspectionDialog", dialog)
    local workshopIconDirectory = modDirectory .. WORKSHOP_ICON_DIRECTORY
    local vehicleSummaryIcons = {
        {dialog.vehicleValueIcon, "workshop_total_cost.dds"},
        {dialog.vehicleAgeIcon, "workshop_log_date.dds"},
        {dialog.operatingHoursIcon, "workshop_log_hours.dds"},
        {dialog.serviceIntervalIcon, "workshop_service_interval_monochrome.dds"},
        {dialog.conditionIcon, "workshop_overview.dds"},
        {dialog.reliabilityIcon, "workshop_vehicle_reliability.dds"},
        {dialog.maintainabilityIcon, "workshop_vehicle_maintainability.dds"},
        {dialog.lastInspectionIcon, "workshop_log_date.dds"}
    }
    for _, entry in ipairs(vehicleSummaryIcons) do
        if entry[1] ~= nil and entry[1].setImageFilename ~= nil then
            entry[1]:setImageFilename(workshopIconDirectory .. entry[2])
        end
    end
    if dialog.vehicleImageBg ~= nil and dialog.vehicleImageBg.setImageFilename ~= nil then
        dialog.vehicleImageBg:setImageFilename(modDirectory .. "images/pictures/backgrounds/workshopVehicleBackground.dds")
    end
    for elementName, filename in pairs(SECTION_ICONS) do
        local element = dialog[elementName]
        if element ~= nil and element.setImageFilename ~= nil then
            element:setImageFilename(modDirectory .. "images/icons/inspection/" .. filename)
        end
    end
    ADS_InspectionDialog.INSTANCE = dialog
end

function ADS_InspectionDialog.new(target, customMt)
    local dialog = MessageDialog.new(target, customMt or ADS_InspectionDialog_mt)
    dialog.vehicle = nil
    dialog.isDialogOpen = false
    dialog.isBackAllowed = true
    dialog.technicalFluidsData = {}
    dialog.filtersData = {}
    dialog.coolingAndAirData = {}
    dialog.lubricationData = {}
    dialog.findingsData = {}
    return dialog
end

function ADS_InspectionDialog.show(vehicle)
    if ADS_InspectionDialog.INSTANCE == nil then
        ADS_InspectionDialog.register()
    end
    local implement = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem == nil
        and ADS_ImplementState ~= nil and ADS_ImplementState.isStandaloneServiceImplement(vehicle)
    if not implement and (vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil) then return end

    local dialog = ADS_InspectionDialog.INSTANCE
    dialog.vehicle = vehicle
    dialog.isImplement = implement
    dialog:updateScreen()
    g_gui:showDialog("ADS_InspectionDialog")
end

function ADS_InspectionDialog.onServiceModeChanged()
    local dialog = rawget(ADS_InspectionDialog, "INSTANCE")
    if dialog ~= nil and dialog.isDialogOpen and dialog.showServiceActions ~= ADS_Config.isSimplifiedServiceEnabled() then
        dialog:updateScreen()
    end
end

function ADS_InspectionDialog.onFrontLoaderGreaseChanged(loader)
    local dialog = ADS_InspectionDialog.INSTANCE
    if dialog == nil or not dialog.isDialogOpen or dialog.vehicle == nil
        or (dialog.vehicle ~= loader and ADS_ImplementState.getAttachedFrontLoader(dialog.vehicle) ~= loader) then
        return
    end

    for _, row in ipairs(dialog.lubricationData) do
        if row.greaseOwner == loader then
            local grease = loader.spec_AdvancedDamageSystemImplement.consumables
            local condition = ADS_ServicePoints.getLubricationCondition(grease[row.consumableKey].level)
            local badge = getConsumableTierBadge(grease, row.consumableKey)
            local previousBadge = row.tierBadge
            local sameBadge = badge == previousBadge or (badge ~= nil and previousBadge ~= nil
                and badge.text == previousBadge.text and badge.color == previousBadge.color)
            if condition ~= row.conditionStatusKey or not sameBadge then
                row.conditionStatusKey = condition
                row.tierBadge = badge
                dialog.lubricationList:reloadData()
            end
            return
        end
    end
end

function ADS_InspectionDialog:updateVehicleSummary()
    local vehicle = self.vehicle
    local storeItem = g_storeManager ~= nil and g_storeManager:getItemByXMLFilename(vehicle.configFileName) or nil
    local imageFilename = storeItem ~= nil and storeItem.imageFilename or "dataS/menu/blank.png"
    local vehicleName = storeItem ~= nil and storeItem.name or "-"

    if vehicle.getFullName ~= nil then
        vehicleName = vehicle:getFullName()
    elseif vehicle.getName ~= nil then
        vehicleName = vehicle:getName()
    end
    if vehicle.getImageFilename ~= nil then
        local customImageFilename = vehicle:getImageFilename()
        if customImageFilename ~= nil and customImageFilename ~= "" then
            imageFilename = customImageFilename
        end
    end

    self.vehicleImageElement:setImageFilename(imageFilename)
    self.vehicleNameElement:setText(vehicleName)
    ADS_Utils.applyVehicleWarrantyBadge(vehicle, self.vehicleNameElement,
        self.vehicleWarrantyBadge, self.vehicleWarrantyBadgeText,
        self.vehicleLeasingBadge, self.vehicleLeasingBadgeText)

    local sellPrice = vehicle.getSellPrice ~= nil and tonumber(vehicle:getSellPrice()) or 0
    local purchasePrice = vehicle.getPrice ~= nil and tonumber(vehicle:getPrice()) or sellPrice
    local currentValue = math.min(
        math.floor(sellPrice * EconomyManager.DIRECT_SELL_MULTIPLIER),
        purchasePrice
    )
    local currentValueText = g_i18n:formatMoney(currentValue, 0, true, false)
    local newPrice = nil
    if storeItem ~= nil then
        newPrice = StoreItemUtil.getDefaultPrice(storeItem, vehicle.configurations)
        if newPrice == nil or newPrice <= 0 then
            newPrice = storeItem.price
        end
    end
    if newPrice ~= nil and newPrice > 0 then
        self.vehicleValueElement:setText(string.format(
            "%s / %s",
            currentValueText,
            g_i18n:formatMoney(newPrice, 0, true, false)
        ))
    else
        self.vehicleValueElement:setText(currentValueText)
    end

    local formattedOperatingHours = ADS_Utils.formatVehicleOperatingHours(vehicle)
    self.operatingHoursElement:setText(string.format("%s %s", formattedOperatingHours, g_i18n:getText("ads_ws_hours_unit")))
    self.vehicleAgeElement:setText(string.format("%d %s", math.floor(tonumber(vehicle.age) or 0), g_i18n:getText("ads_ws_age_unit")))

    local condition, isCompleteConditionInspection
    if self.isImplement then
        condition = ADS_Components.getConditionLevel(vehicle)
        isCompleteConditionInspection = false
    else
        condition, isCompleteConditionInspection = vehicle:getLastInspectedCondition()
    end
    local conditionText = ADS_Utils.formatCondition(condition, isCompleteConditionInspection)
    local conditionColor = condition ~= nil
        and {ADS_Utils.getValueColor(condition, 0.8, 0.6, 0.4, 0.2, false)}
        or {0.65, 0.65, 0.65, 1}
    self.conditionValueElement:setText(conditionText)
    self.conditionValueElement:setTextColor(
        conditionColor[1], conditionColor[2], conditionColor[3], conditionColor[4]
    )
    local conditionBadgeColor = condition ~= nil
        and ADS_Utils.getValueBadgeColor(condition, 0.8, 0.6, 0.4, 0.2)
        or {0.45, 0.45, 0.45, 1}
    local conditionBadgeApplied = ADS_Utils.applyValueBadge ~= nil
        and ADS_Utils.applyValueBadge(
            self.conditionBadge,
            self.conditionBadgeText,
            conditionText,
            conditionBadgeColor,
            210,
            10,
            14
        ) or false
    self.conditionValueElement:setVisible(not conditionBadgeApplied)

    local spec = vehicle.spec_AdvancedDamageSystem or vehicle.spec_AdvancedDamageSystemImplement
    local reliability = spec.reliability or 1
    local reliabilityText = ADS_Utils.formatReliability(reliability)
    local reliabilityColor = {
        ADS_Utils.getValueColor(reliability, 1.2, 1.1, 1.0, 0.9, false)
    }
    self.reliabilityValueElement:setText(reliabilityText)
    self.reliabilityValueElement:setTextColor(
        reliabilityColor[1], reliabilityColor[2], reliabilityColor[3], reliabilityColor[4]
    )
    local reliabilityBadgeApplied = ADS_Utils.applyValueBadge ~= nil
        and ADS_Utils.applyValueBadge(
            self.reliabilityBadge,
            self.reliabilityBadgeText,
            reliabilityText,
            ADS_Utils.getValueBadgeColor(reliability, 1.2, 1.1, 1.0, 0.9),
            210,
            10,
            14
        ) or false
    self.reliabilityValueElement:setVisible(not reliabilityBadgeApplied)

    self:updateInspectionDate()
    self.serviceIntervalValueElement:setText(self.isImplement and "-" or ADS_Utils.formatServiceInterval(vehicle))

    local maintainability = spec.maintainability or 1
    local maintainabilityText = ADS_Utils.formatMaintainability(maintainability)
    local maintainabilityColor = {
        ADS_Utils.getValueColor(maintainability, 1.2, 1.1, 1.0, 0.9, false)
    }
    self.maintainabilityValueElement:setText(maintainabilityText)
    self.maintainabilityValueElement:setTextColor(
        maintainabilityColor[1],
        maintainabilityColor[2],
        maintainabilityColor[3],
        maintainabilityColor[4]
    )
    local maintainabilityBadgeApplied = ADS_Utils.applyValueBadge ~= nil
        and ADS_Utils.applyValueBadge(
            self.maintainabilityBadge,
            self.maintainabilityBadgeText,
            maintainabilityText,
            ADS_Utils.getValueBadgeColor(maintainability, 1.2, 1.1, 1.0, 0.9),
            210,
            10,
            14
        ) or false
    self.maintainabilityValueElement:setVisible(not maintainabilityBadgeApplied)

    if g_currentMission ~= nil then
        local balanceText = g_i18n:formatMoney(math.floor(g_currentMission:getMoney()), 0, true, false)
        self.balanceElement:setText(balanceText)
        ADS_Utils.updateMoneyBoxLayout(
            self.balanceTitleElement,
            self.balanceElement,
            self.moneyBox,
            self.moneyBoxBg,
            g_i18n:getText("ui_balance"),
            balanceText
        )
    end
end

function ADS_InspectionDialog:updateInspectionDate()
    local date
    if self.isImplement then
        self.inspectionStateRevision = ADS_Workshop.getRevision()
        date = ADS_Maintenance.getLastInspectionDate(self.vehicle)
    else
        date = self.vehicle:getLastInspectionDate()
    end
    self.lastInspectionElement:setText(ADS_Utils.formatVehicleDate(date))
end

function ADS_InspectionDialog:updateModeLayout()
    if self.layoutIsImplement == self.isImplement then return false end
    self.layoutIsImplement = self.isImplement

    local widths = self.fullLayoutWidths or {}
    self.fullLayoutWidths = widths
    for name, pixels in pairs(IMPLEMENT_WIDTHS) do
        local element = self[name]
        widths[name] = widths[name] or element.size[1]
        local width = widths[name]
        if self.isImplement then width = getNormalizedScreenValues(pixels, 0) end
        element:setSize(width, nil)
    end

    -- The shared badge layout restores this width before placing its chips.
    self.vehicleNameElement.adsWarrantyFullWidth = self.vehicleNameElement.size[1]
    if self.isImplement then self.vehicleSummarySpecs:setVisible(false) end

    local rightX = getNormalizedScreenValues(self.isImplement and 10 or 710, 0)
    self.inspectionRightPanel:setPosition(rightX, nil)
    for _, element in ipairs({self.inspectionFluidsPanel, self.inspectionLeftPanel,
            self.coolingAndAirSectionElement}) do
        element:setVisible(not self.isImplement)
    end
    return true
end

function ADS_InspectionDialog:updateLubricationLayout()
    local rowCount = #self.lubricationData
    local extraHeight = math.max(rowCount - LUBRICATION_BASE_ROWS, 0)
        * (INSPECTION_ROW_HEIGHT + INSPECTION_ROW_SPACING)
    local hasLubrication = rowCount > 0
    local listHeight = hasLubrication
        and rowCount * INSPECTION_ROW_HEIGHT + (rowCount - 1) * INSPECTION_ROW_SPACING
        or 0
    local lastRowBottom = LUBRICATION_LIST_TOP + extraHeight - listHeight

    self.lubricationSectionElement:setVisible(hasLubrication)
    self.lubricationList:setVisible(hasLubrication)

    if hasLubrication then
        local _, listHeightY = getNormalizedScreenValues(0, listHeight)
        local _, listPositionY = getNormalizedScreenValues(0, lastRowBottom)
        self.lubricationList:setSize(nil, listHeightY)
        self.lubricationList:setPosition(nil, listPositionY)
    end
end

local function getExtraRowsHeight(rowCount, baseRows)
    local extraRows = math.max((rowCount or 0) - baseRows, 0)
    local _, height = getNormalizedScreenValues(0, extraRows * (INSPECTION_ROW_HEIGHT + INSPECTION_ROW_SPACING))
    return height
end

local function applyGrowth(self, base, elements, extraHeight)
    for _, entry in ipairs(elements) do
        local element = self[entry[1]]
        if element ~= nil then
            local key = entry[1] .. ":" .. entry[2]
            local isSize = entry[2] == "size"
            if base.growth[key] == nil then
                base.growth[key] = isSize and element.size[2] or element.position[2]
            end
            if isSize then
                element:setSize(nil, base.growth[key] + extraHeight)
            else
                element:setPosition(nil, base.growth[key] + extraHeight)
            end
        end
    end
end

function ADS_InspectionDialog:updateFindingsLayout()
    local base = self.findingsBaseLayout
    if base == nil then
        -- Capture the XML's one-row layout once so reopening or shrinking the
        -- list never accumulates offsets from the previously displayed count.
        base = {
            dialogHeight = self.dialogElement.size[2],
            lowerHeight = self.inspectionLowerLayout.size[2],
            panelHeight = self.visualFindingsSectionElement.size[2],
            borderHeight = self.findingsPanelBorder.size[2],
            surfaceHeight = self.findingsPanelSurface.size[2],
            rowHeight = self.findingsRowElement.size[2],
            rowY = self.findingsRowElement.position[2],
            listHeight = self.findingsList.size[2],
            iconY = self.visualFindingsIconElement.position[2],
            titleY = self.visualFindingsTitleElement.position[2],
            lineY = self.visualFindingsLineElement.position[2],
            fluidsY = self.inspectionFluidsPanel.position[2],
            leftY = self.inspectionLeftPanel.position[2],
            rightY = self.inspectionRightPanel.position[2],
            growth = {}
        }
        self.findingsBaseLayout = base
    end

    -- Extra fluid / filter rows (separate work hydraulics) grow their panels.
    local fluidsExtraY = getExtraRowsHeight(#(self.technicalFluidsData or {}), FLUID_LIST_BASE_ROWS)
    local filtersExtraY = getExtraRowsHeight(#(self.filtersData or {}), FILTER_LIST_BASE_ROWS)
    local lubricationExtraY = getExtraRowsHeight(#(self.lubricationData or {}), LUBRICATION_BASE_ROWS)
    local lowerExtraY = math.max(filtersExtraY, lubricationExtraY)
    applyGrowth(self, base, FLUIDS_GROWTH, fluidsExtraY)
    applyGrowth(self, base, FILTERS_GROWTH, filtersExtraY)
    applyGrowth(self, base, RIGHT_PANEL_GROWTH, lowerExtraY)
    applyGrowth(self, base, LUBRICATION_HEADING_GROWTH, lubricationExtraY)

    local visibleRows = math.max(math.min(#self.findingsData, FINDINGS_VISIBLE_ROWS), 1)
    local extraHeight = (visibleRows - 1) * (INSPECTION_ROW_HEIGHT + INSPECTION_ROW_SPACING)
    local _, extraHeightY = getNormalizedScreenValues(0, extraHeight)

    local _, findingsBottomY = getNormalizedScreenValues(0, self.isImplement and IMPLEMENT_FINDINGS_BOTTOM_INSET or 0)
    local _, findingsTopY = getNormalizedScreenValues(0, self.isImplement and IMPLEMENT_FINDINGS_TOP_INSET or 0)
    local headingShiftY = extraHeightY + findingsBottomY
    local panelGrowthY = headingShiftY + findingsTopY

    self.findingsList:setSize(nil, base.listHeight + extraHeightY)
    self.findingsRowElement:setSize(nil, base.rowHeight + extraHeightY)
    self.findingsRowElement:setPosition(nil, base.rowY + findingsBottomY)
    self.visualFindingsSectionElement:setSize(nil, base.panelHeight + panelGrowthY)
    self.findingsPanelBorder:setSize(nil, base.borderHeight + panelGrowthY)
    self.findingsPanelSurface:setSize(nil, base.surfaceHeight + panelGrowthY)
    self.visualFindingsIconElement:setPosition(nil, base.iconY + headingShiftY)
    self.visualFindingsTitleElement:setPosition(nil, base.titleY + headingShiftY)
    self.visualFindingsLineElement:setPosition(nil, base.lineY + headingShiftY)

    -- Grow the surrounding dialog too: added findings must not overlap the
    -- inspection panels above them or the action buttons below them.
    self.inspectionFluidsPanel:setPosition(nil, base.fluidsY + panelGrowthY + lowerExtraY)
    self.inspectionLeftPanel:setPosition(nil, base.leftY + panelGrowthY)
    self.inspectionRightPanel:setPosition(nil, base.rightY + panelGrowthY)
    local totalExtraY = panelGrowthY + lowerExtraY + fluidsExtraY
    if self.isImplement then
        local height = IMPLEMENT_LUBRICATION_PANEL_HEIGHT + math.max(#(self.lubricationData or {}) - LUBRICATION_BASE_ROWS, 0)
            * (INSPECTION_ROW_HEIGHT + INSPECTION_ROW_SPACING)
        local _, panelHeight = getNormalizedScreenValues(0, height)
        local _, surfaceHeight = getNormalizedScreenValues(0, height - 4)
        local compactBodyHeight = panelHeight + base.rightY
        self.inspectionRightPanel:setSize(nil, panelHeight)
        self.rightPanelBorder:setSize(nil, panelHeight)
        self.rightPanelSurface:setSize(nil, surfaceHeight)
        self.lubricationSectionElement:setSize(nil, panelHeight)
        totalExtraY = panelGrowthY + compactBodyHeight - base.lowerHeight
    end
    self.inspectionLowerLayout:setSize(nil, base.lowerHeight + totalExtraY)
    self.dialogElement:setSize(nil, base.dialogHeight + totalExtraY)
end

function ADS_InspectionDialog:updateImplementRows()
    local vehicle = self.vehicle
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    local consumables = spec ~= nil and spec.consumables or {}
    local frontLoader = ADS_ImplementState ~= nil and ADS_ImplementState.isTractorFrontLoader(vehicle)
    self.technicalFluidsData, self.filtersData, self.coolingAndAirData = {}, {}, {}
    self.lubricationData = {}
    for _, key in ipairs(ADS_ServicePoints.LUBRICATION_POINT_KEYS) do
        if ADS_ServicePoints.getLubricationPointOffset(vehicle, key) ~= nil then
            local keys = {key}
            local name = ADS_Consumables.getLubricationPointsName(keys, vehicle)
            self.lubricationData[#self.lubricationData + 1] = {
                consumableKey = key,
                greaseOwner = frontLoader and vehicle or nil,
                iconKey = frontLoader and "loaderLubrication" or key,
                tooltipConsumableKey = frontLoader and "loaderLubrication" or nil,
                tierBadge = getConsumableTierBadge(consumables, key),
                title = g_i18n:getText("ads_lubrication_point_" .. name),
                conditionStatusKey = ADS_ServicePoints.getLubricationCondition(ADS_Consumables.getLubricationLevel(vehicle, keys)),
                supported = true
            }
        end
    end
    if consumables.seedMeterCleanliness and ADS_Consumables.isConsumableApplicable(vehicle, "seedMeterCleanliness") then
        local meter = consumables.seedMeterCleanliness
        self.lubricationData[#self.lubricationData + 1] = {
            consumableKey = "seedMeterCleanliness", iconKey = "seedMeterCleanliness",
            title = g_i18n:getText("ads_seed_meter"),
            conditionStatusKey = ADS_ServicePoints.getSeedMeterCondition(meter.level),
            replacement = ADS_Utils.formatConsumableReplacementHours(vehicle, meter),
            supported = true
        }
    end
    if ADS_Consumables ~= nil and ADS_Consumables.isConsumableApplicable ~= nil
        and ADS_Consumables.isConsumableApplicable(vehicle, "implementFasteners") then
        local fastenersState = consumables.implementFasteners or {}
        self.lubricationData[#self.lubricationData + 1] = {
            consumableKey = "implementFasteners",
            iconKey = "implementFasteners",
            tierBadge = nil,
            title = g_i18n:getText("ads_fasteners_point_implement"),
            conditionStatusKey = ADS_ServicePoints.getFastenersCondition(fastenersState.level),
            replacement = ADS_Utils.formatConsumableReplacementHours(vehicle, fastenersState),
            supported = true
        }
    end
    if #self.lubricationData == 0 then
        self.lubricationData[1] = {
            iconKey = "workUnitLubrication",
            title = g_i18n:getText("ads_inspection_not_applicable"),
            showCondition = false
        }
    end

    local lines = {}
    for _, finding in ipairs(ADS_ServicePoints.getVisualFindings(vehicle)) do
        appendAdditionalLine(lines, finding.textKey, finding.componentNameKey)
    end
    self.findingsData = buildFindingsData(lines, true)
end

function ADS_InspectionDialog:updateScreen()
    if self.vehicle == nil then
        return
    end

    local modeChanged = self:updateModeLayout()
    self:updateVehicleSummary()

    self.showServiceActions = ADS_Config.isSimplifiedServiceEnabled()
    local forSale = ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(self.vehicle)
    -- Keep Back and its Esc binding active when the service interval is unavailable.
    if self.inspectionActions ~= nil then
        self.inspectionActions:setVisible(true)
    end
    if self.inspectionBackButton ~= nil then
        self.inspectionBackButton:setVisible(true)
    end
    if self.inspectionIntervalButton ~= nil then
        self.inspectionIntervalButton:setVisible(not self.isImplement and not forSale)
    end
    self.inspectionActions:invalidateLayout()

    if self.isImplement then
        self:updateImplementRows()
    else
        self:updateMotorizedRows()
    end

    self:updateLubricationLayout()
    self:updateFindingsLayout()
    for _, list in ipairs({self.technicalFluidsList, self.filtersList, self.coolingAndAirList,
            self.lubricationList, self.findingsList}) do
        list:setDataSource(self)
        list:setDelegate(self)
        local switchesTemplate = list == self.lubricationList or list == self.findingsList
        list:reloadData(modeChanged and switchesTemplate)
    end
end

function ADS_InspectionDialog:updateMotorizedRows()
    local vehicle = self.vehicle
    local spec = vehicle.spec_AdvancedDamageSystem
    local capabilities = spec.adsVehicleCapabilities or {}
    local blowOutSupported = capabilities.requiresBlowOut == true
    local consumables = spec.consumables or {}
    local motorOil = consumables.motorOil or {}
    local hydraulicOil = consumables.transmissionHydraulicOil or {}
    local hvlpOil = consumables.hydraulicOil or {}
    local coolant = consumables.coolant or {}

    self.technicalFluidsData = {
        {
            target = "engineOil",
            consumableKey = "motorOil",
            iconKey = "engineOil",
            tierBadge = getConsumableTierBadge(consumables, "motorOil"),
            title = g_i18n:getText("ads_inspection_engine_oil"),
            value = tonumber(motorOil.level) or 1,
            conditionStatusKey = ADS_InspectionDialog.getFluidCondition(vehicle, "motorOil"),
            replacement = ADS_Utils.formatConsumableReplacementHours(vehicle, motorOil),
            capacity = getFluidVolumeText(vehicle, "motorOil"),
            supported = ADS_Consumables.isConsumableApplicable(vehicle, "motorOil"),
            higherIsBetter = true,
            barMode = "dipstick",
            showBar = true
        },
        {
            target = "hydraulicFluid",
            consumableKey = "transmissionHydraulicOil",
            iconKey = "hydraulicFluid",
            tierBadge = getConsumableTierBadge(consumables, "transmissionHydraulicOil"),
            title = g_i18n:getText(ADS_Consumables.getConsumableNameKey(
                vehicle, "transmissionHydraulicOil", "ads_inspection_hydraulic_fluid")),
            value = tonumber(hydraulicOil.level) or 1,
            conditionStatusKey = ADS_InspectionDialog.getFluidCondition(vehicle, "transmissionHydraulicOil"),
            replacement = ADS_Utils.formatConsumableReplacementHours(vehicle, hydraulicOil),
            capacity = getFluidVolumeText(vehicle, "transmissionHydraulicOil"),
            supported = ADS_Consumables.isConsumableApplicable(vehicle, "transmissionHydraulicOil"),
            higherIsBetter = true,
            barMode = "dipstick",
            showBar = true
        },
        {
            target = "coolant",
            consumableKey = "coolant",
            iconKey = "coolant",
            tierBadge = getConsumableTierBadge(consumables, "coolant"),
            title = g_i18n:getText("ads_inspection_coolant"),
            value = tonumber(coolant.level) or 1,
            conditionStatusKey = ADS_InspectionDialog.getFluidCondition(vehicle, "coolant"),
            replacement = ADS_Utils.formatConsumableReplacementHours(vehicle, coolant),
            capacity = getFluidVolumeText(vehicle, "coolant"),
            supported = ADS_Consumables.isConsumableApplicable(vehicle, "coolant"),
            higherIsBetter = true,
            barMode = "dipstick",
            showBar = true
        }
    }
    -- Separate work hydraulics: their HVLP oil follows the transmission UTTO.
    if ADS_Consumables.isConsumableApplicable(vehicle, "hydraulicOil") then
        table.insert(self.technicalFluidsData, 3, {
            target = "hydraulicOil",
            consumableKey = "hydraulicOil",
            iconKey = "hydraulicOil",
            tierBadge = getConsumableTierBadge(consumables, "hydraulicOil"),
            title = g_i18n:getText("ads_inspection_hydraulic_oil"),
            value = tonumber(hvlpOil.level) or 1,
            conditionStatusKey = ADS_InspectionDialog.getFluidCondition(vehicle, "hydraulicOil"),
            replacement = ADS_Utils.formatConsumableReplacementHours(vehicle, hvlpOil),
            capacity = getFluidVolumeText(vehicle, "hydraulicOil"),
            supported = true,
            higherIsBetter = true,
            barMode = "dipstick",
            showBar = true
        })
    end

    self.filtersData = {}
    for _, part in ipairs(INSPECTION_PARTS) do
        local state = consumables[part.key] or {}
        local conditionKey = ADS_Consumables.getVisualConditionKey(part.key, state)

        if part.optional ~= true or ADS_Consumables.isConsumableApplicable(vehicle, part.key) then
        table.insert(self.filtersData, {
            target = part.key,
            consumableKey = part.key,
            iconKey = part.key,
            sizeBadge = ADS_Utils.getConsumableSizeBadge(vehicle, part.key),
            tierBadge = getConsumableTierBadge(consumables, part.key),
            title = g_i18n:getText(ADS_Consumables.getConsumableNameKey(vehicle, part.key, part.titleKey)),
            conditionStatusKey = conditionKey,
            replacement = ADS_Utils.formatConsumableReplacementHours(vehicle, state),
            installed = state.installed ~= false,
            supported = ADS_Consumables.isConsumableApplicable(vehicle, part.key)
        })
        end
    end

    self.coolingAndAirData = {
        {
            target = "radiator",
            iconKey = "radiator",
            title = g_i18n:getText("ads_inspection_radiator"),
            conditionStatusKey = ADS_ServicePoints.getCloggingCondition(spec.radiatorClogging),
            supported = blowOutSupported
        },
        {
            target = "airIntake",
            iconKey = "airIntake",
            title = g_i18n:getText("ads_inspection_air_duct"),
            conditionStatusKey = ADS_ServicePoints.getCloggingCondition(spec.airIntakeClogging),
            supported = blowOutSupported
        }
    }

    self.lubricationData = {}
    local loader = ADS_ImplementState ~= nil and ADS_ImplementState.getAttachedFrontLoader ~= nil
        and ADS_ImplementState.getAttachedFrontLoader(vehicle) or nil
    for _, point in ipairs(LUBRICATION_POINTS) do
        local owner, grease = vehicle, consumables
        if point.attachedFrontLoader then
            owner = loader
            grease = loader ~= nil and loader.spec_AdvancedDamageSystemImplement.consumables or nil
        elseif capabilities[point.capability] ~= true then
            owner = nil
        end
        if owner ~= nil and grease ~= nil and ADS_Consumables.isConsumableApplicable(owner, point.consumableKey) then
            table.insert(self.lubricationData, {
                consumableKey = point.consumableKey,
                greaseOwner = point.attachedFrontLoader and owner or nil,
                title = g_i18n:getText(point.titleKey),
                sizeBadge = point.attachedFrontLoader and ADS_Utils.getVehicleNameBadge(owner) or nil,
                -- The badge shows the dominant grease type in the current mixture.
                tierBadge = getConsumableTierBadge(grease, point.consumableKey),
                conditionStatusKey = ADS_ServicePoints.getLubricationCondition(
                    (grease[point.consumableKey] or {}).level
                ),
                iconKey = point.attachedFrontLoader and "loaderLubrication" or point.consumableKey,
                tooltipConsumableKey = point.attachedFrontLoader and "loaderLubrication" or nil,
                supported = true
            })
        end
    end

    local additionalLines = {}
    applyBreakdownInspectionFindings(self, additionalLines)
    self.findingsData = buildFindingsData(additionalLines)
end

local function getListData(self, list)
    if list == self.technicalFluidsList then
        return self.technicalFluidsData
    elseif list == self.filtersList then
        return self.filtersData
    elseif list == self.coolingAndAirList then
        return self.coolingAndAirData
    elseif list == self.lubricationList then
        return self.lubricationData
    elseif list == self.findingsList then
        return self.findingsData
    end
    return nil
end

function ADS_InspectionDialog:getNumberOfItemsInSection(list, section)
    local data = getListData(self, list)
    return data ~= nil and #data or 0
end

-- SmoothList centers its cells using the template width, so each mode uses
-- a template matching the list's width and the cell's own text columns.
function ADS_InspectionDialog:getCellTypeForItemInSection(list)
    if list == self.technicalFluidsList then
        return "technicalFluidsRowTemplate"
    elseif list == self.filtersList then
        return "filtersRowTemplate"
    elseif list == self.coolingAndAirList then
        return "coolingAndAirRowTemplate"
    elseif list == self.lubricationList then
        return self.isImplement and "implementLubricationRowTemplate" or "lubricationRowTemplate"
    end
    return self.isImplement and "implementFindingsRowTemplate" or "findingsRowTemplate"
end

function ADS_InspectionDialog:populateCellForItemInSection(list, section, index, cell)
    local data = getListData(self, list)
    local row = data ~= nil and data[index] or nil
    if row == nil then
        return
    end

    if list == self.findingsList then
        -- Recycled finding cells keep the actual result, independent of translated text.
        cell.adsFluidTooltipRow = row
        cell.adsFluidTooltipType = "findings"
        local iconElement = cell:getAttribute("findingIcon")
        if iconElement ~= nil then
            iconElement:setImageFilename(modDirectory .. WORKSHOP_ICON_DIRECTORY .. row.icon)
            iconElement:setImageColor(nil, unpack(row.iconColor))
        end

        local textElement = cell:getAttribute("findingText")
        if textElement ~= nil then
            textElement:setText(row.text)
            textElement:setTextColor(unpack(row.textColor))
        end
        return
    end

    local iconElement = cell:getAttribute("inspectionIcon")
    local iconFilename = ROW_ICONS[row.iconKey]
    if iconElement ~= nil and iconFilename ~= nil then
        iconElement:setImageFilename(modDirectory .. ROW_ICON_DIRECTORY .. iconFilename)
    end

    local titleElement = cell:getAttribute("inspectionTitle")
    if titleElement ~= nil then
        titleElement:setText(row.title or "")
        titleElement:setTextColor(unpack(row.supported == false and MUTED_TEXT_COLOR or TEXT_COLOR))
    end
    local nameBadges = {
        {
            element = cell:getAttribute("sizeBadge"),
            textElement = cell:getAttribute("sizeBadgeText"),
            badge = row.supported ~= false and row.installed ~= false
                and row.sizeBadge or nil,
            maxWidth = row.tooltipConsumableKey == "loaderLubrication"
                and INSPECTION_BADGE_LAYOUT.MODEL_BADGE_MAX_WIDTH or nil
        },
        {
            element = cell:getAttribute("tierBadge"),
            textElement = cell:getAttribute("tierBadgeText"),
            badge = row.supported ~= false and row.installed ~= false
                and row.tierBadge or nil
        }
    }
    local badgeLayout = self.isImplement and IMPLEMENT_INSPECTION_BADGE_LAYOUT or INSPECTION_BADGE_LAYOUT
    if titleElement ~= nil then
        local nameWidth = getNormalizedScreenValues(badgeLayout.MAX_RIGHT - INSPECTION_NAME_X, 0)
        titleElement:setSize(nameWidth, nil)
    end
    ADS_Utils.applyNameBadges(titleElement, nameBadges, badgeLayout)
    if titleElement ~= nil then
        -- Every name and its badges stay before the shared condition column.
        local gap = getNormalizedScreenValues(badgeLayout.GAP, 0)
        for _, chip in ipairs(nameBadges) do
            if chip.badge ~= nil and chip.element ~= nil and chip.element:getIsVisible() then
                local nameWidth = math.max(chip.element.position[1] - titleElement.position[1] - gap, 0)
                titleElement:setSize(math.min(titleElement.size[1], nameWidth), nil)
            end
        end
    end

    local conditionElement = cell:getAttribute("inspectionCondition")
    if conditionElement ~= nil then
        conditionElement:setVisible(row.showCondition ~= false)
        conditionElement:setText(row.supported == false
            and g_i18n:getText("ads_inspection_not_applicable")
            or row.conditionStatusKey ~= nil and g_i18n:getText(row.conditionStatusKey)
            or row.condition or "-")
        conditionElement:setTextColor(unpack(row.supported == false
            and MUTED_TEXT_COLOR
            or getStatusColor(row.conditionStatusKey, row.conditionLevel)))
    end

    if list == self.technicalFluidsList or list == self.filtersList
        or list == self.coolingAndAirList or list == self.lubricationList then
        -- Recycled cells must always resolve the currently bound consumable and applicability.
        cell.adsFluidTooltipRow = row
        cell.adsFluidTooltipType = ADS_ConsumableTooltip.getType(self.vehicle,
            row.tooltipConsumableKey or row.consumableKey or row.target)
    end

    local replacementElement = cell:getAttribute("inspectionReplacementText")
    if replacementElement == nil then
        local replacementContainer = cell:getAttribute("inspectionReplacement")
        replacementElement = replacementContainer ~= nil and replacementContainer.setText ~= nil
            and replacementContainer
            or replacementContainer ~= nil and replacementContainer.getAttribute ~= nil
                and replacementContainer:getAttribute("inspectionReplacementText")
            or nil
    end
    if replacementElement ~= nil then
        replacementElement:setVisible(row.showReplacement ~= false)
        replacementElement:setText(row.supported == false and "-" or row.replacement or "-")
        replacementElement:setTextColor(unpack(row.supported == false and MUTED_TEXT_COLOR or TEXT_COLOR))
    end

    local capacityElement = cell:getAttribute("inspectionCapacityText")
    if capacityElement == nil then
        local capacityContainer = cell:getAttribute("inspectionCapacity")
        capacityElement = capacityContainer ~= nil and capacityContainer:getAttribute("inspectionCapacityText") or nil
    end
    if capacityElement ~= nil then
        capacityElement:setText(row.supported == false and "-" or row.capacity or "-")
        capacityElement:setTextColor(unpack(row.supported == false and MUTED_TEXT_COLOR or TEXT_COLOR))
    end

    local showActions = ADS_Config.isSimplifiedServiceEnabled()
    local drainButton = cell:getAttribute("inspectionDrainAction")
    local removeButton = cell:getAttribute("inspectionRemoveAction")
    if drainButton ~= nil or removeButton ~= nil then
        layoutServiceColumns(cell, drainButton, showActions)
    end
    if drainButton ~= nil then
        drainButton:setVisible(showActions and row.supported ~= false)
        drainButton.adsConsumableKey = row.consumableKey
        drainButton.adsConsumableTitle = row.title
    end

    if removeButton ~= nil then
        removeButton:setVisible(showActions and row.supported ~= false and row.installed ~= false)
        removeButton.adsConsumableKey = row.consumableKey
        removeButton.adsConsumableTitle = row.title
    end

    local hoursButton = cell:getAttribute("inspectionHoursAction")
    if hoursButton ~= nil then
        hoursButton:setVisible(row.supported ~= false and row.installed ~= false)
        hoursButton.adsConsumableKey = row.consumableKey
        hoursButton.adsConsumableTitle = row.title

        local hoursIcon = cell:getAttribute("inspectionHoursActionIcon")
        if hoursIcon ~= nil and hoursIcon.setImageFilename ~= nil then
            hoursIcon:setImageFilename(modDirectory .. REPLACEMENT_HOURS_ICON)
        end
    end

    configureBar(cell, row)
end

function ADS_InspectionDialog:onOpen()
    ADS_VehicleSummaryTooltip.hide(self, true)
    self:hideFluidConditionTooltip()
    ADS_InspectionDialog:superClass().onOpen(self)
    self.isDialogOpen = true
end

function ADS_InspectionDialog:onClose()
    ADS_VehicleSummaryTooltip.hide(self, true)
    self:hideFluidConditionTooltip()
    self.isDialogOpen = false
    self.vehicle = nil
    self.lubricationData = {}
    ADS_InspectionDialog:superClass().onClose(self)
end

-- ----------------------------------------------------------
--                    INSPECTION TOOLTIPS
-- ----------------------------------------------------------

function ADS_InspectionDialog:hideFluidConditionTooltip()
    ADS_ConsumableTooltip.hide(self)
end

function ADS_InspectionDialog:updateFluidConditionTooltip(dt)
    self.inspectionTooltipLists = self.inspectionTooltipLists or {
        self.technicalFluidsList, self.filtersList, self.coolingAndAirList, self.lubricationList, self.findingsList
    }
    ADS_ConsumableTooltip.update(self, dt, self.inspectionTooltipLists, nil, getStatusColor)
end

function ADS_InspectionDialog:update(dt)
    ADS_InspectionDialog:superClass().update(self, dt)
    if self.isImplement and self.vehicle ~= nil
        and self.inspectionStateRevision ~= ADS_Workshop.getRevision() then
        -- The server can confirm the inspection date after the report is open.
        self:updateInspectionDate()
    end
    ADS_VehicleSummaryTooltip.update(self, dt)
    self:updateFluidConditionTooltip(dt)
end

function ADS_InspectionDialog:onClickBack()
    self:close()
end

function ADS_InspectionDialog:onClickServiceInterval()
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.showServiceRefusal(self.vehicle) then return end
    if self.vehicle ~= nil and self.vehicle.spec_AdvancedDamageSystem ~= nil then
        ADS_ServiceIntervalDialog.show(self.vehicle)
    end
end

function ADS_InspectionDialog:onClickDrain(button)
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.showServiceRefusal(self.vehicle) then return end
    if not ADS_Config.isSimplifiedServiceEnabled() then return end
    local consumableKey = button ~= nil and button.adsConsumableKey or nil
    if self.vehicle == nil or consumableKey == nil or ADS_DrainFluidDialog == nil then
        return
    end

    ADS_DrainFluidDialog.show(self.vehicle, consumableKey, button.adsConsumableTitle)
end

function ADS_InspectionDialog:onClickReplacementHours(button)
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.showServiceRefusal(self.vehicle) then return end
    local consumableKey = button ~= nil and button.adsConsumableKey or nil
    if self.vehicle == nil or consumableKey == nil or ADS_ReplacementHoursDialog == nil then
        return
    end

    ADS_ReplacementHoursDialog.show(self.vehicle, consumableKey, button.adsConsumableTitle)
end

--- The dismantled part goes straight into the player's hands. A refusal is
--- explained here; the dialog only closes once the removal can start.
function ADS_InspectionDialog:onClickRemove(button)
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.showServiceRefusal(self.vehicle) then return end
    if not ADS_Config.isSimplifiedServiceEnabled() then return end
    local consumableKey = button ~= nil and button.adsConsumableKey or nil
    local vehicle = self.vehicle
    if vehicle == nil or consumableKey == nil or ADS_ConsumablePack == nil then
        return
    end

    local feedback = ADS_ConsumablePack.getDismantleBlockFeedback(g_localPlayer, vehicle, consumableKey)
    if feedback ~= nil then
        InfoDialog.show(ADS_Canisters.getFeedbackText(feedback))
        return
    end

    if ADS_ConsumablePack.requestDismantleToHand(vehicle, consumableKey) then
        self:close()
    end
end

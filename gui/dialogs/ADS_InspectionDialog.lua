-- Pre-shift inspection keeps the shared vehicle header above a visible-condition
-- summary, up to three full-width findings before scrolling, one card per fluid and independent lists.
-- The summary uses the status plate of the workshop. Radiator and intake
-- readings share it with the findings counter, leaving the full right
-- column for grease.
-- Drain and removal icons are available in simplified service mode.
-- Click a replacement counter to edit the last recorded meter reading.
-- The grease panel stays in place even on vehicles with no lubrication points.
-- Compact implements share the expandable findings and overall assessment.
-- Detached headers add one or two fluid gauges when fitted. Their hydraulic
-- filter precedes lubrication points and fasteners in the shared service list.
-- Open reports refresh combine grease and header service rows from their current owners.
-- Service and log events can precede the vehicle stream. The attachment check
-- runs before any row refresh, including the periodic check for stream-only changes.
-- An attached front loader contributes its own grease reading to the tractor's report.
-- Grease updates refresh the loader row even when the report belongs to its tractor.
-- Separate work hydraulics add an HVLP card and a hydraulic filter where applicable.
-- Simplified service adds row actions for draining and removing parts.
-- Internal filters show replacement records only: their condition needs disassembly.
-- Consumable hours since replacement share the service counter's display-only IOT scale.
-- Consumable rows explain purpose, condition, tiers and replacement hours on hover;
-- fluid rows also explain the level. Their volume stands beside the gauge. Internal filter condition stays hidden.
-- Timed world checks and server observations use the same visual reading rules;
-- this dialog owns only their colors and the presentation of the MIN/MAX scale.
-- Radiator and exterior intake help covers clogging, manual cleaning and CleanFix.
-- Grease points explain suitability and mixtures, with type names colored in prose.
-- Powered harvesters list their applicable drive, processing and unloading points separately.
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
local IMPLEMENT_ROW_STEP = 42
local SEVEN_ROW_PANEL_HEIGHT = 298
local FINDINGS_VISIBLE_ROWS = 3
local INSPECTION_NAME_X = 55
local INSPECTION_NAME_PADDING = 8

-- Implements have neither tuning nor a service counter, so three key figures
-- of the shared header end inside the 1055 px content area.
local IMPLEMENT_WIDTHS = {
    dialogElement = 1085, windowSurface = 1063, vehicleInfoContainer = 1055, infoFrame = 1035, infoSurface = 1031,
    inspectionLowerLayout = 1055,
    inspectionFluidsPanel = 1035, technicalFluidsSectionElement = 1035, technicalFluidsList = 1035,
    inspectionRightPanel = 1035, rightPanelBorder = 1035, rightPanelSurface = 1031,
    lubricationSectionElement = 1035, lubricationList = 1011, lubricationEmpty = 1011,
    inspectionSummary = 1035, inspectionSummaryPlate = 1035,
    visualFindingsSectionElement = 1035, findingsRowElement = 1011, findingsList = 1011
}

local FLUID_BADGE_LAYOUT = {
    NAME_X = 53, MAX_RIGHT = 315, HEIGHT = 12, PADDING = 4, GAP = 6, MIN_WIDTH = 18
}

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

local INSPECTION_ICONS = "images/icons/inspection/"
local GREASE_BADGE_LAYOUT = {
    NAME_X = INSPECTION_NAME_X + INSPECTION_NAME_PADDING,
    MAX_RIGHT = 365, HEIGHT = 12, PADDING = 4, GAP = 6, MIN_WIDTH = 18
}

local WORKSHOP_ICON_DIRECTORY = "images/icons/workshop/"
local FINDING_ICON_OK = "workshop_status_no_visible_defects.dds"
local FINDING_ICON_ATTENTION = "workshop_status_attention.dds"

local ROW_ICON_DIRECTORY = "images/icons/service/"
local ROW_ICONS = {
    engineOil = "consumables/motorOil.dds",
    hydraulicFluid = "consumables/transmissionHydraulicOil.dds",
    coolant = "consumables/coolant.dds",
    airFilter = "consumables/airFilter.dds",
    fuelFilter = "consumables/fuelFilter.dds",
    oilFilter = "consumables/oilFilter.dds",
    transmissionHydraulicOilFilter = "consumables/transmissionHydraulicOilFilter.dds",
    transmissionHydraulicOil = "consumables/transmissionHydraulicOil.dds",
    hydraulicOil = "consumables/hydraulicOil.dds",
    gearOil = "consumables/gearOil.dds",
    hydraulicOilFilter = "consumables/hydraulicOilFilter.dds",
    battery = "consumables/battery.dds",
    radiator = "summaryRadiator.dds",
    airIntake = "summaryIntake.dds",
    workUnitLubrication = "consumables/workUnitLubrication.dds",
    harvestDriveLubrication = "consumables/harvestDriveLubrication.dds",
    harvestProcessingLubrication = "consumables/harvestProcessingLubrication.dds",
    harvestUnloadingLubrication = "consumables/harvestUnloadingLubrication.dds",
    chassisLubrication = "consumables/chassisLubrication.dds",
    loaderLubrication = "consumables/loaderLubrication.dds",
    hitchLubrication = "consumables/hitchLubrication.dds",
    ptoLubrication = "consumables/ptoLubrication.dds",
    implementJointLubrication = "consumables/implementJointLubrication.dds",
    implementBearingLubrication = "consumables/implementBearingLubrication.dds",
    implementChainLubrication = "consumables/oilChain.dds",
    implementFasteners = "consumables/implementFasteners.dds"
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
    {consumableKey = "workUnitLubrication", titleKey = "ads_inspection_lubrication_work_unit"},
    {consumableKey = "implementJointLubrication", titleKey = "ads_lubrication_point_implement_joints"},
    {consumableKey = "implementChainLubrication", titleKey = "ads_lubrication_point_seed_chain"},
    {consumableKey = "harvestDriveLubrication", titleKey = "ads_lubrication_point_harvest_drive", harvestLubrication = true},
    {consumableKey = "harvestProcessingLubrication", titleKey = "ads_lubrication_point_harvest_processing", harvestLubrication = true},
    {consumableKey = "harvestUnloadingLubrication", titleKey = "ads_lubrication_point_harvest_unloading", harvestLubrication = true},
    {consumableKey = "chassisLubrication", titleKey = "ads_inspection_lubrication_chassis"},
    {consumableKey = "loaderLubrication", titleKey = "ads_inspection_lubrication_loader"},
    {consumableKey = "hitchLubrication", titleKey = "ads_inspection_lubrication_hitch"},
    {consumableKey = "ptoLubrication", titleKey = "ads_inspection_lubrication_pto"},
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
        return ADS_InspectionDialog.getDipstickBarColor(value, row.consumableKey)
    end

    return getBarColor(value, row.higherIsBetter ~= false, true)
end

-- Shared with the manual inspection and refill HUDs.
ADS_InspectionDialog.DIPSTICK_MIN_POSITION = DIPSTICK_MIN_POSITION
ADS_InspectionDialog.DIPSTICK_MAX_POSITION = DIPSTICK_MAX_POSITION

-- Equal levels always occupy the same width. Only the MIN mark varies by fluid.
function ADS_InspectionDialog.getDipstickBarPosition(value)
    value = math.max(tonumber(value) or 0, 0)
    local minLevel = ADS_Config.CONSUMABLES.DIPSTICK_MIN_LEVEL
    -- The bar ends at the overfill ceiling, so an overfilled system shows above MAX.
    local displayMaxLevel = math.max(tonumber(ADS_Config.CONSUMABLES.FLUID_OVERFILL_MAX_LEVEL)
        or DIPSTICK_DISPLAY_MAX_LEVEL, ADS_ServicePoints.DIPSTICK_MAX_LEVEL + 0.01)

    if value <= minLevel then
        return DIPSTICK_MIN_POSITION * value / minLevel
    elseif value <= ADS_ServicePoints.DIPSTICK_MAX_LEVEL then
        return DIPSTICK_MIN_POSITION
            + (DIPSTICK_MAX_POSITION - DIPSTICK_MIN_POSITION)
                * (value - minLevel)
                / (ADS_ServicePoints.DIPSTICK_MAX_LEVEL - minLevel)
    end

    return DIPSTICK_MAX_POSITION
        + (1 - DIPSTICK_MAX_POSITION)
            * math.min(
                (value - ADS_ServicePoints.DIPSTICK_MAX_LEVEL)
                    / (displayMaxLevel - ADS_ServicePoints.DIPSTICK_MAX_LEVEL),
                1
            )
end

function ADS_InspectionDialog.getDipstickMinPosition(consumableKey)
    local minLevel = ADS_Config.getDipstickLevelThresholds(consumableKey)
    return ADS_InspectionDialog.getDipstickBarPosition(minLevel)
end

function ADS_InspectionDialog.getDipstickBarColor(value, consumableKey)
    value = tonumber(value) or 0
    local minLevel, nearMinLevel = ADS_Config.getDipstickLevelThresholds(consumableKey)
    if value < minLevel or value > ADS_ServicePoints.DIPSTICK_MAX_LEVEL then
        return BAR_COLOR_CRITICAL
    elseif value < nearMinLevel then
        return BAR_COLOR_WARN
    end
    return BAR_COLOR_OK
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
    return string.format("%s / %s", ADS_Units.number(capacity * level, "l", 1),
        ADS_Units.format(capacity, "l", g_i18n:getText("ads_ws_liters_unit"), 1))
end

local function getConsumableTierBadge(consumables, consumableKey)
    if consumables == nil or consumableKey == nil or consumableKey == "implementChainLubrication" then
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
local FLUID_DETAIL_KEYS = {motorOil = true, transmissionHydraulicOil = true, coolant = true, hydraulicOil = true, gearOil = true}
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
    if isPart or FLUID_DETAIL_KEYS[key] or key == "implementFasteners" then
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
    local barPosition = row.barMode == "dipstick"
        and ADS_InspectionDialog.getDipstickBarPosition(value) or clamp01(value, 0)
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

local function layoutFilterColumns(cell, showActions, compact)
    local replacementX = (compact and 915 or 570) - (showActions and 42 or 0)
    local conditionX = compact and 495 or 275
    cell:getAttribute("inspectionCondition"):setSize(getNormalizedScreenValues(replacementX - conditionX - 10, 0), nil)
    setColumnPosition(cell:getAttribute("inspectionHoursAction"), replacementX)
end

function ADS_InspectionDialog.register()
    local dialog = ADS_InspectionDialog.new()
    g_gui:loadGui(modDirectory .. "gui/dialogs/ADS_InspectionDialog.xml", "ADS_InspectionDialog", dialog)
    ADS_VehicleSummaryTooltip.loadIcons(dialog)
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
    if ADS_Headers ~= nil then vehicle = ADS_Headers.getCombine(vehicle) or vehicle end
    if ADS_InspectionDialog.INSTANCE == nil then
        ADS_InspectionDialog.register()
    end
    local implement = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem == nil
        and ADS_ImplementState ~= nil and ADS_ImplementState.isStandaloneServiceImplement(vehicle)
    if not implement and (vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil) then return end

    local dialog = ADS_InspectionDialog.INSTANCE
    dialog.vehicle = vehicle
    dialog.findingsCollapsed = false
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

function ADS_InspectionDialog.onServiceDataChanged(vehicle, entry)
    local dialog = ADS_InspectionDialog.INSTANCE
    if dialog == nil or not dialog.isDialogOpen or vehicle == nil then return end
    if vehicle == dialog.headerOwner then
        -- Component work can change the findings in a standalone inspection.
        local spec = vehicle.spec_AdvancedDamageSystemImplement
        if entry and vehicle == dialog.vehicle and spec and spec.consumables
            and spec.consumables[entry.targetId] == nil then
            dialog:updateScreen()
            return
        end
        -- Coalesce the action and its receipt. Never keep a reference to the sender.
        dialog.headerRefreshPending = true
    elseif vehicle == dialog.vehicle then
        dialog:updateScreen()
    end
end

-- Used both when building a header card and when updating its visible fields.
-- An installed internal filter still reveals no clogging or diagnostic reading.
local function updateHeaderConsumable(row, header, consumables)
    local key = row.consumableKey
    local state = consumables[key] or {}
    local filter = key == "hydraulicOilFilter"
    local installed = state.installed ~= false
    local level = not filter and (tonumber(state.level) or 1) or nil
    local status = filter and ADS_Consumables.getVisualConditionKey(key, state)
        or ADS_ServicePoints.getVisualFluidReading(header, key)
    local tier = ADS_Consumables.getStateTier(state)
    if row.conditionStatusKey == status and row.value == level and row.installed == installed
        and row.headerTier == tier and row.replacementHours == state.lastReplacementOperatingHours then
        return false
    end
    if not filter and row.value ~= level then row.capacity = getFluidVolumeText(header, key) end
    row.value, row.conditionStatusKey, row.installed = level, status, installed
    row.headerTier, row.tierBadge = tier, ADS_Utils.getTierBadge("consumable", tier, key)
    row.replacementHours = state.lastReplacementOperatingHours
    row.replacement = ADS_Utils.formatConsumableReplacementHours(header, state)
    return true
end

local function refreshServiceRow(self, row, headerConsumables)
    local key = row.consumableKey
    local consumables
    if row.harvestLubrication or row.mowerService then
        local spec = self.vehicle.spec_AdvancedDamageSystem or self.vehicle.spec_AdvancedDamageSystemImplement
        consumables = spec.consumables
    elseif headerConsumables and (row.owner or self.vehicle) == self.headerOwner then
        consumables = headerConsumables
    end
    local state = consumables and consumables[key]
    if state == nil then return false end
    if key == "implementFasteners" then
        local status = ADS_ServicePoints.getFastenersCondition(state.level)
        local hoursChanged = (self.isImplement or row.mowerService) and row.replacementHours ~= state.lastReplacementOperatingHours
        if status == row.conditionStatusKey and not hoursChanged then return false end
        row.conditionStatusKey = status
        if hoursChanged then
            row.replacementHours = state.lastReplacementOperatingHours
            row.replacement = ADS_Utils.formatConsumableReplacementHours(row.owner or self.vehicle, state)
        end
    elseif row.harvestLubrication or ADS_Consumables.LUBRICATION_KEYS[key] then
        local status = ADS_ServicePoints.getLubricationCondition(state.level)
        if status == row.conditionStatusKey and state.tier == row.greaseTier then return false end
        row.conditionStatusKey, row.greaseTier = status, state.tier
        row.tierBadge = getConsumableTierBadge(consumables, key)
    else
        return updateHeaderConsumable(row, row.owner or self.vehicle, consumables)
    end
    return true
end

local function refreshServiceList(self, rows, list, headerConsumables)
    local changed = false
    for _, row in ipairs(rows) do
        if refreshServiceRow(self, row, headerConsumables) then
            if self.hoveredFluidConditionRow == row then self:hideFluidConditionTooltip() end
            changed = true
        end
    end
    -- Repopulate visible cells once, preserving the scroll offset and templates.
    if changed then list:updateView(false, true) end
    return changed
end

local function refreshHarvestRows(self)
    local spec = self.headerOwner and self.headerOwner.spec_AdvancedDamageSystemImplement
    local headerConsumables = spec and spec.consumables
    local changed = refreshServiceList(self, self.lubricationData, self.lubricationList, headerConsumables)
    changed = refreshServiceList(self, self.technicalFluidsData, self.technicalFluidsList, headerConsumables) or changed
    if headerConsumables then
        changed = refreshServiceList(self, self.filtersData, self.filtersList, headerConsumables) or changed
    end
    if changed then self:updateInspectionSummary(true) end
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
    local inspection = {}
    if self.isImplement then
        inspection.condition = ADS_Components.getConditionLevel(vehicle)
        self.inspectionStateRevision = ADS_Workshop.getRevision()
        inspection.date = ADS_Maintenance.getLastInspectionDate(vehicle)
    else
        inspection.condition, inspection.isComplete, inspection.isStale = vehicle:getLastInspectedCondition()
        inspection.date = vehicle:getLastInspectionDate()
    end
    ADS_VehicleSummaryTooltip.updateHeader(self, inspection)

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

-- The server can confirm an implement inspection while its report is open.
function ADS_InspectionDialog:updateInspectionDate()
    self.inspectionStateRevision = ADS_Workshop.getRevision()
    ADS_VehicleSummaryTooltip.updateInspectionNote(self, ADS_Maintenance.getLastInspectionDate(self.vehicle), false)
end

function ADS_InspectionDialog:updateModeLayout()
    local compact = self.isImplement
    if self.layoutIsImplement == compact then return false end
    self.layoutIsImplement = compact

    local widths = self.fullLayoutWidths or {}
    self.fullLayoutWidths = widths
    for name, pixels in pairs(IMPLEMENT_WIDTHS) do
        local element = self[name]
        widths[name] = widths[name] or element.size[1]
        local width = widths[name]
        if compact then width = getNormalizedScreenValues(pixels, 0) end
        element:setSize(width, nil)
    end

    -- The narrow header has room for three figures: implements have no service interval.
    if compact then self.vehicleSummarySpecs:setVisible(false) end
    self.summaryServiceRow:setVisible(not compact)
    setColumnPosition(self.summaryHoursRow, compact and 746 or 896)
    setColumnPosition(self.summaryValueRow, compact and 896 or 1046)

    for _, element in ipairs({self.inspectionLeftPanel, self.coolingAndAirSectionElement}) do
        element:setVisible(not compact)
    end
    return true
end

local function position(element, x, y)
    element:setPosition(getNormalizedScreenValues(x, y))
end

local function setHeight(element, pixels)
    local _, height = getNormalizedScreenValues(0, pixels)
    element:setSize(nil, height)
end

function ADS_InspectionDialog:updateFluidCardLayout()
    local list = self.technicalFluidsList
    local count = math.max(1, math.min(6, #self.technicalFluidsData))
    local pixel = getNormalizedScreenValues(1, 0)
    local width = (list.size[1] - (count - 1) * list.listItemSpacing) / count
    self.fluidCardWidth = width / pixel
    -- SmoothList calculates horizontal offsets from the template before
    -- binding cells. Previously cached cards also need resizing on rebind.
    list.cellDatabase.technicalFluidsRowTemplate:setSize(width, nil)
end

local function layoutFluidCard(cell, width, consumableKey)
    -- The replacement counter and the volume share one column on the right;
    -- six gauges side by side leave room only for the narrow one.
    local counterWidth = width < 260 and 84 or 100
    local counterX = width - 15 - counterWidth
    local barWidth = counterX - 15 - 12
    local function resize(name, pixels)
        cell:getAttribute(name):setSize(getNormalizedScreenValues(pixels, 0), nil)
    end
    cell:setSize(getNormalizedScreenValues(width, 120))
    resize("fluidBorder", width)
    resize("fluidSurface", width - 4)
    resize("inspectionCondition", counterX - 14 - 8)
    for name, inset in pairs({inspectionHoursAction = 0, inspectionVolumeSurface = 0, inspectionVolume = 4}) do
        resize(name, counterWidth - inset * 2)
        setColumnPosition(cell:getAttribute(name), counterX + inset)
    end
    setColumnPosition(cell:getAttribute("inspectionDrainAction"), width - 45)
    resize("inspectionLevelContainer", barWidth)
    resize("inspectionLevelTrack", barWidth)
    local minX = barWidth * ADS_InspectionDialog.getDipstickMinPosition(consumableKey)
    setColumnPosition(cell:getAttribute("inspectionMinMarker"), minX - 1)
    setColumnPosition(cell:getAttribute("inspectionMaxMarker"), barWidth * DIPSTICK_MAX_POSITION - 1)
    setColumnPosition(cell:getAttribute("inspectionMinLabel"), minX - 12)
    setColumnPosition(cell:getAttribute("inspectionMaxLabel"), barWidth * DIPSTICK_MAX_POSITION - 12)
end

local function getFindingCount(self)
    local first = self.findingsData and self.findingsData[1]
    return first ~= nil and first.hasSuspiciousSymptoms and #self.findingsData or 0
end

-- Each full-width finding adds 29 px plus a 5 px gap. Leave 8 px above
-- the first item, and share the extra height with the two service lists.
local function getFindingsInset(self)
    if self.findingsCollapsed then return 0 end
    local rows = math.min(getFindingCount(self), FINDINGS_VISIBLE_ROWS)
    return rows > 0 and rows * 34 + 3 or 0
end

local function getServiceHeight(self)
    -- Keep room for seven 37 px rows and six 3 px gaps at maximum expansion.
    if self.layoutIsImplement then
        if #self.technicalFluidsData > 0 then
            -- Fit the service rows below the gauges within the full report height.
            local rows = math.min(7, math.max(1, #self.lubricationData))
            return math.min(SEVEN_ROW_PANEL_HEIGHT, 20 + rows * IMPLEMENT_ROW_STEP - 5)
        end
        -- Preserve the original 596 px base window. The first finding fits
        -- inside it, subsequent findings and service points extend the report.
        local extra = math.max(math.min(#self.lubricationData, 7) - 2, 0) * IMPLEMENT_ROW_STEP
        return 214 + extra - math.min(getFindingsInset(self), 37)
    end
    return 334 - math.min(getFindingsInset(self), 36)
end

-- Both lower lists share the same top and bottom padding.
local function layoutServicePanel(height, panel, border, surface, section, list, compact)
    setHeight(panel, height)
    setHeight(border, height)
    setHeight(surface, height - 4)
    setHeight(section, height)
    -- Keep seven 37 px rows visible in both columns when findings are expanded.
    local tight = height == SEVEN_ROW_PANEL_HEIGHT or (not compact and height < 334)
    local _, gap = getNormalizedScreenValues(0, tight and 3 or 5)
    list.listItemSpacing = gap
    setHeight(list, height - 20)
end

function ADS_InspectionDialog:updateLubricationLayout()
    local count = #self.lubricationData
    local height = getServiceHeight(self)
    self.lubricationList:setVisible(count > 0)
    self.lubricationEmpty:setVisible(count == 0)
    layoutServicePanel(height, self.inspectionRightPanel, self.rightPanelBorder, self.rightPanelSurface,
        self.lubricationSectionElement, self.lubricationList, self.layoutIsImplement)
    setHeight(self.lubricationEmpty, height - 20)
    position(self.lubricationList, 12, 10)
    position(self.inspectionRightPanel, self.layoutIsImplement and 10 or 710, 0)
end

function ADS_InspectionDialog:updateFindingsLayout()
    local compact = self.layoutIsImplement
    local inset = getFindingsInset(self)
    local height = getServiceHeight(self)
    local findingsY = height + 8
    if not compact then
        layoutServicePanel(height, self.inspectionLeftPanel, self.filtersPanelBorder, self.filtersPanelSurface,
            self.filtersSectionElement, self.filtersList, false)
    end
    local hasFluids = not compact or #self.technicalFluidsData > 0
    self.inspectionFluidsPanel:setVisible(hasFluids)
    if hasFluids then
        position(self.inspectionFluidsPanel, 10, findingsY)
        findingsY = findingsY + 120 + 8
    end

    local listHeight = math.max(29, inset - 8)
    self.visualFindingsSectionElement:setVisible(inset > 0)
    self.findingsSliderBox:setVisible(inset > 0 and getFindingCount(self) > FINDINGS_VISIBLE_ROWS)
    position(self.visualFindingsSectionElement, 10, findingsY)
    position(self.findingsRowElement, 12, 0)
    position(self.findingsSliderBox, compact and 991 or 1346, 0)
    setHeight(self.findingsSliderBox, listHeight)
    setHeight(self.visualFindingsSectionElement, listHeight)
    setHeight(self.findingsRowElement, listHeight)
    setHeight(self.findingsList, listHeight)
    position(self.inspectionSummary, 10, findingsY + inset)
    local _, lower = getNormalizedScreenValues(0, findingsY + inset + 58)
    local _, header = getNormalizedScreenValues(0, 267)
    self.inspectionLowerLayout:setSize(nil, lower)
    self.dialogElement:setSize(nil, header + lower)
    -- The vanilla frame and the action bar stay visible around the plate.
    local _, frame = getNormalizedScreenValues(0, 82)
    self.windowSurface:setSize(nil, header + lower - frame)
end

function ADS_InspectionDialog:onClickFindings()
    if getFindingCount(self) == 0 then return end
    self.findingsCollapsed = not self.findingsCollapsed
    self:hideFluidConditionTooltip()
    self:updateLubricationLayout()
    self:updateFindingsLayout()
    self.lubricationList:reloadData()
    self.findingsList:reloadData()
    if not self.layoutIsImplement then self.filtersList:reloadData() end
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
                greaseTier = consumables[key] and consumables[key].tier,
                tierBadge = getConsumableTierBadge(consumables, key),
                title = g_i18n:getText(ADS_Consumables.getConsumableNameKey(vehicle, key, "ads_lubrication_point_" .. name)),
                conditionStatusKey = ADS_ServicePoints.getLubricationCondition(ADS_Consumables.getLubricationLevel(vehicle, keys)),
                supported = true
            }
        end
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
            replacementHours = fastenersState.lastReplacementOperatingHours,
            replacement = ADS_Utils.formatConsumableReplacementHours(vehicle, fastenersState),
            supported = true
        }
    end
    local lines = {}
    for _, finding in ipairs(ADS_ServicePoints.getVisualFindings(vehicle)) do
        appendAdditionalLine(lines, finding.textKey, finding.componentNameKey)
    end
    self.findingsData = buildFindingsData(lines, true)
end

-- Add only the service points fitted to this header before selecting the report width.
function ADS_InspectionDialog:appendHeaderRows(header)
    local combined = header ~= self.vehicle
    local badge = combined and ADS_Utils.getVehicleNameBadge(header, true) or nil
    local consumables = header.spec_AdvancedDamageSystemImplement.consumables or {}
    for _, key in ipairs(ADS_ServicePoints.HEADER_FLUID_KEYS) do
        if ADS_Consumables.isConsumableApplicable(header, key) then
            local titleKey = key == "gearOil" and "ads_ws_consumable_gear_oil" or "ads_inspection_hydraulic_oil"
            local row = {
                owner = header, target = key, consumableKey = key,
                iconKey = ADS_Consumables.getFluidMaterialKey(header, key),
                sizeBadge = badge,
                title = g_i18n:getText(ADS_Consumables.getConsumableNameKey(header, key, titleKey)),
                supported = true, higherIsBetter = true, barMode = "dipstick", showBar = true
            }
            updateHeaderConsumable(row, header, consumables)
            self.technicalFluidsData[#self.technicalFluidsData + 1] = row
        end
    end
    local filter = "hydraulicOilFilter"
    if ADS_Consumables.isConsumableApplicable(header, filter) then
        local filterRow = {
            owner = header, target = filter, consumableKey = filter, iconKey = filter,
            sizeBadge = badge or ADS_Utils.getConsumableSizeBadge(header, filter),
            title = g_i18n:getText("ads_ws_consumable_hydraulic_filter"),
            supported = true
        }
        updateHeaderConsumable(filterRow, header, consumables)
        if combined then
            self.filtersData[#self.filtersData + 1] = filterRow
        else
            table.insert(self.lubricationData, 1, filterRow)
        end
    end
    if combined then
        for _, key in ipairs(ADS_ServicePoints.LUBRICATION_POINT_KEYS) do
            if ADS_ServicePoints.getLubricationPointOffset(header, key) ~= nil then
                local defaultTitle = "ads_lubrication_point_" .. ADS_Consumables.getLubricationPointsName({key}, header)
                local titleKey = ADS_Consumables.getConsumableNameKey(header, key, defaultTitle)
                self.lubricationData[#self.lubricationData + 1] = {
                    owner = header, consumableKey = key, iconKey = key, sizeBadge = badge,
                    greaseTier = consumables[key] and consumables[key].tier,
                    tierBadge = getConsumableTierBadge(consumables, key), title = g_i18n:getText(titleKey),
                    conditionStatusKey = ADS_ServicePoints.getLubricationCondition((consumables[key] or {}).level),
                    supported = true
                }
            end
        end
        self.lubricationData[#self.lubricationData + 1] = {
            owner = header, consumableKey = "implementFasteners", iconKey = "implementFasteners",
            sizeBadge = badge, title = g_i18n:getText("ads_fasteners_point_implement"),
            conditionStatusKey = ADS_ServicePoints.getFastenersCondition((consumables.implementFasteners or {}).level),
            supported = true
        }
        local lines = {}
        for _, finding in ipairs(ADS_ServicePoints.getVisualFindings(header)) do
            appendAdditionalLine(lines, finding.textKey, finding.componentNameKey)
        end
        -- An attachment's empty placeholder must not count as a finding.
        if #lines == 0 then return end
        for _, finding in ipairs(buildFindingsData(lines)) do
            if #self.findingsData == 1 and not self.findingsData[1].hasSuspiciousSymptoms then
                self.findingsData = {}
            end
            if badge ~= nil then finding.text = badge.text .. " · " .. finding.text end
            self.findingsData[#self.findingsData + 1] = finding
        end
    end
end

function ADS_InspectionDialog:updateScreen()
    if self.vehicle == nil then
        return
    end

    self.headerRefreshPending = false
    self.headerOwner = self.isImplement and ADS_Headers ~= nil and ADS_Headers.getProfile(self.vehicle) ~= nil
        and self.vehicle or (ADS_Maintenance.getWorkshopHeader ~= nil and ADS_Maintenance.getWorkshopHeader(self.vehicle))
    self.showServiceActions = ADS_Config.isSimplifiedServiceEnabled()
    if self.inspectionActions ~= nil then
        self.inspectionActions:setVisible(true)
    end
    if self.inspectionBackButton ~= nil then
        self.inspectionBackButton:setVisible(true)
    end
    self.inspectionActions:invalidateLayout()

    if self.isImplement then
        self:updateImplementRows()
    else
        self:updateMotorizedRows()
    end

    if self.headerOwner ~= nil then self:appendHeaderRows(self.headerOwner) end
    if ADS_Mowers ~= nil and ADS_Mowers.getProfile(self.vehicle) ~= nil then self:appendMowerServiceRows() end

    local modeChanged = self:updateModeLayout()
    self:updateVehicleSummary()
    self:updateLubricationLayout()
    self:updateFindingsLayout()
    self.coolingAndAirSectionElement:setVisible(#self.coolingAndAirData > 0)
    self:updateInspectionSummary()
    if #self.technicalFluidsData > 0 then self:updateFluidCardLayout() end
    for _, list in ipairs({self.technicalFluidsList, self.filtersList, self.coolingAndAirList,
            self.lubricationList, self.findingsList}) do
        list:setDataSource(self)
        list:setDelegate(self)
        local switchesTemplate = list == self.lubricationList or list == self.findingsList
        list:reloadData(modeChanged and switchesTemplate)
    end
end

function ADS_InspectionDialog:appendMowerServiceRows()
    local vehicle = self.vehicle
    local spec = vehicle.spec_AdvancedDamageSystem or vehicle.spec_AdvancedDamageSystemImplement
    local consumables = spec.consumables
    for _, row in ipairs(self.lubricationData) do
        if row.greaseOwner == nil and (row.owner == nil or row.owner == vehicle) and (row.consumableKey == "implementFasteners"
            or ADS_Consumables.LUBRICATION_KEYS[row.consumableKey]) then row.mowerService = true end
    end
    for _, key in ipairs(ADS_ServicePoints.HEADER_FLUID_KEYS) do
        if (key == "gearOil" or self.isImplement) and ADS_Consumables.isConsumableApplicable(vehicle, key) then
            local title = key == "gearOil" and "ads_ws_consumable_gear_oil" or "ads_inspection_hydraulic_oil"
            local row = {mowerService = true, owner = vehicle, target = key, consumableKey = key,
                iconKey = key, title = g_i18n:getText(title), supported = true,
                higherIsBetter = true, barMode = "dipstick", showBar = true}
            updateHeaderConsumable(row, vehicle, consumables)
            self.technicalFluidsData[#self.technicalFluidsData + 1] = row
        end
    end
    local filter = "hydraulicOilFilter"
    if self.isImplement and ADS_Consumables.isConsumableApplicable(vehicle, filter) then
        local row = {mowerService = true, owner = vehicle, target = filter, consumableKey = filter,
            iconKey = filter, sizeBadge = ADS_Utils.getConsumableSizeBadge(vehicle, filter),
            title = g_i18n:getText("ads_ws_consumable_hydraulic_filter"), supported = true}
        updateHeaderConsumable(row, vehicle, consumables)
        table.insert(self.lubricationData, 1, row)
    end
    if not self.isImplement and ADS_Consumables.isConsumableApplicable(vehicle, "implementFasteners") then
        local state = consumables.implementFasteners
        self.lubricationData[#self.lubricationData + 1] = {
            mowerService = true, consumableKey = "implementFasteners", iconKey = "implementFasteners",
            title = g_i18n:getText("ads_fasteners_point_implement"),
            conditionStatusKey = ADS_ServicePoints.getFastenersCondition(state.level),
            replacementHours = state.lastReplacementOperatingHours,
            replacement = ADS_Utils.formatConsumableReplacementHours(vehicle, state),
            supported = true
        }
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
    self.hasHarvestLubrication = false
    local loader = ADS_ImplementState ~= nil and ADS_ImplementState.getAttachedFrontLoader ~= nil
        and ADS_ImplementState.getAttachedFrontLoader(vehicle) or nil
    for _, point in ipairs(LUBRICATION_POINTS) do
        local owner, grease = vehicle, consumables
        if point.attachedFrontLoader then
            owner = loader
            grease = loader ~= nil and loader.spec_AdvancedDamageSystemImplement.consumables or nil
        end
        if owner ~= nil and grease ~= nil and ADS_Consumables.isConsumableApplicable(owner, point.consumableKey) then
            local state = grease[point.consumableKey] or {}
            self.hasHarvestLubrication = self.hasHarvestLubrication or point.harvestLubrication == true
            table.insert(self.lubricationData, {
                consumableKey = point.consumableKey,
                greaseOwner = point.attachedFrontLoader and owner or nil,
                harvestLubrication = point.harvestLubrication,
                greaseTier = state.tier,
                title = g_i18n:getText(ADS_Consumables.getConsumableNameKey(owner, point.consumableKey, point.titleKey)),
                sizeBadge = point.attachedFrontLoader and ADS_Utils.getVehicleNameBadge(owner) or nil,
                -- The badge shows the dominant grease type in the current mixture.
                tierBadge = getConsumableTierBadge(grease, point.consumableKey),
                conditionStatusKey = ADS_ServicePoints.getLubricationCondition(
                    state.level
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
function ADS_InspectionDialog:getCellTypeForItemInSection(list, section, index)
    if list == self.technicalFluidsList then
        return "technicalFluidsRowTemplate"
    elseif list == self.filtersList then
        return "filtersRowTemplate"
    elseif list == self.coolingAndAirList then
        return index == 2 and "airIntakeRowTemplate" or "coolingAndAirRowTemplate"
    elseif list == self.lubricationList then
        local row = self.layoutIsImplement and self.lubricationData[index]
        if row and row.consumableKey == "hydraulicOilFilter" then return "implementFilterRowTemplate" end
        return self.layoutIsImplement and "implementLubricationRowTemplate" or "lubricationRowTemplate"
    end
    return self.layoutIsImplement and "implementFindingsRowTemplate" or "findingsRowTemplate"
end

-- Scrolling text can already be shortened to the previous cell width when
-- measured. Give the model the available column before binding the new label.
local function prepareModelBadge(model, tier, layout)
    local pixel = getNormalizedScreenValues(1, 0)
    local available = layout.MAX_RIGHT - layout.NAME_X - layout.GAP
    if tier.badge ~= nil and tier.textElement ~= nil then
        tier.textElement:setText(tier.badge.text)
        local width = math.ceil(tier.textElement:getTextWidth(false) / pixel + 2 * layout.PADDING)
        available = available - math.max(layout.MIN_WIDTH, width) - layout.GAP
    end
    -- Reserve readable space for the point name even with custom model names.
    local nameReserve = layout == FLUID_BADGE_LAYOUT and math.min(80, available * 0.5) or 80
    model.maxWidth = math.max(layout.MIN_WIDTH, math.floor(available - nameReserve))
    model.textElement:setSize(model.maxWidth * pixel, nil)
end

local function getConditionText(row)
    return row.supported == false
        and g_i18n:getText("ads_inspection_not_applicable")
        or row.conditionStatusKey ~= nil and g_i18n:getText(row.conditionStatusKey)
        or row.condition or "-"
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

    local showActions = ADS_Config.isSimplifiedServiceEnabled()
    local showDrain = showActions and row.supported ~= false
    if list == self.technicalFluidsList and self.fluidCardWidth ~= nil then
        layoutFluidCard(cell, self.fluidCardWidth, row.consumableKey)
        FLUID_BADGE_LAYOUT.MAX_RIGHT = self.fluidCardWidth - (showDrain and 51 or 15)
    end

    local iconElement = cell:getAttribute("inspectionIcon")
    local iconFilename = row.harvestLubrication and ADS_Consumables.getHarvestLubricationIcon(self.vehicle, row.consumableKey)
        or ROW_ICONS[row.iconKey]
    if iconElement ~= nil and iconFilename ~= nil then
        local directory = list == self.coolingAndAirList and INSPECTION_ICONS or ROW_ICON_DIRECTORY
        iconElement:setImageFilename(modDirectory .. directory .. iconFilename)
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
            maxWidth = (row.tooltipConsumableKey == "loaderLubrication" or row.owner ~= nil)
                and INSPECTION_BADGE_LAYOUT.MODEL_BADGE_MAX_WIDTH or nil
        },
        {
            element = cell:getAttribute("tierBadge"),
            textElement = cell:getAttribute("tierBadgeText"),
            badge = row.supported ~= false and row.installed ~= false
                and row.tierBadge or nil
        }
    }
    if list ~= self.coolingAndAirList then
        local fluid = list == self.technicalFluidsList
        local badgeLayout = fluid and FLUID_BADGE_LAYOUT
            or self.layoutIsImplement and IMPLEMENT_INSPECTION_BADGE_LAYOUT
            or list == self.lubricationList and GREASE_BADGE_LAYOUT or INSPECTION_BADGE_LAYOUT
        local nameX = fluid and 45 or INSPECTION_NAME_X
        if titleElement ~= nil then
            titleElement:setSize(getNormalizedScreenValues(badgeLayout.MAX_RIGHT - nameX, 0), nil)
        end
        if (badgeLayout == GREASE_BADGE_LAYOUT or fluid)
            and nameBadges[1].badge ~= nil and nameBadges[1].textElement ~= nil then
            prepareModelBadge(nameBadges[1], nameBadges[2], badgeLayout)
        end
        ADS_Utils.applyNameBadges(titleElement, nameBadges, badgeLayout)
        if titleElement ~= nil then
            local gap = getNormalizedScreenValues(badgeLayout.GAP, 0)
            for _, chip in ipairs(nameBadges) do
                if chip.badge ~= nil and chip.element ~= nil and chip.element:getIsVisible() then
                    local nameWidth = math.max(chip.element.position[1] - titleElement.position[1] - gap, 0)
                    titleElement:setSize(math.min(titleElement.size[1], nameWidth), nil)
                    break
                end
            end
        end
    end

    local conditionElement = cell:getAttribute("inspectionCondition")
    if conditionElement ~= nil then
        conditionElement:setVisible(row.showCondition ~= false)
        conditionElement:setText(getConditionText(row))
        if list == self.coolingAndAirList and row.readingWidth ~= nil then
            cell:setSize(getNormalizedScreenValues(row.readingWidth, 0), nil)
            conditionElement:setSize(getNormalizedScreenValues(row.readingWidth - 37, 0), nil)
            -- The text was set on the size of the previous report.
            conditionElement:setText(getConditionText(row))
        end
        conditionElement:setTextColor(unpack(row.supported == false
            and MUTED_TEXT_COLOR
            or getStatusColor(row.conditionStatusKey, row.conditionLevel)))
    end

    if list == self.technicalFluidsList or list == self.filtersList
        or list == self.coolingAndAirList or list == self.lubricationList then
        -- Recycled cells must always resolve the currently bound consumable and applicability.
        cell.adsFluidTooltipRow = row
        cell.adsFluidTooltipType = ADS_ConsumableTooltip.getType(row.owner or self.vehicle,
            row.tooltipConsumableKey or row.consumableKey or row.target)
    end

    local drainButton = cell:getAttribute("inspectionDrainAction")
    local removeButton = cell:getAttribute("inspectionRemoveAction")
    if removeButton ~= nil then
        layoutFilterColumns(cell, showActions, self.layoutIsImplement)
    end
    if drainButton ~= nil then
        drainButton:setVisible(showDrain)
        local icon = cell:getAttribute("inspectionDrainIcon")
        if showDrain and icon ~= nil then
            icon:setImageFilename(modDirectory .. INSPECTION_ICONS .. "drainFluid.dds")
        end
        drainButton.adsVehicle = row.owner or self.vehicle
        drainButton.adsConsumableKey = row.consumableKey
        drainButton.adsConsumableTitle = row.title
    end

    if removeButton ~= nil then
        local showRemove = showActions and row.supported ~= false and row.installed ~= false
        removeButton:setVisible(showRemove)
        local icon = cell:getAttribute("inspectionRemoveIcon")
        if showRemove and icon ~= nil then
            icon:setImageFilename(modDirectory .. ROW_ICON_DIRECTORY .. "radial/removeComponent.dds")
        end
        removeButton.adsVehicle = row.owner or self.vehicle
        removeButton.adsConsumableKey = row.consumableKey
        removeButton.adsConsumableTitle = row.title
    end

    local hoursButton = cell:getAttribute("inspectionHoursAction")
    if hoursButton ~= nil then
        local editable = row.supported ~= false and row.installed ~= false and row.showReplacement ~= false
        hoursButton:setVisible(editable)
        hoursButton:setText(row.replacement or "-")
        hoursButton.adsVehicle = editable and (row.owner or self.vehicle) or nil
        hoursButton.adsConsumableKey = editable and row.consumableKey or nil
        hoursButton.adsConsumableTitle = editable and row.title or nil
    end

    local volume = cell:getAttribute("inspectionVolume")
    if volume ~= nil then
        local hasVolume = row.supported ~= false and row.capacity ~= nil
        volume:setText(row.capacity or "")
        volume:setVisible(hasVolume)
        cell:getAttribute("inspectionVolumeSurface"):setVisible(hasVolume)
    end

    configureBar(cell, row)
end

local CRITICAL_SUMMARY_STATUSES = {
    ads_inspection_status_absent = true,
    ads_inspection_status_below_minimum = true,
    ads_inspection_status_critical_condition = true,
    ads_inspection_status_critically_clogged = true,
    ads_inspection_status_critically_low = true,
    ads_inspection_status_dismantled = true,
    ads_inspection_status_severe_leak = true
}

local function getSummaryPriority(status)
    if status == "ads_ws_detail_dipstick_above_maximum" then
        return 2
    end
    local priority = STATUS_PRIORITY[status] or 0
    -- Red row colors also mark service needs such as aged coolant.
    -- Reserve the critical summary for clear, immediate problems.
    return CRITICAL_SUMMARY_STATUSES[status] and priority + 5 or priority
end

function ADS_InspectionDialog:getInspectionSummary()
    local bestTitle, bestStatus
    local bestPriority = 0

    -- These are the same rows the report shows. The dipstick remains visible
    -- even when the row label describes a fluid quality problem or a leak.
    for _, rows in ipairs({self.technicalFluidsData or {}, self.filtersData or {},
            self.coolingAndAirData or {}, self.lubricationData or {}}) do
        for _, row in ipairs(rows) do
            if row.supported ~= false and row.showCondition ~= false then
                local status = row.conditionStatusKey
                local priority = getSummaryPriority(status)
                if row.showBar and row.barMode == "dipstick" and row.value ~= nil then
                    local levelStatus = ADS_ServicePoints.getDipstickLevelKey(row.value, row.consumableKey)
                    local levelPriority = getSummaryPriority(levelStatus)
                    if levelPriority >= priority then
                        status, priority = levelStatus, levelPriority
                    end
                end
                if priority > bestPriority then
                    bestTitle, bestStatus, bestPriority = row.title, status, priority
                end
            end
        end
    end

    -- External findings are warnings without a confirmed diagnosis. They take
    -- precedence over minor observations such as a filter starting to load.
    if bestPriority < 2 then
        for _, finding in ipairs(self.findingsData or {}) do
            if finding.hasSuspiciousSymptoms then
                return "warn", finding.text
            end
        end
    end
    if bestStatus == nil then
        return "ok", ""
    end

    return CRITICAL_SUMMARY_STATUSES[bestStatus] and "critical" or "warn",
        bestTitle .. " – " .. g_i18n:getText(bestStatus)
end

-- The plate, icon and headline match the status plate of the workshop overview.
local SUMMARY_TITLE_X = 66
local MEASURE_WIDTH = 1000
local SUMMARY_STYLES = {
    ok = {color = BAR_COLOR_OK, icon = "workshop_status_normal.dds", key = "ads_inspection_summary_ok"},
    warn = {color = BAR_COLOR_SEVERE, icon = FINDING_ICON_ATTENTION, key = "ads_inspection_summary_warn"},
    critical = {color = BAR_COLOR_CRITICAL, icon = "workshop_status_fault.dds", key = "ads_inspection_summary_critical"}
}

-- The detail starts after the measured headline and ends before the readings.
local function layoutSummaryText(self)
    local pixel = getNormalizedScreenValues(1, 0)
    local width = math.min(460, math.ceil(self.inspectionSummaryTitle:getTextWidth(false) / pixel) + 12)
    self.inspectionSummaryTitle:setSize(width * pixel, nil)
    local left = SUMMARY_TITLE_X + width + 24
    setColumnPosition(self.inspectionSummaryDetail, left)
    self.inspectionSummaryDetail:setSize(math.max(self.summaryTextRight - left, 0) * pixel, nil)
end

local function measureSummaryText(label, text, maxWidth)
    label:setSize(getNormalizedScreenValues(MEASURE_WIDTH, 0), nil)
    label:setText(text)
    return math.min(maxWidth, math.ceil(label:getTextWidth(false) / getNormalizedScreenValues(1, 0)) + 3)
end

-- Pack from the right edge once per report. SmoothList needs each translated
-- reading's width on its template before reload, and on recycled cells above.
-- The icons name the parts; the hover help spells them out.
local function layoutSummaryReadings(self)
    local pixel = getNormalizedScreenValues(1, 0)
    local findings = self.inspectionSummaryFindings
    local width = math.min(270, math.ceil(findings:getTextWidth(false) / pixel) + 6)
    local left = (self.layoutIsImplement and 1015 or 1370) - width
    findings:setSize(width * pixel, nil)
    setColumnPosition(findings, left)

    local list = self.coolingAndAirList
    local total = 0
    for index, row in ipairs(self.coolingAndAirData) do
        local template = list.cellDatabase[self:getCellTypeForItemInSection(list, 1, index)]
        row.readingWidth = 37 + measureSummaryText(template:getAttribute("inspectionCondition"), getConditionText(row), 155)
        template:setSize(row.readingWidth * pixel, nil)
        if index > 1 then total = total + list.listItemSpacing / pixel end
        total = total + row.readingWidth
    end
    if total > 0 then
        left = left - 40 - total
        setColumnPosition(self.coolingAndAirSectionElement, left)
        self.coolingAndAirSectionElement:setSize((total + 21) * pixel, nil)
        list:setSize(total * pixel, nil)
        setColumnPosition(self.inspectionSummaryDivider, total + 20)
    end
    self.summaryTextRight = left - 16
end

function ADS_InspectionDialog:updateInspectionSummary(readingsOnly)
    local level, detail = self:getInspectionSummary()
    local style = SUMMARY_STYLES[level]
    local color = style.color
    -- A narrow element cuts its text and reports the width of the cut text,
    -- so every label is measured on a wide one.
    self.inspectionSummaryTitle:setSize(getNormalizedScreenValues(MEASURE_WIDTH, 0), nil)
    self.inspectionSummaryTitle:setText(g_i18n:getText(style.key))
    self.inspectionSummaryTitle:setTextColor(unpack(color))
    self.inspectionSummaryDetail:setText(detail ~= "" and detail or g_i18n:getText("ads_ws_component_status_normal"))
    if not readingsOnly then
        -- The all-clear placeholder is a real list item, but not a finding.
        local count = getFindingCount(self)
        self.inspectionSummaryFindings:setSize(getNormalizedScreenValues(MEASURE_WIDTH, 0), nil)
        self.inspectionSummaryFindings:setText(g_i18n:getText("ads_inspection_section_additional") .. " · " .. count)
        self.inspectionSummaryFindings:setDisabled(count == 0)
        layoutSummaryReadings(self)
    end
    layoutSummaryText(self)
    if self.summaryLevel ~= level then
        self.summaryLevel = level
        self.inspectionSummaryIcon:setImageFilename(modDirectory .. WORKSHOP_ICON_DIRECTORY .. style.icon)
        self.inspectionSummaryIcon:setImageColor(nil, unpack(color))
        self.inspectionSummaryPlate.color = ADS_VehicleSummaryTooltip.getStatusPlateColor(color)
    end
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
    self.headerOwner, self.headerRefreshPending, self.headerRefreshElapsed = nil, false, 0
    self.technicalFluidsData, self.filtersData = {}, {}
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
    if ADS_VehicleHubDialog.closeWithMachine(self) then return end
    if self.isImplement and self.vehicle ~= nil
        and self.inspectionStateRevision ~= ADS_Workshop.getRevision() then
        self:updateInspectionDate()
    end
    self.headerRefreshElapsed = (self.headerRefreshElapsed or 0) + dt
    if self.vehicle ~= nil and (self.headerRefreshPending or self.headerRefreshElapsed >= 250) then
        self.headerRefreshPending = false
        self.headerRefreshElapsed = 0
        local combine = self.isImplement and ADS_Headers ~= nil and ADS_Headers.getCombine(self.vehicle) or nil
        if combine ~= nil then
            self.vehicle, self.isImplement = combine, false
            self:updateScreen()
        elseif not self.isImplement and ADS_Headers ~= nil
            and ADS_Maintenance.getWorkshopHeader(self.vehicle) ~= self.headerOwner then
            self:updateScreen()
        elseif self.headerOwner or (not self.isImplement and self.hasHarvestLubrication)
            or (ADS_Mowers ~= nil and ADS_Mowers.getProfile(self.vehicle) ~= nil) then
            refreshHarvestRows(self)
        end
    end
    ADS_VehicleSummaryTooltip.update(self, dt)
    self:updateFluidConditionTooltip(dt)
end

function ADS_InspectionDialog:onClickBack()
    self:close()
end

function ADS_InspectionDialog:onClickVehicle()
    ADS_VehicleHubDialog.showFrom(self)
end

-- A recycled action or a detach between report refreshes must not service
-- the previous header through the combine's report.
local function getServiceRowOwner(dialog, button)
    local vehicle = button ~= nil and button.adsVehicle or dialog.vehicle
    if vehicle == dialog.vehicle or ADS_Headers == nil then return vehicle end
    if vehicle ~= nil and ADS_Maintenance.getWorkshopHeader(dialog.vehicle) == vehicle then return vehicle end
end

function ADS_InspectionDialog:onClickDrain(button)
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.showServiceRefusal(self.vehicle) then return end
    if not ADS_Config.isSimplifiedServiceEnabled() then return end
    local consumableKey = button ~= nil and button.adsConsumableKey or nil
    local vehicle = getServiceRowOwner(self, button)
    if vehicle == nil or consumableKey == nil or ADS_DrainFluidDialog == nil then
        return
    end

    ADS_DrainFluidDialog.show(vehicle, consumableKey, button.adsConsumableTitle)
end

function ADS_InspectionDialog:onClickReplacementHours(button)
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.showServiceRefusal(self.vehicle) then return end
    local consumableKey = button ~= nil and button.adsConsumableKey or nil
    local vehicle = getServiceRowOwner(self, button)
    if vehicle == nil or consumableKey == nil or ADS_ReplacementHoursDialog == nil then
        return
    end

    ADS_ReplacementHoursDialog.show(vehicle, consumableKey, button.adsConsumableTitle)
end

--- The dismantled part goes straight into the player's hands. A refusal is
--- explained here; the dialog only closes once the removal can start.
function ADS_InspectionDialog:onClickRemove(button)
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.showServiceRefusal(self.vehicle) then return end
    if not ADS_Config.isSimplifiedServiceEnabled() then return end
    local consumableKey = button ~= nil and button.adsConsumableKey or nil
    local vehicle = getServiceRowOwner(self, button)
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

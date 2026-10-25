-- Pre-shift inspection keeps the shared vehicle summary above the fluids,
-- filters/battery and cooling/lubrication panels, with findings in a bottom panel.
-- The findings panel grows to three whole rows before scrolling further entries.
-- Internal filters show replacement records only: their condition needs disassembly.
-- Consumable hours since replacement share the service counter's display-only IOT scale.
-- Consumable rows explain purpose, condition, tiers and replacement hours on hover;
-- fluid rows also explain level and volume. Internal filter condition stays hidden.
-- Radiator and exterior intake help covers clogging, manual cleaning and CleanFix.
-- Grease points explain suitability and mixtures, with type names colored in prose.
-- Finding icons/text explain the limits of external component inspection.
ADS_InspectionDialog = {}
ADS_InspectionDialog.INSTANCE = nil

local ADS_InspectionDialog_mt = Class(ADS_InspectionDialog, MessageDialog)
local modDirectory = g_currentModDirectory

local BAR_COLOR_OK = {0.4878, 0.7893, 0.0564, 1.0}
local BAR_COLOR_WARN = {0.96, 0.68, 0.16, 1.0}
local BAR_COLOR_SEVERE = {0.95, 0.43, 0.10, 1.0}
local BAR_COLOR_CRITICAL = {0.88, 0.18, 0.10, 1.0}
local BAR_COLOR_DISABLED = {0.20, 0.20, 0.20, 1.0}
local TEXT_COLOR = {0.8513, 0.8513, 0.8513, 1.0}
local MUTED_TEXT_COLOR = {0.40, 0.40, 0.40, 1.0}
local DIPSTICK_MIN_LEVEL = 0.8
local DIPSTICK_NEAR_MIN_LEVEL = 0.85
local DIPSTICK_MAX_LEVEL = 1.0
local DIPSTICK_MIN_POSITION = 0.65
local DIPSTICK_MAX_POSITION = 0.85
local DIPSTICK_DISPLAY_MAX_LEVEL = 1.15
local INSPECTION_ROW_HEIGHT = 37
local INSPECTION_ROW_SPACING = 5
local LUBRICATION_LIST_TOP = 97
local LUBRICATION_VISIBLE_ROWS = 2
local FINDINGS_VISIBLE_ROWS = 3
local INSPECTION_NAME_X = 55
local INSPECTION_NAME_PADDING = 8

local INSPECTION_BADGE_LAYOUT = {
    -- Glyph measurements alone are too tight for the text element's clipping;
    -- leave a small allowance before the first chip, even for short names.
    NAME_X = INSPECTION_NAME_X + INSPECTION_NAME_PADDING,
    MAX_RIGHT = 270,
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
    {key = "battery", titleKey = "ads_inspection_section_battery"}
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
local FLUID_TOOLTIP_KEYS = {
    ads_inspection_status_serviceable = "ads_inspection_tip_fluid_serviceable",
    ads_inspection_status_near_minimum = "ads_inspection_tip_fluid_near_minimum",
    ads_inspection_status_below_minimum = "ads_inspection_tip_fluid_below_minimum",
    ads_inspection_status_absent = "ads_inspection_tip_fluid_absent",
    ads_inspection_status_oil_darkened = "ads_inspection_tip_oil_darkened",
    ads_inspection_status_oil_degraded = "ads_inspection_tip_oil_degraded",
    ads_inspection_status_hydraulic_fluid_cloudy = "ads_inspection_tip_fluid_cloudy",
    ads_inspection_status_hydraulic_fluid_contaminated = "ads_inspection_tip_fluid_contaminated",
    ads_inspection_status_coolant_inhibitors_low = "ads_inspection_tip_coolant_inhibitors_low",
    ads_inspection_status_coolant_depleted = "ads_inspection_tip_coolant_depleted"
}
local FLUID_TOOLTIP_LINE_COUNT = 24
-- Reserve inline runs for bold intervals and colored grease names in prose.
local FLUID_TOOLTIP_INLINE_COUNT = 12
local FLUID_TOOLTIP_WIDTH = 600
local FLUID_TOOLTIP_TIERS = {"LIZARD", "ORIGINAL", "PREMIUM"}
local FLUID_TOOLTIP_LEVEL_STATES = {
    {key = "ads_inspection_tip_level_green", color = BAR_COLOR_OK},
    {key = "ads_inspection_tip_level_yellow", color = BAR_COLOR_WARN},
    {key = "ads_inspection_tip_level_red", color = BAR_COLOR_CRITICAL}
}
local FLUID_TOOLTIP_TITLE_KEYS = {
    info = "ads_inspection_tip_title_info",
    states = "ads_inspection_tip_title_states",
    tiers = "ads_inspection_tip_title_tiers",
    hours = "ads_inspection_tip_title_hours",
    level = "ads_inspection_tip_title_level",
    volume = "ads_inspection_tip_title_volume",
    findings = "ads_inspection_tip_title_findings"
}
local FLUID_TOOLTIP_TARGETS = {
    {"tierBadgeText", "tiers"}, {"tierBadge", "tiers"},
    {"inspectionCondition", "states"},
    {"inspectionReplacementText", "hours"}, {"inspectionReplacement", "hours"},
    {"inspectionHoursAction", "hours"},
    {"inspectionLevelContainer", "level"},
    {"inspectionCapacityText", "volume"}, {"inspectionCapacity", "volume"},
    {"inspectionIcon", "info"}, {"inspectionTitle", "info"}
}
local FINDING_TOOLTIP_TARGETS = {{"findingIcon", "findings"}, {"findingText", "findings"}}
local FLUID_QUALITY_STATUSES = {
    motorOil = {"ads_inspection_status_oil_darkened", "ads_inspection_status_oil_degraded"},
    transmissionHydraulicOil = {"ads_inspection_status_hydraulic_fluid_cloudy", "ads_inspection_status_hydraulic_fluid_contaminated"},
    coolant = {"ads_inspection_status_coolant_inhibitors_low", "ads_inspection_status_coolant_depleted"}
}
local AIR_FILTER_TOOLTIP = {
    stateIntro = "ads_inspection_tip_intro_airFilter_states",
    tierIntro = "ads_inspection_tip_intro_airFilter_tiers",
    tierType = "airFilter",
    serviceKey = "ads_inspection_tip_service_airFilter",
    noteKey = "ads_inspection_tip_consumable_note",
    states = {
        {"ads_inspection_status_clean", "ads_inspection_tip_airFilter_clean"},
        {"ads_inspection_status_filter_loading", "ads_inspection_tip_airFilter_loading"},
        {"ads_inspection_status_filter_restricted", "ads_inspection_tip_airFilter_restricted"},
        {"ads_inspection_status_dismantled", "ads_inspection_tip_airFilter_dismantled"}
    }
}
local INTERNAL_FILTER_TOOLTIP = {
    stateIntro = "ads_inspection_tip_intro_internalFilter_states",
    tierIntro = "ads_inspection_tip_intro_internalFilter_tiers",
    tierType = "internalFilter",
    serviceKey = "ads_inspection_tip_service_internalFilter",
    noteKey = "ads_inspection_tip_internalFilter_note",
    states = {{"ads_inspection_status_requires_disassembly", "ads_inspection_tip_filter_disassembly"}}
}
local BATTERY_TOOLTIP = {
    stateIntro = "ads_inspection_tip_intro_battery_states",
    tierIntro = "ads_inspection_tip_intro_battery_tiers",
    tierType = "battery",
    serviceKey = "ads_inspection_tip_service_internalFilter",
    noteKey = "ads_inspection_tip_consumable_note",
    states = {
        {"ads_inspection_status_serviceable", "ads_inspection_tip_battery_serviceable"},
        {"ads_inspection_status_battery_oxidation", "ads_inspection_tip_battery_oxidation"},
        {"ads_inspection_status_battery_corrosion", "ads_inspection_tip_battery_corrosion"},
        {"ads_inspection_status_dismantled", "ads_inspection_tip_battery_dismantled"}
    }
}
local PART_TOOLTIPS = {
    airFilter = AIR_FILTER_TOOLTIP,
    fuelFilter = INTERNAL_FILTER_TOOLTIP,
    oilFilter = INTERNAL_FILTER_TOOLTIP,
    transmissionHydraulicOilFilter = INTERNAL_FILTER_TOOLTIP,
    battery = BATTERY_TOOLTIP
}
local EXTERNAL_TOOLTIP_STATUSES = {"clean", "slightly_dirty", "dirty", "critically_clogged"}
local EXTERNAL_TOOLTIP_TARGETS = {radiator = true, airIntake = true}
local GREASE_TOOLTIP_TARGETS = {
    workUnitLubrication = true, chassisLubrication = true, loaderLubrication = true, hitchLubrication = true
}
local GREASE_TOOLTIP_STATUSES = {"lubricated", "lubricant_low", "lubrication_required"}
local ROW_ICONS = {
    engineOil = "consumables/motorOil.dds",
    hydraulicFluid = "consumables/transmissionHydraulicOil.dds",
    coolant = "consumables/coolant.dds",
    airFilter = "consumables/airFilter.dds",
    fuelFilter = "consumables/fuelFilter.dds",
    oilFilter = "consumables/oilFilter.dds",
    transmissionHydraulicOilFilter = "consumables/transmissionHydraulicOilFilter.dds",
    battery = "consumables/battery.dds",
    radiator = "components/radiator.dds",
    airIntake = "consumables/airFilter.dds",
    workUnitLubrication = "consumables/workUnitLubrication.dds",
    chassisLubrication = "consumables/chassisLubrication.dds",
    loaderLubrication = "consumables/loaderLubrication.dds",
    hitchLubrication = "consumables/hitchLubrication.dds"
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
    }
}

local function clamp01(value, fallback)
    return math.clamp(tonumber(value) or fallback or 0, 0, 1)
end

local function appendAdditionalLine(lines, textKey)
    if lines == nil or textKey == nil or textKey == "" then
        return
    end

    local text = g_i18n:getText(textKey)
    if text == nil or text == "" then
        return
    end

    for _, existing in ipairs(lines) do
        if existing == text then
            return
        end
    end
    table.insert(lines, text)
end

local function buildFindingsData(lines)
    local findings = {}
    for _, line in ipairs(lines or {}) do
        table.insert(findings, {
            text = line,
            hasSuspiciousSymptoms = true,
            icon = FINDING_ICON_ATTENTION,
            textColor = BAR_COLOR_WARN,
            iconColor = BAR_COLOR_WARN
        })
    end

    if #findings == 0 then
        table.insert(findings, {
            text = g_i18n:getText("ads_inspection_no_suspicious_symptoms"),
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
        if value < DIPSTICK_MIN_LEVEL or value > DIPSTICK_MAX_LEVEL then
            return BAR_COLOR_CRITICAL
        elseif value < DIPSTICK_NEAR_MIN_LEVEL then
            return BAR_COLOR_WARN
        end
        return BAR_COLOR_OK
    end

    return getBarColor(value, row.higherIsBetter ~= false, true)
end

local function getDipstickBarPosition(value)
    value = math.max(tonumber(value) or 0, 0)

    if value <= DIPSTICK_MIN_LEVEL then
        return DIPSTICK_MIN_POSITION * value / DIPSTICK_MIN_LEVEL
    elseif value <= DIPSTICK_MAX_LEVEL then
        return DIPSTICK_MIN_POSITION
            + (DIPSTICK_MAX_POSITION - DIPSTICK_MIN_POSITION)
                * (value - DIPSTICK_MIN_LEVEL)
                / (DIPSTICK_MAX_LEVEL - DIPSTICK_MIN_LEVEL)
    end

    return DIPSTICK_MAX_POSITION
        + (1 - DIPSTICK_MAX_POSITION)
            * math.min(
                (value - DIPSTICK_MAX_LEVEL)
                    / (DIPSTICK_DISPLAY_MAX_LEVEL - DIPSTICK_MAX_LEVEL),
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

-- Smooth version of the level bar colours for live progress (grease gun):
-- critical up to the critical threshold, blending through warn to ok across
-- the thresholds of getBarColor, so the colour moves while the bar fills.
local LEVEL_COLOR_STOPS = {
    { 0.25, BAR_COLOR_CRITICAL },
    { 0.60, BAR_COLOR_WARN },
    { 0.85, BAR_COLOR_OK }
}

function ADS_InspectionDialog.getLevelBarColor(value)
    value = clamp01(tonumber(value) or 0, 0)
    if value <= LEVEL_COLOR_STOPS[1][1] then
        return LEVEL_COLOR_STOPS[1][2]
    end

    for i = 2, #LEVEL_COLOR_STOPS do
        local lower, upper = LEVEL_COLOR_STOPS[i - 1], LEVEL_COLOR_STOPS[i]
        if value <= upper[1] then
            local t = (value - lower[1]) / (upper[1] - lower[1])
            local color = {}
            for c = 1, 4 do
                color[c] = lower[2][c] + (upper[2][c] - lower[2][c]) * t
            end
            return color
        end
    end

    return LEVEL_COLOR_STOPS[#LEVEL_COLOR_STOPS][2]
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

local function getConditionKey(value, goodKey, warningKey, overdueKey)
    value = clamp01(value, 1)
    if value > 0.65 then
        return goodKey
    elseif value > 0.50 then
        return warningKey
    end
    return overdueKey
end

local function getFluidCondition(quality, level, warningKey, overdueKey)
    quality = clamp01(quality, 1)
    level = clamp01(level, 1)

    if level <= 0 then
        return "ads_inspection_status_absent"
    elseif quality <= 0.50 then
        return overdueKey
    elseif level < DIPSTICK_MIN_LEVEL then
        return "ads_inspection_status_below_minimum"
    elseif quality <= 0.65 then
        return warningKey
    elseif level < DIPSTICK_NEAR_MIN_LEVEL then
        return "ads_inspection_status_near_minimum"
    end
    return "ads_inspection_status_serviceable"
end

local function getLubricationCondition(level)
    return getConditionKey(
        level,
        "ads_inspection_status_lubricated",
        "ads_inspection_status_lubricant_low",
        "ads_inspection_status_lubrication_required"
    )
end

local function getCloggingCondition(clogging)
    local cleanliness = 1 - clamp01(clogging, 0)
    if cleanliness >= 0.75 then
        return "ads_inspection_status_clean"
    elseif cleanliness >= 0.50 then
        return "ads_inspection_status_slightly_dirty"
    elseif cleanliness >= 0.25 then
        return "ads_inspection_status_dirty"
    end
    return "ads_inspection_status_critically_clogged"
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
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil then
        return
    end

    local dialog = ADS_InspectionDialog.INSTANCE
    dialog.vehicle = vehicle
    dialog:updateScreen()
    g_gui:showDialog("ADS_InspectionDialog")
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
        self.vehicleWarrantyBadge, self.vehicleWarrantyBadgeText)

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

    local formattedOperatingHours = vehicle.getFormattedOperatingTime ~= nil
        and vehicle:getFormattedOperatingTime()
        or string.format("%.1f", ADS_Utils.getOperatingHours(vehicle))
    self.operatingHoursElement:setText(string.format("%s %s", formattedOperatingHours, g_i18n:getText("ads_ws_hours_unit")))
    self.vehicleAgeElement:setText(string.format("%d %s", math.floor(tonumber(vehicle.age) or 0), g_i18n:getText("ads_ws_age_unit")))

    local condition, isCompleteConditionInspection = vehicle:getLastInspectedCondition()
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

    local reliability = vehicle.spec_AdvancedDamageSystem.reliability or 1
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

    self.lastInspectionElement:setText(ADS_Utils.formatVehicleDate(vehicle:getLastInspectionDate()))
    self.serviceIntervalValueElement:setText(ADS_Utils.formatServiceInterval(vehicle))

    local maintainability = vehicle.spec_AdvancedDamageSystem.maintainability or 1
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

function ADS_InspectionDialog:updateLubricationLayout()
    -- The common row height reserves two full rows beside the filters;
    -- SmoothList keeps additional lubrication points accessible by scrolling.
    local rowCount = math.min(#self.lubricationData, LUBRICATION_VISIBLE_ROWS)
    local hasLubrication = rowCount > 0
    local listHeight = hasLubrication
        and rowCount * INSPECTION_ROW_HEIGHT + (rowCount - 1) * INSPECTION_ROW_SPACING
        or 0
    local lastRowBottom = LUBRICATION_LIST_TOP - listHeight

    self.lubricationSectionElement:setVisible(hasLubrication)
    self.lubricationList:setVisible(hasLubrication)

    if hasLubrication then
        local _, listHeightY = getNormalizedScreenValues(0, listHeight)
        local _, listPositionY = getNormalizedScreenValues(0, lastRowBottom)
        self.lubricationList:setSize(nil, listHeightY)
        self.lubricationList:setPosition(nil, listPositionY)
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
            listHeight = self.findingsList.size[2],
            iconY = self.visualFindingsIconElement.position[2],
            titleY = self.visualFindingsTitleElement.position[2],
            lineY = self.visualFindingsLineElement.position[2],
            fluidsY = self.inspectionFluidsPanel.position[2],
            leftY = self.inspectionLeftPanel.position[2],
            rightY = self.inspectionRightPanel.position[2]
        }
        self.findingsBaseLayout = base
    end

    local visibleRows = math.max(math.min(#self.findingsData, FINDINGS_VISIBLE_ROWS), 1)
    local extraHeight = (visibleRows - 1) * (INSPECTION_ROW_HEIGHT + INSPECTION_ROW_SPACING)
    local _, extraHeightY = getNormalizedScreenValues(0, extraHeight)

    self.findingsList:setSize(nil, base.listHeight + extraHeightY)
    self.findingsRowElement:setSize(nil, base.rowHeight + extraHeightY)
    self.visualFindingsSectionElement:setSize(nil, base.panelHeight + extraHeightY)
    self.findingsPanelBorder:setSize(nil, base.borderHeight + extraHeightY)
    self.findingsPanelSurface:setSize(nil, base.surfaceHeight + extraHeightY)
    self.visualFindingsIconElement:setPosition(nil, base.iconY + extraHeightY)
    self.visualFindingsTitleElement:setPosition(nil, base.titleY + extraHeightY)
    self.visualFindingsLineElement:setPosition(nil, base.lineY + extraHeightY)

    -- Grow the surrounding dialog too: added findings must not overlap the
    -- inspection panels above them or the action buttons below them.
    self.inspectionFluidsPanel:setPosition(nil, base.fluidsY + extraHeightY)
    self.inspectionLeftPanel:setPosition(nil, base.leftY + extraHeightY)
    self.inspectionRightPanel:setPosition(nil, base.rightY + extraHeightY)
    self.inspectionLowerLayout:setSize(nil, base.lowerHeight + extraHeightY)
    self.dialogElement:setSize(nil, base.dialogHeight + extraHeightY)
end

function ADS_InspectionDialog:updateScreen()
    if self.vehicle == nil then
        return
    end

    local forSale = ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(self.vehicle)
    -- Keep Back and its Esc binding active; hide only service actions.
    if self.inspectionActions ~= nil then
        self.inspectionActions:setVisible(true)
    end
    if self.inspectionBackButton ~= nil then
        self.inspectionBackButton:setVisible(true)
    end
    for _, name in ipairs({"inspectionMobileButton", "inspectionRepairButton",
        "inspectionIntervalButton", "inspectionPartsButton"}) do
        if self[name] ~= nil then
            self[name]:setVisible(not forSale)
        end
    end

    self:updateVehicleSummary()

    local vehicle = self.vehicle
    local spec = vehicle.spec_AdvancedDamageSystem
    local capabilities = spec.adsVehicleCapabilities or {}
    local blowOutSupported = capabilities.requiresBlowOut == true
    local consumables = spec.consumables or {}
    local motorOil = consumables.motorOil or {}
    local hydraulicOil = consumables.transmissionHydraulicOil or {}
    local coolant = consumables.coolant or {}

    self.technicalFluidsData = {
        {
            target = "engineOil",
            consumableKey = "motorOil",
            iconKey = "engineOil",
            tierBadge = getConsumableTierBadge(consumables, "motorOil"),
            title = g_i18n:getText("ads_inspection_engine_oil"),
            value = tonumber(motorOil.level) or 1,
            conditionStatusKey = getFluidCondition(
                motorOil.quality,
                motorOil.level,
                "ads_inspection_status_oil_darkened",
                "ads_inspection_status_oil_degraded"
            ),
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
            conditionStatusKey = getFluidCondition(
                hydraulicOil.quality,
                hydraulicOil.level,
                "ads_inspection_status_hydraulic_fluid_cloudy",
                "ads_inspection_status_hydraulic_fluid_contaminated"
            ),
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
            conditionStatusKey = getFluidCondition(
                coolant.quality,
                coolant.level,
                "ads_inspection_status_coolant_inhibitors_low",
                "ads_inspection_status_coolant_depleted"
            ),
            replacement = ADS_Utils.formatConsumableReplacementHours(vehicle, coolant),
            capacity = getFluidVolumeText(vehicle, "coolant"),
            supported = ADS_Consumables.isConsumableApplicable(vehicle, "coolant"),
            higherIsBetter = true,
            barMode = "dipstick",
            showBar = true
        }
    }

    self.filtersData = {}
    for _, part in ipairs(INSPECTION_PARTS) do
        local state = consumables[part.key] or {}
        local conditionKey = ADS_Consumables.getVisualConditionKey(part.key, state)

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

    self.coolingAndAirData = {
        {
            target = "radiator",
            iconKey = "radiator",
            title = g_i18n:getText("ads_inspection_radiator"),
            conditionStatusKey = getCloggingCondition(spec.radiatorClogging),
            supported = blowOutSupported
        },
        {
            target = "airIntake",
            iconKey = "airIntake",
            title = g_i18n:getText("ads_inspection_air_duct"),
            conditionStatusKey = getCloggingCondition(spec.airIntakeClogging),
            supported = blowOutSupported
        }
    }

    self.lubricationData = {}
    for _, point in ipairs(LUBRICATION_POINTS) do
        if capabilities[point.capability] == true
            and ADS_Consumables.isConsumableApplicable(vehicle, point.consumableKey) then
            table.insert(self.lubricationData, {
                consumableKey = point.consumableKey,
                title = g_i18n:getText(point.titleKey),
                -- The badge shows the dominant grease type in the current mixture.
                tierBadge = getConsumableTierBadge(consumables, point.consumableKey),
                conditionStatusKey = getLubricationCondition(
                    (consumables[point.consumableKey] or {}).level
                ),
                iconKey = point.consumableKey,
                supported = true
            })
        end
    end

    local additionalLines = {}
    applyBreakdownInspectionFindings(self, additionalLines)
    self.findingsData = buildFindingsData(additionalLines)

    self:updateLubricationLayout()
    self:updateFindingsLayout()

    local lists = {
        self.technicalFluidsList,
        self.filtersList,
        self.coolingAndAirList,
        self.lubricationList,
        self.findingsList
    }
    for _, list in ipairs(lists) do
        list:setDataSource(self)
        list:setDelegate(self)
        list:reloadData()
    end

    self.lubricationList:setVisible(#self.lubricationData > 0)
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
                and row.sizeBadge or nil
        },
        {
            element = cell:getAttribute("tierBadge"),
            textElement = cell:getAttribute("tierBadgeText"),
            badge = row.supported ~= false and row.installed ~= false
                and row.tierBadge or nil
        }
    }
    local badgeLayout = INSPECTION_BADGE_LAYOUT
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
        local fluidType = row.consumableKey or row.target
        if fluidType == "transmissionHydraulicOil" then
            local nameKey = ADS_Consumables.getConsumableNameKey(self.vehicle,
                fluidType, "ads_inspection_hydraulic_fluid")
            fluidType = nameKey == "ads_inspection_transmission_fluid" and "transmissionOil" or "hydraulicOil"
        elseif fluidType == "transmissionHydraulicOilFilter" then
            local nameKey = ADS_Consumables.getConsumableNameKey(self.vehicle,
                fluidType, "ads_ws_consumable_transmission_hydraulic_filter")
            fluidType = nameKey == "ads_ws_consumable_transmission_filter" and "transmissionOilFilter" or "hydraulicOilFilter"
        end
        cell.adsFluidTooltipType = fluidType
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

    local drainButton = cell:getAttribute("inspectionDrainAction")
    if drainButton ~= nil then
        drainButton.adsConsumableKey = row.consumableKey
        drainButton.adsConsumableTitle = row.title
    end

    local removeButton = cell:getAttribute("inspectionRemoveAction")
    if removeButton ~= nil then
        removeButton:setVisible(row.supported ~= false and row.installed ~= false
            and ADS_Consumables.DISMANTLE_KEYS[row.consumableKey] == true)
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
    self:hideFluidConditionTooltip()
    ADS_InspectionDialog:superClass().onOpen(self)
    self.isDialogOpen = true
end

function ADS_InspectionDialog:onClose()
    self:hideFluidConditionTooltip()
    self.isDialogOpen = false
    self.vehicle = nil
    ADS_InspectionDialog:superClass().onClose(self)
end

-- ----------------------------------------------------------
--                    INSPECTION TOOLTIPS
-- ----------------------------------------------------------

function ADS_InspectionDialog:hideFluidConditionTooltip()
    self.hoveredFluidConditionElement = nil
    self.hoveredFluidConditionKey = nil
    self.hoveredFluidConditionRow = nil
    self.fluidConditionTooltipElapsed = 0
    if self.fluidConditionTooltipBox ~= nil then
        self.fluidConditionTooltipBox:setVisible(false)
    end
end

local function isMouseOverFluidElement(element)
    return element ~= nil and element:getIsVisible()
        and GuiUtils.checkOverlayOverlap(g_lastMousePosX, g_lastMousePosY,
            element.absPosition[1], element.absPosition[2], element.absSize[1], element.absSize[2])
end

local function getHoveredFluidTooltip(cell)
    if cell == nil or cell.adsFluidTooltipRow == nil then
        return nil
    end
    local targets = cell.adsFluidTooltipType == "findings" and FINDING_TOOLTIP_TARGETS or FLUID_TOOLTIP_TARGETS
    for _, entry in ipairs(targets) do
        local element = cell:getAttribute(entry[1])
        if isMouseOverFluidElement(element) then
            return element, entry[2]
        end
    end
    return nil
end

local function formatConsumableServiceHours(consumableKey)
    local hours = ADS_Maintenance.getRecommendedConsumableReplacementIntervalHours(consumableKey)
    if hours == nil then
        return nil
    end
    return string.format("%.1f", hours * ADS_Utils.getServiceIntervalDisplayScale())
end

local function getFluidServiceRecommendation(row)
    local fluidHours = formatConsumableServiceHours(row.consumableKey)
    if fluidHours == nil then
        return g_i18n:getText("ads_inspection_tip_service_unconfigured")
    end
    if row.consumableKey == "coolant" then
        return string.format(g_i18n:getText("ads_inspection_tip_service_coolant"), fluidHours)
    end
    local isMotorOil = row.consumableKey == "motorOil"
    local filterHours = formatConsumableServiceHours(isMotorOil and "oilFilter" or "transmissionHydraulicOilFilter")
    if filterHours == nil then
        return string.format(g_i18n:getText("ads_inspection_tip_service_fluid_only"), fluidHours)
    end
    local textKey = isMotorOil and "ads_inspection_tip_service_motorOil"
        or "ads_inspection_tip_service_transmissionHydraulicOil"
    return string.format(g_i18n:getText(textKey), fluidHours, filterHours)
end

local function getPartServiceRecommendation(row, definition)
    local hours = formatConsumableServiceHours(row.consumableKey)
    if hours == nil then
        local textKey = row.consumableKey == "battery" and "ads_inspection_tip_service_battery"
            or "ads_inspection_tip_service_consumable_unconfigured"
        return g_i18n:getText(textKey)
    end
    local textKey = row.consumableKey == "oilFilter" and "ads_inspection_tip_service_oilFilter" or definition.serviceKey
    return string.format(g_i18n:getText(textKey), hours)
end

local function getGreaseTooltipColor(tier)
    -- Tooltip names use the requested green/blue/violet palette, independently
    -- of the grease cartridge label bands used by the existing chips.
    local badge = ADS_Utils.getTierBadge("consumable", tier)
    return badge ~= nil and badge.color or TEXT_COLOR
end

local function getFluidTooltipParagraphs(row, fluidType, kind)
    local paragraphs = {}
    local paragraphLabels = {}
    local paragraphColors = {}
    local part = PART_TOOLTIPS[row.consumableKey]
    local external = EXTERNAL_TOOLTIP_TARGETS[row.target] == true
    local grease = GREASE_TOOLTIP_TARGETS[row.consumableKey] == true
    if kind == "findings" then
        local textKey = row.hasSuspiciousSymptoms and "ads_inspection_tip_findings_suspicious"
            or "ads_inspection_tip_findings_none"
        for paragraph in g_i18n:getText(textKey):gmatch("[^\r\n]+") do
            table.insert(paragraphs, paragraph)
        end
    elseif row.supported == false then
        table.insert(paragraphs, g_i18n:getText(grease and "ads_inspection_tip_grease_not_applicable"
            or external and "ads_inspection_tip_external_not_applicable" or part ~= nil
            and "ads_inspection_tip_consumable_not_applicable" or "ads_inspection_tip_fluid_not_applicable"))
    elseif grease then
        if kind == "states" then
            table.insert(paragraphs, g_i18n:getText("ads_inspection_tip_intro_grease_states"))
            table.insert(paragraphs, "")
            for _, status in ipairs(GREASE_TOOLTIP_STATUSES) do
                local statusKey = "ads_inspection_status_" .. status
                local label = g_i18n:getText(statusKey)
                table.insert(paragraphs, label .. " — " .. g_i18n:getText("ads_inspection_tip_grease_" .. status))
                paragraphLabels[#paragraphs] = {text = label, color = getStatusColor(statusKey)}
            end
        elseif kind == "tiers" then
            table.insert(paragraphs, g_i18n:getText("ads_inspection_tip_intro_grease_types"))
            table.insert(paragraphs, "")
            for _, tier in ipairs(FLUID_TOOLTIP_TIERS) do
                local suffix = string.lower(tier)
                local label = g_i18n:getText("ads_inspection_tip_grease_name_" .. suffix)
                table.insert(paragraphs, label .. " — " .. g_i18n:getText("ads_inspection_tip_grease_type_" .. suffix))
                paragraphLabels[#paragraphs] = {text = label, color = getGreaseTooltipColor(tier)}
            end
            table.insert(paragraphs, "")
            table.insert(paragraphs, g_i18n:getText("ads_inspection_tip_grease_mixing"))
        else
            for paragraph in g_i18n:getText("ads_inspection_tip_" .. fluidType .. "_info"):gmatch("[^\r\n]+") do
                table.insert(paragraphs, paragraph)
            end
            table.insert(paragraphs, "")
            table.insert(paragraphs, g_i18n:getText("ads_inspection_tip_grease_wear"))
        end
    elseif kind == "hours" or kind == "volume" then
        local textKey = kind == "hours" and part ~= nil and "ads_inspection_tip_consumable_hours"
            or "ads_inspection_tip_" .. kind
        local text = g_i18n:getText(textKey)
        for paragraph in text:gmatch("[^\r\n]+") do
            table.insert(paragraphs, paragraph)
        end
    elseif kind == "level" then
        table.insert(paragraphs, g_i18n:getText("ads_inspection_tip_level_intro"))
        table.insert(paragraphs, "")
        for _, state in ipairs(FLUID_TOOLTIP_LEVEL_STATES) do
            local text = g_i18n:getText(state.key)
            table.insert(paragraphs, text)
            local label = text:match("^(.-) — ")
            if label ~= nil then
                paragraphLabels[#paragraphs] = {text = label, color = state.color}
            end
        end
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText("ads_inspection_tip_level_maximum"))
    elseif kind == "states" and external then
        table.insert(paragraphs, g_i18n:getText("ads_inspection_tip_intro_" .. fluidType .. "_states"))
        table.insert(paragraphs, "")
        for _, status in ipairs(EXTERNAL_TOOLTIP_STATUSES) do
            local statusKey = "ads_inspection_status_" .. status
            local label = g_i18n:getText(statusKey)
            table.insert(paragraphs, label .. " — " .. g_i18n:getText("ads_inspection_tip_" .. fluidType .. "_" .. status))
            paragraphLabels[#paragraphs] = {text = label, color = getStatusColor(statusKey)}
        end
    elseif kind == "states" and part ~= nil then
        table.insert(paragraphs, g_i18n:getText(part.stateIntro))
        table.insert(paragraphs, "")
        for _, state in ipairs(part.states) do
            local label = g_i18n:getText(state[1])
            table.insert(paragraphs, label .. " — " .. g_i18n:getText(state[2]))
            paragraphLabels[#paragraphs] = {text = label, color = getStatusColor(state[1])}
        end
    elseif kind == "states" then
        local introKey = row.consumableKey == "coolant"
            and "ads_inspection_tip_intro_coolant_states" or "ads_inspection_tip_intro_oil_states"
        table.insert(paragraphs, g_i18n:getText(introKey))
        table.insert(paragraphs, "")
        local qualityStatuses = FLUID_QUALITY_STATUSES[row.consumableKey]
        -- Keep the shared row colors together: normal, warnings, then critical states.
        local statuses = {
            "ads_inspection_status_serviceable",
            qualityStatuses[1], "ads_inspection_status_near_minimum",
            qualityStatuses[2], "ads_inspection_status_below_minimum", "ads_inspection_status_absent"
        }
        for _, status in ipairs(statuses) do
            local textKey = FLUID_TOOLTIP_KEYS[status]
            if row.consumableKey == "coolant" and status == "ads_inspection_status_below_minimum" then
                textKey = "ads_inspection_tip_coolant_below_minimum"
            end
            table.insert(paragraphs, g_i18n:getText(status) .. " — " .. g_i18n:getText(textKey))
            paragraphLabels[#paragraphs] = {text = g_i18n:getText(status), color = getStatusColor(status)}
        end
    else
        if kind == "tiers" then
            table.insert(paragraphs, g_i18n:getText(part ~= nil and part.tierIntro or "ads_inspection_tip_intro_tiers"))
            table.insert(paragraphs, "")
        end
        local textType = kind == "tiers" and part ~= nil and part.tierType or fluidType
        local text = g_i18n:getText("ads_inspection_tip_" .. textType .. "_" .. kind)
        local tierIndex = 0
        -- Translation paragraphs are separated explicitly, including the three tier descriptions.
        for paragraph in text:gmatch("[^\r\n]+") do
            table.insert(paragraphs, paragraph)
            if kind == "tiers" then
                tierIndex = tierIndex + 1
                local label = paragraph:match("^(.-) — ")
                local badge = ADS_Utils.getTierBadge("consumable", FLUID_TOOLTIP_TIERS[tierIndex], row.consumableKey)
                if label ~= nil and badge ~= nil then
                    paragraphLabels[#paragraphs] = {text = label, color = badge.color}
                end
            end
        end
        if kind == "info" and external then
            table.insert(paragraphs, "")
            table.insert(paragraphs, string.format(g_i18n:getText("ads_inspection_tip_cleanfix_install"),
                g_i18n:getText("ads_ws_additional_title"), g_i18n:getText("ads_ws_additional_section_upgrades"),
                g_i18n:getText("ads_ws_additional_reversible_cooling_fan_name")))
            table.insert(paragraphs, "")
            table.insert(paragraphs, g_i18n:getText("ads_inspection_tip_cleanfix_use"))
        elseif kind == "info" then
            table.insert(paragraphs, "")
            table.insert(paragraphs, part ~= nil and getPartServiceRecommendation(row, part) or getFluidServiceRecommendation(row))
            table.insert(paragraphs, "")
            table.insert(paragraphs, g_i18n:getText(part ~= nil and part.noteKey or "ads_inspection_tip_service_note"))
            paragraphColors[#paragraphs] = ADS_Utils.COLOR_ORANGE
        end
    end
    return paragraphs, paragraphLabels, paragraphColors
end

-- Intervals and colored grease names stay together as styled spans.
-- Measure each styled run once when opening the popup, with the real GUI font.
local function wrapFluidTooltipEmphasis(text, width, measure)
    local wrapped = {{}}
    local lineWidth = 0
    local pendingSpace = false
    local function measureRun(value, bold)
        measure.textBold = bold
        measure:setText(value)
        return measure:getTextWidth()
    end
    local function appendToken(value, bold, spaceBefore, reservedWidth, color)
        local runs = wrapped[#wrapped]
        local prefix = #runs > 0 and spaceBefore and " " or ""
        local previous = runs[#runs]
        local merge = previous ~= nil and previous.bold == bold and previous.color == color
        local candidate = (merge and previous.text or "") .. prefix .. value
        local candidateWidth = measureRun(candidate, bold)
        local nextWidth = lineWidth - (merge and previous.width or 0) + candidateWidth
        if #runs > 0 and nextWidth + (reservedWidth or 0) > width then
            runs = {}
            wrapped[#wrapped + 1] = runs
            lineWidth = 0
            merge = false
            candidate = value
            candidateWidth = measureRun(candidate, bold)
            nextWidth = candidateWidth
        end
        if merge then
            previous.text, previous.width = candidate, candidateWidth
        else
            runs[#runs + 1] = {text = candidate, bold = bold, color = color, width = candidateWidth}
        end
        lineWidth = nextWidth
        pendingSpace = false
    end
    local function appendPlain(value)
        for whitespace, word in value:gmatch("([ \t\r\n]*)([^ \t\r\n]+)") do
            appendToken(word, false, pendingSpace or whitespace ~= "")
        end
        if value:find("[ \t\r\n]$") ~= nil then
            pendingSpace = true
        end
    end
    local position = 1
    while true do
        local opening = text:find("[b]", position, true)
        local greaseOpening, greaseEnd, tier = text:find("%[g=(%u+)%]", position)
        local color = nil
        local contentStart = opening ~= nil and opening + 3 or nil
        local closingTag = "[/b]"
        if greaseOpening ~= nil and (opening == nil or greaseOpening < opening) then
            opening, contentStart, closingTag = greaseOpening, greaseEnd + 1, "[/g]"
            color = getGreaseTooltipColor(tier)
        end
        if opening == nil then
            appendPlain(text:sub(position))
            break
        end
        local closing = text:find(closingTag, contentStart, true)
        if closing == nil then
            appendPlain(text:sub(position))
            break
        end
        appendPlain(text:sub(position, opening - 1))
        -- A trailing comma or full stop must stay on the same line as the interval.
        local punctuation = text:sub(closing + #closingTag):match("^[,.;:!?]+")
        local reservedWidth = punctuation ~= nil and measureRun(punctuation, false) or 0
        appendToken(text:sub(contentStart, closing - 1), closingTag == "[/b]", pendingSpace, reservedWidth, color)
        position = closing + #closingTag
    end
    measure.textBold = false
    return wrapped
end

function ADS_InspectionDialog:updateFluidConditionTooltip(dt)
    local popup = self.fluidConditionTooltipBox
    if not self.isDialogOpen or popup == nil
        or not g_inputBinding:getShowMouseCursor()
        or g_gui.currentListener == nil or g_gui.currentListener.target ~= self
        or g_lastMousePosX == nil or g_lastMousePosY == nil then
        self:hideFluidConditionTooltip()
        return
    end
    local list = self.technicalFluidsList
    if not isMouseOverFluidElement(list) then
        list = self.filtersList
    end
    if not isMouseOverFluidElement(list) then
        list = self.coolingAndAirList
    end
    if not isMouseOverFluidElement(list) then
        list = self.lubricationList
    end
    if not isMouseOverFluidElement(list) then
        list = self.findingsList
    end
    local cell = isMouseOverFluidElement(list)
        and list:getElementAtScreenPosition(g_lastMousePosX, g_lastMousePosY) or nil
    local element, kind = getHoveredFluidTooltip(cell)
    if element == nil then
        self:hideFluidConditionTooltip()
        return
    end
    local row = cell.adsFluidTooltipRow
    local signature = cell.adsFluidTooltipType .. ":" .. kind .. ":" .. tostring(row.supported)
        .. ":" .. tostring(row.hasSuspiciousSymptoms)
    if self.hoveredFluidConditionElement ~= element or self.hoveredFluidConditionKey ~= signature
        or self.hoveredFluidConditionRow ~= row then
        self:hideFluidConditionTooltip()
        self.hoveredFluidConditionElement = element
        self.hoveredFluidConditionKey = signature
        self.hoveredFluidConditionRow = row
        return
    end
    self.fluidConditionTooltipElapsed = self.fluidConditionTooltipElapsed + dt
    if self.fluidConditionTooltipElapsed < ADS_Config.MAINTENANCE.WORKSHOP.EQUIPMENT_TOOLTIP_DELAY
        or popup:getIsVisible() then
        return
    end

    local measure = self.fluidConditionTooltipLine1
    local width = getNormalizedScreenValues(FLUID_TOOLTIP_WIDTH, 0)
    local padding = GuiUtils.getNormalizedScreenValues("20px 16px")
    local lines = {}
    local lineOffsets = {}
    local lineColors = {}
    local inlineLines = {}
    local coloredLabels = {}
    local paragraphs, paragraphLabels, paragraphColors = getFluidTooltipParagraphs(row, cell.adsFluidTooltipType, kind)
    -- Wrap once when the tooltip opens; measuring text does not belong in the hover loop.
    for paragraphIndex, paragraph in ipairs(paragraphs) do
        local firstLine = #lines + 1
        if paragraph:find("[b]", 1, true) ~= nil or paragraph:find("[g=", 1, true) ~= nil then
            for _, runs in ipairs(wrapFluidTooltipEmphasis(paragraph, width, measure)) do
                local text = {}
                for _, run in ipairs(runs) do text[#text + 1] = run.text end
                lines[#lines + 1] = table.concat(text)
                inlineLines[#lines] = runs
            end
        else
            local line = ""
            measure.textBold = false
            -- Explicit whitespace preserves UTF-8 bytes under Windows character locales.
            for word in paragraph:gmatch("[^ \t\r\n]+") do
                local candidate = line == "" and word or line .. " " .. word
                measure:setText(candidate)
                if line ~= "" and measure:getTextWidth() > width then
                    table.insert(lines, line)
                    line = word
                else
                    line = candidate
                end
            end
            table.insert(lines, line)
        end
        if paragraphColors[paragraphIndex] ~= nil then
            for lineIndex = firstLine, #lines do
                lineColors[lineIndex] = paragraphColors[paragraphIndex]
            end
        end
        local label = paragraphLabels[paragraphIndex]
        if label ~= nil then
            -- Color only status/tier names; explanations and continuation lines stay white.
            measure:setText(label.text)
            lineOffsets[firstLine] = measure:getTextWidth()
            lines[firstLine] = lines[firstLine]:sub(#label.text + 1)
            table.insert(coloredLabels, {text = label.text, color = label.color, line = firstLine})
        end
    end
    local lineHeight = measure.absSize[2]
    -- Header: title row, spacing, two-pixel divider and a gap above the body.
    local _, headerSize = getNormalizedScreenValues(0, 50)
    local popupWidth = width + 2 * padding[1]
    local popupHeight = #lines * lineHeight + 2 * padding[2] + headerSize
    popup:setSize(popupWidth, popupHeight)
    local inset = GuiUtils.getNormalizedScreenValues("2px 2px")
    self.fluidConditionTooltipSurface:setSize(popupWidth - 2 * inset[1], popupHeight - 2 * inset[2])
    local iconSize = GuiUtils.getNormalizedScreenValues("24px 24px")
    local titleSize = GuiUtils.getNormalizedScreenValues("0px 28px")
    local titleGap = getNormalizedScreenValues(12, 0)
    local grease = GREASE_TOOLTIP_TARGETS[row.consumableKey] == true
    local titleKey = grease and kind == "states" and "ads_inspection_tip_title_grease_states"
        or grease and kind == "tiers" and "ads_inspection_tip_title_grease_types"
        or kind == "states" and EXTERNAL_TOOLTIP_TARGETS[row.target] == true
        and "ads_inspection_tip_title_clogging" or kind == "states" and PART_TOOLTIPS[row.consumableKey] ~= nil
        and "ads_inspection_tip_title_consumable_states" or FLUID_TOOLTIP_TITLE_KEYS[kind]
    self.fluidConditionTooltipTitle:setText(g_i18n:getText(titleKey))
    self.fluidConditionTooltipTitle:setSize(width - iconSize[1] - titleGap, titleSize[2])
    self.fluidConditionTooltipTitle:setPosition(padding[1], popupHeight - padding[2] - titleSize[2])
    self.fluidConditionTooltipInfo:setPosition(popupWidth - padding[1] - iconSize[1],
        popupHeight - padding[2] - iconSize[2])
    local _, dividerGap = getNormalizedScreenValues(0, 12)
    self.fluidConditionTooltipDivider:setSize(width, nil)
    self.fluidConditionTooltipDivider:setPosition(padding[1],
        popupHeight - padding[2] - titleSize[2] - dividerGap)
    local inlineRuns = {}
    for index = 1, FLUID_TOOLTIP_LINE_COUNT do
        local textElement = self["fluidConditionTooltipLine" .. index]
        textElement:setVisible(lines[index] ~= nil)
        if lines[index] ~= nil then
            local offset = lineOffsets[index] or 0
            local runs = inlineLines[index]
            local firstRun = runs ~= nil and runs[1] or nil
            textElement.textBold = firstRun ~= nil and firstRun.bold or false
            textElement:setText(firstRun ~= nil and firstRun.text or lines[index])
            local color = firstRun ~= nil and firstRun.color or lineColors[index]
            if color ~= nil then
                textElement:setTextColor(unpack(color))
            else
                textElement:setTextColor(1, 1, 1, 1)
            end
            textElement:setSize(firstRun ~= nil and firstRun.width or width - offset, nil)
            textElement:setPosition(padding[1] + offset, padding[2] + (#lines - index) * lineHeight)
            if runs ~= nil then
                local x = padding[1] + firstRun.width
                for runIndex = 2, #runs do
                    local run = runs[runIndex]
                    inlineRuns[#inlineRuns + 1] = {text = run.text, bold = run.bold,
                        color = run.color, width = run.width, x = x, y = textElement.position[2]}
                    x = x + run.width
                end
            end
        end
    end
    for index = 1, FLUID_TOOLTIP_INLINE_COUNT do
        local textElement = self["fluidConditionTooltipInline" .. index]
        if textElement == nil then
            -- Inline runs are derived from the loaded line template, without XML IDs.
            -- Create once on first use, including dialogs already loaded before a reload.
            textElement = measure:clone(popup, false, true)
            self["fluidConditionTooltipInline" .. index] = textElement
        end
        local run = inlineRuns[index]
        textElement:setVisible(run ~= nil)
        if run ~= nil then
            textElement.textBold = run.bold
            textElement:setText(run.text)
            textElement:setTextColor(unpack(run.color or TEXT_COLOR))
            textElement:setSize(run.width, nil)
            textElement:setPosition(run.x, run.y)
        end
    end
    for index = 1, 6 do
        local textElement = self["fluidConditionTooltipStatus" .. index]
        local label = coloredLabels[index]
        textElement:setVisible(label ~= nil)
        if label ~= nil then
            textElement:setText(label.text)
            textElement:setTextColor(unpack(label.color))
            textElement:setSize(lineOffsets[label.line], nil)
            textElement:setPosition(padding[1], padding[2] + (#lines - label.line) * lineHeight)
        end
    end
    local gap = GuiUtils.getNormalizedScreenValues("0px 6px")[2]
    popup:setAbsolutePosition(math.max(0, math.min(element.absPosition[1], 1 - popup.absSize[1])),
        math.max(0, math.min(element.absPosition[2] + element.absSize[2] + gap, 1 - popup.absSize[2])))
    popup:setVisible(true)
end

function ADS_InspectionDialog:update(dt)
    ADS_InspectionDialog:superClass().update(self, dt)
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

--- Parts menu of the inspected vehicle, opened above this dialog.
function ADS_InspectionDialog:onClickParts()
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.showServiceRefusal(self.vehicle) then return end
    if self.vehicle ~= nil and ADS_PartsDialog ~= nil then
        ADS_PartsDialog.show(self.vehicle)
    end
end

function ADS_InspectionDialog:onClickMobileWorkshop()
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.showServiceRefusal(self.vehicle) then return end
    local vehicle = self.vehicle
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil then
        return
    end

    self:close()
    ADS_WorkshopDialog.show(vehicle, AdvancedDamageSystem.WORKSHOP.MOBILE, nil, {callOut = true})
end

function ADS_InspectionDialog:onClickSelfRepair()
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.showServiceRefusal(self.vehicle) then return end
    local vehicle = self.vehicle
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil then
        return
    end

    self:close()
    ADS_WorkshopDialog.show(vehicle, AdvancedDamageSystem.WORKSHOP.PLAYER)
end

function ADS_InspectionDialog:onClickDrain(button)
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.showServiceRefusal(self.vehicle) then return end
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

    self:close()
    ADS_ConsumablePack.requestDismantleToHand(vehicle, consumableKey)
end

-- Shared consumable help for pre-shift inspection, Maintenance and Overview,
-- plus workshop types, executor, component purpose, readings, states, classes, warranty and procedure help.
-- Both dialogs use the same localized content, configured service intervals,
-- colored names, inline section headings and bold hour spans. Callers supply their lists/hover targets;
-- each dialog supplies its existing status palette for its own state help.
-- Consumable descriptions include the drain or removal method for the vehicle.
-- Text types follow the circuit: the shared UTTO reads as hydraulicOil or
-- transmissionOil, the HVLP oil of separate work hydraulics as hvlpOil.
-- Harvester grease help follows the serviced component and header chain role.
-- Header reservoirs can require UTTO even with an independent hydraulic circuit.
-- Mower lift cylinders share the header rod-motion and supply-oil wear rules.
-- Mower frame help distinguishes running the drive from transporting a cracked frame.
ADS_ConsumableTooltip = ADS_ConsumableTooltip or {}
local M = ADS_ConsumableTooltip

-- ====================================================================
-- PRESENTATION AND CONTENT
-- ====================================================================

local BAR_COLOR_OK = {0.4878, 0.7893, 0.0564, 1.0}
local BAR_COLOR_WARN = {0.96, 0.68, 0.16, 1.0}
local BAR_COLOR_SEVERE = {0.95, 0.43, 0.10, 1.0}
local BAR_COLOR_CRITICAL = {0.88, 0.18, 0.10, 1.0}
local BAR_COLOR_DISABLED = {0.20, 0.20, 0.20, 1.0}
local TEXT_COLOR = {0.8513, 0.8513, 0.8513, 1.0}
local WHITE_TEXT_COLOR = {1, 1, 1, 1}
local MUTED_TEXT_COLOR = {0.40, 0.40, 0.40, 1.0}
M.COLORS = {
    OK = BAR_COLOR_OK, WARN = BAR_COLOR_WARN, SEVERE = BAR_COLOR_SEVERE,
    CRITICAL = BAR_COLOR_CRITICAL, DISABLED = BAR_COLOR_DISABLED,
    TEXT = TEXT_COLOR, MUTED = MUTED_TEXT_COLOR
}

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
local FLUID_TOOLTIP_STATUS_COUNT = 8
-- Reserve inline runs for bold intervals and colored grease names in prose.
local FLUID_TOOLTIP_INLINE_COUNT = 12
local FLUID_TOOLTIP_WIDTH = 600
local FLUID_TOOLTIP_TIERS = {"LIZARD", "ORIGINAL", "PREMIUM"}
local COMPONENT_TOOLTIP_TIERS = {"USED", "AFTERMARKET", "OEM", "PREMIUM"}
local WORKSHOP_TOOLTIP_TYPES = {"DEALER", "MOBILE", "OWN", "OWN_MOBILE", "PLAYER"}
local COMPONENT_INFO_TOOLTIP_TARGETS = {
    radiator = true, coolantPump = true, thermostat = true, coolingFanDrive = true, alternator = true,
    starterMotor = true, glowPlugSet = true, intakeAirHeater = true, engineControlUnit = true,
    engineWiringHarness = true, dryClutchPack = true,
    powershiftClutchPack = true, torqueConverter = true, cvtVariator = true, manualGearSet = true,
    powershiftGearSet = true, automaticGearSet = true, transmissionHydraulicControl = true,
    differentialFinalDrive = true, finalReductionSet = true, ptoClutch = true, ptoDriveShaft = true,
    brakeMechanisms = true, steeringMechanism = true, frontDriveAxle = true, trackTensioner = true,
    harvestDrive = true, threshingSeparationUnit = true, unloadingAuger = true,
    forageChoppingUnit = true, forageDischargeUnit = true, rootCropCleaningUnit = true,
    vegetableHarvestingUnit = true, sugarcaneChoppingUnit = true, vineShakingUnit = true, cottonPickingUnit = true,
    hopperUnloadingMechanism = true, unloadingConveyor = true, cottonModuleHandlingUnit = true,
    cylinderPistonCranktrain = true, cylinderHeadValveTrain = true, turbocharger = true, engineOilPump = true,
    highPressureFuelPump = true, injectorSet = true,
    plowShares = true, subsoilerShanks = true, cultivatorTines = true, harrowDiscs = true,
    rollerDrums = true, implementToolBearings = true, implementHydraulicCylinders = true,
    implementHydraulicHoses = true, implementFrame = true, implementRunningGear = true,
    mowerDrive = true, mowerBar = true, mowerKnife = true, mowerMerger = true,
    mowerSuspension = true, mowerConditioner = true,
    headerDrive = true, headerKnife = true, headerCorn = true, headerDiscs = true,
    headerBar = true, headerSaws = true, headerPickup = true, headerFeed = true
}
local MOWER_COMPONENT_SECTIONS = {
    implementHydraulicCylinders = {activity = "header_activity", factors = "header_factors"},
    implementFrame = {activity = "mower_activity", factors = "header_factors",
        failure = "mower_failure", service = "header_service"}
}
local COMPONENT_TOOLTIP_STATUSES = {"noVisibleDefects", "normal", "attention", "preventiveRepair",
    "replacement", "fault", "defect", "notInspected"}
local COMPONENT_METRIC_TOOLTIP_KEYS = {
    componentResource = "ads_ws_tip_component_resource",
    componentEfficiency = "ads_ws_tip_component_efficiency",
    componentStress = "ads_ws_tip_component_stress"
}
local FLUID_TOOLTIP_LEVEL_STATES = {
    {key = "ads_inspection_tip_level_green", color = BAR_COLOR_OK},
    {key = "ads_inspection_tip_level_yellow", color = BAR_COLOR_WARN},
    {key = "ads_inspection_tip_level_red", color = BAR_COLOR_CRITICAL}
}
local FLUID_TOOLTIP_TITLE_KEYS = {
    info = "ads_inspection_tip_title_info",
    states = "ads_inspection_tip_title_states",
    maintenanceStates = "ads_inspection_tip_title_states",
    maintenanceQuality = "ads_ws_detail_quality",
    maintenanceLevel = "ads_inspection_tip_title_level",
    maintenanceFilterCondition = "ads_ws_tip_title_filter_states",
    maintenanceGreaseLevel = "ads_ws_tip_title_grease_level",
    maintenanceFastenersLevel = "ads_ws_tip_title_fasteners_level",
    maintenanceBatteryCondition = "ads_ws_tip_title_battery_states",
    maintenanceBatteryCharge = "ads_ws_tip_title_battery_charge",
    replaceBattery = "ads_ws_tip_title_replace_battery",
    lubricate = "ads_ws_tip_title_grease_action",
    tightenFasteners = "ads_ws_tip_title_tighten_fasteners",
    replaceFilter = "ads_ws_tip_title_replace_filter",
    topUp = "ads_ws_tip_title_top_up",
    replaceFluid = "ads_ws_tip_title_replace_fluid",
    tiers = "ads_inspection_tip_title_tiers",
    componentTiers = "ads_ws_tip_title_component_tiers",
    componentStates = "ads_ws_tip_title_component_states",
    componentResource = "ads_ws_detail_resource",
    componentEfficiency = "ads_ws_detail_efficiency",
    componentStress = "ads_ws_tip_title_component_stress",
    componentWarranty = "ads_ws_tip_title_component_warranty",
    hours = "ads_inspection_tip_title_hours",
    level = "ads_inspection_tip_title_level",
    drain = "ads_inspection_action_drain",
    remove = "ads_inspection_action_remove",
    findings = "ads_inspection_tip_title_findings",
    workshopType = "ads_ws_workshop_type_overline",
    executor = "ads_ws_executor"
}
local FLUID_TOOLTIP_TARGETS = {
    {"tierBadgeText", "tiers"}, {"tierBadge", "tiers"},
    {"inspectionCondition", "states"},
    {"inspectionHoursAction", "hours"},
    {"inspectionLevelContainer", "level"},
    {"inspectionVolumeSurface", "level"},
    {"inspectionDrainAction", "drain"}, {"inspectionRemoveAction", "remove"},
    {"inspectionIcon", "info"}, {"inspectionTitle", "info"}
}
local FINDING_TOOLTIP_TARGETS = {{"findingIcon", "findings"}, {"findingText", "findings"}}
local FLUID_QUALITY_STATUSES = {
    motorOil = {"ads_inspection_status_oil_darkened", "ads_inspection_status_oil_degraded"},
    gearOil = {"ads_inspection_status_oil_darkened", "ads_inspection_status_oil_degraded"},
    transmissionHydraulicOil = {"ads_inspection_status_hydraulic_fluid_cloudy", "ads_inspection_status_hydraulic_fluid_contaminated"},
    hydraulicOil = {"ads_inspection_status_hydraulic_fluid_cloudy", "ads_inspection_status_hydraulic_fluid_contaminated"},
    coolant = {"ads_inspection_status_coolant_inhibitors_low", "ads_inspection_status_coolant_depleted"}
}
local MAINTENANCE_FLUID_STATUSES = {"normal", "attention", "topUp", "replace", "unknown"}
local MAINTENANCE_FILTER_STATUSES = {"normal", "attention", "replace", "dismantled", "unknown"}
local MAINTENANCE_GREASE_STATUSES = {"normal", "attention", "lubricate", "unknown"}
local MAINTENANCE_FASTENERS_STATUSES = {"normal", "attention", "tighten", "unknown"}
local MAINTENANCE_BATTERY_STATUSES = {"normal", "attention", "replace", "dismantled", "unknown"}
local MAINTENANCE_TOOLTIP_KINDS = {
    maintenanceStates = true, maintenanceQuality = true, maintenanceLevel = true, maintenanceFilterCondition = true,
    maintenanceGreaseLevel = true, maintenanceFastenersLevel = true,
    maintenanceBatteryCondition = true, maintenanceBatteryCharge = true,
    topUp = true, replaceFluid = true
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
    states = {
        {"ads_inspection_status_requires_disassembly", "ads_inspection_tip_filter_disassembly"},
        {"ads_inspection_status_dismantled", "ads_inspection_tip_internalFilter_dismantled"}
    }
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
    hydraulicOilFilter = INTERNAL_FILTER_TOOLTIP,
    battery = BATTERY_TOOLTIP
}
local EXTERNAL_TOOLTIP_STATUSES = {"clean", "slightly_dirty", "dirty", "critically_clogged"}
local EXTERNAL_TOOLTIP_TARGETS = {radiator = true, airIntake = true}
local GREASE_TOOLTIP_TARGETS = {
    workUnitLubrication = true, chassisLubrication = true, loaderLubrication = true, hitchLubrication = true, ptoLubrication = true,
    harvestDriveLubrication = true, harvestProcessingLubrication = true, harvestUnloadingLubrication = true,
    implementJointLubrication = true, implementBearingLubrication = true, implementChainLubrication = true
}
local GREASE_TOOLTIP_STATUSES = {"lubricated", "lubricant_low", "lubrication_required"}
local CHAIN_OIL_MAINTENANCE_STATES = {
    normal = "lubricated", attention = "lubricant_low", lubricate = "lubrication_required", unknown = "unknown"
}
local FASTENERS_TOOLTIP_TARGETS = {
    implementFasteners = true
}
local FASTENERS_TOOLTIP_STATUSES = {"fasteners_tight", "fasteners_slightly_loose", "fasteners_loose"}
function M.isConsumable(consumableKey)
    return FLUID_QUALITY_STATUSES[consumableKey] ~= nil or PART_TOOLTIPS[consumableKey] ~= nil
        or GREASE_TOOLTIP_TARGETS[consumableKey] == true
        or FASTENERS_TOOLTIP_TARGETS[consumableKey] == true
end

-- Text type of a consumable row: the shared UTTO reads as "hydraulicOil" /
-- "transmissionOil", so the HVLP oil of separate hydraulics is "hvlpOil".
-- Its filter keeps the generic "hydraulicOilFilter" texts.
function M.getType(vehicle, consumableKey)
    local fluidType = consumableKey
    if fluidType == "hydraulicOil" then
        fluidType = ADS_Headers ~= nil and ADS_Headers.getProfile(vehicle) ~= nil and "headerHydraulicOil" or "hvlpOil"
    elseif fluidType == "transmissionHydraulicOil" then
        local nameKey = ADS_Consumables.getConsumableNameKey(vehicle,
            fluidType, "ads_inspection_hydraulic_fluid")
        fluidType = nameKey == "ads_inspection_transmission_fluid" and "transmissionOil" or "hydraulicOil"
    elseif fluidType == "transmissionHydraulicOilFilter" then
        local nameKey = ADS_Consumables.getConsumableNameKey(vehicle,
            fluidType, "ads_ws_consumable_transmission_hydraulic_filter")
        fluidType = nameKey == "ads_ws_consumable_transmission_filter" and "transmissionOilFilter" or "hydraulicOilFilter"
    end
    return fluidType
end

function M.hide(self)
    self.fluidConditionTooltipWarning = nil
    self.hoveredFluidConditionElement = nil
    self.hoveredFluidConditionKey = nil
    self.hoveredFluidConditionRow = nil
    self.fluidConditionTooltipElapsed = 0
    if self.fluidConditionTooltipBox ~= nil then
        self.fluidConditionTooltipBox:setVisible(false)
    end
end

local function isMouseOverFluidElement(element)
    if element == nil then return false end
    local parent = element
    while parent ~= nil do
        if not parent:getIsVisible() then return false end
        parent = parent.parent
    end
    return GuiUtils.checkOverlayOverlap(g_lastMousePosX, g_lastMousePosY,
        element.absPosition[1], element.absPosition[2], element.absSize[1], element.absSize[2])
end

local function getHoveredFluidTooltip(cell, targets)
    if cell == nil or cell.adsFluidTooltipRow == nil then
        return nil
    end
    targets = targets or (cell.adsFluidTooltipType == "findings" and FINDING_TOOLTIP_TARGETS or FLUID_TOOLTIP_TARGETS)
    for _, entry in ipairs(targets) do
        local element = cell:getAttribute(entry[1])
        local kind = entry[2]
        if type(kind) == "function" then kind = kind(cell, element, entry[3]) end
        local applicable = not MAINTENANCE_TOOLTIP_KINDS[kind]
            or FLUID_QUALITY_STATUSES[cell.adsFluidTooltipRow.consumableKey] ~= nil
            or (kind == "maintenanceStates" and PART_TOOLTIPS[cell.adsFluidTooltipRow.consumableKey] ~= nil)
            or (kind == "maintenanceStates" and GREASE_TOOLTIP_TARGETS[cell.adsFluidTooltipRow.consumableKey] == true)
            or (kind == "maintenanceStates" and FASTENERS_TOOLTIP_TARGETS[cell.adsFluidTooltipRow.consumableKey] == true)
        if COMPONENT_METRIC_TOOLTIP_KEYS[kind] ~= nil or kind == "componentWarranty" then
            applicable = cell.adsFluidTooltipType == "procedure" and cell.adsFluidTooltipRow.componentId ~= nil
        elseif kind == "maintenanceFilterCondition" then
            local part = PART_TOOLTIPS[cell.adsFluidTooltipRow.consumableKey]
            applicable = part == AIR_FILTER_TOOLTIP or part == INTERNAL_FILTER_TOOLTIP
        elseif kind == "maintenanceGreaseLevel" then
            applicable = GREASE_TOOLTIP_TARGETS[cell.adsFluidTooltipRow.consumableKey] == true
        elseif kind == "maintenanceFastenersLevel" then
            applicable = FASTENERS_TOOLTIP_TARGETS[cell.adsFluidTooltipRow.consumableKey] == true
        elseif kind == "maintenanceBatteryCondition" or kind == "maintenanceBatteryCharge" then
            applicable = cell.adsFluidTooltipRow.consumableKey == "battery"
        elseif cell.adsFluidTooltipType == "procedure" then
            if kind == "info" and COMPONENT_INFO_TOOLTIP_TARGETS[cell.adsFluidTooltipRow.componentId] then
                kind, applicable = "componentInfo", true
            elseif kind == "tiers" and cell.adsFluidTooltipRow.componentId ~= nil then
                kind, applicable = "componentTiers", true
            elseif kind == "maintenanceStates" and cell.adsFluidTooltipRow.componentId ~= nil then
                kind, applicable = "componentStates", true
            else
                applicable = type(kind) == "string" and (kind:match("^action:") ~= nil or kind:match("^card:") ~= nil)
            end
        end
        if kind ~= nil and applicable and isMouseOverFluidElement(element) then
            return kind == "workshopType" and cell:getAttribute("workshopTypeIcon") or element, kind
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
    local filterKey = isMotorOil and "oilFilter"
        or row.consumableKey == "hydraulicOil" and "hydraulicOilFilter" or "transmissionHydraulicOilFilter"
    local filterHours
    if row.consumableKey ~= "gearOil" and (row.owner == nil
        or ADS_Consumables.isConsumableApplicable(row.owner, filterKey)) then
        filterHours = formatConsumableServiceHours(filterKey)
    end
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

local function getMowerInfo(vehicle, key)
    if ADS_Mowers and ADS_Mowers.getProfile(vehicle) and (key == "workUnitLubrication"
        or key == "implementJointLubrication" or key == "implementBearingLubrication"
        or key == "implementFasteners" or key == "implementChainLubrication") then
        return g_i18n:getText("ads_inspection_tip_mower_" .. key .. "_info")
    end
end

local function getChainLubricationInfo(vehicle)
    local mowerInfo = getMowerInfo(vehicle, "implementChainLubrication")
    if mowerInfo then return mowerInfo end
    local header = ADS_Headers ~= nil and ADS_Headers.getProfile(vehicle) or nil
    local textKey = header == nil and "ads_inspection_tip_implementChainLubrication_info"
        or header.chainDrive and "ads_inspection_tip_headerDriveChain_info"
        or "ads_inspection_tip_headerFeedChain_info"
    return g_i18n:getText(textKey)
end

local function getHarvestLubricationInfo(vehicle, key)
    if ADS_Consumables.getHarvestLubricationComponent == nil then return nil end
    local componentId = ADS_Consumables.getHarvestLubricationComponent(vehicle, key)
    if componentId == nil then return nil end
    local textKey = "ads_inspection_tip_" .. componentId .. "_lubrication_info"
    if g_i18n.hasText == nil or g_i18n:hasText(textKey) then
        return g_i18n:getText(textKey)
    end
    return g_i18n:getText("ads_ws_tip_grease_level")
end

local function appendHarvestGreaseMixture(paragraphs, vehicle, key)
    local shares = ADS_Consumables.getGreaseShares(vehicle, {key})
    local types = {}
    for _, tier in ipairs(FLUID_TOOLTIP_TIERS) do
        if shares[tier] >= 0.005 then
            types[#types + 1] = "[g=" .. tier .. "]"
                .. g_i18n:getText("ads_grease_type_" .. string.lower(tier)) .. "[/g]"
        end
    end
    if #types > 1 then
        paragraphs[#paragraphs + 1] = ""
        paragraphs[#paragraphs + 1] = table.concat(types, " / ")
    end
end

local function appendServiceInstructions(paragraphs, row, part, vehicle)
    local key = row.consumableKey
    local name = row.title or row.name
    local heading, instruction, shortcut
    if part ~= nil then
        heading = "ads_consumable_help_remove_title"
        shortcut = string.format(g_i18n:getText("ads_consumable_help_remove_shortcut"),
            g_i18n:getText("ads_inspection_action_remove"))
        if part == INTERNAL_FILTER_TOOLTIP then
            instruction = string.format(g_i18n:getText("ads_consumable_help_remove_pliers"),
                name, g_i18n:getText("ads_field_filter_remove"))
        else
            instruction = string.format(g_i18n:getText("ads_consumable_help_remove_hand"),
                g_i18n:getText("ads_service_points_dismantle_parts"), name)
        end
        instruction = g_i18n:getText("ads_consumable_help_remove_safety") .. " " .. instruction
    else
        heading = "ads_consumable_help_drain_title"
        shortcut = string.format(g_i18n:getText("ads_consumable_help_drain_shortcut"),
            g_i18n:getText("ads_inspection_action_drain"))
        if ADS_ServicePoints == nil or ADS_ServicePoints.getDrainOffset(vehicle, key) == nil then
            instruction = g_i18n:getText("ads_consumable_help_drain_unavailable")
        elseif ADS_DrainHose ~= nil and ADS_DrainHose.hasHose(vehicle, key) then
            local attachedHeader = ADS_Headers ~= nil and ADS_Headers.getCombine(vehicle) ~= nil
            local actionKey = attachedHeader and "ads_vs_header_drain_hoses" or "ads_drain_hoses"
            instruction = string.format(g_i18n:getText("ads_consumable_help_drain_hose"),
                g_i18n:getText(actionKey), name)
        else
            instruction = string.format(g_i18n:getText("ads_consumable_help_drain_plug"), name)
        end
    end

    table.insert(paragraphs, "")
    table.insert(paragraphs, "[h]" .. g_i18n:getText(heading) .. "[/h] " .. instruction)
    if ADS_Config.isSimplifiedServiceEnabled() then
        table.insert(paragraphs, shortcut)
    end
end

local function getFluidTooltipParagraphs(row, fluidType, kind, getStatusColor, vehicle)
    local paragraphs = {}
    local paragraphLabels = {}
    local paragraphColors = {}
    local part = PART_TOOLTIPS[row.consumableKey]
    local external = EXTERNAL_TOOLTIP_TARGETS[row.target] == true
    local grease = GREASE_TOOLTIP_TARGETS[row.consumableKey] == true
    local chainOil = row.consumableKey == "implementChainLubrication"
    local fasteners = FASTENERS_TOOLTIP_TARGETS[row.consumableKey] == true
    if kind == "executor" then
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_executor_intro"))
        for _, option in ipairs({"me", "staff"}) do
            table.insert(paragraphs, "")
            table.insert(paragraphs, "[h]" .. g_i18n:getText("ads_ws_executor_" .. option) .. ":[/h] "
                .. g_i18n:getText("ads_ws_tip_executor_" .. option))
        end
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_executor_change"))
        paragraphColors[#paragraphs] = ADS_Utils.COLOR_ORANGE
    elseif kind == "workshopType" then
        local definition = ADS_Workshop.getType(row.workshopType)
        local name = definition ~= nil and ("[w=" .. definition.key .. "]"
            .. g_i18n:getText(definition.titleKey) .. "[/w]") or row.name
        table.insert(paragraphs, string.format(g_i18n:getText("ads_ws_tip_workshop_type_current"), name))
        for _, badge in ipairs(row.badges or {}) do
            table.insert(paragraphs, "- " .. badge.text)
            paragraphColors[#paragraphs] = badge.color
        end
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_workshop_type_intro"))
        table.insert(paragraphs, "")
        for _, key in ipairs(WORKSHOP_TOOLTIP_TYPES) do
            local workshop = ADS_Workshop.getType(key)
            if workshop ~= nil then
                table.insert(paragraphs, "[w=" .. key .. "]" .. g_i18n:getText(workshop.titleKey)
                    .. "[/w] — " .. g_i18n:getText("ads_ws_tip_workshop_type_" .. key:lower()))
            end
        end
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_workshop_type_change"))
        paragraphColors[#paragraphs] = ADS_Utils.COLOR_ORANGE
    elseif kind == "findings" then
        local prefix = row.isImplement and "ads_inspection_tip_implement_findings_" or "ads_inspection_tip_findings_"
        local textKey = prefix .. (row.hasSuspiciousSymptoms and "suspicious" or "none")
        for paragraph in g_i18n:getText(textKey):gmatch("[^\r\n]+") do
            table.insert(paragraphs, paragraph)
        end
    elseif kind == "componentInfo" then
        local componentId = row.componentId
        local prefix = "ads_ws_tip_component_" .. componentId .. "_"
        if ADS_Headers ~= nil and ADS_Headers.getProfile(vehicle) ~= nil
            and (componentId == "implementFrame" or componentId == "implementHydraulicCylinders"
                or componentId == "implementHydraulicHoses") then
            prefix = prefix .. "header_"
        end
        local function addSection(section, text)
            local heading = g_i18n:getText("ads_ws_tip_component_section_" .. section)
            table.insert(paragraphs, "[h]" .. heading .. ":[/h] " .. text)
        end
        addSection("purpose", g_i18n:getText(prefix .. "purpose"))
        local hours = ADS_Components.getComponentNominalLifeHours(componentId)
        local nominalLife = hours ~= nil and hours * ADS_Utils.getServiceIntervalDisplayScale()
            or ADS_Components.getComponentNominalLifeCycles(componentId)
        if nominalLife ~= nil then
            local displayLife = string.format("%.1f", nominalLife):gsub("%.0$", "")
            table.insert(paragraphs, "")
            addSection("life", string.format(g_i18n:getText(prefix .. "life"), displayLife))
        end
        local definition = ADS_Components.getComponentDefinition(componentId)
        local passive = ADS_Config.COMPONENTS.PASSIVE_WEAR_ENABLED == true
            and (tonumber(definition ~= nil and definition.passiveWear) or 0) > 0
        local cvtHydraulicControl = componentId == "transmissionHydraulicControl"
            and ADS_Components.isApplicable(vehicle, ADS_Components.APPLICABILITY.CVT_TRANSMISSION)
        local directConveyor = componentId == "unloadingConveyor"
            and ADS_Components.isApplicable(vehicle, ADS_Components.APPLICABILITY.DIRECT_HARVEST_CONVEYOR)
        local mowerSections = MOWER_COMPONENT_SECTIONS[componentId]
        if mowerSections and (ADS_Mowers == nil or ADS_Mowers.getProfile(vehicle) == nil) then
            mowerSections = nil
        end
        local harvestYieldLoss = false
        for _, effect in ipairs(definition ~= nil and definition.wearEffects or {}) do
            if effect.id == "YIELD_REDUCTION_MODIFIER"
                and effect.applicability == ADS_Components.APPLICABILITY.FINITE_HARVEST_HOPPER then
                harvestYieldLoss = ADS_Components.isApplicable(vehicle, effect.applicability)
                break
            end
        end
        for _, suffix in ipairs({"activity", passive and "passive" or "no_passive", "factors", "wear", "failure", "service"}) do
            local textSuffix = suffix
            if mowerSections and mowerSections[suffix] then
                textSuffix = mowerSections[suffix]
            elseif directConveyor and (suffix == "activity" or suffix == "wear" or suffix == "failure") then
                textSuffix = suffix .. "_direct"
            elseif suffix == "wear" or suffix == "failure" then
                textSuffix = cvtHydraulicControl and suffix .. "_cvt"
                    or harvestYieldLoss and suffix .. "_hopper" or suffix
            end
            table.insert(paragraphs, "")
            addSection(suffix == "no_passive" and "passive" or suffix, g_i18n:getText(prefix .. textSuffix))
        end
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_component_life_warning"))
        paragraphColors[#paragraphs] = ADS_Utils.COLOR_ORANGE
    elseif kind == "componentWarranty" then
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_component_warranty"))
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_component_warranty_scope"))
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_component_warranty_term"))
    elseif COMPONENT_METRIC_TOOLTIP_KEYS[kind] ~= nil then
        table.insert(paragraphs, g_i18n:getText(COMPONENT_METRIC_TOOLTIP_KEYS[kind]))
        if kind == "componentStress" and (tonumber(ADS_Config.COMPONENTS.STRESS_RECOVERY_RATE) or 0) <= 0 then
            table.insert(paragraphs, g_i18n:getText("ads_ws_tip_component_stress_no_recovery"))
        end
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_component_measurement_depth"))
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_component_measurement_confirmation"))
    elseif kind == "componentStates" then
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_component_states_intro"))
        table.insert(paragraphs, "")
        for _, status in ipairs(COMPONENT_TOOLTIP_STATUSES) do
            local color, label = getStatusColor(status, "component")
            table.insert(paragraphs, label .. " — " .. g_i18n:getText("ads_ws_tip_component_state_" .. status))
            paragraphLabels[#paragraphs] = {text = label, color = color}
        end
    elseif kind == "componentTiers" then
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_component_tiers_intro"))
        table.insert(paragraphs, "")
        for _, tier in ipairs(COMPONENT_TOOLTIP_TIERS) do
            local badge = ADS_Utils.getTierBadge("component", tier)
            table.insert(paragraphs, badge.text .. " — "
                .. g_i18n:getText("ads_ws_tip_component_tier_" .. string.lower(tier)))
            paragraphLabels[#paragraphs] = {text = badge.text, color = badge.color}
        end
    elseif row.supported == false then
        table.insert(paragraphs, g_i18n:getText(grease and "ads_inspection_tip_grease_not_applicable"
            or external and "ads_inspection_tip_external_not_applicable" or part ~= nil
            and "ads_inspection_tip_consumable_not_applicable" or "ads_inspection_tip_fluid_not_applicable"))
    elseif kind == "maintenanceBatteryCondition" or kind == "maintenanceBatteryCharge" or kind == "replaceBattery" then
        local parameter = kind == "maintenanceBatteryCondition" and "condition"
            or kind == "maintenanceBatteryCharge" and "charge" or "replace"
        for paragraph in g_i18n:getText("ads_ws_tip_battery_" .. parameter):gmatch("[^\r\n]+") do
            table.insert(paragraphs, paragraph)
        end
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText(parameter == "replace"
            and "ads_ws_tip_fluid_action_note" or "ads_ws_tip_battery_measurement"))
    elseif kind == "maintenanceGreaseLevel" or kind == "lubricate" then
        local key = kind == "lubricate" and "ads_ws_tip_grease_action" or "ads_ws_tip_grease_level"
        if chainOil then
            key = kind == "lubricate" and "ads_chain_oil_service" or "ads_chain_oil_level"
        end
        for paragraph in g_i18n:getText(key):gmatch("[^\r\n]+") do
            table.insert(paragraphs, paragraph)
        end
        if kind == "lubricate" then
            local harvestInfo = chainOil and getChainLubricationInfo(vehicle)
                or getHarvestLubricationInfo(vehicle, row.consumableKey)
            if harvestInfo ~= nil then
                table.insert(paragraphs, "")
                for paragraph in harvestInfo:gmatch("[^\r\n]+") do
                    table.insert(paragraphs, paragraph)
                end
            end
            if not chainOil then
                table.insert(paragraphs, "")
                table.insert(paragraphs, g_i18n:getText("ads_ws_tip_grease_selection"))
            end
            table.insert(paragraphs, "")
            table.insert(paragraphs, g_i18n:getText("ads_ws_tip_fluid_action_note"))
        end
    elseif kind == "maintenanceFastenersLevel" or kind == "tightenFasteners" then
        local key = kind == "tightenFasteners" and "ads_ws_tip_fasteners_action" or "ads_ws_tip_fasteners_level"
        for paragraph in g_i18n:getText(key):gmatch("[^\r\n]+") do
            table.insert(paragraphs, paragraph)
        end
        if kind == "tightenFasteners" then
            table.insert(paragraphs, "")
            table.insert(paragraphs, g_i18n:getText("ads_ws_tip_fluid_action_note"))
        end
    elseif kind == "maintenanceFilterCondition" then
        for paragraph in g_i18n:getText("ads_ws_tip_filter_condition"):gmatch("[^\r\n]+") do
            table.insert(paragraphs, paragraph)
        end
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_fluid_reading_note"))
    elseif kind == "replaceFilter" then
        for paragraph in g_i18n:getText("ads_ws_tip_filter_replace"):gmatch("[^\r\n]+") do
            table.insert(paragraphs, paragraph)
        end
        if part == AIR_FILTER_TOOLTIP then
            table.insert(paragraphs, "")
            table.insert(paragraphs, g_i18n:getText("ads_ws_tip_filter_replace_used_air"))
        end
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_fluid_action_note"))
    elseif kind == "maintenanceQuality" or kind == "maintenanceLevel" then
        local parameter = kind == "maintenanceQuality" and "quality" or "level"
        for paragraph in g_i18n:getText("ads_ws_tip_fluid_" .. parameter):gmatch("[^\r\n]+") do
            table.insert(paragraphs, paragraph)
        end
        table.insert(paragraphs, "")
        local fluid = row.consumableKey == "coolant" and "coolant" or "oil"
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_" .. fluid .. "_" .. parameter .. "_effect"))
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_fluid_reading_note"))
    elseif kind == "topUp" or kind == "replaceFluid" then
        local action = kind == "topUp" and "top_up" or "replace"
        for paragraph in g_i18n:getText("ads_ws_tip_fluid_" .. action):gmatch("[^\r\n]+") do
            table.insert(paragraphs, paragraph)
        end
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_fluid_action_note"))
    elseif kind == "maintenanceStates" and part == BATTERY_TOOLTIP then
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_battery_states_intro"))
        table.insert(paragraphs, "")
        for _, status in ipairs(MAINTENANCE_BATTERY_STATUSES) do
            local color, label = getStatusColor(status)
            table.insert(paragraphs, label .. " — " .. g_i18n:getText("ads_ws_tip_battery_state_" .. status))
            paragraphLabels[#paragraphs] = {text = label, color = color}
        end
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_fluid_reading_note"))
    elseif kind == "maintenanceStates" and grease then
        table.insert(paragraphs, g_i18n:getText(chainOil and "ads_chain_oil_level" or "ads_ws_tip_grease_states_intro"))
        table.insert(paragraphs, "")
        for _, status in ipairs(MAINTENANCE_GREASE_STATUSES) do
            local color, label = getStatusColor(status)
            local textKey = chainOil and ("ads_chain_oil_state_" .. CHAIN_OIL_MAINTENANCE_STATES[status])
                or ("ads_ws_tip_grease_state_" .. status)
            table.insert(paragraphs, label .. " — " .. g_i18n:getText(textKey))
            paragraphLabels[#paragraphs] = {text = label, color = color}
        end
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_fluid_reading_note"))
    elseif kind == "maintenanceStates" and fasteners then
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_fasteners_states_intro"))
        table.insert(paragraphs, "")
        for _, status in ipairs(MAINTENANCE_FASTENERS_STATUSES) do
            local color, label = getStatusColor(status)
            table.insert(paragraphs, label .. " — " .. g_i18n:getText("ads_ws_tip_fasteners_state_" .. status))
            paragraphLabels[#paragraphs] = {text = label, color = color}
        end
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_fluid_reading_note"))
    elseif kind == "maintenanceStates" and part ~= nil then
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_filter_states_intro"))
        table.insert(paragraphs, "")
        -- Every filter can be removed: the air filter by hand, the others with the filter pliers.
        for _, statusKind in ipairs(MAINTENANCE_FILTER_STATUSES) do
            local color, label = getStatusColor(statusKind)
            table.insert(paragraphs, label .. " — " .. g_i18n:getText("ads_ws_tip_filter_state_" .. statusKind))
            paragraphLabels[#paragraphs] = {text = label, color = color}
        end
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_filter_effect_" .. row.consumableKey))
        if part == AIR_FILTER_TOOLTIP then
            table.insert(paragraphs, "")
            table.insert(paragraphs, g_i18n:getText("ads_ws_tip_filter_airFilter_cleaning"))
        end
    elseif kind == "maintenanceStates" then
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_fluid_states_intro"))
        table.insert(paragraphs, "")
        for _, statusKind in ipairs(MAINTENANCE_FLUID_STATUSES) do
            local color, label = getStatusColor(statusKind)
            local text = g_i18n:getText("ads_ws_tip_fluid_state_" .. statusKind)
            if statusKind == "topUp" or statusKind == "replace" then
                text = text .. " " .. g_i18n:getText("ads_ws_tip_" .. fluidType .. "_" .. statusKind)
            end
            table.insert(paragraphs, label .. " — " .. text)
            paragraphLabels[#paragraphs] = {text = label, color = color}
        end
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_fluid_states_note"))
    elseif grease then
        if kind == "states" then
            table.insert(paragraphs, g_i18n:getText(chainOil and "ads_chain_oil_level"
                or "ads_inspection_tip_intro_grease_states"))
            table.insert(paragraphs, "")
            local prefix = chainOil and "ads_chain_oil_state_" or "ads_inspection_tip_grease_"
            for _, status in ipairs(GREASE_TOOLTIP_STATUSES) do
                local statusKey = "ads_inspection_status_" .. status
                local label = g_i18n:getText(statusKey)
                table.insert(paragraphs, label .. " — " .. g_i18n:getText(prefix .. status))
                paragraphLabels[#paragraphs] = {text = label, color = getStatusColor(statusKey)}
            end
        elseif chainOil then
            table.insert(paragraphs, getChainLubricationInfo(vehicle))
            table.insert(paragraphs, "")
            table.insert(paragraphs, g_i18n:getText("ads_chain_oil_hand_service"))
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
            if row.harvestLubrication then
                appendHarvestGreaseMixture(paragraphs, vehicle, row.consumableKey)
            end
        else
            local info = getMowerInfo(vehicle, row.consumableKey) or getHarvestLubricationInfo(vehicle, row.consumableKey)
                or g_i18n:getText("ads_inspection_tip_" .. fluidType .. "_info")
            for paragraph in info:gmatch("[^\r\n]+") do
                table.insert(paragraphs, paragraph)
            end
            table.insert(paragraphs, "")
            table.insert(paragraphs, g_i18n:getText("ads_inspection_tip_grease_wear"))
        end
    elseif fasteners then
        if kind == "states" then
            table.insert(paragraphs, g_i18n:getText("ads_inspection_tip_intro_fasteners_states"))
            table.insert(paragraphs, "")
            for _, status in ipairs(FASTENERS_TOOLTIP_STATUSES) do
                local statusKey = "ads_inspection_status_" .. status
                local label = g_i18n:getText(statusKey)
                table.insert(paragraphs, label .. " — " .. g_i18n:getText("ads_inspection_tip_" .. status))
                paragraphLabels[#paragraphs] = {text = label, color = getStatusColor(statusKey)}
            end
        elseif kind == "hours" then
            local text = g_i18n:getText("ads_inspection_tip_consumable_hours")
            for paragraph in text:gmatch("[^\r\n]+") do
                table.insert(paragraphs, paragraph)
            end
        else
            local info = getMowerInfo(vehicle, row.consumableKey) or g_i18n:getText("ads_inspection_tip_info_implementFasteners")
            for paragraph in info:gmatch("[^\r\n]+") do
                table.insert(paragraphs, paragraph)
            end
            table.insert(paragraphs, "")
            local hours = string.format("%.1f", ADS_Config.getConsumablesWearIntervalHours()
                * ADS_Utils.getServiceIntervalDisplayScale())
            table.insert(paragraphs, string.format(
                g_i18n:getText("ads_inspection_tip_service_implementFasteners"),
                hours
            ))
        end
    elseif kind == "drain" or kind == "remove" then
        local shortcut = kind == "drain" and "ads_consumable_help_drain_shortcut" or "ads_consumable_help_remove_shortcut"
        local action = kind == "drain" and "ads_inspection_action_drain" or "ads_inspection_action_remove"
        table.insert(paragraphs, string.format(g_i18n:getText(shortcut), g_i18n:getText(action)))
    elseif kind == "hours" then
        local textKey = part ~= nil and "ads_inspection_tip_consumable_hours" or "ads_inspection_tip_hours"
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
        local mower = ADS_Mowers ~= nil and ADS_Mowers.getProfile(vehicle)
        local mergerOil = mower and mower.hasOwnHydraulicDrive and row.consumableKey == "hydraulicOil"
        if kind == "tiers" and (fluidType == "gearOil" or fluidType == "headerHydraulicOil" or mergerOil) then
            textType = "headerServiceOil"
        elseif kind == "info" and mergerOil then
            textType = "mowerHydraulicOil"
        elseif kind == "info" and fluidType == "headerHydraulicOil"
            and ADS_Consumables.getFluidMaterialKey(vehicle, "hydraulicOil") == "transmissionHydraulicOil" then
            textType = "headerUttoOil"
        end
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
            -- Separate working circuits are serviced by condition.
            if (ADS_Headers ~= nil and ADS_Headers.getProfile(vehicle) ~= nil) or fluidType == "gearOil"
                or mergerOil or (mower and mower.hasOwnHydraulicDrive and row.consumableKey == "hydraulicOilFilter") then
                table.insert(paragraphs, g_i18n:getText(part ~= nil and "ads_inspection_tip_service_consumable_unconfigured"
                    or "ads_inspection_tip_service_unconfigured"))
            else
                table.insert(paragraphs, part ~= nil and getPartServiceRecommendation(row, part) or getFluidServiceRecommendation(row))
            end
            if part ~= nil or FLUID_QUALITY_STATUSES[row.consumableKey] ~= nil then
                appendServiceInstructions(paragraphs, row, part, vehicle)
            end
            table.insert(paragraphs, "")
            table.insert(paragraphs, g_i18n:getText(part ~= nil and part.noteKey or "ads_inspection_tip_service_note"))
            paragraphColors[#paragraphs] = ADS_Utils.COLOR_ORANGE
        end
    end
    return paragraphs, paragraphLabels, paragraphColors
end

-- Intervals, section headings and colored names stay together as styled spans.
-- Measure each styled run once when opening the popup, with the real GUI font.
local function wrapFluidTooltipEmphasis(text, width, measure, headingColor)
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
            appendToken(word, false, pendingSpace or whitespace ~= "", nil, headingColor ~= nil and WHITE_TEXT_COLOR or nil)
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
        local workshopOpening, workshopEnd, workshopKey = text:find("%[w=([%w_%-]+)%]", position)
        if workshopOpening ~= nil and (opening == nil or workshopOpening < opening) then
            opening, contentStart, closingTag = workshopOpening, workshopEnd + 1, "[/w]"
            local definition = ADS_Workshop.getType(workshopKey)
            color = definition ~= nil and definition.color or TEXT_COLOR
        end
        local headingOpening = text:find("[h]", position, true)
        if headingOpening ~= nil and (opening == nil or headingOpening < opening) then
            opening, contentStart, closingTag = headingOpening, headingOpening + 3, "[/h]"
            color = headingColor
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
        appendToken(text:sub(contentStart, closing - 1), closingTag == "[/b]", pendingSpace, reservedWidth,
            color or (headingColor ~= nil and WHITE_TEXT_COLOR or nil))
        position = closing + #closingTag
    end
    measure.textBold = false
    return wrapped
end

function M.update(self, dt, lists, targets, getStatusColor, getProcedureTooltip, extraCell)
    local popup = self.fluidConditionTooltipBox
    if not self.isDialogOpen or popup == nil
        or not g_inputBinding:getShowMouseCursor()
        or g_gui.currentListener == nil or g_gui.currentListener.target ~= self
        or g_lastMousePosX == nil or g_lastMousePosY == nil then
        M.hide(self)
        return
    end
    -- Fixed workshop blocks share the same renderer and delay as recycled rows.
    local cell = extraCell
    local element, kind = getHoveredFluidTooltip(cell, cell ~= nil and cell.adsFluidTooltipTargets or nil)
    if element == nil then
        cell = nil
        for _, list in ipairs(lists) do
            if isMouseOverFluidElement(list) then
                cell = list:getElementAtScreenPosition(g_lastMousePosX, g_lastMousePosY)
                break
            end
        end
        element, kind = getHoveredFluidTooltip(cell, targets)
    end
    if element == nil or (MAINTENANCE_TOOLTIP_KINDS[kind] and self.workInProgress == true) then
        M.hide(self)
        return
    end
    local row = cell.adsFluidTooltipRow
    local signature = cell.adsFluidTooltipType .. ":" .. kind .. ":" .. tostring(row.supported)
        .. ":" .. tostring(row.hasSuspiciousSymptoms)
    if kind == "info" and (PART_TOOLTIPS[row.consumableKey] ~= nil or FLUID_QUALITY_STATUSES[row.consumableKey] ~= nil) then
        signature = signature .. ":" .. tostring(ADS_Config.isSimplifiedServiceEnabled())
    end
    if self.hoveredFluidConditionElement ~= element or self.hoveredFluidConditionKey ~= signature
        or self.hoveredFluidConditionRow ~= row then
        M.hide(self)
        self.hoveredFluidConditionElement = element
        self.hoveredFluidConditionKey = signature
        self.hoveredFluidConditionRow = row
        return
    end
    self.fluidConditionTooltipElapsed = self.fluidConditionTooltipElapsed + dt
    if self.fluidConditionTooltipElapsed < ADS_Config.MAINTENANCE.WORKSHOP.EQUIPMENT_TOOLTIP_DELAY then
        return
    end
    self.fluidConditionTooltipElapsed = 0
    -- Recheck only the hovered action at the normal help delay, so stock,
    -- order selection and opening hours can change while the popup stays open.
    local help = getProcedureTooltip ~= nil and getProcedureTooltip(self, row, kind) or nil
    if (kind:match("^action:") ~= nil or kind:match("^card:") ~= nil) and help == nil then M.hide(self); return end
    local warning = help ~= nil and help.warning or nil
    if popup:getIsVisible() and self.fluidConditionTooltipWarning == warning then return end
    self.fluidConditionTooltipWarning = warning
    if help ~= nil then kind = help.kind end

    local measure = self.fluidConditionTooltipLine1
    local width = getNormalizedScreenValues(FLUID_TOOLTIP_WIDTH, 0)
    local padding = GuiUtils.getNormalizedScreenValues("20px 16px")
    local lines = {}
    local lineOffsets = {}
    local lineColors = {}
    local inlineLines = {}
    local coloredLabels = {}
    local paragraphs, paragraphLabels, paragraphColors
    if help ~= nil and help.description ~= nil then
        paragraphs = {}
        for paragraph in help.description:gmatch("[^\r\n]+") do
            if #paragraphs > 0 then table.insert(paragraphs, "") end
            table.insert(paragraphs, paragraph)
        end
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText(help.noteKey or "ads_ws_tip_fluid_action_note"))
        paragraphLabels, paragraphColors = {}, {}
    else
        paragraphs, paragraphLabels, paragraphColors = getFluidTooltipParagraphs(row, cell.adsFluidTooltipType, kind, getStatusColor, row.owner or self.vehicle)
    end
    if warning ~= nil and warning ~= "" then
        table.insert(paragraphs, "")
        table.insert(paragraphs, warning)
        paragraphColors[#paragraphs] = ADS_Utils.COLOR_ORANGE
    end
    -- Wrap once when the tooltip opens; measuring text does not belong in the hover loop.
    for paragraphIndex, paragraph in ipairs(paragraphs) do
        local firstLine = #lines + 1
        if paragraph:find("[b]", 1, true) ~= nil or paragraph:find("[g=", 1, true) ~= nil
            or paragraph:find("[h]", 1, true) ~= nil or paragraph:find("[w=", 1, true) ~= nil then
            -- Read the title's resolved profile color so headings follow the same GUI theme.
            local headingColor = (kind == "componentInfo" or kind == "executor")
                and (self.fluidConditionTooltipTitle.textColor or ADS_Utils.COLOR_GREEN) or nil
            for _, runs in ipairs(wrapFluidTooltipEmphasis(paragraph, width, measure, headingColor)) do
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
    local fasteners = FASTENERS_TOOLTIP_TARGETS[row.consumableKey] == true
    local chainOil = row.consumableKey == "implementChainLubrication"
    local titleKey = chainOil and kind == "lubricate" and "ads_oiler_action"
        or chainOil and (kind == "maintenanceStates" or kind == "maintenanceGreaseLevel"
            or kind == "states" or kind == "tiers") and "ads_filltype_chain_oil"
        or kind == "maintenanceStates" and row.consumableKey == "battery" and "ads_ws_tip_title_battery_states"
        or kind == "maintenanceStates" and grease and "ads_inspection_tip_title_grease_states"
        or kind == "maintenanceStates" and fasteners and "ads_inspection_tip_title_fasteners_states"
        or kind == "maintenanceStates" and PART_TOOLTIPS[row.consumableKey] ~= nil
        and "ads_ws_tip_title_filter_states"
        or grease and kind == "states" and "ads_inspection_tip_title_grease_states"
        or grease and kind == "tiers" and "ads_inspection_tip_title_grease_types"
        or fasteners and kind == "states" and "ads_inspection_tip_title_fasteners_states"
        or kind == "states" and EXTERNAL_TOOLTIP_TARGETS[row.target] == true
        and "ads_inspection_tip_title_clogging" or kind == "states" and PART_TOOLTIPS[row.consumableKey] ~= nil
        and "ads_inspection_tip_title_consumable_states" or FLUID_TOOLTIP_TITLE_KEYS[kind]
    -- The summary shows just a pictogram and condition. Identify the part
    -- on hover over either half, keeping the corresponding help body.
    local summaryTitle = EXTERNAL_TOOLTIP_TARGETS[row.target] and (kind == "info" or kind == "states") and row.title
    self.fluidConditionTooltipTitle:setText(summaryTitle or kind == "componentInfo" and row.name or help ~= nil and help.title
        or g_i18n:getText((help ~= nil and help.titleKey or titleKey) or "ads_ws_detail_available_actions"))
    self.fluidConditionTooltipTitle:setSize(width - iconSize[1] - titleGap, titleSize[2])
    self.fluidConditionTooltipTitle:setPosition(padding[1], popupHeight - padding[2] - titleSize[2])
    self.fluidConditionTooltipInfo:setPosition(popupWidth - padding[1] - iconSize[1],
        popupHeight - padding[2] - iconSize[2])
    local _, dividerGap = getNormalizedScreenValues(0, 12)
    self.fluidConditionTooltipDivider:setSize(width, nil)
    self.fluidConditionTooltipDivider:setPosition(padding[1],
        popupHeight - padding[2] - titleSize[2] - dividerGap)
    local inlineRuns = {}
    -- Longer translations may exceed the saved line slots. Retain extra
    -- templates and hide them on shorter hovers instead of truncating content.
    local lineCount = math.max(FLUID_TOOLTIP_LINE_COUNT, #lines, self.fluidConditionTooltipLineCount or 0)
    self.fluidConditionTooltipLineCount = lineCount
    for index = 1, lineCount do
        local textElement = self["fluidConditionTooltipLine" .. index]
        if textElement == nil then
            textElement = measure:clone(popup, false, true)
            self["fluidConditionTooltipLine" .. index] = textElement
        end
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
    local inlineCount = math.max(FLUID_TOOLTIP_INLINE_COUNT, #inlineRuns, self.fluidConditionTooltipInlineCount or 0)
    self.fluidConditionTooltipInlineCount = inlineCount
    for index = 1, inlineCount do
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
    for index = 1, FLUID_TOOLTIP_STATUS_COUNT do
        local textElement = self["fluidConditionTooltipStatus" .. index]
        local label = coloredLabels[index]
        if textElement == nil and label ~= nil then
            -- Component help has more states than the six saved label slots.
            -- Reuse the text template and retain the extra labels for later hovers.
            textElement = measure:clone(popup, false, true)
            self["fluidConditionTooltipStatus" .. index] = textElement
        end
        if textElement ~= nil then textElement:setVisible(label ~= nil) end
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


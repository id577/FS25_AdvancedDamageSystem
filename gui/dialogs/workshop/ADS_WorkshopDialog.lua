-- A paused order reports the server-confirmed shortage for its next operation.
-- Seeder repair sections separate soil tools, shared hardware and seed equipment.
-- Consumable rows share inspection's live replacement-hour counter between name and status.
-- Maintenance and Overview share consumable names, type and replacement-hour help.
-- Shared pre-shift findings are displayed as words or dipstick bands, never percentages.
-- Consumable status help explains recommendations and confirmed data.
-- Top-up cards explain when the fluid level is already sufficient.
-- Consumable metrics, entire action cards and compact buttons share parameter help.
-- Component readings, status, class badges and procedure cards share their help with Overview.
-- Warranty chips and claim denials explain coverage and temporary repairs name each refusal.
-- Component repair actions use the same confirmed findings as server validation.
-- Otherwise available action cards name a closed workshop in the shared orange warning.
-- Approved component purpose help uses nominal life from the component API and current wear settings.
-- The workshop type plate and executor block share the styled popup and hover lifecycle.
-- Tool icons take precedence over the enclosing action card's help.
-- Tuning keeps one card per upgrade. Its status and title describe the equipment,
-- while the button, quote, tooltip and order use the currently available action.
ADS_WorkshopDialog = {}
ADS_WorkshopDialog.INSTANCE = nil

local ADS_WorkshopDialog_mt = Class(ADS_WorkshopDialog, MessageDialog)
local modDirectory = g_currentModDirectory
local WORKSHOP_TOOLTIP_TARGETS = {
    {"workshopTypeIcon", "workshopType"}, {"workshopTypeOverline", "workshopType"},
    {"workshopTypeText", "workshopType"}, {"workshopTypeEditButton", "workshopType"},
    {"executorControls", "executor"}
}

local function getFluidActionTooltipKind(cell, element, prefix)
    local cart = cell:getAttribute(prefix .. "ActionCartSurface")
    if cart ~= nil and cart:getIsVisible() then
        -- The compact cart button removes work; it no longer represents adding it.
        return nil
    end
    local row = cell.adsFluidTooltipRow
    local kind = row ~= nil and row[prefix .. "ActionKind"] or nil
    return kind ~= nil and ("action:" .. prefix) or nil
end

local function getConsumableConditionTooltipKind(cell)
    local row = cell.adsFluidTooltipRow
    if row ~= nil and row.componentId ~= nil then return "componentResource" end
    if row ~= nil and row.detailKind == "filter" then return "maintenanceFilterCondition" end
    if row ~= nil and row.detailKind == "lubrication" then return "maintenanceGreaseLevel" end
    if row ~= nil and row.detailKind == "fasteners" then return "maintenanceFastenersLevel" end
    if row ~= nil and row.detailKind == "battery" then return "maintenanceBatteryCondition" end
    return "maintenanceLevel"
end

local function getConsumableSecondaryTooltipKind(cell)
    local row = cell.adsFluidTooltipRow
    if row ~= nil and row.componentId ~= nil then return "componentEfficiency" end
    return row ~= nil and row.detailKind == "battery" and "maintenanceBatteryCharge" or "maintenanceQuality"
end

local function getAdditionalProcedureTooltipKind(cell, element, index)
    local row = cell.adsFluidTooltipRow
    if row == nil or row.cards == nil or row.cards[index] == nil then return nil end
    return "card:" .. index
end

local CONSUMABLE_TOOLTIP_TARGETS = {
    {"tierBadgeText", "tiers"}, {"tierBadge", "tiers"},
    {"warrantyBadgeText", "componentWarranty"}, {"warrantyBadge", "componentWarranty"},
    {"warrantyDenialDescription", "componentWarranty"},
    {"replacementHours", "hours"}, {"replacementHoursSurface", "hours"},
    {"statusIcon", "maintenanceStates"}, {"partStatus", "maintenanceStates"},
    {"metricOneLabel", getConsumableConditionTooltipKind}, {"metricOneBarTrack", getConsumableConditionTooltipKind},
    {"metricOneValue", getConsumableConditionTooltipKind},
    {"metricTwoLabel", getConsumableSecondaryTooltipKind}, {"metricTwoBarTrack", getConsumableSecondaryTooltipKind},
    {"metricTwoValue", getConsumableSecondaryTooltipKind},
    {"metricThreeLabel", "componentStress"}, {"metricThreeBarTrack", "componentStress"},
    {"metricThreeValue", "componentStress"},
    {"primaryActionSurface", getFluidActionTooltipKind, "primary"},
    {"secondaryActionSurface", getFluidActionTooltipKind, "secondary"},
    {"tertiaryActionSurface", getFluidActionTooltipKind, "tertiary"},
    {"primaryAction", getFluidActionTooltipKind, "primary"},
    {"secondaryAction", getFluidActionTooltipKind, "secondary"},
    {"tertiaryAction", getFluidActionTooltipKind, "tertiary"},
    {"card1", getAdditionalProcedureTooltipKind, 1}, {"card2", getAdditionalProcedureTooltipKind, 2},
    {"card3", getAdditionalProcedureTooltipKind, 3},
    {"partIcon", "info"}, {"partName", "info"}
}

local ORDER_ITEMS = {}

local SERVICE_ICON_DIRECTORY = modDirectory .. "images/icons/service/"
local WORKSHOP_ICON_DIRECTORY = modDirectory .. "images/icons/workshop/"

-- Actions of one row that exclude each other ({[actionId] = {otherIds}}):
-- selecting one of them drops the others from the order.
local EXCLUSIVE_ACTIONS = {}

local function setExclusiveActions(actionIds)
    for _, actionId in ipairs(actionIds) do
        local others = {}
        for _, otherId in ipairs(actionIds) do
            if otherId ~= actionId then
                others[#others + 1] = otherId
            end
        end
        EXCLUSIVE_ACTIONS[actionId] = others
    end
end

local function isExclusiveActionSelected(self, actionId)
    for _, exclusiveId in ipairs(EXCLUSIVE_ACTIONS[actionId] or {}) do
        if self.orderSelection[exclusiveId] == true then
            return true, exclusiveId
        end
    end
    return false
end

local function clearExclusiveActions(self, actionId)
    for _, exclusiveId in ipairs(EXCLUSIVE_ACTIONS[actionId] or {}) do
        self.orderSelection[exclusiveId] = false
        self.orderQualityById[exclusiveId] = nil
    end
end

local MAX_SERVICE_PACKAGES = 3
local QUALITY_TYPE_CONSUMABLE = "consumable"
local QUALITY_TYPE_COMPONENT = "component"

-- Mirrors the textOffset of the INSPECT button profile. The centered label is
-- shifted by half of the icon and gap width so the icon and the label read as
-- one group centered in the button, and the icon has to follow that shift.
local INSPECTION_BUTTON_TEXT_SHIFT_PX = 12
-- Footer button row: one full-width button, or two halves with a gap.
local FOOTER_BUTTON_WIDTH_PX = 340
local FOOTER_HALF_BUTTON_WIDTH_PX = 166

-- Text slots of the quality selectors that the tier badge replaces.
local GLOBAL_QUALITY_BADGE_SLOT = {X = 18, WIDTH = 80}
local ORDER_QUALITY_BADGE_SLOT = {X = 18, WIDTH = 104}

local CONSUMABLE_HOURS_BADGE_LAYOUT = {
    NAME_X = 55, -- Include clipping allowance after the name's 47px origin.
    MAX_RIGHT = 320,
    HEIGHT = 12,
    PADDING = 4,
    GAP = 6,
    MIN_WIDTH = 18
}

-- Glyphs of the equipment row in display order: a tool of the workshop kit
-- (ADS_Workshop.TOOLS, hand tools are everywhere and not shown) or a piece of
-- own workshop equipment that gates work outside the kit (the paint booth).
local EQUIPMENT_SYMBOLS = {
    {tool = "jack", icon = "workshop_symbol_jack.dds"},
    {tool = "lift", icon = "workshop_symbol_lift.dds"},
    {tool = "lightCrane", icon = "workshop_symbol_light_crane.dds"},
    {tool = "heavyCrane", icon = "workshop_symbol_heavy_crane.dds"},
    {tool = "scanner", icon = "workshop_symbol_scanner.dds"},
    {tool = "bench", icon = "workshop_symbol_bench.dds"},
    {tool = "machining", icon = "workshop_symbol_machining.dds"},
    {tool = "welding", icon = "workshop_symbol_welding.dds"},
    {equipment = "paintBooth", icon = "workshop_symbol_paint_booth.dds"}
}

-- Glyph of each tool, shared by the equipment row and the requirement icons
-- of the repair and replacement cards.
local TOOL_SYMBOL_ICONS = {}
for _, symbol in ipairs(EQUIPMENT_SYMBOLS) do
    if symbol.tool ~= nil then
        TOOL_SYMBOL_ICONS[symbol.tool] = symbol.icon
    end
end

local CONSUMABLE_QUALITY_OPTIONS = {
    {value = "LIZARD", textKey = "ads_ws_quality_lizard", fallback = "Lizard"},
    {value = "ORIGINAL", textKey = "ads_ws_quality_original", fallback = "Original"},
    {value = "PREMIUM", textKey = "ads_ws_quality_premium", fallback = "Premium"}
}

local CONSUMABLE_CATALOG = {
    {id = "motorOil", nameKey = "ads_ws_consumable_motor_oil", name = "Engine oil", fluid = true, sectionId = "fluids"},
    {id = "transmissionHydraulicOil", nameKey = "ads_ws_consumable_transmission_hydraulic_oil", name = "Transmission / hydraulic oil", fluid = true, sectionId = "fluids"},
    -- HVLP of separate work hydraulics; shown only where applicable (the UTTO above is
    -- then named transmission oil, ADS_Consumables.getConsumableNameKey).
    {id = "gearOil", nameKey = "ads_ws_consumable_gear_oil", name = "Gear oil", fluid = true, sectionId = "fluids"},
    {id = "hydraulicOil", nameKey = "ads_ws_consumable_hydraulic_oil", name = "Hydraulic oil (HVLP 46)", fluid = true, sectionId = "fluids"},
    {id = "coolant", nameKey = "ads_ws_consumable_coolant", name = "Coolant", fluid = true, sectionId = "fluids"},
    {id = "oilFilter", nameKey = "ads_ws_consumable_oil_filter", name = "Engine oil filter", sectionId = "filters"},
    {id = "transmissionHydraulicOilFilter", nameKey = "ads_ws_consumable_transmission_hydraulic_filter", name = "Transmission / hydraulic oil filter", sectionId = "filters"},
    {id = "hydraulicOilFilter", nameKey = "ads_ws_consumable_hydraulic_filter", name = "Hydraulic filter", sectionId = "filters"},
    {id = "airFilter", nameKey = "ads_ws_consumable_air_filter", name = "Air filter", sectionId = "filters"},
    {id = "fuelFilter", nameKey = "ads_ws_consumable_fuel_filter", name = "Fuel filter", sectionId = "filters"},
    {id = "workUnitLubrication", nameKey = "ads_ws_consumable_work_unit_lubrication", name = "Work unit lubrication", fluid = true, sectionId = "lubrication"},
    {id = "harvestDriveLubrication", nameKey = "ads_ws_consumable_harvest_drive_lubrication", name = "Harvest drive lubrication", fluid = true, sectionId = "lubrication"},
    {id = "harvestProcessingLubrication", nameKey = "ads_ws_consumable_harvest_processing_lubrication", name = "Crop processing lubrication", fluid = true, sectionId = "lubrication"},
    {id = "harvestUnloadingLubrication", nameKey = "ads_ws_consumable_harvest_unloading_lubrication", name = "Unloading lubrication", fluid = true, sectionId = "lubrication"},
    {id = "chassisLubrication", nameKey = "ads_ws_consumable_chassis_lubrication", name = "Chassis lubrication", fluid = true, sectionId = "lubrication"},
    {id = "loaderLubrication", nameKey = "ads_ws_consumable_loader_lubrication", name = "Loader lubrication", fluid = true, sectionId = "lubrication"},
    {id = "hitchLubrication", nameKey = "ads_ws_consumable_hitch_lubrication", name = "Rear hitch lubrication", fluid = true, sectionId = "lubrication"},
    {id = "ptoLubrication", nameKey = "ads_ws_consumable_pto_lubrication", name = "PTO driveshaft lubrication", fluid = true, sectionId = "lubrication"},
    {id = "implementJointLubrication", nameKey = "ads_lubrication_point_implement_joints", name = "Frame joints", fluid = true, sectionId = "lubrication"},
    {id = "implementBearingLubrication", nameKey = "ads_lubrication_point_implement_bearings", name = "Working bearings", fluid = true, sectionId = "lubrication"},
    {id = "implementChainLubrication", nameKey = "ads_lubrication_point_seed_chain", name = "Meter drive chain", fluid = true, sectionId = "lubrication"},
    {id = "implementFasteners", nameKey = "ads_fasteners_point_implement", name = "Bolted connections", sectionId = "other"},
    {id = "battery", nameKey = "ads_ws_consumable_battery", name = "Battery", sectionId = "other"}
}

local MAINTENANCE_SECTIONS = {
    {id = "fluids", titleKey = "ads_ws_section_fluids", fallback = "Technical fluids"},
    {id = "filters", titleKey = "ads_ws_section_filters", fallback = "Filters"},
    {id = "lubrication", titleKey = "ads_ws_section_lubrication", fallback = "Lubrication"},
    {id = "other", titleKey = "ads_ws_section_other", fallback = "Other"}
}

local ORDER_ITEM_BY_ID = {}
for _, item in ipairs(ORDER_ITEMS) do
    ORDER_ITEM_BY_ID[item.id] = item
end

local function registerOrderItem(item)
    local existing = ORDER_ITEM_BY_ID[item.id]
    if existing ~= nil then
        existing.name = item.name
        existing.price = item.price
        existing.hours = item.hours
        existing.icon = item.icon
        existing.iconDirectory = item.iconDirectory
        existing.qualityType = item.qualityType
        existing.partType = item.partType
        existing.consumableQuality = item.consumableQuality
        existing.procedureType = item.procedureType
        existing.targetId = item.targetId
        existing.attachmentId = item.attachmentId
        existing.disabled = item.disabled
        existing.blockedReasonText = item.blockedReasonText
        existing.handWork = item.handWork
        return existing
    end
    ORDER_ITEMS[#ORDER_ITEMS + 1] = item
    ORDER_ITEM_BY_ID[item.id] = item
    return item
end

local function getLocalizedText(key, fallback)
    local text = key ~= nil and g_i18n:getText(key) or nil
    if text == nil or text == "" or text == key then
        text = fallback or key or "-"
    end
    return text
end

-- ==========================================================
--                   WORKSHOP PRESENTATION
-- ==========================================================

local COMPONENT_STATUS = {
    NOT_INSPECTED = "notInspected",
    NO_VISIBLE_DEFECTS = "noVisibleDefects",
    NORMAL = "normal",
    ATTENTION = "attention",
    REPLACEMENT = "replacement",
    PREVENTIVE_REPAIR = "preventiveRepair",
    FAULT = "fault",
    DISMOUNTED = "dismounted",
    DEFECT = "defect"
}

local COMPONENT_STATUS_PRESENTATIONS = {
    [COMPONENT_STATUS.NOT_INSPECTED] = {
        textKey = "ads_ws_component_status_not_inspected",
        fallback = "Not inspected",
        icon = "workshop_status_unknown.dds",
        color = {0.65, 0.65, 0.65, 1}
    },
    [COMPONENT_STATUS.NO_VISIBLE_DEFECTS] = {
        textKey = "ads_ws_component_status_no_visible_defects",
        fallback = "No visible defects",
        icon = "workshop_status_no_visible_defects.dds",
        color = {0.455, 0.565, 0.115, 1}
    },
    [COMPONENT_STATUS.NORMAL] = {
        textKey = "ads_ws_component_status_normal",
        fallback = "No action required",
        icon = "workshop_status_normal.dds",
        color = {0.455, 0.565, 0.115, 1}
    },
    [COMPONENT_STATUS.ATTENTION] = {
        textKey = "ads_ws_component_status_attention",
        fallback = "Monitor",
        icon = "workshop_status_attention.dds",
        color = {0.95, 0.78, 0.02, 1}
    },
    [COMPONENT_STATUS.REPLACEMENT] = {
        textKey = "ads_ws_component_status_replacement",
        fallback = "Replacement required",
        icon = "workshop_status_service.dds",
        color = {1, 0.52, 0.02, 1}
    },
    [COMPONENT_STATUS.PREVENTIVE_REPAIR] = {
        textKey = "ads_ws_component_status_preventive_repair",
        fallback = "Preventive repair",
        icon = "workshop_status_service.dds",
        color = {1, 0.52, 0.02, 1}
    },
    [COMPONENT_STATUS.FAULT] = {
        textKey = "ads_ws_component_status_fault",
        fallback = "Fault detected",
        icon = "workshop_status_fault.dds",
        color = {0.9, 0.16, 0.12, 1}
    },
    [COMPONENT_STATUS.DEFECT] = {
        textKey = "ads_ws_component_status_defect",
        fallback = "Defective part",
        icon = "workshop_status_fault.dds",
        color = {0.9, 0.16, 0.12, 1}
    },
    [COMPONENT_STATUS.DISMOUNTED] = {
        textKey = "ads_ws_component_status_dismantled",
        fallback = "Dismantled",
        icon = "workshop_status_fault.dds",
        color = {0.9, 0.16, 0.12, 1}
    }
}

local COMPONENT_STATUS_DESCRIPTIONS = {
    [COMPONENT_STATUS.NOT_INSPECTED] = {
        key = "ads_ws_component_description_not_inspected",
        fallback = "The component has not been inspected or the latest inspection data is outdated."
    },
    [COMPONENT_STATUS.NO_VISIBLE_DEFECTS] = {
        key = "ads_ws_component_description_no_visible_defects",
        fallback = "No visible signs of a fault were found. Detailed condition data is unavailable."
    },
    [COMPONENT_STATUS.NORMAL] = {
        key = "ads_ws_component_description_normal",
        fallback = "The inspected values are within the normal operating range."
    },
    [COMPONENT_STATUS.ATTENTION] = {
        key = "ads_ws_component_description_attention",
        fallback = "The component should be monitored because its resource is approaching a service threshold."
    },
    [COMPONENT_STATUS.REPLACEMENT] = {
        key = "ads_ws_component_description_replacement",
        fallback = "The remaining resource is critically low. Component replacement is recommended."
    },
    [COMPONENT_STATUS.PREVENTIVE_REPAIR] = {
        key = "ads_ws_component_description_preventive_repair",
        fallback = "The part is close to failure. Repair is required."
    },
    [COMPONENT_STATUS.FAULT] = {
        key = "ads_ws_component_description_fault",
        fallback = "The inspection detected an active fault in this component."
    },
    [COMPONENT_STATUS.DEFECT] = {
        key = "ads_ws_component_description_defect",
        fallback = "The complete inspection found a defective part. It wears out much faster; replacement is recommended and is free of charge at the dealer while the part is under warranty."
    },
    [COMPONENT_STATUS.DISMOUNTED] = {
        key = "ads_ws_component_description_dismantled",
        fallback = "The component is dismantled. Install a replacement part before starting the vehicle."
    }
}

local IMPLEMENT_DISMOUNTED_DESCRIPTION = {
    key = "ads_ws_component_description_dismantled_implement",
    fallback = "The component is dismantled. Install a replacement part before using this implement."
}

-- The same status speaks differently about its finding: an accumulated load
-- hints at a failure and names the preventive repair the workshop can offer,
-- while wear only asks for monitoring.
local COMPONENT_STATUS_STRESS_DESCRIPTIONS = {
    [COMPONENT_STATUS.ATTENTION] = {
        key = "ads_ws_component_description_attention_stress",
        fallback = "There are early signs of failure. Preventive repair is recommended."
    }
}

-- Freshness is presented as a muted note next to the technical condition.
-- An up-to-date reading carries no mark at all.
local FRESHNESS_PRESENTATIONS = {
    stale = {
        textKey = "ads_ws_freshness_stale",
        fallback = "Outdated",
        color = {0.65, 0.65, 0.65, 1}
    },
    recheck = {
        textKey = "ads_ws_freshness_recheck",
        fallback = "Recheck",
        color = {0.95, 0.78, 0.02, 1}
    }
}

local function getWorkSourceLabel(procedureType)
    local procedureTypes = ADS_Maintenance ~= nil
        and ADS_Maintenance.PROCEDURE_TYPES or {}
    if procedureType == procedureTypes.REPLACE_CONSUMABLE then
        return getLocalizedText("ads_ws_work_replaced", "Replaced")
    elseif procedureType == procedureTypes.TOP_UP_FLUID then
        return getLocalizedText("ads_ws_work_topped_up", "Topped up")
    elseif procedureType == procedureTypes.REPLACE_FLUID then
        return getLocalizedText("ads_ws_work_replaced", "Replaced")
    elseif procedureType == procedureTypes.LUBRICATE then
        return getLocalizedText("ads_ws_work_lubricated", "Lubricated")
    elseif procedureType == procedureTypes.TIGHTEN_FASTENERS then
        return getLocalizedText("ads_ws_work_fasteners_tightened", "Tightened")
    elseif procedureType == procedureTypes.REPAIR_COMPONENT then
        return getLocalizedText("ads_ws_work_component_repaired", "Repaired")
    elseif procedureType == procedureTypes.REPLACE_COMPONENT then
        return getLocalizedText("ads_ws_work_component_replaced", "Replaced")
    elseif procedureType == procedureTypes.DISMANTLE_COMPONENT then
        return getLocalizedText("ads_ws_work_component_dismantled", "Dismantled")
    elseif procedureType == procedureTypes.INSTALL_COMPONENT then
        return getLocalizedText("ads_ws_work_component_installed", "Installed")
    elseif procedureType == procedureTypes.QUICK_FIX_COMPONENT then
        return getLocalizedText("ads_ws_work_component_quick_fixed", "Quick fixed")
    elseif procedureType == procedureTypes.ADDITIONAL_WORK then
        return getLocalizedText("ads_ws_work_additional", "Additional work")
    end
    return getLocalizedText("ads_ws_work_completed", "Work completed")
end

local function getInspectionLevelText(level)
    local levels = ADS_Maintenance ~= nil
        and ADS_Maintenance.INSPECTION_LEVELS or nil
    if levels ~= nil and level >= levels.BREAKDOWNS then
        if level == levels.BREAKDOWNS then
            return getLocalizedText("ads_spec_inspection_visual", "Visual")
        elseif level == levels.CONSUMABLES then
            return getLocalizedText("ads_spec_inspection_standard", "Standard")
        elseif level == levels.COMPONENTS then
            return getLocalizedText("ads_spec_inspection_complete", "Complete")
        end
    end
    return getLocalizedText("ads_ws_detail_source_initial", "Initial data")
end

local function formatElapsedHours(hours)
    return string.format(
        "%.1f %s",
        math.max(tonumber(hours) or 0, 0),
        getLocalizedText("ads_ws_hours_unit", "h")
    )
end

local function formatConfirmedSourceText(source, currentOperatingHours)
    if source == nil then
        return nil
    end
    if source.kind == "live" then
        return getLocalizedText("ads_ws_detail_source_live", "Observed on the vehicle")
    end
    local elapsedHours = math.max(
        (tonumber(currentOperatingHours) or 0)
            - (tonumber(source.operatingHours) or 0),
        0
    )
    if source.origin == "preShift" then
        return string.format(getLocalizedText("ads_ws_detail_source_preshift", "Pre-shift check · %s ago"),
            formatElapsedHours(elapsedHours))
    end
    if source.kind == "work" then
        return string.format(
            getLocalizedText(
                "ads_ws_detail_source_work",
                "%s · %s after work"
            ),
            getWorkSourceLabel(source.procedureType),
            formatElapsedHours(elapsedHours)
        )
    end
    return string.format(
        getLocalizedText(
            "ads_ws_detail_source_inspection",
            "According to the last inspection (%s) · %s after the check"
        ),
        getInspectionLevelText(source.level),
        formatElapsedHours(elapsedHours)
    )
end

local function resolveRecordFreshness(record)
    if record == nil then
        return nil, nil, false
    end
    if record.requiresRecheck == true then
        local elapsed = record.freshness ~= nil
            and record.freshness.elapsedHours or nil
        return "recheck", elapsed, true
    end
    local freshness = record.freshness
    if freshness == nil or freshness.state == nil then
        return nil, nil, false
    end
    if record.stale == true then return "stale", freshness.elapsedHours, true end
    return freshness.state, freshness.elapsedHours, freshness.stale == true
end

-- Outdated values carry a muted mark next to their condition. A current
-- reading is shown without any freshness mark.
local function applyFreshnessPresentation(row, record)
    local state, _elapsedHours, stale = resolveRecordFreshness(record)
    row.freshnessState = state
    row.freshnessStale = stale
    if state == nil or state == "checked" then
        row.freshness = ""
        row.freshnessDetailed = ""
        row.freshnessColor = nil
        return
    end
    local presentation = FRESHNESS_PRESENTATIONS[state]
    local text = getLocalizedText(presentation.textKey, presentation.fallback)
    row.freshness = text
    row.freshnessDetailed = text
    row.freshnessColor = presentation.color
end

local function buildDataAsOfText(sources, currentOperatingHours, recheckHours)
    local staleSource, staleElapsed = nil, -1
    for _, source in pairs(sources or {}) do
        if source ~= nil and source.kind ~= "live" and source.date ~= nil then
            local freshness = ADS_Maintenance.getConfirmedSourceFreshness(
                source,
                currentOperatingHours,
                recheckHours
            )
            local elapsed = freshness.elapsedHours or 0
            if freshness.stale == true and elapsed > staleElapsed then
                staleSource = source
                staleElapsed = elapsed
            end
        end
    end
    if staleSource == nil then
        return nil
    end
    return string.format(
        getLocalizedText(
            "ads_ws_detail_data_as_of",
            "Data current as of %s · %s at the check · %s since"
        ),
        ADS_Utils.formatVehicleDate(staleSource.date),
        formatElapsedHours(staleSource.operatingHours),
        formatElapsedHours(staleElapsed)
    )
end

-- Work results are listed in the card even when they are still current, so a
-- completed service is never hidden.
local function buildWorkConfirmationText(record, currentOperatingHours)
    local source = record ~= nil and record.lastSource or nil
    if source == nil or source.kind ~= "work" then
        return nil
    end
    return formatConfirmedSourceText(source, currentOperatingHours)
end

local function getConfirmedFieldLabel(field)
    if field == "level" then
        return getLocalizedText("ads_ws_detail_level", "Level")
    elseif field == "quality" then
        return getLocalizedText("ads_ws_detail_quality", "Quality")
    elseif field == "clogging" or field == "health" then
        return getLocalizedText("ads_ws_label_condition", "Condition")
    elseif field == "charge" then
        return getLocalizedText("ads_ws_detail_battery_charge", "Charge")
    elseif field == "resource" then
        return getLocalizedText("ads_ws_detail_resource", "Resource")
    elseif field == "efficiency" then
        return getLocalizedText("ads_ws_detail_efficiency", "Efficiency")
    elseif field == "stress" then
        return getLocalizedText("ads_ws_detail_accumulated_load", "Accumulated load")
    end
    return nil
end

-- Lists the values that were not refreshed by the newest confirmation, so a
-- work-updated meter is never mistaken for a freshly measured one.
local function buildMixedSourceNote(record, currentOperatingHours)
    if record == nil or record.lastSource == nil then
        return nil
    end
    local parts = {}
    for field, source in pairs(record.sources or {}) do
        if source ~= nil and source ~= record.lastSource then
            local label = getConfirmedFieldLabel(field)
            local text = label ~= nil
                and formatConfirmedSourceText(source, currentOperatingHours) or nil
            if text ~= nil then
                parts[#parts + 1] = string.format(
                    getLocalizedText("ads_ws_detail_source_field", "%s: %s"),
                    label,
                    text
                )
            end
        end
    end
    if #parts == 0 then
        return nil
    end
    table.sort(parts)
    return table.concat(parts, ". ")
end

-- An inverted-scale reading runs above the unit ratio (fuel use relative to
-- the nominal consumption), so its text keeps the values above 100%.
local function formatWorkshopPercent(value, allowAboveUnit)
    local number = math.max(tonumber(value) or 0, 0)
    if not allowAboveUnit then
        number = math.min(number, 1)
    end
    return string.format("%d%%", math.floor(number * 100 + 0.5))
end

local METRIC_BAR_COLORS = {
    {0.90, 0.16, 0.12, 1},
    {1.00, 0.42, 0.02, 1},
    {0.95, 0.78, 0.02, 1},
    {0.68, 0.72, 0.12, 1},
    {0.455, 0.565, 0.115, 1}
}
local METRIC_BAR_TRACK_COLOR = {0.14, 0.14, 0.13, 1}
local METRIC_BAR_NO_DATA_COLOR = {0.025, 0.025, 0.023, 1}
-- Values without data share one muted text color: a recycled cell must not
-- leave the bar color of a previous reading on an "N/A" value.
local METRIC_VALUE_MUTED_COLOR = {0.75, 0.75, 0.73, 1}
local METRIC_BAR_NO_DATA_TEXTURE = modDirectory
    .. "images/textures/workshop_metric_no_data.dds"

local function createWorkshopMetric(labelKey, labelFallback, value, available,
    showExact, badWhenHigh)
    local normalized = available and tonumber(value) or nil
    if normalized ~= nil then
        normalized = math.clamp(normalized, 0, 1)
    end
    return {
        label = getLocalizedText(labelKey, labelFallback),
        value = normalized ~= nil and showExact and formatWorkshopPercent(normalized) or "",
        barValue = normalized,
        barQuantized = normalized ~= nil and not showExact,
        badWhenHigh = badWhenHigh == true,
        noData = normalized == nil
    }
end

local function applyVisualMetric(metrics, index, record, field, notes)
    local source = record ~= nil and record.sources ~= nil and record.sources[field] or nil
    if source == nil or source.origin ~= "preShift" then return end
    local metric, value = metrics[index], record.fields[field]
    if type(value) ~= "string" then return end
    if source.precision == "dipstick" then
        metric.label = getLocalizedText("ads_ws_detail_dipstick_level", "Dipstick level")
    end
    metric.noData, metric.barValue, metric.textOnly = false, nil, true
    notes[#notes + 1] = metric.label .. ": " .. getLocalizedText(value, value)
end

local function getComponentStatusPresentation(statusId)
    local presentation = COMPONENT_STATUS_PRESENTATIONS[statusId]
        or COMPONENT_STATUS_PRESENTATIONS[COMPONENT_STATUS.NOT_INSPECTED]
    return presentation,
        getLocalizedText(presentation.textKey, presentation.fallback)
end

local function getComponentStatusDescription(statusId, trigger)
    local description = nil
    if trigger == ADS_Maintenance.STATUS_TRIGGERS.STRESS then
        description = COMPONENT_STATUS_STRESS_DESCRIPTIONS[statusId]
    end
    description = description or COMPONENT_STATUS_DESCRIPTIONS[statusId]
        or COMPONENT_STATUS_DESCRIPTIONS[COMPONENT_STATUS.NOT_INSPECTED]
    return getLocalizedText(description.key, description.fallback)
end

local function getConsumableStatusPresentation(recommendation, hasData)
    if not hasData then
        return COMPONENT_STATUS_PRESENTATIONS[COMPONENT_STATUS.NOT_INSPECTED]
    elseif recommendation == "critical" then
        return COMPONENT_STATUS_PRESENTATIONS[COMPONENT_STATUS.FAULT]
    elseif recommendation == "recommended" then
        return COMPONENT_STATUS_PRESENTATIONS[COMPONENT_STATUS.ATTENTION]
    end
    return COMPONENT_STATUS_PRESENTATIONS[COMPONENT_STATUS.NORMAL]
end

local function createComponentMetrics(record, state)
    local fields = state
    local resource = fields ~= nil and fields.resource or nil
    local efficiency = fields ~= nil and fields.efficiency or nil
    local stressRatio = ADS_Components.getComponentStressRatio(fields)
    local hasResource = resource ~= nil
    local hasEfficiency = efficiency ~= nil
    local hasStress = fields ~= nil and fields.stress ~= nil

    return {
        createWorkshopMetric(
            "ads_ws_detail_resource",
            "Resource",
            resource,
            hasResource,
            hasResource and ADS_Maintenance.isConfirmedFieldExact(record, "resource"),
            false
        ),
        createWorkshopMetric(
            "ads_ws_detail_efficiency",
            "Efficiency",
            efficiency,
            hasEfficiency,
            hasEfficiency and ADS_Maintenance.isConfirmedFieldExact(record, "efficiency"),
            false
        ),
        createWorkshopMetric(
            "ads_ws_detail_accumulated_load",
            "Accumulated load",
            stressRatio,
            hasStress,
            hasStress and ADS_Maintenance.isConfirmedFieldExact(record, "stress"),
            true
        )
    }
end

-- Approximate readings align with the 20% status bands: 0% stays empty,
-- then each 20% band (0-20%, 20-40%, 40-60%, 60-80%, 80-100%) fills one segment.
local function getRoundedMetricSegments(value)
    return math.ceil(math.clamp(value, 0, 1) * 5)
end

local function getMetricBarColor(metric)
    if metric ~= nil and metric.colorIndex ~= nil then
        local index = METRIC_BAR_COLORS[metric.colorIndex] ~= nil and metric.colorIndex or 5
        return METRIC_BAR_COLORS[index], index
    end
    local value = math.clamp(tonumber(metric ~= nil and metric.barValue) or 0, 0, 1)
    local colorIndex
    if metric ~= nil and metric.performancePalette == true then
        -- Performance readings: anything at or below half is already red.
        if value <= 0.50 then
            colorIndex = 1
        elseif value <= 0.65 then
            colorIndex = 2
        elseif value <= 0.80 then
            colorIndex = 3
        elseif value <= 0.90 then
            colorIndex = 4
        else
            colorIndex = 5
        end
    else
        local filledSegments = math.max(getRoundedMetricSegments(value), 1)
        colorIndex = filledSegments
        if metric ~= nil and metric.badWhenHigh == true then
            colorIndex = 6 - filledSegments
        end
    end
    return METRIC_BAR_COLORS[colorIndex], colorIndex
end

--- The status of one component as the window shows it: the confirmed status
--- (a defect revealed by the complete inspection, unless an active fault
--- names the component), its presentation, text and description, the
--- confirmed resource and whether it is exact, and the detail metrics
--- (resource, efficiency, accumulated load) with the bar value and colour the
--- window draws (displayValue, color; nil without data). The impact wrench
--- zone inspection (ADS_ServicePointHud) reads the same view.
function ADS_WorkshopDialog.getComponentStatusView(vehicle, report, componentId)
    if vehicle ~= nil and ADS_Components ~= nil and ADS_Components.isComponentInstalled ~= nil
        and ADS_Components.getComponentState ~= nil
        and ADS_Components.getComponentState(vehicle, componentId) ~= nil
        and not ADS_Components.isComponentInstalled(vehicle, componentId) then
        local statusId = COMPONENT_STATUS.DISMOUNTED
        local presentation, text = getComponentStatusPresentation(statusId)
        local descriptionText = vehicle.spec_AdvancedDamageSystemImplement ~= nil
            and getLocalizedText(IMPLEMENT_DISMOUNTED_DESCRIPTION.key, IMPLEMENT_DISMOUNTED_DESCRIPTION.fallback)
            or getComponentStatusDescription(statusId, nil)
        return {
            statusId = statusId,
            trigger = nil,
            presentation = presentation,
            text = text,
            color = presentation.color,
            description = descriptionText,
            metrics = {},
            resource = nil,
            stressRatio = nil,
            exact = false
        }
    end
    local statusId, trigger, resource, stressRatio =
        ADS_Maintenance.getConfirmedComponentStatus(report, componentId)
    if statusId ~= COMPONENT_STATUS.FAULT and ADS_Components ~= nil
        and ADS_Components.isPartDefectRevealed ~= nil
        and ADS_Components.isPartDefectRevealed(vehicle, componentId) then
        statusId, trigger = COMPONENT_STATUS.DEFECT, nil
    end
    local presentation, text = getComponentStatusPresentation(statusId)
    local items = report ~= nil and report.items or nil
    local record = items ~= nil and items.components ~= nil and items.components[componentId] or nil
    local metrics = createComponentMetrics(record, record ~= nil and record.fields or nil)
    for _, metric in ipairs(metrics) do
        if metric.noData ~= true and metric.barValue ~= nil then
            local value = math.clamp(tonumber(metric.barValue) or 0, 0, 1)
            if metric.barQuantized == true then
                value = getRoundedMetricSegments(value) / 5
            end
            metric.displayValue = value
            metric.color, metric.barColorIndex = getMetricBarColor(metric)
        end
    end
    return {
        statusId = statusId,
        trigger = trigger,
        presentation = presentation,
        text = text,
        color = presentation.color,
        description = getComponentStatusDescription(statusId, trigger),
        metrics = metrics,
        resource = resource,
        stressRatio = stressRatio,
        exact = record ~= nil and ADS_Maintenance.isConfirmedFieldExact(record, "resource")
    }
end

local function formatOrderActionName(subject, actionKey, actionFallback)
    return string.format(
        "%s - %s",
        subject,
        getLocalizedText(actionKey, actionFallback)
    )
end

local function getComponentQualityOptions()
    local partTypes = AdvancedDamageSystem.PART_TYPES
    return {
        {value = partTypes.USED, textKey = partTypes.USED, fallback = "Used"},
        {value = partTypes.AFTERMARKET, textKey = partTypes.AFTERMARKET, fallback = "Aftermarket"},
        {value = partTypes.OEM, textKey = partTypes.OEM, fallback = "OEM"},
        {value = partTypes.PREMIUM, textKey = partTypes.PREMIUM, fallback = "Premium"}
    }
end

local function getQualityOptions(qualityType)
    if qualityType == QUALITY_TYPE_COMPONENT then
        return getComponentQualityOptions()
    elseif qualityType == QUALITY_TYPE_CONSUMABLE then
        return CONSUMABLE_QUALITY_OPTIONS
    end
    return {}
end

local function getQualityOptionIndex(qualityType, quality)
    for index, option in ipairs(getQualityOptions(qualityType)) do
        if option.value == quality then
            return index
        end
    end
    return 1
end

local function getLocalizedQualityTexts(qualityType)
    local texts = {}
    for _, option in ipairs(getQualityOptions(qualityType)) do
        texts[#texts + 1] = getLocalizedText(option.textKey, option.fallback)
    end
    return texts
end

-- item (optional): a lubrication item takes the grease type recommended for
-- its point instead of the global consumable quality.
local function getDefaultQualityForType(self, qualityType, item)
    if item ~= nil and item.procedureType == ADS_Maintenance.PROCEDURE_TYPES.LUBRICATE
        and item.targetId ~= nil and ADS_Consumables.getRecommendedGreaseType ~= nil then
        local target = ADS_Maintenance.getLubricationTarget(self.vehicle, item.targetId, item.attachmentId)
        return ADS_Consumables.getRecommendedGreaseType(item.targetId, target or self.vehicle)
    end
    if qualityType == QUALITY_TYPE_COMPONENT then
        return self.defaultComponentQuality or AdvancedDamageSystem.PART_TYPES.OEM
    elseif qualityType == QUALITY_TYPE_CONSUMABLE then
        return self.defaultConsumableQuality or "ORIGINAL"
    end
    return nil
end

local function getRunningWorkOrder(vehicle)
    local workOrder = vehicle ~= nil and vehicle.getWorkOrder ~= nil
        and vehicle:getWorkOrder() or nil
    return workOrder ~= nil
        and workOrder.status == ADS_Maintenance.WORK_ORDER_STATUS.RUNNING
        and workOrder or nil
end

local function getActiveWorkshopType(self)
    local workOrder = getRunningWorkOrder(self.vehicle)
    return workOrder ~= nil and workOrder.workshopType or self.workshopType
end

local function getIsWorkshopOpen(self)
    if self.managementOnly then
        return ADS_Workshop.isOpen(self.workshopContext)
    end
    return ADS_Main == nil or ADS_Main.isWorkshopTypeOpen == nil
        or ADS_Main:isWorkshopTypeOpen(getActiveWorkshopType(self), self.vehicle)
end

-- The workshop context of the screen comes from the revision-backed cache of
-- ADS_Workshop, so every quote of the dialog resolves against the same state.
-- The signature poll below notices when a rebuilt context moved (night rates,
-- own workshop upgrades). A running work order quotes with its own workshop
-- type.
local function refreshWorkshopContext(self)
    local workshopType = getActiveWorkshopType(self)
    self.workshopContext = ADS_Workshop.getContext(workshopType, self.vehicle,
        self.managementOnly and {farmId = self.managementFarmId} or nil)
    self.workshopContextType = workshopType
    self.workshopContextVehicle = self.vehicle
    self.workshopContextSignature = ADS_Workshop.getContextSignature(self.workshopContext)
    return self.workshopContext
end

local function getWorkshopContext(self)
    if self.workshopContext == nil
        or self.workshopContextType ~= getActiveWorkshopType(self)
        or self.workshopContextVehicle ~= self.vehicle then
        return refreshWorkshopContext(self)
    end
    return self.workshopContext
end

local function usesNearbyParts(self)
    local ctx = getWorkshopContext(self)
    -- The player, and the own workshop staff without a storekeeper (C3).
    return ADS_Workshop.getQualitySource(ctx) == "nearbyParts"
        or (ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.usesPhysicalParts(ctx, self.vehicle))
end

local function getItemDescriptor(item, quality)
    return {type = item.procedureType, targetId = item.targetId, attachmentId = item.attachmentId,
        partType = item.procedureType == ADS_Maintenance.PROCEDURE_TYPES.REPLACE_COMPONENT
            and (quality or item.partType) or item.partType,
        consumableQuality = item.qualityType == QUALITY_TYPE_CONSUMABLE
            and (quality or item.consumableQuality) or item.consumableQuality}
end

-- The quality a new order position starts with. Stock materials (fluids,
-- grease, battery, air filter) keep the default when the workshop storage
-- holds enough of it, otherwise take another sufficient one; when nothing is
-- sufficient the default stays, so the shortage names what to buy.
local function getInitialItemQuality(self, item)
    local preferred = getDefaultQualityForType(self, item.qualityType, item)
    local descriptor = getItemDescriptor(item)
    if not usesNearbyParts(self) or not ADS_PlayerWorkshop.isStockProcedure(descriptor) then
        return preferred
    end
    local available = ADS_PlayerWorkshop.getAvailableQualities(self.vehicle,
        descriptor, self.partsInventory, getWorkshopContext(self))
    for _, option in ipairs(available) do
        if option.value == preferred then
            return preferred
        end
    end
    return available[1] ~= nil and available[1].value or preferred
end

local function getOrderItemQuality(self, item)
    if item == nil or item.qualityType == nil then
        return nil
    end
    local selected = self.orderQualityById[item.id]
    if selected ~= nil then
        return selected
    end
    if usesNearbyParts(self) and not ADS_PlayerWorkshop.isStockProcedure(getItemDescriptor(item)) then
        local available = ADS_PlayerWorkshop.getAvailableQualities(self.vehicle,
            getItemDescriptor(item), self.partsInventory, getWorkshopContext(self))
        if #available > 0 then
            return available[1].value
        end
    end
    return getInitialItemQuality(self, item)
end

local function getItemQualityOptions(self, item)
    local options = getQualityOptions(item.qualityType)
    if not usesNearbyParts(self) then
        return options
    end
    local allocation = self.orderPartsById ~= nil and self.orderPartsById[item.id] or nil
    local choices = ADS_PlayerWorkshop.getSelectableQualities(self.vehicle,
        getItemDescriptor(item, getOrderItemQuality(self, item)), self.partsInventory,
        allocation ~= nil and not allocation.allowed, getWorkshopContext(self))
    local filtered = {}
    for _, option in ipairs(options) do
        for _, choice in ipairs(choices) do
            if choice.value == option.value then
                filtered[#filtered + 1] = option
                break
            end
        end
    end
    return filtered
end

-- Catalog and cart use the same quality: a wishlist never silently switches
-- to another tier when stock changes. itemId names the order position of a
-- consumable, so its card is quoted with the material the order would use.
local function quoteDialogProcedure(self, descriptor, ctx, itemId)
    if itemId ~= nil and usesNearbyParts(self) and ADS_PlayerWorkshop.isStockProcedure(descriptor) then
        descriptor.consumableQuality = getOrderItemQuality(self, {id = itemId,
            procedureType = descriptor.type, targetId = descriptor.targetId,
            attachmentId = descriptor.attachmentId, qualityType = QUALITY_TYPE_CONSUMABLE})
    elseif usesNearbyParts(self) and ADS_Maintenance.getProcedurePartRequirement(descriptor) ~= nil then
        local component = descriptor.type == ADS_Maintenance.PROCEDURE_TYPES.REPLACE_COMPONENT
        local item = {id = (component and "component_" or "consumable_")
                .. tostring(descriptor.targetId)
                .. (descriptor.attachmentId ~= nil and "@" .. descriptor.attachmentId or "") .. "_replace",
            procedureType = descriptor.type, targetId = descriptor.targetId,
            attachmentId = descriptor.attachmentId,
            qualityType = component and QUALITY_TYPE_COMPONENT or QUALITY_TYPE_CONSUMABLE}
        local quality = getOrderItemQuality(self, item)
        if component then descriptor.partType = quality else descriptor.consumableQuality = quality end
    end
    return ADS_Maintenance.quoteProcedure(self.vehicle, descriptor, ctx,
        {partsInventory = self.partsInventory})
end

local function canAddQuotedItem(self, quote)
    return quote.allowed or (usesNearbyParts(self) and quote.blockedByWorkshop
        and ADS_PlayerWorkshop.isPartShortageReason(quote.reason))
end

-- One quote entry point for the order items: the descriptor carries the
-- selected part type or consumable quality, so the quoted price always
-- matches the quality the player picked. Items without a quality selector
-- quote with the part type their provider pinned.
local function getOrderItemQuote(self, item, quality, orderOptions)
    if item == nil or item.procedureType == nil or ADS_Maintenance == nil then
        return nil
    end
    local ctx = getWorkshopContext(self)
    local parts = self.orderSelection[item.id] == true and self.orderPartsById ~= nil
        and self.orderPartsById[item.id] or nil
    local stockFromStorage = self.orderSelection[item.id] == true and self.orderStockById ~= nil
        and self.orderStockById[item.id]
    local quote = ADS_Maintenance.quoteProcedure(self.vehicle, getItemDescriptor(item, quality),
        ctx, {orderOptions = orderOptions or {}, partsInventory = self.partsInventory,
            procedureFromStorage = parts ~= nil and parts.fromStorage or nil,
            stockFromStorage = stockFromStorage})
    if quote.allowed and parts ~= nil and not parts.allowed then
        quote.allowed, quote.reason, quote.blockedByWorkshop = false, parts.reason, true
    end
    return quote
end

local function getWorkshopBlockReason(self, quote)
    if quote ~= nil and not quote.allowed and quote.reason == "fluidTopUpNotRequired" then
        return getLocalizedText("ads_ws_detail_fluid_top_up_not_required",
            "There is enough fluid. No top-up is needed.")
    end
    if quote ~= nil and not quote.allowed and quote.reason == "workshopConsumableNotOffered"
        and ADS_PlayerWorkshop.isSelfService(getWorkshopContext(self)) then
        return getLocalizedText("ads_ws_detail_self_service_manual_replacement",
            "Self-service: replace it manually.")
    end
    if quote ~= nil and quote.blockedByWorkshop == true then
        return ADS_Workshop.formatReason(quote.reason, quote.reasonArgs)
    end
    -- Quotes remain available outside working hours so prices can be shown;
    -- the dialog's schedule gate still prevents adding these jobs.
    if (quote == nil or quote.allowed) and not getIsWorkshopOpen(self) then
        return ADS_Workshop.formatReason("workshopClosed")
    end
    return nil
end

-- The exact quote price of an item. Display code rounds through formatMoney
-- at output only: the order total travels to the server as
-- expectedTotalPrice and must match its unrounded sum.
local function getOrderItemPrice(self, item, qualityOverride)
    if item == nil then
        return 0
    end
    local quality = qualityOverride or getOrderItemQuality(self, item)
    local quote = getOrderItemQuote(self, item, quality)
    if quote == nil or quote.price == nil then
        return 0
    end
    return quote.price
end

local function getOrderItemMaterialPrice(self, item, qualityOverride)
    if item ~= nil and item.procedureType == ADS_Maintenance.PROCEDURE_TYPES.LUBRICATE then
        return 0
    end
    local quality = qualityOverride or getOrderItemQuality(self, item)
    local quote = getOrderItemQuote(self, item, quality)
    return quote ~= nil and math.max(tonumber(quote.materialPrice) or 0, 0) or 0
end

-- Work settled by the warranty shows "Warranty" in place of its zero price.
local function isOrderItemWarrantyCovered(self, item)
    if ADS_Warranty == nil or item == nil then
        return false
    end
    return ADS_Warranty.isQuoteCovered(
        getOrderItemQuote(self, item, getOrderItemQuality(self, item))
    )
end

local ACTION_PRICE_COLOR = {0.8513, 0.8513, 0.8513, 1}

local function formatExpandedActionPrice(self, item)
    local priceText = g_i18n:formatMoney(getOrderItemPrice(self, item), 0, true, false)
    local procedureTypes = ADS_Maintenance ~= nil and ADS_Maintenance.PROCEDURE_TYPES or nil
    local isFluidProcedure = procedureTypes ~= nil
        and (item.procedureType == procedureTypes.TOP_UP_FLUID
            or item.procedureType == procedureTypes.REPLACE_FLUID)
    local quote = getOrderItemQuote(self, item, getOrderItemQuality(self, item))
    if quote == nil then
        return priceText
    end
    if ADS_Warranty ~= nil and ADS_Warranty.isQuoteCovered(quote) then
        return getLocalizedText("ads_ws_warranty_price", "Warranty")
    end
    if quote.grade ~= nil then
        -- Fixed-size parts show the size grade the vehicle takes.
        return string.format(
            "%s (%s)",
            priceText,
            string.format(getLocalizedText("ads_ws_consumable_grade", "Size %s"), quote.grade)
        )
    end
    if not isFluidProcedure then
        return priceText
    end
    local liters = math.max(tonumber(quote.quantity) or 0, 0)
    return string.format(
        "%s (%s %s)",
        priceText,
        g_i18n:formatNumber(liters, 1),
        getLocalizedText("ads_ws_liters_unit", "L")
    )
end

local function getConditionStateForValue(value)
    value = tonumber(value)
    if value == nil then
        return AdvancedDamageSystem.STATES.UNKNOWN
    elseif value < 0.20 then
        return AdvancedDamageSystem.STATES.TERRIBLE
    elseif value < 0.40 then
        return AdvancedDamageSystem.STATES.BAD
    elseif value < 0.60 then
        return AdvancedDamageSystem.STATES.NORMAL
    elseif value < 0.80 then
        return AdvancedDamageSystem.STATES.GOOD
    end
    return AdvancedDamageSystem.STATES.EXCELLENT
end

local function cloneServiceRow(source, status)
    if source == nil then
        return nil
    end
    local row = {}
    for key, value in pairs(source) do
        if key == "detailMetrics" and type(value) == "table" then
            row.detailMetrics = {}
            for index, metric in ipairs(value) do
                row.detailMetrics[index] = {}
                for metricKey, metricValue in pairs(metric) do
                    row.detailMetrics[index][metricKey] = metricValue
                end
            end
        else
            row[key] = value
        end
    end
    row.status = status or row.status
    return row
end

local function setCellAttributeText(cell, attributeName, value)
    local element = cell ~= nil and cell:getAttribute(attributeName) or nil
    if element ~= nil then
        element:setText(value or "")
    end
end

local function setCellAttributeTextColor(cell, attributeName, color)
    local element = cell ~= nil and cell:getAttribute(attributeName) or nil
    if element ~= nil and color ~= nil then
        element:setTextColor(color[1], color[2], color[3], color[4])
    end
end

local function setCellAttributeVisible(cell, attributeName, visible)
    local element = cell ~= nil and cell:getAttribute(attributeName) or nil
    if element ~= nil then
        element:setVisible(visible)
    end
end

local function setCellAttributePositionPx(cell, attributeName, x, y)
    local element = cell ~= nil and cell:getAttribute(attributeName) or nil
    if element ~= nil then
        element:setPosition(unpack(GuiUtils.getNormalizedScreenValues(
            string.format("%dpx %dpx", x, y),
            element.position
        )))
    end
end

-- GUI element types expose different color APIs: a RoundCorner keeps its RGBA
-- in a plain table read by getColor(), while bitmaps use overlays.
local function setElementColor(element, color)
    if element == nil or color == nil then
        return false
    end
    if element.color ~= nil then
        element.color = {color[1], color[2], color[3], color[4]}
        return true
    end
    if element.setImageColor ~= nil then
        element:setImageColor(nil, color[1], color[2], color[3], color[4])
        return true
    end
    if element.setColor ~= nil then
        element:setColor(color[1], color[2], color[3], color[4])
        return true
    end
    return false
end

local function getUiPixelWidth()
    if GuiUtils == nil or GuiUtils.getNormalizedScreenValues == nil then
        return nil
    end
    local pixel = GuiUtils.getNormalizedScreenValues("1px 1px")
    local pixelWidth = pixel ~= nil and pixel[1] or nil
    if pixelWidth == nil or pixelWidth <= 0 or pixelWidth >= 0.1 then
        return nil
    end
    return pixelWidth
end

local function measureTextWidthPx(element, text, fontSizePx)
    local pixelWidth = getUiPixelWidth()
    if pixelWidth == nil then
        return nil
    end
    if element ~= nil and element.getTextWidth ~= nil then
        local ok, width = pcall(element.getTextWidth, element, false)
        if ok and type(width) == "number" and width > 0 then
            return width / pixelWidth
        end
    end
    return #tostring(text or "") * (tonumber(fontSizePx) or 10) * 0.66
end

-- Keeps an icon immediately to the left of centered text. textShiftPx matches
-- the text offset the button profile applies, so the icon follows the text.
local function alignIconToCenteredText(icon, textElement, containerWidthPx,
    iconSizePx, gapPx, iconYpx, text, fontSizePx, textShiftPx)
    if icon == nil then
        return
    end
    local textWidth = measureTextWidthPx(textElement, text, fontSizePx)
    if textWidth == nil then
        return
    end
    local textLeft = math.max((containerWidthPx - textWidth) * 0.5, 4)
        + (tonumber(textShiftPx) or 0)
    local iconX = math.max(textLeft - gapPx - iconSizePx, 4)
    local position = GuiUtils.getNormalizedScreenValues(
        string.format("%dpx %dpx", math.floor(iconX + 0.5), iconYpx)
    )
    icon:setPosition(position[1], position[2])
end

local function setElementBoundsPx(element, x, y, width, height)
    if element == nil then
        return
    end
    local position = GuiUtils.getNormalizedScreenValues(
        string.format("%.2fpx %.2fpx", x, y)
    )
    element:setPosition(position[1], position[2])
    local size = GuiUtils.getNormalizedScreenValues(
        string.format("%.2fpx %.2fpx", width, height)
    )
    element:setSize(size[1], size[2])
end

local function populateMetricBar(cell, prefix, metric)
    local track = cell:getAttribute(prefix .. "BarTrack")
    if track == nil then
        return false
    end

    local fill = cell:getAttribute(prefix .. "BarFill")
    local noDataPattern = cell:getAttribute(prefix .. "NoDataPattern")
    local valueElement = cell:getAttribute(prefix .. "Value")
    local visible = metric ~= nil
    local masked = visible and metric.masked == true
    local showNoData = visible and (metric.noData == true or masked)
    track:setVisible(visible and not metric.textOnly)
    setElementColor(
        track,
        showNoData and METRIC_BAR_NO_DATA_COLOR or METRIC_BAR_TRACK_COLOR
    )
    if noDataPattern ~= nil then
        noDataPattern:setVisible(showNoData)
        if showNoData then
            noDataPattern:setImageFilename(METRIC_BAR_NO_DATA_TEXTURE)
        end
    end
    if valueElement ~= nil then
        -- The value text is shown whenever the metric carries one; "no data"
        -- hides only the bar fill. Metrics that read through the bar alone
        -- keep an empty value slot.
        local showValue = visible and (masked or metric.value ~= "")
        valueElement:setVisible(showValue)
        valueElement:setText(showValue and metric.value or "")
        if masked then
            valueElement:setTextColor(0.6, 0.6, 0.6, 1)
        elseif visible and metric.noData == true then
            valueElement:setTextColor(
                METRIC_VALUE_MUTED_COLOR[1],
                METRIC_VALUE_MUTED_COLOR[2],
                METRIC_VALUE_MUTED_COLOR[3],
                METRIC_VALUE_MUTED_COLOR[4]
            )
        end
    end
    if fill == nil then
        return true
    end

    local hasBarValue = visible and metric.noData ~= true
        and metric.barValue ~= nil and not masked
    fill:setVisible(hasBarValue)
    if not hasBarValue then
        return true
    end

    local displayValue = math.clamp(tonumber(metric.barValue) or 0, 0, 1)
    if metric.barQuantized == true then
        displayValue = getRoundedMetricSegments(displayValue) / 5
    end
    fill:setSize(track.size[1] * displayValue, nil)
    local color = getMetricBarColor(metric)
    setElementColor(fill, color)
    if valueElement ~= nil then
        valueElement:setTextColor(color[1], color[2], color[3], color[4])
    end
    return true
end

local PERFORMANCE_COLUMNS = 2

-- Performance rows of the last inspection. Each row holds two readings and
-- mirrors the maintenance log entry layout: icon, label, description, value
-- and a small bar. The values come from the same builder the log uses.
local function buildPerformanceCells(vehicle, entry)
    if vehicle == nil or entry == nil or ADS_MaintenanceLogDialog == nil
        or ADS_MaintenanceLogDialog.buildHistoricalVehicleSpecs == nil then
        return {}
    end
    local resolvedEntry = ADS_MaintenanceLogDialog.resolveHistoricalEntry ~= nil
        and ADS_MaintenanceLogDialog.resolveHistoricalEntry(vehicle, entry) or entry
    local cells = {}
    for _, spec in ipairs(ADS_MaintenanceLogDialog.buildHistoricalVehicleSpecs(
        vehicle, resolvedEntry, true)) do
        local presentation = ADS_MaintenanceLogDialog.getVehicleSpecPresentation ~= nil
            and ADS_MaintenanceLogDialog.getVehicleSpecPresentation(spec.key) or {}
        local rawValue = spec.ratio
        if rawValue == nil then
            rawValue = spec.value
        end
        local valueText
        if rawValue == nil then
            valueText = getLocalizedText("ads_report_state_not_available", "N/A")
        elseif spec.kind == "text" then
            local parts = {}
            for _, textKey in ipairs(spec.textKeys or {spec.textKey}) do
                parts[#parts + 1] = getLocalizedText(textKey, textKey)
            end
            valueText = table.concat(parts, "; ")
        elseif spec.kind == "pair" and spec.currentValue ~= nil
            and spec.nominalValue ~= nil then
            local unitText = spec.unit ~= nil and spec.unit ~= "" and (" " .. spec.unit) or ""
            valueText = string.format(
                "%d%s / %d%s",
                math.floor((tonumber(spec.currentValue) or 0) + 0.5),
                unitText,
                math.floor((tonumber(spec.nominalValue) or 0) + 0.5),
                unitText
            )
            local labels = {}
            for _, textKey in ipairs(spec.textKeys or {}) do
                labels[#labels + 1] = getLocalizedText(textKey, textKey)
            end
            if #labels > 0 then
                valueText = valueText .. "; " .. table.concat(labels, "; ")
            end
        else
            valueText = formatWorkshopPercent(rawValue, spec.inverted == true)
        end

        local barRatio = tonumber(spec.ratio)
        if barRatio == nil then
            barRatio = tonumber(spec.value)
        end
        if barRatio ~= nil and spec.inverted == true then
            local ideal = (tonumber(spec.ideal) or 100) / 100
            local barMax = (tonumber(spec.barMax) or 130) / 100
            barRatio = 1 - math.max(barRatio - ideal, 0)
                / math.max(barMax - ideal, 0.001)
        end
        if barRatio ~= nil then
            barRatio = math.clamp(barRatio, 0, 1)
        end
        cells[#cells + 1] = {
            label = getLocalizedText(presentation.labelKey or spec.key, spec.key),
            description = getLocalizedText(presentation.descriptionKey, ""),
            icon = presentation.icon,
            value = valueText,
            barValue = barRatio,
            barQuantized = false,
            badWhenHigh = false,
            performancePalette = true,
            colorIndex = spec.colorIndex,
            group = spec.group,
            noData = barRatio == nil
        }
    end
    return cells
end

-- The overview reads like a book: the left column is read to its end before
-- the right one starts. The left column always holds at least the first half
-- of the readings, and the split walks on to the next vehicle-system boundary
-- so the related readings share one column.
local function buildPerformanceRows(vehicle, entry)
    local cells = buildPerformanceCells(vehicle, entry)
    local count = #cells
    if count == 0 then
        return {}
    end
    local split = count
    if count > 1 then
        split = math.ceil(count / 2)
        for index = split, count - 1 do
            if cells[index].group ~= cells[index + 1].group then
                split = index
                break
            end
        end
    end
    local rows = {}
    for rowIndex = 1, math.max(split, count - split) do
        local rowCells = {}
        local leftCell = cells[rowIndex]
        local rightCell = cells[split + rowIndex]
        if leftCell ~= nil then
            rowCells[#rowCells + 1] = leftCell
        end
        if rightCell ~= nil then
            rowCells[#rowCells + 1] = rightCell
        end
        if #rowCells > 0 then
            rows[#rows + 1] = {
                isPerformanceRow = true,
                performanceCells = rowCells
            }
        end
    end
    return rows
end

local function populatePerformanceRow(cell, row, masked)
    for index = 1, PERFORMANCE_COLUMNS do
        local metric = row.performanceCells ~= nil
            and row.performanceCells[index] or nil
        local displayMetric = metric
        if masked and metric ~= nil then
            -- While work is running the readings are being established, so the
            -- values are hidden behind an inspection placeholder.
            displayMetric = {
                label = metric.label,
                description = metric.description,
                icon = metric.icon,
                value = getLocalizedText("ads_ws_inspecting", "Inspecting..."),
                masked = true,
                noData = false
            }
        end
        local prefix = "spec" .. index
        local icon = cell:getAttribute(prefix .. "Icon")
        if icon ~= nil then
            if metric ~= nil and metric.icon ~= nil then
                icon:setImageFilename(WORKSHOP_ICON_DIRECTORY .. metric.icon)
                icon:setVisible(true)
            else
                icon:setVisible(false)
            end
        end
        setCellAttributeText(cell, prefix .. "Label",
            metric ~= nil and metric.label or "")
        setCellAttributeVisible(cell, prefix .. "Label", metric ~= nil)
        setCellAttributeText(cell, prefix .. "Description",
            metric ~= nil and metric.description or "")
        setCellAttributeVisible(cell, prefix .. "Description", metric ~= nil)
        populateMetricBar(cell, prefix, displayMetric)
    end
end

-- Work time as the window shows it: game hours, or real minutes when the
-- player does the work in person (ADS_Workshop realSecondsPerWorkHour).
local function formatWorkHours(self, hours)
    hours = tonumber(hours) or 0
    local realSeconds = ADS_Workshop.getRealSecondsPerWorkHour(getWorkshopContext(self))
    local unitKey, unitFallback, value = "ads_ws_hours_unit", "h", hours
    if realSeconds > 0 then
        unitKey, unitFallback, value = "ads_ws_minutes_unit", "min", hours * realSeconds / 60
    end
    local unit = getLocalizedText(unitKey, unitFallback)
    local roundedToTenth = math.floor(value * 10 + 0.5) / 10
    local format = math.abs(value - roundedToTenth) < 0.001 and "%.1f %s" or "%.2f %s"
    return string.format(format, value, string.upper(unit))
end

local function formatOrderItemHours(self, item)
    return formatWorkHours(self, item ~= nil and item.hours or 0)
end

local function setQualityOptionArrowsVisible(option, visible)
    for _, arrow in ipairs({option.leftButtonElement, option.rightButtonElement}) do
        if arrow ~= nil then
            arrow:setVisible(visible)
        end
    end
end

local function formatClock(hourValue)
    local totalMinutes = math.floor(((tonumber(hourValue) or 0) % 24) * 60 + 0.5)
    return string.format("%02d:%02d", math.floor(totalMinutes / 60) % 24, totalMinutes % 60)
end

local function getOrderId(element)
    return element ~= nil and (element.adsOrderId or element.name) or nil
end

local function ensureTrailingColon(text)
    return tostring(text or ""):gsub("%s*:%s*$", "") .. ":"
end

-- The order total and the order descriptors are built from the same set: the
-- selected items that are not disabled. A disabled item is never sent to the
-- server and must not move the compared total either.
local function getSelectedOrderItems(self)
    local items = {}
    for _, item in ipairs(ORDER_ITEMS) do
        if self.orderSelection[item.id] == true and item.disabled ~= true then
            items[#items + 1] = item
        end
    end
    return items
end

-- The exact total the server bills: the unrounded quote prices plus the shop
-- supplies, summed exactly like ADS_Maintenance.updateWorkOrderTotals. This
-- sum is compared on the server; every displayed price is rounded at output.
local function getSelectedOrderTotals(self, orderOptions)
    local quotes = {}
    for _, item in ipairs(getSelectedOrderItems(self)) do
        quotes[#quotes + 1] = getOrderItemQuote(self, item,
            getOrderItemQuality(self, item), orderOptions)
    end
    local totals = ADS_Maintenance.calculateOrderTotals(self.vehicle,
        getWorkshopContext(self), quotes, orderOptions)
    return totals.totalPrice, totals.workHours, totals.suppliesPrice, totals, quotes
end

local function getSelectedProcedureDescriptors(self)
    local descriptors = {}
    for _, item in ipairs(getSelectedOrderItems(self)) do
        if item.procedureType ~= nil then
            descriptors[#descriptors + 1] = getItemDescriptor(item, getOrderItemQuality(self, item))
        end
    end
    return descriptors
end

local function getOrderItemForProcedure(procedure)
    for _, item in ipairs(ORDER_ITEMS) do
        if item.procedureType == procedure.type and item.targetId == procedure.targetId
            and item.attachmentId == procedure.attachmentId then
            return item
        end
    end
    return nil
end

-- Firmware and transmission tuning are single-choice: while one work of an
-- exclusive group sits in the order, its alternatives stay locked.
local function isAdditionalWorkSiblingSelected(self, workId)
    local definition = ADS_Maintenance.getAdditionalWorkDefinition(workId)
    local exclusiveGroup = definition ~= nil and definition.exclusiveGroup or nil
    if exclusiveGroup == nil then
        return false
    end
    for _, other in ipairs(ADS_Maintenance.getAdditionalWorkDefinitions()) do
        if other.id ~= workId and other.exclusiveGroup == exclusiveGroup
            and self.orderSelection["additional_" .. other.id] == true then
            return true, "additional_" .. other.id
        end
    end
    return false
end

-- Additional works are ordinary cart positions: they are registered together
-- with the rest of the order items so the same selection, totals and start-work
-- flow applies to them.
local function registerAdditionalWorkOrderItems(self)
    local actions = {}
    local procedureTypes = ADS_Maintenance ~= nil
        and ADS_Maintenance.PROCEDURE_TYPES or nil
    if procedureTypes == nil or procedureTypes.ADDITIONAL_WORK == nil
        or ADS_Maintenance.quoteProcedure == nil or ADS_Maintenance.getAdditionalWorkDefinitions == nil then
        return actions
    end

    local workshopContext = getWorkshopContext(self)
    local isSelfService = ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isSelfService(workshopContext)
    for _, base in ipairs(ADS_Maintenance.getAdditionalWorkDefinitions()) do
        local definition = ADS_Maintenance.getAdditionalWorkAction(self.vehicle, base.id)
        actions[#actions + 1] = definition
        -- Both fan choices replace the drive. Share the repair row's exclusion
        -- group so the player cannot pay for two replacements in one order.
        if definition.replacesComponent ~= nil then
            local replacement = "component_" .. definition.replacesComponent .. "_replace"
            local group = EXCLUSIVE_ACTIONS[replacement]
            if group ~= nil then
                setExclusiveActions({"additional_" .. definition.id, replacement, unpack(group)})
            end
        end
        local quote = quoteDialogProcedure(self, {
            type = procedureTypes.ADDITIONAL_WORK,
            targetId = definition.id
        }, workshopContext)
        registerOrderItem({
            id = "additional_" .. definition.id,
            name = getLocalizedText(definition.nameKey, definition.name),
            price = quote.price or 0,
            hours = quote.price ~= nil
                and quote.workHours or (tonumber(definition.baseHours) or 0),
            icon = definition.icon,
            iconDirectory = WORKSHOP_ICON_DIRECTORY,
            procedureType = procedureTypes.ADDITIONAL_WORK,
            targetId = definition.id,
            disabled = isSelfService or not quote.allowed
        })
    end
    return actions
end

-- ==========================================================
--                      ORDER ITEM PROVIDERS
-- ==========================================================

local orderItemProviders = {}
local orderItemProviderOrder = {}

local function insertOrderItemProvider(id, provider)
    if orderItemProviders[id] ~= nil then
        orderItemProviders[id] = provider
        return
    end
    orderItemProviders[id] = provider
    local position = #orderItemProviderOrder + 1
    for index, existingId in ipairs(orderItemProviderOrder) do
        local existing = orderItemProviders[existingId]
        if provider.priority < existing.priority
            or (provider.priority == existing.priority
                and tostring(id) < tostring(existingId)) then
            position = index
            break
        end
    end
    table.insert(orderItemProviderOrder, position, id)
end

--- Registers an order item provider offering the positions of custom
--- procedure types registered through ADS_Maintenance.registerProcedureType.
--- getItems(dialog, vehicle, ctx) returns item tables:
---   {type, targetId, partType?, consumableQuality?,        -- descriptor
---    nameKey?, name?, icon?, iconDirectory?, qualityType?, -- presentation
---    descriptionKey?, description?}
--- The dialog prices, times and gates every item through
--- ADS_Maintenance.quoteProcedure, so a provider never calculates prices,
--- hours or availability. An item is identified by its provider id, type and
--- targetId. A sectionId of a known additional works section places the item
--- there; anything else lands in the shared common section, so connecting a
--- provider never needs a change to this dialog or its XML layout. Order
--- conflicts come from the ADS_Maintenance procedure conflicts, not the UI.
--- unregisterOrderItemProvider removes a provider from both registries when
--- an extension no longer offers its custom order positions.
function ADS_WorkshopDialog.registerOrderItemProvider(id, definition)
    definition = type(definition) == "table" and definition or {}
    insertOrderItemProvider(id, {
        id = id,
        priority = tonumber(definition.priority) or 0,
        sectionId = definition.sectionId,
        getItems = definition.getItems
    })
    if ADS_Workshop ~= nil and ADS_Workshop.invalidateContexts ~= nil then
        ADS_Workshop.invalidateContexts()
    end
end

function ADS_WorkshopDialog.unregisterOrderItemProvider(id)
    if orderItemProviders[id] == nil then
        return false
    end
    orderItemProviders[id] = nil
    for index, providerId in ipairs(orderItemProviderOrder) do
        if providerId == id then
            table.remove(orderItemProviderOrder, index)
            break
        end
    end
    if ADS_Workshop ~= nil and ADS_Workshop.invalidateContexts ~= nil then
        ADS_Workshop.invalidateContexts()
    end
    return true
end

-- Provider positions are ordinary cart items; their cards are collected for
-- the additional works page while the items are registered below.
local function registerProviderOrderItems(self)
    self.providerCards = {}
    if ADS_Maintenance == nil or ADS_Maintenance.quoteProcedure == nil then
        return
    end
    local workshopContext = getWorkshopContext(self)
    local isSelfService = ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isSelfService(workshopContext)
    for _, providerId in ipairs(orderItemProviderOrder) do
        local provider = orderItemProviders[providerId]
        if provider.getItems ~= nil then
            for _, item in ipairs(provider.getItems(self, self.vehicle, workshopContext) or {}) do
                if item.type ~= nil then
                    local itemId = "provider_" .. tostring(providerId)
                        .. "_" .. tostring(item.type) .. "_" .. tostring(item.targetId or "")
                    local quote = quoteDialogProcedure(self, {
                        type = item.type,
                        targetId = item.targetId,
                        partType = item.partType,
                        consumableQuality = item.consumableQuality
                    }, workshopContext)
                    local name = getLocalizedText(item.nameKey, item.name)
                    registerOrderItem({
                        id = itemId,
                        name = name,
                        price = quote.price or 0,
                        hours = quote.price ~= nil and quote.workHours or 0,
                        icon = item.icon,
                        iconDirectory = item.iconDirectory,
                        qualityType = item.qualityType,
                        partType = item.partType,
                        consumableQuality = item.consumableQuality,
                        procedureType = item.type,
                        targetId = item.targetId,
                        disabled = isSelfService or not canAddQuotedItem(self, quote)
                    })
                    self.providerCards[#self.providerCards + 1] = {
                        itemId = itemId,
                        sectionId = provider.sectionId,
                        title = name,
                        icon = item.icon,
                        iconDirectory = item.iconDirectory,
                        descriptionKey = item.descriptionKey,
                        description = item.description or ""
                    }
                end
            end
        end
    end
end

-- Additional works are grouped into themed sections; each list row holds up
-- to three cards, so the whole page scrolls instead of squeezing the content.
local ADDITIONAL_WORK_SECTIONS = {
    {id = "engine", titleKey = "ads_ws_additional_section_engine", fallback = "Engine tuning"},
    {id = "transmission", titleKey = "ads_ws_additional_section_transmission", fallback = "Transmission tuning"},
    {id = "body", titleKey = "ads_ws_additional_section_body", fallback = "Body works"},
    {id = "upgrades", titleKey = "ads_ws_additional_section_upgrades", fallback = "Upgrades"}
}

-- Provider items whose sectionId matches no dialog section share one common
-- section at the end of the page, so a new procedure type never needs an XML
-- change.
local COMMON_PROVIDER_SECTION = {
    id = "provider",
    titleKey = "ads_ws_additional_section_other",
    fallback = "Other work"
}

local function buildAdditionalWorkSections(self, actions)
    if self.vehicle ~= nil and self.vehicle.spec_AdvancedDamageSystemImplement ~= nil then
        return {}
    end
    local cardsBySectionId = {}
    local function getSectionCards(sectionId)
        local cards = cardsBySectionId[sectionId]
        if cards == nil then
            cards = {}
            cardsBySectionId[sectionId] = cards
        end
        return cards
    end

    -- Every configured work is listed in every workshop: a work the vehicle,
    -- the workshop type or the own workshop staff cannot do stays visible and
    -- its card names the reason.
    for _, definition in ipairs(actions) do
        for _, section in ipairs(ADDITIONAL_WORK_SECTIONS) do
            if definition.section == section.id then
                getSectionCards(section.id)[#getSectionCards(section.id) + 1] = {
                    definition = definition,
                    itemId = "additional_" .. definition.id
                }
                break
            end
        end
    end

    local commonCards = {}
    for _, card in ipairs(self.providerCards or {}) do
        local matchedSection = nil
        for _, section in ipairs(ADDITIONAL_WORK_SECTIONS) do
            if section.id == card.sectionId then
                matchedSection = section
                break
            end
        end
        if matchedSection ~= nil then
            getSectionCards(matchedSection.id)[#getSectionCards(matchedSection.id) + 1] = card
        else
            commonCards[#commonCards + 1] = card
        end
    end

    local sections = {}
    local function appendSection(definition, cards)
        if #cards == 0 then
            return
        end
        local rows = {}
        for _, card in ipairs(cards) do
            local currentRow = rows[#rows]
            if currentRow == nil or #currentRow.cards >= 3 then
                currentRow = {cards = {}}
                rows[#rows + 1] = currentRow
            end
            currentRow.cards[#currentRow.cards + 1] = card
        end
        sections[#sections + 1] = {
            id = definition.id,
            title = getLocalizedText(definition.titleKey, definition.fallback),
            items = rows
        }
    end
    for _, section in ipairs(ADDITIONAL_WORK_SECTIONS) do
        appendSection(section, cardsBySectionId[section.id] or {})
    end
    appendSection(COMMON_PROVIDER_SECTION, commonCards)
    return sections
end

local PROCEDURE_STATUS_PRESENTATIONS = nil

local function getProcedureStatusPresentation(procedureType)
    if PROCEDURE_STATUS_PRESENTATIONS == nil then
        local procedureTypes = ADS_Maintenance ~= nil and ADS_Maintenance.PROCEDURE_TYPES or nil
        if procedureTypes == nil then
            return nil
        end
        PROCEDURE_STATUS_PRESENTATIONS = {
            [procedureTypes.INSPECTION] = {
                key = "ads_ws_progress_action_inspection",
                fallback = "vehicle inspection"
            },
            [procedureTypes.REPAIR_COMPONENT] = {
                key = "ads_ws_progress_action_repair",
                fallback = "repair"
            },
            [procedureTypes.REPLACE_COMPONENT] = {
                key = "ads_ws_progress_action_replace_component",
                fallback = "component replacement"
            },
            [procedureTypes.DISMANTLE_COMPONENT] = {
                key = "ads_ws_progress_action_dismantle_component",
                fallback = "component dismantling"
            },
            [procedureTypes.INSTALL_COMPONENT] = {
                key = "ads_ws_progress_action_install_component",
                fallback = "component installation"
            },
            [procedureTypes.QUICK_FIX_COMPONENT] = {
                key = "ads_ws_progress_action_quick_fix",
                fallback = "quick fix"
            },
            [procedureTypes.TOP_UP_FLUID] = {
                key = "ads_ws_progress_action_top_up_fluid",
                fallback = "fluid top-up"
            },
            [procedureTypes.REPLACE_FLUID] = {
                key = "ads_ws_progress_action_replace_fluid",
                fallback = "fluid replacement"
            },
            [procedureTypes.REPLACE_CONSUMABLE] = {
                key = "ads_ws_progress_action_replace_consumable",
                fallback = "consumable replacement"
            },
            [procedureTypes.LUBRICATE] = {
                key = "ads_ws_progress_action_lubricate",
                fallback = "lubrication"
            },
            [procedureTypes.TIGHTEN_FASTENERS] = {
                key = "ads_ws_progress_action_tighten_fasteners",
                fallback = "fastener tightening"
            },
            [procedureTypes.REPAINT] = {
                key = "ads_ws_progress_action_repaint",
                fallback = "repainting"
            },
            [procedureTypes.ADDITIONAL_WORK] = {
                key = "ads_ws_progress_action_additional",
                fallback = "additional work"
            }
        }
    end
    return PROCEDURE_STATUS_PRESENTATIONS[procedureType]
end

local function getProcedureTargetName(procedure, vehicle)
    if procedure == nil or procedure.targetId == nil or procedure.targetId == "" then
        return nil
    end
    local component = ADS_Components ~= nil
        and ADS_Components.getComponentDefinition ~= nil
        and ADS_Components.getComponentDefinition(procedure.targetId) or nil
    if component ~= nil then
        return getLocalizedText(component.name, procedure.targetId)
    end
    for _, consumable in ipairs(CONSUMABLE_CATALOG) do
        if consumable.id == procedure.targetId then
            return getLocalizedText(ADS_Consumables.getConsumableNameKey(
                vehicle, consumable.id, consumable.nameKey), consumable.name)
        end
    end
    local additionalWork = ADS_Maintenance.getAdditionalWorkDefinition(procedure.targetId)
    if additionalWork ~= nil then
        return getLocalizedText(additionalWork.nameKey, additionalWork.name)
    end
    return tostring(procedure.targetId)
end

local function getProcedureOperationText(procedure, vehicle)
    if procedure == nil then
        return getLocalizedText(
            "ads_ws_work_status_active_unknown",
            "Preparing the next operation"
        )
    end
    local presentation = getProcedureStatusPresentation(procedure.type)
    local action = presentation ~= nil
        and getLocalizedText(presentation.key, presentation.fallback)
        or tostring(procedure.type or "-")
    local target = getProcedureTargetName(procedure, vehicle)
    return target ~= nil and string.format("%s — %s", action, target) or action
end

local function getWorkshopPausedStatusTexts(self)
    local openHour = ADS_Workshop.getScheduleHours(
        ADS_Workshop.resolveContext(getActiveWorkshopType(self), self.vehicle)
    )
    return getLocalizedText(
        "ads_ws_work_status_paused",
        "All work is paused because the workshop is closed."
    ), string.format(
        getLocalizedText(
            "ads_ws_work_status_resume",
            "Work will resume at %s."
        ),
        formatClock(openHour)
    )
end

-- The progress status and operation are cached for the overview status card,
-- which shows them while an inspection or a work order is running.
local function setWorkProgressStatus(self, statusText, operationText)
    self.workProgressStatusValue = statusText or ""
    self.workProgressOperationValue = operationText or ""
end

local function getServicePackageDefinitions()
    local workshopConfig = ADS_Config ~= nil
        and ADS_Config.MAINTENANCE ~= nil
        and ADS_Config.MAINTENANCE.WORKSHOP or nil
    return workshopConfig ~= nil and workshopConfig.SERVICE_PACKAGES or {}
end

local function getServicePackageDefinition(packageId)
    for _, definition in ipairs(getServicePackageDefinitions()) do
        if definition.id == packageId then
            return definition
        end
    end
    return nil
end

local function formatServicePackageInterval(multiplier)
    local maintenanceConfig = ADS_Config ~= nil and ADS_Config.MAINTENANCE or nil
    local baseInterval = ADS_Config.getConsumablesWearIntervalHours()
    local interval = math.max(baseInterval * (tonumber(multiplier) or 1), 0)
    local roundedInterval = math.floor(interval * 10 + 0.5) / 10
    local value = math.abs(roundedInterval - math.floor(roundedInterval + 0.5)) < 0.001
        and string.format("%d", math.floor(roundedInterval + 0.5))
        or string.format("%.1f", roundedInterval)
    return string.format("%s %s", value, string.upper(getLocalizedText("ads_ws_hours_unit", "h")))
end

function ADS_WorkshopDialog.register()
    local dialog = ADS_WorkshopDialog.new()
    g_gui:loadGui(modDirectory .. "gui/dialogs/workshop/ADS_WorkshopDialog.xml", "ADS_WorkshopDialog", dialog)
    dialog:loadPrototypeIcons()
    dialog:loadWorkshopIcons()
    ADS_WorkshopDialog.INSTANCE = dialog
end

function ADS_WorkshopDialog.new(target, customMt)
    local dialog = MessageDialog.new(target, customMt or ADS_WorkshopDialog_mt)
    dialog.vehicle = nil
    dialog.isDialogOpen = false
    dialog.lastObservedStatus = nil
    dialog.activePage = "overview"
    dialog.orderSelection = {}
    dialog.orderQualityById = {}
    dialog.orderListItems = {}
    dialog.defaultConsumableQuality = "ORIGINAL"
    dialog.defaultComponentQuality = AdvancedDamageSystem.PART_TYPES.OEM
    dialog.inspectionComplete = false
    dialog.inspectionInProgress = false
    dialog.inspectionElapsed = 0
    dialog.maintenanceData = {}
    dialog.repairData = {}
    dialog.maintenanceSections = {}
    dialog.repairSections = {}
    dialog.overviewSections = {}
    dialog.additionalWorkSections = {}
    dialog.expandedServiceRows = {}
    dialog.headerTimeElapsed = 0
    dialog.workOrderRequestPending = false
    dialog.lastObservedWorkOrderStatus = nil
    dialog.lastObservedCompletedCount = 0
    dialog.lastObservedPendingCount = 0
    dialog.lastWorkshopOpen = nil
    dialog.lastInspectionStale = nil
    return dialog
end

-- The call-out from the pre-shift inspection only calls the hired mobile
-- workshop in an emergency: its window changes nothing else (no workshop
-- type, no executor, no service interval).
local function isCallOut(dialog)
    return dialog.callOut == true
end

local function bindWorkshopSite(dialog, vehicle, point)
    dialog.workshopSite = point ~= nil and ADS_Workshop.getWorkshopSite(vehicle, point) or nil
    dialog.workshopSitePoint = dialog.workshopSite ~= nil and point or nil
    dialog.workshopSiteKey = ADS_Workshop.getSiteKey(dialog.workshopSite)
    dialog.workshopSiteType = dialog.workshopSite ~= nil
        and ADS_Workshop.getSiteType(dialog.workshopSite, point) or nil
    dialog.workshopSiteEditable = dialog.workshopSiteKey ~= nil
        and ADS_Workshop.checkSiteTypeChange(vehicle, dialog.workshopSiteKey, vehicle:getOwnerFarmId())
end

--- options.callOut: the emergency call of the hired mobile workshop from the
--- pre-shift inspection (with workshopType MOBILE). A listed UEY vehicle
--- opens too: its quotes allow inspections only (ADS_UsedVehicles).
function ADS_WorkshopDialog.show(vehicle, workshopType, sellingPoint, options)
    if ADS_WorkshopDialog.INSTANCE == nil then
        ADS_WorkshopDialog.register()
    end

    if ADS_Maintenance.getVehicleSpec(vehicle) == nil
        or (vehicle.spec_AdvancedDamageSystemImplement ~= nil and not ADS_Maintenance.isWorkshopVehicle(vehicle)) then
        return
    end

    local dialog = ADS_WorkshopDialog.INSTANCE
    dialog.callOut = type(options) == "table" and options.callOut == true
    dialog.managementOnly = false
    dialog.managementFarmId = nil
    dialog.workshopContext = nil
    dialog.vehicle = vehicle
    dialog.workshopType = ADS_Workshop.normalizeType(workshopType)
        or ADS_Workshop.detectWorkshopType(g_workshopScreen)
    -- An explicit self-service opening must not inherit the last vanilla screen.
    local point = sellingPoint
    if point == nil and workshopType == nil and g_workshopScreen ~= nil then
        point = g_workshopScreen.owner
    elseif point == nil and workshopType == AdvancedDamageSystem.WORKSHOP.PLAYER then
        point = ADS_OwnWorkshop.getSite(vehicle)
    end
    bindWorkshopSite(dialog, vehicle, point)
    if workshopType == nil and dialog.workshopSiteType ~= nil then
        dialog.workshopType = dialog.workshopSiteType
    end
    ADS_WorkshopDialog.resolveExecutor(dialog, vehicle)
    dialog.lastObservedStatus = vehicle:getCurrentStatus()

    dialog:updateScreen()
    g_gui:showDialog("ADS_WorkshopDialog")
end

-- Management has its own farm/building context; no vehicle is synthesized.
function ADS_WorkshopDialog.showManagement(placeable, point, farmId)
    if not ADS_OwnWorkshop.canManageSite(placeable, point, farmId) then
        return
    end
    if ADS_WorkshopDialog.INSTANCE == nil then
        ADS_WorkshopDialog.register()
    end
    local dialog = ADS_WorkshopDialog.INSTANCE
    dialog.vehicle = nil
    dialog.callOut = false
    dialog.managementOnly = true
    dialog.managementFarmId = farmId
    dialog.workshopType = AdvancedDamageSystem.WORKSHOP.OWN
    dialog.workshopSite = placeable
    dialog.workshopSitePoint = point
    dialog.workshopSiteKey = nil
    dialog.workshopSiteEditable = false
    dialog.executorSwitch = false
    dialog.staffWorkshopType = nil
    dialog.workshopContext = nil
    dialog:updateScreen()
    g_gui:showDialog("ADS_WorkshopDialog")
end

function ADS_WorkshopDialog:updateManagementHeader()
    local record = ADS_OwnWorkshop.getRecord(self.managementFarmId)
    local farm = g_farmManager:getFarmById(self.managementFarmId)
    self.managementNameValue:setText(self.workshopSite:getName())
    self.managementFarmValue:setText(string.format("%s · %s",
        g_i18n:getText("ads_own_manage_subtitle"), farm ~= nil and farm.name or ""))
    local ctx = getWorkshopContext(self)
    local openHour, closeHour = ADS_Workshop.getScheduleHours(ctx)
    self.managementHoursValue:setText(ADS_Workshop.isAlwaysAvailable(ctx)
        and getLocalizedText("ads_own_info_hours_always", "around the clock")
        or formatClock(openHour) .. "–" .. formatClock(closeHour))
    self.managementBaysValue:setText(string.format("%d/%d", #(record.bays or {}),
        ADS_OwnWorkshop.getBayCount(record, self.managementFarmId)))
    self.managementImage:setImageFilename(WORKSHOP_ICON_DIRECTORY .. "workshop_type_owned.dds")
end

function ADS_WorkshopDialog:updateBalance()
    if g_currentMission == nil then
        return
    end
    local balanceText = g_i18n:formatMoney(math.floor(g_currentMission:getMoney()), 0, true, false)
    self.balanceElement:setText(balanceText)
    ADS_Utils.updateMoneyBoxLayout(self.balanceTitleElement, self.balanceElement,
        self.moneyBox, self.moneyBoxBg, g_i18n:getText("ui_balance"), balanceText)
end

-- C4: in the own workshop and the own mobile workshop the work is done
-- either by the player or by the staff. The wrench opens the window with the
-- player selected; the vanilla trigger opens it with the staff, or with the
-- player when nobody is hired. staffWorkshopType is the staff type of the
-- place (OWN or OWN_MOBILE).
function ADS_WorkshopDialog.resolveExecutor(dialog, vehicle)
    local types = AdvancedDamageSystem.WORKSHOP
    local workshopType = dialog.workshopType
    local switchable = false
    dialog.staffWorkshopType = nil
    dialog.executorSwitch = false
    if workshopType == types.PLAYER and ADS_Workshop.hasServicePartner(vehicle, g_currentMission:getFarmId()) then
        return false
    end
    if ADS_OwnWorkshop ~= nil and vehicle ~= nil then
        if workshopType == types.OWN and ADS_OwnWorkshop.getGuestProvider(vehicle) ~= nil then
            return false
        end
        if ADS_OwnWorkshop.isStaffType(workshopType) then
            switchable = true
            dialog.staffWorkshopType = workshopType
        elseif workshopType == types.PLAYER and ADS_OwnWorkshop.getSiteWorkshopType ~= nil then
            dialog.staffWorkshopType = ADS_OwnWorkshop.getSiteWorkshopType(vehicle)
            switchable = dialog.staffWorkshopType ~= nil
        end
    end
    dialog.executorSwitch = switchable
    if switchable and workshopType == dialog.staffWorkshopType then
        local farmId = ADS_Workshop.getServiceFarmId(vehicle)
        local record = ADS_OwnWorkshop.getRecord(farmId)
        if ADS_OwnWorkshop.getStaffCount(record, farmId) == 0 then
            dialog.workshopType = types.PLAYER
        end
    end
    return switchable
end

function ADS_WorkshopDialog:setupExecutorControls()
    if self.executorOption == nil then
        return
    end
    self.executorOption:setTexts({
        getLocalizedText("ads_ws_executor_me", "Me"),
        getLocalizedText("ads_ws_executor_staff", "Staff")
    })
    self.executorOption:setState(
        self.workshopType ~= AdvancedDamageSystem.WORKSHOP.PLAYER
            and self.workshopType == self.staffWorkshopType and 2 or 1)
end

function ADS_WorkshopDialog:onClickExecutor(state)
    if not self.executorSwitch or getRunningWorkOrder(self.vehicle) ~= nil then
        self:setupExecutorControls()
        return
    end
    local option = self.executorOption
    local index = tonumber(state) or (option ~= nil and tonumber(option:getState())) or 1
    local types = AdvancedDamageSystem.WORKSHOP
    local workshopType = index == 2 and (self.staffWorkshopType or types.OWN) or types.PLAYER
    if workshopType == self.workshopType then
        return
    end
    self:applyWorkshopType(workshopType)
end

-- Rebuild the cart and all consumers together when the type/executor changes.
function ADS_WorkshopDialog:applyWorkshopType(workshopType)
    self.workshopType = workshopType
    -- Prices, sources and the available work differ by executor, so the
    -- cart starts over.
    self.orderSelection = {}
    self.orderQualityById = {}
    self.orderListItems = {}
    self.orderPartsById = {}
    self.partsScanElapsed = 0
    refreshWorkshopContext(self)
    self.partsInventory = usesNearbyParts(self) and ADS_PlayerWorkshop.scanParts(self.vehicle, getWorkshopContext(self)) or nil
    self:updateScreen()
    self:buildServiceData()
    self:setupServiceLists()
    self:setupQualityControls()
    self:updateInspectionState()
    self:syncOrderControls()
    self:refreshOrderSummary()
    self:updateHeaderTime()
end

function ADS_WorkshopDialog:refreshWorkshopSiteType()
    -- Another player may deploy, fold or drive off with the station while
    -- this vehicle's self-service window is open. Keep running orders intact.
    local types = AdvancedDamageSystem.WORKSHOP
    local previous = self.workshopSitePoint
    local wasSkid = previous ~= nil and previous.fieldServiceSkid ~= nil
    local inField = self.workshopSite == nil and self.workshopType == types.PLAYER
    if (wasSkid or (inField and ADS_FieldServiceSkid ~= nil and next(ADS_FieldServiceSkid.getWorkshopStations()) ~= nil))
        and ADS_OwnWorkshop ~= nil and not self.workOrderRequestPending and getRunningWorkOrder(self.vehicle) == nil then
        local point = ADS_OwnWorkshop.getSite(self.vehicle)
        if point ~= previous and (wasSkid or (point ~= nil and point.fieldServiceSkid ~= nil)) then
            bindWorkshopSite(self, self.vehicle, point)
            if self.workshopType ~= self.workshopSiteType then self.workshopType = types.PLAYER end
            ADS_WorkshopDialog.resolveExecutor(self, self.vehicle)
            self:setupExecutorControls()
            self:applyWorkshopType(self.workshopType)
            return
        end
    end
    if self.workshopSite == nil then
        return
    end
    self.workshopSiteEditable = self.workshopSiteKey ~= nil
        and ADS_Workshop.checkSiteTypeChange(self.vehicle, self.workshopSiteKey, self.vehicle:getOwnerFarmId())
    local workshopType = ADS_Workshop.getSiteType(self.workshopSite, self.workshopSitePoint)
    if workshopType == self.workshopSiteType then
        return
    end
    self.workshopSiteType = workshopType
    self.workshopType = workshopType
    ADS_WorkshopDialog.resolveExecutor(self, self.vehicle)
    self:setupExecutorControls()
    self:applyWorkshopType(self.workshopType)
end

function ADS_WorkshopDialog:onClickWorkshopType()
    if self.workshopSiteKey ~= nil and not isCallOut(self) and not self.workOrderRequestPending
        and getRunningWorkOrder(self.vehicle) == nil then
        ADS_WorkshopTypeDialog.show(self.vehicle, self.workshopSiteKey)
    end
end

function ADS_WorkshopDialog:updateScreen()
    self.vehicleInfoContainer:setVisible(not self.managementOnly)
    self.managementInfoContainer:setVisible(self.managementOnly == true)
    self.serviceIntervalButton:setVisible(not self.managementOnly and not isCallOut(self)
        and self.vehicle ~= nil and self.vehicle.spec_AdvancedDamageSystem ~= nil
        and not ADS_Workshop.hasServicePartner(self.vehicle, g_currentMission:getFarmId()))
    self.showLogButton:setVisible(not self.managementOnly)
    self.actionButtonBox:invalidateLayout()
    if self.managementOnly then
        refreshWorkshopContext(self)
        self:updateManagementHeader()
        self:updateNavigationAvailability()
        self:setWorkshopTypePlate(self.workshopType)
        self:updateBalance()
        return
    end
    if self.vehicle == nil then
        return
    end

    -- Taken from the context cache at every screen refresh; every quote of
    -- this update reuses it.
    refreshWorkshopContext(self)
    self.screenContextSignature = self.workshopContextSignature
    self.screenQuoteEpoch = ADS_Workshop.getQuoteEpoch()

    self.lastObservedStatus = self.vehicle:getCurrentStatus()
    self.vehicleImage:setImageFilename(self.vehicle:getImageFilename())
    self.vehicleNameValue:setText(self.vehicle:getFullName())
    ADS_Utils.applyVehicleWarrantyBadge(self.vehicle, self.vehicleNameValue,
        self.vehicleWarrantyBadge, self.vehicleWarrantyBadgeText,
        self.vehicleLeasingBadge, self.vehicleLeasingBadgeText)
    self.operatingHoursValue:setText(string.format(
        "%s %s",
        ADS_Utils.formatVehicleOperatingHours(self.vehicle),
        g_i18n:getText("ads_ws_hours_unit")
    ))
    self.vehicleAgeElement:setText(string.format(
        "%d %s",
        math.floor(tonumber(self.vehicle.age) or 0),
        g_i18n:getText("ads_ws_age_unit")
    ))

    local sellPrice = self.vehicle.getSellPrice ~= nil and tonumber(self.vehicle:getSellPrice()) or 0
    local purchasePrice = self.vehicle.getPrice ~= nil and tonumber(self.vehicle:getPrice()) or sellPrice
    local currentValue = math.min(
        math.floor(sellPrice * EconomyManager.DIRECT_SELL_MULTIPLIER),
        purchasePrice
    )
    local currentValueText = g_i18n:formatMoney(currentValue, 0, true, false)
    local storeItem = g_storeManager ~= nil and g_storeManager:getItemByXMLFilename(self.vehicle.configFileName) or nil
    local newPrice = nil
    if storeItem ~= nil then
        newPrice = StoreItemUtil.getDefaultPrice(storeItem, self.vehicle.configurations)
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

    local inspectionReport = self.vehicle.getLastInspectionReport ~= nil
        and self.vehicle:getLastInspectionReport() or nil

    local condition, isCompleteConditionInspection, isConditionStale =
        self.vehicle:getLastInspectedCondition()
    local hasInspectedCondition = inspectionReport ~= nil
        and inspectionReport.hasInspection == true
        and inspectionReport.condition ~= nil
    local conditionStateText = hasInspectedCondition
        and ADS_Utils.formatCondition(condition, isCompleteConditionInspection)
        or getLocalizedText("ads_spec_state_unknown", "Unknown")
    -- Keep the stale mark below the chip inside the narrower summary column.
    local conditionStaleNote = hasInspectedCondition and isConditionStale
        and getLocalizedText("ads_ws_state_outdated", "outdated") or nil
    self.conditionValueElement:setText(conditionStaleNote ~= nil
        and string.format("%s %s", conditionStateText, conditionStaleNote)
        or conditionStateText)
    local conditionColor = hasInspectedCondition
        and {ADS_Utils.getValueColor(condition, 0.8, 0.6, 0.4, 0.2, false)}
        or {0.65, 0.65, 0.65, 1}
    self.conditionValueElement:setTextColor(
        conditionColor[1], conditionColor[2], conditionColor[3], conditionColor[4]
    )
    local conditionBadgeColor = hasInspectedCondition
        and ADS_Utils.getValueBadgeColor(condition, 0.8, 0.6, 0.4, 0.2)
        or {0.45, 0.45, 0.45, 1}
    local conditionBadgeApplied = false
    if ADS_Utils.applyValueBadge ~= nil then
        conditionBadgeApplied = ADS_Utils.applyValueBadge(
            self.conditionBadge,
            self.conditionBadgeText,
            conditionStateText,
            conditionBadgeColor,
            210,
            conditionStaleNote ~= nil and 16 or 10,
            14
        )
    end
    self.conditionValueElement:setVisible(not conditionBadgeApplied)
    if self.conditionStaleText ~= nil then
        if conditionBadgeApplied and conditionStaleNote ~= nil then
            self.conditionStaleText:setText(conditionStaleNote)
            self.conditionStaleText:setVisible(true)
        else
            self.conditionStaleText:setVisible(false)
        end
    end

    local reliability = ADS_Maintenance.getVehicleSpec(self.vehicle).reliability or 1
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
    if self.lastInspectionElement ~= nil then
        self.lastInspectionElement:setText(
            ADS_Utils.formatVehicleDate(self.vehicle:getLastInspectionDate())
        )
    end
    self.serviceIntervalValueElement:setText(self.vehicle.spec_AdvancedDamageSystem ~= nil
        and ADS_Utils.formatServiceInterval(self.vehicle) or "-")

    local maintainability = ADS_Maintenance.getVehicleSpec(self.vehicle).maintainability or 1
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

    self:updateBalance()

    self:updateServiceProgressText()
end

function ADS_WorkshopDialog:updateServiceProgressText()
    if self.vehicle == nil or ADS_Maintenance.getVehicleSpec(self.vehicle) == nil then
        return
    end
    local spec = ADS_Maintenance.getVehicleSpec(self.vehicle)
    local workOrder = getRunningWorkOrder(self.vehicle)
    if workOrder ~= nil then
        local total = math.max(tonumber(spec.pendingProgressTotalTime) or 0, 1)
        local elapsed = math.clamp(tonumber(spec.pendingProgressElapsedTime) or 0, 0, total)
        if self.overviewStatusBlockPercent ~= nil then
            self.overviewStatusBlockPercent:setText(string.format(
                "%d%%",
                math.floor(elapsed / total * 100 + 0.5)
            ))
        end
        if workOrder.hold ~= nil then
            local holdText, detail = ADS_Workshop.formatHoldStatus(workOrder.hold)
            setWorkProgressStatus(self, holdText, detail or holdText)
        elseif getIsWorkshopOpen(self) then
            setWorkProgressStatus(
                self,
                getLocalizedText("ads_ws_work_status_active", "Work in progress..."),
                string.format(
                    getLocalizedText(
                        "ads_ws_work_status_current_operation",
                        "Current operation: %s"
                    ),
                    getProcedureOperationText(
                        workOrder.procedures ~= nil and workOrder.procedures[1] or nil,
                        self.vehicle
                    )
                )
            )
        else
            setWorkProgressStatus(self, getWorkshopPausedStatusTexts(self))
        end
    elseif self.inspectionInProgress then
        if getIsWorkshopOpen(self) then
            setWorkProgressStatus(
                self,
                getLocalizedText(
                    "ads_ws_work_status_inspection",
                    "The vehicle inspection is in progress."
                ),
                getLocalizedText(
                    "ads_ws_status_progress_inspection",
                    "Vehicle inspection"
                )
            )
        else
            setWorkProgressStatus(self, getWorkshopPausedStatusTexts(self))
        end
    else
        setWorkProgressStatus(self, "", "")
    end
end

function ADS_WorkshopDialog:onCreate()
end

local function getConsumableCondition(state)
    if state == nil then
        return nil
    end
    if state.health ~= nil then
        return math.clamp(tonumber(state.health) or 1, 0, 1)
    elseif state.clogging ~= nil then
        return math.clamp(1 - (tonumber(state.clogging) or 0), 0, 1)
    end
    return math.clamp(math.min(
        tonumber(state.level) or 1,
        tonumber(state.quality) or 1
    ), 0, 1)
end

local function getInspectionReport(vehicle)
    if vehicle ~= nil and vehicle.getLastInspectionReport ~= nil then
        return vehicle:getLastInspectionReport() or {}
    end
    return {}
end

local function getConsumableStatusText(statusKind)
    if statusKind == "dismantled" then
        return getLocalizedText(
            "ads_ws_component_status_dismantled",
            "Dismantled"
        )
    elseif statusKind == "replace" then
        return getLocalizedText(
            "ads_ws_component_status_replacement",
            "Replacement required"
        )
    elseif statusKind == "topUp" then
        return getLocalizedText(
            "ads_state_fluid_overall_top_up_required",
            "Top-up required"
        )
    elseif statusKind == "lubricate" then
        return getLocalizedText(
            "ads_state_lubrication_level_required",
            "Lubrication required"
        )
    elseif statusKind == "tighten" then
        return getLocalizedText(
            "ads_ws_status_tighten",
            "Tightening required"
        )
    elseif statusKind == "attention" then
        return getLocalizedText(
            "ads_ws_component_status_attention",
            "Monitor"
        )
    elseif statusKind == "normal" then
        return getLocalizedText(
            "ads_ws_component_status_normal",
            "No action required"
        )
    end
    return getLocalizedText("ads_spec_state_unknown", "Unknown")
end

local function getConsumableTooltipStatus(statusKind, tooltipType)
    if tooltipType == "component" then
        local presentation, label = getComponentStatusPresentation(statusKind)
        return presentation.color, label
    end
    -- Reuse the row's labels and recommendation palette without simulating readings.
    local recommendation = (statusKind == "replace" or statusKind == "topUp"
        or statusKind == "lubricate" or statusKind == "tighten") and "critical"
        or statusKind == "attention" and "recommended" or nil
    local presentation = statusKind == "dismantled"
        and COMPONENT_STATUS_PRESENTATIONS[COMPONENT_STATUS.DISMOUNTED]
        or getConsumableStatusPresentation(recommendation, statusKind ~= "unknown")
    return presentation.color, getConsumableStatusText(statusKind)
end

function ADS_WorkshopDialog:buildServiceData()
    ORDER_ITEMS = {}
    ORDER_ITEM_BY_ID = {}
    EXCLUSIVE_ACTIONS = {}
    self.maintenanceData = {}
    self.repairData = {}
    self.maintenanceSections = {}
    self.repairSections = {}
    self.overviewSections = {}

    local maintenanceSectionById = {}
    for _, definition in ipairs(MAINTENANCE_SECTIONS) do
        local section = {
            id = definition.id,
            title = getLocalizedText(definition.titleKey, definition.fallback),
            items = {}
        }
        self.maintenanceSections[#self.maintenanceSections + 1] = section
        maintenanceSectionById[definition.id] = section
    end

    local inspectionReport = getInspectionReport(self.vehicle)
    self.confirmedData = inspectionReport
    self.lastInspectionStale = inspectionReport.inspectionStale == true
    local spec = ADS_Maintenance.getVehicleSpec(self.vehicle)
    self.lastKnowledgeRevision = spec ~= nil and spec.inspectionKnowledgeRevision or nil
    self.lastFieldFreshness = inspectionReport.fieldFreshness
    local confirmedItems = inspectionReport.items or {}
    local consumableRecords = confirmedItems.consumables or {}
    local isFrontLoader = ADS_ImplementState ~= nil and ADS_ImplementState.isTractorFrontLoader(self.vehicle)
    local applicableConsumables = {}
    local loader, loaderId
    if self.vehicle.spec_AdvancedDamageSystem ~= nil and ADS_Maintenance.getLubricationTarget ~= nil then
        loader, loaderId = ADS_Maintenance.getLubricationTarget(self.vehicle, "implementJointLubrication")
    end
    local header, headerId
    if ADS_Maintenance.getWorkshopHeader ~= nil then header, headerId = ADS_Maintenance.getWorkshopHeader(self.vehicle) end
    local attached = loader or header
    local attachedId = loaderId or headerId
    local headerReport = header ~= nil and getInspectionReport(header) or nil
    self.lastLoaderLubricationId = loaderId
    self.lastHeaderId = headerId
    self.lastHeaderKnowledgeRevision = header ~= nil
        and header.spec_AdvancedDamageSystemImplement.inspectionKnowledgeRevision or nil
    -- Inspection data covers all applicable consumables; quotes enforce which
    -- service actions this workshop offers.
    for _, definition in ipairs(CONSUMABLE_CATALOG) do
        local target = definition.id == "implementJointLubrication" and loader or self.vehicle
        if ADS_Consumables.isConsumableApplicable(target, definition.id) then
            applicableConsumables[#applicableConsumables + 1] = {
                definition = definition,
                target = target,
                attachmentId = target == loader and loaderId or nil
            }
        end
        if header ~= nil and ADS_Consumables.isConsumableApplicable(header, definition.id) then
            applicableConsumables[#applicableConsumables + 1] = {
                definition = definition,
                target = header,
                attachmentId = headerId,
                report = headerReport
            }
        end
    end
    for _, entry in ipairs(applicableConsumables) do
        local definition, target, attachmentId = entry.definition, entry.target, entry.attachmentId
        local report = entry.report or inspectionReport
        local currentOperatingHours = tonumber(report.currentOperatingHours) or 0
        local isLoaderLubrication = definition.id == "implementJointLubrication"
            and (target == loader or isFrontLoader)
        local displayName = getLocalizedText(ADS_Consumables.getConsumableNameKey(
            target, definition.id, isLoaderLubrication and "ads_ws_consumable_loader_lubrication" or definition.nameKey), definition.name)
        local consumableRecord
        if entry.report ~= nil then
            consumableRecord = ((report.items or {}).consumables or {})[definition.id]
        elseif attachmentId == nil then
            consumableRecord = consumableRecords[definition.id]
        end
        local badge = attachmentId ~= nil and ADS_Utils.getVehicleNameBadge(target) or nil
        local orderName = badge ~= nil and (displayName .. " · " .. badge.text) or displayName
        local orderId = "consumable_" .. definition.id .. (attachmentId ~= nil and "@" .. attachmentId or "")
        local consumableState = consumableRecord ~= nil
            and consumableRecord.fields or nil
        local condition = getConsumableCondition(consumableState)
        local consumableKind = ADS_Consumables.getConsumableKind(definition.id)
        local isLubrication = definition.sectionId == "lubrication"
        local isLevelService = consumableKind == "fasteners"
        local liveConsumable = ADS_Consumables.getConsumableState(target, definition.id)
        local isDismantled = liveConsumable ~= nil and liveConsumable.installed == false
        local recommendation, consumableStatusKind = ADS_Maintenance.getConsumableRecommendation(
            consumableState,
            consumableKind,
            definition.id
        )
        if isDismantled then
            recommendation, consumableStatusKind = "critical", "dismantled"
        end
        local replaceId = orderId .. "_replace"
        local topUpId = definition.fluid and (orderId .. "_top_up") or nil
        local replaceItem = nil
        local topUpItem = nil
        local lubricationItem = nil
        local levelServiceItem = nil
        local topUpQuote = nil
        local lubricationQuote = nil
        local levelServiceQuote = nil
        local workshopContext = getWorkshopContext(self)
        local isSelfService = ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isSelfService(workshopContext)
        if not isLubrication and not isLevelService then
            local replaceProcedureType = definition.fluid
                and ADS_Maintenance.PROCEDURE_TYPES.REPLACE_FLUID
                or ADS_Maintenance.PROCEDURE_TYPES.REPLACE_CONSUMABLE
            local replaceQuote = quoteDialogProcedure(self, {
                type = replaceProcedureType,
                targetId = definition.id,
                attachmentId = attachmentId,
                consumableQuality = self.defaultConsumableQuality
            }, workshopContext, replaceId)
            replaceItem = registerOrderItem({
                id = replaceId,
                name = formatOrderActionName(orderName, "ads_ws_detail_replace", "Replace"),
                price = replaceQuote.price or 0,
                hours = replaceQuote.workHours or 0,
                icon = "consumables/" .. definition.id .. ".dds",
                qualityType = QUALITY_TYPE_CONSUMABLE,
                procedureType = replaceProcedureType,
                targetId = definition.id,
                attachmentId = attachmentId,
                disabled = isSelfService or not canAddQuotedItem(self, replaceQuote)
            })
        end
        if topUpId ~= nil and not isLubrication and not isLevelService then
            topUpQuote = quoteDialogProcedure(self, {
                type = ADS_Maintenance.PROCEDURE_TYPES.TOP_UP_FLUID,
                targetId = definition.id,
                attachmentId = attachmentId,
                consumableQuality = self.defaultConsumableQuality
            }, workshopContext, topUpId)
            topUpItem = registerOrderItem({
                id = topUpId,
                name = formatOrderActionName(orderName, "ads_ws_detail_top_up", "Top up"),
                price = topUpQuote.price or 0,
                hours = topUpQuote.workHours or 0,
                icon = replaceItem.icon,
                qualityType = QUALITY_TYPE_CONSUMABLE,
                procedureType = ADS_Maintenance.PROCEDURE_TYPES.TOP_UP_FLUID,
                targetId = definition.id,
                attachmentId = attachmentId,
                disabled = isSelfService or not canAddQuotedItem(self, topUpQuote)
            })
            setExclusiveActions({topUpId, replaceId})
        end
        local lubricationId = orderId .. "_lubricate"
        if isLubrication then
            lubricationQuote = quoteDialogProcedure(self, {
                type = ADS_Maintenance.PROCEDURE_TYPES.LUBRICATE,
                targetId = definition.id,
                attachmentId = attachmentId,
                consumableQuality = ADS_Consumables.getRecommendedGreaseType(definition.id, target)
            }, workshopContext, lubricationId)
            lubricationItem = registerOrderItem({
                id = lubricationId,
                name = orderName,
                price = lubricationQuote.price or 0,
                hours = lubricationQuote.workHours or 0,
                icon = isLoaderLubrication and "consumables/loaderLubrication.dds"
                    or definition.icon
                    or ADS_Consumables.getHarvestLubricationIcon(target, definition.id)
                    or "consumables/" .. definition.id .. ".dds",
                qualityType = QUALITY_TYPE_CONSUMABLE,
                procedureType = ADS_Maintenance.PROCEDURE_TYPES.LUBRICATE,
                targetId = definition.id,
                attachmentId = attachmentId,
                disabled = isSelfService or not canAddQuotedItem(self, lubricationQuote)
            })
        end
        if isLevelService then
            local serviceType = ADS_Maintenance.PROCEDURE_TYPES.TIGHTEN_FASTENERS
            local levelServiceId = orderId .. "_tighten"
            levelServiceQuote = quoteDialogProcedure(self, {
                type = serviceType,
                targetId = definition.id,
                attachmentId = attachmentId
            }, workshopContext)
            levelServiceItem = registerOrderItem({
                id = levelServiceId,
                name = orderName,
                price = levelServiceQuote.price or 0,
                hours = levelServiceQuote.workHours or 0,
                icon = "components/implementFrame.dds",
                procedureType = serviceType,
                targetId = definition.id,
                attachmentId = attachmentId,
                disabled = isSelfService or not levelServiceQuote.allowed
            })
        end
        local detailKind = ADS_Consumables.getConsumableKind(definition.id)
        local detailMetrics = {}
        local hasConsumableData = consumableState ~= nil and not isDismantled
        local hasLevel = hasConsumableData and consumableState.level ~= nil
        if detailKind == "fluid" then
            detailMetrics = {
                createWorkshopMetric(
                    "ads_ws_detail_level",
                    "Level",
                    consumableState ~= nil and consumableState.level,
                    hasLevel,
                    hasLevel,
                    false
                ),
                createWorkshopMetric(
                    "ads_ws_detail_quality",
                    "Quality",
                    consumableState ~= nil and consumableState.quality,
                    hasConsumableData and consumableState.quality ~= nil,
                    ADS_Maintenance.isConfirmedFieldExact(consumableRecord, "quality"),
                    false
                )
            }
        elseif detailKind == "filter" then
            local filterCondition = consumableState ~= nil
                and consumableState.clogging ~= nil
                and math.clamp(1 - (tonumber(consumableState.clogging) or 0), 0, 1)
                or nil
            detailMetrics = {
                createWorkshopMetric(
                    "ads_ws_label_condition",
                    "Condition",
                    filterCondition,
                    hasConsumableData and filterCondition ~= nil,
                    ADS_Maintenance.isConfirmedFieldExact(consumableRecord, "clogging"),
                    false
                )
            }
        elseif detailKind == "battery" then
            detailMetrics = {
                createWorkshopMetric(
                    "ads_ws_label_condition",
                    "Condition",
                    consumableState ~= nil and consumableState.health,
                    hasConsumableData and consumableState.health ~= nil,
                    ADS_Maintenance.isConfirmedFieldExact(consumableRecord, "health"),
                    false
                ),
                createWorkshopMetric(
                    "ads_ws_detail_battery_charge",
                    "Charge",
                    consumableState ~= nil and consumableState.charge,
                    hasConsumableData and consumableState.charge ~= nil,
                    ADS_Maintenance.isConfirmedFieldExact(consumableRecord, "charge"),
                    false
                )
            }
        elseif isLevelService then
            detailMetrics = {
                createWorkshopMetric(
                    "ads_ws_detail_fasteners",
                    "Tightness",
                    consumableState ~= nil and consumableState.level,
                    hasLevel,
                    hasLevel,
                    false
                )
            }
        else
            detailMetrics = {
                createWorkshopMetric(
                    "ads_ws_detail_lubrication",
                    "Lubrication",
                    consumableState ~= nil and consumableState.level,
                    hasLevel,
                    hasLevel,
                    false
                )
            }
        end

        local visualNotes = {}
        if not isDismantled then
            if detailKind == "fluid" then
                applyVisualMetric(detailMetrics, 1, consumableRecord, "level", visualNotes)
                applyVisualMetric(detailMetrics, 2, consumableRecord, "quality", visualNotes)
            else
                local field = detailKind == "filter" and "clogging" or detailKind == "battery" and "health" or "level"
                applyVisualMetric(detailMetrics, 1, consumableRecord, field, visualNotes)
            end
        end
        if #visualNotes > 0 then condition = nil end
        local conditionState = getConditionStateForValue(condition)
        local hasInspectedConsumable = consumableState ~= nil
        local needsAttention = recommendation ~= nil
        local descriptionKey = "ads_ws_detail_consumable_unknown_description"
        local descriptionFallback = "No observation for this field. Do a pre-shift check or order an inspection."
        if isDismantled then
            descriptionKey = "ads_ws_detail_consumable_absent_description"
            descriptionFallback = "The consumable is not installed on the vehicle. Install a replacement to restore its function."
        elseif hasInspectedConsumable then
            if needsAttention then
                descriptionKey = "ads_ws_detail_" .. detailKind .. "_attention_description"
            else
                descriptionKey = "ads_ws_detail_" .. detailKind .. "_normal_description"
            end
            descriptionFallback = ({
                fluid = needsAttention
                    and "Fluid condition requires attention. Top up restores the level; replacement restores level and quality."
                    or "Fluid level and quality are within the normal operating range.",
                filter = needsAttention
                    and "The filter is restricted by contamination. Replacement restores full flow and filtration efficiency."
                    or "The filter remains serviceable and provides normal flow.",
                battery = needsAttention
                    and "Battery health is reduced. Replacement restores starting and electrical reliability."
                    or "Battery health and electrical reliability are normal.",
                lubrication = needsAttention
                    and "Lubrication is insufficient. Servicing restores the lubrication level and reduces component wear."
                    or "The lubrication point currently has a sufficient lubricant level.",
                fasteners = needsAttention
                    and "Bolted connections have loosened. Tightening restores clamping force and reduces frame and working-unit wear."
                    or "Bolted connections are currently properly tightened."
            })[detailKind]
        end

        local primaryId = nil
        local secondaryId = nil
        local primaryActionKind = nil
        local secondaryActionKind = nil
        if isLubrication then
            primaryId = lubricationItem.id
            primaryActionKind = "lubricate"
        elseif isLevelService then
            primaryId = levelServiceItem.id
            primaryActionKind = "tightenFasteners"
        elseif topUpItem ~= nil then
            primaryId = topUpItem.id
            primaryActionKind = "topUp"
            secondaryId = replaceItem.id
            secondaryActionKind = "replaceFluid"
        elseif replaceItem ~= nil then
            primaryId = replaceItem.id
            primaryActionKind = "replaceConsumable"
        end

        local installedTier = liveConsumable ~= nil and liveConsumable.tier or nil
        if installedTier == nil and ADS_Consumables.getStateTier ~= nil then
            installedTier = ADS_Consumables.getStateTier(consumableState)
        end
        if isDismantled then
            installedTier = nil
        end

        -- The size grade belongs to the vehicle, but a dismantled part shows
        -- no chip, matching the tier badge.
        local sizeBadge = nil
        if not isDismantled then
            sizeBadge = attachmentId ~= nil and ADS_Utils.getVehicleNameBadge(target)
                or ADS_Utils.getConsumableSizeBadge(target, definition.id)
        end

        local rowStatus = getConsumableStatusText(consumableStatusKind)
        if #visualNotes > 0 and recommendation == nil then
            local field = detailKind == "fluid" and "level" or detailKind == "filter" and "clogging"
                or detailKind == "battery" and "health" or "level"
            local reading = consumableState[field]
            if type(reading) ~= "string" then reading = consumableState.quality end
            if type(reading) == "string" then rowStatus = getLocalizedText(reading, reading) end
        end

        local statusPresentation
        if isDismantled then
            statusPresentation = COMPONENT_STATUS_PRESENTATIONS[COMPONENT_STATUS.DISMOUNTED]
        else
            statusPresentation = getConsumableStatusPresentation(
                recommendation,
                hasConsumableData
            )
        end
        local row = {
            -- Keep expansion attached to the consumable when quotes rebuild the rows.
            expansionKey = "consumable:" .. orderId,
            consumableKey = definition.id,
            tooltipConsumableKey = isLoaderLubrication and "loaderLubrication" or nil,
            name = displayName,
            replacementHours = not isLubrication
                and ADS_Utils.formatConsumableReplacementHours(self.vehicle, liveConsumable) or nil,
            sizeBadge = not isLevelService and sizeBadge or nil,
            tierBadge = not isLevelService and ADS_Utils.getTierBadge("consumable", installedTier, definition.id) or nil,
            status = rowStatus,
            statusColor = statusPresentation.color,
            statusIcon = statusPresentation.icon,
            system = isLubrication and getLocalizedText("ads_ws_detail_lubrication", "Lubrication")
                or (isLevelService and getLocalizedText("ads_ws_detail_fasteners", "Tightness")
                    or (definition.fluid and getLocalizedText("ads_ws_detail_fluid", "Fluid")
                        or getLocalizedText("ads_ws_detail_consumable", "Consumable"))),
            icon = (replaceItem or lubricationItem or levelServiceItem).icon,
            lubrication = isLubrication,
            primaryId = primaryId,
            secondaryId = secondaryId,
            primaryActionKind = primaryActionKind,
            secondaryActionKind = secondaryActionKind,
            detailKind = detailKind,
            detailMetrics = detailMetrics,
            detailDescription = (function()
                local desc = getLocalizedText(descriptionKey, descriptionFallback)
                if #visualNotes > 0 then
                    desc = table.concat(visualNotes, ". ") .. ". "
                        .. getLocalizedText("ads_ws_detail_source_preshift_short", "Pre-shift check") .. "."
                end
                local mixedNote = buildMixedSourceNote(
                    consumableRecord,
                    currentOperatingHours
                )
                if mixedNote ~= nil then
                    desc = string.format("%s %s", desc, mixedNote)
                end
                local workText = buildWorkConfirmationText(
                    consumableRecord,
                    currentOperatingHours
                )
                if workText ~= nil then
                    desc = string.format("%s %s", desc, workText)
                end
                return desc
            end)(),
            detailStaleText = buildDataAsOfText(
                consumableRecord ~= nil and consumableRecord.sources or nil,
                currentOperatingHours,
                report.recheckHours
            ),
            conditionState = conditionState,
            condition = condition
        }
        applyFreshnessPresentation(row, consumableRecord)
        row.sourceEntry = consumableRecord ~= nil
            and consumableRecord.lastSource ~= nil
            and consumableRecord.lastSource.entry
            or (report.latestInspection ~= nil
                and report.latestInspection.entry or nil)
        row.inspectionStale = row.freshnessStale == true
        row.inspectionRecommendation = recommendation
        local hasLiveConsumable = liveConsumable ~= nil
            and liveConsumable.installed ~= false
        if topUpItem ~= nil then
            topUpItem.disabled = not canAddQuotedItem(self, topUpQuote)
                or not hasConsumableData
                or not hasLiveConsumable
        end
        if lubricationItem ~= nil then
            lubricationItem.disabled = not canAddQuotedItem(self, lubricationQuote)
                or not hasConsumableData
                or not hasLiveConsumable
        end
        if levelServiceItem ~= nil then
            levelServiceItem.disabled = not levelServiceQuote.allowed
                or not hasConsumableData
                or not hasLiveConsumable
        end
        self.maintenanceData[#self.maintenanceData + 1] = row
        local section = maintenanceSectionById[definition.sectionId]
        if section ~= nil then
            section.items[#section.items + 1] = row
        end
    end

    local populatedMaintenanceSections = {}
    for _, section in ipairs(self.maintenanceSections) do
        if #section.items > 0 then
            populatedMaintenanceSections[#populatedMaintenanceSections + 1] = section
        end
    end
    self.maintenanceSections = populatedMaintenanceSections

    local installedComponents = {}
    for _, target in ipairs({self.vehicle, attached}) do
        local report = target == self.vehicle and inspectionReport or getInspectionReport(target)
        local items = report.items or {}
        local faults = {}
        for _, record in pairs(items.breakdowns or {}) do
            local breakdown = record.breakdown
            local componentId = type(breakdown) == "table" and breakdown.componentId or nil
            if record.present == true and componentId ~= nil and componentId ~= "" then
                faults[componentId] = faults[componentId] or record
            end
        end
        local applicable = ADS_Components ~= nil and ADS_Components.getApplicableComponents ~= nil
            and ADS_Components.getApplicableComponents(target) or {}
        for _, definition in ipairs(applicable) do
            local liveState = ADS_Components.getComponentState(target, definition.id)
            if liveState ~= nil then
                installedComponents[#installedComponents + 1] = {
                    definition = definition,
                    target = target,
                    report = report,
                    record = items.components ~= nil and items.components[definition.id] or nil,
                    fault = faults[definition.id],
                    liveState = liveState
                }
            end
        end
    end
    local workshopContext = getWorkshopContext(self)
    for _, entry in ipairs(installedComponents) do
        local definition, target = entry.definition, entry.target
        local inspectionReport = entry.report
        local currentOperatingHours = tonumber(inspectionReport.currentOperatingHours) or 0
        local componentRecord, componentFaultRecord = entry.record, entry.fault
        local hasFault = componentFaultRecord ~= nil
        local liveState = entry.liveState
        local state = componentRecord ~= nil and componentRecord.fields or nil
        local attachmentId = target ~= self.vehicle and attachedId or nil
        local componentKey = definition.id .. (attachmentId ~= nil and "@" .. attachmentId or "")
        local modelBadge = attachmentId ~= nil and ADS_Utils.getVehicleNameBadge(target) or nil
        local componentIcon = (definition.icon ~= nil and definition.icon:match("^images/icons/service/(.+)$"))
            or ("components/" .. definition.id .. ".dds")
        local componentName = getLocalizedText(definition.name, definition.id)
        local orderName = modelBadge ~= nil and (componentName .. " · " .. modelBadge.text) or componentName
        local repairId = "component_" .. componentKey .. "_repair"
        local replaceId = "component_" .. componentKey .. "_replace"
        local repairQuote = quoteDialogProcedure(self, {
            type = ADS_Maintenance.PROCEDURE_TYPES.REPAIR_COMPONENT,
            targetId = definition.id,
            attachmentId = attachmentId
        }, workshopContext)
        local replaceQuote = quoteDialogProcedure(self, {
            type = ADS_Maintenance.PROCEDURE_TYPES.REPLACE_COMPONENT,
            targetId = definition.id,
            attachmentId = attachmentId,
            partType = AdvancedDamageSystem.PART_TYPES.OEM
        }, workshopContext)
        local hasRepairTarget = ADS_Maintenance.hasComponentRepairTarget(target, definition.id, inspectionReport)
        local repairAllowed = repairQuote.allowed and hasRepairTarget
        local handWorkText
        if ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isSelfService(workshopContext) then
            handWorkText = attachmentId == nil and getLocalizedText("ads_ws_detail_self_service_use_wrench",
                "Self-service: do it yourself with the impact wrench.")
                or ADS_Workshop.formatReason("workshopServiceUnavailable")
        end
        -- Without a confirmed fault or a revealed load there is nothing to
        -- repair; the card says so once the workshop and its tools would
        -- allow the work (a hidden fault stays hidden).
        local noFaultText = getLocalizedText("ads_ws_detail_no_faults", "No detected faults")
        registerOrderItem({
            id = repairId,
            name = formatOrderActionName(
                orderName,
                "ads_ws_detail_repair",
                "Repair"
            ),
            price = repairQuote.price or 0,
            hours = repairQuote.workHours or 0,
            icon = componentIcon,
            procedureType = ADS_Maintenance.PROCEDURE_TYPES.REPAIR_COMPONENT,
            targetId = definition.id,
            attachmentId = attachmentId,
            disabled = not repairAllowed or handWorkText ~= nil,
            blockedReasonText = handWorkText or (not hasRepairTarget and noFaultText or nil),
            handWork = handWorkText ~= nil
        })
        registerOrderItem({
            id = replaceId,
            name = formatOrderActionName(
                orderName,
                "ads_ws_detail_replace",
                "Replace"
            ),
            price = replaceQuote.price or 0,
            hours = replaceQuote.workHours or 0,
            icon = componentIcon,
            qualityType = QUALITY_TYPE_COMPONENT,
            procedureType = ADS_Maintenance.PROCEDURE_TYPES.REPLACE_COMPONENT,
            targetId = definition.id,
            attachmentId = attachmentId,
            disabled = handWorkText ~= nil or not canAddQuotedItem(self, replaceQuote),
            blockedReasonText = handWorkText,
            handWork = handWorkText ~= nil
        })
        -- A workshop with the quick fix offers it on every component row, first
        -- in the row. It can be ordered for a confirmed, active fault only; a
        -- component without one says that no fault was detected, so a hidden
        -- fault is never revealed. A confirmed fault the quick fix
        -- cannot take (already applied, terminal) shows the reason instead,
        -- and so does a component whose faults never take a quick fix.
        local quickFixId = nil
        if (attachmentId == nil or target == header) and ADS_MobileWorkshop ~= nil
            and ADS_MobileWorkshop.isQuickFixOffered(workshopContext) then
            quickFixId = "component_" .. componentKey .. "_quickFix"
            local quickFixQuote = quoteDialogProcedure(self, {
                type = ADS_Maintenance.PROCEDURE_TYPES.QUICK_FIX_COMPONENT,
                targetId = definition.id,
                attachmentId = attachmentId
            }, workshopContext)
            local hasConfirmedFault = ADS_Maintenance.hasConfirmedComponentFault(target, definition.id)
            local quickFixReason = nil
            if definition.workshop ~= nil and definition.workshop.quickFixAllowed == false then
                quickFixReason = ADS_Workshop.formatReason("quickFixNotAllowed")
            elseif hasConfirmedFault and not quickFixQuote.allowed then
                quickFixReason = ADS_Workshop.formatReason(
                    quickFixQuote.reason,
                    quickFixQuote.reasonArgs
                )
            elseif not hasConfirmedFault then
                quickFixReason = noFaultText
            end
            registerOrderItem({
                id = quickFixId,
                name = formatOrderActionName(
                    orderName,
                    "ads_ws_detail_quick_fix",
                    "Quick fix"
                ),
                price = quickFixQuote.price or 0,
                hours = quickFixQuote.workHours or 0,
                icon = componentIcon,
                procedureType = ADS_Maintenance.PROCEDURE_TYPES.QUICK_FIX_COMPONENT,
                targetId = definition.id,
                attachmentId = attachmentId,
                disabled = handWorkText ~= nil or not (hasConfirmedFault and quickFixQuote.allowed),
                blockedReasonText = handWorkText or quickFixReason,
                handWork = handWorkText ~= nil
            })
            setExclusiveActions({repairId, replaceId, quickFixId})
        else
            setExclusiveActions({repairId, replaceId})
        end

        local systemDefinition = ADS_Components.SYSTEMS_BY_ID ~= nil
            and ADS_Components.SYSTEMS_BY_ID[definition.systemId] or nil
        local implement = target.spec_AdvancedDamageSystemImplement
        local caps = implement ~= nil and implement.implementCapabilities or nil
        -- Presentation only. Inspection and recheck records keep their original system ID.
        local sectionId = definition.systemId
        local titleKey = systemDefinition ~= nil and systemDefinition.name or nil
        if caps ~= nil and caps.header ~= nil then
            sectionId, titleKey = "headerMechanisms", "ads_component_assembly_header_mechanisms"
        elseif caps ~= nil and caps.seeding ~= nil then
            if definition.assemblyId == "implementSeeding" then
                sectionId, titleKey = "implementSeeding", "ads_component_assembly_seeding"
            elseif definition.assemblyId == "implementWorkingTools" and caps.tillageProfile ~= "none" then
                sectionId, titleKey = "implementWorkingTools", "ads_vs_tab_tillage"
            else
                sectionId, titleKey = "implementShared", "ads_ws_seeder_shared"
            end
        end
        local systemTitle = getLocalizedText(titleKey, sectionId)
        local efficiency = state ~= nil
            and math.clamp(tonumber(state.efficiency) or 1, 0, 1) or nil
        local statusView = ADS_WorkshopDialog.getComponentStatusView(
            target,
            inspectionReport,
            definition.id
        )
        local statusId, statusTrigger = statusView.statusId, statusView.trigger
        local resource, stressRatio = statusView.resource, statusView.stressRatio
        local statusPresentation, statusText = statusView.presentation, statusView.text
        local visualFinding = state ~= nil and state.visualFinding or nil
        if visualFinding and statusId == COMPONENT_STATUS.NOT_INSPECTED then
            statusText = getLocalizedText("ads_ws_detail_source_preshift_short", "Pre-shift check")
        end
        local eliminationUnconfirmed = hasFault
            and componentFaultRecord ~= nil
            and componentFaultRecord.freshness ~= nil
            and componentFaultRecord.freshness.stale == true
        local isDismantled = ADS_Components.isComponentInstalled ~= nil
            and not ADS_Components.isComponentInstalled(target, definition.id)
        local badgePartType = not isDismantled and (liveState ~= nil and liveState.partType or nil) or nil
        if not isDismantled and badgePartType == nil and state ~= nil then
            badgePartType = state.partType
        end
        local warrantyBadge = nil
        if not isDismantled and ADS_Warranty ~= nil and ADS_Warranty.isComponentCovered(
            workshopContext,
            target,
            definition.id
        ) then
            warrantyBadge = ADS_Utils.getWarrantyBadge()
        end
        local row = {
            expansionKey = "component:" .. componentKey,
            name = componentName,
            sizeBadge = modelBadge,
            tierBadge = ADS_Utils.getTierBadge("component", badgePartType),
            warrantyBadge = warrantyBadge,
            warrantyDenialDescription = hasFault and ADS_Warranty ~= nil
                and ADS_Warranty.isClaimDenied ~= nil and ADS_Warranty.isClaimDenied(target, definition.id)
                and getLocalizedText("ads_ws_warranty_claim_denied_description", "") or nil,
            status = statusText,
            statusColor = statusPresentation.color,
            statusIcon = statusPresentation.icon,
            componentStatus = statusId,
            system = systemTitle,
            icon = componentIcon,
            lubrication = false,
            primaryId = repairId,
            secondaryId = replaceId,
            tertiaryId = quickFixId,
            primaryActionKind = "repair",
            secondaryActionKind = "replaceComponent",
            tertiaryActionKind = quickFixId ~= nil and "quickFix" or nil,
            componentId = definition.id,
            resource = resource,
            condition = resource,
            efficiency = efficiency,
            stressRatio = stressRatio,
            conditionState = state ~= nil
                and (state.resourceState or getConditionStateForValue(state.resource))
                or AdvancedDamageSystem.STATES.UNKNOWN,
            detailMetrics = createComponentMetrics(componentRecord, state),
            detailDescription = (function()
                local desc = getComponentStatusDescription(statusId, statusTrigger)
                if visualFinding then
                    desc = getLocalizedText("ads_ws_detail_source_preshift_short", "Pre-shift check")
                        .. ": " .. getLocalizedText(visualFinding, visualFinding) .. " " .. desc
                end
                if eliminationUnconfirmed then
                    desc = string.format(
                        "%s %s",
                        desc,
                        getLocalizedText(
                            "ads_ws_detail_elimination_unconfirmed",
                            "Elimination has not been confirmed."
                        )
                    )
                end
                local mixedNote = buildMixedSourceNote(
                    componentRecord,
                    currentOperatingHours
                )
                if mixedNote ~= nil then
                    desc = string.format("%s %s", desc, mixedNote)
                end
                local workText = buildWorkConfirmationText(
                    componentRecord,
                    currentOperatingHours
                )
                if workText ~= nil then
                    desc = string.format("%s %s", desc, workText)
                end
                return desc
            end)(),
            detailStaleText = buildDataAsOfText(
                componentRecord ~= nil and componentRecord.sources
                    or (componentFaultRecord ~= nil
                        and {componentFaultRecord.source} or nil),
                currentOperatingHours,
                inspectionReport.recheckHours
            )
        }
        local freshnessRecord = componentRecord
            or (componentFaultRecord ~= nil and {
                freshness = componentFaultRecord.freshness
            } or nil)
        local systemRequiresRecheck = inspectionReport.recheckSystems ~= nil
            and inspectionReport.recheckSystems[definition.systemId] == true
        if systemRequiresRecheck and freshnessRecord == nil then
            freshnessRecord = {requiresRecheck = true}
        end
        applyFreshnessPresentation(row, freshnessRecord)
        row.sourceEntry = componentRecord ~= nil
            and componentRecord.lastSource ~= nil
            and componentRecord.lastSource.entry
            or (componentFaultRecord ~= nil
                and componentFaultRecord.source ~= nil
                and componentFaultRecord.source.entry or nil)
            or (inspectionReport.latestInspection ~= nil
                and inspectionReport.latestInspection.entry or nil)
        row.inspectionStale = row.freshnessStale == true
        row.inspectionRecommendation = ADS_Maintenance.getComponentRecommendation(statusId)
        local repairItem = ORDER_ITEM_BY_ID[repairId]
        if repairItem ~= nil then
            repairItem.disabled = not repairAllowed or handWorkText ~= nil
        end
        self.repairData[#self.repairData + 1] = row

        local section = self.repairSections[#self.repairSections]
        if section == nil or section.id ~= sectionId then
            local sectionTitle = systemTitle
            if systemRequiresRecheck then
                sectionTitle = string.format(
                    "%s (%s)",
                    systemTitle,
                    getLocalizedText("ads_ws_freshness_recheck", "Recheck")
                )
            end
            section = {id = sectionId, title = sectionTitle, items = {}}
            self.repairSections[#self.repairSections + 1] = section
        end
        section.items[#section.items + 1] = row
    end

    if isFrontLoader then
        self.additionalWorkSections = {}
    else
        local actions = registerAdditionalWorkOrderItems(self)
        registerProviderOrderItems(self)
        self.additionalWorkSections = buildAdditionalWorkSections(self, actions)
    end

    local criticalItems = {}
    local recommendedItems = {}
    local function addOverviewItem(target, source, status)
        if source == nil then
            return
        end
        local row = cloneServiceRow(source, status)
        if row ~= nil then
            -- Overview cards expand independently of the maintenance and repair pages.
            row.expansionKey = "overview:" .. source.expansionKey
            target[#target + 1] = row
        end
    end
    for _, row in ipairs(self.repairData) do
        if row.inspectionRecommendation == "critical" then
            addOverviewItem(criticalItems, row)
        elseif row.inspectionRecommendation == "recommended" then
            addOverviewItem(recommendedItems, row)
        end
    end
    for _, row in ipairs(self.maintenanceData) do
        if row.inspectionRecommendation == "critical" then
            addOverviewItem(criticalItems, row)
        elseif row.inspectionRecommendation == "recommended" then
            addOverviewItem(recommendedItems, row)
        end
    end

    self.overviewSections = {}
    if #criticalItems > 0 then
        self.overviewSections[#self.overviewSections + 1] = {
            id = "critical",
            title = getLocalizedText("ads_ws_overview_critical", "Critical recommendations"),
            titleColor = {0.758, 0.225, 0.197, 1},
            statusColor = {0.758, 0.225, 0.197, 1},
            items = criticalItems
        }
    end
    if #recommendedItems > 0 then
        self.overviewSections[#self.overviewSections + 1] = {
            id = "recommended",
            title = getLocalizedText("ads_ws_overview_recommended", "Recommended work"),
            titleColor = {0.847, 0.725, 0.178, 1},
            statusColor = {0.847, 0.725, 0.178, 1},
            items = recommendedItems
        }
    end
    local exteriorRows = {}
    for _, item in ipairs({{"radiator", "ads_inspection_radiator"}, {"airIntake", "ads_inspection_air_duct"}}) do
        local record = confirmedItems.exterior ~= nil and confirmedItems.exterior[item[1]] or nil
        if record ~= nil and record.fields.clogging ~= nil then
            local source = formatConfirmedSourceText(record.lastSource, currentOperatingHours)
            local stale = buildDataAsOfText(record.sources, currentOperatingHours, inspectionReport.recheckHours)
            exteriorRows[#exteriorRows + 1] = {label = getLocalizedText(item[2], item[1]),
                description = getLocalizedText(record.fields.clogging, record.fields.clogging)
                    .. " · " .. (stale or source), value = "", textOnly = true, noData = false}
        end
    end
    if #exteriorRows > 0 then
        self.overviewSections[#self.overviewSections + 1] = {
            id = "preShiftExterior", title = getLocalizedText("ads_ws_detail_source_preshift_short", "Pre-shift check"),
            items = {{isPerformanceRow = true, performanceCells = exteriorRows}}
        }
    end
    -- Before any inspection the initial record lists the characteristics;
    -- for a vehicle with an unknown history every reading is unknown.
    local performanceInspection = inspectionReport.latestPerformanceInspection
    local performanceEntry = performanceInspection ~= nil and performanceInspection.entry
        or ADS_Maintenance.getBaselineLogEntry(self.vehicle)
    local performanceRows = buildPerformanceRows(self.vehicle, performanceEntry)
    if #performanceRows > 0 then
        local performanceMetaText = nil
        if performanceInspection ~= nil then
            local elapsedHours = math.max(tonumber(performanceInspection.elapsedHours) or 0, 0)
            local updateText
            if elapsedHours < ADS_Maintenance.getInspectionRecheckHours() then
                updateText = getLocalizedText(
                    "ads_ws_overview_data_now",
                    "NOW"
                )
            else
                updateText = string.format(
                    getLocalizedText("ads_ws_overview_data_ago", "%s ago"),
                    string.format(
                        "%.1f %s",
                        elapsedHours,
                        string.upper(getLocalizedText("ads_ws_hours_unit", "h"))
                    )
                )
            end
            performanceMetaText = string.format(
                getLocalizedText(
                    "ads_ws_overview_last_update",
                    "Updated: %s"
                ),
                updateText
            )
        end
        self.overviewSections[#self.overviewSections + 1] = {
            id = "performance",
            title = getLocalizedText("ads_ws_overview_performance", "Performance"),
            titleColor = {0.455, 0.565, 0.115, 1},
            statusColor = {0.455, 0.565, 0.115, 1},
            items = performanceRows,
            metaText = performanceMetaText
        }
    end
    self.criticalRecommendationCount = #criticalItems
    self.recommendedRecommendationCount = #recommendedItems
    self.hasOverviewRecommendations = #criticalItems > 0
        or #recommendedItems > 0

    -- The workshop type decides whether the additional works tab exists.
    self:updateNavigationAvailability()
end

-- SmoothListElement:reloadData(true) updates section heights but can keep
-- reusing an active cell built from the previous template (e.g. compact vs.
-- expanded). Clearing active list items first forces fresh template lookup
-- while preserving the scroll position.
local function reloadServiceList(list)
    if list == nil then
        return
    end
    local viewOffset = list.viewOffset
    if list.deleteListItems ~= nil then
        list:deleteListItems()
    end
    list:reloadData(true)
    if viewOffset ~= nil and viewOffset > 0 and list.viewOffset ~= viewOffset and list.scrollTo ~= nil then
        list:scrollTo(viewOffset)
    end
end

local function queueServiceListReload(self, list)
    if list == nil then
        return
    end
    self.pendingServiceListReloads = self.pendingServiceListReloads or {}
    self.pendingServiceListReloads[list] = true
end

function ADS_WorkshopDialog:setupServiceLists()
    self.pendingServiceListReloads = nil
    for _, list in ipairs({
        self.overviewList,
        self.maintenanceList,
        self.repairList,
        self.additionalWorksList
    }) do
        if list ~= nil then
            list:setDataSource(self)
            list:setDelegate(self)
            -- Sections are rebuilt together with the data, otherwise stale
            -- headers or compact/expanded cells stay attached to the new rows.
            reloadServiceList(list)
        end
    end
    if self.orderList ~= nil then
        self.orderList:setDataSource(self)
        self.orderList:setDelegate(self)
    end
end

local function getServiceListSections(self, list)
    if list == self.overviewList then
        return self.overviewSections
    elseif list == self.maintenanceList then
        return self.maintenanceSections
    elseif list == self.repairList then
        return self.repairSections
    elseif list == self.additionalWorksList then
        return self.additionalWorkSections
    end
    return nil
end

function ADS_WorkshopDialog:getNumberOfSections(list)
    if self:isManageList(list) then
        return self:getManageSectionCount(list)
    end
    if list == self.orderList then
        return 1
    end
    local sections = getServiceListSections(self, list)
    return sections ~= nil and #sections or 0
end

function ADS_WorkshopDialog:getTitleForSectionHeader(list, section)
    if self:isManageList(list) then
        return self:getManageSectionTitle(list, section)
    end
    local sections = getServiceListSections(self, list)
    local sectionData = sections ~= nil and sections[section] or nil
    return sectionData ~= nil and sectionData.title or nil
end

-- Row backgrounds keep the neutral surface brightness and take a small share of
-- the section color, so a critical block reads reddish and a recommended block
-- yellowish: enough to draw the eye, never enough to dominate the panel.
local ROW_TINT_BASE = {0.025, 0.025, 0.025}
local ROW_TINT_MIX = 0.12

local function getRowTintColor(sectionData)
    local accent = sectionData ~= nil and sectionData.statusColor or nil
    local color = {ROW_TINT_BASE[1], ROW_TINT_BASE[2], ROW_TINT_BASE[3], 0.98}
    if accent ~= nil then
        for index = 1, 3 do
            color[index] = color[index] + (accent[index] - color[index]) * ROW_TINT_MIX
        end
    end
    return color
end

-- Work already in the order shifts its row towards the selection green, the
-- same accent the action buttons and the tuning cards use, so the list shows
-- what the cart contains without hiding the section tint underneath.
local SELECTION_ROW_ACCENT = {0.455, 0.565, 0.115}
local SELECTION_ROW_MIX = 0.30

local function getSelectionRowColor(baseColor)
    local color = {baseColor[1], baseColor[2], baseColor[3], baseColor[4]}
    for index = 1, 3 do
        color[index] = color[index]
            + (SELECTION_ROW_ACCENT[index] - color[index]) * SELECTION_ROW_MIX
    end
    return color
end

-- Action slots of the compact service rows: the primary button sits left of the
-- secondary one, and a row with a third action (the mobile quick fix) shows it
-- left of both. A single-action row and an ordered row both use the right
-- slot, so the action, and later the cart button, stay in the same place.
local ROW_ACTION_SLOT = {THIRD_X = 648, LEFT_X = 687, RIGHT_X = 726, Y = 1.5, SIZE = 34}
-- A row with the third button moves the expand arrow left of it and narrows
-- the status and freshness texts to make room.
local ROW_HEADER_LAYOUTS = {
    [false] = {statusWidth = 140, freshnessX = 576, freshnessWidth = 71, expandX = 650},
    [true] = {statusWidth = 125, freshnessX = 558, freshnessWidth = 51, expandX = 613}
}
local ROW_ACTION_PREFIXES = {"primary", "secondary", "tertiary"}
local CART_ICON_FILENAME = "workshop_cart.dds"

local function applyRowActionSlot(cell, row, orderedActionId)
    local primaryButton = cell:getAttribute("primaryAction")
    local secondaryButton = cell:getAttribute("secondaryAction")
    local tertiaryButton = cell:getAttribute("tertiaryAction")
    local hasSecondary = row.secondaryId ~= nil and secondaryButton ~= nil
    local hasTertiary = row.tertiaryId ~= nil and tertiaryButton ~= nil
    if primaryButton ~= nil then
        local slotX = hasSecondary and not orderedActionId and ROW_ACTION_SLOT.LEFT_X
            or ROW_ACTION_SLOT.RIGHT_X
        setElementBoundsPx(
            primaryButton, slotX, ROW_ACTION_SLOT.Y, ROW_ACTION_SLOT.SIZE, ROW_ACTION_SLOT.SIZE
        )
    end
    if tertiaryButton ~= nil then
        local header = ROW_HEADER_LAYOUTS[hasTertiary]
        setElementBoundsPx(cell:getAttribute("partStatus"), 430, 0, header.statusWidth, 37)
        setElementBoundsPx(cell:getAttribute("partFreshness"), header.freshnessX, 0,
            header.freshnessWidth, 37)
        setElementBoundsPx(cell:getAttribute("expandButton"), header.expandX, 1.5, 32, 34)
        setElementBoundsPx(
            tertiaryButton, ROW_ACTION_SLOT.THIRD_X, ROW_ACTION_SLOT.Y,
            ROW_ACTION_SLOT.SIZE, ROW_ACTION_SLOT.SIZE
        )
        tertiaryButton:setVisible(hasTertiary and not orderedActionId)
    end

    -- The cart look comes from its own plate and glyph elements, the same way
    -- the order list renders its remove button, so hovering keeps the remove
    -- palette instead of the action palette of the underlying elements.
    local cartPrefix = nil
    if orderedActionId ~= nil then
        cartPrefix = hasSecondary and "secondary" or "primary"
    end
    for _, prefix in ipairs(ROW_ACTION_PREFIXES) do
        local isCart = prefix == cartPrefix
        local cartSurface = cell:getAttribute(prefix .. "ActionCartSurface")
        if cartSurface ~= nil then
            cartSurface:setVisible(isCart)
        end
        local cartIcon = cell:getAttribute(prefix .. "ActionCartIcon")
        if cartIcon ~= nil then
            if isCart and cartIcon.setImageFilename ~= nil then
                cartIcon:setImageFilename(WORKSHOP_ICON_DIRECTORY .. CART_ICON_FILENAME)
            end
            cartIcon:setVisible(isCart)
        end
        local actionIcon = cell:getAttribute(prefix .. "ActionIcon")
        if actionIcon ~= nil then
            actionIcon:setVisible(not isCart)
        end
        if isCart then
            -- The selection overlay would stay green above the cart plate.
            local selectedSurface = cell:getAttribute(prefix .. "ActionSelectedSurface")
            if selectedSurface ~= nil then
                selectedSurface:setVisible(false)
            end
        end
    end
    if cartPrefix == nil then
        return
    end

    -- The cart button replaces the add buttons: the secondary slot where the
    -- row has one, the right slot of the primary otherwise.
    local cartButton = cartPrefix == "secondary" and secondaryButton or primaryButton
    if cartButton == nil then
        return
    end
    local otherButton = cartPrefix == "secondary" and primaryButton or secondaryButton
    if otherButton ~= nil then
        otherButton:setVisible(false)
    end
    cartButton:setVisible(true)
    cartButton.adsOrderId = orderedActionId
end
local function getSelectedRowActionId(self, row)
    if row == nil or self.orderSelection == nil then
        return nil
    end
    if row.primaryId ~= nil and self.orderSelection[row.primaryId] == true then
        return row.primaryId
    end
    if row.secondaryId ~= nil and self.orderSelection[row.secondaryId] == true then
        return row.secondaryId
    end
    if row.tertiaryId ~= nil and self.orderSelection[row.tertiaryId] == true then
        return row.tertiaryId
    end
    return nil
end

function ADS_WorkshopDialog:populateSectionHeader(list, section, cell)
    if self:isManageList(list) then
        local title = cell ~= nil and cell:getAttribute("sectionTitle") or nil
        -- A block with its own title (workshop settings) keeps the header empty.
        local hidden = self.isManageSectionHeaderHidden ~= nil
            and self:isManageSectionHeaderHidden(list, section)
        if title ~= nil then
            title:setText(self:getManageSectionTitle(list, section) or "")
            title:setVisible(not hidden)
        end
        local divider = cell ~= nil and cell:getAttribute("sectionDivider") or nil
        if divider ~= nil then
            divider:setVisible(not hidden)
        end
        return
    end
    local sections = getServiceListSections(self, list)
    local sectionData = sections ~= nil and sections[section] or nil
    local title = cell ~= nil and cell:getAttribute("sectionTitle") or nil
    if sectionData == nil or title == nil then
        return
    end

    title:setText(sectionData.title or "")
    local color = sectionData.titleColor or {0.455, 0.565, 0.115, 1}
    title:setTextColor(color[1], color[2], color[3], color[4])
    local meta = cell:getAttribute("sectionMeta")
    if meta ~= nil then
        local metaText = sectionData.metaText
        meta:setText(metaText or "")
        meta:setVisible(metaText ~= nil and metaText ~= "")
    end
end

function ADS_WorkshopDialog:getNumberOfItemsInSection(list, section)
    if self:isManageList(list) then
        return self:getManageItemCount(list, section)
    end
    if list == self.orderList then
        return #(self.orderListItems or {})
    end
    local sections = getServiceListSections(self, list)
    local sectionData = sections ~= nil and sections[section] or nil
    return sectionData ~= nil and #sectionData.items or 0
end

function ADS_WorkshopDialog:getCellTypeForItemInSection(list, section, index)
    if self:isManageList(list) then
        return self:getManageCellType(list, section, index)
    end
    if list == self.orderList then
        return "orderRowTemplate"
    end
    if list == self.additionalWorksList then
        return "additionalRowTemplate"
    end
    local sections = getServiceListSections(self, list)
    local sectionData = sections ~= nil and sections[section] or nil
    local row = sectionData ~= nil and sectionData.items[index] or nil
    if list == self.overviewList and row ~= nil and row.isPerformanceRow == true then
        return "overviewPerformanceRowTemplate"
    end
    local expanded = row ~= nil and self.expandedServiceRows[row.expansionKey] == true

    if list == self.maintenanceList then
        return expanded and "maintenanceExpandedRowTemplate" or "maintenanceRowTemplate"
    elseif list == self.overviewList then
        return expanded and "overviewExpandedRowTemplate" or "overviewRowTemplate"
    end
    return expanded and "repairExpandedRowTemplate" or "repairRowTemplate"
end

function ADS_WorkshopDialog:onClickServiceRow(list, section, index)
    local sections = getServiceListSections(self, list)
    local sectionData = sections ~= nil and sections[section] or nil
    local row = sectionData ~= nil and sectionData.items[index] or nil
    if row == nil or row.expansionKey == nil then
        return
    end

    self.expandedServiceRows[row.expansionKey] = not (self.expandedServiceRows[row.expansionKey] == true)
    queueServiceListReload(self, list)
end

function ADS_WorkshopDialog:onClickExpandServiceRow(button)
    local row = button ~= nil and button.adsServiceRow or nil
    local list = button ~= nil and button.adsServiceList or nil
    if row == nil or row.expansionKey == nil or list == nil then
        return
    end

    self.expandedServiceRows[row.expansionKey] = not (self.expandedServiceRows[row.expansionKey] == true)
    queueServiceListReload(self, list)
end

local function configureDynamicAction(self, button, icon, surface, selectedSurface, actionId, iconFilename)
    if button == nil or icon == nil then
        return
    end
    local visible = actionId ~= nil
    button:setVisible(visible)
    if not visible then
        return
    end
    button.adsOrderId = actionId
    local selected = self.orderSelection[actionId] == true
    local item = ORDER_ITEM_BY_ID[actionId]
    local disabled = not getIsWorkshopOpen(self)
        or getRunningWorkOrder(self.vehicle) ~= nil
        or (item ~= nil and item.disabled == true)
        or (not selected and isExclusiveActionSelected(self, actionId))
    button:setDisabled(disabled)
    button:setSelected(selected)
    if surface ~= nil and surface.setSelected ~= nil then
        surface:setSelected(selected)
    end
    if icon.setSelected ~= nil then
        icon:setSelected(selected)
    end
    if selectedSurface ~= nil then
        selectedSurface:setVisible(selected)
    end
    icon:setImageFilename(WORKSHOP_ICON_DIRECTORY .. iconFilename)
    if surface ~= nil then
        local surfaceColor = selected
            and {0.455, 0.565, 0.115, 1}
            or {0.075, 0.075, 0.07, 1}
        setElementColor(surface, surfaceColor)
    end
end

local ACTION_PRESENTATIONS = {
    repair = {
        titleKey = "ads_ws_detail_repair",
        title = "Repair",
        descriptionKey = "ads_ws_detail_repair_description",
        description = "Restore serviceable condition",
        tooltipDescriptionKey = "ads_ws_tip_component_repair",
        tooltipNoteKey = "ads_ws_tip_component_action_note",
        icon = "workshop_repair.dds"
    },
    replaceComponent = {
        titleKey = "ads_ws_detail_replace",
        title = "Replace",
        descriptionKey = "ads_ws_detail_replace_description",
        description = "Install a new component - 100% condition",
        tooltipDescriptionKey = "ads_ws_tip_component_replace",
        tooltipNoteKey = "ads_ws_tip_component_action_note",
        icon = "workshop_part_replacement.dds"
    },
    topUp = {
        titleKey = "ads_ws_detail_top_up",
        title = "Top up",
        descriptionKey = "ads_ws_detail_top_up_description",
        description = "Restore the working fluid level",
        icon = "workshop_fluid_top_up.dds"
    },
    replaceFluid = {
        titleKey = "ads_ws_detail_replace",
        title = "Replace",
        descriptionKey = "ads_ws_detail_replace_fluid_description",
        description = "Replace the fluid and restore level and quality",
        icon = "workshop_fluid_replacement.dds"
    },
    replaceConsumable = {
        titleKey = "ads_ws_detail_replace",
        title = "Replace",
        descriptionKey = "ads_ws_detail_replace_consumable_description",
        description = "Install a new consumable - 100% condition",
        icon = "workshop_part_replacement.dds"
    },
    lubricate = {
        titleKey = "ads_ws_detail_lubricate",
        title = "Lubricate",
        descriptionKey = "ads_ws_detail_lubricate_description",
        description = "Restore the lubrication level and reduce component wear",
        icon = "workshop_lubrication.dds"
    },
    tightenFasteners = {
        titleKey = "ads_ws_detail_tighten",
        title = "Tighten",
        descriptionKey = "ads_ws_detail_tighten_description",
        description = "Check and tighten bolted connections to working torque",
        icon = "workshop_repair.dds"
    },
    quickFix = {
        titleKey = "ads_ws_detail_quick_fix",
        title = "Quick fix",
        descriptionKey = "ads_ws_detail_quick_fix_description",
        description = "A quick temporary fix to reach a workshop under its own power",
        tooltipDescriptionKey = "ads_ws_tip_component_quick_fix",
        tooltipNoteKey = "ads_ws_tip_component_action_note",
        icon = "workshop_quick_fix.dds"
    }
}

local function getActionPresentation(row, prefix)
    local kind = row ~= nil and row[prefix .. "ActionKind"] or nil
    return kind ~= nil and ACTION_PRESENTATIONS[kind] or nil
end

local function getActionIconFilename(row, prefix)
    local presentation = getActionPresentation(row, prefix)
    return presentation ~= nil and presentation.icon or "workshop_part_replacement.dds"
end

-- Requirement glyphs on the title line of a card: up to four tools (three
-- from the registry plus the calibration scanner of a complex vehicle).
local ACTION_TOOL_ICON_COUNT = 4
local ACTION_TOOL_ICON_SIZE = 14
local ACTION_TOOL_ICON_GAP = 4
local ACTION_TOOL_ICON_Y = 121

local function setActionCardVisible(cell, prefix, visible)
    for _, suffix in ipairs({
        "ActionSurface",
        "ActionIcon",
        "ActionTitle",
        "ActionDescription",
        "ActionDivider",
        "ActionPriceIcon",
        "ActionPrice",
        "ActionDurationIcon",
        "ActionDuration",
        "Action"
    }) do
        setCellAttributeVisible(cell, prefix .. suffix, visible)
    end
    if not visible then
        for index = 1, ACTION_TOOL_ICON_COUNT do
            setCellAttributeVisible(cell, prefix .. "ActionToolIcon" .. index, false)
        end
    end
end

-- Action cards of the expanded rows. Two cards share the action area; a row
-- with a third action (the mobile quick fix) moves the divider left, narrows
-- the condition column and lays out three cards with the third action first.
-- Narrow cards give their description a third line instead of the width.
-- Offsets are relative to the card, in pixels.
local ACTION_CARD_LAYOUTS = {
    [2] = {order = {"primary", "secondary"}, dividerX = 338, leftWidth = 306,
        headingWidth = 310, valueX = 271,
        x = 350, width = 195, gap = 10, padding = 12, titleX = 40,
        priceX = 31, priceWidth = 96, durationIconX = 131, durationX = 150,
        descriptionY = 86, descriptionHeight = 30, descriptionLines = 2},
    [3] = {order = {"tertiary", "primary", "secondary"}, dividerX = 292, leftWidth = 262,
        headingWidth = 266, valueX = 236,
        x = 302, width = 147, gap = 8, padding = 8, titleX = 30,
        priceX = 25, priceWidth = 60, durationIconX = 90, durationX = 107,
        descriptionY = 83, descriptionHeight = 33, descriptionLines = 3}
}
local ACTION_CARD_Y = {surface = 14, icon = 118, title = 116,
    divider = 81, metaIcon = 61.5, meta = 59, button = 23}
local ACTION_CARD_HEIGHT = 132
local ACTION_DURATION_WIDTH = 33
local ACTION_BUTTON_HEIGHT = 28
local DETAIL_METRIC_VALUES = {
    {name = "metricOneValue", y = 128},
    {name = "metricTwoValue", y = 106},
    {name = "metricThreeValue", y = 84}
}

local function setCellAttributeSizePx(cell, attributeName, width, height)
    local element = cell ~= nil and cell:getAttribute(attributeName) or nil
    if element ~= nil then
        local size = GuiUtils.getNormalizedScreenValues(
            string.format("%.2fpx %.2fpx", width, height)
        )
        element:setSize(size[1], size[2])
    end
end

local function layoutActionCards(cell, cardCount)
    local layout = ACTION_CARD_LAYOUTS[cardCount] or ACTION_CARD_LAYOUTS[2]
    local y = ACTION_CARD_Y
    local inner = layout.width - 2 * layout.padding

    -- Condition column and divider.
    setCellAttributePositionPx(cell, "detailDivider", layout.dividerX, 12)
    setCellAttributeSizePx(cell, "currentConditionTitle", layout.headingWidth, 18)
    setCellAttributeSizePx(cell, "conditionDescription", layout.leftWidth, 39)
    setCellAttributeSizePx(cell, "detailFooterValue", layout.leftWidth, 22)
    for _, value in ipairs(DETAIL_METRIC_VALUES) do
        setCellAttributePositionPx(cell, value.name, layout.valueX, value.y)
    end

    cell.adsActionCards = {}
    for index, prefix in ipairs(layout.order) do
        local x = layout.x + (index - 1) * (layout.width + layout.gap)
        local left = x + layout.padding
        cell.adsActionCards[prefix] = {x = x, width = layout.width,
            padding = layout.padding, titleX = layout.titleX}
        local function place(suffix, px, py, width, height)
            setElementBoundsPx(cell:getAttribute(prefix .. suffix), px, py, width, height)
        end
        place("ActionSurface", x, y.surface, layout.width, ACTION_CARD_HEIGHT)
        place("ActionIcon", left, y.icon, 20, 20)
        place("ActionTitle", x + layout.titleX, y.title,
            layout.width - layout.titleX - layout.padding, 24)
        place("ActionDescription", left, layout.descriptionY, inner,
            layout.descriptionHeight)
        local description = cell:getAttribute(prefix .. "ActionDescription")
        if description ~= nil then
            description.textMaxNumLines = layout.descriptionLines
        end
        place("ActionDivider", left, y.divider, inner, 1)
        place("ActionPriceIcon", left, y.metaIcon, 15, 15)
        place("ActionPrice", x + layout.priceX, y.meta, layout.priceWidth, 20)
        place("ActionDurationIcon", x + layout.durationIconX, y.metaIcon, 15, 15)
        place("ActionDuration", x + layout.durationX, y.meta, ACTION_DURATION_WIDTH, 20)
        local button = cell:getAttribute(prefix .. "Action")
        setElementBoundsPx(button, left, y.button, inner, ACTION_BUTTON_HEIGHT)
        -- The plate of the button follows the new button width.
        for _, child in ipairs(button ~= nil and button.elements or {}) do
            local size = GuiUtils.getNormalizedScreenValues(
                string.format("%.2fpx %.2fpx", inner, ACTION_BUTTON_HEIGHT)
            )
            child:setSize(size[1], size[2])
        end
    end
    setCellAttributePositionPx(cell, "availableActionsTitle", layout.x, 153)
end

-- Shows the tools a repair or replacement needs (quote.requirements.tools,
-- the list the workshop tools rule checks) right-aligned on the card title
-- line: green when the place has the tool at this vehicle, orange when not.
-- The title gives up the width the glyphs take.
local function populateActionTools(self, cell, prefix, quote)
    local card = cell.adsActionCards ~= nil and cell.adsActionCards[prefix] or nil
    if card == nil or cell:getAttribute(prefix .. "ActionToolIcon1") == nil then
        return
    end
    local tools = {}
    local required = quote ~= nil and quote.requirements ~= nil
        and quote.requirements.tools or nil
    for _, tool in ipairs(required or {}) do
        if TOOL_SYMBOL_ICONS[tool] ~= nil and #tools < ACTION_TOOL_ICON_COUNT then
            tools[#tools + 1] = tool
        end
    end
    local count = #tools
    local ctx = count > 0 and getWorkshopContext(self) or nil
    local right = card.x + card.width - card.padding
    for index = 1, ACTION_TOOL_ICON_COUNT do
        local icon = cell:getAttribute(prefix .. "ActionToolIcon" .. index)
        local tool = tools[index]
        if icon ~= nil then
            icon.adsToolId = tool
            icon:setVisible(tool ~= nil)
            if tool ~= nil then
                local filename = TOOL_SYMBOL_ICONS[tool]
                if icon.adsToolIcon ~= filename then
                    icon.adsToolIcon = filename
                    icon:setImageFilename(WORKSHOP_ICON_DIRECTORY .. filename)
                end
                local color = ADS_Workshop.hasToolAt(ctx, self.vehicle, tool)
                    and ADS_Utils.COLOR_WORKSHOP_POSITIVE or ADS_Utils.COLOR_ORANGE
                icon:setImageColor(nil, color[1], color[2], color[3], color[4])
                local x = right - (count - index + 1) * ACTION_TOOL_ICON_SIZE
                    - (count - index) * ACTION_TOOL_ICON_GAP
                setElementBoundsPx(icon, x, ACTION_TOOL_ICON_Y,
                    ACTION_TOOL_ICON_SIZE, ACTION_TOOL_ICON_SIZE)
            end
        end
    end
    local iconsWidth = count > 0
        and count * (ACTION_TOOL_ICON_SIZE + ACTION_TOOL_ICON_GAP) or 0
    setElementBoundsPx(cell:getAttribute(prefix .. "ActionTitle"), card.x + card.titleX,
        ACTION_CARD_Y.title, card.width - card.titleX - card.padding - iconsWidth, 24)
end

-- A quote refused by the procedure itself (a repair with no confirmed fault)
-- never reaches the workshop rules; the card still names the missing tools,
-- as a replacement refused by the tools rule does.
local function getMissingToolsText(self, quote)
    if quote == nil or quote.allowed or quote.requirements == nil then
        return nil
    end
    local reason, args = ADS_Workshop.getMissingToolsReason(getWorkshopContext(self),
        self.vehicle, quote.requirements.tools)
    return reason ~= nil and ADS_Workshop.formatReason(reason, args) or nil
end

local TOOLTIP_REASON_ACTIONS = {
    fluidTopUpNotRequired = "fluid", lubricationAlreadyFull = "grease", fastenersAlreadyTight = "fasteners",
    stockMaterialMissing = "materials", playerPartRequired = "parts", playerPartQualityMismatch = "parts",
    workshopToolMissing = "tools", workshopEquipmentInsufficient = "tools", playerNeedsEquipment = "tools",
    playerWorkshopRequired = "tools", ownNeedsEquipment = "tools", ownNeedsStaffAndEquipment = "staff",
    ownNeedsStaff = "staff", workshopClosed = "closed", vehicleAlreadyServiced = "busy",
    workshopConsumableNotOffered = "workshop", workshopFeatureMissing = "workshop", workshopServiceUnavailable = "workshop",
    workshopMaintainabilityTooLow = "workshop", contractNotAuthorized = "contract", vehicleForSale = "sale"
}

local COMPONENT_PROCEDURE_WARNING_KEYS = {
    componentNotRepairable = "ads_ws_tip_block_component_not_repairable",
    componentTooWorn = "ads_ws_tip_block_component_worn",
    componentTerminalDamage = "ads_ws_tip_block_component_terminal",
    componentAlreadyRepaired = "ads_ws_tip_block_component_no_repair",
    usedPartNotAllowed = "ads_ws_tip_block_component_no_used",
    quickFixNoFault = "ads_ws_tip_block_quick_fix_no_fault",
    quickFixNotAllowed = "ads_ws_tip_block_quick_fix_not_allowed",
    quickFixTerminalDamage = "ads_ws_tip_block_quick_fix_terminal",
    quickFixAlreadyApplied = "ads_ws_tip_block_quick_fix_used"
}

local function getProcedureTooltip(self, row, hoverKind)
    if hoverKind == "componentWarranty" then
        return {kind = hoverKind, warning = row.warrantyDenialDescription ~= nil
            and row.warrantyDenialDescription ~= "" and g_i18n:getText("ads_ws_tip_component_warranty_denied") or nil}
    end
    local prefix = hoverKind:match("^action:(%a+)$")
    local cardIndex = tonumber(hoverKind:match("^card:(%d)$"))
    if prefix == nil and cardIndex == nil then return nil end
    local card = cardIndex ~= nil and row.cards ~= nil and row.cards[cardIndex] or nil
    local item = ORDER_ITEM_BY_ID[prefix ~= nil and row[prefix .. "Id"] or card ~= nil and card.itemId]
    local presentation = prefix ~= nil and getActionPresentation(row, prefix) or card ~= nil and {
        titleKey = card.definition ~= nil and card.definition.nameKey or card.titleKey,
        descriptionKey = card.definition ~= nil and card.definition.descriptionKey or card.descriptionKey,
        description = card.definition ~= nil and card.definition.description or card.description
    } or nil
    if item == nil or presentation == nil then return nil end
    local quote = getOrderItemQuote(self, item, getOrderItemQuality(self, item))
    local reason, args = quote ~= nil and not quote.allowed and quote.reason or nil,
        quote ~= nil and quote.reasonArgs or nil
    local sibling, siblingId
    if card ~= nil and card.definition ~= nil then
        sibling, siblingId = isAdditionalWorkSiblingSelected(self, card.definition.id)
    end
    if not sibling and self.orderSelection[item.id] ~= true then
        sibling, siblingId = isExclusiveActionSelected(self, item.id)
    end
    if reason == nil then
        if getRunningWorkOrder(self.vehicle) ~= nil then reason = "vehicleAlreadyServiced"
        elseif not getIsWorkshopOpen(self) then reason = "workshopClosed"
        elseif sibling then
            local selected = ORDER_ITEM_BY_ID[siblingId]
            reason, args = "exclusiveAction", {selected ~= nil and selected.name or ""}
        elseif item.disabled and (item.procedureType == ADS_Maintenance.PROCEDURE_TYPES.TOP_UP_FLUID
            or item.procedureType == ADS_Maintenance.PROCEDURE_TYPES.LUBRICATE
            or item.procedureType == ADS_Maintenance.PROCEDURE_TYPES.TIGHTEN_FASTENERS) then
            reason = "inspectionRequired"
        elseif item.disabled and item.procedureType == ADS_Maintenance.PROCEDURE_TYPES.QUICK_FIX_COMPONENT then
            reason = "quickFixNoFault"
        end
    end
    local warning
    if reason ~= nil and (card == nil or not ADS_Maintenance.isAdditionalWorkInstalledReason(reason)) then
        warning = quote ~= nil and not quote.allowed and getWorkshopBlockReason(self, quote)
            or ADS_Workshop.formatReason(reason, args)
        if args ~= nil and args.labelKey ~= nil then warning = g_i18n:getText(args.labelKey) end
        local action = TOOLTIP_REASON_ACTIONS[reason]
        if reason == "workshopConsumableNotOffered" and ADS_PlayerWorkshop.isSelfService(getWorkshopContext(self)) then
            action = "self"
        end
        local componentWarningKey = COMPONENT_PROCEDURE_WARNING_KEYS[
            reason == "repairNotAllowed" and args ~= nil and args.repairRestriction
                or reason == "quickFixNotAllowed" and args ~= nil and args.quickFixRestriction or reason
        ]
        if componentWarningKey ~= nil then
            warning = g_i18n:getText(componentWarningKey)
        elseif reason == "exclusiveAction" then
            warning = string.format(g_i18n:getText("ads_ws_tip_block_exclusive"), args[1])
        elseif reason == "inspectionRequired" then
            warning = g_i18n:getText("ads_ws_tip_block_inspection")
        elseif action == "self" or action == "grease" or action == "fasteners" then
            warning = g_i18n:getText("ads_ws_tip_block_" .. action)
        elseif action ~= nil then
            warning = warning .. " " .. g_i18n:getText("ads_ws_tip_block_" .. action)
        end
        if warning:find("ads_ws_error_", 1, true) ~= nil then
            warning = g_i18n:getText("ads_ws_tip_block_unavailable")
        end
    elseif reason == nil and item.disabled then warning = item.blockedReasonText end
    if item.handWork == true then warning = item.blockedReasonText end
    local kind = prefix ~= nil and row[prefix .. "ActionKind"] or "additional"
    if kind == "replaceConsumable" and row.detailKind == "filter" then kind = "replaceFilter" end
    if kind == "replaceConsumable" and row.detailKind == "battery" then kind = "replaceBattery" end
    local known = kind == "topUp" or kind == "replaceFluid" or kind == "replaceFilter"
        or kind == "lubricate" or kind == "replaceBattery" or kind == "tightenFasteners"
    -- Expanded help is shared by every component; short card descriptions stay compact.
    local description = presentation.tooltipDescriptionKey ~= nil
        and g_i18n:getText(presentation.tooltipDescriptionKey)
        or not known and (kind == "replaceConsumable" and item.name
            or getLocalizedText(presentation.descriptionKey, presentation.description)) or nil
    return {kind = kind, warning = warning, titleKey = not known and presentation.titleKey or nil,
        title = card ~= nil and presentation.titleKey == nil and (card.title or item.name) or nil,
        description = description, noteKey = presentation.tooltipNoteKey}
end

local function populateServiceDetails(self, cell, row, masked)
    if cell:getAttribute("currentConditionTitle") == nil then
        return
    end

    setCellAttributeText(cell, "currentConditionTitle", getLocalizedText(
        "ads_ws_detail_current_condition",
        "Current condition"
    ))
    setCellAttributeText(cell, "availableActionsTitle", getLocalizedText(
        "ads_ws_detail_available_actions",
        "Available actions"
    ))

    local metricAttributes = {
        {prefix = "metricOne", label = "metricOneLabel", value = "metricOneValue"},
        {prefix = "metricTwo", label = "metricTwoLabel", value = "metricTwoValue"},
        {prefix = "metricThree", label = "metricThreeLabel", value = "metricThreeValue"}
    }
    for index, attributes in ipairs(metricAttributes) do
        local metric = row.detailMetrics ~= nil and row.detailMetrics[index] or nil
        if masked and metric ~= nil then
            metric = {
                label = metric.label,
                value = getLocalizedText("ads_ws_inspecting", "Inspecting..."),
                masked = true,
                noData = false
            }
        end
        setCellAttributeText(cell, attributes.label, metric ~= nil and metric.label or "")
        setCellAttributeVisible(cell, attributes.label, metric ~= nil)
        if not populateMetricBar(cell, attributes.prefix, metric) then
            setCellAttributeText(cell, attributes.value, metric ~= nil and metric.value or "")
            setCellAttributeTextColor(
                cell,
                attributes.value,
                metric ~= nil and metric.color or (index <= 2 and {0.95, 0.78, 0.02, 1} or nil)
            )
            setCellAttributeVisible(cell, attributes.value, metric ~= nil)
        end
    end
    -- The narrow condition column of a three-card row has no room for the
    -- "Inspecting..." text next to the bars; the hatched bars say enough.
    if masked and row.tertiaryId ~= nil and ORDER_ITEM_BY_ID[row.tertiaryId] ~= nil
        and cell:getAttribute("tertiaryActionSurface") ~= nil then
        for _, attributes in ipairs(metricAttributes) do
            setCellAttributeVisible(cell, attributes.value, false)
        end
    end
    local metricCount = math.min(row.detailMetrics ~= nil and #row.detailMetrics or 0, #metricAttributes)
    setCellAttributePositionPx(cell, "conditionDescription", 18, 37 + (3 - metricCount) * 22)
    setCellAttributeText(cell, "conditionDescription", row.detailDescription or "")

    setCellAttributeText(cell, "detailFooterValue", row.detailStaleText or "")

    local primaryItem = row.primaryId ~= nil and ORDER_ITEM_BY_ID[row.primaryId] or nil
    local secondaryItem = row.secondaryId ~= nil and ORDER_ITEM_BY_ID[row.secondaryId] or nil
    local tertiaryItem = row.tertiaryId ~= nil and ORDER_ITEM_BY_ID[row.tertiaryId] or nil
    local actionCards = {
        {prefix = "primary", item = primaryItem, actionId = row.primaryId},
        {prefix = "secondary", item = secondaryItem, actionId = row.secondaryId},
        {prefix = "tertiary", item = tertiaryItem, actionId = row.tertiaryId}
    }
    -- Only templates that carry the third card can show it.
    local hasTertiaryCard = tertiaryItem ~= nil
        and cell:getAttribute("tertiaryActionSurface") ~= nil
    if cell:getAttribute("tertiaryActionSurface") ~= nil then
        layoutActionCards(cell, hasTertiaryCard and 3 or 2)
    end

    -- The refusal belongs below the inspection finding, not in the cart.
    -- Reserve independent text boxes so the warning cannot overlap the source
    -- footer; recycled/inspection-masked cells restore the normal layout.
    local denial = not masked and row.warrantyDenialDescription or nil
    local description = cell:getAttribute("conditionDescription")
    local detailLayout = ACTION_CARD_LAYOUTS[hasTertiaryCard and 3 or 2]
    local offset = (3 - metricCount) * 22
    setCellAttributeText(cell, "warrantyDenialDescription", denial or "")
    setCellAttributeVisible(cell, "warrantyDenialDescription", denial ~= nil)
    if denial ~= nil then
        setElementBoundsPx(description, 18, 56 + offset, detailLayout.leftWidth, 22)
        if description ~= nil then description.textMaxNumLines = 2 end
        setElementBoundsPx(cell:getAttribute("warrantyDenialDescription"), 18, 16,
            detailLayout.leftWidth, 38 + offset)
        setElementBoundsPx(cell:getAttribute("detailFooterValue"), 18, 2, detailLayout.leftWidth, 12)
    else
        setElementBoundsPx(description, 18, 37 + offset, detailLayout.leftWidth, 39)
        if description ~= nil then description.textMaxNumLines = 4 end
        setElementBoundsPx(cell:getAttribute("detailFooterValue"), 18, 12, detailLayout.leftWidth, 22)
    end

    for _, action in ipairs(actionCards) do
        local presentation = getActionPresentation(row, action.prefix)
        local visible = action.item ~= nil and presentation ~= nil
            and (action.prefix ~= "tertiary" or hasTertiaryCard)
        setActionCardVisible(cell, action.prefix, visible)
        if visible then
            local priceIcon = cell:getAttribute(action.prefix .. "ActionPriceIcon")
            local durationIcon = cell:getAttribute(action.prefix .. "ActionDurationIcon")
            if priceIcon ~= nil then
                priceIcon:setImageFilename(WORKSHOP_ICON_DIRECTORY .. "workshop_total_cost.dds")
            end
            if durationIcon ~= nil then
                durationIcon:setImageFilename(WORKSHOP_ICON_DIRECTORY .. "workshop_work_time.dds")
            end
            setCellAttributeText(cell, action.prefix .. "ActionTitle", getLocalizedText(
                presentation.titleKey,
                presentation.title
            ))
            local descriptionKey = presentation.descriptionKey
            local descriptionText = presentation.description
            if action.prefix == "secondary" and row.secondaryActionKind == "replaceComponent" then
                local quality = getOrderItemQuality(self, action.item)
                local partTypes = AdvancedDamageSystem.PART_TYPES or {}
                if quality == partTypes.USED or quality == "USED" then
                    descriptionKey = "ads_ws_detail_replace_component_used_description"
                    descriptionText = "Used part: 40-80% condition, 0-80% stress, reduces appraisal (-20%)"
                elseif quality == partTypes.AFTERMARKET or quality == "AFTERMARKET" then
                    descriptionKey = "ads_ws_detail_replace_component_aftermarket_description"
                    descriptionText = "Aftermarket part: 100% condition, +15% wear rate, 2.0x stress, appraisal -5%"
                elseif quality == partTypes.PREMIUM or quality == "PREMIUM" then
                    descriptionKey = "ads_ws_detail_replace_component_premium_description"
                    descriptionText = "Premium part: 100% condition, +33% lifespan, 0.6x stress, appraisal bonus (+10%)"
                else
                    descriptionKey = "ads_ws_detail_replace_component_oem_description"
                    descriptionText = "OEM part: 100% condition, factory standard reliability"
                end
            end
            local quote = getOrderItemQuote(self, action.item,
                getOrderItemQuality(self, action.item))
            if row[action.prefix .. "ActionKind"] == "replaceConsumable"
                and usesNearbyParts(self)
                and ADS_PlayerWorkshop ~= nil
                and ADS_PlayerWorkshop.getProcedureStoragePartStatus ~= nil then
                local stockFromStorage
                if self.orderSelection[action.item.id] == true and self.orderStockById ~= nil then
                    stockFromStorage = self.orderStockById[action.item.id]
                end
                local partStatus = ADS_PlayerWorkshop.getProcedureStoragePartStatus(
                    self.vehicle,
                    quote ~= nil and quote.procedure or getItemDescriptor(action.item, getOrderItemQuality(self, action.item)),
                    self.partsInventory,
                    getWorkshopContext(self),
                    {
                        allocation = self.orderPartsById ~= nil and self.orderPartsById[action.item.id] or nil,
                        stockFromStorage = stockFromStorage
                    }
                )
                if partStatus ~= nil and partStatus.fromStorage and partStatus.isUsed then
                    descriptionKey = "ads_ws_detail_replace_consumable_used_description"
                    descriptionText = "Install a used consumable from stock - current condition"
                end
            end
            local blockedReason = getWorkshopBlockReason(self, quote)
                or getMissingToolsText(self, quote)
            populateActionTools(self, cell, action.prefix, quote)
            local descriptionValue = getLocalizedText(descriptionKey, descriptionText)
            -- After the workshop and tool refusals the item explains itself:
            -- no detected fault to repair, a quick fix already applied or a
            -- fault it cannot patch.
            blockedReason = blockedReason or action.item.blockedReasonText
            -- Self-service hand work names the wrench before any other refusal.
            if action.item.handWork == true then blockedReason = action.item.blockedReasonText end
            setCellAttributeText(cell, action.prefix .. "ActionDescription",
                blockedReason or descriptionValue)
            setCellAttributeTextColor(cell, action.prefix .. "ActionDescription",
                blockedReason ~= nil and ADS_Utils.COLOR_ORANGE or {1, 1, 1, 1})
            setCellAttributeText(
                cell,
                action.prefix .. "ActionPrice",
                formatExpandedActionPrice(self, action.item)
            )
            setCellAttributeTextColor(cell, action.prefix .. "ActionPrice",
                isOrderItemWarrantyCovered(self, action.item)
                    and ADS_Utils.COLOR_WORKSHOP_POSITIVE or ACTION_PRICE_COLOR)
            setCellAttributeText(cell, action.prefix .. "ActionDuration", formatOrderItemHours(self, action.item))
            setCellAttributeText(cell, action.prefix .. "Action", self.orderSelection[action.actionId]
                and getLocalizedText("ads_ws_additional_remove", "Remove from order")
                or getLocalizedText("ads_ws_detail_add", "Add"))
        end
    end
end

-- The action plate keeps the muted look the profile gives an unavailable
-- action while the work is installed on the vehicle.
local INSTALLED_ACTION_TEXT_COLOR = {0.32, 0.32, 0.31, 1}
-- Action plate of the tuning cards, mirrored from its profile: the installed
-- work keeps the muted plate, an available action keeps the green one.
local ACTION_BUTTON_COLORS = {
    color = {0.482, 0.726, 0.098, 1},
    focused = {0.60, 0.73, 0.12, 1},
    highlighted = {0.60, 0.73, 0.12, 1},
    selected = {0.58, 0.07, 0.05, 1}
}
local INSTALLED_ACTION_COLORS = {
    color = {0.10, 0.10, 0.095, 1},
    focused = {0.10, 0.10, 0.095, 1},
    highlighted = {0.10, 0.10, 0.095, 1},
    selected = {0.10, 0.10, 0.095, 1}
}

-- Clears the hover and selection variants of a text so a marked card does not
-- react to the cursor. The profile colours are remembered for the next reuse.
local function setHoverlessTextColors(element, hoverless)
    if element == nil then
        return
    end
    if element.adsStateColors == nil then
        element.adsStateColors = {
            focused = element.textFocusedColor,
            highlighted = element.textHighlightedColor,
            selected = element.textSelectedColor
        }
    end
    if hoverless then
        element.textFocusedColor = nil
        element.textHighlightedColor = nil
        element.textSelectedColor = nil
    else
        element.textFocusedColor = element.adsStateColors.focused
        element.textHighlightedColor = element.adsStateColors.highlighted
        element.textSelectedColor = element.adsStateColors.selected
    end
end

local function setAdditionalCardTextColor(element, color)
    element:setTextColor(unpack(color))
    element:setTextFocusedColor(unpack(color))
    element:setTextHighlightedColor(unpack(color))
    element:setTextSelectedColor(unpack(color))
    element.textDisabledColor = {unpack(color)}
end

-- One card of the additional works list row. The row always carries three
-- slots; unused slots are hidden so the two-card rows stay left aligned.
-- Cards come from the configured additional works and from order item
-- providers; only configured cards carry a definition and the installed/
-- exclusive state that goes with it.
local function populateAdditionalWorkSlot(self, cell, slotIndex, row)
    local prefix = "card" .. slotIndex
    local button = cell:getAttribute(prefix)
    if button == nil then
        return
    end
    local card = row.cards ~= nil and row.cards[slotIndex] or nil
    if card == nil then
        button:setVisible(false)
        return
    end
    local definition = card.definition
    local itemId = card.itemId
    button:setVisible(true)
    button.adsAdditionalWorkId = definition ~= nil and definition.id or nil
    button.adsOrderId = itemId

    local item = ORDER_ITEM_BY_ID[itemId]
    local selected = self.orderSelection[itemId] == true
    -- A work the vehicle cannot take stays listed with its reason (for
    -- example firmware on an engine without an electronic control unit).
    local unavailableReason, unavailableArgs = nil, nil
    if definition ~= nil and ADS_Maintenance ~= nil
        and ADS_Maintenance.getAdditionalWorkUnavailableReason ~= nil then
        unavailableReason, unavailableArgs =
            ADS_Maintenance.getAdditionalWorkUnavailableReason(self.vehicle, definition.id)
    end
    local active = (unavailableReason ~= nil and ADS_Maintenance.isAdditionalWorkInstalledReason(unavailableReason))
        or (definition ~= nil and ADS_Maintenance ~= nil
            and ADS_Maintenance.isAdditionalWorkActive ~= nil
            and ADS_Maintenance.isAdditionalWorkActive(self.vehicle, definition.id) == true)
    local applicable = unavailableReason == nil
    local siblingSelected = definition ~= nil
        and isAdditionalWorkSiblingSelected(self, definition.id)
    local disabled = active or item == nil or item.disabled == true
        or (not selected and isExclusiveActionSelected(self, itemId))
        or not applicable
        or siblingSelected
        or not getIsWorkshopOpen(self)
        or getRunningWorkOrder(self.vehicle) ~= nil
        or self.inspectionInProgress == true
    button:setSelected(selected)
    button:setDisabled(disabled)

    -- An installed upgrade with a reverse action remains clickable and quoted.
    local base = definition ~= nil and definition.baseId ~= nil
        and ADS_Maintenance.getAdditionalWorkDefinition(definition.baseId) or nil
    local switchedOff = base ~= nil and definition.operation == "enable"
    local installedOnly = active and not selected
    local marked = active or selected or (base ~= nil and not switchedOff)
    local frame = cell:getAttribute(prefix .. (marked and "InstalledFrame" or "Border"))
    local banner = cell:getAttribute(prefix .. "Banner")
    if banner ~= nil and frame ~= nil then
        banner.color = {unpack(frame.color)}
        banner.colorFocused = banner.color
        banner.colorHighlighted = banner.color
        banner.colorSelected = banner.color
        banner.colorDisabled = banner.color
    end
    local status = cell:getAttribute(prefix .. "Status")
    if status ~= nil then
        status:setText(selected and getLocalizedText("ads_ws_additional_in_order", "In order")
            or switchedOff and getLocalizedText("ads_ws_additional_disabled", "Disabled")
            or ((active or base ~= nil) and getLocalizedText("ads_ws_additional_installed", "Installed")
            or getLocalizedText("ads_ws_additional_not_installed", "Not installed")))
        setAdditionalCardTextColor(status, {1, 1, 1, 1})
    end
    for suffix, visible in pairs({StatusIcon = marked, StatusLockedIcon = not marked}) do
        local statusIcon = cell:getAttribute(prefix .. suffix)
        if statusIcon ~= nil then statusIcon:setVisible(visible) end
    end
    local icon = cell:getAttribute(prefix .. "Icon")
    local iconFile = definition ~= nil and definition.icon or card.icon
    if icon ~= nil and iconFile ~= nil then
        local iconDirectory = definition ~= nil
            and WORKSHOP_ICON_DIRECTORY
            or (card.iconDirectory or WORKSHOP_ICON_DIRECTORY)
        icon:setImageFilename(iconDirectory .. iconFile)
    end
    if icon ~= nil then
        local color = marked and frame ~= nil and frame.color or {0.64, 0.64, 0.64, 1}
        icon:setImageColor(nil, unpack(color))
        for _, state in ipairs({GuiOverlay.STATE_FOCUSED, GuiOverlay.STATE_HIGHLIGHTED,
            GuiOverlay.STATE_SELECTED, GuiOverlay.STATE_DISABLED}) do
            icon:setImageColor(state, unpack(color))
        end
    end

    -- The installed frame and tint make the card look the way a selected card
    -- looks, without following the cursor; the texts and glyphs stay neutral.
    for _, name in ipairs({prefix .. "InstalledFrame", prefix .. "InstalledSurface"}) do
        local overlay = cell:getAttribute(name)
        if overlay ~= nil then
            overlay:setVisible(marked)
        end
    end
    local title = cell:getAttribute(prefix .. "Title")
    if title ~= nil then
        local equipment = base or definition
        title:setText(equipment ~= nil
            and getLocalizedText(equipment.nameKey, equipment.name)
            or card.title)
        setAdditionalCardTextColor(title, {1, 1, 1, 1})
    end
    local description = cell:getAttribute(prefix .. "Description")
    if description ~= nil then
        -- The vehicle reason first, then what the workshop lacks (type, staff,
        -- equipment, hours): both read in orange instead of the description.
        local blockedReason
        if not active then
            blockedReason = unavailableReason ~= nil
                and ADS_Workshop.formatReason(unavailableReason, unavailableArgs)
                or item ~= nil and getWorkshopBlockReason(self,
                    getOrderItemQuote(self, item, getOrderItemQuality(self, item))) or nil
        end
        local content = definition ~= nil
            and getLocalizedText(definition.descriptionKey, definition.description)
            or getLocalizedText(card.descriptionKey, card.description)
        content = content or ""
        description:setText(blockedReason or (content ~= ""
            and ("→ " .. string.gsub(content, "\n", "\n→ ")) or ""))
        description.adsBaseTextColor = description.adsBaseTextColor or {unpack(description.textColor)}
        local color = blockedReason ~= nil and ADS_Utils.COLOR_ORANGE or description.adsBaseTextColor
        setAdditionalCardTextColor(description, color)
    end
    -- A work that is already installed, or that the vehicle cannot take, is
    -- not quoted: its price and duration read as dashes.
    local note = cell:getAttribute(prefix .. "Note")
    if note ~= nil then
        local quoted = not installedOnly and unavailableReason == nil
        local price = quoted and item ~= nil
            and g_i18n:formatMoney(getOrderItemPrice(self, item), 0, true, false)
            or "-"
        local duration = quoted and item ~= nil and formatOrderItemHours(self, item) or "-"
        note:setText(price .. " · " .. duration)
        setAdditionalCardTextColor(note, {0.64, 0.70, 0.60, 1})
    end
    local action = cell:getAttribute(prefix .. "Action")
    if action ~= nil then
        local textKey, textFallback
        if selected then
            textKey, textFallback = "ads_ws_additional_remove", "Remove from order"
        elseif active then
            textKey, textFallback = "ads_ws_additional_installed", "Installed"
        elseif siblingSelected then
            textKey, textFallback = "ads_ws_additional_in_order", "In order"
        elseif base ~= nil then
            textKey, textFallback = definition.nameKey, definition.name
        else
            textKey, textFallback = "ads_ws_additional_add", "Add to order"
        end
        action:setText(getLocalizedText(textKey, textFallback))
        -- An installed work keeps the muted "unavailable action" look: grey
        -- plate, grey label, no reaction to the cursor.
        action.adsBaseTextColor = action.adsBaseTextColor
            or {action.textColor[1], action.textColor[2], action.textColor[3], action.textColor[4]}
        local actionColor = installedOnly and INSTALLED_ACTION_TEXT_COLOR or action.adsBaseTextColor
        action:setTextColor(actionColor[1], actionColor[2], actionColor[3], actionColor[4])
        setHoverlessTextColors(action, installedOnly)

        local surface = cell:getAttribute(prefix .. "ActionSurface")
        if surface ~= nil then
            local ownColors = installedOnly and INSTALLED_ACTION_COLORS or ACTION_BUTTON_COLORS
            surface.color = {ownColors.color[1], ownColors.color[2], ownColors.color[3], ownColors.color[4]}
            surface.colorFocused = {ownColors.focused[1], ownColors.focused[2],
                ownColors.focused[3], ownColors.focused[4]}
            surface.colorHighlighted = {ownColors.highlighted[1], ownColors.highlighted[2],
                ownColors.highlighted[3], ownColors.highlighted[4]}
            surface.colorSelected = {ownColors.selected[1], ownColors.selected[2],
                ownColors.selected[3], ownColors.selected[4]}
        end
    end
end

function ADS_WorkshopDialog:populateCellForItemInSection(list, section, index, cell)
    -- SmoothList can reuse a cell for another consumable or a different page.
    cell.adsFluidTooltipRow, cell.adsFluidTooltipType = nil, nil
    if self:isManageList(list) then
        return self:populateManageCell(list, section, index, cell)
    end
    if list == self.orderList then
        local item = self.orderListItems ~= nil and self.orderListItems[index] or nil
        if item == nil then
            return
        end

        local icon = cell:getAttribute("orderIcon")
        local name = cell:getAttribute("orderName")
        local price = cell:getAttribute("orderPrice")
        local qualityOption = cell:getAttribute("orderQuality")
        local removeButton = cell:getAttribute("removeOrder")
        local removeIcon = cell:getAttribute("removeOrderIcon")
        local partStatus = cell:getAttribute("orderPartStatus")
        if partStatus ~= nil then
            partStatus:setVisible(false)
        end
        setElementBoundsPx(name, 44, 11, 158, 17)
        setElementBoundsPx(price, 205, 11, 58, 17)

        if item.isAdjustment == true then
            if icon ~= nil and item.icon ~= nil then
                icon:setImageFilename(
                    (item.iconDirectory or SERVICE_ICON_DIRECTORY) .. item.icon
                )
            end
            if name ~= nil then
                name:setText(item.name)
            end
            if price ~= nil then
                price:setText(item.price)
            end
            if qualityOption ~= nil then
                qualityOption:setVisible(false)
            end
            -- The row keeps the red remove button of the list, inactive:
            -- a price line leaves the order only with its position.
            if removeButton ~= nil then
                removeButton.adsOrderId = nil
                removeButton.name = nil
                removeButton:setDisabled(true)
            end
            if removeIcon ~= nil then
                removeIcon:setImageFilename(WORKSHOP_ICON_DIRECTORY .. "workshop_cart.dds")
            end
            return
        end

        if icon ~= nil then
            icon:setImageFilename(
                (item.iconDirectory or SERVICE_ICON_DIRECTORY) .. item.icon
            )
        end
        if name ~= nil then
            name:setText(item.name)
        end
        if price ~= nil then
            price:setText(g_i18n:formatMoney(getOrderItemPrice(self, item), 0, true, false))
        end
        if removeButton ~= nil then
            removeButton.adsOrderId = item.id
            removeButton.name = item.id
            removeButton:setDisabled(not getIsWorkshopOpen(self)
                or getRunningWorkOrder(self.vehicle) ~= nil)
        end
        if removeIcon ~= nil then
            removeIcon:setImageFilename(WORKSHOP_ICON_DIRECTORY .. "workshop_cart.dds")
        end

        local hasQuality = item.qualityType ~= nil
        if usesNearbyParts(self) then
            local quote = getOrderItemQuote(self, item, getOrderItemQuality(self, item))
            if quote ~= nil and ((quote.requirements ~= nil and quote.requirements.parts ~= nil)
                or item.procedureType == ADS_Maintenance.PROCEDURE_TYPES.REPLACE_CONSUMABLE) then
                local storageStatus
                if ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.getProcedureStoragePartStatus ~= nil then
                    local stockFromStorage
                    if self.orderSelection[item.id] == true and self.orderStockById ~= nil then
                        stockFromStorage = self.orderStockById[item.id]
                    end
                    storageStatus = ADS_PlayerWorkshop.getProcedureStoragePartStatus(
                        self.vehicle,
                        quote.procedure,
                        self.partsInventory,
                        getWorkshopContext(self),
                        {
                            allocation = self.orderPartsById ~= nil and self.orderPartsById[item.id] or nil,
                            stockFromStorage = stockFromStorage
                        }
                    )
                elseif quote.requirements ~= nil and quote.requirements.parts ~= nil then
                    -- Stock status is independent of other work restrictions.
                    local ctx = getWorkshopContext(self)
                    local canBuyMissing = ADS_PlayerWorkshop.canBuyMissingParts ~= nil
                        and ADS_PlayerWorkshop.canBuyMissingParts(ctx, self.vehicle)
                    local allocation = self.orderPartsById ~= nil and self.orderPartsById[item.id] or nil
                    if allocation == nil then
                        local _, _, results = ADS_PlayerWorkshop.checkOrderParts(self.vehicle,
                            {quote.procedure}, self.partsInventory, {ctx = ctx, allowMissing = canBuyMissing})
                        allocation = results[1]
                    end
                    storageStatus = {
                        fromStorage = allocation ~= nil and allocation.fromStorage == true,
                        isUsed = allocation ~= nil and allocation.isUsed == true,
                        allowed = allocation ~= nil and allocation.allowed == true,
                        canBuyMissing = canBuyMissing
                    }
                end
                if storageStatus ~= nil then
                    if partStatus ~= nil then
                        partStatus:setVisible(true)
                        -- Stock status is independent of other work restrictions.
                        local textKey, color = "ads_self_repair_part_missing", ADS_Utils.COLOR_ORANGE
                        if storageStatus.fromStorage then
                            textKey = storageStatus.isUsed and "ads_self_repair_part_used" or "ads_self_repair_part_available"
                            color = storageStatus.isUsed and ADS_Utils.COLOR_YELLOW or ADS_Utils.COLOR_GREEN
                        elseif storageStatus.allowed and storageStatus.canBuyMissing then
                            textKey = "ads_own_setting_parts_buy"
                            color = ADS_Utils.COLOR_YELLOW
                        end
                        partStatus:setText(g_i18n:getText(textKey))
                        partStatus:setTextColor(color[1], color[2], color[3], color[4])
                    end
                    setElementBoundsPx(name, 44, 22, 158, 17)
                    setElementBoundsPx(price, 205, 22, 58, 17)
                end
            end
        end
        if qualityOption ~= nil then
            -- Without a quality choice the row shows the quality of the
            -- part at hand as a plain chip: no arrows, no switching.
            local nearby = usesNearbyParts(self)
            local options = getItemQualityOptions(self, item)
            local qualityChoice = nearby and #options > 1
                or (not nearby and ADS_Workshop.allowsQualityChoice(getWorkshopContext(self)))
            setQualityOptionArrowsVisible(qualityOption, qualityChoice)
            local showQuality = hasQuality and (not nearby or #options > 0)
            qualityOption:setVisible(showQuality)
            if showQuality then
                -- Keep the work name above the quality selector, including
                -- workshops that do not display a nearby-parts status.
                setElementBoundsPx(name, 44, 22, 158, 17)
                setElementBoundsPx(price, 205, 22, 58, 17)
            end
            qualityOption:setDisabled(not qualityChoice or not getIsWorkshopOpen(self)
                or getRunningWorkOrder(self.vehicle) ~= nil)
            qualityOption.adsOrderId = hasQuality and item.id or nil
            qualityOption.adsQualityType = hasQuality and item.qualityType or nil
            if hasQuality then
                local quality = getOrderItemQuality(self, item)
                self.orderQualityById[item.id] = quality
                local texts, state = {}, 1
                for index, definition in ipairs(options) do
                    texts[index] = getLocalizedText(definition.textKey, definition.fallback)
                    if definition.value == quality then state = index end
                end
                qualityOption:setTexts(texts)
                qualityOption:setState(state)
                self:applyQualityBadge(
                    qualityOption,
                    item.qualityType,
                    quality,
                    ORDER_QUALITY_BADGE_SLOT,
                    ADS_Utils.getConsumableSizeBadge(self.vehicle, item.targetId),
                    item.targetId
                )
            end
        end
        return
    end

    local sections = getServiceListSections(self, list)
    local sectionData = sections ~= nil and sections[section] or nil
    local row = sectionData ~= nil and sectionData.items[index] or nil
    if row == nil then
        return
    end

    if (list == self.maintenanceList or list == self.overviewList)
        and ADS_ConsumableTooltip.isConsumable(row.consumableKey) then
        cell.adsFluidTooltipRow = row
        cell.adsFluidTooltipType = ADS_ConsumableTooltip.getType(self.vehicle, row.tooltipConsumableKey or row.consumableKey)
    elseif (list == self.repairList or list == self.overviewList) and row.primaryId ~= nil then
        cell.adsFluidTooltipRow, cell.adsFluidTooltipType = row, "procedure"
    elseif list == self.additionalWorksList and row.cards ~= nil then
        cell.adsFluidTooltipRow, cell.adsFluidTooltipType = row, "procedure"
    end

    local masked = self.workInProgress == true
    if list == self.additionalWorksList then
        for slotIndex = 1, 3 do
            populateAdditionalWorkSlot(self, cell, slotIndex, row)
        end
        return
    end
    if row.isPerformanceRow == true then
        populatePerformanceRow(cell, row, masked)
        return
    end

    -- Rows repeat their section color as a subdued background, so a critical
    -- block reads red and a recommended block reads yellow, and rows whose work
    -- is already in the order turn towards the selection green.
    local orderedActionId = getSelectedRowActionId(self, row)
    local rowSurface = cell:getAttribute("rowSurface")
    if rowSurface ~= nil then
        local rowColor = getRowTintColor(sectionData)
        if orderedActionId ~= nil then
            rowColor = getSelectionRowColor(rowColor)
        end
        setElementColor(rowSurface, rowColor)
    end

    local icon = cell:getAttribute("partIcon")
    local name = cell:getAttribute("partName")
    local status = cell:getAttribute("partStatus")
    local statusIcon = cell:getAttribute("statusIcon")
    local expandButton = cell:getAttribute("expandButton")
    local expandIcon = cell:getAttribute("expandIcon")
    local replacementHours = cell:getAttribute("replacementHours")
    local replacementHoursSurface = cell:getAttribute("replacementHoursSurface")
    local showReplacementHours = row.replacementHours ~= nil
    if replacementHours ~= nil then
        replacementHours:setText(row.replacementHours or "")
        replacementHours:setVisible(showReplacementHours)
        if name ~= nil then
            local width = GuiUtils.getNormalizedScreenValues(
                showReplacementHours and "273px 0px" or "360px 0px")
            name:setSize(width[1], nil)
        end
    end
    if replacementHoursSurface ~= nil then
        replacementHoursSurface:setVisible(showReplacementHours)
    end
    if icon ~= nil then icon:setImageFilename(SERVICE_ICON_DIRECTORY .. row.icon) end
    if name ~= nil then name:setText(row.name) end
    local nameBadges = {
        {
            element = cell:getAttribute("sizeBadge"),
            textElement = cell:getAttribute("sizeBadgeText"),
            badge = row.sizeBadge
        },
        {
            element = cell:getAttribute("tierBadge"),
            textElement = cell:getAttribute("tierBadgeText"),
            badge = row.tierBadge
        },
        {
            element = cell:getAttribute("warrantyBadge"),
            textElement = cell:getAttribute("warrantyBadgeText"),
            badge = row.warrantyBadge
        }
    }
    ADS_Utils.applyNameBadges(name, nameBadges,
        showReplacementHours and CONSUMABLE_HOURS_BADGE_LAYOUT or nil)
    if showReplacementHours and name ~= nil then
        local gap = GuiUtils.getNormalizedScreenValues("6px 0px")
        for _, chip in ipairs(nameBadges) do
            if chip.badge ~= nil and chip.element ~= nil and chip.element:getIsVisible() then
                local width = math.max(chip.element.position[1] - name.position[1] - gap[1], 0)
                name:setSize(math.min(name.size[1], width), nil)
            end
        end
    end
    if status ~= nil then
        if masked then
            status:setText(getLocalizedText("ads_ws_inspecting", "Inspecting..."))
            status:setTextColor(0.6, 0.6, 0.6, 1)
            if statusIcon ~= nil then
                statusIcon:setImageFilename(
                    WORKSHOP_ICON_DIRECTORY .. "workshop_diagnostics.dds"
                )
                statusIcon:setImageColor(nil, 0.6, 0.6, 0.6, 1)
                statusIcon:setVisible(true)
            end
        else
            status:setText(row.status)
            local statusColor = sectionData.statusColor or row.statusColor or {0.95, 0.78, 0.02, 1}
            status:setTextColor(statusColor[1], statusColor[2], statusColor[3], statusColor[4])
            if statusIcon ~= nil and row.statusIcon ~= nil then
                statusIcon:setImageFilename(WORKSHOP_ICON_DIRECTORY .. row.statusIcon)
                statusIcon:setImageColor(
                    nil,
                    statusColor[1],
                    statusColor[2],
                    statusColor[3],
                    statusColor[4]
                )
                statusIcon:setVisible(true)
            elseif statusIcon ~= nil then
                statusIcon:setVisible(false)
            end
        end
    end
    local freshness = cell:getAttribute("partFreshness")
    if freshness ~= nil then
        local freshnessText = row.freshnessDetailed or row.freshness or ""
        freshness:setText(masked and "" or freshnessText)
        local color = row.freshnessColor
        if color ~= nil then
            freshness:setTextColor(color[1], color[2], color[3], color[4])
        end
        freshness:setVisible(not masked and freshnessText ~= "")
    end
    if expandButton ~= nil then
        expandButton.adsServiceRow = row
        expandButton.adsServiceList = list
    end
    if expandIcon ~= nil then
        local expanded = self.expandedServiceRows[row.expansionKey] == true
        expandIcon:setImageFilename(WORKSHOP_ICON_DIRECTORY
            .. (expanded and "workshop_collapse.dds" or "workshop_expand.dds"))
    end

    configureDynamicAction(
        self,
        cell:getAttribute("primaryAction"),
        cell:getAttribute("primaryActionIcon"),
        cell:getAttribute("primaryActionButtonSurface"),
        cell:getAttribute("primaryActionSelectedSurface"),
        row.primaryId,
        getActionIconFilename(row, "primary")
    )
    configureDynamicAction(
        self,
        cell:getAttribute("secondaryAction"),
        cell:getAttribute("secondaryActionIcon"),
        cell:getAttribute("secondaryActionButtonSurface"),
        cell:getAttribute("secondaryActionSelectedSurface"),
        row.secondaryId,
        getActionIconFilename(row, "secondary")
    )
    configureDynamicAction(
        self,
        cell:getAttribute("tertiaryAction"),
        cell:getAttribute("tertiaryActionIcon"),
        cell:getAttribute("tertiaryActionButtonSurface"),
        cell:getAttribute("tertiaryActionSelectedSurface"),
        row.tertiaryId,
        getActionIconFilename(row, "tertiary")
    )

    -- Compact rows offer their actions in two slots. A row that offers only one
    -- action keeps it in the right slot, and a row whose work is already in the
    -- order shows a single cart button in that slot instead of any add choice.
    if list ~= self.additionalWorksList and self.expandedServiceRows[row.expansionKey] ~= true then
        applyRowActionSlot(cell, row, orderedActionId)
    end

    if self.expandedServiceRows[row.expansionKey] == true then
        populateServiceDetails(self, cell, row, masked)
    end
end

-- The header status dot and text are green while the workshop type the player
-- is using accepts work and red while it is closed.
local HEADER_STATUS_COLOR_OPEN = {0.455, 0.565, 0.115, 1}
local HEADER_STATUS_COLOR_CLOSED = {0.8, 0.18, 0.12, 1}

-- Colors of the workshop type plate in the lower left corner come from the
-- workshop type definition; only the unknown fallback lives here.
local WORKSHOP_TYPE_COLOR_UNKNOWN = {0.86, 0.86, 0.86, 1}
local WORKSHOP_TYPE_ICON_UNKNOWN = "workshop_status_unknown.dds"

local function getWorkshopBadgeColor(tone)
    if tone == ADS_Workshop.BADGE_TONES.POSITIVE then
        return ADS_Utils.COLOR_WORKSHOP_POSITIVE
    elseif tone == ADS_Workshop.BADGE_TONES.NOTICE then
        return ADS_Utils.COLOR_YELLOW
    elseif tone == ADS_Workshop.BADGE_TONES.WARNING then
        return ADS_Utils.COLOR_ORANGE
    elseif tone == ADS_Workshop.BADGE_TONES.CRITICAL then
        return ADS_Utils.COLOR_RED
    end
    return {0.85, 0.85, 0.82, 1}
end

local function getWorkshopTypePresentation(workshopType)
    local definition = ADS_Workshop.getType(workshopType)
    if definition == nil then
        return nil
    end
    return {icon = definition.icon, color = definition.color}
end

function ADS_WorkshopDialog:updateHeaderTime()
    if g_currentMission == nil or g_currentMission.environment == nil then
        return
    end
    local currentHour = (tonumber(g_currentMission.environment.dayTime) or 0) / 3600000 % 24
    local activeWorkshopType = getActiveWorkshopType(self)
    -- The working hours of the active workshop as resolved for this vehicle:
    -- the own workshop staff moves them.
    local openHour, closeHour = ADS_Workshop.getScheduleHours(
        getWorkshopContext(self)
    )
    local isOpen = getIsWorkshopOpen(self)
    local alwaysAvailable = ADS_Workshop.isAlwaysAvailable(getWorkshopContext(self))
    local workshopStateChanged = self.lastWorkshopOpen ~= nil
        and self.lastWorkshopOpen ~= isOpen
    self.lastWorkshopOpen = isOpen
    self.headerClockText:setText(formatClock(currentHour))
    local statusColor = isOpen
        and HEADER_STATUS_COLOR_OPEN or HEADER_STATUS_COLOR_CLOSED
    -- The header status repeats the overview card layout: a state icon next to
    -- an overline, the state word and the timing detail.
    self.headerStatusOverline:setText(getLocalizedText(
        "ads_ws_header_status_overline",
        "Status"
    ))
    self.headerStatusState:setText(getLocalizedText(
        isOpen and "ads_ws_header_status_open" or "ads_ws_header_status_closed",
        isOpen and "Open" or "Closed"
    ))
    self.headerStatusState:setTextColor(
        statusColor[1], statusColor[2], statusColor[3], statusColor[4])
    local statusDetail
    if alwaysAvailable then
        statusDetail = getLocalizedText("ads_ws_header_status_always", "24/7")
    elseif isOpen then
        statusDetail = string.format(
            getLocalizedText("ads_ws_header_status_until", "until %s"),
            formatClock(closeHour)
        )
    else
        statusDetail = string.format(
            getLocalizedText("ads_ws_header_status_opens_at", "opens at %s"),
            formatClock(openHour)
        )
    end
    self.headerStatusDetail:setText(statusDetail)
    self:setHeaderStatusIcon(
        isOpen and "workshop_status_normal.dds" or "workshop_status_attention.dds",
        statusColor
    )

    if self.managementOnly then
        self:setWorkshopTypePlate(activeWorkshopType)
        return
    end
    local runningWorkOrder = getRunningWorkOrder(self.vehicle)
    local _, selectedHours, _, selectedTotals = getSelectedOrderTotals(self)
    local durationMs = runningWorkOrder ~= nil
        and math.max(tonumber(ADS_Maintenance.getVehicleSpec(self.vehicle).maintenanceTimer) or 0, 0)
        or selectedHours * 3600000
    local finishTime, finishDays = ADS_Maintenance.getWorkOrderFinishTime(
        self.vehicle,
        durationMs,
        runningWorkOrder ~= nil and runningWorkOrder.workshopType or self.workshopType,
        runningWorkOrder,
        runningWorkOrder == nil and selectedTotals ~= nil
            and selectedTotals.startDelayHours or nil
    )
    local finishText = durationMs > 0
        and ADS_Utils.formatFinishTime(finishTime, finishDays) or "--:--"
    self.orderFinishTimeText:setText(finishText)
    self:setWorkshopTypePlate(activeWorkshopType)
    if workshopStateChanged then
        self:setupServiceLists()
        self:updateInspectionState()
        self:syncOrderControls()
    end
    self:updateServiceProgressText()
end

-- The header status icon carries the state color the way the overview card
-- tints its own status glyph, so the state is readable without the dot.
function ADS_WorkshopDialog:setHeaderStatusIcon(iconFilename, color)
    if self.headerStatusIcon == nil
        or self.headerStatusIcon.setImageFilename == nil then
        return
    end
    if self.headerStatusIconKey ~= iconFilename then
        self.headerStatusIconKey = iconFilename
        self.headerStatusIcon:setImageFilename(WORKSHOP_ICON_DIRECTORY .. iconFilename)
    end
    self.headerStatusIcon:setImageColor(
        nil, color[1], color[2], color[3], color[4])
end

-- The type plate keeps the header styling: a monochrome glyph, the gray label
-- and the type word in the color of the active workshop type. The edit pencil
-- stays neutral until focused or hovered, when it takes the same type color.
function ADS_WorkshopDialog:setWorkshopTypePlate(workshopType)
    if self.workshopTypeText == nil then
        return
    end
    local presentation = getWorkshopTypePresentation(workshopType)
    local color = presentation ~= nil and presentation.color or WORKSHOP_TYPE_COLOR_UNKNOWN
    self.workshopTypeOverline:setText(getLocalizedText(
        "ads_ws_workshop_type_overline",
        "Workshop Type"
    ))
    self.workshopTypeText:setText(utf8ToUpper(getLocalizedText(
        workshopType,
        "Workshop"
    )))
    self.workshopTypeText:setTextColor(color[1], color[2], color[3], color[4])
    -- Keep live details from their original providers in the richer type help.
    -- Reuse the row until its contents change, so header ticks do not reset hover.
    self.workshopTypeTooltipBadges = ADS_Workshop.collectBadges(getWorkshopContext(self), self.vehicle)
    local badgeSignature = {}
    for _, badge in ipairs(self.workshopTypeTooltipBadges) do
        badgeSignature[#badgeSignature + 1] = tostring(badge.tone) .. ":" .. badge.text
    end
    local signature = tostring(workshopType) .. ":" .. table.concat(badgeSignature, "|")
    if self.workshopTypeTooltipCell == nil then
        self.workshopTypeTooltipCell = {
            adsFluidTooltipType = "workshopType", adsFluidTooltipTargets = WORKSHOP_TOOLTIP_TARGETS,
            getAttribute = function(_, name) return self[name] end
        }
    end
    if self.workshopTypeTooltipSignature ~= signature then
        local badges = {}
        for _, badge in ipairs(self.workshopTypeTooltipBadges) do
            badges[#badges + 1] = {text = badge.text, color = getWorkshopBadgeColor(badge.tone)}
        end
        self.workshopTypeTooltipCell.adsFluidTooltipRow = {
            workshopType = workshopType, name = getLocalizedText(workshopType, "Workshop"), badges = badges
        }
        self.workshopTypeTooltipSignature = signature
    end
    if self.workshopTypeEditButton ~= nil then
        self.workshopTypeEditButton:setVisible(self.workshopSiteKey ~= nil and not isCallOut(self))
        self.workshopTypeEditButton:setDisabled(not self.workshopSiteEditable
            or self.workOrderRequestPending or getRunningWorkOrder(self.vehicle) ~= nil)
    end
    if self.workshopTypeEditIcon ~= nil and self.workshopTypeEditColor ~= color then
        self.workshopTypeEditColor = color
        for _, state in ipairs({GuiOverlay.STATE_FOCUSED, GuiOverlay.STATE_HIGHLIGHTED,
            GuiOverlay.STATE_SELECTED}) do
            self.workshopTypeEditIcon:setImageColor(state, color[1], color[2], color[3], color[4])
        end
        local surface = self.workshopTypeEditSurface
        if surface ~= nil then
            surface.colorFocused = {color[1], color[2], color[3], 0.14}
            surface.colorHighlighted = surface.colorFocused
            surface.colorSelected = {color[1], color[2], color[3], 0.20}
        end
    end
    self:updateWorkshopEquipment()
    if self.workshopTypeIcon == nil or self.workshopTypeIcon.setImageFilename == nil then
        return
    end
    local icon = presentation ~= nil and presentation.icon or WORKSHOP_TYPE_ICON_UNKNOWN
    if self.workshopTypeIconKey ~= icon then
        self.workshopTypeIconKey = icon
        self.workshopTypeIcon:setImageFilename(WORKSHOP_ICON_DIRECTORY .. icon)
    end
    self.workshopTypeIcon:setImageColor(nil, color[1], color[2], color[3], color[4])
end

-- ----------------------------------------------------------
--                WORKSHOP TOOLTIPS AND EQUIPMENT
-- ----------------------------------------------------------

function ADS_WorkshopDialog:hideWorkshopEquipmentTooltip()
    self.hoveredEquipmentIcon = nil
    self.hoveredEquipmentTextKey = nil
    self.equipmentTooltipElapsed = 0
    if self.workshopEquipmentTooltipBox ~= nil then
        self.workshopEquipmentTooltipBox:setVisible(false)
    end
end

local function isMouseOverTooltipElement(element)
    return element ~= nil and element:getIsVisible()
        and GuiUtils.checkOverlayOverlap(g_lastMousePosX, g_lastMousePosY,
            element.absPosition[1], element.absPosition[2], element.absSize[1], element.absSize[2])
end

local function getHoveredWorkshopTooltip(self)
    if isMouseOverTooltipElement(self.workshopEquipmentRow) then
        for index, symbol in ipairs(EQUIPMENT_SYMBOLS) do
            local icon = self["workshopEquipmentIcon" .. index]
            if isMouseOverTooltipElement(icon) then
                return icon, symbol.tool ~= nil and ("ads_ws_tool_" .. symbol.tool)
                    or ("ads_own_equipment_" .. symbol.equipment)
            end
        end
    end

    -- Query only the row under the cursor, within the list's visible bounds.
    -- SmoothList recycles cells, so resolve the current tool on every hover.
    local list = self.activePage == "overview" and self.overviewList
        or self.activePage == "repair" and self.repairList or nil
    if isMouseOverTooltipElement(list) then
        local cell = list:getElementAtScreenPosition(g_lastMousePosX, g_lastMousePosY)
        if cell ~= nil then
            for _, prefix in ipairs(ROW_ACTION_PREFIXES) do
                for index = 1, ACTION_TOOL_ICON_COUNT do
                    local icon = cell:getAttribute(prefix .. "ActionToolIcon" .. index)
                    if isMouseOverTooltipElement(icon) and icon.adsToolId ~= nil then
                        return icon, "ads_ws_tool_" .. icon.adsToolId
                    end
                end
            end
        end
    end
    return nil
end

-- Informational icons and type labels use cursor coordinates independently of
-- focus. Only the plate or visible list row under the cursor needs checking.
function ADS_WorkshopDialog:updateWorkshopEquipmentTooltip(dt)
    local popup = self.workshopEquipmentTooltipBox
    local text = self.workshopEquipmentTooltipText
    if not self.isDialogOpen or popup == nil or text == nil
        or not g_inputBinding:getShowMouseCursor()
        or g_gui.currentListener == nil or g_gui.currentListener.target ~= self
        or g_lastMousePosX == nil or g_lastMousePosY == nil then
        self:hideWorkshopEquipmentTooltip()
        return
    end
    local hoveredIcon, textKey, badges = getHoveredWorkshopTooltip(self)
    if hoveredIcon == nil then
        self:hideWorkshopEquipmentTooltip()
        return
    end
    if self.hoveredEquipmentIcon ~= hoveredIcon or self.hoveredEquipmentTextKey ~= textKey then
        self:hideWorkshopEquipmentTooltip()
        self.hoveredEquipmentIcon = hoveredIcon
        self.hoveredEquipmentTextKey = textKey
        return
    end
    self.equipmentTooltipElapsed = self.equipmentTooltipElapsed + dt
    if self.equipmentTooltipElapsed < ADS_Config.MAINTENANCE.WORKSHOP.EQUIPMENT_TOOLTIP_DELAY
        or popup:getIsVisible() then
        return
    end
    local lines = badges or {{text = getLocalizedText(textKey)}}
    local elements = {text, self.workshopEquipmentTooltipText2, self.workshopEquipmentTooltipText3}
    local padding = GuiUtils.getNormalizedScreenValues("8px 4px")
    local lineHeight = text.absSize[2]
    local width = 0
    for index, element in ipairs(elements) do
        local line = lines[index]
        element:setVisible(line ~= nil)
        if line ~= nil then
            element:setText((badges ~= nil and "- " or "") .. line.text)
            local color = badges ~= nil and getWorkshopBadgeColor(line.tone) or {1, 1, 1, 1}
            element:setTextColor(color[1], color[2], color[3], color[4])
            width = math.max(width, element:getTextWidth())
        end
    end
    popup:setSize(width + 2 * padding[1], #lines * lineHeight + 2 * padding[2])
    for index, element in ipairs(elements) do
        if lines[index] ~= nil then
            element:setPosition(padding[1], padding[2] + (#lines - index) * lineHeight)
        end
    end
    local gap = GuiUtils.getNormalizedScreenValues("0px 6px")[2]
    popup:setAbsolutePosition(math.max(0, math.min(hoveredIcon.absPosition[1],
        1 - popup.absSize[1])), math.min(hoveredIcon.absPosition[2]
        + hoveredIcon.absSize[2] + gap, 1 - popup.absSize[2]))
    popup:setVisible(true)
end

-- The paint booth: the place does body works (additional works) and, in an
-- own workshop with upgrades, has bought the booth.
local function hasEquipmentSymbol(ctx, vehicle, symbol)
    if symbol.tool ~= nil then
        return ADS_Workshop.hasToolAt(ctx, vehicle, symbol.tool)
    end
    if not ADS_Workshop.hasFeature(ctx, ADS_Maintenance.ADDITIONAL_WORKS_FEATURE) then
        return false
    end
    return ADS_OwnWorkshop == nil or ADS_OwnWorkshop.contextHasEquipment == nil
        or ADS_OwnWorkshop.contextHasEquipment(ctx, symbol.equipment)
end

-- Tints the equipment glyphs of the type plate by what the active place has
-- at this vehicle. Runs with the type plate (header timer); the glyph colors
-- are only touched when the set of present equipment changes.
function ADS_WorkshopDialog:updateWorkshopEquipment()
    if self.workshopEquipmentRow == nil
        or (self.vehicle == nil and not self.managementOnly) then
        return
    end
    local ctx = getWorkshopContext(self)
    local states = {}
    for index, symbol in ipairs(EQUIPMENT_SYMBOLS) do
        states[index] = hasEquipmentSymbol(ctx, self.vehicle, symbol) and "1" or "0"
    end
    local signature = table.concat(states)
    if signature == self.appliedEquipmentSignature then
        return
    end
    for index = 1, #EQUIPMENT_SYMBOLS do
        local icon = self["workshopEquipmentIcon" .. index]
        if icon ~= nil then
            local color = states[index] == "1" and ADS_Utils.COLOR_WORKSHOP_POSITIVE
                or ADS_Utils.COLOR_ORANGE
            icon:setImageColor(nil, color[1], color[2], color[3], color[4])
        end
    end
    self.appliedEquipmentSignature = signature
end

function ADS_WorkshopDialog:onOpen()
    ADS_ConsumableTooltip.hide(self)
    ADS_VehicleSummaryTooltip.hide(self, true)
    self:hideWorkshopEquipmentTooltip()
    ADS_WorkshopDialog:superClass().onOpen(self)

    self.isDialogOpen = true
    self.activePage = "overview"
    self.orderSelection = {}
    self.orderQualityById = {}
    self.orderListItems = {}
    self.defaultConsumableQuality = "ORIGINAL"
    self.defaultComponentQuality = AdvancedDamageSystem.PART_TYPES.OEM
    self.expandedServiceRows = {}
    self.planCart = {}
    self.inspectionComplete = false
    self.inspectionInProgress = false
    self.inspectionElapsed = 0
    self.headerTimeElapsed = 0
    self.workOrderRequestPending = false
    self.lastWorkshopOpen = nil
    self.manageRefreshElapsed = 0
    if self.managementOnly then
        self.activePage = "manage"
        self:updateScreen()
        self:setActivePage("manage")
        self:updateHeaderTime()
        return
    end
    self.partsScanElapsed = 0
    self.partsInventory = usesNearbyParts(self) and ADS_PlayerWorkshop.scanParts(self.vehicle, getWorkshopContext(self)) or nil
    self.orderPartsById = {}
    self:buildServiceData()
    local workOrder = getRunningWorkOrder(self.vehicle)
    if workOrder ~= nil then
        self.activePage = "overview"
    end
    self.lastObservedWorkOrderStatus = workOrder ~= nil and workOrder.status or nil
    self.lastObservedCompletedCount = workOrder ~= nil
        and #(workOrder.completedProcedures or {}) or 0
    self.lastObservedPendingCount = workOrder ~= nil
        and #(workOrder.procedures or {}) or 0
    local spec = self.vehicle ~= nil and ADS_Maintenance.getVehicleSpec(self.vehicle) or nil
    self.lastObservedStatus = self.vehicle ~= nil
        and self.vehicle:getCurrentStatus() or nil
    self.lastObservedLogCount = spec ~= nil
        and #(spec.maintenanceLog or {}) or 0
    self:setupServiceLists()
    self:setupQualityControls()
    self:setupExecutorControls()
    self:setActivePage(self.activePage)
    self:updateInspectionState()
    self:syncOrderControls()
    self:refreshOrderSummary()
    self:updateHeaderTime()
end

function ADS_WorkshopDialog:loadWorkshopIcons()
    if self.managementImageBg ~= nil then
        self.managementImageBg:setImageFilename(modDirectory .. "images/pictures/backgrounds/workshopVehicleBackground.dds")
    end
    if self.vehicleImageBg ~= nil and self.vehicleImageBg.setImageFilename ~= nil then
        self.vehicleImageBg:setImageFilename(modDirectory .. "images/pictures/backgrounds/workshopVehicleBackground.dds")
    end

    ADS_VehicleSummaryTooltip.loadIcons(self)
    local icons = {
        {self.overviewTitleIcon, "badge_recommendations.dds"},
        {self.maintenanceTitleIcon, "badge_maintenance.dds"},
        {self.repairTitleIcon, "badge_repair.dds"},
        {self.orderTitleIcon, "badge_work_order.dds"},
        {self.orderTotalIcon, "workshop_total_cost.dds"},
        {self.orderTimeIcon, "workshop_work_time.dds"},
        {self.orderFinishTimeIcon, "workshop_finish_time.dds"},
        {self.clearOrderIcon, "workshop_cart.dds"},
        {self.orderEmptyIcon, "workshop_cart_empty.dds"},
        {self.footerInspectionIcon, "workshop_diagnostics.dds"},
        {self.footerPartsIcon, "workshop_part_replacement.dds"},
        {self.overviewDataWarningIcon, "workshop_status_attention.dds"},
        {self.maintenanceDataWarningIcon, "workshop_status_attention.dds"},
        {self.repairDataWarningIcon, "workshop_status_attention.dds"},
        {self.overviewStatusBlockIcon, "workshop_status_normal.dds"},
        {self.overviewNavIcon, "workshop_overview.dds"},
        {self.maintenanceNavIcon, "workshop_maintenance.dds"},
        {self.repairNavIcon, "workshop_repair.dds"},
        {self.startWorkIcon, "workshop_start_work.dds"},
        {self.headerClockIcon, "workshop_work_time.dds"},
        {self.headerStatusIcon, "workshop_status_normal.dds"},
        {self.workshopTypeIcon, "workshop_type_dealer.dds"},
        {self.workshopTypeEditIcon, "workshop_edit_value.dds"},
        {self.additionalWorksNavIcon, "workshop_additional_works.dds"},
        {self.additionalWorksTitleIcon, "badge_additional_works.dds"},
        {self.manageNavIcon, "workshop_manage.dds"},
        {self.manageTitleIcon, "badge_manage.dds"},
        {self.planTitleIcon, "own_plan.dds"},
        {self.clearPlanIcon, "workshop_cart.dds"},
        {self.planEmptyIcon, "own_plan_empty.dds"},
        {self.startPlanIcon, "workshop_start_work.dds"},
        {self.planTotalIcon, "workshop_total_cost.dds"},
        {self.planSalaryIcon, "own_info_salary.dds"},
        {self.planReadyIcon, "workshop_finish_time.dds"}
    }

    local servicePackages = getServicePackageDefinitions()
    for index = 1, MAX_SERVICE_PACKAGES do
        local definition = servicePackages[index]
        if definition ~= nil and definition.icon ~= nil then
            table.insert(icons, {self["servicePackageIcon" .. index], definition.icon})
        end
    end

    for index, symbol in ipairs(EQUIPMENT_SYMBOLS) do
        table.insert(icons, {self["workshopEquipmentIcon" .. index], symbol.icon})
    end

    for _, entry in ipairs(icons) do
        if entry[1] ~= nil and entry[1].setImageFilename ~= nil then
            entry[1]:setImageFilename(WORKSHOP_ICON_DIRECTORY .. entry[2])
        end
    end

end

function ADS_WorkshopDialog:loadPrototypeIcons()
end

function ADS_WorkshopDialog:onClose()
    ADS_ConsumableTooltip.hide(self)
    ADS_VehicleSummaryTooltip.hide(self, true)
    self:hideWorkshopEquipmentTooltip()
    self.orderRefreshPending = nil
    self.pendingServiceListReloads = nil
    self.partsInventory = nil
    self.orderPartsById = nil
    self.isDialogOpen = false
    self.lastObservedStatus = nil
    self.vehicle = nil
    self.managementOnly = false
    self.managementFarmId = nil
    self.workshopContext = nil
    self.inspectionInProgress = false
    self.inspectionElapsed = 0

    if g_messageCenter ~= nil then
        g_messageCenter:unsubscribeAll(self)
    end

    ADS_WorkshopDialog:superClass().onClose(self)
end

-- The additional works tab is shown in every workshop, also where the works
-- are not done: the cards explain why (dealer and own workshop staff only).
local function isAdditionalWorksAvailable(self)
    return (self.vehicle == nil or self.vehicle.spec_AdvancedDamageSystemImplement == nil)
        and (self.additionalWorkSections == nil or #self.additionalWorkSections > 0)
end

function ADS_WorkshopDialog:isManageAvailable()
    if not self.managementOnly and getWorkshopContext(self).guestService then
        return false
    end
    -- With the player selected as executor the staff stays manageable,
    -- otherwise nobody could be hired in a workshop without staff. The farm
    -- workshop is managed from its building only, never at an own mobile
    -- workshop.
    if ADS_OwnWorkshop == nil then
        return false
    end
    if self.executorSwitch == true then
        return self.staffWorkshopType == AdvancedDamageSystem.WORKSHOP.OWN
    end
    return ADS_Workshop.hasFeature(getWorkshopContext(self), ADS_OwnWorkshop.BUILDING_FEATURE)
end

function ADS_WorkshopDialog:updateNavigationAvailability()
    for _, button in ipairs({self.overviewNavButton, self.maintenanceNavButton, self.repairNavButton}) do
        button:setVisible(not self.managementOnly)
    end
    -- The own workshop management page exists with the upgrades feature.
    if self.manageNavButton ~= nil then
        local hasManage = self:isManageAvailable()
        self.manageNavButton:setVisible(hasManage)
        if not hasManage and self.activePage == "manage" then
            self:setActivePage("overview")
        end
    end
    if self.additionalWorksNavButton ~= nil then
        local available = not self.managementOnly and isAdditionalWorksAvailable(self)
        self.additionalWorksNavButton:setVisible(available)
        if not available and self.activePage == "additionalWorks" then
            self:setActivePage("overview")
        end
    end
    self:layoutNavigation()
end

-- The navigation buttons stack from the top without gaps: a hidden tab
-- (tuning and body works, management) moves the ones below it up.
local NAV_TOP_PX = 502
local NAV_STEP_PX = 83
local NAV_LEFT_PX = 10

function ADS_WorkshopDialog:layoutNavigation()
    if GuiUtils == nil or GuiUtils.getNormalizedScreenValues == nil then
        return
    end
    local y = NAV_TOP_PX
    for _, button in ipairs({self.overviewNavButton, self.maintenanceNavButton, self.repairNavButton,
        self.additionalWorksNavButton, self.manageNavButton}) do
        -- The own flag: getIsVisible also reads the parents (closed dialog).
        if button ~= nil and button.visible ~= false then
            button:setPosition(unpack(GuiUtils.getNormalizedScreenValues(
                string.format("%dpx %dpx", NAV_LEFT_PX, y), button.position)))
            y = y - NAV_STEP_PX
        end
    end
end

function ADS_WorkshopDialog:setActivePage(pageName)
    if self.managementOnly then
        pageName = "manage"
    end
    if pageName == "additionalWorks" and not isAdditionalWorksAvailable(self) then
        pageName = "overview"
    end
    if pageName == "manage" and not self:isManageAvailable() then
        pageName = "overview"
    end
    self.activePage = pageName
    if self.managePage ~= nil then
        self.managePage:setVisible(pageName == "manage")
        self.manageNavSelection:setVisible(pageName == "manage")
    end
    -- The upgrade plan replaces the work order while the management page is
    -- open; the work order selection stays as it is.
    if self.planContainer ~= nil and self.orderContainer ~= nil then
        self.planContainer:setVisible(pageName == "manage" and ADS_OwnWorkshop.isManagementEnabled())
        self.orderContainer:setVisible(pageName ~= "manage")
    end
    if pageName == "manage" then
        self:refreshManagePage(true)
    end

    self.overviewPage:setVisible(pageName == "overview")
    self.maintenancePage:setVisible(pageName == "maintenance")
    self.repairPage:setVisible(pageName == "repair")
    self.additionalWorksPage:setVisible(pageName == "additionalWorks")

    self.overviewNavSelection:setVisible(pageName == "overview")
    self.maintenanceNavSelection:setVisible(pageName == "maintenance")
    self.repairNavSelection:setVisible(pageName == "repair")
    self.additionalWorksNavSelection:setVisible(pageName == "additionalWorks")

    local activeTextColor = {0.02, 0.02, 0.02, 1}
    local inactiveTextColor = {0.86, 0.86, 0.86, 1}
    local activeIconColor = {0.02, 0.02, 0.02, 1}
    local inactiveIconColor = {0.86, 0.86, 0.86, 1}
    local navigationButtons = {
        {self.overviewNavButton, self.overviewNavText, self.overviewNavIcon, "overview"},
        {self.maintenanceNavButton, self.maintenanceNavText, self.maintenanceNavIcon, "maintenance"},
        {self.repairNavButton, self.repairNavText, self.repairNavIcon, "repair"},
        {self.additionalWorksNavButton, self.additionalWorksNavText, self.additionalWorksNavIcon, "additionalWorks"},
        {self.manageNavButton, self.manageNavText, self.manageNavIcon, "manage"}
    }

    for _, entry in ipairs(navigationButtons) do
        local isActive = entry[4] == pageName
        local color = isActive and activeTextColor or inactiveTextColor
        local iconColor = isActive and activeIconColor or inactiveIconColor
        if entry[2] ~= nil and entry[2].setTextColor ~= nil then
            entry[2]:setTextColor(color[1], color[2], color[3], color[4])
        end
        if entry[3] ~= nil and entry[3].setImageColor ~= nil then
            entry[3]:setImageColor(nil, iconColor[1], iconColor[2], iconColor[3], iconColor[4])
        end
        if entry[1].setSelected ~= nil then
            entry[1]:setSelected(isActive)
        end
    end
end

-- Overview status card states. The accent drives the badge, the title and a
-- darkened border shade, so every state keeps the same card layout.
local STATUS_BLOCK_PRESENTATIONS = {
    progress = {
        accent = {0.35, 0.62, 0.85, 1},
        icon = nil,
        spinner = true,
        titleKey = "ads_ws_status_progress_title",
        titleFallback = "Work in progress",
        descriptionKey = nil,
        descriptionFallback = nil
    },
    -- A running order that waits (a dealer queue, a mobile workshop trip)
    -- before its work continues.
    awaiting = {
        accent = {0.95, 0.78, 0.02, 1},
        icon = nil,
        spinner = true,
        titleKey = "ads_ws_status_awaiting_title",
        titleFallback = "Awaiting service",
        descriptionKey = nil,
        descriptionFallback = nil
    },
    critical = {
        accent = {1.0, 0.158, 0.137, 1},
        icon = "workshop_status_fault.dds",
        titleKey = "ads_ws_status_critical_title",
        titleFallback = "Critical status",
        descriptionKey = "ads_ws_status_critical_description",
        descriptionFallback = "Faults detected, urgent repair required"
    },
    warning = {
        accent = {1.0, 0.727, 0.028, 1},
        icon = "workshop_status_attention.dds",
        titleKey = "ads_ws_status_warning_title",
        titleFallback = "Attention required",
        descriptionKey = "ads_ws_status_warning_description",
        descriptionFallback = "There are current maintenance recommendations"
    },
    -- Nothing is known yet: no inspection, no initial record (a vehicle with
    -- an unknown history, such as a repair contract vehicle).
    unknown = {
        accent = {0.65, 0.65, 0.65, 1},
        icon = "workshop_status_unknown.dds",
        titleKey = "ads_ws_status_unknown_title",
        titleFallback = "No data",
        descriptionKey = "ads_ws_status_unknown_description",
        descriptionFallback = "Inspect the vehicle to learn its condition"
    },
    success = {
        accent = {0.482, 0.726, 0.098, 1},
        icon = "workshop_status_normal.dds",
        titleKey = "ads_ws_status_success_title",
        titleFallback = "Machine operational",
        descriptionKey = "ads_ws_status_success_description",
        descriptionFallback = "No maintenance recommendations"
    }
}

function ADS_WorkshopDialog:updateInspectionState()
    local inspectionReport = getInspectionReport(self.vehicle)
    local hasData = inspectionReport.hasData == true
    local inProgress = self.inspectionInProgress == true
    local workInProgress = getRunningWorkOrder(self.vehicle) ~= nil
    local workshopOpen = getIsWorkshopOpen(self)
    local showProgress = inProgress or workInProgress
    -- Without data the overview still lists the characteristics, all unknown.
    local showOverview = #(self.overviewSections or {}) > 0

    local inspectionStale = inspectionReport.inspectionStale == true
    local hasRecommendations = self.hasOverviewRecommendations == true

    -- While work is running the list values are masked, so the rows are
    -- re-rendered whenever that state changes.
    if self.workInProgress ~= showProgress then
        self.workInProgress = showProgress
        self:setupServiceLists()
    end
    self:updateServiceProgressText()

    local staleHoursText = nil
    if not showProgress and inspectionStale then
        local latest = inspectionReport.latestInspection
        local latestPerf = inspectionReport.latestPerformanceInspection
        local elapsedHours = nil
        if latest ~= nil then
            elapsedHours = math.max(tonumber(latest.elapsedHours) or 0, 0)
        end
        if latestPerf ~= nil then
            local perfHours = math.max(tonumber(latestPerf.elapsedHours) or 0, 0)
            elapsedHours = elapsedHours ~= nil and math.min(elapsedHours, perfHours) or perfHours
        end
        if elapsedHours ~= nil then
            staleHoursText = formatElapsedHours(elapsedHours)
        end
    end

    -- The stale-data banner is shown across overview, maintenance and repair,
    -- while the overview status block keeps showing the last known state.
    local warningText = staleHoursText ~= nil
        and string.format(
            getLocalizedText(
                "ads_ws_data_warning",
                "Attention! The data was last confirmed %s ago. Repeat the inspection to refresh it."
            ),
            staleHoursText
        )
        or nil

    local statusPresentation = nil
    local criticalCount = tonumber(self.criticalRecommendationCount) or 0
    local recommendedCount = tonumber(self.recommendedRecommendationCount) or 0
    local waitingWorkOrder = getRunningWorkOrder(self.vehicle)
    if showProgress and waitingWorkOrder ~= nil and waitingWorkOrder.hold ~= nil then
        statusPresentation = STATUS_BLOCK_PRESENTATIONS.awaiting
    elseif showProgress then
        statusPresentation = STATUS_BLOCK_PRESENTATIONS.progress
    elseif not hasData then
        statusPresentation = STATUS_BLOCK_PRESENTATIONS.unknown
    elseif criticalCount > 0 then
        statusPresentation = STATUS_BLOCK_PRESENTATIONS.critical
    elseif recommendedCount > 0 then
        statusPresentation = STATUS_BLOCK_PRESENTATIONS.warning
    elseif not hasRecommendations then
        statusPresentation = STATUS_BLOCK_PRESENTATIONS.success
    end

    for _, entry in ipairs({
        {
            self.overviewDataWarning,
            self.overviewDataWarningText,
            self.overviewDataWarningIcon
        },
        {
            self.maintenanceDataWarning,
            self.maintenanceDataWarningText,
            self.maintenanceDataWarningIcon
        },
        {
            self.repairDataWarning,
            self.repairDataWarningText,
            self.repairDataWarningIcon
        }
    }) do
        if entry[1] ~= nil then
            entry[1]:setVisible(warningText ~= nil)
        end
        if entry[2] ~= nil then
            entry[2]:setText(warningText or "")
        end
        if warningText ~= nil then
            alignIconToCenteredText(
                entry[3], entry[2], 770, 18, 6, 6, warningText, 11
            )
        end
    end
    if self.overviewStatusBlock ~= nil then
        self.overviewStatusBlock:setVisible(statusPresentation ~= nil)
    end
    if statusPresentation ~= nil then
        local accent = statusPresentation.accent
        -- The plate is a muted shade of the accent, while its border keeps the
        -- accent closer to full strength.
        local fillRed = accent[1] * 0.13
        local fillGreen = accent[2] * 0.13
        local fillBlue = accent[3] * 0.13
        local fillNeutral = (fillRed + fillGreen + fillBlue) / 3
        setElementColor(self.overviewStatusBlockSurface, {
            fillNeutral + (fillRed - fillNeutral) * 0.175,
            fillNeutral + (fillGreen - fillNeutral) * 0.175,
            fillNeutral + (fillBlue - fillNeutral) * 0.175,
            1
        })
        setElementColor(self.overviewStatusBlockBorder, {
            accent[1] * 0.45,
            accent[2] * 0.45,
            accent[3] * 0.45,
            1
        })
        local progressMasked = statusPresentation.spinner == true
        if self.overviewStatusBlockIcon ~= nil then
            self.overviewStatusBlockIcon:setVisible(not progressMasked)
            if not progressMasked then
                self.overviewStatusBlockIcon:setImageFilename(
                    WORKSHOP_ICON_DIRECTORY .. statusPresentation.icon
                )
                self.overviewStatusBlockIcon:setImageColor(
                    nil, accent[1], accent[2], accent[3], 1
                )
            end
        end
        if self.overviewStatusBlockSpinner ~= nil then
            self.overviewStatusBlockSpinner:setVisible(progressMasked)
            if progressMasked then
                setElementColor(self.overviewStatusBlockSpinner, accent)
            end
        end
        if self.overviewStatusBlockPercent ~= nil then
            self.overviewStatusBlockPercent:setVisible(progressMasked)
            if progressMasked then
                self.overviewStatusBlockPercent:setTextColor(
                    accent[1], accent[2], accent[3], 1
                )
            end
        end
        local overlineText = getLocalizedText("ads_ws_status_overline", "Data status")
        local titleText = getLocalizedText(
            statusPresentation.titleKey,
            statusPresentation.titleFallback
        )
        local descriptionText
        if progressMasked then
            descriptionText = self.workProgressOperationValue
            if descriptionText == nil or descriptionText == "" then
                descriptionText = getLocalizedText("ads_ws_inspecting", "Inspecting...")
            end
        else
            descriptionText = getLocalizedText(
                statusPresentation.descriptionKey,
                statusPresentation.descriptionFallback
            )
        end
        if self.overviewStatusBlockOverline ~= nil then
            self.overviewStatusBlockOverline:setText(overlineText)
        end
        if self.overviewStatusBlockTitle ~= nil then
            self.overviewStatusBlockTitle:setText(titleText)
            self.overviewStatusBlockTitle:setTextColor(
                accent[1], accent[2], accent[3], 1
            )
        end
        if self.overviewStatusBlockDescription ~= nil then
            self.overviewStatusBlockDescription:setText(descriptionText)
        end

        -- The icon and the text column form one group that is centered in the
        -- plate. A safety pad keeps the longest line intact.
        local textWidth = math.max(
            measureTextWidthPx(self.overviewStatusBlockOverline, overlineText, 10) or 0,
            measureTextWidthPx(self.overviewStatusBlockTitle, titleText, 18) or 0,
            measureTextWidthPx(self.overviewStatusBlockDescription, descriptionText, 11) or 0,
            120
        ) + 16
        local iconSize = 64
        local gap = 10
        local groupWidth = math.min(iconSize + gap + textWidth, 770 - 36)
        local groupX = math.max((770 - groupWidth) * 0.5, 18)
        local textX = groupX + iconSize + gap
        local textColumnWidth = math.max(groupWidth - iconSize - gap, 120)
        -- Keep the centered group, but let the text use the remaining card
        -- width. getTextWidth can underestimate the rendered line.
        local availableTextWidth = 770 - textX - 18
        setElementBoundsPx(
            self.overviewStatusBlockIcon, groupX, 18, iconSize, iconSize
        )
        if progressMasked then
            setElementBoundsPx(
                self.overviewStatusBlockSpinner, groupX + 4, 22, 56, 56
            )
            setElementBoundsPx(
                self.overviewStatusBlockPercent, groupX, 18, 64, 64
            )
        end
        if self.overviewStatusBlockOverline ~= nil then
            setElementBoundsPx(
                self.overviewStatusBlockOverline, textX, 66, textColumnWidth, 12
            )
        end
        if self.overviewStatusBlockTitle ~= nil then
            setElementBoundsPx(
                self.overviewStatusBlockTitle, textX, 38, textColumnWidth, 22
            )
        end
        if self.overviewStatusBlockDescription ~= nil then
            setElementBoundsPx(
                self.overviewStatusBlockDescription, textX, 11, availableTextWidth, 25
            )
        end
    end

    -- Hidden banners must not reserve their space.
    local sideListHeight = warningText ~= nil and 460 or 498
    setElementBoundsPx(self.overviewStatusBlock, 20, warningText ~= nil and 379 or 411, 770, 101)
    local overviewListHeight = statusPresentation ~= nil
        and (warningText ~= nil and 351 or 383)
        or sideListHeight
    setElementBoundsPx(self.overviewList, 20, 20, 770, overviewListHeight)
    setElementBoundsPx(self.repairList, 20, 20, 770, sideListHeight)
    -- Without service packages the maintenance list takes their space.
    local showPackages = ADS_Maintenance ~= nil
        and ADS_Maintenance.supportsServicePackages ~= nil
        and ADS_Maintenance.supportsServicePackages(self.vehicle)
        and ADS_Workshop.offersServicePackages(getWorkshopContext(self))
    setElementBoundsPx(self.maintenanceList, 20, 20, 770,
        showPackages and (warningText ~= nil and 310 or 351) or sideListHeight)
    setElementBoundsPx(self.servicePackagesContainer, 20,
        warningText ~= nil and 338 or 379, 770, 142)
    if self.servicePackagesContainer ~= nil then
        self.servicePackagesContainer:setVisible(showPackages)
    end

    if self.overviewList ~= nil then
        self.overviewList:setVisible(showOverview)
        reloadServiceList(self.overviewList)
    end
    if self.overviewEmptyText ~= nil then
        self.overviewEmptyText:setText(hasData
            and getLocalizedText(
                "ads_ws_overview_no_issues_at_last_inspection",
                "No problems were found during the last inspection.")
            or getLocalizedText(
                "ads_ws_overview_no_data",
                "There is no inspection data for this vehicle yet."))
        self.overviewEmptyText:setVisible(not showOverview)
    end
    if self.inspectionButton ~= nil then
        local partsContext = getWorkshopContext(self)
        local selfService = ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isSelfService(partsContext)
        self.inspectionButton:setVisible(not selfService)
        -- Own workshop staff mode shares the footer row with the parts menu
        -- once workshop upgrades are unlocked; self-service hides both.
        local showParts = not selfService and self.partsButton ~= nil and ADS_PlayerWorkshop ~= nil
            and ADS_OwnWorkshop ~= nil
            and ADS_Workshop.hasFeature(partsContext, ADS_OwnWorkshop.UPGRADES_FEATURE)
        if not selfService then
            local buttonText = getLocalizedText(
                "ads_ws_inspection_button",
                "Inspection"
            )
            local inspectionWidth = showParts and FOOTER_HALF_BUTTON_WIDTH_PX or FOOTER_BUTTON_WIDTH_PX
            setElementBoundsPx(self.inspectionButton, 10, 56, inspectionWidth, 36)
            self.inspectionButton:setText(utf8ToUpper(buttonText))
            self.inspectionButton:setDisabled(not workshopOpen or inProgress or workInProgress
                or not ADS_Workshop.isSubmittable(getActiveWorkshopType(self)))
            alignIconToCenteredText(
                self.footerInspectionIcon,
                self.inspectionButton,
                inspectionWidth, 18, 6, 9, utf8ToUpper(buttonText), 13,
                INSPECTION_BUTTON_TEXT_SHIFT_PX
            )
        end
        if self.partsButton ~= nil then
            self.partsButton:setVisible(showParts)
            if showParts then
                local partsText = utf8ToUpper(getLocalizedText("ads_parts_button", "Parts"))
                self.partsButton:setText(partsText)
                alignIconToCenteredText(
                    self.footerPartsIcon,
                    self.partsButton,
                    FOOTER_HALF_BUTTON_WIDTH_PX, 18, 6, 9, partsText, 13,
                    INSPECTION_BUTTON_TEXT_SHIFT_PX
                )
            end
        end
    end
end

--- Parts menu of the vehicle (self-service window).
function ADS_WorkshopDialog:onClickParts()
    if self.vehicle ~= nil and ADS_PartsDialog ~= nil then
        -- Stock may have moved since the last poll: buy only the fresh
        -- shortage. A storekeeper buys the parts himself: nothing to prefill.
        local missing = nil
        local partVehicle = self.vehicle
        if usesNearbyParts(self) then
            local inventory = ADS_PlayerWorkshop.scanParts(self.vehicle, getWorkshopContext(self))
            local procedures = getSelectedProcedureDescriptors(self)
            missing = ADS_PlayerWorkshop.getMissingParts(self.vehicle, procedures, inventory)
            if #missing == 0 then
                local loader = ADS_Maintenance.getWorkshopHeader(self.vehicle)
                    or ADS_Maintenance.getWorkshopFrontLoader(self.vehicle)
                if loader ~= nil then
                    local loaderParts = ADS_PlayerWorkshop.getMissingParts(self.vehicle, procedures, inventory, loader)
                    if #loaderParts > 0 then
                        partVehicle, missing = loader, loaderParts
                    end
                end
            end
        end
        ADS_PartsDialog.show(partVehicle, missing)
    end
end

function ADS_WorkshopDialog:onClickInspection()
    -- The player inspects with the impact wrench at the vehicle (its wheel and
    -- zones, ADS_ServicePointHud); the window only explains how, so there is
    -- no second way to run a self-service inspection.
    if ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isSelfService(getWorkshopContext(self)) then
        InfoDialog.show(getLocalizedText("ads_ws_self_inspection_help",
            "A do-it-yourself inspection is done at the vehicle with the impact wrench, not in this window."))
        return
    end
    if not getIsWorkshopOpen(self) or self.inspectionInProgress
        or getRunningWorkOrder(self.vehicle) ~= nil then
        return
    end

    ADS_InspectionSetupDialog.show(self.vehicle, self.workshopType)
end

-- Kept as the existing inspection entry point for the later gameplay hookup.
function ADS_WorkshopDialog:startInspectionProgress()
    self.inspectionComplete = false
    self.inspectionInProgress = true
    self.inspectionElapsed = 0
    self:setActivePage("overview")
    if self.overviewStatusBlockPercent ~= nil then
        self.overviewStatusBlockPercent:setText("0%")
    end
    self:updateInspectionState()
    self:syncOrderControls()
end

function ADS_WorkshopDialog:updateConsumableTooltip(dt)
    -- Suppress the enclosing card even while its tool icon's hover delay runs.
    if self.hoveredEquipmentIcon ~= nil then
        ADS_ConsumableTooltip.hide(self)
        return
    end
    self.consumableTooltipLists = self.consumableTooltipLists or {}
    local list
    if self.managementOnly ~= true then
        if self.activePage == "maintenance" then list = self.maintenanceList end
        if self.activePage == "overview" then list = self.overviewList end
        if self.activePage == "repair" then list = self.repairList end
        if self.activePage == "additionalWorks" then list = self.additionalWorksList end
    end
    self.consumableTooltipLists[1] = list
    ADS_ConsumableTooltip.update(self, dt, self.consumableTooltipLists,
        CONSUMABLE_TOOLTIP_TARGETS, getConsumableTooltipStatus, getProcedureTooltip, self.workshopTypeTooltipCell)
end

function ADS_WorkshopDialog:update(dt)
    ADS_WorkshopDialog:superClass().update(self, dt)
    ADS_VehicleSummaryTooltip.update(self, dt)
    self:updateWorkshopEquipmentTooltip(dt)
    self:updateConsumableTooltip(dt)
    local manageInterval = ADS_Config.MAINTENANCE.OWN_WORKSHOP.MANAGEMENT_UPDATE_DELAY
    if self.managementOnly then
        self.manageRefreshElapsed = (self.manageRefreshElapsed or 0) + dt
        if self.manageRefreshElapsed >= manageInterval then
            self.manageRefreshElapsed = self.manageRefreshElapsed % manageInterval
            if not ADS_OwnWorkshop.canManageSite(self.workshopSite, self.workshopSitePoint,
                self.managementFarmId) or g_currentMission:getFarmId() ~= self.managementFarmId then
                self:onClickBack()
                return
            end
            refreshWorkshopContext(self)
            self:updateManagementHeader()
            self:updateHeaderTime()
            self:refreshManagePage(false)
            self:updateBalance()
        end
        return
    end

    -- A list cell must finish handling its click before reloading the lists
    -- can recycle that cell and invalidate the SmoothList selection.
    if self.orderRefreshPending then
        self.orderRefreshPending = nil
        if self.isDialogOpen then
            self:syncOrderControls()
            self:refreshOrderSummary()
            self:setupServiceLists()
            self:updateHeaderTime()
        end
    end

    if self.pendingServiceListReloads ~= nil then
        local pending = self.pendingServiceListReloads
        self.pendingServiceListReloads = nil
        if self.isDialogOpen then
            for list in pairs(pending) do
                reloadServiceList(list)
            end
        end
    end

    -- The management page follows the plan timers and the synchronized
    -- upgrade state; it only reloads its lists when a shown value changed.
    if self.activePage == "manage" then
        self.manageRefreshElapsed = (self.manageRefreshElapsed or 0) + dt
        if self.manageRefreshElapsed >= manageInterval then
            self.manageRefreshElapsed = self.manageRefreshElapsed % manageInterval
            self:refreshManagePage(false)
        end
    end

    if self.isDialogOpen and usesNearbyParts(self) then
        self.partsScanElapsed = (self.partsScanElapsed or 0) + dt
        local interval = ADS_PlayerWorkshop.getPartsScanInterval()
        if self.partsScanElapsed >= interval then
            self.partsScanElapsed = self.partsScanElapsed % interval
            local inventory = ADS_PlayerWorkshop.scanParts(self.vehicle, getWorkshopContext(self))
            local changed = self.partsInventory == nil or inventory.signature ~= self.partsInventory.signature
            self.partsInventory = inventory
            if changed then
                self:buildServiceData()
                self:syncOrderControls()
                self:setupServiceLists()
                self:refreshOrderSummary()
            end
        end
    end

    self.headerTimeElapsed = (self.headerTimeElapsed or 0) + dt
    if self.headerTimeElapsed >= 250 then
        self.headerTimeElapsed = 0
        self:updateHeaderTime()
        if self.vehicle ~= nil then
            local inspectionReport = getInspectionReport(self.vehicle)
            local inspectionStale = inspectionReport.inspectionStale == true
            local knowledgeRevision = ADS_Maintenance.getVehicleSpec(self.vehicle) ~= nil
                and ADS_Maintenance.getVehicleSpec(self.vehicle).inspectionKnowledgeRevision or nil
            if inspectionStale ~= self.lastInspectionStale or knowledgeRevision ~= self.lastKnowledgeRevision
                or inspectionReport.fieldFreshness ~= self.lastFieldFreshness then
                self.inspectionComplete = false
                self:updateScreen()
                self:buildServiceData()
                self:setupServiceLists()
                self:updateInspectionState()
            end
        end
    end

    -- The quote can change while the window is open (night rates, own
    -- workshop upgrades, time based quote adjusters). The dialog relies on
    -- the revision-backed context cache: it polls the cached context
    -- signature and the quote epoch once per second and rebuilds the screen
    -- when either moved.
    self.contextSignatureElapsed = (self.contextSignatureElapsed or 0) + dt
    if self.contextSignatureElapsed >= 1000 and self.vehicle ~= nil then
        self.contextSignatureElapsed = 0
        self:refreshWorkshopSiteType()
        local freshContext = ADS_Workshop.getContext(
            getActiveWorkshopType(self),
            self.vehicle
        )
        local freshSignature = ADS_Workshop.getContextSignature(freshContext)
        local freshEpoch = ADS_Workshop.getQuoteEpoch()
        local _, loaderId
        if self.vehicle.spec_AdvancedDamageSystem ~= nil and ADS_Maintenance.getLubricationTarget ~= nil then
            _, loaderId = ADS_Maintenance.getLubricationTarget(self.vehicle, "implementJointLubrication")
        end
        local header, headerId = ADS_Maintenance.getWorkshopHeader(self.vehicle)
        local headerRevision = header ~= nil and header.spec_AdvancedDamageSystemImplement.inspectionKnowledgeRevision or nil
        if freshSignature ~= self.screenContextSignature
            or freshEpoch ~= self.screenQuoteEpoch or loaderId ~= self.lastLoaderLubricationId
            or headerId ~= self.lastHeaderId or headerRevision ~= self.lastHeaderKnowledgeRevision then
            self:updateScreen()
            self:buildServiceData()
            self:setupServiceLists()
            self:syncOrderControls()
            self:refreshOrderSummary()
        end
    end

    local workOrder = self.vehicle ~= nil and self.vehicle.getWorkOrder ~= nil
        and self.vehicle:getWorkOrder() or nil
    local runningWorkOrder = getRunningWorkOrder(self.vehicle)
    local workOrderStatus = workOrder ~= nil and workOrder.status or nil
    local completedCount = workOrder ~= nil and #(workOrder.completedProcedures or {}) or 0
    local spec = self.vehicle ~= nil and ADS_Maintenance.getVehicleSpec(self.vehicle) or nil
    local currentStatus = self.vehicle ~= nil
        and self.vehicle:getCurrentStatus() or nil
    local logCount = spec ~= nil and #(spec.maintenanceLog or {}) or 0
    -- Follow-up work is appended to a running order, so the pending count has
    -- to refresh the summary even when no procedure has completed yet.
    local pendingCount = workOrder ~= nil and #(workOrder.procedures or {}) or 0
    -- A hold that starts or ends switches the status card between awaiting
    -- and work in progress.
    local holdKey = workOrder ~= nil and workOrder.hold ~= nil
        and (tostring(workOrder.hold.labelKey) .. ":" .. tostring(workOrder.hold.untilHours)
            .. ":" .. (workOrder.hold.shortage or ""))
        or ""
    if holdKey ~= self.lastObservedHoldKey then
        self.lastObservedHoldKey = holdKey
        self:updateInspectionState()
    end
    if workOrderStatus ~= self.lastObservedWorkOrderStatus
        or completedCount ~= self.lastObservedCompletedCount
        or pendingCount ~= self.lastObservedPendingCount
        or currentStatus ~= self.lastObservedStatus
        or logCount ~= self.lastObservedLogCount then
        self.lastObservedWorkOrderStatus = workOrderStatus
        self.lastObservedCompletedCount = completedCount
        self.lastObservedPendingCount = pendingCount
        self.lastObservedStatus = currentStatus
        self.lastObservedLogCount = logCount
        self.workOrderRequestPending = false
        if runningWorkOrder == nil then
            self.orderSelection = {}
            self.orderQualityById = {}
        end
        self:updateScreen()
        self:buildServiceData()
        self:setupServiceLists()
        self:syncOrderControls()
        self:refreshOrderSummary()
        self:updateInspectionState()
    end
    if runningWorkOrder ~= nil then
        self:updateServiceProgressText()
    end

end

function ADS_WorkshopDialog:onClickNavigation(button)
    if not self.inspectionInProgress and button ~= nil and button.name ~= nil then
        self:setActivePage(button.name)
    end
end

function ADS_WorkshopDialog:getActionButtons()
    return {}
end

function ADS_WorkshopDialog:updateServicePackageControls()
    local definitions = getServicePackageDefinitions()
    local selfService = ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isSelfService(getWorkshopContext(self))
    for index = 1, MAX_SERVICE_PACKAGES do
        local definition = definitions[index]
        local button = self["servicePackageButton" .. index]
        local intervalText = self["servicePackageInterval" .. index]
        local titleText = self["servicePackageTitle" .. index]
        local descriptionText = self["servicePackageDescription" .. index]
        local priceText = self["servicePackagePrice" .. index]
        local durationText = self["servicePackageDuration" .. index]
        local actionText = self["servicePackageAction" .. index]

        if button ~= nil then
            button:setVisible(definition ~= nil)
            if definition ~= nil then
                button.adsServicePackageId = definition.id
                local availableActionCount = 0
                local totalPrice = 0
                local totalHours = 0
                local materialTotal = 0
                for _, actionId in ipairs(definition.actionIds or {}) do
                    local item = ORDER_ITEM_BY_ID[actionId]
                    if item ~= nil and item.disabled ~= true then
                        availableActionCount = availableActionCount + 1
                        local quality = getInitialItemQuality(self, item)
                        totalPrice = totalPrice + getOrderItemPrice(self, item, quality)
                        materialTotal = materialTotal
                            + getOrderItemMaterialPrice(self, item, quality)
                        totalHours = totalHours + (tonumber(item.hours) or 0)
                    end
                end
                if ADS_Maintenance ~= nil then
                    totalPrice = totalPrice
                        + ADS_Maintenance.calculateShopSupplies(materialTotal,
                            getWorkshopContext(self))
                end
                button:setSelected(false)
                button:setDisabled(selfService
                    or availableActionCount == 0
                    or not getIsWorkshopOpen(self)
                    or getRunningWorkOrder(self.vehicle) ~= nil)

                if intervalText ~= nil then
                    intervalText:setText(formatServicePackageInterval(definition.intervalMultiplier))
                end
                if titleText ~= nil then
                    titleText:setText(getLocalizedText(definition.titleKey, definition.title))
                end
                if descriptionText ~= nil then
                    descriptionText:setText(getLocalizedText(
                        definition.descriptionKey,
                        definition.description
                    ))
                end
                if priceText ~= nil then
                    priceText:setText(g_i18n:formatMoney(totalPrice, 0, true, false))
                end
                if durationText ~= nil then
                    durationText:setText(formatOrderItemHours(self, {hours = totalHours}))
                end
                if actionText ~= nil then
                    actionText:setText(getLocalizedText("ads_ws_package_add_set", "Add set"))
                end
            end
        end
    end
end

-- The additional works page is a list: re-rendering it refreshes every card
-- with the current selection and workshop state.
function ADS_WorkshopDialog:updateAdditionalWorkControls()
    if self.additionalWorksList ~= nil then
        self.additionalWorksList:reloadData(true)
    end
end

function ADS_WorkshopDialog:onClickAdditionalWork(button)
    if ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isSelfService(getWorkshopContext(self)) then
        return
    end
    local workId = button ~= nil and button.adsAdditionalWorkId or nil
    local itemId = button ~= nil and button.adsOrderId or nil
        or (workId ~= nil and ("additional_" .. workId) or nil)
    local item = itemId ~= nil and ORDER_ITEM_BY_ID[itemId] or nil
    if item == nil or not getIsWorkshopOpen(self) or self.inspectionInProgress
        or getRunningWorkOrder(self.vehicle) ~= nil
        or item.disabled == true
        or (button.getIsDisabled ~= nil and button:getIsDisabled()) then
        return
    end
    refreshWorkshopContext(self)

    local selected = not self.orderSelection[itemId]
    if selected and (isAdditionalWorkSiblingSelected(self, workId) or isExclusiveActionSelected(self, itemId)) then
        return
    end
    if selected and ADS_Maintenance ~= nil and ADS_Maintenance.isAdditionalWorkActive ~= nil
        and ADS_Maintenance.isAdditionalWorkActive(self.vehicle, workId) == true then
        return
    end
    self.orderSelection[itemId] = selected

    self:syncOrderControls()
    self:refreshOrderSummary()
    self:setupServiceLists()
    self:updateHeaderTime()
end

-- The quality selectors keep their arrows but show the selected tier as a
-- badge instead of plain text. A fixed-size part reads its size grade first,
-- so the workshop bill names the part the same way the service rows do.
-- targetId (optional): the consumable of an order item (grease points show
-- the grease type).
function ADS_WorkshopDialog:applyQualityBadge(option, qualityType, quality, slot, sizeBadge, targetId)
    if option == nil then
        return
    end
    if option.textElement ~= nil then
        option.textElement:setVisible(false)
    end
    ADS_Utils.centerBadges({
        {
            element = option:getDescendantByName("sizeBadge"),
            textElement = option:getDescendantByName("sizeBadgeText"),
            badge = sizeBadge
        },
        {
            element = option:getDescendantByName("tierBadge"),
            textElement = option:getDescendantByName("tierBadgeText"),
            badge = ADS_Utils.getTierBadge(qualityType, quality, targetId)
        }
    }, slot.X, slot.WIDTH)
end

function ADS_WorkshopDialog:setupQualityControls()
    if self.globalConsumableQuality ~= nil then
        self.globalConsumableQuality:setTexts(getLocalizedQualityTexts(QUALITY_TYPE_CONSUMABLE))
        self.globalConsumableQuality:setState(getQualityOptionIndex(
            QUALITY_TYPE_CONSUMABLE,
            self.defaultConsumableQuality
        ))
        self:applyQualityBadge(
            self.globalConsumableQuality,
            QUALITY_TYPE_CONSUMABLE,
            self.defaultConsumableQuality,
            GLOBAL_QUALITY_BADGE_SLOT
        )
    end
    if self.globalComponentQuality ~= nil then
        self.globalComponentQuality:setTexts(getLocalizedQualityTexts(QUALITY_TYPE_COMPONENT))
        self.globalComponentQuality:setState(getQualityOptionIndex(
            QUALITY_TYPE_COMPONENT,
            self.defaultComponentQuality
        ))
        self:applyQualityBadge(
            self.globalComponentQuality,
            QUALITY_TYPE_COMPONENT,
            self.defaultComponentQuality,
            GLOBAL_QUALITY_BADGE_SLOT
        )
    end
end

-- Quote adjustment lines (a warranty discount, a night surcharge) show as
-- their own inert rows under the position they belong to: the label where
-- the name sits and the signed amount where the price sits, so the existing
-- row layout carries them without new XML.
local function createPriceLineRow(line, itemId)
    return {
        id = itemId,
        isAdjustment = true,
        name = getLocalizedText(line.labelKey, line.id or line.kind or "-"),
        price = ADS_Utils.formatSignedMoney(line.amount),
        hours = 0,
        icon = ADS_Workshop.getPriceLineIcon(line),
        iconDirectory = WORKSHOP_ICON_DIRECTORY
    }
end

-- Lines of one position; aggregated lines (express service) go to the
-- collector and are listed once after all positions.
local function getPriceLineRows(self, item, aggregate)
    local quote = getOrderItemQuote(self, item, getOrderItemQuality(self, item))
    local rows = {}
    for _, line in ipairs(ADS_Workshop.splitPriceLines(
        quote ~= nil and quote.lines or {}, aggregate)) do
        rows[#rows + 1] = createPriceLineRow(line, item.id)
    end
    return rows
end

function ADS_WorkshopDialog:syncOrderControls()
    self.orderListItems = {}
    self.orderPartsById = {}
    self.orderStockById = {}
    self.orderPartsAllowed = true
    if usesNearbyParts(self) then
        local ctx = getWorkshopContext(self)
        local canBuyMissing = ADS_PlayerWorkshop.canBuyMissingParts ~= nil
            and ADS_PlayerWorkshop.canBuyMissingParts(ctx, self.vehicle)
        local procedures, ids = {}, {}
        for _, item in ipairs(ORDER_ITEMS) do
            if self.orderSelection[item.id] == true then
                local quality = getOrderItemQuality(self, item)
                self.orderQualityById[item.id] = quality
                procedures[#procedures + 1] = getItemDescriptor(item, quality)
                ids[#ids + 1] = item.id
            end
        end
        local allowed, _, results = ADS_PlayerWorkshop.checkOrderParts(self.vehicle, procedures, self.partsInventory,
            {ctx = ctx, allowMissing = canBuyMissing})
        self.orderPartsAllowed = allowed
        for index, result in ipairs(results) do
            self.orderPartsById[ids[index]] = result
        end
        if canBuyMissing and ADS_PlayerWorkshop.usesStockMaterials ~= nil
            and ADS_PlayerWorkshop.usesStockMaterials(ctx, self.vehicle) then
            local _, _, stockPlan = ADS_PlayerWorkshop.checkOrderStock(
                self.vehicle, procedures, self.partsInventory, ctx, {allowMissing = true})
            for index, fromStorage in pairs(stockPlan or {}) do
                self.orderStockById[ids[index]] = fromStorage
            end
        end
    end

    local workshopContext = getWorkshopContext(self)
    local selfService = ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isSelfService(workshopContext)
    -- Without a quality choice the default quality row is hidden and the
    -- order list takes its space.
    local qualityChoice = not selfService and ADS_Workshop.allowsQualityChoice(workshopContext)
    if self.qualityControls ~= nil then
        self.qualityControls:setVisible(qualityChoice)
    end
    -- Reserve the highlighted executor row and an 8px gap above it while no
    -- order runs.
    local executorShown = self.executorSwitch == true and getRunningWorkOrder(self.vehicle) == nil
    if self.executorControls ~= nil then
        self.executorControls:setVisible(executorShown)
        setElementBoundsPx(self.executorControls, 10, selfService and 10 or 198, 340, 44)
    end
    local listBottom = executorShown and 250 or 208
    setElementBoundsPx(self.orderList, 20, listBottom, 320,
        (qualityChoice and 468 or 520) - listBottom)

    local aggregate = {}
    for _, item in ipairs(ORDER_ITEMS) do
        if self.orderSelection[item.id] == true then
            table.insert(self.orderListItems, item)
            for _, row in ipairs(getPriceLineRows(self, item, aggregate)) do
                table.insert(self.orderListItems, row)
            end
        end
    end
    for _, line in ipairs(ADS_Workshop.getAggregatedPriceLines(aggregate)) do
        table.insert(self.orderListItems, createPriceLineRow(line, nil))
    end
    if #getSelectedOrderItems(self) > 0 then
        local _, _, _, totals = getSelectedOrderTotals(self)
        for _, line in ipairs(totals.orderLines or {}) do
            self.orderListItems[#self.orderListItems + 1] = {
                isAdjustment = true,
                name = getLocalizedText(line.labelKey, line.id or "-"),
                price = ADS_Utils.formatSignedMoney(line.amount),
                icon = ADS_Workshop.getPriceLineIcon(line),
                iconDirectory = WORKSHOP_ICON_DIRECTORY
            }
        end
    end

    if self.orderList ~= nil then
        self.orderList:setVisible(not selfService)
        self.orderList:reloadData(true)
    end

    for _, button in ipairs(self:getActionButtons()) do
        if button ~= nil and button.name ~= nil then
            local selected = self.orderSelection[button.name] == true
            local disabled = not selected
                and isExclusiveActionSelected(self, button.name)
            button:setSelected(selected)
            button:setDisabled(disabled)
        end
    end

    local showEmpty = selfService or #self.orderListItems == 0
    if self.orderEmptyText ~= nil then
        self.orderEmptyText:setVisible(showEmpty and not selfService)
    end
    if self.orderEmptySelfServiceText ~= nil then
        self.orderEmptySelfServiceText:setVisible(showEmpty and selfService)
    end
    if self.orderEmptyIcon ~= nil then
        self.orderEmptyIcon:setVisible(showEmpty)
    end
    if self.orderFooter ~= nil then
        self.orderFooter:setVisible(not selfService)
    end
    local running = getRunningWorkOrder(self.vehicle) ~= nil
    local workshopOpen = getIsWorkshopOpen(self)
    if self.startWorkButton ~= nil then
        self.startWorkButton:setVisible(not selfService)
        local buttonText = running
            and getLocalizedText("ads_ws_cancel_work", "Cancel work")
            or getLocalizedText("ads_ws_start_work", "Start work")
        self.startWorkButton:setText(utf8ToUpper(buttonText))
        self.startWorkButton:setDisabled(selfService
            or (not running
                and (#self.orderListItems == 0 or self.inspectionInProgress == true
                    or self.orderPartsAllowed == false
                    or not ADS_Workshop.isSubmittable(getActiveWorkshopType(self))))
            or not workshopOpen
            or self.workOrderRequestPending == true)
    end
    if self.startWorkButtonBg ~= nil then
        self.startWorkButtonBg:setVisible(not running)
    end
    if self.cancelWorkButtonBg ~= nil then
        self.cancelWorkButtonBg:setVisible(running)
    end
    if self.clearOrderButton ~= nil then
        self.clearOrderButton:setVisible(not selfService)
        self.clearOrderButton:setDisabled(selfService or not workshopOpen
            or running or #self.orderListItems == 0)
    end
    for _, control in ipairs({
        self.globalConsumableQuality,
        self.globalComponentQuality,
        self.applyQualityButton
    }) do
        if control ~= nil then
            control:setDisabled(not workshopOpen or running)
        end
    end
    self:updateServicePackageControls()
    self:updateAdditionalWorkControls()
end

function ADS_WorkshopDialog:getOrderOptionPresentations()
    return ADS_WorkOrderConfirmationDialog.buildOptionPresentations(
        getWorkshopContext(self),
        self.vehicle
    )
end

function ADS_WorkshopDialog:clearOrderSelection()
    self.orderSelection = {}
    self.orderQualityById = {}
    self.orderListItems = {}
    self:syncOrderControls()
    self:refreshOrderSummary()
    self:setupServiceLists()
end

function ADS_WorkshopDialog:refreshOrderSummary()
    local totalPrice, totalHours = getSelectedOrderTotals(self)
    local runningWorkOrder = getRunningWorkOrder(self.vehicle)
    if runningWorkOrder ~= nil then
        totalPrice = tonumber(runningWorkOrder.totalPrice) or totalPrice
        totalHours = math.max(tonumber(
            ADS_Maintenance.getVehicleSpec(self.vehicle).maintenanceTimer
        ) or 0, 0) / 3600000
    end

    self.orderTotalText:setText(g_i18n:formatMoney(totalPrice, 0, true, false))
    self.orderTimeText:setText(formatWorkHours(self, totalHours))
end

function ADS_WorkshopDialog:onClickOrderAction(button)
    if ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isSelfService(getWorkshopContext(self)) then
        return
    end
    local id = getOrderId(button)
    local item = id ~= nil and ORDER_ITEM_BY_ID[id] or nil
    if id == nil or not getIsWorkshopOpen(self)
        or getRunningWorkOrder(self.vehicle) ~= nil
        or item == nil or item.disabled == true
        or (button.getIsDisabled ~= nil and button:getIsDisabled()) then
        return
    end
    refreshWorkshopContext(self)

    local selected = not self.orderSelection[id]
    if selected then
        clearExclusiveActions(self, id)
    end
    self.orderSelection[id] = selected
    if selected and item ~= nil and item.qualityType ~= nil then
        self.orderQualityById[id] = getOrderItemQuality(self, item)
    elseif not selected then
        self.orderQualityById[id] = nil
    end
    self:syncOrderControls()
    self:refreshOrderSummary()
    self:setupServiceLists()
    self:updateHeaderTime()
end

function ADS_WorkshopDialog:onClickServicePackage(button)
    if (ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isSelfService(getWorkshopContext(self)))
        or (ADS_Maintenance ~= nil and ADS_Maintenance.supportsServicePackages ~= nil
            and not ADS_Maintenance.supportsServicePackages(self.vehicle)) then
        return
    end
    local packageId = button ~= nil and (button.adsServicePackageId or button.name) or nil
    local definition = getServicePackageDefinition(packageId)
    if definition == nil or not getIsWorkshopOpen(self)
        or getRunningWorkOrder(self.vehicle) ~= nil
        or (button.getIsDisabled ~= nil and button:getIsDisabled()) then
        return
    end
    refreshWorkshopContext(self)

    local addedAny = false
    for _, actionId in ipairs(definition.actionIds or {}) do
        if ORDER_ITEM_BY_ID[actionId] ~= nil and ORDER_ITEM_BY_ID[actionId].disabled ~= true then
            clearExclusiveActions(self, actionId)
            self.orderSelection[actionId] = true
            local item = ORDER_ITEM_BY_ID[actionId]
            if item.qualityType ~= nil then
                self.orderQualityById[actionId] = getInitialItemQuality(self, item)
            end
            addedAny = true
        end
    end
    if not addedAny then
        return
    end

    self:syncOrderControls()
    self:refreshOrderSummary()
    self:setupServiceLists()
    self:updateHeaderTime()
end

function ADS_WorkshopDialog:onClickRemoveOrder(button)
    local id = getOrderId(button)
    if id == nil or not getIsWorkshopOpen(self)
        or getRunningWorkOrder(self.vehicle) ~= nil then
        return
    end
    refreshWorkshopContext(self)

    self.orderSelection[id] = false
    self.orderQualityById[id] = nil
    self.orderRefreshPending = true
end

function ADS_WorkshopDialog:onClickClearOrder()
    if not getIsWorkshopOpen(self) or getRunningWorkOrder(self.vehicle) ~= nil then
        return
    end
    self:clearOrderSelection()
    self:updateHeaderTime()
end

function ADS_WorkshopDialog:onClickGlobalConsumableQuality(state)
    if not getIsWorkshopOpen(self) then
        return
    end
    refreshWorkshopContext(self)
    local option = self.globalConsumableQuality
    local index = tonumber(state) or (option ~= nil and tonumber(option:getState())) or 1
    local definition = getQualityOptions(QUALITY_TYPE_CONSUMABLE)[index]
    if definition ~= nil then
        self.defaultConsumableQuality = definition.value
        self:applyQualityBadge(
            option,
            QUALITY_TYPE_CONSUMABLE,
            definition.value,
            GLOBAL_QUALITY_BADGE_SLOT
        )
        self:updateServicePackageControls()
    end
end

function ADS_WorkshopDialog:onClickGlobalComponentQuality(state)
    if not getIsWorkshopOpen(self) then
        return
    end
    refreshWorkshopContext(self)
    local option = self.globalComponentQuality
    local index = tonumber(state) or (option ~= nil and tonumber(option:getState())) or 1
    local definition = getQualityOptions(QUALITY_TYPE_COMPONENT)[index]
    if definition ~= nil then
        self.defaultComponentQuality = definition.value
        self:applyQualityBadge(
            option,
            QUALITY_TYPE_COMPONENT,
            definition.value,
            GLOBAL_QUALITY_BADGE_SLOT
        )
        self:updateServicePackageControls()
    end
end

function ADS_WorkshopDialog:onClickApplyQuality()
    if not getIsWorkshopOpen(self) or getRunningWorkOrder(self.vehicle) ~= nil then
        return
    end
    refreshWorkshopContext(self)
    for _, item in ipairs(ORDER_ITEMS) do
        if self.orderSelection[item.id] == true and item.qualityType ~= nil then
            -- The applied grade does not concern grease: it follows its point
            -- and the storage.
            self.orderQualityById[item.id] = item.procedureType == ADS_Maintenance.PROCEDURE_TYPES.LUBRICATE
                and getInitialItemQuality(self, item)
                or getDefaultQualityForType(self, item.qualityType, item)
        end
    end
    self:syncOrderControls()
    self:refreshOrderSummary()
    self:setupServiceLists()
end

function ADS_WorkshopDialog:onClickOrderQuality(state, option)
    if not getIsWorkshopOpen(self) or getRunningWorkOrder(self.vehicle) ~= nil then
        return
    end
    if not usesNearbyParts(self) and not ADS_Workshop.allowsQualityChoice(getWorkshopContext(self)) then
        if self.orderList ~= nil then
            self.orderList:reloadData()
        end
        return
    end
    refreshWorkshopContext(self)
    local actionId = option ~= nil and option.adsOrderId or nil
    local qualityType = option ~= nil and option.adsQualityType or nil
    local index = tonumber(state) or (option ~= nil and tonumber(option:getState())) or 1
    local item = ORDER_ITEM_BY_ID[actionId]
    local options = item ~= nil and getItemQualityOptions(self, item) or {}
    local definition = options[index]
    if actionId == nil or definition == nil then
        return
    end
    self.orderQualityById[actionId] = definition.value
    self:applyQualityBadge(
        option,
        qualityType,
        definition.value,
        ORDER_QUALITY_BADGE_SLOT,
        item ~= nil and ADS_Utils.getConsumableSizeBadge(self.vehicle, item.targetId) or nil,
        item ~= nil and item.targetId or nil
    )
    local cell = option ~= nil and option.parent or nil
    local price = cell ~= nil and cell.getAttribute ~= nil and cell:getAttribute("orderPrice") or nil
    if price ~= nil and item ~= nil then
        price:setText(g_i18n:formatMoney(getOrderItemPrice(self, item), 0, true, false))
    end
    self:syncOrderControls()
    self:refreshOrderSummary()
    self:setupServiceLists()
end

local function buildStartConfirmation(self, orderOptions)
    local totalPrice, totalHours, suppliesPrice, totals =
        getSelectedOrderTotals(self, orderOptions)
    local finishTime, finishDays = ADS_Maintenance.getWorkOrderFinishTime(
        self.vehicle, totalHours * 3600000, self.workshopType, nil,
        totals.startDelayHours)
    local procedures = {}
    local aggregate = {}
    for _, item in ipairs(getSelectedOrderItems(self)) do
        local quote = getOrderItemQuote(self, item,
            getOrderItemQuality(self, item), orderOptions)
        procedures[#procedures + 1] = {
            name = item.name,
            icon = item.icon ~= nil
                and (item.iconDirectory or SERVICE_ICON_DIRECTORY) .. item.icon or nil,
            duration = ADS_Utils.formatDuration(quote.workHours or 0),
            price = g_i18n:formatMoney(quote.price or 0, 0, true, false)
        }
        for _, line in ipairs(ADS_Workshop.splitPriceLines(quote.lines, aggregate)) do
            procedures[#procedures + 1] = {
                name = getLocalizedText(line.labelKey, line.id or "-"),
                icon = WORKSHOP_ICON_DIRECTORY .. ADS_Workshop.getPriceLineIcon(line),
                duration = "",
                price = ADS_Utils.formatSignedMoney(line.amount)
            }
        end
    end
    for _, line in ipairs(ADS_Workshop.getAggregatedPriceLines(aggregate)) do
        procedures[#procedures + 1] = {
            name = getLocalizedText(line.labelKey, line.id or "-"),
            icon = WORKSHOP_ICON_DIRECTORY .. ADS_Workshop.getPriceLineIcon(line),
            duration = "",
            price = ADS_Utils.formatSignedMoney(line.amount)
        }
    end
    if suppliesPrice > 0 then
        procedures[#procedures + 1] = {
            name = getLocalizedText("ads_ws_shop_supplies", "Workshop supplies and diagnostics"),
            icon = WORKSHOP_ICON_DIRECTORY .. "workshop_supplies_diagnostics.dds",
            duration = "",
            price = g_i18n:formatMoney(suppliesPrice, 0, true, false)
        }
    end
    for _, line in ipairs(totals.orderLines or {}) do
        procedures[#procedures + 1] = {
            name = getLocalizedText(line.labelKey, line.id or "-"),
            icon = WORKSHOP_ICON_DIRECTORY .. ADS_Workshop.getPriceLineIcon(line),
            duration = "",
            price = ADS_Utils.formatSignedMoney(line.amount)
        }
    end
    -- The start delay (a dealer queue) is its own summary row: the duration
    -- stays the pure work time and the finish time counts both.
    local startDelayHours = tonumber(totals.startDelayHours) or 0
    return totalPrice, totalHours, {
        procedures = procedures,
        summary = {
            total = g_i18n:formatMoney(totalPrice, 0, true, false),
            duration = ADS_Utils.formatDuration(totalHours),
            wait = startDelayHours > 0 and ADS_Utils.formatDuration(startDelayHours) or nil,
            finish = ADS_Utils.formatFinishTime(finishTime, finishDays)
        }
    }
end

--- Cancels a vehicle's running work order immediately (with permission check on
--- server or network event on client). Shared by the workshop confirmation
--- dialog and the direct cancel button in impact wrench repair mode.
function ADS_WorkshopDialog.cancelWorkOrderNow(vehicle, onRequested)
    if vehicle == nil or vehicle.isDeleted or getRunningWorkOrder(vehicle) == nil then
        return false
    end
    local pending = false
    if g_server ~= nil then
        local order = vehicle:getWorkOrder()
        local farmId = g_currentMission:getFarmId()
        local authorized = farmId ~= FarmManager.SPECTATOR_FARM_ID
            and (farmId == ADS_Workshop.getServiceFarmId(vehicle, order)
                or (order ~= nil and order.mechanicFarmId == farmId
                    and ADS_Workshop.hasServicePartner(vehicle, farmId)))
        local success, errorCode = false, "permissionDenied"
        if authorized then success, errorCode = vehicle:cancelWorkOrder() end
        if not success then
            InfoDialog.show(getLocalizedText(
                "ads_ws_error_" .. tostring(errorCode),
                tostring(errorCode or "Unable to cancel work")
            ))
            if onRequested ~= nil then
                onRequested(false)
            end
            return false
        end
    else
        ADS_WorkOrderCancelEvent.send(vehicle)
        pending = true
    end
    if onRequested ~= nil then
        onRequested(pending)
    end
    return true
end

--- Opens the work-order cancellation confirmation dialog for a vehicle's
--- running work order and cancels it on confirmation.
function ADS_WorkshopDialog.requestCancelWorkOrder(vehicle, options)
    local runningWorkOrder = getRunningWorkOrder(vehicle)
    if runningWorkOrder == nil then
        return false
    end

    local useOrderItems = options ~= nil and options.useOrderItems == true
    local onRequested = options ~= nil and options.onRequested or nil
    local completedItems = {}
    local remainingItems = {}
    -- Shop supplies and nonrefundable order charges stay billed after start.
    local chargedForCompleted = math.max(
        tonumber(runningWorkOrder.suppliesPrice) or 0,
        0
    )
    for _, line in ipairs(runningWorkOrder.orderLines or {}) do
        if line.refundable ~= true then
            chargedForCompleted = chargedForCompleted
                + (tonumber(line.amount) or 0)
        end
    end
    local refund = 0

    for _, procedure in ipairs(runningWorkOrder.completedProcedures or {}) do
        local item = useOrderItems and getOrderItemForProcedure(procedure) or nil
        completedItems[#completedItems + 1] = {
            name = item ~= nil and item.name or getProcedureOperationText(procedure, vehicle)
        }
        if procedure.paid == true then
            chargedForCompleted = chargedForCompleted
                + math.max(tonumber(procedure.price) or 0, 0)
        end
    end

    for _, procedure in ipairs(runningWorkOrder.procedures or {}) do
        local item = useOrderItems and getOrderItemForProcedure(procedure) or nil
        local refundablePrice = 0
        if procedure.paid == true
            and procedure.status ~= ADS_Maintenance.PROCEDURE_STATUS.COMPLETED then
            refundablePrice = math.max(tonumber(procedure.price) or 0, 0)
            refund = refund + refundablePrice
        end
        remainingItems[#remainingItems + 1] = {
            name = item ~= nil and item.name or getProcedureOperationText(procedure, vehicle),
            refund = g_i18n:formatMoney(refundablePrice, 0, true, false)
        }
    end
    for _, line in ipairs(runningWorkOrder.orderLines or {}) do
        if line.refundable == true then
            refund = refund + (tonumber(line.amount) or 0)
        end
        remainingItems[#remainingItems + 1] = {
            name = getLocalizedText(line.labelKey, line.id or "-"),
            refund = g_i18n:formatMoney(
                line.refundable == true and (tonumber(line.amount) or 0) or 0,
                0, true, false)
        }
    end
    chargedForCompleted = math.max(
        (tonumber(runningWorkOrder.paidAmount) or chargedForCompleted) - refund,
        0
    )

    ADS_WorkOrderConfirmationDialog.show({
        mode = "cancel",
        title = getLocalizedText("ads_ws_cancel_title", "Cancel work"),
        question = getLocalizedText(
            "ads_ws_cancel_question",
            "Do you really want to stop the work?"
        ),
        completedProcedures = completedItems,
        procedures = remainingItems,
        confirmText = getLocalizedText("ads_ws_cancel_work", "Cancel work"),
        financial = {
            charged = g_i18n:formatMoney(chargedForCompleted, 0, true, false),
            refund = g_i18n:formatMoney(refund, 0, true, false)
        },
        callback = function()
            ADS_WorkshopDialog.cancelWorkOrderNow(vehicle, onRequested)
        end
    })
    return true
end

function ADS_WorkshopDialog:onClickStartWork()
    if ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isSelfService(getWorkshopContext(self)) then
        return
    end
    if self.vehicle == nil or not getIsWorkshopOpen(self)
        or self.workOrderRequestPending or self.inspectionInProgress then
        return
    end
    refreshWorkshopContext(self)

    if ADS_WorkshopDialog.requestCancelWorkOrder(self.vehicle, {
        useOrderItems = true,
        onRequested = function(pending)
            if pending then
                self.workOrderRequestPending = true
            end
            self:syncOrderControls()
        end
    }) then
        return
    end

    local descriptors = getSelectedProcedureDescriptors(self)
    if #descriptors == 0 or not ADS_Workshop.isSubmittable(self.workshopType) then
        return
    end
    if usesNearbyParts(self) then
        local ctx = getWorkshopContext(self)
        local canBuyMissing = ADS_PlayerWorkshop.canBuyMissingParts ~= nil
            and ADS_PlayerWorkshop.canBuyMissingParts(ctx, self.vehicle)
        self.partsInventory = ADS_PlayerWorkshop.scanParts(self.vehicle, ctx)
        local allowed, reason = ADS_PlayerWorkshop.checkOrderParts(self.vehicle, descriptors, self.partsInventory,
            {ctx = ctx, allowMissing = canBuyMissing})
        if not allowed then
            self:syncOrderControls()
            InfoDialog.show(ADS_Workshop.formatReason(reason))
            return
        end
    end
    for _, descriptor in ipairs(descriptors) do
        local valid, errorCode = ADS_Maintenance.validateWorkOrderProcedure(
            self.vehicle,
            descriptor,
            self.workshopType
        )
        if not valid then
            InfoDialog.show(getLocalizedText(
                "ads_ws_error_" .. tostring(errorCode),
                tostring(errorCode or "Invalid procedure")
            ))
            return
        end
    end
    local totalPrice, totalHours, confirmation = buildStartConfirmation(self, {})
    local resetServiceIntervalByDefault = false
    for _, descriptor in ipairs(descriptors) do
        if descriptor.type == ADS_Maintenance.PROCEDURE_TYPES.REPLACE_FLUID
            and descriptor.targetId == "motorOil" then
            resetServiceIntervalByDefault = true
            break
        end
    end

    ADS_WorkOrderConfirmationDialog.show({
        mode = "start",
        vehicle = self.vehicle,
        workshopType = self.workshopType,
        showResetServiceInterval = self.vehicle == nil or self.vehicle.spec_AdvancedDamageSystemImplement == nil,
        resetServiceInterval = resetServiceIntervalByDefault,
        title = getLocalizedText("ads_ws_start_title", "Start work"),
        question = getLocalizedText(
            "ads_ws_start_question",
            "Start the selected work? Payment will be charged immediately."
        ),
        procedures = confirmation.procedures,
        confirmText = getLocalizedText("ads_ws_start_work", "Start work"),
        summary = confirmation.summary,
        options = self:getOrderOptionPresentations(),
        requote = function(selectedOptions)
            local newPrice, _, result = buildStartConfirmation(self, selectedOptions)
            totalPrice = newPrice
            return result
        end,
        callback = function(shouldResetServiceInterval, selectedOptions)
            local success = true
            local errorCode = nil
            -- The server charges exactly the total the confirmation window
            -- showed; a drifted quote is refused with "priceChanged".
            refreshWorkshopContext(self)
            local farm = g_farmManager ~= nil
                and g_farmManager:getFarmById(ADS_Workshop.getServiceFarmId(self.vehicle)) or nil
            local balance = farm ~= nil
                and (farm.getBalance ~= nil and farm:getBalance() or farm.money) or 0
            if totalPrice > 0 and (tonumber(balance) or 0) < totalPrice then
                InfoDialog.show(g_i18n:getText("shop_messageNotEnoughMoneyToBuy"))
                return
            end
            if g_server ~= nil then
                success, errorCode = self.vehicle:submitWorkOrder(
                    self.workshopType,
                    descriptors,
                    shouldResetServiceInterval,
                    nil,
                    nil,
                    totalPrice,
                    selectedOptions,
                    g_currentMission:getFarmId()
                )
            else
                ADS_WorkOrderRequestEvent.send(
                    self.vehicle,
                    self.workshopType,
                    descriptors,
                    shouldResetServiceInterval,
                    nil,
                    nil,
                    totalPrice,
                    selectedOptions
                )
                self.workOrderRequestPending = true
            end
            if not success then
                InfoDialog.show(getLocalizedText(
                    "ads_ws_error_" .. tostring(errorCode),
                    tostring(errorCode or "Unable to start work")
                ))
                if errorCode == "priceChanged" then
                    -- The quote drifted under the confirmation window:
                    -- rebuild so the player sees the current prices.
                    self:updateScreen()
                    self:buildServiceData()
                    self:setupServiceLists()
                    self:refreshOrderSummary()
                end
            else
                if g_server ~= nil then
                    self:clearOrderSelection()
                end
                -- The self-service work runs at the vehicle: the window closes.
                if not ADS_PlayerWorkshop.isSelfService(getWorkshopContext(self)) then
                    self:setActivePage("overview")
                end
            end
            self:syncOrderControls()
            self:updateInspectionState()
            if success and ADS_PlayerWorkshop.isSelfService(getWorkshopContext(self)) then
                self:close()
            end
            return success
        end
    })
end

function ADS_WorkshopDialog:onClickPrototypeAction()
end

function ADS_WorkshopDialog:onClickServiceInterval()
    if self.vehicle ~= nil and self.vehicle.spec_AdvancedDamageSystem ~= nil and not isCallOut(self) then
        ADS_ServiceIntervalDialog.show(self.vehicle)
    end
end

function ADS_WorkshopDialog:onClickShowLog()
    if self.vehicle ~= nil and ADS_Maintenance.getVehicleSpec(self.vehicle) ~= nil then
        ADS_MaintenanceLogDialog.show(self.vehicle)
    end
end

function ADS_WorkshopDialog:onClickBack()
    self:close()
end

-- Local helpers shared with the page modules of this window
-- (gui/dialogs/workshop/ADS_WorkshopManagePage.lua).
ADS_WorkshopDialog.helpers = {
    getLocalizedText = getLocalizedText,
    getProcedureOperationText = getProcedureOperationText,
    getWorkshopContext = getWorkshopContext,
    setElementBoundsPx = setElementBoundsPx,
    alignIconToCenteredText = alignIconToCenteredText,
    workshopIconDirectory = WORKSHOP_ICON_DIRECTORY,
    serviceIconDirectory = SERVICE_ICON_DIRECTORY
}

-- Maintenance log dialog: the visits of one vehicle and the details of a visit.
-- The header shares its photo and coverage cards with the workshop and shows
-- what the log is about: total cost with its split, cost per engine hour,
-- completed services and fixed breakdowns. The timeline on the left lists the
-- visits, the card on the right shows the works of the selected one and the
-- vehicle state recorded with it (consumables, components, performance).
-- Works and state rows are drawn in two columns. An expanded consumable opens
-- in its own column; an expanded component takes a full row and shows a chart
-- of its readings and works up to the selected visit. Only confirmed readings of the selected entry are shown.
ADS_MaintenanceLogDialog = ADS_MaintenanceLogDialog or {}
ADS_MaintenanceLogDialog.INSTANCE = nil

local M = ADS_MaintenanceLogDialog
local ADS_MaintenanceLogDialog_mt = Class(M, MessageDialog)
local modDirectory = g_currentModDirectory
local WORKSHOP_ICON_DIRECTORY = modDirectory .. "images/icons/workshop/"
local SERVICE_ICON_DIRECTORY = modDirectory .. "images/icons/service/"

-- ====================================================================
-- CONSTANTS
-- ====================================================================

local TAB_CONSUMABLES, TAB_COMPONENTS, TAB_PERFORMANCE = 1, 2, 3

local CONSUMABLE_NAMES = {
    motorOil = "ads_ws_consumable_motor_oil",
    transmissionHydraulicOil = "ads_ws_consumable_transmission_hydraulic_oil",
    hydraulicOil = "ads_ws_consumable_hydraulic_oil",
    gearOil = "ads_ws_consumable_gear_oil",
    coolant = "ads_ws_consumable_coolant",
    oilFilter = "ads_ws_consumable_oil_filter",
    transmissionHydraulicOilFilter = "ads_ws_consumable_transmission_hydraulic_filter",
    hydraulicOilFilter = "ads_ws_consumable_hydraulic_filter",
    airFilter = "ads_ws_consumable_air_filter",
    fuelFilter = "ads_ws_consumable_fuel_filter",
    workUnitLubrication = "ads_ws_consumable_work_unit_lubrication",
    harvestDriveLubrication = "ads_ws_consumable_harvest_drive_lubrication",
    harvestProcessingLubrication = "ads_ws_consumable_harvest_processing_lubrication",
    harvestUnloadingLubrication = "ads_ws_consumable_harvest_unloading_lubrication",
    chassisLubrication = "ads_ws_consumable_chassis_lubrication",
    loaderLubrication = "ads_ws_consumable_loader_lubrication",
    hitchLubrication = "ads_ws_consumable_hitch_lubrication",
    ptoLubrication = "ads_ws_consumable_pto_lubrication",
    implementJointLubrication = "ads_lubrication_point_implement_joints",
    implementBearingLubrication = "ads_lubrication_point_implement_bearings",
    implementChainLubrication = "ads_lubrication_point_seed_chain",
    implementFasteners = "ads_fasteners_point_implement",
    battery = "ads_ws_consumable_battery"
}

local PROCEDURE_NAME_KEYS = {
    orderCharges = "ads_log_type_order_charges",
    repairComponent = "ads_ws_detail_repair",
    quickFixComponent = "ads_ws_detail_quick_fix",
    replaceComponent = "ads_ws_detail_replace",
    dismantleComponent = "ads_wrench_dismantle",
    installComponent = "ads_wrench_install_part",
    topUpFluid = "ads_ws_detail_top_up",
    replaceFluid = "ads_ws_detail_replace",
    replaceConsumable = "ads_ws_detail_replace",
    lubricate = "ads_ws_detail_lubricate",
    tightenFasteners = "ads_ws_detail_tighten",
    additionalWork = "ads_ws_additional_work",
    -- Hired-worker self-service only (ADS_Maintenance.BLOW_OUT_LOG_PROCEDURE_TYPE).
    blowOut = "ads_log_work_blow_out"
}

local CONSUMABLE_SECTIONS = {
    {id = "fluids", titleKey = "ads_log_section_fluids", ids = {
        motorOil = true, transmissionHydraulicOil = true, hydraulicOil = true, gearOil = true, coolant = true
    }},
    {id = "filters", titleKey = "ads_log_section_filters_battery", ids = {
        oilFilter = true, transmissionHydraulicOilFilter = true, hydraulicOilFilter = true,
        airFilter = true, fuelFilter = true, battery = true
    }},
    {id = "lubrication", titleKey = "ads_log_section_lubrication", ids = {
        workUnitLubrication = true, chassisLubrication = true,
        harvestDriveLubrication = true, harvestProcessingLubrication = true, harvestUnloadingLubrication = true,
        loaderLubrication = true, hitchLubrication = true, ptoLubrication = true,
        implementJointLubrication = true, implementBearingLubrication = true, implementChainLubrication = true
    }},
    {id = "other", titleKey = "ads_ws_section_other", ids = {
        implementFasteners = true
    }}
}

local CONSUMABLE_KINDS = {
    motorOil = "fluid", transmissionHydraulicOil = "fluid", hydraulicOil = "fluid", gearOil = "fluid", coolant = "fluid",
    oilFilter = "filter", transmissionHydraulicOilFilter = "filter", hydraulicOilFilter = "filter",
    airFilter = "filter", fuelFilter = "filter", battery = "battery",
    workUnitLubrication = "lubrication", chassisLubrication = "lubrication",
    harvestDriveLubrication = "lubrication", harvestProcessingLubrication = "lubrication",
    harvestUnloadingLubrication = "lubrication",
    loaderLubrication = "lubrication", hitchLubrication = "lubrication", ptoLubrication = "lubrication",
    implementJointLubrication = "lubrication", implementBearingLubrication = "lubrication",
    implementChainLubrication = "lubrication",
    implementFasteners = "fasteners"
}

-- Mirrors the workshop status palette so both dialogs describe a part identically.
local STATUS_PRESENTATIONS = {
    notInspected = {textKey = "ads_ws_component_status_not_inspected", icon = "workshop_status_unknown.dds", color = {0.65, 0.65, 0.65, 1}},
    noVisibleDefects = {textKey = "ads_ws_component_status_no_visible_defects", icon = "workshop_status_no_visible_defects.dds", color = {0.455, 0.565, 0.115, 1}},
    normal = {textKey = "ads_ws_component_status_normal", icon = "workshop_status_normal.dds", color = {0.455, 0.565, 0.115, 1}},
    attention = {textKey = "ads_ws_component_status_attention", icon = "workshop_status_attention.dds", color = {0.95, 0.78, 0.02, 1}},
    replacement = {textKey = "ads_ws_component_status_replacement", icon = "workshop_status_service.dds", color = {1, 0.52, 0.02, 1}},
    preventiveRepair = {textKey = "ads_ws_component_status_preventive_repair", icon = "workshop_status_service.dds", color = {1, 0.52, 0.02, 1}},
    fault = {textKey = "ads_ws_component_status_fault", icon = "workshop_status_fault.dds", color = {0.90, 0.16, 0.12, 1}}
}

local STATUS_DESCRIPTIONS = {
    notInspected = "ads_ws_component_description_not_inspected",
    noVisibleDefects = "ads_ws_component_description_no_visible_defects",
    normal = "ads_ws_component_description_normal",
    attention = "ads_ws_component_description_attention",
    replacement = "ads_ws_component_description_replacement",
    preventiveRepair = "ads_ws_component_description_preventive_repair",
    fault = "ads_ws_component_description_fault"
}

-- A stressed component speaks about the failure risk and the preventive
-- repair, while the same status caused by wear keeps the monitoring text.
local STRESS_STATUS_DESCRIPTIONS = {
    attention = "ads_ws_component_description_attention_stress"
}

local CONSUMABLE_STATUS_TEXT_KEYS = {
    dismantled = "ads_ws_component_status_dismantled",
    replace = "ads_ws_component_status_replacement",
    topUp = "ads_state_fluid_overall_top_up_required",
    lubricate = "ads_state_lubrication_level_required",
    tighten = "ads_ws_status_tighten",
    attention = "ads_ws_component_status_attention",
    normal = "ads_ws_component_status_normal"
}

-- Pixel layout of the visit card. A row holds two parts side by side.
local VISIT = {
    X = 16, WIDTH = 818, BOTTOM = 16, TOP = 552,
    ROW_HEIGHT = 38, ROW_SPACING = 4, MAX_WORK_ROWS = 3, TITLE_HEIGHT = 32,
    TAB_WIDTH = 267, TAB_HEIGHT = 32, TAB_ICON_SIZE = 18, TAB_ICON_GAP = 8
}
local COLUMN_COUNT = 2
local COLUMN_STEP = 414
local EXPANDED_STEP = 414 -- the full-width row ends one column further right

-- History chart of an expanded component, in pixels of the reference screen.
local CHART = {
    WIDTH = 336, HEIGHT = 90, DOT = 7, ACTIVE_DOT = 9, HALO = 2, BAND = 0.2, BAND_WIDTH = 5,
    LINE = 2, DASH = 5, GRID_STEPS = 4,
    ICON = 13, ICON_STEP = 14, ICON_OFFSET = 3,
    WORK_ICON = "summary/workshop_visit_repair.dds",
    DOT_TEXTURE = "workshop_chart_dot.dds",
    -- The stroke fills the middle half of the texture; the rest is its soft edge.
    LINE_TEXTURE = "workshop_chart_line.dds",
    overlays = {},
    GRID_COLOR = {0.0504, 0.0504, 0.0504, 1},
    RESOURCE_COLOR = {0.35, 0.35, 0.35, 1},
    -- The profile adsLogChartLoad repeats this color in the legend.
    STRESS_COLOR = {0.35, 0.62, 0.85, 1},
    WORK_COLOR = {0.25, 0.25, 0.25, 1},
    ACTIVE_COLOR = {0.8513, 0.8513, 0.8513, 1},
    HALO_COLOR = {0.0065, 0.0065, 0.0065, 1}
}

local COST_BAR_WIDTH = 246
local COST_SPLIT_COUNT = 4
local COST_TIP_HEIGHT, COST_TIP_BAR_X, COST_TIP_BAR_WIDTH = 118, 190, 230
local COLOR_NO_VISIT = {0.65, 0.65, 0.65, 1}
local COLOR_OTHER_COST = {0.20, 0.20, 0.20, 1}

-- ====================================================================
-- HISTORICAL DATA BUILDERS
-- ====================================================================

local function getText(key, fallback)
    local value = key ~= nil and g_i18n:getText(key) or nil
    if value == nil or value == "" or value == key then return fallback or tostring(key or "") end
    return value
end

-- Chain oil is consumed in millilitres, so a visit can cost only a few cents.
local function formatLogTotal(value, hasChainOil)
    local amount = tonumber(value) or 0
    local decimals = hasChainOil and amount > 0 and amount < 1 and 2 or 0
    return g_i18n:formatMoney(amount, decimals, true)
end

-- A speed in the units of the game settings, with their name.
local function getSpeedReading(speedKph)
    if g_i18n.getSpeed == nil or g_i18n.getSpeedMeasuringUnit == nil then
        return speedKph, "km/h"
    end
    return speedKph ~= nil and g_i18n:getSpeed(speedKph) or nil, g_i18n:getSpeedMeasuringUnit()
end

local function isLogEntryVisible(entry)
    if entry == nil then return false end
    if entry.isVisible == nil then return true end
    if type(entry.isVisible) == "string" then
        local value = string.lower(entry.isVisible)
        return value ~= "false" and value ~= "0" and value ~= "off" and value ~= "no"
    end
    return entry.isVisible ~= false
end

-- An inverted-scale reading runs above the unit ratio (fuel use relative to
-- the nominal consumption), so its text keeps the values above 100%.
local function formatPercent(value, allowAboveUnit)
    local number = tonumber(value)
    if number == nil then return getText("ads_report_state_not_available", "N/A") end
    number = math.max(number, 0)
    if not allowAboveUnit then
        number = math.min(number, 1)
    end
    return string.format("%d%%", math.floor(number * 100 + 0.5))
end

-- Historical measurements use the units of the player reading the report.
function M.formatPairValue(currentValue, nominalValue, unit, unitKind)
    if unitKind ~= nil and not ADS_Units.isMetric() then
        return ADS_Units.format(currentValue, unitKind, unit, 0) .. " / "
            .. ADS_Units.format(nominalValue, unitKind, unit, 0)
    end
    local unitText = unit ~= nil and unit ~= "" and (" " .. unit) or ""
    return string.format("%d%s / %d%s",
        math.floor((tonumber(currentValue) or 0) + 0.5),
        unitText,
        math.floor((tonumber(nominalValue) or 0) + 0.5),
        unitText)
end

-- A history row is one started procedure: the player pays for a set of works and
-- every completed item is logged with its own entry, so all entries of one work
-- order describe a single record. Manual works are grouped by calendar day
-- and populate Completed Works only; they provide no condition snapshot.
-- A record is shown as the categories of its
-- works, ordered by the execution priority of the work order, and the leading
-- category supplies the icon and the colour of the row.
local LOG_TEXT_SEPARATOR = " · "

local LOG_CATEGORIES, LOG_CATEGORY_BY_PROCEDURE, LOG_UNKNOWN_CATEGORY = nil, nil, nil

local function ensureLogCategories()
    if LOG_CATEGORIES ~= nil then return end

    local procedureTypes = ADS_Maintenance.PROCEDURE_TYPES
    local procedurePriority = ADS_Maintenance.PROCEDURE_PRIORITY
    local statusTypes = AdvancedDamageSystem.STATUS
    local categories = {
        {
            labelKey = "ads_log_type_repair",
            fallback = "Repair",
            icon = "summary/workshop_visit_repair.dds",
            color = {1.00, 0.52, 0.02, 1},
            statusType = statusTypes.REPAIR,
            procedureTypes = {
                procedureTypes.REPLACE_COMPONENT,
                procedureTypes.DISMANTLE_COMPONENT,
                procedureTypes.INSTALL_COMPONENT,
                procedureTypes.REPAIR_COMPONENT,
                procedureTypes.QUICK_FIX_COMPONENT
            }
        },
        {
            labelKey = "ads_log_type_inspection",
            fallback = "Inspection",
            icon = "summary/workshop_visit_inspection.dds",
            color = {1.00, 0.727, 0.028, 1},
            statusType = statusTypes.INSPECTION,
            procedureTypes = {procedureTypes.INSPECTION}
        },
        {
            labelKey = "ads_log_type_maintenance",
            fallback = "Service",
            icon = "summary/workshop_visit_service.dds",
            color = {0.482, 0.726, 0.098, 1},
            statusType = statusTypes.MAINTENANCE,
            procedureTypes = {
                procedureTypes.REPLACE_CONSUMABLE,
                procedureTypes.REPLACE_FLUID,
                procedureTypes.TOP_UP_FLUID,
                procedureTypes.LUBRICATE
            }
        },
        {
            labelKey = "ads_log_type_order_charges",
            fallback = "Order charges",
            icon = "summary/workshop_visit_charges.dds",
            color = {0.85, 0.5, 0.15, 1},
            procedureTypes = {"orderCharges"}
        },
        {
            labelKey = "ads_log_type_tuning",
            fallback = "Tuning",
            icon = "summary/workshop_visit_tuning.dds",
            color = {0.350, 0.620, 0.850, 1},
            procedureTypes = {procedureTypes.REPAINT, procedureTypes.ADDITIONAL_WORK}
        }
    }

    local byProcedureType = {}
    for _, category in ipairs(categories) do
        local priority = nil
        for _, procedureType in ipairs(category.procedureTypes) do
            byProcedureType[procedureType] = category
            local value = procedurePriority[procedureType]
            if value ~= nil and (priority == nil or value < priority) then
                priority = value
            end
        end
        category.priority = priority or 999
    end
    table.sort(categories, function(first, second)
        return first.priority < second.priority
    end)

    -- Records without a procedure type (planned services and migrated saves)
    -- are still identified by the kind of service that produced them.
    local unknown = {
        labelKey = "ads_log_unknown_type",
        fallback = "Unknown",
        icon = "summary/workshop_visit_unknown.dds",
        color = {0.65, 0.65, 0.65, 1},
        priority = 999
    }
    categories[#categories + 1] = unknown

    LOG_CATEGORIES = categories
    LOG_CATEGORY_BY_PROCEDURE = byProcedureType
    LOG_UNKNOWN_CATEGORY = unknown
end

local function getEntryLogCategory(entry)
    ensureLogCategories()
    local procedureType = entry ~= nil and entry.procedureType or nil
    local category = procedureType ~= nil and procedureType ~= ""
        and LOG_CATEGORY_BY_PROCEDURE[procedureType] or nil
    if category ~= nil then return category end
    for _, candidate in ipairs(LOG_CATEGORIES) do
        if candidate.statusType ~= nil and entry ~= nil
            and entry.type == candidate.statusType then
            return candidate
        end
    end
    return LOG_UNKNOWN_CATEGORY
end

local function getRecordCategories(record)
    ensureLogCategories()
    local present = {}
    for _, entry in ipairs(record.entries or {}) do
        present[getEntryLogCategory(entry)] = true
    end
    local categories = {}
    for _, category in ipairs(LOG_CATEGORIES) do
        if present[category] == true then categories[#categories + 1] = category end
    end
    return categories
end

local function getRecordTypeText(record)
    if record ~= nil and record.entry ~= nil and record.entry.isManualService == true then
        if record.entry.location == ADS_Maintenance.WORKER_SERVICE_LOG_LOCATION then
            return getText("ads_log_type_worker_service", "Worker service")
        end
        return getText("ads_log_type_manual_service", "Manual service")
    end
    local categories = record ~= nil and record.categories or nil
    if categories == nil or #categories == 0 then
        return getText("ads_log_unknown_type", "Unknown")
    end
    local labels = {}
    for _, category in ipairs(categories) do
        labels[#labels + 1] = getText(category.labelKey, category.fallback)
    end
    return table.concat(labels, LOG_TEXT_SEPARATOR)
end

local function createMetric(labelKey, fallback, rawValue, badWhenHigh, showExact)
    local value = tonumber(rawValue)
    local approximate = value ~= nil and showExact == false
    return {
        label = getText(labelKey, fallback),
        -- Match the workshop's 20%-band five-segment estimate without exposing
        -- the internal measurement through either the number or the bar length.
        barValue = value ~= nil and (approximate
            and math.ceil(math.clamp(value, 0, 1) * 5) / 5
            or math.clamp(value, 0, 1)) or nil,
        value = approximate and "" or formatPercent(value),
        badWhenHigh = badWhenHigh == true,
        noData = value == nil
    }
end

local function getStatusTextKey(statusId, statusKind)
    if statusKind ~= nil and CONSUMABLE_STATUS_TEXT_KEYS[statusKind] ~= nil then
        return CONSUMABLE_STATUS_TEXT_KEYS[statusKind]
    end
    local presentation = STATUS_PRESENTATIONS[statusId] or STATUS_PRESENTATIONS.notInspected
    return presentation.textKey
end

local function applyStatusPresentation(row, statusId, statusKind)
    local presentation = STATUS_PRESENTATIONS[statusId] or STATUS_PRESENTATIONS.notInspected
    row.status = getText(getStatusTextKey(statusId, statusKind), row.status)
    row.statusIcon = WORKSHOP_ICON_DIRECTORY .. presentation.icon
    row.statusColor = presentation.color
    -- The finding behind the status is explained on hover.
    row.statusTooltip = {title = getStatusTextKey(statusId, statusKind)}
    return row
end

local function applyStatusDescription(row, statusId, descriptionKey)
    row.statusTooltip.text = descriptionKey or STATUS_DESCRIPTIONS[statusId]
        or STATUS_DESCRIPTIONS.notInspected
    return row
end

local function getStressRatio(state)
    if state == nil or state.resource == nil or state.stress == nil then return nil end
    return ADS_Components.getComponentStressRatio(state)
end

local function makeSections(definitions)
    local sections = {}
    local byId = {}
    for _, definition in ipairs(definitions) do
        local section = {
            id = definition.id,
            title = getText(definition.titleKey, definition.id),
            items = {}
        }
        sections[#sections + 1] = section
        byId[definition.id] = section
    end
    return sections, byId
end

local function removeEmptySections(sections)
    local result = {}
    for _, section in ipairs(sections) do
        if #section.items > 0 then result[#result + 1] = section end
    end
    return result
end

local function getConsumableSectionId(id)
    for _, definition in ipairs(CONSUMABLE_SECTIONS) do
        if definition.ids[id] then return definition.id end
    end
    return "filters"
end

-- Historical consumable snapshots older than the tier persistence have no
-- tierIndex; fall back to the installed part so the badge column stays filled.
local function getConsumableTier(vehicle, id, state)
    local tier = ADS_Consumables ~= nil and ADS_Consumables.getStateTier ~= nil
        and ADS_Consumables.getStateTier(state) or nil
    if tier ~= nil or vehicle == nil then return tier end
    local spec = ADS_Maintenance.getVehicleSpec(vehicle)
    local liveState = spec ~= nil and spec.consumables ~= nil and spec.consumables[id] or nil
    if liveState == nil then return nil end
    return ADS_Consumables.getStateTier(liveState)
end

-- Snapshots copy every consumable state the vehicle carries, including ones that
-- do not apply to it (e.g. the migrated HVLP oil/filter on a shared UTTO circuit).
-- Hide those so the log matches the inspection and workshop lists.
local function isSnapshotConsumableShown(vehicle, id)
    if vehicle == nil or ADS_Consumables == nil or ADS_Consumables.isConsumableApplicable == nil then
        return true
    end
    local spec = ADS_Maintenance.getVehicleSpec(vehicle)
    if spec == nil or spec.consumables == nil then return true end
    return ADS_Consumables.isConsumableApplicable(vehicle, id) == true
end

local function buildConsumableSections(vehicle, conditionData, confirmedData)
    local sections, byId = makeSections(CONSUMABLE_SECTIONS)
    for id, state in pairs(conditionData.consumables or {}) do
        if CONSUMABLE_NAMES[id] ~= nil and type(state) == "table"
            and isSnapshotConsumableShown(vehicle, id) then
            local kind = CONSUMABLE_KINDS[id] or "filter"
            local record = confirmedData.items.consumables[id]
            local function isExact(field)
                return ADS_Maintenance.isConfirmedFieldExact(record, field)
            end
            local metrics = {}
            if kind == "battery" then
                metrics = {
                    createMetric("ads_ws_label_condition", "Condition", state.health, false, isExact("health")),
                    createMetric("ads_ws_detail_battery_charge", "Charge", state.charge, false, isExact("charge"))
                }
            elseif kind == "filter" then
                metrics = {
                    createMetric("ads_ws_label_condition", "Condition",
                        state.clogging ~= nil and (1 - (tonumber(state.clogging) or 0)) or nil,
                        false, isExact("clogging"))
                }
            elseif kind == "fasteners" then
                metrics = {
                    createMetric("ads_ws_detail_fasteners", "Tightness", state.level, false, true)
                }
            else
                metrics = {
                    createMetric("ads_ws_detail_level", "Level", state.level),
                    createMetric("ads_ws_detail_quality", "Quality", state.quality, false, isExact("quality"))
                }
            end
            local recommendation, statusKind = ADS_Maintenance.getConsumableRecommendation(
                state, kind, id)
            local iconFilename = kind == "fasteners"
                and (SERVICE_ICON_DIRECTORY .. "components/implementFrame.dds")
                or (SERVICE_ICON_DIRECTORY .. ADS_Consumables.getConsumableIcon(vehicle, id))
            local row = {
                consumableKey = id,
                name = getText(ADS_Consumables.getConsumableNameKey(vehicle, id, CONSUMABLE_NAMES[id]), id),
                sizeBadge = kind ~= "fasteners" and ADS_Utils.getConsumableSizeBadge(vehicle, id) or nil,
                tierBadge = kind ~= "fasteners" and id ~= "implementChainLubrication"
                    and ADS_Utils.getTierBadge("consumable",
                    getConsumableTier(vehicle, id, state), id) or nil,
                icon = iconFilename,
                metrics = metrics
            }
            local statusId = recommendation == "critical" and "fault"
                or (recommendation == "recommended" and "attention" or "normal")
            applyStatusPresentation(row, statusId, statusKind)
            row.statusTooltip.text = "ads_ws_detail_consumable_unknown_description"
            if statusKind ~= nil and statusKind ~= "unknown" then
                local descriptionKey = "ads_ws_detail_" .. kind
                    .. (recommendation ~= nil and "_attention_description" or "_normal_description")
                applyStatusDescription(row, statusId, descriptionKey)
            end
            byId[getConsumableSectionId(id)].items[#byId[getConsumableSectionId(id)].items + 1] = row
        end
    end
    for _, section in ipairs(sections) do
        table.sort(section.items, function(a, b) return a.name < b.name end)
    end
    return removeEmptySections(sections)
end

local function buildComponentSections(conditionData, confirmedData)
    local sections, byId = {}, {}
    local components = ADS_Utils.shallowCopy(conditionData.components or {})
    -- A visual inspection can confirm a fault without measuring its part.
    for breakdownId, breakdown in pairs(conditionData.activeBreakdowns or {}) do
        local definition = ADS_VehiclePerformance.ConditionRegistry[breakdownId]
        local componentId = type(breakdown) == "table" and breakdown.componentId
            or (definition ~= nil and definition.componentId or nil)
        if componentId ~= nil and components[componentId] == nil then
            components[componentId] = {}
        end
    end
    for id, state in pairs(components) do
        local definition = ADS_Components.getComponentDefinition(id)
        if definition ~= nil and type(state) == "table" then
            local systemId = definition.systemId or "other"
            local section = byId[systemId]
            if section == nil then
                local system = ADS_Components.SYSTEMS_BY_ID[systemId]
                section = {
                    id = systemId,
                    title = getText(system ~= nil and system.name or nil, systemId),
                    order = tonumber(system ~= nil and system.order) or math.huge,
                    items = {}
                }
                sections[#sections + 1] = section
                byId[systemId] = section
            end
            local stress = getStressRatio(state)
            local record = confirmedData.items.components[id]
            local function isExact(field)
                return ADS_Maintenance.isConfirmedFieldExact(record, field)
            end
            local row = {
                componentId = id,
                name = getText(definition.name, id),
                tierBadge = ADS_Utils.getTierBadge("component", state.partType),
                icon = definition.icon ~= nil and (modDirectory .. definition.icon)
                    or (SERVICE_ICON_DIRECTORY .. "components/" .. id .. ".dds"),
                metrics = {
                    createMetric("ads_ws_detail_resource", "Resource", state.resource, false, isExact("resource")),
                    createMetric("ads_ws_detail_efficiency", "Efficiency", state.efficiency, false, isExact("efficiency")),
                    createMetric("ads_ws_detail_accumulated_load", "Accumulated load", stress, true, isExact("stress"))
                }
            }
            local statusId, statusTrigger = ADS_Maintenance.getConfirmedComponentStatus(
                confirmedData, id)
            applyStatusPresentation(row, statusId)
            applyStatusDescription(row, statusId,
                statusTrigger == ADS_Maintenance.STATUS_TRIGGERS.STRESS
                    and STRESS_STATUS_DESCRIPTIONS[statusId] or nil)
            section.items[#section.items + 1] = row
        end
    end
    table.sort(sections, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.title < b.title
    end)
    for _, section in ipairs(sections) do
        table.sort(section.items, function(a, b) return a.name < b.name end)
    end
    return removeEmptySections(sections)
end

local function buildWorkRow(vehicle, entry)
    local workTypeKey = PROCEDURE_NAME_KEYS[entry.procedureType]
    if workTypeKey == nil then return nil end
    local workTypeText = getText(workTypeKey, entry.procedureType)
    local liters = tonumber(entry.liters) or 0
    if entry.isManualService == true and liters > 0 then
        local unit = getText("ads_ws_liters_unit", "l")
        local quantity = ADS_Units.isMetric() and string.format("%.1f %s", liters, unit)
            or ADS_Units.format(liters, "l", unit, 1)
        workTypeText = workTypeText .. LOG_TEXT_SEPARATOR .. quantity
    end
    if entry.procedureType == "orderCharges" then
        return {
            name = getText(workTypeKey, "Order charges"),
            icon = WORKSHOP_ICON_DIRECTORY .. "workshop_supplies_diagnostics.dds",
            workType = "",
            price = g_i18n:formatMoney(tonumber(entry.price) or 0, 0, true),
            noExpand = true
        }
    end
    local component = ADS_Components.getComponentDefinition(entry.targetId)
    local consumableKey = component == nil and CONSUMABLE_NAMES[entry.targetId] or nil
    local additionalWork = component == nil and consumableKey == nil and ADS_Maintenance ~= nil
        and ADS_Maintenance.getAdditionalWorkDefinition ~= nil
        and ADS_Maintenance.getAdditionalWorkDefinition(entry.targetId) or nil
    if component == nil and consumableKey == nil and additionalWork == nil then return nil end

    if additionalWork ~= nil then
        return {
            name = getText(additionalWork.nameKey, additionalWork.name),
            icon = additionalWork.icon ~= nil
                and (WORKSHOP_ICON_DIRECTORY .. additionalWork.icon)
                or (WORKSHOP_ICON_DIRECTORY .. "workshop_additional_works.dds"),
            workType = workTypeText,
            tierBadge = nil,
            price = g_i18n:formatMoney(tonumber(entry.price) or 0, 0, true),
            noExpand = true
        }
    end

    return {
        name = component ~= nil
            and getText(component.name, entry.targetId)
            or getText(ADS_Consumables.getConsumableNameKey(vehicle, entry.targetId, consumableKey), entry.targetId),
        icon = component ~= nil
            and (component.icon ~= nil and (modDirectory .. component.icon)
                or (SERVICE_ICON_DIRECTORY .. "components/" .. entry.targetId .. ".dds"))
            or (SERVICE_ICON_DIRECTORY .. ADS_Consumables.getConsumableIcon(vehicle, entry.targetId)),
        workType = workTypeText,
        sizeBadge = ADS_Utils.getConsumableSizeBadge(vehicle, entry.targetId),
        tierBadge = entry.targetId ~= "implementChainLubrication" and ADS_Utils.getTierBadge(
            component ~= nil and "component" or "consumable",
            entry.optionTwo,
            entry.targetId) or nil,
        price = g_i18n:formatMoney(tonumber(entry.price) or 0,
            entry.targetId == "implementChainLubrication" and (tonumber(entry.price) or 0) > 0 and 2 or 0, true),
        noExpand = true
    }
end
-- The fleet menu names planned works and weak spots the same way.
M.buildWorkRow = buildWorkRow

-- An inspection is a work of the visit too: it names its depth and its price.
-- The hidden initialization record is no work.
local function buildInspectionRow(entry)
    local isInspection = entry.procedureType == ADS_Maintenance.PROCEDURE_TYPES.INSPECTION
        or entry.procedureType == nil and entry.type == AdvancedDamageSystem.STATUS.INSPECTION
    if not isInspection or not isLogEntryVisible(entry) then return nil end
    local isKnownDepth = AdvancedDamageSystem.INSPECTION_TYPES ~= nil
        and ADS_Utils.getNameByValue(AdvancedDamageSystem.INSPECTION_TYPES, entry.optionOne) ~= nil
    return {
        name = getText("ads_log_type_inspection", "Inspection"),
        icon = WORKSHOP_ICON_DIRECTORY .. "workshop_log_inspection.dds",
        workType = isKnownDepth and getText(entry.optionOne, "") or "",
        price = g_i18n:formatMoney(tonumber(entry.price) or 0, 0, true),
        noExpand = true
    }
end

-- Works are derived from the log entries of the same work order; the per-procedure
-- fields (target, procedure type, part grade, price) are already persisted.
local function buildWorkSections(vehicle, entry)
    local recordKey = ADS_Maintenance.getLogRecordKey(entry)
    local spec = ADS_Maintenance.getVehicleSpec(vehicle)
    local entries = spec ~= nil and spec.maintenanceLog or {}
    local items, totalCost, hasChainOil = {}, 0, false
    local aggregate = {}
    local function addLineRow(line)
        items[#items + 1] = {
            name = getText(line.labelKey, line.id or line.kind or "-"),
            workType = "",
            price = ADS_Utils.formatSignedMoney(line.amount),
            icon = WORKSHOP_ICON_DIRECTORY .. ADS_Workshop.getPriceLineIcon(line),
            noExpand = true
        }
    end
    for _, candidate in ipairs(entries) do
        if ADS_Maintenance.getLogRecordKey(candidate) == recordKey then
            local row = buildWorkRow(vehicle, candidate) or buildInspectionRow(candidate)
            if row ~= nil then
                items[#items + 1] = row
                totalCost = totalCost + (tonumber(candidate.price) or 0)
                hasChainOil = hasChainOil or candidate.targetId == "implementChainLubrication"
                -- The quote adjustment lines of the procedure show as their
                -- own rows right under the work they belong to; aggregated
                -- lines (express service) follow all works as one row.
                for _, line in ipairs(ADS_Workshop.splitPriceLines(
                    candidate.priceLines, aggregate)) do
                    addLineRow(line)
                end
            end
        end
    end
    for _, line in ipairs(ADS_Workshop.getAggregatedPriceLines(aggregate)) do
        addLineRow(line)
    end
    if #items == 0 then return {} end
    -- The total closes the list as its last row, so it always follows the works.
    items[#items + 1] = {isTotal = true, noExpand = true, totalCost = totalCost}
    return {{
        id = "completedWorks",
        title = getText("ads_log_tab_completed_works", "Completed works"),
        items = items,
        totalCost = totalCost,
        hasChainOil = hasChainOil
    }}
end
-- ====================================================================
-- HISTORICAL VEHICLE CHARACTERISTICS
-- ====================================================================

local function getEffectValue(activeEffects, effectId)
    local effect = activeEffects[effectId]
    if type(effect) == "table" and type(effect.value) == "number" then
        return effect.value
    end
    return nil
end

local function isBooleanEffectActive(activeEffects, effectId)
    local effect = activeEffects[effectId]
    if effect == true then return true end
    if type(effect) ~= "table" then return false end
    return effect.value == true or effect.value == 1
end

local function clampUnitRatio(value)
    return math.max(math.min(tonumber(value) or 0, 1), 0)
end

local function getTransmissionEffectValue(activeEffects, effectId)
    local effect = activeEffects ~= nil and activeEffects[effectId] or nil
    if type(effect) == "table" and type(effect.value) == "number" then
        return effect.value
    end
    return nil
end

function M.resolveHistoricalEntry(vehicle, logEntry)
    if logEntry == nil then
        return nil
    end

    local reportEntry = ADS_Utils.deepCopy(logEntry)
    if reportEntry.isManualService == true then
        reportEntry.conditionData = nil
        reportEntry.inspectionSnapshot = nil
        reportEntry.inspectionLevel = nil
        return reportEntry
    end
    reportEntry.conditionData = reportEntry.conditionData or {}
    -- Tells a broken engine from a dead battery in the performance readings.
    -- The breakdown itself stays unnamed until an inspection confirms it.
    reportEntry.hasEngineStoppingBreakdown = ADS_VehiclePerformance ~= nil
        and ADS_VehiclePerformance.hasEngineStoppingBreakdown ~= nil
        and ADS_VehiclePerformance.hasEngineStoppingBreakdown(
            reportEntry.conditionData.activeBreakdowns)
    -- Performance callers may pass a prepared snapshot without a log receipt.
    if logEntry.type == nil and logEntry.procedureType == nil
        and (logEntry.inspectionSnapshot == nil or logEntry.inspectionSnapshot == "") then
        return reportEntry
    end
    -- Internal snapshots also contain unmeasured values. Only the shared
    -- confirmation rules decide what this visit actually revealed.
    local confirmedData = ADS_Maintenance.getConfirmedLogData(vehicle, logEntry)
    reportEntry.confirmedData = confirmedData
    reportEntry.inspectionLevel = confirmedData.level
    reportEntry.conditionData.condition = confirmedData.condition
    reportEntry.conditionData.service = confirmedData.service
    reportEntry.conditionData.activeBreakdowns = confirmedData.breakdowns or {}
    reportEntry.conditionData.consumables = confirmedData.consumables or {}
    reportEntry.conditionData.components = confirmedData.components or {}
    local battery = reportEntry.conditionData.consumables.battery
    -- Older inspections stored battery readings only in the scalar fields.
    -- Fall back to that inspection's values, never a later work snapshot.
    local inspectionData = confirmedData.level >= ADS_Maintenance.INSPECTION_LEVELS.BREAKDOWNS
        and confirmedData.latestInspection.entry.conditionData or nil
    reportEntry.conditionData.batterySoc = battery ~= nil and battery.charge
        or (inspectionData ~= nil and inspectionData.batterySoc or nil)
    reportEntry.conditionData.batteryHealth = battery ~= nil and battery.health
        or (inspectionData ~= nil and inspectionData.batteryHealth or nil)
    local inspection = confirmedData.latestInspection
    local snapshot = inspection ~= nil and inspection.snapshot or nil
    if snapshot ~= nil and snapshot.scope ~= nil then
        if snapshot.performanceMeasured then
            -- Keep the battery tier for the performance block without
            -- confirming a separate consumable inspection.
            local capturedConsumables = inspectionData ~= nil and inspectionData.consumables or nil
            reportEntry.performanceBattery = capturedConsumables ~= nil and capturedConsumables.battery or nil
        else
            reportEntry.conditionData.activeEffects = nil
            reportEntry.conditionData.activeIndicators = {}
            if battery == nil then
                reportEntry.conditionData.batterySoc = nil
                reportEntry.conditionData.batteryHealth = nil
            end
        end
    end
    return reportEntry
end

-- Shared presentation of the performance snapshot entries. The maintenance
-- log and the workshop overview both read the same labels, descriptions and
-- icons from here.
local VEHICLE_SPEC_PRESENTATIONS = {
    ads_report_system_condition_power = {
        labelKey = "ads_log_spec_title_power",
        descriptionKey = "ads_log_spec_desc_power",
        icon = "workshop_performance_engine_power.dds"
    },
    ads_report_system_condition_brakes = {
        descriptionKey = "ads_log_spec_desc_brakes",
        icon = "workshop_performance_brakes.dds"
    },
    ads_report_system_condition_steering = {
        descriptionKey = "ads_log_spec_desc_steering",
        icon = "workshop_performance_steering.dds"
    },
    ads_report_system_condition_transmission = {
        descriptionKey = "ads_log_spec_desc_transmission",
        icon = "workshop_performance_transmission.dds"
    },
    ads_report_system_condition_harvest = {
        descriptionKey = "ads_log_spec_desc_harvest",
        icon = "workshop_performance_harvest.dds"
    },
    ads_report_system_condition_cooling = {
        descriptionKey = "ads_log_spec_desc_cooling",
        icon = "workshop_performance_cooling.dds"
    },
    ads_report_system_condition_consumption = {
        descriptionKey = "ads_log_spec_desc_consumption",
        icon = "workshop_performance_fuel_consumption.dds"
    },
    ads_report_system_condition_harvest_speed = {
        descriptionKey = "ads_log_spec_desc_harvest_speed",
        icon = "workshop_performance_harvest_speed.dds"
    },
    ads_report_system_condition_pump_flow = {
        descriptionKey = "ads_log_spec_desc_pump_flow",
        icon = "workshop_performance_pump_flow.dds"
    },
    ads_report_system_condition_hydraulic_pressure = {
        descriptionKey = "ads_log_spec_desc_hydraulic_pressure",
        icon = "workshop_performance_hydraulic_pressure.dds"
    },
    ads_report_system_condition_hitch = {
        descriptionKey = "ads_log_spec_desc_hitch",
        icon = "workshop_performance_hitch.dds"
    },
    ads_report_system_condition_boom_hold = {
        descriptionKey = "ads_log_spec_desc_boom_hold",
        icon = "workshop_performance_boom_hold.dds"
    },
    ads_report_system_condition_boom_joints = {
        descriptionKey = "ads_log_spec_desc_boom_joints",
        icon = "workshop_performance_boom_joints.dds"
    },
    ads_report_system_condition_boom = {
        descriptionKey = "ads_log_spec_desc_boom",
        icon = "workshop_performance_boom.dds"
    },
    ads_report_vehicle_spec_max_alternator_current = {
        descriptionKey = "ads_log_spec_desc_alternator",
        icon = "workshop_performance_alternator_current.dds"
    },
    ads_report_system_condition_work_speed = {
        descriptionKey = "ads_log_spec_desc_work_speed",
        icon = "workshop_performance_work_speed.dds"
    },
    ads_report_system_condition_work_quality = {
        descriptionKey = "ads_log_spec_desc_work_quality",
        icon = "workshop_performance_work_quality.dds"
    },
    ads_report_system_condition_cut_quality = {
        descriptionKey = "ads_log_spec_desc_cut_quality",
        icon = "workshop_performance_cut_quality.dds"
    },
    ads_report_system_condition_pickup_quality = {
        descriptionKey = "ads_log_spec_desc_pickup_quality",
        icon = "workshop_performance_pickup_quality.dds"
    },
    ads_report_system_condition_header_hydraulics = {
        descriptionKey = "ads_log_spec_desc_header_hydraulics",
        icon = "workshop_performance_hydraulics.dds"
    },
    ads_report_system_condition_header_oil_leak = {
        descriptionKey = "ads_log_spec_desc_header_oil_leak",
        icon = "workshop_performance_fluid_leaks.dds"
    },
    ads_report_system_condition_sowing_quality = {
        descriptionKey = "ads_log_spec_desc_sowing_quality",
        icon = "workshop_performance_sowing_quality.dds"
    },
    ads_report_system_condition_seed_usage = {
        descriptionKey = "ads_log_spec_desc_seed_usage",
        icon = "workshop_performance_seed_usage.dds"
    },
    ads_report_system_condition_material_feed = {
        descriptionKey = "ads_log_spec_desc_material_feed",
        icon = "workshop_performance_material_feed.dds"
    },
    ads_report_system_condition_material_usage = {
        descriptionKey = "ads_log_spec_desc_material_usage",
        icon = "workshop_performance_seed_usage.dds"
    },
    ads_report_system_condition_draft = {
        descriptionKey = "ads_log_spec_desc_draft",
        icon = "workshop_performance_draft.dds"
    },
    ads_report_system_condition_side_pull = {
        descriptionKey = "ads_log_spec_desc_side_pull",
        icon = "workshop_performance_side_pull.dds"
    },
    ads_report_system_condition_implement_hydraulics = {
        descriptionKey = "ads_log_spec_desc_implement_hydraulics",
        icon = "workshop_performance_hydraulics.dds"
    },
    ads_report_system_condition_implement_oil_leak = {
        descriptionKey = "ads_log_spec_desc_implement_oil_leak",
        icon = "workshop_performance_fluid_leaks.dds"
    },
    ads_report_system_condition_lighting = {
        descriptionKey = "ads_log_spec_desc_lighting",
        icon = "workshop_performance_lighting.dds"
    },
    ads_report_vehicle_spec_battery_charge = {
        descriptionKey = "ads_log_spec_desc_battery_charge",
        icon = "workshop_performance_battery_charge.dds"
    },
    ads_report_vehicle_spec_battery_capacity = {
        descriptionKey = "ads_log_spec_desc_battery_health",
        icon = "workshop_performance_battery_capacity.dds"
    },
    ads_report_system_condition_max_speed = {
        descriptionKey = "ads_log_spec_desc_max_speed",
        icon = "workshop_performance_max_speed.dds"
    },
    ads_report_system_condition_pto = {
        descriptionKey = "ads_log_spec_desc_pto",
        icon = "workshop_performance_pto_torque.dds"
    },
    ads_report_system_condition_unloading = {
        descriptionKey = "ads_log_spec_desc_unloading",
        icon = "workshop_performance_unloading_speed.dds"
    },
    ads_report_system_condition_transmission_losses = {
        descriptionKey = "ads_log_spec_desc_transmission_losses",
        icon = "workshop_performance_transmission_loss.dds"
    },
    ads_report_system_condition_engine_stability = {
        descriptionKey = "ads_log_spec_desc_engine_stability",
        icon = "workshop_performance_engine_stability.dds"
    },
    ads_report_system_condition_starting = {
        descriptionKey = "ads_log_spec_desc_starting",
        icon = "workshop_performance_start_reliability.dds"
    },
    ads_report_system_condition_fluid_losses = {
        descriptionKey = "ads_log_spec_desc_fluid_losses",
        icon = "workshop_performance_fluid_leaks.dds"
    },
    ads_report_system_condition_available_gears = {
        descriptionKey = "ads_log_spec_desc_available_gears",
        icon = "workshop_performance_available_gears.dds"
    }
}

function M.getVehicleSpecPresentation(specKey)
    return VEHICLE_SPEC_PRESENTATIONS[specKey] or {}
end

-- Hides the readings the inspection depth did not reveal, colors the inverted
-- ones and puts the measured readings first. The readings of a mounted header
-- or loader were already hidden by the depth of its own inspection.
local function finishSpecs(data, knowledgeLevel, attachmentSpecs, attachmentGroup, carrier)
    if knowledgeLevel < ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS then
        for _, spec in ipairs(data) do
            local basicVisible = knowledgeLevel >= ADS_Maintenance.INSPECTION_LEVELS.CONSUMABLES
                or (knowledgeLevel >= ADS_Maintenance.INSPECTION_LEVELS.BREAKDOWNS and spec.consumableVisible == true)
            if not basicVisible
                or spec.stdVisible ~= true then
                spec.value, spec.ratio, spec.currentValue = nil, nil, nil
                spec.colorIndex = nil
            end
        end
    end
    if attachmentSpecs ~= nil then M.joinAttachmentSpecs(data, attachmentSpecs, attachmentGroup, carrier) end
    -- An inverted-scale reading is colored by its own value thresholds: green
    -- to `low`, yellow to `mid`, orange to `high` and red above. The index
    -- matches the five-step bar palette of the renderers: 1 red .. 5 green.
    local function getColorIndex(spec)
        if spec.inverted ~= true then
            return nil
        end
        local ratio = tonumber(spec.ratio) or tonumber(spec.value)
        if ratio == nil then
            return nil
        end
        -- The zone follows the rounded percent of the displayed text.
        local percent = math.floor(ratio * 100 + 0.5)
        if percent <= (tonumber(spec.low) or 105) then return 5 end
        if percent <= (tonumber(spec.mid) or 110) then return 3 end
        if percent <= (tonumber(spec.high) or 115) then return 2 end
        return 1
    end

    -- Whatever the chosen inspection depth displays leads the list, the
    -- unmeasured readings follow below it in their system order.
    local ordered, unmeasured = {}, {}
    for _, spec in ipairs(data) do
        spec.colorIndex = spec.colorIndex or getColorIndex(spec)
        local measured = spec.ratio ~= nil or spec.value ~= nil
            or spec.currentValue ~= nil
        local target = measured and ordered or unmeasured
        target[#target + 1] = spec
    end
    for _, spec in ipairs(unmeasured) do
        ordered[#ordered + 1] = spec
    end
    return ordered
end

-- A mounted header or front loader works as one machine with its carrier. Its
-- readings follow the carrier's ones of their group. The game applies the
-- stronger speed limit of a header and its combine and adds up their yield
-- losses, so both share one reading there. A loader leaks the carrier's oil,
-- which the carrier's own leak reading already includes.
function M.joinAttachmentSpecs(data, attachmentSpecs, group, carrier)
    local shared, position = {}, #data
    for index, spec in ipairs(data) do
        if spec.key == "ads_report_system_condition_harvest_speed"
            or spec.key == "ads_report_system_condition_harvest" then
            shared[spec.key] = spec
        end
        if spec.group == group then position = index end
    end
    for _, header in ipairs(attachmentSpecs) do
        local own = shared[header.key]
        if header.key == "ads_report_system_condition_implement_oil_leak" then
            -- Part of the carrier's leak reading, see addLoaderOilLoss.
        elseif own == nil then
            header.group, position = group, position + 1
            table.insert(data, position, header)
        elseif own.kind ~= "text" and own.value ~= nil then
            if header.key == "ads_report_system_condition_harvest" then
                if header.value ~= nil then
                    own.value = math.max(own.value + header.value - 1,
                        1 - ADS_VehiclePerformance.getHarvestYieldLossLimit(carrier))
                end
            elseif header.kind == "text" and header.ratio ~= nil then
                own.kind, own.textKey, own.ratio, own.value = "text", header.textKey, header.ratio, nil
            elseif header.ratio ~= nil then
                local ratio, isLimitedByHeader = math.min(own.value, header.ratio), header.ratio < own.value
                own.kind, own.ratio, own.value = "pair", ratio, nil
                own.currentValue, own.nominalValue = header.nominalValue * ratio, header.nominalValue
                own.unit = header.unit
                own.textKeys = isLimitedByHeader and {"ads_report_limited_by_header"} or nil
            end
        end
    end
end

-- Recorded effects of a carrier with the oil its mounted front loader loses
-- from the shared tank, once full diagnostics of the loader revealed it.
function M.addLoaderOilLoss(activeEffects, attachmentReport)
    local entry = attachmentReport ~= nil and attachmentReport.entry or nil
    if activeEffects == nil or entry == nil
        or (tonumber(entry.inspectionLevel) or 0) < ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS
        or not ADS_ImplementState.isTractorFrontLoader(attachmentReport.vehicle) then
        return activeEffects
    end
    local effectId = "HYDRAULIC_OIL_CONSUMPTION_MODIFIER"
    local loss = getEffectValue(entry.conditionData.activeEffects, effectId) or 0
    if loss <= 0 then return activeEffects end
    local combined = {}
    for id, effect in pairs(activeEffects) do combined[id] = effect end
    combined[effectId] = {value = (getEffectValue(activeEffects, effectId) or 0) + loss}
    return combined
end

-- The mounted header or loader with the log entry that holds its readings. One
-- without any record still lists its unmeasured readings.
function M.getAttachmentReport(header, entry)
    if header == nil then return nil end
    return {vehicle = header, entry = entry ~= nil and M.resolveHistoricalEntry(header, entry)
        or {conditionData = {}}}
end

-- Lifting speed, load holding and joints of a boom, for a machine's own arm and
-- a front loader alike. liftRatio replaces the boom's own share where the whole
-- circuit of the machine is known.
function M.addBoomSpecs(activeEffects, liftRatio, isMeasured, group, addJoinedTextSpec)
    local boom = ADS_Hydraulic.estimateBoomCondition(activeEffects)
    liftRatio = liftRatio or boom.liftRatio
    local function addBoomSpec(specKey, ratio, symptoms)
        local hasSymptom = #symptoms > 0
        addJoinedTextSpec(specKey, hasSymptom and symptoms or {"ads_report_state_optimal"},
            isMeasured and ratio or nil, group, hasSymptom)
    end
    addBoomSpec("ads_report_system_condition_boom", liftRatio,
        {liftRatio <= 0 and "ads_report_hydraulic_no_lift"
            or liftRatio < 0.995 and "ads_report_hydraulic_slow" or nil})
    addBoomSpec("ads_report_system_condition_boom_hold", boom.holdRatio,
        {boom.holdRatio < 1 and "ads_report_hydraulic_drift" or nil})
    local joints = {}
    if boom.isSeized then
        joints[1] = "ads_report_hydraulic_no_motion"
    else
        if boom.hasBacklash then joints[1] = "ads_report_boom_backlash" end
        if boom.isSticking then joints[#joints + 1] = "ads_report_boom_sticking" end
    end
    addBoomSpec("ads_report_system_condition_boom_joints", boom.jointRatio, joints)
end

-- Readings of a header. A combine shows them among its own while it carries one.
function M.addHeaderSpecs(vehicle, profile, activeEffects, nominalSpeedKph, isMeasured, add, addSymptomSpec, addWorkSpec)
    local GROUP_WORK, GROUP_HYDRAULICS = 1, 2
    local performance = ADS_Headers.estimatePerformance(profile, activeEffects)
    local function measured(value) return isMeasured and value or nil end
    if performance.isStopped and isMeasured then
        add({key = "ads_report_system_condition_harvest_speed", kind = "text",
            textKey = "ads_report_harvest_stopped", ratio = 0, stdVisible = false, group = GROUP_WORK})
    elseif nominalSpeedKph ~= nil and nominalSpeedKph > 0 and nominalSpeedKph < math.huge then
        local nominalSpeed, speedUnit = getSpeedReading(nominalSpeedKph)
        add({key = "ads_report_system_condition_harvest_speed", kind = "pair",
            currentValue = getSpeedReading(measured(nominalSpeedKph * performance.speedRatio)),
            nominalValue = nominalSpeed, ratio = measured(performance.speedRatio), unit = speedUnit,
            stdVisible = false, group = GROUP_WORK})
    end
    if profile.kind == "pickup" then
        addWorkSpec("ads_report_system_condition_pickup_quality", performance.cut,
            "ads_report_pickup_none", "ads_report_pickup_strip", "ads_report_pickup_gaps")
    else
        addWorkSpec("ads_report_system_condition_cut_quality", performance.cut,
            "ads_report_cut_none", "ads_report_cut_strip", "ads_report_cut_gaps")
    end
    -- Only the picking units of a corn header lose crop through wear.
    if profile.workComponentId == "headerCorn" then
        add({key = "ads_report_system_condition_harvest", kind = "ratio",
            value = measured(performance.yieldRatio), stdVisible = false, group = GROUP_WORK})
    end
    if vehicle.spec_AdvancedDamageSystemImplement.implementCapabilities.hasHydraulicCylinders == true then
        addSymptomSpec("ads_report_system_condition_header_hydraulics", performance.hydraulicRatio,
            {performance.hydraulicRatio <= 0 and "ads_report_hydraulic_no_motion"
                or performance.hydraulicRatio < 0.995 and "ads_report_hydraulic_slow" or nil}, GROUP_HYDRAULICS)
    end
    if profile.gearOilLiters ~= nil or ADS_Components.isApplicable(vehicle,
        ADS_Components.APPLICABILITY.IMPLEMENT_HYDRAULICS) == true then
        local leaks = {}
        if performance.hydraulicLoss > 0 then leaks[1] = "ads_report_header_leak_hydraulic" end
        if performance.gearLoss > 0 then leaks[#leaks + 1] = "ads_report_header_leak_gear" end
        addSymptomSpec("ads_report_system_condition_header_oil_leak",
            1 - math.max(performance.hydraulicLoss, performance.gearLoss), leaks, GROUP_HYDRAULICS)
    end
end

-- Readings of an implement. Headers and front loaders join their carrier's
-- readings while mounted. A tillage or sowing implement is always inspected on its own,
-- so they never join the tractor's readings. A front hopper delivers material to
-- a drill instead of sowing itself.
function M.addImplementSpecs(vehicle, activeEffects, isMeasured, add, addJoinedTextSpec)
    local caps = vehicle.spec_AdvancedDamageSystemImplement.implementCapabilities
    if caps == nil then return end
    if caps.isTractorFrontLoader == true then
        M.addBoomSpecs(activeEffects, nil, isMeasured, 1, addJoinedTextSpec)
        local loss = math.clamp((getEffectValue(activeEffects, "HYDRAULIC_OIL_CONSUMPTION_MODIFIER") or 0)
            * ADS_Config.CONSUMABLES.HYDRAULIC_OIL_BURN_RATE, 0, 1)
        addJoinedTextSpec("ads_report_system_condition_implement_oil_leak",
            {loss > 0 and "ads_report_implement_oil_leak" or "ads_report_state_optimal"},
            isMeasured and 1 - loss or nil, 1, loss > 0)
        return
    end
    local seeding = caps.seeding
    local hasSoilTools = caps.tillageProfile ~= nil
        and caps.tillageProfile ~= ADS_ImplementState.TILLAGE_PROFILES.NONE
    if caps.header == nil and seeding == nil and not hasSoilTools then return end
    local isHopper = seeding ~= nil and seeding.isFrontHopper == true
    local isDrill = seeding ~= nil and not isHopper and seeding.isCombined ~= true
    local GROUP_WORK, GROUP_HYDRAULICS = 1, 2
    local isApplicable, applicability = ADS_Components.isApplicable, ADS_Components.APPLICABILITY
    local performance = AdvancedDamageSystemImplement.estimatePerformance(activeEffects)
    local function measured(value) return isMeasured and value or nil end
    local function addSymptomSpec(specKey, ratio, symptoms, group)
        local hasSymptom = #symptoms > 0
        addJoinedTextSpec(specKey, hasSymptom and symptoms or {"ads_report_state_optimal"},
            measured(ratio), group, hasSymptom)
    end

    local function addWorkSpec(specKey, work, noneKey, stripKey, gapsKey)
        local symptoms = {}
        if work.workedShare <= 0 then
            symptoms[1] = noneKey
        else
            if work.hasStrip then symptoms[#symptoms + 1] = stripKey end
            if work.hasGaps and gapsKey ~= symptoms[1] then symptoms[#symptoms + 1] = gapsKey end
        end
        addSymptomSpec(specKey, work.workedShare, symptoms, GROUP_WORK)
    end

    local nominalSpeedKph = tonumber(vehicle.getRawSpeedLimit ~= nil and vehicle:getRawSpeedLimit()
        or vehicle.speedLimit)
    if caps.header ~= nil then
        return M.addHeaderSpecs(vehicle, caps.header, activeEffects, nominalSpeedKph, isMeasured,
            add, addSymptomSpec, addWorkSpec)
    end
    if nominalSpeedKph ~= nil and nominalSpeedKph > 0 and nominalSpeedKph < math.huge then
        local nominalSpeed, speedUnit = getSpeedReading(nominalSpeedKph)
        add({key = "ads_report_system_condition_work_speed", kind = "pair",
            currentValue = getSpeedReading(measured(nominalSpeedKph * performance.workSpeedRatio)),
            nominalValue = nominalSpeed, ratio = measured(performance.workSpeedRatio), unit = speedUnit,
            stdVisible = true, group = GROUP_WORK})
    end

    -- The soil tools of a drill stop together with its sowing.
    if hasSoilTools and not isDrill then
        addWorkSpec("ads_report_system_condition_work_quality", performance.soilWork,
            "ads_report_work_none", "ads_report_work_strip", "ads_report_work_gaps")
    end
    if isHopper then
        addWorkSpec("ads_report_system_condition_material_feed", performance.sowing,
            "ads_report_feed_none", "ads_report_feed_gaps", "ads_report_feed_gaps")
    elseif seeding ~= nil then
        addWorkSpec("ads_report_system_condition_sowing_quality", performance.sowing,
            "ads_report_sowing_none", "ads_report_sowing_strip", "ads_report_sowing_gaps")
    end
    if isApplicable(vehicle, applicability.SEED_METER) == true
        or isApplicable(vehicle, applicability.SEED_DISTRIBUTION) == true then
        add({key = isHopper and "ads_report_system_condition_material_usage"
                or "ads_report_system_condition_seed_usage", kind = "ratio",
            value = measured(performance.seedUsageRatio), stdVisible = false,
            inverted = true, ideal = 100, barMax = 300, low = 105, mid = 130, high = 160, group = GROUP_WORK})
    end
    -- Without a packer or a shaft-driven fan a hopper adds no draft of its own.
    if not isHopper or hasSoilTools or seeding.fanDrive == "mechanical" then
        add({key = "ads_report_system_condition_draft", kind = "ratio",
            value = measured(performance.draftRatio), stdVisible = false,
            inverted = true, ideal = 100, barMax = 250, low = 105, mid = 130, high = 160, group = GROUP_WORK})
    end
    -- A roller or a hopper has no working tool that could pull it aside.
    if isDrill or not isHopper and isApplicable(vehicle, applicability.IMPLEMENT_ROLLER) ~= true then
        addSymptomSpec("ads_report_system_condition_side_pull", 1 - performance.sidePull,
            performance.sidePull > 0 and {"ads_report_side_pull"} or {}, GROUP_WORK)
    end

    if isApplicable(vehicle, applicability.IMPLEMENT_HYDRAULICS) == true then
        -- The lines of a drill or hopper may only feed its fan and meter motors.
        if seeding == nil or caps.hasHydraulicCylinders == true then
            local hydraulicTextKey = performance.hydraulicRatio <= 0 and "ads_report_hydraulic_no_motion"
                or performance.hydraulicRatio < 0.995 and "ads_report_hydraulic_slow" or nil
            addSymptomSpec("ads_report_system_condition_implement_hydraulics", performance.hydraulicRatio,
                {hydraulicTextKey}, GROUP_HYDRAULICS)
        end
        addSymptomSpec("ads_report_system_condition_implement_oil_leak", 1 - performance.oilLoss,
            performance.oilLoss > 0 and {"ads_report_implement_oil_leak"} or {}, GROUP_HYDRAULICS)
    end
end

-- attachmentReport adds the readings of the header or loader mounted at that time.
function M.buildHistoricalVehicleSpecs(vehicle, reportEntry, strictHistorical, attachmentReport)
    local data = {}
    local conditionData = reportEntry ~= nil and reportEntry.conditionData or {}
    local activeEffects = conditionData.activeEffects or {}
    local hasEffectSnapshot = conditionData.activeEffects ~= nil
    local reportComponents = conditionData.components or {}
    -- Consumable readings already confirmed by a visual inspection can be
    -- shown here too. Vehicle performance retains its own standard/full gates.
    -- Older callers without field confirmations retain the snapshot fallback;
    -- work receipts with confirmations never imply a full diagnostic.
    local knowledgeLevel = math.floor(tonumber(reportEntry ~= nil
        and reportEntry.inspectionLevel) or 0)
    if knowledgeLevel <= 0 and (reportEntry == nil or reportEntry.confirmedData == nil)
        and next(reportComponents) ~= nil then
        knowledgeLevel = ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS
    end
    local function add(spec) data[#data + 1] = spec end
    local function effectRatio(effectId)
        local value = effectId ~= nil and getEffectValue(activeEffects, effectId) or nil
        if value == nil and strictHistorical and not hasEffectSnapshot then return nil end
        return 1 + (value or 0)
    end
    local function addTextSpec(specKey, textKey, ratio, group)
        add({key = specKey, kind = "text", textKey = textKey,
            ratio = ratio ~= nil and clampUnitRatio(ratio) or nil,
            stdVisible = false, group = group})
    end
    -- needsAttention keeps a symptom that leaves the bar full from reading green.
    local function addJoinedTextSpec(specKey, textKeys, ratio, group, needsAttention)
        add({key = specKey, kind = "text", textKeys = textKeys,
            textKey = textKeys[1],
            ratio = ratio ~= nil and clampUnitRatio(ratio) or nil,
            colorIndex = needsAttention and ratio ~= nil and ratio > 0.80 and 3 or nil,
            stdVisible = false, group = group})
    end

    if vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement ~= nil then
        M.addImplementSpecs(vehicle, activeEffects, not strictHistorical or hasEffectSnapshot,
            add, addJoinedTextSpec)
        return finishSpecs(data, knowledgeLevel)
    end

    -- The readings follow the vehicle's systems one after another and every
    -- spec declares its system, so the values of one component stay together
    -- in the single log column and in the two-column overview alike.
    local GROUP_ENGINE = 1
    local GROUP_TRANSMISSION = 2
    local GROUP_CHASSIS = 3
    local GROUP_HYDRAULICS = 4
    local GROUP_WORK_SYSTEMS = 5
    local GROUP_COOLING = 6
    local GROUP_ELECTRICAL = 7

    local motor = vehicle:getMotor()
    local peakPowerHp = ((motor ~= nil and motor.peakMotorPower) or 0) * 1.36

    -- Both stay false without a performance measurement: the snapshot is empty.
    local isEngineStartBlocked = isBooleanEffectActive(activeEffects, "ENGINE_FAILURE")
    local isEngineFailed = isEngineStartBlocked and reportEntry.hasEngineStoppingBreakdown == true

    local powerRatio = nil
    if isEngineFailed then
        powerRatio = 0
    elseif not strictHistorical or hasEffectSnapshot then
        powerRatio = ADS_VehiclePerformance ~= nil
            and ADS_VehiclePerformance.estimateEnginePowerRatio ~= nil
            and ADS_VehiclePerformance.estimateEnginePowerRatio(activeEffects)
            or effectRatio("ENGINE_TORQUE_MODIFIER")
    end
    add({key = "ads_report_system_condition_power", kind = "pair",
        currentValue = powerRatio ~= nil and math.max(peakPowerHp * powerRatio, 0) or nil,
        nominalValue = peakPowerHp, ratio = powerRatio, unit = getText("ads_unit_horsepower", "hp"),
        stdVisible = true, group = GROUP_ENGINE})
    -- An inverted scale in percent of the nominal: `ideal` fills the bar,
    -- `barMax` empties it, and `low`/`mid`/`high` are the green, yellow and
    -- orange color thresholds of the value.
    add({key = "ads_report_system_condition_consumption", kind = "ratio",
        value = effectRatio("FUEL_CONSUMPTION_MODIFIER"), stdVisible = false,
        inverted = true, ideal = 100, barMax = 150, low = 105, mid = 110, high = 115,
        group = GROUP_ENGINE})

    -- The most severe active symptom names the state and brings its own fixed
    -- bar step: failed engine and seizure risk 0%, stalling 25%, limp mode 40%,
    -- hesitation 50% and hunting idle 75%. The effect strength itself does not
    -- scale the reading.
    local ENGINE_STABILITY_EFFECTS = {
        {"ENGINE_SEIZURE_CHANCE", "ads_report_engine_seizure", 0},
        {"ENGINE_STALLS_CHANCE", "ads_report_engine_stalls", 0.25},
        {"ENGINE_LIMP_EFFECT", "ads_report_engine_limp_mode", 0.4},
        {"ENGINE_HESITATION_CHANCE", "ads_report_engine_hesitation", 0.5},
        {"IDLE_HUNTING_EFFECT", "ads_report_engine_idle_hunting", 0.75}
    }
    local stabilityTextKey, stabilityRatio = nil, nil
    if isEngineFailed then
        stabilityTextKey, stabilityRatio = "ads_report_engine_failed", 0
    end
    for _, effect in ipairs(ENGINE_STABILITY_EFFECTS) do
        if stabilityTextKey ~= nil then break end
        if getEffectValue(activeEffects, effect[1]) ~= nil then
            stabilityTextKey = effect[2]
            stabilityRatio = effect[3]
        end
    end
    if stabilityTextKey == nil then
        stabilityTextKey = "ads_report_state_optimal"
        stabilityRatio = strictHistorical and not hasEffectSnapshot and nil or 1
    end
    addTextSpec("ads_report_system_condition_engine_stability", stabilityTextKey,
        stabilityRatio, GROUP_ENGINE)

    -- The hard-start effect carries the added crank delay in seconds and reads
    -- through a ten-second window. A zero-delay entry (the cold-engine marker)
    -- is not a hard start. A faulty starter reads by the worse of that delay
    -- and its chance of not engaging. Worn or failed glow plugs (or the intake
    -- heater) are named beside it: they only show on a cold engine, so the bar
    -- takes the preheating they still provide.
    local startingTextKey, startingRatio = nil, nil
    local hardStart = getEffectValue(activeEffects, "ENGINE_HARD_START_MODIFIER") or 0
    local hardStartRatio = 1 - math.clamp(hardStart / 10, 0, 1)
    local starterFault = getEffectValue(activeEffects, "STARTER_ENGAGEMENT_FAILURE_EFFECT")
    if isEngineStartBlocked
        or isBooleanEffectActive(activeEffects, "STARTER_FULL_FAILURE_EFFECT") then
        startingTextKey, startingRatio = "ads_report_starting_failed", 0
    elseif starterFault ~= nil then
        startingTextKey = "ads_report_starting_starter_fault"
        startingRatio = math.min(1 - starterFault, hardStartRatio)
    elseif hardStart > 0 then
        startingTextKey, startingRatio = "ads_report_starting_hard", hardStartRatio
    end
    local startingTextKeys = {startingTextKey}
    local preheatLoss = getEffectValue(activeEffects, "GLOW_PLUG_HEAT_LOSS") or 0
    local hasWeakPreheat = preheatLoss > 0 and startingRatio ~= 0
    if hasWeakPreheat then
        startingTextKeys[#startingTextKeys + 1] = "ads_report_starting_weak_preheat"
        startingRatio = math.min(startingRatio or 1, 1 - preheatLoss)
    end
    if #startingTextKeys == 0 then
        startingTextKeys[1] = "ads_report_state_optimal"
        if not strictHistorical or hasEffectSnapshot then startingRatio = 1 end
    end
    addJoinedTextSpec("ads_report_system_condition_starting", startingTextKeys,
        startingRatio, GROUP_ENGINE, hasWeakPreheat)

    -- Incidents given as a mean time between them, in minutes, read below 100%
    -- from the first one: 12 min 92%, 3 min 75%, 1 min 50%.
    local function getIncidentRatio(minutes) return minutes / (minutes + 1) end
    local transmissionEffects = {
        {"CLUTCH_SLIP_EFFECT", "ads_report_transmission_slipping", function(value) return 1 - value end},
        {"GEAR_SHIFT_FAILURE_CHANCE", "ads_report_transmission_shifting_impaired", function(value) return 1 - value end},
        {"GEAR_REJECTION_CHANCE", "ads_report_transmission_gear_rejection", function(value) return value / 20 end},
        {"TRANSMISSION_ENGAGEMENT_LAG_AND_HARSH_EFFECT", "ads_report_transmission_shift_delay", function(value) return 1 - value end},
        {"CVT_SLIP_EFFECT", "ads_report_transmission_cvt_slipping", function(value) return 1 - value end},
        {"CVT_MAX_RATIO_MODIFIER", "ads_report_transmission_cvt_ratio_limited", function(value) return 1 - value end},
        {"CVT_PRESSURE_DROP_CHANCE", "ads_report_transmission_cvt_pressure_instability", getIncidentRatio},
        {"DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT", "ads_report_transmission_drive_interruption", getIncidentRatio}
    }
    -- The lowest normalized health ratio is the symptom the driver notices;
    -- equal symptoms keep this stable, player-facing order.
    local transmissionTextKey, transmissionRatio = nil, nil
    for _, effect in ipairs(transmissionEffects) do
        local value = getTransmissionEffectValue(activeEffects, effect[1])
        if value ~= nil then
            local ratio = clampUnitRatio(effect[3](value))
            if ratio < 1 and (transmissionRatio == nil or ratio < transmissionRatio) then
                transmissionTextKey, transmissionRatio = effect[2], ratio
            end
        end
    end
    if transmissionTextKey == nil then
        transmissionTextKey = "ads_report_state_optimal"
        if not strictHistorical or hasEffectSnapshot then
            transmissionRatio = 1
        end
    end
    addTextSpec("ads_report_system_condition_transmission", transmissionTextKey,
        transmissionRatio, GROUP_TRANSMISSION)

    -- Selectable stages are counted like the gear-stage effect counts them:
    -- the forward list plus the reverse list, where a gearbox without a
    -- separate reverse list blocks its forward stages in reverse as well.
    -- Working ranges repeat the lists, so they multiply the counts.
    local getGearStageEffectSupport = ADS_VehiclePerformance ~= nil
        and ADS_VehiclePerformance.getGearStageEffectSupport or nil
    local gearStageEffectSupported = getGearStageEffectSupport ~= nil
        and getGearStageEffectSupport(vehicle, motor) == true
    if gearStageEffectSupported then
        local forwardGearCount = type(motor.forwardGears) == "table"
            and #motor.forwardGears or 0
        local reverseGearCount = type(motor.backwardGears) == "table"
            and #motor.backwardGears or 0
        if reverseGearCount == 0 then
            reverseGearCount = forwardGearCount
        end
        local forwardRanges, reverseRanges = 1, 1
        if ADS_VehiclePerformance.getGearRangeCounts ~= nil then
            forwardRanges, reverseRanges = ADS_VehiclePerformance.getGearRangeCounts(motor)
        end
        local totalGearCount = forwardGearCount * forwardRanges + reverseGearCount * reverseRanges
        local gearAvailable, gearRatio = nil, nil
        local getUnavailableGearStages = ADS_VehiclePerformance ~= nil
            and ADS_VehiclePerformance.getUnavailableGearStages or nil
        local unavailableValue = getEffectValue(activeEffects, "GEAR_STAGE_UNAVAILABLE_EFFECT")
        if getUnavailableGearStages ~= nil then
            if unavailableValue ~= nil then
                local blocked = #getUnavailableGearStages(forwardGearCount, unavailableValue) * forwardRanges
                    + #getUnavailableGearStages(reverseGearCount, unavailableValue) * reverseRanges
                gearAvailable = math.max(totalGearCount - blocked, 0)
                gearRatio = gearAvailable / totalGearCount
            elseif not strictHistorical or hasEffectSnapshot then
                gearAvailable, gearRatio = totalGearCount, 1
            end
        end
        add({key = "ads_report_system_condition_available_gears", kind = "pair",
            currentValue = gearAvailable,
            nominalValue = totalGearCount, ratio = gearRatio,
            stdVisible = false, group = GROUP_TRANSMISSION})
    end

    -- Historical effects estimate the maximum loss because the recorded
    -- snapshot does not include the live speed and load factors.
    local transferLoss = nil
    if not strictHistorical or hasEffectSnapshot then
        local estimateLoss = ADS_VehiclePerformance ~= nil
            and ADS_VehiclePerformance.estimateMaximumTransmissionLoss or nil
        if estimateLoss ~= nil then
            transferLoss = estimateLoss(activeEffects)
        end
    end
    add({key = "ads_report_system_condition_transmission_losses", kind = "ratio",
        value = transferLoss, stdVisible = false,
        inverted = true, ideal = 0, barMax = 100,
        low = 5, mid = 15, high = 30, group = GROUP_TRANSMISSION})

    add({key = "ads_report_system_condition_brakes", kind = "ratio",
        value = effectRatio("BRAKE_FORCE_MODIFIER"), stdVisible = true, group = GROUP_CHASSIS})
    -- The bar represents steering response only. Static bias is a separate
    -- driver-visible symptom and must not reduce the response reading. A main
    -- pump that no longer covers the steering flow makes the wheel heavy and slow.
    local steeringSensitivity = getEffectValue(activeEffects, "STEERING_SENSITIVITY_MODIFIER")
    local steeringBias = getEffectValue(activeEffects, "STEERING_STATIC_BIAS_EFFECT")
    local hasReducedSensitivity = (tonumber(steeringSensitivity) or 0) > 0
    local hasSteeringPull = (tonumber(steeringBias) or 0) > 0
    local steeringTextKey = "ads_report_state_optimal"
    if hasReducedSensitivity and hasSteeringPull then
        steeringTextKey = "ads_report_steering_sensitivity_reduced_and_pull"
    elseif hasReducedSensitivity then
        steeringTextKey = "ads_report_steering_sensitivity_reduced"
    elseif hasSteeringPull then
        steeringTextKey = "ads_report_steering_pull"
    end
    local steeringResponse = nil
    if steeringSensitivity ~= nil then
        steeringResponse = 1 - math.clamp(tonumber(steeringSensitivity) or 0, 0, 1)
    elseif not strictHistorical or hasEffectSnapshot then
        steeringResponse = 1
    end
    local steeringTextKeys = {steeringTextKey}
    local steeringRate = steeringResponse ~= nil and ADS_Hydraulic ~= nil
        and ADS_Hydraulic.estimateSteeringRateRatio ~= nil
        and ADS_Hydraulic.estimateSteeringRateRatio(vehicle, activeEffects) or 1
    if steeringRate < 1 then
        steeringResponse = math.min(steeringResponse, steeringRate)
        if steeringTextKey == "ads_report_state_optimal" then steeringTextKeys = {} end
        table.insert(steeringTextKeys, 1, "ads_report_steering_heavy")
    end
    addJoinedTextSpec("ads_report_system_condition_steering", steeringTextKeys,
        steeringResponse, GROUP_CHASSIS)

    -- The estimate applies the recorded transmission tuning lift before the
    -- recorded fractional speed reduction, matching the runtime order, and then
    -- the limits of a damaged driveline. A locked wheel drags at any speed, so it
    -- is named beside the value and turns the bar red.
    local nominalSpeedMps = type(motor) == "table"
        and tonumber(motor.maxForwardSpeedOrigin or motor.maxForwardSpeed) or nil
    if nominalSpeedMps ~= nil and nominalSpeedMps > 0 then
        local estimatedSpeedMps = nil
        if not strictHistorical or hasEffectSnapshot then
            local estimateMaximumSpeed = ADS_VehiclePerformance ~= nil
                and ADS_VehiclePerformance.estimateMaximumSpeed or nil
            if estimateMaximumSpeed ~= nil then
                estimatedSpeedMps = isEngineFailed and 0
                    or estimateMaximumSpeed(nominalSpeedMps, activeEffects, vehicle)
            end
        end
        local isWheelSeized = (getEffectValue(activeEffects, "WHEEL_SEIZURE_EFFECT") or 0) > 0
        local nominalSpeed, speedUnit = getSpeedReading(nominalSpeedMps * 3.6)
        local speedRatio = estimatedSpeedMps ~= nil
            and estimatedSpeedMps / nominalSpeedMps or nil
        add({key = "ads_report_system_condition_max_speed", kind = "pair",
            currentValue = getSpeedReading(estimatedSpeedMps ~= nil and estimatedSpeedMps * 3.6 or nil),
            nominalValue = nominalSpeed, ratio = speedRatio, unit = speedUnit,
            textKeys = isWheelSeized and {"ads_report_wheel_seized"} or nil,
            colorIndex = isWheelSeized and 1 or nil,
            stdVisible = true, group = GROUP_CHASSIS})
    end

    if ADS_Components.hasComponent(vehicle, "mainHydraulicPump") then
        -- The hydraulic circuit solves the recorded effects itself: what the
        -- pump delivers, the pressure (lifting capacity) and how fast the
        -- machine's own hitch and boom lift. Symptoms that do not slow the
        -- lift, such as drift, are named beside the bar.
        local estimateWorkPerformance = ADS_Hydraulic ~= nil
            and ADS_Hydraulic.estimateWorkPerformance or nil
        local hydraulics = estimateWorkPerformance ~= nil
            and estimateWorkPerformance(vehicle, activeEffects) or nil
        local isMeasured = not strictHistorical or hasEffectSnapshot
        local function addHydraulicPair(specKey, nominal, ratio, unit, unitKind)
            ratio = isMeasured and ratio or nil
            add({key = specKey, kind = "pair", currentValue = ratio ~= nil and nominal * ratio or nil,
                nominalValue = nominal, ratio = ratio, unit = unit, unitKind = unitKind,
                stdVisible = false, group = GROUP_HYDRAULICS})
        end
        local function addLiftSpec(specKey, ratio, symptoms)
            local textKeys = {}
            if ratio <= 0 then
                textKeys[1] = "ads_report_hydraulic_no_lift"
            elseif ratio < 0.995 then
                textKeys[1] = "ads_report_hydraulic_slow"
            end
            for _, symptom in ipairs(symptoms) do
                if (tonumber(getEffectValue(activeEffects, symptom[1])) or 0) > 0 then
                    textKeys[#textKeys + 1] = symptom[2]
                end
            end
            local hasSymptom = #textKeys > 0
            if not hasSymptom then textKeys[1] = "ads_report_state_optimal" end
            addJoinedTextSpec(specKey, textKeys, isMeasured and ratio or nil, GROUP_HYDRAULICS,
                hasSymptom)
        end
        if hydraulics ~= nil then
            addHydraulicPair("ads_report_system_condition_pump_flow", hydraulics.nominalFlow,
                hydraulics.flowRatio, getText("ads_vs_unit_lpm", "l/min"), "l/min")
            addHydraulicPair("ads_report_system_condition_hydraulic_pressure", hydraulics.nominalPressure,
                hydraulics.pressureRatio, getText("ads_vs_unit_bar", "bar"), "bar")
            if hydraulics.hitchRatio ~= nil then
                addLiftSpec("ads_report_system_condition_hitch", hydraulics.hitchRatio, {
                    {"HYDRAULIC_HOLD_DRIFT_EFFECT", "ads_report_hydraulic_drift"}
                })
            end
            if hydraulics.boomRatio ~= nil then
                M.addBoomSpecs(activeEffects, hydraulics.boomRatio, isMeasured, GROUP_HYDRAULICS, addJoinedTextSpec)
            end
        end
    end
    if ADS_Components.isApplicable(vehicle, ADS_Components.APPLICABILITY.PTO) == true then
        local ptoTransfer = getEffectValue(activeEffects, "PTO_TORQUE_TRANSFER_MODIFIER")
        local ptoRatio = nil
        if ptoTransfer ~= nil then
            ptoRatio = math.clamp(1 + ptoTransfer, 0, 1)
        elseif not strictHistorical or hasEffectSnapshot then
            ptoRatio = 1
        end
        local hasReducedPtoTransfer = ptoTransfer ~= nil and ptoTransfer < 0
        local ptoDisengageChance = getEffectValue(activeEffects, "PTO_AUTO_DISENGAGE_CHANCE")
        local hasPtoDisengagement = ptoDisengageChance ~= nil and ptoDisengageChance > 0
        local ptoTextKey = "ads_report_state_optimal"
        if isBooleanEffectActive(activeEffects, "PTO_FAILURE") then
            ptoTextKey, ptoRatio = "ads_report_pto_failed", 0
        elseif hasReducedPtoTransfer and hasPtoDisengagement then
            ptoTextKey = "ads_report_pto_reduced_and_disengagement"
        elseif hasReducedPtoTransfer then
            ptoTextKey = "ads_report_pto_reduced_transfer"
        elseif hasPtoDisengagement then
            ptoTextKey = "ads_report_pto_disengagement"
        end
        -- The value is the mean time between disengagements in minutes.
        if hasPtoDisengagement and ptoRatio ~= nil then
            ptoRatio = math.min(ptoRatio, getIncidentRatio(ptoDisengageChance))
        end
        addTextSpec("ads_report_system_condition_pto", ptoTextKey,
            ptoRatio, GROUP_HYDRAULICS)
    end

    if AdvancedDamageSystem.getVehicleCapability(vehicle, "hasHarvestProcessingSystem") then
        -- A stopped machine harvests nothing, whatever its recorded losses.
        local isHarvestStopped = isBooleanEffectActive(activeEffects, "HARVEST_PROCESSING_FAILURE")
        local function addHarvestSpec(specKey, effectId)
            if isHarvestStopped then
                addTextSpec(specKey, "ads_report_harvest_stopped", 0, GROUP_WORK_SYSTEMS)
            else
                add({key = specKey, kind = "ratio", value = effectRatio(effectId),
                    stdVisible = false, group = GROUP_WORK_SYSTEMS})
            end
        end
        addHarvestSpec("ads_report_system_condition_harvest_speed", "HARVEST_WORK_SPEED_MODIFIER")
        -- Only machines that thresh or fill an own hopper can lose yield.
        if ADS_Components.isApplicable(vehicle, ADS_Components.APPLICABILITY.THRESHING_HARVESTER) == true
            or ADS_Components.isApplicable(vehicle, ADS_Components.APPLICABILITY.FINITE_HARVEST_HOPPER) == true then
            addHarvestSpec("ads_report_system_condition_harvest", "YIELD_REDUCTION_MODIFIER")
        end
    end
    -- Every way a harvester hands its crop over: auger, conveyor, spout, tipping
    -- hopper or cotton module. A spout or a direct conveyor only stops; its wear
    -- slows the harvest itself.
    local UNLOADING_MECHANISMS = {
        {"HARVEST_AUGER", "UNLOADING_SPEED_MODIFIER", "UNLOADING_AUGER_FAILURE"},
        {"HARVEST_CONVEYOR", "UNLOADING_SPEED_MODIFIER", "HARVEST_CONVEYOR_FAILURE"},
        {"FORAGE_DISCHARGE", nil, "FORAGE_DISCHARGE_FAILURE"},
        {"HARVEST_TIPPER", "HARVEST_TIPPER_SPEED_MODIFIER", "HARVEST_TIPPER_FAILURE"},
        {"COTTON_MODULE", "COTTON_MODULE_UNLOADING_SPEED_MODIFIER", "COTTON_MODULE_UNLOADING_FAILURE"}
    }
    for _, mechanism in ipairs(UNLOADING_MECHANISMS) do
        if ADS_Components.isApplicable(vehicle, ADS_Components.APPLICABILITY[mechanism[1]]) == true then
            if isBooleanEffectActive(activeEffects, mechanism[3]) then
                addTextSpec("ads_report_system_condition_unloading",
                    "ads_report_unloading_failed", 0, GROUP_WORK_SYSTEMS)
            else
                add({key = "ads_report_system_condition_unloading", kind = "ratio",
                    value = effectRatio(mechanism[2]), stdVisible = false,
                    group = GROUP_WORK_SYSTEMS})
            end
            break
        end
    end

    local coolingRatio = nil
    if not strictHistorical or hasEffectSnapshot then
        local estimateMaximumCooling = ADS_Thermal ~= nil
            and ADS_Thermal.estimateMaximumCooling or nil
        if estimateMaximumCooling ~= nil then
            coolingRatio = estimateMaximumCooling(activeEffects)
        end
    end
    local coolingTextKeys = {}
    local thermostatStuck = getEffectValue(activeEffects, "THERMOSTAT_STUCK_EFFECT")
    local maximumOpening = getEffectValue(activeEffects, "THERMOSTAT_MAX_OPENING_LIMIT")
    local minimumOpening = getEffectValue(activeEffects, "THERMOSTAT_MIN_OPENING_LIMIT")
    local fanDrive = getEffectValue(activeEffects, "FAN_CLUTCH_MODIFIER")
    if thermostatStuck ~= nil then
        coolingTextKeys[#coolingTextKeys + 1] = thermostatStuck > 0
            and "ads_report_cooling_thermostat_stuck_open"
            or "ads_report_cooling_thermostat_stuck_closed"
        if thermostatStuck > 0 and (tonumber(fanDrive) or 0) < 0 then
            coolingTextKeys[#coolingTextKeys + 1] = "ads_report_cooling_reduced"
        end
    else
        if (tonumber(maximumOpening) or 1) < 1 or (tonumber(fanDrive) or 0) < 0 then
            coolingTextKeys[#coolingTextKeys + 1] = "ads_report_cooling_reduced"
        end
        if (tonumber(minimumOpening) or 0) > 0 then
            coolingTextKeys[#coolingTextKeys + 1] = "ads_report_cooling_incomplete_closure"
        end
        if (tonumber(getEffectValue(activeEffects, "THERMOSTAT_RESPONSE_MODIFIER")) or 0) < 0 then
            coolingTextKeys[#coolingTextKeys + 1] = "ads_report_cooling_slow_response"
        end
        if (tonumber(getEffectValue(activeEffects,
            "THERMOSTAT_INTERMITTENT_STICK_EFFECT")) or 0) > 0 then
            coolingTextKeys[#coolingTextKeys + 1] = "ads_report_cooling_intermittent_sticking"
        end
    end
    if #coolingTextKeys == 0 then
        coolingTextKeys[1] = "ads_report_state_optimal"
    end
    addJoinedTextSpec("ads_report_system_condition_cooling", coolingTextKeys,
        coolingRatio, GROUP_COOLING, (tonumber(thermostatStuck) or 0) > 0)

    -- Leaks and fluid consumption, the strongest first. The bar shows what the
    -- worst of them leaves in its tank by the next service.
    local FLUID_LOSS_TEXTS = {
        COOLANT_LEAK_RATE_MODIFIER = "ads_report_fluid_coolant_leak",
        HYDRAULIC_OIL_CONSUMPTION_MODIFIER = "ads_report_fluid_hydraulic_consumption",
        TRANSMISSION_OIL_CONSUMPTION_MODIFIER = "ads_report_fluid_transmission_consumption",
        MOTOR_OIL_CONSUMPTION_MODIFIER = "ads_report_fluid_oil_consumption",
        HYDRAULIC_OIL_BURST_LOSS = "ads_report_fluid_hydraulic_burst"
    }
    local fluidTextKeys = {}
    local fluidLosses, maximumFluidLoss = {}, 0
    if ADS_Consumables ~= nil and ADS_Consumables.estimateFluidLosses ~= nil then
        fluidLosses, maximumFluidLoss = ADS_Consumables.estimateFluidLosses(vehicle,
            M.addLoaderOilLoss(activeEffects, attachmentReport))
    end
    local hasBurst = fluidLosses[1] ~= nil and fluidLosses[1].effectId == "HYDRAULIC_OIL_BURST_LOSS"
    for _, loss in ipairs(fluidLosses) do
        -- A burst hose already names the hydraulic oil that runs out.
        if not (hasBurst and loss.effectId == "HYDRAULIC_OIL_CONSUMPTION_MODIFIER") then
            fluidTextKeys[#fluidTextKeys + 1] = FLUID_LOSS_TEXTS[loss.effectId]
        end
    end
    local hasFluidLoss = #fluidTextKeys > 0
    if not hasFluidLoss then
        fluidTextKeys[1] = "ads_report_state_optimal"
    end
    local fluidRatio = nil
    if not strictHistorical or hasEffectSnapshot then
        fluidRatio = 1 - maximumFluidLoss
    end
    addJoinedTextSpec("ads_report_system_condition_fluid_losses", fluidTextKeys,
        fluidRatio, GROUP_COOLING, hasFluidLoss)

    local batterySoc = tonumber(conditionData.batterySoc)
    add({key = "ads_report_vehicle_spec_battery_charge", kind = "ratio",
        value = batterySoc ~= nil and clampUnitRatio(batterySoc) or nil,
        stdVisible = true, consumableVisible = true, group = GROUP_ELECTRICAL})
    local vehicleSpec = ADS_Maintenance.getVehicleSpec(vehicle) or {}
    local batteryGrade = ADS_VehicleProfile ~= nil
        and ADS_VehicleProfile.getConsumableGrade ~= nil
        and ADS_VehicleProfile.getConsumableGrade(vehicle, "battery") or nil
    local baseBatteryCapacityAh = ADS_VehicleProfile ~= nil
        and ADS_VehicleProfile.getBatteryGradeCapacityAh ~= nil
        and batteryGrade ~= nil
        and ADS_VehicleProfile.getBatteryGradeCapacityAh(batteryGrade) or nil
    baseBatteryCapacityAh = tonumber(baseBatteryCapacityAh)
        or tonumber(vehicleSpec.batteryCapacityAh)
        or tonumber(ADS_Config.ELECTRICAL.BATTERY_NOMINAL_CAPACITY)
        or 0
    local recordedBattery = reportEntry ~= nil and reportEntry.performanceBattery
        or (type(conditionData.consumables) == "table" and conditionData.consumables.battery or nil)
    local batteryTier = ADS_Consumables ~= nil
        and ADS_Consumables.getStateTier ~= nil
        and ADS_Consumables.getStateTier(recordedBattery) or nil
    local batteryTiers = ADS_Config.CONSUMABLES ~= nil
        and ADS_Config.CONSUMABLES.BATTERY_TIERS or {}
    local defaultBatteryTierId = ADS_Config.CONSUMABLES ~= nil
        and ADS_Config.CONSUMABLES.BATTERY_DEFAULT_TIER or "ORIGINAL"
    local defaultBatteryTier = batteryTiers[defaultBatteryTierId]
        or batteryTiers.ORIGINAL or {}
    local batteryTierConfig = batteryTiers[batteryTier] or defaultBatteryTier
    local nominalBatteryCapacityAh = baseBatteryCapacityAh
        * (tonumber(batteryTierConfig.CAPACITY_MULTIPLIER) or 1)
    local batteryHealth = tonumber(conditionData.batteryHealth)
        or tonumber(type(recordedBattery) == "table" and recordedBattery.health or nil)
    batteryHealth = batteryHealth ~= nil and clampUnitRatio(batteryHealth) or nil
    local batteryCapacityRatio = batteryHealth ~= nil
        and batteryHealth * (2 - batteryHealth) or nil
    add({key = "ads_report_vehicle_spec_battery_capacity", kind = "pair",
        currentValue = batteryCapacityRatio ~= nil
            and nominalBatteryCapacityAh * batteryCapacityRatio or nil,
        nominalValue = nominalBatteryCapacityAh, ratio = batteryCapacityRatio, unit = getText("ads_unit_ampere_hour", "Ah"),
        stdVisible = false, group = GROUP_ELECTRICAL})
    local nominalAlternatorCurrent = ADS_Electrical ~= nil
        and ADS_Electrical.getNominalAlternatorCurrent ~= nil
        and ADS_Electrical.getNominalAlternatorCurrent(vehicle)
        or (ADS_Config.ELECTRICAL.ALT_MAX_OUTPUT or 0)
    local alternatorModifier = getEffectValue(activeEffects, "ALTERNATOR_OUTPUT_MODIFIER")
    local alternatorRatio = nil
    if alternatorModifier ~= nil then
        alternatorRatio = math.clamp(1 + alternatorModifier, 0, 1)
    elseif not strictHistorical or hasEffectSnapshot then
        alternatorRatio = 1
    end
    local currentAlternatorCurrent = alternatorRatio ~= nil
        and nominalAlternatorCurrent * alternatorRatio or nil
    local alternatorTextKeys = {}
    if currentAlternatorCurrent ~= nil and currentAlternatorCurrent <= 0 then
        alternatorTextKeys[1] = "ads_report_alternator_not_working"
    elseif (tonumber(getEffectValue(activeEffects,
        "ALTERNATOR_CHARGE_DROPOUT_EFFECT")) or 0) > 0 then
        alternatorTextKeys[1] = "ads_report_alternator_charging_interruptions"
    end
    add({key = "ads_report_vehicle_spec_max_alternator_current", kind = "pair",
        currentValue = currentAlternatorCurrent,
        nominalValue = nominalAlternatorCurrent, ratio = alternatorRatio, unit = getText("ads_unit_ampere", "A"),
        textKeys = alternatorTextKeys,
        stdVisible = false, group = GROUP_ELECTRICAL})
    if vehicle.spec_lights ~= nil then
        -- The lights flicker from a bad contact in the wiring or sag with the
        -- voltage, and go dark once the wiring or the supply gives out.
        local flickerMinutes = getEffectValue(activeEffects, "LIGHTS_FLICKER_CHANCE")
        local brownout = getEffectValue(activeEffects, "LIGHTS_BROWNOUT_EFFECT")
        local lightingTextKey, lightingRatio = "ads_report_state_optimal", nil
        if isBooleanEffectActive(activeEffects, "LIGHTS_FAILURE") or (brownout or 0) >= 1 then
            lightingTextKey, lightingRatio = "ads_report_lighting_failed", 0
        elseif brownout ~= nil or flickerMinutes ~= nil then
            lightingTextKey = brownout ~= nil and "ads_report_lighting_low_voltage"
                or "ads_report_lighting_bad_contact"
            lightingRatio = math.min(1 - (brownout or 0),
                flickerMinutes ~= nil and getIncidentRatio(flickerMinutes) or 1)
        elseif not strictHistorical or hasEffectSnapshot then
            lightingRatio = 1
        end
        addJoinedTextSpec("ads_report_system_condition_lighting", {lightingTextKey},
            lightingRatio, GROUP_ELECTRICAL, lightingTextKey ~= "ads_report_state_optimal")
    end
    local attachmentSpecs = attachmentReport ~= nil
        and M.buildHistoricalVehicleSpecs(attachmentReport.vehicle, attachmentReport.entry, true) or nil
    local isLoader = attachmentReport ~= nil and ADS_ImplementState.isTractorFrontLoader(attachmentReport.vehicle)
    return finishSpecs(data, knowledgeLevel, attachmentSpecs,
        isLoader and GROUP_HYDRAULICS or GROUP_WORK_SYSTEMS, vehicle)
end

local function buildVehicleSpecRows(vehicle, entry)
    local rows = {}
    local attachment, attachmentEntry
    if ADS_Maintenance.getInspectedAttachment ~= nil then
        attachment, attachmentEntry = ADS_Maintenance.getInspectedAttachment(entry)
    end
    for _, spec in ipairs(M.buildHistoricalVehicleSpecs(vehicle, entry, true,
        M.getAttachmentReport(attachment, attachmentEntry))) do
        local presentation = M.getVehicleSpecPresentation ~= nil
            and M.getVehicleSpecPresentation(spec.key) or {}
        local ratio = spec.ratio
        if ratio == nil then ratio = spec.value end
        local value = getText("ads_report_state_not_available", "N/A")
        if ratio ~= nil then
            if spec.kind == "text" then
                local parts = {}
                for _, textKey in ipairs(spec.textKeys or {spec.textKey}) do
                    parts[#parts + 1] = getText(textKey, value)
                end
                value = table.concat(parts, "; ")
            elseif spec.kind == "pair" and spec.currentValue ~= nil and spec.nominalValue ~= nil then
                value = M.formatPairValue(spec.currentValue, spec.nominalValue, spec.unit, spec.unitKind)
                local labels = {}
                for _, textKey in ipairs(spec.textKeys or {}) do
                    labels[#labels + 1] = getText(textKey, textKey)
                end
                if #labels > 0 then
                    value = value .. "; " .. table.concat(labels, "; ")
                end
            else
                value = formatPercent(ratio, spec.inverted == true)
            end
        end
        local barRatio = tonumber(ratio)
        if barRatio ~= nil and spec.inverted == true then
            local ideal = (tonumber(spec.ideal) or 100) / 100
            local barMax = (tonumber(spec.barMax) or 130) / 100
            barRatio = 1 - math.max(barRatio - ideal, 0) / math.max(barMax - ideal, 0.001)
        end
        rows[#rows + 1] = {
            label = getText(presentation.labelKey or spec.key, spec.key),
            description = getText(presentation.descriptionKey, ""),
            icon = presentation.icon,
            value = value,
            ratio = barRatio,
            colorIndex = spec.colorIndex,
            tooltip = presentation.labelKey ~= nil and presentation.descriptionKey ~= nil
                and {title = presentation.labelKey, text = presentation.descriptionKey} or nil,
            badWhenHigh = false
        }
    end
    return rows
end
local function getResolvedBreakdownsCount(entries)
    local total, lastDate = 0, nil
    for _, entry in ipairs(entries or {}) do
        if entry ~= nil and entry.isCompleted ~= false and entry.type == AdvancedDamageSystem.STATUS.REPAIR then
            for _, breakdownId in ipairs(entry.conditionData ~= nil and entry.conditionData.selectedBreakdowns or {}) do
                if breakdownId ~= nil then total, lastDate = total + 1, entry.date end
            end
        end
    end
    return total, lastDate
end

local function getCompletedServicesCount(entries)
    local total, lastDate = 0, nil
    for _, entry in ipairs(entries or {}) do
        if entry ~= nil and entry.isCompleted ~= false
            and entry.type == AdvancedDamageSystem.STATUS.MAINTENANCE
            and isLogEntryVisible(entry) then
            total, lastDate = total + 1, entry.date
        end
    end
    return total, lastDate
end

-- Splits the logged expenses by the kind of work. Inspections, order charges
-- and unknown records share the last group.
local function getCostSplit(entries)
    ensureLogCategories()
    local groups = {
        {labelKey = "ads_log_type_maintenance", cost = 0},
        {labelKey = "ads_log_type_repair", cost = 0},
        {labelKey = "ads_log_type_tuning", cost = 0},
        {labelKey = "ads_ws_section_other", cost = 0, color = COLOR_OTHER_COST}
    }
    for _, group in ipairs(groups) do
        for _, category in ipairs(LOG_CATEGORIES) do
            if category.labelKey == group.labelKey then group.color = category.color end
        end
    end
    for _, entry in ipairs(entries) do
        local category, group = getEntryLogCategory(entry), groups[#groups]
        for _, candidate in ipairs(groups) do
            if candidate.labelKey == category.labelKey then group = candidate end
        end
        group.cost = group.cost + math.max(tonumber(entry.price) or 0, 0)
        group.hasChainOil = group.hasChainOil or entry.targetId == "implementChainLubrication"
    end
    return groups
end

local function getEntryHoursText(entry)
    local hours = tonumber(entry.operatingHours)
        or (entry.conditionData ~= nil and tonumber(entry.conditionData.operatingHours))
    return hours ~= nil and string.format("%.1f %s", hours, getText("ads_ws_hours_unit", "h"))
        or getText("ads_report_state_not_available", "N/A")
end

-- Names the works of a visit for the timeline. An inspection without works
-- shows its depth. The text is kept until the log data is rebuilt.
local function getRecordSummary(vehicle, record)
    if record.summary ~= nil then return record.summary end
    local names, used, inspectionType = {}, {}, nil
    for _, entry in ipairs(record.entries or {}) do
        local row = entry.procedureType ~= "orderCharges" and buildWorkRow(vehicle, entry) or nil
        if row ~= nil and not used[row.name] then
            used[row.name] = true
            names[#names + 1] = row.name
        end
        if AdvancedDamageSystem.INSPECTION_TYPES ~= nil and entry.type == AdvancedDamageSystem.STATUS.INSPECTION
            and ADS_Utils.getNameByValue(AdvancedDamageSystem.INSPECTION_TYPES, entry.optionOne) ~= nil then
            inspectionType = entry.optionOne
        end
    end
    record.summary = #names > 0 and table.concat(names, ", ")
        or inspectionType ~= nil and getText(inspectionType, "") or ""
    return record.summary
end

-- ====================================================================
-- DIALOG LIFECYCLE
-- ====================================================================

function M.register()
    local dialog = M.new()
    g_gui:loadGui(modDirectory .. "gui/dialogs/ADS_MaintenanceLogDialog.xml", "ADS_MaintenanceLogDialog", dialog)
    ADS_VehicleSummaryTooltip.loadIcons(dialog)
    M.INSTANCE = dialog
end

function M.new(target, customMt)
    local dialog = MessageDialog.new(target, customMt or ADS_MaintenanceLogDialog_mt)
    dialog.selectedTab, dialog.expandedRows = TAB_CONSUMABLES, {}
    return dialog
end

function M.show(vehicle)
    if M.INSTANCE == nil then M.register() end
    if vehicle == nil or ADS_Maintenance.getVehicleSpec(vehicle) == nil then return end
    local dialog = M.INSTANCE
    dialog.vehicle, dialog.selectedTab, dialog.selectedLogIndex = vehicle, TAB_CONSUMABLES, 1
    dialog.expandedRows = {}
    dialog:updateScreen()
    g_gui:showDialog("ADS_MaintenanceLogDialog")
end

function M:rebuildVisibleLogData()
    self.logData = {}
    -- One record per started procedure: the entries of a work order are merged,
    -- manual entries are merged by day. Planned services and migrated saves
    -- stand alone. The last entry supplies the record's timestamp and any report.
    local recordsByKey = {}
    for _, entry in ipairs(ADS_Maintenance.getVehicleSpec(self.vehicle).maintenanceLog or {}) do
        if isLogEntryVisible(entry) then
            local recordKey = ADS_Maintenance.getLogRecordKey(entry)
            local record = recordsByKey[recordKey]
            if record == nil then
                record = {entry = entry, entries = {}, totalCost = 0}
                self.logData[#self.logData + 1] = record
                recordsByKey[recordKey] = record
            end
            record.entries[#record.entries + 1] = entry
            record.entry = entry
            record.totalCost = record.totalCost + (tonumber(entry.price) or 0)
            record.hasChainOil = record.hasChainOil or entry.targetId == "implementChainLubrication"
        end
    end
    for _, record in ipairs(self.logData) do
        record.categories = getRecordCategories(record)
    end
end

-- ====================================================================
-- DATA SOURCE
-- ====================================================================

function M:getSelectedLogRecord()
    return self.selectedLogIndex ~= nil and self.logData[#self.logData - self.selectedLogIndex + 1] or nil
end

function M:getSelectedLogEntry()
    local record = M.getSelectedLogRecord(self)
    return record ~= nil and record.entry or nil
end

-- Built on the first expanded component of a visit: it reads the whole log.
function M:getComponentHistory(componentId)
    if self.componentHistory == nil then
        self.componentHistory = ADS_Maintenance.getConfirmedComponentHistory(self.vehicle,
            self:getSelectedLogEntry() or ADS_Maintenance.getBaselineLogEntry(self.vehicle))
    end
    return self.componentHistory[componentId] or {}
end

function M:rebuildHistoricalData()
    self.componentHistory = nil
    local sourceEntry = self:getSelectedLogEntry()
    if sourceEntry == nil then
        -- With an empty service history the panel still shows the vehicle's
        -- initialization record, which is not part of that list.
        sourceEntry = ADS_Maintenance.getBaselineLogEntry(self.vehicle)
    end
    self.selectedEntry = sourceEntry ~= nil and M.resolveHistoricalEntry(self.vehicle, sourceEntry) or nil
    if sourceEntry ~= nil and sourceEntry.isManualService == true then
        self.consumableSections, self.componentSections, self.vehicleSpecRows = {}, {}, {}
        self.workSections = buildWorkSections(self.vehicle, sourceEntry)
        return
    end
    local conditionData = self.selectedEntry ~= nil and self.selectedEntry.conditionData or {}
    local isLegacyEntry = self.selectedEntry ~= nil
        and ADS_Utils.normalizeBoolValue(self.selectedEntry.isLegacyEntry, false)
    local historicalEntry = self.selectedEntry
    if isLegacyEntry then
        conditionData = {}
        historicalEntry = {
            conditionData = {},
            isLegacyEntry = true,
            optionOne = self.selectedEntry.optionOne
        }
    end
    local confirmedData = self.selectedEntry ~= nil and self.selectedEntry.confirmedData
        or {items = {consumables = {}, components = {}}}
    self.consumableSections = buildConsumableSections(self.vehicle, conditionData, confirmedData)
    self.componentSections = buildComponentSections(conditionData, confirmedData)
    self.workSections = historicalEntry ~= nil and not isLegacyEntry
        and buildWorkSections(self.vehicle, sourceEntry) or {}
    self.vehicleSpecRows = historicalEntry ~= nil and not isLegacyEntry
        and buildVehicleSpecRows(self.vehicle, historicalEntry) or {}
end

-- ====================================================================
-- CELL ATTRIBUTE ACCESS
-- ====================================================================

-- The list can hand in a cell that was built from another template: the
-- SmoothListElement caches cells per type and repopulates them without asking
-- for the cell type again, so a row whose type changed (expanded vs. compact)
-- can land in a cell that lacks its attributes. Every write therefore targets
-- an optional attribute and is skipped when the cell does not provide it.

local DEFAULT_TEXT_COLOR = {1, 1, 1, 1}

local function setAttributeText(cell, attributeName, value)
    local element = cell ~= nil and cell:getAttribute(attributeName) or nil
    if element == nil then return end
    element:setText(value or "")
end

local function setAttributeTextColor(cell, attributeName, color)
    local element = cell ~= nil and cell:getAttribute(attributeName) or nil
    if element == nil or color == nil then return end
    element:setTextColor(color[1], color[2], color[3], color[4])
end

local function setAttributeVisible(cell, attributeName, visible)
    local element = cell ~= nil and cell:getAttribute(attributeName) or nil
    if element == nil then return end
    element:setVisible(visible)
end

local function setAttributeImageFilename(cell, attributeName, filename)
    local element = cell ~= nil and cell:getAttribute(attributeName) or nil
    if element == nil then return end
    element:setImageFilename(filename)
end

-- Two parts share a row; an expanded part takes a row of its own, and the
-- other part of its pair keeps its place in the reading order.
local function buildDisplayRows(items, expandedRows)
    local rows = {}
    for index = 1, #items, COLUMN_COUNT do
        local left, right = items[index], items[index + 1]
        if expandedRows ~= nil and (expandedRows[left] or (right ~= nil and expandedRows[right])) then
            for _, item in ipairs({left, right}) do
                rows[#rows + 1] = expandedRows[item] and {expanded = item} or {item}
            end
        else
            rows[#rows + 1] = {left, right}
        end
    end
    return rows
end

function M:getCurrentSections()
    if self.selectedTab == TAB_COMPONENTS then return self.componentSections end
    if self.selectedTab == TAB_PERFORMANCE then
        return #self.vehicleSpecRows > 0 and {{items = self.vehicleSpecRows}} or {}
    end
    return self.consumableSections
end

-- Rebuilt with the visit, the tab and the expanded parts; the lists only read it.
function M:rebuildDisplayRows()
    self.detailSections = {}
    for _, section in ipairs(self:getCurrentSections()) do
        self.detailSections[#self.detailSections + 1] = {
            title = section.title,
            -- An expanded consumable stays in its pair.
            rows = buildDisplayRows(section.items, self.selectedTab ~= TAB_CONSUMABLES and self.expandedRows or nil)
        }
    end
    local works = self.workSections[1]
    local workItems = {}
    for _, item in ipairs(works ~= nil and works.items or {}) do
        -- The total has its own row under the list.
        if not item.isTotal then workItems[#workItems + 1] = item end
    end
    self.workRows = buildDisplayRows(workItems)
end

function M:getNumberOfSections(list)
    if list == self.detailsList then return #self.detailSections end
    return 1
end

-- A section without a title gets no header row.
function M:getTitleForSectionHeader(list, section)
    local data = list == self.detailsList and self.detailSections[section] or nil
    return data ~= nil and data.title or nil
end

function M:populateSectionHeader(list, section, cell)
    setAttributeText(cell, "sectionTitle", self:getTitleForSectionHeader(list, section))
end

function M:getNumberOfItemsInSection(list, section)
    if list == self.logTable then return #self.logData end
    if list == self.worksList then return #self.workRows end
    local data = self.detailSections[section]
    return data ~= nil and #data.rows or 0
end

function M:getCellTypeForItemInSection(list, section, index)
    if list == self.logTable then return "logRowTemplate" end
    if list == self.worksList then
        -- A single work takes the full width, like the total under it.
        return #self.workRows == 1 and self.workRows[1][2] == nil and "workWideRowTemplate" or "workRowTemplate"
    end
    if self.selectedTab == TAB_PERFORMANCE then return "specRowTemplate" end
    local data = self.detailSections[section]
    local row = data ~= nil and data.rows[index] or nil
    if row == nil then return "detailRowTemplate" end
    if row.expanded ~= nil then return "detailExpandedRowTemplate" end
    -- The row of an expanded consumable is as high as its readings need.
    local metricCount = 0
    for column = 1, COLUMN_COUNT do
        local item = row[column]
        if item ~= nil and self.expandedRows[item] and self.selectedTab == TAB_CONSUMABLES then
            metricCount = math.max(metricCount, #(item.metrics or {}))
        end
    end
    return metricCount > 1 and "detailHalfRowTemplate" or metricCount > 0 and "detailHalfShortRowTemplate"
        or "detailRowTemplate"
end

local function getBarColor(value, badWhenHigh)
    local normalized = math.clamp(tonumber(value) or 0, 0, 1)
    local score = badWhenHigh and (1 - normalized) or normalized
    if score <= 0.20 then return 0.90, 0.16, 0.12, 1 end
    if score <= 0.40 then return 1.00, 0.42, 0.02, 1 end
    if score <= 0.60 then return 0.95, 0.78, 0.02, 1 end
    if score <= 0.80 then return 0.68, 0.72, 0.12, 1 end
    return 0.455, 0.565, 0.115, 1
end
-- The fleet menu colors its meters the same way.
M.getBarColor = getBarColor

local PERFORMANCE_BAR_COLORS = {
    {0.90, 0.16, 0.12, 1},
    {1.00, 0.42, 0.02, 1},
    {0.95, 0.78, 0.02, 1},
    {0.68, 0.72, 0.12, 1},
    {0.455, 0.565, 0.115, 1}
}

-- Performance readings use their own scale: half is already critical. The
-- stored ratio is already inverted for readings where a higher value is
-- better or worse, so the fill maps directly to the color. An inverted-scale
-- reading brings its own color index from its value thresholds instead.
local function getPerformanceBarColor(value, colorIndex)
    local color
    if colorIndex ~= nil then
        color = PERFORMANCE_BAR_COLORS[colorIndex] or PERFORMANCE_BAR_COLORS[5]
    else
        local normalized = math.clamp(tonumber(value) or 0, 0, 1)
        if normalized <= 0.50 then
            color = PERFORMANCE_BAR_COLORS[1]
        elseif normalized <= 0.65 then
            color = PERFORMANCE_BAR_COLORS[2]
        elseif normalized <= 0.80 then
            color = PERFORMANCE_BAR_COLORS[3]
        elseif normalized <= 0.90 then
            color = PERFORMANCE_BAR_COLORS[4]
        else
            color = PERFORMANCE_BAR_COLORS[5]
        end
    end
    return color[1], color[2], color[3], color[4]
end

local function populateBar(cell, prefix, value, badWhenHigh, noData, visible,
    performancePalette, colorIndex)
    local track = cell:getAttribute(prefix .. "BarTrack")
    local fill = cell:getAttribute(prefix .. "BarFill")
    local pattern = cell:getAttribute(prefix .. "NoDataPattern")
    if track == nil or fill == nil then return nil end
    if visible == false then
        track:setVisible(false)
        fill:setVisible(false)
        if pattern ~= nil then pattern:setVisible(false) end
        return nil
    end
    local available = value ~= nil and noData ~= true
    track:setVisible(true)
    fill:setVisible(available)
    local color = nil
    if available then
        fill:setSize(track.size[1] * math.clamp(tonumber(value) or 0, 0, 1), nil)
        -- RoundCorner elements have no setImageColor; their color is a plain table.
        local red, green, blue, alpha
        if performancePalette == true then
            red, green, blue, alpha = getPerformanceBarColor(value, colorIndex)
        else
            red, green, blue, alpha = getBarColor(value, badWhenHigh)
        end
        color = {red, green, blue, alpha}
        fill.color = color
    end
    if pattern ~= nil then
        pattern:setVisible(not available)
        if not available then
            pattern:setImageFilename(modDirectory .. "images/textures/workshop_metric_no_data.dds")
        end
    end
    return color
end

-- Metrics are stacked on the left of the expanded part, its finding on the right.
local function populateExpandedMetrics(cell, row, cellPrefix)
    local metrics = row ~= nil and row.metrics or {}
    for metricIndex = 1, 3 do
        local metric = metrics[metricIndex]
        local prefix = (cellPrefix or "") .. ({"metricOne", "metricTwo", "metricThree"})[metricIndex]
        setAttributeText(cell, prefix .. "Label", metric ~= nil and metric.label or "")
        setAttributeText(cell, prefix .. "Value", metric ~= nil and metric.value or "")
        populateBar(cell, prefix, metric ~= nil and metric.barValue or nil,
            metric ~= nil and metric.badWhenHigh,
            metric ~= nil and metric.noData,
            metric ~= nil)
    end
end

local function setFill(element, color)
    if element == nil then return end
    element.color, element.colorDisabled, element.colorFocused = color, color, color
    element.colorHighlighted, element.colorSelected, element.colorPressed = color, color, color
end

-- Places the name and its chips left of the right-aligned text of the row. The
-- size grade of a fixed-size part precedes its quality tier. A name that does
-- not fit is scaled down, so it never runs under its chips.
local function populateNameAndBadges(cell, prefix, item, column, rightText, rightEdge)
    local name = cell:getAttribute(prefix .. "Name")
    if name == nil then return end
    local pixel = GuiUtils.getNormalizedScreenValues("1px 1px")[1]
    local chips = {}
    for index, id in ipairs({"sizeBadge", "tierBadge"}) do
        chips[index] = {
            element = cell:getAttribute(prefix .. id),
            textElement = cell:getAttribute(prefix .. id .. "Text"),
            badge = item[id]
        }
    end
    local left = (column - 1) * COLUMN_STEP + 47
    if pixel == nil or pixel <= 0 or name.getTextWidth == nil then
        name:setText(item.name or "")
        return
    end
    local right = rightEdge
    if rightText ~= nil and rightText.text ~= nil and rightText.text ~= "" then
        right = right - math.ceil(rightText:getTextWidth(false) / pixel) - 10
    end
    -- An element cuts its text to its own width: measure on a wide one.
    name:setSize(1000 * pixel, nil)
    name:setText(item.name or "")
    local layout = {NAME_X = left, MAX_RIGHT = math.huge, HEIGHT = 12, PADDING = 4, GAP = 6, MIN_WIDTH = 18}
    local width = math.ceil(name:getTextWidth(false) / pixel) + 2
    ADS_Utils.applyNameBadges(name, chips, layout)
    local badgesWidth = 0
    for _, chip in ipairs(chips) do
        if chip.badge ~= nil and chip.element ~= nil then
            badgesWidth = badgesWidth + layout.GAP + chip.element.size[1] / pixel
        end
    end
    local available = math.max(right - left - badgesWidth, 40)
    if width > available then
        name:setSize(available * pixel, nil)
        name:setText(item.name or "")
        layout.MAX_RIGHT = right
        ADS_Utils.applyNameBadges(name, chips, layout)
    end
end

local function setColumnVisible(cell, prefix, names, visible)
    for _, name in ipairs(names) do setAttributeVisible(cell, prefix .. name, visible) end
end

local function populatePart(cell, prefix, item, column, isExpanded, isWide)
    setColumnVisible(cell, prefix, {"Surface", "Icon", "Name", "sizeBadge", "sizeBadgeText",
        "tierBadge", "tierBadgeText", "Status", "ExpandIcon"}, item ~= nil)
    if item == nil then return end
    setAttributeImageFilename(cell, prefix .. "Icon", item.icon)
    setAttributeText(cell, prefix .. "Status", item.status)
    setAttributeTextColor(cell, prefix .. "Status", item.statusColor or DEFAULT_TEXT_COLOR)
    local status = cell:getAttribute(prefix .. "Status")
    if status ~= nil then status.adsTooltipTarget = item.statusTooltip end
    populateNameAndBadges(cell, prefix, item, column, cell:getAttribute(prefix .. "Status"),
        (column - 1) * COLUMN_STEP + 370 + (isWide and EXPANDED_STEP or 0))
    setAttributeVisible(cell, prefix .. "ExpandIcon", item.noExpand ~= true)
    setAttributeImageFilename(cell, prefix .. "ExpandIcon", WORKSHOP_ICON_DIRECTORY
        .. (isExpanded and "workshop_collapse.dds" or "workshop_expand.dds"))
end

-- An expanded consumable shows its readings under its own name; the other
-- consumable of the pair keeps its compact plate.
local function populateHalfPart(cell, prefix, item, column, isExpanded)
    populatePart(cell, prefix, item, column, isExpanded)
    setAttributeVisible(cell, prefix .. "Surface", item ~= nil and not isExpanded)
    setColumnVisible(cell, prefix, {"OpenSurface", "Body", "Heading"}, isExpanded)
    if isExpanded then
        setAttributeText(cell, prefix .. "Heading",
            getText("ads_ws_detail_current_condition", "Current condition"))
    end
    populateExpandedMetrics(cell, isExpanded and item or nil, prefix)
end

local function populateWork(cell, prefix, item, column, isWide)
    setColumnVisible(cell, prefix, {"Surface", "Icon", "Name", "sizeBadge", "sizeBadgeText",
        "tierBadge", "tierBadgeText", "Type", "Price"}, item ~= nil)
    if item == nil then return end
    setAttributeImageFilename(cell, prefix .. "Icon", item.icon)
    setAttributeText(cell, prefix .. "Type", item.workType)
    setAttributeText(cell, prefix .. "Price", item.price)
    populateNameAndBadges(cell, prefix, item, column, cell:getAttribute(prefix .. "Type"),
        (column - 1) * COLUMN_STEP + 318 + (isWide and EXPANDED_STEP or 0))
end

-- ====================================================================
-- COMPONENT HISTORY CHART
-- ====================================================================

-- An approximate reading shows only its 20% band, like its bar does.
local function getChartBand(value, isExact)
    value = math.clamp(value, 0, 1)
    if isExact then return value, value end
    local top = math.max(math.ceil(value / CHART.BAND - 0.0001), 1) * CHART.BAND
    return top - CHART.BAND, top
end

local function getChartValueText(labelKey, fallback, value, isExact)
    local text = "-"
    if value ~= nil then
        local low, high = getChartBand(value, isExact)
        text = isExact and formatPercent(value)
            or string.format("%d-%d%%", math.floor(low * 100 + 0.5), math.floor(high * 100 + 0.5))
    end
    return getText(labelKey, fallback) .. " " .. text
end

local function getChartHoursText(event)
    return string.format("%.1f %s", event.operatingHours, getText("ads_ws_hours_unit", "h"))
end

local function getChartOverlay(texture)
    local overlay = CHART.overlays[texture]
    if overlay == nil then
        overlay = Overlay.new(WORKSHOP_ICON_DIRECTORY .. texture, 0, 0, 0, 0)
        CHART.overlays[texture] = overlay
    end
    return overlay
end

-- A smooth line is a rotated soft-edged strip. A rotated overlay cannot be
-- clipped, so a line on the lower or upper edge of the scrolled list is cut and
-- drawn plainly.
local function drawChartLine(x1, y1, x2, y2, thickness, color, clipY1, clipY2)
    if math.min(y1, y2) - thickness >= (clipY1 or 0) and math.max(y1, y2) + thickness <= (clipY2 or 1) then
        local deltaX, deltaY = (x2 - x1) * g_screenAspectRatio, y2 - y1
        local length = math.sqrt(deltaX * deltaX + deltaY * deltaY)
        local overlay, stripHeight = getChartOverlay(CHART.LINE_TEXTURE), thickness * 2
        overlay:setDimension(length / g_screenAspectRatio, stripHeight)
        overlay:setPosition(x1, y1 - stripHeight * 0.5)
        overlay:setRotation(math.atan2(deltaY, deltaX), 0, stripHeight * 0.5)
        overlay:setColor(color[1], color[2], color[3], color[4])
        overlay:render()
        return
    end
    if y1 > y2 then x1, y1, x2, y2 = x2, y2, x1, y1 end
    clipY1, clipY2 = clipY1 or 0, clipY2 or 1
    if y2 < clipY1 or y1 > clipY2 then return end
    local slope = y2 > y1 and (x2 - x1) / (y2 - y1) or 0
    if y1 < clipY1 then x1, y1 = x1 + slope * (clipY1 - y1), clipY1 end
    if y2 > clipY2 then x2, y2 = x2 - slope * (y2 - clipY2), clipY2 end
    drawLine2D(x1, y1, x2, y2, thickness, color[1], color[2], color[3], color[4])
end

-- Places the events once per frame: the chart moves with its scrolled list.
local function layoutChart(chart, pixelX, pixelY)
    local events = chart.adsEvents
    local left, bottom = chart.absPosition[1], chart.absPosition[2]
    local width, height = chart.absSize[1], chart.absSize[2]
    local firstHours = events[1].operatingHours
    local range = events[#events].operatingHours - firstHours
    local points, works = {}, {}
    for index, event in ipairs(events) do
        local point = {
            event = event,
            x = left + width * (range > 0 and (event.operatingHours - firstHours) / range or 0.5)
        }
        for _, name in ipairs({"resource", "stress"}) do
            local value, isExact = event.resource, event.isResourceExact
            if name == "stress" then value, isExact = event.stressRatio, event.isStressExact end
            if value ~= nil then
                local low, high = getChartBand(value, isExact)
                point[name] = {
                    low = low, high = high, middle = (low + high) / 2,
                    x = point.x, y = bottom + height * (low + high) / 2
                }
            end
        end
        if event.procedureType ~= nil then
            works[#works + 1] = point
            point.icon = {x = point.x, y = bottom + height + (CHART.ICON_OFFSET + CHART.ICON * 0.5) * pixelY}
        end
        points[index] = point
    end
    -- Works of one visit stand side by side and never leave the chart.
    for index = 2, #works do
        works[index].icon.x = math.max(works[index].icon.x, works[index - 1].icon.x + CHART.ICON_STEP * pixelX)
    end
    local limit = left + width
    for index = #works, 1, -1 do
        works[index].icon.x = math.min(works[index].icon.x, limit)
        limit = works[index].icon.x - CHART.ICON_STEP * pixelX
    end
    return points, works
end

-- The event under the cursor is written out; otherwise the last one.
local function findActiveChartPoint(chart, points, pixelX, pixelY)
    local mouseX, mouseY = g_lastMousePosX, g_lastMousePosY
    local left, bottom = chart.absPosition[1], chart.absPosition[2]
    if mouseX == nil or mouseY == nil or mouseX < left - 8 * pixelX
        or mouseX > left + chart.absSize[1] + 8 * pixelX or mouseY < bottom - 8 * pixelY
        or mouseY > bottom + chart.absSize[2] + (CHART.ICON_OFFSET + CHART.ICON + 2) * pixelY then
        return #points
    end
    local active, nearest = #points, math.huge
    for index, point in ipairs(points) do
        for _, name in ipairs({"resource", "stress", "icon"}) do
            local mark = point[name]
            if mark ~= nil then
                -- Events of one visit share an x position; the height tells them apart.
                local distance = math.abs(mark.x - mouseX) / pixelX + math.abs(mark.y - mouseY) / pixelY * 0.2
                if distance < nearest then active, nearest = index, distance end
            end
        end
    end
    return active
end

local function writeChartEvent(chart, event)
    local cell = chart.adsCell
    local text = ADS_Utils.formatVehicleDate(event.date) .. LOG_TEXT_SEPARATOR .. getChartHoursText(event)
    if event.procedureType ~= nil then
        text = text .. LOG_TEXT_SEPARATOR .. getText(PROCEDURE_NAME_KEYS[event.procedureType], "")
    end
    setAttributeText(cell, "chartReading", text)
    setAttributeText(cell, "chartResource",
        getChartValueText("ads_ws_detail_resource", "Resource", event.resource, event.isResourceExact))
    setAttributeText(cell, "chartLoad",
        getChartValueText("ads_ws_detail_accumulated_load", "Accumulated load", event.stressRatio, event.isStressExact))
end

local function drawChart(chart, clipX1, clipY1, clipX2, clipY2)
    local events = chart.adsEvents
    if events == nil or #events == 0 then return end
    local left, bottom = chart.absPosition[1], chart.absPosition[2]
    local width, height = chart.absSize[1], chart.absSize[2]
    local pixelX, pixelY = width / CHART.WIDTH, height / CHART.HEIGHT
    local function rect(x, y, rectWidth, rectHeight, color, alpha)
        drawFilledRect(x, y, rectWidth, rectHeight, color[1], color[2], color[3], alpha or color[4],
            clipX1, clipY1, clipX2, clipY2)
    end
    local points, works = layoutChart(chart, pixelX, pixelY)
    local active = findActiveChartPoint(chart, points, pixelX, pixelY)
    if chart.adsActive ~= active then
        chart.adsActive = active
        writeChartEvent(chart, events[active])
    end

    local function image(texture, x, y, size, color)
        local overlay, imageWidth, imageHeight = getChartOverlay(texture), size * pixelX, size * pixelY
        overlay:setDimension(imageWidth, imageHeight)
        overlay:setPosition(x - imageWidth * 0.5, y - imageHeight * 0.5)
        overlay:setColor(color[1], color[2], color[3], color[4])
        overlay:render(clipX1, clipY1, clipX2, clipY2)
    end

    for step = 0, CHART.GRID_STEPS do
        rect(left, bottom + height * step / CHART.GRID_STEPS, width, pixelY, CHART.GRID_COLOR,
            step % 2 == 0 and 1 or 0.5)
    end
    rect(points[active].x - pixelX * 0.5, bottom, pixelX, height, CHART.RESOURCE_COLOR, 0.5)
    for _, point in ipairs(works) do
        for dash = 0, 6 do
            rect(point.x - pixelX * 0.5, bottom + height * dash / 7, pixelX, height / 14, CHART.WORK_COLOR)
        end
    end

    -- Another part starts new lines. The load line is dashed over the visits
    -- that could not measure the load.
    local function drawSeries(name, color, isDashedOverGaps)
        local previous, hasGap = nil, false
        for _, point in ipairs(points) do
            if point.event.isNewPart then previous = nil end
            local mark = point[name]
            if mark ~= nil then
                if previous ~= nil then
                    local dashes = 1
                    if hasGap and isDashedOverGaps then
                        local length = math.max(math.abs(mark.x - previous.x) / pixelX,
                            math.abs(mark.y - previous.y) / pixelY)
                        dashes = math.max(math.floor(length / CHART.DASH), 1)
                    end
                    for dash = 0, dashes - 1, 2 do
                        local from, to = dash / dashes, (dash + 1) / dashes
                        drawChartLine(previous.x + (mark.x - previous.x) * from, previous.y + (mark.y - previous.y) * from,
                            previous.x + (mark.x - previous.x) * to, previous.y + (mark.y - previous.y) * to,
                            CHART.LINE * pixelY, color, clipY1, clipY2)
                    end
                end
                previous, hasGap = mark, false
            elseif point.event.procedureType == nil then
                hasGap = true
            end
        end
    end
    drawSeries("stress", CHART.STRESS_COLOR, true)
    drawSeries("resource", CHART.RESOURCE_COLOR, false)

    local function drawMark(mark, color, isActive)
        if mark == nil then return end
        if mark.high > mark.low then
            rect(mark.x - CHART.BAND_WIDTH * 0.5 * pixelX, bottom + height * mark.low,
                CHART.BAND_WIDTH * pixelX, height * (mark.high - mark.low), color, 0.25)
        end
        -- A dark rim parts the dot from the lines; the active one gets a light ring.
        local size = isActive and CHART.ACTIVE_DOT or CHART.DOT
        if isActive then image(CHART.DOT_TEXTURE, mark.x, mark.y, size + 3 * CHART.HALO, CHART.ACTIVE_COLOR) end
        image(CHART.DOT_TEXTURE, mark.x, mark.y, size + (isActive and 1.5 or 2) * CHART.HALO, CHART.HALO_COLOR)
        image(CHART.DOT_TEXTURE, mark.x, mark.y, size, color)
    end
    for index, point in ipairs(points) do
        drawMark(point.stress, CHART.STRESS_COLOR, index == active)
        if point.resource ~= nil then
            drawMark(point.resource, {getBarColor(point.resource.middle, false)}, index == active)
        end
    end

    for _, point in ipairs(works) do
        local shade = point == points[active] and 1 or 0.45
        image(CHART.WORK_ICON, point.icon.x, point.icon.y, CHART.ICON, {shade, shade, shade, 1})
    end
end

local function populateHistoryChart(cell, events)
    local chart = cell:getAttribute("historyChart")
    if chart == nil then return end
    local first, last = events[1], events[#events]
    chart.adsEvents, chart.adsActive, chart.adsCell = events, nil, cell
    if first ~= nil then writeChartEvent(chart, last) else setAttributeText(cell, "chartReading", "") end
    setAttributeText(cell, "chartFirstHours", first ~= nil and getChartHoursText(first) or "")
    setAttributeText(cell, "chartLastHours", last ~= nil and last.operatingHours > first.operatingHours
        and getChartHoursText(last) or "")
    setColumnVisible(cell, "chart", {"Scale100", "Scale75", "Scale50", "Scale25", "Scale0", "Resource", "Load"}, first ~= nil)
    setAttributeVisible(cell, "chartEmpty", first == nil)
    if not chart.adsDrawsEvents then
        chart.adsDrawsEvents = true
        local drawElement = chart.draw
        chart.draw = function(element, ...)
            drawElement(element, ...)
            drawChart(element, ...)
        end
    end
end

local function populateSpec(cell, prefix, item)
    setColumnVisible(cell, prefix, {"Surface", "Icon", "Label", "Value"}, item ~= nil)
    populateBar(cell, prefix, item ~= nil and item.ratio or nil, item ~= nil and item.badWhenHigh,
        item == nil or item.ratio == nil, item ~= nil, true, item ~= nil and item.colorIndex or nil)
    local label = cell:getAttribute(prefix .. "Label")
    if label ~= nil then label.adsTooltipTarget = item ~= nil and item.tooltip or nil end
    if item == nil then return end
    setAttributeVisible(cell, prefix .. "Icon", item.icon ~= nil)
    if item.icon ~= nil then
        setAttributeImageFilename(cell, prefix .. "Icon", WORKSHOP_ICON_DIRECTORY .. item.icon)
    end
    setAttributeText(cell, prefix .. "Label", item.label)
    setAttributeText(cell, prefix .. "Value", item.value)
    local fill = cell:getAttribute(prefix .. "BarFill")
    setAttributeTextColor(cell, prefix .. "Value", item.ratio ~= nil and fill ~= nil and fill.color or DEFAULT_TEXT_COLOR)
end

function M:populateLogCell(index, cell)
    local record = self.logData[#self.logData - index + 1]
    if record == nil then return end
    -- The leading category of the record colours its mark and supplies the
    -- icon, while its last procedure supplies the date and the hours.
    local leading = record.categories[1]
    setFill(cell:getAttribute("logDot"), leading.color)
    setAttributeImageFilename(cell, "logEntryIcon", WORKSHOP_ICON_DIRECTORY .. leading.icon)
    setAttributeVisible(cell, "logLineTop", index > 1)
    setAttributeVisible(cell, "logLineBottom", index < #self.logData)
    setAttributeText(cell, "logDate", ADS_Utils.formatVehicleDate(record.entry.date))
    setAttributeText(cell, "logHours", getEntryHoursText(record.entry))
    setAttributeText(cell, "logType", getRecordTypeText(record))
    setAttributeText(cell, "logWorks", getRecordSummary(self.vehicle, record))
    setAttributeText(cell, "logCost", formatLogTotal(record.totalCost, record.hasChainOil))
end

function M:populateCellForItemInSection(list, section, index, cell)
    if list == self.logTable then
        M.populateLogCell(self, index, cell)
        return
    end
    local isWork = list == self.worksList
    local data = not isWork and self.detailSections[section] or nil
    local row = isWork and self.workRows[index] or data ~= nil and data.rows[index] or nil
    if row == nil then return end
    if row.expanded ~= nil then
        populatePart(cell, "part1", row.expanded, 1, true, true)
        setAttributeText(cell, "currentConditionTitle",
            getText("ads_ws_detail_current_condition", "Current condition"))
        populateExpandedMetrics(cell, row.expanded)
        populateHistoryChart(cell, self:getComponentHistory(row.expanded.componentId))
        return
    end
    for column = 1, COLUMN_COUNT do
        if isWork then
            populateWork(cell, "work" .. column, row[column], column, #self.workRows == 1 and row[2] == nil)
        elseif self.selectedTab == TAB_PERFORMANCE then
            populateSpec(cell, "spec" .. column, row[column])
        else
            local isExpanded = row[column] ~= nil and self.expandedRows[row[column]] == true
            if self.selectedTab == TAB_CONSUMABLES and cell:getAttribute("part1Body") ~= nil then
                populateHalfPart(cell, "part" .. column, row[column], column, isExpanded)
            else
                populatePart(cell, "part" .. column, row[column], column, false)
            end
        end
    end
end

-- ====================================================================
-- SCREEN
-- ====================================================================

local function setBounds(element, x, y, width, height)
    local position = GuiUtils.getNormalizedScreenValues(string.format("%.2fpx %.2fpx", x, y))
    element:setPosition(position[1], position[2])
    local size = GuiUtils.getNormalizedScreenValues(string.format("%.2fpx %.2fpx", width, height))
    element:setSize(size[1], size[2])
end

-- Keeps the icon and label of a tab button as one centered group.
local function centerTabContent(icon, text)
    local pixel = GuiUtils.getNormalizedScreenValues("1px 1px")[1]
    setBounds(text, 0, 0, VISIT.TAB_WIDTH, VISIT.TAB_HEIGHT)
    text:setText(text.text)
    local textWidth = math.ceil(text:getTextWidth(false) / pixel) + 2
    local x = math.max((VISIT.TAB_WIDTH - VISIT.TAB_ICON_SIZE - VISIT.TAB_ICON_GAP - textWidth) * 0.5, 4)
    setBounds(icon, x, (VISIT.TAB_HEIGHT - VISIT.TAB_ICON_SIZE) / 2, VISIT.TAB_ICON_SIZE, VISIT.TAB_ICON_SIZE)
    x = x + VISIT.TAB_ICON_SIZE + VISIT.TAB_ICON_GAP
    setBounds(text, x, 0, math.min(textWidth, VISIT.TAB_WIDTH - x - 4), VISIT.TAB_HEIGHT)
end

-- One bar shows the share of each kind of work in the total; its legend names
-- the kinds with expenses while they fit under the bar. The help of the total
-- lists every kind with its share and amount.
function M:updateCostSplit(entries, totalCost, hasChainOil)
    local pixel = GuiUtils.getNormalizedScreenValues("1px 1px")[1]
    local groups = {}
    for index, group in ipairs(getCostSplit(entries)) do
        if group.cost > 0 then groups[#groups + 1] = group end
        -- A single oiler stroke can account for the entire visit at less than one currency unit.
        local share = group.cost > 0 and group.cost / math.max(totalCost, group.cost, hasChainOil and 0 or 1) or 0
        local fill = self["costTipBar" .. index]
        setFill(self["costTipDot" .. index], group.color)
        setFill(fill, group.color)
        fill:setVisible(group.cost > 0)
        setBounds(fill, COST_TIP_BAR_X, 25 + (COST_SPLIT_COUNT - index) * 26,
            math.max(COST_TIP_BAR_WIDTH * share, 2), 4)
        self["costTipLabel" .. index]:setText(getText(group.labelKey, ""))
        self["costTipShare" .. index]:setText(group.cost > 0 and share < 0.01 and "<1%"
            or string.format("%d%%", math.floor(share * 100 + 0.5)))
        self["costTipValue" .. index]:setText(formatLogTotal(group.cost, group.hasChainOil))
    end
    local gap, barX, legendX = 2, 12, 12
    local barWidth = COST_BAR_WIDTH - math.max(#groups - 1, 0) * gap
    local legendFits = true
    for index = 1, COST_SPLIT_COUNT do
        local group = groups[index]
        local bar, dot, text = self["costSplitBar" .. index], self["costSplitDot" .. index], self["costSplitText" .. index]
        bar:setVisible(group ~= nil)
        if group ~= nil then
            local width = barWidth * group.cost / math.max(totalCost, group.cost)
            setBounds(bar, barX, 37, math.max(width, 1), 4)
            setFill(bar, group.color)
            barX = barX + width + gap
            setBounds(text, 0, 16, COST_BAR_WIDTH, 20)
            text:setText(getText(group.labelKey, ""))
            local textWidth = math.ceil(text:getTextWidth(false) / pixel) + 2
            legendFits = legendFits and legendX + 10 + textWidth <= 12 + COST_BAR_WIDTH
            if legendFits then
                setBounds(dot, legendX, 23, 6, 6)
                setFill(dot, group.color)
                setBounds(text, legendX + 10, 16, textWidth, 20)
                legendX = legendX + 10 + textWidth + 10
            end
        end
        dot:setVisible(group ~= nil and legendFits)
        text:setVisible(group ~= nil and legendFits)
    end
    self.costSplitTrack:setVisible(#groups == 0)
end

function M:updateHeader()
    self.vehicleImage:setImageFilename(self.vehicle:getImageFilename())
    self.vehicleNameValue:setText(self.vehicle:getFullName())
    ADS_VehicleSummaryTooltip.updateStatusCards(self)

    local entries, totalCost, hasChainOil = ADS_Maintenance.getVehicleSpec(self.vehicle).maintenanceLog or {}, 0, false
    for _, entry in ipairs(entries) do
        totalCost = totalCost + (tonumber(entry.price) or 0)
        hasChainOil = hasChainOil or entry.targetId == "implementChainLubrication"
    end
    self.totalCostValue:setText(formatLogTotal(totalCost, hasChainOil))
    self:updateCostSplit(entries, totalCost, hasChainOil)

    -- The ownership cost per operating hour counts from the initialization
    -- record, so pre-ownership hours do not dilute the figure.
    local baseline = entries[1] ~= nil and entries[1].conditionData or nil
    local operatingHours = math.max(ADS_Utils.getOperatingHours(self.vehicle)
        - (baseline ~= nil and tonumber(baseline.operatingHours) or 0), 0)
    self.costPerHourValue:setText(g_i18n:formatMoney(
        operatingHours > 0 and totalCost / operatingHours or 0, 0, true))
    self.costPerHourNote:setText(string.format(getText("ads_log_header_over_hours", "Over %s h"),
        string.format("%.1f", operatingHours)))

    for _, metric in ipairs({
        {self.servicesCompletedValue, self.servicesCompletedNote, getCompletedServicesCount},
        {self.totalBreakdownsCountValue, self.totalBreakdownsNote, getResolvedBreakdownsCount}
    }) do
        local count, lastDate = metric[3](entries)
        metric[1]:setText(tostring(count))
        metric[2]:setText(count > 0 and string.format(getText("ads_log_header_last", "Last: %s"),
            ADS_Utils.formatVehicleDate(lastDate)) or getText("ads_log_header_none", "None yet"))
    end
end

-- The works take the height they need, up to three rows of a scrolling list
-- and their total, or one row that says there were none, and the recorded state gets the rest. A self-service receipt has no state.
function M:layoutVisit()
    local works = self.workSections[1]
    local entry = self:getSelectedLogEntry()
    local hasState = entry == nil or entry.isManualService ~= true
    local top, rowStep = VISIT.TOP, VISIT.ROW_HEIGHT + VISIT.ROW_SPACING
    self.worksList:setVisible(works ~= nil)
    self.worksEmptySurface:setVisible(works == nil)
    self.worksEmptyText:setVisible(works == nil)
    self.worksTotal:setVisible(works ~= nil)
    -- The total closes the list and is not a work.
    self.worksTitle:setText(string.format("%s: %d",
        getText("ads_log_tab_completed_works", "Completed works"), works ~= nil and #works.items - 1 or 0))
    setBounds(self.worksTitle, VISIT.X, top - 20, VISIT.WIDTH, 18)
    setBounds(self.worksDivider, VISIT.X, top - 24, VISIT.WIDTH, 1)
    top = top - VISIT.TITLE_HEIGHT
    if works ~= nil then
        local maxRows = hasState and VISIT.MAX_WORK_ROWS or math.floor((top - VISIT.BOTTOM) / rowStep) - 1
        local height = math.min(#self.workRows, maxRows) * rowStep - VISIT.ROW_SPACING
        setBounds(self.worksList, VISIT.X, top - height, VISIT.WIDTH, height)
        top = top - height - rowStep
        setBounds(self.worksTotal, VISIT.X, top, VISIT.WIDTH, VISIT.ROW_HEIGHT)
        self.worksTotalValue:setText(formatLogTotal(works.totalCost, works.hasChainOil))
        self.worksTotalValue:setTextColor(unpack(ADS_Utils.COLOR_WORKSHOP_POSITIVE))
        top = top - 12
    else
        setBounds(self.worksEmptySurface, VISIT.X, top - VISIT.ROW_HEIGHT, VISIT.WIDTH, VISIT.ROW_HEIGHT)
        setBounds(self.worksEmptyText, VISIT.X + 14, top - VISIT.ROW_HEIGHT, VISIT.WIDTH - 28, VISIT.ROW_HEIGHT)
        top = top - VISIT.ROW_HEIGHT - 12
    end
    self.stateTitle:setVisible(hasState)
    self.stateDivider:setVisible(hasState)
    self.stateTabs:setVisible(hasState)
    if hasState then
        setBounds(self.stateTitle, VISIT.X, top - 20, VISIT.WIDTH, 18)
        setBounds(self.stateDivider, VISIT.X, top - 24, VISIT.WIDTH, 1)
        top = top - VISIT.TITLE_HEIGHT - VISIT.TAB_HEIGHT
        setBounds(self.stateTabs, VISIT.X, top, VISIT.WIDTH, VISIT.TAB_HEIGHT)
        top = top - 8
        setBounds(self.detailsList, VISIT.X, VISIT.BOTTOM, VISIT.WIDTH, top - VISIT.BOTTOM)
        setBounds(self.emptyDetailsSurface, VISIT.X, top - VISIT.ROW_HEIGHT, VISIT.WIDTH, VISIT.ROW_HEIGHT)
        setBounds(self.emptyDetailsText, VISIT.X + 14, top - VISIT.ROW_HEIGHT, VISIT.WIDTH - 28, VISIT.ROW_HEIGHT)
    end
    self.detailsList:setVisible(hasState and #self.detailSections > 0)
    self.emptyDetailsSurface:setVisible(hasState and #self.detailSections == 0)
    self.emptyDetailsText:setVisible(hasState and #self.detailSections == 0)
end

function M:updateVisitPlate()
    local record = self:getSelectedLogRecord()
    -- Before the first visit the card describes the initialization record.
    local entry = record ~= nil and record.entry or ADS_Maintenance.getBaselineLogEntry(self.vehicle)
    local category = record ~= nil and record.categories[1] or nil
    self.visitIcon:setImageFilename(WORKSHOP_ICON_DIRECTORY
        .. (category ~= nil and category.icon or "summary/workshop_visit_snapshot.dds"))
    -- The stripe repeats the colour of the visit's mark in the timeline.
    setFill(self.visitAccent, category ~= nil and category.color or COLOR_NO_VISIT)
    self.visitTitle:setText(record ~= nil and getRecordTypeText(record)
        or getText("ads_log_record_details_title", "Condition snapshot"))
    self.visitDate:setText(entry ~= nil and ADS_Utils.formatVehicleDate(entry.date)
        .. LOG_TEXT_SEPARATOR .. getEntryHoursText(entry) or "")
    -- Without a cost the date takes its place at the right edge.
    setBounds(self.visitDate, record ~= nil and 490 or 632, 562, 190, 46)
    self.visitCost:setText(record ~= nil and formatLogTotal(record.totalCost, record.hasChainOil) or "")
end

-- SmoothListElement:reloadData(true) updates section heights but can keep
-- reusing an active cell built from the previous template (e.g. compact vs.
-- expanded or another tab). Clearing active items forces fresh template lookup.
local function reloadList(list, keepScroll)
    local viewOffset = keepScroll and list.viewOffset or nil
    if list.deleteListItems ~= nil then
        list:deleteListItems()
    end
    list:reloadData(true)
    if viewOffset ~= nil and viewOffset > 0 and list.viewOffset ~= viewOffset and list.scrollTo ~= nil then
        list:scrollTo(viewOffset)
    end
end

function M:updateDetails(keepScroll)
    self:rebuildDisplayRows()
    self:layoutVisit()
    self.consumablesTabSelection:setVisible(self.selectedTab == TAB_CONSUMABLES)
    self.componentsTabSelection:setVisible(self.selectedTab == TAB_COMPONENTS)
    self.performanceTabSelection:setVisible(self.selectedTab == TAB_PERFORMANCE)
    reloadList(self.detailsList, keepScroll)
end

function M:updateVisit()
    self:updateVisitPlate()
    self:updateDetails(false)
    reloadList(self.worksList, false)
end

function M:updateScreen()
    if self.vehicle == nil then return end
    self:rebuildVisibleLogData()
    if #self.logData == 0 then self.selectedLogIndex = nil
    elseif self.selectedLogIndex == nil or self.selectedLogIndex > #self.logData then self.selectedLogIndex = 1 end
    self:rebuildHistoricalData()
    local balanceText = g_i18n:formatMoney(g_currentMission:getMoney(), 0, true)
    self.balanceElement:setText(balanceText)
    ADS_Utils.updateMoneyBoxLayout(self.balanceTitleElement, self.balanceElement, self.moneyBox, self.moneyBoxBg, g_i18n:getText("ui_balance"), balanceText)
    self:updateHeader()
    self.consumablesTabIcon:setImageFilename(WORKSHOP_ICON_DIRECTORY .. "workshop_consumables.dds")
    self.componentsTabIcon:setImageFilename(WORKSHOP_ICON_DIRECTORY .. "workshop_components.dds")
    self.worksTotalIcon:setImageFilename(WORKSHOP_ICON_DIRECTORY .. "workshop_total_cost.dds")
    self.performanceTabIcon:setImageFilename(WORKSHOP_ICON_DIRECTORY .. "workshop_performance_max_speed.dds")
    centerTabContent(self.consumablesTabIcon, self.consumablesTabText)
    centerTabContent(self.componentsTabIcon, self.componentsTabText)
    centerTabContent(self.performanceTabIcon, self.performanceTabText)
    for _, list in ipairs({self.logTable, self.worksList, self.detailsList}) do
        list:setDataSource(self)
        list:setDelegate(self)
    end
    self:updateVisit()
    self.logTable:reloadData()
    if self.selectedLogIndex ~= nil then self.logTable:setSelectedItem(1, self.selectedLogIndex, false, false) end
    self.logTable:setVisible(#self.logData > 0)
    self.emptylogText:setVisible(#self.logData == 0)
end

-- ====================================================================
-- CALLBACKS
-- ====================================================================

function M:onRowClick(row)
    if row == nil or row.indexInSection == nil then return end
    self.selectedLogIndex, self.expandedRows, self.detailsListReloadPending = row.indexInSection, {}, nil
    self:rebuildHistoricalData()
    self:updateVisit()
end

-- The cursor picks the part of a row. Without a cursor the left part opens
-- first; the right one then has its own row.
function M:onClickDetailRow(list, section, index)
    local data = self.detailSections[section]
    local row = data ~= nil and data.rows[index] or nil
    if row == nil then return end
    local item = row.expanded or row[1]
    if row.expanded == nil and g_inputBinding:getShowMouseCursor() and g_lastMousePosX ~= nil
        and g_lastMousePosX > list.absPosition[1] + list.absSize[1] * 0.5 then
        item = row[2]
    end
    if item == nil or item.noExpand == true or item.metrics == nil then return end
    self.expandedRows[item] = not self.expandedRows[item] or nil
    self.detailsListReloadPending = true
end

function M:setSelectedTab(tab)
    self.selectedTab, self.expandedRows, self.detailsListReloadPending = tab, {}, nil
    self:updateDetails(false)
end

function M:onClickConsumables() self:setSelectedTab(TAB_CONSUMABLES) end
function M:onClickComponents() self:setSelectedTab(TAB_COMPONENTS) end
function M:onClickPerformance() self:setSelectedTab(TAB_PERFORMANCE) end

-- The shared header help also explains the performance readings and the
-- status of a part on hover.
function M:getHoveredSummaryTarget()
    local list = self.detailsList
    if not list:getIsVisible() then return nil end
    local function isHovered(element)
        return GuiUtils.checkOverlayOverlap(g_lastMousePosX, g_lastMousePosY,
            element.absPosition[1], element.absPosition[2], element.absSize[1], element.absSize[2])
    end
    if not isHovered(list) then return nil end
    local cell = list:getElementAtScreenPosition(g_lastMousePosX, g_lastMousePosY)
    for column = 1, COLUMN_COUNT do
        local name = self.selectedTab == TAB_PERFORMANCE and "spec" .. column .. "Label" or "part" .. column .. "Status"
        local label = cell ~= nil and cell:getAttribute(name) or nil
        if label ~= nil and label.adsTooltipTarget ~= nil and label:getIsVisible()
            and isHovered(label) then
            return label.adsTooltipTarget, label
        end
    end
    return nil
end

-- Places the split of the total cost between the title and the text of its
-- help and returns the height it takes there.
function M:layoutSummaryTooltip(target, x, y)
    local isCost = target.row == "summaryLogCostRow"
    self.costTipRows:setVisible(isCost)
    if not isCost then return 0 end
    self.costTipRows:setPosition(x, y)
    return GuiUtils.getNormalizedScreenValues(string.format("0px %dpx", COST_TIP_HEIGHT))[2]
end

function M:onClickBack() self:close() end
function M:update(dt)
    M:superClass().update(self, dt)
    if self.detailsListReloadPending then
        self.detailsListReloadPending = nil
        self:updateDetails(true)
    end
    ADS_VehicleSummaryTooltip.update(self, dt)
end

function M:onOpen()
    ADS_VehicleSummaryTooltip.hide(self, true)
    M:superClass().onOpen(self)
    g_messageCenter:subscribe(MessageType.MONEY_CHANGED, self.updateScreen, self)
end
function M:onClose()
    ADS_VehicleSummaryTooltip.hide(self, true)
    self.vehicle, self.logData, self.selectedEntry = nil, nil, nil
    self.expandedRows = {}
    self.detailsListReloadPending = nil
    g_messageCenter:unsubscribeAll(self)
    M:superClass().onClose(self)
end

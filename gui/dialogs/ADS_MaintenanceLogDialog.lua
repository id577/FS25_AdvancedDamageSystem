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

local TAB_CONSUMABLES, TAB_COMPONENTS, TAB_WORKS = 1, 2, 3

local CONSUMABLE_NAMES = {
    motorOil = "ads_ws_consumable_motor_oil",
    transmissionHydraulicOil = "ads_ws_consumable_transmission_hydraulic_oil",
    hydraulicOil = "ads_ws_consumable_hydraulic_oil",
    coolant = "ads_ws_consumable_coolant",
    oilFilter = "ads_ws_consumable_oil_filter",
    transmissionHydraulicOilFilter = "ads_ws_consumable_transmission_hydraulic_filter",
    hydraulicOilFilter = "ads_ws_consumable_hydraulic_filter",
    airFilter = "ads_ws_consumable_air_filter",
    fuelFilter = "ads_ws_consumable_fuel_filter",
    workUnitLubrication = "ads_ws_consumable_work_unit_lubrication",
    chassisLubrication = "ads_ws_consumable_chassis_lubrication",
    loaderLubrication = "ads_ws_consumable_loader_lubrication",
    hitchLubrication = "ads_ws_consumable_hitch_lubrication",
    implementJointLubrication = "ads_lubrication_point_implement_joints",
    implementBearingLubrication = "ads_lubrication_point_implement_bearings",
    implementChainLubrication = "ads_lubrication_point_seed_chain",
    seedMeterCleanliness = "ads_seed_meter",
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
    cleanSeedMeter = "ads_seed_meter_action",
    tightenFasteners = "ads_ws_detail_tighten",
    additionalWork = "ads_ws_additional_work",
    -- Hired-worker self-service only (ADS_Maintenance.BLOW_OUT_LOG_PROCEDURE_TYPE).
    blowOut = "ads_log_work_blow_out"
}

local CONSUMABLE_SECTIONS = {
    {id = "fluids", titleKey = "ads_log_section_fluids", ids = {
        motorOil = true, transmissionHydraulicOil = true, hydraulicOil = true, coolant = true
    }},
    {id = "filters", titleKey = "ads_log_section_filters_battery", ids = {
        oilFilter = true, transmissionHydraulicOilFilter = true, hydraulicOilFilter = true,
        airFilter = true, fuelFilter = true, battery = true
    }},
    {id = "lubrication", titleKey = "ads_log_section_lubrication", ids = {
        workUnitLubrication = true, chassisLubrication = true,
        loaderLubrication = true, hitchLubrication = true,
        implementJointLubrication = true, implementBearingLubrication = true, implementChainLubrication = true
    }},
    {id = "other", titleKey = "ads_ws_section_other", ids = {
        implementFasteners = true, seedMeterCleanliness = true
    }}
}

local CONSUMABLE_KINDS = {
    motorOil = "fluid", transmissionHydraulicOil = "fluid", hydraulicOil = "fluid", coolant = "fluid",
    oilFilter = "filter", transmissionHydraulicOilFilter = "filter", hydraulicOilFilter = "filter",
    airFilter = "filter", fuelFilter = "filter", battery = "battery",
    workUnitLubrication = "lubrication", chassisLubrication = "lubrication",
    loaderLubrication = "lubrication", hitchLubrication = "lubrication",
    implementJointLubrication = "lubrication", implementBearingLubrication = "lubrication",
    implementChainLubrication = "lubrication", seedMeterCleanliness = "cleaning",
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
    clean = "ads_seed_meter_required",
    tighten = "ads_ws_status_tighten",
    attention = "ads_ws_component_status_attention",
    normal = "ads_ws_component_status_normal"
}

-- Tier chip of a work row sits between the work type and the price columns.
local WORK_BADGE_LAYOUT = {
    NAME_X = 355,
    MAX_RIGHT = 668,
    HEIGHT = 12,
    PADDING = 4,
    GAP = 6,
    MIN_WIDTH = 18
}

-- ====================================================================
-- HISTORICAL DATA BUILDERS
-- ====================================================================

local function getText(key, fallback)
    local value = key ~= nil and g_i18n:getText(key) or nil
    if value == nil or value == "" or value == key then return fallback or tostring(key or "") end
    return value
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

local function formatPairValue(currentValue, nominalValue, unit)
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
            icon = "workshop_repair.dds",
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
            icon = "workshop_overview.dds",
            color = {1.00, 0.727, 0.028, 1},
            statusType = statusTypes.INSPECTION,
            procedureTypes = {procedureTypes.INSPECTION}
        },
        {
            labelKey = "ads_log_type_maintenance",
            fallback = "Service",
            icon = "workshop_maintenance.dds",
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
            icon = "workshop_supplies_diagnostics.dds",
            color = {0.85, 0.5, 0.15, 1},
            procedureTypes = {"orderCharges"}
        },
        {
            labelKey = "ads_log_type_tuning",
            fallback = "Tuning",
            icon = "workshop_additional_works.dds",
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
        icon = "workshop_service_log_entry.dds",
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
    return row
end

local function applyStatusDescription(row, statusId, descriptionKey)
    local key = descriptionKey or STATUS_DESCRIPTIONS[statusId]
        or STATUS_DESCRIPTIONS.notInspected
    row.description = getText(key, row.description)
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
            elseif kind == "cleaning" then
                metrics = {createMetric("ads_seed_meter_cleanliness", "Cleanliness", state.level, false, true)}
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
                or (SERVICE_ICON_DIRECTORY .. "consumables/" .. id .. ".dds")
            local row = {
                name = getText(ADS_Consumables.getConsumableNameKey(vehicle, id, CONSUMABLE_NAMES[id]), id),
                sizeBadge = kind ~= "fasteners" and kind ~= "cleaning" and ADS_Utils.getConsumableSizeBadge(vehicle, id) or nil,
                tierBadge = kind ~= "fasteners" and kind ~= "cleaning" and ADS_Utils.getTierBadge("consumable",
                    getConsumableTier(vehicle, id, state), id) or nil,
                icon = iconFilename,
                metrics = metrics,
                description = getText("ads_ws_detail_consumable_unknown_description",
                    "The consumable state at this entry is unavailable.")
            }
            local statusId = recommendation == "critical" and "fault"
                or (recommendation == "recommended" and "attention" or "normal")
            applyStatusPresentation(row, statusId, statusKind)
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
                name = getText(definition.name, id),
                tierBadge = ADS_Utils.getTierBadge("component", state.partType),
                icon = SERVICE_ICON_DIRECTORY .. "components/" .. id .. ".dds",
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
    if entry.isManualService == true and (tonumber(entry.liters) or 0) > 0 then
        workTypeText = string.format("%s%s%.1f %s", workTypeText, LOG_TEXT_SEPARATOR,
            entry.liters, getText("ads_ws_liters_unit", "l"))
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
            and (SERVICE_ICON_DIRECTORY .. "components/" .. entry.targetId .. ".dds")
            or (SERVICE_ICON_DIRECTORY .. "consumables/" .. entry.targetId .. ".dds"),
        workType = workTypeText,
        sizeBadge = ADS_Utils.getConsumableSizeBadge(vehicle, entry.targetId),
        tierBadge = ADS_Utils.getTierBadge(
            component ~= nil and "component" or "consumable",
            entry.optionTwo,
            entry.targetId),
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
    local items, totalCost = {}, 0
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
            local row = buildWorkRow(vehicle, candidate)
            if row ~= nil then
                items[#items + 1] = row
                totalCost = totalCost + (tonumber(candidate.price) or 0)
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
        totalCost = totalCost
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
    ads_report_system_condition_hydraulic = {
        descriptionKey = "ads_log_spec_desc_hydraulic",
        icon = "workshop_performance_hydraulics.dds"
    },
    ads_report_vehicle_spec_max_alternator_current = {
        descriptionKey = "ads_log_spec_desc_alternator",
        icon = "workshop_performance_alternator_current.dds"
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

function M.buildHistoricalVehicleSpecs(vehicle, reportEntry, strictHistorical)
    local data = {}
    if vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement ~= nil then return data end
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
    local function getComponentEfficiency(componentId)
        local state = reportComponents[componentId]
        if state == nil and strictHistorical then return nil end
        return math.clamp(tonumber(state ~= nil and state.efficiency) or 1, 0, 1)
    end
    local function add(spec) data[#data + 1] = spec end
    local function effectRatio(effectId)
        local value = getEffectValue(activeEffects, effectId)
        if value == nil and strictHistorical and not hasEffectSnapshot then return nil end
        return 1 + (value or 0)
    end
    local function addTextSpec(specKey, textKey, ratio, group)
        add({key = specKey, kind = "text", textKey = textKey,
            ratio = ratio ~= nil and clampUnitRatio(ratio) or nil,
            stdVisible = false, group = group})
    end
    local function addJoinedTextSpec(specKey, textKeys, ratio, group)
        add({key = specKey, kind = "text", textKeys = textKeys,
            textKey = textKeys[1],
            ratio = ratio ~= nil and clampUnitRatio(ratio) or nil,
            stdVisible = false, group = group})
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

    local powerRatio = effectRatio("ENGINE_TORQUE_MODIFIER")
    add({key = "ads_report_system_condition_power", kind = "pair",
        currentValue = powerRatio ~= nil and math.max(peakPowerHp * powerRatio, 0) or nil,
        nominalValue = peakPowerHp, ratio = powerRatio, unit = "hp",
        stdVisible = true, group = GROUP_ENGINE})
    -- An inverted scale in percent of the nominal: `ideal` fills the bar,
    -- `barMax` empties it, and `low`/`mid`/`high` are the green, yellow and
    -- orange color thresholds of the value.
    add({key = "ads_report_system_condition_consumption", kind = "ratio",
        value = effectRatio("FUEL_CONSUMPTION_MODIFIER"), stdVisible = false,
        inverted = true, ideal = 100, barMax = 150, low = 105, mid = 110, high = 115,
        group = GROUP_ENGINE})

    -- The most severe active symptom names the state and brings its own fixed
    -- bar step: seizure risk 0%, stalling 25%, hesitation 50% and hunting idle
    -- 75%. The effect strength itself does not scale the reading.
    local ENGINE_STABILITY_EFFECTS = {
        {"ENGINE_SEIZURE_CHANCE", "ads_report_engine_seizure", 0},
        {"ENGINE_STALLS_CHANCE", "ads_report_engine_stalls", 0.25},
        {"ENGINE_HESITATION_CHANCE", "ads_report_engine_hesitation", 0.5},
        {"IDLE_HUNTING_EFFECT", "ads_report_engine_idle_hunting", 0.75}
    }
    local stabilityTextKey, stabilityRatio = nil, nil
    for _, effect in ipairs(ENGINE_STABILITY_EFFECTS) do
        if getEffectValue(activeEffects, effect[1]) ~= nil then
            stabilityTextKey = effect[2]
            stabilityRatio = effect[3]
            break
        end
    end
    if stabilityTextKey == nil then
        stabilityTextKey = "ads_report_state_optimal"
        stabilityRatio = strictHistorical and not hasEffectSnapshot and nil or 1
    end
    addTextSpec("ads_report_system_condition_engine_stability", stabilityTextKey,
        stabilityRatio, GROUP_ENGINE)

    -- The hard-start effect carries the added crank delay in seconds and reads
    -- through a ten-second window.
    local startingTextKey, startingRatio = nil, nil
    if getEffectValue(activeEffects, "STARTER_FULL_FAILURE_EFFECT") ~= nil then
        startingTextKey, startingRatio = "ads_report_starting_failed", 0
    elseif getEffectValue(activeEffects, "STARTER_ENGAGEMENT_FAILURE_EFFECT") ~= nil then
        startingTextKey, startingRatio = "ads_report_starting_starter_fault", 0.4
    else
        -- A zero-delay entry (the cold-engine marker) is not a hard start.
        local hardStart = getEffectValue(activeEffects, "ENGINE_HARD_START_MODIFIER")
        if hardStart ~= nil and (tonumber(hardStart) or 0) > 0 then
            startingTextKey = "ads_report_starting_hard"
            startingRatio = 1 - math.clamp((tonumber(hardStart) or 0) / 10, 0, 1)
        end
    end
    if startingTextKey == nil then
        startingTextKey = "ads_report_state_optimal"
        startingRatio = strictHistorical and not hasEffectSnapshot and nil or 1
    end
    addTextSpec("ads_report_system_condition_starting", startingTextKey,
        startingRatio, GROUP_ENGINE)

    local transmissionEffects = {
        {"CLUTCH_SLIP_EFFECT", "ads_report_transmission_slipping", function(value) return 1 - value end},
        {"GEAR_SHIFT_FAILURE_CHANCE", "ads_report_transmission_shifting_impaired", function(value) return 1 - value end},
        {"GEAR_REJECTION_CHANCE", "ads_report_transmission_gear_rejection", function(value) return value / 20 end},
        {"TRANSMISSION_ENGAGEMENT_LAG_AND_HARSH_EFFECT", "ads_report_transmission_shift_delay", function(value) return 1 - value end},
        {"CVT_SLIP_EFFECT", "ads_report_transmission_cvt_slipping", function(value) return 1 - value end},
        {"CVT_MAX_RATIO_MODIFIER", "ads_report_transmission_cvt_ratio_limited", function(value) return 1 - value end},
        {"CVT_PRESSURE_DROP_CHANCE", "ads_report_transmission_cvt_pressure_instability", function(value) return value / 2 end}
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
        local totalGearCount = forwardGearCount + reverseGearCount
        local gearAvailable, gearRatio = nil, nil
        local getUnavailableGearStages = ADS_VehiclePerformance ~= nil
            and ADS_VehiclePerformance.getUnavailableGearStages or nil
        local unavailableValue = getEffectValue(activeEffects, "GEAR_STAGE_UNAVAILABLE_EFFECT")
        if getUnavailableGearStages ~= nil then
            if unavailableValue ~= nil then
                local blocked = #getUnavailableGearStages(forwardGearCount, unavailableValue)
                    + #getUnavailableGearStages(reverseGearCount, unavailableValue)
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
    -- driver-visible symptom and must not reduce the response reading.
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
    addTextSpec("ads_report_system_condition_steering", steeringTextKey,
        steeringResponse, GROUP_CHASSIS)

    -- The estimate applies the recorded transmission tuning lift before the
    -- recorded fractional speed reduction, matching the runtime order.
    local nominalSpeedMps = type(motor) == "table"
        and tonumber(motor.maxForwardSpeedOrigin or motor.maxForwardSpeed) or nil
    if nominalSpeedMps ~= nil and nominalSpeedMps > 0 then
        local estimatedSpeedMps = nil
        if not strictHistorical or hasEffectSnapshot then
            local estimateMaximumSpeed = ADS_VehiclePerformance ~= nil
                and ADS_VehiclePerformance.estimateMaximumSpeed or nil
            if estimateMaximumSpeed ~= nil then
                estimatedSpeedMps = estimateMaximumSpeed(nominalSpeedMps, activeEffects)
            end
        end
        local nominalSpeedKph = nominalSpeedMps * 3.6
        local speedRatio = estimatedSpeedMps ~= nil
            and estimatedSpeedMps / nominalSpeedMps or nil
        add({key = "ads_report_system_condition_max_speed", kind = "pair",
            currentValue = estimatedSpeedMps ~= nil and estimatedSpeedMps * 3.6 or nil,
            nominalValue = nominalSpeedKph, ratio = speedRatio, unit = "km/h",
            stdVisible = true, group = GROUP_CHASSIS})
    end

    if ADS_Components.hasComponent(vehicle, "mainHydraulicPump") then
        -- The bar measures movement speed only. Load-holding drift is a
        -- separate symptom, so it can accompany either reduced or failed
        -- movement without reducing an otherwise full speed bar.
        local hydraulicSpeed = getEffectValue(activeEffects, "HYDRAULIC_SPEED_MODIFIER")
        -- A worn or failing pump or valve block loses delivery in the
        -- simulation; the reading shows it as the speed loss the legacy model
        -- would apply.
        local scaled, direct = 0, 0
        local hasSimulatedLoss = false
        -- Leaking hitch or boom cylinders slow only their function: a partial loss.
        for _, effectId in ipairs({"HYDRAULIC_PUMP_LEAKAGE_EFFECT", "HYDRAULIC_VALVE_LEAKAGE_EFFECT",
                "HYDRAULIC_RELIEF_PRESSURE_LOSS", "HITCH_CYLINDER_LEAKAGE_EFFECT",
                "WORK_EQUIPMENT_CYLINDER_LEAKAGE_EFFECT"}) do
            local value = getEffectValue(activeEffects, effectId)
            if value ~= nil then hasSimulatedLoss, scaled = true, scaled + (tonumber(value) or 0) end
        end
        for _, effectId in ipairs({"HYDRAULIC_PUMP_DELIVERY_LOSS", "HYDRAULIC_VALVE_BLOCK_FAILED",
                "HYDRAULIC_VALVE_OPENING_LOSS"}) do
            local value = getEffectValue(activeEffects, effectId)
            if value ~= nil then hasSimulatedLoss, direct = true, direct + (tonumber(value) or 0) end
        end
        -- A cracked hose is a partial loss, a burst one stops the work hydraulics.
        local hoseLeakage = getEffectValue(activeEffects, "HYDRAULIC_HOSE_LEAKAGE_EFFECT")
        if hoseLeakage ~= nil then
            hasSimulatedLoss = true
            local value = tonumber(hoseLeakage) or 0
            if value >= 1 then direct = direct + 1 else scaled = scaled + value end
        end
        if hasSimulatedLoss then
            local loss = scaled * ADS_Config.HYDRAULICS.PUMP.LEGACY_SPEED_SCALE + direct
            hydraulicSpeed = math.max((tonumber(hydraulicSpeed) or 0) - loss, -1)
        end
        local hydraulicDrift = getEffectValue(activeEffects, "HYDRAULIC_HOLD_DRIFT_EFFECT")
        local hydraulicRatio = nil
        if hydraulicSpeed ~= nil then
            hydraulicRatio = math.clamp(1 + (tonumber(hydraulicSpeed) or 0), 0, 1)
        elseif not strictHistorical or hasEffectSnapshot then
            hydraulicRatio = 1
        end
        local hasHydraulicDrift = (tonumber(hydraulicDrift) or 0) > 0
        local hydraulicTextKey = "ads_report_state_optimal"
        if hydraulicRatio == 0 then
            hydraulicTextKey = hasHydraulicDrift
                and "ads_report_hydraulic_no_movement_and_drift"
                or "ads_report_hydraulic_no_movement"
        elseif hydraulicSpeed ~= nil and (tonumber(hydraulicSpeed) or 0) < 0 then
            hydraulicTextKey = hasHydraulicDrift
                and "ads_report_hydraulic_slow_and_drift"
                or "ads_report_hydraulic_slow"
        elseif hasHydraulicDrift then
            hydraulicTextKey = "ads_report_hydraulic_drift"
        end
        addTextSpec("ads_report_system_condition_hydraulic", hydraulicTextKey,
            hydraulicRatio, GROUP_HYDRAULICS)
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
        addTextSpec("ads_report_system_condition_pto", ptoTextKey,
            ptoRatio, GROUP_HYDRAULICS)
    end

    if AdvancedDamageSystem.getVehicleCapability(vehicle, "hasHarvestProcessingSystem") then
        add({key = "ads_report_system_condition_harvest", kind = "ratio",
            value = effectRatio("YIELD_REDUCTION_MODIFIER"), stdVisible = false,
            group = GROUP_WORK_SYSTEMS})
    end
    if AdvancedDamageSystem.getVehicleCapability(vehicle, "hasUnloadingAuger") then
        if isBooleanEffectActive(activeEffects, "UNLOADING_AUGER_FAILURE") then
            addTextSpec("ads_report_system_condition_unloading",
                "ads_report_unloading_failed", 0, GROUP_WORK_SYSTEMS)
        else
            add({key = "ads_report_system_condition_unloading", kind = "ratio",
                value = effectRatio("UNLOADING_SPEED_MODIFIER"), stdVisible = false,
                group = GROUP_WORK_SYSTEMS})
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
        coolingRatio, GROUP_COOLING)

    -- Leaks and fluid consumption; the third table entry is the full-scale
    -- reference of the additive consumption rate.
    local FLUID_LOSS_EFFECTS = {
        {"COOLANT_LEAK_RATE_MODIFIER", "ads_report_fluid_coolant_leak", 2},
        {"HYDRAULIC_OIL_CONSUMPTION_MODIFIER", "ads_report_fluid_hydraulic_consumption", 50},
        {"TRANSMISSION_OIL_CONSUMPTION_MODIFIER", "ads_report_fluid_transmission_consumption", 50},
        {"MOTOR_OIL_CONSUMPTION_MODIFIER", "ads_report_fluid_oil_consumption", 10}
    }
    local fluidTextKeys = {}
    local maximumFluidLoss = 0
    for _, effect in ipairs(FLUID_LOSS_EFFECTS) do
        local value = getEffectValue(activeEffects, effect[1])
        if value ~= nil and value > 0 then
            fluidTextKeys[#fluidTextKeys + 1] = effect[2]
            maximumFluidLoss = math.max(maximumFluidLoss,
                math.clamp(value / effect[3], 0, 1))
        end
    end
    if #fluidTextKeys == 0 then
        fluidTextKeys[1] = "ads_report_state_optimal"
    end
    local fluidRatio = nil
    if not strictHistorical or hasEffectSnapshot then
        fluidRatio = 1 - maximumFluidLoss
    end
    addJoinedTextSpec("ads_report_system_condition_fluid_losses", fluidTextKeys,
        fluidRatio, GROUP_COOLING)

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
        nominalValue = nominalBatteryCapacityAh, ratio = batteryCapacityRatio, unit = "Ah",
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
        nominalValue = nominalAlternatorCurrent, ratio = alternatorRatio, unit = "A",
        textKeys = alternatorTextKeys,
        stdVisible = false, group = GROUP_ELECTRICAL})
    if knowledgeLevel < ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS then
        for _, spec in ipairs(data) do
            local basicVisible = knowledgeLevel >= ADS_Maintenance.INSPECTION_LEVELS.CONSUMABLES
                or (knowledgeLevel >= ADS_Maintenance.INSPECTION_LEVELS.BREAKDOWNS and spec.consumableVisible == true)
            if not basicVisible
                or spec.stdVisible ~= true then
                spec.value, spec.ratio, spec.currentValue = nil, nil, nil
            end
        end
    end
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
        spec.colorIndex = getColorIndex(spec)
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

local function buildVehicleSpecRows(vehicle, entry)
    local rows = {}
    for _, spec in ipairs(M.buildHistoricalVehicleSpecs(vehicle, entry, true)) do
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
                value = formatPairValue(spec.currentValue, spec.nominalValue, spec.unit)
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
            badWhenHigh = false
        }
    end
    return rows
end
local function getResolvedBreakdownsCount(entries)
    local total = 0
    for _, entry in ipairs(entries or {}) do
        if entry ~= nil and entry.isCompleted ~= false and entry.type == AdvancedDamageSystem.STATUS.REPAIR then
            for _, breakdownId in ipairs(entry.conditionData ~= nil and entry.conditionData.selectedBreakdowns or {}) do
                if breakdownId ~= nil then total = total + 1 end
            end
        end
    end
    return total
end

local function getCompletedServicesCount(entries)
    local total = 0
    for _, entry in ipairs(entries or {}) do
        if entry ~= nil and entry.isCompleted ~= false
            and entry.type == AdvancedDamageSystem.STATUS.MAINTENANCE
            and isLogEntryVisible(entry) then
            total = total + 1
        end
    end
    return total
end

-- ====================================================================
-- DIALOG LIFECYCLE
-- ====================================================================

function M.register()
    local dialog = M.new()
    g_gui:loadGui(modDirectory .. "gui/dialogs/ADS_MaintenanceLogDialog.xml", "ADS_MaintenanceLogDialog", dialog)
    local vehicleSummaryIcons = {
        {dialog.vehicleValueIcon, "workshop_total_cost.dds"},
        {dialog.vehicleAgeIcon, "workshop_log_date.dds"},
        {dialog.operatingHoursIcon, "workshop_log_hours.dds"},
        {dialog.serviceIntervalIcon, "workshop_service_interval_monochrome.dds"},
        {dialog.totalCostIcon, "workshop_total_cost.dds"},
        {dialog.costPerHourIcon, "workshop_work_time.dds"},
        {dialog.servicesCompletedIcon, "workshop_completed_work.dds"},
        {dialog.totalBreakdownsIcon, "workshop_repair.dds"}
    }
    for _, entry in ipairs(vehicleSummaryIcons) do
        if entry[1] ~= nil and entry[1].setImageFilename ~= nil then
            entry[1]:setImageFilename(WORKSHOP_ICON_DIRECTORY .. entry[2])
        end
    end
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
        end
    end
    for _, record in ipairs(self.logData) do
        record.categories = getRecordCategories(record)
    end
end

-- ====================================================================
-- DATA SOURCE
-- ====================================================================

function M:getSelectedLogEntry()
    local record = self.selectedLogIndex ~= nil
        and self.logData[#self.logData - self.selectedLogIndex + 1] or nil
    return record ~= nil and record.entry or nil
end

function M:rebuildHistoricalData()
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
        self.selectedTab = TAB_WORKS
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

local TAB_ICON_SIZE = 18
local TAB_ICON_GAP = 6

-- Keeps the icon and label of a tab button as one centered group.
local function centerTabContent(icon, text, buttonWidth)
    if icon == nil or text == nil then return end
    local pixel = GuiUtils.getNormalizedScreenValues("1px 1px")
    local pixelWidth = pixel ~= nil and pixel[1] or nil
    if pixelWidth == nil or pixelWidth <= 0 or pixelWidth >= 0.1 then return end

    local textWidth = text:getTextWidth(false) / pixelWidth
    local contentWidth = TAB_ICON_SIZE + TAB_ICON_GAP + textWidth
    local contentX = math.max((buttonWidth - contentWidth) * 0.5, 0)
    local iconPosition = GuiUtils.getNormalizedScreenValues(
        string.format("%dpx 0px", math.floor(contentX + 0.5)))
    icon:setPosition(iconPosition[1], icon.position[2])

    local textPosition = GuiUtils.getNormalizedScreenValues(
        string.format("%dpx 0px", math.floor(contentX + TAB_ICON_SIZE + TAB_ICON_GAP + 0.5)))
    local textSize = GuiUtils.getNormalizedScreenValues(
        string.format("%dpx 34px", math.ceil(textWidth) + 2))
    text:setPosition(textPosition[1], textPosition[2])
    text:setSize(textSize[1], textSize[2])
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
    self.vehicleImageBg:setImageFilename(modDirectory .. "images/pictures/backgrounds/workshopVehicleBackground.dds")
    self.vehicleImage:setImageFilename(self.vehicle:getImageFilename())
    self.historyTitleIcon:setImageFilename(WORKSHOP_ICON_DIRECTORY .. "workshop_service_history.dds")
    self.detailsTitleIcon:setImageFilename(WORKSHOP_ICON_DIRECTORY .. "workshop_condition_snapshot.dds")
    self.specsTitleIcon:setImageFilename(WORKSHOP_ICON_DIRECTORY .. "workshop_performance_snapshot.dds")
    self.consumablesTabIcon:setImageFilename(WORKSHOP_ICON_DIRECTORY .. "workshop_consumables.dds")
    self.componentsTabIcon:setImageFilename(WORKSHOP_ICON_DIRECTORY .. "workshop_components.dds")
    self.worksTabIcon:setImageFilename(WORKSHOP_ICON_DIRECTORY .. "workshop_completed_work.dds")
    centerTabContent(self.consumablesTabIcon, self.consumablesTabText, 244)
    centerTabContent(self.componentsTabIcon, self.componentsTabText, 244)
    centerTabContent(self.worksTabIcon, self.worksTabText, 244)
    self.vehicleNameValue:setText(self.vehicle:getFullName())
    ADS_Utils.applyVehicleWarrantyBadge(self.vehicle, self.vehicleNameValue,
        self.vehicleWarrantyBadge, self.vehicleWarrantyBadgeText,
        self.vehicleLeasingBadge, self.vehicleLeasingBadgeText)
    self.operatingHoursValue:setText(ADS_Utils.formatVehicleOperatingHours(self.vehicle)
        .. " " .. getText("ads_ws_hours_unit", "h"))
    self.vehicleAgeElement:setText(string.format("%d %s", math.floor(tonumber(self.vehicle.age) or 0), getText("ads_ws_age_unit", "months")))
    local sellPrice = self.vehicle.getSellPrice ~= nil and tonumber(self.vehicle:getSellPrice()) or 0
    local purchasePrice = self.vehicle.getPrice ~= nil and tonumber(self.vehicle:getPrice()) or sellPrice
    local currentValue = math.min(math.floor(sellPrice * EconomyManager.DIRECT_SELL_MULTIPLIER), purchasePrice)
    local currentValueText = g_i18n:formatMoney(currentValue, 0, true, false)
    local storeItem = g_storeManager ~= nil and g_storeManager:getItemByXMLFilename(self.vehicle.configFileName) or nil
    local newPrice = nil
    if storeItem ~= nil then
        newPrice = StoreItemUtil.getDefaultPrice(storeItem, self.vehicle.configurations)
        if newPrice == nil or newPrice <= 0 then newPrice = storeItem.price end
    end
    self.vehicleValueElement:setText(newPrice ~= nil and newPrice > 0
        and string.format("%s / %s", currentValueText, g_i18n:formatMoney(newPrice, 0, true, false))
        or currentValueText)
    self.serviceIntervalValueElement:setText(self.vehicle.spec_AdvancedDamageSystem ~= nil
        and ADS_Utils.formatServiceInterval(self.vehicle) or "-")
    local allEntries, totalCost = ADS_Maintenance.getVehicleSpec(self.vehicle).maintenanceLog or {}, 0
    for _, entry in ipairs(allEntries) do
        totalCost = totalCost + (tonumber(entry.price) or 0)
    end
    local totalCostText = g_i18n:formatMoney(totalCost, 0, true)
    self.totalCostValue:setText(totalCostText)
    local totalCostBadgeApplied = ADS_Utils.applyValueBadge ~= nil
        and ADS_Utils.applyValueBadge(
            self.totalCostBadge,
            self.totalCostBadgeText,
            totalCostText,
            {0.01, 0.01, 0.01, 1},
            210,
            10,
            14
        ) or false
    self.totalCostValue:setVisible(not totalCostBadgeApplied)
    -- The ownership cost per operating hour counts from the initialization
    -- record, so pre-ownership hours do not dilute the figure.
    local baselineEntry = allEntries[1]
    local baselineOperatingHours = baselineEntry ~= nil
        and baselineEntry.conditionData ~= nil
        and (tonumber(baselineEntry.conditionData.operatingHours) or 0)
        or 0
    local operatingHours = math.max(
        ADS_Utils.getOperatingHours(self.vehicle) - baselineOperatingHours,
        0
    )
    local costPerHour = operatingHours > 0 and totalCost / operatingHours or 0
    local costPerHourText = g_i18n:formatMoney(costPerHour, 0, true)
        .. " / " .. getText("ads_ws_hours_unit", "h")
    self.costPerHourValue:setText(costPerHourText)
    local costPerHourBadgeApplied = ADS_Utils.applyValueBadge ~= nil
        and ADS_Utils.applyValueBadge(
            self.costPerHourBadge,
            self.costPerHourBadgeText,
            costPerHourText,
            {0.01, 0.01, 0.01, 1},
            210,
            10,
            14
        ) or false
    self.costPerHourValue:setVisible(not costPerHourBadgeApplied)
    local servicesText = tostring(getCompletedServicesCount(allEntries))
    self.servicesCompletedValue:setText(servicesText)
    local servicesBadgeApplied = ADS_Utils.applyValueBadge ~= nil
        and ADS_Utils.applyValueBadge(
            self.servicesCompletedBadge,
            self.servicesCompletedBadgeText,
            servicesText,
            {0.01, 0.01, 0.01, 1},
            210,
            10,
            14
        ) or false
    self.servicesCompletedValue:setVisible(not servicesBadgeApplied)

    local breakdownsText = tostring(getResolvedBreakdownsCount(allEntries))
    self.totalBreakdownsCountValue:setText(breakdownsText)
    local breakdownsBadgeApplied = ADS_Utils.applyValueBadge ~= nil
        and ADS_Utils.applyValueBadge(
            self.totalBreakdownsBadge,
            self.totalBreakdownsBadgeText,
            breakdownsText,
            {0.01, 0.01, 0.01, 1},
            210,
            10,
            14
        ) or false
    self.totalBreakdownsCountValue:setVisible(not breakdownsBadgeApplied)
    for _, list in ipairs({self.logTable, self.detailsList, self.vehicleSpecsList}) do
        list:setDataSource(self); list:setDelegate(self)
        if list == self.detailsList and list.deleteListItems ~= nil then list:deleteListItems() end
        list:reloadData(list == self.detailsList)
    end
    if self.selectedLogIndex ~= nil then self.logTable:setSelectedItem(1, self.selectedLogIndex, false, false) end
    self.logTable:setVisible(#self.logData > 0); self.emptylogText:setVisible(#self.logData == 0)
    self.vehicleSpecsList:setVisible(#self.vehicleSpecRows > 0)
    self.emptySpecsText:setVisible(#self.vehicleSpecRows == 0)
    self:updateTabState()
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

local function setAttributeImageColor(cell, attributeName, color)
    local element = cell ~= nil and cell:getAttribute(attributeName) or nil
    if element == nil or color == nil then return end
    element:setImageColor(nil, color[1], color[2], color[3], color[4])
end

local function setAttributePixelPosition(cell, attributeName, x, y)
    local element = cell ~= nil and cell:getAttribute(attributeName) or nil
    if element == nil then return nil end
    local normalized = GuiUtils.getNormalizedScreenValues(
        string.format("%dpx %dpx", x, y), element.position)
    element:setPosition(normalized[1], normalized[2])
    return element
end

function M:getCurrentSections()
    if self.selectedTab == TAB_COMPONENTS then return self.componentSections end
    if self.selectedTab == TAB_WORKS then return self.workSections end
    return self.consumableSections
end

function M:getNumberOfSections(list)
    if list == self.detailsList then return #self:getCurrentSections() end
    return 1
end

function M:getTitleForSectionHeader(list, section)
    local data = self:getCurrentSections()[section]
    return data ~= nil and data.title or ""
end

function M:populateSectionHeader(list, section, cell)
    local data = self:getCurrentSections()[section]
    setAttributeText(cell, "sectionTitle", data ~= nil and data.title or "")
end

function M:getNumberOfItemsInSection(list, section)
    if list == self.logTable then return #self.logData end
    if list == self.vehicleSpecsList then return #self.vehicleSpecRows end
    local data = self:getCurrentSections()[section]
    return data ~= nil and #data.items or 0
end

function M:getCellTypeForItemInSection(list, section, index)
    if list ~= self.detailsList then return list == self.logTable and "logRowTemplate" or "specRowTemplate" end
    if self.selectedTab == TAB_WORKS then
        local data = self:getCurrentSections()[section]
        local row = data ~= nil and data.items[index] or nil
        return row ~= nil and row.isTotal == true and "worksTotalTemplate" or "workRowTemplate"
    end
    local data = self:getCurrentSections()[section]
    local row = data ~= nil and data.items[index] or nil
    return row ~= nil and self.expandedRows[row] == true and "detailExpandedRowTemplate" or "detailRowTemplate"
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

-- Mirrors the workshop detail card: metrics are stacked on the left and the
-- condition text moves up when fewer metric rows are used.
local function populateExpandedMetrics(cell, row)
    local metrics = row.metrics or {}
    local metricCount = math.min(#metrics, 3)
    for metricIndex = 1, 3 do
        local metric = metrics[metricIndex]
        local prefix = ({"metricOne", "metricTwo", "metricThree"})[metricIndex]
        setAttributeText(cell, prefix .. "Label", metric ~= nil and metric.label or "")
        setAttributeText(cell, prefix .. "Value", metric ~= nil and metric.value or "")
        populateBar(cell, prefix, metric ~= nil and metric.barValue or nil,
            metric ~= nil and metric.badWhenHigh,
            metric ~= nil and metric.noData,
            metric ~= nil)
    end
    setAttributePixelPosition(cell, "conditionDescription", 18, 37 + (3 - metricCount) * 22)
end

-- Chips of a detail or work row, in reading order: the size grade of a
-- fixed-size part precedes its quality tier.
local function getRowBadgeChips(cell, row)
    return {
        {
            element = cell:getAttribute("sizeBadge"),
            textElement = cell:getAttribute("sizeBadgeText"),
            badge = row.sizeBadge
        },
        {
            element = cell:getAttribute("tierBadge"),
            textElement = cell:getAttribute("tierBadgeText"),
            badge = row.tierBadge
        }
    }
end

function M:populateCellForItemInSection(list, section, index, cell)
    if list == self.logTable then
        local record = self.logData[#self.logData - index + 1]
        if record == nil then return end
        -- The leading category of the record colours the row and supplies the
        -- icon, while its last procedure supplies the date and the hours.
        local leading = record.categories[1]
        local entry = record.entry
        setAttributeImageFilename(cell, "logEntryIcon", WORKSHOP_ICON_DIRECTORY .. leading.icon)
        setAttributeImageColor(cell, "logEntryIcon", leading.color)
        setAttributeText(cell, "logDate", ADS_Utils.formatVehicleDate(entry.date))
        setAttributeText(cell, "logType", getRecordTypeText(record))
        setAttributeTextColor(cell, "logType", leading.color)
        local hours = tonumber(entry.operatingHours)
            or (entry.conditionData ~= nil and tonumber(entry.conditionData.operatingHours))
        local hoursText = hours ~= nil
            and string.format("%.1f %s", hours, getText("ads_ws_hours_unit", "h"))
            or getText("ads_report_state_not_available", "N/A")
        setAttributeText(cell, "logHours", string.format("%s%s%s",
            hoursText,
            LOG_TEXT_SEPARATOR,
            g_i18n:formatMoney(tonumber(record.totalCost) or 0, 0, true)))
    elseif list == self.vehicleSpecsList then
        local spec = self.vehicleSpecRows[index]
        setAttributeImageFilename(cell, "specIcon",
            spec.icon ~= nil and WORKSHOP_ICON_DIRECTORY .. spec.icon or "")
        setAttributeText(cell, "specLabel", spec.label)
        setAttributeText(cell, "specDescription", spec.description)
        setAttributeText(cell, "specValue", spec.value)
        local color = populateBar(cell, "spec", spec.ratio, spec.badWhenHigh,
            spec.ratio == nil, true, true, spec.colorIndex)
        setAttributeTextColor(cell, "specValue", color or DEFAULT_TEXT_COLOR)
    elseif self.selectedTab == TAB_WORKS then
        local data = self:getCurrentSections()[section]
        local row = data ~= nil and data.items[index] or nil
        if row == nil then return end
        if row.isTotal == true then
            setAttributeImageFilename(cell, "worksTotalIcon",
                WORKSHOP_ICON_DIRECTORY .. "workshop_total_cost.dds")
            setAttributeText(cell, "worksTotalValue",
                g_i18n:formatMoney(tonumber(row.totalCost) or 0, 0, true))
            return
        end
        setAttributeImageFilename(cell, "workIcon", row.icon)
        setAttributeText(cell, "workName", row.name)
        setAttributeText(cell, "workType", row.workType)
        setAttributeText(cell, "workPrice", row.price)
        ADS_Utils.applyNameBadges(
            cell:getAttribute("workType"),
            getRowBadgeChips(cell, row),
            WORK_BADGE_LAYOUT
        )
    else
        local data = self:getCurrentSections()[section]
        local row = data ~= nil and data.items[index] or nil
        if row == nil then return end
        setAttributeImageFilename(cell, "partIcon", row.icon)
        setAttributeText(cell, "partName", row.name)
        ADS_Utils.applyNameBadges(
            cell:getAttribute("partName"),
            getRowBadgeChips(cell, row)
        )
        local statusColor = row.statusColor or DEFAULT_TEXT_COLOR
        setAttributeText(cell, "partStatus", row.status)
        setAttributeTextColor(cell, "partStatus", statusColor)
        setAttributeImageFilename(cell, "statusIcon", row.statusIcon)
        setAttributeImageColor(cell, "statusIcon", statusColor)
        setAttributeVisible(cell, "expandIcon", row.noExpand ~= true)
        setAttributeImageFilename(cell, "expandIcon", WORKSHOP_ICON_DIRECTORY
            .. (self.expandedRows[row] == true and "workshop_collapse.dds" or "workshop_expand.dds"))
        if self.expandedRows[row] == true then
            populateExpandedMetrics(cell, row)
            setAttributeText(cell, "currentConditionTitle",
                getText("ads_ws_detail_current_condition", "Current condition"))
            setAttributeText(cell, "conditionHistoryTitle",
                getText("ads_log_condition_history_title", "Condition history"))
            setAttributeText(cell, "conditionDescription", row.description or "")
        end
    end
end

-- SmoothListElement:reloadData(true) updates section heights but can keep
-- reusing an active cell built from the previous template (e.g. compact vs.
-- expanded or another tab). Clearing active items forces fresh template lookup.
local function reloadDetailsList(list, keepScroll)
    if list == nil then return end
    local viewOffset = keepScroll and list.viewOffset or nil
    if list.deleteListItems ~= nil then
        list:deleteListItems()
    end
    list:reloadData(true)
    if viewOffset ~= nil and viewOffset > 0 and list.viewOffset ~= viewOffset and list.scrollTo ~= nil then
        list:scrollTo(viewOffset)
    end
end

function M:onRowClick(row)
    if row == nil or row.indexInSection == nil then return end
    self.selectedLogIndex, self.expandedRows, self.detailsListReloadPending = row.indexInSection, {}, nil
    self:rebuildHistoricalData(); reloadDetailsList(self.detailsList, false); self.vehicleSpecsList:reloadData(); self:updateTabState()
end

-- ====================================================================
-- CALLBACKS
-- ====================================================================

function M:onClickDetailRow(list, section, index)
    local data = self:getCurrentSections()[section]
    local row = data ~= nil and data.items[index] or nil
    if row == nil or row.noExpand == true then return end
    self.expandedRows[row] = not (self.expandedRows[row] == true)
    self.detailsListReloadPending = true
end

function M:setSelectedTab(tab)
    self.selectedTab, self.expandedRows, self.detailsListReloadPending = tab, {}, nil
    reloadDetailsList(self.detailsList, false); self:updateTabState()
end

function M:onClickConsumables() self:setSelectedTab(TAB_CONSUMABLES) end
function M:onClickComponents() self:setSelectedTab(TAB_COMPONENTS) end
function M:onClickWorks() self:setSelectedTab(TAB_WORKS) end
function M:updateTabState()
    self.consumablesTab:setSelected(self.selectedTab == TAB_CONSUMABLES)
    self.componentsTab:setSelected(self.selectedTab == TAB_COMPONENTS)
    self.worksTab:setSelected(self.selectedTab == TAB_WORKS)
    local empty = true
    for _, section in ipairs(self:getCurrentSections()) do
        if #section.items > 0 then empty = false break end
    end
    self.emptyDetailsText:setText(self.selectedTab == TAB_WORKS
        and getText("ads_log_no_completed_works", "No completed works recorded")
        or getText("ads_log_no_historical_data", "No historical data"))
    self.detailsList:setVisible(not empty); self.emptyDetailsText:setVisible(empty)
end

function M:onClickBack() self:close() end
function M:update(dt)
    M:superClass().update(self, dt)
    if self.detailsListReloadPending then
        self.detailsListReloadPending = nil
        reloadDetailsList(self.detailsList, true)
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

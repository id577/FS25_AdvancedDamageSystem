-- View data for the tester dialog. Applicability, severity and effect values
-- come from the gameplay registries and the selected object's live state.
-- Component rows expose only stress-triggered failures. Other active
-- conditions are kept in the active catalog, currently hidden in the dialog.
-- Optional effect fields show runtime defaults without pinning them in saved edits.
-- Slider ticks use applicable effect thresholds in the slider's direction.

ADS_TestLabCatalog = ADS_TestLabCatalog or {}
local M = ADS_TestLabCatalog

local STANDALONE_BREAKDOWNS = {
    BEARING_WEAR = true,
    CVT_ADDON_MALFUNCTION = true,
    FUEL_FILTER_CLOGGING = true,
    FUEL_LINE_AIR_LEAK = true
}

local NAMED_COMPONENT_FAILURES = {
    MOWER_DRIVE_FAILURE = true, MOWER_BAR_FAILURE = true, MOWER_KNIFE_FAILURE = true,
    MOWER_CONDITIONER_FAILURE = true, MOWER_MERGER_FAILURE = true, MOWER_SUSPENSION_FAILURE = true,
    IMPLEMENT_RUNNING_GEAR_FAILURE = true,
    HEADER_DRIVE_FAILURE = true, HEADER_KNIFE_FAILURE = true, HEADER_CORN_FAILURE = true,
    HEADER_DISCS_FAILURE = true, HEADER_BAR_FAILURE = true, HEADER_SAWS_FAILURE = true,
    HEADER_PICKUP_FAILURE = true, HEADER_FEED_FAILURE = true,
    COTTON_PICKING_INTERNAL_FAILURE = true,
    COTTON_MODULE_HANDLING_UNIT_FAILURE = true,
    COTTON_MODULE_UNLOADING_MECHANISM_FAILURE = true,
    ENGINE_SEIZURE = true
}

local DETAIL_UNITS = {
    ENGINE_STALLS_CHANCE = "catalog_minutes",
    ALTERNATOR_CHARGE_DROPOUT_EFFECT = "catalog_minutes",
    DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT = "catalog_minutes",
    ENGINE_HESITATION_CHANCE = "catalog_minutes",
    ENGINE_SEIZURE_CHANCE = "catalog_minutes"
}

local TYRE_POSITIONS = {
    axisfrontleft = "catalog_tyre_front_left",
    axisfrontright = "catalog_tyre_front_right",
    wheelbackleft = "catalog_tyre_rear_left",
    wheelbackright = "catalog_tyre_rear_right",
    wheelfrontleft = "catalog_tyre_front_left",
    wheelfrontright = "catalog_tyre_front_right"
}

local function t(key)
    return ADS_TestLabDialog.t(key)
end

local function localized(key, fallback)
    local name = key ~= nil and g_i18n ~= nil and g_i18n:hasText(key) and g_i18n:getText(key) or nil
    return name ~= nil and name ~= "" and name ~= key and name or fallback
end

local function effectName(id)
    return t("effect_" .. id:lower())
end

local function componentName(definition, id)
    return localized(definition ~= nil and definition.name or nil, id)
end

local function componentGroup(definition)
    local system = definition ~= nil and ADS_Components.SYSTEMS_BY_ID[definition.systemId] or nil
    return localized(system ~= nil and system.name or nil, t("catalog_components"))
end

local function conditionName(vehicle, id, definition)
    if definition.kind == ADS_VehiclePerformance.CONDITION_KINDS.STATE then
        return t("state_" .. id:lower())
    end
    if STANDALONE_BREAKDOWNS[id] or NAMED_COMPONENT_FAILURES[id] then
        return t("breakdown_" .. id:lower())
    end
    return componentName(ADS_Components.getComponentDefinition(definition.componentId, vehicle), id)
end

local function isComponentBreakdown(definition)
    return definition.kind == ADS_VehiclePerformance.CONDITION_KINDS.COMPONENT
end

local function isConditionApplicable(vehicle, id, definition, isImplement, isFrontLoader)
    if isFrontLoader and definition.applicability ~= "workEquipment" then
        return false
    end
    if isImplement and not isComponentBreakdown(definition) then
        return false
    end
    if definition.componentId ~= nil and not ADS_Components.isComponentInstalled(vehicle, definition.componentId) then
        return false
    end
    if STANDALONE_BREAKDOWNS[id] then
        if isImplement or (id == "CVT_ADDON_MALFUNCTION" and vehicle.spec_CVTaddon == nil) then
            return false
        end
        if id == "BEARING_WEAR" then
            return AdvancedDamageSystem.getHasWheels ~= nil and AdvancedDamageSystem.getHasWheels(vehicle)
        end
        local spec = vehicle.spec_AdvancedDamageSystem
        if (id == "FUEL_FILTER_CLOGGING" or id == "FUEL_LINE_AIR_LEAK")
            and spec.adsVehicleCapabilities ~= nil and spec.adsVehicleCapabilities.isElectricVehicle then
            return false
        end
    end
    return ADS_VehiclePerformance.isEntryApplicable(vehicle, definition)
        and ADS_VehiclePerformance.isEntryApplicable(vehicle, definition.state)
end

local function sortByRegistryId(left, right)
    if left.registryId ~= right.registryId then
        return (left.registryId or math.huge) < (right.registryId or math.huge)
    end
    return left.id < right.id
end

local function componentRows(vehicle)
    local rows = {}
    for _, definition in ipairs(ADS_Components.getApplicableComponents(vehicle, true)) do
        local state = ADS_Components.getComponentState(vehicle, definition.id)
        if state ~= nil and state.installed ~= false then
            local isTyre = ADS_Components.COMPONENTS_BY_ID[definition.id] == nil
            local name, group
            if isTyre then
                local positionKey = TYRE_POSITIONS[definition.mount:lower()]
                local position = positionKey ~= nil and t(positionKey) or definition.mount
                name = string.format(t("catalog_tyre_" .. definition.role), position)
                group = t("tyres")
            else
                name = componentName(definition, definition.id)
                group = componentGroup(definition)
            end
            rows[#rows + 1] = {
                id = definition.id,
                icon = isTyre and "images/textures/ui/servicePointWheel.dds"
                    or definition.icon or ("images/icons/service/components/" .. definition.id .. ".dds"),
                name = name,
                group = group,
                action = "resource",
                value = ADS_Components.getComponentResource(vehicle, definition.id),
                stress = not isTyre and (tonumber(state.stress) or 0) or nil,
                defect = not isTyre and state.defect == true,
                isTyre = isTyre,
                min = 0,
                max = 1,
                step = 0.01,
                unit = "%",
                activeFailures = {},
                failures = {}
            }
        end
    end
    return rows
end

local function effectThreshold(effect)
    return math.max(tonumber(effect.startProgress) or 0, tonumber(effect.activationProgress) or 0)
end

function M.effectTicks(vehicle, row)
    if row == nil or row.isTyre then return {} end
    local wear = row.action == "resource"
    local effects
    if wear then
        local component = ADS_Components.getComponentDefinition(row.id, vehicle)
        effects = component and component.wearEffects
    else
        local failure = ADS_VehiclePerformance.ConditionRegistry[row.id]
        effects = failure and failure.effects
    end
    local ticks, seen = {}, {}
    for _, effect in ipairs(effects or {}) do
        if effect.id ~= "EMPTY_EFFECT" and ADS_VehiclePerformance.isEntryApplicable(vehicle, effect) then
            local threshold = effectThreshold(effect)
            if effect.id == "MOWER_CUT_FAILURE" or effect.id == "MOWER_MERGER_FAILURE" then
                local cfg = ADS_Config.COMPONENTS.MOWER
                local thresholdValue = effect.id == "MOWER_CUT_FAILURE" and cfg.STRIP_THRESHOLD or cfg.MERGER_CONTINUOUS_THRESHOLD
                ticks[#ticks + 1], seen[thresholdValue] = thresholdValue, true
            elseif effect.id == "HEADER_WORK_FAILURE" and row.id ~= "HEADER_SAWS_FAILURE"
                and row.id ~= "HEADER_PICKUP_FAILURE" then
                local strip = ADS_Config.COMPONENTS.HEADER.STRIP_THRESHOLD
                ticks[#ticks + 1], seen[strip] = strip, true
            end
            if threshold <= 1 and not seen[threshold] then
                -- Wear grows as resource falls. Fault progress grows to the right.
                ticks[#ticks + 1] = wear and 1 - threshold or threshold
                seen[threshold] = true
            end
        end
    end
    table.sort(ticks)
    return ticks
end

local function conditionDetails(vehicle, definition)
    local lines, shown = {}, {}
    for _, effect in ipairs(definition.effects or {}) do
        if effect.id ~= "EMPTY_EFFECT" and ADS_VehiclePerformance.isEntryApplicable(vehicle, effect) then
            local line = string.format(t("catalog_effect_threshold"), effectThreshold(effect) * 100,
                effectName(effect.id))
            if not shown[line] then
                lines[#lines + 1] = line
                shown[line] = true
            end
        end
    end
    return table.concat(lines, "\n")
end

local function conditionRow(vehicle, id, definition, state)
    local isBreakdown = isComponentBreakdown(definition)
    local owner = ADS_Components.getComponentDefinition(definition.componentId, vehicle)
    return {
        id = id,
        registryId = definition.registryId,
        name = conditionName(vehicle, id, definition),
        action = isBreakdown and "breakdown" or nil,
        value = state ~= nil and state.breakdownProgress or ADS_VehiclePerformance.DEFAULTS.BREAKDOWN_PROGRESS,
        min = 0,
        max = 1,
        step = 0.01,
        unit = "%",
        detail = conditionDetails(vehicle, definition),
        group = isBreakdown and (owner ~= nil and componentGroup(owner) or t("catalog_standalone_failures"))
            or t("catalog_runtime_states"),
        active = state ~= nil
    }
end

local function componentsWithFailures(vehicle, spec, isImplement, isFrontLoader)
    local rows = componentRows(vehicle)
    local active = spec.activeBreakdowns or {}
    local byId = {}
    for _, row in ipairs(rows) do byId[row.id] = row end
    -- Include condition-triggered faults in the readout even though the
    -- component switch only controls stress-triggered faults.
    for id, state in pairs(active) do
        local definition = ADS_VehiclePerformance.ConditionRegistry[id]
        if definition ~= nil and isComponentBreakdown(definition) then
            local row = byId[state.componentId or definition.componentId]
            if row ~= nil then
                row.activeFailures[id] = state.breakdownProgress or ADS_VehiclePerformance.DEFAULTS.BREAKDOWN_PROGRESS
            end
        end
    end
    for _, row in ipairs(rows) do
        local component = ADS_Components.getComponentDefinition(row.id, vehicle)
        if not row.isTyre and component ~= nil then
            for _, id in ipairs(ADS_Components.getStressFailureModes(vehicle, component, true)) do
                local definition = ADS_VehiclePerformance.ConditionRegistry[id]
                local state = active[id]
                local owner = state ~= nil and state.componentId or definition.componentId
                if owner == row.id and (state ~= nil or isConditionApplicable(vehicle, id, definition, isImplement, isFrontLoader)) then
                    row.failures[#row.failures + 1] = conditionRow(vehicle, id, definition, state)
                end
            end
        end
        table.sort(row.failures, function(left, right)
            if left.active ~= right.active then return left.active end
            return sortByRegistryId(left, right)
        end)
    end
    return rows
end

-- Compare the applied and draft values in the effect's own units. For
-- minimum channels a shorter interval or a more negative modifier is worse.
local function strength(rule, effect)
    if effect == nil or effect.value == false then return nil end
    if effect.value == true then return 1 end
    local value = effect.value
    local strategies = ADS_VehiclePerformance.EFFECT_AGGREGATIONS
    if rule.aggregation == strategies.MULTIPLY then
        if value == 1 then return nil end
        return math.abs(1 - value)
    end
    if rule.aggregation == strategies.MINIMUM then
        if rule.valueMode == ADS_VehiclePerformance.EFFECT_VALUE_MODES.DIRECT_SCALE then
            if value == 1 then return nil end
        elseif value == 0 then
            return nil
        end
        return -value
    end
    if value == 0 then return nil end
    return math.abs(value)
end

local function displayEffectValue(id, rule, value)
    local modes = ADS_VehiclePerformance.EFFECT_VALUE_MODES
    if rule.valueMode == modes.BOOLEAN then return t("enabled") end
    if DETAIL_UNITS[id] ~= nil then return string.format("%.4g %s", value, t(DETAIL_UNITS[id])) end
    if rule.valueMode == modes.ADDITIVE_SCALE then return string.format("%+.4g%%", value * 100) end
    if id == "ENGINE_LUBRICATION_LEVEL_MODIFIER" then return string.format("%.4g%%", value * 100) end
    if rule.valueBounds.min == 0 and rule.valueBounds.max == 1 then return string.format("%.4g%%", value * 100) end
    return string.format("%.4g", value)
end

local function compareEffects(current, draft)
    local changes = {}
    local function compare(id)
        local rule = ADS_VehiclePerformance.EffectRegistry[id]
        local before, after = strength(rule, current[id]), strength(rule, draft[id])
        if before == nil and after == nil then return end
        local direction = 0
        if before == nil then direction = 1
        elseif after == nil then direction = -1
        elseif math.abs(after - before) > 1e-8 then direction = after > before and 1 or -1 end
        changes[#changes + 1] = {
            id = id, name = effectName(id), direction = direction,
            current = before ~= nil and displayEffectValue(id, rule, current[id].value) or "—",
            draft = after ~= nil and displayEffectValue(id, rule, draft[id].value) or "—"
        }
    end
    for id in pairs(current) do compare(id) end
    for id in pairs(draft) do
        if current[id] == nil then compare(id) end
    end
    return changes
end

local function changedFirst(a, b)
    if (a.direction == 0) ~= (b.direction == 0) then return a.direction ~= 0 end
    if a.name ~= b.name then return a.name < b.name end
    return a.id < b.id
end

function M.effectChanges(current, draft)
    local changes = compareEffects(current, draft)
    table.sort(changes, changedFirst)
    return changes
end

-- Continuous losses such as filter bypass do not have effect registry IDs.
-- Keep them in their own units alongside the regular effect comparison.
function M.consumableChanges(current, draft)
    local changes = compareEffects(current.effects, draft.effects)
    local function compare(before, after, multiplier)
        local neutral = multiplier and 1 or 0
        local function display(value)
            if multiplier then return string.format("×%.3g", value) end
            return value > 0 and string.format("%.3g%%", value * 100) or "—"
        end
        local function add(key)
            local a, b = before[key] or neutral, after[key] or neutral
            if math.abs(a - neutral) < 1e-8 and math.abs(b - neutral) < 1e-8 then return end
            local delta = key == "batteryCapacity" and a - b or b - a
            changes[#changes + 1] = {
                id = key, name = t("preview_" .. key), current = display(a), draft = display(b),
                direction = math.abs(delta) < 1e-8 and 0 or delta > 0 and 1 or -1
            }
        end
        for key in pairs(before) do add(key) end
        for key in pairs(after) do if before[key] == nil then add(key) end end
    end
    compare(current.impacts, draft.impacts, false)
    compare(current.factors, draft.factors, true)
    table.sort(changes, changedFirst)
    return changes
end

-- The registry's schemas are static. Give the editor the same parameter names
-- as the console without rescanning every condition and component on each refresh.
local parameterNames = {}
local function effectParameters(id)
    if parameterNames[id] == nil then
        local names = {}
        local schema = ADS_VehiclePerformance.getEffectParameterSchema(id)
        for _, name in ipairs(schema ~= nil and schema.positional or {}) do
            if name ~= "value" then names[#names + 1] = name end
        end
        parameterNames[id] = names
    end
    return parameterNames[id]
end

-- These effects accept a value alone. Show the same fallback values used
-- by ADS_ImplementSpecialization and ADS_ExhaustPuffs, including on old saves.
local function optionalDefaults(id)
    local cfg = ADS_Config.VEHICLE_PERFORMANCE
    if id == "IMPLEMENT_SIDE_PULL" then
        return {maxRatio = cfg.IMPLEMENT_EFFECTS.SIDE_PULL.DEFAULT_MAX_RATIO}
    elseif id == "IMPLEMENT_WORK_AREA_SKIP" then
        local skip = cfg.IMPLEMENT_EFFECTS.WORK_AREA_SKIP
        return {mode = skip.DEFAULT_MODE, pos = skip.DEFAULT_POS,
            period = skip.DEFAULT_PERIOD_MS, duration = skip.DEFAULT_DURATION_MS}
    elseif id == "EXHAUST_SMOKE_EFFECT" then
        return {color = 1, lifespan = cfg.EXHAUST_SMOKE.PRESET_LIFESPAN, profile = "dark", load = 0}
    end
end

local function formatEffectExtra(parameters)
    local extra = {}
    for key, value in pairs(parameters or {}) do
        if key ~= "value" then
            extra[#extra + 1] = key .. "=" .. tostring(value)
        end
    end
    table.sort(extra)
    return table.concat(extra, " ")
end

local function effectRow(id, definition, debugParameters, sourceDefaults)
    local bounds = definition.valueBounds
    local step = bounds.max - bounds.min > 10 and 1 or 0.01
    if definition.valueMode == ADS_VehiclePerformance.EFFECT_VALUE_MODES.BOOLEAN then
        step = 1
    end
    local parameters = effectParameters(id)
    local defaults = optionalDefaults(id)
    local extra = defaults or {}
    if debugParameters ~= nil then
        for key, value in pairs(debugParameters) do extra[key] = value end
    elseif sourceDefaults ~= nil and defaults == nil then
        for _, name in ipairs(parameters) do
            if sourceDefaults[name] ~= nil then extra[name] = sourceDefaults[name].value end
        end
    end
    return {
        id = id,
        registryId = definition.registryId,
        name = effectName(id),
        action = "effect",
        active = debugParameters ~= nil,
        value = debugParameters ~= nil and debugParameters.value or nil,
        min = bounds.min,
        max = bounds.max,
        step = step,
        unit = DETAIL_UNITS[id] ~= nil and (" " .. t(DETAIL_UNITS[id])) or "",
        group = t("catalog_manual_effects"),
        hasParameters = #parameters > 0,
        originalExtra = defaults ~= nil and formatEffectExtra(debugParameters) or nil,
        extra = formatEffectExtra(extra)
    }
end

-- Prefer the actual component and condition links when an effect has natural
-- sources. Keep registry channels that are only driven by direct callers.
local function collectEffectApplicability(vehicle, isImplement, isFrontLoader)
    local linked, applicable, defaults, groups = {}, {}, {}, {}
    local function collect(effects, ownerApplicable, ownerId, component)
        for _, effect in ipairs(effects or {}) do
            local id = effect.id
            local effectApplicable = ownerApplicable and ADS_VehiclePerformance.isEntryApplicable(vehicle, effect)
            linked[id] = true
            if effectApplicable then applicable[id] = true end
            if effectApplicable and component ~= nil and component.systemId ~= nil then
                groups[id] = groups[id] or {}
                groups[id][component.systemId] = component
            end
            -- Prefer a parameter from an applicable source. A stable owner
            -- order makes suggestions independent of Lua table iteration.
            local priority = (effectApplicable and "0" or "1") .. ownerId
            for name, parameter in pairs(effect.parameters or {}) do
                if name ~= "value" then
                    local value = type(parameter) == "table" and parameter.min or parameter
                    if type(value) == "number" then
                        defaults[id] = defaults[id] or {}
                        local previous = defaults[id][name]
                        if previous == nil or priority < previous.priority then
                            defaults[id][name] = {value = value, priority = priority}
                        end
                    end
                end
            end
        end
    end
    for _, component in pairs(ADS_Components.COMPONENTS_BY_ID) do
        collect(component.wearEffects, ADS_Components.isComponentInstalled(vehicle, component.id), component.id, component)
    end
    for id, condition in pairs(ADS_VehiclePerformance.ConditionRegistry) do
        collect(condition.effects, isConditionApplicable(vehicle, id, condition, isImplement, isFrontLoader), id,
            ADS_Components.getComponentDefinition(condition.componentId, vehicle))
    end
    return linked, applicable, defaults, groups
end

local function effectRows(vehicle, spec, isImplement, isFrontLoader)
    local rows = {}
    local debugEffects = spec.debugEffects or {}
    local linked, applicable, defaults, groups = collectEffectApplicability(vehicle, isImplement, isFrontLoader)
    for id, definition in pairs(ADS_VehiclePerformance.EffectRegistry) do
        if debugEffects[id] ~= nil or (id ~= "EMPTY_EFFECT"
            and ADS_TestLabEvent.isEffectAllowed(vehicle, id, definition)
            and (applicable[id] or not linked[id])) then
            local row = effectRow(id, definition, debugEffects[id], defaults[id])
            if groups[id] ~= nil then
                local names = {}
                for _, owner in pairs(groups[id]) do names[#names + 1] = componentGroup(owner) end
                table.sort(names)
                row.group = table.concat(names, " / ")
            end
            rows[#rows + 1] = row
        end
    end
    table.sort(rows, function(a, b)
        if a.group ~= b.group then return a.group < b.group end
        return sortByRegistryId(a, b)
    end)
    return rows
end

local function naturalEffectRow(vehicle, id, definition, effect)
    local sources, seen, manual = {}, {}, false
    for _, source in ipairs(effect.sources or {}) do
        local condition = ADS_VehiclePerformance.ConditionRegistry[source.breakdownId]
        local component = ADS_Components.getComponentDefinition(source.componentId, vehicle)
        local name
        if condition ~= nil then
            name = conditionName(vehicle, source.breakdownId, condition)
        elseif source.kind == "wear" then
            name = componentName(component, source.componentId)
        elseif source.kind == "baseline" then
            name = t("catalog_baseline")
        elseif source.kind == "debug" then
            manual = true
        end
        if name ~= nil and not seen[name] then
            sources[#sources + 1] = name
            seen[name] = true
        end
    end
    if #sources == 0 then return nil end

    -- The resolved value includes any manual contribution. Identify that
    -- explicitly in the source list so testers can reconcile the readout.
    table.sort(sources)
    if manual then sources[#sources + 1] = t("catalog_manual_effects") end
    local value = effect.value
    if type(value) == "boolean" then value = value and 1 or 0 end
    return {
        id = id,
        registryId = definition.registryId,
        name = effectName(id),
        value = value,
        unit = DETAIL_UNITS[id] ~= nil and (" " .. t(DETAIL_UNITS[id])) or "",
        group = t("catalog_natural_effects"),
        detail = string.format(t("catalog_effect_sources"), table.concat(sources, ", ")),
        active = true
    }
end

local function activeRows(vehicle, spec)
    local rows, manual, natural = {}, {}, {}
    for id, state in pairs(spec.activeBreakdowns or {}) do
        local definition = ADS_VehiclePerformance.ConditionRegistry[id]
        if definition ~= nil then
            rows[#rows + 1] = conditionRow(vehicle, id, definition, state)
        end
    end
    table.sort(rows, sortByRegistryId)
    local debugEffects = spec.debugEffects or {}
    for id, definition in pairs(ADS_VehiclePerformance.EffectRegistry) do
        if debugEffects[id] ~= nil then
            manual[#manual + 1] = effectRow(id, definition, debugEffects[id])
        end
        if id ~= "EMPTY_EFFECT" and ADS_TestLabEvent.isEffectAllowed(vehicle, id, definition) then
            local effect = ADS_VehiclePerformance.resolveEffect(vehicle, id)
            if effect ~= nil then
                natural[#natural + 1] = naturalEffectRow(vehicle, id, definition, effect)
            end
        end
    end
    table.sort(manual, sortByRegistryId)
    table.sort(natural, sortByRegistryId)
    for _, row in ipairs(manual) do rows[#rows + 1] = row end
    for _, row in ipairs(natural) do rows[#rows + 1] = row end
    return rows
end

function M.rows(vehicle, tab)
    if vehicle == nil then return {} end
    local spec = vehicle.spec_AdvancedDamageSystem or vehicle.spec_AdvancedDamageSystemImplement
    if spec == nil then return {} end
    local isImplement = vehicle.spec_AdvancedDamageSystem == nil
    local isFrontLoader = isImplement and ADS_ImplementState.isSupportedFrontLoader(vehicle)

    if tab == "components" then return componentsWithFailures(vehicle, spec, isImplement, isFrontLoader) end
    if tab == "effects" then return effectRows(vehicle, spec, isImplement, isFrontLoader) end
    if tab == "active" then return activeRows(vehicle, spec) end
    return {}
end

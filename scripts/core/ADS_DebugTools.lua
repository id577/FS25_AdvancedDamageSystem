-- ==========================================================
--                     DEBUG TOOLS
-- ==========================================================

ADS_DebugTools = ADS_DebugTools or {}
local M = ADS_DebugTools

-- ----------------------------------------------------------
--                         REGISTRY
-- ----------------------------------------------------------

local fieldsById = {}
local fields = {}

local GROUPS = {
    components = "ads_debug_group_components",
    consumables = "ads_debug_group_consumables",
    state = "ads_debug_group_vehicle"
}

local GROUP_ORDER = { "components", "consumables", "state" }

local function copyPath(path)
    if type(path) == "string" then
        local result = {}
        for token in string.gmatch(path, "[^%.]+") do
            local index = tonumber(token)
            table.insert(result, index ~= nil and index or token)
        end
        return result
    end
    if type(path) == "table" then
        local result = {}
        for _, token in ipairs(path) do
            table.insert(result, token)
        end
        return result
    end
    return nil
end

local function resolveParent(spec, path)
    if type(spec) ~= "table" or type(path) ~= "table" or #path == 0 then
        return nil, nil
    end
    local parent = spec
    for i = 1, #path - 1 do
        if type(parent) ~= "table" then
            return nil, nil
        end
        parent = parent[path[i]]
        if parent == nil then
            return nil, nil
        end
    end
    return parent, path[#path]
end

local function clampNumber(value, field)
    local number = tonumber(value)
    if number == nil then
        return nil
    end
    if field.min ~= nil then number = math.max(number, field.min) end
    if field.max ~= nil then number = math.min(number, field.max) end
    return number
end

local function normalizeValue(field, value)
    if field.type == "boolean" then
        if value == true or value == false then return value end
        if type(value) == "string" then
            local lower = string.lower(value)
            if lower == "true" or lower == "1" then return true end
            if lower == "false" or lower == "0" then return false end
        end
        return nil
    elseif field.type == "number" then
        return clampNumber(value, field)
    elseif field.type == "string" then
        if value == nil then return nil end
        return tostring(value)
    end
    return nil
end

function M.registerField(definition)
    if type(definition) ~= "table" or type(definition.id) ~= "string"
            or definition.id == "" or fieldsById[definition.id] ~= nil then
        return false
    end
    local fieldType = definition.type
    if fieldType ~= "boolean" and fieldType ~= "number" and fieldType ~= "string" then
        return false
    end
    local path = copyPath(definition.path)
    if path == nil or #path == 0 then return false end

    local field = {
        id = definition.id,
        path = path,
        type = fieldType,
        group = definition.group or "general",
        name = definition.name or definition.id,
        min = definition.min,
        max = definition.max,
        step = definition.step,
        setter = definition.setter,
        getter = definition.getter,
        isAvailable = definition.isAvailable,
        suffix = definition.suffix
    }
    fieldsById[field.id] = field
    table.insert(fields, field)
    return true
end

local function registerComponentFields()
    if ADS_Components == nil or ADS_Components.ORDERED_COMPONENTS == nil then
        return
    end

    for _, definition in ipairs(ADS_Components.ORDERED_COMPONENTS) do
        local componentId = definition.id
        M.registerField({
            id = "componentResource." .. componentId,
            path = { "components", componentId, "resource" },
            type = "number",
            group = "components",
            name = definition.name or componentId,
            suffix = "ads_debug_field_component_resource",
            min = 0,
            max = 1,
            step = 0.01,
            isAvailable = function(vehicle)
                return ADS_Components.getComponentState ~= nil
                    and ADS_Components.getComponentState(vehicle, componentId) ~= nil
            end,
            setter = function(vehicle, value)
                local state = ADS_Components.getComponentState ~= nil
                    and ADS_Components.getComponentState(vehicle, componentId)
                    or nil
                if state == nil then return false end
                state.resource = value
                if ADS_Components.recalculateSystemResources ~= nil then
                    ADS_Components.recalculateSystemResources(vehicle)
                end
                if ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.invalidateResolvedEffects ~= nil then
                    ADS_VehiclePerformance.invalidateResolvedEffects(vehicle)
                end
                if vehicle.reconcileEffectLifecycle ~= nil then
                    vehicle:reconcileEffectLifecycle()
                end
                return true
            end
        })
        M.registerField({
            id = "componentStress." .. componentId,
            path = { "components", componentId, "stress" },
            type = "number",
            group = "components",
            name = definition.name or componentId,
            suffix = "ads_debug_field_component_stress",
            min = 0,
            max = 1,
            step = 0.01,
            isAvailable = function(vehicle)
                return ADS_Components.getComponentState ~= nil
                    and ADS_Components.getComponentState(vehicle, componentId) ~= nil
            end,
            setter = function(vehicle, value)
                local state = ADS_Components.getComponentState ~= nil
                    and ADS_Components.getComponentState(vehicle, componentId)
                    or nil
                if state == nil then return false end
                state.stress = value
                if ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.invalidateResolvedEffects ~= nil then
                    ADS_VehiclePerformance.invalidateResolvedEffects(vehicle)
                end
                if vehicle.reconcileEffectLifecycle ~= nil then
                    vehicle:reconcileEffectLifecycle()
                end
                return true
            end
        })
    end
end

local function isConsumableAvailable(vehicle, consumableKey)
    return ADS_Consumables ~= nil
        and ADS_Consumables.getConsumableState ~= nil
        and ADS_Consumables.getConsumableState(vehicle, consumableKey) ~= nil
        and (ADS_Consumables.isConsumableApplicable == nil
            or ADS_Consumables.isConsumableApplicable(vehicle, consumableKey))
end

function M.getFields(vehicle)
    registerComponentFields()
    if vehicle == nil then return fields end

    local availableFields = {}
    for _, field in ipairs(fields) do
        if field.isAvailable == nil or field.isAvailable(vehicle) then
            table.insert(availableFields, field)
        end
    end
    return availableFields
end

function M.getField(fieldId)
    registerComponentFields()
    return fieldsById[fieldId]
end

function M.getGroupName(group)
    return GROUPS[group] or group
end

function M.getGroupOrder()
    return GROUP_ORDER
end

function M.getValue(vehicle, fieldId)
    local field = fieldsById[fieldId]
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if field == nil or spec == nil then return nil end
    if field.getter ~= nil then return field.getter(vehicle, spec) end
    local parent, key = resolveParent(spec, field.path)
    return parent ~= nil and parent[key] or nil
end

function M.setValue(vehicle, fieldId, value)
    if ADS_Config == nil or ADS_Config.DEBUG ~= true then
        return false, "debug disabled"
    end
    local field = fieldsById[fieldId]
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if field == nil or spec == nil then return false, "unknown field" end
    if field.isAvailable ~= nil and not field.isAvailable(vehicle) then
        return false, "field unavailable"
    end

    local normalized = normalizeValue(field, value)
    if normalized == nil then return false, "invalid value" end
    if field.setter ~= nil then
        local result = field.setter(vehicle, normalized, spec)
        if result == false then return false, "setter rejected value" end
    else
        local parent, key = resolveParent(spec, field.path)
        if parent == nil then return false, "path unavailable" end
        parent[key] = normalized
    end

    if field.group == "components" then
        if ADS_Components ~= nil and ADS_Components.raiseDirty ~= nil then
            ADS_Components.raiseDirty(vehicle)
        end
    elseif field.group == "consumables" and ADS_Consumables ~= nil and ADS_Consumables.raiseDirty ~= nil then
        ADS_Consumables.raiseDirty(vehicle)
    end
    if AdvancedDamageSystem ~= nil and AdvancedDamageSystem.raiseAllADSDirtyFlags ~= nil then
        AdvancedDamageSystem.raiseAllADSDirtyFlags(vehicle)
    end
    return true
end

function M.requestSet(vehicle, fieldId, value)
    if ADS_Config == nil or ADS_Config.DEBUG ~= true then return false end
    if vehicle == nil or M.getField(fieldId) == nil then return false end
    if g_currentMission ~= nil and g_currentMission.getIsServer ~= nil and g_currentMission:getIsServer() then
        return M.setValue(vehicle, fieldId, value)
    end
    if ADS_DebugSetSpecVarEvent ~= nil and g_client ~= nil then
        g_client:getServerConnection():sendEvent(ADS_DebugSetSpecVarEvent.new(vehicle, fieldId, value))
        return true
    end
    return false
end

-- ----------------------------------------------------------
--                     DEFAULT FIELDS
-- ----------------------------------------------------------

M.registerField({
    id = "isExcludedByPlayer",
    path = "isExcludedByPlayer",
    type = "boolean",
    group = "state",
    name = "ads_debug_field_excluded",
    setter = function(vehicle, value, spec)
        if spec.isExcludedByPlayer == value then
            return true
        end
        return vehicle.setADSPlayerExcluded ~= nil and vehicle:setADSPlayerExcluded(value) ~= false
    end
})
M.registerField({
    id = "batterySoc",
    path = "batterySoc",
    type = "number",
    min = 0,
    max = 1,
    step = 0.01,
    group = "consumables",
    name = "ads_debug_field_battery",
    setter = function(vehicle, value, spec)
        spec.batterySoc = value
        if ADS_Electrical ~= nil and ADS_Electrical.rescaleBatteryChargeFromSoc ~= nil then
            ADS_Electrical.rescaleBatteryChargeFromSoc(vehicle)
        end
        return true
    end
})
M.registerField({ id = "radiatorClogging", path = "radiatorClogging", type = "number", min = 0, max = 1, step = 0.01, group = "consumables", name = "ads_debug_field_radiator" })
M.registerField({ id = "airIntakeClogging", path = "airIntakeClogging", type = "number", min = 0, max = 1, step = 0.01, group = "consumables", name = "ads_debug_field_air_intake" })

local function registerConsumableField(id, path, name, isAvailable)
    M.registerField({
        id = id,
        path = path,
        type = "number",
        group = "consumables",
        name = name,
        min = 0,
        max = 1,
        step = 0.01,
        isAvailable = isAvailable,
        setter = function(vehicle, value, spec)
            local parent, key = resolveParent(spec, path)
            if parent == nil then return false end
            parent[key] = value
            if ADS_Consumables ~= nil and ADS_Consumables.normalizeState ~= nil then
                ADS_Consumables.normalizeState(vehicle)
            end
            return true
        end
    })
end

local function consumableIsAvailable(consumableKey)
    return function(vehicle)
        return isConsumableAvailable(vehicle, consumableKey)
    end
end

fieldsById.batterySoc.isAvailable = consumableIsAvailable("battery")

fieldsById.radiatorClogging.isAvailable = function(vehicle)
    return vehicle ~= nil and vehicle.spec_AdvancedDamageSystem ~= nil
end
fieldsById.airIntakeClogging.isAvailable = function(vehicle)
    return vehicle ~= nil and vehicle.spec_AdvancedDamageSystem ~= nil
end

registerConsumableField("motorOilLevel", { "consumables", "motorOil", "level" }, "ads_debug_field_motor_oil_level", consumableIsAvailable("motorOil"))
registerConsumableField("motorOilQuality", { "consumables", "motorOil", "quality" }, "ads_debug_field_motor_oil_quality", consumableIsAvailable("motorOil"))
registerConsumableField(
    "engineDeposits",
    { "consumables", "engineDeposits", "level" },
    "ads_debug_field_engine_deposits",
    consumableIsAvailable("motorOil")
)
registerConsumableField("transmissionOilLevel", { "consumables", "transmissionHydraulicOil", "level" }, "ads_debug_field_transmission_oil_level", consumableIsAvailable("transmissionHydraulicOil"))
registerConsumableField("transmissionOilQuality", { "consumables", "transmissionHydraulicOil", "quality" }, "ads_debug_field_transmission_oil_quality", consumableIsAvailable("transmissionHydraulicOil"))
registerConsumableField("coolantLevel", { "consumables", "coolant", "level" }, "ads_debug_field_coolant_level", consumableIsAvailable("coolant"))
registerConsumableField("coolantQuality", { "consumables", "coolant", "quality" }, "ads_debug_field_coolant_quality", consumableIsAvailable("coolant"))
registerConsumableField("oilFilterClogging", { "consumables", "oilFilter", "clogging" }, "ads_debug_field_oil_filter", consumableIsAvailable("oilFilter"))
registerConsumableField("transmissionOilFilterClogging", { "consumables", "transmissionHydraulicOilFilter", "clogging" }, "ads_debug_field_transmission_oil_filter", consumableIsAvailable("transmissionHydraulicOilFilter"))
registerConsumableField("airFilterClogging", { "consumables", "airFilter", "clogging" }, "ads_debug_field_air_filter", consumableIsAvailable("airFilter"))
registerConsumableField("fuelFilterClogging", { "consumables", "fuelFilter", "clogging" }, "ads_debug_field_fuel_filter", consumableIsAvailable("fuelFilter"))
registerConsumableField("batteryHealth", { "consumables", "battery", "health" }, "ads_debug_field_battery_health", consumableIsAvailable("battery"))
registerConsumableField("workUnitGrease", { "consumables", "workUnitLubrication", "level" }, "ads_debug_field_work_unit_grease", consumableIsAvailable("workUnitLubrication"))
registerConsumableField("chassisGrease", { "consumables", "chassisLubrication", "level" }, "ads_debug_field_chassis_grease", consumableIsAvailable("chassisLubrication"))
registerConsumableField("loaderGrease", { "consumables", "loaderLubrication", "level" }, "ads_debug_field_loader_grease", consumableIsAvailable("loaderLubrication"))
registerConsumableField("hitchGrease", { "consumables", "hitchLubrication", "level" }, "ads_debug_field_hitch_grease", consumableIsAvailable("hitchLubrication"))

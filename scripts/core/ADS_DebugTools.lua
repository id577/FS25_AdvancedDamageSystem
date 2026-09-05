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
        getter = definition.getter
    }
    fieldsById[field.id] = field
    table.insert(fields, field)
    return true
end

function M.getFields()
    return fields
end

function M.getField(fieldId)
    return fieldsById[fieldId]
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

    if field.id == "radiatorClogging" or field.id == "airIntakeClogging" then
        if ADS_Consumables ~= nil and ADS_Consumables.normalizeCloggingState ~= nil then
            ADS_Consumables.normalizeCloggingState(vehicle)
        end
    end
    if AdvancedDamageSystem ~= nil and AdvancedDamageSystem.raiseAllADSDirtyFlags ~= nil then
        AdvancedDamageSystem.raiseAllADSDirtyFlags(vehicle)
    end
    return true
end

function M.requestSet(vehicle, fieldId, value)
    if ADS_Config == nil or ADS_Config.DEBUG ~= true then return false end
    if vehicle == nil or fieldsById[fieldId] == nil then return false end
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
M.registerField({ id = "acceleratorPedalLimit", path = "acceleratorPedalLimit", type = "number", min = 0, max = 1, step = 0.01, group = "state", name = "ads_debug_field_throttle" })
M.registerField({
    id = "thermostatStuckedPosition",
    path = "thermostatStuckedPosition",
    type = "number",
    min = 0,
    max = 1,
    step = 0.01,
    group = "temperature",
    name = "ads_debug_field_thermostat",
    setter = function(vehicle, value)
        if ADS_Thermal ~= nil and ADS_Thermal.setThermostatStuckPosition ~= nil then
            ADS_Thermal.setThermostatStuckPosition(vehicle, value)
            return true
        end
        return false
    end
})
M.registerField({
    id = "batterySoc",
    path = "batterySoc",
    type = "number",
    min = 0,
    max = 1,
    step = 0.01,
    group = "electrical",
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

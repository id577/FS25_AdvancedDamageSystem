-- ADS_SettingsSyncEvent
-- Server snapshots keep the full schema for joins and broadcasts. Admin
-- requests carry only edits, merged into the server's live settings like host edits.

ADS_SettingsSyncEvent = {}
local ADS_SettingsSyncEvent_mt = Class(ADS_SettingsSyncEvent, Event)

InitEventClass(ADS_SettingsSyncEvent, "ADS_SettingsSyncEvent")


-- Each entry is { eventField, streamType, configPath }. ADS_Config is the only
-- source of the current and default values; missing event fields fall back to
-- the live config value in writeStream.

-- TODO(workshop-differentiation): mobile and owned workshops are hardwired to
-- 24/7 operation until dealer/mobile/own get distinct service rules. Restore
-- the commented entries together with the ADS_SettingsPage rows and the
-- CONFIG_PERSISTENCE_FIELDS entries when that lands, and add the matching
-- owned-workshop restriction setting.
local SETTINGS_SCHEMA = {
    { "consumablesWearMultiplier", "float", { "MAINTENANCE", "CONSUMABLES_WEAR_MULTIPLIER" } },
    { "vehicleLifespan", "float", { "COMPONENTS", "VEHICLE_LIFESPAN" } },
    { "passiveWearEnabled", "bool", { "COMPONENTS", "PASSIVE_WEAR_ENABLED" } },
    { "enableWarningMessages", "bool", { "SPECIALIZATION", "ENABLE_WARNING_MESSAGES" } },
    { "systemStressGlobalMultiplier", "float", { "COMPONENTS", "SYSTEM_STRESS_GLOBAL_MULTIPLIER" } },
    { "aiOverloadControl", "bool", { "AI_WORKER", "ENABLED" } },
    { "contractVehicleProtection", "bool", { "AI_WORKER", "CONTRACT_VEHICLE_PROTECTION" } },
    { "aiWorkerTargetStress", "float", { "AI_WORKER", "PID", "TARGET_STRESS" } },
    { "aiWorkerMinSpeed", "float", { "AI_WORKER", "PID", "MIN_SPEED" } },
    { "aiWorkerSelfService", "bool", { "AI_WORKER", "SELF_SERVICE", "ENABLED" } },
    { "aiWorkerRefusal", "bool", { "AI_WORKER", "REFUSAL", "ENABLED" } },
    { "instantInspection", "bool", { "MAINTENANCE", "INSTANT_INSPECTION" } },
    { "parkVehicle", "bool", { "MAINTENANCE", "PARK_VEHICLE" } },
    { "globalPriceMultiplier", "float", { "MAINTENANCE", "GLOBAL_SERVICE_PRICE_MULTIPLIER" } },
    { "globalTimeMultiplier", "float", { "MAINTENANCE", "GLOBAL_SERVICE_TIME_MULTIPLIER" } },
    { "selfRepairSecondsPerNormHour", "float", { "MAINTENANCE", "PLAYER_WORKSHOP", "SECONDS_PER_NORM_HOUR" } },
    { "dealerAlwaysAvailable", "bool", { "MAINTENANCE", "WORKSHOP", "DEALER_ALWAYS_AVAILABLE" } },
    -- { "mobileAlwaysAvailable", "bool", { "MAINTENANCE", "WORKSHOP", "MOBILE_ALWAYS_AVAILABLE" } },
    -- { "ownAlwaysAvailable", "bool", { "MAINTENANCE", "WORKSHOP", "OWN_ALWAYS_AVAILABLE" } },
    { "openHour", "float", { "MAINTENANCE", "WORKSHOP", "OPEN_HOUR" } },
    { "closeHour", "float", { "MAINTENANCE", "WORKSHOP", "CLOSE_HOUR" } },
    { "engineMaxHeat", "float", { "THERMAL", "ENGINE", "MAX_HEAT" } },
    { "transMaxHeat", "float", { "THERMAL", "TRANSMISSION", "CVT_MAX_HEAT" } },
    { "transManualMaxHeat", "float", { "THERMAL", "TRANSMISSION", "MANUAL_MAX_HEAT" } },
    { "transPsMaxHeat", "float", { "THERMAL", "TRANSMISSION", "POWERSHIFT_MAX_HEAT" } },
    { "temperatureChangeSpeed", "float", { "THERMAL", "TEMPERATURE_CHANGE_SPEED" } },
    { "maxDirtInfluence", "float", { "THERMAL", "MAX_DIRT_INFLUENCE" } },
    { "warmingBoostPower", "float", { "THERMAL", "WARMING_BOOST_POWER" } },
    -- Reuse the retired cooling divisor's float slot, preserving stream order.
    { "parkedThermalSpeed", "float", { "THERMAL", "PARKED_SPEED" } },
    { "batteryUsableCapacityFactor", "float", { "ELECTRICAL", "BATTERY_USABLE_CAPACITY_FACTOR" } },
    { "alternatorMaxOutput", "float", { "ELECTRICAL", "ALT_MAX_OUTPUT" } },
    { "storageDischargeFactor", "float", { "ELECTRICAL", "STORAGE_DISCHARGE_FACTOR" } },
    { "cloggingSpeed", "float", { "CONSUMABLES", "CLOGGING_SPEED" } },
    { "lubricationDryingSpeed", "float", { "CONSUMABLES", "LUBRICATION_DRYING_SPEED" } },
    { "fieldInspectionDuration", "float", { "CONSUMABLES", "PRESHIFT_INSPECTION_POINT_MS" } },
    { "preShiftInspectionCache", "bool", { "CONSUMABLES", "PRESHIFT_INSPECTION_CACHE_ENABLED" } },
    { "ownWorkshopManagement", "bool", { "MAINTENANCE", "OWN_WORKSHOP", "MANAGEMENT_ENABLED" } },
    { "ownWorkshopSalary", "float", { "MAINTENANCE", "OWN_WORKSHOP", "SALARY_MULTIPLIER" } },
    { "ownWorkshopEquipmentPrice", "float", { "MAINTENANCE", "OWN_WORKSHOP", "EQUIPMENT_PRICE_MULTIPLIER" } },
    { "ownWorkshopUpgradeDuration", "float", { "MAINTENANCE", "OWN_WORKSHOP", "UPGRADE_TIME_MULTIPLIER" } },
    { "debugMode", "bool", { "DEBUG" } },
    { "exhaustSmokeEnabled", "bool", { "VEHICLE_PERFORMANCE", "EXHAUST_SMOKE", "ENABLED" } },
    { "exhaustSmokeLifespan", "float", { "VEHICLE_PERFORMANCE", "EXHAUST_SMOKE", "LIFESPAN" } },
    { "exhaustSmokeSize", "float", { "VEHICLE_PERFORMANCE", "EXHAUST_SMOKE", "SIZE" } },
    { "exhaustSmokeRate", "float", { "VEHICLE_PERFORMANCE", "EXHAUST_SMOKE", "RATE" } },
    { "usedFluidsEnabled", "bool", { "USED_FLUIDS", "ENABLED" } },
    { "ownWorkshopContractorStaff", "bool", { "MAINTENANCE", "OWN_WORKSHOP", "CONTRACTOR_STAFF_ENABLED" } },
    { "manualDrainEnabled", "bool", { "USED_FLUIDS", "MANUAL_DRAIN_ENABLED" } },
    { "puddleFadeSpeed", "float", { "SERVICE_POINTS", "FIELD_DRAIN", "PUDDLE_FADE_SPEED" } },
    { "instantEvacuation", "bool", { "MAINTENANCE", "EVACUATION", "INSTANT" } },
    { "mainUpdateDelay", "float", { "MAIN", "UPDATE_DELAY" } },
    { "inactiveUpdateDelay", "float", { "MAIN", "INACTIVE_UPDATE_DELAY" } },
    { "triWallAutoLoad", "bool", { "TRIWALL_PALLET", "AUTO_LOAD_ENABLED" } },
    { "headerSkipsEnabled", "bool", { "COMPONENTS", "HEADER_SKIPS_ENABLED" } },
    { "mobileChargerBattery", "float", { "ELECTRICAL", "MOBILE_CHARGER_BATTERY_AH" } },
    { "equipmentNeedsPower", "bool", { "ELECTRICAL", "EQUIPMENT_NEEDS_POWER" } },
    { "roomHeatLoss", "float", { "ROOM_PROBE", "HEAT", "LOSS_PERCENT" } },
    { "electricityEnabled", "bool", { "ELECTRICITY", "ENABLED" } },
    { "electricityDualRate", "bool", { "ELECTRICITY", "DUAL_RATE" } },
    { "electricityDayPrice", "float", { "ELECTRICITY", "DAY_PRICE" } },
    { "electricityNightPrice", "float", { "ELECTRICITY", "NIGHT_PRICE" } },
    { "mowerSkipsEnabled", "bool", { "COMPONENTS", "MOWER_SKIPS_ENABLED" } },
}

local STREAM_WRITERS = {
    bool = function(streamId, value) streamWriteBool(streamId, value or false) end,
    float = function(streamId, value) streamWriteFloat32(streamId, tonumber(value) or 0) end
}

local STREAM_READERS = {
    bool = streamReadBool,
    float = streamReadFloat32
}


local function getConfigValue(path)
    local value = ADS_Config
    for _, key in ipairs(path) do
        value = value[key]
    end
    return value
end


local function setConfigValue(path, value)
    local target = ADS_Config
    for index = 1, #path - 1 do
        target = target[path[index]]
    end
    target[path[#path]] = value
end


function ADS_SettingsSyncEvent.captureConfig()
    local config = {}
    for _, definition in ipairs(SETTINGS_SCHEMA) do
        config[definition[1]] = getConfigValue(definition[3])
    end
    return config
end

function ADS_SettingsSyncEvent.captureDefaultConfig()
    local config = {}
    for _, definition in ipairs(SETTINGS_SCHEMA) do
        config[definition[1]] = ADS_Config.getDefaultSettingValue(table.concat(definition[3], "."))
    end
    return config
end


local function normalizeSetting(definition, value)
    local key, kind, path = definition[1], definition[2], definition[3]
    if path[1] == "MAIN" then
        return ADS_Config.normalizeSimulationUpdateDelay(path[2], value)
    elseif path[2] == "EXHAUST_SMOKE" and kind == "float" then
        return ADS_Config.normalizeExhaustSmokeSetting(path[3], value)
    elseif path[2] == "OWN_WORKSHOP" and kind == "float" then
        value = tonumber(value) or 1
        return value == value and math.clamp(value, 0, 3) or 1
    elseif key == "temperatureChangeSpeed" then
        return math.clamp(value, 0.5, 2.0)
    elseif key == "parkedThermalSpeed" then
        return ADS_Config.normalizeParkedSpeed(value)
    elseif key == "roomHeatLoss" then
        return ADS_Config.normalizeRoomHeatLoss(value)
    elseif path[1] == "ELECTRICITY" and kind == "float" then
        return ADS_Config.normalizeElectricityPrice(path[2], value)
    elseif key == "puddleFadeSpeed" then
        return math.clamp(tonumber(value) or 1, 0, 10)
    end
    return value
end

-- Only supplied settings are normalized and written. Both false and zero
-- are intentional edits. Settle parked discharge and electricity consumption
-- with the previous settings before changing their respective rates.
function ADS_SettingsSyncEvent.applyConfigValues(values)
    if values == nil then return false end
    local changes = {}
    local affectsElectricity = false
    for _, definition in ipairs(SETTINGS_SCHEMA) do
        local key, path = definition[1], definition[3]
        local value = values[key]
        if key == "storageDischargeFactor" and value ~= nil and value ~= ADS_Config.normalizeStorageDischargeFactor(value) then
            value = nil
        end
        if value ~= nil then
            value = normalizeSetting(definition, value)
            if value ~= getConfigValue(path) then
                changes[key] = value
                affectsElectricity = affectsElectricity or path[1] == "ELECTRICITY" or key == "mobileChargerBattery"
                    or key == "equipmentNeedsPower" or key == "batteryUsableCapacityFactor" or key == "alternatorMaxOutput"
            end
        end
    end
    if next(changes) == nil then return false end

    -- A single admin edit can change the battery's acceptance and the price
    -- of the same charge. Complete all pending intervals under the old values.
    if g_server ~= nil then
        if changes.storageDischargeFactor ~= nil and ADS_Electrical ~= nil and ADS_Electrical.flushStorageDischarge ~= nil then
            ADS_Electrical.flushStorageDischarge()
        end
        if changes.parkedThermalSpeed ~= nil and ADS_Thermal ~= nil then ADS_Thermal.flushParkedFleet() end
        if affectsElectricity and ADS_Electricity ~= nil and ADS_Electricity.flushAll ~= nil then ADS_Electricity.flushAll() end
    end
    for _, definition in ipairs(SETTINGS_SCHEMA) do
        local value = changes[definition[1]]
        if value ~= nil then setConfigValue(definition[3], value) end
    end
    if changes.equipmentNeedsPower == false and g_server ~= nil and ADS_MainsCord ~= nil then
        ADS_MainsCord.stowAllServer()
    end
    if ADS_Config.notifyConfigValuesChanged ~= nil then ADS_Config.notifyConfigValuesChanged() end
    return true
end

local function applySharedConfig(values)
    local previous = ADS_SettingsSyncEvent.captureConfig()
    if not ADS_SettingsSyncEvent.applyConfigValues(values) then return false end
    ADS_SettingsPage.onSharedConfigChanged(previous, ADS_SettingsSyncEvent.captureConfig())
    return true
end


function ADS_SettingsSyncEvent.emptyNew()
    return Event.new(ADS_SettingsSyncEvent_mt)
end


function ADS_SettingsSyncEvent.new()
    local self = ADS_SettingsSyncEvent.emptyNew()
    local config = ADS_SettingsSyncEvent.captureConfig()
    for key, value in pairs(config) do
        self[key] = value
    end
    return self
end


function ADS_SettingsSyncEvent:writeStream(streamId, connection)
    for _, definition in ipairs(SETTINGS_SCHEMA) do
        local value = self[definition[1]]
        if value == nil then
            value = getConfigValue(definition[3])
        end
        STREAM_WRITERS[definition[2]](streamId, value)
    end
end


function ADS_SettingsSyncEvent:readStream(streamId, connection)
    for _, definition in ipairs(SETTINGS_SCHEMA) do
        self[definition[1]] = STREAM_READERS[definition[2]](streamId)
    end
    self:run(connection)
end


function ADS_SettingsSyncEvent:run(connection)
    if connection ~= nil and connection:getIsServer() then
        applySharedConfig(self)
    end
end


function ADS_SettingsSyncEvent.synchronize(connection)
    if connection ~= nil then
        connection:sendEvent(ADS_SettingsSyncEvent.new())
    elseif g_currentMission ~= nil and g_currentMission:getIsServer() and g_server ~= nil then
        g_server:broadcastEvent(ADS_SettingsSyncEvent.new())
    end
end


-- ==========================================================
--                     ADMIN SETTINGS EDITS
-- ==========================================================

ADS_SettingsChangeEvent = {}
local ADS_SettingsChangeEvent_mt = Class(ADS_SettingsChangeEvent, Event)
InitEventClass(ADS_SettingsChangeEvent, "ADS_SettingsChangeEvent")

function ADS_SettingsChangeEvent.emptyNew()
    return Event.new(ADS_SettingsChangeEvent_mt)
end

function ADS_SettingsChangeEvent.new(changes)
    local self = ADS_SettingsChangeEvent.emptyNew()
    self.changes = changes
    return self
end

function ADS_SettingsChangeEvent:writeStream(streamId, connection)
    for _, definition in ipairs(SETTINGS_SCHEMA) do
        local value = self.changes[definition[1]]
        streamWriteBool(streamId, value ~= nil)
        if value ~= nil then STREAM_WRITERS[definition[2]](streamId, value) end
    end
end

function ADS_SettingsChangeEvent:readStream(streamId, connection)
    self.changes = {}
    for _, definition in ipairs(SETTINGS_SCHEMA) do
        if streamReadBool(streamId) then
            self.changes[definition[1]] = STREAM_READERS[definition[2]](streamId)
        end
    end
    self:run(connection)
end

function ADS_SettingsChangeEvent:run(connection)
    if connection == nil or connection:getIsServer() then return end
    local user = ADS_Utils.getConnectionUser(connection)
    if user ~= nil and user:getIsMasterUser() then
        ADS_SettingsChangeEvent.commit(self.changes, connection)
    end
end

function ADS_SettingsChangeEvent.commit(changes, connection)
    if g_currentMission == nil or not g_currentMission:getIsServer() then return end
    if applySharedConfig(changes) then
        ADS_Config.saveToXMLFile()
        -- The sender also needs the server's merged and normalized values.
        ADS_SettingsSyncEvent.synchronize()
    elseif connection ~= nil then
        ADS_SettingsSyncEvent.synchronize(connection)
    end
end

function ADS_SettingsChangeEvent.send(changes)
    if g_currentMission:getIsServer() then
        ADS_SettingsChangeEvent.commit(changes)
    elseif g_client ~= nil then
        g_client:getServerConnection():sendEvent(ADS_SettingsChangeEvent.new(changes))
    end
end

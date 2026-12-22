-- ADS_SettingsSyncEvent
-- Synchronizes the adjustable settings between an admin client and the server.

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
    { "coolingSlowdownPower", "float", { "THERMAL", "COOLING_SLOWDOWN_POWER" } },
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


--- The single apply point for config values: both ADS_SettingsPage and the
--- sync event go through here, and it notifies the mod about the change.
function ADS_SettingsSyncEvent.applyConfigValues(values)
    if values == nil then
        return
    end

    local oldStorageFactor = ADS_Config.ELECTRICAL.STORAGE_DISCHARGE_FACTOR
    local storageFactor = values.storageDischargeFactor
    if storageFactor ~= ADS_Config.normalizeStorageDischargeFactor(storageFactor) then
        storageFactor = oldStorageFactor
    end
    if storageFactor ~= oldStorageFactor and g_server ~= nil and ADS_Electrical ~= nil
        and ADS_Electrical.flushStorageDischarge ~= nil then
        ADS_Electrical.flushStorageDischarge()
    end

    for _, definition in ipairs(SETTINGS_SCHEMA) do
        local value = values[definition[1]]
        if definition[3][1] == "MAIN" then
            value = ADS_Config.normalizeSimulationUpdateDelay(definition[3][2], value)
        end
        if definition[3][2] == "EXHAUST_SMOKE" and definition[2] == "float" then
            value = ADS_Config.normalizeExhaustSmokeSetting(definition[3][3], value)
        end
        if definition[1] == "storageDischargeFactor" then
            value = storageFactor
        end
        if definition[2] == "float" and definition[3][2] == "OWN_WORKSHOP" then
            value = tonumber(value) or 1
            if value ~= value then
                value = 1
            end
            value = math.clamp(value, 0, 3)
        end
        setConfigValue(definition[3], value)
    end
    if ADS_Config.notifyConfigValuesChanged ~= nil then
        ADS_Config.notifyConfigValuesChanged()
    end
end


local function applyReceivedConfig(event)
    local oldBatteryCapacityFactor = ADS_Config.ELECTRICAL.BATTERY_USABLE_CAPACITY_FACTOR
    local oldConfig = {
        parkVehicle = ADS_Config.MAINTENANCE.PARK_VEHICLE,
        instantInspection = ADS_Config.MAINTENANCE.INSTANT_INSPECTION
    }

    local receivedConfig = {}
    for _, definition in ipairs(SETTINGS_SCHEMA) do
        receivedConfig[definition[1]] = event[definition[1]]
    end
    receivedConfig.temperatureChangeSpeed = math.clamp(receivedConfig.temperatureChangeSpeed, 0.5, 2.0)
    receivedConfig.puddleFadeSpeed = math.clamp(tonumber(receivedConfig.puddleFadeSpeed) or 1, 0, 10)
    ADS_SettingsSyncEvent.applyConfigValues(receivedConfig)

    ADS_SettingsPage.applyPendingConfigSideEffects(oldConfig, {
        parkVehicle = event.parkVehicle,
        instantInspection = event.instantInspection
    })

    if math.abs((oldBatteryCapacityFactor or 0) - (event.batteryUsableCapacityFactor or 0)) > 0.0001 then
        ADS_SettingsPage.rescaleVehicleBatteryCharge()
    end

    ADS_Main:forceWorkshopUpdate(true)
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
    if connection == nil then
        return
    end
    if connection:getIsServer() then
        applyReceivedConfig(self)
        return
    end

    local user = ADS_Utils.getConnectionUser(connection)
    if user == nil or not user:getIsMasterUser() then
        return
    end

    applyReceivedConfig(self)
    ADS_Config.saveToXMLFile()
    ADS_SettingsSyncEvent.synchronize(nil, connection)
end


function ADS_SettingsSyncEvent.send()
    if g_client ~= nil then
        g_client:getServerConnection():sendEvent(ADS_SettingsSyncEvent.new())
    end
end


function ADS_SettingsSyncEvent.synchronize(connection, excludedConnection)
    if connection ~= nil then
        connection:sendEvent(ADS_SettingsSyncEvent.new())
    elseif g_currentMission ~= nil and g_currentMission:getIsServer() and g_server ~= nil then
        g_server:broadcastEvent(ADS_SettingsSyncEvent.new(), nil, excludedConnection)
    else
        ADS_SettingsSyncEvent.send()
    end
end

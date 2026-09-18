-- ADS_SettingsSyncEvent
-- Synchronizes the adjustable settings between an admin client and the server.

ADS_SettingsSyncEvent = {}
local ADS_SettingsSyncEvent_mt = Class(ADS_SettingsSyncEvent, Event)

InitEventClass(ADS_SettingsSyncEvent, "ADS_SettingsSyncEvent")


local SETTINGS_SCHEMA = {
    { "maintenanceInterval", "float", 5, { "MAINTENANCE", "INTERVAL" } },
    { "vehicleLifespan", "float", 100, { "COMPONENTS", "VEHICLE_LIFESPAN" } },
    { "passiveWearEnabled", "bool", false, { "COMPONENTS", "PASSIVE_WEAR_ENABLED" } },
    { "enableWarningMessages", "bool", false, { "SPECIALIZATION", "ENABLE_WARNING_MESSAGES" } },
    { "systemStressGlobalMultiplier", "float", 1.0, { "COMPONENTS", "SYSTEM_STRESS_GLOBAL_MULTIPLIER" } },
    { "aiOverloadControl", "bool", false, { "AI_WORKER", "ENABLED" } },
    { "contractVehicleProtection", "bool", false, { "AI_WORKER", "CONTRACT_VEHICLE_PROTECTION" } },
    { "aiWorkerTargetStress", "float", 0.3, { "AI_WORKER", "PID", "TARGET_STRESS" } },
    { "aiWorkerMinSpeed", "float", 3.0, { "AI_WORKER", "PID", "MIN_SPEED" } },
    { "instantInspection", "bool", false, { "MAINTENANCE", "INSTANT_INSPECTION" } },
    { "parkVehicle", "bool", false, { "MAINTENANCE", "PARK_VEHICLE" } },
    { "globalPriceMultiplier", "float", 1, { "MAINTENANCE", "GLOBAL_SERVICE_PRICE_MULTIPLIER" } },
    { "globalTimeMultiplier", "float", 1, { "MAINTENANCE", "GLOBAL_SERVICE_TIME_MULTIPLIER" } },
    { "dealerAlwaysAvailable", "bool", false, { "MAINTENANCE", "WORKSHOP", "DEALER_ALWAYS_AVAILABLE" } },
    { "mobileAlwaysAvailable", "bool", false, { "MAINTENANCE", "WORKSHOP", "MOBILE_ALWAYS_AVAILABLE" } },
    { "ownAlwaysAvailable", "bool", false, { "MAINTENANCE", "WORKSHOP", "OWN_ALWAYS_AVAILABLE" } },
    { "mobileWorkshopRestrictionsEnabled", "bool", false, { "MAINTENANCE", "WORKSHOP", "MOBILE_WORKSHOP_RESTRICTIONS_ENABLED" } },
    { "openHour", "float", 8, { "MAINTENANCE", "WORKSHOP", "OPEN_HOUR" } },
    { "closeHour", "float", 19, { "MAINTENANCE", "WORKSHOP", "CLOSE_HOUR" } },
    { "engineMaxHeat", "float", 1.05, { "THERMAL", "ENGINE", "MAX_HEAT" } },
    { "transMaxHeat", "float", 1.05, { "THERMAL", "TRANSMISSION", "CVT_MAX_HEAT" } },
    { "temperatureChangeSpeed", "float", 1.4, { "THERMAL", "TEMPERATURE_CHANGE_SPEED" } },
    { "maxDirtInfluence", "float", 0.2, { "THERMAL", "MAX_DIRT_INFLUENCE" } },
    { "warmingBoostPower", "float", 1.0, { "THERMAL", "WARMING_BOOST_POWER" } },
    { "coolingSlowdownPower", "float", 1.0, { "THERMAL", "COOLING_SLOWDOWN_POWER" } },
    { "batteryUsableCapacityFactor", "float", 0.1, { "ELECTRICAL", "BATTERY_USABLE_CAPACITY_FACTOR" } },
    { "alternatorMaxOutput", "float", 100, { "ELECTRICAL", "ALT_MAX_OUTPUT" } },
    { "idleCurrentA", "float", 0.5, { "ELECTRICAL", "IDLE_CURRENT_A" } },
    { "cloggingSpeed", "float", 1.0, { "CONSUMABLES", "CLOGGING_SPEED" } },
    { "fieldInspectionDuration", "float", 6000, { "CONSUMABLES", "VISUAL_INSPECTION_DURATION" } },
    { "preShiftInspectionCache", "bool", true, { "CONSUMABLES", "PRESHIFT_INSPECTION_CACHE_ENABLED" } },
    { "debugMode", "bool", false, { "DEBUG" } }
}

local STREAM_WRITERS = {
    bool = function(streamId, value) streamWriteBool(streamId, value or false) end,
    float = streamWriteFloat32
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
        config[definition[1]] = getConfigValue(definition[4])
    end
    return config
end


function ADS_SettingsSyncEvent.applyConfigValues(values)
    if values == nil then
        return
    end

    for _, definition in ipairs(SETTINGS_SCHEMA) do
        setConfigValue(definition[4], values[definition[1]])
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
            value = definition[3]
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
    if connection:getIsServer() then
        applyReceivedConfig(self)
        return
    end

    local userId = g_currentMission.userManager:getUserIdByConnection(connection)
    local user = g_currentMission.userManager:getUserByUserId(userId)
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

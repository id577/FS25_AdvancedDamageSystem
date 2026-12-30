local function assertEqual(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

local function assertTrue(value, message)
    assertEqual(value == true, true, message)
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

local files = {}
local saveAttempts = {}
local createFailures = {}
local closedDocuments = 0
local cacheNotifications = 0

ADS_Workshop = {
    invalidateContexts = function() cacheNotifications = cacheNotifications + 1 end
}

function getUserProfileAppPath()
    return "profile/"
end

function createFolder(_)
end

function fileExists(fileName)
    return files[fileName] ~= nil
end

function createXMLFile(_, fileName, _)
    saveAttempts[fileName] = (saveAttempts[fileName] or 0) + 1
    if createFailures[fileName] then
        return 0
    end
    return { fileName = fileName, values = {} }
end

function loadXMLFile(_, fileName)
    local file = files[fileName]
    if file == false then
        return 0
    end
    return file
end

function saveXMLFile(xmlFile)
    files[xmlFile.fileName] = xmlFile
end

function delete(_)
    closedDocuments = closedDocuments + 1
end

function setXMLFloat(xmlFile, path, value)
    xmlFile.values[path] = { valueType = "float", value = value }
end

function setXMLBool(xmlFile, path, value)
    xmlFile.values[path] = { valueType = "bool", value = value }
end

function getXMLFloat(xmlFile, path)
    local entry = xmlFile.values[path]
    if entry ~= nil then
        return entry.value
    end
    return nil
end

function getXMLBool(xmlFile, path)
    local entry = xmlFile.values[path]
    if entry ~= nil then
        return entry.value
    end
    return nil
end

g_currentMission = {
    missionInfo = { savegameDirectory = "savegame", savegameIndex = 7 },
    getIsServer = function() return true end
}

local function reloadConfig()
    ADS_Config = nil
    dofile("scripts/ADS_Config.lua")
end

local function resetFiles()
    files = {}
    saveAttempts = {}
    createFailures = {}
    closedDocuments = 0
    cacheNotifications = 0
end

local function makeFile(values)
    return { values = values }
end

local function scalarPath(key)
    return "advancedDamageSystem." .. key
end

local expectedFields = {
    VER = "float", MAINTENANCE_INTERVAL = "float", VEHICLE_LIFESPAN = "float",
    PASSIVE_WEAR_ENABLED = "bool", HEADER_SKIPS_ENABLED = "bool", MOWER_SKIPS_ENABLED = "bool", SYSTEM_STRESS_GLOBAL_MULTIPLIER = "float",
    ENABLE_WARNING_MESSAGES = "bool", EXHAUST_SMOKE_ENABLED = "bool", AI_OVERLOAD_CONTROL = "bool",
    EXHAUST_SMOKE_LIFESPAN = "float", EXHAUST_SMOKE_SIZE = "float", EXHAUST_SMOKE_RATE = "float", USED_FLUIDS_ENABLED = "bool",
    CONTRACT_VEHICLE_PROTECTION = "bool", AI_WORKER_TARGET_STRESS = "float",
    AI_WORKER_MIN_SPEED = "float", AI_WORKER_SELF_SERVICE = "bool", AI_WORKER_REFUSAL = "bool",
    INSTANT_INSPECTION = "bool", PARK_VEHICLE = "bool",
    PRICE_MULTIPLIER = "float", TIME_MULTIPLIER = "float", SELF_REPAIR_SECONDS_PER_NORM_HOUR = "float", DEALER_ALWAYS_AVAILABLE = "bool",
    OWN_WORKSHOP_SALARY_MULTIPLIER = "float", OWN_WORKSHOP_EQUIPMENT_PRICE_MULTIPLIER = "float",
    OWN_WORKSHOP_UPGRADE_TIME_MULTIPLIER = "float",
    OWN_WORKSHOP_MANAGEMENT_ENABLED = "bool",
    OWN_WORKSHOP_CONTRACTOR_STAFF_ENABLED = "bool",
    OPEN_HOUR = "float", CLOSE_HOUR = "float",
    ENGINE_MAX_HEAT = "float", TRANS_CVT_MAX_HEAT = "float", TRANS_CVT_MIN_HEAT = "float",
    TRANS_MANUAL_MAX_HEAT = "float", TRANS_MANUAL_MIN_HEAT = "float",
    TRANS_PS_MAX_HEAT = "float", TRANS_PS_MIN_HEAT = "float",
    TEMPERATURE_CHANGE_SPEED = "float", MAX_DIRT_INFLUENCE = "float",
    WARMING_BOOST_POWER = "float", PARKED_THERMAL_SPEED = "float",
    ROOM_HEAT_LOSS_PERCENT = "float",
    BATTERY_USABLE_CAPACITY_FACTOR = "float", ALT_MAX_OUTPUT = "float", MOBILE_CHARGER_BATTERY_AH = "float", EQUIPMENT_NEEDS_POWER = "bool", STORAGE_DISCHARGE_FACTOR = "float",
    ELECTRICITY_ENABLED = "bool", ELECTRICITY_DUAL_RATE = "bool",
    ELECTRICITY_DAY_PRICE = "float", ELECTRICITY_NIGHT_PRICE = "float",
    CLOGGING_SPEED = "float", LUBRICATION_DRYING_SPEED = "float",
    PRESHIFT_INSPECTION_POINT_MS = "float", PRESHIFT_INSPECTION_CACHE = "bool",
    MAIN_UPDATE_DELAY = "float", INACTIVE_UPDATE_DELAY = "float", PUDDLE_FADE_SPEED = "float",
    MANUAL_DRAIN_ENABLED = "bool", INSTANT_EVACUATION = "bool", TRIWALL_AUTO_LOAD_ENABLED = "bool",
    RAYCAST_DISTANCE = "float",
    JUMPER_CABLES_MAX_CONNECTION_DISTANCE = "float", DEBUG_MODE = "bool"
}

resetFiles()
reloadConfig()
ADS_Config.DEBUG = false
ADS_Config.COMPONENTS.HEADER_SKIPS_ENABLED = false
ADS_Config.COMPONENTS.MOWER_SKIPS_ENABLED = false
assertEqual(ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.ENABLED, true, "smoke defaults to enabled")
ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.ENABLED = false
assertEqual(ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.SIZE, 1.2, "smoke size defaults to 120 percent")
ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.LIFESPAN = 1
ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.SIZE = 0.5
ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.RATE = 2
ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = 2
ADS_Config.MAINTENANCE.WORKSHOP.DEALER_ALWAYS_AVAILABLE = false
ADS_Config.THERMAL.TEMPERATURE_CHANGE_SPEED = 4
assertEqual(ADS_Config.THERMAL.PARKED_SPEED, 1, "parked model defaults to research rates")
ADS_Config.THERMAL.PARKED_SPEED = 0.7
ADS_Config.ROOM_PROBE.HEAT.LOSS_PERCENT = 130
assertEqual(ADS_Config.CONSUMABLES.LUBRICATION_DRYING_SPEED, 1, "grease drying defaults to 100 percent")
ADS_Config.CONSUMABLES.LUBRICATION_DRYING_SPEED = 2
assertEqual(ADS_Config.ELECTRICAL.STORAGE_DISCHARGE_FACTOR, 1, "storage discharge defaults to 100 percent")
ADS_Config.ELECTRICAL.STORAGE_DISCHARGE_FACTOR = 0
ADS_Config.ELECTRICITY.ENABLED = false
ADS_Config.ELECTRICITY.DUAL_RATE = false
ADS_Config.ELECTRICITY.DAY_PRICE = 0.37
ADS_Config.ELECTRICITY.NIGHT_PRICE = 0
assertTrue(ADS_Config.saveToXMLFile(), "server save succeeds")

local savegameFile = files["savegame/advancedDamageSystem.xml"]
local sharedFile = files[ADS_Config.getSharedSettingsFilePath()]
assertTrue(savegameFile ~= nil and sharedFile ~= nil, "save writes savegame and shared files")
local scalarCount, floatCount, boolCount = 0, 0, 0
for key, expectedType in pairs(expectedFields) do
    local entry = savegameFile.values[scalarPath(key)]
    assertTrue(entry ~= nil, "writes " .. key)
    assertEqual(entry.valueType, expectedType, "writes type for " .. key)
    scalarCount = scalarCount + 1
    if expectedType == "float" then floatCount = floatCount + 1 else boolCount = boolCount + 1 end
end
assertEqual(scalarCount, 66, "scalar field count")
assertEqual(floatCount, 43, "float field count")
assertEqual(boolCount, 23, "bool field count")
for _, key in ipairs({"ENABLED", "DUAL_RATE", "DAY_PRICE", "NIGHT_PRICE"}) do
    local path = scalarPath("ELECTRICITY_" .. key)
    assertEqual(sharedFile.values[path].value, ADS_Config.ELECTRICITY[key], "shared electricity setting " .. key)
end
assertEqual(savegameFile.values[scalarPath("LUBRICATION_DRYING_SPEED")].value, 2, "writes grease drying to savegame")
assertEqual(sharedFile.values[scalarPath("LUBRICATION_DRYING_SPEED")].value, 2, "writes grease drying to shared settings")
assertEqual(savegameFile.values[scalarPath("STORAGE_DISCHARGE_FACTOR")].value, 0, "writes disabled storage discharge to savegame")
assertEqual(sharedFile.values[scalarPath("STORAGE_DISCHARGE_FACTOR")].value, 0, "writes disabled storage discharge to shared settings")
assertEqual(savegameFile.values[scalarPath("EXHAUST_SMOKE_ENABLED")].value, false, "savegame writes disabled smoke")
assertEqual(sharedFile.values[scalarPath("EXHAUST_SMOKE_ENABLED")].value, false, "shared defaults write disabled smoke")
assertEqual(savegameFile.values[scalarPath("EXHAUST_SMOKE_LIFESPAN")].value, 1, "writes smoke lifespan")
assertEqual(savegameFile.values[scalarPath("EXHAUST_SMOKE_SIZE")].value, 0.5, "writes smoke size")
assertEqual(savegameFile.values[scalarPath("EXHAUST_SMOKE_RATE")].value, 2, "writes smoke rate")
assertEqual(sharedFile.values[scalarPath("EXHAUST_SMOKE_LIFESPAN")].value, 1, "writes smoke lifespan")
assertEqual(sharedFile.values[scalarPath("EXHAUST_SMOKE_SIZE")].value, 0.5, "writes smoke size")
assertEqual(sharedFile.values[scalarPath("EXHAUST_SMOKE_RATE")].value, 2, "writes smoke rate")
assertEqual(savegameFile.values[scalarPath("MAINTENANCE_INTERVAL")].value, 2.5, "writes legacy interval hours")
assertEqual(savegameFile.values[scalarPath("HEADER_SKIPS_ENABLED")].value, false, "save disabled header misses")
assertEqual(savegameFile.values[scalarPath("MOWER_SKIPS_ENABLED")].value, false, "save disabled mower misses")
assertEqual(savegameFile.values[scalarPath("DEALER_ALWAYS_AVAILABLE")].value, false, "writes false")
assertEqual(savegameFile.values[scalarPath("TEMPERATURE_CHANGE_SPEED")].value, 4, "write does not normalize")
assertEqual(savegameFile.values[scalarPath("PARKED_THERMAL_SPEED")].value, 0.7, "save parked speed")
assertEqual(sharedFile.values[scalarPath("PARKED_THERMAL_SPEED")].value, 0.7, "shared parked speed")
assertEqual(savegameFile.values[scalarPath("ROOM_HEAT_LOSS_PERCENT")].value, 130, "save heat loss")
assertEqual(sharedFile.values[scalarPath("ROOM_HEAT_LOSS_PERCENT")].value, 130, "shared heat loss")
for path in pairs(savegameFile.values) do
    assertTrue(expectedFields[path:match("advancedDamageSystem%.(.+)")] ~= nil, "does not write legacy scalar key")
end
assertEqual(savegameFile.values[scalarPath("TUTORIAL_MODE")], nil, "savegame omits personal tutorial mode")
assertEqual(sharedFile.values[scalarPath("TUTORIAL_MODE")], nil, "shared file omits personal tutorial mode")
for messageId in pairs(ADS_Config.TUTORIAL.MESSAGES) do
    assertEqual(savegameFile.values["advancedDamageSystem.tutorialMessages." .. messageId], nil, "savegame omits personal tutorial message")
    assertEqual(sharedFile.values["advancedDamageSystem.tutorialMessages." .. messageId], nil, "shared omits tutorial message")
end

savegameFile.values[scalarPath("SEED_METER_DIRT_MULTIPLIER")] = {value = 0}
reloadConfig()
ADS_Config.loadFromXMLFile()
assertEqual(ADS_Config.THERMAL.PARKED_SPEED, 0.7, "parked speed survives save/load")
assertEqual(ADS_Config.ROOM_PROBE.HEAT.LOSS_PERCENT, 130, "heat loss survives save/load")
assertEqual(ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.ENABLED, false, "disabled smoke survives save/load")
assertEqual(ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.LIFESPAN, 1, "smoke lifespan survives save/load")
assertEqual(ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.SIZE, 0.5, "smoke size survives save/load")
assertEqual(ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.RATE, 2, "smoke rate survives save/load")
assertEqual(ADS_Config.CONSUMABLES.SEED_METER_DIRT_MULTIPLIER, nil, "obsolete setting is ignored on load")
assertEqual(ADS_Config.CONSUMABLES.LUBRICATION_DRYING_SPEED, 2, "grease drying survives save/load")
assertEqual(ADS_Config.ELECTRICAL.STORAGE_DISCHARGE_FACTOR, 0, "disabled storage discharge survives save/load")
assertEqual(ADS_Config.ELECTRICITY.ENABLED, false, "disabled electricity pricing survives save/load")
assertEqual(ADS_Config.ELECTRICITY.DUAL_RATE, false, "flat rate survives save/load")
assertEqual(ADS_Config.ELECTRICITY.DAY_PRICE, 0.37, "day price survives save/load")
assertEqual(ADS_Config.ELECTRICITY.NIGHT_PRICE, 0, "free night rate survives save/load")

resetFiles()
reloadConfig()
files["savegame/advancedDamageSystem.xml"] = makeFile({
    [scalarPath("VER")] = { value = 1 },
    [scalarPath("PASSIVE_WEAR_ENABLED")] = { value = false },
    [scalarPath("MAINTENANCE_INTERVAL")] = { value = 10 },
    [scalarPath("DEALER_ALWAYS_AVAILABLE")] = { value = false },
    [scalarPath("ALWAYS_AVAILABLE")] = { value = true },
    [scalarPath("TRANS_CVT_MAX_HEAT")] = { value = 0 },
    [scalarPath("TRANS_MAX_HEAT")] = { value = 100 },
    [scalarPath("TRANS_CVT_MIN_HEAT")] = { value = 0 },
    [scalarPath("TRANS_MIN_HEAT")] = { value = 10 },
    [scalarPath("RAYCAST_DISTANCE")] = { value = 0 },
    [scalarPath("JUMPER_CABLES_RAYCAST_DISTANCE")] = { value = 12 },
    [scalarPath("TEMPERATURE_CHANGE_SPEED")] = { value = 3 },
    [scalarPath("COOLING_SLOWDOWN_POWER")] = { value = 12 },
    [scalarPath("IDLE_CURRENT_A")] = { value = 0.8 },
    ["advancedDamageSystem.tutorialMessages.WELCOME"] = { value = false }
})
ADS_Config.VER = 136
ADS_Config.TUTORIAL.MODE = false
ADS_Config.TUTORIAL.MESSAGES.WELCOME = true
ADS_Config.loadFromXMLFile()
assertTrue(ADS_Config._loaded, "valid version marks loaded")
assertEqual(ADS_Config.ELECTRICAL.STORAGE_DISCHARGE_FACTOR, 1, "old standby current is not used as storage discharge")
assertEqual(ADS_Config.ELECTRICAL.IDLE_CURRENT_A, 0.3, "old standby current does not overwrite ignition-on load")
assertEqual(ADS_Config.CONSUMABLES.LUBRICATION_DRYING_SPEED, 1, "old saves keep the default grease drying speed")
assertEqual(ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.ENABLED, true, "old settings without smoke toggle keep enabled default")
assertEqual(ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.LIFESPAN, 3.5, "old settings use smoke lifespan default")
assertEqual(ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.SIZE, 1.2, "old settings use smoke size default")
assertEqual(ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.RATE, 1, "old settings use smoke rate default")
assertEqual(ADS_Config.VER, 136, "saved version does not replace current version")
assertEqual(ADS_Config.COMPONENTS.PASSIVE_WEAR_ENABLED, false, "reads false")
assertEqual(ADS_Config.COMPONENTS.HEADER_SKIPS_ENABLED, true, "old save defaults to misses enabled")
assertEqual(ADS_Config.COMPONENTS.MOWER_SKIPS_ENABLED, true, "old save defaults to misses enabled")
assertEqual(ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER, 0.5, "reads legacy interval hours as wear multiplier")
assertEqual(ADS_Config.MAINTENANCE.WORKSHOP.DEALER_ALWAYS_AVAILABLE, false, "current bool overrides alias")
assertEqual(ADS_Config.THERMAL.TRANSMISSION.CVT_MAX_HEAT, 0, "current max heat overrides alias")
assertEqual(ADS_Config.THERMAL.TRANSMISSION.CVT_MIN_HEAT, 0, "current min heat overrides alias")
assertEqual(ADS_Config.HAND_TOOLS.RAYCAST_DISTANCE, 0, "current raycast distance overrides alias")
assertEqual(ADS_Config.THERMAL.TEMPERATURE_CHANGE_SPEED, 2, "read clamps temperature speed")
assertEqual(ADS_Config.THERMAL.PARKED_SPEED, 1, "old cooling divisor is not a speed multiplier")
assertEqual(ADS_Config.ROOM_PROBE.HEAT.LOSS_PERCENT, 100, "older saves keep the original heat loss")
assertEqual(ADS_Config.normalizeRoomHeatLoss(-1), 50, "minimum heat loss")
assertEqual(ADS_Config.normalizeRoomHeatLoss(999), 200, "maximum heat loss")
assertEqual(ADS_Config.normalizeRoomHeatLoss(0/0), 100, "invalid heat loss falls back to default")
assertEqual(ADS_Config.normalizeParkedSpeed(-1), 0.5, "limited slowdown")
assertEqual(ADS_Config.normalizeParkedSpeed(3), 2, "limited acceleration")
assertEqual(ADS_Config.normalizeParkedSpeed(1.1999999), 1.2, "network rounding")
assertEqual(ADS_Config.normalizeParkedSpeed(0/0), 1, "invalid multiplier")
assertEqual(ADS_Config.TUTORIAL.MODE, false, "general load preserves local mode")
assertEqual(ADS_Config.TUTORIAL.MESSAGES.WELCOME, true, "general load ignores legacy tutorial message")
for messageId, defaultValue in pairs(ADS_Config.TUTORIAL.MESSAGE_DEFAULTS) do
    if messageId ~= "WELCOME" then
        assertEqual(ADS_Config.TUTORIAL.MESSAGES[messageId], defaultValue == true, "general load preserves other tutorial messages")
    end
end

local aliasCases = {
    { key = "ALWAYS_AVAILABLE", value = false, read = function() return ADS_Config.MAINTENANCE.WORKSHOP.DEALER_ALWAYS_AVAILABLE end },
    { key = "TRANS_MAX_HEAT", value = 55, read = function() return ADS_Config.THERMAL.TRANSMISSION.CVT_MAX_HEAT end },
    { key = "TRANS_MIN_HEAT", value = 5, read = function() return ADS_Config.THERMAL.TRANSMISSION.CVT_MIN_HEAT end },
    { key = "JUMPER_CABLES_RAYCAST_DISTANCE", value = 17, read = function() return ADS_Config.HAND_TOOLS.RAYCAST_DISTANCE end }
}
for _, aliasCase in ipairs(aliasCases) do
    resetFiles()
    reloadConfig()
    files["savegame/advancedDamageSystem.xml"] = makeFile({
        [scalarPath("VER")] = { value = 1 },
        [scalarPath(aliasCase.key)] = { value = aliasCase.value }
    })
    ADS_Config.loadFromXMLFile()
    assertEqual(aliasCase.read(), aliasCase.value, "reads alias " .. aliasCase.key)
end

resetFiles()
reloadConfig()
ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = 99
files["savegame/advancedDamageSystem.xml"] = makeFile({ [scalarPath("MAINTENANCE_INTERVAL")] = { value = 0 } })
ADS_Config.loadFromXMLFile()
assertEqual(ADS_Config._loaded, nil, "missing version does not mark loaded")
assertEqual(ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER, 99, "missing version leaves settings unchanged")

resetFiles()
reloadConfig()
ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = 99
files["savegame/advancedDamageSystem.xml"] = false
files[ADS_Config.getSharedSettingsFilePath()] = makeFile({
    [scalarPath("VER")] = { value = 1 },
    [scalarPath("MAINTENANCE_INTERVAL")] = { value = 10 }
})
ADS_Config.TUTORIAL.MESSAGES.WELCOME = false
ADS_Config.loadFromXMLFile()
assertEqual(ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER, 99, "invalid savegame does not fall back to shared settings")
assertEqual(ADS_Config._loaded, nil, "invalid savegame does not mark loaded")

resetFiles()
reloadConfig()
files[ADS_Config.getSharedSettingsFilePath()] = makeFile({
    [scalarPath("VER")] = { value = 1 },
    [scalarPath("MAINTENANCE_INTERVAL")] = { value = 10 }
})
ADS_Config.TUTORIAL.MESSAGES.WELCOME = true
ADS_Config.loadFromXMLFile()
assertEqual(ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER, 0.5, "missing savegame falls back to shared settings")
for messageId, defaultValue in pairs(ADS_Config.TUTORIAL.MESSAGE_DEFAULTS) do
    assertEqual(ADS_Config.TUTORIAL.MESSAGES[messageId], messageId == "WELCOME" or defaultValue == true, "shared load preserves personal tutorial history")
end

resetFiles()
reloadConfig()
createFailures["savegame/advancedDamageSystem.xml"] = true
assertEqual(ADS_Config.saveToXMLFile(), false, "save reports a savegame write failure")
assertEqual(saveAttempts[ADS_Config.getSharedSettingsFilePath()], 1, "attempts shared write after savegame failure")

resetFiles()
reloadConfig()
files["savegame/advancedDamageSystem.xml"] = makeFile({
    [scalarPath("VER")] = { value = 1 }, [scalarPath("MAINTENANCE_INTERVAL")] = { value = 10 }
})
ADS_Config.loadFromXMLFile()
files["savegame/advancedDamageSystem.xml"] = makeFile({
    [scalarPath("VER")] = { value = 1 }, [scalarPath("MAINTENANCE_INTERVAL")] = { value = 20 }
})
ADS_Config.loadFromXMLFile()
assertEqual(ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER, 0.5, "loaded guard prevents a second read")

g_currentMission.getIsServer = function() return false end
assertEqual(ADS_Config.saveToXMLFile(), false, "client cannot save")
g_currentMission.getIsServer = function() return true end

resetFiles()
reloadConfig()
g_currentMission.missionInfo.savegameDirectory = nil
assertTrue(ADS_Config.saveToXMLFile(), "savegame index path succeeds")
assertTrue(files["profile/savegame7/advancedDamageSystem.xml"] ~= nil, "fallback savegame directory")
assertEqual(closedDocuments, 2, "both written documents closed")
ADS_Config._loaded = nil
ADS_Config.loadFromXMLFile()
assertEqual(cacheNotifications, 1, "successful load invalidates workshop contexts once")
ADS_Config.loadFromXMLFile()
assertEqual(cacheNotifications, 1, "repeated load does not invalidate contexts")
g_currentMission.missionInfo.savegameDirectory = "savegame"

resetFiles()
reloadConfig()
files["savegame/advancedDamageSystem.xml"] = makeFile({})
ADS_Config.loadFromXMLFile()
assertEqual(closedDocuments, 1, "versionless document closed")
assertEqual(cacheNotifications, 0, "rejected document does not invalidate contexts")
files["savegame/advancedDamageSystem.xml"] = makeFile({ [scalarPath("VER")] = { value = 0 } })
ADS_Config.loadFromXMLFile()
assertTrue(ADS_Config._loaded, "zero version is valid")
assertEqual(cacheNotifications, 1, "retry after rejected document succeeds")

resetFiles()
reloadConfig()
createFailures[ADS_Config.getSharedSettingsFilePath()] = true
assertEqual(ADS_Config.saveToXMLFile(), false, "shared failure reported")
assertTrue(files["savegame/advancedDamageSystem.xml"] ~= nil, "shared failure preserves savegame write")
assertEqual(closedDocuments, 1, "only valid document closed after failed creation")

resetFiles()
reloadConfig()
local mission = g_currentMission
g_currentMission = nil
assertEqual(ADS_Config.saveToXMLFile(), false, "no mission cannot save")
assertEqual(ADS_Config.saveSharedSettingsToXMLFile(), false, "no mission cannot save shared settings")
ADS_Config.loadFromXMLFile()
assertEqual(ADS_Config._loaded, nil, "no mission leaves load pending")
g_currentMission = mission
local missionInfo = mission.missionInfo
mission.missionInfo = nil
assertEqual(ADS_Config.saveToXMLFile(), false, "no mission info cannot save savegame")
ADS_Config.loadFromXMLFile()
assertEqual(ADS_Config._loaded, nil, "no mission info leaves load pending")
assertTrue(ADS_Config.saveSharedSettingsToXMLFile(), "shared save needs no savegame information")
mission.missionInfo = missionInfo

resetFiles()
reloadConfig()
local exposure = 0.125
ADS_Electrical = {
    getStorageExposure = function() return exposure end,
    setStorageExposure = function(value) exposure = value end
}
assertTrue(ADS_Config.saveToXMLFile(true), "world save with battery storage exposure succeeds")
local exposureKey = scalarPath("batteryStorageExposure")
savegameFile = files["savegame/advancedDamageSystem.xml"]
sharedFile = files[ADS_Config.getSharedSettingsFilePath()]
assertEqual(savegameFile.values[exposureKey].value, 0.125, "battery storage exposure is written to the savegame")
assertEqual(sharedFile.values[exposureKey], nil, "battery storage exposure is omitted from shared settings")
exposure = 0.225
ADS_Config.MAIN.UPDATE_DELAY = 500
assertTrue(ADS_Config.saveToXMLFile(), "apply settings after unsaved time")
savegameFile = files["savegame/advancedDamageSystem.xml"]
assertEqual(savegameFile.values[exposureKey].value, 0.125, "Apply keeps the last world clock")
assertEqual(savegameFile.values[scalarPath("MAIN_UPDATE_DELAY")].value, 500, "Apply still persists settings")
assertEqual(exposure, 0.225, "Apply does not rewind the running simulation")
exposure = 0
savegameFile.values[scalarPath("STORAGE_DISCHARGE_FACTOR")] = {value = 1.65}
reloadConfig()
ADS_Config.loadFromXMLFile()
assertEqual(exposure, 0.125, "battery storage exposure survives reload")
assertEqual(ADS_Config.ELECTRICAL.STORAGE_DISCHARGE_FACTOR, 1.5, "off-step stored factor is normalized")
exposure = 0.325
assertTrue(ADS_Config.saveToXMLFile(), "Apply after reloading the saved clock")
assertEqual(files["savegame/advancedDamageSystem.xml"].values[exposureKey].value, 0.125, "reload restores saved baseline")
assertTrue(ADS_Config.saveToXMLFile(true), "next world save")
savegameFile = files["savegame/advancedDamageSystem.xml"]
assertEqual(savegameFile.values[exposureKey].value, 0.325, "world save advances baseline")
savegameFile.values[exposureKey] = nil
savegameFile.values[scalarPath("STORAGE_DISCHARGE_FACTOR")] = {value = 20}
reloadConfig()
ADS_Config.loadFromXMLFile()
assertEqual(exposure, 0, "old savegame starts with zero battery storage exposure")
assertEqual(ADS_Config.ELECTRICAL.STORAGE_DISCHARGE_FACTOR, 2, "out-of-range stored factor is clamped")
files["savegame/advancedDamageSystem.xml"] = nil
sharedFile.values[exposureKey] = {value = 5}
reloadConfig()
ADS_Config.loadFromXMLFile()
assertEqual(exposure, 0, "shared defaults cannot set battery storage exposure")

print("ADS_ConfigPersistenceTest: PASS")

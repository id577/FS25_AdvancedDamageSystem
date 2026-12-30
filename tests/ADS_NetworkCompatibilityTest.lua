local function assertEqual(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

local function assertTrue(value, message)
    assertEqual(value == true, true, message)
end

local function assertDeepEqual(actual, expected, message, seen)
    if type(actual) ~= type(expected) then
        error(message .. ": type mismatch")
    end
    if type(actual) ~= "table" then
        assertEqual(actual, expected, message)
        return
    end

    seen = seen or {}
    if seen[actual] == expected then
        return
    end
    seen[actual] = expected
    for key, value in pairs(expected) do
        assertDeepEqual(actual[key], value, message .. "." .. tostring(key), seen)
    end
    for key in pairs(actual) do
        if expected[key] == nil then
            error(message .. ": unexpected key " .. tostring(key))
        end
    end
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

dofile("scripts/ADS_Utils.lua")

assertEqual(
    ADS_Utils.serializeEffectSnapshot({
        EFFECT_A = {value = 0.125, metadata = {maxSpeed = 0.9}},
        EFFECT_B = true
    }),
    "EFFECT_A|0.125000;EFFECT_B|",
    "unrelated effect encoding remains byte-for-byte unchanged"
)
assertEqual(
    ADS_Utils.serializeEffectSnapshot({
        TRANSMISSION_RATIO_MODIFIER = {
            value = 0.08,
            metadata = {maxSpeed = 0.08, maxSpeedLimit = 5}
        }
    }),
    "TRANSMISSION_RATIO_MODIFIER|0.080000|0.080000|5.000000",
    "transmission tuning snapshot encodes both speed fields"
)
assertEqual(
    ADS_Utils.serializeEffectSnapshot({
        TRANSMISSION_RATIO_MODIFIER = {value = 0.08, metadata = {maxSpeedLimit = 5}}
    }),
    "TRANSMISSION_RATIO_MODIFIER|0.080000||5.000000",
    "transmission tuning snapshot preserves a missing max-speed slot"
)
assertEqual(
    ADS_Utils.serializeEffectSnapshot({
        TRANSMISSION_RATIO_MODIFIER = {value = 0.08, metadata = {maxSpeed = 0.08}}
    }),
    "TRANSMISSION_RATIO_MODIFIER|0.080000|0.080000|",
    "transmission tuning snapshot preserves a missing limit slot"
)
assertEqual(
    ADS_Utils.serializeEffectSnapshot({
        TRANSMISSION_RATIO_MODIFIER = {
            value = 0,
            metadata = {maxSpeed = 0, maxSpeedLimit = 0}
        }
    }),
    "TRANSMISSION_RATIO_MODIFIER|0.000000|0.000000|0.000000",
    "zero transmission tuning metadata remains explicit"
)

local decodedTuning = ADS_Utils.deserializeEffectSnapshot(
    "TRANSMISSION_RATIO_MODIFIER|0.080000|0.080000|5.000000"
).TRANSMISSION_RATIO_MODIFIER
assertEqual(decodedTuning.value, 0.08, "transmission tuning value decodes")
assertEqual(decodedTuning.metadata.maxSpeed, 0.08, "transmission max-speed ratio decodes")
assertEqual(decodedTuning.metadata.maxSpeedLimit, 5, "transmission max-speed limit decodes")
local decodedMissingMaxSpeed = ADS_Utils.deserializeEffectSnapshot(
    "TRANSMISSION_RATIO_MODIFIER|0.080000||5.000000"
).TRANSMISSION_RATIO_MODIFIER
assertEqual(decodedMissingMaxSpeed.metadata.maxSpeed, nil, "missing max-speed ratio stays nil")
assertEqual(decodedMissingMaxSpeed.metadata.maxSpeedLimit, 5, "limit survives a missing ratio")
local decodedMissingLimit = ADS_Utils.deserializeEffectSnapshot(
    "TRANSMISSION_RATIO_MODIFIER|0.080000|0.080000|"
).TRANSMISSION_RATIO_MODIFIER
assertEqual(decodedMissingLimit.metadata.maxSpeed, 0.08, "ratio survives a missing limit")
assertEqual(decodedMissingLimit.metadata.maxSpeedLimit, nil, "missing limit stays nil")
local decodedLegacyTuning = ADS_Utils.deserializeEffectSnapshot(
    "TRANSMISSION_RATIO_MODIFIER|-0.080000"
).TRANSMISSION_RATIO_MODIFIER
assertEqual(decodedLegacyTuning.value, -0.08, "legacy two-field tuning value decodes")
assertEqual(decodedLegacyTuning.metadata, nil, "a negative legacy value does not infer speed metadata")
assertEqual(
    ADS_Utils.deserializeEffectSnapshot("EFFECT_A,EFFECT_B").EFFECT_B,
    true,
    "legacy CSV effect snapshots remain supported"
)

local defaultPayload = ADS_Utils.serializeMaintenanceLogEntry({})
local defaultParts = {}
for part in string.gmatch(defaultPayload .. "|", "(.-)|") do
    defaultParts[#defaultParts + 1] = part
end
assertEqual(#defaultParts, 38, "maintenance log field count")
assertEqual(defaultParts[34], "false", "manual service wire default")
assertEqual(defaultParts[35], "0", "manual fluid volume wire default")
assertEqual(defaultParts[36], "-1", "unset manual timestamp wire default")
assertEqual(defaultParts[8], "false", "legacy optionThree wire default")
assertEqual(defaultParts[9], "true", "visible wire default")
assertEqual(defaultParts[15], "-1", "nil condition sentinel")
assertEqual(defaultParts[16], "-1", "nil service sentinel")
assertEqual(defaultParts[25], "1", "battery-health wire position")

local decodedDefaults = ADS_Utils.deserializeMaintenanceLogEntry(defaultPayload)
assertEqual(decodedDefaults.type, nil, "empty type remains nil")
assertEqual(decodedDefaults.location, "UNKNOWN", "location default")
assertEqual(decodedDefaults.optionOne, "NONE", "option default")
assertEqual(decodedDefaults.isVisible, true, "visibility default")
assertEqual(decodedDefaults.conditionData.condition, nil, "condition nil round trip")
assertEqual(decodedDefaults.conditionData.service, nil, "service nil round trip")
assertDeepEqual(decodedDefaults.conditionData.components, {}, "component defaults")
assertDeepEqual(decodedDefaults.conditionData.activeIndicators, {}, "indicator defaults")
assertEqual(decodedDefaults.priceLines, nil, "no price lines by default")
assertEqual(decodedDefaults.isManualService, false, "default entries are not grouped as manual")
assertEqual(decodedDefaults.liters, 0, "default manual fluid volume")

local populatedEntry = {
    id = 42,
    type = "inspection",
    price = 123.5,
    date = { day = 7, month = 8, year = 2026 },
    location = "DEALER",
    optionOne = "FULL",
    optionTwo = "REPORT",
    optionThree = false,
    isVisible = "false",
    isCompleted = 1,
    isLegacyEntry = true,
    procedureType = "inspect|full",
    targetId = "engine,main",
    breakdownId = "seal;failure",
    workOrderId = 91,
    inspectionLevel = 3,
    inspectionSnapshot = "line one|line two%",
    priceLines = {
        {id = "warranty~plan", labelKey = "ads_ws_warranty_discount",
            kind = "discount", amount = -25.5, requestedAmount = -40}
    },
    conditionData = {
        year = 4,
        operatingHours = 88.25,
        age = 12,
        condition = 0,
        service = 0.75,
        reliability = 0.82,
        maintainability = 0.66,
        batterySoc = 0.44,
        batteryHealth = 0.55,
        components = {
            ["engine|main"] = {
                resource = 0.7,
                breakdownProgress = 0.2,
                stress = 0.3,
                efficiency = 0.8,
                partType = "oil,filter",
                resourceState = "worn;soon"
            }
        },
        activeEffects = {
            EFFECT_B = true,
            EFFECT_A = { value = 0.125 },
            TRANSMISSION_RATIO_MODIFIER = {
                value = 0.08,
                metadata = {maxSpeed = 0.08, maxSpeedLimit = 5}
            }
        },
        activeBreakdowns = {
            failureA = {
                isVisible = true,
                isSelectedForRepair = false,
                componentId = "engine|main",
                breakdownProgress = 0.375
            }
        },
        selectedBreakdowns = { "failureA", "failureB" },
        activeIndicators = { warningB = true, warningA = true, hidden = false },
        consumables = { oil = { level = 0.45, quality = 0.8 } }
    }
}

local populatedPayload = ADS_Utils.serializeMaintenanceLogEntry(populatedEntry)
local decodedPopulated = ADS_Utils.deserializeMaintenanceLogEntry(populatedPayload)
assertEqual(decodedPopulated.optionThree, false, "legacy string boolean normalization")
assertEqual(decodedPopulated.isVisible, false, "serialized string boolean normalization")
assertEqual(decodedPopulated.procedureType, populatedEntry.procedureType, "escaped procedure type")
assertEqual(decodedPopulated.targetId, populatedEntry.targetId, "escaped target")
assertEqual(decodedPopulated.inspectionSnapshot, populatedEntry.inspectionSnapshot, "escaped inspection snapshot")
assertEqual(decodedPopulated.priceLines[1].labelKey, "ads_ws_warranty_discount", "price line label survives")
assertEqual(decodedPopulated.priceLines[1].amount, -25.5, "price line amount survives")
assertEqual(decodedPopulated.priceLines[1].id, "warranty~plan", "the line separator is escaped in fields")
assertEqual(decodedPopulated.priceLines[1].requestedAmount, -40, "the requested amount survives")
assertEqual(decodedPopulated.conditionData.condition, 0, "zero optional float")
assertEqual(decodedPopulated.conditionData.components["engine|main"].partType, "oil,filter", "component snapshot")
assertEqual(decodedPopulated.conditionData.activeEffects.EFFECT_A.value, 0.125, "effect snapshot")
assertEqual(decodedPopulated.conditionData.activeEffects.EFFECT_B, true, "flag effect snapshot")
assertEqual(decodedPopulated.conditionData.activeEffects.TRANSMISSION_RATIO_MODIFIER.metadata.maxSpeed,
    0.08, "full log round trip keeps transmission max-speed ratio")
assertEqual(decodedPopulated.conditionData.activeEffects.TRANSMISSION_RATIO_MODIFIER.metadata.maxSpeedLimit,
    5, "full log round trip keeps transmission max-speed limit")
assertEqual(decodedPopulated.conditionData.activeBreakdowns.failureA.componentId, "engine|main", "breakdown snapshot")
assertEqual(decodedPopulated.conditionData.activeIndicators.warningA, true, "indicator snapshot")
assertEqual(decodedPopulated.conditionData.activeIndicators.hidden, nil, "inactive indicator omitted")
assertEqual(decodedPopulated.conditionData.consumables.oil.quality, 0.8, "consumables snapshot")
assertEqual(ADS_Utils.serializeMaintenanceLogEntry(decodedPopulated), populatedPayload, "populated codec symmetry")

local legacyBooleanPayload = ADS_Utils.serializeMaintenanceLogEntry({ optionThree = "0" })
local legacyBooleanParts = {}
for part in string.gmatch(legacyBooleanPayload .. "|", "(.-)|") do
    legacyBooleanParts[#legacyBooleanParts + 1] = part
end
assertEqual(legacyBooleanParts[8], "0", "legacy optionThree representation is preserved on write")
assertEqual(
    ADS_Utils.deserializeMaintenanceLogEntry(legacyBooleanPayload).optionThree,
    false,
    "legacy optionThree representation is normalized on read"
)

local legacyPayload = table.concat({
    "5", "repair", "99", "1,2,2024", "OWN", "A", "B", "true", "false", "true", "true"
}, "|")
local decodedLegacy = ADS_Utils.deserializeMaintenanceLogEntry(legacyPayload)
assertEqual(decodedLegacy.id, 5, "short record id")
assertEqual(decodedLegacy.isLegacyEntry, true, "short record legacy flag")
assertEqual(decodedLegacy.conditionData.year, 0, "short record year default")
assertEqual(decodedLegacy.conditionData.condition, nil, "short record optional default")
assertEqual(decodedLegacy.conditionData.batterySoc, 1, "short record battery default")
assertEqual(decodedLegacy.isManualService, false, "old records keep their grouping")
assertDeepEqual(decodedLegacy.conditionData.consumables, {}, "short record snapshot default")
assertEqual(ADS_Utils.deserializeMaintenanceLogEntry("too|short"), nil, "invalid short record")

Event = {}
function Event.new(metaTable)
    return setmetatable({}, metaTable)
end
function Class(classTable)
    return { __index = classTable }
end
function InitEventClass() end
MessageType = {}
local nextMessageId = 0
function nextMessageTypeId()
    nextMessageId = nextMessageId + 1
    return nextMessageId
end

local stream = {}
local streamIndex = 1
local function resetStream(tokens)
    stream = tokens or {}
    streamIndex = 1
end
local function writeToken(kind, value)
    stream[#stream + 1] = { kind, value }
end
local function readToken(kind)
    local token = stream[streamIndex]
    streamIndex = streamIndex + 1
    assertEqual(token[1], kind, "stream token type " .. tostring(streamIndex - 1))
    return token[2]
end
function streamWriteString(_, value) writeToken("string", value) end
function streamReadString() return readToken("string") end
function streamWriteBool(_, value) writeToken("bool", value) end
function streamReadBool() return readToken("bool") end
function streamWriteFloat32(_, value) writeToken("float32", value) end
function streamReadFloat32() return readToken("float32") end
function streamWriteInt32(_, value) writeToken("int32", value) end
function streamReadInt32() return readToken("int32") end
NetworkUtil = {
    writeNodeObject = function(_, value) writeToken("node", value) end,
    readNodeObject = function() return readToken("node") end
}

local serverConnection = { getIsServer = function() return true end }
local unauthorizedConnection = { getIsServer = function() return false end }
local ownerConnection = { getIsServer = function() return false end }
local unauthorizedUser = { getIsMasterUser = function() return false end }
local ownerUser = { getIsMasterUser = function() return true end }
g_currentMission = {
    getIsServer = function() return true end,
    userManager = {
        getUserIdByConnection = function(_, connection)
            return connection == ownerConnection and 1 or 2
        end,
        getUserByUserId = function(_, userId)
            return userId == 1 and ownerUser or unauthorizedUser
        end
    },
    getFarmId = function() return 10 end,
    hud = { addSideNotification = function() end },
    showBlinkingWarning = function() end
}
g_farmManager = {
    getFarmByUserId = function(_, userId)
        if userId == 1 then
            return { farmId = 10, userIdToPlayer = { [1] = { isFarmManager = true } } }
        end
        return { farmId = 20, userIdToPlayer = { [2] = { isFarmManager = false } } }
    end
}
local broadcastCalls = {}
g_server = {
    broadcastEvent = function(_, event, sendLocal, ignoreConnection, relevantObject)
        broadcastCalls[#broadcastCalls + 1] = {
            event = event,
            sendLocal = sendLocal,
            ignoreConnection = ignoreConnection,
            relevantObject = relevantObject
        }
    end
}
g_messageCenter = { publish = function() end }
g_i18n = {
    getText = function(_, key) return key end,
    formatNumber = function(_, value, decimals) return string.format("%." .. decimals .. "f", value) end
}
ADS_Audio = { play = function() end, playRandom = function() end, play2D = function() end }
local settingsSideEffectCalls = 0
dofile("gui/pages/ADS_SettingsPage.lua")
local applyPendingConfigSideEffects = ADS_SettingsPage.applyPendingConfigSideEffects
ADS_SettingsPage.applyPendingConfigSideEffects = function(...)
    settingsSideEffectCalls = settingsSideEffectCalls + 1
    applyPendingConfigSideEffects(...)
end
local batteryRescaleCalls = 0
local batteryDirtyCalls = 0
ADS_Electrical = {
    rescaleBatteryChargeFromSoc = function() batteryRescaleCalls = batteryRescaleCalls + 1 end,
    markDirty = function() batteryDirtyCalls = batteryDirtyCalls + 1 end
}
local workshopUpdateCalls = 0
ADS_Main = {
    isWorkshopOpen = false,
    vehicles = {},
    forceWorkshopUpdate = function() workshopUpdateCalls = workshopUpdateCalls + 1 end,
    applyWorkshopState = function(self, isOpen, forceNotify)
        if forceNotify or self.isWorkshopOpen ~= isOpen then
            self.isWorkshopOpen = isOpen
            g_messageCenter:publish(MessageType.ADS_WORKSHOP_CHANGE_STATUS, self.isWorkshopOpen)
        end
    end
}
dofile("scripts/ADS_Config.lua")
local realConfig = ADS_Config
ADS_Config = {
    VEHICLE_PERFORMANCE = { EXHAUST_SMOKE = realConfig.VEHICLE_PERFORMANCE.EXHAUST_SMOKE },
    USED_FLUIDS = realConfig.USED_FLUIDS,
    TRIWALL_PALLET = realConfig.TRIWALL_PALLET,
    MAIN = realConfig.MAIN,
    ROOM_PROBE = realConfig.ROOM_PROBE,
    ELECTRICITY = realConfig.ELECTRICITY,
    HUD_DASHBOARDS = realConfig.HUD_DASHBOARDS,
    DASHBOARD_INDEX = realConfig.DASHBOARD_INDEX,
    MODEL_DASHBOARDS = realConfig.MODEL_DASHBOARDS,
    MODEL_SPEED_METERS = realConfig.MODEL_SPEED_METERS,
    MODEL_LIGHT_SYMBOLS = realConfig.MODEL_LIGHT_SYMBOLS,
    getHudOpacityBoost = realConfig.getHudOpacityBoost,
    getHudStyleLabel = realConfig.getHudStyleLabel,
    HUD_UNIT_SYSTEMS = realConfig.HUD_UNIT_SYSTEMS,
    SERVICE_POINTS = realConfig.SERVICE_POINTS,
    normalizeExhaustSmokeSetting = realConfig.normalizeExhaustSmokeSetting,
    normalizeSimulationUpdateDelay = realConfig.normalizeSimulationUpdateDelay,
    normalizeParkedSpeed = realConfig.normalizeParkedSpeed,
    normalizeRoomHeatLoss = realConfig.normalizeRoomHeatLoss,
    normalizeStorageDischargeFactor = realConfig.normalizeStorageDischargeFactor,
    normalizeElectricityPrice = realConfig.normalizeElectricityPrice,
    getDefaultSettingValue = realConfig.getDefaultSettingValue,
    MAINTENANCE = {
        CONSUMABLES_WEAR_MULTIPLIER = 7,
        INSTANT_INSPECTION = true,
        PARK_VEHICLE = true,
        GLOBAL_SERVICE_PRICE_MULTIPLIER = 1.2,
        GLOBAL_SERVICE_TIME_MULTIPLIER = 1.3,
        PLAYER_WORKSHOP = { SECONDS_PER_NORM_HOUR = 75 },
        EVACUATION = realConfig.MAINTENANCE.EVACUATION,
        OWN_WORKSHOP = { MANAGEMENT_ENABLED = true, CONTRACTOR_STAFF_ENABLED = true,
            SALARY_MULTIPLIER = 1, EQUIPMENT_PRICE_MULTIPLIER = 1, UPGRADE_TIME_MULTIPLIER = 1 },
        WORKSHOP = {
            DEALER_ALWAYS_AVAILABLE = true,
            MOBILE_ALWAYS_AVAILABLE = false,
            OWN_ALWAYS_AVAILABLE = true,
            OPEN_HOUR = 6,
            CLOSE_HOUR = 22
        }
    },
    COMPONENTS = {
        VEHICLE_LIFESPAN = 120,
        PASSIVE_WEAR_ENABLED = true,
        HEADER_SKIPS_ENABLED = true, MOWER_SKIPS_ENABLED = true,
        SYSTEM_STRESS_GLOBAL_MULTIPLIER = 0.9
    },
    SPECIALIZATION = { ENABLE_WARNING_MESSAGES = true },
    AI_WORKER = {
        ENABLED = true,
        CONTRACT_VEHICLE_PROTECTION = true,
        SELF_SERVICE = realConfig.AI_WORKER.SELF_SERVICE,
        REFUSAL = realConfig.AI_WORKER.REFUSAL,
        PID = { TARGET_STRESS = 0.25, MIN_SPEED = 4 }
    },
    THERMAL = {
        ENGINE = { MAX_HEAT = 1.1 },
        TRANSMISSION = {
            CVT_MAX_HEAT = 1.2,
            MANUAL_MAX_HEAT = 0.75,
            POWERSHIFT_MAX_HEAT = 0.85
        },
        TEMPERATURE_CHANGE_SPEED = 1.5,
        MAX_DIRT_INFLUENCE = 0.3,
        WARMING_BOOST_POWER = 1.1,
        PARKED_SPEED = 0.8
    },
    ELECTRICAL = {
        BATTERY_USABLE_CAPACITY_FACTOR = 0.2,
        ALT_MAX_OUTPUT = 110,
        IDLE_CURRENT_A = 0.3,
        STORAGE_DISCHARGE_FACTOR = 1.5,
        MOBILE_CHARGER_BATTERY_AH = 100,
        EQUIPMENT_NEEDS_POWER = true
    },
    CONSUMABLES = {
        CLOGGING_SPEED = 1.4,
        PRESHIFT_INSPECTION_POINT_MS = 1500,
        PRESHIFT_INSPECTION_POINT_OPTIONS_MS = realConfig.CONSUMABLES.PRESHIFT_INSPECTION_POINT_OPTIONS_MS,
        PRESHIFT_INSPECTION_CACHE_ENABLED = true
    },
    TUTORIAL = { MODE = true },
    DEBUG = true,
    saveToXMLFile = function() end
}

local commandCalls = 0
local dirtyFlagCalls = 0
AdvancedDamageSystem = {
    ConsoleCommands = {
        setCondition = function() commandCalls = commandCalls + 1 end
    },
    raiseAllADSDirtyFlags = function() dirtyFlagCalls = dirtyFlagCalls + 1 end
}
Logging = { error = function() end }
local runtimes = {}
local starterAttempts = 0
ADS_VehiclePerformance = {
    syncStarterPitch = function(target, id, runtime, starting)
        assert(starting and runtime.status == "CRANKING")
        ADS_EffectSyncEvent.send(target, id, "CRANKING", 0, 0, -0.15)
    end,
    getEffectRuntime = function(_, effectId)
        runtimes[effectId] = runtimes[effectId] or {}
        return runtimes[effectId]
    end,
    beginStarterAttempt = function()
        starterAttempts = starterAttempts + 1
        return true
    end
}
ADS_Factors = { recordEvent = function() end }

ADS_Workshop = {getServiceFarmId = function(vehicle) return vehicle:getOwnerFarmId() end}
ADS_Maintenance = {getVehicleSpec = function(vehicle) return vehicle.spec_AdvancedDamageSystem end}
dofile("scripts/events/ADS_LogEntrySyncEvent.lua")
dofile("scripts/events/ADS_PreShiftInspectionEvent.lua")
dofile("scripts/events/ADS_SettingsSyncEvent.lua")
dofile("scripts/events/ADS_ConsoleCommandEvent.lua")
dofile("scripts/events/ADS_EffectSyncEvent.lua")
dofile("scripts/events/ADS_VehicleChangeStatusEvent.lua")
dofile("scripts/events/ADS_WorkshopChangeStatusEvent.lua")

local vehicle = {
    isServer = true,
    ownerFarmId = 10,
    spec_AdvancedDamageSystem = { maintenanceLog = {}, startButtonHeld = true },
    getIsSynchronized = function() return true end,
    getIsADSExcluded = function() return false end,
    getOwnerFarmId = function() return 10 end,
    getIsActiveForInput = function() return false end,
    getMotor = function(self)
        self.motor = self.motor or {}
        return self.motor
    end,
    reconcileEffectLifecycle = function(self)
        self.reconcileCalls = (self.reconcileCalls or 0) + 1
    end,
    startMotor = function(self)
        self.startMotorCalls = (self.startMotorCalls or 0) + 1
    end
}

local workshopRefreshCalls = 0
ADS_WorkshopDialog = {
    INSTANCE = {
        vehicle = vehicle,
        isDialogOpen = true,
        updateScreen = function() workshopRefreshCalls = workshopRefreshCalls + 1 end,
        buildServiceData = function() workshopRefreshCalls = workshopRefreshCalls + 1 end,
        setupServiceLists = function() workshopRefreshCalls = workshopRefreshCalls + 1 end,
        updateInspectionState = function() workshopRefreshCalls = workshopRefreshCalls + 1 end
    }
}

local function assertEventRoundTrip(event, eventClass, connection, message)
    resetStream()
    event:writeStream(1, connection)
    local firstTokens = stream
    resetStream(firstTokens)
    local decoded = eventClass.emptyNew()
    decoded:readStream(1, connection)
    resetStream()
    decoded:writeStream(1, connection)
    assertDeepEqual(stream, firstTokens, message)
end

assertEventRoundTrip(
    ADS_LogEntrySyncEvent.new(vehicle, populatedPayload, false),
    ADS_LogEntrySyncEvent,
    serverConnection,
    "log event stream symmetry"
)
assertEventRoundTrip(ADS_PreShiftInspectionEvent.new(vehicle, "motorOil"), ADS_PreShiftInspectionEvent,
    serverConnection, "pre-shift point request symmetry")
assertEventRoundTrip(ADS_SettingsSyncEvent.new(), ADS_SettingsSyncEvent, serverConnection, "settings stream symmetry")
assertEventRoundTrip(
    ADS_ConsoleCommandEvent.new("setCondition", "0.5", nil, vehicle),
    ADS_ConsoleCommandEvent,
    serverConnection,
    "console stream symmetry"
)
assertEventRoundTrip(
    ADS_EffectSyncEvent.new(vehicle, "GEAR_SHIFT_FAILURE_CHANCE", "FAILED", 250, 4, 125),
    ADS_EffectSyncEvent,
    serverConnection,
    "effect stream symmetry"
)
assertEventRoundTrip(
    ADS_VehicleChangeStatusEvent.new(vehicle, "complete"),
    ADS_VehicleChangeStatusEvent,
    serverConnection,
    "vehicle-status stream symmetry"
)
assertEventRoundTrip(
    ADS_WorkshopChangeStatusEvent.new(true),
    ADS_WorkshopChangeStatusEvent,
    serverConnection,
    "workshop-status stream symmetry"
)

local settingsDefaults = ADS_SettingsSyncEvent.emptyNew()
resetStream()
settingsDefaults:writeStream(1, serverConnection)
assertEqual(#stream, 60, "settings field count")
assertDeepEqual(stream[27], {"float32", 0.8}, "parked speed reuses the cooling divisor slot")
assertEqual(stream[1][2], ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER, "settings float fallback reads config")
assertEqual(stream[3][2], ADS_Config.COMPONENTS.PASSIVE_WEAR_ENABLED, "settings bool fallback reads config")
assertDeepEqual(stream[30], {"float32", 1.5}, "storage discharge reuses the old standby-current slot")
assertDeepEqual(stream[45], {"bool", true}, "Contractor setting reads config")
assertDeepEqual(stream[49], {"float32", ADS_Config.MAIN.UPDATE_DELAY}, "active update delay is appended")
assertDeepEqual(stream[50], {"float32", ADS_Config.MAIN.INACTIVE_UPDATE_DELAY}, "inactive update delay is appended")
assertDeepEqual(stream[51], {"bool", true}, "tri-wall auto loading keeps its position")
assertDeepEqual(stream[52], {"bool", true}, "header misses appended")
assertDeepEqual(stream[53], {"float32", 100}, "mobile charger battery appended")
assertDeepEqual(stream[54], {"bool", true}, "equipment power appended")
assertDeepEqual(stream[55], {"float32", 100}, "room heat loss appended")
assertDeepEqual(stream[56], {"bool", true}, "electricity costs appended")
assertDeepEqual(stream[57], {"bool", true}, "day and night rates appended")
assertDeepEqual(stream[58], {"float32", 0.20}, "day tariff appended")
assertDeepEqual(stream[59], {"float32", 0.10}, "night tariff appended")
assertDeepEqual(stream[60], {"bool", true}, "mower misses appended")
settingsDefaults.mowerSkipsEnabled = false
settingsDefaults.headerSkipsEnabled = false
resetStream()
settingsDefaults:writeStream(1, serverConnection)
assertDeepEqual(stream[60], {"bool", false}, "mower misses disabled")
assertDeepEqual(stream[52], {"bool", false}, "explicitly disabled misses survive serialization")

ADS_SettingsPage:generateAllSteps()
ADS_SettingsPage:onParkedThermalSpeedChanged(1)
assertEqual(ADS_SettingsPage.pendingConfig.parkedThermalSpeed, 0.5, "half rate")
ADS_SettingsPage:onParkedThermalSpeedChanged(6)
assertEqual(ADS_SettingsPage.pendingConfig.parkedThermalSpeed, 1, "standard rate")
ADS_SettingsPage:onParkedThermalSpeedChanged(16)
assertEqual(ADS_SettingsPage.pendingConfig.parkedThermalSpeed, 2, "double rate")
assertEqual(ADS_Config.THERMAL.PARKED_SPEED, 0.8, "preview never touches live parked speed")
assertEqual(#ADS_SettingsPage.steps.roomHeatLoss.values, 16, "room loss options")
for i = 1, 16 do
    local percent = 50 + (i - 1) * 10
    ADS_SettingsPage:onRoomHeatLossChanged(i)
    assertEqual(ADS_SettingsPage.pendingConfig.roomHeatLoss, percent, "room loss preview")
    assertEqual(ADS_SettingsPage.steps.roomHeatLoss.texts[i], percent .. "%", "room loss label")
end
assertEqual(ADS_Config.ROOM_PROBE.HEAT.LOSS_PERCENT, 100, "preview keeps live room balance")
assertDeepEqual(ADS_SettingsPage.steps.storageDischarge.values, {0, 0.5, 1, 1.5, 2}, "storage discharge options")
assertDeepEqual(ADS_SettingsPage.steps.storageDischarge.texts, {"0%", "50%", "100%", "150%", "200%"},
    "storage discharge labels")
ADS_SettingsPage:onStorageDischargeChanged(1)
assertEqual(ADS_SettingsPage.pendingConfig.storageDischargeFactor, 0, "disabling storage discharge is pending")
ADS_SettingsPage:onThermalSensitivityChanged(4)
local pendingThermalConfig = ADS_SettingsPage.pendingConfig
assertEqual(pendingThermalConfig.engineMaxHeat, 1.1, "thermal sensitivity sets engine heat ceiling")
assertEqual(pendingThermalConfig.transMaxHeat, 1.1, "thermal sensitivity sets cvt heat ceiling")
assertEqual(pendingThermalConfig.transManualMaxHeat, 0.75 * (1.1 / 1.2), "thermal sensitivity scales manual heat ceiling")
assertEqual(pendingThermalConfig.transPsMaxHeat, 0.85 * (1.1 / 1.2), "thermal sensitivity scales powershift heat ceiling")
ADS_SettingsPage.reset()

vehicle.spec_AdvancedDamageSystem.maintenanceLog = {}
ADS_LogEntrySyncEvent.new(vehicle, populatedPayload, false):run(unauthorizedConnection)
assertEqual(#vehicle.spec_AdvancedDamageSystem.maintenanceLog, 0, "unauthorized log event rejected")

local oldWearMultiplier = ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER
local unauthorizedSettings = ADS_SettingsSyncEvent.new()
unauthorizedSettings.consumablesWearMultiplier = 999
unauthorizedSettings.storageDischargeFactor = 0
unauthorizedSettings:run(unauthorizedConnection)
unauthorizedSettings:run(ownerConnection)
ADS_SettingsChangeEvent.new({consumablesWearMultiplier = 999, storageDischargeFactor = 0}):run(unauthorizedConnection)
assertEqual(ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER, oldWearMultiplier, "unauthorized settings rejected")
assertEqual(ADS_Config.ELECTRICAL.STORAGE_DISCHARGE_FACTOR, 1.5, "unauthorized storage discharge setting rejected")

ADS_ConsoleCommandEvent.new("setCondition", "0.1", nil, vehicle):run(unauthorizedConnection)
assertEqual(commandCalls, 0, "unauthorized console command rejected")

runtimes.ENGINE_FAILURE = { status = "SAFE" }
ADS_EffectSyncEvent.new(vehicle, "ENGINE_FAILURE", "FAILED", 0, 0, 0):run(unauthorizedConnection)
assertEqual(runtimes.ENGINE_FAILURE.status, "SAFE", "unauthorized effect rejected")

broadcastCalls = {}
ADS_VehicleChangeStatusEvent.new(vehicle, "forged"):run(unauthorizedConnection)
assertEqual(#broadcastCalls, 0, "unauthorized vehicle status rejected")

ADS_Main.isWorkshopOpen = false
ADS_WorkshopChangeStatusEvent.new(true):run(unauthorizedConnection)
assertEqual(ADS_Main.isWorkshopOpen, false, "unauthorized workshop status rejected")

vehicle.spec_AdvancedDamageSystem.maintenanceLog = {}
workshopRefreshCalls = 0
ADS_LogEntrySyncEvent.new(vehicle, populatedPayload, false):run(serverConnection)
assertEqual(#vehicle.spec_AdvancedDamageSystem.maintenanceLog, 1, "authorized log append")
assertEqual(vehicle.spec_AdvancedDamageSystem.lastLogEntry.id, 42, "authorized last log entry")
assertEqual(workshopRefreshCalls, 4, "open workshop refreshed after log append")
ADS_LogEntrySyncEvent.new(vehicle, defaultPayload, true):run(serverConnection)
assertEqual(#vehicle.spec_AdvancedDamageSystem.maintenanceLog, 1, "authorized log replacement")
assertEqual(vehicle.spec_AdvancedDamageSystem.lastLogEntry.id, 0, "replacement updates last log entry")

local batteryVehicle = {
    spec_AdvancedDamageSystem = {},
    getIsADSExcluded = function() return false end
}
ADS_Main.vehicles = { batteryVehicle }
local saveCalls = 0
ADS_Config.saveToXMLFile = function() saveCalls = saveCalls + 1 end
local settingsRequest = ADS_SettingsChangeEvent.new({
    parkedThermalSpeed = 1.7,
    roomHeatLoss = 138,
    consumablesWearMultiplier = 9,
    batteryUsableCapacityFactor = 0.25,
    storageDischargeFactor = 0,
    dealerAlwaysAvailable = not ADS_Config.MAINTENANCE.WORKSHOP.DEALER_ALWAYS_AVAILABLE
})
local settledFactors = {}
ADS_Electrical.flushStorageDischarge = function()
    table.insert(settledFactors, ADS_Config.ELECTRICAL.STORAGE_DISCHARGE_FACTOR)
end
broadcastCalls = {}
settingsRequest:run(ownerConnection)
assertEqual(ADS_Config.THERMAL.PARKED_SPEED, 1.7, "admin can change parked speed")
assertEqual(ADS_Config.ROOM_PROBE.HEAT.LOSS_PERCENT, 140, "admin heat loss rounds to a valid step")
assertEqual(broadcastCalls[1].event.roomHeatLoss, 140, "server broadcasts normalized heat loss")
assertEqual(ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER, 9, "authorized settings applied")
assertEqual(ADS_Config.ELECTRICAL.BATTERY_USABLE_CAPACITY_FACTOR, 0.25, "battery setting applied")
assertEqual(ADS_Config.ELECTRICAL.STORAGE_DISCHARGE_FACTOR, 0, "authorized admin can disable storage discharge")
assertDeepEqual(settledFactors, {1.5}, "the server settles storage at the prior factor")
assertEqual(ADS_Config.ELECTRICAL.IDLE_CURRENT_A, 0.3, "settings leave ignition-on draw unchanged")
assertEqual(settingsSideEffectCalls > 0, true, "settings side effects applied")
assertEqual(batteryRescaleCalls, 1, "battery state rescaled")
assertEqual(batteryDirtyCalls, 1, "battery state marked dirty")
assertEqual(saveCalls, 1, "authorized settings saved")
assertEqual(#broadcastCalls, 1, "authorized settings rebroadcast")
assertEqual(broadcastCalls[1].ignoreConnection, nil, "settings rebroadcast includes the sender")
assertEqual(workshopUpdateCalls > 0, true, "workshop availability refreshed")

local corrections = 0
function ownerConnection:sendEvent(event)
    assertEqual(event.storageDischargeFactor, 0, "sender receives the accepted storage setting")
    corrections = corrections + 1
end
for _, unsupportedFactor in ipairs({0.3, -1, 2.5, math.huge, 0 / 0}) do
    local unsupportedRequest = ADS_SettingsChangeEvent.new({storageDischargeFactor = unsupportedFactor})
    unsupportedRequest:run(ownerConnection)
    assertEqual(ADS_Config.ELECTRICAL.STORAGE_DISCHARGE_FACTOR, 0, "unsupported storage discharge settings are ignored")
end
assertEqual(#settledFactors, 1, "ignored settings do not settle storage again")
assertEqual(corrections, 5, "unchanged settings are confirmed to the requesting admin")
assertEqual(saveCalls, 1, "ignored edits do not rewrite settings")
assertEqual(#broadcastCalls, 1, "ignored edits do not rebroadcast to other players")

AdvancedDamageSystem.ConsoleCommands.setCondition = function(self)
    assertEqual(self._overrideVehicle, vehicle, "console override vehicle during command")
    commandCalls = commandCalls + 1
end
ADS_ConsoleCommandEvent.new("setCondition", "0.1", nil, vehicle):run(ownerConnection)
assertEqual(commandCalls, 1, "authorized console command executed")
assertEqual(dirtyFlagCalls, 1, "console command raises ADS dirty flags")
assertEqual(AdvancedDamageSystem.ConsoleCommands._overrideVehicle, nil, "console override cleared after success")
AdvancedDamageSystem.ConsoleCommands.setCondition = function() error("expected test failure") end
ADS_ConsoleCommandEvent.new("setCondition", "0.1", nil, vehicle):run(ownerConnection)
assertEqual(dirtyFlagCalls, 1, "failed console command does not raise dirty flags")
assertEqual(AdvancedDamageSystem.ConsoleCommands._overrideVehicle, nil, "console override cleared after failure")

runtimes.GEAR_SHIFT_FAILURE_CHANCE = {}
ADS_EffectSyncEvent.new(vehicle, "GEAR_SHIFT_FAILURE_CHANCE", "FAILED", 250, 4, 125):run(serverConnection)
assertEqual(runtimes.GEAR_SHIFT_FAILURE_CHANCE.status, "FAILED", "gear failure status")
assertEqual(runtimes.GEAR_SHIFT_FAILURE_CHANCE.timer, 250, "gear failure timer")
assertEqual(vehicle:getMotor().gearChangeTimer, 125, "gear failure motor timer")
assertEqual(vehicle:getMotor().autoGearChangeTimer, 125, "gear failure auto timer")

runtimes.FINAL_DRIVE_TORQUE_INTERRUPTION_EFFECT = {}
ADS_EffectSyncEvent.new(
    vehicle,
    "FINAL_DRIVE_TORQUE_INTERRUPTION_EFFECT",
    "INTERRUPTING",
    450,
    0,
    1.4
):run(serverConnection)
assertEqual(runtimes.FINAL_DRIVE_TORQUE_INTERRUPTION_EFFECT.timer, 450, "final-drive timer")
assertEqual(runtimes.FINAL_DRIVE_TORQUE_INTERRUPTION_EFFECT.amplitude, 1, "final-drive amplitude clamp")
assertEqual(runtimes.FINAL_DRIVE_TORQUE_INTERRUPTION_EFFECT.active, true, "final-drive active state")

broadcastCalls = {}
vehicle.spec_enterable = {controllerUserId = 1}
vehicle.getIsControlled = function() return true end
runtimes.ENGINE_HARD_START_MODIFIER = {status = "IDLE"}
ADS_EffectSyncEvent.new(vehicle, "ENGINE_HARD_START_MODIFIER", "CRANKING", 300, 2, 0.4):run(ownerConnection)
assertEqual(starterAttempts, 1, "hard-start bookkeeping runs once")
assertEqual(#broadcastCalls, 1, "hard-start relayed once")
assertEqual(broadcastCalls[1].sendLocal, nil, "hard-start relay sendLocal")
assertEqual(broadcastCalls[1].ignoreConnection, nil, "driver also receives authoritative starter pitch")
assertEqual(broadcastCalls[1].relevantObject, vehicle, "hard-start relay relevant object")

-- Step 5: ADS_EffectSyncEvent & ADS_ConsumableActionRequestEvent implement support
do
    dofile("scripts/core/ADS_ImplementState.lua")
    dofile("scripts/events/ADS_ConsumableActionEvent.lua")

    local savedConsumables = ADS_Consumables
    local savedPerfRuntime = ADS_VehiclePerformance.getEffectRuntime
    local savedMaintenanceSpec = ADS_Maintenance.getVehicleSpec

    local implRuntime = { AUDIO = {} }
    ADS_VehiclePerformance.getEffectRuntime = function(target, effectId)
        if target.spec_AdvancedDamageSystemImplement ~= nil then
            return implRuntime[effectId]
        end
        return savedPerfRuntime(target, effectId)
    end
    ADS_Maintenance.getVehicleSpec = function(target)
        if target ~= nil and target.spec_AdvancedDamageSystem ~= nil then
            return target.spec_AdvancedDamageSystem
        end
        local spec = target ~= nil and target.spec_AdvancedDamageSystemImplement or nil
        if spec ~= nil and ADS_ImplementState.isSupportedImplementProfile(spec.implementCapabilities) then
            return spec
        end
        return nil
    end

    local audioPlayed = {}
    local savedAudioPlay = ADS_Audio.play
    ADS_Audio.play = function(target, soundId)
        audioPlayed[#audioPlayed + 1] = { target = target, soundId = soundId }
    end

    local impl = {
        isServer = true,
        spec_AdvancedDamageSystemImplement = {
            isExcludedByPlayer = false,
            implementCapabilities = { tillageProfile = "plow" },
            consumables = {
                implementJointLubrication = { level = 0.8, lastReplacementOperatingHours = 12 }
            }
        },
        getIsSynchronized = function() return true end,
        getOwnerFarmId = function() return 10 end,
        getIsADSExcluded = function(self) return not ADS_ImplementState.isSupportedImplement(self) end
    }
    local unsupportedTrailer = {
        isServer = true,
        spec_AdvancedDamageSystemImplement = {
            isExcludedByPlayer = false,
            implementCapabilities = { tillageProfile = "none" }
        },
        getIsSynchronized = function() return true end,
        getOwnerFarmId = function() return 10 end,
        getIsADSExcluded = function(self) return not ADS_ImplementState.isSupportedImplement(self) end
    }

    -- ADS_EffectSyncEvent runs BREAKDOWN_SOUND for supported implement and rejects unsupported trailer.
    ADS_EffectSyncEvent.new(impl, "BREAKDOWN_SOUND", "impl.sound", 0, 0, 0):run(serverConnection)
    assertEqual(#audioPlayed, 1, "ADS_EffectSyncEvent runs for supported implement")
    assertEqual(audioPlayed[1].target, impl, "ADS_EffectSyncEvent targets supported implement")
    ADS_EffectSyncEvent.new(unsupportedTrailer, "BREAKDOWN_SOUND", "impl.sound", 0, 0, 0):run(serverConnection)
    assertEqual(#audioPlayed, 1, "ADS_EffectSyncEvent ignores unsupported trailer")

    -- ADS_ConsumableActionRequestEvent allows setReplacementHours on supported implement,
    -- rejects drain on implement, and rejects unsupported trailer.
    local setHoursCalls = {}
    ADS_Consumables = {
        setReplacementHours = function(target, key, hours)
            setHoursCalls[#setHoursCalls + 1] = { target = target, key = key, hours = hours }
            target.spec_AdvancedDamageSystemImplement.consumables[key].lastReplacementOperatingHours = hours
            return true
        end,
        drainFluid = function()
            error("drainFluid must never run for an implement")
        end,
        getConsumableState = function(target, key)
            return target.spec_AdvancedDamageSystemImplement.consumables[key]
        end
    }
    broadcastCalls = {}
    ADS_ConsumableActionRequestEvent.new(impl, "implementJointLubrication", "setReplacementHours", 42):run(ownerConnection)
    assertEqual(#setHoursCalls, 1, "supported implement accepts setReplacementHours request")
    assertEqual(setHoursCalls[1].hours, 42, "supported implement updates replacement hours")
    assertEqual(#broadcastCalls, 1, "setReplacementHours broadcasts sync event for implement")

    ADS_ConsumableActionRequestEvent.new(impl, "implementJointLubrication", "drain", -1):run(ownerConnection)
    assertEqual(#broadcastCalls, 1, "drain request rejected for implement")

    ADS_ConsumableActionRequestEvent.new(unsupportedTrailer, "implementJointLubrication", "setReplacementHours", 99):run(ownerConnection)
    assertEqual(#setHoursCalls, 1, "unsupported trailer rejects setReplacementHours request")

    ADS_Audio.play = savedAudioPlay
    ADS_Consumables = savedConsumables
    ADS_VehiclePerformance.getEffectRuntime = savedPerfRuntime
    ADS_Maintenance.getVehicleSpec = savedMaintenanceSpec
end

dofile("scripts/core/workshop/ADS_Workshop.lua")

local mainFile = assert(io.open("scripts/ADS_Main.lua", "r"))
local mainSource = mainFile:read("*a")
mainFile:close()

local workshopStart = assert(mainSource:find("function M:evaluateWorkshopState()", 1, true))
local workshopEnd = assert(mainSource:find("--                         CORE UPDATE", workshopStart, true))
local workshopSource = "M = ADS_Main\n" .. mainSource:sub(workshopStart, workshopEnd - 1)
local compileWorkshopSource = loadstring or load
assert(compileWorkshopSource(workshopSource))()

local workshopMessages = {}
local workshopNetworkCalls = 0
g_messageCenter.publish = function(_, messageType, isOpen)
    workshopMessages[#workshopMessages + 1] = { messageType = messageType, isOpen = isOpen }
end
ADS_WorkshopChangeStatusEvent.send = function(isOpen)
    workshopNetworkCalls = workshopNetworkCalls + 1
    workshopMessages[#workshopMessages + 1] = { sent = isOpen, stateDuringSend = ADS_Main.isWorkshopOpen }
end
g_currentMission = {
    environment = { dayTime = 0 },
    getIsServer = function() return true end
}
ADS_Main.isWorkshopOpen = false

g_currentMission.environment.dayTime = 5.999 * 60 * 60 * 1000
assertEqual(ADS_Main:evaluateWorkshopState(), false, "workshop remains closed before opening hour")
g_currentMission.environment.dayTime = 6 * 60 * 60 * 1000
assertEqual(ADS_Main:evaluateWorkshopState(), true, "workshop opens at opening hour")
g_currentMission.environment.dayTime = 21.999 * 60 * 60 * 1000
assertEqual(ADS_Main:evaluateWorkshopState(), true, "workshop remains open before closing hour")
g_currentMission.environment.dayTime = 22 * 60 * 60 * 1000
assertEqual(ADS_Main:evaluateWorkshopState(), false, "workshop closes at closing hour")

g_currentMission.environment.dayTime = 6 * 60 * 60 * 1000
ADS_Main:forceWorkshopUpdate()
assertEqual(ADS_Main.isWorkshopOpen, true, "server workshop change is applied")
assertEqual(workshopNetworkCalls, 1, "server workshop change is sent")
assertEqual(#workshopMessages, 2, "server workshop change is published")
assertEqual(workshopMessages[1].sent, true, "server sends before local publish")
assertEqual(workshopMessages[1].stateDuringSend, true, "server sends the applied workshop state")
assertEqual(workshopMessages[2].isOpen, true, "server publishes changed state")

ADS_Main:forceWorkshopUpdate()
assertEqual(workshopNetworkCalls, 1, "unchanged workshop state is not sent")
assertEqual(#workshopMessages, 2, "unchanged workshop state is not published")

ADS_Main:forceWorkshopUpdate(true)
assertEqual(workshopNetworkCalls, 2, "forced server workshop state is sent")
assertEqual(#workshopMessages, 4, "forced server workshop state is published")

g_currentMission.getIsServer = function() return false end
g_currentMission.environment.dayTime = 22 * 60 * 60 * 1000
ADS_Main:forceWorkshopUpdate()
assertEqual(ADS_Main.isWorkshopOpen, false, "client workshop recalculation is applied")
assertEqual(workshopNetworkCalls, 2, "client workshop recalculation does not send")
assertEqual(#workshopMessages, 5, "client workshop recalculation is published")

ADS_Main.isWorkshopOpen = false
ADS_WorkshopChangeStatusEvent.new(true):run(serverConnection)
assertEqual(ADS_Main.isWorkshopOpen, true, "incoming workshop state is applied")
assertEqual(workshopNetworkCalls, 2, "incoming workshop state does not echo")
assertEqual(#workshopMessages, 6, "incoming workshop state is published")
ADS_WorkshopChangeStatusEvent.new(true):run(serverConnection)
assertEqual(#workshopMessages, 7, "repeated incoming workshop state is published")
ADS_WorkshopChangeStatusEvent.new(false):run(unauthorizedConnection)
assertEqual(ADS_Main.isWorkshopOpen, true, "unauthorized incoming workshop state is rejected")
assertEqual(#workshopMessages, 7, "rejected incoming workshop state is not published")

print("ADS network compatibility tests passed")

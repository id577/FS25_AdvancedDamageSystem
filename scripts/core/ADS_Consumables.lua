ADS_Consumables = ADS_Consumables or {}

local M = ADS_Consumables

-- ==========================================================
--                        CONSTANTS
-- ==========================================================

M.DEFAULTS = {
    LEVEL = 1.0,
    CLOGGING = 0.0,
    DEPOSITS = 0.0,
    BATTERY_HEALTH = 1.0
}

M.SYNC_EPSILON = 0.005

M.OIL_TIERS = {
    LIZARD = 1,
    ORIGINAL = 2,
    PREMIUM = 3,
    [1] = "LIZARD",
    [2] = "ORIGINAL",
    [3] = "PREMIUM"
}

M.FLUID_KEYS = {
    motorOil = true,
    transmissionHydraulicOil = true,
    coolant = true,
    workUnitLubrication = true,
    chassisLubrication = true,
    loaderLubrication = true,
    hitchLubrication = true
}

M.REPLACEABLE_KEYS = {
    motorOil = true,
    transmissionHydraulicOil = true,
    coolant = true,
    oilFilter = true,
    transmissionHydraulicOilFilter = true,
    airFilter = true,
    fuelFilter = true,
    battery = true,
    workUnitLubrication = true,
    chassisLubrication = true,
    loaderLubrication = true,
    hitchLubrication = true
}

M.LUBRICATION_KEYS = {
    workUnitLubrication = true,
    chassisLubrication = true,
    loaderLubrication = true,
    hitchLubrication = true
}

M.DISMANTLE_KEYS = {
    airFilter = true,
    battery = true
}

-- Why a part cannot be installed. The same rules run on the client (to
-- explain the refusal) and on the server (to validate the install).
M.PART_BLOCK_REASONS = {
    NOT_APPLICABLE = 1,
    WRONG_GRADE = 2,
    ENGINE_RUNNING = 3,
    IGNITION_ON = 4,
    NO_PERMISSION = 5,
    UNDER_SERVICE = 6
}

local PART_BLOCK_TEXT_KEYS = {
    [M.PART_BLOCK_REASONS.NOT_APPLICABLE] = "ads_part_install_not_applicable",
    [M.PART_BLOCK_REASONS.WRONG_GRADE] = "ads_part_install_wrong_grade",
    [M.PART_BLOCK_REASONS.ENGINE_RUNNING] = "ads_part_install_engine_running",
    [M.PART_BLOCK_REASONS.IGNITION_ON] = "ads_part_install_ignition_on",
    [M.PART_BLOCK_REASONS.NO_PERMISSION] = "ads_part_install_no_permission",
    [M.PART_BLOCK_REASONS.UNDER_SERVICE] = "ads_part_install_under_service"
}

-- Consumables whose last replacement time is tracked, saved and synchronized.
local REPLACEMENT_HOURS_KEYS = {
    "motorOil",
    "transmissionHydraulicOil",
    "coolant",
    "oilFilter",
    "transmissionHydraulicOilFilter",
    "airFilter",
    "fuelFilter",
    "battery",
    "workUnitLubrication",
    "chassisLubrication",
    "loaderLubrication",
    "hitchLubrication"
}

local REPLACEMENT_HOURS_SET = {}
for _, consumableKey in ipairs(REPLACEMENT_HOURS_KEYS) do
    REPLACEMENT_HOURS_SET[consumableKey] = true
end

M.APPLICABILITY_BY_KEY = {
    motorOil = { systemIds = { "engine" } },
    oilFilter = { systemIds = { "engine" } },
    airFilter = { systemIds = { "engine" } },
    fuelFilter = { systemIds = { "engine" } },
    transmissionHydraulicOil = { systemIds = { "transmission", "hydraulics" } },
    transmissionHydraulicOilFilter = { systemIds = { "transmission", "hydraulics" } },
    coolant = { systemIds = { "cooling" } },
    battery = { systemIds = { "electrical" } },
    workUnitLubrication = { capability = "workUnitLubricationEnabled" },
    chassisLubrication = { capability = "frontAxleSteeringLubricationEnabled" },
    loaderLubrication = { capability = "loaderEquipmentLubricationEnabled" },
    hitchLubrication = { capability = "hitchLubricationEnabled" }
}

-- ==========================================================
--                    DEBUG CATALOG
-- ==========================================================

M.DEBUG_GROUPS = {
    {id = "engine", debugName = "ENGINE"},
    {id = "air", debugName = "AIR INTAKE"},
    {id = "transmission", debugName = "TRANSMISSION / HYDRAULICS"},
    {id = "fuel", debugName = "FUEL"},
    {id = "cooling", debugName = "COOLING"},
    {id = "electrical", debugName = "ELECTRICAL"},
    {id = "lubrication", debugName = "LUBRICATION POINTS"}
}

M.DEBUG_CATALOG = {
    {id = "motorOil", group = "engine", debugName = "Motor oil", stateField = "level", rateField = "levelToReducePerInterval", rateSign = -1, debugKey = "engineConsumables", metrics = {"quality"}},
    {id = "engineDeposits", group = "engine", debugName = "Engine deposits", stateField = "level", stateLabel = "level", rateField = "engineDepositDeltaPerSecond", debugKey = "engineConsumables", rateIsPerSecond = true, inverted = true},
    {id = "oilFilter", group = "engine", debugName = "Oil filter", stateField = "clogging", rateField = "filterCloggingToAddPerInterval", debugKey = "engineConsumables", inverted = true},
    {id = "airIntake", group = "air", debugName = "Air intake", stateSource = "airIntakeClogging", rateField = "cloggingToAddPerInterval", debugKey = "airIntake", inverted = true, capability = "requiresBlowOut"},
    {id = "airFilter", group = "air", debugName = "Air filter", stateField = "clogging", rateField = "cloggingToAddPerInterval", debugKey = "airFilter", inverted = true},
    {id = "transmissionHydraulicOil", group = "transmission", debugName = "Trans / hydr oil", stateField = "level", rateField = "levelToReducePerInterval", rateSign = -1, debugKey = "transmissionHydraulicConsumables", metrics = {"quality"}},
    {id = "transmissionHydraulicOilFilter", group = "transmission", debugName = "Transmission oil filter", stateField = "clogging", rateField = "filterCloggingToAddPerInterval", debugKey = "transmissionHydraulicConsumables", inverted = true},
    {id = "fuelFilter", group = "fuel", debugName = "Fuel filter", stateField = "clogging", rateField = "cloggingToAddPerInterval", debugKey = "fuelFilter", inverted = true},
    {id = "coolant", group = "cooling", debugName = "Coolant", stateField = "level", rateField = "levelToReducePerInterval", rateSign = -1, debugKey = "coolant", metrics = {"quality"}},
    {id = "radiator", group = "cooling", debugName = "Radiator", stateSource = "radiatorClogging", debugKey = "radiator", inverted = true, capability = "requiresBlowOut"},
    {id = "battery", group = "electrical", debugName = "Battery", stateField = "health", rateField = "healthToReducePerInterval", rateSign = -1, debugKey = "batteryConsumable"},
    {id = "workUnitLubrication", group = "lubrication", debugName = "Work-unit grease", stateField = "level", rateField = "levelToReducePerInterval", rateSign = -1, debugKey = "workUnit"},
    {id = "chassisLubrication", group = "lubrication", debugName = "Chassis grease", stateField = "level", rateField = "levelToReducePerInterval", rateSign = -1, debugKey = "chassis"},
    {id = "loaderLubrication", group = "lubrication", debugName = "Loader grease", stateField = "level", rateField = "levelToReducePerInterval", rateSign = -1, debugKey = "loader"},
    {id = "hitchLubrication", group = "lubrication", debugName = "Hitch grease", stateField = "level", rateField = "levelToReducePerInterval", rateSign = -1, debugKey = "hitch"}
}

M.DEBUG_CATALOG_BY_ID = {}
for _, definition in ipairs(M.DEBUG_CATALOG) do
    M.DEBUG_CATALOG_BY_ID[definition.id] = definition
end

-- ==========================================================
--                         HELPERS
-- ==========================================================

local function sanitizeNumber(value, fallback, minValue, maxValue)
    if AdvancedDamageSystem ~= nil and AdvancedDamageSystem.sanitizeNumber ~= nil then
        return AdvancedDamageSystem.sanitizeNumber(value, fallback, minValue, maxValue)
    end

    local sanitized = tonumber(value)
    if type(sanitized) ~= "number" or sanitized ~= sanitized or sanitized == math.huge or sanitized == -math.huge then
        sanitized = tonumber(fallback) or 0
    end

    if minValue ~= nil then
        sanitized = math.max(sanitized, minValue)
    end
    if maxValue ~= nil then
        sanitized = math.min(sanitized, maxValue)
    end

    return sanitized
end

local function canRaiseDirtyFlag(vehicle, spec)
    return vehicle ~= nil and vehicle.isServer and spec ~= nil and spec.adsDirtyFlag_consumables ~= nil
end

local function syncFloatChanged(firstValue, secondValue, epsilon)
    local first = sanitizeNumber(firstValue, 0)
    local second = sanitizeNumber(secondValue, 0)
    return math.abs(first - second) > (epsilon or 0)
end

local function syncReplacementHoursChanged(syncValue, currentValue)
    if (syncValue == nil) ~= (currentValue == nil) then
        return true
    end
    return syncFloatChanged(syncValue, currentValue, M.SYNC_EPSILON)
end

local function getSystemResource(vehicle, systemId)
    return math.clamp(
        tonumber(ADS_Components.getComponentSystemResource(vehicle, systemId)) or 1.0,
        0.0,
        1.0
    )
end


local function normalizeOilTier(tier)
    if tier == nil then
        return "ORIGINAL"
    end
    local normalized = string.upper(tostring(tier))
    if M.OIL_TIERS[normalized] ~= nil then
        return normalized
    end
    return "ORIGINAL"
end

local function getOilTierRank(tier)
    local normalized = normalizeOilTier(tier)
    return M.OIL_TIERS[normalized] or 2
end

-- Tier index is the persisted representation: snapshots store only numeric
-- fields, so the string tier is written as its OIL_TIERS index and resolved
-- back through getTierByIndex when history is displayed.
function M.getTierIndex(tier)
    if tier == nil then
        return nil
    end
    return M.OIL_TIERS[string.upper(tostring(tier))]
end

function M.getTierByIndex(tierIndex)
    local numericIndex = tonumber(tierIndex)
    if numericIndex == nil then
        return nil
    end
    return M.OIL_TIERS[math.floor(numericIndex)]
end

-- Resolves the tier of a live, confirmed, or snapshot consumable state.
function M.getStateTier(state)
    if type(state) ~= "table" then
        return nil
    end
    local tierIndex = M.getTierIndex(state.tier)
    if tierIndex ~= nil then
        return M.OIL_TIERS[tierIndex]
    end
    return M.getTierByIndex(state.tierIndex)
end

local function createOilState()
    return {
        level = M.DEFAULTS.LEVEL,
        quality = M.DEFAULTS.LEVEL,
        tier = "ORIGINAL",
        lastReplacementDate = nil,
        lastReplacementOperatingHours = nil
    }
end

local function createEngineDepositsState()
    return {
        level = M.DEFAULTS.DEPOSITS
    }
end

local function createCoolantState()
    return {
        level = M.DEFAULTS.LEVEL,
        quality = M.DEFAULTS.LEVEL,
        tier = "ORIGINAL",
        lastReplacementDate = nil,
        lastReplacementOperatingHours = nil
    }
end

local function createFilterState()
    return {
        clogging = M.DEFAULTS.CLOGGING,
        tier = "ORIGINAL",
        installed = true,
        lastReplacementDate = nil,
        lastReplacementOperatingHours = nil
    }
end

local function createBatteryState()
    return {
        health = M.DEFAULTS.BATTERY_HEALTH,
        tier = "ORIGINAL",
        installed = true,
        lastReplacementDate = nil,
        lastReplacementOperatingHours = nil
    }
end

-- Grease in a lubrication point: greaseScore runs from 1 (Lizard) to 3
-- (Premium) and mixes by the share of fresh grease; tier is the nearest
-- tier, kept for the tier badges.
local GREASE_DEFAULT_SCORE = 2

-- Lubrication points in savegame and stream order of their grease score.
local GREASE_SCORE_KEYS = {
    "workUnitLubrication",
    "chassisLubrication",
    "loaderLubrication",
    "hitchLubrication"
}

local function getGreaseTierForScore(score)
    local rank = math.floor(sanitizeNumber(score, GREASE_DEFAULT_SCORE, 1, 3) + 0.5)
    return M.OIL_TIERS[rank] or "ORIGINAL"
end

local function createLubricationState()
    return {
        level = M.DEFAULTS.LEVEL,
        greaseScore = GREASE_DEFAULT_SCORE,
        tier = "ORIGINAL",
        lastReplacementDate = nil,
        lastReplacementOperatingHours = nil
    }
end

local function createConsumablesState()
    return {
        motorOil = createOilState(),
        engineDeposits = createEngineDepositsState(),
        transmissionHydraulicOil = createOilState(),
        coolant = createCoolantState(),
        oilFilter = createFilterState(),
        transmissionHydraulicOilFilter = createFilterState(),
        airFilter = createFilterState(),
        fuelFilter = createFilterState(),
        battery = createBatteryState(),
        workUnitLubrication = createLubricationState(),
        chassisLubrication = createLubricationState(),
        loaderLubrication = createLubricationState(),
        hitchLubrication = createLubricationState()
    }
end

-- Side of the vehicle a lubrication point is greased from (grease gun).
M.LUBRICATION_SIDES = {
    FRONT = 1,
    REAR = 2,
    SIDE = 3
}

-- side: where the grease gun reaches the point. The loader boom and the work
-- unit share the left and right sides; on forestry machines that have both,
-- one side greases both of them.
local LUBRICATION_POINTS = {
    {
        capability = "workUnitLubricationEnabled",
        consumableKey = "workUnitLubrication",
        debugKey = "workUnit",
        side = M.LUBRICATION_SIDES.SIDE
    },
    {
        capability = "frontAxleSteeringLubricationEnabled",
        consumableKey = "chassisLubrication",
        debugKey = "chassis",
        side = M.LUBRICATION_SIDES.FRONT
    },
    {
        capability = "loaderEquipmentLubricationEnabled",
        consumableKey = "loaderLubrication",
        debugKey = "loader",
        side = M.LUBRICATION_SIDES.SIDE
    },
    {
        capability = "hitchLubricationEnabled",
        consumableKey = "hitchLubrication",
        debugKey = "hitch",
        side = M.LUBRICATION_SIDES.REAR
    }
}

local function createLubricationPointDebugData()
    return {
        baseRate = 0.0,
        envMultiplier = 1.0,
        activeMultiplier = 1.0,
        totalMultiplier = 1.0,
        isUnderRoof = false,
        isWet = false,
        isActive = false,
        levelToReduce = 0.0,
        levelToReducePerInterval = 0.0,
        level = M.DEFAULTS.LEVEL
    }
end

local function normalizeLowerIsWorse(value, sourceThreshold, normalizedThreshold)
    value = sanitizeNumber(value, M.DEFAULTS.LEVEL, 0.0, 1.0)
    sourceThreshold = sanitizeNumber(sourceThreshold, 0.5, 0.0001, 0.9999)
    normalizedThreshold = sanitizeNumber(normalizedThreshold, 0.5, 0.0001, 0.9999)

    if value < sourceThreshold then
        return normalizedThreshold * value / sourceThreshold
    end

    return normalizedThreshold
        + (1.0 - normalizedThreshold) * (value - sourceThreshold) / (1.0 - sourceThreshold)
end

local function calculateOilLubricationLevel(
    oilState,
    lowLevelThreshold,
    badQualityThreshold,
    badLubricationThreshold
)
    local oil = oilState or {}
    local levelState = normalizeLowerIsWorse(
        oil.level,
        lowLevelThreshold,
        badLubricationThreshold
    )
    local qualityState = normalizeLowerIsWorse(
        oil.quality,
        badQualityThreshold,
        badLubricationThreshold
    )
    return math.min(levelState, qualityState), levelState, qualityState
end

local function calculateTransmissionHydraulicLubricationLevel(oilState)
    local C = ADS_Config.CONSUMABLES
    return calculateOilLubricationLevel(
        oilState,
        C.HYDRAULIC_OIL_LOW_LEVEL_THRESHOLD,
        C.HYDRAULIC_OIL_BAD_QUALITY_THRESHOLD,
        C.HYDRAULIC_OIL_BAD_LUBRICATION_THRESHOLD
    )
end

local function calculateMotorOilLubricationLevel(oilState)
    local C = ADS_Config.CONSUMABLES
    return calculateOilLubricationLevel(
        oilState,
        C.MOTOR_OIL_LOW_LEVEL_THRESHOLD,
        C.MOTOR_OIL_BAD_QUALITY_THRESHOLD,
        C.MOTOR_OIL_BAD_LUBRICATION_THRESHOLD
    )
end

local function updateDerivedOilState(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or spec.consumables == nil then
        return
    end

    local consumables = spec.consumables
    local baseEngineLubricationLevel = calculateMotorOilLubricationLevel(consumables.motorOil)
    local lubricationEffect = ADS_VehiclePerformance ~= nil
        and ADS_VehiclePerformance.resolveEffect ~= nil
        and ADS_VehiclePerformance.resolveEffect(vehicle, "ENGINE_LUBRICATION_LEVEL_MODIFIER")
        or nil
    local lubricationModifier = sanitizeNumber(
        lubricationEffect ~= nil and lubricationEffect.value,
        0.0,
        -1.0,
        0.0
    )

    spec.engineLubricationLevel = math.clamp(
        baseEngineLubricationLevel + lubricationModifier,
        0.01,
        1.0
    )
    spec.transmissionHydraulicLubricationLevel =
        calculateTransmissionHydraulicLubricationLevel(consumables.transmissionHydraulicOil)

    local dbg = spec.debugData ~= nil and spec.debugData.engineConsumables or nil
    if dbg ~= nil then
        dbg.engineLubricationBaseLevel = baseEngineLubricationLevel
        dbg.engineLubricationModifier = lubricationModifier
        dbg.engineLubricationLevel = spec.engineLubricationLevel
    end
end

--- Engine air supply follows the worse of the air filter and the air intake;
--- without an installed filter only the intake restricts it.
local function updateEngineAirSupplyLevel(spec)
    local airFilter = spec.consumables ~= nil and spec.consumables.airFilter or nil
    local effectiveFilterClogging = airFilter ~= nil and airFilter.installed ~= false
        and sanitizeNumber(airFilter.clogging, 0, 0, 1)
        or 0
    spec.engineAirSupplyLevel = math.clamp(
        1.0 - math.max(effectiveFilterClogging, sanitizeNumber(spec.airIntakeClogging, 0, 0, 1)),
        0.0,
        1.0
    )
end

local function createAirIntakeDebugData()
    return {
        fieldFactor = 1.0,
        dustFactor = 0.0,
        debrisFactor = 0.0,
        wetness = 0,
        wetnessFactor = 1.0,
        baseWetnessFactor = 1.0,
        isOnField = false,
        hasDust = false,
        hasDebris = false,
        totalMultiplier = 0.0
    }
end

local function createAirFilterDebugData()
    return {
        isOnField = false,
        hasDust = false,
        hasDebris = false,
        totalMultiplier = 0.0,
        cloggingToAdd = 0.0,
        cloggingToAddPerInterval = 0.0,
        airFilterClogging = 0.0
    }
end

local function createFuelFilterDebugData()
    return {
        fuelFilterTier = "ORIGINAL",
        tierCloggingMultiplier = 1.0,
        currentFuelUsageRatio = 0.0,
        consumptionFactor = 0.0,
        consumptionInfluence = 0.0,
        totalMultiplier = 1.0,
        cloggingToAdd = 0.0,
        cloggingToAddPerInterval = 0.0,
        fuelFilterClogging = 0.0
    }
end

local function createCoolantDebugData()
    return {
        coolantTier = "ORIGINAL",
        level = M.DEFAULTS.LEVEL,
        quality = M.DEFAULTS.LEVEL,
        qualityMultiplier = 1.0,
        engineTemperature = 0.0,
        boilCurve = 0.0,
        boilInfluence = 0.0,
        radiatorLeakRate = 0.0,
        levelLossRate = 0.0,
        levelToReduce = 0.0,
        qualityToReduce = 0.0,
        levelToReducePerInterval = 0.0,
        qualityToReducePerInterval = 0.0
    }
end

local function createBatteryConsumableDebugData()
    return {
        tier = "ORIGINAL",
        tierDegradationMult = 1.0,
        tierDeepDischargeMult = 1.0,
        tierVibrationMult = 1.0,
        isActive = false,
        baseDegradationRate = 0.0,
        dtMultiplier = 0.0,
        health = M.DEFAULTS.BATTERY_HEALTH,
        soc = 1.0,
        batteryTempC = 0.0,
        deepDischargeCurve = 0.0,
        deepDischargeMultiplier = 1.0,
        vibrationRaw = 0.0,
        vibrationSignal = 0.0,
        vibrationFieldMultiplier = 1.0,
        vibrationCurve = 0.0,
        vibrationInfluence = 0.0,
        overheatCurve = 0.0,
        overheatInfluence = 0.0,
        totalMultiplier = 1.0,
        healthToReduce = 0.0,
        healthToReducePerInterval = 0.0
    }
end

local function createRadiatorDebugData()
    return {
        fieldFactor = 1.0,
        dustFactor = 0.0,
        debrisFactor = 0.0,
        workFactor = 1.0,
        wetness = 0,
        wetnessFactor = 1.0,
        baseWetnessFactor = 1.0,
        isOnField = false,
        hasDust = false,
        hasDebris = false,
        totalMultiplier = 0.0
    }
end

local function createFieldInspectionState()
    return {
        isActive = false,
        elapsedTime = 0,
        duration = ADS_Config.CONSUMABLES.VISUAL_INSPECTION_DURATION,
        startTime = 0,
        targetNode = nil,
        targetVehicle = nil,
        wasSoundStarted = false,
        cacheValid = false,
        cacheValidUntil = 0
    }
end

local function ensureDebugData(spec)
    spec.debugData = spec.debugData or {}
    spec.debugData.engineConsumables = spec.debugData.engineConsumables or {}
    spec.debugData.transmissionHydraulicConsumables =
        spec.debugData.transmissionHydraulicConsumables or {}
    spec.debugData.airIntake = spec.debugData.airIntake or createAirIntakeDebugData()
    spec.debugData.airFilter = spec.debugData.airFilter or createAirFilterDebugData()
    spec.debugData.fuelFilter = spec.debugData.fuelFilter or createFuelFilterDebugData()
    spec.debugData.coolant = spec.debugData.coolant or createCoolantDebugData()
    spec.debugData.batteryConsumable =
        spec.debugData.batteryConsumable or createBatteryConsumableDebugData()
    spec.debugData.radiator = spec.debugData.radiator or createRadiatorDebugData()
    spec.debugData.lubricationPoints = spec.debugData.lubricationPoints or {}
    for _, point in ipairs(LUBRICATION_POINTS) do
        spec.debugData.lubricationPoints[point.debugKey] =
            spec.debugData.lubricationPoints[point.debugKey] or createLubricationPointDebugData()
    end
end

local function resetFieldInspectionState(inspection, completed)
    inspection.isActive = false
    inspection.elapsedTime = completed and inspection.duration or 0
    inspection.startTime = 0
    inspection.targetNode = nil
    inspection.targetVehicle = nil
    inspection.wasSoundStarted = false
end

local function getPreShiftInspectionTimeMs()
    if g_currentMission ~= nil and tonumber(g_currentMission.time) ~= nil then
        return math.max(tonumber(g_currentMission.time) or 0, 0)
    end
    return math.max(tonumber(g_time) or 0, 0)
end

local function isPreShiftInspectionCacheEnabled()
    return ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_CACHE_ENABLED ~= false
end

local function isPreShiftInspectionCacheUsable(vehicle, inspection)
    if not isPreShiftInspectionCacheEnabled()
        or inspection == nil
        or inspection.cacheValid ~= true then
        return false
    end

    if vehicle ~= nil and vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() then
        return false
    end

    return getPreShiftInspectionTimeMs() <= (tonumber(inspection.cacheValidUntil) or 0)
end

local function armPreShiftInspectionCache(inspection)
    if inspection == nil or not isPreShiftInspectionCacheEnabled() then
        return
    end

    inspection.cacheValid = true
    inspection.cacheValidUntil = getPreShiftInspectionTimeMs()
        + math.max(tonumber(ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_CACHE_TIMEOUT) or 0, 0)
end

-- ==========================================================
--                    SCHEMA REGISTRATION
-- ==========================================================

function M.registerSavegameSchema(schemaSavegame, baseKey)
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#radiatorClogging", "Radiator clogging level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#airIntakeClogging", "Air intake clogging level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#engineAirSupplyLevel", "Engine air supply level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.motorOil#level", "Motor oil level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.motorOil#quality", "Motor oil quality")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. ".consumables.motorOil#tier", "Motor oil tier")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.motorOil#contamination", "Legacy motor oil contamination")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.engineDeposits#level", "Engine deposit level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.transmissionHydraulicOil#level", "Transmission and hydraulic oil level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.transmissionHydraulicOil#quality", "Transmission and hydraulic oil quality")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. ".consumables.transmissionHydraulicOil#tier", "Transmission and hydraulic oil tier")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.transmissionHydraulicOil#contamination", "Legacy transmission and hydraulic oil contamination")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.coolant#level", "Coolant level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.coolant#quality", "Coolant quality")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. ".consumables.coolant#tier", "Coolant tier")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.oilFilter#clogging", "Oil filter clogging level")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. ".consumables.oilFilter#tier", "Oil filter tier")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.transmissionHydraulicOilFilter#clogging", "Transmission and hydraulic oil filter clogging level")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. ".consumables.transmissionHydraulicOilFilter#tier", "Transmission and hydraulic oil filter tier")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.airFilter#clogging", "Air filter clogging level")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. ".consumables.airFilter#tier", "Air filter tier")
    schemaSavegame:register(XMLValueType.BOOL, baseKey .. ".consumables.airFilter#installed", "Air filter installed on the vehicle")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.fuelFilter#clogging", "Fuel filter clogging level")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. ".consumables.fuelFilter#tier", "Fuel filter tier")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.battery#health", "Battery health")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. ".consumables.battery#tier", "Battery tier")
    schemaSavegame:register(XMLValueType.BOOL, baseKey .. ".consumables.battery#installed", "Battery installed on the vehicle")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.workUnitLubrication#level", "Harvest work unit lubrication level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.chassisLubrication#level", "Front axle and steering lubrication level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.loaderLubrication#level", "Loader equipment lubrication level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.hitchLubrication#level", "Hitch lubrication level")
    for _, consumableKey in ipairs(GREASE_SCORE_KEYS) do
        schemaSavegame:register(
            XMLValueType.FLOAT,
            baseKey .. ".consumables." .. consumableKey .. "#greaseScore",
            "Grease quality in the point: 1 Lizard .. 3 Premium"
        )
    end

    for _, consumableKey in ipairs(REPLACEMENT_HOURS_KEYS) do
        schemaSavegame:register(
            XMLValueType.FLOAT,
            baseKey .. ".consumables." .. consumableKey .. "#replacementHours",
            "Operating hours at the last replacement"
        )
    end
end

-- ==========================================================
--                    STATE INITIALIZATION
-- ==========================================================

local INITIAL_FLUID_LEVEL_KEYS = {
    "motorOil",
    "transmissionHydraulicOil",
    "coolant"
}

-- Fields derived from the vanilla damage of a used vehicle. "inverted"
-- fields grow with wear (clogging), the others drop from 1.0 toward the
-- configured wear threshold. rateKey names the base degradation value per
-- maintenance interval used to derive the time since the last replacement.
local INITIAL_DAMAGE_TARGETS = {
    { key = "motorOil", field = "quality", rateKey = "MOTOR_OIL_QUALITY_DEGRADATION_RATE" },
    { key = "transmissionHydraulicOil", field = "quality", rateKey = "HYDRAULIC_OIL_QUALITY_DEGRADATION_RATE" },
    { key = "coolant", field = "quality", rateKey = "COOLANT_QUALITY_DEGRADATION_RATE" },
    { key = "oilFilter", field = "clogging", inverted = true, rateKey = "MOTOR_OIL_CONTAMINATION_QUALITY_DEGRADATION_RATE" },
    { key = "transmissionHydraulicOilFilter", field = "clogging", inverted = true, rateKey = "HYDRAULIC_OIL_CONTAMINATION_QUALITY_DEGRADATION_RATE" },
    { key = "airFilter", field = "clogging", inverted = true, rateKey = "AIR_FILTER_CLOGGING_RATE" },
    { key = "fuelFilter", field = "clogging", inverted = true, rateKey = "FUEL_FILTER_CLOGGING_RATE" },
    { key = "battery", field = "health", rateKey = "BATTERY_ACTIVE_DEGRADATION_RATE" }
}

local function getInitialWearThreshold(consumableKey)
    local initialization = ADS_Config.CONSUMABLES.INITIAL_CONDITION or {}
    local thresholds = initialization.WEAR_THRESHOLDS or {}
    return sanitizeNumber(
        thresholds[consumableKey],
        initialization.DEFAULT_WEAR_THRESHOLD or 0.50,
        0.0001,
        0.9999
    )
end

local function applyInitialFluidLevels(consumables)
    local initialization = ADS_Config.CONSUMABLES.INITIAL_CONDITION or {}
    local minLevel = sanitizeNumber(initialization.FLUID_LEVEL_MIN, 0.87, 0.0, 1.0)
    local maxLevel = sanitizeNumber(initialization.FLUID_LEVEL_MAX, 0.97, minLevel, 1.0)

    for _, consumableKey in ipairs(INITIAL_FLUID_LEVEL_KEYS) do
        local state = consumables[consumableKey]
        if state ~= nil then
            state.level = minLevel + math.random() * (maxLevel - minLevel)
        end
    end
end

-- A freshly spawned used vehicle can still have realOperatingTime at zero
-- while the vanilla counter already holds its hours, so an unset value must
-- fall back to the vehicle API instead of producing zero-based replacements.
local function getCurrentOperatingHours(vehicle, spec)
    local operatingTime = spec ~= nil and tonumber(spec.realOperatingTime) or nil
    if (operatingTime == nil or operatingTime <= 0) and vehicle.getOperatingTime ~= nil then
        operatingTime = tonumber(vehicle:getOperatingTime())
    end
    return math.max(operatingTime or 0, 0) / (60 * 60 * 1000)
end

local function getBaseDegradationRate(rateKey)
    if rateKey == nil then
        return 0
    end
    return math.max(tonumber(ADS_Config.CONSUMABLES[rateKey]) or 0, 0)
end

function M.initializeState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem

    spec.engineLubricationLevel = M.DEFAULTS.LEVEL
    spec.engineAirSupplyLevel = M.DEFAULTS.LEVEL
    spec.consumables = createConsumablesState()
    applyInitialFluidLevels(spec.consumables)
    spec.airIntakeClogging = M.DEFAULTS.CLOGGING
    spec.radiatorClogging = M.DEFAULTS.CLOGGING
    spec.transmissionHydraulicLubricationLevel = M.DEFAULTS.LEVEL
    spec.fieldInspection = createFieldInspectionState()
    ensureDebugData(spec)
    updateDerivedOilState(vehicle)
end

-- Applies the vanilla damage amount of a used vehicle to its consumables.
-- Must run before the damage is zeroed by the ADS initialization paths.
function M.initializeFromVanillaDamage(vehicle, damageAmount, randomAmplitude)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or spec.consumables == nil or not vehicle.isServer then
        return false
    end

    local resolvedDamage = tonumber(damageAmount)
    if resolvedDamage == nil then
        resolvedDamage = vehicle.getDamageAmount ~= nil and vehicle:getDamageAmount() or 0
    end
    resolvedDamage = math.clamp(tonumber(resolvedDamage) or 0, 0.0, 1.0)
    if resolvedDamage <= 0.0001 then
        return false
    end

    local initialization = ADS_Config.CONSUMABLES.INITIAL_CONDITION or {}
    local amplitude = sanitizeNumber(
        randomAmplitude,
        initialization.DAMAGE_RANDOM_AMPLITUDE or 0.20,
        0.0,
        0.95
    )

    local maintenanceInterval = ADS_Config.getConsumablesWearIntervalHours()
    local currentOperatingHours = getCurrentOperatingHours(vehicle, spec)

    for _, target in ipairs(INITIAL_DAMAGE_TARGETS) do
        local state = spec.consumables[target.key]
        if state ~= nil then
            local threshold = getInitialWearThreshold(target.key)
            local randomFactor = 1.0 - amplitude + math.random() * amplitude * 2.0
            local wear = resolvedDamage * (1.0 - threshold) * randomFactor
            local value = target.inverted
                and math.clamp(wear, 0.0, 1.0)
                or math.clamp(1.0 - wear, 0.0, 1.0)
            state[target.field] = value

            local baseRate = getBaseDegradationRate(target.rateKey)
            local consumed = target.inverted and value or (1.0 - value)
            if baseRate > 0 and consumed > 0 and currentOperatingHours > 0 then
                local elapsedHours = consumed * maintenanceInterval / baseRate
                state.lastReplacementOperatingHours = math.max(
                    currentOperatingHours - elapsedHours,
                    0
                )
            end
        end
    end

    updateDerivedOilState(vehicle)
    M.raiseDirty(vehicle)
    return true
end

-- A worn consumable can never have been replaced at hour zero: a replacement
-- resets the state, so a zero timestamp next to a worn field comes from the
-- removed zero-based initialization and is recalculated here.
local function repairZeroReplacementHours(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or spec.consumables == nil then
        return
    end

    local currentOperatingHours = getCurrentOperatingHours(vehicle, spec)
    if currentOperatingHours <= 0 then
        return
    end

    local maintenanceInterval = ADS_Config.getConsumablesWearIntervalHours()

    for _, target in ipairs(INITIAL_DAMAGE_TARGETS) do
        local state = spec.consumables[target.key]
        if state ~= nil and state.lastReplacementOperatingHours == 0 then
            local value = tonumber(state[target.field])
            local consumed = target.inverted
                and (value or 0)
                or (value ~= nil and (1.0 - value) or 0)
            local baseRate = getBaseDegradationRate(target.rateKey)
            if baseRate > 0 and consumed > 0 then
                state.lastReplacementOperatingHours = math.max(
                    currentOperatingHours - consumed * maintenanceInterval / baseRate,
                    0
                )
            end
        end
    end
end

function M.normalizeState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local defaults = createConsumablesState()
    spec.consumables = spec.consumables or defaults
    local consumables = spec.consumables

    for key, defaultState in pairs(defaults) do
        consumables[key] = consumables[key] or defaultState
        local state = consumables[key]
        if defaultState.level ~= nil then
            state.level = sanitizeNumber(state.level, defaultState.level, 0, 1)
        end
        if defaultState.quality ~= nil then
            state.quality = sanitizeNumber(state.quality, defaultState.quality, 0, 1)
        end
        if defaultState.clogging ~= nil then
            state.clogging = sanitizeNumber(state.clogging, defaultState.clogging, 0, 1)
        end
        if defaultState.health ~= nil then
            state.health = sanitizeNumber(state.health, defaultState.health, 0.0001, 1)
        end
        if defaultState.tier ~= nil then
            state.tier = normalizeOilTier(state.tier)
        end
        if defaultState.installed ~= nil then
            state.installed = state.installed ~= false
        end
        if defaultState.greaseScore ~= nil then
            state.greaseScore = sanitizeNumber(state.greaseScore, defaultState.greaseScore, 1, 3)
            state.tier = getGreaseTierForScore(state.greaseScore)
        end
    end
    spec.airIntakeClogging = sanitizeNumber(spec.airIntakeClogging, M.DEFAULTS.CLOGGING, 0)
    spec.radiatorClogging = sanitizeNumber(spec.radiatorClogging, M.DEFAULTS.CLOGGING, 0)
    spec.engineAirSupplyLevel = sanitizeNumber(spec.engineAirSupplyLevel, M.DEFAULTS.LEVEL, 0, 1)
    spec.engineLubricationLevel = sanitizeNumber(spec.engineLubricationLevel, M.DEFAULTS.LEVEL, 0.01, 1)
    spec.transmissionHydraulicLubricationLevel = sanitizeNumber(
        spec.transmissionHydraulicLubricationLevel,
        M.DEFAULTS.LEVEL,
        0.01,
        1
    )
    spec.fieldInspection = spec.fieldInspection or createFieldInspectionState()
    ensureDebugData(spec)
    updateDerivedOilState(vehicle)
end

function M.finalizeLoadedState(vehicle)
    M.normalizeState(vehicle)
end

-- ----------------------------------------------------------
--                     STATE MUTATION
-- ----------------------------------------------------------

function M.getConsumableState(vehicle, consumableKey)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    return spec ~= nil and spec.consumables ~= nil
        and spec.consumables[consumableKey]
        or nil
end

--- Consumable category shared by the workshop presentation and the service
--- rules: lubrication points first, then fluids, then the battery, and the
--- remaining replaceable keys are filters.
function M.getConsumableKind(consumableKey)
    if M.LUBRICATION_KEYS[consumableKey] == true then
        return "lubrication"
    elseif M.FLUID_KEYS[consumableKey] == true then
        return "fluid"
    elseif consumableKey == "battery" then
        return "battery"
    end
    return "filter"
end

function M.isConsumableApplicable(vehicle, consumableKey)
    if M.getConsumableState(vehicle, consumableKey) == nil then
        return false
    end

    local rule = M.APPLICABILITY_BY_KEY[consumableKey]
    if rule == nil then
        return false
    end
    if rule.capability ~= nil then
        return AdvancedDamageSystem.getVehicleCapability(vehicle, rule.capability)
    end
    for _, systemId in ipairs(rule.systemIds or {}) do
        if ADS_Components.hasComponentSystem(vehicle, systemId) then
            return true
        end
    end
    return false
end

-- A workshop fluid service settles just below the nominal maximum instead of
-- exactly 1.0. Lubrication points keep a definite full level because their
-- service procedure treats level 1.0 as complete.
local function resolveServicedFluidLevel(consumableKey)
    if M.FLUID_KEYS[consumableKey] ~= true
        or M.LUBRICATION_KEYS[consumableKey] == true then
        return 1.0
    end

    local configuration = ADS_Config.CONSUMABLES or {}
    local minimum = sanitizeNumber(
        configuration.FLUID_SERVICE_LEVEL_MIN,
        0.96,
        0.0,
        1.0
    )
    local maximum = sanitizeNumber(
        configuration.FLUID_SERVICE_LEVEL_MAX,
        0.99,
        minimum,
        1.0
    )
    return minimum + math.random() * (maximum - minimum)
end

-- A mixture is only as good as its weakest part: adding a lower tier fluid
-- downgrades the whole fill, adding a higher tier never upgrades it. An
-- entirely drained system has no remaining fluid, so its first new fill
-- establishes the tier instead of inheriting the prior service tier.
local function applyAddedFluidTier(state, consumableKey, tier, previousLevel)
    if tier == nil then
        return
    end
    if consumableKey ~= "motorOil" and consumableKey ~= "transmissionHydraulicOil" and consumableKey ~= "coolant" then
        return
    end

    local addedTier = normalizeOilTier(tier)
    if previousLevel ~= nil and previousLevel <= 0 then
        state.tier = addedTier
        return
    end

    local currentTier = state.tier or "ORIGINAL"
    if getOilTierRank(addedTier) < getOilTierRank(currentTier) then
        state.tier = addedTier
    end
end

function M.canTopUpFluid(vehicle, consumableKey)
    local state = M.getConsumableState(vehicle, consumableKey)
    if state == nil or state.level == nil
        or M.FLUID_KEYS[consumableKey] ~= true
        or not M.isConsumableApplicable(vehicle, consumableKey) then
        return false
    end
    local maximumLevel = math.clamp(
        tonumber(ADS_Config.CONSUMABLES.FLUID_TOP_UP_MAX_LEVEL) or 0.90,
        0,
        1
    )
    return (tonumber(state.level) or 1) < maximumLevel
end

function M.topUpFluid(vehicle, consumableKey, tier)
    local state = M.getConsumableState(vehicle, consumableKey)
    if state == nil or state.level == nil or M.FLUID_KEYS[consumableKey] ~= true
        or not vehicle.isServer or not M.canTopUpFluid(vehicle, consumableKey) then
        return false
    end

    local oldLevel = sanitizeNumber(state.level, 1.0, 0.0, 1.0)
    local servicedLevel = resolveServicedFluidLevel(consumableKey)
    local addedVolume = servicedLevel - oldLevel
    if addedVolume <= 0 then
        return true
    end

    if state.quality ~= nil then
        local oldQuality = sanitizeNumber(state.quality, 1.0, 0.0, 1.0)
        -- Added fluid is fresh (quality 1.0), so the mixture is the volume
        -- weighted average over the level actually reached, not over a full
        -- tank. servicedLevel is a fraction of the capacity, exactly like
        -- oldLevel and addedVolume.
        state.quality = math.clamp(
            (oldQuality * oldLevel + addedVolume) / servicedLevel,
            0.0,
            1.0
        )
    end
    state.level = servicedLevel
    applyAddedFluidTier(state, consumableKey, tier, oldLevel)

    updateDerivedOilState(vehicle)
    M.raiseDirty(vehicle)
    return true
end

--- Liters that still fit below the MAX mark (level 1.0) of a fluid system,
--- plus its capacity and current level. Manual refills stop at MAX.
function M.getFluidRoomLiters(vehicle, consumableKey)
    local state = M.getConsumableState(vehicle, consumableKey)
    if state == nil or state.level == nil or M.FLUID_KEYS[consumableKey] ~= true
        or M.LUBRICATION_KEYS[consumableKey] == true
        or not M.isConsumableApplicable(vehicle, consumableKey) then
        return 0, 0, 1
    end

    local capacity = ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getFluidCapacity ~= nil
        and ADS_VehicleProfile.getFluidCapacity(vehicle, consumableKey)
        or 0
    capacity = sanitizeNumber(capacity, 0, 0)
    local level = sanitizeNumber(state.level, 1.0, 0.0, 1.0)

    return math.max(capacity * (1 - level), 0), capacity, level
end

--- Server: adds a volume of fresh fluid (manual refill from a canister).
--- Quality mixes by volume, the tier follows the weakest-part rule. Returns
--- the liters actually added. skipDirty lets a continuous pour batch syncs.
function M.addFluidVolume(vehicle, consumableKey, liters, tier, skipDirty)
    if vehicle == nil or not vehicle.isServer then
        return 0
    end

    local room, capacity, oldLevel = M.getFluidRoomLiters(vehicle, consumableKey)
    local addedLiters = math.min(sanitizeNumber(liters, 0, 0), room)
    if capacity <= 0 or addedLiters <= 0 then
        return 0
    end

    local state = M.getConsumableState(vehicle, consumableKey)
    local addedLevel = addedLiters / capacity
    local newLevel = math.min(oldLevel + addedLevel, 1.0)

    if state.quality ~= nil and newLevel > 0 then
        local oldQuality = sanitizeNumber(state.quality, 1.0, 0.0, 1.0)
        state.quality = math.clamp((oldQuality * oldLevel + addedLevel) / newLevel, 0.0, 1.0)
    end
    state.level = newLevel
    applyAddedFluidTier(state, consumableKey, tier, oldLevel)

    updateDerivedOilState(vehicle)
    if not skipDirty then
        M.raiseDirty(vehicle)
    end
    return addedLiters
end

function M.replaceConsumable(vehicle, consumableKey, tier)
    local state = M.getConsumableState(vehicle, consumableKey)
    if state == nil or M.REPLACEABLE_KEYS[consumableKey] ~= true
        or not vehicle.isServer then
        return false
    end

    if state.level ~= nil then
        state.level = resolveServicedFluidLevel(consumableKey)
    end
    if state.quality ~= nil then state.quality = 1.0 end
    if state.clogging ~= nil then state.clogging = 0.0 end
    if state.health ~= nil then state.health = 1.0 end
    if state.installed ~= nil then state.installed = true end
    if consumableKey == "motorOil" or consumableKey == "transmissionHydraulicOil" or consumableKey == "coolant" or consumableKey == "oilFilter" or consumableKey == "transmissionHydraulicOilFilter" or consumableKey == "airFilter" or consumableKey == "fuelFilter" or consumableKey == "battery" then
        state.tier = normalizeOilTier(tier)
    end

    local environment = g_currentMission ~= nil and g_currentMission.environment or nil
    if environment ~= nil then
        state.lastReplacementDate = {
            day = environment.currentDayInPeriod or 1,
            month = environment.currentPeriod or 1,
            year = environment.currentYear or 1
        }
    end
    local spec = vehicle.spec_AdvancedDamageSystem
    local operatingTime = tonumber(spec ~= nil and spec.realOperatingTime) or 0
    if operatingTime <= 0 and vehicle.getOperatingTime ~= nil then
        operatingTime = tonumber(vehicle:getOperatingTime()) or 0
    end
    state.lastReplacementOperatingHours = math.max(
        (operatingTime or 0) / (60 * 60 * 1000),
        0
    )

    updateDerivedOilState(vehicle)
    if consumableKey == "battery"
        and ADS_Electrical ~= nil and ADS_Electrical.rechargeBattery ~= nil then
        ADS_Electrical.rechargeBattery(vehicle)
    end
    M.raiseDirty(vehicle)
    return true
end

function M.replaceFluid(vehicle, consumableKey, tier)
    if M.FLUID_KEYS[consumableKey] ~= true then
        return false
    end
    return M.replaceConsumable(vehicle, consumableKey, tier)
end

--- Records the operating hours of the last replacement by hand, so a
--- replacement done outside the workshop still starts the replacement counter
--- of the pre-shift inspection from the right reading. A record can never lie
--- in the future: a value above the current reading is clamped to it.
function M.setReplacementHours(vehicle, consumableKey, hours)
    if vehicle == nil or REPLACEMENT_HOURS_SET[consumableKey] ~= true then
        return false
    end

    local state = M.getConsumableState(vehicle, consumableKey)
    local replacementHours = tonumber(hours)
    if state == nil or replacementHours == nil then
        return false
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    state.lastReplacementOperatingHours = math.clamp(
        replacementHours,
        0,
        getCurrentOperatingHours(vehicle, spec)
    )
    M.raiseDirty(vehicle)
    return true
end

function M.setFluidLevel(vehicle, consumableKey, level)
    local state = M.getConsumableState(vehicle, consumableKey)
    if state == nil or state.level == nil or M.FLUID_KEYS[consumableKey] ~= true then
        return false
    end

    state.level = sanitizeNumber(level, state.level, 0.0, 1.0)
    updateDerivedOilState(vehicle)
    return true
end

--- Server: drains a volume in liters; nil (or anything at or above the
--- current volume) drains the system completely. Quality and tier of the
--- remaining fluid are unchanged.
function M.drainFluid(vehicle, consumableKey, liters)
    if vehicle == nil or not vehicle.isServer
        or not M.isConsumableApplicable(vehicle, consumableKey) then
        return false
    end

    local targetLevel = 0.0
    local drainLiters = tonumber(liters)
    if drainLiters ~= nil then
        local _, capacity, level = M.getFluidRoomLiters(vehicle, consumableKey)
        if drainLiters <= 0 or level <= 0 then
            return false
        end
        if capacity > 0 then
            targetLevel = math.max(level - drainLiters / capacity, 0.0)
        end
    end

    if not M.setFluidLevel(vehicle, consumableKey, targetLevel) then
        return false
    end

    M.raiseDirty(vehicle)
    return true
end

function M.isConsumableInstalled(vehicle, consumableKey)
    local state = M.getConsumableState(vehicle, consumableKey)
    return state == nil or state.installed ~= false
end

function M.setConsumableInstalled(vehicle, consumableKey, installed)
    local state = M.getConsumableState(vehicle, consumableKey)
    if state == nil or state.installed == nil then
        return false
    end

    state.installed = installed == true
    updateDerivedOilState(vehicle)
    return true
end

function M.dismantleConsumable(vehicle, consumableKey)
    if vehicle == nil or not vehicle.isServer
        or M.DISMANTLE_KEYS[consumableKey] ~= true
        or not M.isConsumableApplicable(vehicle, consumableKey) then
        return false
    end
    if not M.setConsumableInstalled(vehicle, consumableKey, false) then
        return false
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    if consumableKey == "airFilter" then
        updateEngineAirSupplyLevel(spec)
    elseif consumableKey == "battery" and ADS_Electrical ~= nil
        and ADS_Electrical.setChargeState ~= nil then
        ADS_Electrical.setChargeState(vehicle, 0, 0)
        if ADS_Electrical.markDirty ~= nil then
            ADS_Electrical.markDirty(vehicle)
        end
    end

    M.raiseDirty(vehicle)
    return true
end

-- ----------------------------------------------------------
--                      PART TRANSFER
-- ----------------------------------------------------------

--- Size grade of a graded consumable (battery, air filter) on this vehicle.
local function getPartGrade(vehicle, consumableKey)
    if ADS_VehicleProfile == nil or ADS_VehicleProfile.getConsumableGrade == nil then
        return nil
    end
    return ADS_VehicleProfile.getConsumableGrade(vehicle, consumableKey)
end

local function normalizePartGrade(grade)
    if grade == nil then
        return nil
    end
    if ADS_VehicleProfile ~= nil and ADS_VehicleProfile.normalizeConsumableGrade ~= nil then
        return ADS_VehicleProfile.normalizeConsumableGrade(grade)
    end
    return string.upper(tostring(grade))
end

--- Localized text key of a PART_BLOCK_REASONS code.
function M.getPartBlockTextKey(reason)
    return PART_BLOCK_TEXT_KEYS[reason] or PART_BLOCK_TEXT_KEYS[M.PART_BLOCK_REASONS.NOT_APPLICABLE]
end

--- Access of the acting player. Without an explicit player the local one is
--- used (client presentation, single player). A server that cannot name the
--- player skips the check: canPlayerAccess without a player would test the
--- host's (or on a dedicated server no) farm, so server callers pass the
--- requesting player.
local function canPlayerWorkOn(vehicle, player)
    local accessHandler = g_currentMission ~= nil and g_currentMission.accessHandler or nil
    if accessHandler == nil or accessHandler.canPlayerAccess == nil then
        return true
    end
    player = player or g_localPlayer
    if player == nil then
        return true
    end
    return accessHandler:canPlayerAccess(vehicle, player) ~= false
end

--- Rules shared by installing and removing a part: no workshop order running,
--- engine stopped, ignition off, access for the acting player.
local function getPartWorkBlockReason(vehicle, player)
    -- A running workshop order owns the vehicle's parts.
    if ADS_Maintenance ~= nil and ADS_Maintenance.isUnderService ~= nil
        and vehicle.spec_AdvancedDamageSystem ~= nil and ADS_Maintenance.isUnderService(vehicle) then
        return M.PART_BLOCK_REASONS.UNDER_SERVICE
    end

    if vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() then
        return M.PART_BLOCK_REASONS.ENGINE_RUNNING
    end

    if MotorState ~= nil and vehicle.getMotorState ~= nil and vehicle:getMotorState() ~= MotorState.OFF then
        return M.PART_BLOCK_REASONS.IGNITION_ON
    end

    if not canPlayerWorkOn(vehicle, player) then
        return M.PART_BLOCK_REASONS.NO_PERMISSION
    end

    return nil
end

--- Why a part cannot be installed on this vehicle, or nil when the install is
--- allowed. The same rules run on the client (presentation) and on the
--- server (validation). player: the acting player (required on a server).
function M.getPartInstallBlockReason(vehicle, consumableKey, partState, player)
    if vehicle == nil or type(partState) ~= "table" or M.DISMANTLE_KEYS[consumableKey] ~= true
        or (partState.targetId ~= nil and partState.targetId ~= consumableKey)
        or not M.isConsumableApplicable(vehicle, consumableKey) then
        return M.PART_BLOCK_REASONS.NOT_APPLICABLE
    end

    if normalizePartGrade(partState.grade) ~= normalizePartGrade(getPartGrade(vehicle, consumableKey)) then
        return M.PART_BLOCK_REASONS.WRONG_GRADE
    end

    return getPartWorkBlockReason(vehicle, player)
end

--- Why the installed part cannot be removed, or nil when it can. Same work
--- rules as the install (engine, ignition, access); the slot must hold a part.
function M.getPartRemoveBlockReason(vehicle, consumableKey, player)
    if vehicle == nil or M.DISMANTLE_KEYS[consumableKey] ~= true
        or not M.isConsumableApplicable(vehicle, consumableKey)
        or not M.isConsumableInstalled(vehicle, consumableKey) then
        return M.PART_BLOCK_REASONS.NOT_APPLICABLE
    end

    return getPartWorkBlockReason(vehicle, player)
end

--- Snapshot of the installed part. Its size grade follows the vehicle (only
--- a matching grade can be installed), the quality tier and the condition
--- values come from the consumable state. The battery charge is taken before
--- dismantle zeroes it.
function M.extractPartState(vehicle, consumableKey)
    local state = M.getConsumableState(vehicle, consumableKey)
    if state == nil or M.DISMANTLE_KEYS[consumableKey] ~= true
        or not M.isConsumableInstalled(vehicle, consumableKey) then
        return nil
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    return {
        grade = getPartGrade(vehicle, consumableKey),
        quality = M.getStateTier(state),
        health = state.health ~= nil and sanitizeNumber(state.health, M.DEFAULTS.BATTERY_HEALTH, 0.0001, 1) or nil,
        soc = consumableKey == "battery" and math.clamp(tonumber(spec.batterySoc) or 0, 0, 1) or nil,
        clogging = state.clogging ~= nil and sanitizeNumber(state.clogging, M.DEFAULTS.CLOGGING, 0, 1) or nil
    }
end

--- Server: installs a part together with its carried state; the previously
--- installed part is simply lost ("the old one is destroyed").
--- player: the requesting player, used for the access check.
--- Returns true, or false and a PART_BLOCK_REASONS code.
function M.installPart(vehicle, consumableKey, partState, player)
    if vehicle == nil or not vehicle.isServer or M.DISMANTLE_KEYS[consumableKey] ~= true
        or type(partState) ~= "table" then
        return false, M.PART_BLOCK_REASONS.NOT_APPLICABLE
    end
    local reason = M.getPartInstallBlockReason(vehicle, consumableKey, partState, player)
    if reason ~= nil then
        return false, reason
    end

    local state = M.getConsumableState(vehicle, consumableKey)
    if state == nil or not M.replaceConsumable(vehicle, consumableKey, partState.quality) then
        return false
    end

    if state.health ~= nil and partState.health ~= nil then
        state.health = sanitizeNumber(partState.health, state.health, 0.0001, 1)
    end
    if state.clogging ~= nil and partState.clogging ~= nil then
        state.clogging = sanitizeNumber(partState.clogging, state.clogging, 0, 1)
    end

    if consumableKey == "battery" and ADS_Electrical ~= nil and ADS_Electrical.rechargeBattery ~= nil then
        -- The charge travels with the part: its state of charge on the
        -- effective capacity of the installed battery (tier and health).
        local soc = sanitizeNumber(partState.soc, ADS_Electrical.DEFAULTS.BATTERY_SOC, 0, 1)
        ADS_Electrical.rechargeBattery(vehicle, soc)
    elseif consumableKey == "airFilter" then
        updateEngineAirSupplyLevel(vehicle.spec_AdvancedDamageSystem)
    end

    M.raiseDirty(vehicle)
    if ADS_Electrical ~= nil and ADS_Electrical.markDirty ~= nil then
        ADS_Electrical.markDirty(vehicle)
    end
    return true
end

--- Server: takes the installed part out and returns its state (for the loose
--- part item); the vehicle keeps an empty slot. The same work rules as the
--- install apply (getPartRemoveBlockReason).
--- Returns the part state, or nil and a PART_BLOCK_REASONS code.
function M.removePartToState(vehicle, consumableKey, player)
    if vehicle == nil or not vehicle.isServer or M.DISMANTLE_KEYS[consumableKey] ~= true then
        return nil, M.PART_BLOCK_REASONS.NOT_APPLICABLE
    end
    local reason = M.getPartRemoveBlockReason(vehicle, consumableKey, player)
    if reason ~= nil then
        return nil, reason
    end

    local partState = M.extractPartState(vehicle, consumableKey)
    if partState == nil or not M.dismantleConsumable(vehicle, consumableKey) then
        return nil, M.PART_BLOCK_REASONS.NOT_APPLICABLE
    end
    return partState
end

--- Workshop service: the old grease is pushed out and the point is filled
--- with fresh grease of the given quality tier (default Original).
function M.lubricatePoint(vehicle, consumableKey, quality)
    local state = M.getConsumableState(vehicle, consumableKey)
    if state == nil or state.level == nil
        or M.LUBRICATION_KEYS[consumableKey] ~= true
        or not vehicle.isServer then
        return false
    end

    local tier = quality ~= nil and string.upper(tostring(quality)) or "ORIGINAL"
    local score = tonumber(M.OIL_TIERS[tier]) or GREASE_DEFAULT_SCORE

    state.level = 1.0
    state.greaseScore = score
    state.tier = getGreaseTierForScore(state.greaseScore)
    M.raiseDirty(vehicle)
    return true
end

function M.restoreEngineConsumables(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return false
    end

    spec.consumables.motorOil = createOilState()
    spec.consumables.oilFilter = createFilterState()
    spec.consumables.airFilter = createFilterState()
    spec.engineAirSupplyLevel = M.DEFAULTS.LEVEL
    updateDerivedOilState(vehicle)
    return true
end

function M.restoreTransmissionHydraulicConsumables(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return false
    end

    spec.consumables.transmissionHydraulicOil = createOilState()
    spec.consumables.transmissionHydraulicOilFilter = createFilterState()
    spec.transmissionHydraulicLubricationLevel = M.DEFAULTS.LEVEL
    return true
end

function M.restoreFuelFilter(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return false
    end

    spec.consumables.fuelFilter = createFilterState()
    return true
end

function M.restoreCoolant(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return false
    end

    spec.consumables.coolant = createCoolantState()
    return true
end

function M.restoreBattery(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return false
    end

    spec.consumables.battery = createBatteryState()
    if ADS_Electrical ~= nil and ADS_Electrical.rechargeBattery ~= nil then
        ADS_Electrical.rechargeBattery(vehicle)
    end
    return true
end

function M.restoreAfterMaintenance(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return false
    end

    spec.radiatorClogging = M.DEFAULTS.CLOGGING
    spec.airIntakeClogging = M.DEFAULTS.CLOGGING
    spec.consumables.workUnitLubrication = createLubricationState()
    spec.consumables.chassisLubrication = createLubricationState()
    spec.consumables.loaderLubrication = createLubricationState()
    spec.consumables.hitchLubrication = createLubricationState()
    M.restoreEngineConsumables(vehicle)
    M.restoreTransmissionHydraulicConsumables(vehicle)
    M.restoreFuelFilter(vehicle)
    M.restoreCoolant(vehicle)
    M.restoreBattery(vehicle)
    M.raiseDirty(vehicle)
    return true
end

function M.normalizeCloggingState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.radiatorClogging = math.clamp(tonumber(spec.radiatorClogging) or 0, 0.0, 1.0)
    spec.airIntakeClogging = math.clamp(tonumber(spec.airIntakeClogging) or 0, 0.0, 1.0)

    if vehicle.spec_washable ~= nil and vehicle.setDirtAmount ~= nil and vehicle.getDirtAmount ~= nil then
        local currentDirtAmount = math.clamp(tonumber(vehicle:getDirtAmount()) or 0, 0.0, 1.0)
        local requiredDirtAmount = math.max(spec.radiatorClogging or 0, spec.airIntakeClogging or 0)
        if requiredDirtAmount > currentDirtAmount + 0.0001 then
            vehicle:setDirtAmount(requiredDirtAmount)
        end
    end

    M.raiseDirty(vehicle)
end

function M.cancelFieldVisualInspection(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local inspection = spec ~= nil and spec.fieldInspection or nil
    if inspection == nil then
        return false
    end

    resetFieldInspectionState(inspection, false)
    if ADS_Audio ~= nil then
        ADS_Audio.stop(vehicle, "vehicle.inspection")
    end
    return true
end

function M.completeFieldVisualInspection(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local inspection = spec ~= nil and spec.fieldInspection or nil
    if inspection == nil then
        return false
    end

    resetFieldInspectionState(inspection, true)
    armPreShiftInspectionCache(inspection)
    return true
end

function M.advanceFieldVisualInspection(vehicle, dt)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local inspection = spec ~= nil and spec.fieldInspection or nil
    if inspection == nil then
        return nil, nil, false
    end

    inspection.elapsedTime = math.min(inspection.elapsedTime + dt, inspection.duration)
    return inspection.elapsedTime, inspection.duration, inspection.elapsedTime >= inspection.duration
end

function M.updatePreShiftInspectionCache(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local inspection = spec ~= nil and spec.fieldInspection or nil
    if inspection == nil or inspection.cacheValid ~= true then
        return
    end

    local isExpired = getPreShiftInspectionTimeMs()
        > (tonumber(inspection.cacheValidUntil) or 0)
    local isMotorStarted = vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted()

    if isExpired or isMotorStarted then
        inspection.cacheValid = false
        inspection.cacheValidUntil = 0
    end
end

-- ==========================================================
--                      SAVE AND LOAD
-- ==========================================================

function M.saveState(vehicle, xmlFile, key)
    local spec = vehicle.spec_AdvancedDamageSystem
    local consumables = spec.consumables
    local motorOil = consumables.motorOil
    local transmissionHydraulicOil = consumables.transmissionHydraulicOil
    local coolant = consumables.coolant
    local consumablesKey = key .. ".consumables"
    xmlFile:setValue(key .. "#radiatorClogging", math.max(spec.radiatorClogging or 0, 0))
    xmlFile:setValue(key .. "#airIntakeClogging", math.max(spec.airIntakeClogging or 0, 0))
    xmlFile:setValue(consumablesKey .. ".workUnitLubrication#level", sanitizeNumber(consumables.workUnitLubrication.level, 1.0, 0.0, 1.0))
    xmlFile:setValue(consumablesKey .. ".chassisLubrication#level", sanitizeNumber(consumables.chassisLubrication.level, 1.0, 0.0, 1.0))
    xmlFile:setValue(consumablesKey .. ".loaderLubrication#level", sanitizeNumber(consumables.loaderLubrication.level, 1.0, 0.0, 1.0))
    xmlFile:setValue(consumablesKey .. ".hitchLubrication#level", sanitizeNumber(consumables.hitchLubrication.level, 1.0, 0.0, 1.0))
    for _, consumableKey in ipairs(GREASE_SCORE_KEYS) do
        xmlFile:setValue(
            consumablesKey .. "." .. consumableKey .. "#greaseScore",
            sanitizeNumber(consumables[consumableKey].greaseScore, GREASE_DEFAULT_SCORE, 1, 3)
        )
    end
    xmlFile:setValue(consumablesKey .. ".motorOil#level", sanitizeNumber(motorOil.level, 1.0, 0.0, 1.0))
    xmlFile:setValue(consumablesKey .. ".motorOil#quality", sanitizeNumber(motorOil.quality, 1.0, 0.0, 1.0))
    xmlFile:setValue(consumablesKey .. ".motorOil#tier", motorOil.tier or "ORIGINAL")
    if xmlFile.removeProperty ~= nil then
        xmlFile:removeProperty(consumablesKey .. ".motorOil#contamination")
    end
    xmlFile:setValue(
        consumablesKey .. ".engineDeposits#level",
        sanitizeNumber(consumables.engineDeposits.level, M.DEFAULTS.DEPOSITS, 0.0, 1.0)
    )
    xmlFile:setValue(consumablesKey .. ".oilFilter#clogging", sanitizeNumber(consumables.oilFilter.clogging, 0.0, 0.0, 1.0))
    xmlFile:setValue(consumablesKey .. ".oilFilter#tier", consumables.oilFilter.tier or "ORIGINAL")
    xmlFile:setValue(
        consumablesKey .. ".transmissionHydraulicOil#level",
        sanitizeNumber(transmissionHydraulicOil.level, 1.0, 0.0, 1.0)
    )
    xmlFile:setValue(
        consumablesKey .. ".transmissionHydraulicOil#quality",
        sanitizeNumber(transmissionHydraulicOil.quality, 1.0, 0.0, 1.0)
    )
    xmlFile:setValue(
        consumablesKey .. ".transmissionHydraulicOil#tier",
        transmissionHydraulicOil.tier or "ORIGINAL"
    )
    if xmlFile.removeProperty ~= nil then
        xmlFile:removeProperty(consumablesKey .. ".transmissionHydraulicOil#contamination")
    end
    xmlFile:setValue(
        consumablesKey .. ".transmissionHydraulicOilFilter#clogging",
        sanitizeNumber(consumables.transmissionHydraulicOilFilter.clogging, 0.0, 0.0, 1.0)
    )
    xmlFile:setValue(
        consumablesKey .. ".transmissionHydraulicOilFilter#tier",
        consumables.transmissionHydraulicOilFilter.tier or "ORIGINAL"
    )
    xmlFile:setValue(consumablesKey .. ".airFilter#clogging", sanitizeNumber(consumables.airFilter.clogging, 0.0, 0.0, 1.0))
    xmlFile:setValue(consumablesKey .. ".airFilter#tier", consumables.airFilter.tier or "ORIGINAL")
    xmlFile:setValue(consumablesKey .. ".airFilter#installed", consumables.airFilter.installed ~= false)
    xmlFile:setValue(key .. "#engineAirSupplyLevel", sanitizeNumber(spec.engineAirSupplyLevel, 1.0, 0.0, 1.0))
    xmlFile:setValue(consumablesKey .. ".fuelFilter#clogging", sanitizeNumber(consumables.fuelFilter.clogging, 0.0, 0.0, 1.0))
    xmlFile:setValue(consumablesKey .. ".fuelFilter#tier", consumables.fuelFilter.tier or "ORIGINAL")
    xmlFile:setValue(consumablesKey .. ".coolant#level", sanitizeNumber(coolant.level, 1.0, 0.0, 1.0))
    xmlFile:setValue(consumablesKey .. ".coolant#quality", sanitizeNumber(coolant.quality, 1.0, 0.0, 1.0))
    xmlFile:setValue(consumablesKey .. ".coolant#tier", coolant.tier or "ORIGINAL")
    xmlFile:setValue(consumablesKey .. ".battery#health", sanitizeNumber(consumables.battery.health, 1.0, 0.0001, 1.0))
    xmlFile:setValue(consumablesKey .. ".battery#tier", consumables.battery.tier or "ORIGINAL")
    xmlFile:setValue(consumablesKey .. ".battery#installed", consumables.battery.installed ~= false)

    for _, consumableKey in ipairs(REPLACEMENT_HOURS_KEYS) do
        local replacementHours = consumables[consumableKey].lastReplacementOperatingHours
        if replacementHours ~= nil then
            xmlFile:setValue(
                consumablesKey .. "." .. consumableKey .. "#replacementHours",
                sanitizeNumber(replacementHours, 0, 0)
            )
        end
    end
end

local function loadOilQuality(xmlFile, qualityKey, legacyContaminationKey, fallback)
    local quality = sanitizeNumber(xmlFile:getValue(qualityKey, fallback), fallback, 0.0, 1.0)
    local legacyContamination = sanitizeNumber(
        xmlFile:getValue(legacyContaminationKey, 0.0),
        0.0,
        0.0,
        1.0
    )
    return math.max(quality - legacyContamination, 0.0)
end

function M.loadState(vehicle, xmlFile, key)
    local spec = vehicle.spec_AdvancedDamageSystem
    local consumables = spec.consumables
    local consumablesKey = key .. ".consumables"
    spec.radiatorClogging = math.max(xmlFile:getValue(key .. "#radiatorClogging", spec.radiatorClogging), 0)
    spec.airIntakeClogging = math.max(xmlFile:getValue(key .. "#airIntakeClogging", spec.airIntakeClogging), 0)
    consumables.workUnitLubrication.level = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".workUnitLubrication#level", M.DEFAULTS.LEVEL),
        M.DEFAULTS.LEVEL,
        0.0,
        1.0
    )
    consumables.chassisLubrication.level = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".chassisLubrication#level", M.DEFAULTS.LEVEL),
        M.DEFAULTS.LEVEL,
        0.0,
        1.0
    )
    consumables.loaderLubrication.level = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".loaderLubrication#level", M.DEFAULTS.LEVEL),
        M.DEFAULTS.LEVEL,
        0.0,
        1.0
    )
    consumables.hitchLubrication.level = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".hitchLubrication#level", M.DEFAULTS.LEVEL),
        M.DEFAULTS.LEVEL,
        0.0,
        1.0
    )
    -- Savegames from before grease qualities hold Original grease.
    for _, consumableKey in ipairs(GREASE_SCORE_KEYS) do
        local state = consumables[consumableKey]
        state.greaseScore = sanitizeNumber(
            xmlFile:getValue(consumablesKey .. "." .. consumableKey .. "#greaseScore", GREASE_DEFAULT_SCORE),
            GREASE_DEFAULT_SCORE,
            1,
            3
        )
        state.tier = getGreaseTierForScore(state.greaseScore)
    end
    consumables.motorOil.level = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".motorOil#level", consumables.motorOil.level),
        1.0,
        0.0,
        1.0
    )
    consumables.motorOil.quality = loadOilQuality(
        xmlFile,
        consumablesKey .. ".motorOil#quality",
        consumablesKey .. ".motorOil#contamination",
        consumables.motorOil.quality
    )
    consumables.motorOil.tier = normalizeOilTier(
        xmlFile:getValue(consumablesKey .. ".motorOil#tier", consumables.motorOil.tier)
    )
    consumables.engineDeposits.level = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".engineDeposits#level", M.DEFAULTS.DEPOSITS),
        M.DEFAULTS.DEPOSITS,
        0.0,
        1.0
    )
    consumables.oilFilter.clogging = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".oilFilter#clogging", consumables.oilFilter.clogging),
        0.0,
        0.0,
        1.0
    )
    consumables.oilFilter.tier = normalizeOilTier(
        xmlFile:getValue(consumablesKey .. ".oilFilter#tier", consumables.oilFilter.tier)
    )
    consumables.transmissionHydraulicOil.level = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".transmissionHydraulicOil#level", consumables.transmissionHydraulicOil.level),
        1.0,
        0.0,
        1.0
    )
    consumables.transmissionHydraulicOil.quality = loadOilQuality(
        xmlFile,
        consumablesKey .. ".transmissionHydraulicOil#quality",
        consumablesKey .. ".transmissionHydraulicOil#contamination",
        consumables.transmissionHydraulicOil.quality
    )
    consumables.transmissionHydraulicOil.tier = normalizeOilTier(
        xmlFile:getValue(
            consumablesKey .. ".transmissionHydraulicOil#tier",
            consumables.transmissionHydraulicOil.tier
        )
    )
    consumables.transmissionHydraulicOilFilter.clogging = sanitizeNumber(
        xmlFile:getValue(
            consumablesKey .. ".transmissionHydraulicOilFilter#clogging",
            consumables.transmissionHydraulicOilFilter.clogging
        ),
        0.0,
        0.0,
        1.0
    )
    consumables.transmissionHydraulicOilFilter.tier = normalizeOilTier(
        xmlFile:getValue(
            consumablesKey .. ".transmissionHydraulicOilFilter#tier",
            consumables.transmissionHydraulicOilFilter.tier
        )
    )
    consumables.airFilter.clogging = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".airFilter#clogging", consumables.airFilter.clogging),
        0.0,
        0.0,
        1.0
    )
    consumables.airFilter.tier = normalizeOilTier(
        xmlFile:getValue(consumablesKey .. ".airFilter#tier", consumables.airFilter.tier)
    )
    consumables.airFilter.installed = xmlFile:getValue(
        consumablesKey .. ".airFilter#installed",
        true
    ) ~= false
    local derivedAirSupplyLevel = 1.0 - math.max(spec.airIntakeClogging, consumables.airFilter.clogging)
    spec.engineAirSupplyLevel = sanitizeNumber(
        xmlFile:getValue(key .. "#engineAirSupplyLevel", derivedAirSupplyLevel),
        derivedAirSupplyLevel,
        0.0,
        1.0
    )
    consumables.fuelFilter.clogging = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".fuelFilter#clogging", consumables.fuelFilter.clogging),
        0.0,
        0.0,
        1.0
    )
    consumables.fuelFilter.tier = normalizeOilTier(
        xmlFile:getValue(consumablesKey .. ".fuelFilter#tier", consumables.fuelFilter.tier)
    )
    consumables.coolant.level = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".coolant#level", consumables.coolant.level),
        M.DEFAULTS.LEVEL,
        0.0,
        1.0
    )
    consumables.coolant.quality = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".coolant#quality", consumables.coolant.quality),
        M.DEFAULTS.LEVEL,
        0.0,
        1.0
    )
    consumables.coolant.tier = normalizeOilTier(
        xmlFile:getValue(
            consumablesKey .. ".coolant#tier",
            consumables.coolant.tier
        )
    )
    consumables.battery.health = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".battery#health", consumables.battery.health),
        M.DEFAULTS.BATTERY_HEALTH,
        0.0001,
        1.0
    )
    consumables.battery.tier = normalizeOilTier(
        xmlFile:getValue(
            consumablesKey .. ".battery#tier",
            consumables.battery.tier
        )
    )
    consumables.battery.installed = xmlFile:getValue(
        consumablesKey .. ".battery#installed",
        true
    ) ~= false

    for _, consumableKey in ipairs(REPLACEMENT_HOURS_KEYS) do
        local replacementHours = tonumber(
            xmlFile:getValue(consumablesKey .. "." .. consumableKey .. "#replacementHours")
        )
        if replacementHours ~= nil then
            consumables[consumableKey].lastReplacementOperatingHours = math.max(replacementHours, 0)
        end
    end
    repairZeroReplacementHours(vehicle)
    M.normalizeState(vehicle)
end

-- ==========================================================
--                   NETWORK SYNCHRONIZATION
-- ==========================================================

-- ----------------------------------------------------------
--                       INITIAL STREAM
-- ----------------------------------------------------------

function M.writeStream(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    local consumables = spec.consumables
    local motorOil = consumables.motorOil
    local transmissionHydraulicOil = consumables.transmissionHydraulicOil
    local coolant = consumables.coolant
    streamWriteFloat32(streamId, sanitizeNumber(spec.radiatorClogging, 0, 0))
    streamWriteFloat32(streamId, sanitizeNumber(spec.airIntakeClogging, 0, 0))
    streamWriteFloat32(streamId, sanitizeNumber(consumables.workUnitLubrication.level, 1.0, 0.0, 1.0))
    streamWriteFloat32(streamId, sanitizeNumber(consumables.chassisLubrication.level, 1.0, 0.0, 1.0))
    streamWriteFloat32(streamId, sanitizeNumber(consumables.loaderLubrication.level, 1.0, 0.0, 1.0))
    streamWriteFloat32(streamId, sanitizeNumber(consumables.hitchLubrication.level, 1.0, 0.0, 1.0))
    for _, consumableKey in ipairs(GREASE_SCORE_KEYS) do
        streamWriteFloat32(streamId, sanitizeNumber(consumables[consumableKey].greaseScore, GREASE_DEFAULT_SCORE, 1, 3))
    end
    streamWriteFloat32(streamId, sanitizeNumber(motorOil.level, 1.0, 0.0, 1.0))
    streamWriteFloat32(streamId, sanitizeNumber(motorOil.quality, 1.0, 0.0, 1.0))
    streamWriteUInt8(streamId, M.OIL_TIERS[motorOil.tier or "ORIGINAL"] or 2)
    streamWriteFloat32(streamId, sanitizeNumber(consumables.engineDeposits.level, 0.0, 0.0, 1.0))
    streamWriteFloat32(streamId, sanitizeNumber(consumables.oilFilter.clogging, 0.0, 0.0, 1.0))
    streamWriteUInt8(streamId, M.OIL_TIERS[consumables.oilFilter.tier or "ORIGINAL"] or 2)
    streamWriteFloat32(streamId, sanitizeNumber(consumables.airFilter.clogging, 0.0, 0.0, 1.0))
    streamWriteUInt8(streamId, M.OIL_TIERS[consumables.airFilter.tier or "ORIGINAL"] or 2)
    streamWriteFloat32(streamId, sanitizeNumber(spec.engineAirSupplyLevel, 1.0, 0.0, 1.0))
    streamWriteFloat32(streamId, sanitizeNumber(transmissionHydraulicOil.level, 1.0, 0.0, 1.0))
    streamWriteFloat32(streamId, sanitizeNumber(transmissionHydraulicOil.quality, 1.0, 0.0, 1.0))
    streamWriteUInt8(streamId, M.OIL_TIERS[transmissionHydraulicOil.tier or "ORIGINAL"] or 2)
    streamWriteFloat32(streamId, sanitizeNumber(consumables.transmissionHydraulicOilFilter.clogging, 0.0, 0.0, 1.0))
    streamWriteUInt8(streamId, M.OIL_TIERS[consumables.transmissionHydraulicOilFilter.tier or "ORIGINAL"] or 2)
    streamWriteFloat32(streamId, sanitizeNumber(consumables.fuelFilter.clogging, 0.0, 0.0, 1.0))
    streamWriteUInt8(streamId, M.OIL_TIERS[consumables.fuelFilter.tier or "ORIGINAL"] or 2)
    streamWriteFloat32(streamId, sanitizeNumber(consumables.battery.health, 1.0, 0.0001, 1.0))
    streamWriteUInt8(streamId, M.OIL_TIERS[consumables.battery.tier or "ORIGINAL"] or 2)
    streamWriteFloat32(streamId, sanitizeNumber(coolant.level, 1.0, 0.0, 1.0))
    streamWriteFloat32(streamId, sanitizeNumber(coolant.quality, 1.0, 0.0, 1.0))
    streamWriteUInt8(streamId, M.OIL_TIERS[coolant.tier or "ORIGINAL"] or 2)
    streamWriteBool(streamId, consumables.airFilter.installed ~= false)
    streamWriteBool(streamId, consumables.battery.installed ~= false)
    for _, consumableKey in ipairs(REPLACEMENT_HOURS_KEYS) do
        streamWriteFloat32(
            streamId,
            sanitizeNumber(consumables[consumableKey].lastReplacementOperatingHours, -1, -1)
        )
    end
end

function M.readStream(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    local consumables = spec.consumables
    spec.radiatorClogging = sanitizeNumber(streamReadFloat32(streamId), 0, 0)
    spec.airIntakeClogging = sanitizeNumber(streamReadFloat32(streamId), 0, 0)
    consumables.workUnitLubrication.level = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    consumables.chassisLubrication.level = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    consumables.loaderLubrication.level = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    consumables.hitchLubrication.level = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    for _, consumableKey in ipairs(GREASE_SCORE_KEYS) do
        local state = consumables[consumableKey]
        state.greaseScore = sanitizeNumber(streamReadFloat32(streamId), GREASE_DEFAULT_SCORE, 1, 3)
        state.tier = getGreaseTierForScore(state.greaseScore)
    end
    consumables.motorOil.level = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    consumables.motorOil.quality = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    local tierIndex = streamReadUInt8(streamId)
    consumables.motorOil.tier = M.OIL_TIERS[tierIndex] or "ORIGINAL"
    consumables.engineDeposits.level = sanitizeNumber(streamReadFloat32(streamId), 0.0, 0.0, 1.0)
    consumables.oilFilter.clogging = sanitizeNumber(streamReadFloat32(streamId), 0.0, 0.0, 1.0)
    local oilFilterTierIndex = streamReadUInt8(streamId)
    consumables.oilFilter.tier = M.OIL_TIERS[oilFilterTierIndex] or "ORIGINAL"
    consumables.airFilter.clogging = sanitizeNumber(streamReadFloat32(streamId), 0.0, 0.0, 1.0)
    local airFilterTierIndex = streamReadUInt8(streamId)
    consumables.airFilter.tier = M.OIL_TIERS[airFilterTierIndex] or "ORIGINAL"
    spec.engineAirSupplyLevel = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    consumables.transmissionHydraulicOil.level = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    consumables.transmissionHydraulicOil.quality = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    local transmissionTierIndex = streamReadUInt8(streamId)
    consumables.transmissionHydraulicOil.tier = M.OIL_TIERS[transmissionTierIndex] or "ORIGINAL"
    consumables.transmissionHydraulicOilFilter.clogging = sanitizeNumber(streamReadFloat32(streamId), 0.0, 0.0, 1.0)
    local transmissionOilFilterTierIndex = streamReadUInt8(streamId)
    consumables.transmissionHydraulicOilFilter.tier = M.OIL_TIERS[transmissionOilFilterTierIndex] or "ORIGINAL"
    consumables.fuelFilter.clogging = sanitizeNumber(streamReadFloat32(streamId), 0.0, 0.0, 1.0)
    local fuelFilterTierIndex = streamReadUInt8(streamId)
    consumables.fuelFilter.tier = M.OIL_TIERS[fuelFilterTierIndex] or "ORIGINAL"
    consumables.battery.health = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0001, 1.0)
    local batteryTierIndex = streamReadUInt8(streamId)
    consumables.battery.tier = M.OIL_TIERS[batteryTierIndex] or "ORIGINAL"
    consumables.coolant.level = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    consumables.coolant.quality = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    local coolantTierIndex = streamReadUInt8(streamId)
    consumables.coolant.tier = M.OIL_TIERS[coolantTierIndex] or "ORIGINAL"
    consumables.airFilter.installed = streamReadBool(streamId) ~= false
    consumables.battery.installed = streamReadBool(streamId) ~= false
    for _, consumableKey in ipairs(REPLACEMENT_HOURS_KEYS) do
        local replacementHours = streamReadFloat32(streamId)
        consumables[consumableKey].lastReplacementOperatingHours = replacementHours >= 0
            and replacementHours
            or nil
    end
    updateDerivedOilState(vehicle)
end

-- ----------------------------------------------------------
--                       UPDATE STREAM
-- ----------------------------------------------------------

function M.writeUpdateStream(vehicle, streamId, dirtyMask)
    local spec = vehicle.spec_AdvancedDamageSystem
    if streamWriteBool(streamId, bitAND(dirtyMask, spec.adsDirtyFlag_consumables) ~= 0) then
        M.writeStream(vehicle, streamId)
    end
end

function M.readUpdateStream(vehicle, streamId)
    if streamReadBool(streamId) then
        M.readStream(vehicle, streamId)
    end
end

function M.refreshDerivedOilState(vehicle)
    updateDerivedOilState(vehicle)
end

-- ==========================================================
--                       DIRTY TRACKING
-- ==========================================================

function M.initializeSyncState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local consumables = spec.consumables
    local motorOil = consumables.motorOil
    local transmissionHydraulicOil = consumables.transmissionHydraulicOil
    local coolant = consumables.coolant
    local syncState = consumables._lastSync or {}
    consumables._lastSync = syncState
    syncState.radiatorClogging = spec.radiatorClogging
    syncState.airIntakeClogging = spec.airIntakeClogging
    syncState.workUnitLubricationLevel = consumables.workUnitLubrication.level
    syncState.chassisLubricationLevel = consumables.chassisLubrication.level
    syncState.loaderLubricationLevel = consumables.loaderLubrication.level
    syncState.hitchLubricationLevel = consumables.hitchLubrication.level
    for _, consumableKey in ipairs(GREASE_SCORE_KEYS) do
        syncState[consumableKey .. "GreaseScore"] = consumables[consumableKey].greaseScore
    end
    syncState.motorOilLevel = motorOil.level
    syncState.motorOilQuality = motorOil.quality
    syncState.motorOilTier = motorOil.tier or "ORIGINAL"
    syncState.engineDepositLevel = consumables.engineDeposits.level
    syncState.oilFilterClogging = consumables.oilFilter.clogging
    syncState.oilFilterTier = consumables.oilFilter.tier or "ORIGINAL"
    syncState.airFilterClogging = consumables.airFilter.clogging
    syncState.airFilterTier = consumables.airFilter.tier or "ORIGINAL"
    syncState.airFilterInstalled = consumables.airFilter.installed ~= false
    syncState.engineAirSupplyLevel = spec.engineAirSupplyLevel
    syncState.transmissionHydraulicOilLevel = transmissionHydraulicOil.level
    syncState.transmissionHydraulicOilQuality = transmissionHydraulicOil.quality
    syncState.transmissionHydraulicOilTier = transmissionHydraulicOil.tier or "ORIGINAL"
    syncState.transmissionHydraulicOilFilterClogging = consumables.transmissionHydraulicOilFilter.clogging
    syncState.transmissionHydraulicOilFilterTier = consumables.transmissionHydraulicOilFilter.tier or "ORIGINAL"
    syncState.fuelFilterClogging = consumables.fuelFilter.clogging
    syncState.fuelFilterTier = consumables.fuelFilter.tier or "ORIGINAL"
    syncState.batteryHealth = consumables.battery.health
    syncState.batteryTier = consumables.battery.tier or "ORIGINAL"
    syncState.batteryInstalled = consumables.battery.installed ~= false
    syncState.coolantLevel = coolant.level
    syncState.coolantQuality = coolant.quality
    syncState.coolantTier = coolant.tier or "ORIGINAL"
    for _, consumableKey in ipairs(REPLACEMENT_HOURS_KEYS) do
        syncState[consumableKey .. "ReplacementHours"] = consumables[consumableKey]
            .lastReplacementOperatingHours
    end
end

function M.raiseDirty(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if not canRaiseDirtyFlag(vehicle, spec) then
        return false
    end

    vehicle:raiseDirtyFlags(spec.adsDirtyFlag_consumables)
    M.initializeSyncState(vehicle)
    return true
end

local function greaseScoresChanged(syncState, consumables)
    for _, consumableKey in ipairs(GREASE_SCORE_KEYS) do
        if syncFloatChanged(
            syncState[consumableKey .. "GreaseScore"],
            consumables[consumableKey].greaseScore,
            M.SYNC_EPSILON
        ) then
            return true
        end
    end
    return false
end

function M.markDirty(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if not canRaiseDirtyFlag(vehicle, spec) then
        return false
    end

    local consumables = spec.consumables
    local motorOil = consumables.motorOil
    local transmissionHydraulicOil = consumables.transmissionHydraulicOil
    local coolant = consumables.coolant
    local syncState = consumables._lastSync or {}
    if syncFloatChanged(syncState.radiatorClogging, spec.radiatorClogging, M.SYNC_EPSILON)
        or greaseScoresChanged(syncState, consumables)
        or syncFloatChanged(
            syncState.airIntakeClogging,
            spec.airIntakeClogging,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            syncState.workUnitLubricationLevel,
            consumables.workUnitLubrication.level,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            syncState.chassisLubricationLevel,
            consumables.chassisLubrication.level,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            syncState.loaderLubricationLevel,
            consumables.loaderLubrication.level,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            syncState.hitchLubricationLevel,
            consumables.hitchLubrication.level,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(syncState.motorOilLevel, motorOil.level, M.SYNC_EPSILON)
        or syncFloatChanged(syncState.motorOilQuality, motorOil.quality, M.SYNC_EPSILON)
        or syncState.motorOilTier ~= motorOil.tier
        or syncFloatChanged(
            syncState.engineDepositLevel,
            consumables.engineDeposits.level,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            syncState.oilFilterClogging,
            consumables.oilFilter.clogging,
            M.SYNC_EPSILON
        )
        or syncState.oilFilterTier ~= consumables.oilFilter.tier
        or syncFloatChanged(
            syncState.airFilterClogging,
            consumables.airFilter.clogging,
            M.SYNC_EPSILON
        )
        or syncState.airFilterTier ~= consumables.airFilter.tier
        or syncState.airFilterInstalled ~= (consumables.airFilter.installed ~= false)
        or syncFloatChanged(
            syncState.engineAirSupplyLevel,
            spec.engineAirSupplyLevel,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            syncState.transmissionHydraulicOilLevel,
            transmissionHydraulicOil.level,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            syncState.transmissionHydraulicOilQuality,
            transmissionHydraulicOil.quality,
            M.SYNC_EPSILON
        )
        or syncState.transmissionHydraulicOilTier ~= transmissionHydraulicOil.tier
        or syncFloatChanged(
            syncState.transmissionHydraulicOilFilterClogging,
            consumables.transmissionHydraulicOilFilter.clogging,
            M.SYNC_EPSILON
        )
        or syncState.transmissionHydraulicOilFilterTier ~= consumables.transmissionHydraulicOilFilter.tier
        or syncFloatChanged(
            syncState.fuelFilterClogging,
            consumables.fuelFilter.clogging,
            M.SYNC_EPSILON
        )
        or syncState.fuelFilterTier ~= consumables.fuelFilter.tier
        or syncFloatChanged(
            syncState.batteryHealth,
            consumables.battery.health,
            M.SYNC_EPSILON
        )
        or syncState.batteryTier ~= consumables.battery.tier
        or syncState.batteryInstalled ~= (consumables.battery.installed ~= false)
        or syncFloatChanged(
            syncState.coolantLevel,
            coolant.level,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            syncState.coolantQuality,
            coolant.quality,
            M.SYNC_EPSILON
        )
        or syncState.coolantTier ~= coolant.tier then
        return M.raiseDirty(vehicle)
    end

    for _, consumableKey in ipairs(REPLACEMENT_HOURS_KEYS) do
        if syncReplacementHoursChanged(
            syncState[consumableKey .. "ReplacementHours"],
            consumables[consumableKey].lastReplacementOperatingHours
        ) then
            return M.raiseDirty(vehicle)
        end
    end

    return false
end

-- ==========================================================
--                         ENGINE
-- ==========================================================

local function resolveEffectRateMultiplier(vehicle, effectId, maximumMultiplier)
    local effect = ADS_VehiclePerformance ~= nil
        and ADS_VehiclePerformance.resolveEffect ~= nil
        and ADS_VehiclePerformance.resolveEffect(vehicle, effectId)
        or nil
    local value = sanitizeNumber(effect ~= nil and effect.value, 0.0, 0.0, 1.0)
    local maximum = math.max(tonumber(maximumMultiplier) or 1.0, 1.0)
    return 1.0 + (maximum - 1.0) * value
end

local function updateEngineDepositState(vehicle, spec, motorLoad, speed, dt)
    local C = ADS_Config.CONSUMABLES.ENGINE_DEPOSITS
    local missingFilterConfig = ADS_Config.CONSUMABLES.MISSING_AIR_FILTER or {}
    local depositRateMultiplier = resolveEffectRateMultiplier(
        vehicle,
        "ENGINE_DEPOSIT_RATE_MODIFIER",
        missingFilterConfig.ENGINE_DEPOSIT_RATE_MULTIPLIER
    )
    local deposits = spec.consumables.engineDeposits
    local maximumLevel = sanitizeNumber(C.MAXIMUM_LEVEL, 1.0, 0.0001, 1.0)
    local fullAccumulationSeconds = sanitizeNumber(C.FULL_ACCUMULATION_SECONDS, 30 * 60, 0.001)
    local currentLevel = sanitizeNumber(deposits.level, M.DEFAULTS.DEPOSITS, 0.0, maximumLevel)
    local previousLevel = currentLevel
    local equivalentProgress = math.sqrt(currentLevel / maximumLevel)
    local dtSeconds = math.max(sanitizeNumber(dt, 0), 0) / 1000
    local idleSpeedThreshold = sanitizeNumber(C.IDLE_SPEED_THRESHOLD, 0.5, 0)
    local idleLoadThreshold = sanitizeNumber(C.IDLE_LOAD_THRESHOLD, 0.3, 0)
    local isIdling = math.abs(sanitizeNumber(speed, 0)) <= idleSpeedThreshold
        and sanitizeNumber(motorLoad, 0, 0) <= idleLoadThreshold
    local mode
    local equivalentRate

    if isIdling then
        mode = "accumulation"
        equivalentRate = sanitizeNumber(C.ACCUMULATION_RATE, 1.0, 0) * depositRateMultiplier
    elseif motorLoad >= sanitizeNumber(C.BURN_OFF_LOAD_THRESHOLD, 0.6, 0) then
        mode = "burnOff"
        equivalentRate = -sanitizeNumber(C.BURN_OFF_RECOVERY_RATE, 2.0, 0)
    else
        mode = "passiveRecovery"
        equivalentRate = -sanitizeNumber(C.PASSIVE_RECOVERY_RATE, 0.25, 0)
    end

    equivalentProgress = math.clamp(
        equivalentProgress + dtSeconds * equivalentRate / fullAccumulationSeconds,
        0,
        1
    )
    deposits.level = maximumLevel * equivalentProgress * equivalentProgress

    local dbg = spec.debugData.engineConsumables
    dbg.engineDepositLevel = deposits.level
    dbg.engineDepositMode = mode
    dbg.engineDepositEquivalentSeconds = equivalentProgress * fullAccumulationSeconds
    dbg.engineDepositEquivalentRate = equivalentRate
    dbg.engineDepositRateMultiplier = depositRateMultiplier
    dbg.engineDepositDeltaPerSecond = dtSeconds > 0 and (deposits.level - previousLevel) / dtSeconds or 0
    dbg.engineDepositIsIdling = isIdling
end

local function updateMotorLubState(vehicle, spec, motorLoad, motorTemp, dtMultiplier)
    local C = ADS_Config.CONSUMABLES
    local motorOil = spec.consumables.motorOil
    local oilFilter = spec.consumables.oilFilter
    spec.debugData = spec.debugData or {}
    spec.debugData.engineConsumables = spec.debugData.engineConsumables or {}

    local oilTierName = normalizeOilTier(motorOil.tier)
    local tiersConfig = C.MOTOR_OIL_TIERS or {}
    local tierConfig = tiersConfig[oilTierName] or tiersConfig.ORIGINAL or {}
    local overheatThreshold = sanitizeNumber(tierConfig.OVERHEAT_THRESHOLD, C.MOTOR_OIL_OVERHEAT_THRESHOLD or 95, 50, 150)
    local tierBurnMultiplier = sanitizeNumber(tierConfig.BURN_RATE_MULTIPLIER, 1.0, 0.1, 5.0)
    local tierQualityMultiplier = sanitizeNumber(tierConfig.QUALITY_DEGRADATION_MULTIPLIER, 1.0, 0.1, 5.0)

    local oilFilterTierName = normalizeOilTier(oilFilter.tier)
    local filterTiersConfig = C.OIL_FILTER_TIERS or {}
    local filterTierConfig = filterTiersConfig[oilFilterTierName] or filterTiersConfig.ORIGINAL or {}
    local tierCloggingMultiplier = sanitizeNumber(filterTierConfig.CLOGGING_RATE_MULTIPLIER, 1.0, 0.1, 5.0)

    local motorLoadFactor = ADS_Utils.calculateQuadraticMultiplier(motorLoad, C.MOTOR_OIL_OVERLOAD_THRESHOLD, false, 1.05)
    local motorTempFactor = ADS_Utils.calculateQuadraticMultiplier(motorTemp, overheatThreshold, false, 120)

    local loadInfluence = motorLoadFactor * (C.MOTOR_OIL_OVERLOAD_FACTOR or 0)
    local tempInfluence = motorTempFactor * (C.MOTOR_OIL_OVERHEAT_FACTOR or 0)
    local wearMultiplier = 1 + loadInfluence + tempInfluence
    local engineDepositLevel = sanitizeNumber(spec.consumables.engineDeposits.level, 0.0, 0.0, 1.0)
    local depositQualityDegradationInfluence = engineDepositLevel * sanitizeNumber(
        C.ENGINE_DEPOSITS.MOTOR_OIL_CONTAMINATION_QUALITY_DEGRADATION_MAXIMUM_INCREASE,
        1.0,
        0
    )
    local contaminantLoadMultiplier = 1 + depositQualityDegradationInfluence
    local oilConsumptionEffect = ADS_VehiclePerformance ~= nil
        and ADS_VehiclePerformance.resolveEffect ~= nil
        and ADS_VehiclePerformance.resolveEffect(vehicle, "MOTOR_OIL_CONSUMPTION_MODIFIER")
        or nil
    local oilConsumptionMultiplier = 1 + sanitizeNumber(
        oilConsumptionEffect ~= nil and oilConsumptionEffect.value,
        0,
        0,
        10
    )
    local missingFilterConfig = C.MISSING_AIR_FILTER or {}
    local oilContaminationMultiplier = resolveEffectRateMultiplier(
        vehicle,
        "OIL_CONTAMINATION_RATE_MODIFIER",
        missingFilterConfig.MOTOR_OIL_CONTAMINATION_RATE_MULTIPLIER
    )

    local levelToReduce = C.MOTOR_OIL_BURN_RATE
        * tierBurnMultiplier
        * wearMultiplier
        * oilConsumptionMultiplier
        * dtMultiplier
    local baseQualityToReduce = C.MOTOR_OIL_QUALITY_DEGRADATION_RATE
        * tierQualityMultiplier
        * wearMultiplier
        * dtMultiplier
    local generatedQualityLoss = C.MOTOR_OIL_CONTAMINATION_QUALITY_DEGRADATION_RATE
        * tierQualityMultiplier
        * wearMultiplier
        * contaminantLoadMultiplier
        * oilContaminationMultiplier
        * dtMultiplier
    local capturedContamination = generatedQualityLoss
        * math.min(1 - oilFilter.clogging, 0.9)
    local filterCloggingToAdd = capturedContamination * tierCloggingMultiplier
    local unfilteredQualityToReduce = generatedQualityLoss - capturedContamination
    local qualityToReduce = baseQualityToReduce + unfilteredQualityToReduce

    motorOil.level = math.max(motorOil.level - levelToReduce, 0.0)
    motorOil.quality = math.max(motorOil.quality - qualityToReduce, 0.0)
    oilFilter.clogging = math.min(oilFilter.clogging + filterCloggingToAdd, 1.0)

    local _, levelState, qualityState = calculateMotorOilLubricationLevel(motorOil)
    updateDerivedOilState(vehicle)

    local dbg = spec.debugData.engineConsumables
    dbg.motorLoad = motorLoad
    dbg.motorTemp = motorTemp
    dbg.dtMultiplier = dtMultiplier
    dbg.motorOilTier = oilTierName
    dbg.oilFilterTier = oilFilterTierName
    dbg.overheatThreshold = overheatThreshold
    dbg.tierBurnMultiplier = tierBurnMultiplier
    dbg.tierQualityMultiplier = tierQualityMultiplier
    dbg.oilFilterTierCloggingMultiplier = tierCloggingMultiplier
    dbg.motorLoadFactor = motorLoadFactor
    dbg.motorTempFactor = motorTempFactor
    dbg.loadInfluence = loadInfluence
    dbg.tempInfluence = tempInfluence
    dbg.wearMultiplier = wearMultiplier
    dbg.engineDepositLevel = engineDepositLevel
    dbg.depositQualityDegradationInfluence = depositQualityDegradationInfluence
    dbg.contaminantLoadMultiplier = contaminantLoadMultiplier
    dbg.oilConsumptionMultiplier = oilConsumptionMultiplier
    dbg.oilContaminationMultiplier = oilContaminationMultiplier
    dbg.levelToReduce = levelToReduce
    dbg.baseQualityToReduce = baseQualityToReduce
    dbg.qualityToReduce = qualityToReduce
    dbg.generatedQualityLoss = generatedQualityLoss
    dbg.unfilteredQualityToReduce = unfilteredQualityToReduce
    dbg.filterCloggingToAdd = filterCloggingToAdd
    dbg.levelToReducePerInterval = dtMultiplier > 0 and levelToReduce / dtMultiplier or 0
    dbg.baseQualityToReducePerInterval = dtMultiplier > 0 and baseQualityToReduce / dtMultiplier or 0
    dbg.qualityToReducePerInterval = dtMultiplier > 0 and qualityToReduce / dtMultiplier or 0
    dbg.generatedQualityLossPerInterval = dtMultiplier > 0
        and generatedQualityLoss / dtMultiplier or 0
    dbg.unfilteredQualityToReducePerInterval = dtMultiplier > 0
        and unfilteredQualityToReduce / dtMultiplier or 0
    dbg.filterCloggingToAddPerInterval = dtMultiplier > 0
        and filterCloggingToAdd / dtMultiplier or 0
    dbg.engineLubricationLevel = spec.engineLubricationLevel
    dbg.motorOilLevelState = levelState
    dbg.motorOilQualityState = qualityState
    dbg.motorOilLevel = motorOil.level
    dbg.motorOilQuality = motorOil.quality
    dbg.oilFilterClogging = oilFilter.clogging
end

local function updateAirSupplyState(vehicle, spec, speed, dtMultiplier)
    local C = ADS_Config.CONSUMABLES
    local safeDtMultiplier = math.max(tonumber(dtMultiplier) or 0, 0)
    local safeSpeed = math.max(tonumber(speed) or 0, 0)
    local airIntakeClogging = math.clamp(tonumber(spec.airIntakeClogging) or 0, 0.0, 1.0)
    local airFilter = spec.consumables.airFilter
    local airFilterInstalled = airFilter.installed ~= false
    local airFilterClogging = math.clamp(tonumber(airFilter.clogging) or 0, 0.0, 1.0)
    local dirtLevel = math.clamp(tonumber(vehicle.getDirtAmount ~= nil and vehicle:getDirtAmount() or 0) or 0, 0.0, 1.0)
    local isOnField = vehicle.getIsOnField ~= nil and vehicle:getIsOnField() or false
    local hasDust = isOnField and spec.isImplementLowered and safeSpeed > 0.1
    local hasDebris = spec.isHarvesting == true

    spec.debugData = spec.debugData or {}
    spec.debugData.airIntake = spec.debugData.airIntake or {}
    spec.debugData.airFilter = spec.debugData.airFilter or {}

    if not AdvancedDamageSystem.getVehicleCapability(vehicle, "requiresBlowOut") then
        airIntakeClogging = 0.0
    else
        local washableSpec = vehicle.spec_washable
        local weather = g_currentMission ~= nil and g_currentMission.environment ~= nil and g_currentMission.environment.weather or nil
        local wetness = math.clamp(tonumber(weather ~= nil and weather:getGroundWetness() or 0) or 0, 0.0, 1.0)
        local fieldFactor = isOnField and (tonumber(washableSpec ~= nil and washableSpec.fieldMultiplier or nil) or 2.0) or 1.0
        local dustFactor = hasDust and 2.0 or 0.0
        local debrisFactor = hasDebris and 1.0 or 0.0
        local totalMultiplier = (1.0 - wetness) * (fieldFactor + dustFactor + debrisFactor)
        local intakeCloggingToAdd = (C.AIR_INTAKE_CLOGGING_RATE or 0) * totalMultiplier * safeDtMultiplier

        if safeSpeed > 0.5 and airIntakeClogging < dirtLevel then
            airIntakeClogging = math.min(airIntakeClogging + intakeCloggingToAdd, dirtLevel)
        elseif airIntakeClogging > dirtLevel then
            airIntakeClogging = dirtLevel
        end

        local intakeDbg = spec.debugData.airIntake
        intakeDbg.fieldFactor = fieldFactor
        intakeDbg.dustFactor = dustFactor
        intakeDbg.debrisFactor = debrisFactor
        intakeDbg.wetness = wetness
        intakeDbg.wetnessFactor = 1.0 - wetness
        intakeDbg.baseWetnessFactor = 1.0 - wetness
        intakeDbg.isOnField = isOnField
        intakeDbg.hasDust = hasDust
        intakeDbg.hasDebris = hasDebris
        intakeDbg.totalMultiplier = totalMultiplier
        intakeDbg.cloggingToAdd = intakeCloggingToAdd
        intakeDbg.cloggingToAddPerInterval = safeDtMultiplier > 0 and intakeCloggingToAdd / safeDtMultiplier or 0
    end

    local airFilterTierName = normalizeOilTier(airFilter.tier)
    local tiersConfig = C.AIR_FILTER_TIERS or {}
    local tierConfig = tiersConfig[airFilterTierName] or tiersConfig.ORIGINAL or {}
    local tierCloggingMultiplier = sanitizeNumber(tierConfig.CLOGGING_RATE_MULTIPLIER, 1.0, 0.1, 5.0)

    local filterMultiplier = (1.0 + (hasDust and 1.0 or 0.0) + (hasDebris and 1.0 or 0.0)) * tierCloggingMultiplier
    local filterCloggingToAdd = (C.AIR_FILTER_CLOGGING_RATE or 0) * filterMultiplier * safeDtMultiplier

    if airFilterInstalled then
        airFilterClogging = math.min(airFilterClogging + filterCloggingToAdd, 1.0)
        airFilter.clogging = airFilterClogging
    else
        filterCloggingToAdd = 0
    end
    spec.airIntakeClogging = airIntakeClogging
    updateEngineAirSupplyLevel(spec)

    local filterDbg = spec.debugData.airFilter
    filterDbg.airFilterTier = airFilterTierName
    filterDbg.tierCloggingMultiplier = tierCloggingMultiplier
    filterDbg.isOnField = isOnField
    filterDbg.hasDust = hasDust
    filterDbg.hasDebris = hasDebris
    filterDbg.totalMultiplier = filterMultiplier
    filterDbg.cloggingToAdd = filterCloggingToAdd
    filterDbg.cloggingToAddPerInterval = safeDtMultiplier > 0 and filterCloggingToAdd / safeDtMultiplier or 0
    filterDbg.airFilterClogging = airFilterClogging
end

function M.updateEngineConsumables(self, dt)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil or AdvancedDamageSystem.getIsElectricVehicle(self) then
        return
    end

    ensureDebugData(spec)
    if self.getIsMotorStarted == nil or not self:getIsMotorStarted() then
        updateDerivedOilState(self)
        local dbg = spec.debugData.engineConsumables
        local depositsC = ADS_Config.CONSUMABLES.ENGINE_DEPOSITS
        local maximumDepositLevel = sanitizeNumber(depositsC.MAXIMUM_LEVEL, 1.0, 0.0001, 1.0)
        dbg.engineDepositLevel = sanitizeNumber(
            spec.consumables.engineDeposits.level,
            M.DEFAULTS.DEPOSITS,
            0.0,
            maximumDepositLevel
        )
        dbg.engineDepositMode = "engineOff"
        dbg.engineDepositEquivalentSeconds = math.sqrt(dbg.engineDepositLevel / maximumDepositLevel)
            * sanitizeNumber(depositsC.FULL_ACCUMULATION_SECONDS, 30 * 60, 0)
        dbg.engineDepositEquivalentRate = 0
        dbg.engineDepositDeltaPerSecond = 0
        dbg.engineDepositIsIdling = false
        return
    end

    local motorTemp = spec.engineTemperature or 0
    local motorLoad = spec.dynamicMotorLoad or self:getMotorLoadPercentage() or 0
    local speed = self:getLastSpeed() or 0
   
    local maintenanceInterval = ADS_Config.getConsumablesWearIntervalHours()
    local dtMultiplier = dt / (maintenanceInterval * 60 * 60 * 1000)

    updateEngineDepositState(self, spec, motorLoad, speed, dt)
    updateMotorLubState(self, spec, motorLoad, motorTemp, dtMultiplier)
    updateAirSupplyState(self, spec, speed, dtMultiplier)
end

-- ==========================================================
--                HYDRAULIC AND TRANSMISSION
-- ==========================================================

local function updateTransmissionHydraulicLubState(vehicle, spec, motorLoad, transmissionTemp, isCVT, dtMultiplier)
    local C = ADS_Config.CONSUMABLES
    local oil = spec.consumables.transmissionHydraulicOil
    local oilFilter = spec.consumables.transmissionHydraulicOilFilter
    spec.transmissionHydraulicLubricationLevel = spec.transmissionHydraulicLubricationLevel or 1.0
    spec.debugData = spec.debugData or {}
    spec.debugData.transmissionHydraulicConsumables = spec.debugData.transmissionHydraulicConsumables or {}

    local oilTierName = normalizeOilTier(oil.tier)
    local tiersConfig = C.HYDRAULIC_OIL_TIERS or {}
    local tierConfig = tiersConfig[oilTierName] or tiersConfig.ORIGINAL or {}
    local overheatThreshold = sanitizeNumber(tierConfig.OVERHEAT_THRESHOLD, C.HYDRAULIC_OIL_OVERHEAT_THRESHOLD or 95, 50, 150)
    local overloadThreshold = sanitizeNumber(tierConfig.OVERLOAD_THRESHOLD, C.HYDRAULIC_OIL_OVERLOAD_THRESHOLD or 0.85, 0.5, 1.0)
    local tierBurnMultiplier = sanitizeNumber(tierConfig.BURN_RATE_MULTIPLIER, 1.0, 0.1, 5.0)
    local tierQualityMultiplier = sanitizeNumber(tierConfig.QUALITY_DEGRADATION_MULTIPLIER, 1.0, 0.1, 5.0)

    local oilFilterTierName = normalizeOilTier(oilFilter.tier)
    local filterTiersConfig = C.HYDRAULIC_OIL_FILTER_TIERS or {}
    local filterTierConfig = filterTiersConfig[oilFilterTierName] or filterTiersConfig.ORIGINAL or {}
    local tierCloggingMultiplier = sanitizeNumber(filterTierConfig.CLOGGING_RATE_MULTIPLIER, 1.0, 0.1, 5.0)

    local motorLoadFactor = ADS_Utils.calculateQuadraticMultiplier(motorLoad, overloadThreshold, false, 1.05)
    local transmissionTempFactor = ADS_Utils.calculateQuadraticMultiplier(transmissionTemp, overheatThreshold, false, 120)

    local loadInfluence = motorLoadFactor * (C.HYDRAULIC_OIL_OVERLOAD_FACTOR or 0)
    local tempInfluence = transmissionTempFactor * (C.HYDRAULIC_OIL_OVERHEAT_FACTOR or 0)
    local wearMultiplier = 1 + loadInfluence + tempInfluence

    local hydraulicConsumptionEffect = ADS_VehiclePerformance ~= nil
        and ADS_VehiclePerformance.resolveEffect ~= nil
        and ADS_VehiclePerformance.resolveEffect(vehicle, "HYDRAULIC_OIL_CONSUMPTION_MODIFIER")
        or nil
    local hydraulicConsumptionMultiplier = 1 + sanitizeNumber(
        hydraulicConsumptionEffect ~= nil and hydraulicConsumptionEffect.value,
        0,
        0,
        50
    )

    local levelToReduce = C.HYDRAULIC_OIL_BURN_RATE
        * tierBurnMultiplier
        * wearMultiplier
        * hydraulicConsumptionMultiplier
        * dtMultiplier
    local baseQualityToReduce = C.HYDRAULIC_OIL_QUALITY_DEGRADATION_RATE
        * tierQualityMultiplier
        * wearMultiplier
        * dtMultiplier
    local generatedQualityLoss =
        C.HYDRAULIC_OIL_CONTAMINATION_QUALITY_DEGRADATION_RATE
        * tierQualityMultiplier
        * wearMultiplier
        * dtMultiplier
    local capturedContamination = generatedQualityLoss
        * math.min(1 - oilFilter.clogging, 0.9)
    local filterCloggingToAdd = capturedContamination * tierCloggingMultiplier
    local unfilteredQualityToReduce = generatedQualityLoss - capturedContamination
    local qualityToReduce = baseQualityToReduce + unfilteredQualityToReduce

    oil.level = math.max(oil.level - levelToReduce, 0.0)
    oil.quality = math.max(oil.quality - qualityToReduce, 0.0)
    oilFilter.clogging = math.min(oilFilter.clogging + filterCloggingToAdd, 1.0)

    local levelState, qualityState
    spec.transmissionHydraulicLubricationLevel, levelState, qualityState =
        calculateTransmissionHydraulicLubricationLevel(oil)

    local dbg = spec.debugData.transmissionHydraulicConsumables
    dbg.oilTier = oilTierName
    dbg.oilFilterTier = oilFilterTierName
    dbg.tierBurnMultiplier = tierBurnMultiplier
    dbg.tierQualityMultiplier = tierQualityMultiplier
    dbg.oilFilterTierCloggingMultiplier = tierCloggingMultiplier
    dbg.overheatThreshold = overheatThreshold
    dbg.overloadThreshold = overloadThreshold
    dbg.motorLoad = motorLoad
    dbg.transmissionTemp = transmissionTemp
    dbg.isCVT = isCVT
    dbg.dtMultiplier = dtMultiplier
    dbg.motorLoadFactor = motorLoadFactor
    dbg.transmissionTempFactor = transmissionTempFactor
    dbg.loadInfluence = loadInfluence
    dbg.tempInfluence = tempInfluence
    dbg.wearMultiplier = wearMultiplier
    dbg.hydraulicConsumptionMultiplier = hydraulicConsumptionMultiplier
    dbg.levelToReduce = levelToReduce
    dbg.baseQualityToReduce = baseQualityToReduce
    dbg.qualityToReduce = qualityToReduce
    dbg.generatedQualityLoss = generatedQualityLoss
    dbg.unfilteredQualityToReduce = unfilteredQualityToReduce
    dbg.filterCloggingToAdd = filterCloggingToAdd
    dbg.levelToReducePerInterval = dtMultiplier > 0 and levelToReduce / dtMultiplier or 0
    dbg.baseQualityToReducePerInterval = dtMultiplier > 0 and baseQualityToReduce / dtMultiplier or 0
    dbg.qualityToReducePerInterval = dtMultiplier > 0 and qualityToReduce / dtMultiplier or 0
    dbg.generatedQualityLossPerInterval = dtMultiplier > 0
        and generatedQualityLoss / dtMultiplier or 0
    dbg.unfilteredQualityToReducePerInterval = dtMultiplier > 0
        and unfilteredQualityToReduce / dtMultiplier or 0
    dbg.filterCloggingToAddPerInterval = dtMultiplier > 0
        and filterCloggingToAdd / dtMultiplier or 0
    dbg.lubricationLevel = spec.transmissionHydraulicLubricationLevel
    dbg.oilLevelState = levelState
    dbg.oilQualityState = qualityState
    dbg.oilLevel = oil.level
    dbg.oilQuality = oil.quality
    dbg.oilFilterClogging = oilFilter.clogging
end

function M.updateTransmissionHydraulicConsumables(self, dt)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil or AdvancedDamageSystem.getIsElectricVehicle(self)
        or self.getIsMotorStarted == nil or not self:getIsMotorStarted() then
        return
    end

    local motorLoad = spec.dynamicMotorLoad or self:getMotorLoadPercentage() or 0
    local transmissionTemp = spec.transmissionTemperature or 0
    local maintenanceInterval = ADS_Config.getConsumablesWearIntervalHours()
    local dtMultiplier = dt / (maintenanceInterval * 60 * 60 * 1000)

    updateTransmissionHydraulicLubState(
        self,
        spec,
        motorLoad,
        transmissionTemp,
        AdvancedDamageSystem.hasCVTTransmission(self),
        dtMultiplier
    )
end

-- ==========================================================
--                       FUEL FILTER
-- ==========================================================

function M.updateFuelFilterConsumable(self, dt)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil or AdvancedDamageSystem.getIsElectricVehicle(self)
        or self.getIsMotorStarted == nil or not self:getIsMotorStarted() then
        return
    end

    local C = ADS_Config.CONSUMABLES
    local maintenanceInterval = ADS_Config.getConsumablesWearIntervalHours()
    local dtMultiplier = dt / (maintenanceInterval * 60 * 60 * 1000)
    local currentFuelUsageRatio = math.clamp(
        tonumber(spec.fuelState ~= nil and spec.fuelState.currentUsageRatio or 0) or 0,
        0.0,
        1.0
    )
    local fuelFilter = spec.consumables.fuelFilter
    local fuelFilterTierName = normalizeOilTier(fuelFilter.tier)
    local tiersConfig = C.FUEL_FILTER_TIERS or {}
    local tierConfig = tiersConfig[fuelFilterTierName] or tiersConfig.ORIGINAL or {}
    local tierCloggingMultiplier = sanitizeNumber(tierConfig.CLOGGING_RATE_MULTIPLIER, 1.0, 0.1, 5.0)

    local consumptionFactor = ADS_Utils.calculateQuadraticMultiplier(
        currentFuelUsageRatio,
        0.0,
        false,
        1.0
    )
    local consumptionInfluence = consumptionFactor * (C.FUEL_FILTER_CONSUMPTION_FACTOR or 0)
    local totalMultiplier = (1.0 + consumptionInfluence) * tierCloggingMultiplier
    local cloggingToAdd = (C.FUEL_FILTER_CLOGGING_RATE or 0) * totalMultiplier * dtMultiplier

    fuelFilter.clogging = math.min(
        math.clamp(tonumber(fuelFilter.clogging) or 0, 0.0, 1.0) + cloggingToAdd,
        1.0
    )

    ensureDebugData(spec)
    local dbg = spec.debugData.fuelFilter
    dbg.fuelFilterTier = fuelFilterTierName
    dbg.tierCloggingMultiplier = tierCloggingMultiplier
    dbg.currentFuelUsageRatio = currentFuelUsageRatio
    dbg.consumptionFactor = consumptionFactor
    dbg.consumptionInfluence = consumptionInfluence
    dbg.totalMultiplier = totalMultiplier
    dbg.cloggingToAdd = cloggingToAdd
    dbg.cloggingToAddPerInterval = dtMultiplier > 0 and cloggingToAdd / dtMultiplier or 0
    dbg.fuelFilterClogging = fuelFilter.clogging
end

-- ==========================================================
--                         COOLANT
-- ==========================================================

local function calculateCoolantBoilInfluence(engineTemperature, C, boilThreshold)
    local threshold = tonumber(boilThreshold) or tonumber(C.COOLANT_BOIL_OVERHEAT_FACTOR_THRESHOLD) or 105
    local maximumTemperature = math.max(
        tonumber(C.COOLANT_BOIL_OVERHEAT_FACTOR_THRESHOLD_MAX) or 125,
        threshold + 0.1
    )
    local strength = math.max(tonumber(C.COOLANT_BOIL_OVERHEAT_FACTOR) or 0, 0)
    local curve = ADS_Utils.calculateQuadraticMultiplier(
        math.min(engineTemperature, maximumTemperature),
        threshold,
        false,
        maximumTemperature
    )
    return math.min(curve * strength, strength), curve
end

function M.updateCoolantConsumable(self, dt)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil or AdvancedDamageSystem.getIsElectricVehicle(self)
        or self.getIsMotorStarted == nil or not self:getIsMotorStarted() then
        return
    end

    local C = ADS_Config.CONSUMABLES
    local coolant = spec.consumables.coolant
    local maintenanceInterval = ADS_Config.getConsumablesWearIntervalHours()
    local dtMultiplier = math.max(tonumber(dt) or 0, 0) / (maintenanceInterval * 60 * 60 * 1000)
    local engineTemperature = sanitizeNumber(spec.engineTemperature, 20, -80, 160)

    local coolantTierName = normalizeOilTier(coolant.tier)
    local tiersConfig = C.COOLANT_TIERS or {}
    local tierConfig = tiersConfig[coolantTierName] or tiersConfig.ORIGINAL or {}
    local overheatThreshold = sanitizeNumber(tierConfig.OVERHEAT_THRESHOLD, 95, 50, 150)
    local boilThreshold = sanitizeNumber(tierConfig.BOIL_OVERHEAT_THRESHOLD, C.COOLANT_BOIL_OVERHEAT_FACTOR_THRESHOLD or 105, 70, 150)
    local tierQualityMultiplier = sanitizeNumber(tierConfig.QUALITY_DEGRADATION_MULTIPLIER, 1.0, 0.1, 5.0)

    local overheatFactor = ADS_Utils.calculateQuadraticMultiplier(
        engineTemperature,
        overheatThreshold,
        false,
        125
    )
    local tempInfluence = overheatFactor * 1.5
    local qualityMultiplier = 1.0 + tempInfluence

    local boilInfluence, boilCurve = calculateCoolantBoilInfluence(engineTemperature, C, boilThreshold)
    local coolantLeakEffect = ADS_VehiclePerformance ~= nil
        and ADS_VehiclePerformance.resolveEffect ~= nil
        and ADS_VehiclePerformance.resolveEffect(self, "COOLANT_LEAK_RATE_MODIFIER")
        or nil
    local coolantLeakRate = sanitizeNumber(
        coolantLeakEffect ~= nil and coolantLeakEffect.value,
        0.0,
        0.0,
        2.0
    )
    local levelLossRate = math.max(tonumber(C.COOLANT_LOSS_RATE) or 0, 0)
        + boilInfluence
        + coolantLeakRate
    local levelToReduce = levelLossRate * dtMultiplier
    local qualityToReduce = math.max(
        tonumber(C.COOLANT_QUALITY_DEGRADATION_RATE) or 0,
        0
    ) * tierQualityMultiplier * qualityMultiplier * dtMultiplier

    coolant.level = math.max(sanitizeNumber(coolant.level, M.DEFAULTS.LEVEL, 0, 1) - levelToReduce, 0.0)
    coolant.quality = math.max(sanitizeNumber(coolant.quality, M.DEFAULTS.LEVEL, 0, 1) - qualityToReduce, 0.0)
    ensureDebugData(spec)
    local dbg = spec.debugData.coolant
    dbg.coolantTier = coolantTierName
    dbg.tierQualityMultiplier = tierQualityMultiplier
    dbg.overheatThreshold = overheatThreshold
    dbg.boilThreshold = boilThreshold
    dbg.level = coolant.level
    dbg.quality = coolant.quality
    dbg.overheatFactor = overheatFactor
    dbg.tempInfluence = tempInfluence
    dbg.qualityMultiplier = qualityMultiplier
    dbg.engineTemperature = engineTemperature
    dbg.boilCurve = boilCurve
    dbg.boilInfluence = boilInfluence
    dbg.coolantLeakRate = coolantLeakRate
    dbg.radiatorLeakRate = coolantLeakRate
    dbg.levelLossRate = levelLossRate
    dbg.levelToReduce = levelToReduce
    dbg.qualityToReduce = qualityToReduce
    dbg.levelToReducePerInterval = dtMultiplier > 0 and levelToReduce / dtMultiplier or 0
    dbg.qualityToReducePerInterval = dtMultiplier > 0 and qualityToReduce / dtMultiplier or 0
end

-- ==========================================================
--                         BATTERY
-- ==========================================================

local function calculateBatteryDeepDischargeMultiplier(batterySoc, C, tierFactorMult)
    local threshold = math.clamp(tonumber(C.BATTERY_DEEP_DISCHARGE_THRESHOLD) or 0, 0.0001, 1.0)
    local baseFactor = math.max(tonumber(C.BATTERY_DEEP_DISCHARGE_FACTOR) or 1.0, 1.0)
    local factorScale = (tierFactorMult ~= nil) and math.max(tonumber(tierFactorMult) or 0, 0) or 1.0
    local maximumMultiplier = 1.0 + (baseFactor - 1.0) * factorScale
    local curve = ADS_Utils.calculateQuadraticMultiplier(batterySoc, threshold, true, 0.0)
    return 1.0 + curve * (maximumMultiplier - 1.0), curve
end

local function calculateBatteryVibrationInfluence(vibState, C, tierFactorMult)
    local electricalVibrationConfig = ADS_Config.FACTORS.ELECTRICAL_VIBRATION or {}
    local threshold = tonumber(electricalVibrationConfig.SIGNAL_THRESHOLD) or 0.08
    local maximumSignal = math.max(
        tonumber(electricalVibrationConfig.FULL_EFFECT_SIGNAL) or 0.36,
        threshold + 0.001
    )
    local signal = math.max(tonumber(vibState.smoothed) or 0, 0)
    local fieldMultiplier = math.max(tonumber(vibState.fieldMultiplier) or 1.0, 0)
    local factorScale = (tierFactorMult ~= nil) and math.max(tonumber(tierFactorMult) or 0, 0) or 1.0
    local strength = math.max(tonumber(C.BATTERY_VIBRATION_FACTOR) or 0, 0) * factorScale
    local curve = ADS_Utils.calculateQuadraticMultiplier(
        math.min(signal, maximumSignal),
        threshold,
        false,
        maximumSignal
    )
    local influence = math.min(curve * strength * fieldMultiplier, strength * fieldMultiplier)
    return influence, curve, signal, fieldMultiplier
end

local function calculateBatteryOverheatInfluence(batteryTempC, C)
    local threshold = tonumber(C.BATTERY_OVERHEAT_THRESHOLD) or 35
    local maximumTemperature = math.max(
        tonumber(C.BATTERY_OVERHEAT_MAX_TEMP) or 60,
        threshold + 0.1
    )
    local strength = math.max(tonumber(C.BATTERY_OVERHEAT_FACTOR) or 0, 0)
    local curve = ADS_Utils.calculateQuadraticMultiplier(
        math.min(batteryTempC, maximumTemperature),
        threshold,
        false,
        maximumTemperature
    )
    return math.min(curve * strength, strength), curve
end

function M.updateBatteryConsumable(self, dt)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    if not M.isConsumableInstalled(self, "battery") then
        ensureDebugData(spec)
        local dbg = spec.debugData.batteryConsumable
        dbg.isActive = false
        dbg.baseDegradationRate = 0
        dbg.dtMultiplier = 0
        dbg.health = spec.consumables.battery.health
        dbg.soc = 0
        dbg.batteryTempC = 0
        dbg.healthToReduce = 0
        dbg.healthToReducePerInterval = 0
        return
    end

    local C = ADS_Config.CONSUMABLES
    local isActive = self.getIsMotorStarted ~= nil and self:getIsMotorStarted() or false
    local baseDegradationRate = math.max(
        tonumber(
            isActive
                and C.BATTERY_ACTIVE_DEGRADATION_RATE
                or C.BATTERY_PASSIVE_DEGRADATION_RATE
        ) or 0,
        0
    )
    local maintenanceInterval = ADS_Config.getConsumablesWearIntervalHours()
    local dtMultiplier = math.max(tonumber(dt) or 0, 0) / (maintenanceInterval * 60 * 60 * 1000)
    local batteryHealth = sanitizeNumber(
        spec.consumables.battery.health,
        M.DEFAULTS.BATTERY_HEALTH,
        0.0001,
        1.0
    )
    local batterySoc = sanitizeNumber(spec.batterySoc, 1.0, 0.0, 1.0)
    local batteryTempC = sanitizeNumber(spec.batteryTempC, 0, -80, 85)
    local vibState = spec.chassisVibState or {}
    local batteryTier = (spec.consumables.battery ~= nil and spec.consumables.battery.tier)
        or C.BATTERY_DEFAULT_TIER or "ORIGINAL"
    local tierConfig = (C.BATTERY_TIERS and C.BATTERY_TIERS[batteryTier]) or {}
    local tierDegradationMult = tonumber(tierConfig.DEGRADATION_RATE_MULTIPLIER) or 1.0
    local tierDeepDischargeMult = tonumber(tierConfig.DEEP_DISCHARGE_FACTOR) or 1.0
    local tierVibrationMult = tonumber(tierConfig.VIBRATION_FACTOR) or 1.0

    local deepDischargeMultiplier, deepDischargeCurve =
        calculateBatteryDeepDischargeMultiplier(batterySoc, C, tierDeepDischargeMult)
    local vibrationInfluence, vibrationCurve, vibrationSignal, vibrationFieldMultiplier =
        calculateBatteryVibrationInfluence(vibState, C, tierVibrationMult)
    local overheatInfluence, overheatCurve = calculateBatteryOverheatInfluence(batteryTempC, C)
    local totalMultiplier = deepDischargeMultiplier + vibrationInfluence + overheatInfluence
    local healthToReduce = baseDegradationRate * tierDegradationMult * totalMultiplier * dtMultiplier

    spec.consumables.battery.health = math.max(batteryHealth - healthToReduce, 0.0001)

    ensureDebugData(spec)
    local dbg = spec.debugData.batteryConsumable
    dbg.tier = batteryTier
    dbg.tierDegradationMult = tierDegradationMult
    dbg.tierDeepDischargeMult = tierDeepDischargeMult
    dbg.tierVibrationMult = tierVibrationMult
    dbg.isActive = isActive
    dbg.baseDegradationRate = baseDegradationRate
    dbg.dtMultiplier = dtMultiplier
    dbg.health = spec.consumables.battery.health
    dbg.soc = batterySoc
    dbg.batteryTempC = batteryTempC
    dbg.deepDischargeCurve = deepDischargeCurve
    dbg.deepDischargeMultiplier = deepDischargeMultiplier
    dbg.vibrationRaw = math.max(tonumber(vibState.raw) or 0, 0)
    dbg.vibrationSignal = vibrationSignal
    dbg.vibrationFieldMultiplier = vibrationFieldMultiplier
    dbg.vibrationCurve = vibrationCurve
    dbg.vibrationInfluence = vibrationInfluence
    dbg.overheatCurve = overheatCurve
    dbg.overheatInfluence = overheatInfluence
    dbg.totalMultiplier = totalMultiplier
    dbg.healthToReduce = healthToReduce
    dbg.healthToReducePerInterval = dtMultiplier > 0 and healthToReduce / dtMultiplier or 0
end

-- ==========================================================
--                   RADIATOR CLOGGING
-- ==========================================================

function M.updateRadiatorClogging(self, dt)
    local C = ADS_Config.CONSUMABLES
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    if not AdvancedDamageSystem.getVehicleCapability(self, "requiresBlowOut") then
        spec.radiatorClogging = 0
        return
    end

    ensureDebugData(spec)
    local dbg = spec.debugData.radiator

    local dirtLevel = self:getDirtAmount()
    local lastSpeed = self:getLastSpeed()
    local washableSpec = self.spec_washable
    local weather = g_currentMission ~= nil and g_currentMission.environment ~= nil and g_currentMission.environment.weather or nil
    local wetness = weather ~= nil and weather:getGroundWetness() or 0
    local baseWetnessFactor = math.max(1 - wetness, 0)
    local wetnessFactor = math.max(baseWetnessFactor ^ 3, 0)
    local isOnField = self:getIsOnField()
    local hasDust = isOnField and spec.isImplementLowered and lastSpeed > 0.1
    local hasDebris = spec.isHarvesting
    local fieldFactor = 0.5
    local dustFactor = hasDust and 1.0 or 0.0
    local debrisFactor = hasDebris and 2.0 or 0.0

    if washableSpec ~= nil then
        fieldFactor = isOnField and (washableSpec.fieldMultiplier or 1.0) or 0.5
    end

    dbg.fieldFactor = fieldFactor
    dbg.dustFactor = dustFactor
    dbg.debrisFactor = debrisFactor
    dbg.wetness = wetness
    dbg.wetnessFactor = wetnessFactor
    dbg.baseWetnessFactor = baseWetnessFactor
    dbg.isOnField = isOnField
    dbg.hasDust = hasDust
    dbg.hasDebris = hasDebris
    dbg.totalMultiplier = 0.0

    if lastSpeed > 0.5 and spec.radiatorClogging < dirtLevel then
        if washableSpec == nil then
            return
        end

        local maintenanceInterval = ADS_Config.getConsumablesWearIntervalHours()
        local dirtDuration = ((washableSpec.dirtDuration or 0) / 4) * (5 / maintenanceInterval)
        local totalMultiplier = wetnessFactor * (fieldFactor + dustFactor + debrisFactor) * C.CLOGGING_SPEED
        dbg.totalMultiplier = totalMultiplier

        local change = dirtDuration * totalMultiplier * dt
        spec.radiatorClogging = math.min(spec.radiatorClogging + change, dirtLevel)
    else
        if spec.radiatorClogging > dirtLevel then
            spec.radiatorClogging = dirtLevel
        end
    end
end

function M.cleanRadiatorAndAirIntake(self, dt)
    local C = ADS_Config.CONSUMABLES
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    local prevRadiatorClogging = tonumber(spec.radiatorClogging) or 0
    local prevAirIntakeClogging = tonumber(spec.airIntakeClogging) or 0
    local cleaningDelta = (C.CLEANING_SPEED / 1000) * dt

    spec.radiatorClogging = math.max(prevRadiatorClogging - cleaningDelta, 0)
    spec.airIntakeClogging = math.max(prevAirIntakeClogging - cleaningDelta, 0)

    if ADS_Config.TUTORIAL.MESSAGES ~= nil and ADS_Config.TUTORIAL.MESSAGES.RAD_OR_INTAKE_CLOGGED ~= nil and not ADS_Config.TUTORIAL.MESSAGES.RAD_OR_INTAKE_CLOGGED then
        ADS_Config.TUTORIAL.MESSAGES.RAD_OR_INTAKE_CLOGGED = true
    end

    if self.isServer then
        M.raiseDirty(self)
    end
end

-- ==========================================================
--                    LUBRICATION POINTS
-- ==========================================================

local function getLubricationDtMultiplier(dt)
    local maintenanceInterval = ADS_Config.getConsumablesWearIntervalHours()
    return math.max(tonumber(dt) or 0, 0) / (maintenanceInterval * 60 * 60 * 1000)
end

local function getIsWetWeather()
    local weather = ADS_Main ~= nil and ADS_Main.currentWeather or nil
    local isHail = (WeatherType.HAIL ~= nil and weather == WeatherType.HAIL)
        or (WeatherType.HALL ~= nil and weather == WeatherType.HALL)
    return weather == WeatherType.RAIN or weather == WeatherType.SNOW or isHail
end

local function getIsVehicleUnderRoof(vehicle, spec)
    if spec ~= nil and spec.isUnderRoof ~= nil then
        return spec.isUnderRoof == true
    end
    if vehicle.isUnderRoof ~= nil then
        return vehicle:isUnderRoof() == true
    end
    return false
end

local function calculateLubricationMultipliers(vehicle, spec, isOpenUnit, isActive)
    local C = ADS_Config.CONSUMABLES
    local isUnderRoof = getIsVehicleUnderRoof(vehicle, spec)
    local isWet = false
    local envMultiplier = 1.0

    if isUnderRoof then
        envMultiplier = math.max(tonumber(C.LUBRICATION_ROOF_MULTIPLIER) or 0.5, 0.0)
    elseif isOpenUnit and getIsWetWeather() then
        isWet = true
        envMultiplier = math.max(tonumber(C.LUBRICATION_RAIN_MULTIPLIER) or 2.0, 0.0)
    end

    local activeMultiplier = isActive
        and math.max(tonumber(C.LUBRICATION_ACTIVE_MULTIPLIER) or 2.0, 0.0)
        or 1.0

    local totalMultiplier = envMultiplier * activeMultiplier
    return envMultiplier, activeMultiplier, totalMultiplier, isUnderRoof, isWet
end

-- Wear factors of the grease in a point, interpolated over its score between
-- the tier values of CONSUMABLES.GREASE_TIERS: REDUCE scales how fast the
-- point loses grease, RAIN how much of the rain multiplier applies.
local function getGreaseQualityFactors(lubrication)
    local tiers = ADS_Config.CONSUMABLES ~= nil and ADS_Config.CONSUMABLES.GREASE_TIERS or nil
    if tiers == nil then
        return 1.0, 1.0
    end

    local score = sanitizeNumber(lubrication.greaseScore, GREASE_DEFAULT_SCORE, 1, 3)
    local lowerRank = math.min(math.floor(score), 2)
    local t = score - lowerRank
    local lower = tiers[M.OIL_TIERS[lowerRank]] or {}
    local upper = tiers[M.OIL_TIERS[lowerRank + 1]] or {}
    local function blend(field)
        local a = tonumber(lower[field]) or 1.0
        local b = tonumber(upper[field]) or 1.0
        return a + (b - a) * t
    end
    return math.max(blend("REDUCE"), 0), math.max(blend("RAIN"), 0)
end

local function applyLubricationReduction(spec, consumableKey, baseRate, envMultiplier, activeMultiplier, totalMultiplier, isUnderRoof, isWet, isActive, dtMultiplier, dbg)
    local lubrication = spec.consumables[consumableKey]
    local reduceFactor, rainFactor = getGreaseQualityFactors(lubrication)
    if isWet then
        -- Better grease resists washout: only part of the rain multiplier applies.
        envMultiplier = 1 + (envMultiplier - 1) * rainFactor
        totalMultiplier = envMultiplier * activeMultiplier
    end
    local rate = math.max(tonumber(baseRate) or 0, 0) * reduceFactor
    local mult = math.max(tonumber(totalMultiplier) or 1.0, 0.0)
    local levelToReduce = rate * mult * dtMultiplier
    lubrication.level = math.max(
        sanitizeNumber(lubrication.level, M.DEFAULTS.LEVEL, 0.0, 1.0) - levelToReduce,
        0.0
    )

    dbg.baseRate = rate
    dbg.envMultiplier = envMultiplier
    dbg.activeMultiplier = activeMultiplier
    dbg.totalMultiplier = mult
    dbg.isUnderRoof = isUnderRoof
    dbg.isWet = isWet
    dbg.isActive = isActive
    dbg.levelToReduce = levelToReduce
    dbg.levelToReducePerInterval = dtMultiplier > 0 and levelToReduce / dtMultiplier or 0
    dbg.level = lubrication.level
end

function M.updateWorkUnitLubrication(self, dtMultiplier)
    local spec = self.spec_AdvancedDamageSystem
    local C = ADS_Config.CONSUMABLES
    local dbg = spec.debugData.lubricationPoints.workUnit
    local isActive = self.getIsTurnedOn ~= nil and self:getIsTurnedOn() == true
    local envMultiplier, activeMultiplier, totalMultiplier, isUnderRoof, isWet =
        calculateLubricationMultipliers(self, spec, true, isActive)

    applyLubricationReduction(
        spec,
        "workUnitLubrication",
        C.HARVEST_LUBRICATION_REDUCE_RATE,
        envMultiplier,
        activeMultiplier,
        totalMultiplier,
        isUnderRoof,
        isWet,
        isActive,
        dtMultiplier,
        dbg
    )
end

function M.updateChassisLubrication(self, dtMultiplier)
    local spec = self.spec_AdvancedDamageSystem
    local C = ADS_Config.CONSUMABLES
    local dbg = spec.debugData.lubricationPoints.chassis
    local speed = self.getLastSpeed ~= nil and math.abs(tonumber(self:getLastSpeed()) or 0) or 0
    local isActive = speed > 0.1
    local envMultiplier, activeMultiplier, totalMultiplier, isUnderRoof, isWet =
        calculateLubricationMultipliers(self, spec, false, isActive)

    applyLubricationReduction(
        spec,
        "chassisLubrication",
        C.CHASSIS_LUBRICATION_REDUCE_RATE,
        envMultiplier,
        activeMultiplier,
        totalMultiplier,
        isUnderRoof,
        isWet,
        isActive,
        dtMultiplier,
        dbg
    )
end

function M.updateLoaderLubrication(self, dtMultiplier)
    local spec = self.spec_AdvancedDamageSystem
    local C = ADS_Config.CONSUMABLES
    local dbg = spec.debugData.lubricationPoints.loader
    local envMultiplier, activeMultiplier, totalMultiplier, isUnderRoof, isWet =
        calculateLubricationMultipliers(self, spec, true, false)

    applyLubricationReduction(
        spec,
        "loaderLubrication",
        C.LOADER_LUBRICATION_REDUCE_RATE,
        envMultiplier,
        activeMultiplier,
        totalMultiplier,
        isUnderRoof,
        isWet,
        false,
        dtMultiplier,
        dbg
    )
end

function M.updateHitchLubrication(self, dtMultiplier)
    local spec = self.spec_AdvancedDamageSystem
    local C = ADS_Config.CONSUMABLES
    local dbg = spec.debugData.lubricationPoints.hitch
    local attached = self.getAttachedImplements ~= nil and self:getAttachedImplements() or nil
    local isActive = attached ~= nil and #attached > 0
    local envMultiplier, activeMultiplier, totalMultiplier, isUnderRoof, isWet =
        calculateLubricationMultipliers(self, spec, true, isActive)

    applyLubricationReduction(
        spec,
        "hitchLubrication",
        C.HITCH_LUBRICATION_REDUCE_RATE,
        envMultiplier,
        activeMultiplier,
        totalMultiplier,
        isUnderRoof,
        isWet,
        isActive,
        dtMultiplier,
        dbg
    )
end

function M.updateLubricationPoints(self, dt)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil or (self.getIsADSExcluded ~= nil and self:getIsADSExcluded()) then
        return
    end

    ensureDebugData(spec)
    local dtMultiplier = getLubricationDtMultiplier(dt)
    if AdvancedDamageSystem.getVehicleCapability(self, "workUnitLubricationEnabled") then
        self:updateWorkUnitLubrication(dtMultiplier)
    end
    if AdvancedDamageSystem.getVehicleCapability(self, "frontAxleSteeringLubricationEnabled") then
        self:updateChassisLubrication(dtMultiplier)
    end
    if AdvancedDamageSystem.getVehicleCapability(self, "loaderEquipmentLubricationEnabled") then
        self:updateLoaderLubrication(dtMultiplier)
    end
    if AdvancedDamageSystem.getVehicleCapability(self, "hitchLubricationEnabled") then
        self:updateHitchLubrication(dtMultiplier)
    end
end

-- ==========================================================
--                         UPDATE
-- ==========================================================

function M.updateConsumableSystems(self, dt)
    if self:getIsOperating() and self.propertyState ~= 4 then
        self:updateRadiatorClogging(dt)
    end

    self:updateEngineConsumables(dt)
    self:updateTransmissionHydraulicConsumables(dt)
    self:updateFuelFilterConsumable(dt)
    self:updateCoolantConsumable(dt)
    self:updateLubricationPoints(dt)
end

function M.getLowestSupportedLubricationLevel(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local capabilities = spec ~= nil and spec.adsVehicleCapabilities or nil
    if capabilities == nil then
        return 1.0, false
    end

    local lowestLevel = 1.0
    local hasLubricationPoint = false
    for _, point in ipairs(LUBRICATION_POINTS) do
        if capabilities[point.capability] == true then
            lowestLevel = math.min(
                lowestLevel,
                sanitizeNumber(spec.consumables[point.consumableKey].level, 1.0, 0.0, 1.0)
            )
            hasLubricationPoint = true
        end
    end
    return lowestLevel, hasLubricationPoint
end

function M.getIsVehicleNeedLubrication(vehicle)
    local lowestLevel, hasLubricationPoint = M.getLowestSupportedLubricationLevel(vehicle)
    return hasLubricationPoint and lowestLevel < 1.0
end

-- ==========================================================
--                  GREASING BY VEHICLE SIDE
-- ==========================================================

-- The grease gun reaches one side of the vehicle at a time (LUBRICATION_POINTS
-- side). The side follows the angle of a point around the centre of the
-- vehicle body: front and rear sectors of +-GREASE_SECTOR_HALF_ANGLE around the
-- length axis, the rest is left or right. Client hints and server validation
-- use these same rules.

-- Why the grease gun cannot start (client messages, server refusal).
M.GREASE_BLOCK_REASONS = {
    NO_VEHICLE = 1,
    NOT_REQUIRED = 2,
    NO_POINT = 3,
    ALREADY_FULL = 4
}

-- l10n key suffixes of the points reached from one side. Two points on one
-- side (forestry machines) have their own combined name.
local LUBRICATION_POINT_NAMES = {
    chassisLubrication = "front_axle",
    hitchLubrication = "hitch",
    loaderLubrication = "loader",
    workUnitLubrication = "work_unit"
}
local COMBINED_SIDE_POINT_NAME = "loader_work_unit"

-- Below this level a point still takes grease.
M.LUBRICATION_LEVEL_FULL = 0.999

local function getHandToolSetting(name, default)
    local handTools = ADS_Config ~= nil and ADS_Config.HAND_TOOLS or nil
    return handTools ~= nil and tonumber(handTools[name]) or default
end

--- Side of a point given relative to the body centre in vehicle space
--- (dx to the left, dz forward), or nil at the centre itself. Pure geometry.
function M.classifyLubricationSide(dx, dz, halfAngle)
    dx = tonumber(dx) or 0
    dz = tonumber(dz) or 0
    if math.abs(dx) < 0.0001 and math.abs(dz) < 0.0001 then
        return nil, nil
    end

    halfAngle = tonumber(halfAngle) or getHandToolSetting("GREASE_SECTOR_HALF_ANGLE", 45)
    -- 0 degrees straight ahead, 180 straight behind; left and right mirror.
    local angle = math.deg(math.atan2(math.abs(dx), dz))
    if angle <= halfAngle then
        return M.LUBRICATION_SIDES.FRONT, angle
    elseif angle >= 180 - halfAngle then
        return M.LUBRICATION_SIDES.REAR, angle
    end
    return M.LUBRICATION_SIDES.SIDE, angle
end

--- World position relative to the centre of the vehicle body, in vehicle
--- space. The root node is often not the centre (size offsets).
local function getBodyRelativePosition(vehicle, x, y, z)
    local rootNode = vehicle ~= nil and vehicle.rootNode or nil
    if rootNode == nil or x == nil or z == nil then
        return nil
    end

    local lx, _, lz = worldToLocal(rootNode, x, y or 0, z)
    local size = vehicle.size or {}
    return lx - (tonumber(size.widthOffset) or 0), lz - (tonumber(size.lengthOffset) or 0)
end

function M.getLubricationSideAt(vehicle, x, y, z)
    local dx, dz = getBodyRelativePosition(vehicle, x, y, z)
    if dx == nil then
        return nil
    end
    return (M.classifyLubricationSide(dx, dz))
end

--- Enabled lubrication points of the vehicle reached from a side.
function M.getLubricationKeysForSide(vehicle, side)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local capabilities = spec ~= nil and spec.adsVehicleCapabilities or nil
    local keys = {}
    if capabilities == nil or side == nil then
        return keys
    end

    for _, point in ipairs(LUBRICATION_POINTS) do
        if point.side == side and capabilities[point.capability] == true then
            table.insert(keys, point.consumableKey)
        end
    end
    return keys
end

--- Lowest level of the given points (1 when none).
function M.getLubricationLevel(vehicle, keys)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local lowestLevel = 1.0
    if spec == nil or spec.consumables == nil then
        return lowestLevel
    end

    for _, consumableKey in ipairs(keys or {}) do
        local state = spec.consumables[consumableKey]
        if state ~= nil then
            lowestLevel = math.min(lowestLevel, sanitizeNumber(state.level, 1.0, 0.0, 1.0))
        end
    end
    return lowestLevel
end

--- l10n key suffix naming the points of one side ("front_axle", ...).
function M.getLubricationPointsName(keys)
    if keys == nil or #keys == 0 then
        return nil
    end
    if #keys > 1 then
        return COMBINED_SIDE_POINT_NAME
    end
    return LUBRICATION_POINT_NAMES[keys[1]]
end

local function isGreasableVehicle(vehicle)
    return vehicle ~= nil and not vehicle.isDeleted
        and vehicle.spec_AdvancedDamageSystem ~= nil
        and (vehicle.getIsADSExcluded == nil or not vehicle:getIsADSExcluded())
end

local function requiresLubrication(vehicle)
    return AdvancedDamageSystem.getVehicleCapability(vehicle, "requiresLubrication") == true
end

--- What the grease gun reaches at a world point on a vehicle. A point on an
--- attached implement that has nothing to grease there falls back to the
--- root vehicle (the tractor's hitch behind a mounted plough).
--- Returns target vehicle, side, keys, block reason (nil when greasable).
function M.findLubricationTarget(vehicle, x, y, z)
    if not isGreasableVehicle(vehicle) then
        return nil, nil, nil, M.GREASE_BLOCK_REASONS.NO_VEHICLE
    end

    local candidates = { vehicle }
    local rootVehicle = vehicle.getRootVehicle ~= nil and vehicle:getRootVehicle() or nil
    if rootVehicle ~= nil and rootVehicle ~= vehicle and isGreasableVehicle(rootVehicle) then
        table.insert(candidates, rootVehicle)
    end

    local anyRequires = false
    for _, candidate in ipairs(candidates) do
        if requiresLubrication(candidate) then
            anyRequires = true
            local side = M.getLubricationSideAt(candidate, x, y, z)
            local keys = M.getLubricationKeysForSide(candidate, side)
            if #keys > 0 then
                if M.getLubricationLevel(candidate, keys) >= M.LUBRICATION_LEVEL_FULL then
                    return candidate, side, keys, M.GREASE_BLOCK_REASONS.ALREADY_FULL
                end
                return candidate, side, keys, nil
            end
        end
    end

    if not anyRequires then
        return vehicle, nil, nil, M.GREASE_BLOCK_REASONS.NOT_REQUIRED
    end
    return vehicle, nil, nil, M.GREASE_BLOCK_REASONS.NO_POINT
end

--- Server: whether a world position (the player) is on the requested side,
--- with GREASE_SECTOR_SERVER_TOLERANCE of slack past the sector edges.
function M.isPositionNearLubricationSide(vehicle, side, x, y, z)
    local dx, dz = getBodyRelativePosition(vehicle, x, y, z)
    if dx == nil then
        return false
    end

    local halfAngle = getHandToolSetting("GREASE_SECTOR_HALF_ANGLE", 45)
    local tolerance = getHandToolSetting("GREASE_SECTOR_SERVER_TOLERANCE", 20)
    local _, angle = M.classifyLubricationSide(dx, dz, halfAngle)
    if angle == nil then
        -- Standing at the very centre (under a large machine) fits any side.
        return true
    end

    if side == M.LUBRICATION_SIDES.FRONT then
        return angle <= halfAngle + tolerance
    elseif side == M.LUBRICATION_SIDES.REAR then
        return angle >= 180 - halfAngle - tolerance
    elseif side == M.LUBRICATION_SIDES.SIDE then
        return angle >= halfAngle - tolerance and angle <= 180 - halfAngle + tolerance
    end
    return false
end

-- ----------------------------------------------------------
--                   GREASE AMOUNT AND QUALITY
-- ----------------------------------------------------------

-- The grease gun and its cartridges carry grease as a fill type per tier.
M.GREASE_FILL_TYPES = {
    ADS_GREASE_LIZARD = "LIZARD",
    ADS_GREASE_ORIGINAL = "ORIGINAL",
    ADS_GREASE_PREMIUM = "PREMIUM"
}

--- Tier of a grease fill type index, or nil for anything else.
function M.getGreaseTierByFillType(fillTypeIndex)
    if fillTypeIndex == nil or g_fillTypeManager == nil then
        return nil
    end
    return M.GREASE_FILL_TYPES[g_fillTypeManager:getFillTypeNameByIndex(fillTypeIndex) or ""]
end

--- Tier shown for the grease in a point (nearest to its mixed score).
function M.getGreaseTier(vehicle, consumableKey)
    local state = M.getConsumableState(vehicle, consumableKey)
    return state ~= nil and getGreaseTierForScore(state.greaseScore) or nil
end

local function getConsumableSetting(name, default)
    local consumables = ADS_Config ~= nil and ADS_Config.CONSUMABLES or nil
    local value = consumables ~= nil and consumables[name] or nil
    if value == nil then
        return default
    end
    return value
end

--- Grams of grease that fill an empty point: a base amount per point scaled
--- by the size of the machine (square root of its own mass against a
--- reference); the work unit of a harvesting machine takes several times more.
function M.getLubricationPointGrams(vehicle, consumableKey)
    local baseGrams = getConsumableSetting("GREASE_POINT_GRAMS", {})
    local grams = tonumber(baseGrams[consumableKey]) or 40

    local massTons = ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getOwnMassTons ~= nil
        and ADS_VehicleProfile.getOwnMassTons(vehicle) or nil
    local referenceTons = math.max(tonumber(getConsumableSetting("GREASE_REFERENCE_MASS_TONS", 8)) or 8, 0.1)
    local sizeFactor = math.sqrt(math.max(tonumber(massTons) or referenceTons, 0.1) / referenceTons)
    sizeFactor = math.clamp(
        sizeFactor,
        tonumber(getConsumableSetting("GREASE_SIZE_FACTOR_MIN", 0.6)) or 0.6,
        tonumber(getConsumableSetting("GREASE_SIZE_FACTOR_MAX", 2.0)) or 2.0
    )

    if consumableKey == "workUnitLubrication"
        and AdvancedDamageSystem.getVehicleCapability(vehicle, "hasHarvestProcessingSystem") == true then
        grams = grams * (tonumber(getConsumableSetting("GREASE_HARVEST_WORK_UNIT_MULTIPLIER", 3)) or 3)
    end

    return math.max(grams * sizeFactor, 1)
end

--- Server: pumps up to grams of grease of a tier into the given points (one
--- stroke of the gun). The stroke is shared by the points in proportion to
--- their size; a point takes no more than fits. The grease quality of a
--- point mixes by the share of fresh grease. Returns the grams actually used
--- and the new lowest level of the points.
function M.addGrease(vehicle, keys, grams, tier)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or spec.consumables == nil or not vehicle.isServer or keys == nil or #keys == 0 then
        return 0, M.getLubricationLevel(vehicle, keys)
    end

    local totalGrams = 0
    for _, consumableKey in ipairs(keys) do
        totalGrams = totalGrams + M.getLubricationPointGrams(vehicle, consumableKey)
    end

    local addedScore = getOilTierRank(tier)
    local levelStep = math.max(tonumber(grams) or 0, 0) / math.max(totalGrams, 1)
    local usedGrams = 0
    for _, consumableKey in ipairs(keys) do
        local state = spec.consumables[consumableKey]
        if state ~= nil and M.LUBRICATION_KEYS[consumableKey] == true then
            local oldLevel = sanitizeNumber(state.level, M.DEFAULTS.LEVEL, 0.0, 1.0)
            local newLevel = math.min(oldLevel + levelStep, 1.0)
            local addedLevel = newLevel - oldLevel
            if addedLevel > 0 then
                local oldScore = sanitizeNumber(state.greaseScore, GREASE_DEFAULT_SCORE, 1, 3)
                state.greaseScore = (oldScore * oldLevel + addedScore * addedLevel) / newLevel
                state.tier = getGreaseTierForScore(state.greaseScore)
                state.level = newLevel
                usedGrams = usedGrams + addedLevel * M.getLubricationPointGrams(vehicle, consumableKey)
            end
        end
    end

    if usedGrams > 0 and ADS_Config.TUTORIAL ~= nil and ADS_Config.TUTORIAL.MESSAGES ~= nil
        and ADS_Config.TUTORIAL.MESSAGES.NEEDS_LUBRICATION == false then
        ADS_Config.TUTORIAL.MESSAGES.NEEDS_LUBRICATION = true
    end

    return usedGrams, M.getLubricationLevel(vehicle, keys)
end

-- ==========================================================
--                    FIELD INSPECTION
-- ==========================================================

function M.startFieldVisualInspectionProcess(self)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil or self:getIsADSExcluded() then
        return false
    end

    if self.getIsMotorStarted ~= nil and self:getIsMotorStarted() then
        if self.isClient and g_currentMission ~= nil then
            g_currentMission:showBlinkingWarning(g_i18n:getText("ads_field_inspection_engine_must_be_stopped"), 2200)
        end
        return false
    end

    if self:getCurrentStatus() ~= AdvancedDamageSystem.STATUS.READY then
        return false
    end

    local inspection = spec.fieldInspection
    if inspection == nil then
        return false
    end

    if inspection.isActive then
        return false
    end

    local duration = ADS_Config.CONSUMABLES.VISUAL_INSPECTION_DURATION
    if isPreShiftInspectionCacheUsable(self, inspection) then
        duration = math.max(
            tonumber(ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_CACHE_DURATION) or 0,
            0
        )
    end

    inspection.isActive = true
    inspection.elapsedTime = 0
    inspection.duration = duration
    inspection.startTime = getPreShiftInspectionTimeMs()
    inspection.targetVehicle = self
    inspection.wasSoundStarted = false

    local node = self.rootNode
    if (node == nil or node == 0) and self.components ~= nil and self.components[1] ~= nil then
        node = self.components[1].node
    end
    inspection.targetNode = node

    if self.isClient and ADS_Audio ~= nil then
        inspection.wasSoundStarted = ADS_Audio.play(self, "vehicle.inspection")
    end

    if self.isClient and ADS_Hud ~= nil then
        ADS_Hud.setFieldInspectionActivity(0)
    end

    return true
end

-- ==========================================================
--                     DEBUG DISPLAY
-- ==========================================================

local function getDebugData(spec, definition)
    local debugData = spec.debugData or {}
    if definition.group == "lubrication" then
        return (debugData.lubricationPoints or {})[definition.debugKey] or {}
    end
    return debugData[definition.debugKey] or {}
end

local function getDebugState(spec, definition)
    if definition.stateSource ~= nil then
        return sanitizeNumber(spec[definition.stateSource], 0, 0, 1)
    end
    local state = spec.consumables ~= nil and spec.consumables[definition.id] or nil
    return state ~= nil and sanitizeNumber(state[definition.stateField], 0, 0, 1) or 0
end

local function getDebugCondition(state, definition, consumableState)
    local condition = definition.inverted == true and 1.0 - state or state
    for _, metric in ipairs(definition.metrics or {}) do
        local value = sanitizeNumber(consumableState ~= nil and consumableState[metric], 0, 0, 1)
        if metric == "clogging" then
            value = 1.0 - value
        end
        condition = math.min(condition, value)
    end
    return math.clamp(condition, 0, 1)
end

local function getDebugRatePerHour(definition, debugData)
    if definition.rateField == nil then
        return 0
    end

    local rawRate = tonumber(debugData[definition.rateField]) or 0
    if definition.rateIsPerSecond == true then
        return rawRate * 60 * 60
    end
    local maintenanceInterval = ADS_Config.getConsumablesWearIntervalHours()
    local rate = math.max(rawRate, 0) / maintenanceInterval
    if definition.rateSign ~= nil then
        return rate * definition.rateSign
    end
    return definition.inverted == true and rate or -rate
end

local function formatDebugMetrics(state, definition, consumableState)
    local parts = {}
    local stateLabel = definition.stateLabel
        or (definition.inverted == true and "clog" or definition.stateField)
    table.insert(parts, string.format("%s %.1f%%", tostring(stateLabel or "state"), state * 100))
    for _, metric in ipairs(definition.metrics or {}) do
        table.insert(parts, string.format(
            "%s %.1f%%",
            metric,
            sanitizeNumber(consumableState ~= nil and consumableState[metric], 0, 0, 1) * 100
        ))
    end
    return table.concat(parts, " | ")
end

local function getPerHourPercent(value)
    local maintenanceInterval = ADS_Config.getConsumablesWearIntervalHours()
    return math.max(tonumber(value) or 0, 0) / maintenanceInterval * 100
end

local function buildDebugDetailLines(definition, debugData)
    if definition.id == "motorOil" or definition.id == "transmissionHydraulicOil" then
        local lines = {
            string.format(
                "loss/h level %.3f%% | quality %.3f%% | unfiltered %.3f%% | multiplier %.3f",
                getPerHourPercent(debugData.levelToReducePerInterval),
                getPerHourPercent(debugData.qualityToReducePerInterval),
                getPerHourPercent(debugData.unfilteredQualityToReducePerInterval),
                tonumber(debugData.wearMultiplier) or 1
            ),
            string.format(
                "inputs load %.3f | temp %.3f | system wear %.3f | deposits %.3f",
                tonumber(debugData.loadInfluence) or 0,
                tonumber(debugData.tempInfluence) or 0,
                tonumber(debugData.wearInfluence) or 0,
                tonumber(debugData.depositQualityDegradationInfluence) or 0
            )
        }
        if definition.id == "motorOil" then
            table.insert(lines, string.format(
                "engine lubrication base %.3f | modifier %+.3f | final %.3f",
                tonumber(debugData.engineLubricationBaseLevel) or 1,
                tonumber(debugData.engineLubricationModifier) or 0,
                tonumber(debugData.engineLubricationLevel) or 1
            ))
        end
        return lines
    elseif definition.id == "engineDeposits" then
        return {
            string.format(
                "mode %s | delta %+.3f%%/min | equivalent idle %.1f min",
                tostring(debugData.engineDepositMode or "unknown"),
                (tonumber(debugData.engineDepositDeltaPerSecond) or 0) * 60 * 100,
                (tonumber(debugData.engineDepositEquivalentSeconds) or 0) / 60
            )
        }
    elseif definition.group == "lubrication" then
        return {
            string.format(
                "base %.3f | multiplier %.3f | loss %.3f%%/h",
                tonumber(debugData.baseRate) or 0,
                tonumber(debugData.totalMultiplier) or 1,
                getPerHourPercent(debugData.levelToReducePerInterval)
            ),
            string.format(
                "inputs work %.3f | drive %.3f | dirt %.3f | moisture %.3f | vibration %.3f | steering %.3f",
                tonumber(debugData.workingInfluence) or 0,
                tonumber(debugData.driveInfluence) or 0,
                tonumber(debugData.dirtInfluence) or 0,
                tonumber(debugData.moistureInfluence) or 0,
                tonumber(debugData.vibrationInfluence) or 0,
                (tonumber(debugData.steeringInfluence) or 0)
                    + (tonumber(debugData.stationarySteeringInfluence) or 0)
            )
        }
    elseif definition.id == "battery" then
        return {
            string.format(
                "mode %s | base %.3f | multiplier %.3f | SoC %.1f%% | temp %.1fC",
                debugData.isActive == true and "active" or "passive",
                tonumber(debugData.baseDegradationRate) or 0,
                tonumber(debugData.totalMultiplier) or 1,
                sanitizeNumber(debugData.soc, 0, 0, 1) * 100,
                tonumber(debugData.batteryTempC) or 0
            ),
            string.format(
                "inputs deep discharge x%.3f | vibration %.3f | overheat %.3f",
                tonumber(debugData.deepDischargeMultiplier) or 1,
                tonumber(debugData.vibrationInfluence) or 0,
                tonumber(debugData.overheatInfluence) or 0
            )
        }
    elseif definition.id == "coolant" then
        return {
            string.format(
                "temperature %.1fC | boil %.3f | leak %.3f | total loss %.3f | system wear %.3f | quality x%.3f",
                tonumber(debugData.engineTemperature) or 0,
                tonumber(debugData.boilInfluence) or 0,
                tonumber(debugData.radiatorLeakRate) or 0,
                tonumber(debugData.levelLossRate) or 0,
                tonumber(debugData.wearInfluence) or 0,
                tonumber(debugData.qualityMultiplier) or 1
            )
        }
    end
    return {
        string.format(
            "multiplier %.3f | field %s | dust %s | debris %s | wetness %.3f",
            tonumber(debugData.totalMultiplier) or 0,
            tostring(debugData.isOnField == true),
            tostring(debugData.hasDust == true),
            tostring(debugData.hasDebris == true),
            tonumber(debugData.wetness) or 0
        )
    }
end

function M.getDisplayEntries(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or spec.consumables == nil then
        return {}
    end

    local entries = {}
    for _, definition in ipairs(M.DEBUG_CATALOG) do
        local applicabilityId = definition.id == "engineDeposits" and "motorOil" or definition.id
        local applicable = definition.capability ~= nil
            and AdvancedDamageSystem.getVehicleCapability(vehicle, definition.capability)
            or M.isConsumableApplicable(vehicle, applicabilityId)
        if applicable then
            local consumableState = spec.consumables[definition.id]
            local debugData = getDebugData(spec, definition)
            local state = getDebugState(spec, definition)
            table.insert(entries, {
                id = definition.id,
                group = definition.group,
                debugName = definition.debugName,
                state = state,
                condition = getDebugCondition(state, definition, consumableState),
                ratePerHour = getDebugRatePerHour(definition, debugData),
                stateText = formatDebugMetrics(state, definition, consumableState),
                detailLines = buildDebugDetailLines(definition, debugData)
            })
        end
    end
    return entries
end

-- ==========================================================
--                         REGISTRATION
-- ==========================================================

-- ----------------------------------------------------------
--                    VEHICLE FUNCTIONS
-- ----------------------------------------------------------

function M.registerFunctions(vehicleType)
    SpecializationUtil.registerFunction(vehicleType, "getConsumableState", M.getConsumableState)
    SpecializationUtil.registerFunction(vehicleType, "topUpFluid", M.topUpFluid)
    SpecializationUtil.registerFunction(vehicleType, "replaceFluid", M.replaceFluid)
    SpecializationUtil.registerFunction(vehicleType, "replaceADSConsumable", M.replaceConsumable)
    SpecializationUtil.registerFunction(vehicleType, "lubricateADSPoint", M.lubricatePoint)
    SpecializationUtil.registerFunction(vehicleType, "updateConsumableSystems", M.updateConsumableSystems)
    SpecializationUtil.registerFunction(vehicleType, "updateEngineConsumables", M.updateEngineConsumables)
    SpecializationUtil.registerFunction(
        vehicleType,
        "updateTransmissionHydraulicConsumables",
        M.updateTransmissionHydraulicConsumables
    )
    SpecializationUtil.registerFunction(vehicleType, "updateFuelFilterConsumable", M.updateFuelFilterConsumable)
    SpecializationUtil.registerFunction(vehicleType, "updateCoolantConsumable", M.updateCoolantConsumable)
    SpecializationUtil.registerFunction(vehicleType, "updateBatteryConsumable", M.updateBatteryConsumable)
    SpecializationUtil.registerFunction(vehicleType, "updateRadiatorClogging", M.updateRadiatorClogging)
    SpecializationUtil.registerFunction(vehicleType, "cleanRadiatorAndAirIntake", M.cleanRadiatorAndAirIntake)
    SpecializationUtil.registerFunction(vehicleType, "updateLubricationPoints", M.updateLubricationPoints)
    SpecializationUtil.registerFunction(vehicleType, "updateWorkUnitLubrication", M.updateWorkUnitLubrication)
    SpecializationUtil.registerFunction(vehicleType, "updateChassisLubrication", M.updateChassisLubrication)
    SpecializationUtil.registerFunction(vehicleType, "updateLoaderLubrication", M.updateLoaderLubrication)
    SpecializationUtil.registerFunction(vehicleType, "updateHitchLubrication", M.updateHitchLubrication)
    SpecializationUtil.registerFunction(
        vehicleType,
        "startFieldVisualInspectionProcess",
        M.startFieldVisualInspectionProcess
    )
end

-- ----------------------------------------------------------
--                  COMPATIBILITY ALIASES
-- ----------------------------------------------------------

function M.installCompatibilityAliases()
    AdvancedDamageSystem.updateConsumables = M.restoreEngineConsumables
    AdvancedDamageSystem.getConsumableState = M.getConsumableState
    AdvancedDamageSystem.topUpFluid = M.topUpFluid
    AdvancedDamageSystem.replaceFluid = M.replaceFluid
    AdvancedDamageSystem.replaceConsumable = M.replaceConsumable
    AdvancedDamageSystem.lubricatePoint = M.lubricatePoint
end

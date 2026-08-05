ADS_Consumptables = ADS_Consumptables or {}

local M = ADS_Consumptables

-- ==========================================================
--                        CONSTANTS
-- ==========================================================

M.DEFAULTS = {
    LEVEL = 1.0,
    CLOGGING = 0.0,
    CONTAMINATION = 0.0,
    BATTERY_HEALTH = 1.0
}

M.SYNC_EPSILON = 0.005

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
    return vehicle ~= nil and vehicle.isServer and spec ~= nil and spec.adsDirtyFlag_fieldcare ~= nil
end

local function syncFloatChanged(firstValue, secondValue, epsilon)
    local first = sanitizeNumber(firstValue, 0)
    local second = sanitizeNumber(secondValue, 0)
    return math.abs(first - second) > (epsilon or 0)
end

local function createOilState()
    return {
        level = M.DEFAULTS.LEVEL,
        quality = M.DEFAULTS.LEVEL,
        contamination = M.DEFAULTS.CONTAMINATION
    }
end

local function createCoolantState()
    return {
        level = M.DEFAULTS.LEVEL,
        quality = M.DEFAULTS.LEVEL
    }
end

local function calculateTransmissionHydraulicLubricationLevel(oilState)
    local oil = oilState or {}
    local level = sanitizeNumber(oil.level, M.DEFAULTS.LEVEL, 0.0, 1.0)
    local quality = sanitizeNumber(oil.quality, M.DEFAULTS.LEVEL, 0.0, 1.0)
    local contamination = sanitizeNumber(oil.contamination, M.DEFAULTS.CONTAMINATION, 0.0, 1.0)
    return math.clamp(math.min(level, quality) - contamination, 0.01, 1.0)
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

local function calculateMotorOilLubricationLevel(oilState)
    local oil = oilState or {}
    local C = ADS_Config.CONSUMPTABLES
    local badLubricationThreshold = C.MOTOR_OIL_BAD_LUBRICATION_THRESHOLD
    local levelState = normalizeLowerIsWorse(
        oil.level,
        C.MOTOR_OIL_LOW_LEVEL_THRESHOLD,
        badLubricationThreshold
    )
    local qualityState = normalizeLowerIsWorse(
        oil.quality,
        C.MOTOR_OIL_BAD_QUALITY_THRESHOLD,
        badLubricationThreshold
    )
    local contaminationState = normalizeLowerIsWorse(
        1.0 - sanitizeNumber(oil.contamination, M.DEFAULTS.CONTAMINATION, 0.0, 1.0),
        1.0 - sanitizeNumber(C.MOTOR_OIL_HIGH_CONTAMINATION_THRESHOLD, 0.5, 0.0001, 0.9999),
        badLubricationThreshold
    )

    return math.min(levelState, qualityState, contaminationState), levelState, qualityState, contaminationState
end

local function updateDerivedOilState(spec)
    spec.engineLubricationLevel = calculateMotorOilLubricationLevel(spec.motorOil)
    spec.transmissionHydraulicLubricationLevel = calculateTransmissionHydraulicLubricationLevel(spec.transmissionHydraulicOil)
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
        currentFuelUsageRatio = 0.0,
        consumptionFactor = 0.0,
        fuelSystemCondition = 1.0,
        systemWearFactor = 0.0,
        consumptionInfluence = 0.0,
        wearInfluence = 0.0,
        totalMultiplier = 1.0,
        cloggingToAdd = 0.0,
        cloggingToAddPerInterval = 0.0,
        fuelFilterClogging = 0.0
    }
end

local function createCoolantDebugData()
    return {
        level = M.DEFAULTS.LEVEL,
        quality = M.DEFAULTS.LEVEL,
        coolingSystemCondition = 1.0,
        systemWearFactor = 0.0,
        wearInfluence = 0.0,
        qualityMultiplier = 1.0,
        engineTemperature = 0.0,
        boilCurve = 0.0,
        boilInfluence = 0.0,
        levelLossRate = 0.0,
        levelToReduce = 0.0,
        qualityToReduce = 0.0,
        levelToReducePerInterval = 0.0,
        qualityToReducePerInterval = 0.0
    }
end

local function createBatteryConsumableDebugData()
    return {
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
        duration = ADS_Config.CONSUMPTABLES.VISUAL_INSPECTION_DURATION,
        startTime = 0,
        targetNode = nil,
        targetVehicle = nil,
        wasSoundStarted = false
    }
end

local function getIsTruck(vehicle)
    if vehicle == nil or g_storeManager == nil or vehicle.configFileName == nil then
        return false
    end

    local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    local categoryName = storeItem ~= nil and tostring(storeItem.categoryName or "") or ""
    return string.upper(categoryName) == "TRUCKS"
end

local function getIsVehicleNeedLubricate(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local workProcessSystem = spec ~= nil and spec.systems ~= nil and spec.systems.workprocess or nil
    return type(workProcessSystem) == "table" and workProcessSystem.enabled ~= false
end

local function getIsVehicleNeedBlowOut(vehicle)
    local vehicleType = vehicle.type ~= nil and vehicle.type.name or ""
    return not getIsTruck(vehicle)
        and vehicleType ~= "car"
        and vehicleType ~= "carFillable"
        and vehicleType ~= "motorbike"
end

local function ensureDebugData(spec)
    spec.debugData = spec.debugData or {}
    spec.debugData.engConsumptables = spec.debugData.engConsumptables or {}
    spec.debugData.transmissionHydraulicConsumptables =
        spec.debugData.transmissionHydraulicConsumptables or {}
    spec.debugData.airIntake = spec.debugData.airIntake or createAirIntakeDebugData()
    spec.debugData.airFilter = spec.debugData.airFilter or createAirFilterDebugData()
    spec.debugData.fuelFilter = spec.debugData.fuelFilter or createFuelFilterDebugData()
    spec.debugData.coolant = spec.debugData.coolant or createCoolantDebugData()
    spec.debugData.batteryConsumable =
        spec.debugData.batteryConsumable or createBatteryConsumableDebugData()
    spec.debugData.radiator = spec.debugData.radiator or createRadiatorDebugData()
end

local function resetFieldInspectionState(inspection, completed)
    inspection.isActive = false
    inspection.elapsedTime = completed and inspection.duration or 0
    inspection.startTime = 0
    inspection.targetNode = nil
    inspection.targetVehicle = nil
    inspection.wasSoundStarted = false
end

-- ==========================================================
--                    SCHEMA REGISTRATION
-- ==========================================================

function M.registerSavegameSchema(schemaSavegame, baseKey)
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#radiatorClogging", "Radiator clogging level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#airIntakeClogging", "Air intake clogging level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#lubricationLevel", "Lubrication level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#motorOilLevel", "Motor oil level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#motorOilQuality", "Motor oil quality")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#motorOilContamination", "Motor oil contamination")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#oilFilterClogging", "Oil filter clogging level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#transmissionHydraulicOilLevel", "Transmission and hydraulic oil level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#transmissionHydraulicOilQuality", "Transmission and hydraulic oil quality")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#transmissionHydraulicOilContamination", "Transmission and hydraulic oil contamination")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#transmissionHydraulicOilFilterClogging", "Transmission and hydraulic oil filter clogging level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#airFilterClogging", "Air filter clogging level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#engineAirSupplyLevel", "Engine air supply level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#fuelFilterClogging", "Fuel filter clogging level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#coolantLevel", "Coolant level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#coolantQuality", "Coolant quality")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#batteryHealth", "Battery health")
    schemaSavegame:register(
        XMLValueType.INT,
        baseKey .. "#lastLubricationProcessedDay",
        "Last lubrication processed day"
    )
end

-- ==========================================================
--                    STATE INITIALIZATION
-- ==========================================================

function M.initializeState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local currentDay = g_currentMission ~= nil
        and g_currentMission.environment ~= nil
        and g_currentMission.environment.currentDay
        or 6

    spec.engineLubricationLevel = M.DEFAULTS.LEVEL
    spec.engineAirSupplyLevel = M.DEFAULTS.LEVEL
    spec.motorOil = createOilState()
    spec.oilFilterClogging = M.DEFAULTS.CLOGGING
    spec.airFilterClogging = M.DEFAULTS.CLOGGING
    spec.fuelFilterClogging = M.DEFAULTS.CLOGGING
    spec.coolant = createCoolantState()
    spec.batteryHealth = M.DEFAULTS.BATTERY_HEALTH
    spec.airIntakeClogging = M.DEFAULTS.CLOGGING
    spec.radiatorClogging = M.DEFAULTS.CLOGGING
    spec.lubricationLevel = M.DEFAULTS.LEVEL
    spec.lastLubricationDay = nil
    spec.lastLubricationProcessedDay = currentDay
    spec.transmissionHydraulicLubricationLevel = M.DEFAULTS.LEVEL
    spec.transmissionHydraulicOil = createOilState()
    spec.transmissionHydraulicOilFilterClogging = M.DEFAULTS.CLOGGING
    spec.isVehicleNeedLubricate = false
    spec.isVehicleNeedBlowOut = false
    spec.fieldInspection = createFieldInspectionState()
    ensureDebugData(spec)
end

function M.normalizeState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.motorOil = spec.motorOil or createOilState()
    spec.motorOil.level = sanitizeNumber(spec.motorOil.level, M.DEFAULTS.LEVEL, 0, 1)
    spec.motorOil.quality = sanitizeNumber(spec.motorOil.quality, M.DEFAULTS.LEVEL, 0, 1)
    spec.motorOil.contamination = sanitizeNumber(
        spec.motorOil.contamination,
        M.DEFAULTS.CONTAMINATION,
        0,
        1
    )
    spec.oilFilterClogging = sanitizeNumber(spec.oilFilterClogging, M.DEFAULTS.CLOGGING, 0, 1)
    spec.airFilterClogging = sanitizeNumber(spec.airFilterClogging, M.DEFAULTS.CLOGGING, 0, 1)
    spec.fuelFilterClogging = sanitizeNumber(spec.fuelFilterClogging, M.DEFAULTS.CLOGGING, 0, 1)
    spec.coolant = spec.coolant or createCoolantState()
    spec.coolant.level = sanitizeNumber(spec.coolant.level, M.DEFAULTS.LEVEL, 0, 1)
    spec.coolant.quality = sanitizeNumber(spec.coolant.quality, M.DEFAULTS.LEVEL, 0, 1)
    spec.batteryHealth = sanitizeNumber(
        spec.batteryHealth,
        M.DEFAULTS.BATTERY_HEALTH,
        0.0001,
        1.0
    )
    spec.airIntakeClogging = sanitizeNumber(spec.airIntakeClogging, M.DEFAULTS.CLOGGING, 0)
    spec.radiatorClogging = sanitizeNumber(spec.radiatorClogging, M.DEFAULTS.CLOGGING, 0)
    spec.engineAirSupplyLevel = sanitizeNumber(spec.engineAirSupplyLevel, M.DEFAULTS.LEVEL, 0, 1)
    spec.engineLubricationLevel = sanitizeNumber(spec.engineLubricationLevel, M.DEFAULTS.LEVEL, 0.01, 1)
    spec.lubricationLevel = sanitizeNumber(spec.lubricationLevel, M.DEFAULTS.LEVEL, 0, 1)
    spec.transmissionHydraulicOil = spec.transmissionHydraulicOil or createOilState()
    spec.transmissionHydraulicOil.level = sanitizeNumber(
        spec.transmissionHydraulicOil.level,
        M.DEFAULTS.LEVEL,
        0,
        1
    )
    spec.transmissionHydraulicOil.quality = sanitizeNumber(
        spec.transmissionHydraulicOil.quality,
        M.DEFAULTS.LEVEL,
        0,
        1
    )
    spec.transmissionHydraulicOil.contamination = sanitizeNumber(
        spec.transmissionHydraulicOil.contamination,
        M.DEFAULTS.CONTAMINATION,
        0,
        1
    )
    spec.transmissionHydraulicOilFilterClogging = sanitizeNumber(
        spec.transmissionHydraulicOilFilterClogging,
        M.DEFAULTS.CLOGGING,
        0,
        1
    )
    spec.transmissionHydraulicLubricationLevel = sanitizeNumber(
        spec.transmissionHydraulicLubricationLevel,
        M.DEFAULTS.LEVEL,
        0.01,
        1
    )
    updateDerivedOilState(spec)
    spec.fieldInspection = spec.fieldInspection or createFieldInspectionState()
    ensureDebugData(spec)
end

function M.finalizeLoadedState(vehicle)
    M.normalizeState(vehicle)
    M.updateCapabilities(vehicle)
end

-- ----------------------------------------------------------
--                     STATE MUTATION
-- ----------------------------------------------------------

function M.updateCapabilities(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.isVehicleNeedLubricate = getIsVehicleNeedLubricate(vehicle)
    spec.isVehicleNeedBlowOut = getIsVehicleNeedBlowOut(vehicle)
end

function M.restoreEngineConsumables(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return false
    end

    spec.motorOil = createOilState()
    spec.oilFilterClogging = M.DEFAULTS.CLOGGING
    spec.engineLubricationLevel = M.DEFAULTS.LEVEL
    spec.airFilterClogging = M.DEFAULTS.CLOGGING
    spec.engineAirSupplyLevel = M.DEFAULTS.LEVEL
    return true
end

function M.restoreTransmissionHydraulicConsumables(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return false
    end

    spec.transmissionHydraulicOil = createOilState()
    spec.transmissionHydraulicOilFilterClogging = M.DEFAULTS.CLOGGING
    spec.transmissionHydraulicLubricationLevel = M.DEFAULTS.LEVEL
    return true
end

function M.restoreFuelFilter(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return false
    end

    spec.fuelFilterClogging = M.DEFAULTS.CLOGGING
    return true
end

function M.restoreCoolant(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return false
    end

    spec.coolant = createCoolantState()
    return true
end

function M.restoreBattery(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return false
    end

    spec.batteryHealth = M.DEFAULTS.BATTERY_HEALTH
    if ADS_Electrical ~= nil and ADS_Electrical.rechargeBattery ~= nil then
        ADS_Electrical.rechargeBattery(vehicle)
    end
    return true
end

function M.restoreAfterService(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return false
    end

    spec.radiatorClogging = M.DEFAULTS.CLOGGING
    spec.airIntakeClogging = M.DEFAULTS.CLOGGING
    spec.lubricationLevel = M.DEFAULTS.LEVEL
    M.restoreEngineConsumables(vehicle)
    M.restoreTransmissionHydraulicConsumables(vehicle)
    M.restoreFuelFilter(vehicle)
    M.restoreCoolant(vehicle)
    M.restoreBattery(vehicle)
    if M.raiseDirty(vehicle) then
        M.initializeSyncState(vehicle)
    end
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
    if spec.samples ~= nil and spec.samples.inspection ~= nil then
        g_soundManager:stopSample(spec.samples.inspection)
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

-- ==========================================================
--                      SAVE AND LOAD
-- ==========================================================

function M.saveState(vehicle, xmlFile, key)
    local spec = vehicle.spec_AdvancedDamageSystem
    local motorOil = spec.motorOil or {}
    local transmissionHydraulicOil = spec.transmissionHydraulicOil or {}
    local coolant = spec.coolant or {}
    xmlFile:setValue(key .. "#radiatorClogging", math.max(spec.radiatorClogging or 0, 0))
    xmlFile:setValue(key .. "#airIntakeClogging", math.max(spec.airIntakeClogging or 0, 0))
    xmlFile:setValue(key .. "#lubricationLevel", math.clamp(spec.lubricationLevel or 1.0, 0.0, 1.0))
    xmlFile:setValue(key .. "#motorOilLevel", sanitizeNumber(motorOil.level, 1.0, 0.0, 1.0))
    xmlFile:setValue(key .. "#motorOilQuality", sanitizeNumber(motorOil.quality, 1.0, 0.0, 1.0))
    xmlFile:setValue(
        key .. "#motorOilContamination",
        sanitizeNumber(motorOil.contamination, 0.0, 0.0, 1.0)
    )
    xmlFile:setValue(key .. "#oilFilterClogging", sanitizeNumber(spec.oilFilterClogging, 0.0, 0.0, 1.0))
    xmlFile:setValue(
        key .. "#transmissionHydraulicOilLevel",
        sanitizeNumber(transmissionHydraulicOil.level, 1.0, 0.0, 1.0)
    )
    xmlFile:setValue(
        key .. "#transmissionHydraulicOilQuality",
        sanitizeNumber(transmissionHydraulicOil.quality, 1.0, 0.0, 1.0)
    )
    xmlFile:setValue(
        key .. "#transmissionHydraulicOilContamination",
        sanitizeNumber(transmissionHydraulicOil.contamination, 0.0, 0.0, 1.0)
    )
    xmlFile:setValue(
        key .. "#transmissionHydraulicOilFilterClogging",
        sanitizeNumber(spec.transmissionHydraulicOilFilterClogging, 0.0, 0.0, 1.0)
    )
    xmlFile:setValue(key .. "#airFilterClogging", sanitizeNumber(spec.airFilterClogging, 0.0, 0.0, 1.0))
    xmlFile:setValue(key .. "#engineAirSupplyLevel", sanitizeNumber(spec.engineAirSupplyLevel, 1.0, 0.0, 1.0))
    xmlFile:setValue(key .. "#fuelFilterClogging", sanitizeNumber(spec.fuelFilterClogging, 0.0, 0.0, 1.0))
    xmlFile:setValue(key .. "#coolantLevel", sanitizeNumber(coolant.level, 1.0, 0.0, 1.0))
    xmlFile:setValue(key .. "#coolantQuality", sanitizeNumber(coolant.quality, 1.0, 0.0, 1.0))
    xmlFile:setValue(key .. "#batteryHealth", sanitizeNumber(spec.batteryHealth, 1.0, 0.0001, 1.0))
    xmlFile:setValue(key .. "#lastLubricationProcessedDay", spec.lastLubricationProcessedDay or 0)
end

function M.loadState(vehicle, xmlFile, key)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.radiatorClogging = math.max(xmlFile:getValue(key .. "#radiatorClogging", spec.radiatorClogging), 0)
    spec.airIntakeClogging = math.max(xmlFile:getValue(key .. "#airIntakeClogging", spec.airIntakeClogging), 0)
    spec.lubricationLevel = math.clamp(
        xmlFile:getValue(key .. "#lubricationLevel", spec.lubricationLevel),
        0.0,
        1.0
    )
    spec.motorOil = spec.motorOil or createOilState()
    spec.motorOil.level = sanitizeNumber(
        xmlFile:getValue(key .. "#motorOilLevel", spec.motorOil.level),
        1.0,
        0.0,
        1.0
    )
    spec.motorOil.quality = sanitizeNumber(
        xmlFile:getValue(key .. "#motorOilQuality", spec.motorOil.quality),
        1.0,
        0.0,
        1.0
    )
    spec.motorOil.contamination = sanitizeNumber(
        xmlFile:getValue(key .. "#motorOilContamination", spec.motorOil.contamination),
        0.0,
        0.0,
        1.0
    )
    spec.oilFilterClogging = sanitizeNumber(
        xmlFile:getValue(key .. "#oilFilterClogging", spec.oilFilterClogging),
        0.0,
        0.0,
        1.0
    )
    spec.transmissionHydraulicOil = spec.transmissionHydraulicOil or createOilState()
    spec.transmissionHydraulicOil.level = sanitizeNumber(
        xmlFile:getValue(key .. "#transmissionHydraulicOilLevel", spec.transmissionHydraulicOil.level),
        1.0,
        0.0,
        1.0
    )
    spec.transmissionHydraulicOil.quality = sanitizeNumber(
        xmlFile:getValue(key .. "#transmissionHydraulicOilQuality", spec.transmissionHydraulicOil.quality),
        1.0,
        0.0,
        1.0
    )
    spec.transmissionHydraulicOil.contamination = sanitizeNumber(
        xmlFile:getValue(
            key .. "#transmissionHydraulicOilContamination",
            spec.transmissionHydraulicOil.contamination
        ),
        0.0,
        0.0,
        1.0
    )
    spec.transmissionHydraulicOilFilterClogging = sanitizeNumber(
        xmlFile:getValue(
            key .. "#transmissionHydraulicOilFilterClogging",
            spec.transmissionHydraulicOilFilterClogging
        ),
        0.0,
        0.0,
        1.0
    )
    spec.airFilterClogging = sanitizeNumber(
        xmlFile:getValue(key .. "#airFilterClogging", spec.airFilterClogging),
        0.0,
        0.0,
        1.0
    )
    local derivedAirSupplyLevel = 1.0 - math.max(spec.airIntakeClogging, spec.airFilterClogging)
    spec.engineAirSupplyLevel = sanitizeNumber(
        xmlFile:getValue(key .. "#engineAirSupplyLevel", derivedAirSupplyLevel),
        derivedAirSupplyLevel,
        0.0,
        1.0
    )
    spec.fuelFilterClogging = sanitizeNumber(
        xmlFile:getValue(key .. "#fuelFilterClogging", spec.fuelFilterClogging),
        0.0,
        0.0,
        1.0
    )
    spec.coolant = spec.coolant or createCoolantState()
    spec.coolant.level = sanitizeNumber(
        xmlFile:getValue(key .. "#coolantLevel", spec.coolant.level),
        M.DEFAULTS.LEVEL,
        0.0,
        1.0
    )
    spec.coolant.quality = sanitizeNumber(
        xmlFile:getValue(key .. "#coolantQuality", spec.coolant.quality),
        M.DEFAULTS.LEVEL,
        0.0,
        1.0
    )
    spec.batteryHealth = sanitizeNumber(
        xmlFile:getValue(key .. "#batteryHealth", spec.batteryHealth),
        M.DEFAULTS.BATTERY_HEALTH,
        0.0001,
        1.0
    )
    spec.lastLubricationProcessedDay = xmlFile:getValue(
        key .. "#lastLubricationProcessedDay",
        g_currentMission ~= nil and g_currentMission.environment ~= nil
            and g_currentMission.environment.currentDay
            or spec.lastLubricationProcessedDay
            or 0
    )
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
    local motorOil = spec.motorOil or {}
    local transmissionHydraulicOil = spec.transmissionHydraulicOil or {}
    local coolant = spec.coolant or {}
    streamWriteFloat32(streamId, sanitizeNumber(spec.radiatorClogging, 0, 0))
    streamWriteFloat32(streamId, sanitizeNumber(spec.airIntakeClogging, 0, 0))
    streamWriteFloat32(streamId, sanitizeNumber(spec.lubricationLevel, 1.0, 0.0, 1.0))
    streamWriteFloat32(streamId, sanitizeNumber(motorOil.level, 1.0, 0.0, 1.0))
    streamWriteFloat32(streamId, sanitizeNumber(motorOil.quality, 1.0, 0.0, 1.0))
    streamWriteFloat32(streamId, sanitizeNumber(motorOil.contamination, 0.0, 0.0, 1.0))
    streamWriteFloat32(streamId, sanitizeNumber(spec.oilFilterClogging, 0.0, 0.0, 1.0))
    streamWriteFloat32(streamId, sanitizeNumber(spec.airFilterClogging, 0.0, 0.0, 1.0))
    streamWriteFloat32(streamId, sanitizeNumber(spec.engineAirSupplyLevel, 1.0, 0.0, 1.0))
    streamWriteFloat32(streamId, sanitizeNumber(transmissionHydraulicOil.level, 1.0, 0.0, 1.0))
    streamWriteFloat32(streamId, sanitizeNumber(transmissionHydraulicOil.quality, 1.0, 0.0, 1.0))
    streamWriteFloat32(streamId, sanitizeNumber(transmissionHydraulicOil.contamination, 0.0, 0.0, 1.0))
    streamWriteFloat32(streamId, sanitizeNumber(spec.transmissionHydraulicOilFilterClogging, 0.0, 0.0, 1.0))
    streamWriteFloat32(streamId, sanitizeNumber(spec.fuelFilterClogging, 0.0, 0.0, 1.0))
    streamWriteFloat32(streamId, sanitizeNumber(spec.batteryHealth, 1.0, 0.0001, 1.0))
    streamWriteFloat32(streamId, sanitizeNumber(coolant.level, 1.0, 0.0, 1.0))
    streamWriteFloat32(streamId, sanitizeNumber(coolant.quality, 1.0, 0.0, 1.0))
end

function M.readStream(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.radiatorClogging = sanitizeNumber(streamReadFloat32(streamId), 0, 0)
    spec.airIntakeClogging = sanitizeNumber(streamReadFloat32(streamId), 0, 0)
    spec.lubricationLevel = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    spec.motorOil = spec.motorOil or createOilState()
    spec.motorOil.level = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    spec.motorOil.quality = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    spec.motorOil.contamination = sanitizeNumber(streamReadFloat32(streamId), 0.0, 0.0, 1.0)
    spec.oilFilterClogging = sanitizeNumber(streamReadFloat32(streamId), 0.0, 0.0, 1.0)
    spec.airFilterClogging = sanitizeNumber(streamReadFloat32(streamId), 0.0, 0.0, 1.0)
    spec.engineAirSupplyLevel = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    spec.transmissionHydraulicOil = spec.transmissionHydraulicOil or createOilState()
    spec.transmissionHydraulicOil.level = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    spec.transmissionHydraulicOil.quality = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    spec.transmissionHydraulicOil.contamination = sanitizeNumber(streamReadFloat32(streamId), 0.0, 0.0, 1.0)
    spec.transmissionHydraulicOilFilterClogging = sanitizeNumber(streamReadFloat32(streamId), 0.0, 0.0, 1.0)
    spec.fuelFilterClogging = sanitizeNumber(streamReadFloat32(streamId), 0.0, 0.0, 1.0)
    spec.batteryHealth = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0001, 1.0)
    spec.coolant = spec.coolant or createCoolantState()
    spec.coolant.level = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    spec.coolant.quality = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    updateDerivedOilState(spec)
end

-- ----------------------------------------------------------
--                       UPDATE STREAM
-- ----------------------------------------------------------

function M.writeUpdateStream(vehicle, streamId, dirtyMask)
    local spec = vehicle.spec_AdvancedDamageSystem
    if streamWriteBool(streamId, bitAND(dirtyMask, spec.adsDirtyFlag_fieldcare) ~= 0) then
        M.writeStream(vehicle, streamId)
    end
end

function M.readUpdateStream(vehicle, streamId)
    if streamReadBool(streamId) then
        M.readStream(vehicle, streamId)
    end
end

-- ==========================================================
--                       DIRTY TRACKING
-- ==========================================================

function M.initializeSyncState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local motorOil = spec.motorOil or {}
    local transmissionHydraulicOil = spec.transmissionHydraulicOil or {}
    local coolant = spec.coolant or {}
    spec._lastSyncFieldcare_radiatorClogging = spec.radiatorClogging
    spec._lastSyncFieldcare_airIntakeClogging = spec.airIntakeClogging
    spec._lastSyncFieldcare_lubricationLevel = spec.lubricationLevel
    spec._lastSyncFieldcare_motorOilLevel = motorOil.level
    spec._lastSyncFieldcare_motorOilQuality = motorOil.quality
    spec._lastSyncFieldcare_motorOilContamination = motorOil.contamination
    spec._lastSyncFieldcare_oilFilterClogging = spec.oilFilterClogging
    spec._lastSyncFieldcare_airFilterClogging = spec.airFilterClogging
    spec._lastSyncFieldcare_engineAirSupplyLevel = spec.engineAirSupplyLevel
    spec._lastSyncFieldcare_transmissionHydraulicOilLevel = transmissionHydraulicOil.level
    spec._lastSyncFieldcare_transmissionHydraulicOilQuality = transmissionHydraulicOil.quality
    spec._lastSyncFieldcare_transmissionHydraulicOilContamination = transmissionHydraulicOil.contamination
    spec._lastSyncFieldcare_transmissionHydraulicOilFilterClogging = spec.transmissionHydraulicOilFilterClogging
    spec._lastSyncFieldcare_fuelFilterClogging = spec.fuelFilterClogging
    spec._lastSyncFieldcare_batteryHealth = spec.batteryHealth
    spec._lastSyncFieldcare_coolantLevel = coolant.level
    spec._lastSyncFieldcare_coolantQuality = coolant.quality
end

function M.raiseDirty(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if not canRaiseDirtyFlag(vehicle, spec) then
        return false
    end

    vehicle:raiseDirtyFlags(spec.adsDirtyFlag_fieldcare)
    return true
end

function M.markDirty(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if not canRaiseDirtyFlag(vehicle, spec) then
        return false
    end

    local motorOil = spec.motorOil or {}
    local transmissionHydraulicOil = spec.transmissionHydraulicOil or {}
    local coolant = spec.coolant or {}
    if syncFloatChanged(spec._lastSyncFieldcare_radiatorClogging, spec.radiatorClogging, M.SYNC_EPSILON)
        or syncFloatChanged(
            spec._lastSyncFieldcare_airIntakeClogging,
            spec.airIntakeClogging,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            spec._lastSyncFieldcare_lubricationLevel,
            spec.lubricationLevel,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(spec._lastSyncFieldcare_motorOilLevel, motorOil.level, M.SYNC_EPSILON)
        or syncFloatChanged(spec._lastSyncFieldcare_motorOilQuality, motorOil.quality, M.SYNC_EPSILON)
        or syncFloatChanged(
            spec._lastSyncFieldcare_motorOilContamination,
            motorOil.contamination,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            spec._lastSyncFieldcare_oilFilterClogging,
            spec.oilFilterClogging,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            spec._lastSyncFieldcare_airFilterClogging,
            spec.airFilterClogging,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            spec._lastSyncFieldcare_engineAirSupplyLevel,
            spec.engineAirSupplyLevel,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            spec._lastSyncFieldcare_transmissionHydraulicOilLevel,
            transmissionHydraulicOil.level,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            spec._lastSyncFieldcare_transmissionHydraulicOilQuality,
            transmissionHydraulicOil.quality,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            spec._lastSyncFieldcare_transmissionHydraulicOilContamination,
            transmissionHydraulicOil.contamination,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            spec._lastSyncFieldcare_transmissionHydraulicOilFilterClogging,
            spec.transmissionHydraulicOilFilterClogging,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            spec._lastSyncFieldcare_fuelFilterClogging,
            spec.fuelFilterClogging,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            spec._lastSyncFieldcare_batteryHealth,
            spec.batteryHealth,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            spec._lastSyncFieldcare_coolantLevel,
            coolant.level,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            spec._lastSyncFieldcare_coolantQuality,
            coolant.quality,
            M.SYNC_EPSILON
        ) then
        vehicle:raiseDirtyFlags(spec.adsDirtyFlag_fieldcare)
        M.initializeSyncState(vehicle)
        return true
    end

    return false
end

-- ==========================================================
--                         ENGINE
-- ==========================================================

local function updateMotorLubState(spec, motorLoad, motorTemp, dtMultiplier)
    local C = ADS_Config.CONSUMPTABLES

    spec.motorOil = spec.motorOil or { level = 1.0, quality = 1.0 , contamination = 0.0}
    spec.oilFilterClogging = spec.oilFilterClogging or 0.0
    spec.engineLubricationLevel = spec.engineLubricationLevel or 1.0
    spec.debugData = spec.debugData or {}
    spec.debugData.engConsumptables = spec.debugData.engConsumptables or {}

    local motorLoadFactor = ADS_Utils.calculateQuadraticMultiplier(motorLoad, C.MOTOR_OIL_OVERLOAD_THRESHOLD, false, 1.05)
    local motorTempFactor = ADS_Utils.calculateQuadraticMultiplier(motorTemp, C.MOTOR_OIL_OVERHEAT_THRESHOLD, false, 120)
    local engineCondition = spec.systems ~= nil and spec.systems.engine ~= nil and spec.systems.engine.condition or 1.0
    local engineWearFactor = ADS_Utils.calculateQuadraticMultiplier(engineCondition or 1.0, 0.66, true)

    local loadInfluence = motorLoadFactor * (C.MOTOR_OIL_OVERLOAD_FACTOR or 0)
    local tempInfluence = motorTempFactor * (C.MOTOR_OIL_OVERHEAT_FACTOR or 0)
    local wearInfluence = engineWearFactor * (C.MOTOR_OIL_ENGINE_WEAR_FACTOR or 0)
    local wearMultiplier = 1 + loadInfluence + tempInfluence + wearInfluence

    local levelToReduce = C.MOTOR_OIL_BURN_RATE * wearMultiplier * dtMultiplier
    local qualityToReduce = C.MOTOR_OIL_QUALITY_DEGRADATION_RATE * wearMultiplier * dtMultiplier
    local contaminationToAdd = C.MOTOR_OIL_CONTAMINATION_RATE * wearMultiplier * dtMultiplier

    spec.motorOil.level = math.max(spec.motorOil.level - levelToReduce, 0.0)
    spec.motorOil.quality = math.max(spec.motorOil.quality - qualityToReduce, 0.0)

    local trappedByFilter = contaminationToAdd * math.min(1 - spec.oilFilterClogging, 0.9)
    local passedByFilter = contaminationToAdd - trappedByFilter

    spec.oilFilterClogging = math.min(spec.oilFilterClogging + trappedByFilter, 1.0)
    spec.motorOil.contamination = math.min(spec.motorOil.contamination + passedByFilter, 1.0)

    local levelState, qualityState, contaminationState
    spec.engineLubricationLevel, levelState, qualityState, contaminationState =
        calculateMotorOilLubricationLevel(spec.motorOil)

    local dbg = spec.debugData.engConsumptables
    dbg.motorLoad = motorLoad
    dbg.motorTemp = motorTemp
    dbg.dtMultiplier = dtMultiplier
    dbg.motorLoadFactor = motorLoadFactor
    dbg.motorTempFactor = motorTempFactor
    dbg.engineWearFactor = engineWearFactor
    dbg.loadInfluence = loadInfluence
    dbg.tempInfluence = tempInfluence
    dbg.wearInfluence = wearInfluence
    dbg.wearMultiplier = wearMultiplier
    dbg.levelToReduce = levelToReduce
    dbg.qualityToReduce = qualityToReduce
    dbg.contaminationToAdd = contaminationToAdd
    dbg.filterContamination = trappedByFilter
    dbg.passedByFilter = passedByFilter
    dbg.levelToReducePerInterval = dtMultiplier > 0 and levelToReduce / dtMultiplier or 0
    dbg.qualityToReducePerInterval = dtMultiplier > 0 and qualityToReduce / dtMultiplier or 0
    dbg.contaminationToAddPerInterval = dtMultiplier > 0 and contaminationToAdd / dtMultiplier or 0
    dbg.filterContaminationPerInterval = dtMultiplier > 0 and trappedByFilter / dtMultiplier or 0
    dbg.passedByFilterPerInterval = dtMultiplier > 0 and passedByFilter / dtMultiplier or 0
    dbg.engineLubricationLevel = spec.engineLubricationLevel
    dbg.motorOilLevelState = levelState
    dbg.motorOilQualityState = qualityState
    dbg.motorOilContaminationState = contaminationState
    dbg.motorOilLevel = spec.motorOil.level
    dbg.motorOilQuality = spec.motorOil.quality
    dbg.motorOilContamination = spec.motorOil.contamination
    dbg.oilFilterClogging = spec.oilFilterClogging
end

local function updateAirSupplyState(vehicle, spec, speed, dtMultiplier)
    local C = ADS_Config.CONSUMPTABLES
    local safeDtMultiplier = math.max(tonumber(dtMultiplier) or 0, 0)
    local safeSpeed = math.max(tonumber(speed) or 0, 0)
    local airIntakeClogging = math.clamp(tonumber(spec.airIntakeClogging) or 0, 0.0, 1.0)
    local airFilterClogging = math.clamp(tonumber(spec.airFilterClogging) or 0, 0.0, 1.0)
    local dirtLevel = math.clamp(tonumber(vehicle.getDirtAmount ~= nil and vehicle:getDirtAmount() or 0) or 0, 0.0, 1.0)
    local isOnField = vehicle.getIsOnField ~= nil and vehicle:getIsOnField() or false
    local hasDust = isOnField and spec.isImplementLowered and safeSpeed > 0.1
    local hasDebris = spec.isHarvesting == true

    spec.debugData = spec.debugData or {}
    spec.debugData.airIntake = spec.debugData.airIntake or {}
    spec.debugData.airFilter = spec.debugData.airFilter or {}

    if not spec.isVehicleNeedBlowOut then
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

    local filterMultiplier = 1.0 + (hasDust and 1.0 or 0.0) + (hasDebris and 1.0 or 0.0)
    local filterCloggingToAdd = (C.AIR_FILTER_CLOGGING_RATE or 0) * filterMultiplier * safeDtMultiplier

    airFilterClogging = math.min(airFilterClogging + filterCloggingToAdd, 1.0)
    spec.airIntakeClogging = airIntakeClogging
    spec.airFilterClogging = airFilterClogging
    spec.engineAirSupplyLevel = math.clamp(1.0 - math.max(airFilterClogging, airIntakeClogging), 0.0, 1.0)

    local filterDbg = spec.debugData.airFilter
    filterDbg.isOnField = isOnField
    filterDbg.hasDust = hasDust
    filterDbg.hasDebris = hasDebris
    filterDbg.totalMultiplier = filterMultiplier
    filterDbg.cloggingToAdd = filterCloggingToAdd
    filterDbg.cloggingToAddPerInterval = safeDtMultiplier > 0 and filterCloggingToAdd / safeDtMultiplier or 0
    filterDbg.airFilterClogging = airFilterClogging
end

function M.updateEngineConsumables(self, dt)
    local C = ADS_Config.CONSUMPTABLES
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil or spec.isElectricVehicle or self.getIsMotorStarted == nil or not self:getIsMotorStarted() then
        return
    end

    local motorTemp = spec.engineTemperature or 0
    local motorLoad = spec.dynamicMotorLoad or self:getMotorLoadPercentage() or 0
    local speed = self:getLastSpeed() or 0
   
    local dtMultiplier = ADS_Config.WEAR.BASE_SERVICE_WEAR / (1 - ADS_Config.WEAR.SERVICE_EXPIRED_THRESHOLD) / (60 * 60 * 1000) * dt

    updateMotorLubState(spec, motorLoad, motorTemp, dtMultiplier)
    updateAirSupplyState(self, spec, speed, dtMultiplier)
end

-- ==========================================================
--                HYDRAULIC AND TRANSMISSION
-- ==========================================================

local function hasCVTTransmission(vehicle)
    local motor = vehicle ~= nil and vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    return motor ~= nil and motor.minForwardGearRatio ~= nil
end

local function updateTransmissionHydraulicLubState(spec, motorLoad, transmissionTemp, isCVT, dtMultiplier)
    local C = ADS_Config.CONSUMPTABLES

    spec.transmissionHydraulicOil = spec.transmissionHydraulicOil or { level = 1.0, quality = 1.0, contamination = 0.0 }
    spec.transmissionHydraulicOilFilterClogging = spec.transmissionHydraulicOilFilterClogging or 0.0
    spec.transmissionHydraulicLubricationLevel = spec.transmissionHydraulicLubricationLevel or 1.0
    spec.debugData = spec.debugData or {}
    spec.debugData.transmissionHydraulicConsumptables = spec.debugData.transmissionHydraulicConsumptables or {}

    local transmissionCondition = math.clamp(tonumber(spec.systems ~= nil and spec.systems.transmission ~= nil and spec.systems.transmission.condition or 1.0) or 1.0, 0.0, 1.0)
    local hydraulicsCondition = math.clamp(tonumber(spec.systems ~= nil and spec.systems.hydraulics ~= nil and spec.systems.hydraulics.condition or 1.0) or 1.0, 0.0, 1.0)
    local averageSystemCondition = (transmissionCondition + hydraulicsCondition) * 0.5
    local motorLoadFactor = ADS_Utils.calculateQuadraticMultiplier(motorLoad, C.HYDRAULIC_OIL_OVERLOAD_THRESHOLD, false, 1.05)
    local transmissionTempFactor = isCVT and ADS_Utils.calculateQuadraticMultiplier(transmissionTemp, C.HYDRAULIC_OIL_OVERHEAT_THRESHOLD, false, 120) or 0.0
    local systemWearFactor = ADS_Utils.calculateQuadraticMultiplier(averageSystemCondition, 0.66, true)

    local loadInfluence = motorLoadFactor * (C.HYDRAULIC_OIL_OVERLOAD_FACTOR or 0)
    local tempInfluence = transmissionTempFactor * (C.HYDRAULIC_OIL_OVERHEAT_FACTOR or 0)
    local wearInfluence = systemWearFactor * (C.HYDRAULIC_OIL_SYSTEM_WEAR_FACTOR or 0)
    local wearMultiplier = 1 + loadInfluence + tempInfluence + wearInfluence

    local levelToReduce = C.HYDRAULIC_OIL_BURN_RATE * wearMultiplier * dtMultiplier
    local qualityToReduce = C.HYDRAULIC_OIL_QUALITY_DEGRADATION_RATE * wearMultiplier * dtMultiplier
    local contaminationToAdd = C.HYDRAULIC_OIL_CONTAMINATION_RATE * wearMultiplier * dtMultiplier

    spec.transmissionHydraulicOil.level = math.max(spec.transmissionHydraulicOil.level - levelToReduce, 0.0)
    spec.transmissionHydraulicOil.quality = math.max(spec.transmissionHydraulicOil.quality - qualityToReduce, 0.0)

    local trappedByFilter = contaminationToAdd * math.min(1 - spec.transmissionHydraulicOilFilterClogging, 0.9)
    local passedByFilter = contaminationToAdd - trappedByFilter

    spec.transmissionHydraulicOilFilterClogging = math.min(spec.transmissionHydraulicOilFilterClogging + trappedByFilter, 1.0)
    spec.transmissionHydraulicOil.contamination = math.min(spec.transmissionHydraulicOil.contamination + passedByFilter, 1.0)

    spec.transmissionHydraulicLubricationLevel = calculateTransmissionHydraulicLubricationLevel(spec.transmissionHydraulicOil)

    local dbg = spec.debugData.transmissionHydraulicConsumptables
    dbg.motorLoad = motorLoad
    dbg.transmissionTemp = transmissionTemp
    dbg.isCVT = isCVT
    dbg.dtMultiplier = dtMultiplier
    dbg.motorLoadFactor = motorLoadFactor
    dbg.transmissionTempFactor = transmissionTempFactor
    dbg.transmissionCondition = transmissionCondition
    dbg.hydraulicsCondition = hydraulicsCondition
    dbg.averageSystemCondition = averageSystemCondition
    dbg.systemWearFactor = systemWearFactor
    dbg.loadInfluence = loadInfluence
    dbg.tempInfluence = tempInfluence
    dbg.wearInfluence = wearInfluence
    dbg.wearMultiplier = wearMultiplier
    dbg.levelToReduce = levelToReduce
    dbg.qualityToReduce = qualityToReduce
    dbg.contaminationToAdd = contaminationToAdd
    dbg.filterContamination = trappedByFilter
    dbg.passedByFilter = passedByFilter
    dbg.levelToReducePerInterval = dtMultiplier > 0 and levelToReduce / dtMultiplier or 0
    dbg.qualityToReducePerInterval = dtMultiplier > 0 and qualityToReduce / dtMultiplier or 0
    dbg.contaminationToAddPerInterval = dtMultiplier > 0 and contaminationToAdd / dtMultiplier or 0
    dbg.filterContaminationPerInterval = dtMultiplier > 0 and trappedByFilter / dtMultiplier or 0
    dbg.passedByFilterPerInterval = dtMultiplier > 0 and passedByFilter / dtMultiplier or 0
    dbg.lubricationLevel = spec.transmissionHydraulicLubricationLevel
    dbg.oilLevel = spec.transmissionHydraulicOil.level
    dbg.oilQuality = spec.transmissionHydraulicOil.quality
    dbg.oilContamination = spec.transmissionHydraulicOil.contamination
    dbg.oilFilterClogging = spec.transmissionHydraulicOilFilterClogging
end

function M.updateTransmissionHydraulicConsumables(self, dt)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil or spec.isElectricVehicle or self.getIsMotorStarted == nil or not self:getIsMotorStarted() then
        return
    end

    local motorLoad = spec.dynamicMotorLoad or self:getMotorLoadPercentage() or 0
    local transmissionTemp = spec.transmissionTemperature or 0
    local dtMultiplier = ADS_Config.WEAR.BASE_SERVICE_WEAR / (1 - ADS_Config.WEAR.SERVICE_EXPIRED_THRESHOLD) / (60 * 60 * 1000) * dt

    updateTransmissionHydraulicLubState(spec, motorLoad, transmissionTemp, hasCVTTransmission(self), dtMultiplier)
end

-- ==========================================================
--                       FUEL FILTER
-- ==========================================================

function M.updateFuelFilterConsumable(self, dt)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil or spec.isElectricVehicle or self.getIsMotorStarted == nil or not self:getIsMotorStarted() then
        return
    end

    local C = ADS_Config.CONSUMPTABLES
    local dtMultiplier = ADS_Config.WEAR.BASE_SERVICE_WEAR
        / (1 - ADS_Config.WEAR.SERVICE_EXPIRED_THRESHOLD)
        / (60 * 60 * 1000)
        * dt
    local currentFuelUsageRatio = math.clamp(
        tonumber(spec.fuelState ~= nil and spec.fuelState.currentUsageRatio or 0) or 0,
        0.0,
        1.0
    )
    local fuelSystemCondition = math.clamp(
        tonumber(spec.systems ~= nil and spec.systems.fuel ~= nil and spec.systems.fuel.condition or 1.0) or 1.0,
        0.0,
        1.0
    )
    local consumptionFactor = ADS_Utils.calculateQuadraticMultiplier(
        currentFuelUsageRatio,
        0.0,
        false,
        1.0
    )
    local systemWearFactor = ADS_Utils.calculateQuadraticMultiplier(fuelSystemCondition, 0.66, true)
    local consumptionInfluence = consumptionFactor * (C.FUEL_FILTER_CONSUMPTION_FACTOR or 0)
    local wearInfluence = systemWearFactor * (C.FUEL_FILTER_SYSTEM_WEAR_FACTOR or 0)
    local totalMultiplier = 1.0 + consumptionInfluence + wearInfluence
    local cloggingToAdd = (C.FUEL_FILTER_CLOGGING_RATE or 0) * totalMultiplier * dtMultiplier

    spec.fuelFilterClogging = math.min(
        math.clamp(tonumber(spec.fuelFilterClogging) or 0, 0.0, 1.0) + cloggingToAdd,
        1.0
    )

    ensureDebugData(spec)
    local dbg = spec.debugData.fuelFilter
    dbg.currentFuelUsageRatio = currentFuelUsageRatio
    dbg.consumptionFactor = consumptionFactor
    dbg.fuelSystemCondition = fuelSystemCondition
    dbg.systemWearFactor = systemWearFactor
    dbg.consumptionInfluence = consumptionInfluence
    dbg.wearInfluence = wearInfluence
    dbg.totalMultiplier = totalMultiplier
    dbg.cloggingToAdd = cloggingToAdd
    dbg.cloggingToAddPerInterval = dtMultiplier > 0 and cloggingToAdd / dtMultiplier or 0
    dbg.fuelFilterClogging = spec.fuelFilterClogging
end

-- ==========================================================
--                         COOLANT
-- ==========================================================

local function calculateCoolantBoilInfluence(engineTemperature, C)
    local threshold = tonumber(C.COOLANT_BOIL_OVERHEAT_FACTOR_THRESHOLD) or 105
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
    if spec == nil or spec.isElectricVehicle or self.getIsMotorStarted == nil or not self:getIsMotorStarted() then
        return
    end

    local C = ADS_Config.CONSUMPTABLES
    local dtMultiplier = ADS_Config.WEAR.BASE_SERVICE_WEAR
        / (1 - ADS_Config.WEAR.SERVICE_EXPIRED_THRESHOLD)
        / (60 * 60 * 1000)
        * math.max(tonumber(dt) or 0, 0)
    local coolant = spec.coolant or createCoolantState()
    local coolingSystemCondition = math.clamp(
        tonumber(spec.systems ~= nil and spec.systems.cooling ~= nil and spec.systems.cooling.condition or 1.0) or 1.0,
        0.0,
        1.0
    )
    local systemWearFactor = ADS_Utils.calculateQuadraticMultiplier(
        coolingSystemCondition,
        0.66,
        true
    )
    local wearInfluence = systemWearFactor * math.max(
        tonumber(C.COOLANT_QUALITY_DEGRADATION_WEAR_FACTOR) or 0,
        0
    )
    local qualityMultiplier = 1.0 + wearInfluence
    local engineTemperature = sanitizeNumber(spec.engineTemperature, 20, -80, 160)
    local boilInfluence, boilCurve = calculateCoolantBoilInfluence(engineTemperature, C)
    local levelLossRate = math.max(tonumber(C.COOLANT_LOSS_RATE) or 0, 0) + boilInfluence
    local levelToReduce = levelLossRate * dtMultiplier
    local qualityToReduce = math.max(
        tonumber(C.COOLANT_QUALITY_DEGRADATION_RATE) or 0,
        0
    ) * qualityMultiplier * dtMultiplier

    coolant.level = math.max(sanitizeNumber(coolant.level, M.DEFAULTS.LEVEL, 0, 1) - levelToReduce, 0.0)
    coolant.quality = math.max(sanitizeNumber(coolant.quality, M.DEFAULTS.LEVEL, 0, 1) - qualityToReduce, 0.0)
    spec.coolant = coolant

    ensureDebugData(spec)
    local dbg = spec.debugData.coolant
    dbg.level = coolant.level
    dbg.quality = coolant.quality
    dbg.coolingSystemCondition = coolingSystemCondition
    dbg.systemWearFactor = systemWearFactor
    dbg.wearInfluence = wearInfluence
    dbg.qualityMultiplier = qualityMultiplier
    dbg.engineTemperature = engineTemperature
    dbg.boilCurve = boilCurve
    dbg.boilInfluence = boilInfluence
    dbg.levelLossRate = levelLossRate
    dbg.levelToReduce = levelToReduce
    dbg.qualityToReduce = qualityToReduce
    dbg.levelToReducePerInterval = dtMultiplier > 0 and levelToReduce / dtMultiplier or 0
    dbg.qualityToReducePerInterval = dtMultiplier > 0 and qualityToReduce / dtMultiplier or 0
end

-- ==========================================================
--                         BATTERY
-- ==========================================================

local function calculateBatteryDeepDischargeMultiplier(batterySoc, C)
    local threshold = math.clamp(tonumber(C.BATTERY_DEEP_DISCHARGE_THRESHOLD) or 0, 0.0001, 1.0)
    local maximumMultiplier = math.max(tonumber(C.BATTERY_DEEP_DISCHARGE_FACTOR) or 1.0, 1.0)
    local curve = ADS_Utils.calculateQuadraticMultiplier(batterySoc, threshold, true, 0.0)
    return 1.0 + curve * (maximumMultiplier - 1.0), curve
end

local function calculateBatteryVibrationInfluence(vibState, C)
    local electricalFactors = ADS_Config.WEAR.ELECTRICAL_FACTOR_DATA or {}
    local threshold = tonumber(electricalFactors.VIB_FACTOR_THRESHOLD) or 0.08
    local maximumSignal = math.max(
        tonumber(electricalFactors.VIB_FACTOR_MAX_SIGNAL) or 0.36,
        threshold + 0.001
    )
    local signal = math.max(tonumber(vibState.smoothed) or 0, 0)
    local fieldMultiplier = math.max(tonumber(vibState.fieldMultiplier) or 1.0, 0)
    local strength = math.max(tonumber(C.BATTERY_VIBRATION_FACTOR) or 0, 0)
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

    local C = ADS_Config.CONSUMPTABLES
    local isActive = self.getIsMotorStarted ~= nil and self:getIsMotorStarted() or false
    local baseDegradationRate = math.max(
        tonumber(
            isActive
                and C.BATTERY_ACTIVE_DEGRADATION_RATE
                or C.BATTERY_PASSIVE_DEGRADATION_RATE
        ) or 0,
        0
    )
    local dtMultiplier = ADS_Config.WEAR.BASE_SERVICE_WEAR
        / (1 - ADS_Config.WEAR.SERVICE_EXPIRED_THRESHOLD)
        / (60 * 60 * 1000)
        * math.max(tonumber(dt) or 0, 0)
    local batteryHealth = sanitizeNumber(
        spec.batteryHealth,
        M.DEFAULTS.BATTERY_HEALTH,
        0.0001,
        1.0
    )
    local batterySoc = sanitizeNumber(spec.batterySoc, 1.0, 0.0, 1.0)
    local batteryTempC = sanitizeNumber(spec.batteryTempC, 0, -80, 85)
    local vibState = spec.chassisVibState or {}
    local deepDischargeMultiplier, deepDischargeCurve =
        calculateBatteryDeepDischargeMultiplier(batterySoc, C)
    local vibrationInfluence, vibrationCurve, vibrationSignal, vibrationFieldMultiplier =
        calculateBatteryVibrationInfluence(vibState, C)
    local overheatInfluence, overheatCurve = calculateBatteryOverheatInfluence(batteryTempC, C)
    local totalMultiplier = deepDischargeMultiplier + vibrationInfluence + overheatInfluence
    local healthToReduce = baseDegradationRate * totalMultiplier * dtMultiplier

    spec.batteryHealth = math.max(batteryHealth - healthToReduce, 0.0001)

    ensureDebugData(spec)
    local dbg = spec.debugData.batteryConsumable
    dbg.isActive = isActive
    dbg.baseDegradationRate = baseDegradationRate
    dbg.dtMultiplier = dtMultiplier
    dbg.health = spec.batteryHealth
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
    local C = ADS_Config.CONSUMPTABLES
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    if not spec.isVehicleNeedBlowOut then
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

        local dirtDuration = ((washableSpec.dirtDuration or 0) / 4) * (ADS_Config.WEAR.BASE_SERVICE_WEAR * 10)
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
    local C = ADS_Config.CONSUMPTABLES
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
--                       LUBRICATION
-- ==========================================================

function M.updateLubricationLevel(self, dt)
    local C = ADS_Config.CONSUMPTABLES
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil or not spec.isVehicleNeedLubricate then
        return
    end

    local currentDay = g_currentMission.environment.currentDay
    if spec.lastLubricationProcessedDay == nil then
        spec.lastLubricationProcessedDay = currentDay
        return
    end

    local lubricationReducePerDay = math.max(tonumber(C.LUBRICATION_REDUCE_PER_DAY) or 0, 0)
    if currentDay > spec.lastLubricationProcessedDay and not self:getIsMotorStarted() then
        if lubricationReducePerDay > 0 then
            spec.lubricationLevel = math.max(spec.lubricationLevel - lubricationReducePerDay, 0)
        end
        spec.lastLubricationProcessedDay = currentDay
    end
end

function M.lubricateVehicle(self)
    local C = ADS_Config.CONSUMPTABLES
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    local prevLubricationLevel = tonumber(spec.lubricationLevel) or 0
    spec.lubricationLevel = math.min(prevLubricationLevel + 0.2, 1.0)

    if ADS_Config.TUTORIAL.MESSAGES ~= nil and ADS_Config.TUTORIAL.MESSAGES.NEEDS_LUBRICATION ~= nil and not ADS_Config.TUTORIAL.MESSAGES.NEEDS_LUBRICATION then
        ADS_Config.TUTORIAL.MESSAGES.NEEDS_LUBRICATION = true
    end

    if self.isServer then
        M.raiseDirty(self)
    end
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

    inspection.isActive = true
    inspection.elapsedTime = 0
    inspection.duration = ADS_Config.CONSUMPTABLES.VISUAL_INSPECTION_DURATION
    inspection.startTime = g_time
    inspection.targetVehicle = self
    inspection.wasSoundStarted = false

    local node = self.rootNode
    if (node == nil or node == 0) and self.components ~= nil and self.components[1] ~= nil then
        node = self.components[1].node
    end
    inspection.targetNode = node

    if self.isClient and spec.samples ~= nil and spec.samples.inspection ~= nil then
        g_soundManager:playSample(spec.samples.inspection)
        inspection.wasSoundStarted = true
    end

    if self.isClient and ADS_Hud ~= nil then
        ADS_Hud.showNotification(string.format(g_i18n:getText("ads_field_inspection_progress"), 0), inspection.duration)
    end

    return true
end

-- ==========================================================
--                         REGISTRATION
-- ==========================================================

-- ----------------------------------------------------------
--                    VEHICLE FUNCTIONS
-- ----------------------------------------------------------

function M.registerFunctions(vehicleType)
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
    SpecializationUtil.registerFunction(vehicleType, "updateLubricationLevel", M.updateLubricationLevel)
    SpecializationUtil.registerFunction(vehicleType, "lubricateVehicle", M.lubricateVehicle)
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
end

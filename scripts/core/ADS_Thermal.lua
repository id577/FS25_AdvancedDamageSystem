ADS_Thermal = ADS_Thermal or {}

local M = ADS_Thermal

-- ==========================================================
--                        CONSTANTS
-- ==========================================================

M.DEFAULTS = {
    ENGINE_TEMPERATURE = -99,
    TRANSMISSION_TEMPERATURE = -99,
    THERMOSTAT_STATE = 0,
    THERMOSTAT_HEALTH = 1,
    OIL_COOLER_FLOW = 0,
    RADIATOR_HEALTH = 1,
    FAN_CLUTCH_HEALTH = 1
}

M.SYNC_EPSILON = 0.05

-- ==========================================================
--                     HELPERS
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

local function hasCVTTransmission(vehicle)
    local motor = vehicle:getMotor()
    return motor ~= nil and motor.minForwardGearRatio ~= nil
end

local function getTransmissionHeatRange(vehicle)
    local C = ADS_Config.THERMAL.TRANSMISSION
    local transmissionTypes = AdvancedDamageSystem.TRANSMISSION_TYPES or {}
    local transmissionType = AdvancedDamageSystem.getTransmissionType ~= nil
        and AdvancedDamageSystem.getTransmissionType(vehicle)
        or transmissionTypes.UNKNOWN

    if transmissionType == transmissionTypes.VARIABLE or transmissionType == transmissionTypes.CVT then
        return C.CVT_MIN_HEAT, C.CVT_MAX_HEAT, transmissionType
    end

    if transmissionType == transmissionTypes.POWERSHIFT
        or transmissionType == transmissionTypes.MANUAL_POWERSHIFT
        or transmissionType == transmissionTypes.AUTOMATIC then
        return C.POWERSHIFT_MIN_HEAT, C.POWERSHIFT_MAX_HEAT, transmissionType
    end

    return C.MANUAL_MIN_HEAT, C.MANUAL_MAX_HEAT, transmissionType
end

local function getTransmissionBadLubricationExtraHeat(transmissionType)
    local C = ADS_Config.THERMAL.TRANSMISSION
    local transmissionTypes = AdvancedDamageSystem.TRANSMISSION_TYPES or {}

    if transmissionType == transmissionTypes.MANUAL_POWERSHIFT then
        return C.MANUAL_POWERSHIFT_BAD_LUBRICATION_EXTRA_HEAT
    elseif transmissionType == transmissionTypes.AUTOMATIC then
        return C.AUTOMATIC_BAD_LUBRICATION_EXTRA_HEAT
    elseif transmissionType == transmissionTypes.POWERSHIFT then
        return C.POWERSHIFT_BAD_LUBRICATION_EXTRA_HEAT
    elseif transmissionType == transmissionTypes.VARIABLE or transmissionType == transmissionTypes.CVT then
        return C.CVT_BAD_LUBRICATION_EXTRA_HEAT
    end

    return C.MANUAL_BAD_LUBRICATION_EXTRA_HEAT
end

local function hasCVTAddon(vehicle)
    local spec_CVTaddon = vehicle.spec_CVTaddon
    local cvtAddonConfig = spec_CVTaddon ~= nil and (tonumber(spec_CVTaddon.CVTconfig) or 0) or 0
    local hasActiveCVTAddon = spec_CVTaddon ~= nil
        and spec_CVTaddon.CVTcfgExists
        and cvtAddonConfig ~= 0
        and cvtAddonConfig ~= 8
    return hasActiveCVTAddon
end

local function getSpeedCooling(vehicle)
    local C = ADS_Config.THERMAL
    local speed = sanitizeNumber(vehicle:getLastSpeed(), 0, 0, 1000)
    if speed > C.SPEED_COOLING_MIN_SPEED then
        local speedRatio = math.min((speed - C.SPEED_COOLING_MIN_SPEED) / (C.SPEED_COOLING_MAX_SPEED - C.SPEED_COOLING_MIN_SPEED), 1.0)
        return C.SPEED_COOLING_MAX_EFFECT * speedRatio
    end
    return 0
end

local function canRaiseDirtyFlag(vehicle, spec)
    return vehicle ~= nil and vehicle.isServer and spec ~= nil and spec.adsDirtyFlag_thermal ~= nil
end

local function syncFloatChanged(firstValue, secondValue, epsilon)
    local first = sanitizeNumber(firstValue, 0)
    local second = sanitizeNumber(secondValue, 0)
    return math.abs(first - second) > (epsilon or 0)
end

local function createEngineDebugData()
    return {
        totalHeat = 0,
        totalCooling = 0,
        radiatorCooling = 0,
        speedCooling = 0,
        convectionCooling = 0,
        coolantQuality = 1,
        coolantLevel = 1,
        coolantQualityFactor = 0,
        coolantLevelFactor = 0,
        coolantQualityCoolingReduction = 0,
        coolantLevelCoolingReduction = 0,
        coolantCoolingMultiplier = 1,
        stiction = 0,
        waxSpeed = 0,
        kp = 0
    }
end

local function createTransmissionDebugData()
    return {
        totalHeat = 0,
        transmissionHeat = 0,
        hydraulicHeat = 0,
        hydraulicSteeringHeat = 0,
        hydraulicHoldHeat = 0,
        hydraulicMovementHeat = 0,
        hydraulicHoldMassRatio = 0,
        hydraulicMovementMassRatio = 0,
        totalCooling = 0,
        radiatorCooling = 0,
        speedCooling = 0,
        convectionCooling = 0,
        loadFactor = 0,
        slipFactor = 0,
        pullFactor = 0,
        wheelSlipFactor = 0,
        accFactor = 0,
        speedLimit = 0,
        cvtSlipActive = 0,
        cvtSlipLocked = 0,
        transmissionLubricationHeatFactor = 0,
        transmissionLubricationExtraHeat = 0,
        transmissionBadLubricationExtraHeat = 0,
        hydraulicLubricationHeatFactor = 0,
        hydraulicLubricationExtraHeat = 0,
        extraTransmissionHeat = 0,
        stiction = 0,
        waxSpeed = 0,
        kp = 0
    }
end

-- ==========================================================
--                    SCHEMA REGISTRATION
-- ==========================================================

function M.registerSavegameSchema(schemaSavegame, baseKey)
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#engineTemperature", "Engine Temperature")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#transmissionTemperature", "Transmission Temperature")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#thermostatState", "Engine Thermostat Position")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#oilCoolerFlow", "Transmission Thermostat Position")
end

-- ==========================================================
--                    STATE INITIALIZATION
-- ==========================================================

function M.initializeState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.extraEngineHeat = 0
    spec.extraTransmissionHeat = 0
    spec.engineTemperature = M.DEFAULTS.ENGINE_TEMPERATURE
    spec.rawEngineTemperature = M.DEFAULTS.ENGINE_TEMPERATURE
    spec._netTargetEngineTemp = nil
    spec.radiatorHealth = M.DEFAULTS.RADIATOR_HEALTH
    spec.fanClutchHealth = M.DEFAULTS.FAN_CLUTCH_HEALTH
    spec.thermostatState = M.DEFAULTS.THERMOSTAT_STATE
    spec.thermostatHealth = M.DEFAULTS.THERMOSTAT_HEALTH
    spec.thermostatStuckedPosition = nil
    spec.engTermPID = {
        integral = 0,
        lastError = 0
    }
    spec.transmissionTemperature = M.DEFAULTS.TRANSMISSION_TEMPERATURE
    spec.rawTransmissionTemperature = M.DEFAULTS.TRANSMISSION_TEMPERATURE
    spec._netTargetTransmissionTemp = nil
    spec.oilCoolerFlow = M.DEFAULTS.OIL_COOLER_FLOW
    spec.transmissionThermostatHealth = M.DEFAULTS.THERMOSTAT_HEALTH
    spec.transmissionThermostatStuckedPosition = nil
    spec.transTermPID = {
        integral = 0,
        lastError = 0
    }
    spec.debugData = spec.debugData or {}
    spec.debugData.engineTemp = createEngineDebugData()
    spec.debugData.transmissionTemp = createTransmissionDebugData()
end

function M.normalizeState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.engineTemperature = sanitizeNumber(spec.engineTemperature, M.DEFAULTS.ENGINE_TEMPERATURE, -99, 160)
    spec.rawEngineTemperature = sanitizeNumber(spec.rawEngineTemperature, spec.engineTemperature, -99, 160)
    spec.transmissionTemperature = sanitizeNumber(
        spec.transmissionTemperature,
        spec.engineTemperature,
        -99,
        180
    )
    spec.rawTransmissionTemperature = sanitizeNumber(
        spec.rawTransmissionTemperature,
        spec.transmissionTemperature,
        -99,
        180
    )
    spec.thermostatState = sanitizeNumber(spec.thermostatState, M.DEFAULTS.THERMOSTAT_STATE, 0, 1)
    spec.thermostatHealth = sanitizeNumber(spec.thermostatHealth, M.DEFAULTS.THERMOSTAT_HEALTH, 0, 1)
    spec.oilCoolerFlow = sanitizeNumber(spec.oilCoolerFlow, M.DEFAULTS.OIL_COOLER_FLOW, 0, 1)
    spec.transmissionThermostatHealth = sanitizeNumber(
        spec.transmissionThermostatHealth,
        M.DEFAULTS.THERMOSTAT_HEALTH,
        0,
        1
    )
    spec.engTermPID = spec.engTermPID or { integral = 0, lastError = 0 }
    spec.transTermPID = spec.transTermPID or { integral = 0, lastError = 0 }
    spec.engTermPID.mechPos = spec.thermostatState
    spec.transTermPID.mechPos = spec.oilCoolerFlow
    spec.debugData = spec.debugData or {}
    spec.debugData.engineTemp = spec.debugData.engineTemp or createEngineDebugData()
    spec.debugData.transmissionTemp = spec.debugData.transmissionTemp or createTransmissionDebugData()
end

function M.finalizeLoadedState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    M.normalizeState(vehicle)
    spec.rawEngineTemperature = spec.engineTemperature
    spec.rawTransmissionTemperature = spec.transmissionTemperature
end

-- ----------------------------------------------------------
--                     STATE MUTATION
-- ----------------------------------------------------------

function M.setExtraEngineHeat(vehicle, value)
    vehicle.spec_AdvancedDamageSystem.extraEngineHeat = value
end

function M.setExtraTransmissionHeat(vehicle, value)
    vehicle.spec_AdvancedDamageSystem.extraTransmissionHeat = value
end

function M.setThermostatHealth(vehicle, value)
    vehicle.spec_AdvancedDamageSystem.thermostatHealth = value
end

function M.setRadiatorHealth(vehicle, value)
    vehicle.spec_AdvancedDamageSystem.radiatorHealth = value
end

function M.setFanClutchHealth(vehicle, value)
    vehicle.spec_AdvancedDamageSystem.fanClutchHealth = value
end

function M.setThermostatStuckPosition(vehicle, value)
    vehicle.spec_AdvancedDamageSystem.thermostatStuckedPosition = value
end

-- ==========================================================
--                      SAVE AND LOAD
-- ==========================================================

function M.saveState(vehicle, xmlFile, key)
    local spec = vehicle.spec_AdvancedDamageSystem
    xmlFile:setValue(key .. "#engineTemperature", sanitizeNumber(spec.engineTemperature, 20, -80, 160))
    xmlFile:setValue(
        key .. "#transmissionTemperature",
        sanitizeNumber(spec.transmissionTemperature, 20, -80, 180)
    )
    xmlFile:setValue(key .. "#thermostatState", sanitizeNumber(spec.thermostatState, 0, 0, 1))
    xmlFile:setValue(key .. "#oilCoolerFlow", sanitizeNumber(spec.oilCoolerFlow, 0, 0, 1))
end

function M.loadState(vehicle, xmlFile, key)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.engineTemperature = sanitizeNumber(
        xmlFile:getValue(key .. "#engineTemperature", spec.engineTemperature),
        20,
        -80,
        160
    )
    spec.transmissionTemperature = sanitizeNumber(
        xmlFile:getValue(key .. "#transmissionTemperature", spec.transmissionTemperature),
        spec.engineTemperature,
        -80,
        180
    )
    spec.thermostatState = sanitizeNumber(
        xmlFile:getValue(key .. "#thermostatState", spec.thermostatState),
        spec.thermostatState or 0,
        0,
        1
    )
    spec.oilCoolerFlow = sanitizeNumber(
        xmlFile:getValue(key .. "#oilCoolerFlow", spec.oilCoolerFlow),
        spec.oilCoolerFlow or 0,
        0,
        1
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
    streamWriteFloat32(streamId, sanitizeNumber(spec.rawEngineTemperature, 20, -80, 160))
    streamWriteFloat32(streamId, sanitizeNumber(spec.rawTransmissionTemperature, 20, -80, 180))
    streamWriteFloat32(streamId, sanitizeNumber(spec.thermostatState, 0, 0, 1))
    streamWriteFloat32(streamId, sanitizeNumber(spec.oilCoolerFlow, 0, 0, 1))
end

function M.readStream(vehicle, streamId, initializeSmoothedTemperatures)
    local spec = vehicle.spec_AdvancedDamageSystem
    local engineTemperature = sanitizeNumber(streamReadFloat32(streamId), 20, -80, 160)
    local transmissionTemperature = sanitizeNumber(streamReadFloat32(streamId), engineTemperature, -80, 180)
    spec.rawEngineTemperature = engineTemperature
    spec.rawTransmissionTemperature = transmissionTemperature
    spec._netTargetEngineTemp = engineTemperature
    spec._netTargetTransmissionTemp = transmissionTemperature
    if initializeSmoothedTemperatures then
        spec.engineTemperature = engineTemperature
        spec.transmissionTemperature = transmissionTemperature
    end
    spec.thermostatState = sanitizeNumber(streamReadFloat32(streamId), 0, 0, 1)
    spec.oilCoolerFlow = sanitizeNumber(streamReadFloat32(streamId), 0, 0, 1)
    if spec.engTermPID ~= nil then
        spec.engTermPID.mechPos = spec.thermostatState
    end
    if spec.transTermPID ~= nil then
        spec.transTermPID.mechPos = spec.oilCoolerFlow
    end
end

-- ----------------------------------------------------------
--                       UPDATE STREAM
-- ----------------------------------------------------------

function M.writeUpdateStream(vehicle, streamId, dirtyMask)
    local spec = vehicle.spec_AdvancedDamageSystem
    if streamWriteBool(streamId, bitAND(dirtyMask, spec.adsDirtyFlag_thermal) ~= 0) then
        M.writeStream(vehicle, streamId)
    end
end

function M.readUpdateStream(vehicle, streamId)
    if streamReadBool(streamId) then
        M.readStream(vehicle, streamId, false)
    end
end

-- ==========================================================
--                       DIRTY TRACKING
-- ==========================================================

function M.initializeSyncState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec._lastSyncThermal_rawEngineTemperature = spec.rawEngineTemperature
    spec._lastSyncThermal_rawTransmissionTemperature = spec.rawTransmissionTemperature
    spec._lastSyncThermal_thermostatState = spec.thermostatState
    spec._lastSyncThermal_transmissionThermostatState = spec.oilCoolerFlow
end

function M.raiseDirty(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if not canRaiseDirtyFlag(vehicle, spec) then
        return false
    end

    vehicle:raiseDirtyFlags(spec.adsDirtyFlag_thermal)
    M.initializeSyncState(vehicle)
    return true
end

function M.markDirty(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not canRaiseDirtyFlag(vehicle, spec) then
        return false
    end

    if syncFloatChanged(
            spec._lastSyncThermal_rawEngineTemperature,
            spec.rawEngineTemperature,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            spec._lastSyncThermal_rawTransmissionTemperature,
            spec.rawTransmissionTemperature,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            spec._lastSyncThermal_thermostatState,
            spec.thermostatState,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            spec._lastSyncThermal_transmissionThermostatState,
            spec.oilCoolerFlow,
            M.SYNC_EPSILON
        ) then
        return M.raiseDirty(vehicle)
    end

    return false
end

-- ==========================================================
--                    THERMAL PROCESSING
-- ==========================================================

function M.updateThermalSystems(vehicle, dt)
    local motor = vehicle:getMotor()
    if not motor then return end

    local spec = vehicle.spec_AdvancedDamageSystem
    local vehicleHaveCVT = hasCVTTransmission(vehicle)

    local isMotorStarted = vehicle:getIsMotorStarted()
    local motorLoad = sanitizeNumber(spec.dynamicMotorLoad or vehicle:getMotorLoadPercentage(), 0, 0, 1.5)
    local motorRpm = sanitizeNumber(vehicle:getMotorRpmPercentage(), 0, 0, 1.5)
    local dirt = sanitizeNumber(spec.radiatorClogging, 0, 0, 1)
    local eviromentTemp = 20
    if g_currentMission ~= nil and g_currentMission.environment ~= nil and g_currentMission.environment.weather ~= nil and g_currentMission.environment.weather.forecast ~= nil then
        local weather = g_currentMission.environment.weather.forecast:getCurrentWeather()
        eviromentTemp = sanitizeNumber(weather ~= nil and weather.temperature or nil, 20, -80, 80)
    end

    spec.engineTemperature = sanitizeNumber(spec.engineTemperature, eviromentTemp, -80, 160)
    spec.rawEngineTemperature = sanitizeNumber(spec.rawEngineTemperature, eviromentTemp, -80, 160)
    spec.transmissionTemperature = sanitizeNumber(spec.transmissionTemperature, eviromentTemp, -80, 180)
    spec.rawTransmissionTemperature = sanitizeNumber(spec.rawTransmissionTemperature, eviromentTemp, -80, 180)
    spec.thermostatState = sanitizeNumber(spec.thermostatState, 0, 0, 1)
    spec.oilCoolerFlow = sanitizeNumber(spec.oilCoolerFlow, 0, 0, 1)

    if spec.engineTemperature < eviromentTemp or (g_sleepManager.isSleeping and not isMotorStarted) then spec.engineTemperature = eviromentTemp end
    if spec.rawEngineTemperature < eviromentTemp or (g_sleepManager.isSleeping and not isMotorStarted) then spec.rawEngineTemperature = eviromentTemp end
    if spec.transmissionTemperature < eviromentTemp or (g_sleepManager.isSleeping and not isMotorStarted) then spec.transmissionTemperature = eviromentTemp end
    if spec.rawTransmissionTemperature < eviromentTemp or (g_sleepManager.isSleeping and not isMotorStarted) then spec.rawTransmissionTemperature = eviromentTemp end

    if not spec.isElectricVehicle then
        vehicle:updateEngineThermalModel(dt, spec, isMotorStarted, motorLoad, eviromentTemp, dirt)
    end

    if vehicleHaveCVT and hasCVTAddon(vehicle) then
        spec.rawTransmissionTemperature = sanitizeNumber(vehicle.spec_motorized.motorTemperature.value, spec.rawEngineTemperature, -80, 180)
    else
        vehicle:updateTransmissionThermalModel(dt, spec, isMotorStarted, motorLoad, motorRpm, eviromentTemp, dirt, vehicleHaveCVT)
    end
end

function M.getSmoothedTemperature(vehicle, dt)
    local C = ADS_Config.THERMAL
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    local safeDt = sanitizeNumber(dt, 0, 0)
    local alpha = safeDt / (C.TAU + safeDt)
    local eviromentTemp = 20
    if g_currentMission ~= nil and g_currentMission.environment ~= nil and g_currentMission.environment.weather ~= nil and g_currentMission.environment.weather.forecast ~= nil then
        local weather = g_currentMission.environment.weather.forecast:getCurrentWeather()
        eviromentTemp = sanitizeNumber(weather ~= nil and weather.temperature or nil, 20, -80, 80)
    end
    local snapThreshold = 5.0

    local rawEngineTemperature = sanitizeNumber(spec.rawEngineTemperature, eviromentTemp, -80, 160)
    local currentEngineTemperature = sanitizeNumber(spec.engineTemperature, rawEngineTemperature, -80, 160)
    if math.abs(rawEngineTemperature - currentEngineTemperature) >= snapThreshold then
        spec.engineTemperature = math.max(rawEngineTemperature, eviromentTemp)
    else
        spec.engineTemperature = math.max(currentEngineTemperature + alpha * (rawEngineTemperature - currentEngineTemperature), eviromentTemp)
    end

    local rawTransmissionTemperature = sanitizeNumber(spec.rawTransmissionTemperature, eviromentTemp, -80, 180)
    local currentTransmissionTemperature = sanitizeNumber(spec.transmissionTemperature, rawTransmissionTemperature, -80, 180)
    if math.abs(rawTransmissionTemperature - currentTransmissionTemperature) >= snapThreshold then
        spec.transmissionTemperature = math.max(rawTransmissionTemperature, eviromentTemp)
    else
        spec.transmissionTemperature = math.max(currentTransmissionTemperature + alpha * (rawTransmissionTemperature - currentTransmissionTemperature), eviromentTemp)
    end
end

-- ==========================================================
--                     ENGINE
-- ==========================================================

local function getEngineHeat(vehicle, spec, motorLoad, isMotorStarted)
    local thermalConfig = ADS_Config.THERMAL
    local C = thermalConfig.ENGINE
    if isMotorStarted == false then
        return 0, 0, 0
    end

    local engineMaxHeat = C.MAX_HEAT + sanitizeNumber(spec.extraEngineHeat, 0, -C.MAX_HEAT, 1000)
    local rawEngineTemperature = sanitizeNumber(spec.rawEngineTemperature, 20, -80, 160)
    local warmBoost = rawEngineTemperature < C.WARMING_BOOST_THRESHOLD
        and thermalConfig.WARMING_BOOST_POWER
        or 1.0

    local heat = (C.MIN_HEAT
        + math.clamp(motorLoad, C.LOAD_FACTOR_MIN, C.LOAD_FACTOR_MAX) * (engineMaxHeat - C.MIN_HEAT))
        * warmBoost
    local lubricationHeatFactor = 0
    local lubricationExtraHeat = 0
    local engineLubricationLevel = sanitizeNumber(spec.engineLubricationLevel, 1.0, 0.0, 1.0)

    if engineLubricationLevel < C.BAD_LUBRICATION_THRESHOLD then
        lubricationHeatFactor = ADS_Utils.calculateQuadraticMultiplier(
            engineLubricationLevel,
            C.BAD_LUBRICATION_THRESHOLD,
            true
        )
        lubricationExtraHeat = heat
            * math.clamp(motorLoad, 0.0, C.LOAD_FACTOR_MAX)
            * lubricationHeatFactor
            * C.BAD_LUBRICATION_EXTRA_HEAT
        heat = heat + lubricationExtraHeat
    end

    return heat, lubricationHeatFactor, lubricationExtraHeat
end

local function getCoolantCoolingState(spec, thermalConfig, C)
    local coolant = spec.coolant or {}
    local coolantQuality = sanitizeNumber(coolant.quality, 1.0, 0.0, 1.0)
    local coolantLevel = sanitizeNumber(coolant.level, 1.0, 0.0, 1.0)
    local qualityFactor = ADS_Utils.calculateQuadraticMultiplier(
        coolantQuality,
        thermalConfig.COOLANT_BAD_QUALITY_THRESHOLD,
        true,
        0.0
    )
    local levelFactor = ADS_Utils.calculateQuadraticMultiplier(
        coolantLevel,
        thermalConfig.COOLANT_LOW_LEVEL_THRESHOLD,
        true,
        0.0
    )
    local qualityReduction = math.min(
        qualityFactor * math.clamp(
            tonumber(C.BAD_COOLANT_QUALITY_MAX_COOLING_REDUCTION) or 0,
            0.0,
            1.0
        ),
        1.0
    )
    local levelReduction = math.min(
        levelFactor * math.clamp(
            tonumber(C.LOW_COOLANT_LEVEL_MAX_COOLING_REDUCTION) or 0,
            0.0,
            1.0
        ),
        1.0
    )
    local coolingMultiplier = math.clamp(
        (1.0 - qualityReduction) * (1.0 - levelReduction),
        0.0,
        1.0
    )

    return coolantQuality,
        coolantLevel,
        qualityFactor,
        levelFactor,
        qualityReduction,
        levelReduction,
        coolingMultiplier
end

local function getEngineCooling(vehicle, spec, eviromentTemp, dirt, isMotorStarted)
    local thermalConfig = ADS_Config.THERMAL
    local C = thermalConfig.ENGINE
    local rawEngineTemperature = sanitizeNumber(spec.rawEngineTemperature, eviromentTemp, -80, 160)
    local deltaTemp = math.max(0, rawEngineTemperature - eviromentTemp)
    local convectionCooling = thermalConfig.CONVECTION_FACTOR * (deltaTemp ^ thermalConfig.DELTATEMP_FACTOR_DEGREE)
    local speedCooling = getSpeedCooling(vehicle)
    local coolantQuality,
        coolantLevel,
        coolantQualityFactor,
        coolantLevelFactor,
        coolantQualityCoolingReduction,
        coolantLevelCoolingReduction,
        coolantCoolingMultiplier = getCoolantCoolingState(spec, thermalConfig, C)

    if isMotorStarted == false then
        if (spec.engineTemperature or -99) < C.PID_TARGET_TEMP then
            return convectionCooling / thermalConfig.COOLING_SLOWDOWN_POWER,
                0,
                convectionCooling,
                speedCooling,
                coolantQuality,
                coolantLevel,
                coolantQualityFactor,
                coolantLevelFactor,
                coolantQualityCoolingReduction,
                coolantLevelCoolingReduction,
                coolantCoolingMultiplier
        else
            return convectionCooling,
                0,
                convectionCooling,
                speedCooling,
                coolantQuality,
                coolantLevel,
                coolantQualityFactor,
                coolantLevelFactor,
                coolantQualityCoolingReduction,
                coolantLevelCoolingReduction,
                coolantCoolingMultiplier
        end
    end

    local brokenFanModifier = 1.0
    local fanClutchHealth = sanitizeNumber(spec.fanClutchHealth, 1.0, 0, 1)
    if fanClutchHealth < 1.0 then
        local speed = sanitizeNumber(vehicle:getLastSpeed(), 0, 0, 1000)
        if speed < C.SPEED_COOLING_MIN_SPEED then
            local speedK = 1 - speed / C.SPEED_COOLING_MIN_SPEED
            brokenFanModifier = 1 - math.min(speedK * (1 - fanClutchHealth), 0.5)
        end
    end

    local radiatorHealth = sanitizeNumber(spec.radiatorHealth, 1.0, 0, 1)
    local thermostatState = sanitizeNumber(spec.thermostatState, 0, 0, 1)
    local dirtRadiatorMaxCooling = (C.RADIATOR_MAX_COOLING * radiatorHealth)
        * (1 - thermalConfig.MAX_DIRT_INFLUENCE * (dirt ^ 3))
        * brokenFanModifier
    local radiatorCooling = math.max(dirtRadiatorMaxCooling * thermostatState, C.RADIATOR_MIN_COOLING)
        * (deltaTemp ^ thermalConfig.DELTATEMP_FACTOR_DEGREE)
        * coolantCoolingMultiplier
    return (radiatorCooling + convectionCooling) * (1 + speedCooling),
        radiatorCooling,
        convectionCooling,
        speedCooling,
        coolantQuality,
        coolantLevel,
        coolantQualityFactor,
        coolantLevelFactor,
        coolantQualityCoolingReduction,
        coolantLevelCoolingReduction,
        coolantCoolingMultiplier
end

function M.updateEngineThermalModel(vehicle, dt, spec, isMotorStarted, motorLoad, eviromentTemp, dirt)
    local thermalConfig = ADS_Config.THERMAL
    local C = thermalConfig.ENGINE
    local heat, cooling = 0, 0
    local radiatorCooling, convectionCooling = 0, 0
    local speedCooling = 0
    local lubricationHeatFactor, lubricationExtraHeat = 0, 0
    local coolantQuality, coolantLevel = 1, 1
    local coolantQualityFactor, coolantLevelFactor = 0, 0
    local coolantQualityCoolingReduction, coolantLevelCoolingReduction = 0, 0
    local coolantCoolingMultiplier = 1

    heat, lubricationHeatFactor, lubricationExtraHeat = getEngineHeat(vehicle, spec, motorLoad, isMotorStarted)
    cooling,
        radiatorCooling,
        convectionCooling,
        speedCooling,
        coolantQuality,
        coolantLevel,
        coolantQualityFactor,
        coolantLevelFactor,
        coolantQualityCoolingReduction,
        coolantLevelCoolingReduction,
        coolantCoolingMultiplier = getEngineCooling(vehicle, spec, eviromentTemp, dirt, isMotorStarted)

    local safeDt = sanitizeNumber(dt, 0, 0)
    spec.rawEngineTemperature = sanitizeNumber(
        spec.rawEngineTemperature + (heat - cooling) * (safeDt / 1000) * thermalConfig.TEMPERATURE_CHANGE_SPEED,
        eviromentTemp,
        -80,
        160
    )
    spec.rawEngineTemperature = math.max(spec.rawEngineTemperature, eviromentTemp)

    local dbg = spec.debugData.engineTemp

    local rawEngineTemp = sanitizeNumber(spec.rawEngineTemperature or spec.engineTemperature, eviromentTemp, -80, 160)
    if isMotorStarted and rawEngineTemp > C.THERMOSTAT_MIN_TEMP then
        spec.thermostatState = M.getNewTermostatState(dt, rawEngineTemp, C.PID_TARGET_TEMP, spec.engTermPID, spec.thermostatHealth, spec.year, spec.thermostatStuckedPosition, dbg)
    else
        spec.thermostatState = 0.0
        spec.engTermPID.integral = 0
        spec.engTermPID.lastError = 0

        dbg.kp = 0
        dbg.stiction = 0
        dbg.waxSpeed = 0
    end

    dbg.totalHeat = heat
    dbg.lubricationHeatFactor = lubricationHeatFactor
    dbg.lubricationExtraHeat = lubricationExtraHeat
    dbg.totalCooling = cooling
    dbg.radiatorCooling = radiatorCooling
    dbg.speedCooling = speedCooling
    dbg.convectionCooling = convectionCooling
    dbg.coolantQuality = coolantQuality
    dbg.coolantLevel = coolantLevel
    dbg.coolantQualityFactor = coolantQualityFactor
    dbg.coolantLevelFactor = coolantLevelFactor
    dbg.coolantQualityCoolingReduction = coolantQualityCoolingReduction
    dbg.coolantLevelCoolingReduction = coolantLevelCoolingReduction
    dbg.coolantCoolingMultiplier = coolantCoolingMultiplier

    return dbg
end

-- ==========================================================
--                     TRANSMISSION
-- ==========================================================

local function getTransmissionHeat(vehicle, spec, isMotorStarted, motorLoad, motorRpm, isCVT)
    local thermalConfig = ADS_Config.THERMAL
    local C = thermalConfig.TRANSMISSION
    local motor = vehicle:getMotor()
    local minHeat, maxHeat, transmissionType = getTransmissionHeatRange(vehicle)
    local badLubricationExtraHeat = getTransmissionBadLubricationExtraHeat(transmissionType)

    local externalTorque = sanitizeNumber(motor.motorExternalTorque, 0, -1000000, 1000000)
    local peakMotorTorque = sanitizeNumber(motor.peakMotorTorque, 1, 0.001, 1000000)
    local loadFactor = math.clamp(motorLoad - externalTorque / peakMotorTorque, minHeat, C.LOAD_FACTOR_MAX)
    local slipFactor = C.SLIP_FACTOR
    local wheelSlipFactor = C.WHEEL_SLIP_FACTOR
    local accFactor = C.ACCELERATION_FACTOR
    local cvtSlipActive = false
    local cvtSlipLocked = false
    local lubricationHeatFactor = 0
    local lubricationExtraHeat = 0

    if isMotorStarted == false then
        return 0,
            loadFactor,
            slipFactor,
            wheelSlipFactor,
            accFactor,
            cvtSlipActive,
            cvtSlipLocked,
            lubricationHeatFactor,
            lubricationExtraHeat,
            badLubricationExtraHeat
    end

    local accelerationAxis = vehicle.getAccelerationAxis ~= nil and sanitizeNumber(vehicle:getAccelerationAxis(), 0, -1, 1) or 0
    local cruiseControlAxis = vehicle.getCruiseControlAxis ~= nil and sanitizeNumber(vehicle:getCruiseControlAxis(), 0, -1, 1) or 0

    if accelerationAxis > 0 or cruiseControlAxis > 0 then
        local rotAcceleration = sanitizeNumber(motor.motorRotAccelerationSmoothed, 0, -1000000, 1000000)
        local rotAccelerationLimit = sanitizeNumber(motor.motorRotationAccelerationLimit, 1, 0.001, 1000000)
        accFactor = math.clamp(
            C.ACCELERATION_HEAT_MULTIPLIER
                * motorRpm
                * math.clamp(rotAcceleration / rotAccelerationLimit, 0.0, 1.0),
            C.ACCELERATION_FACTOR,
            C.ACCELERATION_FACTOR_MAX
        )
    end

    if isCVT and spec.activeEffects.CVT_SLIP_EFFECT ~= nil and spec.activeEffects.CVT_SLIP_EFFECT.value > 0 then
        cvtSlipActive = true
        local maxForwardSpeed = sanitizeNumber(motor:getMaximumForwardSpeed(), 1, 0.001, 1000)
        local curSpeed = math.min(sanitizeNumber(motor.vehicle:getLastSpeed(), 0, 0, 1000) / (maxForwardSpeed * 3.6), 1.0)
        local minGearRatio, maxGearRatio = motor:getMinMaxGearRatio()
        minGearRatio = sanitizeNumber(minGearRatio, 1, 0.001, 1000000)
        local gearRatio = sanitizeNumber(motor.gearRatio, minGearRatio, 0.01, 1000000)
        local isSliping = (1 - minGearRatio / gearRatio <= C.CVT_SLIP_LOCK_RATIO_THRESHOLD)
            and curSpeed < C.CVT_SLIP_MAX_SPEED_RATIO
        if isSliping then
            cvtSlipLocked = true
            slipFactor = slipFactor * C.CVT_SLIP_FACTOR
        end
    end

    if spec.wheelSlipIntensity ~= nil and spec.wheelSlipIntensity > C.WHEEL_SLIP_THRESHOLD then
        local wheelSlipIntensity = sanitizeNumber(spec.wheelSlipIntensity, 0, 0, 10)
        local avgTireGroundFrictionCoeff = sanitizeNumber(spec.avgTireGroundFrictionCoeff, 0, 0, 10)
        wheelSlipFactor = math.min(
            wheelSlipFactor
                + (wheelSlipIntensity / C.WHEEL_SLIP_INTENSITY_DIVISOR)
                * (avgTireGroundFrictionCoeff ^ 2),
            C.WHEEL_SLIP_FACTOR_MAX
        )
    end

    maxHeat = maxHeat + sanitizeNumber(spec.extraTransmissionHeat, 0, -maxHeat, 1000)
    local rawTransmissionTemperature = sanitizeNumber(spec.rawTransmissionTemperature, 20, -80, 180)
    local warmBoost = rawTransmissionTemperature < C.WARMING_BOOST_THRESHOLD
        and thermalConfig.WARMING_BOOST_POWER
        or 1.0
    local heat = minHeat + (maxHeat - minHeat) * loadFactor * slipFactor * accFactor * wheelSlipFactor * warmBoost

    local lubricationLevel = sanitizeNumber(spec.transmissionHydraulicLubricationLevel, 1.0, 0.0, 1.0)
    if lubricationLevel < C.BAD_LUBRICATION_THRESHOLD then
        lubricationHeatFactor = ADS_Utils.calculateQuadraticMultiplier(
            lubricationLevel,
            C.BAD_LUBRICATION_THRESHOLD,
            true
        )
        lubricationExtraHeat = heat
            * math.clamp(motorLoad, 0.0, 1.0)
            * lubricationHeatFactor
            * badLubricationExtraHeat
        heat = heat + lubricationExtraHeat
    end

    return heat,
        loadFactor,
        slipFactor,
        wheelSlipFactor,
        accFactor,
        cvtSlipActive,
        cvtSlipLocked,
        lubricationHeatFactor,
        lubricationExtraHeat,
        badLubricationExtraHeat
end

local function getHydraulicHeat(vehicle, spec, isMotorStarted)
    local C = ADS_Config.THERMAL.HYDRAULIC
    local steeringHeat = 0
    local holdHeat = 0
    local movementHeat = 0
    local holdMassRatio = 0
    local movementMassRatio = 0
    local lubricationHeatFactor = 0
    local lubricationExtraHeat = 0

    local hydraulicSystem = spec.systems ~= nil and spec.systems.hydraulics or nil
    if not isMotorStarted or hydraulicSystem == nil or hydraulicSystem.enabled == false then
        return 0,
            steeringHeat,
            holdHeat,
            movementHeat,
            holdMassRatio,
            movementMassRatio,
            lubricationHeatFactor,
            lubricationExtraHeat
    end

    local steerState = spec.chassisSteerState or {}
    if steerState.isMoving == true then
        steeringHeat = C.STEERING_HEAT
    end

    local vehicleMass = vehicle.getTotalMass ~= nil and (vehicle:getTotalMass(true) or 0) or 0
    local wearConfig = ADS_Config.WEAR.HYDRAULICS_FACTOR_DATA
    local heavyMassRatioThreshold = sanitizeNumber(wearConfig.HEAVY_LIFT_FACTOR_THRESHOLD, 0.6, 0, 1000)
    local fullEffectMassRatio = math.max(
        sanitizeNumber(C.HEAVY_MASS_RATIO_FULL_EFFECT, 1.0, 0, 1000),
        heavyMassRatioThreshold + 0.001
    )

    local function getMassScaledHeat(massRatio, minHeat, maxHeat)
        local massFactor = ADS_Utils.calculateQuadraticMultiplier(
            massRatio,
            heavyMassRatioThreshold,
            false,
            fullEffectMassRatio
        )
        return minHeat + (maxHeat - minHeat) * math.clamp(massFactor, 0, 1)
    end

    if spec.isImplementOperating == true then
        movementMassRatio = vehicleMass > 0
            and math.max(sanitizeNumber(spec.operatingMass, 0, 0) / vehicleMass, 0)
            or 0
        movementHeat = getMassScaledHeat(movementMassRatio, C.MOVEMENT_HEAT_MIN, C.MOVEMENT_HEAT_MAX)
    elseif spec.isImplementLifted == true then
        holdMassRatio = vehicleMass > 0
            and math.max(sanitizeNumber(spec.liftedMass, 0, 0) / vehicleMass, 0)
            or 0
        holdHeat = getMassScaledHeat(holdMassRatio, C.HOLD_HEAT_MIN, C.HOLD_HEAT_MAX)
    end

    local heat = steeringHeat + holdHeat + movementHeat
    local lubricationLevel = sanitizeNumber(spec.transmissionHydraulicLubricationLevel, 1.0, 0.0, 1.0)
    if heat > 0 and lubricationLevel < C.BAD_LUBRICATION_THRESHOLD then
        lubricationHeatFactor = ADS_Utils.calculateQuadraticMultiplier(
            lubricationLevel,
            C.BAD_LUBRICATION_THRESHOLD,
            true
        )
        lubricationExtraHeat = heat * lubricationHeatFactor * C.BAD_LUBRICATION_EXTRA_HEAT
        heat = heat + lubricationExtraHeat
    end

    return heat,
        steeringHeat,
        holdHeat,
        movementHeat,
        holdMassRatio,
        movementMassRatio,
        lubricationHeatFactor,
        lubricationExtraHeat
end

local function getTransmissionCooling(vehicle, spec, eviromentTemp, dirt, isMotorStarted)
    local thermalConfig = ADS_Config.THERMAL
    local C = thermalConfig.TRANSMISSION
    local rawTransmissionTemperature = sanitizeNumber(spec.rawTransmissionTemperature, eviromentTemp, -80, 180)
    local deltaTemp = math.max(0, rawTransmissionTemperature - eviromentTemp)
    local convectionCooling = thermalConfig.CONVECTION_FACTOR * (deltaTemp ^ thermalConfig.DELTATEMP_FACTOR_DEGREE)
    local speedCooling = getSpeedCooling(vehicle)

    if isMotorStarted == false then
        return convectionCooling / thermalConfig.COOLING_SLOWDOWN_POWER, 0, convectionCooling, speedCooling
    end

    local oilCoolerFlow = sanitizeNumber(spec.oilCoolerFlow, 0, 0, 1)
    local minimumCoolerFlow = sanitizeNumber(C.OIL_COOLER_MIN_FLOW, 0, 0, 1)
    local effectiveCoolerFlow = minimumCoolerFlow + (1 - minimumCoolerFlow) * oilCoolerFlow
    local dirtRadiatorMaxCooling = C.RADIATOR_MAX_COOLING
        * (1 - thermalConfig.MAX_DIRT_INFLUENCE * (dirt ^ 3))
    local radiatorCooling = dirtRadiatorMaxCooling
        * effectiveCoolerFlow
        * (deltaTemp ^ thermalConfig.DELTATEMP_FACTOR_DEGREE)
    return (radiatorCooling + convectionCooling) * (1 + speedCooling), radiatorCooling, convectionCooling, speedCooling
end

function M.getNewOilCoolerFlow(dt, currentTemp, currentFlow, stuckedPosition, debugData)
    local C = ADS_Config.THERMAL.TRANSMISSION
    local openTemp = sanitizeNumber(C.OIL_COOLER_OPEN_TEMP, 65, -80, 180)
    local fullOpenTemp = math.max(sanitizeNumber(C.OIL_COOLER_FULL_OPEN_TEMP, 80, -80, 180), openTemp + 0.001)
    local dtSeconds = math.max(sanitizeNumber(dt, 0, 0) / 1000, 0)
    local desiredFlow = math.clamp((sanitizeNumber(currentTemp, openTemp, -80, 180) - openTemp) / (fullOpenTemp - openTemp), 0, 1)
    local flow = sanitizeNumber(currentFlow, 0, 0, 1)
    local flowRate = 0

    if stuckedPosition ~= nil then
        flow = sanitizeNumber(stuckedPosition, 0, 0, 1)
    elseif desiredFlow > flow then
        flowRate = math.max(sanitizeNumber(C.OIL_COOLER_OPEN_SPEED, 0, 0), 0)
        flow = math.min(flow + flowRate * dtSeconds, desiredFlow)
    elseif desiredFlow < flow then
        flowRate = math.max(sanitizeNumber(C.OIL_COOLER_CLOSE_SPEED, 0, 0), 0)
        flow = math.max(flow - flowRate * dtSeconds, desiredFlow)
    end

    if debugData ~= nil then
        debugData.oilCoolerDesiredFlow = desiredFlow
        debugData.oilCoolerFlow = flow
        debugData.oilCoolerFlowRate = flowRate
    end

    return flow
end

function M.updateTransmissionThermalModel(vehicle, dt, spec, isMotorStarted, motorLoad, motorRpm, eviromentTemp, dirt, isCVT)
    local thermalConfig = ADS_Config.THERMAL
    local transmissionHeat, hydraulicHeat, heat, cooling = 0, 0, 0, 0
    local radiatorCooling, convectionCooling = 0, 0
    local speedCooling = 0
    local loadFactor = 0
    local transmissionConfig = thermalConfig.TRANSMISSION
    local slipFactor = transmissionConfig.SLIP_FACTOR
    local wheelSlipFactor = transmissionConfig.WHEEL_SLIP_FACTOR
    local accFactor = transmissionConfig.ACCELERATION_FACTOR
    local cvtSlipActive = false
    local cvtSlipLocked = false
    local hydraulicSteeringHeat = 0
    local hydraulicHoldHeat = 0
    local hydraulicMovementHeat = 0
    local hydraulicHoldMassRatio = 0
    local hydraulicMovementMassRatio = 0
    local transmissionLubricationHeatFactor = 0
    local transmissionLubricationExtraHeat = 0
    local transmissionBadLubricationExtraHeat = 0
    local hydraulicLubricationHeatFactor = 0
    local hydraulicLubricationExtraHeat = 0

    local dbg = spec.debugData.transmissionTemp

    transmissionHeat,
        loadFactor,
        slipFactor,
        wheelSlipFactor,
        accFactor,
        cvtSlipActive,
        cvtSlipLocked,
        transmissionLubricationHeatFactor,
        transmissionLubricationExtraHeat,
        transmissionBadLubricationExtraHeat = getTransmissionHeat(vehicle, spec, isMotorStarted, motorLoad, motorRpm, isCVT)
    hydraulicHeat,
        hydraulicSteeringHeat,
        hydraulicHoldHeat,
        hydraulicMovementHeat,
        hydraulicHoldMassRatio,
        hydraulicMovementMassRatio,
        hydraulicLubricationHeatFactor,
        hydraulicLubricationExtraHeat = getHydraulicHeat(vehicle, spec, isMotorStarted)
    heat = transmissionHeat + hydraulicHeat
    cooling, radiatorCooling, convectionCooling, speedCooling = getTransmissionCooling(vehicle, spec, eviromentTemp, dirt, isMotorStarted)

    local safeDt = sanitizeNumber(dt, 0, 0)
    spec.rawTransmissionTemperature = sanitizeNumber(
        spec.rawTransmissionTemperature + (heat - cooling) * (safeDt / 1000) * thermalConfig.TEMPERATURE_CHANGE_SPEED,
        eviromentTemp,
        -80,
        180
    )
    spec.rawTransmissionTemperature = math.max(spec.rawTransmissionTemperature, eviromentTemp)

    local rawTransmissionTemp = sanitizeNumber(spec.rawTransmissionTemperature or spec.transmissionTemperature, eviromentTemp, -80, 180)
    spec.oilCoolerFlow = M.getNewOilCoolerFlow(
        dt,
        rawTransmissionTemp,
        spec.oilCoolerFlow,
        spec.transmissionThermostatStuckedPosition,
        dbg
    )

    if dbg then
        dbg.totalHeat = heat
        dbg.transmissionHeat = transmissionHeat
        dbg.hydraulicHeat = hydraulicHeat
        dbg.hydraulicSteeringHeat = hydraulicSteeringHeat
        dbg.hydraulicHoldHeat = hydraulicHoldHeat
        dbg.hydraulicMovementHeat = hydraulicMovementHeat
        dbg.hydraulicHoldMassRatio = hydraulicHoldMassRatio
        dbg.hydraulicMovementMassRatio = hydraulicMovementMassRatio
        dbg.totalCooling = cooling
        dbg.radiatorCooling = radiatorCooling
        dbg.speedCooling = speedCooling
        dbg.convectionCooling = convectionCooling
        dbg.loadFactor = loadFactor
        dbg.slipFactor = slipFactor
        dbg.wheelSlipFactor = wheelSlipFactor
        dbg.accFactor = accFactor
        dbg.cvtSlipActive = cvtSlipActive and 1 or 0
        dbg.cvtSlipLocked = cvtSlipLocked and 1 or 0
        dbg.transmissionLubricationHeatFactor = transmissionLubricationHeatFactor
        dbg.transmissionLubricationExtraHeat = transmissionLubricationExtraHeat
        dbg.transmissionBadLubricationExtraHeat = transmissionBadLubricationExtraHeat
        dbg.hydraulicLubricationHeatFactor = hydraulicLubricationHeatFactor
        dbg.hydraulicLubricationExtraHeat = hydraulicLubricationExtraHeat
        dbg.extraTransmissionHeat = spec.extraTransmissionHeat or 0
        dbg.kp = 0
        dbg.stiction = 0
        dbg.waxSpeed = dbg.oilCoolerFlowRate or 0
    end

    return dbg
end

-- ==========================================================
--                       THERMOSTAT
-- ==========================================================

function M.getNewTermostatState(dt, currentTemp, targetTemp, pidData, thermostatHealth, year, stuckedPosition, debugData)
    if stuckedPosition ~= nil then
        return sanitizeNumber(stuckedPosition, 0, 0, 1)
    end

    local C = ADS_Config.THERMAL.ENGINE
    local dtSeconds = math.max(sanitizeNumber(dt, 0, 0) / 1000, 0.001)
    currentTemp = sanitizeNumber(currentTemp, targetTemp or 80, -80, 180)
    targetTemp = sanitizeNumber(targetTemp, 80, -80, 180)
    thermostatHealth = sanitizeNumber(thermostatHealth, 1.0, 0, 1)
    year = sanitizeNumber(year, 2000, 1900, 2200)
    if pidData == nil then
        pidData = {integral = 0, lastError = 0}
    end
    pidData.integral = sanitizeNumber(pidData.integral, 0, -C.PID_MAX_INTEGRAL, C.PID_MAX_INTEGRAL)
    pidData.lastError = sanitizeNumber(pidData.lastError, 0, -300, 300)
    pidData.mechPos = sanitizeNumber(pidData.mechPos, 0, 0, 1)

    local isMechanical = year < C.THERMOSTAT_TYPE_YEAR_DIVIDER
    local targetPos = 0
    local maxOpening = 1.0

    if isMechanical then
        local startOpenTemp = targetTemp - 7
        local fullOpenTemp = targetTemp + 5
        targetPos = (currentTemp - startOpenTemp) / (fullOpenTemp - startOpenTemp)
        pidData.integral = 0
        pidData.lastError = 0
        if debugData then debugData.kp = 0 end
    else
        local pidKpYearFactor = (year - C.THERMOSTAT_TYPE_YEAR_DIVIDER) / (C.ELECTRONIC_THERMOSTAT_MAX_YEAR - C.THERMOSTAT_TYPE_YEAR_DIVIDER)
        local pid_kp = math.clamp(C.PID_KP_MIN + (C.PID_KP_MAX - C.PID_KP_MIN) * pidKpYearFactor, C.PID_KP_MIN, C.PID_KP_MAX)
        local errorTemp = currentTemp - targetTemp

        local derivative = 0
        if dtSeconds > 0.001 then
            derivative = (errorTemp - (pidData.lastError or 0)) / dtSeconds
        end

        local newIntegral = (pidData.integral or 0) + errorTemp * dtSeconds
        local controlSignal = pid_kp * errorTemp + C.PID_KI * newIntegral + C.PID_KD * derivative

        if (controlSignal >= 0 and controlSignal <= maxOpening) or
           (controlSignal < 0 and errorTemp > 0) or
           (controlSignal > maxOpening and errorTemp < 0) then

            pidData.integral = math.clamp(newIntegral, -C.PID_MAX_INTEGRAL, C.PID_MAX_INTEGRAL)
        end

        targetPos = pid_kp * errorTemp + C.PID_KI * pidData.integral + C.PID_KD * derivative
        pidData.lastError = errorTemp

        if debugData then debugData.kp = pid_kp end
    end

    targetPos = math.clamp(targetPos, 0.0, maxOpening)

    local baseSpeed = isMechanical and C.MECHANIC_THERMOSTAT_MIN_WAX_SPEED or C.ELECTRONIC_THERMOSTAT_MIN_WAX_SPEED
    local yearFactor = isMechanical
        and (year - C.MECHANIC_THERMOSTAT_MIN_YEAR) * 0.0005
        or (year - C.THERMOSTAT_TYPE_YEAR_DIVIDER) * 0.0016

    local waxSpeed = math.clamp(baseSpeed + yearFactor, C.MECHANIC_THERMOSTAT_MIN_WAX_SPEED, C.ELECTRONIC_THERMOSTAT_MAX_WAX_SPEED)
    waxSpeed = waxSpeed * math.max(0.2, thermostatHealth)

    local currentMechPos = pidData.mechPos or 0.0
    local delta = targetPos - currentMechPos
    local maxMove = waxSpeed * dtSeconds

    if math.abs(delta) > maxMove then
        delta = maxMove * (delta > 0 and 1 or -1)
    end

    local newPos = math.clamp(currentMechPos + delta, 0.0, maxOpening)
    pidData.mechPos = newPos

    local baseStiction = isMechanical
        and (C.MECHANIC_THERMOSTAT_MAX_STICTION
            - (year - C.MECHANIC_THERMOSTAT_MIN_YEAR) * 0.0016)
        or (C.ELECTRONIC_THERMOSTAT_MAX_STICTION
            - (year - C.THERMOSTAT_TYPE_YEAR_DIVIDER) * 0.0016)
    local stiction = math.clamp(
        baseStiction,
        C.ELECTRONIC_THERMOSTAT_MIN_STICTION,
        C.MECHANIC_THERMOSTAT_MAX_STICTION
    )

    stiction = stiction * (2 - math.max(0.5, thermostatHealth))

    if debugData then
        debugData.stiction = stiction
        debugData.waxSpeed = waxSpeed
    end

    return math.clamp(math.floor(newPos / stiction) * stiction, 0.0, maxOpening)
end

-- ==========================================================
--                    OVERWRITTEN FUNCTIONS
-- ==========================================================

function M.updateMotorTemperature(vehicle, superFunc, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or vehicle:getIsADSExcluded() or hasCVTAddon(vehicle) then
        return superFunc(vehicle, dt)
    end

    local motorizedSpec = vehicle.spec_motorized
    if motorizedSpec ~= nil then
        motorizedSpec.motorTemperature.value = sanitizeNumber(spec.engineTemperature, 20, -80, 160)
    end
end

-- ==========================================================
--                         REGISTRATION
-- ==========================================================

-- ----------------------------------------------------------
--                    VEHICLE FUNCTIONS
-- ----------------------------------------------------------

function M.registerFunctions(vehicleType)
    SpecializationUtil.registerFunction(vehicleType, "updateThermalSystems", M.updateThermalSystems)
    SpecializationUtil.registerFunction(vehicleType, "updateEngineThermalModel", M.updateEngineThermalModel)
    SpecializationUtil.registerFunction(vehicleType, "updateTransmissionThermalModel", M.updateTransmissionThermalModel)
    SpecializationUtil.registerFunction(vehicleType, "getSmoothedTemperature", M.getSmoothedTemperature)
end

-- ----------------------------------------------------------
--                  OVERWRITTEN FUNCTIONS
-- ----------------------------------------------------------

function M.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "updateMotorTemperature", M.updateMotorTemperature)
end

-- ----------------------------------------------------------
--                  COMPATIBILITY ALIASES
-- ----------------------------------------------------------

function M.installCompatibilityAliases()
    AdvancedDamageSystem.updateMotorTemperature = M.updateMotorTemperature
end

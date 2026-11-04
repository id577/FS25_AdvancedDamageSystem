-- An explicit inactive step cools the old parked interval even after a late wake-up.
-- Running-engine catch-up uses nominal main steps to keep the controller stable.
-- Thermostat construction comes from ADS_VehicleProfile; year still tunes the
-- existing response model. Direct legacy calls retain their year-based fallback.
-- The cooling fan (direct, bimetallic or electronic viscous drive, also from
-- ADS_VehicleProfile) and ram air set the radiator airflow; a full fan at rated
-- speed equals the former fixed radiator coefficient. Fan concept: Etrigo.
-- Separate work hydraulics (ADS_Hydraulic.hasSeparateCircuit) have their own oil
-- node: idle pump losses (strongest in thick oil), the simulated pump and valve
-- heat and a hot engine nearby heat it; an oil cooler with a thermal bypass in
-- the radiator airflow and convection cool it. spec.hydraulicOilTemperature is
-- nil without this node, and the hydraulic heat then stays in the transmission.
-- The node is saved and synchronized behind a presence flag.
ADS_Thermal = ADS_Thermal or {}

local M = ADS_Thermal

-- ==========================================================
--                        CONSTANTS
-- ==========================================================

M.DEFAULTS = {
    ENGINE_TEMPERATURE = -99,
    TRANSMISSION_TEMPERATURE = -99,
    THERMOSTAT_STATE = 0,
    OIL_COOLER_FLOW = 0,
    HYDRAULIC_OIL_COOLER_FLOW = 0
}

M.SYNC_EPSILON = 0.05
-- Audible fan speed steps; finer than the thermostat threshold.
M.FAN_SYNC_EPSILON = 0.02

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

local function getTransmissionHeatRange(vehicle)
    local C = ADS_Config.THERMAL.TRANSMISSION
    local transmissionTypes = AdvancedDamageSystem.TRANSMISSION_TYPES or {}
    local transmissionType = ADS_VehicleProfile.getTransmissionType(vehicle)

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

local function getEffectScale(vehicle, effectId)
    local effect = effectId ~= nil and ADS_VehiclePerformance.resolveEffect(vehicle, effectId) or nil
    return math.clamp(1.0 + (tonumber(effect ~= nil and effect.value) or 0.0), 0.0, 1.0)
end

local function getSnapshotEffectValue(activeEffects, effectId)
    local effect = type(activeEffects) == "table" and activeEffects[effectId] or nil
    if type(effect) == "table" then
        return tonumber(effect.value)
    end
    return tonumber(effect)
end

local function normalizeThermostatOpeningLimits(minimumOpening, maximumOpening)
    minimumOpening = math.clamp(tonumber(minimumOpening) or 0.0, 0.0, 1.0)
    maximumOpening = math.clamp(tonumber(maximumOpening) or 1.0, 0.0, 1.0)

    if minimumOpening > maximumOpening then
        -- Conflicting failures collapse the usable range to one deterministic
        -- position instead of passing inverted bounds into math.clamp.
        local collapsedPosition = (minimumOpening + maximumOpening) * 0.5
        return collapsedPosition, collapsedPosition
    end

    return minimumOpening, maximumOpening
end

local function getThermostatOpeningLimits(vehicle)
    local minimumEffect = ADS_VehiclePerformance.resolveEffect(vehicle, "THERMOSTAT_MIN_OPENING_LIMIT")
    local maximumEffect = ADS_VehiclePerformance.resolveEffect(vehicle, "THERMOSTAT_MAX_OPENING_LIMIT")
    return normalizeThermostatOpeningLimits(
        minimumEffect ~= nil and minimumEffect.value or nil,
        maximumEffect ~= nil and maximumEffect.value or nil
    )
end

local function getEngineRadiatorCoolingCoefficient(
    engineConfig,
    dirtInfluence,
    dirt,
    thermostatState,
    coolantPumpScale,
    fanDriveModifier
)
    local availableCooling = (engineConfig.RADIATOR_MAX_COOLING * coolantPumpScale)
        * (1 - dirtInfluence * (dirt ^ 3))
        * fanDriveModifier
    return math.max(
        availableCooling * thermostatState,
        engineConfig.RADIATOR_MIN_COOLING
    )
end

-- ----------------------------------------------------------
--                       COOLING FAN
-- ----------------------------------------------------------
-- Idea of the controlled viscous fan and of ram air replacing the fan: Etrigo.
-- Flows are normalized to a fully engaged fan at rated engine speed.

M.FAN_DRIVES = {
    DIRECT = "direct",
    THERMOSTATIC = "thermostatic",
    ELECTRONIC = "electronic"
}

local function getRamAirFlow(speed, fanConfig)
    local fullSpeed = sanitizeNumber(fanConfig.RAM_AIR_FULL_SPEED, 100, 1, 1000)
    return math.clamp(sanitizeNumber(speed, 0, 0, 1000) / fullSpeed, 0, 1)
end

-- Belt-driven fans turn with the crankshaft: idle delivers less air than rated speed.
local function getFanRpmFactor(vehicle, fanConfig)
    local influence = sanitizeNumber(fanConfig.RPM_INFLUENCE, 0, 0, 1)
    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    if influence <= 0 or motor == nil or motor.getMaxRpm == nil or motor.getLastModulatedMotorRpm == nil then
        return 1.0
    end
    local maxRpm = sanitizeNumber(motor:getMaxRpm(), 0, 0)
    if maxRpm <= 0 then
        return 1.0
    end
    local rpmRatio = math.clamp(sanitizeNumber(motor:getLastModulatedMotorRpm(), maxRpm, 0) / maxRpm, 0, 1)
    return 1 - influence * (1 - rpmRatio)
end

-- Fan and ram pressures add, so their flows combine as a root sum of squares.
-- MAX_AIRFLOW above 1 lets ram air add to a fully engaged fan at speed.
-- Returns the radiator coefficient factor and the combined normalized airflow.
local function getRadiatorAirflowFactor(fanFlow, ramAirFlow, fanConfig)
    local baseFactor = sanitizeNumber(fanConfig.RADIATOR_BASE_FACTOR, 0.4, 0, 1)
    local exponent = sanitizeNumber(fanConfig.AIRFLOW_EXPONENT, 1, 0.1, 3)
    local fan = math.clamp(tonumber(fanFlow) or 0, 0, 1)
    local ram = math.clamp(tonumber(ramAirFlow) or 0, 0, 1)
    local maximumAirflow = sanitizeNumber(fanConfig.MAX_AIRFLOW, 1, 1, 3)
    local airflow = math.min(math.sqrt(fan * fan + ram * ram), maximumAirflow)
    return baseFactor + (1 - baseFactor) * (airflow ^ exponent), airflow
end

local function getFanDrive(vehicle)
    local drive = ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getCoolingFanDrive ~= nil
        and ADS_VehicleProfile.getCoolingFanDrive(vehicle)
        or nil
    if drive == M.FAN_DRIVES.DIRECT or drive == M.FAN_DRIVES.THERMOSTATIC then
        return drive
    end
    return M.FAN_DRIVES.ELECTRONIC
end

-- Shared mechanical ceiling for cooling, blow-out and presentation. Resolved
-- effects already combine drive wear and the failure's progress curve.
function M.getCoolingFanDriveLimit(vehicle)
    return getEffectScale(vehicle, "FAN_CLUTCH_MODIFIER")
end

-- Fan rotation for wear and presentation, normalized to a fully engaged fan at the
-- engine's maximum rpm. Belt drive: rotation follows rpm without RPM_INFLUENCE.
function M.getCoolingFanSpeed(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or vehicle.getIsMotorStarted == nil or not vehicle:getIsMotorStarted() then
        return 0
    end
    local limit = M.getCoolingFanDriveLimit(vehicle)
    local command = math.min(sanitizeNumber(spec.coolingFanSpeedCommand, 0, 0, 1), limit)
    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    if motor == nil or motor.getMaxRpm == nil or motor.getLastModulatedMotorRpm == nil then
        return command
    end
    local maxRpm = sanitizeNumber(motor:getMaxRpm(), 0, 0)
    if maxRpm <= 0 then
        return command
    end
    return math.clamp(command * sanitizeNumber(motor:getLastModulatedMotorRpm(), 0, 0) / maxRpm, 0, limit)
end

local function createCoolingFanState()
    return {
        engagement = sanitizeNumber(ADS_Config.THERMAL.FAN.MIN_ENGAGEMENT, 0, 0, 1),
        targetEngagement = 0,
        integral = 0,
        lastError = nil
    }
end

local function moveFanEngagement(current, target, engageRate, disengageRate, dtSeconds)
    local delta = target - current
    local maximumStep = (delta > 0 and engageRate or disengageRate) * dtSeconds
    if math.abs(delta) > maximumStep then
        delta = maximumStep * (delta > 0 and 1 or -1)
    end
    return math.clamp(current + delta, 0, 1)
end

-- Advances the clutch on the 250 ms thermal step that owns the thermostat.
local function updateCoolingFan(vehicle, spec, dtSeconds, temperature, isMotorStarted, debugData)
    local fanConfig = ADS_Config.THERMAL.FAN
    local targetTemperature = sanitizeNumber(ADS_Config.THERMAL.ENGINE.PID_TARGET_TEMP, 90, -80, 160)
    local minimumEngagement = sanitizeNumber(fanConfig.MIN_ENGAGEMENT, 0, 0, 1)
    local drive = getFanDrive(vehicle)
    local fan = spec.coolingFan
    local fanTargetTemperature = targetTemperature
    local fanError = 0

    -- A reversible-fan blow-out commands the full clutch once the blades have
    -- turned; the fan then spins up within the audible acceleration.
    local reversal = spec.radiatorFanReversal
    local reversalAudio = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.AUDIO
    local isReversing = isMotorStarted and reversal ~= nil and reversal.active == true
        and sanitizeNumber(reversal.elapsed, 0, 0) >= sanitizeNumber(reversalAudio.PREPARATION_DURATION, 1500, 0)

    if drive == M.FAN_DRIVES.DIRECT then
        fan.targetEngagement = 1.0
        fan.engagement = 1.0
        fan.integral = 0
        fan.lastError = nil
    elseif not isMotorStarted then
        fan.targetEngagement = minimumEngagement
        fan.engagement = minimumEngagement
        fan.integral = 0
        fan.lastError = nil
    elseif isReversing then
        local spinUpRate = 1000 / sanitizeNumber(reversalAudio.ACCELERATION_DURATION, 500, 1)
        fan.targetEngagement = 1.0
        fan.engagement = moveFanEngagement(fan.engagement, 1.0, spinUpRate, spinUpRate, dtSeconds)
        -- The controller resumes from its held integral after the cycle.
        fan.lastError = nil
    elseif drive == M.FAN_DRIVES.THERMOSTATIC then
        local startTemperature = targetTemperature + sanitizeNumber(fanConfig.THERMOSTATIC_START_OFFSET, -2, -50, 50)
        local fullTemperature = math.max(
            targetTemperature + sanitizeNumber(fanConfig.THERMOSTATIC_FULL_OFFSET, 4, -50, 50),
            startTemperature + 0.1
        )
        local demand = math.clamp((temperature - startTemperature) / (fullTemperature - startTemperature), 0, 1)
        fan.targetEngagement = minimumEngagement + (1 - minimumEngagement) * demand
        fan.engagement = moveFanEngagement(
            fan.engagement,
            fan.targetEngagement,
            sanitizeNumber(fanConfig.THERMOSTATIC_ENGAGE_RATE, 0.04, 0.001, 10),
            sanitizeNumber(fanConfig.THERMOSTATIC_DISENGAGE_RATE, 0.02, 0.001, 10),
            dtSeconds
        )
        fan.integral = 0
        fan.lastError = nil
        fanTargetTemperature = fullTemperature
    else
        local kp = sanitizeNumber(fanConfig.KP, 0.15, 0)
        local ki = sanitizeNumber(fanConfig.KI, 0.005, 0)
        local kd = sanitizeNumber(fanConfig.KD, 0, 0)
        local maximumIntegral = sanitizeNumber(fanConfig.MAX_INTEGRAL, 200, 0)
        fanTargetTemperature = targetTemperature + sanitizeNumber(fanConfig.TARGET_TEMP_OFFSET, 2, -50, 50)
        fanError = temperature - fanTargetTemperature

        local derivative = 0
        if fan.lastError ~= nil and dtSeconds > 0.001 then
            derivative = (fanError - fan.lastError) / dtSeconds
        end
        local integral = sanitizeNumber(fan.integral, 0, -maximumIntegral, maximumIntegral)
        local newIntegral = integral + fanError * dtSeconds
        local controlSignal = kp * fanError + ki * newIntegral + kd * derivative
        -- Conditional integration: no windup while the clutch is saturated.
        if (controlSignal >= minimumEngagement and controlSignal <= 1)
            or (controlSignal < minimumEngagement and fanError > 0)
            or (controlSignal > 1 and fanError < 0) then
            integral = math.clamp(newIntegral, -maximumIntegral, maximumIntegral)
        end
        fan.integral = integral
        fan.lastError = fanError
        fan.targetEngagement = math.clamp(kp * fanError + ki * integral + kd * derivative, minimumEngagement, 1)
        fan.engagement = moveFanEngagement(
            fan.engagement,
            fan.targetEngagement,
            sanitizeNumber(fanConfig.ENGAGE_RATE, 0.08, 0.001, 10),
            sanitizeNumber(fanConfig.DISENGAGE_RATE, 0.03, 0.001, 10),
            dtSeconds
        )
    end

    -- Clutch output after drive wear: the networked part of the fan speed.
    -- Clients multiply it by their own engine rpm for presentation.
    spec.coolingFanSpeedCommand = math.clamp(
        fan.engagement * M.getCoolingFanDriveLimit(vehicle),
        0,
        1
    )

    if debugData ~= nil then
        debugData.fanDrive = drive
        debugData.fanReversing = isReversing
        debugData.fanEngagement = fan.engagement
        debugData.fanTargetEngagement = fan.targetEngagement
        debugData.fanTargetTemperature = fanTargetTemperature
        debugData.fanError = fanError
        debugData.fanIntegral = fan.integral
    end
end

-- Diagnostic maximum under fixed, comparable conditions: engine running,
-- stationary vehicle, clean radiator and nominal coolant at a positive fixed
-- temperature delta. Transient response and intermittent sticking do not
-- reduce this maximum.
function M.estimateMaximumCooling(activeEffects)
    local C = ADS_Config.THERMAL.ENGINE
    local _, maximumOpening = normalizeThermostatOpeningLimits(
        getSnapshotEffectValue(activeEffects, "THERMOSTAT_MIN_OPENING_LIMIT"),
        getSnapshotEffectValue(activeEffects, "THERMOSTAT_MAX_OPENING_LIMIT")
    )
    local thermostatOpening = maximumOpening
    local stuckValue = getSnapshotEffectValue(activeEffects, "THERMOSTAT_STUCK_EFFECT")
    if stuckValue ~= nil then
        thermostatOpening = stuckValue > 0 and 1.0 or 0.0
    end

    local fanDriveScale = math.clamp(
        1.0 + (getSnapshotEffectValue(activeEffects, "FAN_CLUTCH_MODIFIER") or 0.0),
        0.0,
        1.0
    )
    -- Stationary at rated speed with a fully engaged clutch: only the drive
    -- failure limits the fan.
    local fanDriveModifier = getRadiatorAirflowFactor(fanDriveScale, 0, ADS_Config.THERMAL.FAN)
    local coefficient = getEngineRadiatorCoolingCoefficient(
        C,
        ADS_Config.THERMAL.MAX_DIRT_INFLUENCE,
        0,
        thermostatOpening,
        1.0,
        fanDriveModifier
    )
    local nominalCoefficient = getEngineRadiatorCoolingCoefficient(
        C,
        ADS_Config.THERMAL.MAX_DIRT_INFLUENCE,
        0,
        1.0,
        1.0,
        1.0
    )
    if nominalCoefficient <= 0 then
        return 1.0
    end
    return math.clamp(coefficient / nominalCoefficient, 0.0, 1.0)
end

local function getIntermittentThermostatStuckPosition(vehicle)
    local runtime = ADS_VehiclePerformance.getEffectRuntime(
        vehicle,
        "THERMOSTAT_INTERMITTENT_STICK_EFFECT"
    )
    if runtime == nil or runtime.status ~= "STUCK" then
        return nil
    end
    return sanitizeNumber(runtime.stuckPosition, nil, 0.0, 1.0)
end

local function createEngineDebugData()
    return {
        totalHeat = 0,
        totalCooling = 0,
        radiatorCooling = 0,
        convectionCooling = 0,
        coolantQuality = 1,
        coolantLevel = 1,
        coolantQualityFactor = 0,
        coolantLevelFactor = 0,
        coolantQualityCoolingReduction = 0,
        coolantLevelCoolingReduction = 0,
        coolantCoolingMultiplier = 1,
        thermostatMinOpening = 0,
        thermostatMaxOpening = 1,
        thermostatIntermittentStuck = false,
        stiction = 0,
        waxSpeed = 0,
        kp = 0,
        fanDrive = "",
        fanEngagement = 0,
        fanTargetEngagement = 0,
        fanTargetTemperature = 0,
        fanError = 0,
        fanIntegral = 0,
        fanRpmFactor = 0,
        fanDriveScale = 1,
        fanFlow = 0,
        ramAirFlow = 0,
        airflow = 0,
        radiatorAirflowFactor = 0,
        radiatorDirtFactor = 1
    }
end

local function createHydraulicOilDebugData()
    return {
        totalHeat = 0,
        idleHeat = 0,
        pumpLossHeat = 0,
        valveHeat = 0,
        steeringHeat = 0,
        holdHeat = 0,
        movementHeat = 0,
        lubricationHeatFactor = 0,
        lubricationExtraHeat = 0,
        engineHeat = 0,
        coldness = 0,
        rpmFactor = 0,
        viscosityRatio = 1,
        mass = 1,
        totalCooling = 0,
        coolerCooling = 0,
        convectionCooling = 0,
        airflowFactor = 0,
        dirtFactor = 1,
        oilCoolerDesiredFlow = 0,
        oilCoolerFlow = 0,
        oilCoolerFlowRate = 0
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
        failureClutchSlipHeatMultiplier = 1,
        converterLockupActive = 0,
        converterLockupTorqueLoss = 0,
        converterLockupSlipRatio = 0,
        converterLockupExtraHeat = 0,
        converterLockupLossTorque = 0,
        converterLockupLostPowerHp = 0,
        internalDragTorqueLoss = 0,
        internalDragSpeedRatio = 0,
        internalDragSpeedFactor = 0,
        internalDragExtraHeat = 0,
        internalDragLostPowerHp = 0,
        finalDriveDragExtraHeat = 0,
        cvtPressureDropExtraHeat = 0,
        cvtUpperSlipActive = 0,
        cvtUpperSlipCommandedLoss = 0,
        cvtUpperSlipTorqueLoss = 0,
        cvtUpperSlipSpeedRatio = 0,
        cvtUpperSlipLoadFactor = 0,
        cvtUpperSlipExtraHeat = 0,
        cvtUpperSlipLossTorque = 0,
        cvtUpperSlipLostPowerHp = 0,
        transmissionLubricationHeatFactor = 0,
        transmissionLubricationExtraHeat = 0,
        transmissionBadLubricationExtraHeat = 0,
        hydraulicLubricationHeatFactor = 0,
        hydraulicLubricationExtraHeat = 0,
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
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#hydraulicOilTemperature", "Separate hydraulic oil temperature")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#hydraulicOilCoolerFlow", "Hydraulic oil cooler bypass position")
end

-- ==========================================================
--                    STATE INITIALIZATION
-- ==========================================================

function M.initializeState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.engineTemperature = M.DEFAULTS.ENGINE_TEMPERATURE
    spec.rawEngineTemperature = M.DEFAULTS.ENGINE_TEMPERATURE
    spec._netTargetEngineTemp = nil
    spec.thermostatState = M.DEFAULTS.THERMOSTAT_STATE
    spec.thermostatStuckedPosition = nil
    spec.engTermPID = {
        integral = 0,
        lastError = 0
    }
    spec.coolingFan = createCoolingFanState()
    spec.coolingFanSpeedCommand = 0
    spec.transmissionTemperature = M.DEFAULTS.TRANSMISSION_TEMPERATURE
    spec.rawTransmissionTemperature = M.DEFAULTS.TRANSMISSION_TEMPERATURE
    spec._netTargetTransmissionTemp = nil
    spec.oilCoolerFlow = M.DEFAULTS.OIL_COOLER_FLOW
    spec.transmissionThermostatStuckedPosition = nil
    spec.transTermPID = {
        integral = 0,
        lastError = 0
    }
    -- nil until the vehicle proves to have separate work hydraulics.
    spec.hydraulicOilTemperature = nil
    spec.rawHydraulicOilTemperature = nil
    spec._netTargetHydraulicOilTemp = nil
    spec.hydraulicOilCoolerFlow = M.DEFAULTS.HYDRAULIC_OIL_COOLER_FLOW
    spec.debugData = spec.debugData or {}
    spec.debugData.engineTemp = createEngineDebugData()
    spec.debugData.transmissionTemp = createTransmissionDebugData()
    spec.debugData.hydraulicOilTemp = createHydraulicOilDebugData()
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
    spec.oilCoolerFlow = sanitizeNumber(spec.oilCoolerFlow, M.DEFAULTS.OIL_COOLER_FLOW, 0, 1)
    if spec.hydraulicOilTemperature ~= nil then
        spec.hydraulicOilTemperature = sanitizeNumber(spec.hydraulicOilTemperature, spec.transmissionTemperature, -99, 180)
        spec.rawHydraulicOilTemperature = sanitizeNumber(
            spec.rawHydraulicOilTemperature,
            spec.hydraulicOilTemperature,
            -99,
            180
        )
    else
        spec.rawHydraulicOilTemperature = nil
    end
    spec.hydraulicOilCoolerFlow = sanitizeNumber(spec.hydraulicOilCoolerFlow, M.DEFAULTS.HYDRAULIC_OIL_COOLER_FLOW, 0, 1)
    spec.engTermPID = spec.engTermPID or { integral = 0, lastError = 0 }
    spec.transTermPID = spec.transTermPID or { integral = 0, lastError = 0 }
    spec.coolingFan = spec.coolingFan or createCoolingFanState()
    spec.coolingFanSpeedCommand = sanitizeNumber(spec.coolingFanSpeedCommand, 0, 0, 1)
    spec.engTermPID.mechPos = spec.thermostatState
    spec.transTermPID.mechPos = spec.oilCoolerFlow
    spec.debugData = spec.debugData or {}
    spec.debugData.engineTemp = spec.debugData.engineTemp or createEngineDebugData()
    spec.debugData.transmissionTemp = spec.debugData.transmissionTemp or createTransmissionDebugData()
    spec.debugData.hydraulicOilTemp = spec.debugData.hydraulicOilTemp or createHydraulicOilDebugData()
end

local function getEnvironmentTemperature()
    local temperature = 20
    if g_currentMission ~= nil
        and g_currentMission.environment ~= nil
        and g_currentMission.environment.weather ~= nil
        and g_currentMission.environment.weather.forecast ~= nil then
        local weather = g_currentMission.environment.weather.forecast:getCurrentWeather()
        temperature = sanitizeNumber(
            weather ~= nil and weather.temperature or nil,
            20,
            -80,
            80
        )
    end
    return temperature
end

function M.finalizeLoadedState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    M.normalizeState(vehicle)
    -- -99 only means "not measured yet". A freshly created vehicle must start
    -- from the ambient temperature so no model reads the sentinel as a real
    -- (extremely cold) value before the first thermal update.
    local environmentTemperature = getEnvironmentTemperature()
    if sanitizeNumber(spec.engineTemperature, -99, -99, 160) <= -90 then
        spec.engineTemperature = environmentTemperature
    end
    if sanitizeNumber(spec.transmissionTemperature, -99, -99, 180) <= -90 then
        spec.transmissionTemperature = environmentTemperature
    end
    spec.rawEngineTemperature = spec.engineTemperature
    spec.rawTransmissionTemperature = spec.transmissionTemperature
    if spec.hydraulicOilTemperature ~= nil then
        if spec.hydraulicOilTemperature <= -90 then
            spec.hydraulicOilTemperature = environmentTemperature
        end
        spec.rawHydraulicOilTemperature = spec.hydraulicOilTemperature
    end
end

-- ----------------------------------------------------------
--                     STATE MUTATION
-- ----------------------------------------------------------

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
    if spec.hydraulicOilTemperature ~= nil then
        xmlFile:setValue(
            key .. "#hydraulicOilTemperature",
            sanitizeNumber(spec.hydraulicOilTemperature, 20, -80, 180)
        )
        xmlFile:setValue(key .. "#hydraulicOilCoolerFlow", sanitizeNumber(spec.hydraulicOilCoolerFlow, 0, 0, 1))
    end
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
    -- Older saves have no separate node: the first thermal step starts it from
    -- the transmission oil, which the hydraulics shared until then.
    local hydraulicOilTemperature = xmlFile:getValue(key .. "#hydraulicOilTemperature")
    if hydraulicOilTemperature ~= nil then
        spec.hydraulicOilTemperature = sanitizeNumber(hydraulicOilTemperature, spec.transmissionTemperature, -80, 180)
        spec.rawHydraulicOilTemperature = spec.hydraulicOilTemperature
        spec.hydraulicOilCoolerFlow = sanitizeNumber(
            xmlFile:getValue(key .. "#hydraulicOilCoolerFlow", spec.hydraulicOilCoolerFlow),
            0,
            0,
            1
        )
    end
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
    streamWriteUInt8(streamId, math.floor(sanitizeNumber(spec.coolingFanSpeedCommand, 0, 0, 1) * 255 + 0.5))
    if streamWriteBool(streamId, spec.rawHydraulicOilTemperature ~= nil) then
        streamWriteFloat32(streamId, sanitizeNumber(spec.rawHydraulicOilTemperature, 20, -80, 180))
        streamWriteFloat32(streamId, sanitizeNumber(spec.hydraulicOilCoolerFlow, 0, 0, 1))
    end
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
    spec.coolingFanSpeedCommand = streamReadUInt8(streamId) / 255
    if streamReadBool(streamId) then
        local hydraulicOilTemperature = sanitizeNumber(streamReadFloat32(streamId), transmissionTemperature, -80, 180)
        spec.hydraulicOilCoolerFlow = sanitizeNumber(streamReadFloat32(streamId), 0, 0, 1)
        spec.rawHydraulicOilTemperature = hydraulicOilTemperature
        spec._netTargetHydraulicOilTemp = hydraulicOilTemperature
        if initializeSmoothedTemperatures or spec.hydraulicOilTemperature == nil then
            spec.hydraulicOilTemperature = hydraulicOilTemperature
        end
    else
        spec.rawHydraulicOilTemperature = nil
        spec._netTargetHydraulicOilTemp = nil
        spec.hydraulicOilTemperature = nil
    end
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
--                     DEBUG DISPLAY
-- ==========================================================

local function createTemperatureDisplayEntry(id, name, temperature, rawTemperature, targetTemperature, warningTemperature, criticalTemperature, controller, debugData, heatSources, coolingSources, detailLines)
    local heat = math.max(tonumber(debugData.totalHeat) or 0, 0)
    local cooling = math.max(tonumber(debugData.totalCooling) or 0, 0)

    local range = math.max(criticalTemperature - warningTemperature, 0.001)
    local margin = math.clamp((criticalTemperature - temperature) / range, 0, 1)
    return {
        id = id,
        debugName = name,
        temperature = temperature,
        rawTemperature = rawTemperature,
        targetTemperature = targetTemperature,
        warningTemperature = warningTemperature,
        criticalTemperature = criticalTemperature,
        controller = controller,
        heat = heat,
        cooling = cooling,
        balance = heat - cooling,
        margin = margin,
        heatSources = heatSources,
        coolingSources = coolingSources,
        detailLines = detailLines,
        debug = debugData
    }
end

local function formatDebugPercent(value)
    return string.format("%.0f%%", (tonumber(value) or 0) * 100)
end

local function formatDebugMultiplier(value)
    return string.format("x%.2f", tonumber(value) or 0)
end

local function getFanControllerDebugLine(engineDebug)
    local drive = engineDebug.fanDrive
    if engineDebug.fanReversing == true then
        return "fan reversal: blow-out commands the full clutch"
    end
    local targetTemperature = tonumber(engineDebug.fanTargetTemperature) or 0
    if drive == M.FAN_DRIVES.ELECTRONIC then
        return string.format(
            "fan PID: target %.1f C | error %+.2f C | integral %.1f",
            targetTemperature,
            tonumber(engineDebug.fanError) or 0,
            tonumber(engineDebug.fanIntegral) or 0
        )
    elseif drive == M.FAN_DRIVES.THERMOSTATIC then
        local fanConfig = ADS_Config.THERMAL.FAN
        local baseTemperature = tonumber(ADS_Config.THERMAL.ENGINE.PID_TARGET_TEMP) or 90
        return string.format(
            "fan bimetal: engages from %.1f C, full at %.1f C",
            baseTemperature + (tonumber(fanConfig.THERMOSTATIC_START_OFFSET) or 0),
            targetTemperature
        )
    end
    return "fan direct drive: always engaged"
end

-- Debug card of the separate hydraulic oil node.
function M.getHydraulicOilDebugEntry(vehicle, spec)
    local dbg = spec.debugData.hydraulicOilTemp or createHydraulicOilDebugData()
    local C = ADS_Config.THERMAL.HYDRAULIC_OIL
    local hydraulicConfig = ADS_Config.THERMAL.HYDRAULIC
    local overheatConfig = ADS_Config.FACTORS.HYDRAULIC_OVERHEAT.SEPARATE
    local temperature = sanitizeNumber(spec.hydraulicOilTemperature, 20, -80, 180)
    local mass = math.max(tonumber(dbg.mass) or 1, 0.01)
    local maximumDeltaFactor = (180 - (-80)) ^ math.max(tonumber(ADS_Config.THERMAL.DELTATEMP_FACTOR_DEGREE) or 1.25, 0)
    local heatMaximum = math.max(tonumber(hydraulicConfig.MAX_HEAT) or 1.8, 0.001)
    local idleMaximum = math.max(tonumber(C.IDLE_HEAT_COLD) or 0.14, 0.001)
    local simulation = ADS_Hydraulic ~= nil and ADS_Hydraulic.getState(vehicle) or nil
    local heatSources = {
        {label = "idle losses", value = math.max(tonumber(dbg.idleHeat) or 0, 0), minimum = 0, maximum = idleMaximum},
        {label = "cold oil", value = math.max(tonumber(dbg.coldness) or 0, 0), valueText = formatDebugPercent(dbg.coldness), minimum = 0, maximum = 1}
    }
    if simulation ~= nil then
        table.insert(heatSources, {label = "pump losses", value = math.max(tonumber(dbg.pumpLossHeat) or 0, 0), minimum = 0, maximum = heatMaximum})
        table.insert(heatSources, {label = "valve (relief/lowering)", value = math.max(tonumber(dbg.valveHeat) or 0, 0), minimum = 0, maximum = heatMaximum})
    else
        table.insert(heatSources, {label = "steering (est.)", value = math.max(tonumber(dbg.steeringHeat) or 0, 0), minimum = 0, maximum = math.max(tonumber(hydraulicConfig.STEERING_HEAT) or 0.1, 0.001)})
        table.insert(heatSources, {label = "hold (est.)", value = math.max(tonumber(dbg.holdHeat) or 0, 0), minimum = 0, maximum = math.max(tonumber(hydraulicConfig.HOLD_HEAT_MAX) or 0.25, 0.001)})
        table.insert(heatSources, {label = "work (est.)", value = math.max(tonumber(dbg.movementHeat) or 0, 0), minimum = 0, maximum = math.max(tonumber(hydraulicConfig.MOVEMENT_HEAT_MAX) or 0.75, 0.001)})
    end
    table.insert(heatSources, {label = "engine nearby", value = math.max(tonumber(dbg.engineHeat) or 0, 0), minimum = 0, maximum = math.max((tonumber(C.ENGINE_COUPLING) or 0) * 100, 0.001)})
    table.insert(heatSources, {label = "bad oil", value = math.max(tonumber(dbg.lubricationExtraHeat) or 0, 0), minimum = 0, maximum = math.max(heatMaximum * (tonumber(hydraulicConfig.BAD_LUBRICATION_EXTRA_HEAT) or 0.35), 0.001)})

    local coolerFlow = math.clamp(tonumber(spec.hydraulicOilCoolerFlow) or 0, 0, 1)
    local airflowFactor = math.max(tonumber(dbg.airflowFactor) or 0, 0)
    return createTemperatureDisplayEntry(
        "hydraulicOil",
        "HYDRAULIC OIL",
        temperature,
        sanitizeNumber(spec.rawHydraulicOilTemperature, temperature, -80, 180),
        sanitizeNumber(C.OIL_COOLER_OPEN_TEMP, 55, -80, 180),
        sanitizeNumber(overheatConfig.TEMPERATURE_THRESHOLD, 80, -80, 180),
        sanitizeNumber(overheatConfig.FULL_EFFECT_TEMPERATURE, 100, -80, 180),
        {label = "COOLER BYPASS", value = coolerFlow},
        dbg,
        heatSources,
        {
            {label = "oil cooler", value = math.max(tonumber(dbg.coolerCooling) or 0, 0), minimum = 0, maximum = math.max(tonumber(C.RADIATOR_MAX_COOLING) or 0.005, 0) * maximumDeltaFactor},
            {label = "convection", value = math.max(tonumber(dbg.convectionCooling) or 0, 0), minimum = 0, maximum = math.max(tonumber(ADS_Config.THERMAL.CONVECTION_FACTOR) or 0.0005, 0) * maximumDeltaFactor},
            {label = "radiator airflow", value = airflowFactor, valueText = formatDebugMultiplier(airflowFactor), minimum = 0, maximum = 1}
        },
        {
            string.format(
                "heat %.3f = idle %.3f + pump %.3f + valve %.3f + estimate %.3f + engine %.3f + bad oil %.3f | cooling %.3f = cooler %.3f + convection %.3f | oil mass x%.2f",
                tonumber(dbg.totalHeat) or 0,
                tonumber(dbg.idleHeat) or 0,
                tonumber(dbg.pumpLossHeat) or 0,
                tonumber(dbg.valveHeat) or 0,
                (tonumber(dbg.steeringHeat) or 0) + (tonumber(dbg.holdHeat) or 0)
                    + (simulation ~= nil and 0 or (tonumber(dbg.movementHeat) or 0)),
                tonumber(dbg.engineHeat) or 0,
                tonumber(dbg.lubricationExtraHeat) or 0,
                tonumber(dbg.totalCooling) or 0,
                tonumber(dbg.coolerCooling) or 0,
                tonumber(dbg.convectionCooling) or 0,
                mass
            ),
            string.format(
                "idle: viscosity x%.2f -> cold %s | rpm %s | cooler bypass %s -> %s (opens %.0f-%.0f C) | airflow %s | dirt %s",
                tonumber(dbg.viscosityRatio) or 1,
                formatDebugPercent(dbg.coldness),
                formatDebugMultiplier(dbg.rpmFactor),
                formatDebugPercent(coolerFlow),
                formatDebugPercent(dbg.oilCoolerDesiredFlow),
                tonumber(C.OIL_COOLER_OPEN_TEMP) or 55,
                tonumber(C.OIL_COOLER_FULL_OPEN_TEMP) or 70,
                formatDebugMultiplier(airflowFactor),
                formatDebugMultiplier(dbg.dirtFactor)
            ),
            string.format(
                "tank %.0f l | overheat wear from %.0f C, full at %.0f C",
                ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getFluidCapacity ~= nil
                    and (tonumber(ADS_VehicleProfile.getFluidCapacity(vehicle, "hydraulicOil")) or 0) or 0,
                tonumber(overheatConfig.TEMPERATURE_THRESHOLD) or 80,
                tonumber(overheatConfig.FULL_EFFECT_TEMPERATURE) or 100
            )
        }
    )
end

function M.getDebugDisplayEntries(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or spec.debugData == nil then
        return {}
    end

    local entries = {}
    local engineDebug = spec.debugData.engineTemp or {}
    local engineTemperature = sanitizeNumber(spec.engineTemperature, 20, -80, 160)
    local engineConfig = ADS_Config.THERMAL.ENGINE
    local engineFactorConfig = ADS_Config.FACTORS.ENGINE_OVERHEAT
    local engineConvection = math.max(tonumber(engineDebug.convectionCooling) or 0, 0)
    local engineRadiator = math.max(tonumber(engineDebug.radiatorCooling) or 0, 0)
    local engineHeat = math.max(tonumber(engineDebug.totalHeat) or 0, 0)
    local engineLubHeat = math.max(tonumber(engineDebug.lubricationExtraHeat) or 0, 0)
    local engineTotalCooling = math.max(tonumber(engineDebug.totalCooling) or 0, 0)
    local engineCoolingParts = engineRadiator + engineConvection
    local engineCoolingScale = engineCoolingParts > 0 and engineTotalCooling / engineCoolingParts or 0
    local engineMaximumDeltaTemperature = 160 - (-80)
    local engineMaximumDeltaFactor = engineMaximumDeltaTemperature
        ^ math.max(tonumber(ADS_Config.THERMAL.DELTATEMP_FACTOR_DEGREE) or 1.25, 0)
    local engineMaximumRadiatorCooling = math.max(
        math.max(tonumber(engineConfig.RADIATOR_MAX_COOLING) or 0.005, 0) * engineMaximumDeltaFactor,
        math.max(tonumber(engineConfig.RADIATOR_MIN_COOLING) or 0.0005, 0)
    )
    local engineMaximumConvectionCooling = math.max(
        tonumber(ADS_Config.THERMAL.CONVECTION_FACTOR) or 0.0005,
        0
    ) * engineMaximumDeltaFactor
    local engineHeatEffect = ADS_VehiclePerformance.resolveEffect(vehicle, "ENGINE_MAX_HEAT_MODIFIER")
    local enginePotentialHeat = math.max(
        (tonumber(engineConfig.MAX_HEAT) or 1.05)
            + math.max(tonumber(engineHeatEffect ~= nil and engineHeatEffect.value) or 0, 0),
        0.001
    ) * math.max(tonumber(ADS_Config.THERMAL.WARMING_BOOST_POWER) or 1, 1)

    local fanConfig = ADS_Config.THERMAL.FAN
    local fanDrive = tostring(engineDebug.fanDrive or "?")
    local fanEngagement = math.clamp(tonumber(engineDebug.fanEngagement) or 0, 0, 1)
    local fanFlow = math.clamp(tonumber(engineDebug.fanFlow) or 0, 0, 1)
    local ramAirFlow = math.clamp(tonumber(engineDebug.ramAirFlow) or 0, 0, 1)
    local airflow = math.clamp(tonumber(engineDebug.airflow) or 0, 0, 1)
    local airflowFactor = math.max(tonumber(engineDebug.radiatorAirflowFactor) or 0, 0)
    local coolantMultiplier = math.max(tonumber(engineDebug.coolantCoolingMultiplier) or 1, 0)
    local thermostatOpening = math.clamp(tonumber(spec.thermostatState) or 0, 0, 1)

    local engineEntry = createTemperatureDisplayEntry(
        "engine",
        "ENGINE",
        engineTemperature,
        sanitizeNumber(spec.rawEngineTemperature, engineTemperature, -80, 160),
        sanitizeNumber(engineConfig.PID_TARGET_TEMP, 90, -80, 160),
        sanitizeNumber(engineFactorConfig.TEMPERATURE_THRESHOLD, 95, -80, 160),
        sanitizeNumber(engineFactorConfig.FULL_EFFECT_TEMPERATURE, 120, -80, 160),
        {
            label = "THERMOSTAT",
            value = thermostatOpening
        },
        engineDebug,
        {
            {label = "engine load", value = math.max(engineHeat - engineLubHeat, 0), minimum = 0, maximum = enginePotentialHeat},
            {
                label = "bad lubrication",
                value = engineLubHeat,
                minimum = 0,
                maximum = enginePotentialHeat
                    * math.max(tonumber(engineConfig.LOAD_FACTOR_MAX) or 1, 0)
                    * math.max(tonumber(engineConfig.BAD_LUBRICATION_EXTRA_HEAT) or 0.35, 0)
            },
            {label = "lubrication factor", value = math.max(tonumber(engineDebug.lubricationHeatFactor) or 0, 0), valuePrefix = "x", minimum = 0, maximum = 1}
        },
        {
            {label = "radiator", value = engineRadiator * engineCoolingScale, minimum = 0, maximum = engineMaximumRadiatorCooling},
            {label = "convection", value = engineConvection * engineCoolingScale, minimum = 0, maximum = engineMaximumConvectionCooling},
            {label = "radiator airflow", value = airflowFactor, valueText = formatDebugMultiplier(airflowFactor), minimum = 0, maximum = 1},
            {label = "fan flow", value = fanFlow, valueText = formatDebugPercent(fanFlow), minimum = 0, maximum = 1},
            {label = "ram air", value = ramAirFlow, valueText = formatDebugPercent(ramAirFlow), minimum = 0, maximum = 1},
            {label = "coolant condition", value = coolantMultiplier, valueText = formatDebugMultiplier(coolantMultiplier), minimum = 0, maximum = 1}
        },
        {
            string.format(
                "heat %.3f = load %.3f + lubrication %.3f | cooling %.3f = radiator %.3f + convection %.3f",
                engineHeat,
                math.max(engineHeat - engineLubHeat, 0),
                engineLubHeat,
                engineTotalCooling,
                engineRadiator * engineCoolingScale,
                engineConvection * engineCoolingScale
            ),
            string.format(
                "radiator: thermostat %s [%s..%s]%s | airflow %s | dirt %s | coolant %s (quality -%s, level -%s)",
                formatDebugPercent(thermostatOpening),
                formatDebugPercent(tonumber(engineDebug.thermostatMinOpening) or 0),
                formatDebugPercent(tonumber(engineDebug.thermostatMaxOpening) or 1),
                engineDebug.thermostatIntermittentStuck == true and " STUCK" or "",
                formatDebugMultiplier(airflowFactor),
                formatDebugMultiplier(tonumber(engineDebug.radiatorDirtFactor) or 1),
                formatDebugMultiplier(coolantMultiplier),
                formatDebugPercent(tonumber(engineDebug.coolantQualityCoolingReduction) or 0),
                formatDebugPercent(tonumber(engineDebug.coolantLevelCoolingReduction) or 0)
            ),
            string.format(
                "airflow %s = sqrt(fan %s^2 + ram %s^2) -> radiator %s = %.2f + %.2f * air^%.2f",
                formatDebugPercent(airflow),
                formatDebugPercent(fanFlow),
                formatDebugPercent(ramAirFlow),
                formatDebugMultiplier(airflowFactor),
                tonumber(fanConfig.RADIATOR_BASE_FACTOR) or 0,
                1 - (tonumber(fanConfig.RADIATOR_BASE_FACTOR) or 0),
                tonumber(fanConfig.AIRFLOW_EXPONENT) or 1
            ),
            string.format(
                "fan %s: clutch %s -> %s | rpm %s | drive %s => fan flow %s | rotation %s",
                fanDrive,
                formatDebugPercent(fanEngagement),
                formatDebugPercent(tonumber(engineDebug.fanTargetEngagement) or 0),
                formatDebugMultiplier(tonumber(engineDebug.fanRpmFactor) or 0),
                formatDebugPercent(tonumber(engineDebug.fanDriveScale) or 1),
                formatDebugPercent(fanFlow),
                formatDebugPercent(M.getCoolingFanSpeed(vehicle))
            ),
            getFanControllerDebugLine(engineDebug)
        }
    )
    engineEntry.extraControllers = {
        {
            label = "FAN CLUTCH",
            value = fanEngagement,
            valueText = fanDrive == M.FAN_DRIVES.DIRECT and "direct" or formatDebugPercent(fanEngagement)
        }
    }
    table.insert(entries, engineEntry)

    if spec.transmissionTemperature ~= nil then
        local transmissionDebug = spec.debugData.transmissionTemp or {}
        local transmissionTemperature = sanitizeNumber(spec.transmissionTemperature, engineTemperature, -80, 180)
        local transmissionConfig = ADS_Config.THERMAL.TRANSMISSION
        local transmissionFactorConfig = ADS_Config.FACTORS.TRANSMISSION_OVERHEAT
        local speedCooling = math.max(tonumber(transmissionDebug.speedCooling) or 0, 0)
        local convectionCooling = math.max(tonumber(transmissionDebug.convectionCooling) or 0, 0)
        local radiatorCooling = math.max(tonumber(transmissionDebug.radiatorCooling) or 0, 0)
        local totalTransmissionHeat = math.max(tonumber(transmissionDebug.totalHeat) or 0, 0)
        local totalTransmissionCooling = math.max(tonumber(transmissionDebug.totalCooling) or 0, 0)
        local transmissionHeat = math.max(tonumber(transmissionDebug.transmissionHeat) or 0, 0)
        local hydraulicHeat = math.max(tonumber(transmissionDebug.hydraulicHeat) or 0, 0)
        local hydraulicSteeringHeat = math.max(tonumber(transmissionDebug.hydraulicSteeringHeat) or 0, 0)
        local hydraulicHoldHeat = math.max(tonumber(transmissionDebug.hydraulicHoldHeat) or 0, 0)
        local hydraulicMovementHeat = math.max(tonumber(transmissionDebug.hydraulicMovementHeat) or 0, 0)
        local transmissionLubricationHeat = math.max(
            tonumber(transmissionDebug.transmissionLubricationExtraHeat) or 0,
            0
        )
        local hydraulicLubricationHeat = math.max(
            tonumber(transmissionDebug.hydraulicLubricationExtraHeat) or 0,
            0
        )
        local transmissionLubHeat = math.max(tonumber(transmissionDebug.transmissionLubricationExtraHeat) or 0, 0)
            + math.max(tonumber(transmissionDebug.hydraulicLubricationExtraHeat) or 0, 0)
        local transmissionSpeedBoost = (radiatorCooling + convectionCooling) * speedCooling
        local transmissionCoolingParts = radiatorCooling + convectionCooling + transmissionSpeedBoost
        local transmissionCoolingScale = transmissionCoolingParts > 0
            and totalTransmissionCooling / transmissionCoolingParts
            or 0
        local transmissionMinimumHeat, transmissionMaximumHeat, transmissionType = getTransmissionHeatRange(vehicle)
        local transmissionHeatEffect = ADS_VehiclePerformance.resolveEffect(vehicle, "TRANSMISSION_MAX_HEAT_MODIFIER")
        transmissionMaximumHeat = math.max(
            transmissionMaximumHeat
                + math.max(tonumber(transmissionHeatEffect ~= nil and transmissionHeatEffect.value) or 0, 0),
            0.001
        )
        local transmissionPotentialHeat = transmissionMaximumHeat
            * math.max(tonumber(transmissionConfig.LOAD_FACTOR_MAX) or 1.1, 0)
            * math.max(tonumber(transmissionConfig.CVT_SLIP_FACTOR) or 2, 1)
            * math.max(tonumber(transmissionConfig.ACCELERATION_FACTOR_MAX) or 2, 1)
            * math.max(tonumber(transmissionConfig.WHEEL_SLIP_FACTOR_MAX) or 1.4, 1)
            * math.max(tonumber(transmissionConfig.FAILURE_CLUTCH_SLIP_HEAT_MULTIPLIER) or 2, 1)
            * math.max(tonumber(ADS_Config.THERMAL.WARMING_BOOST_POWER) or 1, 1)
        local hydraulicConfig = ADS_Config.THERMAL.HYDRAULIC
        local hydraulicPotentialHeat = math.max(tonumber(hydraulicConfig.STEERING_HEAT) or 0, 0)
            + math.max(
                math.max(tonumber(hydraulicConfig.HOLD_HEAT_MAX) or 0, 0),
                math.max(tonumber(hydraulicConfig.MOVEMENT_HEAT_MAX) or 0, 0),
                math.max(tonumber(hydraulicConfig.MAX_HEAT) or 0, 0)
            )
        local lubricationPotentialHeat = transmissionPotentialHeat
                * math.max(getTransmissionBadLubricationExtraHeat(transmissionType), 0)
            + hydraulicPotentialHeat
                * math.max(tonumber(hydraulicConfig.BAD_LUBRICATION_EXTRA_HEAT) or 0, 0)
        local transmissionMaximumDeltaTemperature = 180 - (-80)
        local transmissionMaximumDeltaFactor = transmissionMaximumDeltaTemperature
            ^ math.max(tonumber(ADS_Config.THERMAL.DELTATEMP_FACTOR_DEGREE) or 1.25, 0)
        local converterSlipHeat = math.max(tonumber(transmissionDebug.converterLockupExtraHeat) or 0, 0)
        local cvtSlipHeat = math.max(tonumber(transmissionDebug.cvtUpperSlipExtraHeat) or 0, 0)
        local internalDragHeat = math.max(tonumber(transmissionDebug.internalDragExtraHeat) or 0, 0)
        local finalDriveDragHeat = math.max(tonumber(transmissionDebug.finalDriveDragExtraHeat) or 0, 0)
        local cvtPressureDropHeat = math.max(tonumber(transmissionDebug.cvtPressureDropExtraHeat) or 0, 0)
        local transmissionBaseHeat = math.max(
            transmissionHeat - transmissionLubricationHeat - converterSlipHeat - cvtSlipHeat - internalDragHeat - finalDriveDragHeat - cvtPressureDropHeat,
            0
        )
        local transmissionSlipHeatMaximum = math.max(transmissionMaximumHeat - transmissionMinimumHeat, 0.001)
        local transmissionMaximumRadiatorCooling = math.max(
            tonumber(transmissionConfig.RADIATOR_MAX_COOLING) or 0.005,
            0
        ) * transmissionMaximumDeltaFactor
        local transmissionMaximumConvectionCooling = math.max(
            tonumber(ADS_Config.THERMAL.CONVECTION_FACTOR) or 0.0005,
            0
        ) * transmissionMaximumDeltaFactor
        local transmissionMaximumSpeedCooling = (
            transmissionMaximumRadiatorCooling + transmissionMaximumConvectionCooling
        ) * math.max(tonumber(ADS_Config.THERMAL.SPEED_COOLING_MAX_EFFECT) or 0.3, 0)
        -- Heating factors are grouped: what the gearbox makes and what the hydraulic pump makes.
        local hydraulicSimulation = ADS_Hydraulic ~= nil and ADS_Hydraulic.getState(vehicle) or nil
        local badOilConfig = math.max(tonumber(hydraulicConfig.BAD_LUBRICATION_EXTRA_HEAT) or 0, 0)
        local heatSources = {
            {label = "TRANSMISSION", isHeader = true, color = {1.0, 0.80, 0.52, 1}},
            {label = "gearbox", value = transmissionBaseHeat, minimum = 0, maximum = transmissionPotentialHeat},
            {label = "lockup slip heat", value = converterSlipHeat, minimum = 0, maximum = transmissionSlipHeatMaximum},
            {label = "CVT slip heat", value = cvtSlipHeat, minimum = 0, maximum = transmissionSlipHeatMaximum},
            {label = "internal drag heat", value = internalDragHeat, minimum = 0, maximum = transmissionSlipHeatMaximum},
            {label = "final-drive drag heat", value = finalDriveDragHeat, minimum = 0, maximum = transmissionSlipHeatMaximum},
            {label = "CVT pressure drop heat", value = cvtPressureDropHeat, minimum = 0, maximum = transmissionSlipHeatMaximum},
            {label = "bad oil", value = transmissionLubricationHeat, minimum = 0, maximum = math.max(transmissionPotentialHeat * math.max(getTransmissionBadLubricationExtraHeat(transmissionType), 0), 0.001)},
            {label = "load factor", value = math.max(tonumber(transmissionDebug.loadFactor) or 0, 0), valuePrefix = "x", minimum = math.max(transmissionMinimumHeat, 0), maximum = math.max(tonumber(transmissionConfig.LOAD_FACTOR_MAX) or 1.1, 0.001)},
            {label = "slip factor", value = math.max(tonumber(transmissionDebug.slipFactor) or 0, 0), valuePrefix = "x", minimum = math.max(tonumber(transmissionConfig.SLIP_FACTOR) or 1, 0), maximum = math.max(tonumber(transmissionConfig.CVT_SLIP_FACTOR) or 2, 1)},
            {label = "acceleration", value = math.max(tonumber(transmissionDebug.accFactor) or 0, 0), valuePrefix = "x", minimum = math.max(tonumber(transmissionConfig.ACCELERATION_FACTOR) or 1, 0), maximum = math.max(tonumber(transmissionConfig.ACCELERATION_FACTOR_MAX) or 2, 1)},
            {label = "wheel slip", value = math.max(tonumber(transmissionDebug.wheelSlipFactor) or 0, 0), valuePrefix = "x", minimum = math.max(tonumber(transmissionConfig.WHEEL_SLIP_FACTOR) or 1, 0), maximum = math.max(tonumber(transmissionConfig.WHEEL_SLIP_FACTOR_MAX) or 1.4, 1)},
            {label = "clutch slip", value = math.max(tonumber(transmissionDebug.failureClutchSlipHeatMultiplier) or 1, 1), valuePrefix = "x", minimum = 1, maximum = math.max(tonumber(transmissionConfig.FAILURE_CLUTCH_SLIP_HEAT_MULTIPLIER) or 2, 1)}
        }
        -- Separate work hydraulics have their own card below; a machine without
        -- hydraulic components shows no hydraulic heat at all.
        local separateHydraulics = spec.hydraulicOilTemperature ~= nil
            or ADS_Components.getSystemComponentCount(vehicle, "hydraulics") <= 0
        if not separateHydraulics then
            table.insert(heatSources, {label = "HYDRAULICS", isHeader = true, color = {0.35, 0.85, 0.80, 1}})
        end
        if separateHydraulics then
            -- nothing: the hydraulic heat goes to the hydraulic oil node
        elseif hydraulicSimulation ~= nil then
            -- Simulated: steady pump losses and the valve burst (relief spill, throttled lowering).
            local hydraulicHeatMaximum = math.max(tonumber(hydraulicConfig.MAX_HEAT) or 2.5, 0.001)
            table.insert(heatSources, {label = "pump losses", value = math.max(tonumber(transmissionDebug.hydraulicPumpLossHeat) or 0, 0), minimum = 0, maximum = hydraulicHeatMaximum})
            table.insert(heatSources, {label = "valve (relief/lowering)", value = math.max(tonumber(transmissionDebug.hydraulicValveHeat) or 0, 0), minimum = 0, maximum = hydraulicHeatMaximum})
        else
            table.insert(heatSources, {label = "steering (est.)", value = hydraulicSteeringHeat, minimum = 0, maximum = math.max(tonumber(hydraulicConfig.STEERING_HEAT) or 0.1, 0.001)})
            table.insert(heatSources, {label = "hold (est.)", value = hydraulicHoldHeat, minimum = 0, maximum = math.max(tonumber(hydraulicConfig.HOLD_HEAT_MAX) or 0.25, 0.001)})
            table.insert(heatSources, {label = "work (est.)", value = hydraulicMovementHeat, minimum = 0, maximum = math.max(tonumber(hydraulicConfig.MOVEMENT_HEAT_MAX) or 0.75, 0.001)})
        end
        if not separateHydraulics then
            table.insert(heatSources, {label = "bad oil", value = hydraulicLubricationHeat, minimum = 0, maximum = math.max(hydraulicPotentialHeat * badOilConfig, 0.001)})
        end
        table.insert(entries, createTemperatureDisplayEntry(
            "transmission",
            separateHydraulics and "TRANSMISSION" or "TRANSMISSION / HYDRAULICS",
            transmissionTemperature,
            sanitizeNumber(spec.rawTransmissionTemperature, transmissionTemperature, -80, 180),
            sanitizeNumber(transmissionFactorConfig.TEMPERATURE_THRESHOLD, 95, -80, 180) - 10,
            sanitizeNumber(transmissionFactorConfig.TEMPERATURE_THRESHOLD, 95, -80, 180),
            sanitizeNumber(transmissionFactorConfig.FULL_EFFECT_TEMPERATURE, 120, -80, 180),
            {
                label = "THERMOSTAT",
                value = math.clamp(tonumber(spec.oilCoolerFlow) or 0, 0, 1)
            },
            transmissionDebug,
            heatSources,
            {
                {label = "radiator", value = radiatorCooling * transmissionCoolingScale, minimum = 0, maximum = transmissionMaximumRadiatorCooling},
                {label = "convection", value = convectionCooling * transmissionCoolingScale, minimum = 0, maximum = transmissionMaximumConvectionCooling},
                {label = "speed boost", value = transmissionSpeedBoost * transmissionCoolingScale, minimum = 0, maximum = transmissionMaximumSpeedCooling}
            },
            {
                string.format(
                    "heat %.3f = gearbox %.3f + lockup slip %.3f + CVT slip %.3f + internal drag %.3f + final-drive drag %.3f + CVT pressure drop %.3f + hydraulic pump %.3f + bad oil %.3f (transmission %.3f, hydraulics %.3f) | cooling %.3f = radiator %.3f + convection %.3f + speed %.3f",
                    totalTransmissionHeat,
                    transmissionBaseHeat,
                    converterSlipHeat,
                    cvtSlipHeat,
                    internalDragHeat,
                    finalDriveDragHeat,
                    cvtPressureDropHeat,
                    hydraulicSteeringHeat + hydraulicHoldHeat + hydraulicMovementHeat,
                    transmissionLubHeat,
                    transmissionLubricationHeat,
                    hydraulicLubricationHeat,
                    totalTransmissionCooling,
                    radiatorCooling * transmissionCoolingScale,
                    convectionCooling * transmissionCoolingScale,
                    transmissionSpeedBoost * transmissionCoolingScale
                ),
                string.format(
                    "load %.3f | slip %.3f | acceleration %.3f | cooler flow %.3f | lockup slip heat %.3f | CVT slip heat %.3f | internal drag heat %.3f | final-drive drag heat %.3f | CVT pressure drop heat %.3f",
                    tonumber(transmissionDebug.loadFactor) or 0,
                    tonumber(transmissionDebug.slipFactor) or 0,
                    tonumber(transmissionDebug.accFactor) or 0,
                    tonumber(spec.oilCoolerFlow) or 0,
                    converterSlipHeat,
                    cvtSlipHeat,
                    internalDragHeat,
                    finalDriveDragHeat,
                    cvtPressureDropHeat
                ),
                separateHydraulics and "hydraulics: separate circuit, own oil node"
                or hydraulicSimulation ~= nil and hydraulicSimulation.pump ~= nil and string.format(
                    "hydraulic heat %.2f kW -> %.3f units: excess flow/drops %.2f + leakage %.2f + pump friction %.2f + relief %.2f + lowering %.2f kW | %.0f / %.0f bar | flow %.0f / %.0f l/min",
                    hydraulicSimulation.heatPowerKw or 0, hydraulicMovementHeat,
                    math.max((hydraulicSimulation.pumpLossHeatKw or 0) - (hydraulicSimulation.leakageHeatKw or 0) - (hydraulicSimulation.mechanicalHeatKw or 0), 0),
                    hydraulicSimulation.leakageHeatKw or 0, hydraulicSimulation.mechanicalHeatKw or 0,
                    hydraulicSimulation.reliefHeatKw or 0, hydraulicSimulation.throttleHeatKw or 0,
                    hydraulicSimulation.pressure or 0,
                    hydraulicSimulation.pump.relief or 0, hydraulicSimulation.pumpFlow or 0, hydraulicSimulation.availableFlow or 0
                ) or "hydraulic pump: simulation unavailable, estimated heat in use"
            }
        ))
    end
    if spec.hydraulicOilTemperature ~= nil then
        table.insert(entries, M.getHydraulicOilDebugEntry(vehicle, spec))
    end
    return entries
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
    spec._lastSyncThermal_coolingFanSpeedCommand = spec.coolingFanSpeedCommand
    spec._lastSyncThermal_rawHydraulicOilTemperature = spec.rawHydraulicOilTemperature
    spec._lastSyncThermal_hydraulicOilCoolerFlow = spec.hydraulicOilCoolerFlow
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
        )
        or syncFloatChanged(
            spec._lastSyncThermal_coolingFanSpeedCommand,
            spec.coolingFanSpeedCommand,
            M.FAN_SYNC_EPSILON
        )
        or (spec._lastSyncThermal_rawHydraulicOilTemperature == nil) ~= (spec.rawHydraulicOilTemperature == nil)
        or syncFloatChanged(
            spec._lastSyncThermal_rawHydraulicOilTemperature,
            spec.rawHydraulicOilTemperature,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            spec._lastSyncThermal_hydraulicOilCoolerFlow,
            spec.hydraulicOilCoolerFlow,
            M.SYNC_EPSILON
        ) then
        return M.raiseDirty(vehicle)
    end

    return false
end

-- ==========================================================
--                    THERMAL PROCESSING
-- ==========================================================

function M.updateThermalSystems(vehicle, dt, inactive)
    local motor = vehicle:getMotor()
    if not motor then return end
    local isMotorStarted = not inactive and vehicle:getIsMotorStarted() or false
    local updateDelay = sanitizeNumber(ADS_Config.MAIN.UPDATE_DELAY, 250, 1)
    if isMotorStarted and dt > updateDelay * 2 then
        -- Catch up a stalled active cycle in its nominal steps: the thermostat
        -- controller and heat exchange are nonlinear. Ordinary frame jitter
        -- and the deliberately coarse passive cycle keep one calculation.
        local remaining = dt
        while remaining > 0 do
            local step = math.min(remaining, updateDelay)
            M.updateThermalSystems(vehicle, step, false)
            remaining = remaining - step
        end
        return
    end
    local spec = vehicle.spec_AdvancedDamageSystem
    local vehicleHaveCVT = AdvancedDamageSystem.hasCVTTransmission(vehicle)

    local motorLoad = sanitizeNumber(spec.dynamicMotorLoad or vehicle:getMotorLoadPercentage(), 0, 0, 1.5)
    local motorRpm = sanitizeNumber(vehicle:getMotorRpmPercentage(), 0, 0, 1.5)
    local dirt = sanitizeNumber(spec.radiatorClogging, 0, 0, 1)
    local eviromentTemp = getEnvironmentTemperature()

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

    local hasHydraulicOilNode = M.hasHydraulicOilNode(vehicle)
    if hasHydraulicOilNode then
        -- A new node starts from the transmission oil the hydraulics shared so far.
        local startTemperature = spec.hydraulicOilTemperature or spec.transmissionTemperature
        spec.hydraulicOilTemperature = sanitizeNumber(spec.hydraulicOilTemperature, startTemperature, -80, 180)
        spec.rawHydraulicOilTemperature = sanitizeNumber(spec.rawHydraulicOilTemperature, spec.hydraulicOilTemperature, -80, 180)
        spec.hydraulicOilCoolerFlow = sanitizeNumber(spec.hydraulicOilCoolerFlow, 0, 0, 1)
        if spec.hydraulicOilTemperature < eviromentTemp or (g_sleepManager.isSleeping and not isMotorStarted) then spec.hydraulicOilTemperature = eviromentTemp end
        if spec.rawHydraulicOilTemperature < eviromentTemp or (g_sleepManager.isSleeping and not isMotorStarted) then spec.rawHydraulicOilTemperature = eviromentTemp end
    else
        spec.hydraulicOilTemperature = nil
        spec.rawHydraulicOilTemperature = nil
    end

    if not AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
        vehicle:updateEngineThermalModel(dt, spec, isMotorStarted, motorLoad, eviromentTemp, dirt)
    end

    if vehicleHaveCVT and AdvancedDamageSystem.hasCVTAddon(vehicle) then
        -- CVTaddon mirrors the engine temperature. A parked step uses the
        -- engine just cooled above rather than a newly running native reading.
        local temperature = inactive and spec.rawEngineTemperature or vehicle.spec_motorized.motorTemperature.value
        spec.rawTransmissionTemperature = sanitizeNumber(temperature, spec.rawEngineTemperature, -80, 180)
    else
        vehicle:updateTransmissionThermalModel(dt, spec, isMotorStarted, motorLoad, motorRpm, eviromentTemp, dirt, vehicleHaveCVT)
    end

    if hasHydraulicOilNode then
        M.updateHydraulicOilThermalModel(vehicle, dt, spec, isMotorStarted, motorRpm, eviromentTemp, dirt)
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
    local eviromentTemp = getEnvironmentTemperature()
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

    if spec.rawHydraulicOilTemperature == nil then
        spec.hydraulicOilTemperature = nil
        return
    end
    local rawHydraulicOilTemperature = sanitizeNumber(spec.rawHydraulicOilTemperature, eviromentTemp, -80, 180)
    local currentHydraulicOilTemperature = sanitizeNumber(spec.hydraulicOilTemperature, rawHydraulicOilTemperature, -80, 180)
    if math.abs(rawHydraulicOilTemperature - currentHydraulicOilTemperature) >= snapThreshold then
        spec.hydraulicOilTemperature = math.max(rawHydraulicOilTemperature, eviromentTemp)
    else
        spec.hydraulicOilTemperature = math.max(currentHydraulicOilTemperature + alpha * (rawHydraulicOilTemperature - currentHydraulicOilTemperature), eviromentTemp)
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

    local engineHeatEffect = ADS_VehiclePerformance.resolveEffect(vehicle, "ENGINE_MAX_HEAT_MODIFIER")
    local engineHeatModifier = engineHeatEffect ~= nil and engineHeatEffect.value or 0
    local engineMaxHeat = C.MAX_HEAT + sanitizeNumber(engineHeatModifier, 0, -C.MAX_HEAT, 1000)
    local rawEngineTemperature = sanitizeNumber(spec.rawEngineTemperature, 20, -80, 160)
    local warmBoost = rawEngineTemperature < C.WARMING_BOOST_THRESHOLD
        and thermalConfig.WARMING_BOOST_POWER
        or 1.0

    local heat = (C.MIN_HEAT
        + math.clamp(motorLoad, C.LOAD_FACTOR_MIN, C.LOAD_FACTOR_MAX) * (engineMaxHeat - C.MIN_HEAT))
        * warmBoost
    local lubricationHeatFactor = 0
    local lubricationExtraHeat = 0
    local lubricationHeatEffect = ADS_VehiclePerformance.resolveEffect(
        vehicle,
        "ENGINE_HEAT_MODIFIER"
    )
    lubricationHeatFactor = sanitizeNumber(
        lubricationHeatEffect ~= nil and lubricationHeatEffect.value,
        0.0,
        0.0,
        1.0
    )

    if lubricationHeatFactor > 0 then
        lubricationExtraHeat = heat
            * math.clamp(motorLoad, 0.0, C.LOAD_FACTOR_MAX)
            * lubricationHeatFactor
            * C.BAD_LUBRICATION_EXTRA_HEAT
        heat = heat + lubricationExtraHeat
    end

    return heat, lubricationHeatFactor, lubricationExtraHeat
end

local function getCoolantCoolingState(spec, thermalConfig, C)
    local coolant = spec.consumables.coolant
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
    local coolantTier = coolant.tier or "ORIGINAL"
    local tiersConfig = (ADS_Config.CONSUMABLES or {}).COOLANT_TIERS or {}
    local tierConfig = tiersConfig[coolantTier] or tiersConfig.ORIGINAL or {}
    local tierCoolingMultiplier = sanitizeNumber(tierConfig.COOLING_EFFICIENCY_MULTIPLIER, 1.0, 0.1, 3.0)

    local coolingMultiplier = math.clamp(
        (1.0 - qualityReduction) * (1.0 - levelReduction) * tierCoolingMultiplier,
        0.0,
        2.0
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
    local coolantQuality,
        coolantLevel,
        coolantQualityFactor,
        coolantLevelFactor,
        coolantQualityCoolingReduction,
        coolantLevelCoolingReduction,
        coolantCoolingMultiplier = getCoolantCoolingState(spec, thermalConfig, C)

    if isMotorStarted == false then
        local offDebug = spec.debugData ~= nil and spec.debugData.engineTemp or nil
        if offDebug ~= nil then
            offDebug.fanRpmFactor, offDebug.fanFlow, offDebug.ramAirFlow = 0, 0, 0
            offDebug.airflow, offDebug.radiatorAirflowFactor = 0, 0
        end
        if (spec.engineTemperature or -99) < C.PID_TARGET_TEMP then
            return convectionCooling / thermalConfig.COOLING_SLOWDOWN_POWER,
                0,
                convectionCooling,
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
                coolantQuality,
                coolantLevel,
                coolantQualityFactor,
                coolantLevelFactor,
                coolantQualityCoolingReduction,
                coolantLevelCoolingReduction,
                coolantCoolingMultiplier
        end
    end

    -- The clutch engagement comes from the previous thermal step, like the
    -- thermostat position. A drive failure caps the fan flow down to zero.
    -- Vehicle speed acts only through ram air here; the transmission keeps
    -- its separate speed bonus.
    local fanConfig = thermalConfig.FAN
    local fanState = spec.coolingFan or createCoolingFanState()
    local fanDriveScale = M.getCoolingFanDriveLimit(vehicle)
    local fanRpmFactor = getFanRpmFactor(vehicle, fanConfig)
    local fanFlow = math.clamp(sanitizeNumber(fanState.engagement, 0, 0, 1) * fanRpmFactor * fanDriveScale, 0, 1)
    local ramAirFlow = getRamAirFlow(vehicle:getLastSpeed(), fanConfig)
    local radiatorAirflowFactor, airflow = getRadiatorAirflowFactor(fanFlow, ramAirFlow, fanConfig)

    local dbg = spec.debugData ~= nil and spec.debugData.engineTemp or nil
    if dbg ~= nil then
        dbg.fanRpmFactor = fanRpmFactor
        dbg.fanDriveScale = fanDriveScale
        dbg.fanFlow = fanFlow
        dbg.ramAirFlow = ramAirFlow
        dbg.airflow = airflow
        dbg.radiatorAirflowFactor = radiatorAirflowFactor
        dbg.radiatorDirtFactor = 1 - thermalConfig.MAX_DIRT_INFLUENCE * (dirt ^ 3)
    end

    local coolantPumpScale = getEffectScale(vehicle, nil)
    local thermostatState = sanitizeNumber(spec.thermostatState, 0, 0, 1)
    local radiatorCooling = getEngineRadiatorCoolingCoefficient(
        C,
        thermalConfig.MAX_DIRT_INFLUENCE,
        dirt,
        thermostatState,
        coolantPumpScale,
        radiatorAirflowFactor
    )
        * (deltaTemp ^ thermalConfig.DELTATEMP_FACTOR_DEGREE)
        * coolantCoolingMultiplier
    return radiatorCooling + convectionCooling,
        radiatorCooling,
        convectionCooling,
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
    local lubricationHeatFactor, lubricationExtraHeat = 0, 0
    local coolantQuality, coolantLevel = 1, 1
    local coolantQualityFactor, coolantLevelFactor = 0, 0
    local coolantQualityCoolingReduction, coolantLevelCoolingReduction = 0, 0
    local coolantCoolingMultiplier = 1

    heat, lubricationHeatFactor, lubricationExtraHeat = getEngineHeat(vehicle, spec, motorLoad, isMotorStarted)
    cooling,
        radiatorCooling,
        convectionCooling,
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
    local minimumOpening, maximumOpening = getThermostatOpeningLimits(vehicle)
    local intermittentStuckPosition = isMotorStarted
        and getIntermittentThermostatStuckPosition(vehicle)
        or nil
    if spec.thermostatStuckedPosition ~= nil then
        spec.thermostatState = sanitizeNumber(spec.thermostatStuckedPosition, 0, 0, 1)
        spec.engTermPID.mechPos = spec.thermostatState
    elseif intermittentStuckPosition ~= nil then
        spec.thermostatState = intermittentStuckPosition
        spec.engTermPID.mechPos = intermittentStuckPosition
    elseif isMotorStarted and rawEngineTemp > C.THERMOSTAT_MIN_TEMP then
        local thermostatScale = getEffectScale(vehicle, "THERMOSTAT_RESPONSE_MODIFIER")
        spec.thermostatState = M.getNewTermostatState(
            dt,
            rawEngineTemp,
            C.PID_TARGET_TEMP,
            spec.engTermPID,
            thermostatScale,
            spec.year,
            spec.thermostatStuckedPosition,
            minimumOpening,
            maximumOpening,
            dbg,
            ADS_VehicleProfile.getThermostatType(vehicle)
        )
    else
        spec.thermostatState = minimumOpening
        spec.engTermPID.mechPos = minimumOpening
        spec.engTermPID.integral = 0
        spec.engTermPID.lastError = 0

        dbg.kp = 0
        dbg.stiction = 0
        dbg.waxSpeed = 0
    end

    spec.coolingFan = spec.coolingFan or createCoolingFanState()
    updateCoolingFan(vehicle, spec, safeDt / 1000, rawEngineTemp, isMotorStarted, dbg)

    dbg.totalHeat = heat
    dbg.lubricationHeatFactor = lubricationHeatFactor
    dbg.lubricationExtraHeat = lubricationExtraHeat
    dbg.totalCooling = cooling
    dbg.radiatorCooling = radiatorCooling
    dbg.convectionCooling = convectionCooling
    dbg.coolantQuality = coolantQuality
    dbg.coolantLevel = coolantLevel
    dbg.coolantQualityFactor = coolantQualityFactor
    dbg.coolantLevelFactor = coolantLevelFactor
    dbg.coolantQualityCoolingReduction = coolantQualityCoolingReduction
    dbg.coolantLevelCoolingReduction = coolantLevelCoolingReduction
    dbg.coolantCoolingMultiplier = coolantCoolingMultiplier
    dbg.thermostatMinOpening = minimumOpening
    dbg.thermostatMaxOpening = maximumOpening
    dbg.thermostatIntermittentStuck = intermittentStuckPosition ~= nil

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
    local failureClutchSlipHeatMultiplier = 1.0
    local converterLockupTorqueLoss = 0
    local converterLockupSlipRatio = 0
    local converterLockupLoadFactor = 0
    local converterLockupExtraHeat = 0
    local converterLockupLossTorque = 0
    local converterLockupLostPowerHp = 0
    local internalDragTorqueLoss = 0
    local internalDragSpeedRatio = 0
    local internalDragSpeedFactor = 0
    local internalDragExtraHeat = 0
    local internalDragLostPowerHp = 0
    local finalDriveDragExtraHeat = 0
    local cvtPressureDropExtraHeat = 0
    local cvtUpperSlipTorqueLoss = 0
    local cvtUpperSlipCommandedLoss = 0
    local cvtUpperSlipSpeedRatio = 0
    local cvtUpperSlipLoadFactor = 0
    local cvtUpperSlipExtraHeat = 0
    local cvtUpperSlipLossTorque = 0
    local cvtUpperSlipLostPowerHp = 0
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
            failureClutchSlipHeatMultiplier,
            converterLockupTorqueLoss,
            converterLockupSlipRatio,
            converterLockupLoadFactor,
            converterLockupExtraHeat,
            converterLockupLossTorque,
            converterLockupLostPowerHp,
            internalDragTorqueLoss,
            internalDragSpeedRatio,
            internalDragSpeedFactor,
            internalDragExtraHeat,
            internalDragLostPowerHp,
            finalDriveDragExtraHeat,
            cvtPressureDropExtraHeat,
            cvtUpperSlipTorqueLoss,
            cvtUpperSlipCommandedLoss,
            cvtUpperSlipSpeedRatio,
            cvtUpperSlipLoadFactor,
            cvtUpperSlipExtraHeat,
            cvtUpperSlipLossTorque,
            cvtUpperSlipLostPowerHp,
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

    local cvtSlipEffect = ADS_VehiclePerformance.resolveEffect(vehicle, "CVT_SLIP_EFFECT")
    if isCVT and cvtSlipEffect ~= nil and cvtSlipEffect.value > 0 then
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

    local transmissionHeatEffect = ADS_VehiclePerformance.resolveEffect(vehicle, "TRANSMISSION_MAX_HEAT_MODIFIER")
    local transmissionHeatModifier = transmissionHeatEffect ~= nil and transmissionHeatEffect.value or 0
    maxHeat = maxHeat + sanitizeNumber(transmissionHeatModifier, 0, -maxHeat, 1000)
    local rawTransmissionTemperature = sanitizeNumber(spec.rawTransmissionTemperature, 20, -80, 180)
    local warmBoost = rawTransmissionTemperature < C.WARMING_BOOST_THRESHOLD
        and thermalConfig.WARMING_BOOST_POWER
        or 1.0
    local heat = minHeat + (maxHeat - minHeat) * loadFactor * slipFactor * accFactor * wheelSlipFactor * warmBoost

    -- Only the wet Powershift clutch pack transfers clutch-slip heat into the
    -- transmission-oil thermal model; a dry clutch remains thermally separate.
    local hasWetPowershiftClutch = ADS_Components ~= nil
        and ADS_Components.hasComponent ~= nil
        and ADS_Components.hasComponent(vehicle, "powershiftClutchPack")
    local clutchSlipEffect = ADS_VehiclePerformance.resolveEffect(vehicle, "CLUTCH_SLIP_EFFECT")
    local slipDuration = math.max(sanitizeNumber(motor.clutchSlippingTime, 0, 0), 1)
    local slipRemaining = math.clamp(sanitizeNumber(motor.clutchSlippingTimer, 0, 0), 0, slipDuration)
    -- gearChangeTimer covers the preceding neutral phase. The clutch only starts slipping
    -- after a gear is engaged, so clutchSlippingTimer is the authoritative runtime state.
    if hasWetPowershiftClutch
        and clutchSlipEffect ~= nil
        and clutchSlipEffect.value > 0
        and slipRemaining > 0 then
        local slipProgress = 1 - slipRemaining / slipDuration
        local maximumMultiplier = math.max(sanitizeNumber(C.FAILURE_CLUTCH_SLIP_HEAT_MULTIPLIER, 2.0, 1.0), 1.0)
        failureClutchSlipHeatMultiplier = 1 + (maximumMultiplier - 1) * (1 - slipProgress) ^ 2
        heat = heat * failureClutchSlipHeatMultiplier
    end

    if ADS_VehiclePerformance.getTorqueConverterLockupSlipHeat ~= nil then
        converterLockupExtraHeat,
            converterLockupTorqueLoss,
            converterLockupSlipRatio,
            converterLockupLoadFactor,
            converterLockupLossTorque,
            converterLockupLostPowerHp = ADS_VehiclePerformance.getTorqueConverterLockupSlipHeat(
                vehicle,
                motor,
                motorLoad,
                math.max(maxHeat - minHeat, 0)
            )
        heat = heat + converterLockupExtraHeat
    end

    if ADS_VehiclePerformance.getCvtUpperSlipHeat ~= nil then
        cvtUpperSlipExtraHeat,
            cvtUpperSlipTorqueLoss,
            cvtUpperSlipCommandedLoss,
            cvtUpperSlipSpeedRatio,
            cvtUpperSlipLoadFactor,
            cvtUpperSlipLossTorque,
            cvtUpperSlipLostPowerHp = ADS_VehiclePerformance.getCvtUpperSlipHeat(
                vehicle,
                motor,
                math.max(maxHeat - minHeat, 0)
            )
        heat = heat + cvtUpperSlipExtraHeat
    end

    if ADS_VehiclePerformance.getTransmissionInternalDragHeat ~= nil then
        internalDragExtraHeat,
            internalDragTorqueLoss,
            internalDragSpeedRatio,
            internalDragSpeedFactor,
            internalDragLostPowerHp = ADS_VehiclePerformance.getTransmissionInternalDragHeat(
                vehicle,
                math.max(maxHeat - minHeat, 0)
            )
        heat = heat + internalDragExtraHeat
    end

    if ADS_VehiclePerformance.getFinalDriveDragHeat ~= nil then
        finalDriveDragExtraHeat = ADS_VehiclePerformance.getFinalDriveDragHeat(
            vehicle,
            math.max(maxHeat - minHeat, 0)
        )
        heat = heat + finalDriveDragExtraHeat
    end

    if ADS_VehiclePerformance.getCvtPressureDropHeat ~= nil then
        cvtPressureDropExtraHeat = ADS_VehiclePerformance.getCvtPressureDropHeat(
            vehicle,
            math.max(maxHeat - minHeat, 0)
        )
        heat = heat + cvtPressureDropExtraHeat
    end

    local transmissionHeatModifierEffect = ADS_VehiclePerformance.resolveEffect(
        vehicle,
        "TRANSMISSION_HEAT_MODIFIER"
    )
    lubricationHeatFactor = sanitizeNumber(
        transmissionHeatModifierEffect ~= nil and transmissionHeatModifierEffect.value,
        0.0,
        0.0,
        1.0
    )
    if lubricationHeatFactor > 0 then
        lubricationExtraHeat = heat
            * math.clamp(motorLoad, 0.0, 1.0)
            * lubricationHeatFactor
        heat = heat + lubricationExtraHeat
    end

    return heat,
        loadFactor,
        slipFactor,
        wheelSlipFactor,
        accFactor,
        cvtSlipActive,
        cvtSlipLocked,
        failureClutchSlipHeatMultiplier,
        converterLockupTorqueLoss,
        converterLockupSlipRatio,
        converterLockupLoadFactor,
        converterLockupExtraHeat,
        converterLockupLossTorque,
        converterLockupLostPowerHp,
        internalDragTorqueLoss,
        internalDragSpeedRatio,
        internalDragSpeedFactor,
        internalDragExtraHeat,
        internalDragLostPowerHp,
        finalDriveDragExtraHeat,
        cvtPressureDropExtraHeat,
        cvtUpperSlipTorqueLoss,
        cvtUpperSlipCommandedLoss,
        cvtUpperSlipSpeedRatio,
        cvtUpperSlipLoadFactor,
        cvtUpperSlipExtraHeat,
        cvtUpperSlipLossTorque,
        cvtUpperSlipLostPowerHp,
        lubricationHeatFactor,
        lubricationExtraHeat,
        badLubricationExtraHeat
end

-- Heat units from a hydraulic simulation state: pump losses heat steadily, valve
-- heat (relief, lowering) in a stronger burst; the total is capped. For the
-- shared transmission oil both are scaled to the machine size by its engine
-- power; unscaled (separate oil node) the node divides by its own oil mass.
-- Returns total, pump loss share, valve share, size scale.
function M.getHydraulicSimulationHeat(simulation, unscaled)
    local C = ADS_Config.THERMAL.HYDRAULIC
    if simulation == nil then
        return 0, 0, 0, 1
    end
    local powerKw = simulation.pump ~= nil and tonumber(simulation.pump.enginePowerKw) or nil
    local scale = 1
    if unscaled ~= true and powerKw ~= nil and powerKw > 0 then
        scale = math.min(math.max(C.HEAT_REFERENCE_POWER_KW / powerKw, C.HEAT_SCALE_MIN), C.HEAT_SCALE_MAX)
    end
    local pumpLossHeat = math.max(tonumber(simulation.pumpLossHeatKw) or 0, 0) * C.HEAT_PER_KW * scale
    local valveHeat = math.max(tonumber(simulation.valveHeatKw) or 0, 0) * C.VALVE_HEAT_PER_KW * scale
    local uncapped = pumpLossHeat + valveHeat
    if uncapped <= 0 then
        return 0, 0, 0, scale
    end
    local total = math.min(uncapped, C.MAX_HEAT)
    return total, pumpLossHeat * total / uncapped, valveHeat * total / uncapped, scale
end

-- Hydraulic heat of the shared transmission oil or, with separate = true, of the
-- separate oil node (simulation heat unscaled, debug into that node).
local function getHydraulicHeat(vehicle, spec, isMotorStarted, separate)
    local C = ADS_Config.THERMAL.HYDRAULIC
    local steeringHeat = 0
    local holdHeat = 0
    local movementHeat = 0
    local holdMassRatio = 0
    local movementMassRatio = 0
    local lubricationHeatFactor = 0
    local lubricationExtraHeat = 0

    local hydraulicsAvailable = AdvancedDamageSystem.getVehicleCapability(vehicle, "hydraulicsEnabled") == true
        and ADS_Components.hasComponent(vehicle, "mainHydraulicPump")
    if not isMotorStarted or not hydraulicsAvailable then
        return 0,
            steeringHeat,
            holdHeat,
            movementHeat,
            holdMassRatio,
            movementMassRatio,
            lubricationHeatFactor,
            lubricationExtraHeat
    end

    -- The hydraulic simulation (server) supplies the real pump heat; without its
    -- state (simulation off) the mass-based estimate below stays in charge.
    local simulation = ADS_Hydraulic ~= nil and ADS_Hydraulic.getState(vehicle) or nil
    local isSimulated = simulation ~= nil and simulation.isRunning == true

    local steerState = spec.chassisSteerState or {}
    -- Steering without power assistance takes no oil and makes no heat.
    if not isSimulated and steerState.isMoving == true
        and (ADS_Hydraulic == nil or ADS_Hydraulic.resolvePowerSteering(vehicle) ~= false) then
        steeringHeat = C.STEERING_HEAT
    end

    local vehicleMass = vehicle.getTotalMass ~= nil and (vehicle:getTotalMass(true) or 0) or 0
    local heavyLiftConfig = ADS_Config.FACTORS.HEAVY_LIFT
    local heavyMassRatioThreshold = sanitizeNumber(heavyLiftConfig.MASS_RATIO_THRESHOLD, 0.6, 0, 1000)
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

    if isSimulated then
        local pumpLossHeat, valveHeat
        movementHeat, pumpLossHeat, valveHeat = M.getHydraulicSimulationHeat(simulation, separate)
        local dbg = spec.debugData ~= nil
            and (separate and spec.debugData.hydraulicOilTemp or spec.debugData.transmissionTemp)
            or nil
        if dbg ~= nil then
            dbg.hydraulicPumpLossHeat, dbg.hydraulicValveHeat = pumpLossHeat, valveHeat
        end
    elseif spec.isImplementOperating == true then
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
    local hydraulicHeatModifierEffect = ADS_VehiclePerformance.resolveEffect(
        vehicle,
        "HYDRAULIC_HEAT_MODIFIER"
    )
    lubricationHeatFactor = sanitizeNumber(
        hydraulicHeatModifierEffect ~= nil and hydraulicHeatModifierEffect.value,
        0.0,
        0.0,
        1.0
    )
    if heat > 0 and lubricationHeatFactor > 0 then
        lubricationExtraHeat = heat * lubricationHeatFactor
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

-- Thermal bypass of an oil cooler; coolerConfig defaults to the transmission one.
function M.getNewOilCoolerFlow(dt, currentTemp, currentFlow, stuckedPosition, debugData, coolerConfig)
    local C = coolerConfig or ADS_Config.THERMAL.TRANSMISSION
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
    local failureClutchSlipHeatMultiplier = 1.0
    local converterLockupTorqueLoss = 0
    local converterLockupSlipRatio = 0
    local converterLockupLoadFactor = 0
    local converterLockupExtraHeat = 0
    local converterLockupLossTorque = 0
    local converterLockupLostPowerHp = 0
    local internalDragTorqueLoss = 0
    local internalDragSpeedRatio = 0
    local internalDragSpeedFactor = 0
    local internalDragExtraHeat = 0
    local internalDragLostPowerHp = 0
    local finalDriveDragExtraHeat = 0
    local cvtPressureDropExtraHeat = 0
    local cvtUpperSlipTorqueLoss = 0
    local cvtUpperSlipCommandedLoss = 0
    local cvtUpperSlipSpeedRatio = 0
    local cvtUpperSlipLoadFactor = 0
    local cvtUpperSlipExtraHeat = 0
    local cvtUpperSlipLossTorque = 0
    local cvtUpperSlipLostPowerHp = 0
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
        failureClutchSlipHeatMultiplier,
        converterLockupTorqueLoss,
        converterLockupSlipRatio,
        converterLockupLoadFactor,
        converterLockupExtraHeat,
        converterLockupLossTorque,
        converterLockupLostPowerHp,
        internalDragTorqueLoss,
        internalDragSpeedRatio,
        internalDragSpeedFactor,
        internalDragExtraHeat,
        internalDragLostPowerHp,
        finalDriveDragExtraHeat,
        cvtPressureDropExtraHeat,
        cvtUpperSlipTorqueLoss,
        cvtUpperSlipCommandedLoss,
        cvtUpperSlipSpeedRatio,
        cvtUpperSlipLoadFactor,
        cvtUpperSlipExtraHeat,
        cvtUpperSlipLossTorque,
        cvtUpperSlipLostPowerHp,
        transmissionLubricationHeatFactor,
        transmissionLubricationExtraHeat,
        transmissionBadLubricationExtraHeat = getTransmissionHeat(vehicle, spec, isMotorStarted, motorLoad, motorRpm, isCVT)
    -- Separate work hydraulics heat their own oil node instead.
    if not M.hasHydraulicOilNode(vehicle) then
        hydraulicHeat,
            hydraulicSteeringHeat,
            hydraulicHoldHeat,
            hydraulicMovementHeat,
            hydraulicHoldMassRatio,
            hydraulicMovementMassRatio,
            hydraulicLubricationHeatFactor,
            hydraulicLubricationExtraHeat = getHydraulicHeat(vehicle, spec, isMotorStarted, false)
    end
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
        dbg.failureClutchSlipHeatMultiplier = failureClutchSlipHeatMultiplier
        dbg.converterLockupActive = converterLockupTorqueLoss > 0 and 1 or 0
        dbg.converterLockupTorqueLoss = converterLockupTorqueLoss
        dbg.converterLockupSlipRatio = converterLockupSlipRatio
        dbg.converterLockupExtraHeat = converterLockupExtraHeat
        dbg.converterLockupLossTorque = converterLockupLossTorque
        dbg.converterLockupLostPowerHp = converterLockupLostPowerHp
        dbg.internalDragTorqueLoss = internalDragTorqueLoss
        dbg.internalDragSpeedRatio = internalDragSpeedRatio
        dbg.internalDragSpeedFactor = internalDragSpeedFactor
        dbg.internalDragExtraHeat = internalDragExtraHeat
        dbg.internalDragLostPowerHp = internalDragLostPowerHp
        dbg.finalDriveDragExtraHeat = finalDriveDragExtraHeat
        dbg.cvtPressureDropExtraHeat = cvtPressureDropExtraHeat
        dbg.cvtUpperSlipActive = cvtUpperSlipTorqueLoss > 0 and 1 or 0
        dbg.cvtUpperSlipCommandedLoss = cvtUpperSlipCommandedLoss
        dbg.cvtUpperSlipTorqueLoss = cvtUpperSlipTorqueLoss
        dbg.cvtUpperSlipSpeedRatio = cvtUpperSlipSpeedRatio
        dbg.cvtUpperSlipLoadFactor = cvtUpperSlipLoadFactor
        dbg.cvtUpperSlipExtraHeat = cvtUpperSlipExtraHeat
        dbg.cvtUpperSlipLossTorque = cvtUpperSlipLossTorque
        dbg.cvtUpperSlipLostPowerHp = cvtUpperSlipLostPowerHp
        dbg.transmissionLubricationHeatFactor = transmissionLubricationHeatFactor
        dbg.transmissionLubricationExtraHeat = transmissionLubricationExtraHeat
        dbg.transmissionBadLubricationExtraHeat = transmissionBadLubricationExtraHeat
        dbg.hydraulicLubricationHeatFactor = hydraulicLubricationHeatFactor
        dbg.hydraulicLubricationExtraHeat = hydraulicLubricationExtraHeat
        dbg.kp = 0
        dbg.stiction = 0
        dbg.waxSpeed = dbg.oilCoolerFlowRate or 0
    end

    return dbg
end

-- ==========================================================
--                  SEPARATE HYDRAULIC OIL
-- ==========================================================

function M.hasHydraulicOilNode(vehicle)
    return ADS_Hydraulic ~= nil and ADS_Hydraulic.hasSeparateCircuit ~= nil
        and ADS_Hydraulic.hasSeparateCircuit(vehicle) == true
end

-- Oil mass relative to the reference tank: a bigger tank warms and cools slower.
function M.getHydraulicOilMass(vehicle)
    local C = ADS_Config.THERMAL.HYDRAULIC_OIL
    local reference = sanitizeNumber(C.MASS_REFERENCE_LITERS, 100, 1)
    local liters = ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getFluidCapacity ~= nil
        and sanitizeNumber(ADS_VehicleProfile.getFluidCapacity(vehicle, "hydraulicOil"), 0, 0)
        or 0
    if liters <= 0 then
        liters = reference
    end
    return math.clamp(liters / reference, sanitizeNumber(C.MASS_MIN, 0.6, 0.01), sanitizeNumber(C.MASS_MAX, 2.5, 0.01))
end

-- Idle losses (pump drag, standby or open-centre circulation, steering priority
-- flow, line drops): strongest in thick oil, following the pump speed.
-- motorRpm is the engine speed share between idle (0) and rated (1).
-- Returns heat, coldness (0..1), rpm factor and viscosity ratio.
function M.getHydraulicIdleHeat(vehicle, temperature, motorRpm)
    local C = ADS_Config.THERMAL.HYDRAULIC_OIL
    -- The oil grade scales the viscosity: a thick cheap oil warms up slower.
    local viscosityMultiplier = ADS_Consumables ~= nil and ADS_Consumables.getHydraulicOilViscosityMultiplier ~= nil
        and ADS_Consumables.getHydraulicOilViscosityMultiplier(vehicle) or 1
    local viscosityRatio = ADS_Hydraulic ~= nil and ADS_Hydraulic.getViscosityRatio ~= nil
        and ADS_Hydraulic.getViscosityRatio(temperature, viscosityMultiplier) or 1
    local startViscosity = sanitizeNumber(C.COLD_VISCOSITY_START, 1.5, 0)
    local fullViscosity = math.max(sanitizeNumber(C.COLD_VISCOSITY_FULL, 6, 0), startViscosity + 0.001)
    local coldness = math.clamp((viscosityRatio - startViscosity) / (fullViscosity - startViscosity), 0, 1)

    local simulation = ADS_Hydraulic ~= nil and ADS_Hydraulic.getState ~= nil and ADS_Hydraulic.getState(vehicle) or nil
    local pumpType = simulation ~= nil and simulation.pump ~= nil and simulation.pump.type or nil
    local influence = pumpType == "loadSensing"
        and sanitizeNumber(C.LOAD_SENSING_RPM_INFLUENCE, 0.2, 0, 1)
        or sanitizeNumber(C.GEAR_RPM_INFLUENCE, 0.4, 0, 1)
    local rpmFactor = 1 - influence * (1 - math.clamp(sanitizeNumber(motorRpm, 0, 0, 1), 0, 1))

    local minimumHeat = sanitizeNumber(C.IDLE_HEAT_MIN, 0.02, 0)
    local coldHeat = math.max(sanitizeNumber(C.IDLE_HEAT_COLD, 0.14, 0), minimumHeat)
    return (minimumHeat + (coldHeat - minimumHeat) * coldness) * rpmFactor, coldness, rpmFactor, viscosityRatio
end

-- Radiator airflow factor (fan and ram air) of the previous engine step; the
-- hydraulic cooler sits in the same package.
local function getRadiatorAirflow(vehicle, spec)
    local fanConfig = ADS_Config.THERMAL.FAN
    local fanState = spec.coolingFan or createCoolingFanState()
    local fanFlow = math.clamp(
        sanitizeNumber(fanState.engagement, 0, 0, 1) * getFanRpmFactor(vehicle, fanConfig) * M.getCoolingFanDriveLimit(vehicle),
        0,
        1
    )
    local ramAirFlow = getRamAirFlow(vehicle:getLastSpeed(), fanConfig)
    return getRadiatorAirflowFactor(fanFlow, ramAirFlow, fanConfig)
end

function M.updateHydraulicOilThermalModel(vehicle, dt, spec, isMotorStarted, motorRpm, eviromentTemp, dirt)
    local thermalConfig = ADS_Config.THERMAL
    local C = thermalConfig.HYDRAULIC_OIL
    spec.debugData = spec.debugData or {}
    spec.debugData.hydraulicOilTemp = spec.debugData.hydraulicOilTemp or createHydraulicOilDebugData()
    local dbg = spec.debugData.hydraulicOilTemp
    dbg.pumpLossHeat, dbg.valveHeat = 0, 0

    local temperature = sanitizeNumber(spec.rawHydraulicOilTemperature, eviromentTemp, -80, 180)
    local mass = M.getHydraulicOilMass(vehicle)

    local idleHeat, coldness, rpmFactor, viscosityRatio = 0, 0, 0, 1
    if isMotorStarted then
        idleHeat, coldness, rpmFactor, viscosityRatio = M.getHydraulicIdleHeat(vehicle, temperature, motorRpm)
    end
    local hydraulicHeat, steeringHeat, holdHeat, movementHeat, _, _, lubricationHeatFactor, lubricationExtraHeat =
        getHydraulicHeat(vehicle, spec, isMotorStarted, true)
    -- Aged or low oil heats the idle circulation as much as the work.
    local idleLubricationHeat = idleHeat * sanitizeNumber(lubricationHeatFactor, 0, 0, 1)
    -- The running engine and its fan warm the compartment around the tank.
    local engineTemperature = sanitizeNumber(spec.rawEngineTemperature, eviromentTemp, -80, 160)
    local engineHeat = isMotorStarted
        and sanitizeNumber(C.ENGINE_COUPLING, 0, 0) * math.max(engineTemperature - temperature, 0)
        or 0
    local heat = idleHeat + idleLubricationHeat + hydraulicHeat + engineHeat

    local deltaTemp = math.max(0, temperature - eviromentTemp)
    local deltaFactor = deltaTemp ^ thermalConfig.DELTATEMP_FACTOR_DEGREE
    local convectionCooling = thermalConfig.CONVECTION_FACTOR * deltaFactor
    local coolerCooling, airflowFactor, dirtFactor = 0, 0, 1
    local cooling
    if isMotorStarted then
        local minimumFlow = sanitizeNumber(C.OIL_COOLER_MIN_FLOW, 0, 0, 1)
        local effectiveFlow = minimumFlow + (1 - minimumFlow) * sanitizeNumber(spec.hydraulicOilCoolerFlow, 0, 0, 1)
        airflowFactor = getRadiatorAirflow(vehicle, spec)
        dirtFactor = 1 - thermalConfig.MAX_DIRT_INFLUENCE * (dirt ^ 3)
        coolerCooling = sanitizeNumber(C.RADIATOR_MAX_COOLING, 0.005, 0) * dirtFactor * airflowFactor * effectiveFlow * deltaFactor
        cooling = coolerCooling + convectionCooling
    else
        -- No circulation: the oil cools slowly through the tank walls.
        cooling = convectionCooling / thermalConfig.COOLING_SLOWDOWN_POWER
    end

    local safeDt = sanitizeNumber(dt, 0, 0)
    spec.rawHydraulicOilTemperature = math.max(sanitizeNumber(
        temperature + (heat - cooling) * (safeDt / 1000) * thermalConfig.TEMPERATURE_CHANGE_SPEED / mass,
        eviromentTemp,
        -80,
        180
    ), eviromentTemp)
    spec.hydraulicOilCoolerFlow = M.getNewOilCoolerFlow(
        dt,
        spec.rawHydraulicOilTemperature,
        spec.hydraulicOilCoolerFlow,
        nil,
        dbg,
        C
    )

    dbg.totalHeat = heat
    dbg.idleHeat = idleHeat
    dbg.steeringHeat = steeringHeat
    dbg.holdHeat = holdHeat
    dbg.movementHeat = movementHeat
    dbg.lubricationHeatFactor = lubricationHeatFactor
    dbg.lubricationExtraHeat = lubricationExtraHeat + idleLubricationHeat
    dbg.engineHeat = engineHeat
    dbg.coldness = coldness
    dbg.rpmFactor = rpmFactor
    dbg.viscosityRatio = viscosityRatio
    dbg.mass = mass
    dbg.totalCooling = cooling
    dbg.coolerCooling = coolerCooling
    dbg.convectionCooling = isMotorStarted and convectionCooling or cooling
    dbg.airflowFactor = airflowFactor
    dbg.dirtFactor = dirtFactor
    return dbg
end

-- ==========================================================
--                       THERMOSTAT
-- ==========================================================

function M.getNewTermostatState(dt, currentTemp, targetTemp, pidData, thermostatScale, year, stuckedPosition, minimumOpening, maximumOpening, debugData, thermostatType)
    if stuckedPosition ~= nil then
        return sanitizeNumber(stuckedPosition, 0, 0, 1)
    end

    local C = ADS_Config.THERMAL.ENGINE
    local dtSeconds = math.max(sanitizeNumber(dt, 0, 0) / 1000, 0.001)
    currentTemp = sanitizeNumber(currentTemp, targetTemp or 80, -80, 180)
    targetTemp = sanitizeNumber(targetTemp, 80, -80, 180)
    thermostatScale = sanitizeNumber(thermostatScale, 1.0, 0, 1)
    year = sanitizeNumber(year, 2000, 1900, 2200)
    minimumOpening = sanitizeNumber(minimumOpening, 0.0, 0.0, 1.0)
    maximumOpening = sanitizeNumber(maximumOpening, 1.0, 0.0, 1.0)
    if minimumOpening > maximumOpening then
        local collapsedPosition = (minimumOpening + maximumOpening) * 0.5
        minimumOpening = collapsedPosition
        maximumOpening = collapsedPosition
    end
    if pidData == nil then
        pidData = {integral = 0, lastError = 0}
    end
    pidData.integral = sanitizeNumber(pidData.integral, 0, -C.PID_MAX_INTEGRAL, C.PID_MAX_INTEGRAL)
    pidData.lastError = sanitizeNumber(pidData.lastError, 0, -300, 300)
    pidData.mechPos = sanitizeNumber(pidData.mechPos, 0, 0, 1)

    local isMechanical = thermostatType == "mechanical"
        or thermostatType ~= "electronic" and year < C.THERMOSTAT_TYPE_YEAR_DIVIDER
    local targetPos = 0
    local maxOpening = maximumOpening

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

        if (controlSignal >= minimumOpening and controlSignal <= maxOpening) or
           (controlSignal < minimumOpening and errorTemp > 0) or
           (controlSignal > maxOpening and errorTemp < 0) then

            pidData.integral = math.clamp(newIntegral, -C.PID_MAX_INTEGRAL, C.PID_MAX_INTEGRAL)
        end

        targetPos = pid_kp * errorTemp + C.PID_KI * pidData.integral + C.PID_KD * derivative
        pidData.lastError = errorTemp

        if debugData then debugData.kp = pid_kp end
    end

    targetPos = math.clamp(targetPos, minimumOpening, maxOpening)

    local baseSpeed = isMechanical and C.MECHANIC_THERMOSTAT_MIN_WAX_SPEED or C.ELECTRONIC_THERMOSTAT_MIN_WAX_SPEED
    local yearFactor = isMechanical
        and (year - C.MECHANIC_THERMOSTAT_MIN_YEAR) * 0.0005
        or (year - C.THERMOSTAT_TYPE_YEAR_DIVIDER) * 0.0016

    local waxSpeed = math.clamp(baseSpeed + yearFactor, C.MECHANIC_THERMOSTAT_MIN_WAX_SPEED, C.ELECTRONIC_THERMOSTAT_MAX_WAX_SPEED)
    waxSpeed = waxSpeed * math.max(0.2, thermostatScale)

    local currentMechPos = pidData.mechPos or 0.0
    local delta = targetPos - currentMechPos
    local maxMove = waxSpeed * dtSeconds

    if math.abs(delta) > maxMove then
        delta = maxMove * (delta > 0 and 1 or -1)
    end

    local newPos = math.clamp(currentMechPos + delta, minimumOpening, maxOpening)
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

    stiction = stiction * (2 - math.max(0.5, thermostatScale))

    if debugData then
        debugData.stiction = stiction
        debugData.waxSpeed = waxSpeed
    end

    return math.clamp(math.floor(newPos / stiction) * stiction, minimumOpening, maxOpening)
end

-- ==========================================================
--                    OVERWRITTEN FUNCTIONS
-- ==========================================================

-- Writes the ADS engine temperature into the vanilla Motorized value
-- (dashboard needle, vanilla HUD and other mods read it from there).
-- Called every frame from onUpdate on server and clients, so it does not
-- depend on when or where the game calls updateMotorTemperature.
function M.syncVanillaMotorTemperature(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local motorizedSpec = vehicle.spec_motorized
    if spec == nil or motorizedSpec == nil or motorizedSpec.motorTemperature == nil then
        return false
    end
    if AdvancedDamageSystem.hasCVTAddon(vehicle) or AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
        return false
    end

    motorizedSpec.motorTemperature.value = sanitizeNumber(spec.engineTemperature, 20, -80, 160)
    return true
end

function M.updateMotorTemperature(vehicle, superFunc, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or vehicle:getIsADSExcluded() or AdvancedDamageSystem.hasCVTAddon(vehicle) then
        return superFunc(vehicle, dt)
    end

    M.syncVanillaMotorTemperature(vehicle)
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

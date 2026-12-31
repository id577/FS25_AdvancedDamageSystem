-- Test Lab holds individual temperature nodes for this session only. Cooling
-- controls and heat diagnostics stay live while integration is paused.
-- In a single-player ads_room heater test the probe advances passive exchange
-- in both directions on its game clock. Working heat and active cooling keep
-- their normal time steps. The probe retains the pre-test temperatures for
-- saving and restores them on detach. Explicit Test Lab overrides take priority.
-- Server rooms supply local air to the standard vehicle step. Cold nodes
-- absorb heat gradually indoors and outdoors, with the same passive law.
-- Only missing readings start at local air. The first room assignment may
-- refine those readings before the vehicle is used or simulated.
-- Parked nodes follow the mission calendar, including sleep. The last sample
-- is session-local. Starting, changing air source, or loading reanchors it.
-- During the initial room scan, defer only passive exchange. Keep the
-- calendar anchor so the first confirmed sample covers the entire wait.
-- Nominal fluid capacities scale passive inertia within narrow limits.
-- Shared transmission/hydraulic oil has one volume and one temperature.
-- Running systems keep their physical dt and active tuning.
-- Parked speed scales natural exchange only. The block heater runs on
-- unscaled mission minutes and electrical work retains its own clock.
-- Session cooling overrides replace individual model inputs while automatic
-- controllers keep tracking temperature and retain their savegame positions.
-- Preview cooling multipliers share the live coolant and radiator curves.
-- An explicit inactive step cools the old parked interval even after a late wake-up.
-- A plugged-in block heater maintains the stopped engine on the mission clock.
-- If the generator runs dry, passive cooling resumes within the same step.
-- Generator fuel and grid energy share the warm-up time to the thermostat.
-- Mains energy follows the same interval, at full power until the target and
-- at thermostat duty after the target, through removal of the vehicle.
-- Energy uses unscaled mission hours.
-- Tariff crossings split the metering without changing the thermal step.
-- The outlet saves and restores the vehicle connection. Only the temperature is saved here.
-- Running-engine catch-up uses nominal main steps to keep the controller stable.
-- The cooling models share radiator restriction only within one such step.
-- Standalone model calls still accept raw clogging without a precomputed factor.
-- Thermostat construction comes from ADS_VehicleProfile; year still tunes the
-- existing response model. Direct legacy calls retain their year-based fallback.
-- The cooling fan (direct, bimetallic or electronic viscous drive, also from
-- ADS_VehicleProfile) and ram air set the radiator airflow; a full fan at rated
-- speed equals the former fixed radiator coefficient. Fan concept: Etrigo.
-- Separate work hydraulics (ADS_Hydraulic.hasSeparateCircuit) have their own oil
-- node: pump duty, wasted pressure flow and throttled lowering heat the oil
-- relative to its own cooling capacity; an oil cooler with a thermal bypass in
-- the radiator airflow and convection cool it. spec.hydraulicOilTemperature is
-- nil without this node, and the hydraulic heat then stays in the transmission.
-- The node is saved and synchronized behind a presence flag.
-- Transmission idle heat follows the gearbox profile and oil temperature.
-- Road speed and drivetrain load blend it into the working heat model.
-- Other mods can query getIsADSEngineTemperatureManaged before writing the vanilla temperature.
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

local LAB_OVERRIDE_IDS = {"thermostat", "fan", "transmissionCooler", "hydraulicCooler", "ambient"}
M.LAB_LIMITS = {
    thermostat = {0, 1},
    fan = {0, 1},
    transmissionCooler = {0, 1},
    hydraulicCooler = {0, 1},
    ambient = {-60, 60}
}
local LAB_CONTROL_FIELDS = {
    thermostat = "thermostatState",
    transmissionCooler = "oilCoolerFlow",
    hydraulicCooler = "hydraulicOilCoolerFlow"
}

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

local function getLabOverride(spec, id)
    local overrides = spec.testLabThermalOverrides
    return overrides ~= nil and overrides[id] or nil
end

local function getCoolingControl(spec, id)
    return getLabOverride(spec, id) or sanitizeNumber(spec[LAB_CONTROL_FIELDS[id]], 0, 0, 1)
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

-- Radiator clogging cooling multiplier (1.0 when clean, 1 - dirtInfluence at 100%).
-- Mild up to DIRT_KNEE_THRESHOLD (50%), steep above it.
local function getRadiatorDirtFactor(dirt, dirtInfluence)
    local safeDirt = math.clamp(tonumber(dirt) or 0, 0, 1)
    local maxLoss = math.clamp(tonumber(dirtInfluence) or 0, 0, 1)
    if safeDirt <= 0 or maxLoss <= 0 then
        return 1.0
    end
    local thermalConfig = ADS_Config.THERMAL or {}
    local knee = math.clamp(tonumber(thermalConfig.DIRT_KNEE_THRESHOLD) or 0.50, 0.01, 0.99)
    local kneeShare = math.clamp(tonumber(thermalConfig.DIRT_KNEE_SHARE) or 0.10, 0, 1)
    local highExp = math.max(tonumber(thermalConfig.DIRT_HIGH_EXPONENT) or 1.5, 0.1)
    local normalizedLoss
    if safeDirt <= knee then
        local t = safeDirt / knee
        normalizedLoss = kneeShare * (t * t)
    else
        local t = (safeDirt - knee) / (1 - knee)
        normalizedLoss = kneeShare + (1 - kneeShare) * (t ^ highExp)
    end
    return math.clamp(1 - maxLoss * normalizedLoss, 0, 1)
end

local function getEngineRadiatorCoolingCoefficient(
    engineConfig,
    dirtFactor,
    thermostatState,
    coolantPumpScale,
    fanDriveModifier
)
    local availableCooling = (engineConfig.RADIATOR_MAX_COOLING * coolantPumpScale)
        * dirtFactor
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

local function getEngineRpmRatio(vehicle)
    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    if motor == nil or motor.getMaxRpm == nil or motor.getLastModulatedMotorRpm == nil then
        return 1.0
    end
    local maxRpm = sanitizeNumber(motor:getMaxRpm(), 0, 0)
    if maxRpm <= 0 then
        return 1.0
    end
    return math.clamp(sanitizeNumber(motor:getLastModulatedMotorRpm(), maxRpm, 0) / maxRpm, 0, 1)
end

-- Belt-driven fans turn with the crankshaft: idle delivers less air than rated speed.
local function getFanRpmFactor(vehicle, fanConfig)
    local influence = sanitizeNumber(fanConfig.RPM_INFLUENCE, 0, 0, 1)
    return influence > 0 and 1 - influence * (1 - getEngineRpmRatio(vehicle)) or 1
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
    local override = getLabOverride(spec, "fan")
    if override ~= nil then
        return override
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

local function getRadiatorFanFlow(vehicle, spec, fanConfig)
    local override = getLabOverride(spec, "fan")
    if override ~= nil then
        return override, 1, 1
    end
    local fanState = spec.coolingFan
    local engagement = sanitizeNumber(fanState ~= nil and fanState.engagement or nil, 0, 0, 1)
    local rpmFactor = getFanRpmFactor(vehicle, fanConfig)
    local driveScale = M.getCoolingFanDriveLimit(vehicle)
    return math.clamp(engagement * rpmFactor * driveScale, 0, 1), rpmFactor, driveScale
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
    local cleanRadiatorFactor = getRadiatorDirtFactor(0, ADS_Config.THERMAL.MAX_DIRT_INFLUENCE)
    local coefficient = getEngineRadiatorCoolingCoefficient(
        C,
        cleanRadiatorFactor,
        thermostatOpening,
        1.0,
        fanDriveModifier
    )
    local nominalCoefficient = getEngineRadiatorCoolingCoefficient(
        C,
        cleanRadiatorFactor,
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
        pumpHeat = 0,
        spillHeat = 0,
        loweringHeat = 0,
        engineHeat = 0,
        coldness = 0,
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
        pumpHeat = 0,
        spillHeat = 0,
        loweringHeat = 0,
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
    spec.engineBlockHeater = nil
    spec.engineTemperature = M.DEFAULTS.ENGINE_TEMPERATURE
    spec.rawEngineTemperature = M.DEFAULTS.ENGINE_TEMPERATURE
    spec.testLabFrozenTemperatures = nil
    spec.testLabThermalOverrides = nil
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

local function getEnvironmentTemperature(fallbackC)
    local temperature = fallbackC or 20
    if g_currentMission ~= nil
        and g_currentMission.environment ~= nil
        and g_currentMission.environment.weather ~= nil
        and g_currentMission.environment.weather.forecast ~= nil then
        local weather = g_currentMission.environment.weather.forecast:getCurrentWeather()
        temperature = sanitizeNumber(
            weather ~= nil and weather.temperature or nil,
            temperature,
            -80,
            80
        )
    end
    return temperature
end

local function getThermalAmbient(spec, fallbackC)
    local air = getLabOverride(spec, "ambient") or (spec.roomProbe and spec.roomProbe.air)
        or (spec.heatedRoom and spec.heatedRoom.temperature)
    if type(air) == "number" and air > -math.huge and air < math.huge then return air end
    return getEnvironmentTemperature(fallbackC)
end

-- With no vehicle, return actual weather as before.
function M.getEnvironmentTemperature(vehicle, fallbackC)
    local spec = vehicle and vehicle.spec_AdvancedDamageSystem
    return spec and getThermalAmbient(spec, fallbackC) or getEnvironmentTemperature(fallbackC)
end

local function missionTimeMs()
    local env = g_currentMission and g_currentMission.environment
    local day = env and (env.currentMonotonicDay or env.currentDay)
    if day and env.dayTime then return day * 86400000 + env.dayTime end
end

function M.isParked(vehicle)
    return not vehicle.spec_AdvancedDamageSystem.roomProbe and missionTimeMs() ~= nil
        and vehicle.getIsMotorStarted ~= nil and not vehicle:getIsMotorStarted()
end

-- Exact exchange with constant or linearly changing air. A long sleep costs
-- the same as a normal tick. The small-x series avoids loss of precision.
local function exchangeWithAir(value, airStart, airEnd, seconds, tauHours)
    if seconds <= 0 then return value end
    local x = seconds / (3600 * tauHours)
    local fraction = 1 - math.exp(-x)
    local result = value + (airStart - value) * fraction
    if airStart == airEnd then return result end
    local ramp = x < 0.0001 and x * (0.5 - x / 6) or 1 - fraction / x
    return result + (airEnd - airStart) * ramp
end

function M.exchangeParked(value, airStart, airEnd, seconds, tauHours)
    return exchangeWithAir(value, airStart, airEnd, seconds * ADS_Config.THERMAL.PARKED_SPEED, tauHours)
end

-- Reject missing and out-of-range readings before clamping. In particular,
-- the unset -99 sentinel must never become a measured -80 degrees.
function M.validTemperature(value, minimum, maximum)
    local temperature = tonumber(value)
    if temperature and temperature >= minimum and temperature <= maximum then return temperature end
end

local function applyInitialAir(spec, missing, air)
    if missing.engine then spec.engineTemperature, spec.rawEngineTemperature = air, air end
    if missing.transmission then spec.transmissionTemperature, spec.rawTransmissionTemperature = air, air end
    if missing.hydraulic then spec.hydraulicOilTemperature, spec.rawHydraulicOilTemperature = air, air end
    if missing.fuel then spec.fuelState.temperature = air end
    -- Ownership generation can rebuild the consumables table after loading.
    local battery = missing.battery and spec.consumables and spec.consumables.battery
    if battery and battery.installed ~= false then
        spec.batteryTempC = air
        return true
    end
    return false
end

function M.resetParkedClock(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.pendingRoomLoad = nil
    local missing = spec.initialThermalReadings
    spec.initialThermalReadings = nil
    spec.parkedThermalMs, spec.parkedAir = nil, nil
    spec.parkedFuelMs, spec.parkedFuelAir = nil, nil
    if vehicle.isServer and M.isParked(vehicle)
            and not (vehicle.getIsADSExcluded and vehicle:getIsADSExcluded()) then
        spec.parkedThermalMs = missionTimeMs()
        spec.parkedAir = getThermalAmbient(spec)
        -- Room heating resets the clock after resolving the engine position.
        -- The normal load baseline may already have reached a joining client.
        if missing and spec.heatedRoom and not spec.roomProbe and not spec.isCranking then
            local batteryInitialized = applyInitialAir(spec, missing, spec.parkedAir)
            if batteryInitialized then
                ADS_Electrical.rescaleBatteryChargeFromSoc(vehicle)
                ADS_Electrical.markDirty(vehicle)
            end
            M.markDirty(vehicle)
        end
    end
end

function M.finalizeLoadedState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    M.normalizeState(vehicle)
    local battery = spec.consumables and spec.consumables.battery
    local missing = {
        engine = spec.engineTemperature < -80,
        transmission = spec.transmissionTemperature < -80,
        hydraulic = spec.hydraulicOilTemperature and spec.hydraulicOilTemperature < -80,
        battery = vehicle.isServer and spec.batteryTempC == nil and battery and battery.installed ~= false,
        fuel = vehicle.isServer and spec.fuelState and spec.fuelState.temperature == nil
    }
    -- Older saves shared transmission oil until the separate node was added.
    if spec.hydraulicOilTemperature == nil and M.hasHydraulicOilNode(vehicle) then
        spec.hydraulicOilTemperature = spec.transmissionTemperature
        missing.hydraulic = missing.transmission
    end
    spec.initialThermalReadings = nil
    M.resetParkedClock(vehicle)
    if missing.engine or missing.transmission or missing.hydraulic or missing.battery or missing.fuel then
        applyInitialAir(spec, missing, spec.parkedAir or getThermalAmbient(spec))
        if vehicle.isServer and spec.parkedThermalMs and not spec.heatedRoom then
            spec.initialThermalReadings = missing
        end
    end
    spec.rawEngineTemperature = spec.engineTemperature
    spec.rawTransmissionTemperature = spec.transmissionTemperature
    spec.rawHydraulicOilTemperature = spec.hydraulicOilTemperature
end

-- ----------------------------------------------------------
--                     STATE MUTATION
-- ----------------------------------------------------------

function M.setThermostatStuckPosition(vehicle, value)
    vehicle.spec_AdvancedDamageSystem.thermostatStuckedPosition = value
end

local function supportsLabOverride(vehicle, id)
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil
        or vehicle.getMotor == nil or vehicle:getMotor() == nil then
        return false
    end
    if id == "thermostat" or id == "fan" then
        return not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
    end
    if id == "transmissionCooler" then
        return not (AdvancedDamageSystem.hasCVTTransmission(vehicle) and AdvancedDamageSystem.hasCVTAddon(vehicle))
    end
    if id == "hydraulicCooler" then
        return M.hasHydraulicOilNode(vehicle)
    end
    return id == "ambient"
end

function M.getLabOverride(vehicle, id)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    return spec ~= nil and getLabOverride(spec, id) or nil
end

function M.getLabReading(vehicle, id)
    if not supportsLabOverride(vehicle, id) then
        return nil
    end
    local spec = vehicle.spec_AdvancedDamageSystem
    if id == "ambient" then
        return getThermalAmbient(spec)
    end
    if id == "fan" then
        return M.getCoolingFanSpeed(vehicle)
    end
    return getCoolingControl(spec, id)
end

function M.setLabOverride(vehicle, id, value)
    local limits = M.LAB_LIMITS[id]
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if limits == nil or spec == nil or not vehicle.isServer then
        return false
    end
    if value ~= nil and (not supportsLabOverride(vehicle, id)
        or type(value) ~= "number" or value ~= value or value < limits[1] or value > limits[2]) then
        return false
    end
    if getLabOverride(spec, id) == value then
        return true
    end
    if id == "ambient" then M.flushParked(vehicle) end
    local overrides = spec.testLabThermalOverrides or {}
    overrides[id] = value
    spec.testLabThermalOverrides = next(overrides) ~= nil and overrides or nil
    if id == "ambient" then M.resetParkedClock(vehicle) end
    M.raiseDirty(vehicle)
    return true
end

-- ==========================================================
--                      SAVE AND LOAD
-- ==========================================================

function M.saveState(vehicle, xmlFile, key)
    local spec = vehicle.spec_AdvancedDamageSystem
    local temperatures = spec.roomProbe or spec
    xmlFile:setValue(key .. "#engineTemperature", sanitizeNumber(temperatures.engineTemperature, 20, -80, 160))
    xmlFile:setValue(
        key .. "#transmissionTemperature",
        sanitizeNumber(temperatures.transmissionTemperature, 20, -80, 180)
    )
    xmlFile:setValue(key .. "#thermostatState", sanitizeNumber(spec.thermostatState, 0, 0, 1))
    xmlFile:setValue(key .. "#oilCoolerFlow", sanitizeNumber(spec.oilCoolerFlow, 0, 0, 1))
    if spec.hydraulicOilTemperature ~= nil then
        xmlFile:setValue(
            key .. "#hydraulicOilTemperature",
            sanitizeNumber(temperatures.hydraulicOilTemperature or spec.hydraulicOilTemperature, 20, -80, 180)
        )
        xmlFile:setValue(key .. "#hydraulicOilCoolerFlow", sanitizeNumber(spec.hydraulicOilCoolerFlow, 0, 0, 1))
    end
end

function M.loadState(vehicle, xmlFile, key)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.engineBlockHeater = nil
    spec.testLabFrozenTemperatures = nil
    spec.testLabThermalOverrides = nil
    spec.engineTemperature = M.validTemperature(xmlFile:getValue(key .. "#engineTemperature"), -80, 160)
        or M.DEFAULTS.ENGINE_TEMPERATURE
    spec.transmissionTemperature = M.validTemperature(xmlFile:getValue(key .. "#transmissionTemperature"), -80, 180)
        or M.DEFAULTS.TRANSMISSION_TEMPERATURE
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
    -- Keep an absent legacy node distinct from a corrupt saved measurement.
    local hydraulicOilTemperature = xmlFile:getValue(key .. "#hydraulicOilTemperature")
    spec.hydraulicOilTemperature, spec.rawHydraulicOilTemperature = nil, nil
    if hydraulicOilTemperature ~= nil then
        spec.hydraulicOilTemperature = M.validTemperature(hydraulicOilTemperature, -80, 180) or -99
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
    local frozen = spec.testLabFrozenTemperatures
    if streamWriteBool(streamId, frozen ~= nil) then
        streamWriteBool(streamId, frozen.rawEngineTemperature == true)
        streamWriteBool(streamId, frozen.rawTransmissionTemperature == true)
        streamWriteBool(streamId, frozen.rawHydraulicOilTemperature == true)
    end
    local overrides = spec.testLabThermalOverrides
    if streamWriteBool(streamId, overrides ~= nil) then
        for _, id in ipairs(LAB_OVERRIDE_IDS) do
            local value = overrides[id]
            if streamWriteBool(streamId, value ~= nil) then
                streamWriteFloat32(streamId, value)
            end
        end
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
    if streamReadBool(streamId) then
        local frozen = spec.testLabFrozenTemperatures or {}
        frozen.rawEngineTemperature = streamReadBool(streamId) or nil
        frozen.rawTransmissionTemperature = streamReadBool(streamId) or nil
        frozen.rawHydraulicOilTemperature = streamReadBool(streamId) or nil
        spec.testLabFrozenTemperatures = frozen
        if frozen.rawEngineTemperature then spec.engineTemperature = engineTemperature end
        if frozen.rawTransmissionTemperature then spec.transmissionTemperature = transmissionTemperature end
        if frozen.rawHydraulicOilTemperature then spec.hydraulicOilTemperature = spec.rawHydraulicOilTemperature end
    else
        spec.testLabFrozenTemperatures = nil
    end
    if streamReadBool(streamId) then
        local overrides = spec.testLabThermalOverrides or {}
        for _, id in ipairs(LAB_OVERRIDE_IDS) do
            if streamReadBool(streamId) then
                local limits = M.LAB_LIMITS[id]
                overrides[id] = sanitizeNumber(streamReadFloat32(streamId), 0, limits[1], limits[2])
            else
                overrides[id] = nil
            end
        end
        spec.testLabThermalOverrides = next(overrides) ~= nil and overrides or nil
    else
        spec.testLabThermalOverrides = nil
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

-- Convert the shared hydraulic budget to the existing gearbox model's units
-- at the same reference conditions. Never scale by engine or pump power.
local function getSharedHydraulicBudget()
    local T = ADS_Config.THERMAL
    local delta = T.TRANSMISSION.OIL_COOLER_FULL_OPEN_TEMP - T.HYDRAULIC.REFERENCE_AMBIENT
    return T.HYDRAULIC.SHARED_COOLER_SHARE * (T.TRANSMISSION.RADIATOR_MAX_COOLING + T.CONVECTION_FACTOR)
        * delta ^ T.DELTATEMP_FACTOR_DEGREE
end

-- Both thermal cards show the same three contributions used by the integrator.
local function addHydraulicHeatSources(rows, dbg, scale)
    local C = ADS_Config.THERMAL.HYDRAULIC
    for _, source in ipairs({{"pump", "pumpHeat", C.PUMP_FULL}, {"spill", "spillHeat", C.OVERLOAD_SPILL_HEAT},
        {"lowering", "loweringHeat", C.LOWERING_HEAT}}) do
        table.insert(rows, {label = g_i18n:getText("ads_debug_hy_" .. source[1]), value = dbg[source[2]] or 0,
            minimum = 0, maximum = scale * source[3]})
    end
end

-- Debug card of the separate hydraulic oil node.
function M.getHydraulicOilDebugEntry(vehicle, spec)
    local dbg = spec.debugData.hydraulicOilTemp or createHydraulicOilDebugData()
    local C = ADS_Config.THERMAL.HYDRAULIC_OIL
    local hydraulicConfig = ADS_Config.THERMAL.HYDRAULIC
    local overheatConfig = ADS_Config.FACTORS.HYDRAULIC_OVERHEAT.SEPARATE
    local temperature = sanitizeNumber(spec.hydraulicOilTemperature, 20, -80, 180)
    local mass = math.max(tonumber(dbg.mass) or 1, 0.01)
    local maximumDeltaFactor = ((180 - (-80)) / (C.OIL_COOLER_FULL_OPEN_TEMP - hydraulicConfig.REFERENCE_AMBIENT))
        ^ ADS_Config.THERMAL.DELTATEMP_FACTOR_DEGREE
    local heatSources = {}
    addHydraulicHeatSources(heatSources, dbg, 1)
    table.insert(heatSources, {label = "engine nearby", value = dbg.engineHeat or 0, minimum = 0, maximum = C.ENGINE_COUPLING * 100})

    local coolerFlow = getCoolingControl(spec, "hydraulicCooler")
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
            {label = "oil cooler", value = math.max(tonumber(dbg.coolerCooling) or 0, 0), minimum = 0, maximum = (1 - C.CONVECTION_SHARE) * maximumDeltaFactor},
            {label = "convection", value = math.max(tonumber(dbg.convectionCooling) or 0, 0), minimum = 0, maximum = C.CONVECTION_SHARE * maximumDeltaFactor},
            {label = "radiator airflow", value = airflowFactor, valueText = formatDebugMultiplier(airflowFactor), minimum = 0, maximum = 1}
        },
        {
            string.format(g_i18n:getText("ads_debug_hy_balance_format"), dbg.totalHeat or 0, dbg.pumpHeat or 0,
                dbg.spillHeat or 0, dbg.loweringHeat or 0, dbg.engineHeat or 0, dbg.totalCooling or 0),
            string.format(
                "idle: viscosity x%.2f -> cold %s | cooler bypass %s -> %s (opens %.0f-%.0f C) | airflow %s | dirt %s",
                tonumber(dbg.viscosityRatio) or 1,
                formatDebugPercent(dbg.coldness),
                formatDebugPercent(coolerFlow),
                formatDebugPercent(dbg.oilCoolerDesiredFlow),
                tonumber(C.OIL_COOLER_OPEN_TEMP) or 55,
                tonumber(C.OIL_COOLER_FULL_OPEN_TEMP) or 70,
                formatDebugMultiplier(airflowFactor),
                formatDebugMultiplier(dbg.dirtFactor)
            ),
            string.format(
                "tank %.0f l | mass x%.2f | overheat wear from %.0f C, full at %.0f C",
                ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getFluidCapacity ~= nil
                    and (tonumber(ADS_VehicleProfile.getFluidCapacity(vehicle, "hydraulicOil")) or 0) or 0,
                mass,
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
    local thermostatOpening = getCoolingControl(spec, "thermostat")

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
        local transmissionLubricationHeat = math.max(
            tonumber(transmissionDebug.transmissionLubricationExtraHeat) or 0,
            0
        )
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
            addHydraulicHeatSources(heatSources, transmissionDebug, getSharedHydraulicBudget())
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
                value = getCoolingControl(spec, "transmissionCooler")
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
                    "heat %.3f = gearbox %.3f + lockup slip %.3f + CVT slip %.3f + internal drag %.3f + final-drive drag %.3f + CVT pressure drop %.3f + hydraulics %.3f + gearbox oil losses %.3f | cooling %.3f = radiator %.3f + convection %.3f + speed %.3f",
                    totalTransmissionHeat,
                    transmissionBaseHeat,
                    converterSlipHeat,
                    cvtSlipHeat,
                    internalDragHeat,
                    finalDriveDragHeat,
                    cvtPressureDropHeat,
                    hydraulicHeat,
                    transmissionLubricationHeat,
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
                    getCoolingControl(spec, "transmissionCooler"),
                    converterSlipHeat,
                    cvtSlipHeat,
                    internalDragHeat,
                    finalDriveDragHeat,
                    cvtPressureDropHeat
                ),
                separateHydraulics and "hydraulics: separate circuit, own oil node"
                or hydraulicSimulation ~= nil and hydraulicSimulation.pump ~= nil and string.format(
                    "%.0f / %.0f bar | %.0f / %.0f l/min",
                    hydraulicSimulation.pressure or 0,
                    hydraulicSimulation.pump.relief or 0, hydraulicSimulation.pumpFlow or 0, hydraulicSimulation.availableFlow or 0
                ) or "hydraulic pump: simulation unavailable"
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

    spec.adsSyncRevision_thermal = (spec.adsSyncRevision_thermal or 0) + 1
    vehicle:raiseDirtyFlags(spec.adsDirtyFlag_thermal)
    M.initializeSyncState(vehicle)
    return true
end

function M.markDirty(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not canRaiseDirtyFlag(vehicle, spec) then
        return false
    end

    -- Crossing the preheat threshold changes whether the driver can heat,
    -- even when the temperature change is too small to move the gauge.
    local previous, current = spec._lastSyncThermal_rawEngineTemperature, spec.rawEngineTemperature
    local threshold = ADS_Config.RUNTIME_STATES.COLD_ENGINE.DIESEL_THRESHOLD_C
    if (spec.components ~= nil and (spec.components.glowPlugSet ~= nil or spec.components.intakeAirHeater ~= nil)
            and previous ~= nil and current ~= nil and (previous < threshold) ~= (current < threshold))
        or syncFloatChanged(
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
--                 EXTERNAL ENGINE BLOCK HEATER
-- ==========================================================

function M.getEngineBlockHeaterSource(vehicle)
    local spec = vehicle and vehicle.spec_AdvancedDamageSystem
    local heater = spec and spec.engineBlockHeater
    return heater and heater.source
end

local function getEngineBlockHeaterHoldKW(config, ambient)
    return math.clamp((config.TARGET_C - ambient) * config.HOLD_W_PER_DEGREE / 1000, 0, config.HEATING_KW)
end

local function warmupSeconds(config, current)
    return (config.TARGET_C - current) / config.DEGREES_PER_GAME_MINUTE * 60
end

--- Estimate mains demand without advancing the thermal model. At the set
--- point the thermostat only replaces heat lost to the surrounding air.
function M.getEngineBlockHeaterLoadKW(vehicle, hours, previous)
    local spec = vehicle.spec_AdvancedDamageSystem
    local config = ADS_Config.ENGINE_BLOCK_HEATER
    if spec == nil or spec.engineBlockHeater == nil or not config.ENABLED or spec.isCranking
        or vehicle:getIsMotorStarted() or (spec.testLabFrozenTemperatures and spec.testLabFrozenTemperatures.rawEngineTemperature) then
        return 0
    end
    local current = spec.rawEngineTemperature or spec.engineTemperature
    if current == nil or current > config.TARGET_C then return 0 end
    local ambient = getThermalAmbient(spec)
    if ambient >= config.TARGET_C then return 0 end
    local heating = current < config.TARGET_C
    local load = heating and config.HEATING_KW or getEngineBlockHeaterHoldKW(config, ambient)
    local heater = spec.engineBlockHeater
    if hours and hours > 0 and previous and heater.connectedAtMs and previous >= heater.connectedAtMs then
        -- Fuel may be sampled either side of the parked temperature update.
        local targetMs = heater.holdAtMs
        if heating and not targetMs and spec.parkedThermalMs then
            targetMs = spec.parkedThermalMs + warmupSeconds(config, current) * 1000
        end
        if targetMs then
            local duration = (targetMs - previous) / 3600000
            if duration >= hours then return load, config.HEATING_KW end
            local hold = heating and getEngineBlockHeaterHoldKW(config, ambient) or load
            if duration <= 0 then return load, hold end
            return load, config.HEATING_KW, duration, config.HEATING_KW - hold
        end
    end
    return load
end

function M.connectEngineBlockHeater(vehicle, source)
    local spec = vehicle and vehicle.spec_AdvancedDamageSystem
    if spec == nil or not vehicle.isServer or source == nil or source.isDeleted
        or vehicle.isDeleted or vehicle:getIsADSExcluded() or not ADS_Config.ENGINE_BLOCK_HEATER.ENABLED
        or spec.engineBlockHeater ~= nil or spec.isCranking or vehicle:getIsMotorStarted()
        or not ADS_VehicleProfile.hasEngineBlockHeater(vehicle) then return false end
    -- Settle the old parked interval before the lead can affect it.
    spec.initialThermalReadings = nil
    AdvancedDamageSystem.flushInactiveSimulation(vehicle, true)
    M.flushParked(vehicle)
    if ADS_DieselGenerator then ADS_DieselGenerator.settlePowerUntil(source, nil, true) end
    spec.engineBlockHeater = {source = source}
    if source.adsPowerOutlet and source.adsPowerOutlet.generator then
        spec.engineBlockHeater.connectedAtMs = spec.parkedThermalMs
    end
    return true
end

function M.disconnectEngineBlockHeater(vehicle, source)
    if source == nil or M.getEngineBlockHeaterSource(vehicle) ~= source or not vehicle.isServer then return false end
    local spec = vehicle.spec_AdvancedDamageSystem
    if not vehicle.isDeleted and not vehicle:getIsADSExcluded() then
        if ADS_DieselGenerator then ADS_DieselGenerator.settlePowerUntil(source, nil, true) end
        AdvancedDamageSystem.flushInactiveSimulation(vehicle, true)
        M.flushParked(vehicle)
    end
    spec.engineBlockHeater = nil
    return true
end

-- ==========================================================
--                PARKED HEAT EXCHANGE
-- ==========================================================

local function sizeFactor(liters, reference, limit)
    if not liters or liters <= 0 then return 1 end
    return 1 + limit * math.clamp(math.log(liters / reference) / math.log(2), -1, 1)
end

-- A profile rebuild replaces the capacity table. Cache by identity so setup
-- changes take effect without polling the profile or reading live fluid levels.
local function parkedTimeConstants(vehicle, spec, separate)
    local volumes = spec.fluidCapacities
    local cached = spec.parkedTimeConstants
    if cached and cached.volumes == volumes and cached.separate == separate then return cached end

    local cfg = ADS_Config.THERMAL.PARKED_INERTIA
    local tau = ADS_Config.THERMAL.PARKED_TAU_H
    local shared = not separate and ADS_Hydraulic and ADS_Hydraulic.hasWorkHydraulics
        and ADS_Hydraulic.hasWorkHydraulics(vehicle)
    local engineLiters = volumes and (volumes.motorOilLiters or 0) + (volumes.coolantLiters or 0)
    local gearboxLiters = volumes and volumes.transmissionHydraulicOilLiters
    local hydraulicLiters = separate and volumes
        and ADS_VehicleProfile.getFluidCapacity(vehicle, ADS_Consumables.getHydraulicOilKey(vehicle))
    cached = {
        volumes = volumes, separate = separate,
        engine = tau.ENGINE * sizeFactor(engineLiters, cfg.ENGINE_FLUIDS_L, cfg.ENGINE_LIMIT),
        transmission = (shared and tau.SHARED_OIL or tau.TRANSMISSION)
            * sizeFactor(gearboxLiters, shared and cfg.SHARED_OIL_L or cfg.TRANSMISSION_L, cfg.OIL_LIMIT),
        hydraulic = tau.HYDRAULIC * sizeFactor(hydraulicLiters, cfg.HYDRAULIC_L, cfg.OIL_LIMIT)
    }
    spec.parkedTimeConstants = cached
    return cached
end

local function exchangeNode(spec, raw, smooth, seconds, airStart, airEnd, tau)
    local current = spec[raw]
    if not current or current < -80 or (spec.testLabFrozenTemperatures and spec.testLabFrozenTemperatures[raw]) then return end
    local result = M.exchangeParked(current, airStart, airEnd, seconds, tau)
    spec[raw], spec[smooth] = result, result
end

local function getAverageEngineBlockHeaterHoldKW(config, airStart, airEnd)
    local colder, warmer = math.min(airStart, airEnd), math.max(airStart, airEnd)
    local coldKW = getEngineBlockHeaterHoldKW(config, colder)
    local warmKW = getEngineBlockHeaterHoldKW(config, warmer)
    if coldKW == warmKW then return coldKW end

    -- Integrate the linear thermostat duty between its zero and rated limits.
    local fullDutyAir = config.TARGET_C - config.HEATING_KW / (config.HOLD_W_PER_DEGREE / 1000)
    local fullDutySpan = math.max(fullDutyAir - colder, 0)
    local rampSpan = math.min(warmer, config.TARGET_C) - math.max(colder, fullDutyAir)
    return (fullDutySpan * coldKW + rampSpan * (coldKW + warmKW) * 0.5) / (warmer - colder)
end

local function meterEngineBlockHeater(vehicle, config, current, passive, seconds, airStart, airEnd, tau, startMs)
    -- A long step can finish in warm air after drawing power earlier.
    -- Clip metering at that crossing without changing the temperature model.
    if airEnd >= config.TARGET_C then
        if airStart >= config.TARGET_C then return end
        seconds = seconds * (config.TARGET_C - airStart) / (airEnd - airStart)
        airEnd = config.TARGET_C
        passive = M.exchangeParked(current, airStart, airEnd, seconds, tau)
    end
    local heatingSeconds, holdStart = 0, 0
    if current < config.TARGET_C then
        heatingSeconds = math.min(seconds, warmupSeconds(config, current))
        holdStart = heatingSeconds
    elseif current > config.TARGET_C then
        if passive >= config.TARGET_C then return end
        -- Find when the existing passive model first reaches the thermostat.
        -- Only this coasting phase uses the parked speed multiplier.
        local low, high = 0, seconds
        for _ = 1, 32 do
            local elapsed = (low + high) * 0.5
            local air = airStart + (airEnd - airStart) * (elapsed / seconds)
            if M.exchangeParked(current, airStart, air, elapsed, tau) > config.TARGET_C then
                low = elapsed
            else
                high = elapsed
            end
        end
        holdStart = high
    end

    local meter = ADS_Electricity
    local endMs = startMs + seconds * 1000
    if meter.needsProfile and meter.needsProfile(vehicle) then
        if heatingSeconds > 0 then
            meter.addRamp(vehicle, startMs, startMs + heatingSeconds * 1000, config.HEATING_KW, config.HEATING_KW)
        end
        if holdStart < seconds then
            local holdMs = startMs + holdStart * 1000
            local air = airStart + (airEnd - airStart) * (holdStart / seconds)
            local firstKW = getEngineBlockHeaterHoldKW(config, air)
            local lastKW = getEngineBlockHeaterHoldKW(config, airEnd)
            local fullAir = config.TARGET_C - config.HEATING_KW * 1000 / config.HOLD_W_PER_DEGREE
            if (air - fullAir) * (airEnd - fullAir) < 0 then
                local split = holdMs + (endMs - holdMs) * (fullAir - air) / (airEnd - air)
                meter.addRamp(vehicle, holdMs, split, firstKW, config.HEATING_KW)
                holdMs, firstKW = split, config.HEATING_KW
            end
            meter.addRamp(vehicle, holdMs, endMs, firstKW, lastKW)
        end
        return
    end
    local start = startMs
    while start < endMs do
        local boundary = meter.nextBoundary and meter.nextBoundary(start) or endMs
        local finish = math.min(boundary, endMs)
        local from = (start - startMs) / 1000
        local to = finish == endMs and seconds or (finish - startMs) / 1000
        local energy = math.max(0, math.min(heatingSeconds, to) - from) * config.HEATING_KW
        local holdFrom = math.max(from, holdStart)
        if holdFrom < to then
            local holdAir = airStart + (airEnd - airStart) * (holdFrom / seconds)
            local finalAir = finish == endMs and airEnd or airStart + (airEnd - airStart) * (to / seconds)
            energy = energy + (to - holdFrom) * getAverageEngineBlockHeaterHoldKW(config, holdAir, finalAir)
        end
        if energy > 0 then meter.addEnergy(vehicle, energy / 3600, start, finish) end
        start = finish
    end
end

local function exchangeParkedEngine(vehicle, spec, seconds, airStart, airEnd, tau, meterFromMs)
    local current = spec.rawEngineTemperature
    if not current or current < -80 or (spec.testLabFrozenTemperatures and spec.testLabFrozenTemperatures.rawEngineTemperature) then
        return
    end

    local heater = spec.engineBlockHeater
    local config = ADS_Config.ENGINE_BLOCK_HEATER
    local powered = heater and not heater.source.isDeleted and config.ENABLED
    local remaining, finalAir = 0, airEnd
    if powered and ADS_DieselGenerator and spec.parkedThermalMs and not spec.roomProbe then
        local now = spec.parkedThermalMs
        -- The parked clock already points at the end of this step. Keep
        -- the crossing for the generator until its fuel reading catches up.
        if heater.connectedAtMs and current < config.TARGET_C then
            heater.holdAtMs = now + (warmupSeconds(config, current) - seconds) * 1000
        end
        local untilMs = ADS_DieselGenerator.settlePowerUntil(heater.source, now)
        if untilMs < now then
            remaining = math.min(seconds, (now - untilMs) / 1000)
            airEnd = airEnd + (airStart - airEnd) * (remaining / seconds)
            seconds = seconds - remaining
        end
    end
    local passive = M.exchangeParked(current, airStart, airEnd, seconds, tau)
    local result = passive
    if powered and seconds > 0 then
        if airEnd < config.TARGET_C then
            -- The configured heating rate already includes standing losses.
            -- A hot engine coasts to the thermostat set point first.
            if current > config.TARGET_C then
                result = math.max(result, config.TARGET_C)
            else
                result = math.min(config.TARGET_C, current + seconds / 60 * config.DEGREES_PER_GAME_MINUTE)
            end
        end
        if meterFromMs and not spec.isCranking then
            meterEngineBlockHeater(vehicle, config, current, passive, seconds, airStart, airEnd, tau, meterFromMs)
        end
    end
    if remaining > 0 then result = M.exchangeParked(result, airEnd, finalAir, remaining, tau) end
    if heater and result ~= config.TARGET_C then heater.holdAtMs = nil end
    spec.rawEngineTemperature, spec.engineTemperature = result, result
end

local function advanceParkedNodes(vehicle, spec, seconds, airStart, airEnd, separate, mirror, meterFromMs)
    local tau = parkedTimeConstants(vehicle, spec, separate)
    if not AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
        exchangeParkedEngine(vehicle, spec, seconds, airStart, airEnd, tau.engine, meterFromMs)
    end
    if mirror then
        if not (spec.testLabFrozenTemperatures and spec.testLabFrozenTemperatures.rawTransmissionTemperature) then
            spec.rawTransmissionTemperature, spec.transmissionTemperature = spec.rawEngineTemperature, spec.rawEngineTemperature
        end
    else
        exchangeNode(spec, "rawTransmissionTemperature", "transmissionTemperature", seconds, airStart, airEnd,
            tau.transmission)
    end
    if separate then
        exchangeNode(spec, "rawHydraulicOilTemperature", "hydraulicOilTemperature", seconds, airStart, airEnd, tau.hydraulic)
    end
end

-- A pump can deliver every frame. Settle only the tank between normal ticks,
-- leaving the other nodes, their dirty flags and the fleet schedule alone.
function M.settleParkedFuel(vehicle, air)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec.initialThermalReadings then spec.initialThermalReadings.fuel = nil end
    if not spec.parkedThermalMs or not M.isParked(vehicle) then return end
    local now = missionTimeMs()
    if spec.pendingRoomLoad then
        -- Preserve the tank reading until delivery. New fuel must not
        -- exchange heat retroactively for the interval before it arrived.
        spec.parkedFuelMs, spec.parkedFuelAir = now, nil
        return
    end
    local previous = spec.parkedFuelMs or spec.parkedThermalMs
    if now > previous then
        ADS_VehicleState.advanceParkedFuelTemperature(vehicle, (now - previous) / 1000,
            spec.parkedFuelAir or spec.parkedAir or air, air)
    end
    spec.parkedFuelMs, spec.parkedFuelAir = now, air
end

-- Room membership changes settle and reanchor the sample in ADS_RoomHeating.
-- Between samples the weather or room temperature can change continuously.
local function advanceParked(vehicle, spec, airEnd, separate, mirror, fallbackDt)
    local now = missionTimeMs()
    local previous, airStart = spec.parkedThermalMs, spec.parkedAir or airEnd
    spec.parkedThermalMs, spec.parkedAir = now, airEnd
    local seconds = now and (now - (previous or now)) / 1000 or fallbackDt / 1000
    local fuelMs, fuelAir = spec.parkedFuelMs, spec.parkedFuelAir
    spec.parkedFuelMs, spec.parkedFuelAir = nil, nil
    if seconds <= 0 then return false end
    local meterFromMs = vehicle.isServer and now and ADS_Electricity and previous
    advanceParkedNodes(vehicle, spec, seconds, airStart, airEnd, separate, mirror, meterFromMs)
    if spec.fuelState and not AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
        local fuelSeconds = now and fuelMs and math.max(now - fuelMs, 0) / 1000 or seconds
        ADS_VehicleState.advanceParkedFuelTemperature(vehicle, fuelSeconds, fuelAir or airStart, airEnd)
    end
    if now and spec.batteryTempC and ADS_Electrical and ADS_Electrical.advanceParkedBatteryTemperature then
        ADS_Electrical.advanceParkedBatteryTemperature(vehicle, seconds, airStart, airEnd)
    end
    return true
end

-- Driver actions may occur between ticks even with the ignition on. Settle
-- only thermal time here. The normal schedule still owns wear and electrical dt.
function M.flushParked(vehicle, resolvingRoom)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not spec or not vehicle.isServer or not M.isParked(vehicle)
        or spec.parkedThermalMs == missionTimeMs() then return end
    if not resolvingRoom then spec.initialThermalReadings = nil end
    local mirror = AdvancedDamageSystem.hasCVTTransmission(vehicle) and AdvancedDamageSystem.hasCVTAddon(vehicle)
    if advanceParked(vehicle, spec, getThermalAmbient(spec), spec.rawHydraulicOilTemperature ~= nil, mirror, 0)
        and not vehicle.isDeleting then
        M.markDirty(vehicle)
    end
end

-- Only an actual server settings change settles pending intervals. No new
-- fleet pass on ordinary simulation ticks or while previewing menu values.
function M.flushParkedFleet()
    if not ADS_Main or not ADS_Main.vehicles then return end
    for _, vehicle in pairs(ADS_Main.vehicles) do
        local spec = vehicle.spec_AdvancedDamageSystem
        if spec and spec.parkedThermalMs and not vehicle.isDeleted and not vehicle.isDeleting
            and not vehicle:getIsADSExcluded() then
            M.flushParked(vehicle)
        end
    end
end

-- ==========================================================
--                DIAGNOSTIC ROOM EXPOSURE
-- ==========================================================

-- A single-player probe owns a temporary copy of the readings and its own
-- clock. Its acceleration must never be applied to the live vehicle clock.
function M.updateRoomExposure(vehicle, air, elapsedSeconds)
    local mission = g_currentMission
    if not vehicle.isServer or not mission or not mission.missionDynamicInfo
            or mission.missionDynamicInfo.isMultiplayer ~= false or AdvancedDamageSystem.getIsElectricVehicle(vehicle) then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    local state = spec.roomProbe
    if not state then
        spec.initialThermalReadings = nil
        M.flushParked(vehicle)
        state = {
            engineTemperature = spec.engineTemperature, rawEngineTemperature = spec.rawEngineTemperature,
            transmissionTemperature = spec.transmissionTemperature, rawTransmissionTemperature = spec.rawTransmissionTemperature,
            hydraulicOilTemperature = spec.hydraulicOilTemperature, rawHydraulicOilTemperature = spec.rawHydraulicOilTemperature,
            batteryTempC = spec.batteryTempC, fuelTemperature = spec.fuelState and spec.fuelState.temperature,
            frozen = spec.testLabFrozenTemperatures and ADS_Utils.shallowCopy(spec.testLabFrozenTemperatures),
            seconds = elapsedSeconds
        }
        spec.roomProbe = state
        if spec.fuelState and spec.fuelState.temperature == nil then
            spec.fuelState.temperature = getEnvironmentTemperature()
        end
    end
    local seconds = elapsedSeconds - state.seconds
    state.air, state.seconds = air, elapsedSeconds
    if seconds <= 0 or vehicle:getIsMotorStarted() then return end

    local ambient = getThermalAmbient(spec)
    local mirror = AdvancedDamageSystem.hasCVTTransmission(vehicle) and AdvancedDamageSystem.hasCVTAddon(vehicle)
    advanceParkedNodes(vehicle, spec, seconds, ambient, ambient, spec.rawHydraulicOilTemperature ~= nil, mirror)
    ADS_Electrical.updateRoomBatteryTemperature(vehicle, seconds, ambient)
    ADS_VehicleState.updateRoomFuelTemperature(vehicle, seconds, ambient, false)
end

function M.clearRoomExposure(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local state = spec and spec.roomProbe
    if not state then return end
    spec.roomProbe = nil
    M.resetParkedClock(vehicle)
    spec.testLabFrozenTemperatures = state.frozen
    spec.engineTemperature, spec.rawEngineTemperature = state.engineTemperature, state.rawEngineTemperature
    spec.transmissionTemperature, spec.rawTransmissionTemperature = state.transmissionTemperature, state.rawTransmissionTemperature
    if state.hydraulicOilTemperature and spec.hydraulicOilTemperature then
        spec.hydraulicOilTemperature, spec.rawHydraulicOilTemperature = state.hydraulicOilTemperature, state.rawHydraulicOilTemperature
    end
    if spec.fuelState then spec.fuelState.temperature = state.fuelTemperature end
    if state.batteryTempC and spec.batteryTempC and ADS_Electrical.hasBatteryTerminals(vehicle) then
        spec.batteryTempC = state.batteryTempC
        ADS_Electrical.rescaleBatteryChargeFromSoc(vehicle)
    end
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
    if spec.initialThermalReadings and not spec.pendingRoomLoad then spec.initialThermalReadings = nil end
    local vehicleHaveCVT = AdvancedDamageSystem.hasCVTTransmission(vehicle)

    local motorLoad = sanitizeNumber(spec.dynamicMotorLoad or vehicle:getMotorLoadPercentage(), 0, 0, 1.5)
    local motorRpm = sanitizeNumber(vehicle:getMotorRpmPercentage(), 0, 0, 1.5)
    local dirt = sanitizeNumber(spec.radiatorClogging, 0, 0, 1)
    local eviromentTemp = getThermalAmbient(spec)

    spec.engineTemperature = sanitizeNumber(spec.engineTemperature, eviromentTemp, -80, 160)
    spec.rawEngineTemperature = sanitizeNumber(spec.rawEngineTemperature, eviromentTemp, -80, 160)
    spec.transmissionTemperature = sanitizeNumber(spec.transmissionTemperature, eviromentTemp, -80, 180)
    spec.rawTransmissionTemperature = sanitizeNumber(spec.rawTransmissionTemperature, eviromentTemp, -80, 180)
    spec.thermostatState = sanitizeNumber(spec.thermostatState, 0, 0, 1)
    spec.oilCoolerFlow = sanitizeNumber(spec.oilCoolerFlow, 0, 0, 1)

    local frozen = spec.testLabFrozenTemperatures
    local heater = spec.engineBlockHeater
    if heater ~= nil and (isMotorStarted or heater.source.isDeleted or not ADS_Config.ENGINE_BLOCK_HEATER.ENABLED
            or not ADS_VehicleProfile.hasEngineBlockHeater(vehicle)) then
        spec.engineBlockHeater = nil
    end
    local hasHydraulicOilNode = M.hasHydraulicOilNode(vehicle)
    if hasHydraulicOilNode then
        -- A new node starts from the transmission oil the hydraulics shared so far.
        local startTemperature = spec.hydraulicOilTemperature or spec.transmissionTemperature
        spec.hydraulicOilTemperature = sanitizeNumber(spec.hydraulicOilTemperature, startTemperature, -80, 180)
        spec.rawHydraulicOilTemperature = sanitizeNumber(spec.rawHydraulicOilTemperature, spec.hydraulicOilTemperature, -80, 180)
        spec.hydraulicOilCoolerFlow = sanitizeNumber(spec.hydraulicOilCoolerFlow, 0, 0, 1)
    else
        if frozen and frozen.rawHydraulicOilTemperature then
            frozen.rawHydraulicOilTemperature = nil
            if next(frozen) == nil then spec.testLabFrozenTemperatures = nil end
        end
        spec.hydraulicOilTemperature = nil
        spec.rawHydraulicOilTemperature = nil
    end

    local mirror = vehicleHaveCVT and AdvancedDamageSystem.hasCVTAddon(vehicle)
    if isMotorStarted then
        spec.parkedThermalMs, spec.parkedAir = nil, nil
        spec.parkedFuelMs, spec.parkedFuelAir = nil, nil
    elseif not spec.roomProbe and not spec.pendingRoomLoad then
        advanceParked(vehicle, spec, eviromentTemp, hasHydraulicOilNode, mirror, dt)
    end

    local dirtFactor = isMotorStarted and getRadiatorDirtFactor(dirt, ADS_Config.THERMAL.MAX_DIRT_INFLUENCE) or nil
    if not AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
        vehicle:updateEngineThermalModel(dt, spec, isMotorStarted, motorLoad, eviromentTemp, dirt, dirtFactor)
        if isMotorStarted and spec.fuelState then
            ADS_VehicleState.updateFuelTemperature(vehicle, dt, true, eviromentTemp)
        end
    end

    if mirror then
        -- CVTaddon normally mirrors the engine temperature.
        if not (frozen and frozen.rawTransmissionTemperature) then
            local motorTemperature = vehicle.spec_motorized and vehicle.spec_motorized.motorTemperature
            local temperature = isMotorStarted and motorTemperature and motorTemperature.value or spec.rawEngineTemperature
            spec.rawTransmissionTemperature = sanitizeNumber(temperature, spec.rawEngineTemperature, -80, 180)
        end
    else
        vehicle:updateTransmissionThermalModel(dt, spec, isMotorStarted, motorLoad, motorRpm,
            eviromentTemp, dirt, vehicleHaveCVT, dirtFactor, hasHydraulicOilNode)
    end

    if hasHydraulicOilNode then
        M.updateHydraulicOilThermalModel(vehicle, dt, spec, isMotorStarted, motorRpm, eviromentTemp, dirt, dirtFactor)
    end
    -- Sleeping vehicles can miss the presentation callback entirely. The
    -- parked step is already gradual. Keep the saved readings in step with it.
    if inactive and not spec.roomProbe then
        spec.engineTemperature = spec.rawEngineTemperature
        spec.transmissionTemperature = spec.rawTransmissionTemperature
        spec.hydraulicOilTemperature = spec.rawHydraulicOilTemperature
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
    local eviromentTemp = getThermalAmbient(spec)
    -- The server can legitimately report a colder node than client weather.
    local snapThreshold = 5.0
    local frozen = spec.testLabFrozenTemperatures

    local rawEngineTemperature = sanitizeNumber(spec.rawEngineTemperature, eviromentTemp, -80, 160)
    local currentEngineTemperature = sanitizeNumber(spec.engineTemperature, rawEngineTemperature, -80, 160)
    if (frozen and frozen.rawEngineTemperature) or math.abs(rawEngineTemperature - currentEngineTemperature) >= snapThreshold then
        spec.engineTemperature = rawEngineTemperature
    else
        spec.engineTemperature = currentEngineTemperature + alpha * (rawEngineTemperature - currentEngineTemperature)
    end

    local rawTransmissionTemperature = sanitizeNumber(spec.rawTransmissionTemperature, eviromentTemp, -80, 180)
    local currentTransmissionTemperature = sanitizeNumber(spec.transmissionTemperature, rawTransmissionTemperature, -80, 180)
    if (frozen and frozen.rawTransmissionTemperature) or math.abs(rawTransmissionTemperature - currentTransmissionTemperature) >= snapThreshold then
        spec.transmissionTemperature = rawTransmissionTemperature
    else
        spec.transmissionTemperature = currentTransmissionTemperature + alpha * (rawTransmissionTemperature - currentTransmissionTemperature)
    end

    if spec.rawHydraulicOilTemperature == nil then
        spec.hydraulicOilTemperature = nil
        return
    end
    local rawHydraulicOilTemperature = sanitizeNumber(spec.rawHydraulicOilTemperature, eviromentTemp, -80, 180)
    local currentHydraulicOilTemperature = sanitizeNumber(spec.hydraulicOilTemperature, rawHydraulicOilTemperature, -80, 180)
    if (frozen and frozen.rawHydraulicOilTemperature) or math.abs(rawHydraulicOilTemperature - currentHydraulicOilTemperature) >= snapThreshold then
        spec.hydraulicOilTemperature = rawHydraulicOilTemperature
    else
        spec.hydraulicOilTemperature = currentHydraulicOilTemperature + alpha * (rawHydraulicOilTemperature - currentHydraulicOilTemperature)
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

local function getCoolantCoolingState(coolant, thermalConfig, C)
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

-- Isolate the same cooling coefficients for a draft, independent of
-- instantaneous heat generation, thermostat position and fan speed.
function M.getCoolantCoolingMultiplier(coolant)
    local C = ADS_Config.THERMAL
    return select(7, getCoolantCoolingState(coolant, C, C.ENGINE))
end

function M.getRadiatorCoolingMultiplier(dirt)
    return getRadiatorDirtFactor(dirt, ADS_Config.THERMAL.MAX_DIRT_INFLUENCE)
end

local function getEngineCooling(vehicle, spec, eviromentTemp, dirt, isMotorStarted, dirtFactor)
    local thermalConfig = ADS_Config.THERMAL
    local C = thermalConfig.ENGINE
    local rawEngineTemperature = sanitizeNumber(spec.rawEngineTemperature, eviromentTemp, -80, 160)
    local deltaTemp = math.max(0, rawEngineTemperature - eviromentTemp)
    local deltaFactor = deltaTemp ^ thermalConfig.DELTATEMP_FACTOR_DEGREE
    local convectionCooling = thermalConfig.CONVECTION_FACTOR * deltaFactor
    local coolantQuality,
        coolantLevel,
        coolantQualityFactor,
        coolantLevelFactor,
        coolantQualityCoolingReduction,
        coolantLevelCoolingReduction,
        coolantCoolingMultiplier = getCoolantCoolingState(spec.consumables.coolant, thermalConfig, C)

    if isMotorStarted == false then
        local offDebug = spec.debugData ~= nil and spec.debugData.engineTemp or nil
        if offDebug ~= nil then
            offDebug.fanRpmFactor, offDebug.fanFlow, offDebug.ramAirFlow = 0, 0, 0
            offDebug.airflow, offDebug.radiatorAirflowFactor = 0, 0
        end
        return 0, 0, 0, coolantQuality, coolantLevel, coolantQualityFactor, coolantLevelFactor,
            coolantQualityCoolingReduction, coolantLevelCoolingReduction, coolantCoolingMultiplier
    end

    -- The clutch engagement comes from the previous thermal step, like the
    -- thermostat position. A drive failure caps the fan flow down to zero.
    -- Vehicle speed acts only through ram air here; the transmission keeps
    -- its separate speed bonus.
    local fanConfig = thermalConfig.FAN
    local fanFlow, fanRpmFactor, fanDriveScale = getRadiatorFanFlow(vehicle, spec, fanConfig)
    local ramAirFlow = getRamAirFlow(vehicle:getLastSpeed(), fanConfig)
    local radiatorAirflowFactor, airflow = getRadiatorAirflowFactor(fanFlow, ramAirFlow, fanConfig)

    dirtFactor = dirtFactor or getRadiatorDirtFactor(dirt, thermalConfig.MAX_DIRT_INFLUENCE)
    local dbg = spec.debugData ~= nil and spec.debugData.engineTemp or nil
    if dbg ~= nil then
        dbg.fanRpmFactor = fanRpmFactor
        dbg.fanDriveScale = fanDriveScale
        dbg.fanFlow = fanFlow
        dbg.ramAirFlow = ramAirFlow
        dbg.airflow = airflow
        dbg.radiatorAirflowFactor = radiatorAirflowFactor
        dbg.radiatorDirtFactor = dirtFactor
    end

    local coolantPumpScale = getEffectScale(vehicle, nil)
    local thermostatState = getCoolingControl(spec, "thermostat")
    local radiatorCooling = getEngineRadiatorCoolingCoefficient(
        C,
        dirtFactor,
        thermostatState,
        coolantPumpScale,
        radiatorAirflowFactor
    )
        * deltaFactor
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

-- Only running nodes are integrated here. Keep controller and debug updates
-- on their ordinary schedule, even if a parked reading has been held.
local function integrateRunning(current, change, air, maximum, dt, tau)
    if current < air then
        current = exchangeWithAir(current, air, air, dt / 1000, tau)
        return sanitizeNumber(current + change, current, -80, maximum)
    end
    return sanitizeNumber(current + change, current, air, maximum)
end

function M.updateEngineThermalModel(vehicle, dt, spec, isMotorStarted, motorLoad, eviromentTemp, dirt, dirtFactor)
    local thermalConfig = ADS_Config.THERMAL
    local C = thermalConfig.ENGINE

    local heat, lubricationHeatFactor, lubricationExtraHeat = getEngineHeat(vehicle, spec, motorLoad, isMotorStarted)
    local cooling,
        radiatorCooling,
        convectionCooling,
        coolantQuality,
        coolantLevel,
        coolantQualityFactor,
        coolantLevelFactor,
        coolantQualityCoolingReduction,
        coolantLevelCoolingReduction,
        coolantCoolingMultiplier = getEngineCooling(vehicle, spec, eviromentTemp, dirt, isMotorStarted, dirtFactor)

    local safeDt = sanitizeNumber(dt, 0, 0)
    if isMotorStarted and not (spec.testLabFrozenTemperatures and spec.testLabFrozenTemperatures.rawEngineTemperature) then
        spec.rawEngineTemperature = integrateRunning(spec.rawEngineTemperature,
            (heat - cooling) * (safeDt / 1000) * thermalConfig.TEMPERATURE_CHANGE_SPEED,
            eviromentTemp, 160, safeDt, thermalConfig.PARKED_TAU_H.ENGINE)
    end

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
    local driveLoad = motorLoad - externalTorque / peakMotorTorque
    local loadFactor = math.clamp(driveLoad, minHeat, C.LOAD_FACTOR_MAX)
    local slipFactor = C.SLIP_FACTOR
    local wheelSlipFactor = C.WHEEL_SLIP_FACTOR
    local accFactor = C.ACCELERATION_FACTOR
    local cvtSlipActive = false
    local cvtSlipLocked = false
    local failureClutchSlipHeatMultiplier = 1.0
    local converterLockupTorqueLoss = 0
    local converterLockupSlipRatio = 0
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
        local minGearRatio = motor:getMinMaxGearRatio()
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
    local rawTransmissionTemperature = sanitizeNumber(spec.rawTransmissionTemperature, 20, -80, 180)
    local warmBoost = rawTransmissionTemperature < C.WARMING_BOOST_THRESHOLD
        and thermalConfig.WARMING_BOOST_POWER
        or 1.0
    local baseWorkingHeat = minHeat + (maxHeat - minHeat) * loadFactor * warmBoost
    maxHeat = maxHeat + sanitizeNumber(transmissionHeatModifier, 0, -maxHeat, 1000)
    local heat = minHeat + (maxHeat - minHeat) * loadFactor * slipFactor * accFactor * wheelSlipFactor * warmBoost

    local idle = C.IDLE_HEAT
    local speed = sanitizeNumber(vehicle:getLastSpeed(), 0)
    local workShare = math.clamp(math.max(
        (driveLoad - idle.IDLE_LOAD) / (idle.WORK_LOAD - idle.IDLE_LOAD),
        math.abs(speed) / idle.WORK_SPEED_KPH
    ), 0, 1)
    if workShare < 1 then
        local profile = idle.PROFILES[transmissionType] or idle.PROFILES.unknown
        if profile == idle.PROFILES.variable and ADS_VehicleProfile.getFluidCapacityFamily ~= nil
            and ADS_VehicleProfile.getFluidCapacityFamily(vehicle) == "skidSteer" then
            profile = idle.PROFILES.skidSteer
        end
        local coldness = math.clamp((idle.WARM_TEMPERATURE - rawTransmissionTemperature)
            / (idle.WARM_TEMPERATURE - idle.COLD_TEMPERATURE), 0, 1)
        local idleHeat = profile.warm + (profile.cold - profile.warm) * coldness
            * math.max(thermalConfig.WARMING_BOOST_POWER - 1, 0)
        -- Replace only the base heat: faults, acceleration and slip can still
        -- make a slowly moving or stalled transmission run hot.
        heat = math.max(heat + (idleHeat - baseWorkingHeat) * (1 - workShare), 0)
    end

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
        local _
        converterLockupExtraHeat,
            converterLockupTorqueLoss,
            converterLockupSlipRatio,
            _,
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

function M.getHydraulicSimulationHeat(simulation, separate)
    if simulation == nil or simulation.isRunning == false then return 0, 0, 0, 0 end
    local scale = separate and 1 or getSharedHydraulicBudget()
    local pump = (simulation.pumpHeat or 0) * scale
    local spill = (simulation.spillHeat or 0) * scale
    local lowering = (simulation.loweringHeat or 0) * scale
    return pump + spill + lowering, pump, spill, lowering
end

-- Oil condition impairs heat transfer and adds friction to the pump (not the
-- valve or the lowering load). Aeration and internal leaks are in the snapshot.
local function getHydraulicHeat(vehicle, isMotorStarted, separate, coldExtra, dbg)
    local running = isMotorStarted and AdvancedDamageSystem.getVehicleCapability(vehicle, "hydraulicsEnabled") == true
        and ADS_Components.hasComponent(vehicle, "mainHydraulicPump")
    local simulation = running and ADS_Hydraulic ~= nil and ADS_Hydraulic.getState(vehicle) or nil
    local _, pump, spill, lowering = M.getHydraulicSimulationHeat(simulation, separate)
    local effect = running and ADS_VehiclePerformance.resolveEffect(vehicle, "HYDRAULIC_HEAT_MODIFIER")
    local oilLoss = sanitizeNumber(effect and effect.value, 0, 0, 1)
    if separate and running then
        -- The separate tank still has idle circulation before its first snapshot
        -- and when the optional detailed hydraulic simulation is disabled.
        if simulation == nil then pump = ADS_Config.THERMAL.HYDRAULIC.PUMP_IDLE end
        pump = pump + coldExtra
    end
    pump = pump * (1 + oilLoss)
    if dbg ~= nil then
        dbg.pumpHeat, dbg.spillHeat, dbg.loweringHeat = pump, spill, lowering
    end
    return pump + spill + lowering, oilLoss, running
end

local function getTransmissionCooling(vehicle, spec, eviromentTemp, dirt, isMotorStarted, hydraulicCoolingScale, dirtFactor)
    local thermalConfig = ADS_Config.THERMAL
    local C = thermalConfig.TRANSMISSION
    local rawTransmissionTemperature = sanitizeNumber(spec.rawTransmissionTemperature, eviromentTemp, -80, 180)
    local deltaTemp = math.max(0, rawTransmissionTemperature - eviromentTemp)
    local deltaFactor = deltaTemp ^ thermalConfig.DELTATEMP_FACTOR_DEGREE
    local convectionCooling = thermalConfig.CONVECTION_FACTOR * deltaFactor
    local speedCooling = getSpeedCooling(vehicle)

    if isMotorStarted == false then
        return 0, 0, 0, 0
    end

    local oilCoolerFlow = getCoolingControl(spec, "transmissionCooler")
    local minimumCoolerFlow = sanitizeNumber(C.OIL_COOLER_MIN_FLOW, 0, 0, 1)
    local effectiveCoolerFlow = minimumCoolerFlow + (1 - minimumCoolerFlow) * oilCoolerFlow
    dirtFactor = dirtFactor or getRadiatorDirtFactor(dirt, thermalConfig.MAX_DIRT_INFLUENCE)
    local dirtRadiatorMaxCooling = C.RADIATOR_MAX_COOLING * dirtFactor
    local radiatorCooling = dirtRadiatorMaxCooling
        * effectiveCoolerFlow * hydraulicCoolingScale
        * deltaFactor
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

function M.updateTransmissionThermalModel(vehicle, dt, spec, isMotorStarted, motorLoad, motorRpm,
    eviromentTemp, dirt, isCVT, dirtFactor, hasHydraulicOilNode)
    local thermalConfig = ADS_Config.THERMAL
    local hydraulicCoolingScale = 1

    local dbg = spec.debugData.transmissionTemp

    local transmissionHeat,
        loadFactor,
        slipFactor,
        wheelSlipFactor,
        accFactor,
        cvtSlipActive,
        cvtSlipLocked,
        failureClutchSlipHeatMultiplier,
        converterLockupTorqueLoss,
        converterLockupSlipRatio,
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
    local hydraulicHeat, oilLoss, hydraulicPumpRunning = 0, 0, false
    -- A shared circuit is an explicit false. Only standalone calls need a lookup.
    if hasHydraulicOilNode == nil then
        hasHydraulicOilNode = M.hasHydraulicOilNode(vehicle)
    end
    if not hasHydraulicOilNode then
        hydraulicHeat, oilLoss, hydraulicPumpRunning = getHydraulicHeat(vehicle, isMotorStarted, false, 0, dbg)
    elseif dbg ~= nil then
        dbg.pumpHeat, dbg.spillHeat, dbg.loweringHeat = 0, 0, 0
    end
    local fanOverride = getLabOverride(spec, "fan")
    if isMotorStarted and (hydraulicPumpRunning or fanOverride ~= nil) then
        -- Automatic gearbox cooling assumes full clutch engagement and keeps
        -- its original curve. A Test Lab fan speed replaces that assumption.
        local fanFlow = fanOverride or M.getCoolingFanDriveLimit(vehicle)
        local ramAir = getRamAirFlow(vehicle:getLastSpeed(), thermalConfig.FAN)
        local fanFactor = getRadiatorAirflowFactor(fanFlow, ramAir, thermalConfig.FAN)
        hydraulicCoolingScale = (1 - oilLoss) * math.min(fanFactor, 1)
    end
    local heat = transmissionHeat + hydraulicHeat
    local cooling, radiatorCooling, convectionCooling, speedCooling = getTransmissionCooling(
        vehicle, spec, eviromentTemp, dirt, isMotorStarted, hydraulicCoolingScale, dirtFactor
    )

    local safeDt = sanitizeNumber(dt, 0, 0)
    if isMotorStarted and not (spec.testLabFrozenTemperatures and spec.testLabFrozenTemperatures.rawTransmissionTemperature) then
        spec.rawTransmissionTemperature = integrateRunning(spec.rawTransmissionTemperature,
            (heat - cooling) * (safeDt / 1000) * thermalConfig.TEMPERATURE_CHANGE_SPEED, eviromentTemp, 180, safeDt,
            thermalConfig.PARKED_TAU_H.TRANSMISSION)
    end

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

-- Viscous drag is an increment to the pump background, not a second pump.
local function getColdPumpHeat(vehicle, temperature)
    local C = ADS_Config.THERMAL.HYDRAULIC_OIL
    local multiplier = ADS_Consumables ~= nil and ADS_Consumables.getHydraulicOilViscosityMultiplier ~= nil
        and ADS_Consumables.getHydraulicOilViscosityMultiplier(vehicle) or 1
    local viscosity = ADS_Hydraulic.getViscosityRatio(temperature, multiplier)
    local coldness = math.clamp((viscosity - C.COLD_VISCOSITY_START) / (C.COLD_VISCOSITY_FULL - C.COLD_VISCOSITY_START), 0, 1)
    local rpm = getEngineRpmRatio(vehicle)
    return C.COLD_PUMP_EXTRA * coldness * rpm, coldness, viscosity
end

-- Radiator airflow factor (fan and ram air) of the previous engine step; the
-- hydraulic cooler sits in the same package.
local function getRadiatorAirflow(vehicle, spec)
    local fanConfig = ADS_Config.THERMAL.FAN
    local fanFlow = getRadiatorFanFlow(vehicle, spec, fanConfig)
    local ramAirFlow = getRamAirFlow(vehicle:getLastSpeed(), fanConfig)
    return getRadiatorAirflowFactor(fanFlow, ramAirFlow, fanConfig)
end

function M.updateHydraulicOilThermalModel(vehicle, dt, spec, isMotorStarted, motorRpm, eviromentTemp, dirt, dirtFactor)
    local thermalConfig = ADS_Config.THERMAL
    local C = thermalConfig.HYDRAULIC_OIL
    spec.debugData = spec.debugData or {}
    spec.debugData.hydraulicOilTemp = spec.debugData.hydraulicOilTemp or createHydraulicOilDebugData()
    local dbg = spec.debugData.hydraulicOilTemp

    local temperature = sanitizeNumber(spec.rawHydraulicOilTemperature, eviromentTemp, -80, 180)
    local mass = M.getHydraulicOilMass(vehicle)

    local coldExtra, coldness, viscosity = 0, 0, 1
    if isMotorStarted then
        coldExtra, coldness, viscosity = getColdPumpHeat(vehicle, temperature)
    end
    local hydraulicHeat, oilLoss = getHydraulicHeat(vehicle, isMotorStarted, true, coldExtra, dbg)
    -- The running engine and its fan warm the compartment around the tank.
    local engineTemperature = sanitizeNumber(spec.rawEngineTemperature, eviromentTemp, -80, 160)
    local engineHeat = isMotorStarted
        and sanitizeNumber(C.ENGINE_COUPLING, 0, 0) * math.max(engineTemperature - temperature, 0)
        or 0
    local heat = hydraulicHeat + engineHeat

    local deltaTemp = math.max(0, temperature - eviromentTemp)
    local referenceDelta = C.OIL_COOLER_FULL_OPEN_TEMP - thermalConfig.HYDRAULIC.REFERENCE_AMBIENT
    local deltaFactor = (deltaTemp / referenceDelta) ^ thermalConfig.DELTATEMP_FACTOR_DEGREE
    local convectionCooling = C.CONVECTION_SHARE * deltaFactor
    local coolerCooling, airflowFactor = 0, 0
    local cooling
    if isMotorStarted then
        local minimumFlow = sanitizeNumber(C.OIL_COOLER_MIN_FLOW, 0, 0, 1)
        local effectiveFlow = minimumFlow + (1 - minimumFlow) * getCoolingControl(spec, "hydraulicCooler")
        airflowFactor = getRadiatorAirflow(vehicle, spec)
        dirtFactor = dirtFactor or getRadiatorDirtFactor(dirt, thermalConfig.MAX_DIRT_INFLUENCE)
        coolerCooling = (1 - C.CONVECTION_SHARE) * (1 - oilLoss)
            * dirtFactor * airflowFactor * effectiveFlow * deltaFactor
        cooling = coolerCooling + convectionCooling
    else
        -- No circulation: the oil cools slowly through the tank walls.
        dirtFactor = 1
        cooling, convectionCooling = 0, 0
    end

    local safeDt = sanitizeNumber(dt, 0, 0)
    if isMotorStarted and not (spec.testLabFrozenTemperatures and spec.testLabFrozenTemperatures.rawHydraulicOilTemperature) then
        spec.rawHydraulicOilTemperature = integrateRunning(temperature,
            (heat - cooling) * (safeDt / 1000) * thermalConfig.TEMPERATURE_CHANGE_SPEED / mass,
            eviromentTemp, 180, safeDt, thermalConfig.PARKED_TAU_H.HYDRAULIC)
    end
    spec.hydraulicOilCoolerFlow = M.getNewOilCoolerFlow(
        dt,
        spec.rawHydraulicOilTemperature,
        spec.hydraulicOilCoolerFlow,
        nil,
        dbg,
        C
    )

    dbg.totalHeat = heat
    dbg.engineHeat = engineHeat
    dbg.coldness = coldness
    dbg.viscosityRatio = viscosity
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

-- Query at the point of use: player exclusions can change after loading or joining.
function M.getIsADSEngineTemperatureManaged(vehicle)
    local capabilities = AdvancedDamageSystem.getVehicleCapabilities(vehicle)
    return capabilities ~= nil and not capabilities.isADSExcluded
        and not capabilities.hasCVTAddon and not capabilities.isElectricVehicle
        and vehicle.spec_motorized ~= nil and vehicle.spec_motorized.motorTemperature ~= nil
end

-- Writes the ADS engine temperature into the vanilla Motorized value
-- (dashboard needle, vanilla HUD and other mods read it from there).
-- Called every frame from onUpdate on server and clients, so it does not
-- depend on when or where the game calls updateMotorTemperature.
function M.syncVanillaMotorTemperature(vehicle)
    if not M.getIsADSEngineTemperatureManaged(vehicle) then
        return false
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    vehicle.spec_motorized.motorTemperature.value = sanitizeNumber(spec.engineTemperature, 20, -80, 160)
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
    SpecializationUtil.registerFunction(vehicleType, "getIsADSEngineTemperatureManaged", M.getIsADSEngineTemperatureManaged)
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

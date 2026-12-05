local function assertEqual(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

local function assertList(actual, expected, message)
    assertEqual(#actual, #expected, message .. " length")
    for index = 1, #expected do
        assertEqual(actual[index], expected[index], message .. " item " .. index)
    end
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

Utils = {
    overwrittenFunction = function(original, replacement)
        return function(self, ...)
            return replacement(self, original, ...)
        end
    end
}

-- The loaded modules read their balance values from the shared config.
dofile("scripts/ADS_Config.lua")

ADS_Utils = {
    deepCopy = function(value)
        if type(value) ~= "table" then return value end
        local copy = {}
        for key, entry in pairs(value) do copy[key] = ADS_Utils.deepCopy(entry) end
        return copy
    end,
    encodeDelimitedString = function(value) return tostring(value or "") end,
    decodeDelimitedString = function(value) return tostring(value or "") end,
    serializeBreakdowns = function() return "" end,
    deserializeBreakdowns = function() return {} end,
    getChancePerFrameFromMeanTime = function() return 1 end
}

AdvancedDamageSystem = {
    TRANSMISSION_TYPES = {
        UNKNOWN = "unknown",
        MANUAL = "manual",
        MANUAL_POWERSHIFT = "manual_powershift",
        POWERSHIFT = "powershift",
        AUTOMATIC = "automatic",
        VARIABLE = "variable"
    }
}

ADS_VehicleProfile = {
    getTransmissionType = function(vehicle)
        return vehicle.transmissionType
    end
}

SpecializationUtil = { raiseEvent = function() end }
g_time = 0

VehicleMotor = {
    TRANSMISSION_TYPE = { DEFAULT = 1, POWERSHIFT = 2 },
    SHIFT_MODE_MANUAL_CLUTCH = 3
}

function VehicleMotor:setGear(gearIndex)
    self.nativeSetGearCalls = (self.nativeSetGearCalls or 0) + 1
    if gearIndex ~= self.targetGear then
        self.targetGear = gearIndex
        self.previousGear = self.gear
        self.gear = 0
        self.minGearRatio = 0
        self.maxGearRatio = 0
        self.autoGearChangeTimer = self.autoGearChangeTime
        self.gearChangeTimer = self.gearChangeTime
    end
end

function VehicleMotor:applyTargetGear()
    self.nativeApplyCalls = (self.nativeApplyCalls or 0) + 1
    self.gear = self.targetGear
    if self.currentGears[self.gear] ~= nil then
        self.minGearRatio = self.currentGears[self.gear].ratio
        self.maxGearRatio = self.minGearRatio
    else
        self.minGearRatio = 0
        self.maxGearRatio = 0
    end
end

function VehicleMotor:getBestStartGear()
    return self.testBestGear, 1
end

function VehicleMotor:findGearChangeTargetGearPrediction()
    return self.testPredictedGear
end

function VehicleMotor:updateGear(acceleratorPedal, brakePedal)
    self.nativeUpdateCalls = (self.nativeUpdateCalls or 0) + 1
    if self.gearChangeTimer == 0 then
        self.gearChangeTimer = -1
        self:applyTargetGear()
    end
    return acceleratorPedal, brakePedal
end

dofile("scripts/core/ADS_VehiclePerformance.lua")

local M = ADS_VehiclePerformance

local estimatedMaximumLoss = M.estimateMaximumTransmissionLoss({
    TORQUE_CONVERTER_LOCKUP_SLIP_EFFECT = {value = 0.1},
    TRANSMISSION_INTERNAL_DRAG_EFFECT = {value = 0.2},
    DRIVE_AXLE_DRAG_EFFECT = {value = 0.3},
    FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT = {value = 0.4}
})
assertEqual(
    math.abs(estimatedMaximumLoss - 0.76) < 0.0001,
    true,
    "maximum transmission-loss estimate uses all four calibrated effects"
)
assertEqual(
    M.estimateMaximumTransmissionLoss({
        TORQUE_CONVERTER_LOCKUP_SLIP_EFFECT = {value = 1},
        TRANSMISSION_INTERNAL_DRAG_EFFECT = {value = 1},
        DRIVE_AXLE_DRAG_EFFECT = {value = 1},
        FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT = {value = 1}
    }),
    1,
    "summed maximum transmission loss is capped at one"
)
assertEqual(
    M.estimateMaximumTransmissionLoss({}),
    0,
    "an empty historical effect snapshot has no estimated transmission loss"
)

local factoryFiftyMps = 50 / 3.6
local recordedSpeedTuning = {
    TRANSMISSION_RATIO_MODIFIER = {
        value = 0.08,
        metadata = {maxSpeed = 0.08, maxSpeedLimit = 5}
    }
}
assertEqual(
    math.abs(M.estimateMaximumSpeed(factoryFiftyMps, recordedSpeedTuning) * 3.6 - 54) < 0.0001,
    true,
    "historical maximum-speed estimate includes the recorded tuning lift"
)
assertEqual(
    math.abs(M.estimateMaximumSpeed(100 / 3.6, recordedSpeedTuning) * 3.6 - 105) < 0.0001,
    true,
    "historical maximum-speed estimate respects the configured lift cap"
)
recordedSpeedTuning.MAX_SPEED_MODIFIER = {value = 0.2}
assertEqual(
    math.abs(M.estimateMaximumSpeed(factoryFiftyMps, recordedSpeedTuning) * 3.6 - 43.2) < 0.0001,
    true,
    "historical speed reduction is applied after the tuning lift"
)
assertEqual(
    M.estimateMaximumSpeed(factoryFiftyMps, {
        TRANSMISSION_RATIO_MODIFIER = {value = -0.08}
    }),
    factoryFiftyMps,
    "legacy tuning effects without speed metadata do not imply a lift"
)
assertEqual(
    M.estimateMaximumSpeed(factoryFiftyMps, {
        TRANSMISSION_RATIO_MODIFIER = {metadata = {maxSpeed = 0, maxSpeedLimit = 0}}
    }),
    factoryFiftyMps,
    "zero tuning metadata leaves the factory maximum speed unchanged"
)

local transmissionEngagementEffect = M.EffectRegistry.TRANSMISSION_ENGAGEMENT_LAG_AND_HARSH_EFFECT
local legacyPowershiftEngagementEffect = M.EffectRegistry.POWERSHIFT_ENGAGEMENT_LAG_AND_HARSH_EFFECT
assertEqual(transmissionEngagementEffect ~= nil, true, "canonical transmission engagement effect exists")
assertEqual(
    legacyPowershiftEngagementEffect,
    transmissionEngagementEffect,
    "legacy powershift engagement effect resolves to canonical effect"
)
assertEqual(
    legacyPowershiftEngagementEffect.registryId,
    transmissionEngagementEffect.registryId,
    "legacy powershift engagement effect retains canonical registry ID"
)
assertEqual(
    transmissionEngagementEffect.registryId,
    133,
    "transmission engagement effect keeps its append-only registry ID"
)
assertEqual(
    M.EffectRegistry.CVT_PRESSURE_DROP_CHANCE.aggregation,
    M.EFFECT_AGGREGATIONS.MINIMUM,
    "CVT pressure-drop interval uses the shortest active interval"
)

local originalComponents = ADS_Components
ADS_Components = {
    isApplicable = function(vehicle, applicability)
        return vehicle.allowedApplicability == applicability
    end
}
assertEqual(
    M.isEntryApplicable({ allowedApplicability = "hydraulicSteppedTransmission" }, {
        applicability = "hydraulicSteppedTransmission"
    }),
    true,
    "declarative entry applicability delegates to component rules"
)
assertEqual(
    M.isEntryApplicable({ allowedApplicability = "hydraulicSteppedTransmission" }, {
        isApplicable = false,
        applicability = "hydraulicSteppedTransmission"
    }),
    false,
    "legacy entry applicability remains an additional requirement"
)
ADS_Components = originalComponents

local interruptionSchema = M.getEffectParameterSchema("FINAL_DRIVE_TORQUE_INTERRUPTION_EFFECT")
assertList(
    interruptionSchema.positional,
    { "value", "duration", "amplitude" },
    "final-drive interruption exposes its debug parameters"
)

ADS_Config.MAINTENANCE = {
    COMPONENT_MIN_LABOR_HOURS = 0,
    COMPONENT_MAX_LABOR_HOURS = 100
}
dofile("scripts/core/ADS_Components.lua")
local differentialFinalDrive = ADS_Components.getComponentDefinition("differentialFinalDrive")
local finalDriveWearEffect = differentialFinalDrive.wearEffects[1]
assertEqual(finalDriveWearEffect.id, "DRIVE_AXLE_DRAG_EFFECT", "final-drive wear uses drag")
assertEqual(finalDriveWearEffect.startProgress, 0.60, "final-drive drag wear starts late")
assertEqual(finalDriveWearEffect.curve, "quadratic", "final-drive drag wear ramps quadratically")
assertEqual(finalDriveWearEffect.parameters.value.min, 0.0, "final-drive drag wear has zero initial intensity")
assertEqual(finalDriveWearEffect.parameters.value.max, 0.40, "final-drive drag wear caps at 0.4")

local finalDriveFailure = M.getConditionDefinition("DIFFERENTIAL_FINAL_DRIVE_FAILURE")
local finalDriveFailureEffects = finalDriveFailure.effects
assertEqual(finalDriveFailureEffects[1].id, "DRIVE_AXLE_DRAG_EFFECT", "final-drive failure adds drag")
assertEqual(finalDriveFailureEffects[1].parameters.value.max, 1.0, "final-drive failure drag reaches full severity")
assertEqual(finalDriveFailureEffects[2].id, "TRANSMISSION_OIL_CONSUMPTION_MODIFIER", "final-drive failure adds transmission oil consumption")
assertEqual(finalDriveFailureEffects[3].id, "DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT", "final-drive failure adds interruption")
assertEqual(finalDriveFailureEffects[3].parameters.value.min, 6.0, "final-drive interruption begins infrequently")
assertEqual(finalDriveFailureEffects[3].parameters.value.max, 0.50, "final-drive interruption becomes frequent")
assertEqual(finalDriveFailureEffects[3].parameters.duration.max, 800, "final-drive interruption duration is bounded")
assertEqual(finalDriveFailureEffects[3].parameters.amplitude.max, 0.80, "final-drive interruption remains a fractional cut")
assertEqual(finalDriveFailureEffects[4].id, "FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT", "final-drive failure adds progressive transfer loss")
assertEqual(finalDriveFailureEffects[4].parameters.value.max, 0.95, "partial final-drive loss preserves a trace of drive")
assertEqual(finalDriveFailureEffects[5].id, "FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT", "final-drive failure adds terminal transfer loss")
assertEqual(finalDriveFailureEffects[5].activationProgress, 1.00, "terminal final-drive loss is exact")
assertEqual(finalDriveFailureEffects[5].parameters.value.max, 1.0, "terminal final-drive loss removes all drive")

local finalReduction = ADS_Components.getComponentDefinition("finalReductionSet")
assertEqual(finalReduction.wearFactors.finalDriveLubricationStress, 4.00, "final reduction lubrication stress is 4.0")
assertEqual(finalReduction.wearEffects[1].id, "DRIVE_AXLE_DRAG_EFFECT", "final reduction wear uses drive axle drag")
assertEqual(finalReduction.wearEffects[1].parameters.value.max, 0.35, "final reduction drag caps at 0.35")

local finalReductionFailure = M.getConditionDefinition("FINAL_REDUCTION_SET_FAILURE")
assertEqual(finalReductionFailure.effects[1].id, "DRIVE_AXLE_DRAG_EFFECT", "final reduction failure adds drag")
assertEqual(finalReductionFailure.effects[2].id, "TRANSMISSION_OIL_CONSUMPTION_MODIFIER", "final reduction failure adds transmission oil consumption")
assertEqual(finalReductionFailure.effects[3].id, "DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT", "final reduction failure adds interruption")
assertEqual(finalReductionFailure.effects[4].id, "WHEEL_SEIZURE_EFFECT", "final reduction failure adds wheel seizure")
assertEqual(finalReductionFailure.effects[5].id, "WHEEL_SEIZURE_EFFECT", "final reduction failure adds terminal wheel seizure")
assertEqual(finalReductionFailure.effects[5].activationProgress, 1.00, "terminal wheel seizure is exact")

local hydraulicFailure = M.getConditionDefinition("TRANSMISSION_HYDRAULIC_CONTROL_FAILURE")
local hydraulicEffects = hydraulicFailure.effects
assertEqual(
    hydraulicEffects[1].applicability,
    "hydraulicSteppedTransmission",
    "stepped hydraulic failure uses declarative stepped-transmission applicability"
)
assertEqual(
    hydraulicEffects[2].applicability,
    "hydraulicSteppedTransmission",
    "stepped hydraulic failure adds hydraulic oil consumption"
)
assertEqual(
    hydraulicEffects[3].applicability,
    "cvtTransmission",
    "CVT hydraulic failure uses declarative CVT applicability"
)
assertEqual(hydraulicEffects[1].parameters.value.max, 0.95, "stepped hydraulic failure caps engagement lag")
assertEqual(hydraulicEffects[3].parameters.value.max, 0.15, "CVT hydraulic failure reaches short pressure-drop interval")

local pressureHeatVehicle = {
    spec_AdvancedDamageSystem = {
        activeBreakdowns = {},
        debugEffects = { CVT_PRESSURE_DROP_CHANCE = { value = 3, duration = 1000 } },
        effectRuntime = { CVT_PRESSURE_DROP_CHANCE = { status = "PROGRESS", timer = 500 } },
        effectRevision = 0,
        resolvedEffectCache = {}
    }
}
assertEqual(
    M.getCvtPressureDropHeat(pressureHeatVehicle, 100) > 0,
    true,
    "CVT pressure-drop heat exists only during an active incident"
)
pressureHeatVehicle.spec_AdvancedDamageSystem.effectRuntime.CVT_PRESSURE_DROP_CHANCE.status = "IDLE"
assertEqual(
    M.getCvtPressureDropHeat(pressureHeatVehicle, 100),
    0,
    "CVT pressure-drop heat clears outside an incident"
)

assertList(M.getUnavailableGearStages(4, 0), {}, "zero value")
assertList(M.getUnavailableGearStages(4, 0.01), { 2 }, "first partial failure")
assertList(M.getUnavailableGearStages(4, 0.5), { 2, 3 }, "nested partial failure")
assertList(M.getUnavailableGearStages(4, 0.99), { 2, 3, 4 }, "partial keeps first")
assertList(M.getUnavailableGearStages(4, 1), { 1, 2, 3, 4 }, "full failure")
assertList(
    M.getUnavailableGearStages(18, 0.7),
    { 2, 3, 4, 5, 8, 9, 10, 11, 14, 15, 16, 17 },
    "large gearbox loses stages evenly across ranges"
)
assertList(M.getUnavailableGearStages(6, 0.7), { 2, 3, 4, 5 }, "reverse range keeps both boundaries")
assertEqual(M.selectAvailableGearStage(4, 0, 9, 1), 9, "zero leaves request untouched")
assertEqual(M.selectAvailableGearStage(4, 0.01, 2, 1), 3, "upshift skips blocked stage")
assertEqual(M.selectAvailableGearStage(4, 0.01, 2, 3), 1, "downshift skips blocked stage")
assertEqual(M.selectAvailableGearStage(4, 1, 2, 1), 0, "full failure selects neutral")
assertEqual(M.selectAvailableGearStage(1, 0.99, 1, 0), 1, "partial reverse keeps only stage")

local function newVehicle(transmissionType, forwardCount, reverseCount)
    local vehicle = {
        isServer = true,
        transmissionType = transmissionType,
        spec_AdvancedDamageSystem = {
            activeBreakdowns = {},
            debugEffects = { GEAR_STAGE_UNAVAILABLE_EFFECT = { value = 0.01 } },
            effectRuntime = {
                GEAR_STAGE_UNAVAILABLE_EFFECT = ADS_Utils.deepCopy(
                    M.EffectRegistry.GEAR_STAGE_UNAVAILABLE_EFFECT.runtimeDefaults
                )
            },
            activeFunctions = {},
            effectRevision = 0,
            resolvedEffectCache = {}
        }
    }
    local motor = setmetatable({
        vehicle = vehicle,
        forwardGears = {},
        backwardGears = reverseCount ~= nil and {} or nil,
        currentDirection = 1,
        targetGear = 1,
        gear = 1,
        previousGear = 1,
        gearChangeTimer = -1,
        gearChangeTime = 0,
        autoGearChangeTime = 1000,
        autoGearChangeTimer = -1,
        minGearRatio = 1,
        maxGearRatio = 1,
        gearType = VehicleMotor.TRANSMISSION_TYPE.POWERSHIFT,
        groupType = VehicleMotor.TRANSMISSION_TYPE.DEFAULT,
        directionChangeUseInverse = reverseCount == nil
    }, { __index = VehicleMotor })
    for index = 1, forwardCount do motor.forwardGears[index] = { ratio = index } end
    for index = 1, reverseCount or 0 do motor.backwardGears[index] = { ratio = index } end
    motor.currentGears = motor.forwardGears
    vehicle.getMotor = function() return motor end
    return vehicle, motor
end

local vehicle, motor = newVehicle(AdvancedDamageSystem.TRANSMISSION_TYPES.POWERSHIFT, 4, 3)
local speedVehicle, speedMotor = newVehicle(
    AdvancedDamageSystem.TRANSMISSION_TYPES.POWERSHIFT,
    4,
    3
)
speedMotor.maxForwardSpeedOrigin = factoryFiftyMps
speedMotor.maxBackwardSpeedOrigin = 10 / 3.6
speedMotor.maxForwardSpeed = speedMotor.maxForwardSpeedOrigin
speedMotor.maxBackwardSpeed = speedMotor.maxBackwardSpeedOrigin
speedVehicle.getLastSpeed = function() return 100 end
speedVehicle.spec_AdvancedDamageSystem.debugEffects.TRANSMISSION_RATIO_MODIFIER = {
    value = 0.08,
    speed = 0,
    span = 1,
    above = 1,
    maxSpeed = 0.08,
    maxSpeedLimit = 5
}
speedVehicle.spec_AdvancedDamageSystem.effectRuntime.TRANSMISSION_RATIO_MODIFIER = {}
M.invalidateResolvedEffects(speedVehicle)
M.applyElectronicMaxSpeedLimit(speedVehicle)
assertEqual(
    math.abs(speedMotor.maxForwardSpeed * 3.6 - 54) < 0.0001,
    true,
    "runtime maximum-speed lift still follows the full transmission fade"
)
speedVehicle.spec_AdvancedDamageSystem.debugEffects.MAX_SPEED_MODIFIER = {value = 0.2}
speedVehicle.spec_AdvancedDamageSystem.effectRuntime.MAX_SPEED_MODIFIER = {}
M.invalidateResolvedEffects(speedVehicle)
M.applyElectronicMaxSpeedLimit(speedVehicle)
assertEqual(
    math.abs(speedMotor.maxForwardSpeed * 3.6 - 43.2) < 0.0001,
    true,
    "runtime maximum-speed reduction remains ordered after the tuning lift"
)

motor:setGear(2)
assertEqual(motor.targetGear, 3, "manual setGear skips blocked stage")
local skipDiagnostics = M.getGearStageDiagnostics(vehicle)
assertEqual(skipDiagnostics.lastRequestedStage, 2, "diagnostics record blocked request")
assertEqual(skipDiagnostics.lastSelectedStage, 3, "diagnostics record substitute")
motor:updateGear(0, 0, 16)
motor:setGear(3)
skipDiagnostics = M.getGearStageDiagnostics(vehicle)
assertEqual(skipDiagnostics.lastRequestedStage, 2, "ordinary selection preserves last skip")
motor.gear, motor.targetGear, motor.previousGear = 1, 2, 1
motor:applyTargetGear()
assertEqual(motor.gear, 3, "automatic apply skips blocked stage")

motor.currentDirection = -1
motor.currentGears = motor.backwardGears
motor.gear, motor.targetGear, motor.previousGear = 3, 2, 3
motor:applyTargetGear()
assertEqual(motor.gear, 1, "reverse downshift skips blocked stage")

motor.gear = 3
motor.testBestGear = 2
local bestReverse = motor:getBestStartGear(motor.backwardGears)
assertEqual(bestReverse, 1, "best-start selection honors supplied reverse table")
motor.testPredictedGear = 2
local predictedReverse = motor:findGearChangeTargetGearPrediction(
    3,
    motor.backwardGears,
    -1,
    0,
    -1,
    16
)
assertEqual(predictedReverse, 1, "automatic prediction skips reverse blocked stage")

motor.currentDirection = 1
motor.currentGears = motor.forwardGears
motor.gear, motor.targetGear, motor.previousGear = 2, 2, 1
motor:updateGear(1, 0, 16)
assertEqual(motor.gear, 3, "update ejects newly blocked current stage")

vehicle.spec_AdvancedDamageSystem.debugEffects.GEAR_STAGE_UNAVAILABLE_EFFECT.value = 0.5
M.invalidateResolvedEffects(vehicle)
motor.gear, motor.targetGear, motor.previousGear = 3, 3, 4
motor:updateGear(1, 0, 16)
assertEqual(motor.gear, 1, "severity increase ejects newly blocked stage")

vehicle.spec_AdvancedDamageSystem.debugEffects.GEAR_STAGE_UNAVAILABLE_EFFECT.value = 0
M.invalidateResolvedEffects(vehicle)
motor:setGear(2)
assertEqual(motor.targetGear, 2, "zero restores stage selection")
motor:updateGear(0, 0, 16)
vehicle.spec_AdvancedDamageSystem.debugEffects.GEAR_STAGE_UNAVAILABLE_EFFECT = nil
M.invalidateResolvedEffects(vehicle)
motor:setGear(4)
assertEqual(motor.targetGear, 4, "effect removal restores all stages")

vehicle.spec_AdvancedDamageSystem.debugEffects.GEAR_STAGE_UNAVAILABLE_EFFECT = { value = 1 }
M.invalidateResolvedEffects(vehicle)
motor.gear, motor.targetGear, motor.minGearRatio, motor.maxGearRatio = 2, 0, 5, 5
local accelerator = motor:updateGear(1, 0, 16)
assertEqual(motor.gear, 0, "full failure forces actual neutral")
assertEqual(motor.targetGear, 0, "full failure keeps neutral target")
assertEqual(motor.minGearRatio, 0, "full failure clears minimum ratio")
assertEqual(motor.maxGearRatio, 0, "full failure clears maximum ratio")
assertEqual(accelerator, 0, "full failure suppresses drive input")
local applyCallsAfterFailure = motor.nativeApplyCalls
motor:updateGear(1, 0, 16)
assertEqual(motor.nativeApplyCalls, applyCallsAfterFailure, "full failure remains neutral without churn")

vehicle.spec_AdvancedDamageSystem.debugEffects.GEAR_STAGE_UNAVAILABLE_EFFECT = nil
M.invalidateResolvedEffects(vehicle)
motor:setGear(2)
motor:updateGear(0, 0, 16)
assertEqual(motor.gear, 2, "removal recovers native gear selection")

local automaticVehicle, automaticMotor = newVehicle(
    AdvancedDamageSystem.TRANSMISSION_TYPES.AUTOMATIC,
    4,
    2
)
automaticMotor:setGear(2)
assertEqual(automaticMotor.targetGear, 3, "automatic setGear skips blocked stage")
local automaticDiagnostics = M.getGearStageDiagnostics(automaticVehicle)
assertEqual(automaticDiagnostics.supported, true, "automatic transmission is supported")
assertList(automaticDiagnostics.blockedForward, { 2 }, "automatic has blocked stages")
assertEqual(select(1, M.getGearStageEffectSupport(automaticVehicle, automaticMotor)), true,
    "public support API accepts automatic transmissions")

local unsupportedVehicle, unsupportedMotor = newVehicle(
    AdvancedDamageSystem.TRANSMISSION_TYPES.VARIABLE,
    4,
    2
)
unsupportedMotor:setGear(2)
assertEqual(unsupportedMotor.targetGear, 2, "CVT remains unaffected by unavailable stages")
local unsupportedDiagnostics = M.getGearStageDiagnostics(unsupportedVehicle)
assertEqual(unsupportedDiagnostics.supported, false, "CVT remains unsupported")
assertList(unsupportedDiagnostics.blockedForward, {}, "unsupported CVT has no blocked stages")
assertEqual(select(2, M.getGearStageEffectSupport(unsupportedVehicle, unsupportedMotor)), "UNSUPPORTED",
    "public support API rejects unsupported transmission types")

local inheritedVehicle, inheritedMotor = newVehicle(
    AdvancedDamageSystem.TRANSMISSION_TYPES.MANUAL_POWERSHIFT,
    4,
    nil
)
local inheritedDiagnostics = M.getGearStageDiagnostics(inheritedVehicle)
assertEqual(inheritedDiagnostics.totalReverse, 4, "inherited reverse stage count")
assertList(inheritedDiagnostics.blockedReverse, { 2 }, "inherited reverse blocked stages")

local groupVehicle, groupMotor = newVehicle(
    AdvancedDamageSystem.TRANSMISSION_TYPES.MANUAL_POWERSHIFT,
    1,
    nil
)
groupMotor.gearType = VehicleMotor.TRANSMISSION_TYPE.DEFAULT
groupMotor.groupType = VehicleMotor.TRANSMISSION_TYPE.POWERSHIFT
groupMotor.gearGroups = { { ratio = 1 }, { ratio = 2 } }
local groupDiagnostics = M.getGearStageDiagnostics(groupVehicle)
assertEqual(groupDiagnostics.supported, false, "group-only transmission unsupported")
assertEqual(groupDiagnostics.status, "GROUP_ONLY_UNSUPPORTED", "group-only status")
assertEqual(select(2, M.getGearStageEffectSupport(groupVehicle, groupMotor)), "GROUP_ONLY_UNSUPPORTED",
    "public support API rejects group-only transmissions")

local noStageVehicle = newVehicle(
    AdvancedDamageSystem.TRANSMISSION_TYPES.POWERSHIFT,
    0,
    nil
)
local noStageDiagnostics = M.getGearStageDiagnostics(noStageVehicle)
assertEqual(noStageDiagnostics.status, "NO_STAGES", "no-stage status")
assertEqual(select(2, M.getGearStageEffectSupport(noStageVehicle, noStageVehicle:getMotor())), "NO_STAGES",
    "public support API rejects transmissions without stages")

local dragVehicle, dragMotor = newVehicle(AdvancedDamageSystem.TRANSMISSION_TYPES.POWERSHIFT, 4, 3)
dragVehicle.spec_AdvancedDamageSystem.debugEffects.TRANSMISSION_INTERNAL_DRAG_EFFECT = { value = 0.8 }
dragVehicle.spec_AdvancedDamageSystem.effectRuntime.TRANSMISSION_INTERNAL_DRAG_EFFECT = ADS_Utils.deepCopy(
    M.EffectRegistry.TRANSMISSION_INTERNAL_DRAG_EFFECT.runtimeDefaults
)
dragVehicle.getIsMotorStarted = function() return true end
dragVehicle.getLastSpeed = function() return 28 end
dragVehicle.getAccelerationAxis = function() return 0 end
dragVehicle.getMotorLoadPercentage = function() return 0 end
dragMotor.getMaximumForwardSpeed = function() return 10 end
dragMotor.getMaximumBackwardSpeed = function() return 10 end
dragMotor.gear = 1
dragMotor.gearRatio = 1
dragMotor.gearChangeTimer = -1
dragMotor.groupChangeTimer = -1
dragMotor.directionChangeTimer = -1
dragMotor.clutchSlippingTimer = -1
M.EffectRegistry.TRANSMISSION_INTERNAL_DRAG_EFFECT.handler.apply(dragVehicle, { value = 0.8 }, {})
dragVehicle.spec_AdvancedDamageSystem.activeFunctions.TRANSMISSION_INTERNAL_DRAG_EFFECT(dragVehicle, 1000)
local dragRuntime = M.getEffectRuntime(dragVehicle, "TRANSMISSION_INTERNAL_DRAG_EFFECT")
assertEqual(dragRuntime.active, true, "internal drag activates while transmission rotates")
assertEqual(dragRuntime.loadFactor, 0.35, "internal drag retains only a small light-load floor")
assertEqual(dragRuntime.speedFactor > 0.9, true, "internal drag reaches near-full strength at speed")
local highSpeedTarget = dragRuntime.targetTorqueLoss
local dragHeat = M.getTransmissionInternalDragHeat(dragVehicle, 100)
assertEqual(dragHeat > 0, true, "internal drag produces heat without applied engine load")
dragMotor.minRpm = 800
dragMotor.maxRpm = 2200
dragMotor.lastMotorRpm = 1600
dragMotor.motorRotSpeed = 1600 * math.pi / 30
dragMotor.peakMotorTorque = 1000
dragMotor.getTorqueCurveValue = function() return 1000 end
local forwardedPtoTorque = 0
M.controlVehicleOverwrite(
    dragVehicle,
    function(...)
        forwardedPtoTorque = select(11, ...)
        return forwardedPtoTorque
    end,
    1,
    10,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    5
)
assertEqual(forwardedPtoTorque > 5, true, "internal drag is forwarded as parasitic PTO torque")
assertEqual(dragRuntime.lostPowerHp > 0, true, "internal drag records lost power")
dragVehicle.getLastSpeed = function() return 9 end
dragVehicle.spec_AdvancedDamageSystem.activeFunctions.TRANSMISSION_INTERNAL_DRAG_EFFECT(dragVehicle, 1000)
assertEqual(dragRuntime.targetTorqueLoss < highSpeedTarget, true, "internal drag is governed primarily by speed")

local finalDriveDragEffect = M.EffectRegistry.FINAL_DRIVE_DRAG_EFFECT
local finalDriveInterruptionEffect = M.EffectRegistry.FINAL_DRIVE_TORQUE_INTERRUPTION_EFFECT
local finalDriveTransferEffect = M.EffectRegistry.FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT
assertEqual(
    finalDriveDragEffect.registryId,
    M.EffectRegistry.TRANSMISSION_INTERNAL_DRAG_EFFECT.registryId + 1,
    "final-drive effects append after existing effect IDs"
)
assertEqual(
    finalDriveInterruptionEffect.registryId,
    finalDriveDragEffect.registryId + 1,
    "final-drive interruption retains appended registry order"
)
assertEqual(
    finalDriveTransferEffect.registryId,
    finalDriveInterruptionEffect.registryId + 1,
    "final-drive transfer loss retains appended registry order"
)
assertEqual(
    finalDriveInterruptionEffect.aggregation,
    M.EFFECT_AGGREGATIONS.MINIMUM,
    "final-drive interruption uses the shortest active interval"
)

local finalDriveVehicle, finalDriveMotor = newVehicle(AdvancedDamageSystem.TRANSMISSION_TYPES.POWERSHIFT, 4, 3)
finalDriveVehicle.spec_AdvancedDamageSystem.debugEffects.DRIVE_AXLE_DRAG_EFFECT = { value = 1 }
finalDriveVehicle.spec_AdvancedDamageSystem.debugEffects.DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT = {
    value = 1, duration = 500, amplitude = 0.60
}
finalDriveVehicle.spec_AdvancedDamageSystem.debugEffects.FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT = { value = 1 }
for _, effectId in ipairs({
    "DRIVE_AXLE_DRAG_EFFECT",
    "DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT",
    "FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT"
}) do
    finalDriveVehicle.spec_AdvancedDamageSystem.effectRuntime[effectId] = ADS_Utils.deepCopy(
        M.EffectRegistry[effectId].runtimeDefaults
    )
end
finalDriveVehicle.getIsMotorStarted = function() return true end
finalDriveVehicle.getLastSpeed = function() return 28 end
finalDriveVehicle.getAccelerationAxis = function() return 1 end
finalDriveVehicle.getMotorLoadPercentage = function() return 1 end
finalDriveMotor.getMaximumForwardSpeed = function() return 10 end
finalDriveMotor.getMaximumBackwardSpeed = function() return 10 end
finalDriveMotor.gearRatio = 1
finalDriveMotor.lastAcceleratorPedal = 1
finalDriveMotor.differentialRotSpeed = 28 / 3.6
finalDriveMotor.minRpm, finalDriveMotor.maxRpm, finalDriveMotor.lastMotorRpm = 800, 2200, 1600
finalDriveMotor.motorRotSpeed, finalDriveMotor.peakMotorTorque = 1600 * math.pi / 30, 1000
finalDriveMotor.getTorqueCurveValue = function() return 1000 end
M.EffectRegistry.DRIVE_AXLE_DRAG_EFFECT.handler.apply(finalDriveVehicle, {}, {})
finalDriveVehicle.spec_AdvancedDamageSystem.activeFunctions.DRIVE_AXLE_DRAG_EFFECT(finalDriveVehicle, 10000)
local finalDriveDragRuntime = M.getEffectRuntime(finalDriveVehicle, "DRIVE_AXLE_DRAG_EFFECT")
assertEqual(finalDriveDragRuntime.appliedTorqueLoss <= 0.60, true, "final-drive drag never exceeds its 60 percent cap")
assertEqual(finalDriveDragRuntime.appliedTorqueLoss > 0.599, true, "final-drive drag reaches its cap at high final-drive speed")
assertEqual(M.getDriveAxleDragHeat(finalDriveVehicle, 100) > 0, true, "final-drive drag contributes modest heat")

M.EffectRegistry.DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT.handler.apply(
    finalDriveVehicle,
    {},
    M.EffectRegistry.DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT.handler
)
local savedRandom = math.random
math.random = function() return 0 end
finalDriveVehicle.spec_AdvancedDamageSystem.activeFunctions.DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT(finalDriveVehicle, 1)
math.random = savedRandom
local finalDriveInterruptionRuntime = M.getEffectRuntime(finalDriveVehicle, "DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT")
assertEqual(finalDriveInterruptionRuntime.active, true, "final-drive interruption starts only while moving under load")
assertEqual(finalDriveInterruptionRuntime.amplitude, 0.60, "final-drive interruption keeps fractional torque-cut amplitude")
finalDriveVehicle.spec_AdvancedDamageSystem.activeFunctions.DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT(finalDriveVehicle, 600)
assertEqual(finalDriveInterruptionRuntime.active, false, "final-drive interruption clears after its configured duration")
M.EffectRegistry.DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT.handler.remove(
    finalDriveVehicle,
    M.EffectRegistry.DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT.handler
)
assertEqual(finalDriveInterruptionRuntime.status, "IDLE", "removing final-drive interruption clears its runtime state")

M.EffectRegistry.FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT.handler.apply(finalDriveVehicle, {}, {})
finalDriveVehicle.spec_AdvancedDamageSystem.activeFunctions.FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT(finalDriveVehicle, 1)
local finalDriveTransferRuntime = M.getEffectRuntime(finalDriveVehicle, "FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT")
assertEqual(finalDriveTransferRuntime.appliedTorqueLoss, 1, "full final-drive transfer loss reaches no-drive")
local finalDriveForwardedTorque = 0
M.controlVehicleOverwrite(finalDriveVehicle, function(...)
    finalDriveForwardedTorque = select(11, ...)
    return finalDriveForwardedTorque
end, 1, 10, 1, 1, 1, 1, 1, 1, 1, 5)
assertEqual(finalDriveForwardedTorque >= 1005, true, "full final-drive transfer loss diverts all requested drive torque")
M.EffectRegistry.FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT.handler.remove(finalDriveVehicle)
assertEqual(finalDriveTransferRuntime.active, false, "removing final-drive transfer loss clears no-drive state")
M.EffectRegistry.DRIVE_AXLE_DRAG_EFFECT.handler.remove(finalDriveVehicle)
assertEqual(finalDriveDragRuntime.active, false, "removing final-drive drag clears heat and torque state")

local failureVehicle = newVehicle(AdvancedDamageSystem.TRANSMISSION_TYPES.POWERSHIFT, 4, 3)
failureVehicle.spec_AdvancedDamageSystem.debugEffects.GEAR_STAGE_UNAVAILABLE_EFFECT = nil
failureVehicle.spec_AdvancedDamageSystem.activeBreakdowns.POWERSHIFT_GEAR_SET_FAILURE = {
    componentId = "powershiftGearSet",
    breakdownProgress = 0.34
}
M.invalidateResolvedEffects(failureVehicle)
assertEqual(
    M.resolveEffect(failureVehicle, "GEAR_STAGE_UNAVAILABLE_EFFECT"),
    nil,
    "powershift gear failure has a soft gear-loss start"
)
failureVehicle.spec_AdvancedDamageSystem.activeBreakdowns.POWERSHIFT_GEAR_SET_FAILURE.breakdownProgress = 0.99
M.invalidateResolvedEffects(failureVehicle)
local nearTerminalGearLoss = M.resolveEffect(failureVehicle, "GEAR_STAGE_UNAVAILABLE_EFFECT")
assertEqual(nearTerminalGearLoss.value < 1, true, "powershift gear failure retains a ratio before terminal progress")
assertList(
    M.getUnavailableGearStages(4, nearTerminalGearLoss.value),
    { 2, 3, 4 },
    "near-terminal powershift failure does not force neutral"
)
failureVehicle.spec_AdvancedDamageSystem.activeBreakdowns.POWERSHIFT_GEAR_SET_FAILURE.breakdownProgress = 1.0
M.invalidateResolvedEffects(failureVehicle)
local terminalGearLoss = M.resolveEffect(failureVehicle, "GEAR_STAGE_UNAVAILABLE_EFFECT")
assertEqual(terminalGearLoss.value, 1.0, "powershift gear failure reaches full gear loss only at terminal progress")
assertList(M.getUnavailableGearStages(4, terminalGearLoss.value), { 1, 2, 3, 4 }, "terminal powershift failure forces neutral")

local automaticFailureVehicle = newVehicle(AdvancedDamageSystem.TRANSMISSION_TYPES.AUTOMATIC, 4, 3)
automaticFailureVehicle.spec_AdvancedDamageSystem.debugEffects.GEAR_STAGE_UNAVAILABLE_EFFECT = nil
automaticFailureVehicle.spec_AdvancedDamageSystem.activeBreakdowns.AUTOMATIC_GEAR_SET_FAILURE = {
    componentId = "automaticGearSet",
    breakdownProgress = 0.99
}
M.invalidateResolvedEffects(automaticFailureVehicle)
local automaticNearTerminalGearLoss = M.resolveEffect(automaticFailureVehicle, "GEAR_STAGE_UNAVAILABLE_EFFECT")
assertEqual(
    automaticNearTerminalGearLoss.value < 1,
    true,
    "near-terminal automatic gear failure retains a ratio"
)
assertList(
    M.getUnavailableGearStages(4, automaticNearTerminalGearLoss.value),
    { 2, 3, 4 },
    "near-terminal automatic failure does not force neutral"
)
automaticFailureVehicle.spec_AdvancedDamageSystem.activeBreakdowns.AUTOMATIC_GEAR_SET_FAILURE.breakdownProgress = 1.0
M.invalidateResolvedEffects(automaticFailureVehicle)
local automaticTerminalGearLoss = M.resolveEffect(automaticFailureVehicle, "GEAR_STAGE_UNAVAILABLE_EFFECT")
assertEqual(
    automaticTerminalGearLoss.value,
    1.0,
    "automatic gear failure reaches full gear loss only at terminal progress"
)
assertList(
    M.getUnavailableGearStages(4, automaticTerminalGearLoss.value),
    { 1, 2, 3, 4 },
    "terminal automatic failure blocks every stage"
)

print("ADS_GearStageUnavailableTest: PASS")

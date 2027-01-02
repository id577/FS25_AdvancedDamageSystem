-- Hired worker (vanilla helper, Courseplay, AutoDrive) on an ADS vehicle.
-- Overload/overheat control: PID on the cruise speed, specialization timer.
-- The work limit includes a cutter carried by a mounted harvester.
-- Optional shift rules, server only, both on by default:
--   self-service fills points below the threshold with the recommended grease
--   or chain oil (paid per gram or millilitre, free on contract vehicles),
--   tightens fasteners on implements and integrated mowing units,
--   blows out the removable air-filter clogging and the radiator with the
--   intakes (reversible-fan cycle when installed); one log record per day;
--   refusal stops the worker while a consumable violates the warranty and
--   leasing operating thresholds (ADS_Consumables.getMaintenanceCondition)
--   or self-service lacked the money for lubrication; contract vehicles are never
--   refused.
-- A shift is checked when it starts and every AI_WORKER.SHIFT_CHECK_INTERVAL_MS
-- of work in the distributed vehicle cycle (adsUpdate). AIJob shifts
-- (vanilla, Courseplay and the jobs AutoDrive hands over) start in the
-- wrapped AIJob:canStartWork, whose refusal message the engine shows when it
-- stops the job. AutoDrive has no AIJob: its shift starts on the first cycle
-- it is active and is stopped there like a breakdown stop.
-- Servicing is silent; insufficient funds are reported once per shift, the
-- refusal once per stop. Shift state is transient and never saved.
-- The runtime-state cycle stops active automation and its engine when gallery
-- pressure triggers a warning, independently of the shift rules.
-- Load the seeder's front hopper stop reasons on every peer for native AI jobs.
ADS_AIWorker = ADS_AIWorker or {}

local M = ADS_AIWorker
local frontHopperStopMessages = {}
local oilPressureStopMessage

-- ==========================================================
--                         HELPERS
-- ==========================================================

-- Tolerance above half-step integer rounding so rounded cruise-control
-- readbacks are not mistaken for manual player input (FS25 steps by 1 km/h).
local MANUAL_CRUISE_CHANGE_TOLERANCE = 0.55

local function createPidState()
    return {
        integral = 0,
        lastError = 0,
        filteredStress = 0,
        currentReduction = 0,
        baseCruiseSpeed = nil,
        applyTimer = 0,
        lastAppliedSpeed = nil,
        lastObservedCruiseSpeed = nil,
        smoothedTargetSpeed = nil,
        lastBaseSpeedLimit = nil,
        lastAppliedBaseSpeedLimit = nil,
        isImplementClamped = false
    }
end

local function createDebugState()
    return {
        stress = 0,
        filteredStress = 0,
        error = 0,
        integral = 0,
        derivative = 0,
        reduction = 0,
        targetSpeed = 0,
        appliedSpeed = 0,
        baseCruiseSpeed = 0,
        loadStress = 0,
        engineStress = 0,
        transStress = 0
    }
end

local function resetDebugState(debugState)
    debugState.stress = 0
    debugState.filteredStress = 0
    debugState.error = 0
    debugState.integral = 0
    debugState.derivative = 0
    debugState.reduction = 0
    debugState.targetSpeed = 0
    debugState.appliedSpeed = 0
    debugState.baseCruiseSpeed = 0
    debugState.loadStress = 0
    debugState.engineStress = 0
    debugState.transStress = 0
end

local function normalizeToUnit(value, startValue, fullValue)
    local denominator = math.max(fullValue - startValue, 0.0001)
    return math.clamp((value - startValue) / denominator, 0.0, 1.0)
end

local function getIsSoilSamplingActive(vehicle)
    local visited = {}

    local function visit(object)
        if object == nil or visited[object] then
            return false
        end
        visited[object] = true

        local soilSamplerSpec = object["spec_FS25_precisionFarming.soilSampler"]
        if soilSamplerSpec ~= nil and soilSamplerSpec.isSampling then
            return true
        end

        local attacherJoints = object.spec_attacherJoints
        local attachedImplements = attacherJoints ~= nil and attacherJoints.attachedImplements or nil
        if attachedImplements ~= nil then
            for _, implementData in pairs(attachedImplements) do
                if visit(implementData.object) then
                    return true
                end
            end
        end

        return false
    end

    return visit(vehicle)
end

-- ==========================================================
--                         STATE INITIALIZATION
-- ==========================================================

function M.initializeState(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return
    end

    spec.aiWorkerPid = createPidState()
    spec.debugData = spec.debugData or {}
    spec.debugData.aiWorker = createDebugState()
end

function M.ensureState(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return nil
    end

    if spec.aiWorkerPid == nil then
        spec.aiWorkerPid = createPidState()
    end

    spec.debugData = spec.debugData or {}
    if spec.debugData.aiWorker == nil then
        spec.debugData.aiWorker = createDebugState()
    end

    return spec.aiWorkerPid
end

-- ==========================================================
--                         STATE RESET
-- ==========================================================

function M.resetAiWorkerCruiseControlState(vehicle, restoreCruiseSpeed)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    local state = spec.aiWorkerPid
    if state == nil then
        return
    end

    if restoreCruiseSpeed ~= false
            and state.lastAppliedSpeed ~= nil
            and state.baseCruiseSpeed ~= nil
            and state.baseCruiseSpeed > 0 then
        local restoreSpeed = state.baseCruiseSpeed
        if vehicle.getCruiseControlMaxSpeed ~= nil then
            local maxCruiseSpeed = vehicle:getCruiseControlMaxSpeed()
            if maxCruiseSpeed ~= nil and maxCruiseSpeed > 0 then
                restoreSpeed = math.min(restoreSpeed, maxCruiseSpeed)
            end
        end
        vehicle:setCruiseControlMaxSpeed(restoreSpeed, nil)
    end

    state.integral = 0
    state.lastError = 0
    state.filteredStress = 0
    state.currentReduction = 0
    state.baseCruiseSpeed = nil
    state.applyTimer = 0
    state.lastAppliedSpeed = nil
    state.lastObservedCruiseSpeed = nil
    state.smoothedTargetSpeed = nil
    state.lastBaseSpeedLimit = nil
    state.lastAppliedBaseSpeedLimit = nil
    state.isImplementClamped = false

    if ADS_Config.DEBUG and spec.debugData and spec.debugData.aiWorker then
        resetDebugState(spec.debugData.aiWorker)
    end
end

-- ==========================================================
--                         SPEED LIMITS
-- ==========================================================

function M.getAiWorkerImplementSpeedLimit(vehicle)
    local speedLimit = math.huge
    local attacherJoints = vehicle.spec_attacherJoints
    local attachedImplements = attacherJoints ~= nil and attacherJoints.attachedImplements or nil

    if attachedImplements ~= nil and next(attachedImplements) ~= nil then
        for _, implementData in pairs(attachedImplements) do
            if implementData.object ~= nil then
                local implement = implementData.object
                local currentSpeedLimit = implement.speedLimit
                if currentSpeedLimit ~= nil and implement.getIsLowered ~= nil and implement:getIsLowered() then
                    speedLimit = math.min(speedLimit, currentSpeedLimit)
                end
            end
        end
    end

    return ADS_VehiclePerformance.getHarvestWorkSpeedLimit(vehicle, speedLimit, true)
end

-- ==========================================================
--                         PID CONTROL
-- ==========================================================

function M.updateAiWorkerCruiseControl(vehicle, dt)
    if not vehicle.isServer then
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    if vehicle.propertyState == 4 and not ADS_Config.AI_WORKER.CONTRACT_VEHICLE_PROTECTION then
        vehicle:resetAiWorkerCruiseControlState()
        return
    end

    local config = ADS_Config.AI_WORKER and ADS_Config.AI_WORKER.PID
    if config == nil then
        return
    end

    local state = M.ensureState(vehicle)

    if not vehicle:getIsAIActive() or not vehicle:getIsMotorStarted() then
        vehicle:resetAiWorkerCruiseControlState()
        return
    end

    if getIsSoilSamplingActive(vehicle) then
        vehicle:resetAiWorkerCruiseControlState(false)
        return
    end

    local cruiseSpeed = vehicle:getCruiseControlSpeed() or 0
    if cruiseSpeed <= 0 then
        vehicle:resetAiWorkerCruiseControlState()
        return
    end

    local dtMs = math.max(dt or ADS_Config.SPECIALIZATION.UPDATE_DELAY, 1)
    local dtSeconds = math.max(dtMs / 1000, 0.05)
    local motorLoad = math.max(spec.dynamicMotorLoad or vehicle:getMotorLoadPercentage() or 0, 0)
    local rawEngineTemperature = AdvancedDamageSystem.sanitizeNumber(
        spec.rawEngineTemperature or spec.engineTemperature,
        20,
        -80,
        160
    )
    local vehicleHaveCVT = AdvancedDamageSystem.hasCVTTransmission(vehicle)
    local rawTransmissionTemperature = vehicleHaveCVT
        and AdvancedDamageSystem.sanitizeNumber(
            spec.rawTransmissionTemperature or spec.transmissionTemperature,
            20,
            -80,
            180
        )
        or nil

    local loadStress = normalizeToUnit(motorLoad, config.LOAD_START, config.LOAD_FULL)
    local engineStress = normalizeToUnit(
        rawEngineTemperature,
        config.ENGINE_TEMP_START,
        config.ENGINE_TEMP_FULL
    )
    local transStress = rawTransmissionTemperature ~= nil
        and normalizeToUnit(
            rawTransmissionTemperature,
            config.TRANS_TEMP_START,
            config.TRANS_TEMP_FULL
        )
        or 0

    local stress = loadStress * config.WEIGHT_LOAD
        + engineStress * config.WEIGHT_ENGINE_TEMP
        + transStress * config.WEIGHT_TRANS_TEMP
    stress = math.clamp(stress, 0.0, 1.0)

    local filterTau = math.max(config.FILTER_TAU or 0.7, 0.05)
    local filterAlpha = dtSeconds / (filterTau + dtSeconds)
    state.filteredStress = state.filteredStress + (stress - state.filteredStress) * filterAlpha

    local error = state.filteredStress - config.TARGET_STRESS
    if math.abs(error) < config.DEADBAND then
        error = 0
    end

    local lastError = state.lastError or 0
    local derivative = (error - lastError) / math.max(dtSeconds, 0.001)
    local maxReduction = math.max(config.MAX_REDUCTION or 16, 0)
    local maxIntegral = math.max(config.MAX_INTEGRAL or 3, 0.001)
    local integrate = true

    if (state.currentReduction <= 0 and error < 0)
            or (state.currentReduction >= maxReduction and error > 0) then
        integrate = false
    end
    if integrate then
        state.integral = math.clamp(
            (state.integral or 0) + error * dtSeconds,
            -maxIntegral,
            maxIntegral
        )
    end

    local rateCommand = config.KP * error
        + config.KI * state.integral
        + config.KD * derivative
    local reductionRate = math.max(config.REDUCTION_RATE_DOWN or 8.0, 0.1)
    local recoveryRate = math.max(config.RECOVERY_RATE_UP or 2.5, 0.1)
    local previousReduction = state.currentReduction or 0
    rateCommand = math.clamp(rateCommand, -recoveryRate, reductionRate)
    state.currentReduction = math.clamp(
        state.currentReduction + rateCommand * dtSeconds,
        0,
        maxReduction
    )

    local emergency = rawEngineTemperature >= (config.EMERGENCY_ENGINE_TEMP or 112)
        or (
            rawTransmissionTemperature ~= nil
            and rawTransmissionTemperature >= (config.EMERGENCY_TRANS_TEMP or 112)
        )
    if emergency then
        state.currentReduction = maxReduction
        state.integral = math.max(state.integral, 0)
    end

    local minSpeed = math.max(config.MIN_SPEED or 5.0, 0)
    if state.baseCruiseSpeed == nil then
        state.baseCruiseSpeed = math.max(cruiseSpeed, minSpeed)
        state.lastObservedCruiseSpeed = cruiseSpeed
        state.smoothedTargetSpeed = cruiseSpeed
        state.lastBaseSpeedLimit = state.baseCruiseSpeed
        state.lastAppliedBaseSpeedLimit = nil
        state.isImplementClamped = false
    else
        local lastObserved = state.lastObservedCruiseSpeed or cruiseSpeed
        local externalDelta = cruiseSpeed - lastObserved
        if externalDelta > MANUAL_CRUISE_CHANGE_TOLERANCE then
            if state.isImplementClamped then
                if cruiseSpeed > state.baseCruiseSpeed then
                    state.baseCruiseSpeed = math.max(cruiseSpeed, minSpeed)
                    if previousReduction <= 0 then
                        state.isImplementClamped = false
                        state.smoothedTargetSpeed = cruiseSpeed
                        state.lastBaseSpeedLimit = nil
                        state.lastAppliedBaseSpeedLimit = nil
                    end
                end
            else
                state.baseCruiseSpeed = math.max(
                    state.baseCruiseSpeed + externalDelta,
                    cruiseSpeed,
                    minSpeed
                )
                state.smoothedTargetSpeed = cruiseSpeed
                state.lastBaseSpeedLimit = nil
                state.lastAppliedBaseSpeedLimit = nil
            end
            state.lastObservedCruiseSpeed = cruiseSpeed
        elseif externalDelta < -MANUAL_CRUISE_CHANGE_TOLERANCE then
            local estimatedBaseCruiseSpeed = math.max(cruiseSpeed + previousReduction, minSpeed)
            state.baseCruiseSpeed = math.min(state.baseCruiseSpeed, estimatedBaseCruiseSpeed)
            state.lastObservedCruiseSpeed = cruiseSpeed
            state.smoothedTargetSpeed = cruiseSpeed
            state.lastBaseSpeedLimit = nil
            if state.lastAppliedBaseSpeedLimit ~= nil then
                state.lastAppliedBaseSpeedLimit = math.min(
                    state.lastAppliedBaseSpeedLimit,
                    state.baseCruiseSpeed
                )
            end
        end
    end

    local implementSpeedLimit = vehicle:getAiWorkerImplementSpeedLimit()
    local hasImplementClampLimit = implementSpeedLimit ~= math.huge
        and implementSpeedLimit < state.baseCruiseSpeed

    if not hasImplementClampLimit then
        state.isImplementClamped = false
    elseif state.currentReduction > 0 then
        state.isImplementClamped = true
    end

    local baseSpeedLimit = state.baseCruiseSpeed
    if state.isImplementClamped then
        baseSpeedLimit = math.min(baseSpeedLimit, implementSpeedLimit)
    end

    local previousBaseSpeedLimit = state.lastBaseSpeedLimit or baseSpeedLimit
    local baseSpeedLimitIncrease = math.max(baseSpeedLimit - previousBaseSpeedLimit, 0)
    local currentTarget = state.smoothedTargetSpeed or cruiseSpeed

    if baseSpeedLimitIncrease > 0 then
        currentTarget = currentTarget + baseSpeedLimitIncrease
    elseif baseSpeedLimit < currentTarget then
        currentTarget = baseSpeedLimit
    end

    local rawTargetSpeed = math.max(minSpeed, baseSpeedLimit - state.currentReduction)
    local maxUpStep = recoveryRate * dtSeconds
    local maxDownStep = reductionRate * dtSeconds
    if rawTargetSpeed > currentTarget then
        currentTarget = math.min(rawTargetSpeed, currentTarget + maxUpStep)
    elseif rawTargetSpeed < currentTarget then
        currentTarget = math.max(rawTargetSpeed, currentTarget - maxDownStep)
    end

    state.smoothedTargetSpeed = currentTarget
    state.lastBaseSpeedLimit = baseSpeedLimit

    local targetSpeed = math.floor(currentTarget * 10 + 0.5) / 10

    state.applyTimer = (state.applyTimer or 0) + dtMs
    local applyInterval = math.max(config.APPLY_INTERVAL_MS or 180, 50)
    local minApplyDelta = math.max(config.MIN_APPLY_DELTA or 0.2, 0.01)
    local implementClampReleased = state.lastAppliedBaseSpeedLimit ~= nil
        and baseSpeedLimit > state.lastAppliedBaseSpeedLimit + minApplyDelta
        and math.abs(targetSpeed - cruiseSpeed) >= minApplyDelta
    local shouldApply = emergency or implementClampReleased

    if not shouldApply and state.applyTimer >= applyInterval then
        local lastAppliedSpeed = state.lastAppliedSpeed or cruiseSpeed
        if math.abs(targetSpeed - lastAppliedSpeed) >= minApplyDelta
                or math.abs(targetSpeed - cruiseSpeed) >= minApplyDelta then
            shouldApply = true
        end
    end

    if shouldApply then
        vehicle:setCruiseControlMaxSpeed(targetSpeed, nil)
        state.lastAppliedSpeed = targetSpeed
        state.lastObservedCruiseSpeed = vehicle:getCruiseControlSpeed() or targetSpeed
        state.lastAppliedBaseSpeedLimit = baseSpeedLimit
        state.applyTimer = 0
    end

    state.lastError = error

    if ADS_Config.DEBUG and spec.debugData and spec.debugData.aiWorker then
        local debugState = spec.debugData.aiWorker
        debugState.stress = stress
        debugState.filteredStress = state.filteredStress
        debugState.error = error
        debugState.integral = state.integral
        debugState.derivative = derivative
        debugState.reduction = state.currentReduction
        debugState.targetSpeed = targetSpeed
        debugState.appliedSpeed = state.lastAppliedSpeed or cruiseSpeed
        debugState.baseCruiseSpeed = state.baseCruiseSpeed or 0
        debugState.loadStress = loadStress
        debugState.engineStress = engineStress
        debugState.transStress = transStress
    end
end

-- ==========================================================
--                         SHIFT RULES
-- ==========================================================

M.AUTOMATION = {
    AI_JOB = "aiJob",
    AUTO_DRIVE = "autoDrive"
}

M.AI_MESSAGE_NAME = "ADS_ERROR_POOR_MAINTENANCE"
M.REFUSAL_TEXT_KEY = "ads_aiWorker_refusal_message"
M.MISSING_MONEY_TEXT_KEY = "ads_aiWorker_no_money_notification"

local OIL_PRESSURE_MESSAGE_NAME = "ADS_ERROR_LOW_ENGINE_OIL_PRESSURE"
local OIL_PRESSURE_NOTIFICATION_KEY = "ads_aiWorker_oil_pressure_stop_notification"

-- Contract (mission) vehicles: the property state the cruise control uses.
local CONTRACT_PROPERTY_STATE = 4

local LUBRICATION_ORDER = {
    "chassisLubrication",
    "hitchLubrication",
    "ptoLubrication",
    "loaderLubrication",
    "workUnitLubrication",
    "harvestDriveLubrication", "harvestProcessingLubrication", "harvestUnloadingLubrication"
}

-- A reversible-fan cycle that cannot start for these reasons is retried at
-- the next check; any other reason falls back to the manual blow-out.
local FAN_RETRY_REASONS = {
    engineStopped = true,
    active = true,
    coolingDown = true
}

-- ----------------------------------------------------------
--                         HELPERS
-- ----------------------------------------------------------

local function sanitize(value, fallback, minValue, maxValue)
    return AdvancedDamageSystem.sanitizeNumber(value, fallback, minValue, maxValue)
end

function M.isSelfServiceEnabled()
    local config = ADS_Config.AI_WORKER ~= nil and ADS_Config.AI_WORKER.SELF_SERVICE or nil
    return config ~= nil and config.ENABLED == true
end

function M.isRefusalEnabled()
    local config = ADS_Config.AI_WORKER ~= nil and ADS_Config.AI_WORKER.REFUSAL or nil
    return config ~= nil and config.ENABLED == true
end

local function areShiftRulesEnabled()
    return M.isSelfServiceEnabled() or M.isRefusalEnabled()
end

local function isContractVehicle(vehicle)
    return vehicle.propertyState == CONTRACT_PROPERTY_STATE
end

local function isAutoDriveActive(vehicle)
    local stateModule = vehicle.ad ~= nil and vehicle.ad.stateModule or nil
    return stateModule ~= nil and stateModule.isActive ~= nil and stateModule:isActive() == true
end

local function isAIJobActive(vehicle)
    return (vehicle.getIsAIActive ~= nil and vehicle:getIsAIActive() == true)
        or (vehicle.getIsCpActive ~= nil and vehicle:getIsCpActive() == true)
end

--- AutoDrive first: it is stopped through its own module, not as an AIJob.
function M.getActiveAutomation(vehicle)
    if vehicle == nil then return nil end
    if isAutoDriveActive(vehicle) then return M.AUTOMATION.AUTO_DRIVE end
    if vehicle.getIsAIActive ~= nil and vehicle:getIsAIActive() == true then
        return M.AUTOMATION.AI_JOB
    end
    return nil
end

local function isShiftVehicle(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or spec.consumables == nil or not vehicle.isServer then return false end
    if vehicle:getIsADSExcluded() or vehicle:isUnderService() then return false end
    return not (ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle))
        and not (ADS_RepairContracts ~= nil and ADS_RepairContracts.isWorkLocked(vehicle))
end

local function getFarmBalance(farmId)
    local farm = g_farmManager ~= nil and g_farmManager:getFarmById(farmId) or nil
    if farm == nil then return 0 end
    if farm.getBalance ~= nil then return tonumber(farm:getBalance()) or 0 end
    return tonumber(farm.money) or 0
end

local function notifyOwner(vehicle, textKey)
    if ADS_VehicleChangeStatusEvent == nil then return end
    local name = vehicle.getFullName ~= nil and vehicle:getFullName() or ""
    ADS_VehicleChangeStatusEvent.sendLocalized(vehicle, textKey, {name})
end

-- ----------------------------------------------------------
--                       SELF-SERVICE
-- ----------------------------------------------------------

local function isServiceableImplement(object)
    local spec = object ~= nil and object.spec_AdvancedDamageSystemImplement or nil
    if spec == nil or object.isDeleted == true or spec.isExcludedByPlayer == true then
        return false
    end
    if spec.implementCapabilities ~= nil and spec.implementCapabilities.header ~= nil
        and (ADS_Headers == nil or ADS_Headers.getCombine(object) == nil) then
        return false
    end
    if (object.getIsADSExcluded ~= nil and object:getIsADSExcluded())
        or (ADS_ImplementState ~= nil and ADS_ImplementState.isTractorFrontLoader ~= nil
            and ADS_ImplementState.isTractorFrontLoader(object)) then
        return false
    end
    if object.isUnderService ~= nil and object:isUnderService() then
        return false
    end
    return not (ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(object))
        and not (ADS_RepairContracts ~= nil and ADS_RepairContracts.isWorkLocked(object))
end

local function collectAttachedImplements(vehicle)
    local result, visited = {}, {}
    local function visit(object)
        if object == nil or visited[object] then
            return
        end
        visited[object] = true
        local attached = object.getAttachedImplements ~= nil and object:getAttachedImplements()
            or (object.spec_attacherJoints ~= nil and object.spec_attacherJoints.attachedImplements or nil)
        for _, implementData in pairs(attached or {}) do
            local child = implementData ~= nil and implementData.object or nil
            if child ~= nil then
                if isServiceableImplement(child) then
                    result[#result + 1] = child
                end
                visit(child)
            end
        end
    end
    visit(vehicle)
    return result
end

--- Fill points below the threshold to full, leaving unaffordable points alone.
local function lubricatePoints(vehicle, config, result)
    local threshold = sanitize(config.LUBRICATION_LEVEL, 0.80, 0, 1)
    local tractorIsContract = isContractVehicle(vehicle)
    local farmId = vehicle:getOwnerFarmId()
    local balance = tractorIsContract and math.huge or getFarmBalance(farmId)

    local function lubricateTarget(target, keys, isContract)
        local targetChanged = false
        for _, key in ipairs(keys) do
            local state = ADS_Consumables.getConsumableState(target, key)
            local level = state ~= nil and sanitize(state.level, 1, 0, 1) or 1
            if level < threshold and ADS_Consumables.isConsumableApplicable(target, key) then
                local isChain = key == "implementChainLubrication"
                local tier = ADS_Consumables.getRecommendedGreaseType(key, target)
                local amount, unitPrice
                if isChain then
                    amount = ADS_Consumables.getChainOilCapacityMl(target) * (1 - level)
                    unitPrice = isContract and 0 or ADS_Maintenance.getChainOilPricePerMl()
                else
                    amount = ADS_Consumables.getLubricationPointGrams(target, key) * (1 - level)
                    unitPrice = isContract and 0 or (ADS_Maintenance.getGreasePricePerGram(tier) or 0)
                end
                if not isContract and amount * unitPrice > balance then
                    result.missingMoney = true
                else
                    local used
                    if isChain then
                        used = ADS_Consumables.addChainOil(target, amount)
                    else
                        used = ADS_Consumables.addGrease(target, {key}, amount, tier)
                    end
                    if (used or 0) > 0 then
                        local price = used * unitPrice
                        balance = balance - price
                        ADS_Maintenance.recordWorkerService(target,
                            ADS_Maintenance.PROCEDURE_TYPES.LUBRICATE, key, tier, price)
                        result.changed = true
                        result.price = result.price + price
                        targetChanged = true
                    end
                end
            end
        end
        return targetChanged
    end

    lubricateTarget(vehicle, LUBRICATION_ORDER, tractorIsContract)
    local implementKeys = ADS_Consumables.IMPLEMENT_LUBRICATION_KEYS
        or {"implementJointLubrication", "implementBearingLubrication"}
    local fastenersKey = ADS_Consumables.IMPLEMENT_FASTENERS_KEY or "implementFasteners"
    local function serviceImplementParts(implement)
        local implChanged = lubricateTarget(implement, implementKeys, tractorIsContract or isContractVehicle(implement))
        local fastenersState = ADS_Consumables.getConsumableState(implement, fastenersKey)
        if fastenersState ~= nil
            and ADS_Consumables.isConsumableApplicable(implement, fastenersKey)
            and sanitize(fastenersState.level, 1, 0, 1) < threshold
            and ADS_Consumables.tightenFasteners ~= nil
            and ADS_Consumables.tightenFasteners(implement, fastenersKey, nil, {ignoreContract = true, deferDirty = true}) then
            ADS_Maintenance.recordWorkerService(
                implement,
                ADS_Maintenance.PROCEDURE_TYPES.TIGHTEN_FASTENERS,
                fastenersKey,
                nil,
                0
            )
            result.changed = true
            implChanged = true
        end
        return implChanged
    end
    -- The work unit was greased above. Its joints, optional chain and fasteners
    -- live on the same vehicle and share the final dirty flag in serviceVehicle.
    if ADS_Mowers ~= nil and ADS_Mowers.getProfile(vehicle) ~= nil then
        serviceImplementParts(vehicle)
    end
    for _, implement in ipairs(collectAttachedImplements(vehicle)) do
        if serviceImplementParts(implement) then
            ADS_Consumables.raiseDirty(implement)
        end
    end
    -- One charge per check, shown as a money change like other running costs.
    if result.price > 0 then
        g_currentMission:addMoney(-result.price, farmId, MoneyType.VEHICLE_RUNNING_COSTS, true, true)
    end
end

--- Blows out the removable air-filter clogging, then the radiator and the
--- intakes: by a reversible-fan cycle when installed, otherwise by hand.
local function blowOut(vehicle, config, result)
    local spec = vehicle.spec_AdvancedDamageSystem
    if ADS_Consumables.getRemovableAirFilterClogging(vehicle) > sanitize(config.AIR_FILTER_CLOGGING, 0.30, 0, 1)
        and ADS_Consumables.blowOutInstalledAirFilter(vehicle) > 0 then
        ADS_Maintenance.recordWorkerService(vehicle,
            ADS_Maintenance.BLOW_OUT_LOG_PROCEDURE_TYPE, "airFilter", nil, 0)
        result.changed = true
    end

    if not AdvancedDamageSystem.getVehicleCapability(vehicle, "requiresBlowOut") then return end
    local clogging = math.max(sanitize(spec.radiatorClogging, 0, 0, 1), sanitize(spec.airIntakeClogging, 0, 0, 1))
    if clogging <= sanitize(config.RADIATOR_CLOGGING, 0.30, 0, 1) then return end

    local cleaned = false
    if ADS_Consumables.hasReversibleFan(vehicle) then
        local started, reason = ADS_Consumables.startRadiatorFanReversal(vehicle)
        if not started and FAN_RETRY_REASONS[reason] then return end
        cleaned = started == true
    end
    if not cleaned then
        cleaned = ADS_Consumables.blowOutRadiatorAndAirIntake(vehicle) > 0
    end
    if cleaned then
        ADS_Maintenance.recordWorkerService(vehicle,
            ADS_Maintenance.BLOW_OUT_LOG_PROCEDURE_TYPE, "radiator", nil, 0)
        result.changed = true
    end
end

--- Server: services the vehicle by the self-service rules, regardless of
--- whether the setting is on (console and shift checks decide that).
--- Returns {changed, missingMoney, price}.
function M.serviceVehicle(vehicle)
    local result = {changed = false, missingMoney = false, price = 0}
    if not isShiftVehicle(vehicle) then return result end
    local config = ADS_Config.AI_WORKER.SELF_SERVICE or {}
    lubricatePoints(vehicle, config, result)
    blowOut(vehicle, config, result)
    if result.changed then
        ADS_Consumables.raiseDirty(vehicle)
    end
    return result
end

-- ----------------------------------------------------------
--                         REFUSAL
-- ----------------------------------------------------------

local function checkRefusal(reasons, target, key)
    local condition = ADS_Consumables.getMaintenanceCondition(target, key, true)
    if condition ~= nil and condition.severity > 0 then
        reasons[#reasons + 1] = {key = key, operation = condition.operation, severity = condition.severity}
    end
end

--- Consumables that violate the warranty and leasing operating thresholds,
--- sorted by key: {key, operation, severity}. Empty for contract vehicles.
function M.getRefusalReasons(vehicle)
    local reasons = {}
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil or isContractVehicle(vehicle) then
        return reasons
    end
    for key in pairs(ADS_Consumables.REPLACEABLE_KEYS) do
        checkRefusal(reasons, vehicle, key)
    end
    -- All lubrication points are already replaceable. Fasteners are tightened.
    if ADS_Mowers ~= nil and ADS_Mowers.getProfile(vehicle) ~= nil then
        checkRefusal(reasons, vehicle, ADS_Consumables.IMPLEMENT_FASTENERS_KEY)
    end
    local implementKeys = ADS_Consumables.IMPLEMENT_CONSUMABLE_KEYS
        or ADS_Consumables.IMPLEMENT_LUBRICATION_KEYS
        or {"implementJointLubrication", "implementBearingLubrication", "implementFasteners"}
    for _, implement in ipairs(collectAttachedImplements(vehicle)) do
        if not isContractVehicle(implement) then
            for _, key in ipairs(implementKeys) do
                checkRefusal(reasons, implement, key)
            end
        end
    end
    table.sort(reasons, function(a, b) return a.key < b.key end)
    return reasons
end

local function stopAutoDriveWithError(vehicle, textKey)
    if not isAutoDriveActive(vehicle) or vehicle.stopAutoDrive == nil then return false end
    vehicle.ad.isStoppingWithError = true
    if vehicle.ad.stateModule.setLoopsDone ~= nil then
        vehicle.ad.stateModule:setLoopsDone(0)
    end
    vehicle:stopAutoDrive()
    notifyOwner(vehicle, textKey)
    return true
end

--- Stops AutoDrive with the refusal notification and an AIJob with the native
--- refusal message.
function M.stopAutomation(vehicle)
    local stopped = stopAutoDriveWithError(vehicle, M.REFUSAL_TEXT_KEY)
    if vehicle.getIsAIActive ~= nil and vehicle:getIsAIActive() and vehicle.stopCurrentAIJob ~= nil
        and ADS_AIMessageErrorPoorMaintenance ~= nil then
        vehicle:stopCurrentAIJob(ADS_AIMessageErrorPoorMaintenance.new())
        stopped = true
    end
    return stopped
end

-- ----------------------------------------------------------
--                   LOW OIL PRESSURE STOP
-- ----------------------------------------------------------

function M.isOilPressureAutomationActive(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    return spec ~= nil and (spec.aiWorkerOilPressureStopping == true
        or isAutoDriveActive(vehicle) or isAIJobActive(vehicle))
end

local function isMotorRunning(vehicle)
    return vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() == true
end

--- Server, after the runtime pressure state has been updated. Latch the stop
--- before releasing the driver: job stop callbacks can drop the active flag
--- while the engine still runs.
function M.syncOilPressureStop(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or not vehicle.isServer or vehicle.stopMotor == nil then return false end

    if not spec.aiWorkerOilPressureStopping then
        if not ADS_VehiclePerformance.getOilPressureWarning(spec) or not isMotorRunning(vehicle)
            or not M.isOilPressureAutomationActive(vehicle) then
            return false
        end
        spec.aiWorkerOilPressureStopping = true

        stopAutoDriveWithError(vehicle, OIL_PRESSURE_NOTIFICATION_KEY)
        if isAIJobActive(vehicle) and vehicle.stopCurrentAIJob ~= nil then
            local message = oilPressureStopMessage ~= nil and oilPressureStopMessage.new()
                or (AIMessageErrorVehicleBroken ~= nil and AIMessageErrorVehicleBroken.new() or nil)
            vehicle:stopCurrentAIJob(message)
        end
    end

    if isMotorRunning(vehicle) then vehicle:stopMotor() end
    if not isMotorRunning(vehicle) then spec.aiWorkerOilPressureStopping = nil end
    return true
end

-- ----------------------------------------------------------
--                          SHIFT
-- ----------------------------------------------------------

local function createShiftState(automation)
    return {automation = automation, checkTimer = 0, missingMoneyNotified = false, refused = false}
end

--- One check: self-service first, then the refusal. Returns true when the
--- worker must stop.
local function runShiftCheck(vehicle, shift)
    local missingMoney = false
    if M.isSelfServiceEnabled() then
        missingMoney = M.serviceVehicle(vehicle).missingMoney
        if missingMoney and not shift.missingMoneyNotified then
            shift.missingMoneyNotified = true
            notifyOwner(vehicle, M.MISSING_MONEY_TEXT_KEY)
        end
    end
    if not M.isRefusalEnabled() or isContractVehicle(vehicle) then return false end
    return missingMoney or #M.getRefusalReasons(vehicle) > 0
end

--- Server: start check of a shift. An AIJob start keeps the shift the
--- vehicle cycle may already have opened for this run; a refused one is new.
local function startShift(vehicle, automation)
    local spec = vehicle.spec_AdvancedDamageSystem
    local shift = spec.aiWorkerShift
    if shift == nil or shift.refused then
        shift = createShiftState(automation)
        spec.aiWorkerShift = shift
    end
    shift.checkTimer = 0
    shift.refused = runShiftCheck(vehicle, shift)
    return shift.refused
end

--- Server, wrapped AIJob:canStartWork: returns the refusal message, or nil.
function M.onJobStartWork(job)
    if not areShiftRulesEnabled() then return nil end
    local parameter = job ~= nil and job.vehicleParameter or nil
    local vehicle = parameter ~= nil and parameter.getVehicle ~= nil and parameter:getVehicle() or nil
    if not isShiftVehicle(vehicle) then return nil end
    if startShift(vehicle, M.AUTOMATION.AI_JOB) and ADS_AIMessageErrorPoorMaintenance ~= nil then
        return ADS_AIMessageErrorPoorMaintenance.new()
    end
    return nil
end

--- Server, distributed vehicle cycle. An AIJob shift is opened without a
--- start check (canStartWork owns it); AutoDrive is checked at once.
function M.updateShift(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or not vehicle.isServer then return end
    local automation = areShiftRulesEnabled() and M.getActiveAutomation(vehicle) or nil
    if automation == nil or not isShiftVehicle(vehicle) then
        spec.aiWorkerShift = nil
        return
    end

    local shift = spec.aiWorkerShift
    if shift == nil then
        if automation == M.AUTOMATION.AI_JOB then
            spec.aiWorkerShift = createShiftState(automation)
        elseif startShift(vehicle, automation) then
            M.stopAutomation(vehicle)
        end
        return
    end
    -- A refused shift waits for the stop to take effect.
    if shift.refused then return end

    local interval = math.max(sanitize(ADS_Config.AI_WORKER.SHIFT_CHECK_INTERVAL_MS, 5000, 0), 250)
    shift.checkTimer = shift.checkTimer + sanitize(dt, 0, 0)
    if shift.checkTimer < interval then return end
    shift.checkTimer = shift.checkTimer % interval
    shift.refused = runShiftCheck(vehicle, shift)
    if shift.refused then
        M.stopAutomation(vehicle)
    end
end

-- ----------------------------------------------------------
--                       MISSION HOOKS
-- ----------------------------------------------------------

local wrappedJobClasses = {}
local canStartWorkWrappers = {}

--- Wraps a job class's own canStartWork once. Vanilla jobs inherit AIJob's
--- through metatables; Courseplay classes hold shallow copies of it.
local function wrapCanStartWork(classObject)
    if type(classObject) ~= "table" or wrappedJobClasses[classObject] then return end
    local original = rawget(classObject, "canStartWork")
    if type(original) ~= "function" or canStartWorkWrappers[original] then return end
    local wrapper = function(job, ...)
        local canStart, aiMessage = original(job, ...)
        if not canStart then return canStart, aiMessage end
        local refusal = M.onJobStartWork(job)
        if refusal ~= nil then return false, refusal end
        return canStart, aiMessage
    end
    canStartWorkWrappers[wrapper] = true
    wrappedJobClasses[classObject] = true
    classObject.canStartWork = wrapper
end

--- Mission start, server and clients (after mods registered their job types
--- in loadMap): the refusal message must exist on every peer, its index
--- travels with the job stop event.
function M.installMissionHooks()
    local mission = g_currentMission
    if mission == nil then return end
    if AIJob ~= nil then wrapCanStartWork(AIJob) end
    local jobTypeManager = mission.aiJobTypeManager
    for _, jobType in ipairs(jobTypeManager ~= nil and jobTypeManager.jobTypes or {}) do
        wrapCanStartWork(jobType.classObject)
    end
    local messageManager = mission.aiMessageManager
    if messageManager ~= nil and ADS_AIMessageErrorPoorMaintenance ~= nil
        and (messageManager.nameToIndex == nil or messageManager.nameToIndex[M.AI_MESSAGE_NAME] == nil) then
        messageManager:registerMessage(M.AI_MESSAGE_NAME, ADS_AIMessageErrorPoorMaintenance)
    end
    if messageManager ~= nil then
        for _, entry in ipairs(frontHopperStopMessages) do
            if messageManager.nameToIndex == nil or messageManager.nameToIndex[entry.name] == nil then
                messageManager:registerMessage(entry.name, entry.class)
            end
        end
        if oilPressureStopMessage ~= nil
            and (messageManager.nameToIndex == nil or messageManager.nameToIndex[OIL_PRESSURE_MESSAGE_NAME] == nil) then
            messageManager:registerMessage(OIL_PRESSURE_MESSAGE_NAME, oilPressureStopMessage)
        end
    end
end

-- ==========================================================
--                         REGISTRATION
-- ==========================================================

-- ----------------------------------------------------------
--                         VEHICLE FUNCTIONS
-- ----------------------------------------------------------

function M.registerFunctions(vehicleType)
    SpecializationUtil.registerFunction(
        vehicleType,
        "resetAiWorkerCruiseControlState",
        M.resetAiWorkerCruiseControlState
    )
    SpecializationUtil.registerFunction(
        vehicleType,
        "getAiWorkerImplementSpeedLimit",
        M.getAiWorkerImplementSpeedLimit
    )
    SpecializationUtil.registerFunction(
        vehicleType,
        "updateAiWorkerCruiseControl",
        M.updateAiWorkerCruiseControl
    )
end

-- ----------------------------------------------------------
--                         COMPATIBILITY ALIASES
-- ----------------------------------------------------------

function M.installCompatibilityAliases()
    AdvancedDamageSystem.resetAiWorkerCruiseControlState = M.resetAiWorkerCruiseControlState
    AdvancedDamageSystem.getAiWorkerImplementSpeedLimit = M.getAiWorkerImplementSpeedLimit
    AdvancedDamageSystem.updateAiWorkerCruiseControl = M.updateAiWorkerCruiseControl
end

-- ==========================================================
--                    AI STOP MESSAGES
-- ==========================================================

-- Stop reason of a refused AIJob shift. The engine formats the text with the
-- helper name and shows it to the farm that started the job.
if AIMessage ~= nil then
    ADS_AIMessageErrorPoorMaintenance = ADS_AIMessageErrorPoorMaintenance or {}
    local ADS_AIMessageErrorPoorMaintenance_mt = Class(ADS_AIMessageErrorPoorMaintenance, AIMessage)

    function ADS_AIMessageErrorPoorMaintenance.new(customMt)
        return AIMessage.new(customMt or ADS_AIMessageErrorPoorMaintenance_mt)
    end

    function ADS_AIMessageErrorPoorMaintenance:getI18NText()
        return g_i18n:getText(ADS_AIWorker.REFUSAL_TEXT_KEY)
    end

    local function createStopMessage(textKey)
        local message = {}
        local messageMt = Class(message, AIMessage)
        function message.new()
            return AIMessage.new(messageMt)
        end
        function message:getI18NText()
            return g_i18n:getText(textKey)
        end
        return message
    end

    frontHopperStopMessages = {
        {name = "ADS_ERROR_FRONT_HOPPER_SEED_DELIVERY", class = createStopMessage("ads_ai_front_hopper_seed_delivery_failed")},
        {name = "ADS_ERROR_FRONT_HOPPER_FERTILIZER_DELIVERY",
            class = createStopMessage("ads_ai_front_hopper_fertilizer_delivery_failed")}
    }
    oilPressureStopMessage = createStopMessage("ads_aiWorker_oil_pressure_stop_message")
end

function M.createFrontHopperStopMessage(isFertilizer)
    local entry = frontHopperStopMessages[isFertilizer and 2 or 1]
    return entry ~= nil and entry.class.new() or nil
end

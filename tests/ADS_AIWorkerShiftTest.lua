-- Hired-worker shift rules: self-service payment and silence, the missing-money
-- notification, refusal on the shared operating thresholds, contract vehicles,
-- reversible-fan fallback, AIJob start hooks and the AutoDrive stop.
-- Run with Lua 5.1: dofile("tests/ADS_AIWorkerShiftTest.lua")

local assertions = 0
local function check(value, message)
    assertions = assertions + 1
    assert(value, message)
end
local function near(actual, expected, message)
    check(math.abs((actual or 0) - expected) < 1e-6,
        string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

function Class(class, base)
    local mt = {__index = class}
    if base ~= nil then setmetatable(class, {__index = base}) end
    return mt
end
AIMessage = {}
function AIMessage.new(customMt) return setmetatable({}, customMt) end

g_i18n = {getText = function(_, key) return key end}
MoneyType = {VEHICLE_RUNNING_COSTS = "running"}

AdvancedDamageSystem = {
    sanitizeNumber = function(value, fallback, minValue, maxValue)
        value = tonumber(value)
        if value == nil or value ~= value then value = fallback end
        if minValue ~= nil then value = math.max(value, minValue) end
        if maxValue ~= nil then value = math.min(value, maxValue) end
        return value
    end,
    getVehicleCapability = function(vehicle, name)
        return vehicle.capabilities[name] == true
    end
}

dofile("scripts/ADS_Config.lua")
check(ADS_Config.AI_WORKER.SELF_SERVICE.ENABLED == true and ADS_Config.AI_WORKER.REFUSAL.ENABLED == true,
    "both shift rules are on by default")
ADS_Config.AI_WORKER.SELF_SERVICE.ENABLED = false
ADS_Config.AI_WORKER.REFUSAL.ENABLED = false

-- ----------------------------------------------------------
--                         STUBS
-- ----------------------------------------------------------

local logLines, notifications, payments = {}, {}, {}
local farmBalance = 1000
local violations = {}
local fanResult = {false, "notInstalled"}

g_farmManager = {getFarmById = function() return {getBalance = function() return farmBalance end} end}
g_currentMission = {
    addMoney = function(_, amount, farmId, moneyType)
        payments[#payments + 1] = {amount = amount, farmId = farmId, moneyType = moneyType}
        farmBalance = farmBalance + amount
    end
}

ADS_VehicleChangeStatusEvent = {sendLocalized = function(_, key) notifications[#notifications + 1] = key end}

ADS_Maintenance = {
    PROCEDURE_TYPES = {LUBRICATE = "lubricate"},
    BLOW_OUT_LOG_PROCEDURE_TYPE = "blowOut",
    getGreasePricePerGram = function() return 0.05 end,
    recordWorkerService = function(_, procedureType, targetId, tier, price)
        logLines[#logLines + 1] = {procedureType = procedureType, targetId = targetId, tier = tier, price = price}
    end
}

ADS_Consumables = {
    LUBRICATION_KEYS = {chassisLubrication = true, hitchLubrication = true},
    REPLACEABLE_KEYS = {motorOil = true, chassisLubrication = true, hitchLubrication = true},
    getConsumableState = function(vehicle, key) return vehicle.spec_AdvancedDamageSystem.consumables[key] end,
    isConsumableApplicable = function(vehicle, key) return vehicle.spec_AdvancedDamageSystem.consumables[key] ~= nil end,
    getRecommendedGreaseType = function() return "ORIGINAL" end,
    getLubricationPointGrams = function() return 40 end,
    addGrease = function(vehicle, keys, grams)
        local state = vehicle.spec_AdvancedDamageSystem.consumables[keys[1]]
        local added = math.min(grams / 40, 1 - state.level)
        state.level = state.level + added
        return added * 40
    end,
    getRemovableAirFilterClogging = function(vehicle)
        local filter = vehicle.spec_AdvancedDamageSystem.consumables.airFilter
        return filter.clogging - filter.permanentClogging
    end,
    blowOutInstalledAirFilter = function(vehicle)
        local filter = vehicle.spec_AdvancedDamageSystem.consumables.airFilter
        local removed = filter.clogging - filter.permanentClogging
        filter.clogging = filter.permanentClogging
        return removed
    end,
    hasReversibleFan = function(vehicle) return vehicle.hasFan == true end,
    startRadiatorFanReversal = function() return fanResult[1], fanResult[2] end,
    blowOutRadiatorAndAirIntake = function(vehicle)
        local spec = vehicle.spec_AdvancedDamageSystem
        local removed = math.max(spec.radiatorClogging, spec.airIntakeClogging)
        spec.radiatorClogging, spec.airIntakeClogging = 0, 0
        return removed
    end,
    raiseDirty = function() end,
    getMaintenanceCondition = function(_, key)
        return {severity = violations[key] or 0, operation = "replace"}
    end
}

dofile("scripts/core/ADS_AIWorker.lua")

local function createVehicle()
    local vehicle = {
        isServer = true, ai = false, propertyState = 1, capabilities = {requiresBlowOut = true},
        getIsADSExcluded = function() return false end,
        isUnderService = function() return false end,
        getOwnerFarmId = function() return 1 end,
        getFullName = function() return "Tractor" end,
        getIsAIActive = function(self) return self.ai end,
        stopCurrentAIJob = function(self, message) self.stopMessage = message; self.ai = false end,
        spec_AdvancedDamageSystem = {
            radiatorClogging = 0.5, airIntakeClogging = 0.2,
            consumables = {
                chassisLubrication = {level = 0.5},
                hitchLubrication = {level = 0.9},
                motorOil = {level = 1, quality = 1},
                airFilter = {clogging = 0.6, permanentClogging = 0.2}
            }
        }
    }
    return vehicle
end

local function reset()
    logLines, notifications, payments, violations = {}, {}, {}, {}
    farmBalance = 1000
    fanResult = {false, "notInstalled"}
end

-- ----------------------------------------------------------
--                         CASES
-- ----------------------------------------------------------

-- Both rules off: the start hook neither services nor refuses.
reset()
local vehicle = createVehicle()
local job = {vehicleParameter = {getVehicle = function() return vehicle end}}
check(ADS_AIWorker.onJobStartWork(job) == nil, "disabled rules never refuse")
near(vehicle.spec_AdvancedDamageSystem.consumables.chassisLubrication.level, 0.5, "disabled rules never grease")

-- Self-service: only the point below the threshold, paid per gram, logged,
-- silent; filter down to its permanent clogging; radiator by hand.
ADS_Config.AI_WORKER.SELF_SERVICE.ENABLED = true
check(ADS_AIWorker.onJobStartWork(job) == nil, "self-service alone never refuses")
near(vehicle.spec_AdvancedDamageSystem.consumables.chassisLubrication.level, 1, "low point greased to full")
near(vehicle.spec_AdvancedDamageSystem.consumables.hitchLubrication.level, 0.9, "point above the threshold untouched")
check(#payments == 1, "one payment for one greased point")
near(payments[1].amount, -20 * 0.05, "price is the used grams at the price per gram")
check(payments[1].moneyType == "running", "paid as running costs")
near(vehicle.spec_AdvancedDamageSystem.consumables.airFilter.clogging, 0.2, "filter keeps its permanent clogging")
near(vehicle.spec_AdvancedDamageSystem.radiatorClogging, 0, "radiator blown by hand without a fan")
check(#logLines == 3, "grease, filter and radiator are logged")
check(#notifications == 0, "successful servicing is silent")

-- A fan cycle that has to wait is retried, never replaced by a manual blow-out.
reset()
vehicle = createVehicle()
vehicle.hasFan = true
fanResult = {false, "coolingDown"}
ADS_AIWorker.serviceVehicle(vehicle)
near(vehicle.spec_AdvancedDamageSystem.radiatorClogging, 0.5, "cooling fan waits for the next check")
fanResult = {false, "fanBroken"}
ADS_AIWorker.serviceVehicle(vehicle)
near(vehicle.spec_AdvancedDamageSystem.radiatorClogging, 0, "a broken fan falls back to the manual blow-out")

-- Missing money with refusal off: one notification per shift, work goes on.
reset()
vehicle = createVehicle()
farmBalance = 0
job = {vehicleParameter = {getVehicle = function() return vehicle end}}
check(ADS_AIWorker.onJobStartWork(job) == nil, "missing money alone does not refuse")
vehicle.ai = true
ADS_AIWorker.updateShift(vehicle, ADS_Config.AI_WORKER.SHIFT_CHECK_INTERVAL_MS)
check(#notifications == 1 and notifications[1] == ADS_AIWorker.MISSING_MONEY_TEXT_KEY,
    "missing money is notified once per shift")
check(vehicle.stopMessage == nil, "the worker keeps working without the refusal")
near(vehicle.spec_AdvancedDamageSystem.consumables.chassisLubrication.level, 0.5, "unpaid point stays")

-- Missing money with refusal on: the start is refused.
ADS_Config.AI_WORKER.REFUSAL.ENABLED = true
vehicle.ai = false
ADS_AIWorker.updateShift(vehicle, 0)
check(vehicle.spec_AdvancedDamageSystem.aiWorkerShift == nil, "an inactive cycle closes the shift")
check(ADS_AIWorker.onJobStartWork(job) ~= nil, "missing money refuses with the refusal on")

-- Operating-threshold violation: refused; mid-shift it stops the AIJob.
reset()
vehicle = createVehicle()
job = {vehicleParameter = {getVehicle = function() return vehicle end}}
violations.motorOil = 0.3
local message = ADS_AIWorker.onJobStartWork(job)
check(message ~= nil and message:getI18NText() == ADS_AIWorker.REFUSAL_TEXT_KEY, "violation refuses the start")
violations = {}
check(ADS_AIWorker.onJobStartWork(job) == nil, "a serviced vehicle starts")
vehicle.ai = true
ADS_AIWorker.updateShift(vehicle, 0)
violations.motorOil = 0.3
ADS_AIWorker.updateShift(vehicle, ADS_Config.AI_WORKER.SHIFT_CHECK_INTERVAL_MS)
check(vehicle.stopMessage ~= nil, "a violation during work stops the job")

-- Contract vehicles: serviced free of charge, never refused.
reset()
vehicle = createVehicle()
vehicle.propertyState = 4
farmBalance = 0
violations.motorOil = 1
job = {vehicleParameter = {getVehicle = function() return vehicle end}}
check(ADS_AIWorker.onJobStartWork(job) == nil, "contract vehicles are never refused")
check(#payments == 0, "contract vehicles are serviced free of charge")
near(vehicle.spec_AdvancedDamageSystem.consumables.chassisLubrication.level, 1, "contract vehicle greased")

-- AutoDrive: checked on its first active cycle and stopped as an error stop.
reset()
vehicle = createVehicle()
violations.motorOil = 0.3
local autoDriveActive = true
vehicle.ad = {stateModule = {
    isActive = function() return autoDriveActive end,
    setLoopsDone = function() end
}}
vehicle.stopAutoDrive = function() autoDriveActive = false end
ADS_AIWorker.updateShift(vehicle, 250)
check(not autoDriveActive and vehicle.ad.isStoppingWithError == true, "AutoDrive refused and stopped")
check(#notifications == 1 and notifications[1] == ADS_AIWorker.REFUSAL_TEXT_KEY, "AutoDrive refusal is notified once")

-- Job hooks: AIJob and copied (Courseplay-style) classes are wrapped once,
-- inheriting vanilla classes use AIJob's wrapper.
reset()
local function originalCanStartWork() return true, nil end
AIJob = {canStartWork = originalCanStartWork}
local vanillaJob = setmetatable({}, {__index = AIJob})
local copiedJob = {canStartWork = originalCanStartWork}
g_currentMission.aiJobTypeManager = {jobTypes = {{classObject = vanillaJob}, {classObject = copiedJob}}}
local registered = {}
g_currentMission.aiMessageManager = {nameToIndex = {}, registerMessage = function(self, name)
    registered[#registered + 1] = name
    self.nameToIndex[name] = #registered
end}
ADS_AIWorker.installMissionHooks()
ADS_AIWorker.installMissionHooks()
check(AIJob.canStartWork ~= originalCanStartWork, "AIJob is wrapped")
check(rawget(vanillaJob, "canStartWork") == nil, "inheriting classes keep AIJob's wrapper")
check(copiedJob.canStartWork ~= originalCanStartWork and copiedJob.canStartWork ~= AIJob.canStartWork,
    "copied classes get their own wrapper")
check(#registered == 1, "the refusal message is registered once")
vehicle = createVehicle()
violations.motorOil = 0.3
local canStart, refusal = copiedJob.canStartWork({vehicleParameter = {getVehicle = function() return vehicle end}})
check(canStart == false and refusal ~= nil, "a wrapped copied class refuses")

print(string.format("ADS_AIWorkerShiftTest: %d assertions passed", assertions))

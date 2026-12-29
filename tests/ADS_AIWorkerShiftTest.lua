-- Hired-worker shift rules: self-service payment and silence, the missing-money
-- notification, refusal on the shared operating thresholds, contract vehicles,
-- reversible-fan fallback, AIJob start hooks and automatic oil-pressure stops.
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

-- Split harvest points use the target machine's grade. Only depleted
-- groups are paid for, and the hidden common work unit is never serviced.
do
    reset()
    vehicle = createVehicle()
    local c = vehicle.spec_AdvancedDamageSystem.consumables
    c.chassisLubrication.level = 1
    c.workUnitLubrication = {level = 0}
    c.harvestDriveLubrication = {level = 0.6}
    c.harvestProcessingLubrication = {level = 0.8}
    c.harvestUnloadingLubrication = {level = 0.4}
    local applicable, recommended = ADS_Consumables.isConsumableApplicable, ADS_Consumables.getRecommendedGreaseType
    ADS_Consumables.isConsumableApplicable = function(target, key)
        return key ~= "workUnitLubrication" and applicable(target, key)
    end
    ADS_Consumables.getRecommendedGreaseType = function(key, target)
        check(target == vehicle, "worker requests machine-specific grease")
        return key == "harvestDriveLubrication" and "PREMIUM" or "LIZARD"
    end
    ADS_AIWorker.onJobStartWork(job)
    near(c.workUnitLubrication.level, 0, "legacy grease untouched")
    near(c.harvestDriveLubrication.level, 1, "worker greases drive")
    near(c.harvestProcessingLubrication.level, 0.8, "threshold is exclusive")
    near(c.harvestUnloadingLubrication.level, 1, "worker greases outlet")
    check(logLines[1].tier == "PREMIUM" and logLines[2].tier == "LIZARD", "separate grades logged")
    near(payments[1].amount, -40 * 0.05, "worker only charges for topped-up grams")
    ADS_Consumables.isConsumableApplicable, ADS_Consumables.getRecommendedGreaseType = applicable, recommended
end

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
check(#registered == 4 and registered[1] == ADS_AIWorker.AI_MESSAGE_NAME
    and registered[2] == "ADS_ERROR_FRONT_HOPPER_SEED_DELIVERY"
    and registered[3] == "ADS_ERROR_FRONT_HOPPER_FERTILIZER_DELIVERY"
    and registered[4] == "ADS_ERROR_LOW_ENGINE_OIL_PRESSURE",
    "oil pressure adds a stop reason after the existing indexes and only registers once")
vehicle = createVehicle()
violations.motorOil = 0.3
local canStart, refusal = copiedJob.canStartWork({vehicleParameter = {getVehicle = function() return vehicle end}})
check(canStart == false and refusal ~= nil, "a wrapped copied class refuses")

-- Oil-pressure shutdown is server-only and independent of the shift rules.
reset()
ADS_Config.AI_WORKER.SELF_SERVICE.ENABLED = false
ADS_Config.AI_WORKER.REFUSAL.ENABLED = false
ADS_VehiclePerformance = {getOilPressureWarning = function(spec) return spec.lowOilPressure == true, false end}
local worker = ADS_AIWorker

local function createWorkerWithMotor()
    local v = createVehicle()
    v.motorRunning = true
    v.motorStopCalls = 0
    v.getIsMotorStarted = function(self) return self.motorRunning end
    v.stopMotor = function(self)
        check(worker.isOilPressureAutomationActive(self), "engine stop sees the automation latch")
        self.motorStopCalls = self.motorStopCalls + 1
        self.motorRunning = false
    end
    return v
end

vehicle = createWorkerWithMotor()
vehicle.ai = true
vehicle.propertyState = 4
check(worker.isOilPressureAutomationActive(vehicle), "a contract worker counts as automation before the warning")
check(not worker.syncOilPressureStop(vehicle) and vehicle.ai, "healthy oil pressure keeps the worker active")
vehicle.spec_AdvancedDamageSystem.lowOilPressure = true
vehicle.isServer = false
check(not worker.syncOilPressureStop(vehicle) and vehicle.ai, "replica leaves shutdown to the server")
vehicle.isServer = true
vehicle.motorRunning = false
check(not worker.syncOilPressureStop(vehicle) and vehicle.ai, "a warning with the engine off or cranking does not stop work")
vehicle.motorRunning = true
check(worker.syncOilPressureStop(vehicle), "the running contract worker stops at the pressure warning")
check(vehicle.stopMessage:getI18NText() == "ads_aiWorker_oil_pressure_stop_message", "AI job receives the oil-pressure reason")
check(not vehicle.ai and vehicle.motorStopCalls == 1, "AI job and engine stopped")
check(not worker.isOilPressureAutomationActive(vehicle), "ownership returns when the automation and its engine have stopped")
check(not worker.syncOilPressureStop(vehicle) and vehicle.motorStopCalls == 1, "completed stop is not sent again")

vehicle = createWorkerWithMotor()
vehicle.cp = true
vehicle.getIsCpActive = function(self) return self.cp end
vehicle.stopCurrentAIJob = function(self, stopMessage)
    self.cp = false
    self.stopMessage = stopMessage
    check(worker.isOilPressureAutomationActive(self), "Courseplay retains the automation latch after releasing its job")
end
vehicle.stopMotor = function(self)
    self.motorStopCalls = self.motorStopCalls + 1
    -- Simulate a delayed stop that completes only after a retry.
    self.motorRunning = self.motorStopCalls == 1
end
vehicle.spec_AdvancedDamageSystem.lowOilPressure = true
check(worker.isOilPressureAutomationActive(vehicle), "a Courseplay helper counts as automation")
check(worker.syncOilPressureStop(vehicle) and vehicle.motorRunning, "Courseplay release initiates an engine stop")
check(not vehicle.cp and worker.isOilPressureAutomationActive(vehicle), "pending engine stop still counts as automation")
vehicle.spec_AdvancedDamageSystem.lowOilPressure = false
check(worker.syncOilPressureStop(vehicle) and not vehicle.motorRunning, "shutdown completes after the warning clears")
check(not worker.isOilPressureAutomationActive(vehicle) and vehicle.motorStopCalls == 2, "shutdown latch is released")

vehicle = createWorkerWithMotor()
vehicle.spec_AdvancedDamageSystem.lowOilPressure = true
check(not worker.syncOilPressureStop(vehicle) and vehicle.motorRunning, "player keeps control of a running engine")
vehicle.autoDriveActive = true
vehicle.ad = {stateModule = {
    isActive = function() return vehicle.autoDriveActive end,
    setLoopsDone = function(_, loops) vehicle.loopsDone = loops end
}}
vehicle.stopAutoDrive = function(self)
    check(self.ad.isStoppingWithError == true and self.loopsDone == 0, "AutoDrive stop cancels handoff and loops")
    self.autoDriveActive = false
    self:stopMotor()
end
check(worker.syncOilPressureStop(vehicle) and not vehicle.autoDriveActive, "AutoDrive stops at the warning")
check(vehicle.motorStopCalls == 1, "AutoDrive may stop its engine itself")
check(#notifications == 1 and notifications[1] == "ads_aiWorker_oil_pressure_stop_notification",
    "AutoDrive sends one oil-pressure notification to the owner")
check(#payments == 0, "oil-pressure shutdown never charges the farm")

-- Attached implements: self-service greases depleted implement points, charges farm,
-- handles chained/contract implements, and refuses when critically dry.
reset()
ADS_Config.AI_WORKER.SELF_SERVICE.ENABLED = true
ADS_Config.AI_WORKER.REFUSAL.ENABLED = true
local origGetState = ADS_Consumables.getConsumableState
local origIsApp = ADS_Consumables.isConsumableApplicable
local origRecGrease = ADS_Consumables.getRecommendedGreaseType
local origGrams = ADS_Consumables.getLubricationPointGrams
local origAddGrease = ADS_Consumables.addGrease
local origCond = ADS_Consumables.getMaintenanceCondition

ADS_Consumables.IMPLEMENT_LUBRICATION_KEYS = {"implementJointLubrication", "implementBearingLubrication"}
ADS_Consumables.getConsumableState = function(v, key)
    if v.spec_AdvancedDamageSystemImplement ~= nil then
        return v.spec_AdvancedDamageSystemImplement.consumables[key]
    end
    return origGetState(v, key)
end
ADS_Consumables.isConsumableApplicable = function(v, key)
    if v.spec_AdvancedDamageSystemImplement ~= nil then
        return v.spec_AdvancedDamageSystemImplement.consumables[key] ~= nil
    end
    return origIsApp(v, key)
end
ADS_Consumables.getRecommendedGreaseType = function(key)
    if key == "implementJointLubrication" then return "ORIGINAL" end
    if key == "implementBearingLubrication" then return "PREMIUM" end
    return origRecGrease(key)
end
ADS_Consumables.getLubricationPointGrams = function(v, key)
    if key == "implementJointLubrication" then return 35 end
    if key == "implementBearingLubrication" then return 50 end
    return origGrams(v, key)
end
ADS_Consumables.addGrease = function(v, keys, grams)
    if v.spec_AdvancedDamageSystemImplement ~= nil then
        local state = v.spec_AdvancedDamageSystemImplement.consumables[keys[1]]
        local cap = ADS_Consumables.getLubricationPointGrams(v, keys[1])
        local added = math.min(grams / cap, 1 - state.level)
        state.level = state.level + added
        return added * cap
    end
    return origAddGrease(v, keys, grams)
end
ADS_Consumables.getMaintenanceCondition = function(v, key)
    if v.spec_AdvancedDamageSystemImplement ~= nil then
        local state = v.spec_AdvancedDamageSystemImplement.consumables[key]
        if state ~= nil and state.level < 0.40 then
            return {severity = 1, operation = "lubricate"}
        end
        return {severity = 0, operation = "lubricate"}
    end
    return origCond(v, key)
end

local function makeAttachedImplement(jointLevel, bearingLevel, propertyState)
    local impl = {
        isServer = true, propertyState = propertyState or 1,
        getIsADSExcluded = function() return false end,
        isUnderService = function() return false end,
        spec_AdvancedDamageSystemImplement = {
            isExcludedByPlayer = false,
            consumables = {
                implementJointLubrication = jointLevel ~= nil and {level = jointLevel} or nil,
                implementBearingLubrication = bearingLevel ~= nil and {level = bearingLevel} or nil
            }
        }
    }
    return impl
end

vehicle = createVehicle()
vehicle.spec_AdvancedDamageSystem.consumables.chassisLubrication.level = 1.0
vehicle.spec_AdvancedDamageSystem.consumables.airFilter.clogging = 0.2
vehicle.spec_AdvancedDamageSystem.radiatorClogging = 0
vehicle.spec_AdvancedDamageSystem.airIntakeClogging = 0
local rearRoller = makeAttachedImplement(nil, 0.50, 1)
local frontCult = makeAttachedImplement(0.60, nil, 1)
frontCult.getAttachedImplements = function() return {{object = rearRoller}} end
vehicle.getAttachedImplements = function() return {{object = frontCult}} end

local balanceBefore = farmBalance
local res = ADS_AIWorker.serviceVehicle(vehicle)
check(res.changed == true and not res.missingMoney, "self-service services chained attached implements")
near(frontCult.spec_AdvancedDamageSystemImplement.consumables.implementJointLubrication.level, 1.0,
    "joint point greased to full")
near(rearRoller.spec_AdvancedDamageSystemImplement.consumables.implementBearingLubrication.level, 1.0,
    "chained bearing point greased to full")
local expectedCost = (35 * 0.40 + 50 * 0.50) * 0.05
near(balanceBefore - farmBalance, expectedCost, "farm charged for attached implement grease")
check(#logLines == 2 and logLines[1].tier == "ORIGINAL" and logLines[2].tier == "PREMIUM",
    "worker service logged with recommended implement grease types")

-- Contract implement is serviced free of charge and never triggers refusal.
reset()
local contractImpl = makeAttachedImplement(0.20, nil, 4)
vehicle.getAttachedImplements = function() return {{object = contractImpl}} end
farmBalance = 0
local contractRes = ADS_AIWorker.serviceVehicle(vehicle)
check(contractRes.changed == true and not contractRes.missingMoney and #payments == 0,
    "contract implement greased free of charge")
near(contractImpl.spec_AdvancedDamageSystemImplement.consumables.implementJointLubrication.level, 1.0,
    "contract implement greased to full")

-- Dry owned implement triggers refusal when farm cannot pay for self-service.
reset()
local dryImpl = makeAttachedImplement(0.30, nil, 1)
vehicle.getAttachedImplements = function() return {{object = dryImpl}} end
farmBalance = 0
job = {vehicleParameter = {getVehicle = function() return vehicle end}}
check(ADS_AIWorker.onJobStartWork(job) ~= nil, "critically dry attached implement refuses job when unaffordable")
local reasons = ADS_AIWorker.getRefusalReasons(vehicle)
check(#reasons == 1 and reasons[1].key == "implementJointLubrication", "refusal reports implementJointLubrication")

-- Even with a combine towing the trailer, only its working cutter is serviced.
dofile("scripts/core/ADS_Headers.lua")
reset()
farmBalance = 100
local cutter = makeAttachedImplement(0.10, 0.80, 1)
local cutterSpec = cutter.spec_AdvancedDamageSystemImplement
cutterSpec.implementCapabilities = {header = {kind = "auger"}}
vehicle.spec_combine = {attachedCutters = {[cutter] = cutter}}
vehicle.getAttachedImplements = function() return {{object = cutter}} end
cutter.getAttacherVehicle = function() return vehicle end
check(#ADS_AIWorker.getRefusalReasons(vehicle) == 1, "dry mounted header can cause refusal")
local bill = ADS_AIWorker.serviceVehicle(vehicle)
near(bill.price, 35 * 0.9 * 0.05, "worker charges one refill, leaves 80 percent point alone")
near(cutterSpec.consumables.implementJointLubrication.level, 1, "mounted header joint serviced")
near(cutterSpec.consumables.implementBearingLubrication.level, 0.8, "bearing above trigger preserved")
cutterSpec.consumables.implementJointLubrication.level = 0.10
local trailer = {getAttachedImplements = function() return {{object = cutter}} end}
vehicle.getAttachedImplements = function() return {{object = trailer}} end
cutter.getAttacherVehicle = function() return trailer end
check(#ADS_AIWorker.getRefusalReasons(vehicle) == 0, "transported cutter does not cause refusal")
near(ADS_AIWorker.serviceVehicle(vehicle).price, 0, "carrier never charged for trailered cutter")
near(cutterSpec.consumables.implementJointLubrication.level, 0.10, "no service on trailer")

print(string.format("ADS_AIWorkerShiftTest: %d assertions passed", assertions))

-- AI worker cruise-control PID: preserves unrestricted baseCruiseSpeed across
-- lowered-implement phases (e.g. Courseplay self-unload), responds promptly
-- relative to implementSpeedLimit during overload, handles integer-rounded
-- setCruiseControlMaxSpeed, respects manual player adjustments, and resets
-- cleanly when AI stops.
-- Run with Lua 5.1: dofile("tests/ADS_AIWorkerCruiseControlTest.lua")

local assertions = 0
local function check(value, message)
    assertions = assertions + 1
    assert(value, message)
end

local function near(actual, expected, message, tolerance)
    local tol = tolerance or 1e-6
    check(actual ~= nil and math.abs(actual - expected) <= tol,
        string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

AdvancedDamageSystem = {
    sanitizeNumber = function(value, fallback, minValue, maxValue)
        value = tonumber(value)
        if value == nil or value ~= value then
            value = fallback
        end
        if minValue ~= nil then
            value = math.max(value, minValue)
        end
        if maxValue ~= nil then
            value = math.min(value, maxValue)
        end
        return value
    end,
    hasCVTTransmission = function(vehicle)
        return vehicle.hasCVT == true
    end
}

ADS_VehiclePerformance = {
    getHarvestWorkSpeedLimit = function(_, speedLimit)
        return speedLimit
    end
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_AIWorker.lua")

local M = ADS_AIWorker

local function createCombine(options)
    options = options or {}
    local maxSpeed = options.maxSpeed or 40
    local cruiseSpeed = options.initialCruiseSpeed or maxSpeed
    local integerRounding = options.integerRounding == true
    local header = {
        speedLimit = options.headerSpeedLimit or 10,
        lowered = false,
        getIsLowered = function(self)
            return self.lowered
        end
    }
    local motor = {
        getMaximumForwardSpeed = function()
            return maxSpeed / 3.6
        end
    }
    local vehicle = {
        isServer = options.isServer ~= false,
        aiActive = true,
        motorStarted = true,
        propertyState = options.propertyState or 1,
        hasCVT = options.hasCVT == true,
        motorLoad = 0.25,
        cruiseSpeed = cruiseSpeed,
        setterCalls = 0,
        spec_attacherJoints = {
            attachedImplements = {
                {object = header}
            }
        },
        spec_AdvancedDamageSystem = {
            dynamicMotorLoad = 0.25,
            rawEngineTemperature = 80,
            engineTemperature = 80,
            rawTransmissionTemperature = 75,
            transmissionTemperature = 75,
            debugData = {}
        },
        getIsAIActive = function(self)
            return self.aiActive
        end,
        getIsMotorStarted = function(self)
            return self.motorStarted
        end,
        getMotor = function()
            return motor
        end,
        getMotorLoadPercentage = function(self)
            return self.motorLoad
        end,
        getCruiseControlSpeed = function(self)
            return self.cruiseSpeed
        end,
        setCruiseControlMaxSpeed = function(self, speed, _)
            if speed ~= nil then
                local clamped = math.clamp(speed, 1, maxSpeed)
                if integerRounding then
                    clamped = math.floor(clamped + 0.5)
                end
                self.cruiseSpeed = clamped
            end
            self.setterCalls = self.setterCalls + 1
        end,
        getAiWorkerImplementSpeedLimit = M.getAiWorkerImplementSpeedLimit,
        resetAiWorkerCruiseControlState = M.resetAiWorkerCruiseControlState
    }
    return vehicle, header
end

local function step(vehicle, ticks, dtMs)
    local dt = dtMs or 100
    for _ = 1, ticks do
        M.updateAiWorkerCruiseControl(vehicle, dt)
    end
end

local function setLoad(vehicle, load, engineTemp)
    local spec = vehicle.spec_AdvancedDamageSystem
    vehicle.motorLoad = load
    spec.dynamicMotorLoad = load
    if engineTemp ~= nil then
        spec.rawEngineTemperature = engineTemp
        spec.engineTemperature = engineTemp
    end
end

-- ----------------------------------------------------------
-- 1. No-overload harvest + self-unload header lift
-- ----------------------------------------------------------
local combine, header = createCombine({maxSpeed = 40, initialCruiseSpeed = 40, headerSpeedLimit = 10})
setLoad(combine, 0.20, 80)
header.lowered = true
step(combine, 20, 100)
local pid = combine.spec_AdvancedDamageSystem.aiWorkerPid
near(pid.baseCruiseSpeed, 40, "no-overload harvest keeps baseCruiseSpeed at 40")
near(combine.cruiseSpeed, 40, "no-overload harvest does not clamp cruise down to 10")
check(combine.setterCalls == 0, "no-overload harvest avoids unnecessary cruise writes")

-- Courseplay raises header for self-unload travel
header.lowered = false
step(combine, 5, 100)
near(pid.baseCruiseSpeed, 40, "raising header preserves baseCruiseSpeed at 40")
near(combine.cruiseSpeed, 40, "self-unload travel keeps full 40 km/h cruise")

-- ----------------------------------------------------------
-- 2a. Overload harvest -> full recovery -> header lift
-- ----------------------------------------------------------
combine, header = createCombine({maxSpeed = 40, initialCruiseSpeed = 40, headerSpeedLimit = 10})
header.lowered = true
setLoad(combine, 0.98, 95)
step(combine, 10, 100)
pid = combine.spec_AdvancedDamageSystem.aiWorkerPid
check(pid.currentReduction > 0, "overload triggers positive PID reduction")
check(combine.cruiseSpeed < 10, "overload promptly reduces cruise below 10 km/h header limit")
near(pid.baseCruiseSpeed, 40, "overload never drags baseCruiseSpeed down to implement limit")

-- Load drops to normal while header is still lowered: cruise recovers smoothly to 10 km/h
setLoad(combine, 0.20, 80)
step(combine, 50, 100)
near(pid.currentReduction, 0, "PID reduction recovers to 0 under low load")
local applyTolerance = ADS_Config.AI_WORKER.PID.MIN_APPLY_DELTA or 0.2
near(combine.cruiseSpeed, 10, "lowered header recovers to implement limit 10 km/h", applyTolerance)
near(pid.baseCruiseSpeed, 40, "recovery while lowered keeps baseCruiseSpeed at 40")

-- Header lifts for self-unload: cruise returns promptly to 40 km/h on the lift tick
header.lowered = false
step(combine, 1, 100)
near(combine.cruiseSpeed, 40, "lifting header immediately releases implement clamp back to 40 km/h")
near(pid.baseCruiseSpeed, 40, "baseCruiseSpeed stays 40 after lift")

-- ----------------------------------------------------------
-- 2b. Lifting header while currentReduction > 0
-- ----------------------------------------------------------
combine, header = createCombine({maxSpeed = 40, initialCruiseSpeed = 40, headerSpeedLimit = 10})
header.lowered = true
setLoad(combine, 0.98, 95)
step(combine, 15, 100)
pid = combine.spec_AdvancedDamageSystem.aiWorkerPid
local reductionBeforeLift = pid.currentReduction
check(reductionBeforeLift > 0.5 and combine.cruiseSpeed < 10, "combine is actively throttled below 10 km/h")

-- Lift header with low load while real PID reduction is still active
setLoad(combine, 0.20, 80)
header.lowered = false
step(combine, 1, 100)
check(combine.cruiseSpeed > 30 and combine.cruiseSpeed < 40,
    "lifting while still throttled jumps above 30 km/h immediately while preserving real PID reduction")
near(pid.baseCruiseSpeed, 40, "baseCruiseSpeed stays 40 when lifting mid-recovery")

-- Remaining PID reduction recovers smoothly to 40 km/h
step(combine, 50, 100)
near(pid.currentReduction, 0, "remaining PID reduction clears after lift")
near(combine.cruiseSpeed, 40, "cruise finishes smooth recovery to 40 km/h", ADS_Config.AI_WORKER.PID.MIN_APPLY_DELTA)

-- ----------------------------------------------------------
-- 3. Second harvest pass after self-unload
-- ----------------------------------------------------------
header.lowered = true
setLoad(combine, 0.98, 95)
step(combine, 15, 100)
check(pid.currentReduction > 0, "second pass overload triggers reduction")
check(combine.cruiseSpeed < 10, "second pass promptly drops below 10 km/h instead of starting from 40")
near(pid.baseCruiseSpeed, 40, "second pass still preserves baseCruiseSpeed at 40")

setLoad(combine, 0.20, 80)
header.lowered = false
step(combine, 50, 100)
near(combine.cruiseSpeed, 40, "second self-unload lift returns cruise to 40 km/h", ADS_Config.AI_WORKER.PID.MIN_APPLY_DELTA)

-- ----------------------------------------------------------
-- 4. Manual player cruise adjustments
-- ----------------------------------------------------------
-- 4a. Unrestricted manual increase and decrease (including 1 km/h step)
combine, header = createCombine({maxSpeed = 50, initialCruiseSpeed = 40, headerSpeedLimit = 10})
setLoad(combine, 0.20, 80)
step(combine, 3, 100)
pid = combine.spec_AdvancedDamageSystem.aiWorkerPid
near(pid.baseCruiseSpeed, 40, "initial unrestricted baseCruiseSpeed is 40")

combine.cruiseSpeed = 45
step(combine, 3, 100)
near(pid.baseCruiseSpeed, 45, "manual unrestricted increase 40 -> 45 updates baseCruiseSpeed")
near(combine.cruiseSpeed, 45, "ADS preserves manual increase to 45")

combine.cruiseSpeed = 30
step(combine, 3, 100)
near(pid.baseCruiseSpeed, 30, "manual unrestricted decrease 45 -> 30 updates baseCruiseSpeed")
near(combine.cruiseSpeed, 30, "ADS preserves manual decrease to 30")

combine.cruiseSpeed = 29
step(combine, 3, 100)
near(pid.baseCruiseSpeed, 29, "single -1 km/h player step 30 -> 29 updates baseCruiseSpeed")
near(combine.cruiseSpeed, 29, "ADS preserves single -1 km/h step")

-- 4b. Manual adjustments during active overload (unrestricted)
setLoad(combine, 0.98, 96)
step(combine, 20, 100)
check(pid.currentReduction > 1, "active overload reduces speed below 29")
local prevBase = pid.baseCruiseSpeed
combine.cruiseSpeed = combine.cruiseSpeed + 5
step(combine, 1, 100)
near(pid.baseCruiseSpeed, prevBase + 5, "manual +5 during overload lifts baseCruiseSpeed to 34", 0.2)

prevBase = pid.baseCruiseSpeed
combine.cruiseSpeed = combine.cruiseSpeed - 3
step(combine, 1, 100)
near(pid.baseCruiseSpeed, prevBase - 3, "manual -3 during overload lowers baseCruiseSpeed", 0.2)

setLoad(combine, 0.20, 80)
step(combine, 60, 100)
near(combine.cruiseSpeed, pid.baseCruiseSpeed, "recovery reaches adjusted baseCruiseSpeed", ADS_Config.AI_WORKER.PID.MIN_APPLY_DELTA)

-- 4c. Intentional manual decrease below ADS's clamped speed while harvesting
combine, header = createCombine({maxSpeed = 40, initialCruiseSpeed = 40, headerSpeedLimit = 10})
header.lowered = true
setLoad(combine, 0.98, 95)
step(combine, 20, 100)
pid = combine.spec_AdvancedDamageSystem.aiWorkerPid
check(combine.cruiseSpeed < 10 and combine.cruiseSpeed > 6, "combine is clamped between 6 and 10 km/h")

combine.cruiseSpeed = 6
setLoad(combine, 0.20, 80)
step(combine, 50, 100)
check(pid.baseCruiseSpeed < 40, "intentional decrease below clamped speed lowers baseCruiseSpeed")
near(combine.cruiseSpeed, pid.baseCruiseSpeed, "recovery respects player-lowered baseCruiseSpeed", ADS_Config.AI_WORKER.PID.MIN_APPLY_DELTA)

-- ----------------------------------------------------------
-- 5. Integer-rounding setCruiseControlMaxSpeed mock
-- ----------------------------------------------------------
-- 5a. Unrestricted overload + recovery with integer rounding
combine, header = createCombine({
    maxSpeed = 40,
    initialCruiseSpeed = 40,
    headerSpeedLimit = 10,
    integerRounding = true
})
setLoad(combine, 0.98, 96)
step(combine, 15, 100)
pid = combine.spec_AdvancedDamageSystem.aiWorkerPid
check(combine.cruiseSpeed < 40 and combine.cruiseSpeed == math.floor(combine.cruiseSpeed),
    "integer-rounding mock reduces cruise in whole km/h")
near(pid.baseCruiseSpeed, 40, "integer rounding during reduction does not drift baseCruiseSpeed")

setLoad(combine, 0.20, 80)
step(combine, 80, 100)
near(pid.baseCruiseSpeed, 40, "integer rounding during recovery does not drift baseCruiseSpeed")
near(combine.cruiseSpeed, 40, "integer-rounding mock recovers all the way to 40 (does not stall at 39)")

-- 5b. Lowered 10 km/h header overload + recovery + lift with integer rounding
header.lowered = true
setLoad(combine, 0.98, 96)
step(combine, 15, 100)
check(combine.cruiseSpeed < 10, "integer-rounding mock reduces below 10 km/h with header lowered")
near(pid.baseCruiseSpeed, 40, "integer rounding with lowered header keeps baseCruiseSpeed at 40")

setLoad(combine, 0.20, 80)
step(combine, 60, 100)
near(combine.cruiseSpeed, 10, "integer-rounding mock recovers all the way to 10 (does not stall at 9)")
near(pid.baseCruiseSpeed, 40, "baseCruiseSpeed stays exact 40.0 after lowered recovery")

header.lowered = false
step(combine, 1, 100)
near(combine.cruiseSpeed, 40, "integer-rounding mock returns to 40 on header lift")

-- ----------------------------------------------------------
-- 6. AI stop resets state and client-side is a no-op
-- ----------------------------------------------------------
-- Client-side guard
local clientVehicle = createCombine({isServer = false, maxSpeed = 40, initialCruiseSpeed = 40})
setLoad(clientVehicle, 0.99, 108)
step(clientVehicle, 5, 100)
check(clientVehicle.setterCalls == 0, "client never modifies cruise control")
check(clientVehicle.spec_AdvancedDamageSystem.aiWorkerPid == nil, "client does not initialize PID state")

-- AI stop reset
combine.aiActive = false
step(combine, 1, 100)
pid = combine.spec_AdvancedDamageSystem.aiWorkerPid
near(combine.cruiseSpeed, 40, "AI stop restores cruise speed to baseCruiseSpeed")
check(pid.integral == 0 and pid.lastError == 0 and pid.filteredStress == 0 and pid.currentReduction == 0,
    "AI stop resets PID accumulators")
check(pid.baseCruiseSpeed == nil and pid.lastAppliedSpeed == nil and pid.lastObservedCruiseSpeed == nil
    and pid.smoothedTargetSpeed == nil and pid.lastBaseSpeedLimit == nil
    and pid.lastAppliedBaseSpeedLimit == nil and pid.isImplementClamped == false,
    "AI stop clears all transient cruise tracking fields")

-- ----------------------------------------------------------
-- 7. AI stop restores player preset instead of max forward speed
-- ----------------------------------------------------------
-- 7a. No overload: AI stop does not write cruise speed at all
local tractor, seeder = createCombine({
    maxSpeed = 53,
    initialCruiseSpeed = 25,
    headerSpeedLimit = 12
})
tractor.getCruiseControlMaxSpeed = function()
    return 53
end
seeder.lowered = true
setLoad(tractor, 0.25, 80)
step(tractor, 10, 100)
check(tractor.setterCalls == 0, "no overload leaves cruise setter untouched while running")
tractor.aiActive = false
step(tractor, 1, 100)
check(tractor.setterCalls == 0, "AI stop after no-overload run does not overwrite cruise preset")
near(tractor.cruiseSpeed, 25, "AI stop preserves initial 25 km/h cruise preset")

-- 7b. Overload then recovery while lowered -> AI stop restores 25 km/h (not 53, not stuck at 12)
tractor, seeder = createCombine({
    maxSpeed = 53,
    initialCruiseSpeed = 25,
    headerSpeedLimit = 12
})
tractor.getCruiseControlMaxSpeed = function()
    return 53
end
seeder.lowered = true
setLoad(tractor, 0.99, 98)
step(tractor, 25, 100)
check(tractor.cruiseSpeed < 12, "overload reduces speed below 12 km/h seeder limit")

setLoad(tractor, 0.25, 80)
step(tractor, 50, 100)
near(tractor.cruiseSpeed, 12, "lowered seeder recovers to 12 km/h working speed", applyTolerance)

tractor.aiActive = false
step(tractor, 1, 100)
near(tractor.cruiseSpeed, 25, "AI stop restores baseCruiseSpeed 25 km/h instead of 53 km/h max")

-- 7c. Extended Cruise Control preset simulation
local eccTractor, eccSeeder = createCombine({
    maxSpeed = 53,
    initialCruiseSpeed = 25,
    headerSpeedLimit = 12
})
local eccSpeedGroup = { forward = 25, reverse = 15 }
eccTractor.getCruiseControlMaxSpeed = function()
    return 53
end
local baseSetCruiseControlMaxSpeed = eccTractor.setCruiseControlMaxSpeed
eccTractor.setCruiseControlMaxSpeed = function(self, speed, speedReverse)
    baseSetCruiseControlMaxSpeed(self, speed, speedReverse)
    if speed ~= nil then
        eccSpeedGroup.forward = self.cruiseSpeed
    end
end

eccSeeder.lowered = true
setLoad(eccTractor, 0.99, 98)
step(eccTractor, 20, 100)
check(eccSpeedGroup.forward < 12, "overload temporarily updates active ECC speed group below 12 km/h")

eccTractor.aiActive = false
step(eccTractor, 1, 100)
near(eccTractor.cruiseSpeed, 25, "AI stop restores ECC tractor cruiseSpeed to 25 km/h")
near(eccSpeedGroup.forward, 25, "AI stop restores ECC active speed group to 25 km/h")

-- 7d. restoreCruiseSpeed == false skips write even when lastAppliedSpeed ~= nil
local soilTractor, _ = createCombine({
    maxSpeed = 53,
    initialCruiseSpeed = 25,
    headerSpeedLimit = 12
})
soilTractor.getCruiseControlMaxSpeed = function()
    return 53
end
setLoad(soilTractor, 0.99, 98)
step(soilTractor, 15, 100)
local cruiseBeforeSkipReset = soilTractor.cruiseSpeed
local callsBeforeSkipReset = soilTractor.setterCalls
check(soilTractor.spec_AdvancedDamageSystem.aiWorkerPid.lastAppliedSpeed ~= nil,
    "overload set lastAppliedSpeed before explicit skip reset")
M.resetAiWorkerCruiseControlState(soilTractor, false)
check(soilTractor.setterCalls == callsBeforeSkipReset,
    "resetAiWorkerCruiseControlState(vehicle, false) skips cruise write")
near(soilTractor.cruiseSpeed, cruiseBeforeSkipReset,
    "resetAiWorkerCruiseControlState(vehicle, false) leaves cruiseSpeed untouched")

print(string.format("ADS_AIWorkerCruiseControlTest: %d assertions passed", assertions))

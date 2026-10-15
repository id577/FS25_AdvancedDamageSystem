-- Native gearbox fixtures exercise tuning at selection and physical feedback
-- boundaries, without requiring the game or the optional MoreRealistic mod.
local assertions = 0
local function near(actual, expected, message)
    assertions = assertions + 1
    assert(math.abs(actual - expected) < 0.000001,
        message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function equal(actual, expected, message)
    assertions = assertions + 1
    assert(actual == expected, message)
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
MathUtil = {lerp = function(a, b, t) return a + (b - a) * t end}
Utils = {overwrittenFunction = function(original, replacement)
    return function(self, ...) return replacement(self, original, ...) end
end}
ADS_Utils = {deepCopy = function(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, entry in pairs(value) do copy[key] = ADS_Utils.deepCopy(entry) end
    return copy
end}
VehicleMotor = {SHIFT_MODE_MANUAL_CLUTCH = 3}
function VehicleMotor:getGearRatioMultiplier()
    return self.gearGroups ~= nil
        and self.gearGroups[self.activeGearGroupIndex].ratio or self.currentDirection
end
function VehicleMotor:getStartInGearFactor(ratio)
    self.lastCandidateRatio = ratio
    return 100 / math.abs(ratio)
end
function VehicleMotor:getBestStartGear(gears)
    local selectedGear, selectedGroup = 1, 1
    local groups = self.gearGroups or {{ratio = self:getGearRatioMultiplier()}}
    for groupIndex = #groups, 1, -1 do
        local ratio = groups[groupIndex].ratio
        if ratio * self.currentDirection > 0 then
            for gear = #gears, 1, -1 do
                if self:getStartInGearFactor(gears[gear].ratio * ratio) < self.startGearThreshold then
                    return gear, groupIndex
                end
            end
            selectedGroup = groupIndex
        end
    end
    return selectedGear, selectedGroup
end
function VehicleMotor:findGearChangeTargetGearPrediction(curGear, gears)
    -- Prediction passes a completed effective ratio to the start-factor check.
    self:getStartInGearFactor(gears[curGear].ratio * self:getGearRatioMultiplier())
    return curGear
end
function VehicleMotor:update(dt)
    -- Native starting-clutch feedback: only refresh the ratio below the
    -- engagement threshold, then retain that sample throughout the blend.
    if self.lastAcceleratorPedal ~= 0 then
        if self.differentialRotSpeed < 0.75 then
            self.clutchSlippingTimer = self.clutchSlippingTime
            self.clutchSlippingGearRatio = self.gearRatio
        else
            self.clutchSlippingTimer = math.max(self.clutchSlippingTimer - dt, 0)
        end
    end
end
function VehicleMotor:getMinMaxGearRatio()
    local minRatio, maxRatio = self.minGearRatio, self.maxGearRatio
    if minRatio ~= 0 or maxRatio ~= 0 then
        if self.clutchSlippingTimer == self.clutchSlippingTime then
            maxRatio = math.max(350, maxRatio)
        elseif self.clutchSlippingTimer > 0 then
            local blend = self.clutchSlippingTimer / self.clutchSlippingTime
            minRatio = MathUtil.lerp(minRatio, self.clutchSlippingGearRatio, blend)
            maxRatio = MathUtil.lerp(maxRatio, self.clutchSlippingGearRatio, blend)
        end
    end
    return minRatio, maxRatio
end
function VehicleMotor:getMaximumForwardSpeed() return 50 / 3.6 end

dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_VehiclePerformance.lua")
local M = ADS_VehiclePerformance
local vehicle = {isServer = true, speed = 0, excluded = false,
    spec_AdvancedDamageSystem = {activeBreakdowns = {}, debugEffects = {}, effectRuntime = {}}}
local motor = setmetatable({vehicle = vehicle, currentDirection = 1,
    activeGearGroupIndex = 1, startGearThreshold = 0.7, gearShiftMode = 1,
    forwardGears = {{ratio = 200}, {ratio = 140}}, minGearRatio = 100,
    maxGearRatio = 100, gearRatio = 100, clutchSlippingTime = 1000,
    clutchSlippingTimer = 0, lastAcceleratorPedal = 1, differentialRotSpeed = 0},
    {__index = VehicleMotor})
function vehicle:getMotor() return motor end
function vehicle:getLastSpeed() return self.speed end
function vehicle:getIsADSExcluded() return self.excluded end
local function profile(name)
    vehicle.spec_AdvancedDamageSystem.activeBreakdowns = name ~= nil
        and {[name] = {breakdownProgress = 1}} or {}
    vehicle.spec_AdvancedDamageSystem.effectRuntime.TRANSMISSION_RATIO_MODIFIER = name ~= nil and {} or nil
    M.invalidateResolvedEffects(vehicle)
end
local function physics(minRatio, maxRatio)
    local receivedMin, receivedMax
    M.controlVehicleOverwrite(vehicle, function(_, _, _, _, _, _, _, minValue, maxValue)
        receivedMin, receivedMax = minValue, maxValue
    end, 1, 10, 5, 1, 2, 3, minRatio, maxRatio, 1, 0)
    return receivedMin, receivedMax
end
local function clutchPhysics()
    local minRatio, maxRatio = motor:getMinMaxGearRatio()
    return physics(minRatio, maxRatio)
end

profile("FIELD_TRANSMISSION_TUNING")
motor.gearGroups = {{ratio = 1}}
local selected, group = motor:getBestStartGear(motor.forwardGears)
equal(selected, 2, "grouped start uses the shorter field ratios")
equal(group, 1, "selected group is preserved")
near(motor.lastCandidateRatio, 140 * 1.12, "grouped candidate is tuned once")
near(motor.gearGroups[1].ratio, 1, "group definition stays factory-based")
near(motor.forwardGears[2].ratio, 140, "gear definition stays factory-based")
near(motor:getGearRatioMultiplier(), 1, "selection scope restores the multiplier")
equal(motor.adsTransmissionRatioStartFactor, nil, "starting scope is released")
motor:getStartInGearFactor(140)
near(motor.lastCandidateRatio, 140, "ordinary factor queries stay factory-based")
motor:findGearChangeTargetGearPrediction(2, motor.forwardGears)
near(motor.lastCandidateRatio, 140 * 1.12, "prediction is not tuned twice")

motor.gearGroups = nil
equal(motor:getBestStartGear(motor.forwardGears), 2, "plain start uses tuning once")
near(motor.lastCandidateRatio, 140 * 1.12, "plain candidate has one multiplier")
motor.gearGroups = {{ratio = -1}}
motor.currentDirection = -1
equal(motor:getBestStartGear(motor.forwardGears), 1, "reverse keeps factory start selection")
near(motor.lastCandidateRatio, -200, "reverse candidates stay untouched")
motor.gearGroups = {{ratio = 1}}
motor.currentDirection = 1
vehicle.excluded = true
equal(motor:getBestStartGear(motor.forwardGears), 1, "excluded tractor keeps factory selection")
near(physics(100, 100), 100, "excluded tractor keeps factory physics")
vehicle.excluded = false

-- Capture an already tuned physical ratio, then exercise the engagement blend.
near(physics(100, 100), 112, "field ratio reaches physics once")
motor.gearRatio = 112
motor:update(16)
near(motor.adsTransmissionClutchRatioFactor, 1.12, "capture remembers its applied tuning")
local minRatio, maxRatio = clutchPhysics()
near(minRatio, 112, "fully slipping minimum stays tuned once")
near(maxRatio, 350 * 1.12, "native starting-clutch maximum remains available")
motor.differentialRotSpeed = 1
motor:update(500)
minRatio, maxRatio = clutchPhysics()
near(minRatio, 112, "half-engaged clutch does not compound field tuning")
near(maxRatio, 112, "half-engaged maximum does not compound field tuning")
near(motor.clutchSlippingGearRatio, 112, "physical feedback sample is restored")
near(motor.minGearRatio, 100, "stored minimum remains factory-based")
near(motor.maxGearRatio, 100, "stored maximum remains factory-based")
for _ = 1, 100 do
    minRatio, maxRatio = clutchPhysics()
    near(minRatio, 112, "repeated physical feedback cannot accumulate")
    near(maxRatio, 112, "repeated maximum cannot accumulate")
end

-- Fading/removal must use the capture's factor, not today's factor.
vehicle.speed = 17.5
near(clutchPhysics(), 106, "partial field fade remains continuous during engagement")
near(motor.adsTransmissionClutchRatioFactor, 1.12, "fade retains capture provenance")
vehicle.speed = 20
near(clutchPhysics(), 100, "field fade ends at the factory ratio")
profile(nil)
near(clutchPhysics(), 100, "removing the profile restores the factory blend")
motor:update(500)
near(clutchPhysics(), 100, "engaged clutch stays factory-based after removal")
equal(motor:getBestStartGear(motor.forwardGears), 1, "removal restores factory starting gear")

-- Transport tuning uses the same path with a multiplier below one.
profile("TRANSPORT_TRANSMISSION_TUNING")
vehicle.speed = 30
near(physics(100, 100), 92, "transport ratio reaches physics once")
motor.gearRatio = 92
motor.differentialRotSpeed = 0
motor:update(16)
motor.differentialRotSpeed = 1
motor:update(500)
near(clutchPhysics(), 92, "transport feedback is not compounded")
vehicle.speed = 25
near(clutchPhysics(), 96, "transport fade uses the original captured factor")
minRatio, maxRatio = physics(-100, -100)
near(minRatio, -100, "reverse minimum remains unchanged")
near(maxRatio, -100, "reverse maximum remains unchanged")
minRatio, maxRatio = physics(0, 0)
near(minRatio, 0, "neutral minimum remains zero")
near(maxRatio, 0, "neutral maximum remains zero")

print(string.format("ADS_TransmissionTuningTest: %d assertions passed", assertions))

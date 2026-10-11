-- Exercise the input -> transmission -> physics boundary, including cruise
-- and reverse. MR's pedal-dependent decisions must precede the ADS user cap.
local function equal(actual, expected, message)
    assert(actual == expected, message .. ": got " .. tostring(actual))
end
local function near(actual, expected, message)
    assert(math.abs(actual - expected) < 0.000001, message .. ": got " .. tostring(actual))
end
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
math.sign = function(value) return value > 0 and 1 or value < 0 and -1 or 0 end
ADS_Utils = {deepCopy = function(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, entry in pairs(value) do copy[key] = ADS_Utils.deepCopy(entry) end
    return copy
end}
dofile("scripts/ADS_Config.lua")
AdvancedDamageSystem = {TRANSMISSION_TYPES = {
    MANUAL_POWERSHIFT = "manual_powershift", POWERSHIFT = "powershift",
    AUTOMATIC = "automatic", VARIABLE = "variable"
}}
VehicleMotor = {}
Drivable = {CRUISECONTROL_STATE_OFF = 0}
g_modIsLoaded = {MoreRealistic = true}
dofile("scripts/core/ADS_VehiclePerformance.lua")
local M = ADS_VehiclePerformance
M.resolveEffect = function(vehicle, id)
    return vehicle ~= nil and vehicle.effects ~= nil and vehicle.effects[id] or nil
end

local vehicle = {
    spec_AdvancedDamageSystem = {acceleratorPedalLimit = 0.6},
    spec_drivable = {cruiseControl = {state = 0}},
    motor = {mrMinRot = 800 * math.pi / 30},
    movingDirection = 1,
    getMotor = function(self) return self.motor end,
    getDirectionChangeMode = function(self) return self.directionMode or 2 end
}
local spec = vehicle.spec_AdvancedDamageSystem
local seenInput, seenCruiseState, physics
local function capturePhysics(_, ...)
    physics = {...}
end
local function drive(_, axisForward, axisSide, doHandbrake, dt)
    seenInput = axisForward
    seenCruiseState = vehicle.spec_drivable.cruiseControl.state
    local pedal = axisForward
    if seenCruiseState ~= 0 and pedal == 0 then pedal = 1 end
    -- MR uses the original signed pedal for transmission decisions and its
    -- magnitude for target RPM. Its physical pedal has a square-root response.
    local targetRot = (800 + math.abs(pedal) * (2650 - 800)) * math.pi / 30
    M.controlVehicleOverwrite(vehicle, capturePhysics, math.sqrt(math.abs(pedal)),
        40 / 3.6, doHandbrake and 0 or 5, 800 * math.pi / 30, targetRot,
        265, pedal < 0 and -100 or 100, pedal < 0 and -100 or 100, 1, 0.2)
    return "updated"
end
local function update(axis, handbrake)
    equal(M.updateVehiclePhysics(vehicle, drive, axis, 0, handbrake == true, 16),
        "updated", "physics return value preserved")
    equal(spec.physicsThrottlePedalLimit, nil, "cap does not leak outside update")
end

for _, limit in ipairs({0, 0.5, 0.65, 0.7, 0.8, 1}) do
    spec.acceleratorPedalLimit = limit
    update(1)
    equal(seenInput, 1, "MR sees full request at limit " .. limit)
    near(physics[1], limit, "physics receives cap at limit " .. limit)
    near(physics[5], 2650 * math.pi / 30, "user cap does not lower MR target RPM")
    equal(physics[7], 100, "ratio preserved")
    equal(physics[9], 1, "clutch command preserved")
    equal(physics[10], 0.2, "PTO demand preserved")
end
spec.acceleratorPedalLimit = 0.6
update(0.25)
near(seenInput, 0.25, "analog input reaches MR unchanged")
near(physics[1], 0.5, "cap never amplifies the physical input")
update(-1)
equal(seenInput, -1, "reverse request reaches MR unchanged")
near(physics[1], 0.6, "MR reverse physical pedal is capped")
equal(physics[7], -100, "reverse ratio preserved")

spec.fullThrottleOverridePressed = true
update(1)
near(physics[1], 1, "manual full-throttle boost bypasses user cap")
vehicle.spec_drivable.cruiseControl.state = 1
update(0)
equal(seenInput, 0, "native cruise generates its own request")
equal(seenCruiseState, 1, "MR cruise remains active")
near(physics[1], 0.6, "automatic cruise cannot use manual boost")
equal(vehicle.spec_drivable.cruiseControl.state, 1, "cruise state preserved")
vehicle.spec_drivable.cruiseControl.state = 0
spec.fullThrottleOverridePressed = false

vehicle.effects = {ENGINE_LIMP_EFFECT = {id = "ENGINE_LIMP_EFFECT", value = -0.8}}
update(1)
near(seenInput, 0.2, "engine protection still limits MR input")
vehicle.spec_drivable.cruiseControl.state = 1
spec.fullThrottleOverridePressed = true
update(0)
near(seenInput, 0.2, "engine protection also limits automatic MR cruise")
equal(seenCruiseState, 0, "protected cruise cannot replace limp input")
equal(vehicle.spec_drivable.cruiseControl.state, 1, "protected cruise state restored")
vehicle.spec_drivable.cruiseControl.state = 0
spec.fullThrottleOverridePressed = false
vehicle.effects = nil
update(1, true)
near(physics[1], 1, "non-driving physics call is not capped")
M.controlVehicleOverwrite(vehicle, capturePhysics, -0.9, 10, 5, 1, 2, 3, -10, -10, 1, 0)
near(physics[1], -0.9, "calls outside scoped update are untouched")
spec.physicsThrottlePedalLimit = 0.6
M.controlVehicleOverwrite(vehicle, capturePhysics, -0.9, 10, 5, 1, 2, 3, -10, -10, 1, 0)
near(physics[1], -0.6, "signed physics pedal retains its direction")
M.controlVehicleOverwrite(vehicle, capturePhysics, 0.9, 10, 5, 1, 2, 3, 0, 0, 1, 0.2)
near(physics[1], 0.9, "neutral/PTO-only call remains unchanged")
spec.physicsThrottlePedalLimit = nil

g_modIsLoaded.MoreRealistic = nil
update(1)
near(seenInput, 0.6, "vanilla retains existing input limit")
update(-1)
equal(seenInput, -1, "manual-direction brake input is not limited")
vehicle.directionMode = 1
vehicle.movingDirection = -1
update(-1)
near(seenInput, -0.6, "vanilla reverse acceleration remains limited")
vehicle.movingDirection = 1
update(-1)
equal(seenInput, -1, "automatic-direction braking remains unlimited")
vehicle.spec_drivable.cruiseControl.state = 1
update(0)
near(seenInput, 0.6, "vanilla cruise retains limited input")
equal(seenCruiseState, 0, "vanilla cruise override retains existing behavior")
equal(vehicle.spec_drivable.cruiseControl.state, 1, "vanilla cruise is restored")

g_modIsLoaded.MoreRealistic = true
vehicle.motor.mrMinRot = nil
vehicle.spec_drivable.cruiseControl.state = 0
update(1)
near(seenInput, 0.6, "motor without MR initialization retains early cap")
equal(M.getMaxAllowedAcceleration(nil, true), 1, "missing ADS state remains supported")
print("ADS_ThrottleControlTest: PASS")

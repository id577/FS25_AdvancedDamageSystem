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

-- Adjust through the input module without a driving request, then check that
-- both physics paths use the new limit on the next cruise update.
dofile("scripts/input/ADS_ThrottleControl.lua")
local headless = false
ADS_Utils.isHeadlessServer = function() return headless end
vehicle.isClient = true
vehicle.getIsADSExcluded = function(self) return self.excluded == true end
vehicle.getIsEnteredForInput = function(self) return self.entered ~= false end
vehicle.spec_drivable.axisForward = 0
vehicle.spec_drivable.cruiseControl.state = 1
vehicle.motor.mrMinRot = 800 * math.pi / 30
local guiVisible, wheelDirection, sentLimit = false, 1, nil
g_gui = {getIsGuiVisible = function() return guiVisible end}
Input = {MOUSE_BUTTON_WHEEL_UP = 1, MOUSE_BUTTON_WHEEL_DOWN = -1,
    isMouseButtonPressed = function(button) return wheelDirection == button end}
local hintVisibility, hintChanges = {}, 0
spec.throttleAdjustmentActionEventId = "modifier"
g_inputBinding = {setActionEventTextVisibility = function(_, id, visible)
    hintVisibility[id] = visible
    hintChanges = hintChanges + 1
end}
ADS_AcceleratorPedalLimitEvent = {send = function(target, value)
    equal(target, vehicle, "limit event targets the controlled vehicle")
    sentLimit = value
end}
local zoomCalls = 0
VehicleCamera = {zoomSmoothly = function() zoomCalls = zoomCalls + 1 end}
Utils = {overwrittenFunction = function(original, replacement)
    return function(self, ...) return replacement(self, original, ...) end
end}
ADS_ThrottleControl.installCameraHooks()
ADS_ThrottleControl.update(vehicle)
equal(hintVisibility.modifier, true, "F1 shows assigned modifier before adjustment")
ADS_ThrottleControl.onAdjustmentAction(vehicle, nil, 1)
equal(hintVisibility.modifier, true, "holding modifier keeps the F1 hint visible")
local previousHintChanges = hintChanges
ADS_ThrottleControl.update(vehicle)
equal(hintChanges, previousHintChanges, "unchanged hints do not refresh every frame")
near(spec.acceleratorPedalLimit, 0.65, "wheel adjusts with cruise and no W")
near(sentLimit, 0.65, "new limit is sent for synchronization")
equal(vehicle.spec_drivable.axisForward, 0, "adjustment generates no pedal input")
equal(vehicle.spec_drivable.cruiseControl.state, 1, "adjustment keeps cruise engaged")
for _, moreRealistic in ipairs({true, false}) do
    g_modIsLoaded.MoreRealistic = moreRealistic
    update(0)
    if moreRealistic then
        near(physics[1], 0.65, "MR cruise immediately uses the adjusted physical limit")
    else
        near(seenInput, 0.65, "vanilla cruise immediately uses the adjusted input limit")
    end
    equal(vehicle.spec_drivable.cruiseControl.state, 1, "adjusted cruise stays engaged")
end
VehicleCamera.zoomSmoothly({vehicle = vehicle})
equal(zoomCalls, 0, "wheel adjustment blocks camera zoom without W")
vehicle.spec_drivable.cruiseControl.state = 0
wheelDirection = -1
ADS_ThrottleControl.update(vehicle)
near(spec.acceleratorPedalLimit, 0.6, "wheel adjusts while stationary")

guiVisible = true
ADS_ThrottleControl.update(vehicle)
near(spec.acceleratorPedalLimit, 0.6, "open GUI blocks wheel adjustment")
guiVisible = false
vehicle.entered = false
ADS_ThrottleControl.update(vehicle)
equal(hintVisibility.modifier, false, "leaving the vehicle hides modifier hint")
near(spec.acceleratorPedalLimit, 0.6, "inactive vehicle blocks adjustment")
vehicle.entered = true
vehicle.excluded = true
ADS_ThrottleControl.update(vehicle)
equal(hintVisibility.modifier, false, "excluded vehicle hides modifier hint")
near(spec.acceleratorPedalLimit, 0.6, "excluded vehicle blocks adjustment")
vehicle.excluded = false
ADS_ThrottleControl.onAdjustmentAction(vehicle, nil, 0)
ADS_ThrottleControl.update(vehicle)
equal(hintVisibility.modifier, true, "release restores the assigned modifier hint")
near(spec.acceleratorPedalLimit, 0.6, "released modifier blocks adjustment")
equal(spec.throttleAdjustmentModeActive, false, "release ends the HUD adjustment mode")
VehicleCamera.zoomSmoothly({vehicle = vehicle})
equal(zoomCalls, 1, "camera zoom resumes after modifier release")

-- Only a driver's own first step below 100% offers the tutorial immediately.
local adjustmentTips = 0
ADS_Tutorial = {onThrottleAdjustment = function(_, target)
    equal(target, vehicle, "local adjustment targets the controlled vehicle")
    adjustmentTips = adjustmentTips + 1
end}
ADS_Config.TUTORIAL.MODE = true
ADS_Config.TUTORIAL.MESSAGES.THROTTLE_CONTROL = false
ADS_ThrottleControl.setAcceleratorPedalLimit(vehicle, 1, true)
ADS_ThrottleControl.setAcceleratorPedalLimit(vehicle, 0.95, true)
equal(adjustmentTips, 0, "replication is not local input")
ADS_ThrottleControl.setAcceleratorPedalLimit(vehicle, 1, true)
spec.throttleAdjustmentPressed = true
ADS_ThrottleControl.update(vehicle)
equal(adjustmentTips, 1, "local adjustment offers the lesson immediately")
spec.throttleAdjustmentPressed = false

local warnings, running = 0, false
g_time = 100
g_i18n = {getText = function(_, key) return key end}
g_currentMission = {showBlinkingWarning = function(_, message, duration)
    equal(message, "ads_throttle_zero_warning", "vanilla warning uses translated text")
    equal(duration, 4000, "warning duration")
    warnings = warnings + 1
end}
vehicle.getIsMotorStarted = function() return running end
local warningsEnabled = true
AdvancedDamageSystem.getWarningMessagesEnabled = function() return warningsEnabled end
vehicle.getIsAIActive = function() return false end
vehicle.isUnderService = function() return false end
vehicle.directionMode = 2
spec.acceleratorPedalLimit, spec.fullThrottleOverridePressed = 0, false
local function checkWarning(axis, expected, message)
    vehicle.spec_drivable.axisForward = axis
    ADS_ThrottleControl.update(vehicle)
    equal(warnings, expected, message)
end
checkWarning(1, 0, "motor off")
running, headless = true, true
checkWarning(1, 0, "dedicated host")
headless, vehicle.entered = false, false
checkWarning(1, 0, "other driver")
vehicle.entered = true
checkWarning(-1, 0, "braking")
checkWarning(0, 0, "idle")
spec.fullThrottleOverridePressed = true
checkWarning(1, 0, "manual override")
spec.fullThrottleOverridePressed = false
checkWarning(0.35, 1, "analog pedal")
g_time = g_time + 9999
checkWarning(1, 1, "cooldown")
g_time = g_time + 1
vehicle.spec_drivable.cruiseControl.state = 1
checkWarning(0, 2, "cruise request after cooldown")
g_time = g_time + 10000
spec.acceleratorPedalLimit = 0.05
checkWarning(0, 2, "nonzero cap")
vehicle.spec_drivable.cruiseControl.state = 0
spec.acceleratorPedalLimit = 0
vehicle.directionMode, vehicle.movingDirection = 1, -1
vehicle.getAccelerationAxis = function(self)
    return math.max(self.spec_drivable.axisForward * self.movingDirection, 0)
end
checkWarning(1, 2, "braking while backing up")
warningsEnabled = false
checkWarning(-1, 2, "disabled warning messages")
warningsEnabled = true
checkWarning(-1, 3, "reverse acceleration with automatic direction changes")

-- F1 decoration adds the wheel label without altering shared native elements
-- or registering another input action that could intercept wheel events.
InputAction = {ADS_ADJUST_THROTTLE = "ADS_ADJUST_THROTTLE"}
g_i18n = {getText = function(_, key)
    equal(key, "ads_throttle_wheel_input", "wheel label uses localization")
    return "MOUSE WHEEL"
end}
local renderedElement
InputHelpDisplay = {drawInputHelpElement = function(_, x, y, element)
    renderedElement = element
    return y - 0.1
end}
ADS_ThrottleControl.installInputHelpHooks()
ADS_ThrottleControl.installInputHelpHooks()
local helpElement = {actionName = InputAction.ADS_ADJUST_THROTTLE,
    keys = {"ALT"}, buttons = {}, text = "ADS: Throttle limit"}
near(InputHelpDisplay.drawInputHelpElement({}, 0, 1, helpElement), 0.9,
    "F1 renderer return value is preserved")
equal(renderedElement.keys[1], "ALT + MOUSE WHEEL", "F1 shows the entire combination")
equal(helpElement.keys[1], "ALT", "native key data remains untouched")
equal(renderedElement.text, helpElement.text, "ADS caption is preserved")
local cachedElement = renderedElement
spec.throttleAdjustmentPressed = true
InputHelpDisplay.drawInputHelpElement({}, 0, 1, helpElement)
equal(renderedElement, cachedElement, "holding Alt preserves the static cached hint")
helpElement.keys = {"CTRL", "G"}
InputHelpDisplay.drawInputHelpElement({}, 0, 1, helpElement)
equal(renderedElement.keys[1], "CTRL + G + MOUSE WHEEL", "F1 respects changed modifier bindings")
local otherElement = {actionName = "CAMERA_SWITCH", keys = {"C"}}
InputHelpDisplay.drawInputHelpElement({}, 0, 1, otherElement)
equal(renderedElement, otherElement, "unrelated F1 rows are untouched")
local gamepadElement = {actionName = InputAction.ADS_ADJUST_THROTTLE, keys = {}, buttons = {}}
InputHelpDisplay.drawInputHelpElement({}, 0, 1, gamepadElement)
equal(renderedElement, gamepadElement, "controller glyph rows are untouched")
print("ADS_ThrottleControlTest: PASS")

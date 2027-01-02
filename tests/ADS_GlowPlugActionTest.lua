-- Exercise driver's preheat registration and R handover with the reversible fan.
g_currentModDirectory = ""
function source() end

local preheatAction, fanAction = "ADS_GLOW_PLUG_PREHEAT", "ADS_RADIATOR_FAN_REVERSAL"
InputAction = {ADS_GLOW_PLUG_PREHEAT = preheatAction, ADS_RADIATOR_FAN_REVERSAL = fanAction,
    TOGGLE_MOTOR_STATE = "TOGGLE_MOTOR_STATE", MOTOR_STATE_ON = "MOTOR_STATE_ON"}
MotorState = {OFF = 1, STARTING = 3, ON = 4}

dofile("scripts/ADS_Config.lua")
GS_PRIO_VERY_HIGH = 100
local headless, driver, now = false, false, 0
local requests, changes, warnings = 0, 0, {}
local keyTaken = false
dofile("scripts/ADS_Utils.lua")
ADS_Utils.isHeadlessServer = function() return headless end
ADS_Consumables = {registerMaintenanceState = function() end, hasReversibleFan = function() return true end,
    isConsumableInstalled = function() return true end}
ADS_Electrical = {areBatteryTerminalsDisconnected = function(v) return v.disconnected end}
ADS_VehiclePerformance = {
    ConditionRegistry = {DEAD_BATTERY = {state = {chargeThreshold = 0.001}}},
    onStartButtonAction = function() end,
    getColdStartDeficit = function(v) return math.max(0, 5 - v.temp), true end
}
ADS_GlowPlugEvent = {request = function(v) requests = requests + 1; return true end}
g_i18n = {getText = function(_, key) return key end}
g_currentMission = {showBlinkingWarning = function(_, message) table.insert(warnings, message) end}
dofile("scripts/core/ADS_GlowPlugs.lua")

local events = {}
local function assertExclusive()
    assert(not (events[preheatAction] and events[preheatAction].active
        and events[fanAction] and events[fanAction].active), "only one ADS action owns R")
end
g_inputBinding = {
    events = events,
    setActionEventActive = function(_, id, active)
        events[id].active = active
        if id == preheatAction or id == fanAction then changes = changes + 1 end
        assertExclusive()
    end,
    setActionEventText = function(_, id, text) events[id].text = text end,
    setActionEventTextVisibility = function(_, id, visible) events[id].visible = visible end,
    setActionEventTextPriority = function(_, id, priority) events[id].priority = priority end,
}

dofile("scripts/core/ADS_Specialization.lua")

local vehicle = {
    isClient = true, temp = 72,
    spec_motorized = {actionEvents = {}},
    spec_AdvancedDamageSystem = {components = {}, batterySoc = 1, startButtonActionEvents = {}, fanReversalActionEvents = {},
        throttleControlActionEvents = {}, glowPlugActionEvents = {}},
    getIsADSExcluded = function() return false end,
    getIsEnteredForInput = function() return driver end,
    getIsActiveForInput = function() return driver end,
    getMotorState = function(v) return v.running and MotorState.ON or MotorState.OFF end,
    getIsMotorStarted = function(v) return v.running == true end,
    isUnderService = function() return false end,
    clearActionEventsTable = function(_, actionEvents)
        for action in pairs(actionEvents) do
            events[action] = nil
            actionEvents[action] = nil
        end
    end,
    addActionEvent = function(_, actionEvents, action, target, callback, up, down, always, active)
        -- The game refuses an active event while another object holds the same key.
        if active and keyTaken and (action == preheatAction or action == fanAction) then return false, "" end
        events[action] = {active = active, target = target, callback = callback}
        actionEvents[action] = {actionEventId = action}
        if action == preheatAction then
            assert(up and down and always, "preheat tracks a hold and release")
        end
        assertExclusive()
        return true, action
    end,
}

local function register(active)
    AdvancedDamageSystem.onRegisterActionEvents(vehicle, active, active)
end

local function update(active)
    AdvancedDamageSystem.updateGlowPlugActionEvents(vehicle, active)
end

local function assertAvailable(action, expected)
    assert(events[action].active == expected and events[action].visible == expected,
        "input and F1 availability agree for " .. action)
end

local function input(value, delta)
    now = now + (delta or 0)
    g_time = now
    local action = events[preheatAction]
    assert(action.active)
    action.callback(action.target, preheatAction, value)
end

local spec = vehicle.spec_AdvancedDamageSystem
register(true)
assertAvailable(preheatAction, false)
assertAvailable(fanAction, false)
driver = true
update(true)
assert(events[preheatAction].active and not events[preheatAction].visible)
assertAvailable(fanAction, false)
spec.components = {glowPlugSet = {installed = false}, intakeAirHeater = {installed = false}}
register(true)
assert(events[preheatAction].active and not events[preheatAction].visible)
input(1)
input(1, 999)
assert(#warnings == 0)
input(1, 1)
input(1, 1000)
input(0)
assert(requests == 0 and #warnings == 1 and warnings[1] == "ads_preheat_not_equipped")
warnings = {}
vehicle.running = true
update(true)
assertAvailable(preheatAction, false)
assertAvailable(fanAction, true)
vehicle.running = false
spec.components.glowPlugSet = {installed = true}
update(true)
assertAvailable(preheatAction, true)
assertAvailable(fanAction, false)
assert(events[preheatAction].text == "ads_glow_plug_preheat_hint" and events[preheatAction].priority == GS_PRIO_VERY_HIGH)
input(1)
input(1, 1000)
input(1, 1000)
input(0)
assert(requests == 0 and #warnings == 0, "a warm engine shows no text over the screen")
assert(ADS_GlowPlugs.isNotNeeded(vehicle), "a warm engine answers with the lamp")
vehicle.running = true
assert(not ADS_GlowPlugs.isNotNeeded(vehicle), "starting the engine ends the flash")
vehicle.running = false
-- The request came one second before the last held input.
local flashDuration = ADS_Config.COMPONENTS.GLOW_PLUGS.INDICATOR.NOT_NEEDED_DURATION
g_time = now - 1000 + flashDuration - 1
assert(ADS_GlowPlugs.isNotNeeded(vehicle))
g_time = now - 1000 + flashDuration
assert(not ADS_GlowPlugs.isNotNeeded(vehicle), "holding the key does not extend the flash")
now = g_time
vehicle.temp = -5
vehicle.disconnected = true
input(1)
input(1, 1000)
input(0)
assert(requests == 0 and not ADS_GlowPlugs.isNotNeeded(vehicle) and warnings[1] == "ads_battery_terminals_disconnected_warning")
vehicle.disconnected = false
input(1)
input(1, 999)
input(0)
input(1, 20)
input(1, 999)
assert(requests == 0, "a tap and an interrupted hold do not preheat")
input(1, 1)
assert(requests == 1, "one full second requests automatic heating")
input(1, 500)
assert(requests == 1, "a pending server response cannot cause another request")
spec.glowPlugActive = true
update(true)
assert(events[preheatAction].active and not events[preheatAction].visible, "keep listening for release during the cycle")
assertAvailable(fanAction, false)
local previousChanges = changes
update(true)
assert(changes == previousChanges, "stable availability must not refresh action bindings")
spec.glowPlugActive = false
update(true)
assertAvailable(preheatAction, true)
input(1, 4000)
assert(requests == 1, "holding through the entire cycle cannot retrigger")
input(0)
input(1)
input(1, 1000)
input(0)
assert(requests == 2, "a new hold can repeat heating")

spec.components = {intakeAirHeater = {installed = true}}
update(true)
assertAvailable(preheatAction, true)
assert(events[preheatAction].text == "ads_intake_heater_preheat_hint", "F1 updates after a setup change")
input(1)
input(1, 1000)
assert(requests == 3)
spec.glowPlugActive, spec.glowPlugReady = true, true
update(true)
assert(not events[preheatAction].visible and not events[fanAction].active, "READY retains the key")
input(0)
input(1)
input(1, 1000)
spec.glowPlugActive, spec.glowPlugReady = false, false
update(true)
input(1, 500)
assert(requests == 3, "a hold begun in READY cannot retrigger after expiry")
input(0)
assertAvailable(preheatAction, true)

vehicle.running = true
update(true)
assertAvailable(fanAction, true)
assertAvailable(preheatAction, false)
spec.fanReversalHoldStart = 50
vehicle.running = false
update(true)
assertAvailable(preheatAction, true)
assertAvailable(fanAction, false)
assert(spec.fanReversalHoldStart == nil, "handover resets a partial fan hold")
input(1)
update(false)
assert(spec.glowPlugHoldStart == nil)
assertAvailable(preheatAction, false)
assertAvailable(fanAction, false)
register(false)
assert(events[preheatAction] == nil and events[fanAction] == nil, "leaving input clears both events")

-- A nearby object holding R while the driver gets in must not cost the preheat action.
keyTaken = true
register(true)
assertAvailable(preheatAction, true)
assertAvailable(fanAction, false)
keyTaken = false
input(1)
input(1, 1000)
input(0)
assert(requests == 4, "preheat works after entering beside an object that uses R")
register(false)

headless = true
register(true)
assert(events[preheatAction] == nil, "dedicated hosts do not access the player's preheat binding")

-- Draw the same HOLD prefix for both cab controls without changing the engine's cached key.
local file = assert(io.open("gui/hud/ADS_Hud.lua"))
local hud = file:read("*a")
file:close()
local start = assert(hud:find("local function drawCabHoldHint(", 1, true))
local finish = assert(hud:find("InputHelpDisplay.drawInputHelpElement =", start, true))
local draw = assert(loadstring(hud:sub(start, finish - 1) .. "return drawCabHoldHint"))()
utf8ToUpper = string.upper
g_i18n.getText = function(_, key) assert(key == "input_holdButton"); return "hold" end
local function readKey(_, x, y, element) return element.keys[1] end
for _, action in ipairs({preheatAction, fanAction, "OTHER"}) do
    local original = {actionName = action, keys = {"R"}}
    assert(draw({}, readKey, 0, 0, original) == (action == "OTHER" and "R" or "HOLD R"))
    assert(original.keys[1] == "R")
end
print("ADS glow plug action tests passed")

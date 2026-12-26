-- Only the in-world point starts placement. Clicking the package itself still picks it up.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
dofile("scripts/ADS_Config.lua")

local function noOp() end
Utils = {
    overwrittenFunction = function(original, replacement)
        return function(self, ...) return replacement(self, original, ...) end
    end,
    appendedFunction = function(original, after)
        return function(...) original(...); return after(...) end
    end
}
InputAction = {ACTIVATE_HANDTOOL = "primary", ADS_FIELD_INSPECTION = "inspect", ADS_CANISTER_GRIP = "grip",
    ADS_ITEM_HANDOVER = "handover", ADS_ITEM_DESTROY = "destroy"}
GS_PRIO_NORMAL, GS_PRIO_HIGH = 1, 2
local player = {
    isOwner = true, isControlled = true,
    getIsInVehicle = function() return false end,
    getHeldHandTool = function() end,
    getIsHoldingHandTool = function() return false end,
    getAreHandsHoldingObject = function() return false end
}
g_localPlayer, g_currentMission, g_time = player, {}, 0
g_i18n = {getText = function(_, text) return text end}
local events, nextId = {}, 0
local function register(_, action, target, callback, _, _, _, active)
    nextId = nextId + 1
    events[nextId] = {action = action, target = target, callback = callback, active = active}
    return true, nextId
end
g_inputBinding = {
    getContextName = function() return "player" end,
    beginActionEventsModification = noOp, endActionEventsModification = noOp,
    registerActionEvent = register,
    setActionEventActive = function(_, id, value) events[id].active = value end,
    setActionEventText = function(_, id, text) events[id].text = text end,
    setActionEventTextVisibility = noOp, setActionEventTextPriority = noOp
}
PlayerInputComponent = {INPUT_CONTEXT_NAME = "player", update = noOp, registerActionEvents = noOp,
    registerGlobalPlayerActionEvents = noOp}
HandTool = {addActionEvent = register, registerActionEvents = noOp}
HandToolHands = {onUpdate = noOp}

local package = {}
local aimed, active = nil, false
local startCount, cancelCount, confirmCount, pickupCount = 0, 0, 0, 0
ADS_HeaterDelivery = {
    INSTALL = "install", ACTION = "confirm", CANCEL = "cancel",
    isActive = function() return active end,
    start = function(box) assert(box == package); startCount = startCount + 1; active = true end,
    cancel = function() cancelCount = cancelCount + 1; active = false end,
    confirm = function() confirmCount = confirmCount + 1; active = false end
}

local marker = {item = package, label = "install", kind = "heaterMount"}
ADS_PlayerWorkshop = {isLocalWorking = function() return false end}
ADS_ServicePointHud = {
    updateCase = noOp, clearCase = noOp, getCaseChoice = noOp,
    update = noOp, clear = noOp, getFocus = noOp,
    getWorldControlFocus = function(p) assert(p == player); return aimed end,
    activateWorldControl = function(p, point, label)
        assert(p == player and point == marker and label == point.label)
        if aimed == point then ADS_HeaterDelivery.start(point.item) end
    end
}
dofile("scripts/input/ADS_PlayerInput.lua")
local input = {player = player}
local hands = {spec_hands = {}, getCarryingPlayer = function() return player end, getIsHeld = function() return true end}
PlayerInputComponent.registerActionEvents(input)
local _, primaryId = HandTool.addActionEvent(hands, InputAction.ACTIVATE_HANDTOOL, hands,
    function(_, _, value) assert(value == 0); pickupCount = pickupCount + 1 end, true, false, false, true)
local grip, primary = nil, events[primaryId]
for _, event in pairs(events) do
    if event.action == "grip" then grip = event end
end
local function tick()
    g_time = g_time + 100
    PlayerInputComponent.update(input, 100)
    HandToolHands.onUpdate(hands)
end
local function leftClick()
    primary.callback(hands, "primary", 1)
    primary.callback(hands, "primary", 0)
end

tick()
assert(not grip.active)
leftClick()
assert(pickupCount == 1 and startCount == 0)
aimed = marker
tick()
assert(not grip.active and primary.text == "install")
grip.callback(input, "grip", 1)
assert(not active and startCount == 0)
primary.callback(hands, "primary", 1)
aimed = nil
primary.callback(hands, "primary", 0)
assert(not active and startCount == 0 and pickupCount == 1)
aimed = marker
leftClick()
tick()
assert(active and startCount == 1 and grip.text == "cancel" and primary.text == "confirm")
grip.callback(input, "grip", 1)
assert(not active and cancelCount == 1 and confirmCount == 0)
tick()
leftClick()
local shutterCalls = 0
ADS_DailyShutters = {useFocus = function() shutterCalls = shutterCalls + 1; return true end}
leftClick()
assert(not active and confirmCount == 1 and pickupCount == 1 and shutterCalls == 0)
ADS_DailyShutters = nil
aimed = nil
tick()
leftClick()
assert(not grip.active and pickupCount == 2)
print("ADS heater delivery input passed")

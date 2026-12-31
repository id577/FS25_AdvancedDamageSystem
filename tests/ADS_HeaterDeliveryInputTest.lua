-- Bare hands can pick up the carton. Installation starts from the wrench's marker.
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
    getHeldHandTool = function(self) return self.tool end,
    getIsHoldingHandTool = function(self) return self.tool ~= nil end,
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

local delivery = ADS_HeaterDelivery

local wrench = setmetatable({
    getIsHeld = function(self) return player.tool == self end,
    getIsActiveForInput = function(self) return player.tool == self end,
    getCarryingPlayer = function() return player end
}, {__index = HandTool})
ADS_PlayerWorkshop = {isLocalWorking = function() return false end,
    isImpactWrench = function(tool) return tool == wrench end, findWorkVehicle = noOp}
local returning
ADS_ServicePointHud = {
    updateCase = noOp, clearCase = noOp, getCaseChoice = noOp,
    update = noOp, clear = noOp,
    getFocus = function()
        if aimed and player.tool == wrench then return package, nil, delivery.INSTALL end
    end,
    getWorldControlFocus = function() return returning end,
    activateWorldControl = function() error("preview left-click must not return the wrench") end,
    startAction = function(p)
        assert(p == player and aimed and player.tool == wrench)
        delivery.start(package)
        return true
    end
}
dofile("scripts/input/ADS_PlayerInput.lua")
local input = {player = player}
player.inputComponent = input
local hands = {spec_hands = {}, getCarryingPlayer = function() return player end, getIsHeld = function() return player.tool == nil end}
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
local function leftClick(tool)
    assert(primary.active)
    primary.callback(tool, "primary", 1)
    primary.callback(tool, "primary", 0)
end

aimed = true
tick()
assert(not grip.active)
leftClick(hands)
assert(pickupCount == 1 and startCount == 0)
player.tool, events[primaryId] = wrench, nil
HandTool.registerActionEvents(wrench)
for _, event in pairs(events) do
    if event.action == "primary" then primary = event end
end
tick()
assert(not grip.active and primary.active and primary.text == "install")
leftClick(wrench)
tick()
assert(active and startCount == 1 and grip.text == "cancel" and primary.text == "confirm")
grip.callback(input, "grip", 1)
assert(not active and cancelCount == 1 and confirmCount == 0)
tick()
leftClick(wrench)
returning = {returning = true, tool = wrench, kind = "holder"}
leftClick(wrench)
assert(not active and confirmCount == 1 and pickupCount == 1)
returning, aimed = nil, false
tick()
assert(not grip.active and not primary.active)

local woActive, busy
ADS_WasteOilDelivery = {
    INSTALL = "unpack WO-8", ACTION = "confirm WO-8", CANCEL = "cancel WO-8",
    isActive = function() return woActive end,
    isBusy = function() return busy end,
    start = function(box) assert(box == package); startCount = startCount + 1; woActive = true end,
    cancel = function() woActive = false end,
    confirm = function() confirmCount = confirmCount + 1; woActive, busy = false, true end
}
delivery, aimed = ADS_WasteOilDelivery, true
tick()
assert(primary.active and primary.text == "unpack WO-8")
leftClick(wrench)
tick()
assert(woActive and grip.text == "cancel WO-8" and primary.text == "confirm WO-8")
leftClick(wrench)
tick()
assert(not woActive and busy and confirmCount == 2 and not grip.active)
leftClick(wrench)
assert(startCount == 3 and confirmCount == 2, "A pending exchange owns the wrench click")
busy = false
tick()
assert(not grip.active and primary.active and primary.text == "unpack WO-8")

print("ADS heater and WO-8 delivery input passed")

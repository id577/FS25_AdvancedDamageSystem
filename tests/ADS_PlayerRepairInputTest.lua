-- Real player-input hooks: preparation timing, cancellation and hint gating.
-- Run: node tmp/lua-check/run-lua.js tests/ADS_PlayerRepairInputTest.lua
dofile("tests/ADS_PlayerWorkshopTest.lua")

local function equal(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

local callbacks, actions, events = {}, {}, {}
local context = "player"
g_inputBinding = {
    getContextName = function() return context end,
    beginActionEventsModification = function() end,
    endActionEventsModification = function() end,
    registerActionEvent = function(_, name, target, callback, triggerUp, triggerDown, triggerAlways, startActive)
        local eventId = name .. ":" .. tostring(target)
        callbacks[name] = function(value) callback(target, name, value) end
        events[eventId] = {name = name, target = target, callback = callbacks[name]}
        actions[eventId] = startActive
        return true, eventId
    end,
    setActionEventActive = function(_, name, active) actions[name] = active end,
    setActionEventText = function() end,
    setActionEventTextPriority = function() end,
    setActionEventTextVisibility = function() end
}
InputAction = {ADS_FIELD_INSPECTION = "inspection", ADS_CANISTER_GRIP = "grip", ADS_ITEM_HANDOVER = "handover",
    ACTIVATE_HANDTOOL = "activate", ACTIVATE_HANDTOOL_SECONDARY = "putDown", ADS_ITEM_DESTROY = "destroy"}
GS_PRIO_NORMAL, GS_PRIO_HIGH, GS_PRIO_VERY_HIGH, GS_PRIO_LOW = 1, 2, 3, 0
Utils = {
    overwrittenFunction = function(original, wrapper)
        return function(self, ...) return wrapper(self, original, ...) end
    end,
    appendedFunction = function(original, appended)
        return function(self, ...) original(self, ...); return appended(self, ...) end
    end
}
PlayerInputComponent = {INPUT_CONTEXT_NAME = "player", update = function() end,
    registerActionEvents = function() end, registerGlobalPlayerActionEvents = function() end}
HandTool = {registerActionEvents = function() end}
local progress, hint, shown, contextHint = nil, nil, 0, nil
ADS_Hud = {
    setFieldInspectionActivity = function(value) progress = value end,
    clearFieldInspectionActivity = function() progress = nil end,
    setHandActionHint = function(text) hint = text end,
    clearHandActionHint = function() hint = nil end,
    showNotification = function() end,
    showHandActionContext = function(_, _, _, text) contextHint = text end
}
ADS_WorkshopDialog = {show = function(vehicle, workshop)
    equal(workshop, AdvancedDamageSystem.WORKSHOP.PLAYER, "opens self-service")
    shown = shown + 1
end}
local vehicle = {spec_AdvancedDamageSystem = {},
    rootNode = {x = 0, y = 0, z = 0}, size = {width = 3, length = 6},
    getOwnerFarmId = function() return 1 end}
ADS_Main.vehicles = {vehicle}
local wrench = {configFileName = "objects/toolBox/impactWrench.xml"}
local player = {isOwner = true, isControlled = true, currentHandTool = wrench,
    rootNode = {x = 3, y = 0, z = 0},
    getIsInVehicle = function() return false end,
    getAreHandsHoldingObject = function() return false end,
    getIsHoldingHandTool = function(self) return self.currentHandTool ~= nil end,
    getHeldHandTool = function(self) return self.currentHandTool end,
    getPosition = function(self) return self.rootNode.x, self.rootNode.y, self.rootNode.z end}
local input = {player = player}
player.inputComponent = input
dofile("scripts/input/ADS_PlayerInput.lua")
PlayerInputComponent.registerActionEvents(input)
equal(callbacks.activate, nil, "player input does not reserve the held item's primary action")
g_time = 0
local function tick(dt)
    g_currentDt = dt
    g_time = g_time + dt
    hint = nil
    PlayerInputComponent.update(input, dt)
end
local function beginPreparation()
    callbacks.inspection(0)
    tick(300)
    for _ = 1, 6 do
        tick(100)
        callbacks.inspection(1)
    end
    equal(progress, 0, "hold starts preparation")
    callbacks.inspection(0)
end

tick(250)
-- The R hold has no context prompt: the wrench wheel offers the window too.
equal(contextHint, nil, "idle wrench shows no self-service prompt")
beginPreparation()
tick(900)
equal(shown, 0, "window stays closed before one second")
equal(progress, 0.9, "preparation progress")
-- Updating another player's input must not cancel the local activity.
PlayerInputComponent.update({player = {isOwner = false}}, 100)
equal(progress, 0.9, "remote input leaves local preparation intact")
tick(100)
equal(shown, 1, "window opens after one second even after release")
equal(progress, nil, "completion clears activity")

beginPreparation()
player.rootNode.x = 5
tick(250)
equal(progress, nil, "leaving body zone cancels")
player.rootNode.x = 3
beginPreparation()
player.currentHandTool = nil
tick(10)
equal(progress, nil, "putting wrench away cancels immediately")
player.currentHandTool = wrench
beginPreparation()
vehicle.spec_AdvancedDamageSystem.workOrder = {status = ADS_Maintenance.WORK_ORDER_STATUS.RUNNING}
tick(250)
equal(progress, nil, "a newly started order cancels preparation")
tick(250)
equal(hint, nil, "running order suppresses bottom hint")
vehicle.spec_AdvancedDamageSystem.workOrder = nil
vehicle.spec_AdvancedDamageSystem.fieldInspection = {isActive = true}
tick(250)
equal(hint, nil, "inspection suppresses bottom hint")
vehicle.spec_AdvancedDamageSystem.fieldInspection.isActive = false
beginPreparation()
context = "menu"
tick(10)
equal(progress, nil, "leaving player input context cancels")
equal(shown, 1, "cancelled preparations never open a window")
print("ADS_PlayerRepairInput: timing, cancellation and hints passed")

-- Reproduce a native holder pickup while R is still down. The newly enabled
-- repair action must not activate that holder again on release.
context = "player"
player.currentHandTool = nil
tick(250)
callbacks.inspection(0)
local holderActivations = 0
g_currentMission.activatableObjectsSystem = {currentActivatableObject = {}, onActivateObjectInput = function()
    holderActivations = holderActivations + 1
    if player.currentHandTool == wrench then
        player.currentHandTool = nil
    else
        player.currentHandTool = wrench
    end
end}
g_currentMission.activatableObjectsSystem.onActivateObjectInput()
tick(30)
callbacks.inspection(1)
tick(30)
callbacks.inspection(0)
equal(holderActivations, 1, "taking wrench does not reactivate holder on release")
equal(player.currentHandTool, wrench, "picked-up wrench remains in hand")
tick(300)
callbacks.inspection(1)
callbacks.inspection(0)
equal(holderActivations, 2, "a separate short R still returns wrench deliberately")
equal(player.currentHandTool, nil, "explicit return still works")
tick(30)
callbacks.inspection(1)
callbacks.inspection(0)
equal(holderActivations, 2, "return gesture cannot immediately pick wrench up again")
print("ADS_PlayerRepairInput: holder pickup/return gesture regression passed")

-- Native tool lifecycle: the wrench owns its work action, and putting it
-- away removes that event before a battery/filter registers its own input.
local wrenchEventCounts = {}
wrench.getIsHeld = function(self) return player.currentHandTool == self end
wrench.getIsActiveForInput = wrench.getIsHeld
wrench.getCarryingPlayer = function() return player end
wrench.addActionEvent = function(self, actionName, ...)
    if self == wrench then
        wrenchEventCounts[actionName] = (wrenchEventCounts[actionName] or 0) + 1
    end
    return g_inputBinding:registerActionEvent(actionName, ...)
end
player.currentHandTool = wrench
HandTool.registerActionEvents(wrench)
local workEventId = InputAction.ACTIVATE_HANDTOOL .. ":" .. tostring(wrench)
equal(events[workEventId].target, wrench, "work action belongs to wrench")
equal(actions[workEventId], false, "work action starts inactive")
equal(wrenchEventCounts[InputAction.ACTIVATE_HANDTOOL], 1, "wrench registers one primary work event")
equal(wrenchEventCounts[InputAction.ACTIVATE_HANDTOOL_SECONDARY], nil, "ADS_PlayerInput does not duplicate secondary handtool action on wrench")

local requested
ADS_PlayerWorkshop.getRunningSelfServiceOrder = function() return {status = "running"} end
ADS_PlayerWorkshop.hasActiveWork = function() return false end
ADS_PlayerWorkshop.getWorkBlockText = function() return nil end
ADS_PlayerWorkshop.requestSession = function(target, start) requested = {target, start} end
tick(250)
equal(actions[workEventId], true, "wrench can start a self-service order")
events[workEventId].callback(1)
equal(requested[1], vehicle, "wrench starts work on targeted vehicle")
equal(requested[2], true, "work start request")
ADS_PlayerWorkshop.localSession = {vehicle = vehicle}
events[workEventId].callback(1)
equal(requested[2], false, "wrench can stop work")
ADS_PlayerWorkshop.localSession = nil

local installedTargetId
ADS_Canisters = {
    getPutDownText = function() return "put down" end,
    isPartHandTool = function(tool) return tool ~= nil and tool.targetId ~= nil end,
    isInstallInProgress = function() return false end,
    isCanisterHandTool = function() return false end,
    getTargetCanister = function() return nil end
}
ADS_ServicePointHud = {
    getFocus = function() return {}, nil, "install" end,
    startAction = function(owner) installedTargetId = owner:getHeldHandTool().targetId end,
    update = function() end, clear = function() end,
    updateCase = function() end, clearCase = function() end,
    getCaseChoice = function() end
}
dofile("scripts/items/ADS_CanisterHandTool.lua")
for _, targetId in ipairs({"battery", "airFilter"}) do
    -- HandTool:clearActionEvents removes the previous wrench event.
    events[workEventId], actions[workEventId] = nil, nil
    local part = {targetId = targetId, addActionEvent = wrench.addActionEvent,
        getIsActiveForInput = function() return true end,
        getIsHeld = function() return true end, getCarryingPlayer = function() return player end,
        ["spec_ADS_TEST.adsCanisterHandTool"] = {canPour = false}}
    player.currentHandTool = part
    HandTool.registerActionEvents(part)
    local primaryEventId = InputAction.ACTIVATE_HANDTOOL .. ":" .. tostring(part)
    local pointAction = events[primaryEventId]
    equal(pointAction ~= nil, true, "the service point owns the primary action for " .. targetId)
    adsCanisterHandTool.onRegisterActionEvents(part)
    equal(events[primaryEventId], pointAction, "the hand tool preserves the service-point action")
    tick(250)
    equal(actions[primaryEventId], true, "player update preserves " .. targetId .. " action")
    events[primaryEventId].callback(1)
    equal(installedTargetId, targetId, "primary click installs " .. targetId)
end
player.currentHandTool = wrench
HandTool.registerActionEvents(wrench)
tick(250)
equal(actions[workEventId], true, "wrench work action returns after carrying parts")
do
    local released = false
    local origIsMiniGameActive = ADS_PlayerWorkshop.isMiniGameActive
    local origRequestRelease = ADS_Canisters.requestRelease
    local origRequestPourStop = ADS_Canisters.requestPourStop
    ADS_Canisters.requestRelease = function() released = true end
    ADS_Canisters.requestPourStop = function() end
    wrench["spec_ADS_TEST.adsCanisterHandTool"] = {isToolProxy = true}
    adsCanisterHandTool.onRegisterActionEvents(wrench)
    equal(wrenchEventCounts[InputAction.ACTIVATE_HANDTOOL_SECONDARY], 1,
        "secondary action on wrench is registered once by ADS_CanisterHandTool")
    requested = nil
    ADS_PlayerWorkshop.isMiniGameActive = function() return true end
    ADS_PlayerWorkshop.localSession = {vehicle = vehicle}
    local oldInput, oldText = ADS_PlayerWorkshop.onMiniGameInput, g_inputBinding.setActionEventText
    local choice, presses, clicks, hintText = nil, {}, 0
    ADS_PlayerWorkshop.onMiniGameInput = function(pressed) presses[#presses + 1] = pressed end
    ADS_ServicePointHud.getMiniGameAction = function() return choice end
    ADS_ServicePointHud.clickMiniGameAction = function()
        if choice == nil then return false end
        clicks = clicks + 1
        return true
    end
    g_inputBinding.setActionEventText = function(_, id, text) if id == workEventId then hintText = text end end
    events[workEventId].callback(1)
    choice = "ads_ws_cancel_work"
    tick(16)
    equal(hintText, choice, "wrench help follows the focused cancel button")
    events[workEventId].callback(0)
    equal(presses[1], true, "bolt press reaches the mini-game")
    equal(presses[2], false, "release over Cancel work still finishes the bolt")
    equal(clicks, 0, "release cannot cancel the order")
    events[workEventId].callback(1)
    equal(clicks, 1, "a separate press activates Cancel work")
    equal(#presses, 2, "button press does not also trigger the mini-game")
    ADS_PlayerWorkshop.onMiniGameInput, g_inputBinding.setActionEventText = oldInput, oldText
    ADS_ServicePointHud.getMiniGameAction, ADS_ServicePointHud.clickMiniGameAction = nil, nil
    adsCanisterHandTool.onPutDownAction(wrench, InputAction.ACTIVATE_HANDTOOL_SECONDARY, 1)
    equal(requested ~= nil and requested[1] == vehicle and requested[2] == false, true,
        "RMB stops dismantle mini-game instead of putting wrench down")
    equal(released, false, "RMB does not release wrench while dismantle mini-game stops")
    ADS_PlayerWorkshop.isMiniGameActive = origIsMiniGameActive
    ADS_PlayerWorkshop.localSession = nil
    ADS_Canisters.requestRelease = origRequestRelease
    ADS_Canisters.requestPourStop = origRequestPourStop
end
print("ADS_PlayerRepairInput: wrench and held-part primary actions passed")

-- Loaded battery/filter pallets must offer extraction on R and sale on G
-- together. Keep the actual player-input hooks so the old R suppression
-- fails this regression even when the handover target is unchanged.
local gripTarget, handoverTarget, gripped, handedOver
local handoverCalls = 0
local ctrlPressed, inVehicle = false, false
Input = {KEY_lctrl = 1, KEY_rctrl = 2, isKeyPressed = function() return ctrlPressed end}
player.currentHandTool = nil
player.getIsInVehicle = function() return inVehicle end
ADS_Canisters = {
    isPartHandTool = function() return false end,
    isCanisterHandTool = function() return false end,
    getTargetCanister = function() return gripTarget end,
    getTakeInHandText = function() return "take part from pallet" end,
    requestGrip = function(_, object) gripped = object end
}
ADS_OilBarrels = {
    getHandoverActionText = function() return handoverTarget ~= nil and "sell or dispose" or nil end,
    requestHandover = function()
        handedOver = handoverTarget
        handoverCalls = handoverCalls + 1
    end
}
local gripEventId = InputAction.ADS_CANISTER_GRIP .. ":" .. tostring(input)
local handoverEventId = InputAction.ADS_ITEM_HANDOVER .. ":" .. tostring(input)
for _, kind in ipairs({"batteryPallet", "airFilterPallet", "looseBattery", "looseAirFilter", "sparePartsBox", "usedOil", "usedCoolant"}) do
    local object = {kind = kind}
    handoverTarget = object
    local hasGrip = kind == "batteryPallet" or kind == "airFilterPallet"
        or kind == "looseBattery" or kind == "looseAirFilter"
    gripTarget = hasGrip and object or nil
    gripped, handedOver = nil, nil
    tick(250)
    equal(actions[gripEventId], hasGrip, "R interaction is independent of sale for " .. kind)
    equal(actions[handoverEventId], true, "G sale is available for " .. kind)
    if hasGrip then
        callbacks.grip(1)
        equal(gripped, object, "R requests grip/extraction of " .. kind)
        equal(handedOver, nil, "R never requests sale of " .. kind)
    end
    callbacks.handover(1)
    equal(handedOver, object, "G requests sale/disposal of " .. kind)
end
local beforeInvalidHandover = handoverCalls
callbacks.handover(0)
equal(handoverCalls, beforeInvalidHandover, "releasing G never repeats the sale")
ctrlPressed = true
callbacks.handover(1)
equal(handoverCalls, beforeInvalidHandover, "Ctrl+G does not also trigger the G sale")
ctrlPressed, inVehicle = false, true
tick(250)
equal(actions[handoverEventId], false, "entering a vehicle hides G")
callbacks.handover(1)
equal(handoverCalls, beforeInvalidHandover, "stale G callback cannot sell from the cab")
inVehicle, handoverTarget = false, nil
tick(250)
equal(actions[handoverEventId], false, "looking away hides G")
callbacks.handover(1)
equal(handoverCalls, beforeInvalidHandover, "looking away rejects an outdated G press")
print("ADS_PlayerRepairInput: independent R interaction and G handover regressions passed")

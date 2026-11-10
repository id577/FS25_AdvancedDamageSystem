-- Reproduce native holder transfers enabling ADS's shared R action during
-- the tail of a press; only a fresh gesture may take a stored hand tool.
local callbacks = {}
dofile("scripts/core/ADS_ServicePoints.lua")
InputAction = {ADS_FIELD_INSPECTION = "inspection", ADS_CANISTER_GRIP = "grip", ADS_ITEM_HANDOVER = "handover",
    ACTIVATE_OBJECT = "activateObject", ACTIVATE_HANDTOOL = "activate"}
GS_PRIO_NORMAL, GS_PRIO_HIGH = 1, 2
Utils = {
    overwrittenFunction = function(original, wrapper)
        return function(self, ...) return wrapper(self, original, ...) end
    end,
    appendedFunction = function(original, after)
        return function(...) original(...); return after(...) end
    end
}
PlayerInputComponent = {INPUT_CONTEXT_NAME = "player", update = function() end,
    registerActionEvents = function() end, registerGlobalPlayerActionEvents = function() end}
HandTool = {registerActionEvents = function() end}
g_inputBinding = {
    getContextName = function() return "player" end,
    beginActionEventsModification = function() end, endActionEventsModification = function() end,
    registerActionEvent = function(_, name, target, callback)
        callbacks[name] = function(value) callback(target, name, value) end
        return true, name
    end,
    setActionEventActive = function() end, setActionEventText = function() end,
    setActionEventTextPriority = function() end, setActionEventTextVisibility = function() end
}
g_i18n = {getText = function(_, key) return key end}
local vehicle = {rootNode = 1, spec_AdvancedDamageSystem = {}}
local player = {isOwner = true, isControlled = true,
    getIsInVehicle = function() return false end,
    getAreHandsHoldingObject = function() return false end,
    getIsHoldingHandTool = function(self) return self.currentHandTool ~= nil end,
    getHeldHandTool = function(self) return self.currentHandTool end}
local input = {player = player}
local cart, aimedCart = {}, nil
ADS_OilDrainCart = {
    updateLookInput = function() end,
    getLookAction = function(owner)
        if aimedCart == cart and owner == player then
            return cart, "ads_oil_drain_cart_insert"
        end
    end
}
g_currentMission = {activatableObjectsSystem = {}}
g_time = 0
local function tick(dt)
    g_time, g_currentDt = g_time + dt, dt
    PlayerInputComponent.update(input, dt)
end
local function equal(actual, expected, message)
    assert(actual == expected, message .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end
dofile("scripts/input/ADS_PlayerInput.lua")
PlayerInputComponent.registerActionEvents(input)
local holderActivations = 0
-- Returning tethered tools can enable the inspection action while
-- the same R gesture is still down. It must not take that tool again.
local cables = {configFileName = "objects/mobileCharger/chargerJumperCables.xml"}
vehicle.getIsADSExcluded = function() return false end
player.targeter = {getClosestTargetedNodeFromType = function() return vehicle.rootNode end}
g_currentMission.getNodeObject = function() return vehicle end
local holderAction = {getIsActivatable = function() return true end}
g_currentMission.activatableObjectsSystem.currentActivatableObject = holderAction
g_currentMission.activatableObjectsSystem.onActivateObjectInput = function()
    holderActivations = holderActivations + 1
    if player.currentHandTool == cables then player.currentHandTool = nil
    else player.currentHandTool = cables end
end
player.currentHandTool = cables
tick(30)
callbacks.inspection(0)
local beforeReturn = holderActivations
-- Native R stores the clamps. The newly available inspection callback gets
-- the tail of that press, followed by release.
player.currentHandTool = nil
tick(30)
callbacks.inspection(1)
tick(30)
callbacks.inspection(0)
equal(holderActivations, beforeReturn, "returning clamps does not forward R release to take")
equal(player.currentHandTool, nil, "returned clamps stay at the charger")
-- A deliberate new R gesture still reaches the same native holder action.
tick(300)
callbacks.inspection(1)
callbacks.inspection(0)
equal(holderActivations, beforeReturn + 1, "a fresh R takes clamps normally")
equal(player.currentHandTool, cables, "deliberate pickup retains clamps")
-- Also cover a tool return between callbacks, before the next player tick.
tick(30)
callbacks.inspection(0)
player.currentHandTool = nil
callbacks.inspection(1)
callbacks.inspection(0)
equal(holderActivations, beforeReturn + 1, "callback ordering cannot replay a return")
tick(300)
callbacks.inspection(0)
-- Looking at a different action during a short R must not execute that new
-- target. Looking alone and idle release callbacks never activate anything.
callbacks.inspection(1)
g_currentMission.activatableObjectsSystem.currentActivatableObject = {}
callbacks.inspection(0)
equal(holderActivations, beforeReturn + 1, "changing gaze does not activate a new holder")
callbacks.inspection(0)
equal(holderActivations, beforeReturn + 1, "idle callbacks cannot take clamps")
-- An action invalidated during a press cannot be invoked on release.
g_currentMission.activatableObjectsSystem.currentActivatableObject = holderAction
local canActivate = true
holderAction.getIsActivatable = function() return canActivate end
callbacks.inspection(1)
canActivate = false
callbacks.inspection(0)
equal(holderActivations, beforeReturn + 1, "invalidated action is not forwarded")
canActivate = true
-- Preserve the engine's older fallback path when it has no input dispatcher.
g_currentMission.activatableObjectsSystem.onActivateObjectInput = nil
holderAction.run = function() holderActivations = holderActivations + 1 end
callbacks.inspection(1)
callbacks.inspection(0)
equal(holderActivations, beforeReturn + 2, "same-action short press retains direct-run fallback")
-- A held R retains inspection behavior and consumes its later release.
local inspections = 0
vehicle.startFieldVisualInspectionProcess = function()
    inspections = inspections + 1
    return false
end
for _ = 1, 6 do
    tick(100)
    callbacks.inspection(1)
end
callbacks.inspection(0)
equal(inspections, 1, "long press still requests inspection once")
equal(holderActivations, beforeReturn + 2, "inspection hold never takes clamps on release")

-- The drain cart now owns the native holder action even when the player
-- has an inspectable vehicle behind it.
aimedCart = cart
for _ = 1, 6 do
    tick(100)
    callbacks.inspection(1)
end
callbacks.inspection(0)
equal(inspections, 1, "the native drain cart action does not also start inspection")
print("ADS_PlayerHolderInputTest: PASS")

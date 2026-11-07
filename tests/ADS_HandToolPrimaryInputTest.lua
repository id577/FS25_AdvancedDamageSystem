-- Primary actions belong to the currently held tool. Player-context
-- registration and later player ticks must not replace or disable them.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
dofile("scripts/ADS_Config.lua")
dofile("scripts/items/ADS_HandTools.lua")
dofile("scripts/items/ADS_CanisterHandTool.lua")
dofile("scripts/items/ADS_OilGunHandTool.lua")
InputAction = {ACTIVATE_HANDTOOL = "primary", ACTIVATE_HANDTOOL_SECONDARY = "secondary",
    ADS_ITEM_DESTROY = "destroy", ADS_FIELD_INSPECTION = "inspection", ADS_CANISTER_GRIP = "grip",
    ADS_ITEM_HANDOVER = "handover"}
GS_PRIO_NORMAL, GS_PRIO_HIGH, GS_PRIO_VERY_HIGH, GS_PRIO_LOW = 1,2,3,0
Utils = {
    overwrittenFunction = function(old, replacement)
        return function(self, ...) return replacement(self, old, ...) end
    end,
    appendedFunction = function(old, after) return function(...) old(...); return after(...) end end
}
local events, nextEvent = {}, 0
local player = {isOwner = true, isControlled = true,
    getIsInVehicle = function() return false end,
    getAreHandsHoldingObject = function() return false end,
    getIsHoldingHandTool = function(self) return self.currentHandTool ~= nil and self.currentHandTool.spec_hands == nil end,
    getHeldHandTool = function(self) if self:getIsHoldingHandTool() then return self.currentHandTool end end}
local input = {player = player}
player.inputComponent = input
g_currentMission, g_localPlayer = {}, player
g_time = 0
g_inputBinding = {
    getContextName = function() return "player" end,
    beginActionEventsModification = function() end, endActionEventsModification = function() end,
    registerActionEvent = function(_, action, target, callback, up, down, always, active)
        assert(action ~= "primary" or target ~= input, "player input must never register the tools' primary action")
        nextEvent = nextEvent + 1
        events[nextEvent] = {action = action, target = target, callback = callback, active = active, up = up, down = down}
        return true, nextEvent
    end,
    setActionEventActive = function(_, id, active)
        assert(events[id], "cannot change a primary event removed by the tool lifecycle")
        events[id].active = active
    end,
    setActionEventText = function(_, id, text) events[id].text = text end,
    setActionEventTextPriority = function() end,
    setActionEventTextVisibility = function() end
}
g_i18n = {getText = function(_, key) return key end}
HandTool = {
    addActionEvent = function(self, ...)
        local ok, id = g_inputBinding:registerActionEvent(...)
        self.actionIds[#self.actionIds + 1] = id
        return ok, id
    end,
    registerActionEvents = function(self) self.register(self) end
}
PlayerInputComponent = {INPUT_CONTEXT_NAME = "player", update = function() end,
    registerActionEvents = function() end, registerGlobalPlayerActionEvents = function() end}
HandToolHands = {onUpdate = function() end}
local pourStart, pourStop, gunStart, gunStop, connections = 0,0,0,0,0
ADS_Canisters = {getPutDownText = function() return "put down" end,
    isCanisterHandTool = function() return false end, getTargetCanister = function() return nil end,
    requestPourStart = function() pourStart = pourStart + 1 end,
    requestPourStop = function() pourStop = pourStop + 1 end}
ADS_OilBarrels = {getHandoverActionText = function() return nil end, requestGunPourStart = function() gunStart = gunStart + 1 end,
    requestGunPourStop = function() gunStop = gunStop + 1 end}
ADS_JumperCablesEvent = {sendRequest = function(_, state) assert(state == "jumperInteract"); connections = connections + 1 end}
ADS_MobileCharger = {getDisconnectTarget = function() return nil end}
local vehicle = {spec_AdvancedDamageSystem = {}}
getWorldTranslation = function() return 0,0,0 end
localDirectionToWorld = function() return 0,0,-1 end
raycastAll = function(_, _, _, _, _, _, _, _, tool)
    tool["spec_ADS_TEST.adsHandTools"].raycastVehicle = vehicle
end
local function newTool(register)
    return setmetatable({actionIds = {}, register = register,
        getIsHeld = function(self) return player.currentHandTool == self end,
        getIsActiveForInput = function(self) return player.currentHandTool == self end,
        getCarryingPlayer = function() return player end}, {__index = HandTool})
end
dofile("scripts/input/ADS_PlayerInput.lua")
local function tick()
    g_time = g_time + 100
    PlayerInputComponent.update(input, 100)
end
local function clearTool()
    local current = player.currentHandTool
    if current ~= nil then for _, id in ipairs(current.actionIds) do events[id] = nil end end
    player.currentHandTool = nil
end
local function equip(tool)
    clearTool()
    player.currentHandTool = tool
    HandTool.registerActionEvents(tool)
    -- Context rebuilding used to install the global charger binding after
    -- the held tool had already installed its own primary callback.
    PlayerInputComponent.registerActionEvents(input)
    tick()
end
local function click(tool)
    local primary
    for _, event in pairs(events) do
        if event.action == "primary" then
            assert(event.target == tool, "primary event belongs to current tool only")
            assert(primary == nil, "only one owner reserves primary input")
            primary = event
        end
    end
    assert(primary and primary.active, "tool's primary action remains active")
    primary.callback(tool, "primary", 1)
    primary.callback(tool, "primary", 0)
end
local canister = newTool(adsCanisterHandTool.onRegisterActionEvents)
canister["spec_ADS_TEST.adsCanisterHandTool"] = {canPour = true}
equip(canister); click(canister)
assert(pourStart == 1 and pourStop == 1, "canister starts and stops pouring")
local gun = newTool(ADS_OilGunHandTool.onRegisterActionEvents)
gun["spec_ADS_TEST.adsOilGunHandTool"] = {}
equip(gun); click(gun)
assert(gunStart == 1 and gunStop == 1, "dispenser gun starts and stops pumping")
local grease = newTool(adsHandTools.onRegisterActionEvents)
grease["spec_ADS_TEST.adsHandTools"] = {toolKind = "greaseGun", isActive = true,
    activateText = "grease", greaseUse = {phase = "detaching"}}
equip(grease)
local pressed
for _, event in pairs(events) do if event.action == "primary" then pressed = event end end
pressed.callback(grease, "primary", 1)
assert(grease["spec_ADS_TEST.adsHandTools"].activatePressed, "grease gun receives held press")
pressed.callback(grease, "primary", 0)
assert(not grease["spec_ADS_TEST.adsHandTools"].activatePressed, "grease gun receives release")
local cables = newTool(adsHandTools.onRegisterActionEvents)
cables["spec_ADS_TEST.adsHandTools"] = {toolKind = "jumperCables", isActive = true,
    activateText = "connect", raycastNode = 1}
equip(cables); click(cables)
assert(connections == 1, "jumper clamps still send a connection request")
-- Hands use one native event; switching away removes it before the next tool
-- registers. No player tick may touch that removed event.
local pickups = 0
local hands = newTool(function(self)
    local _, id = self:addActionEvent("primary", self, function() pickups = pickups + 1 end,
        true, false, false, true)
    self.spec_hands.pickUpActionEventId = id
end)
hands.spec_hands = {}
equip(hands); click(hands)
assert(pickups == 1, "ordinary hands retain release-only pickup")

local jackTarget, anchored, pumps = {}, false, 0
local aimedAtJack = jackTarget
ADS_TractorJack = {
    getTarget = function() return aimedAtJack end,
    getActionKey = function(_, pump)
        if pump then return anchored and "pumpJack" or nil end
        return anchored and "lowerJack" or "anchorJack"
    end,
    request = function(_, target, pump)
        assert(target == jackTarget)
        if pump then pumps = pumps + 1 else anchored = not anchored end
    end
}
tick()
local grip
for id = nextEvent, 1, -1 do
    if events[id] ~= nil and events[id].action == "grip" then grip = events[id]; break end
end
assert(grip.active and grip.text == "anchorJack")
grip.callback(input, "grip", 1)
assert(anchored, "R targets the jack through the existing grip binding")
local handsPrimary = events[hands.spec_hands.pickUpActionEventId]
handsPrimary.active = false
HandToolHands.onUpdate(hands)
assert(handsPrimary.active and handsPrimary.text == "pumpJack")
click(hands)
assert(pumps == 1 and pickups == 1, "jack pumping consumes one native hands click")
handsPrimary.callback(hands, "primary", 1)
aimedAtJack = nil
tick()
handsPrimary.callback(hands, "primary", 0)
assert(pumps == 1 and pickups == 1, "looking away mid-click neither pumps nor picks up")
ADS_TractorJack = nil
equip(canister); click(canister)
assert(pourStart == 2 and pourStop == 2, "returning from hands restores canister primary input")
print("ADS_HandToolPrimaryInputTest: PASS")

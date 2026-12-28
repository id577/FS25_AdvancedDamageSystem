-- Primary actions belong to the currently held tool. Player-context
-- registration and later player ticks must not replace or disable them.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
dofile("scripts/ADS_Config.lua")
dofile("scripts/items/ADS_HandTools.lua")
dofile("scripts/items/ADS_CanisterHandTool.lua")
dofile("scripts/items/ADS_OilGunHandTool.lua")
InputAction = {ACTIVATE_HANDTOOL = "primary", ACTIVATE_HANDTOOL_SECONDARY = "secondary",
    ADS_ITEM_DESTROY = "destroy", ADS_FIELD_INSPECTION = "inspection", ADS_CANISTER_GRIP = "grip",
    ADS_ITEM_HANDOVER = "handover", ADS_TOOL_CASE_SELECT = "caseSelect"}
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
local caseChoice, caseSelections
caseSelections = 0
ADS_ServicePointHud = {
    updateCase = function() end,
    clearCase = function() caseChoice = nil end,
    getCaseChoice = function(p) if p == player then return caseChoice end end,
    selectCaseChoice = function(p) assert(p == player); caseSelections = caseSelections + 1 end,
    update = function() end,
    clear = function() end,
    getFocus = function() end
}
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
    setActionEventTextVisibility = function(_, id, visible) events[id].visible = visible end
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
    isPartHandTool = function() return false end,
    isCanisterHandTool = function() return false end, getTargetCanister = function() return nil end,
    requestPourStart = function() pourStart = pourStart + 1 end,
    requestPourStop = function() pourStop = pourStop + 1 end}
ADS_OilBarrels = {getHandoverActionText = function() return nil end, requestGunPourStart = function() gunStart = gunStart + 1 end,
    requestGunPourStop = function() gunStop = gunStop + 1 end}
ADS_JumperCablesEvent = {sendRequest = function(_, state) assert(state == "jumperInteract"); connections = connections + 1 end}
ADS_MobileCharger = {getDisconnectTarget = function() return nil end}
ADS_PlayerWorkshop = {isImpactWrench = function() return false end, isLocalWorking = function() return false end}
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
caseChoice = "Store grease gun"
tick()
pressed.callback(grease, "primary", 1)
assert(not grease["spec_ADS_TEST.adsHandTools"].activatePressed, "the case choice consumes primary input from the held tool")
local caseEvent
for id = nextEvent, 1, -1 do
    if events[id] and events[id].action == "caseSelect" then caseEvent = events[id]; break end
end
assert(caseEvent and caseEvent.active and caseEvent.text == caseChoice)
caseEvent.callback(input, "caseSelect", 1)
assert(caseSelections == 1)
caseChoice = nil
tick()
assert(not caseEvent.active, "primary input goes back to the held tool when the wheel loses focus")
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

-- A shutter opens on press. Its release must not also pick up an object
-- after the moving handle has left the reticle.
local shutterFocus = true
ADS_DailyShutters = {
    getFocusTitle = function() return shutterFocus and "openShutter" or nil end,
    useFocus = function(p)
        assert(p == player)
        if not shutterFocus then return false end
        shutterFocus = false
        return true
    end
}
HandToolHands.onUpdate(hands)
assert(events[hands.spec_hands.pickUpActionEventId].text == "openShutter")
click(hands)
assert(not shutterFocus and pickups == 1)
ADS_DailyShutters = nil

local jackTarget, anchored, pumps = {rootNode = 25}, false, 0
local adapterInstalled = false
local jackAction = {ANCHOR_OR_LOWER = 0, PUMP = 1, TOGGLE_ADAPTER = 2}
local aimedAtJack = jackTarget
local marker
local anchorMarker = {label = "anchorJack", action = jackAction.ANCHOR_OR_LOWER}
local adapterMarker = {label = "fitAdapter", action = jackAction.TOGGLE_ADAPTER}
local pumpMarker = {label = "pumpJack", action = jackAction.PUMP}
ADS_TractorJack = {
    ACTION = jackAction,
    getTarget = function() return aimedAtJack end,
    getActionKey = function(_, action)
        if action == jackAction.PUMP then return anchored and "pumpJack" or nil end
        if action == jackAction.ANCHOR_OR_LOWER then return anchored and "lowerJack" or "anchorJack" end
    end,
    request = function(_, target, action)
        assert(target == jackTarget)
        if action == jackAction.PUMP then
            pumps = pumps + 1
        elseif action == jackAction.TOGGLE_ADAPTER then
            adapterInstalled = not adapterInstalled
        else
            anchored = not anchored
        end
    end
}
ADS_ServicePointHud.getWorldControlFocus = function() return marker end
ADS_ServicePointHud.activateWorldControl = function(p, pressed, label)
    if marker == pressed and marker.label == label then ADS_TractorJack.request(p, jackTarget, marker.action) end
end
tick()
local grip
for id = nextEvent, 1, -1 do
    local event = events[id]
    if event ~= nil and event.action == "grip" then grip = event; break end
end
assert(grip.active and grip.text == "anchorJack")
local handsPrimary = events[hands.spec_hands.pickUpActionEventId]
click(hands)
assert(pickups == 2 and pumps == 0 and not anchored, "clicking the lowered chassis preserves native pickup")
marker = adapterMarker
HandToolHands.onUpdate(hands)
assert(handsPrimary.text == "fitAdapter")
click(hands)
assert(adapterInstalled and pickups == 2 and not anchored)
marker = anchorMarker
handsPrimary.callback(hands, "primary", 1)
marker = adapterMarker
handsPrimary.callback(hands, "primary", 0)
assert(adapterInstalled and pickups == 2 and not anchored, "crossing points mid-click performs neither action")
marker = anchorMarker
click(hands)
assert(anchored and pumps == 0 and pickups == 2, "the world point duplicates the anchor shortcut")
marker = pumpMarker
aimedAtJack = nil
tick()
HandToolHands.onUpdate(hands)
assert(handsPrimary.active and handsPrimary.text == "pumpJack")
click(hands)
assert(pumps == 1 and pickups == 2, "the pump marker works even without a hit on the chassis")
marker = nil
aimedAtJack = jackTarget
tick()
HandToolHands.onUpdate(hands)
assert(handsPrimary.text == "pumpJack" and grip.text == "lowerJack")
click(hands)
assert(pumps == 2 and pickups == 2, "the anchored chassis pumps outside its control point")
handsPrimary.callback(hands, "primary", 1)
aimedAtJack = nil
tick()
handsPrimary.callback(hands, "primary", 0)
assert(pumps == 2 and pickups == 2, "looking away mid-click neither pumps nor picks up")
aimedAtJack = jackTarget
tick()
grip.callback(input, "grip", 1)
assert(not anchored and adapterInstalled, "R lowers an anchored jack without modifying the adapter")
grip.callback(input, "grip", 1)
assert(anchored and adapterInstalled, "R still anchors an unanchored jack")
aimedAtJack = nil
tick()
ADS_TractorJack = nil
ADS_ServicePointHud.getWorldControlFocus = nil
equip(canister); click(canister)
assert(pourStart == 2 and pourStop == 2, "returning from hands restores canister primary input")

dofile("scripts/core/ADS_ServicePoints.lua")
local aimedRatchet, drainClicks
drainClicks = 0
ADS_ServicePointHud.update = function(_, held) aimedRatchet = held end
ADS_ServicePointHud.getFocus = function()
    if aimedRatchet ~= nil then return vehicle, nil, "ads_service_point_drain_oil" end
end
ADS_ServicePointHud.startAction = function(p)
    assert(p == player and p.currentHandTool == aimedRatchet)
    drainClicks = drainClicks + 1
end
local ratchet = newTool(function() end)
ratchet.typeName = "ADS_TEST.adsRatchet"
equip(ratchet); click(ratchet)
assert(drainClicks == 1, "the held ratchet owns the drain point primary action")
ADS_Canisters.isFieldFilterHandTool = function(tool)
    local spec = tool ~= nil and tool["spec_ADS_TEST.adsCanisterHandTool"] or nil
    return spec ~= nil and spec.filterGripNode ~= nil
end
dofile("scripts/core/ADS_FieldFilters.lua")
local pliers = newTool(function() end)
pliers.typeName = "ADS_TEST.adsFilterPliers"
local filter = newTool(adsCanisterHandTool.onRegisterActionEvents)
filter["spec_ADS_TEST.adsCanisterHandTool"] = {filterGripNode = 1}
for _, tool in ipairs({pliers, filter}) do
    ADS_ServicePointHud.getFocus = function()
        if aimedRatchet == tool then return vehicle, nil, ADS_FieldFilters.getActionLabel(tool) end
    end
    equip(tool)
    click(tool)
end
assert(drainClicks == 3, "pliers and the filter each own a single point action")
local part = newTool(adsCanisterHandTool.onRegisterActionEvents)
part["spec_ADS_TEST.adsCanisterHandTool"] = {canPour = false}
ADS_Canisters.isPartHandTool = function(tool) return tool == part end
ADS_Canisters.isInstallInProgress = function() return false end
ADS_ServicePointHud.getFocus = function()
    if aimedRatchet == part then return vehicle, nil, "ads_part_install_action" end
end
equip(part); click(part)
assert(drainClicks == 4, "the held part uses the point action instead of a second vehicle-wide binding")
for _, event in pairs(events) do
    if event.action == "primary" then assert(event.visible == false, "replacement has no native bottom action hint") end
end
-- A service-point press must consume its release even if the marker loses
-- focus or opens a window before the native pickup callback runs.
local pointFocused, pointClicks = true, 0
ADS_ServicePointHud.getFocus = function()
    if pointFocused then return vehicle, nil, "ads_inspection_dialog_title" end
end
ADS_ServicePointHud.startAction = function()
    pointClicks = pointClicks + 1
    pointFocused = false
end
equip(hands)
local pickupBeforePoint = pickups
click(hands)
assert(pointClicks == 1 and pickups == pickupBeforePoint, "inspection click cannot also pick up an object")
click(hands)
assert(pickups == pickupBeforePoint + 1, "the next ordinary hands click still picks up")

local pickupTarget, pickupRequests = {}, 0
ADS_ServicePointHud.getPickupFocus = function() return pickupTarget end
ADS_Canisters.getTakeInHandText = function() return "Take battery" end
ADS_ServicePointHud.takeAtPickupPoint = function(p)
    assert(p == player)
    if pickupTarget == nil then return false end
    pickupTarget = nil
    pickupRequests = pickupRequests + 1
    return true
end
handsPrimary = events[hands.spec_hands.pickUpActionEventId]
handsPrimary.active = false
HandToolHands.onUpdate(hands)
assert(handsPrimary.active and handsPrimary.text == "Take battery", "a focused pickup marker activates native primary input")
click(hands)
assert(pickupRequests == 1 and pickups == pickupBeforePoint + 1, "pickup marker press consumes the native release")
click(hands)
assert(pickups == pickupBeforePoint + 2, "native pickup still works away from a marker")
ADS_ServicePointHud.getPickupFocus = function() return {}, "ads_outlet_take" end
HandToolHands.onUpdate(hands)
assert(handsPrimary.active and handsPrimary.text == "ads_outlet_take", "outlet action uses its own F1 text")
ADS_ServicePointHud.getPickupFocus = function() end

-- A part install that ends mid-click gives primary input back to the hands
-- while the button is still down. That release must not pick up the aimed
-- object: under super strength it is the vehicle the part went into.
local function primaryOf(tool)
    for _, event in pairs(events) do
        if event.action == "primary" and event.target == tool then return event end
    end
end
equip(part)
primaryOf(part).callback(part, "primary", 1)
equip(hands)
local pickupBeforeInstall = pickups
primaryOf(hands).callback(hands, "primary", 0)
assert(pickups == pickupBeforeInstall, "a release whose press began on the part picks nothing up")
click(hands)
assert(pickups == pickupBeforeInstall + 1, "the next full hands click still picks up")

-- Doors and gates in range share left click with the held tool. The input
-- refuses a second event with the same action and trigger setup, and a press
-- goes to the first registered of the active events (seen in game logs).
local registerEvent = g_inputBinding.registerActionEvent
g_inputBinding.registerActionEvent = function(binding, action, target, callback, up, down, always, active)
    for _, event in pairs(events) do
        if action == "primary" and event.action == action and event.up == up and event.down == down then
            return false, ""
        end
    end
    return registerEvent(binding, action, target, callback, up, down, always, active)
end
local function pressPrimary()
    local first
    for id, event in pairs(events) do
        if event.action == "primary" and event.active and event.down and (first == nil or id < first) then first = id end
    end
    events[first].callback(events[first].target, "primary", 1)
    for _, event in pairs(events) do
        if event.action == "primary" and event.active and event.up then event.callback(event.target, "primary", 0) end
    end
end
local door, doorEvent, doorClicks = {animatedObject = {controls = {posAction = "primary"}}}, nil, 0
local function registerDoor()
    local ok, id = g_inputBinding:registerActionEvent("primary", door, function() doorClicks = doorClicks + 1 end,
        false, true, false, true)
    doorEvent = ok and id or nil
    door.animatedObject.controls.posActionEventId = doorEvent
end
g_currentMission.activatableObjectsSystem = {
    getActivatable = function(self) return self.current end,
    removeActivatable = function(self, activatable)
        assert(activatable == door)
        if doorEvent ~= nil then events[doorEvent] = nil end
        doorEvent, self.current = nil, nil
        door.animatedObject.controls.posActionEventId = nil
    end,
    addActivatable = function(self, activatable)
        assert(activatable == door)
        self.current = activatable
        registerDoor()
    end
}
local filterClicks, aimed = 0, true
ADS_ServicePointHud.getFocus = function()
    if aimed and player.currentHandTool == pliers then return vehicle, nil, ADS_FieldFilters.getActionLabel(pliers) end
end
ADS_ServicePointHud.startAction = function(p)
    assert(p == player and p.currentHandTool == pliers)
    filterClicks = filterClicks + 1
end
equip(hands)
g_currentMission.activatableObjectsSystem:addActivatable(door)
equip(pliers)
assert(primaryOf(pliers) ~= nil and doorEvent ~= nil, "pliers taken near a door get left click and the door keeps its own")
pressPrimary()
assert(filterClicks == 1 and doorClicks == 0, "an aimed filter takes the click from the door registered earlier")
aimed = false
tick()
pressPrimary()
assert(filterClicks == 1 and doorClicks == 1, "away from a service point the click opens the door")
g_currentMission.activatableObjectsSystem:removeActivatable(door)
g_currentMission.activatableObjectsSystem:addActivatable(door)
assert(doorEvent ~= nil, "a door coming into range while the pliers are held still registers")
g_currentMission.activatableObjectsSystem:removeActivatable(door)

-- The drain hose and the battery tester own their click and must get it beside a door too.
dofile("scripts/items/ADS_DrainHose.lua")
dofile("scripts/items/ADS_BatteryTester.lua")
local toggles, probes = 0, 0
ADS_DrainHose.onToggle = function(_, _, value) if value > 0 then toggles = toggles + 1 end end
ADS_BatteryTester.onProbeAction = function(_, _, value) if value > 0 then probes = probes + 1 end end
local drainHose = newTool(ADS_DrainHose.onRegisterActionEvents)
drainHose["spec_ADS_TEST.adsDrainHose"] = {}
local tester = newTool(ADS_BatteryTester.onRegisterActionEvents)
tester["spec_ADS_TEST.adsBatteryTester"] = {}
equip(hands)
g_currentMission.activatableObjectsSystem:addActivatable(door)
local doorClicksBefore = doorClicks
equip(drainHose)
assert(primaryOf(drainHose) ~= nil and doorEvent ~= nil, "a hose taken near a door gets its toggle")
pressPrimary()
assert(toggles == 1 and doorClicks == doorClicksBefore, "the click opens the hose, not the door")
assert(events[doorEvent].visible == false, "F1 does not offer the door while the hose owns the click")
g_currentMission.activatableObjectsSystem:removeActivatable(door)
tick()
g_currentMission.activatableObjectsSystem:addActivatable(door)
tick()
assert(events[doorEvent].visible == false, "a door reached with the hose in hand stays out of F1")
equip(hands)
assert(events[doorEvent].visible == true, "returning the hose brings the door line back")
equip(tester)
assert(primaryOf(tester) ~= nil and doorEvent ~= nil, "a tester taken near a door gets its action")
pressPrimary()
assert(probes == 0 and doorClicks == doorClicksBefore + 1, "without a battery in view the click opens the door")
g_inputBinding:setActionEventActive(tester["spec_ADS_TEST.adsBatteryTester"].actionId, true)
pressPrimary()
assert(probes == 1 and doorClicks == doorClicksBefore + 1, "an aimed battery takes the click from the door")
clearTool()
g_currentMission.activatableObjectsSystem:removeActivatable(door)

-- A tool whose registration is refused anyway retries until the blocking event is gone.
clearTool()
local _, blockerId = g_inputBinding:registerActionEvent("primary", {}, function() end, true, true, false, false)
aimed = true
equip(pliers)
assert(primaryOf(pliers) == nil, "a refused registration leaves no event")
events[blockerId] = nil
tick(); tick(); tick()
click(pliers)
assert(filterClicks == 2, "the pliers register again once the blocking event is gone")
g_inputBinding.registerActionEvent = registerEvent

do
    clearTool()
    local compressor = {typeName = g_currentModName .. ".adsPushableAirCompressor"}
    local tool = {}
    local runs = 0
    function player:getCanPickupHandTool(candidate) return candidate == tool end
    local holder = {parent = compressor, holderNode = 25, isPlayerInRange = true,
        getHandTool = function() return tool end,
        activatable = {
            activateText = "Take air gun", getIsActivatable = function() return true end,
            run = function() runs = runs + 1 end
        }}
    compressor.spec_handToolHolders = {handToolHolders = {holder}}
    local found, icon = adsHandTools.getEquipmentPickupHolder(compressor)
    assert(found == holder and icon == "airGun")
    assert(adsHandTools.getEquipmentControlTool(holder, player) == tool)
    adsHandTools.activateEquipmentControl(holder, player, {}, false)
    assert(runs == 0, "a tool change before release must not equip the replacement")
    adsHandTools.activateEquipmentControl(holder, player, tool, false)
    assert(runs == 1, "the point invokes the native holder activation")
    holder.isPlayerInRange = false
    adsHandTools.activateEquipmentControl(holder, player, tool, false)
    assert(runs == 1 and adsHandTools.getEquipmentControlTool(holder, player) == nil)
    holder.isPlayerInRange = true
    compressor.typeName = g_currentModName .. ".adsPushableMobileCharger"
    tool["spec_" .. g_currentModName .. ".adsHandTools"] = {isMobileChargerCables = true, connectedVehicleA = vehicle}
    assert(adsHandTools.getEquipmentControlTool(holder, player) == nil, "connected leads keep their existing disconnect action")
    function holder:getHandTool() return nil end
    function holder:getCanPickupHandTool(candidate) return candidate == tool end
    player.currentHandTool = tool
    tool.spec_tethered = {attachedHolder = {}}
    assert(adsHandTools.getEquipmentControlTool(holder, player) == nil, "another dock cannot take the tool")
    tool.spec_tethered.attachedHolder = holder
    local returning, isReturn = adsHandTools.getEquipmentControlTool(holder, player)
    assert(returning == tool and isReturn, "the native point exposes the exact held tool for return")
    adsHandTools.activateEquipmentControl(holder, player, tool, false)
    assert(runs == 1, "a take press cannot become a return")
    adsHandTools.activateEquipmentControl(holder, player, tool, true)
    assert(runs == 2, "return invokes the native holder action")
    player.currentHandTool = nil
end

do
    equip(canister)
    local marker = {returning = true, tool = canister, label = "returnTool"}
    local hovered, returns = nil, 0
    ADS_ServicePointHud.getWorldControlFocus = function() return hovered end
    ADS_ServicePointHud.activateWorldControl = function(p, point, label, tool, returning)
        assert(p == player and point == marker and label == marker.label and tool == canister and returning)
        if hovered == marker then returns = returns + 1 end
    end
    local starts, ends = pourStart, pourStop
    local event = primaryOf(canister)
    event.callback(canister, "primary", 1)
    hovered = marker
    event.callback(canister, "primary", 0)
    assert(pourStart == starts + 1 and pourStop == ends + 1 and returns == 0,
        "aiming at the dock mid-pour leaves the normal release intact")
    event.callback(canister, "primary", 1)
    hovered = nil
    event.callback(canister, "primary", 0)
    assert(pourStart == starts + 1 and pourStop == ends + 1 and returns == 0,
        "leaving the dock before release cancels the return without pouring")
    hovered = marker
    click(canister)
    assert(pourStart == starts + 1 and pourStop == ends + 1 and returns == 1, "clicking the dock returns without pouring")
    ADS_ServicePointHud.getWorldControlFocus, ADS_ServicePointHud.activateWorldControl = nil, nil
end

-- A pump point takes the shared grip key even while a nearby trolley
-- is offering the native barrel transfer. A repeated key-down must not
-- reverse the operation when the server equips the removed pump.
do
    dofile("scripts/items/ADS_OilDispenser.lua")
    local barrels = ADS_OilBarrels
    barrels.candidateMode, barrels.candidatePallet, barrels.candidateTrolley = barrels.MODE_LOAD, {}, {}
    local pump = newTool(adsCanisterHandTool.onRegisterActionEvents)
    local spec = "spec_ADS_TEST.adsCanisterHandTool"
    pump[spec] = {isDrumPump = true, isToolProxy = true}
    ADS_Canisters.HAND_TOOL_SPEC_NAME = spec
    ADS_Canisters.isCanisterHandTool = function(tool) return tool == pump end
    local drops, mounts, removals = 0, 0, 0
    ADS_Canisters.requestRelease = function(tool) assert(tool == pump); drops = drops + 1 end
    local attach = {kind = "drumPump", label = "mount", tool = pump, returning = true}
    local detach = {kind = "drumPump", label = "remove", returning = false}
    local focus = detach
    ADS_ServicePointHud.getWorldControlFocus = function() return focus end
    ADS_ServicePointHud.activateWorldControl = function(p, point, label, tool, returning)
        if point ~= focus then return end
        assert(p == player and label == point.label and tool == point.tool)
        if returning then mounts = mounts + 1 else removals = removals + 1 end
    end
    local down = false
    Input = {KEY_r = 82, isKeyPressed = function(key) return key == 82 and down end}
    local function shortcut()
        local event
        for id = nextEvent, 1, -1 do
            if events[id] and events[id].action == "grip" then event = events[id]; break end
        end
        assert(event.active)
        if focus then assert(event.visible and event.text == focus.label) end
        down = true
        ADS_PlayerInput.onKeyEvent(82, true)
        event.callback(input, "grip", 1, nil, false, false, nil, {axisNames = {"KEY_r"}})
    end
    local function release()
        down = false
        ADS_PlayerInput.onKeyEvent(82, false)
    end
    equip(hands)
    assert(not barrels.activatable:getIsActivatable())
    shortcut()
    assert(removals == 1)
    focus = attach
    equip(pump)
    shortcut()
    assert(mounts == 0 and drops == 0)
    release()
    shortcut()
    assert(mounts == 1 and drops == 0)
    release()
    click(pump)
    assert(mounts == 2, "left click still mounts")
    focus = nil
    shortcut()
    assert(mounts == 2 and drops == 0, "losing the target does not drop the pump")
    release()
    tick()
    shortcut()
    shortcut()
    assert(drops == 1 and not barrels.activatable:getIsActivatable())
    release()
    focus = detach
    equip(hands)
    click(hands)
    assert(removals == 2, "left click still removes")
    focus = nil
    tick()
    assert(barrels.activatable:getIsActivatable(), "trolley resumes outside the point")
end

-- Choosing the place of a drum owns the click and R, also with nothing in reach.
do
    local placing, confirms, cancels, vanilla = true, 0, 0, pickups
    ADS_DrumPlacement = {isActive = function() return placing end,
        confirm = function() confirms, placing = confirms + 1, false end,
        cancel = function() cancels, placing = cancels + 1, false end}
    equip(hands)
    local function event(action)
        for id = nextEvent, 1, -1 do
            if events[id] and events[id].action == action then return events[id] end
        end
    end
    HandToolHands.onUpdate(hands)
    assert(event("primary").active and event("primary").text == "ads_barrel_ground_action")
    assert(event("grip").active and event("grip").text == "ads_drum_place_cancel")
    assert(ADS_PlayerInput.ownsDrumPumpInput(), "the trolley's own R yields")
    click(hands)
    assert(confirms == 1 and pickups == vanilla, "the release after the click picks nothing up")
    click(hands)
    assert(pickups == vanilla + 1 and confirms == 1, "then the hands work again")
    placing = true
    tick()
    event("grip").callback(input, "grip", 1)
    assert(cancels == 1 and confirms == 1)
    ADS_DrumPlacement = nil
end

-- A packaged appliance starts its preview on the first wrench press. The
-- preview consumes a separate press, including while it waits for the server.
do
    local wrench = newTool(function() end)
    local package, targetVehicle = {}, {}
    local placing, installing = false, false
    local previews, confirms, cancels, workSessions = 0, 0, 0, 0
    local target = package
    ADS_InstallationBox = {
        ACTION = "ads_thermometer_mount", CANCEL = "ads_thermometer_cancel",
        isActive = function() return placing end,
        confirm = function()
            confirms, placing, installing = confirms + 1, false, true
        end,
        cancel = function()
            cancels, placing = cancels + 1, false
        end
    }
    ADS_WallMount = {
        getActiveInstallation = function() if installing then return package, 0.5 end end,
        getActiveDismantle = function() end
    }
    ADS_PlayerWorkshop.isImpactWrench = function(tool) return tool == wrench end
    ADS_PlayerWorkshop.findWorkVehicle = function() return targetVehicle end
    ADS_PlayerWorkshop.hasActiveWork = function() return false end
    ADS_PlayerWorkshop.getRunningSelfServiceOrder = function() return {} end
    ADS_PlayerWorkshop.hasWorkProgress = function() return false end
    ADS_Hud = {setHandActionHint = function() end, showHandActionContext = function() end}
    ADS_PlayerWorkshop.requestSession = function(vehicle, starts)
        assert(vehicle == targetVehicle and starts)
        workSessions = workSessions + 1
    end
    ADS_ServicePointHud.getFocus = function()
        if target == package and player:getHeldHandTool() == wrench then return package, nil, "ads_thermometer_mount" end
    end
    ADS_ServicePointHud.startAction = function()
        previews, placing = previews + 1, true
        return true
    end
    local function event(action)
        for id = nextEvent, 1, -1 do
            if events[id] and events[id].action == action then return events[id] end
        end
    end
    equip(wrench)
    local primary = event("primary")
    assert(primary.active and primary.text == "ads_thermometer_mount")
    primary.callback(wrench, "primary", 1)
    assert(previews == 1 and placing and confirms == 0)
    tick()
    assert(primary.text == "ads_thermometer_mount" and event("grip").text == "ads_thermometer_cancel")
    primary.callback(wrench, "primary", 1)
    primary.callback(wrench, "primary", 0)
    assert(confirms == 0, "holding or releasing the first press cannot confirm placement")
    click(wrench)
    assert(confirms == 1 and installing and not placing)
    target = targetVehicle
    tick()
    assert(primary.active and not primary.visible and not event("inspection").active)
    click(wrench)
    assert(workSessions == 0 and confirms == 1, "the running installation reserves the wrench")
    installing = false
    tick()
    click(wrench)
    assert(workSessions == 1, "vehicle work resumes after the installation")
    target = package
    tick()
    click(wrench)
    tick()
    event("grip").callback(input, "grip", 1)
    assert(cancels == 1 and previews == 2 and confirms == 1 and not placing)
end

print("ADS_HandToolPrimaryInputTest: PASS")

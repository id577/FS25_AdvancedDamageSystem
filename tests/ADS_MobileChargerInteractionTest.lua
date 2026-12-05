-- Connected chargers cannot be carried, pushed or have their clamps taken.
-- Empty-hands left click at the vehicle disconnects through the server event.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
dofile("scripts/ADS_Config.lua")
dofile("scripts/items/ADS_HandTools.lua")
dofile("scripts/items/ADS_MobileCharger.lua")
local M, C, key = adsHandTools, ADS_MobileCharger, "spec_ADS_TEST.adsHandTools"
local registered = {}
SpecializationUtil = {registerOverwrittenFunction = function(_, name) registered[name] = true end}
C.registerOverwrittenFunctions({})
M.registerOverwrittenFunctions({})
assert(registered.getCanBePickedUp and registered.getIsEnterable and registered.setHolder,
    "vehicle and tool locks are registered with the game")
local distance, access, held, inVehicle = 1, true, false, false
local player = {rootNode = 10, isControlled = true, isOwner = true,
    getIsInVehicle = function() return inVehicle end,
    getAreHandsHoldingObject = function() return false end,
    getIsHoldingHandTool = function() return held end,
    getHeldHandTool = function() return nil end,
    targeter = {getClosestTargetedNodeFromType = function() return 20 end},
    hands = {spec_hands = {pickUpActionEventId = "nativePickup"}}}
local target = {rootNode = 20, spec_AdvancedDamageSystem = {},
    getIsADSExcluded = function() return true end,
    getDistanceToNode = function() return distance end,
    getFullName = function() return "Tractor" end}
local source = {rootNode = 30, ["spec_ADS_TEST.adsMobileCharger"] = {}}
local holder = {parent = source}
local spec = {toolKind = "jumperCables", isMobileChargerCables = true}
local tool = {isServer = true, isClient = true, [key] = spec,
    raiseActive = function() end,
    spec_tethered = {attachedHolder = holder},
    getCarryingPlayer = function() return nil end,
    getIsSynchronized = function() return true end,
    handleJumperCablesActionServer = M.handleJumperCablesActionServer,
    applyJumperCablesState = M.applyJumperCablesState}
holder.getHandTool = function() return tool end
holder.getSpawnedHandTool = holder.getHandTool
source.spec_handToolHolders = {handToolHolders = {holder}}
local mission = {showBlinkingWarning = function() end, getNodeObject = function(_, node) if node == 20 then return target else return source end end,
    accessHandler = {canPlayerAccess = function() return access end},
    connectionsToPlayer = {}}
g_currentMission, g_localPlayer = mission, player
local clears = 0
ADS_Electrical = {clearMobileChargerConnection = function(vehicle, charger)
    assert(vehicle == target and charger == source)
    clears = clears + 1
    vehicle.spec_AdvancedDamageSystem.externalPowerConnection = nil
end}
entityExists = function() return true end
getWorldTranslation = function() return 0, 0, 0 end
MathUtil = {vector3Length = function(x,y,z) return math.sqrt(x*x+y*y+z*z) end}
local function connect()
    spec.connectedVehicleA = target
    target.spec_AdvancedDamageSystem.externalPowerConnection = {kind = "mobileCharger", object = source}
    C.onCableStateChanged(tool)
end
local nativeChecks = 0
local function allowed() nativeChecks = nativeChecks + 1; return true end
connect()
assert(not C.getCanBePickedUp(source, allowed, player))
assert(not C.getIsEnterable(source, allowed) and nativeChecks == 0, "connected trolley cannot be lifted or pushed")
local transfers = 0
M.setHolder(tool, function() transfers = transfers + 1 end, player)
assert(transfers == 0, "parked clamps cannot be re-equipped")
M.setHolder(tool, function() transfers = transfers + 1 end, holder)
assert(transfers == 1, "automatic parking at the charger remains allowed")

-- Install the real native holder/hands hooks with minimal engine fixtures.
Utils = {
    overwrittenFunction = function(old, replacement)
        return function(self, ...) return replacement(self, old, ...) end
    end,
    appendedFunction = function(old, after) return function(...) old(...); return after(...) end end,
    prependedFunction = function(old, before) return function(...) before(...); return old(...) end end
}
VehicleConfigurationDataMaterial = {onLoadFinished = function() end}
local takes = 0
HandToolHolderActivatable = {run = function() takes = takes + 1 end, getIsActivatable = function() return true end}
HandToolHolder = {onSpawnedHandToolLoaded = function() end, onFinishedLoading = function() end,
    setPlayerInRange = function() end, onDropHandTool = function() end, onPickupHandTool = function() end}
local nativePickups = 0
HandToolHands = {getCanPickUpNode = function() return true end,
    onUpdate = function(hands)
        if hands:getIsHeld() then g_inputBinding:setActionEventActive(hands.spec_hands.pickUpActionEventId, false) end
    end,
    onPickUpAction = function() nativePickups = nativePickups + 1 end}
ADS_ToolCase = {getLookAction = function() return nil end,
    runHolderAction = function(a, original) return original(a) end}
g_i18n = {getText = function(_, key)
    return key == "ads_hint_jumper_disconnect" and "Disconnect %s" or key
end}
M.installToolBoxColorHooks()
local activatable = {handToolHolder = holder}
assert(not HandToolHolderActivatable.getIsActivatable(activatable))
HandToolHolderActivatable.run(activatable)
assert(takes == 0, "the native holder cannot pick up connected clamps")
assert(clears == 1, "using the holder at the charger stores the connected clamps")
connect()
clears = 0
assert(not HandToolHands.getCanPickUpNode({}, 30), "super strength cannot lift connected trolley")

local callbacks, actions, texts, priorities = {}, {}, {}, {}
InputAction = {ADS_FIELD_INSPECTION = "inspection", ADS_CANISTER_GRIP = "grip", ADS_ITEM_HANDOVER = "handover",
    ACTIVATE_HANDTOOL = "click", ACTIVATE_OBJECT = "object"}
GS_PRIO_NORMAL, GS_PRIO_HIGH, GS_PRIO_VERY_HIGH = 1, 2, 3
PlayerInputComponent = {INPUT_CONTEXT_NAME = "player", update = function() end,
    registerActionEvents = function() end, registerGlobalPlayerActionEvents = function() end}
HandTool = {
    addActionEvent = function(_, ...) return g_inputBinding:registerActionEvent(...) end,
    registerActionEvents = function(hands)
        local _, id = hands:addActionEvent(InputAction.ACTIVATE_HANDTOOL, hands,
            HandToolHands.onPickUpAction, true, false, false, false, nil)
        hands.spec_hands.pickUpActionEventId = id
        g_inputBinding:setActionEventTextPriority(id, GS_PRIO_VERY_HIGH)
    end
}
g_inputBinding = {
    getContextName = function() return "player" end,
    beginActionEventsModification = function() end, endActionEventsModification = function() end,
    registerActionEvent = function(_, name, owner, callback, up, down, always, start, _, initial)
        callbacks[name] = function(value) callback(owner, name, value) end
        actions[name] = start
        if name == "click" then
            assert(owner == player.hands, "primary action belongs to hands, never player input")
            assert(up and down and not always and not start)
        end
        return true, name
    end,
    setActionEventActive = function(_, id, value) actions[id] = value end,
    setActionEventText = function(_, id, value) texts[id] = value end,
    setActionEventTextVisibility = function() end,
    setActionEventTextPriority = function(_, id, value) priorities[id] = value end
}
local hint
ADS_ServicePoints = {canOpenVehicleMenu = function() return false end,
    isDrainTool = function() return false end}
ADS_Hud = {showHandActionContext = function(name, icon, action, text) hint = {name, action, text} end}
dofile("scripts/input/ADS_PlayerInput.lua")
local input = {player = player}
PlayerInputComponent.registerActionEvents(input)
assert(callbacks.click == nil, "player input does not register a global primary action")
setmetatable(player.hands, {__index = HandTool})
player.hands.getCarryingPlayer = function() return player end
player.hands.getIsHeld = function() return not held end
HandTool.registerActionEvents(player.hands)
local function tick()
    PlayerInputComponent.update(input, 100)
    HandToolHands.onUpdate(player.hands, 100)
end
tick()
assert(actions.click and texts.click == "Disconnect Tractor")
assert(priorities.click == GS_PRIO_VERY_HIGH and hint[2] == InputAction.ACTIVATE_HANDTOOL)
callbacks.click(0)
assert(clears == 0, "looking at the target or an old release does not disconnect")
g_updateLoopIndex = 10
callbacks.click(1)
assert(clears == 0, "disconnect requires a fresh full click")
assert(nativePickups == 0, "the press only arms disconnect")
callbacks.click(0)
assert(nativePickups == 0, "disconnect consumes the hands' only release callback")
callbacks.click(1)
assert(nativePickups == 0, "normal hands still wait for release")
callbacks.click(0)
assert(nativePickups == 1, "later normal pickups remain available")
assert(clears == 1 and spec.connectedVehicleA == nil)
assert(C.getCanBePickedUp(source, allowed, player) and C.getIsEnterable(source, allowed))
assert(HandToolHolderActivatable.getIsActivatable(activatable))
HandToolHolderActivatable.run(activatable)
assert(takes == 1 and HandToolHands.getCanPickUpNode({}, 30), "normal take/carry resumes after unplugging")
tick()
assert(C.getDisconnectTarget(player) == nil, "disconnect target disappears immediately")
connect()
held = true
tick()
assert(not actions.click, "inactive hands no longer reserve primary input")
held = false

-- Remote clients may request a parked disconnect; the authoritative handler
-- still rejects foreign targets, denied access, distant players and cab use.
Class = function(t) return {__index = t} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
dofile("scripts/events/ADS_JumperCablesEvent.lua")
local connection = {getIsServer = function() return false end}
mission.connectionsToPlayer[connection] = player
g_server = {broadcastEvent = function() end}
access = false
ADS_JumperCablesEvent.new(tool, "jumperDisconnect", target):run(connection)
assert(clears == 1)
access, distance = true, 7
ADS_JumperCablesEvent.new(tool, "jumperDisconnect", target):run(connection)
assert(clears == 1)
distance, inVehicle = 1, true
ADS_JumperCablesEvent.new(tool, "jumperDisconnect", target):run(connection)
assert(clears == 1)
inVehicle = false
ADS_JumperCablesEvent.new(tool, "jumperDisconnect", source):run(connection)
assert(clears == 1)
ADS_JumperCablesEvent.new(tool, "jumperInteract", target):run(connection)
assert(clears == 1, "unowned ordinary requests remain rejected")
ADS_JumperCablesEvent.new(tool, "jumperDisconnect", target):run(connection)
assert(clears == 2 and spec.connectedVehicleA == nil, "valid remote disconnect releases parked leads")
assert(target.spec_AdvancedDamageSystem.externalPowerConnection == nil)
print("ADS_MobileChargerInteractionTest: PASS")

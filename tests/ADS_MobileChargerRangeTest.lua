dofile("scripts/ADS_Units.lua")
-- The hint, server refusal and connection lifetime share the configured range.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_HandTools.lua")
local M, key = adsHandTools, "spec_ADS_TEST.adsHandTools"
local positions = { [1] = {0, 0, 0}, [2] = {8.01, 0, 0}, [3] = {4, 0, 0} }
entityExists = function(id) return positions[id] ~= nil end
getWorldTranslation = function(id) return unpack(positions[id]) end
localDirectionToWorld = function(_, x, y, z) return x, y, z end
MathUtil = { vector3Length = function(x, y, z) return math.sqrt(x*x + y*y + z*z) end }
local source = { rootNode = 1 }
local vehicle = {
    rootNode = 2, spec_AdvancedDamageSystem = {},
    getFullName = function() return "CLAAS" end,
    getDistanceToNode = function() return 1 end,
    getLastSpeed = function() return 0 end
}
local player = { rootNode = 3 }
local toolSpec = { toolKind = "jumperCables", isMobileChargerCables = true, isActive = true, raycastNode = 3 }
local tool = {
    isClient = true, isServer = false, [key] = toolSpec,
    spec_tethered = { attachedHolder = { parent = source, getHandTool = function() return nil end } },
    getCarryingPlayer = function() return player end,
    raiseActive = function() end,
    applyJumperCablesState = M.applyJumperCablesState
}
g_localPlayer = player
local warnings = {}
g_currentMission = { showBlinkingWarning = function(_, text) warnings[#warnings + 1] = text end }
g_i18n = { getText = function(_, name)
    return ({ ads_charger_cables_too_far = "Too far from charger (max %s %s)", ads_unit_m = "m",
        ads_unit_ft = "ft", ads_hint_jumper_connect = "Connect %s", ads_hint_jumper_disconnect = "Disconnect %s" })[name] or name
end }
raycastAll = function(_, _, _, _, _, _, _, _, object)
    object[key].raycastVehicle = vehicle
end
InputAction = { ACTIVATE_HANDTOOL = 1 }
local context, notice, hintIcon, hintColor, kind, cardTitle, cardTarget
ADS_Hud = {
    TOOL_WARNING_ICON = "warning", TOOL_WARNING_COLOR = {},
    setHandActionHint = function(text, icon, color) notice, hintIcon, hintColor = text, icon, color end,
    showToolNotice = function(text, duration, tone)
        assert(duration == 2200)
        warnings[#warnings + 1], kind = text, tone or "warning"
    end,
    showHandActionContext = function(text, icon, input, title, keep, target)
        context, cardTitle, cardTarget = text, title, target
    end
}
local establishes = 0
ADS_Electrical = {
    isValidMobileChargerTarget = function() return true end,
    establishMobileChargerConnection = function(target, charger)
        establishes = establishes + 1
        target.spec_AdvancedDamageSystem.externalPowerConnection = { object = charger, kind = "mobileCharger" }
        return true
    end,
    clearMobileChargerConnection = function(target) target.spec_AdvancedDamageSystem.externalPowerConnection = nil end,
    isMobileChargerConnection = function(c, charger) return c ~= nil and c.object == charger end
}
local function hint()
    tool.isServer = false
    toolSpec.actionHintTimer = 0
    M.onUpdate(tool, 200)
    M.onDraw(tool)
end
hint()
assert(context == nil and notice == "Too far from charger (max 8 m)", "out-of-range target shows a notice, not connect")
assert(hintIcon == "warning" and hintColor == ADS_Hud.TOOL_WARNING_COLOR and #warnings == 0,
    "hover stays amber and does not start a timed notification")
tool.isServer = true
assert(not M.handleJumperCablesActionServer(tool, "jumperInteract", vehicle), "server rejects distances over the limit")
assert(warnings[#warnings] == notice and establishes == 0, "server feedback matches the range notice")
assert(kind == "warning" and #warnings == 1, "one rejection produces one warning")
ADS_Config.HUD.UNIT_SYSTEM = 2
hint()
assert(context == nil and notice == "Too far from charger (max 26.2 ft)")
tool.isServer = true
assert(not M.handleJumperCablesActionServer(tool, "jumperInteract", vehicle) and warnings[#warnings] == notice)
ADS_Config.HUD.UNIT_SYSTEM = 1
positions[2][1] = 8
hint()
assert(context == "Connect CLAAS" and notice == nil, "exactly eight metres allows connection")
assert(cardTitle == "ads_action_jumper_connect" and cardTarget == "CLAAS")
tool.isServer = true
assert(M.handleJumperCablesActionServer(tool, "jumperInteract", vehicle) and establishes == 1, "server accepts the same boundary")
assert(kind == "info", "a successful connection is a confirmation")
vehicle.getLastSpeed = function() return 5 end
source.getLastSpeed = function() return 5 end
vehicle.getIsMotorStarted = function() return true end
M.onUpdate(tool, 200)
assert(toolSpec.connectedVehicleA == vehicle and vehicle.spec_AdvancedDamageSystem.externalPowerConnection ~= nil,
    "movement and a running engine preserve a charger connection at its range limit")
positions[2][1] = 8.01
hint()
assert(context == "Disconnect CLAAS", "connected target retains the disconnect hint")
assert(cardTitle == "ads_action_jumper_disconnect" and cardTarget == "CLAAS")
tool.isServer = true
M.onUpdate(tool, 200)
assert(toolSpec.connectedVehicleA == nil and vehicle.spec_AdvancedDamageSystem.externalPowerConnection == nil,
    "the server clears both charger states beyond the limit")
assert(warnings[#warnings] == "ads_jumper_cables_auto_disconnected")
assert(kind == "stopped", "loss of contact has the interruption tone")

-- An updated config changes both hint and server validation, without a
-- hardcoded eight-metre threshold in either consumer.
toolSpec.connectedVehicleA = nil
ADS_Config.HAND_TOOLS.MOBILE_CHARGER_MAX_CONNECTION_DISTANCE = 6
positions[2][1] = 6.01
hint()
assert(context == nil and notice == "Too far from charger (max 6 m)")
tool.isServer = true
assert(not M.handleJumperCablesActionServer(tool, "jumperInteract", vehicle))
assert(warnings[#warnings] == notice)
positions[2][1] = 6
hint()
assert(context == "Connect CLAAS" and notice == nil)
tool.isServer = true
assert(M.handleJumperCablesActionServer(tool, "jumperInteract", vehicle))

-- The field service skid's leads are longer than the charger's.
toolSpec.connectedVehicleA = nil
vehicle.spec_AdvancedDamageSystem.externalPowerConnection = nil
ADS_FieldServiceSkid = {
    isStation = function(object) return object == source end,
    canUseToolSupply = function(handTool) return handTool == tool end
}
positions[2][1] = 12.01
hint()
assert(context == nil and notice == "Too far from charger (max 12 m)", "skid leads use the skid range")
positions[2][1] = 12
hint()
assert(context == "Connect CLAAS" and notice == nil, "exactly twelve metres reaches from the skid")
tool.isServer = true
assert(M.handleJumperCablesActionServer(tool, "jumperInteract", vehicle), "server accepts the skid range")
ADS_FieldServiceSkid = nil
toolSpec.connectedVehicleA = nil
vehicle.spec_AdvancedDamageSystem.externalPowerConnection = nil

-- Existing event layout carries the refusal string unchanged to a client.
Class = function(class) return { __index = class } end
Event = { new = function(mt) return setmetatable({}, mt) end }
InitEventClass = function() end
dofile("scripts/events/ADS_JumperCablesEvent.lua")
local tokens, cursor = {}, 0
NetworkUtil = {
    writeNodeObject = function(_, object) tokens[#tokens + 1] = { kind = "object", value = object } end,
    readNodeObject = function()
        cursor = cursor + 1; assert(tokens[cursor].kind == "object"); return tokens[cursor].value
    end,
    readNodeObjectId = function()
        local object = NetworkUtil.readNodeObject()
        return object and object.id or 0
    end
}
streamWriteString = function(_, value) tokens[#tokens + 1] = { kind = "string", value = value } end
streamReadString = function()
    cursor = cursor + 1; assert(tokens[cursor].kind == "string"); return tokens[cursor].value
end
tool.getIsSynchronized = function() return true end
ADS_JumperCablesEvent.new(tool, "chargerTooFar", vehicle):writeStream(1, nil)
ADS_JumperCablesEvent.emptyNew():readStream(1, { getIsServer = function() return true end })
assert(cursor == #tokens and #tokens == 5, "existing read/write order and types stay symmetrical")
assert(warnings[#warnings] == "Too far from charger (max 6 m)", "client renders the server refusal")

-- Specific refusal reasons replace the generic unsuitable-vehicle warning.
positions[2][1] = 2
tool.isServer = true
toolSpec.connectedVehicleA = nil
vehicle.spec_AdvancedDamageSystem.externalPowerConnection = nil

ADS_Electrical.isValidMobileChargerTarget = function() return false end
ADS_Electrical.areBatteryTerminalsDisconnected = function() return true end
assert(not M.handleJumperCablesActionServer(tool, "jumperInteract", vehicle))
assert(warnings[#warnings] == "ads_battery_terminals_disconnected_warning", "disconnected terminals report exact reason")

ADS_Electrical.areBatteryTerminalsDisconnected = function() return false end
ADS_Consumables = {
    isConsumableApplicable = function() return true end,
    isConsumableInstalled = function() return false end
}
assert(not M.handleJumperCablesActionServer(tool, "jumperInteract", vehicle))
assert(warnings[#warnings] == "ads_jumper_cables_no_battery", "missing battery reports exact reason")

ADS_Consumables.isConsumableInstalled = function() return true end
ADS_Electrical.isValidMobileChargerTarget = function() return true end
local origEstablish = ADS_Electrical.establishMobileChargerConnection
ADS_Electrical.establishMobileChargerConnection = function() return false end
vehicle.spec_AdvancedDamageSystem.externalPowerConnection = { kind = "mobileCharger" }
assert(not M.handleJumperCablesActionServer(tool, "jumperInteract", vehicle))
assert(warnings[#warnings] == "ads_jumper_cables_already_connected", "existing external power reports exact reason")
vehicle.spec_AdvancedDamageSystem.externalPowerConnection = nil
ADS_Electrical.establishMobileChargerConnection = origEstablish

g_currentMission.accessHandler = { canPlayerAccess = function() return false end }
assert(not M.handleJumperCablesActionServer(tool, "jumperInteract", vehicle))
assert(warnings[#warnings] == "ads_jumper_cables_no_access", "denied farm access reports exact reason")
g_currentMission.accessHandler.canPlayerAccess = function(_, _, who) return who == player end

vehicle.getDistanceToNode = function() return 20 end
assert(not M.handleJumperCablesActionServer(tool, "jumperInteract", vehicle))
assert(warnings[#warnings] == "ads_jumper_cables_player_too_far", "player out of reach reports exact reason")
vehicle.getDistanceToNode = function() return 1 end

-- Daily chargers reject the battery of their own vehicle by identity.
local daily = {
    rootNode = 1, spec_AdvancedDamageSystem = {},
    getFullName = function() return "Daily" end,
    getDistanceToNode = function() return 1 end,
    getLastSpeed = function() return 0 end
}
local otherDaily = {
    rootNode = 2, spec_AdvancedDamageSystem = {},
    getFullName = function() return "Other Daily" end,
    getDistanceToNode = function() return 1 end
}
ADS_FieldServiceSkid = {
    isDailyServiceStation = function(object) return object == daily or object == otherDaily end,
    isStation = function(object) return object == daily or object == otherDaily end,
    canUseToolSupply = function(handTool) return handTool == tool end
}
local holder = tool.spec_tethered.attachedHolder
holder.parent = daily
vehicle = daily
local targetPart = { getRootVehicle = function() return daily end }
g_currentMission.nodeToObject = { [10] = daily }
raycastAll = function(_, _, _, _, _, _, _, _, object)
    M.handToolRaycastCallback(object, 10, 0, 0, 0, 1, 0, 1, 0)
end
hint()
assert(context == nil and notice == nil, "own leads show no connect prompt at the Daily")
local requests = 0
ADS_JumperCablesEvent.sendRequest = function() requests = requests + 1 end
M.onActionCallback(tool, InputAction.ACTIVATE_HANDTOOL, 1)
assert(requests == 0 and warnings[#warnings] == "ads_jumper_cables_impossible_to_connect",
    "the owner client refuses before requesting a self-connection")
tool.isServer = true
local connectCount = establishes
local connection = {}
g_currentMission.connectionsToPlayer = { [connection] = player }
assert(not M.handleJumperCablesActionServer(tool, "jumperInteract", daily, connection))
assert(not M.handleJumperCablesActionServer(tool, "jumperInteract", targetPart, connection),
    "server also refuses a target resolving to the source Daily")
assert(establishes == connectCount and daily.spec_AdvancedDamageSystem.externalPowerConnection == nil)

daily.spec_AdvancedDamageSystem.externalPowerConnection = { object = daily, kind = "mobileCharger" }
toolSpec.connectedVehicleA = daily
M.onUpdate(tool, 200)
assert(toolSpec.connectedVehicleA == nil and daily.spec_AdvancedDamageSystem.externalPowerConnection == nil,
    "an already-established self-connection is also cleared")

holder.parent = otherDaily
hint()
assert(context == "Connect Daily", "the other Daily's charger still offers to connect")
tool.isServer = true
assert(M.handleJumperCablesActionServer(tool, "jumperInteract", daily), "another Daily can charge the battery")
local permission = g_currentMission.accessHandler.canPlayerAccess
g_currentMission.accessHandler.canPlayerAccess = function(_, object) return object == daily end
assert(not M.handleJumperCablesActionServer(tool, "jumperInteract", daily, connection))
assert(toolSpec.connectedVehicleA == daily, "held leads still require access to their source")
g_currentMission.accessHandler.canPlayerAccess = permission
assert(M.handleJumperCablesActionServer(tool, "jumperInteract", daily), "the other Daily can still disconnect")

holder.parent = daily
vehicle = otherDaily
g_currentMission.nodeToObject[10] = vehicle
hint()
assert(context == "Connect Other Daily", "the integrated leads still offer to connect to nearby targets")
tool.isServer = true
assert(M.handleJumperCablesActionServer(tool, "jumperInteract", otherDaily))
assert(M.handleJumperCablesActionServer(tool, "jumperInteract", otherDaily))

toolSpec.isMobileChargerCables = false
tool.spec_tethered = nil
vehicle = daily
g_currentMission.nodeToObject[10] = vehicle
hint()
assert(context == "Connect Daily", "separate leads still offer the Daily as a target")
tool.isServer = true
assert(M.handleJumperCablesActionServer(tool, "jumperInteract", daily) and toolSpec.connectedVehicleA == daily,
    "separate leads can attach to the Daily")
ADS_Electrical.isValidPowerPair = function(a, b) return a == daily and b == otherDaily end
daily.establishExternalPowerConnection = function(_, target) return target == otherDaily end
assert(M.handleJumperCablesActionServer(tool, "jumperInteract", otherDaily) and toolSpec.connectedVehicleB == otherDaily,
    "separate leads can complete a vehicle-to-vehicle connection")

print("ADS_MobileChargerRangeTest: PASS")

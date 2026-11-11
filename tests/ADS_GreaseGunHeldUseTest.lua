-- Server-owned connection delay and dose cadence, cancellation, remote
-- authorization, presentation phases and the unchanged event wire layout.
-- The gun greases one named lubrication point; the server checks its reach.
g_currentModName, g_currentModDirectory = "ADS", "/mod/"
dofile("scripts/ADS_Config.lua")
ADS_Config.DEBUG = false
local cfg = ADS_Config.HAND_TOOLS.GREASE_USE
local key = "spec_ADS.adsHandTools"
local sounds, events, doses = {}, {}, 0
ADS_Audio = { play = function(_, name) sounds[#sounds+1] = name end, stop = function() end }
ADS_Maintenance = { PROCEDURE_TYPES = { LUBRICATE = "grease" }, recordManualService = function() end }
local allowed, full, reachable, pointReachable = true, false, true, true
local POINT = "chassisLubrication"
local greasedKeys
ADS_ServicePoints = {
    isLubricationPointWithinReach = function(_, pointKey, _, _, _, tolerance)
        assert(tolerance == ADS_Config.HAND_TOOLS.GREASE_POINT_SERVER_TOLERANCE)
        return pointReachable and (pointKey == POINT or pointKey == "hitchLubrication")
    end
}
ADS_Consumables = {
    getGreaseTierByFillType = function() return "ORIGINAL" end,
    canAcceptGrease = function(_, keys) greasedKeys = keys; return not full end,
    addGrease = function(_, _, grams) doses = doses + 1; return grams, 0.5 end,
    raiseDirty = function() end
}
ToolType = { UNDEFINED = 0 }
local player = { rootNode = 1, getPosition = function() return 0,0,0 end }
local connection, stranger = { getIsServer = function() return false end }, { getIsServer = function() return false end }
g_currentMission = { connectionsToPlayer = { [connection] = player, [stranger] = {} },
    accessHandler = { canPlayerAccess = function() return allowed end } }
local vehicle = { spec_AdvancedDamageSystem = {}, getDistanceToNode = function() return reachable and 1 or 100 end }
Class = function(class) return { __index = class } end
Event = { new = function(mt) return setmetatable({}, mt) end }
InitEventClass = function() end
dofile("scripts/events/ADS_HandToolSyncEvent.lua")
g_server = { broadcastEvent = function(_, event) events[#events+1] = event end }
dofile("scripts/items/ADS_HandTools.lua")
local M = adsHandTools
local item = { grams = 100,
    getFillUnitFillLevel = function(self) return self.grams end,
    getFillUnitCapacity = function() return 400 end,
    getFillUnitFillType = function() return 102 end,
    getOwnerFarmId = function() return 1 end,
    addFillUnitFillLevel = function(self, _, _, delta) self.grams = self.grams + delta end }
local tool = { isServer = true, isClient = false, held = true,
    [key] = { toolKind = "greaseGun", greaseStrokeCount = 0, greaseReloadCount = 0 },
    getCarryingPlayer = function() return player end,
    getIsHeld = function(self) return self.held end,
    getCanisterVehicle = function() return item end,
    getIsSynchronized = function() return true end,
    raiseActive = function() end, raiseDirtyFlags = function() end,
    setGreaseGunActiveServer = M.setGreaseGunActiveServer,
    applyGreaseUseState = M.applyGreaseUseState }
local function start() return M.setGreaseGunActiveServer(tool, true, vehicle, POINT, connection) end
local function stop() return M.setGreaseGunActiveServer(tool, false, nil, nil, connection) end
assert(not M.setGreaseGunActiveServer(tool, true, vehicle, POINT, stranger), "foreign connection cannot start")
assert(not M.setGreaseGunActiveServer(tool, true, vehicle, "motorOil", connection), "only lubrication points take grease")
pointReachable = false
assert(not start(), "the point itself must be within reach")
pointReachable = true
assert(start() and events[#events].state == "greaseAttach")
assert(not start(), "repeated press does not reset an active timer")
M.onUpdate(tool, cfg.CONNECT_MS-1)
assert(doses == 0 and item.grams == 100, "no grease is consumed while connecting")
assert(stop())
M.onUpdate(tool, cfg.CONNECT_MS*2)
assert(doses == 0 and events[#events].state == "greaseDetach", "release during connection cancels every dose")
assert(start())
for _ = 1, 15 do M.onUpdate(tool, cfg.CONNECT_MS/15) end
assert(doses == 1 and item.grams == 100-ADS_Config.HAND_TOOLS.GREASE_STROKE_GRAMS)
assert(#greasedKeys == 1 and greasedKeys[1] == POINT, "only the requested point is greased")
assert(not M.setGreaseGunActiveServer(tool, false, nil, nil, stranger), "foreign connection cannot stop")
M.onUpdate(tool, cfg.STROKE_INTERVAL_MS-1)
assert(doses == 1, "no continuous grease flow between strokes")
M.onUpdate(tool, 1)
assert(doses == 2)
M.onUpdate(tool, cfg.STROKE_INTERVAL_MS*2+50)
assert(doses == 4, "long frame preserves whole doses and time remainder")
M.onUpdate(tool, cfg.STROKE_INTERVAL_MS-50)
assert(doses == 5)
allowed = false
M.onUpdate(tool, cfg.VALIDATE_MS)
assert(tool[key].serverGreaseUse == nil and doses == 5, "revoked access stops a live session")
allowed = true
assert(start()); reachable = false
M.onUpdate(tool, cfg.VALIDATE_MS)
assert(tool[key].serverGreaseUse == nil, "walking away cancels")
reachable = true
assert(start()); pointReachable = false
M.onUpdate(tool, cfg.VALIDATE_MS)
assert(tool[key].serverGreaseUse == nil, "walking away from the point cancels")
pointReachable = true
assert(start()); tool.held = false
M.onUpdate(tool, cfg.VALIDATE_MS)
assert(tool[key].serverGreaseUse == nil, "putting away the tool cancels")
tool.held = true
assert(start()); full = true
M.onUpdate(tool, cfg.VALIDATE_MS)
assert(tool[key].serverGreaseUse == nil, "completed point stops further pumping")
full = false
item.grams = 0
assert(not start(), "empty gun cannot connect and pump")
item.grams = 100
local before = doses
ADS_HandToolSyncEvent.new(tool, "grease:1", vehicle):run(connection)
assert(doses == before and tool[key].serverGreaseUse == nil, "legacy unpaced stroke requests are not accepted")
ADS_HandToolSyncEvent.new(tool, "greaseStart:1", vehicle):run(connection)
assert(tool[key].serverGreaseUse == nil, "legacy side requests are not accepted")
ADS_HandToolSyncEvent.new(tool, "greaseStart:hitchLubrication", vehicle):run(connection)
assert(tool[key].serverGreaseUse ~= nil and tool[key].serverGreaseUse.key == "hitchLubrication")
ADS_HandToolSyncEvent.new(tool, "greaseStop", nil):run(connection)
assert(tool[key].serverGreaseUse == nil)

-- Remote client receives a single attach/detach phase, with no speculative
-- consumption. Repeated notifications do not restart audio or the hose.
tool.isServer, tool.isClient = false, true
local count = #sounds
M.applyGreaseUseState(tool, true, vehicle)
assert(sounds[#sounds] == "tool.greaseGun.connect")
M.onUpdate(tool, cfg.CONNECT_MS)
assert(tool[key].greaseUse.phase == "attached")
M.applyGreaseUseState(tool, true, vehicle)
assert(#sounds == count+1 and doses == before)
M.applyGreaseUseState(tool, false, nil)
assert(sounds[#sounds] == "tool.greaseGun.disconnect" and tool[key].greaseUse.releaseFrom == 1)
M.onUpdate(tool, cfg.DISCONNECT_MS/2)
assert(tool[key].greaseUse.phase == "detaching")
M.onUpdate(tool, cfg.DISCONNECT_MS/2)
assert(tool[key].greaseUse == nil and doses == before)

-- Round-trip the new states through the unchanged object/string/object event.
local tokens, cursor = {}, 0
NetworkUtil = {
    writeNodeObject = function(_, value) tokens[#tokens+1] = {"object",value} end,
    readNodeObject = function() cursor=cursor+1; assert(tokens[cursor][1]=="object"); return tokens[cursor][2] end }
streamWriteString = function(_, value) tokens[#tokens+1] = {"string",value} end
streamReadString = function() cursor=cursor+1; assert(tokens[cursor][1]=="string"); return tokens[cursor][2] end
ADS_HandToolSyncEvent.new(tool, "greaseAttach", vehicle):writeStream(1, nil)
ADS_HandToolSyncEvent.emptyNew():readStream(1, { getIsServer = function() return true end })
assert(cursor == #tokens and cursor == 3 and tool[key].greaseUse.phase == "attaching")
streamWriteBool = function(_, value) tokens[#tokens+1] = {"bool",value}; return value end
streamReadBool = function() cursor=cursor+1; assert(tokens[cursor][1]=="bool"); return tokens[cursor][2] end
streamWriteFloat32 = function(_, value) tokens[#tokens+1] = {"float",value} end
streamReadFloat32 = function() cursor=cursor+1; assert(tokens[cursor][1]=="float"); return tokens[cursor][2] end
local joining = { isClient = true, [key] = { toolKind = "greaseGun" }, raiseActive = function() end }
for _, elapsed in ipairs({cfg.CONNECT_MS/2, cfg.CONNECT_MS*3}) do
    tokens, cursor = {}, 0
    joining[key].greaseUse = nil
    tool[key].serverGreaseUse = { vehicle = vehicle, elapsed = elapsed }
    M.onWriteStream(tool, 1, connection)
    local soundCount = #sounds
    M.onReadStream(joining, 1, nil)
    assert(cursor == #tokens and cursor == 3, "initial session stream is symmetrical")
    assert(joining[key].greaseUse.vehicle == vehicle)
    assert(joining[key].greaseUse.phase == (elapsed < cfg.CONNECT_MS and "attaching" or "attached"))
    assert(elapsed < cfg.CONNECT_MS or #sounds == soundCount, "late observer does not replay a completed connection sound")
end
tokens, cursor = {}, 0
tool[key].serverGreaseUse = nil
M.onWriteStream(tool, 1, connection)
M.onReadStream(joining, 1, nil)
assert(cursor == #tokens and cursor == 1, "idle tools write only the inactive flag")

-- Real owner input: only one start on press, no per-frame stroke requests,
-- and one stop on release or when a menu interrupts the held action.
local requests = {}
g_server = nil
g_client = { getServerConnection = function() return { sendEvent = function(_, event) requests[#requests+1] = event end } end }
g_localPlayer = player
g_i18n = { getText = function(_, name) return name end }
getWorldTranslation = function() return 0,0,0 end
localDirectionToWorld = function(_, x,y,z) return x,y,z end
raycastAll = function(_,_,_,_,_,_,_,_, object) object[key].raycastVehicle = vehicle end
-- The HUD's aimed lubrication point is the gun's target.
local aimed = true
ADS_ServicePointHud = { getGreaseTarget = function() if aimed then return vehicle, POINT end end }
ADS_Consumables.getLubricationPointsName = function(keys) assert(keys[1] == POINT); return "chassis" end
ADS_Consumables.getLubricationLevel = function() return 0.5 end
local spec = tool[key]
spec.greaseUse, spec.isActive, spec.raycastNode = nil, true, 1
-- Use the real shared HUD panel: a stale connection activity must not mask
-- the actual grease amount, and detaching must not create another activity.
HUDDisplay = {}
Vehicle = { showInfo = function() end }
SpeedMeterDisplay = { draw = function() end }
InputHelpDisplay = { drawInputHelpElement = function() end }
Utils = { appendedFunction = function(base) return base end, overwrittenFunction = function(base) return base end }
dofile("gui/hud/ADS_Hud.lua")
local panel
ADS_Main = { hud = { drawActivityPanel = function(_, title, level) panel = {title=title, level=level} end } }
ADS_Canisters = { getLocalPourDisplay = function() return nil end }
ADS_Consumables.GREASE_TYPES = {"LIZARD", "ORIGINAL", "PREMIUM"}
ADS_Consumables.getLubricationPointGrams = function() return 100 end
ADS_Consumables.getGreaseShares = function() return {ORIGINAL=1} end
player.currentHandTool = tool
g_time = 0
M.onActionCallback(tool, "primary", 1)
M.onActionCallback(tool, "primary", 1)
assert(#requests == 1 and requests[1].state == "greaseStart:" .. POINT and requests[1].targetVehicle == vehicle)
M.onUpdate(tool, cfg.CONNECT_MS/3)
assert(spec.greaseUse.phase == "attaching" and doses == before)
assert(ADS_Main.hud.handActivity.title == "ads_grease_gun_connecting")
M.onUpdate(tool, cfg.CONNECT_MS*2/3)
assert(spec.greaseUse.phase == "attached" and ADS_Main.hud.handActivity == nil,
    "completed connection releases the shared HUD panel")
ADS_Hud.drawCanisterPour(ADS_Main.hud)
assert(panel ~= nil and panel.title == "ads_grease_activity_chassis" and panel.level == spec.greaseLevel,
    "real grease amount bar is visible while pumping")
g_time = 2000
spec.greaseLevel = 0.75
M.onUpdate(tool, 200)
ADS_Hud.drawCanisterPour(ADS_Main.hud)
assert(panel.level == 0.75, "bar remains visible between doses and follows synchronized grease amount")
M.onActionCallback(tool, "primary", 0)
assert(#requests == 2 and requests[2].state == "greaseStop" and spec.greaseUse.phase == "detaching")
M.onUpdate(tool, cfg.DISCONNECT_MS/2)
assert(ADS_Main.hud.handActivity == nil, "disconnect has no progress activity")
M.onUpdate(tool, cfg.DISCONNECT_MS/2)
assert(spec.greaseUse == nil)
M.onActionCallback(tool, "primary", 1)
g_gui = { getIsGuiVisible = function() return true end }
M.onUpdate(tool, 100)
assert(requests[#requests].state == "greaseStop" and spec.greaseUse.phase == "detaching", "menu cancels the owner request")
g_gui = nil
M.onUpdate(tool, cfg.DISCONNECT_MS)
M.onActionCallback(tool, "primary", 0)
M.onActionCallback(tool, "primary", 1)
M.onUpdate(tool, 100)
assert(ADS_Main.hud.handActivity ~= nil)
M.onActionCallback(tool, "primary", 0)
assert(ADS_Main.hud.handActivity == nil, "short release clears a partially completed connection bar immediately")
M.onUpdate(tool, cfg.DISCONNECT_MS)

-- Looking away from the point: a short loss is tolerated, a longer one stops.
M.onActionCallback(tool, "primary", 1)
local sent = #requests
aimed = false
M.onUpdate(tool, cfg.TARGET_GRACE_MS / 2)
assert(#requests == sent and spec.greaseUse.phase ~= "detaching", "brief loss of the point keeps the hose on")
aimed = true
M.onUpdate(tool, cfg.TARGET_GRACE_MS / 2)
aimed = false
M.onUpdate(tool, cfg.TARGET_GRACE_MS / 2)
assert(#requests == sent, "the grace restarts once the point is aimed again")
M.onUpdate(tool, cfg.TARGET_GRACE_MS)
assert(requests[#requests].state == "greaseStop" and spec.greaseUse.phase == "detaching", "looking away stops")
M.onActionCallback(tool, "primary", 0)
M.onUpdate(tool, cfg.DISCONNECT_MS)

-- No aimed point: nothing starts, and the bottom hint line stays empty.
local warnings = {}
AdvancedDamageSystem = { getVehicleCapability = function(_, name) return name == "requiresLubrication" end }
g_currentMission.showBlinkingWarning = function(_, text) warnings[#warnings+1] = text end
sent = #requests
M.onActionCallback(tool, "primary", 1)
assert(#requests == sent and spec.greaseUse == nil, "a click beside the points does not grease")
assert(#warnings == 0, "visible points need no warning on a greasable vehicle")
assert(spec.actionHintText == nil, "no bottom hint line while aiming at the vehicle")
M.onActionCallback(tool, "primary", 0)
aimed = true
print("ADS_GreaseGunHeldUseTest: PASS")

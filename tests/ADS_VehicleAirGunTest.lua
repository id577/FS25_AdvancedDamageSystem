-- Shop blow gun on a vehicle's own air: server-checked connection, engine gating of the air,
-- hose loss by distance, disconnect-and-store and the join stream.
-- Run: python tests/run_tests.py ADS_VehicleAirGunTest.lua

g_currentModName, g_currentModDirectory = "ADS", "/mod/"
local warnings = {}
g_i18n = {
    getText = function(_, key) return key end,
    hasText = function() return true end
}
math.clamp = function(value, minValue, maxValue) return math.max(minValue, math.min(value, maxValue)) end
dofile("scripts/ADS_Config.lua")
ADS_Config.DEBUG = false
dofile("scripts/items/ADS_HandTools.lua")
local M = adsHandTools
function Class(class) return { __index = class } end
Event = { new = function(mt) return setmetatable({}, mt) end }
function InitEventClass() end
dofile("scripts/events/ADS_HandToolSyncEvent.lua")

local checks = 0
local function check(condition, label)
    checks = checks + 1
    assert(condition, label)
end

local carrier = { rootNode = 1, farmId = 1 }
local connection = { getIsServer = function() return false end, sent = {} }
function connection:sendEvent(event) self.sent[#self.sent + 1] = event end
local fromServer = { getIsServer = function() return true end }
g_currentMission = {
    connectionsToPlayer = { [connection] = carrier },
    showBlinkingWarning = function(_, text) warnings[#warnings + 1] = text end
}
local playerDistance = 1.0
function getWorldTranslation() return 0, 0, 0 end
ADS_Utils = { getDistanceToVehicleBounds = function() return playerDistance end }
ADS_ServicePoints = {
    canAccess = function(vehicle, player) return player == carrier and vehicle.foreign ~= true end
}
ADS_VehicleProfile = { hasServiceAir = function(vehicle) return vehicle.air == true end }
local stored = {}
ADS_VehicleToolBox = {
    ACTION_STORE = 0,
    requestServer = function(vehicle, player, action, sender)
        stored[#stored + 1] = { vehicle = vehicle, player = player, action = action, connection = sender }
    end
}
local broadcasts = {}
g_server = { broadcastEvent = function(_, event, sendLocal, excluded, object)
    broadcasts[#broadcasts + 1] = { state = event.state, vehicle = event.targetVehicle, object = object }
end }

local function newVehicle(air, running)
    return {
        air = air, running = running, spec_AdvancedDamageSystem = {},
        getIsMotorStarted = function(self) return self.running end,
        getFullName = function() return "Tractor" end
    }
end
local function newGun(isServer, isClient)
    local spec = { toolKind = "airBlower", isVehicleAirGun = true, serverUseActive = false, isActive = false }
    local tool = setmetatable({
        isServer = isServer, isClient = isClient, ["spec_ADS.adsHandTools"] = spec,
        getCarryingPlayer = function() return carrier end,
        getIsSynchronized = function() return true end, raiseActive = function() end
    }, { __index = M })
    return tool, spec
end
local function request(tool, state, vehicle, sender)
    ADS_HandToolSyncEvent.new(tool, state, vehicle):run(sender or connection)
end

-- The server refuses machines without air, out of reach or not accessible, and says why.
local gun, spec = newGun(true, false)
local plain, tractor = newVehicle(false, true), newVehicle(true, false)
request(gun, "airConnect", plain)
check(spec.airSupplyVehicle == nil and #broadcasts == 0, "no service air: no connection")
check(connection.sent[1].state == "airSupplyRefused:ads_service_point_unavailable", "refusal names its reason")
playerDistance = ADS_Config.SERVICE_POINTS.USE_DISTANCE + 2
request(gun, "airConnect", tractor)
check(spec.airSupplyVehicle == nil, "out of reach: no connection")
check(connection.sent[2].state == "airSupplyRefused:ads_vehicle_toolbox_too_far", "reach refusal")
playerDistance = 1.0

-- Connected, but the engine is off: no air for the carrier's requests.
request(gun, "airConnect", tractor)
check(spec.airSupplyVehicle == tractor, "connected at the outlet")
check(broadcasts[1].state == "airSupplyConnected" and broadcasts[1].vehicle == tractor
    and broadcasts[1].object == gun, "every peer learns the connection")
request(gun, "start")
check(spec.serverUseActive == false, "no air while the engine is off")
tractor.running = true
request(gun, "start")
check(spec.serverUseActive == true, "air flows with the engine running")
tractor.running = false
M.onUpdate(gun, 16)
check(spec.serverUseActive == false, "stopping the engine stops the air")

-- A client cannot inject connection states.
local observer, observerSpec = newGun(false, true)
request(observer, "airSupplyConnected", tractor)
check(observerSpec.airSupplyVehicle == nil, "client-sent state is ignored")
request(observer, "airSupplySync", tractor, fromServer)
check(observerSpec.airSupplyVehicle == nil, "only listed server states are applied")
request(observer, "airSupplyConnected", tractor, fromServer)
check(observerSpec.airSupplyVehicle == tractor, "server state reaches the observer")

-- Walking off loses the hose, checked on the range timer.
playerDistance = ADS_Config.HAND_TOOLS.VEHICLE_AIR_GUN.MAX_DISTANCE + 1
M.onUpdate(gun, ADS_Config.HAND_TOOLS.VEHICLE_AIR_GUN.RANGE_CHECK_MS)
check(spec.airSupplyVehicle == nil and broadcasts[#broadcasts].state == "airSupplyLost", "too far: hose comes off")
playerDistance = 1.0

-- Disconnect and store goes through the tool box's own store request.
request(gun, "airConnect", tractor)
request(gun, "airDisconnectStore", tractor)
check(spec.airSupplyVehicle == nil and broadcasts[#broadcasts].state == "airSupplyDisconnected", "disconnected")
check(#stored == 1 and stored[1].vehicle == tractor and stored[1].action == ADS_VehicleToolBox.ACTION_STORE
    and stored[1].connection == connection, "gun goes into that machine's tool box")
request(gun, "airConnect", tractor)
request(gun, "airDisconnect")
check(spec.airSupplyVehicle == nil and #stored == 1, "plain disconnect keeps the gun in hand")

-- Joining peers receive the connection; write and read stay symmetric.
request(gun, "airConnect", tractor)
local stream = { values = {}, position = 0 }
local function push(id, value) table.insert(id.values, value); return value end
local function pull(id) id.position = id.position + 1; return id.values[id.position] end
streamWriteBool, streamReadBool = push, pull
NetworkUtil = {
    writeNodeObject = push, readNodeObjectId = pull,
    getObject = function(id) return id end
}
M.onWriteStream(gun, stream)
local joiner, joinerSpec = newGun(false, true)
M.onReadStream(joiner, stream)
check(stream.position == #stream.values, "join stream consumes every field")
M.onUpdate(joiner, 16)
check(joinerSpec.airSupplyVehicle == tractor, "joining peer resolves the connected machine")

-- Only the carrier sees the interruption. The automatic stop must not overwrite
-- the reason with a second generic "not connected" warning.
local notices = {}
ADS_Hud = {showToolNotice = function(text, duration, kind)
    notices[#notices + 1] = {text = text, duration = duration, kind = kind}
end}
M.applyAirSupplyState(observer, "airSupplyLost")
check(#notices == 0, "observer sees no local warning")
g_localPlayer = carrier
joinerSpec.activatePressed = true
M.applyAirSupplyState(joiner, "airSupplyLost")
g_localPlayer = nil
ADS_HandToolSyncEvent.send = function() end
M.onUpdate(joiner, 16)
check(not joinerSpec.activatePressed and #notices == 1 and notices[1].kind == "stopped"
    and notices[1].text == "ads_air_gun_hose_off" and notices[1].duration == 2500, "one timed hose loss notice")

print(string.format("ADS_VehicleAirGunTest: PASS (%d checks)", checks))

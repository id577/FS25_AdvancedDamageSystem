Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end

local server = {getIsServer = function() return true end}
local driver = {getIsServer = function() return false end, userId = 1}
local passenger = {getIsServer = function() return false end, userId = 2}
local vehicle = {
    isServer = true,
    synchronized = true,
    controlled = true,
    entered = false,
    spec_enterable = {controllerUserId = 1},
    spec_AdvancedDamageSystem = {glowPlugActive = false},
    getIsSynchronized = function(self) return self.synchronized end,
    getIsControlled = function(self) return self.controlled end,
    getOwnerConnection = function() return passenger end,
    getIsEnteredForInput = function(self) return self.entered end
}
local replica = {spec_AdvancedDamageSystem = {}, getIsSynchronized = vehicle.getIsSynchronized, synchronized = true}

NetworkUtil = {
    writeNodeObject = function(stream, object) table.insert(stream, object) end,
    readNodeObject = function(stream) return table.remove(stream, 1) end
}
streamWriteBool = function(stream, value) table.insert(stream, value) end
streamReadBool = function(stream) return table.remove(stream, 1) end

dofile("scripts/ADS_Utils.lua")
dofile("scripts/events/ADS_GlowPlugEvent.lua")
local M = ADS_GlowPlugEvent
local startCalls = 0
ADS_GlowPlugs = {start = function(target)
    assert(target == vehicle, "only the server object may run the glow plugs")
    startCalls = startCalls + 1
    local spec = target.spec_AdvancedDamageSystem
    if spec.glowPlugActive then return false end
    spec.glowPlugActive = true
    M.sync(target)
    return true
end}

local request
function server:sendEvent(event)
    assert(request == nil)
    request = {}
    event:writeStream(request, server)
end
g_client = {getServerConnection = function() return server end}
g_currentMission = {userManager = {getUserIdByConnection = function(_, connection) return connection.userId end}}
replica.getIsEnteredForInput = function() return true end
assert(M.request(replica))
assert(#request == 1 and request[1] == replica, "request carries only the vehicle")
assert(replica.spec_AdvancedDamageSystem.glowPlugActive == nil and startCalls == 0, "client waits for the server")

local broadcasts = 0
g_server = {broadcastEvent = function(_, event, sendLocal, excludedConnection, target)
    broadcasts = broadcasts + 1
    assert(sendLocal == false and excludedConnection == nil and target == vehicle)
    local stream = {}
    event:writeStream(stream, driver)
    assert(stream[1] == vehicle and type(stream[2]) == "boolean")
    assert(#stream == (event.active and 3 or 2), "only a powered cycle carries the ready bit")
    stream[1] = replica
    M.emptyNew():readStream(stream, server)
    assert(#stream == 0)
end}

M.emptyNew():readStream({vehicle}, passenger)
assert(startCalls == 0 and broadcasts == 0, "an inherited towing-vehicle connection cannot activate preheat")
vehicle.controlled = false
M.emptyNew():readStream({vehicle}, driver)
assert(startCalls == 0, "an unoccupied vehicle does not accept a request")
vehicle.controlled, vehicle.synchronized = true, false
M.emptyNew():readStream({vehicle}, driver)
assert(startCalls == 0, "an unsynchronized vehicle does not accept a request")
vehicle.synchronized = true
request[1] = vehicle
M.emptyNew():readStream(request, driver)
assert(startCalls == 1 and broadcasts == 1 and #request == 0)
assert(replica.spec_AdvancedDamageSystem.glowPlugActive == true, "requester receives authoritative activation")
M.emptyNew():readStream({vehicle}, driver)
assert(startCalls == 2 and broadcasts == 1, "refused duplicate requests do not rebroadcast")

assert(replica.spec_AdvancedDamageSystem.glowPlugReady == false)
vehicle.spec_AdvancedDamageSystem.glowPlugReady = true
M.sync(vehicle)
assert(replica.spec_AdvancedDamageSystem.glowPlugReady and replica.spec_AdvancedDamageSystem.glowPlugActive)
vehicle.spec_AdvancedDamageSystem.glowPlugActive = false
vehicle.spec_AdvancedDamageSystem.glowPlugReady = false
M.sync(vehicle)
assert(broadcasts == 3 and replica.spec_AdvancedDamageSystem.glowPlugActive == false, "cutoff reaches remote clients")
assert(replica.spec_AdvancedDamageSystem.glowPlugReady == false, "cutoff clears the ready lamp")
assert(not M.request(vehicle) and startCalls == 2, "listen host must be in the driver seat")
vehicle.entered = true
assert(M.request(vehicle) and startCalls == 3 and broadcasts == 4, "listen host uses the same server start")

vehicle.isClient = true
vehicle.spec_enterable.isEntered, vehicle.spec_enterable.isControlled = true, true
g_localPlayer = {userId = 1}
g_i18n = {getText = function(_, key) return key end}
local warnings = 0
function g_currentMission:showBlinkingWarning(key)
    assert(key == "ads_preheat_insufficient_power")
    warnings = warnings + 1
end
vehicle.spec_AdvancedDamageSystem.glowPlugActive = false
M.warnDriver(vehicle, "ads_preheat_insufficient_power")
assert(warnings == 1, "listen host sees the warning locally")
g_dedicatedServer = {}
M.warnDriver(vehicle, "ads_preheat_insufficient_power")
assert(warnings == 1, "a dedicated server must never open the HUD")

print("ADS_GlowPlugEventTest: requests, driver validation and authoritative transitions passed")

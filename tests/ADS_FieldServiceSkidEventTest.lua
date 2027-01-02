-- Field service station requests travel client -> server. The engine decodes a
-- received packet with eventClass.emptyNew() and then eventClass:readStream();
-- a class without emptyNew makes Server.lua:540 fail (issue #273).

local function assertEqual(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)), 2)
    end
end

-- Engine stand-ins: classes, events and the event registry.
function Class(members, baseClass)
    members = members or {}
    local mt = {__index = members}
    if baseClass ~= nil then setmetatable(members, {__index = baseClass}) end
    return mt
end

Event = {}
function Event.new(mt)
    return setmetatable({}, mt)
end

local registry = {}
function InitEventClass(class, name)
    assertEqual(registry[name], nil, name .. " registered once")
    registry[name] = class
    class.eventName = name
end

-- A token stream shared by writer and reader.
local stream, cursor = {}, 1
local function resetStream(tokens)
    stream, cursor = tokens or {}, 1
end
local function push(value) stream[#stream + 1] = value end
local function pop()
    local value = stream[cursor]
    cursor = cursor + 1
    return value
end
function streamWriteUIntN(_, value, bits)
    assert(value >= 0 and value < 2 ^ bits, "value fits in " .. bits .. " bits")
    push(value)
end
function streamReadUIntN() return pop() end
function streamWriteBool(_, value) push(value == true) return value == true end
function streamReadBool() return pop() end

local objects, nextId = {}, 1
NetworkUtil = {}
function NetworkUtil.writeNodeObject(_, object)
    if object.networkId == nil then
        object.networkId, nextId = nextId, nextId + 1
        objects[object.networkId] = object
    end
    push(object.networkId)
end
function NetworkUtil.readNodeObject() return objects[pop()] end

local serverConnection = {getIsServer = function() return true end}
local clientConnection = {getIsServer = function() return false end}
local remotePlayer = {name = "remote"}

local sent = {}
g_client = {getServerConnection = function()
    return {sendEvent = function(_, event) sent[#sent + 1] = event end}
end}
g_currentMission = {connectionsToPlayer = {[clientConnection] = remotePlayer}}

local calls = {}
ADS_FieldServiceSkid = {
    transferHolderTool = function(...) calls[#calls + 1] = {"holder", ...} end,
    fillFromBarrel = function(...) calls[#calls + 1] = {"fill", ...} end,
    setWorkLightsServer = function(...) calls[#calls + 1] = {"lights", ...} end,
    setCraneServer = function(...) calls[#calls + 1] = {"crane", ...} end,
}

-- The native push-handle entry request (service cart drawer interlock).
local nativeEntries = 0
VehicleEnterRequestEvent = {run = function() nativeEntries = nativeEntries + 1 end}
Utils = Utils or {}
Utils.overwrittenFunction = Utils.overwrittenFunction or function(old, new)
    return function(self, ...) return new(self, old, ...) end
end
local openDrawers = {}
ADS_FieldServiceSkid.isDrawerOpen = function(object) return openDrawers[object] == true end

dofile("scripts/events/ADS_FieldServiceSkidEvent.lua")

local classes = {
    "ADS_FieldServiceSkidFillEvent", "ADS_FieldServiceSkidHolderEvent", "ADS_FieldServiceSkidLightsEvent",
    "ADS_FieldServiceSkidCraneEvent",
}
for _, name in ipairs(classes) do
    local class = registry[name]
    assert(class ~= nil, name .. " is registered")
    assertEqual(type(class.emptyNew), "function", name .. " has emptyNew")
    local event = class.emptyNew()
    assertEqual(getmetatable(event).__index, class, name .. ".emptyNew builds its own class")
end

local function synced(object)
    object.getIsSynchronized = function() return true end
    return object
end

-- What Server.lua does with a received packet.
local function deliverToServer(event)
    resetStream()
    event:writeStream(1, serverConnection)
    resetStream(stream)
    local decoded = registry[event.eventName].emptyNew()
    decoded:readStream(1, clientConnection)
    assertEqual(cursor, #stream + 1, event.eventName .. " reads every written token")
end

local station = synced({})
local pallet = synced({})

ADS_FieldServiceSkidHolderEvent.sendRequest(station, 7, true)
ADS_FieldServiceSkidHolderEvent.sendRequest(station, 1, false)
ADS_FieldServiceSkidFillEvent.sendRequest(station, 4, pallet)
ADS_FieldServiceSkidLightsEvent.sendRequest(station, true)
ADS_FieldServiceSkidCraneEvent.sendRequest(station, true)
ADS_FieldServiceSkidCraneEvent.sendRequest(station, false)
assertEqual(#sent, 6, "each request is sent to the server")
for _, event in ipairs(sent) do deliverToServer(event) end

local expected = {
    {"holder", station, remotePlayer, 7, true},
    {"holder", station, remotePlayer, 1, false},
    {"fill", station, remotePlayer, 4, pallet},
    {"lights", station, remotePlayer, true},
    {"crane", station, remotePlayer, true},
    {"crane", station, remotePlayer, false},
}
assertEqual(#calls, #expected, "server handled every request")
for i, call in ipairs(expected) do
    for j, value in ipairs(call) do
        assertEqual(calls[i][j], value, string.format("request %d argument %d", i, j))
    end
end

-- Server replies never execute the request. Only the crane may return a
-- warning to the operator, using the existing station and deployment flag.
local warnings, dedicated = 0, false
dofile("scripts/ADS_Utils.lua")
ADS_Utils.isHeadlessServer = function() return dedicated end
g_i18n = {getText = function(_, key) return key end}
function g_currentMission:showBlinkingWarning(key)
    assertEqual(key, "ads_daily_supports_blocked", "outrigger warning")
    warnings = warnings + 1
end
calls = {}
for _, event in ipairs(sent) do
    resetStream()
    event:writeStream(1, clientConnection)
    resetStream(stream)
    registry[event.eventName].emptyNew():readStream(1, serverConnection)
    assertEqual(cursor, #stream + 1, event.eventName .. " consumes the request on clients")
end
assertEqual(#calls, 0, "client ignores a request packet")
assertEqual(warnings, 1, "only a failed deployment displays a warning")
do
    local reply
    remotePlayer.userId, g_localPlayer = 12, {userId = 11}
    clientConnection.sendEvent = function(_, event) reply = event end
    ADS_FieldServiceSkidCraneEvent.notifyUnsupported(station, 11)
    assert(warnings == 2 and reply == nil)
    dedicated = true
    ADS_FieldServiceSkidCraneEvent.notifyUnsupported(station, 19)
    assert(reply == nil)
    ADS_FieldServiceSkidCraneEvent.notifyUnsupported(station, 12)
    assert(reply.station == station and reply.deploy == true and warnings == 2)
    dedicated, g_localPlayer = false, nil
end

station.getIsSynchronized = function() return false end
deliverToServer(sent[5])
assertEqual(#calls, 0, "crane request rejects a station that has not synchronized")

-- Paid refills have a compact request and a buyer-only reply.
function streamWriteFloat32(_, value) push(value) end
function streamReadFloat32() return pop() end
FillType = {UNKNOWN = 0}
Farm = {PERMISSION = {BUY_VEHICLE = 42}}
ADS_Utils.isHeadlessServer = function() return false end
local allowed, purchases, receipt = true, 0
station.getIsSynchronized = function() return true end
station.getOwnerFarmId = function() return 7 end
ADS_FieldServiceSkid.isFluidStation = function(s) return s == station end
g_currentMission.getHasPlayerPermission = function(_, permission, connection, farmId)
    assert(permission == 42 and connection == clientConnection and farmId == 7)
    return allowed
end
ADS_FieldServiceSkid.purchaseRefill = function(s, player, rows, total)
    assert(s == station and player == remotePlayer and total == 940.5)
    assert(rows[1].fillType == 310 and rows[1].liters == 1 and rows[2].liters == 0)
    assert(rows[5].liters == 800 and rows[5].fillType == 3)
    purchases = purchases + 1
    return true, total
end
clientConnection.sendEvent = function(_, event) receipt = event end
ADS_StationRefillDialog = {onResult = function(ok, paid)
    assert(ok == allowed and paid == (allowed and 940.5 or 0))
end}
ADS_StationRefillEvent.send(station, {{liters=1, fillType=310}, {liters=0}, {liters=0}, {liters=0},
    {liters=800, fillType=3}}, 940.5)
for pass = 1, 2 do
    allowed = pass == 1
    deliverToServer(sent[#sent])
    assert(purchases == 1)
    resetStream()
    receipt:writeStream(1, clientConnection)
    resetStream(stream)
    ADS_StationRefillEvent.emptyNew():readStream(1, serverConnection)
    assert(cursor == #stream + 1)
end
-- The server refuses the push handle while the cart's drawer is open or
-- closing, also when the request crossed the drawer's open state.
local cartObject = {}
openDrawers[cartObject] = true
VehicleEnterRequestEvent.run({object = cartObject}, clientConnection)
assertEqual(nativeEntries, 0, "server refuses entry to a cart with its drawer open")
openDrawers[cartObject] = nil
VehicleEnterRequestEvent.run({object = cartObject}, clientConnection)
assertEqual(nativeEntries, 1, "a closed drawer leaves entry to the native request")
VehicleEnterRequestEvent.run({object = {}}, clientConnection)
assertEqual(nativeEntries, 2, "other vehicles enter as before")
print("ADS_FieldServiceSkidEventTest passed")

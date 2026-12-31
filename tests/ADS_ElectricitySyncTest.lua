Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end

FarmManager = {FARM_ID_SEND_NUM_BITS = 4, SPECTATOR_FARM_ID = 0}
ADS_Config = {ELECTRICITY = {DISPLAY_UPDATE_MS = 1000}}
dofile("scripts/ADS_Utils.lua")
dofile("scripts/events/ADS_ElectricitySyncEvent.lua")
local sync = ADS_ElectricitySyncEvent

local function write(stream, value, kind)
    stream[#stream + 1] = {value, kind}
end

local function read(stream, kind)
    stream.cursor = (stream.cursor or 0) + 1
    local entry = stream[stream.cursor]
    assert(entry ~= nil and entry[2] == kind, "stream field type must match in both directions")
    return entry[1]
end

function streamWriteUIntN(stream, value, width)
    assert(value >= 0 and value < 2 ^ width and value == math.floor(value))
    write(stream, value, width)
end
function streamReadUIntN(stream, width) return read(stream, width) end
function streamWriteUInt32(stream, value) streamWriteUIntN(stream, value, 32) end
function streamReadUInt32(stream) return streamReadUIntN(stream, 32) end
function streamWriteBool(stream, value) write(stream, value, "bool") return value end
function streamReadBool(stream) return read(stream, "bool") end
function streamWriteFloat32(stream, value) write(stream, ADS_Utils.toFloat32(value), "float32") end
function streamReadFloat32(stream) return read(stream, "float32") end

local function connection(isServer)
    return {
        sent = {},
        getIsServer = function() return isServer end,
        sendEvent = function(self, event)
            local stream = {}
            event:writeStream(stream, self)
            self.sent[#self.sent + 1] = stream
        end
    }
end

local toServer, toClient, toOtherClient, unknownClient = connection(true), connection(false), connection(false), connection(false)
local player, otherPlayer = {farmId = 1}, {farmId = 2}
local players = {[toClient] = player, [toOtherClient] = otherPlayer}
local rows = {
    [1] = {kw = 1.25, kWh = 31.5, cost = 12.75, lifetimeKWh = 100.5, dayKWh = 28, nightKWh = 3.5,
        generatedKW = 8, generatedKWh = 32, savedCost = 5.5},
    [2] = {kw = 2.5, kWh = 71.5, cost = 22.75, lifetimeKWh = 200.5, dayKWh = 59, nightKWh = 12.5}
}
local localFarmId, reads, lookupCount
reads, lookupCount = 0, 0
g_currentMission = {
    getFarmId = function() assert(g_server == nil); return localFarmId end,
    playerSystem = {getPlayerByConnection = function(_, sender)
        lookupCount = lookupCount + 1
        return players[sender]
    end}
}
g_client = {getServerConnection = function() return toServer end}
ADS_Electricity = {getFarmReading = function(farmId)
    assert(g_server ~= nil, "client requests the snapshot from the server")
    reads = reads + 1
    return rows[farmId]
end}

local server = {broadcastEvent = function() error("readings must only go to the requesting connection") end}
local function deliver(stream, sender)
    stream.cursor = 0
    g_server = not sender:getIsServer() and server or nil
    sync.emptyNew():readStream(stream, sender)
    g_server = nil
    assert(stream.cursor == #stream, "all fields consumed including when the request or reply is ignored")
end

g_time = 1000
assert(sync.getFarmReading(nil) == nil and #toServer.sent == 0)
localFarmId = FarmManager.SPECTATOR_FARM_ID
assert(sync.getFarmReading(localFarmId) == nil and #toServer.sent == 0)
localFarmId = 1
assert(sync.getFarmReading(2) == nil and #toServer.sent == 0, "client sends requests only for its own farm")
assert(sync.getFarmReading(1) == nil and #toServer.sent == 1, "opening the inventory starts a query")
assert(sync.getFarmReading(1) == nil and #toServer.sent == 1, "reopening before the reply does not duplicate the query")

deliver(toServer.sent[1], unknownClient)
deliver(toServer.sent[1], toOtherClient)
assert(reads == 0 and #toOtherClient.sent == 0 and #unknownClient.sent == 0)
deliver(toServer.sent[1], toClient)
assert(reads == 1 and #toClient.sent == 1, "a joined member receives its farm's opening snapshot")
local lookups = lookupCount
for _ = 1, 100 do deliver(toServer.sent[1], toClient) end
assert(reads == 1 and #toClient.sent == 1 and lookupCount == lookups, "request spam is limited before player lookup")

g_time = 1999
assert(sync.getFarmReading(1) == nil and #toServer.sent == 1)
g_time = 2000
sync.getFarmReading(1)
assert(#toServer.sent == 2, "an unacknowledged reply can be recovered on the next poll")
deliver(toServer.sent[2], toClient)
assert(reads == 2 and #toClient.sent == 2)
deliver(toClient.sent[1], toServer)
local reading = sync.getFarmReading(1)
assert(reading.kw == 1.25 and reading.kWh == 31.5 and reading.cost == 12.75 and reading.lifetimeKWh == 100.5)
assert(reading.dayKWh == 28 and reading.nightKWh == 3.5)
assert(reading.generatedKW == 8 and reading.generatedKWh == 32 and reading.savedCost == 5.5)

g_time = 3000
sync.getFarmReading(1)
deliver(toServer.sent[3], toClient)
assert(reads == 3 and #toClient.sent == 2, "the first delivered revision suffices to suppress duplicates after a retry")
rows[1].kWh = 31.5 + 2 ^ -30
g_time = 4000
sync.getFarmReading(1)
deliver(toServer.sent[4], toClient)
assert(#toClient.sent == 2, "changes below stream precision produce no redundant reply")

g_time = 5000
rows[1].kWh = 33.25
sync.getFarmReading(1)
deliver(toServer.sent[5], toClient)
deliver(toClient.sent[3], toServer)
deliver(toClient.sent[2], toServer)
assert(sync.getFarmReading(1).kWh == 33.25, "an older reply cannot overwrite a newer reading")

g_time = 6000
rows[1] = nil
sync.getFarmReading(1)
deliver(toServer.sent[6], toClient)
deliver(toClient.sent[4], toServer)
assert(sync.getFarmReading(1) == nil, "an unavailable server snapshot clears a previously shown reading")

g_time = 7000
rows[1] = reading
sync.getFarmReading(1)
deliver(toServer.sent[7], toClient)
localFarmId, player.farmId = 2, 2
deliver(toClient.sent[5], toServer)
assert(sync.getFarmReading(2) == nil and #toServer.sent == 7, "farm changes discard the cache without bypassing the poll interval")
assert(sync.getFarmReading(1) == nil, "former farm readings are inaccessible after switching farms")

g_time = 8000
sync.getFarmReading(2)
deliver(toServer.sent[8], toClient)
deliver(toClient.sent[6], toServer)
assert(sync.getFarmReading(2).lifetimeKWh == 200.5, "a fresh, authorized reading follows the new farm")
assert(sync.getFarmReading(2).generatedKWh == 0 and #toClient.sent[6] == #toClient.sent[1] - 3,
    "without generation the server omits all three optional floats")
assert(#toOtherClient.sent == 0, "other clients on the same farm receive no unsolicited readings")

g_time = 9000
sync.getFarmReading(2)
player.farmId = FarmManager.SPECTATOR_FARM_ID
local readsBefore = reads
deliver(toServer.sent[9], toClient)
assert(reads == readsBefore and #toClient.sent == 6, "server membership is checked on every accepted request")
localFarmId = FarmManager.SPECTATOR_FARM_ID
assert(sync.getFarmReading(localFarmId) == nil and #toServer.sent == 9)

g_time = 12000
assert(#toServer.sent == 9 and #toClient.sent == 6, "elapsed time alone causes no traffic")

localFarmId, player.farmId = 2, 2
sync.getFarmReading(2)
deliver(toServer.sent[10], toClient)
deliver(toClient.sent[7], toServer)
assert(sync.getFarmReading(2).lifetimeKWh == 200.5)
sync.reset()
deliver(toClient.sent[7], toServer)
assert(sync.getFarmReading(2) == nil and #toServer.sent == 11, "map reset drops cache and request limit")
deliver(toServer.sent[11], toClient)
assert(#toClient.sent == 8, "map reset drops the server-side limit and delivered revision")
deliver(toClient.sent[8], toServer)
assert(sync.getFarmReading(2).kw == 2.5)

g_time = 13000
rows[2].dayKWh, rows[2].nightKWh = 58, 13.5
sync.getFarmReading(2)
deliver(toServer.sent[12], toClient)
deliver(toClient.sent[9], toServer)
assert(sync.getFarmReading(2).nightKWh == 13.5, "a changed tariff breakdown alone refreshes the meter")

-- A player can leave and rejoin the same farm number without opening a display in between.
g_localPlayer = player
g_time = 14000
rows[2].kw = 1.75
sync.getFarmReading(2)
deliver(toServer.sent[13], toClient)
local function switch(id)
    localFarmId, player.farmId = id, id
    sync:onPlayerFarmChanged(player)
end
switch(FarmManager.SPECTATOR_FARM_ID)
switch(2)
deliver(toClient.sent[10], toServer)
assert(sync.getFarmReading(2) == nil, "old membership data must not reappear after rejoining the same farm ID")
g_time = 15000
sync.getFarmReading(2)
deliver(toServer.sent[14], toClient)
deliver(toClient.sent[11], toServer)
sync:onPlayerFarmChanged(otherPlayer)
assert(sync.getFarmReading(2).kw == 1.75, "a different player switching farms does not affect local readings")
sync:invalidateReading()
assert(sync.getFarmReading(2) == nil, "at the start of a month the prior bill should no longer be shown")

-- A bill is a one-shot event. It does not depend on a request or acknowledge
-- a reading. Check the actual stream widths and order even on a discarded bill.
local bill = ADS_ElectricityBillEvent.emptyNew()
bill.farmId, bill.month, bill.amount, bill.kWh = 1, 257, 12.35, 105.75
local wire = {}
bill:writeStream(wire, toClient)
assert(#wire == 4 and wire[1][2] == FarmManager.FARM_ID_SEND_NUM_BITS and wire[2][2] == 32)
assert(wire[3][2] == "float32" and wire[4][2] == "float32")
local received = ADS_ElectricityBillEvent.emptyNew()
received:readStream(wire, toServer)
assert(wire.cursor == #wire and received.farmId == 1 and received.month == 257)
assert(received.amount == ADS_Utils.toFloat32(12.35) and received.kWh == 105.75)

print("ADS_ElectricitySyncTest: PASS")

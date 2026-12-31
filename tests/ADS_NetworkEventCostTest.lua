local F = dofile("tests/ADS_NetworkCostFixture.lua")
dofile("scripts/events/ADS_WorkshopStateSyncEvent.lua")
dofile("scripts/events/ADS_ElectricitySyncEvent.lua")

local function capture(connection)
    connection.sent, connection.bits = {}, 0
    function connection:sendEvent(event)
        local stream = F.stream()
        event:writeStream(stream, self)
        self.sent[#self.sent + 1] = stream
        self.bits = self.bits + stream.bits
    end
    return connection
end

local function deliver(event, stream, sender)
    event.emptyNew():readStream(stream, sender)
    assert(stream.index == #stream, "the receiver must consume the complete event")
end

local warrantyRecordBudget = 224 * 8
local workshop, warranty, workshopEvent = ADS_WorkshopState, ADS_Warranty, ADS_WorkshopStateSyncEvent
local clients, broadcastCount = {}, 0
for i = 1, 8 do clients[i] = capture(F.connection()) end
local server = {broadcastEvent = function(_, event, _, excluded, object)
    assert(excluded == nil and object == nil, "workshop state must reach every connected client")
    broadcastCount = broadcastCount + 1
    for _, client in ipairs(clients) do client:sendEvent(event) end
end}
g_server = server
g_currentMission.getIsServer = function() return g_server ~= nil end

local function getOperatingTime(vehicle)
    return vehicle.operatingTime or 0
end

local vehicles = {}
for i = 1, 300 do
    local vehicle = {uniqueId = ("vehicle-%08d"):format(i), isServer = true, age = 0,
        spec_AdvancedDamageSystem = {}, getOperatingTime = getOperatingTime}
    vehicles[i] = vehicle
    warranty.refresh(vehicle)
end
assert(broadcastCount == 0, "warranty initialization is deferred until the workshop flush")
workshop.flushPendingSync()
assert(broadcastCount == #vehicles, "initialization may send each new record once")
local initialBits = 0
for _, client in ipairs(clients) do
    assert(#client.sent == #vehicles)
    for _, stream in ipairs(client.sent) do
        assert(stream.bits > 0 and stream.bits <= warrantyRecordBudget,
            "one fresh warranty record must fit within 224 payload bytes")
        assert(stream.ids == 0, "warranty records can be delivered before the vehicle is resolved")
    end
    initialBits = initialBits + client.bits
end
F.report("Workshop warranty initialization to 8 clients", initialBits, #vehicles * #clients)

for _, vehicle in ipairs(vehicles) do warranty.refresh(vehicle) end
workshop.flushPendingSync()
assert(broadcastCount == #vehicles, "refreshing initialized warranties sends zero events")

local changed = vehicles[1]
changed.operatingTime = 3600000
assert(warranty.resetForInitialization(changed))
changed.operatingTime = 7200000
assert(warranty.resetForInitialization(changed))
workshop.flushPendingSync()
workshop.flushPendingSync()
assert(broadcastCount == #vehicles + 1, "same-frame changes to one record send only its final state")
local coalescedBits = 0
for _, client in ipairs(clients) do
    local stream = client.sent[#vehicles + 1]
    assert(#client.sent == #vehicles + 1 and stream.bits > 0 and stream.bits <= warrantyRecordBudget)
    coalescedBits = coalescedBits + stream.bits
end
F.report("Workshop one coalesced warranty update to 8 clients", coalescedBits, #clients)

local joining = capture(F.connection())
workshop.synchronize(joining)
assert(#joining.sent == #vehicles and broadcastCount == #vehicles + 1, "the join snapshot goes only to the new client")
for _, stream in ipairs(joining.sent) do
    assert(stream.bits > 0 and stream.bits <= warrantyRecordBudget and stream.ids == 0)
end
F.report("Workshop warranty snapshot to one joining client", joining.bits, #joining.sent)

clients[#clients + 1] = joining
g_server = nil
for _, client in ipairs(clients) do
    workshop.reset()
    for _, stream in ipairs(client.sent) do deliver(workshopEvent, stream, F.server) end
    for i, vehicle in ipairs(vehicles) do
        local record = warranty.getRecord(vehicle)
        assert(record.initialized and record.factory.covered, "every client gets factory warranty for each vehicle")
        assert(record.baselineOpHours == (i == 1 and 2 or 0), "clients get the final warranty state")
    end
end

FarmManager = {FARM_ID_SEND_NUM_BITS = 4, SPECTATOR_FARM_ID = 0}
local poll, requestingClient = ADS_ElectricitySyncEvent, capture(F.connection())
local toServer = capture(F.server)
local reading = {kw = 10, kWh = 20, cost = 2, lifetimeKWh = 100, dayKWh = 15, nightKWh = 5,
    generatedKW = 1, generatedKWh = 7, savedCost = 0.75}
g_currentMission.getFarmId = function() return 1 end
g_currentMission.playerSystem = {getPlayerByConnection = function(_, connection)
    if connection == requestingClient then return {farmId = 1} end
end}
g_client = {getServerConnection = function() return toServer end}
ADS_Electricity = {getFarmReading = function(farmId)
    assert(farmId == 1)
    return reading
end}
server.broadcastEvent = function() error("electricity readings must travel only to the requesting client") end

local function pollOnce()
    g_time = g_time + ADS_Config.ELECTRICITY.DISPLAY_UPDATE_MS
    local expected = #toServer.sent + 1
    poll.getFarmReading(1)
    poll.getFarmReading(1)
    assert(#toServer.sent == expected, "both displays share a single query")
    g_server = server
    deliver(poll, toServer.sent[expected], requestingClient)
    g_server = nil
end

pollOnce()
assert(#requestingClient.sent == 1)
deliver(poll, requestingClient.sent[1], toServer)
local received = poll.getFarmReading(1)
for field, value in pairs(reading) do assert(received[field] == value, field .. " round trip") end
for _ = 1, 5 do pollOnce() end
assert(#requestingClient.sent == 1, "an acknowledged, unchanged reading sends no replies")
-- An OD-65 plugged into the grid adds just its charger load, even if the
-- same display already has local generation and unchanged cumulative kWh.
reading.kw = reading.kw + 0.036
pollOnce()
assert(#requestingClient.sent == 2, "a changed reading sends one addressed reply")
deliver(poll, requestingClient.sent[2], toServer)
received = poll.getFarmReading(1)
assert(math.abs(received.kw - 10.036) < 1e-6 and received.kWh == 20 and received.generatedKW == 1)
pollOnce()
assert(#requestingClient.sent == 2, "acknowledging the new revision suppresses further replies")
reading.kWh = 21
pollOnce()
assert(#requestingClient.sent == 3, "a cumulative reading change is visible at constant power")
deliver(poll, requestingClient.sent[3], toServer)
assert(poll.getFarmReading(1).kWh == 21)
pollOnce()
assert(#requestingClient.sent == 3, "a steady reading is not resent")
local requestBits = FarmManager.FARM_ID_SEND_NUM_BITS + 64
assert(toServer.bits == #toServer.sent * requestBits, "a request carries only the farm and two counters")
assert(requestingClient.bits == #requestingClient.sent * (requestBits + 2 + 9 * 32),
    "a generating farm sends presence and generation flags plus nine readings")
reading.generatedKW, reading.generatedKWh, reading.savedCost = 0, 0, 0
pollOnce()
assert(#requestingClient.sent == 4 and requestingClient.sent[4].bits == requestBits + 2 + 6 * 32,
    "a farm without generation omits the three additional readings")
deliver(poll, requestingClient.sent[4], toServer)
assert(poll.getFarmReading(1).generatedKWh == 0, "a compact reading clears the previous generation")
F.report("Electricity requests from one polling client", toServer.bits, #toServer.sent)
F.report("Electricity addressed reading replies", requestingClient.bits, #requestingClient.sent)

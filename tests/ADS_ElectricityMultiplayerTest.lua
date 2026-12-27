-- One headless server and eight independent clients. Only the serialized
-- request and reply cross environments. Stream types are checked in ElectricitySyncTest.
local hour = 3600000
local function noop() end
local function write(stream, value) stream[#stream + 1] = value end
local function read(stream) return table.remove(stream, 1) end
local function near(a, b) assert(math.abs(a - b) < 1e-6, tostring(a) .. " expected " .. b) end

local function peer()
    local e = setmetatable({
        g_time = 0, g_currentModDirectory = "", g_currentModName = "ADS",
        g_currentMission = {}, addModEventListener = noop, InitEventClass = noop,
        FarmManager = {FARM_ID_SEND_NUM_BITS = 4, SPECTATOR_FARM_ID = 0},
        Class = function(t) return {__index = t} end,
        Event = {new = function(mt) return setmetatable({}, mt) end},
        streamWriteUIntN = write, streamWriteUInt32 = write, streamWriteBool = write, streamWriteFloat32 = write,
        streamReadUIntN = read, streamReadUInt32 = read, streamReadBool = read, streamReadFloat32 = read
    }, {__index = _G})
    e._G = e
    for _, file in ipairs({"ADS_Config", "ADS_Utils", "ADS_RoomProbe", "core/ADS_Electricity", "events/ADS_ElectricitySyncEvent"}) do
        setfenv(assert(loadfile("scripts/" .. file .. ".lua")), e)()
    end
    return e
end

local server, players, bills, samples = peer(), {}, {}, 0
local grid, mission = server.ADS_Electricity, server.g_currentMission
server.g_server, server.g_dedicatedServer = {}, {}
server.g_farmManager = {getFarmById = function(_, id) return id == 1 or id == 2 end}
server.MoneyType = {register = function(name) return name end}
mission.playerSystem = {getPlayerByConnection = function(_, c) return players[c] end}
local env = {currentYear = 1, currentPeriod = 1, daysPerPeriod = 1, currentDayInPeriod = 1,
    currentDay = 1, currentMonotonicDay = 1, dayTime = 20 * hour}
mission.environment = env
function mission:addMoney(amount, id, kind, addChange, show)
    assert(kind == "adsElectricityCosts" and addChange and show)
    assert(bills[id] == nil, "only one charge for each farm")
    bills[id] = -amount
end
server.ADS_WallHeater = {
    flushElectricity = function() samples = samples + 1 end,
    getLoadKW = function(item) return item.kw end
}
grid.loadMap()
grid.startMission()
for id = 1, 2 do
    local item = {isServer = true, adsWallHeater = {}, kw = id, getOwnerFarmId = function() return id end}
    assert(grid.connect(item, nil))
    grid.setLoad(item, item.kw)
end

local requests, replies, clients = 0, 0, {}
local function transmit(event, target, receiver, sender)
    local stream = {}
    event:writeStream(stream, target)
    receiver.ADS_ElectricitySyncEvent.emptyNew():readStream(stream, sender)
    assert(#stream == 0)
end
local function join(id)
    local client = peer()
    local upstream = {getIsServer = function() return true end}
    local downstream = {getIsServer = function() return false end}
    players[downstream] = {farmId = id}
    client.g_localPlayer = {farmId = id}
    client.g_currentMission.getFarmId = function() return client.g_localPlayer.farmId end
    client.g_client = {getServerConnection = function() return upstream end}
    function upstream:sendEvent(event)
        requests = requests + 1
        transmit(event, self, server, downstream)
    end
    function downstream:sendEvent(event)
        replies = replies + 1
        assert(event.farmId == players[self].farmId and event.reading.kw == id)
        transmit(event, self, client, upstream)
    end
    clients[#clients + 1] = client
end

local function poll(client, day, night, lifetime)
    client.g_time = server.g_time
    local id = client.g_localPlayer.farmId
    local get = client.ADS_Electricity.getFarmReading
    assert(get(3 - id) == nil)
    local row = assert(get(id))
    assert(get(id) == row, "inventory and meter share the reply")
    near(row.kw, id)
    near(row.dayKWh, day * id)
    near(row.nightKWh, night * id)
    near(row.kWh, (day + night) * id)
    near(row.cost, (day * 0.20 + night * 0.10) * id)
    near(row.lifetimeKWh, lifetime * id)
end

env.dayTime, server.g_time = 22 * hour, 1000
for i = 1, 8 do
    join(1 + i % 2)
    poll(clients[i], 1, 1, 2)
end
assert(samples == 2 and requests == 8 and replies == 8, "one shared server sample even on simultaneous joins")
server.g_time = 2000
for _, client in ipairs(clients) do poll(client, 1, 1, 2) end
assert(samples == 4 and requests == 16 and replies == 8, "no repeat snapshots while game time is paused")

-- Sleep across the month boundary. Each farm's archive callback may also run.
env.dayTime, env.currentDay, env.currentMonotonicDay, env.currentPeriod = 7 * hour, 2, 2, 2
server.g_time = 3000
for _ = 1, 4 do grid.onCalendarChanged() end
near(bills[1], 0.50)
near(bills[2], 1.00)
for _, client in ipairs(clients) do
    client.ADS_ElectricitySyncEvent.invalidateReading()
    poll(client, 0, 7, 11)
end
assert(samples == 8 and requests == 24 and replies == 16, "one settlement and one new display sample")
print("ADS_ElectricityMultiplayerTest: PASS")

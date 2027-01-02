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
    assert(kind == "adsElectricityCosts" and addChange == false and show == false)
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
local function attachHud(machine, label)
    local messages = {}
    machine.FSBaseMission = {INGAME_NOTIFICATION_CRITICAL = 3}
    machine.g_i18n = {
        getText = function(_, key)
            assert(key == "ads_electricityBill")
            return label
        end,
        formatMoney = function(_, value, dp, symbol)
            assert(symbol)
            return string.format("%." .. dp .. "f $", value)
        end,
        formatNumber = function(_, value, dp) return string.format("%." .. dp .. "f", value) end
    }
    function machine.g_currentMission:addIngameNotification(kind, message)
        assert(kind == 3)
        messages[#messages + 1] = message
    end
    return messages
end

local packets = {}
function mission:broadcastEventToFarm(event, id, sendLocal)
    assert(sendLocal == false and id == event.farmId, "listen host must not receive the network copy")
    local wire = {}
    event:writeStream(wire, {getIsServer = function() return false end})
    assert(#wire == 4 and wire[1] == id)
    packets[#packets + 1] = wire
    for _, client in ipairs(clients) do
        if players[client.downstream].farmId == id then client.receiveBill(wire) end
    end
end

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
    client.downstream = downstream
    client.messages = attachHud(client, #clients < 4 and "- %s (Electricity · %s kWh)" or "- %s (Электричество · %s кВт·ч)")
    function client.receiveBill(packet, sender)
        local stream = {unpack(packet)}
        client.ADS_ElectricityBillEvent.emptyNew():readStream(stream, sender or upstream)
        assert(#stream == 0)
    end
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
assert(#packets == 2, "one notification per charged farm, independent of display polling")
for i, client in ipairs(clients) do
    local id = client.g_localPlayer.farmId
    local amount = id == 1 and "0.50 $" or "1 $"
    local label = i <= 4 and "Electricity · %d kWh" or "Электричество · %d кВт·ч"
    assert(client.messages[1] == "- " .. amount .. " (" .. string.format(label, 4 * id) .. ")")
    for _, packet in ipairs(packets) do client.receiveBill(packet) end
    assert(#client.messages == 1, "discard duplicate and foreign farm notifications")
end
for _, client in ipairs(clients) do
    client.ADS_ElectricitySyncEvent.invalidateReading()
    poll(client, 0, 7, 11)
end
assert(samples == 8 and requests == 24 and replies == 16, "one settlement and one new display sample")

-- A late joiner gets current readings only. Never accept a client-originated
-- notification, a stale server connection, or mail for a farm just left.
join(1)
local late = clients[9]
poll(late, 0, 7, 11)
local first = packets[1][1] == 1 and packets[1] or packets[2]
late.receiveBill(first, late.downstream)
late.receiveBill(first, {getIsServer = function() return true end})
late.g_localPlayer.farmId = 2
late.receiveBill(first)
assert(#late.messages == 0)
late.g_localPlayer.farmId = 1

-- Listen host and connected clients. Two equal bills in consecutive months
-- are distinct, including for a player who never opened any display.
server.g_dedicatedServer = nil
mission.getFarmId = function() return 1 end
local host = attachHud(server, "- %s (Electricity · %s kWh)")
server.ADS_ElectricityBillEvent.send(2, 14, 125, 750)
assert(#host == 0)
server.ADS_ElectricityBillEvent.send(1, 14, 125, 750)
server.ADS_ElectricityBillEvent.send(1, 15, 125, 750)
assert(#host == 2 and host[1] == "- 125 $ (Electricity · 750 kWh)" and host[1] == host[2])
assert(#late.messages == 2 and late.messages[1] == "- 125 $ (Электричество · 750 кВт·ч)")
late.receiveBill(packets[#packets])
assert(#late.messages == 2)
local spoof = {1, 16, 5, 25}
server.ADS_ElectricityBillEvent.emptyNew():readStream(spoof, late.downstream)
assert(#spoof == 0 and #host == 2)

-- A fresh map can reuse old farm and month numbers.
grid.reset()
clients = {}
server.ADS_ElectricityBillEvent.send(1, 14, 0.0003, 0.003)
assert(host[3] == "- < 0.01 $ (Electricity · < 0.01 kWh)")

local cards = {}
local fallbackGetText = server.g_i18n.getText
server.g_i18n.getText = function(self, key)
    if key == "ads_electricityExpense" then return "Расходы на электричество" end
    if key == "ads_electricityBill_details" then return "- %s · %s кВт·ч" end
    return fallbackGetText(self, key)
end
server.ADS_Hud = {showSideNotice = function(title, body, kind, icon)
    cards[#cards + 1] = {title = title, body = body, kind = kind, icon = icon}
    return true
end}
server.ADS_ElectricityBillEvent.send(2, 15, 5, 25)
assert(#cards == 0, "another farm's bill never appears in the HUD")
server.ADS_ElectricityBillEvent.send(1, 15, 5, 25)
server.ADS_ElectricityBillEvent.send(1, 15, 5, 25)
assert(#cards == 1 and #host == 3, "the current bill appears once as an ADS card")
assert(cards[1].title == "Расходы на электричество" and cards[1].body == "- 5 $ · 25 кВт·ч",
    "the card displays the localized subject and bill details")
assert(cards[1].kind == "info" and cards[1].icon == "power")
print("ADS_ElectricityMultiplayerTest: PASS")

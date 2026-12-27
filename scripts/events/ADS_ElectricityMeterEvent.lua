-- A request carries the state the player saw. Only the server can send
-- the confirmed pose and page to peers that know this cabinet. Keeping
-- presses separate avoids coalescing two actions in one dirty update.
ADS_ElectricityMeterEvent = ADS_ElectricityMeterEvent or {}
local M = ADS_ElectricityMeterEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_ElectricityMeterEvent")

local actions = {[0] = "door", "menu", "reset"}
local ids = {}
for id, action in pairs(actions) do ids[action] = id end

function M.emptyNew()
    return Event.new(eventMt)
end

function M:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.item)
    streamWriteUIntN(streamId, ids[self.action], 2)
    if connection:getIsServer() then
        streamWriteUIntN(streamId, self.expected, 2)
    else
        streamWriteBool(streamId, self.open)
        streamWriteUIntN(streamId, self.page, 2)
    end
end

function M:readStream(streamId, connection)
    local item = NetworkUtil.readNodeObject(streamId)
    local action = actions[streamReadUIntN(streamId, 2)]
    if connection:getIsServer() then
        local open, page = streamReadBool(streamId), streamReadUIntN(streamId, 2)
        if action and ADS_ElectricityMeter then ADS_ElectricityMeter.applyConfirmation(item, action, open, page) end
        return
    end
    local expected = streamReadUIntN(streamId, 2)
    if not action or not ADS_ElectricityMeter then return end
    local players = g_currentMission and g_currentMission.playerSystem
    local player = players and players:getPlayerByConnection(connection)
    if player then ADS_ElectricityMeter.requestServer(item, player, action, expected) end
end

function M.confirm(item, action, open, page)
    local event = M.emptyNew()
    event.item, event.action, event.open, event.page = item, action, open, page
    g_server:broadcastEvent(event, false, nil, item)
end

function M.request(item, player, action, expected)
    if not item or not ids[action] or expected == nil then return false end
    if item.isServer then return ADS_ElectricityMeter.requestServer(item, player, action, expected) end
    local key, _, current = ADS_ElectricityMeter.getControlKey(item, player, action)
    if not key or current ~= expected then return false end
    local event = M.emptyNew()
    event.item, event.action, event.expected = item, action, expected
    g_client:getServerConnection():sendEvent(event)
    return true
end

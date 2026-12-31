-- Client intents only. Replication of the accepted state belongs to the placeable.
ADS_WasteOilGeneratorEvent = ADS_WasteOilGeneratorEvent or {}
local M = ADS_WasteOilGeneratorEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_WasteOilGeneratorEvent")

function M.emptyNew()
    return Event.new(eventMt)
end

function M:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.item)
    streamWriteBool(streamId, self.hatch)
    streamWriteBool(streamId, self.expected)
end

function M:readStream(streamId, connection)
    local item = NetworkUtil.readNodeObject(streamId)
    local action = streamReadBool(streamId) and "hatch" or "switch"
    local expected = streamReadBool(streamId)
    if connection:getIsServer() or not g_server then return end
    local players = g_currentMission and g_currentMission.playerSystem
    local player = players and players:getPlayerByConnection(connection)
    if player then ADS_WasteOilGenerator.requestServer(item, player, action, expected) end
end

function M.request(item, player, action, expected)
    if not item or (action ~= "switch" and action ~= "hatch") or expected == nil then return false end
    if item.isServer then return ADS_WasteOilGenerator.requestServer(item, player, action, expected) end
    local key, _, current = ADS_WasteOilGenerator.getControlKey(item, player, action)
    if not key or current ~= expected or key == "ads_generator_empty" then return false end
    local event = M.emptyNew()
    event.item, event.hatch, event.expected = item, action == "hatch", expected
    g_client:getServerConnection():sendEvent(event)
    return true
end

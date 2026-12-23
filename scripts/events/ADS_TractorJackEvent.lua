ADS_TractorJackEvent = {}
local M = ADS_TractorJackEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_TractorJackEvent")

local ACTION_BITS = 2

function M.emptyNew()
    return Event.new(eventMt)
end

function M:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.jack)
    streamWriteUIntN(streamId, self.action, ACTION_BITS)
end

function M:readStream(streamId, connection)
    local jack = NetworkUtil.readNodeObject(streamId)
    local action = streamReadUIntN(streamId, ACTION_BITS)
    if not connection:getIsServer() and jack ~= nil and jack.getIsSynchronized ~= nil and jack:getIsSynchronized() then
        ADS_TractorJack.requestServer(jack, g_currentMission.connectionsToPlayer[connection], action)
    end
end

function M.sendRequest(jack, action)
    local event = M.emptyNew()
    event.jack, event.action = jack, action
    g_client:getServerConnection():sendEvent(event)
end

ADS_TractorJackEvent = {}
local M = ADS_TractorJackEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_TractorJackEvent")

function M.emptyNew()
    return Event.new(eventMt)
end

function M:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.jack)
    streamWriteBool(streamId, self.pump)
end

function M:readStream(streamId, connection)
    local jack = NetworkUtil.readNodeObject(streamId)
    local pump = streamReadBool(streamId)
    if not connection:getIsServer() and jack ~= nil and jack.getIsSynchronized ~= nil and jack:getIsSynchronized() then
        ADS_TractorJack.requestServer(jack, g_currentMission.connectionsToPlayer[connection], pump)
    end
end

function M.sendRequest(jack, pump)
    local event = M.emptyNew()
    event.jack, event.pump = jack, pump
    g_client:getServerConnection():sendEvent(event)
end

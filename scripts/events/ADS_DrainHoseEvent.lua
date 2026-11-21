-- Requests carry no outlet position or fluid amount. The server resolves both
-- from the held tool and its vehicle, and owns native hand-tool possession.
ADS_DrainHoseEvent = ADS_DrainHoseEvent or {}
local M = ADS_DrainHoseEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_DrainHoseEvent")

function M.emptyNew()
    return Event.new(eventMt)
end

function M.new(vehicle, key, action)
    local self = M.emptyNew()
    self.vehicle, self.key, self.action = vehicle, key, action
    return self
end

function M:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteString(streamId, self.key)
    streamWriteString(streamId, self.action)
end

function M:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.key = streamReadString(streamId)
    self.action = streamReadString(streamId)
    self:run(connection)
end

function M:run(connection)
    if connection:getIsServer() then return end
    local player = g_currentMission.connectionsToPlayer[connection]
    ADS_DrainHose.handleRequestServer(self.vehicle, self.key, self.action, player)
end

function M.send(vehicle, key, action)
    if g_server ~= nil then
        return ADS_DrainHose.handleRequestServer(vehicle, key, action, g_localPlayer)
    end
    g_client:getServerConnection():sendEvent(M.new(vehicle, key, action))
    return true
end

-- The owner supplies a look ray, never a receiver or fluid amount. Moving
-- aim uses the held tool ID instead of repeating vehicle and fluid strings.
ADS_DrainHoseEvent = ADS_DrainHoseEvent or {}
local M = ADS_DrainHoseEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_DrainHoseEvent")

function M.emptyNew()
    return Event.new(eventMt)
end

function M.new(vehicle, key, action, ray, tool)
    local self = M.emptyNew()
    self.vehicle, self.key, self.action = vehicle, key, action
    self.ray, self.tool = ray, tool
    return self
end

function M:writeStream(streamId, connection)
    if streamWriteBool(streamId, self.action == "aim") then
        NetworkUtil.writeNodeObject(streamId, self.tool)
        ADS_DrainHose.writeRay(streamId, self.ray)
        return
    end
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteString(streamId, self.key)
    streamWriteString(streamId, self.action)
    if self.action == "toggle" then ADS_DrainHose.writeRay(streamId, self.ray) end
end

function M:readStream(streamId, connection)
    if streamReadBool(streamId) then
        self.action = "aim"
        self.tool = NetworkUtil.readNodeObject(streamId)
        self.ray = ADS_DrainHose.readRay(streamId)
    else
        self.vehicle = NetworkUtil.readNodeObject(streamId)
        self.key = streamReadString(streamId)
        self.action = streamReadString(streamId)
        if self.action == "toggle" then self.ray = ADS_DrainHose.readRay(streamId) end
    end
    self:run(connection)
end

function M:run(connection)
    if connection:getIsServer() then return end
    local player = g_currentMission.connectionsToPlayer[connection]
    if self.action == "aim" then
        ADS_DrainHose.setAimServer(self.tool, player, self.ray)
    else
        ADS_DrainHose.handleRequestServer(self.vehicle, self.key, self.action, player, self.ray)
    end
end

function M.send(vehicle, key, action, ray, tool)
    if g_server ~= nil then
        return ADS_DrainHose.handleRequestServer(vehicle, key, action, g_localPlayer)
    end
    g_client:getServerConnection():sendEvent(M.new(vehicle, key, action, ray, tool))
    return true
end

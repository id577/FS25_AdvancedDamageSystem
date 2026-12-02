ADS_BatteryTesterEvent = {}
local M = ADS_BatteryTesterEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_BatteryTesterEvent")

function M.emptyNew()
    return Event.new(eventMt)
end

function M:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.tool)
    if streamWriteBool(streamId, self.target ~= nil) then
        NetworkUtil.writeNodeObject(streamId, self.target)
        for i = 1, 6 do
            streamWriteFloat32(streamId, self.contact[i])
        end
    end
end

function M:readStream(streamId, connection)
    self.tool = NetworkUtil.readNodeObject(streamId)
    if streamReadBool(streamId) then
        self.target = NetworkUtil.readNodeObject(streamId)
        self.contact = {}
        for i = 1, 6 do
            self.contact[i] = streamReadFloat32(streamId)
        end
        if self.target == nil then
            return
        end
    end
    if connection ~= nil and not connection:getIsServer() and self.tool ~= nil
        and self.tool:getIsSynchronized() then
        local connections = g_currentMission ~= nil and g_currentMission.connectionsToPlayer or nil
        local player = connections ~= nil and connections[connection] or nil
        if player ~= nil then
            ADS_BatteryTester.requestServer(self.tool, player, self.target, self.contact)
        end
    end
end

function M.sendRequest(tool, target, contact)
    local event = M.emptyNew()
    event.tool, event.target, event.contact = tool, target, contact
    g_client:getServerConnection():sendEvent(event)
end

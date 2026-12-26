ADS_ToolCaseEvent = ADS_ToolCaseEvent or {}
local M = ADS_ToolCaseEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_ToolCaseEvent")

function M.emptyNew()
    return Event.new(eventMt)
end

function M:writeStream(streamId, connection)
    if connection:getIsServer() then
        NetworkUtil.writeNodeObject(streamId, self.case)
        streamWriteUIntN(streamId, self.action, 4)
        -- Take: the displayed physical item. Store: the released bare-hand item, if any.
        if streamWriteBool(streamId, self.item ~= nil) then
            NetworkUtil.writeNodeObject(streamId, self.item)
        end
    else
        NetworkUtil.writeNodeObject(streamId, self.tool)
    end
end

function M:readStream(streamId, connection)
    if connection:getIsServer() then
        local tool = NetworkUtil.readNodeObject(streamId)
        local player = g_localPlayer
        if tool ~= nil and player ~= nil and tool:getCarryingPlayer() == player
            and player:getHeldHandTool() == nil then
            player:setCurrentHandTool(tool)
        end
    else
        local case = NetworkUtil.readNodeObject(streamId)
        local action = streamReadUIntN(streamId, 4)
        local item = streamReadBool(streamId) and NetworkUtil.readNodeObject(streamId) or nil
        if case ~= nil and case:getIsSynchronized() then
            ADS_ToolCase.requestServer(case, g_currentMission.connectionsToPlayer[connection], action, connection, item)
        end
    end
end

function M.sendRequest(case, action, item)
    local event = M.emptyNew()
    event.case, event.action, event.item = case, action, item
    g_client:getServerConnection():sendEvent(event)
end

function M.sendEquip(connection, tool)
    local event = M.emptyNew()
    event.tool = tool
    connection:sendEvent(event)
end

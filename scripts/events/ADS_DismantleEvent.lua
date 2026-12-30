-- Shared timed wrench feedback. Client requests here only dismantle an
-- installation. Placement requests retain their own pose and denial events.
-- Only the operator gets the start and terminal result. There are no progress
-- packets. The final sound cannot depend on the deleted item still resolving.
-- The unused three-bit value 7 introduces detailed refusals. Original
-- statuses and client requests retain their existing layouts.
ADS_DismantleEvent = ADS_DismantleEvent or {}
local M = ADS_DismantleEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_DismantleEvent")

M.STARTED, M.DONE, M.CANCELLED, M.BLOCKED, M.CONNECTED = 0, 1, 2, 3, 4
M.INSTALLING, M.INSTALLED = 5, 6
local EXTENDED = 7
M.NO_PERMISSION, M.NO_SPACE, M.NO_ACCESS = 7, 8, 9

function M.emptyNew()
    return Event.new(eventMt)
end

function M:writeStream(streamId, connection)
    if not connection:getIsServer() then
        if self.status >= EXTENDED then
            streamWriteUIntN(streamId, EXTENDED, 3)
            streamWriteUIntN(streamId, self.status - EXTENDED, 2)
            return
        end
        streamWriteUIntN(streamId, self.status, 3)
        if self.status ~= M.STARTED and self.status ~= M.INSTALLING then return end
    end
    NetworkUtil.writeNodeObject(streamId, self.item)
end

function M:readStream(streamId, connection)
    if connection:getIsServer() then
        local status = streamReadUIntN(streamId, 3)
        if status == EXTENDED then status = EXTENDED + streamReadUIntN(streamId, 2) end
        local item = (status == M.STARTED or status == M.INSTALLING) and NetworkUtil.readNodeObject(streamId) or nil
        ADS_WallMount.onWorkStatus(status, item)
        return
    end
    local item = NetworkUtil.readNodeObject(streamId)
    if not g_server or not g_currentMission or g_currentMission.isExitingGame then return end
    local player = g_currentMission.playerSystem:getPlayerByConnection(connection)
    if player then ADS_WallMount.requestDismantle(item, player, connection) end
end

function M.sendRequest(item)
    local event = M.emptyNew()
    event.item = item
    g_client:getServerConnection():sendEvent(event)
end

function M.notify(player, connection, status, item)
    if not g_currentMission or g_currentMission.isExitingGame or not player then return end
    if connection then
        if g_currentMission.playerSystem:getPlayerByConnection(connection) ~= player then return end
        local event = M.emptyNew()
        event.status, event.item = status, item
        connection:sendEvent(event)
    elseif not ADS_Utils.isHeadlessServer() and player == g_localPlayer then
        ADS_WallMount.onWorkStatus(status, item)
    end
end

-- The request carries an object and, for installation, the preview pose.
-- A result acknowledges the caller's request. Native objects replicate the conversion.
ADS_WasteOilDeliveryEvent = ADS_WasteOilDeliveryEvent or {}
local M = ADS_WasteOilDeliveryEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_WasteOilDeliveryEvent")

function M.emptyNew()
    return Event.new(eventMt)
end

function M:writeStream(streamId, connection)
    streamWriteUInt16(streamId, self.id)
    if not connection:getIsServer() then
        streamWriteBool(streamId, self.succeeded)
        return
    end
    streamWriteBool(streamId, self.packing)
    NetworkUtil.writeNodeObject(streamId, self.source)
    if not self.packing then
        streamWriteFloat32(streamId, self.x)
        streamWriteFloat32(streamId, self.y)
        streamWriteFloat32(streamId, self.z)
        streamWriteFloat32(streamId, self.yaw)
    end
end

function M:readStream(streamId, connection)
    local id = streamReadUInt16(streamId)
    if connection:getIsServer() then
        ADS_WasteOilDelivery.onResult(id, streamReadBool(streamId))
        return
    end
    local packing = streamReadBool(streamId)
    local source = NetworkUtil.readNodeObject(streamId)
    local x, y, z, yaw
    if not packing then
        x = streamReadFloat32(streamId)
        y = streamReadFloat32(streamId)
        z = streamReadFloat32(streamId)
        yaw = streamReadFloat32(streamId)
    end
    if g_server == nil or g_currentMission == nil or g_currentMission.isExitingGame then return end
    local player = g_currentMission.playerSystem:getPlayerByConnection(connection)
    if player ~= nil and not ADS_WasteOilDelivery.requestServer(source, player, connection, id, packing, x, y, z, yaw) then
        M.sendResult(connection, id, false)
    end
end

function M.sendRequest(id, packing, source, x, y, z, yaw)
    local event = M.emptyNew()
    event.id, event.packing, event.source = id, packing, source
    event.x, event.y, event.z, event.yaw = x, y, z, yaw
    g_client:getServerConnection():sendEvent(event)
end

function M.sendResult(connection, id, succeeded)
    local event = M.emptyNew()
    event.id, event.succeeded = id, succeeded
    connection:sendEvent(event)
end

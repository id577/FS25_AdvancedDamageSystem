-- A client submits a package and an aimed pose. Only the server can commit
-- an installation, and native vehicle/placeable replication carries success.
ADS_HeaterDeliveryEvent = ADS_HeaterDeliveryEvent or {}
local M = ADS_HeaterDeliveryEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_HeaterDeliveryEvent")

function M.emptyNew()
    return Event.new(eventMt)
end

function M:writeStream(streamId, connection)
    if not connection:getIsServer() then return end
    NetworkUtil.writeNodeObject(streamId, self.package)
    streamWriteFloat32(streamId, self.x)
    streamWriteFloat32(streamId, self.y)
    streamWriteFloat32(streamId, self.z)
    streamWriteFloat32(streamId, self.yaw)
end

function M:readStream(streamId, connection)
    if connection:getIsServer() then
        ADS_HeaterDelivery.showDenied()
        return
    end
    local package = NetworkUtil.readNodeObject(streamId)
    local x = streamReadFloat32(streamId)
    local y = streamReadFloat32(streamId)
    local z = streamReadFloat32(streamId)
    local yaw = streamReadFloat32(streamId)
    if g_server == nil or g_currentMission == nil or g_currentMission.isExitingGame then return end
    local player = g_currentMission.playerSystem:getPlayerByConnection(connection)
    local pending = package and package.adsHeaterDelivery and package.adsHeaterDelivery.pending
    if pending and pending.player == player and pending.connection == connection then return end
    if player ~= nil and not ADS_HeaterDelivery.installServer(package, player, x, y, z, yaw, connection) then
        M.sendDenied(connection)
    end
end

function M.sendRequest(package, x, y, z, yaw)
    local event = M.emptyNew()
    event.package, event.x, event.y, event.z, event.yaw = package, x, y, z, yaw
    g_client:getServerConnection():sendEvent(event)
end

function M.sendDenied(connection)
    connection:sendEvent(M.emptyNew())
end

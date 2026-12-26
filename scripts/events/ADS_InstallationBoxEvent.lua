-- The client identifies a paid box and a target point. The server selects
-- the model, owner and pose and replicates the exchange via native objects.
-- In the reverse direction only the requester receives a rejection reason.
ADS_InstallationBoxEvent = ADS_InstallationBoxEvent or {}
-- Retain the existing wire name and request payload.
ADS_ThermometerMountEvent = ADS_InstallationBoxEvent
local M = ADS_InstallationBoxEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_ThermometerMountEvent")

function M.emptyNew()
    return Event.new(eventMt)
end

function M:writeStream(streamId, connection)
    if not connection:getIsServer() then
        streamWriteBool(streamId, self.noPermission)
        return
    end
    NetworkUtil.writeNodeObject(streamId, self.box)
    streamWriteFloat32(streamId, self.x)
    streamWriteFloat32(streamId, self.y)
    streamWriteFloat32(streamId, self.z)
end

function M.deny(player, connection, noPermission)
    local mission = g_currentMission
    if not mission or mission.isExitingGame or not player then return end
    if connection then
        -- An asynchronous load can finish after the requesting player left.
        if mission.playerSystem:getPlayerByConnection(connection) ~= player then return end
        local event = M.emptyNew()
        event.noPermission = noPermission == true
        connection:sendEvent(event)
    elseif player == g_localPlayer then
        ADS_InstallationBox.showDenied(noPermission)
    end
end

local function requestServer(box, player, connection, x, y, z)
    -- Repeated clicks by the installer share the pending result. Another
    -- player still receives a denial for the reserved carton.
    local pending = box and box.adsInstallationBox and box.adsInstallationBox.pending
    if pending and pending.player == player and pending.connection == connection then return false end
    local accepted, noPermission = ADS_InstallationBox.mountServer(box, player, connection, x, y, z)
    if not accepted then M.deny(player, connection, noPermission) end
    return accepted
end

function M:readStream(streamId, connection)
    if connection:getIsServer() then
        ADS_InstallationBox.showDenied(streamReadBool(streamId))
        return
    end
    local box = NetworkUtil.readNodeObject(streamId)
    local x, y, z = streamReadFloat32(streamId), streamReadFloat32(streamId), streamReadFloat32(streamId)
    if not g_server or not g_currentMission or g_currentMission.isExitingGame then return end
    local player = g_currentMission.playerSystem:getPlayerByConnection(connection)
    if player then requestServer(box, player, connection, x, y, z) end
end

function M.request(box, player, x, y, z)
    if box.isServer then return requestServer(box, player, nil, x, y, z) end
    local event = M.emptyNew()
    event.box, event.x, event.y, event.z = box, x, y, z
    g_client:getServerConnection():sendEvent(event)
    return true
end

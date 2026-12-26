-- Clients request a switch position, validated on the server. In the reverse
-- direction only the one-shot overload notice travels here. Engine state
-- still uses the vehicle stream, including for players joining during shutdown.
ADS_DieselGeneratorEvent = ADS_DieselGeneratorEvent or {}
local M = ADS_DieselGeneratorEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_DieselGeneratorEvent")

function M.emptyNew()
    return Event.new(eventMt)
end

function M:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    if connection:getIsServer() then streamWriteBool(streamId, self.start) end
end

function M:readStream(streamId, connection)
    local vehicle = NetworkUtil.readNodeObject(streamId)
    if connection:getIsServer() then
        if g_currentMission ~= nil then ADS_DieselGenerator.notifyOverload(vehicle) end
        return
    end
    local start = streamReadBool(streamId)
    if g_currentMission == nil then return end
    local players = g_currentMission.playerSystem
    local player = players ~= nil and players:getPlayerByConnection(connection) or nil
    ADS_DieselGenerator.requestServer(vehicle, player, start)
end

function M.sendRequest(vehicle, start)
    local event = M.emptyNew()
    event.vehicle, event.start = vehicle, start
    g_client:getServerConnection():sendEvent(event)
end

function M.sendOverload(vehicle)
    if not vehicle.isServer then return end
    ADS_DieselGenerator.notifyOverload(vehicle)
    local info = g_currentMission.missionDynamicInfo
    if g_server == nil or info == nil or not info.isMultiplayer then return end
    local event = M.emptyNew()
    event.vehicle = vehicle
    g_server:broadcastEvent(event, false, nil, vehicle)
end

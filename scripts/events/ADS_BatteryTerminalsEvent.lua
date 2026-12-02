-- Clients request the desired terminal state. The server validates the
-- interaction and announces the sound once. State travels in the electrical stream.
ADS_BatteryTerminalsEvent = {}
local M = ADS_BatteryTerminalsEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_BatteryTerminalsEvent")

function M.emptyNew()
    return Event.new(eventMt)
end

function M.new(vehicle, disconnected)
    local self = M.emptyNew()
    self.vehicle = vehicle
    self.disconnected = disconnected
    return self
end

function M:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteBool(streamId, self.disconnected)
end

function M:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.disconnected = streamReadBool(streamId)
    self:run(connection)
end

local function playTerminalSound(vehicle, disconnected)
    if vehicle ~= nil and vehicle.isClient and not vehicle.isDeleted then
        ADS_Audio.play(vehicle, disconnected and "vehicle.batteryTerminals.disconnect" or "vehicle.batteryTerminals.connect")
    end
end

local function applyRequest(vehicle, player, disconnected)
    if not ADS_Electrical.setBatteryTerminalsServer(vehicle, player, disconnected) then return false end
    playTerminalSound(vehicle, disconnected)
    g_server:broadcastEvent(M.new(vehicle, disconnected), false, nil, vehicle)
    return true
end

function M:run(connection)
    if connection:getIsServer() then
        playTerminalSound(self.vehicle, self.disconnected)
    else
        local players = g_currentMission ~= nil and g_currentMission.connectionsToPlayer or nil
        local player = players ~= nil and players[connection] or nil
        applyRequest(self.vehicle, player, self.disconnected)
    end
end

function M.send(vehicle, disconnected)
    if g_server ~= nil then
        return applyRequest(vehicle, g_localPlayer, disconnected)
    end
    if g_client == nil then return false end
    g_client:getServerConnection():sendEvent(M.new(vehicle, disconnected))
    return true
end

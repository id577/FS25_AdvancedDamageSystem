-- Server-originated one-shots only. No replay on join or client requests.
-- Audio resources and camera checks belong exclusively to the listening client.
ADS_OperationSoundEvent = {}
local M = ADS_OperationSoundEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_OperationSoundEvent")

function M.emptyNew()
    return Event.new(eventMt)
end

function M:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteUIntN(streamId, self.cueId, 5)
    streamWriteUIntN(streamId, self.variant - 1, 3)
    streamWriteUIntN(streamId, self.strength, 8)
end

function M:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.cueId = streamReadUIntN(streamId, 5)
    self.variant = streamReadUIntN(streamId, 3) + 1
    self.strength = streamReadUIntN(streamId, 8)
    self:run(connection)
end

function M:run(connection)
    if connection:getIsServer() then
        ADS_Audio.playOperation(self.vehicle, self.cueId, self.variant, self.strength / 255)
    end
end

function M.send(vehicle, cueId, variant, intensity)
    if not vehicle.isServer or intensity <= 0 then return end
    if vehicle.isClient and not ADS_Utils.isHeadlessServer() then
        ADS_Audio.playOperation(vehicle, cueId, variant, intensity)
    end
    local info = g_currentMission ~= nil and g_currentMission.missionDynamicInfo
    if g_server == nil or not info or not info.isMultiplayer then return end

    local event = M.emptyNew()
    event.vehicle = vehicle
    event.cueId = cueId
    event.variant = variant
    event.strength = math.max(1, math.floor(math.min(intensity, 1) * 255 + 0.5))
    g_server:broadcastEvent(event, false, nil, vehicle)
end

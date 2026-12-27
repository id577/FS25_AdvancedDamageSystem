-- Read-only ads_room query. The client sends its last accepted version,
-- so a lost reply needs no server subscription or broadcast retry.
-- Only the requesting connection receives a changed reading or a reset.
ADS_RoomDiagnosticEvent = ADS_RoomDiagnosticEvent or {}
local M = ADS_RoomDiagnosticEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_RoomDiagnosticEvent")

local nextQuery = setmetatable({}, {__mode = "k"})

function M.emptyNew()
    return Event.new(eventMt)
end

function M.request(probe, id)
    local connection = g_client:getServerConnection()
    if not connection then return end
    local event = M.emptyNew()
    local heat = probe.remoteHeat
    event.id, event.x, event.y, event.z = id, probe.x, probe.y, probe.z
    event.revision, event.reading = heat and heat.revision or 0, heat and heat.reading or 0
    connection:sendEvent(event)
end

function M:writeStream(streamId, connection)
    streamWriteUIntN(streamId, self.id, 24)
    if connection:getIsServer() then
        streamWriteFloat32(streamId, self.x)
        streamWriteFloat32(streamId, self.y)
        streamWriteFloat32(streamId, self.z)
        streamWriteUIntN(streamId, self.revision, 24)
        streamWriteUIntN(streamId, self.reading, 16)
    else
        local heat = self.heat
        streamWriteUIntN(streamId, heat and heat.revision or 0, 24)
        if not heat then return end
        streamWriteUIntN(streamId, heat.reading, 16)
        streamWriteBool(streamId, self.layout)
        ADS_WallHeater.writeSnapshot(streamId, heat, self.layout)
    end
end

local function reply(connection, id, x, y, z, revision, reading)
    local players = g_currentMission and g_currentMission.playerSystem
    if not g_server or not players or not players:getPlayerByConnection(connection) then return end
    if not (math.abs(x) < math.huge and math.abs(y) < math.huge and math.abs(z) < math.huge) then return end
    -- Allow normal network jitter while bounding repeated building lookups.
    if g_time < (nextQuery[connection] or 0) then return end
    nextQuery[connection] = g_time + ADS_Config.ROOM_PROBE.HEAT.SYNC_MS * 0.5
    local site = ADS_RoomHeating.findSite(x, y, z)
    local carrier = site and site.heat.carrier
    local heat = carrier and carrier.adsWallHeater.snapshot
    if not heat and revision == 0 then return end
    if heat and revision == heat.revision and reading == heat.reading then return end
    local event = M.emptyNew()
    event.id, event.heat = id, heat
    event.layout = heat ~= nil and revision ~= heat.revision
    connection:sendEvent(event)
end

function M:readStream(streamId, connection)
    local id = streamReadUIntN(streamId, 24)
    if not connection:getIsServer() then
        local x, y, z = streamReadFloat32(streamId), streamReadFloat32(streamId), streamReadFloat32(streamId)
        local revision = streamReadUIntN(streamId, 24)
        reply(connection, id, x, y, z, revision, streamReadUIntN(streamId, 16))
        return
    end

    -- Drain even late replies, but never let them mutate a newer view.
    local probe = ADS_RoomProbe.getRemoteView(id)
    local revision = streamReadUIntN(streamId, 24)
    local heat
    if revision ~= 0 then
        local reading = streamReadUIntN(streamId, 16)
        local layout = streamReadBool(streamId)
        heat = ADS_WallHeater.readSnapshot(streamId, probe and probe.remoteHeat, layout, revision)
        if heat then heat.reading = reading end
    end
    if probe then ADS_RoomProbe.applyRemote(probe, id, heat) end
end

-- ADS_PuddleEvent
-- Server -> clients: fluid stains on the floor (ADS_Puddles).
-- UPSERT: one stain was created or grew (with the serial of the flow that made
-- it, so the client can hand over the stain it grew under the stream, or a
-- reserved serial for interpolating growth from a parked leak),
-- REMOVE: a stain dried up or soaked in, SYNC: every stain for a joining client,
-- WASH: updated wash progress, including complete removal. SPRAY sends the
-- held lance's aim from its owner to the server.

ADS_PuddleEvent = ADS_PuddleEvent or {}
local M = ADS_PuddleEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_PuddleEvent")

M.TYPE = {UPSERT = 1, REMOVE = 2, SYNC = 3, WASH = 4, SPRAY = 5}
local TYPE_BITS = 3
local SURFACE_BITS = 3

function M.emptyNew()
    return Event.new(eventMt)
end

local function new(eventType)
    local event = M.emptyNew()
    event.eventType = eventType
    return event
end

function M.newUpsert(puddle, flowSerial)
    local event = new(M.TYPE.UPSERT)
    event.puddles, event.flowSerial = {puddle}, tonumber(flowSerial) or 0
    return event
end

function M.newRemove(id)
    local event = new(M.TYPE.REMOVE)
    event.id = id
    return event
end

function M.newSync(puddles)
    local event = new(M.TYPE.SYNC)
    event.puddles = puddles
    return event
end

function M.newWash(id, washedMs)
    local event = new(M.TYPE.WASH)
    event.id, event.washedMs = id, washedMs
    return event
end

function M.newSpray(ray)
    local event = new(M.TYPE.SPRAY)
    event.ray = ray
    return event
end

local function surfaceIndex(surface)
    for index, name in ipairs(ADS_Puddles.SURFACES) do
        if name == surface then return index end
    end
    return 2
end

local function writePuddle(streamId, puddle)
    streamWriteInt32(streamId, puddle.id)
    streamWriteString(streamId, puddle.key)
    streamWriteFloat32(streamId, puddle.x)
    streamWriteFloat32(streamId, puddle.y)
    streamWriteFloat32(streamId, puddle.z)
    streamWriteFloat32(streamId, puddle.nx)
    streamWriteFloat32(streamId, puddle.ny)
    streamWriteFloat32(streamId, puddle.nz)
    streamWriteFloat32(streamId, puddle.liters)
    streamWriteFloat32(streamId, puddle.progress)
    streamWriteFloat32(streamId, puddle.washedMs)
    streamWriteUIntN(streamId, surfaceIndex(puddle.surface), SURFACE_BITS)
end

local function readPuddle(streamId)
    local puddle = {}
    puddle.id = streamReadInt32(streamId)
    puddle.key = streamReadString(streamId)
    puddle.x = streamReadFloat32(streamId)
    puddle.y = streamReadFloat32(streamId)
    puddle.z = streamReadFloat32(streamId)
    puddle.nx = streamReadFloat32(streamId)
    puddle.ny = streamReadFloat32(streamId)
    puddle.nz = streamReadFloat32(streamId)
    puddle.liters = streamReadFloat32(streamId)
    puddle.progress = streamReadFloat32(streamId)
    puddle.washedMs = streamReadFloat32(streamId)
    puddle.surface = ADS_Puddles.SURFACES[streamReadUIntN(streamId, SURFACE_BITS)] or "DIRT"
    return puddle
end

function M:writeStream(streamId, connection)
    streamWriteUIntN(streamId, self.eventType, TYPE_BITS)
    if self.eventType == M.TYPE.REMOVE then
        streamWriteInt32(streamId, self.id)
        return
    elseif self.eventType == M.TYPE.WASH then
        streamWriteInt32(streamId, self.id)
        streamWriteFloat32(streamId, self.washedMs)
        return
    elseif self.eventType == M.TYPE.SPRAY then
        for index = 1, 6 do streamWriteFloat32(streamId, self.ray[index]) end
        return
    end
    if self.eventType == M.TYPE.UPSERT then
        streamWriteInt32(streamId, self.flowSerial or 0)
    end
    streamWriteUInt16(streamId, #self.puddles)
    for _, puddle in ipairs(self.puddles) do writePuddle(streamId, puddle) end
end

function M:readStream(streamId, connection)
    self.eventType = streamReadUIntN(streamId, TYPE_BITS)
    if self.eventType == M.TYPE.REMOVE then
        self.id = streamReadInt32(streamId)
    elseif self.eventType == M.TYPE.WASH then
        self.id = streamReadInt32(streamId)
        self.washedMs = streamReadFloat32(streamId)
    elseif self.eventType == M.TYPE.SPRAY then
        self.ray = {}
        for index = 1, 6 do self.ray[index] = streamReadFloat32(streamId) end
    else
        if self.eventType == M.TYPE.UPSERT then
            self.flowSerial = streamReadInt32(streamId)
        end
        self.puddles = {}
        for _ = 1, streamReadUInt16(streamId) do
            self.puddles[#self.puddles + 1] = readPuddle(streamId)
        end
    end
    self:run(connection)
end

function M:run(connection)
    if connection == nil then return end
    if not connection:getIsServer() then
        if self.eventType == M.TYPE.SPRAY and g_server ~= nil then
            local players = g_currentMission ~= nil and g_currentMission.connectionsToPlayer or nil
            local player = players ~= nil and players[connection] or nil
            if player ~= nil then ADS_Puddles.setRemoteSpray(player, self.ray) end
        end
        return
    end
    if self.eventType == M.TYPE.REMOVE then
        ADS_Puddles.receiveRemove(self.id)
    elseif self.eventType == M.TYPE.UPSERT then
        for _, puddle in ipairs(self.puddles) do ADS_Puddles.receiveUpsert(puddle, self.flowSerial) end
    elseif self.eventType == M.TYPE.SYNC then
        ADS_Puddles.receiveSync(self.puddles)
    elseif self.eventType == M.TYPE.WASH then
        ADS_Puddles.receiveWash(self.id, self.washedMs)
    end
end

-- Service point patches travel client to server. Authoritative profiles,
-- initial sync completion and request results travel server to client.
ADS_ServicePointOverridesEvent = {}
local M = ADS_ServicePointOverridesEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_ServicePointOverridesEvent")

local REQUEST, PROFILE, RESULT, READY = 0, 1, 2, 3

function M.emptyNew()
    return Event.new(eventMt)
end

function M.newRequest(vehicle, key, revision, changes, requestId)
    local event = M.emptyNew()
    event.kind, event.vehicle, event.key = REQUEST, vehicle, key
    event.revision, event.points, event.requestId = revision, changes, requestId
    return event
end

function M.newProfile(model, variant, revision, points)
    local event = M.emptyNew()
    event.kind, event.model, event.variant, event.revision, event.points = PROFILE, model, variant, revision, points
    return event
end

function M.newResult(requestId, result, revision)
    local event = M.emptyNew()
    event.kind, event.requestId, event.result, event.revision = RESULT, requestId, result, revision or 0
    return event
end

function M.newReady(writable)
    local event = M.emptyNew()
    event.kind, event.writable = READY, writable
    return event
end

local function writePoints(stream, points)
    local ids = {}
    for id in pairs(points) do ids[#ids + 1] = id end
    table.sort(ids)
    streamWriteUIntN(stream, #ids, 8)
    for _, id in ipairs(ids) do
        local point = points[id]
        streamWriteString(stream, id)
        streamWriteString(stream, point.anchor)
        -- Preserve the same precision as the saved XML on every peer.
        streamWriteString(stream, string.format("%.17g %.17g %.17g", point[1], point[2], point[3]))
    end
end

local function readPoints(stream)
    local points, valid = {}, true
    for _ = 1, streamReadUIntN(stream, 8) do
        local id = streamReadString(stream)
        local anchor = streamReadString(stream)
        local encoded = streamReadString(stream) or ""
        local x, y, z = encoded:match("^(%S+) (%S+) (%S+)$")
        x, y, z = tonumber(x), tonumber(y), tonumber(z)
        if id == nil or id == "" or points[id] ~= nil or x == nil or y == nil or z == nil then
            valid = false
        else
            points[id] = {x, y, z, anchor = anchor}
        end
    end
    if valid then return points end
end

function M:writeStream(stream, connection)
    streamWriteUIntN(stream, self.kind, 2)
    if self.kind == REQUEST then
        NetworkUtil.writeNodeObject(stream, self.vehicle)
        streamWriteString(stream, self.key)
        streamWriteInt32(stream, self.revision)
        streamWriteInt32(stream, self.requestId)
        streamWriteBool(stream, self.points == nil)
        if self.points ~= nil then writePoints(stream, self.points) end
    elseif self.kind == PROFILE then
        streamWriteString(stream, self.model)
        streamWriteString(stream, self.variant)
        streamWriteInt32(stream, self.revision)
        writePoints(stream, self.points)
    elseif self.kind == RESULT then
        streamWriteInt32(stream, self.requestId)
        streamWriteString(stream, self.result)
        streamWriteInt32(stream, self.revision)
    else
        streamWriteBool(stream, self.writable)
    end
end

function M:readStream(stream, connection)
    self.kind = streamReadUIntN(stream, 2)
    if self.kind == REQUEST then
        self.vehicle = NetworkUtil.readNodeObject(stream)
        self.key = streamReadString(stream)
        self.revision = streamReadInt32(stream)
        self.requestId = streamReadInt32(stream)
        if not streamReadBool(stream) then
            self.points = readPoints(stream)
            self.malformed = self.points == nil
        end
    elseif self.kind == PROFILE then
        self.model = streamReadString(stream)
        self.variant = streamReadString(stream)
        self.revision = streamReadInt32(stream)
        self.points = readPoints(stream)
    elseif self.kind == RESULT then
        self.requestId = streamReadInt32(stream)
        self.result = streamReadString(stream)
        self.revision = streamReadInt32(stream)
    else
        self.writable = streamReadBool(stream)
    end
    self:run(connection)
end

function M:run(connection)
    local overrides = ADS_ServicePointOverrides
    if self.kind == REQUEST then
        if connection:getIsServer() then return end
        local user = ADS_Utils.getConnectionUser(connection)
        local result, revision
        if user == nil or user:getIsMasterUser() ~= true then
            result = overrides.RESULT.DENIED
        elseif self.malformed then
            result = overrides.RESULT.INVALID
        else
            result, revision = overrides.handleRequest(self.vehicle, self.key, self.revision, self.points, true)
        end
        connection:sendEvent(M.newResult(self.requestId, result, revision))
    elseif connection:getIsServer() then
        if self.kind == PROFILE and self.points ~= nil then
            overrides.applyProfile(self.model, self.variant, self.revision, self.points)
        elseif self.kind == READY then
            overrides.finishSync(self.writable)
        elseif self.kind == RESULT and ADS_PointEditor ~= nil then
            ADS_PointEditor.onChangeResult(self.requestId, self.result, self.revision)
        end
    end
end

function M.sendRequest(vehicle, key, revision, changes, requestId)
    local connection = g_client ~= nil and g_client:getServerConnection() or nil
    if connection == nil then return false end
    if changes ~= nil then
        local count = 0
        for _ in pairs(changes) do count = count + 1 end
        if count > ADS_ServicePointOverrides.MAX_POINTS then return false end
    end
    connection:sendEvent(M.newRequest(vehicle, key, revision, changes, requestId))
    return true
end

function M.broadcast(model, variant, revision, points)
    if g_server ~= nil then g_server:broadcastEvent(M.newProfile(model, variant, revision, points)) end
end

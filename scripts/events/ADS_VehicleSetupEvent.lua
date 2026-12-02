-- ADS_VehicleSetupEvent
-- Vehicle setup (ADS_VehicleSetup): a client request with the full set of
-- player values for the model of a vehicle, the server's broadcast of a model's
-- values (also sent to joining clients) and the result for the requester.
-- Values are a {path = value} table of booleans, numbers and strings.

ADS_VehicleSetupEvent = {}
local ADS_VehicleSetupEvent_mt = Class(ADS_VehicleSetupEvent, Event)

InitEventClass(ADS_VehicleSetupEvent, "ADS_VehicleSetupEvent")

ADS_VehicleSetupEvent.KINDS = {REQUEST = 1, MODEL = 2, RESULT = 3}
local KINDS = ADS_VehicleSetupEvent.KINDS
local VALUE_TYPES = {boolean = 1, number = 2, string = 3}
local MAX_VALUES = 1023


function ADS_VehicleSetupEvent.emptyNew()
    return Event.new(ADS_VehicleSetupEvent_mt)
end


function ADS_VehicleSetupEvent.newRequest(vehicle, values)
    local self = ADS_VehicleSetupEvent.emptyNew()
    self.kind, self.vehicle, self.values = KINDS.REQUEST, vehicle, values or {}
    return self
end


function ADS_VehicleSetupEvent.newModel(key, values)
    local self = ADS_VehicleSetupEvent.emptyNew()
    self.kind, self.key, self.values = KINDS.MODEL, key, values or {}
    return self
end


function ADS_VehicleSetupEvent.newResult(result)
    local self = ADS_VehicleSetupEvent.emptyNew()
    self.kind, self.result = KINDS.RESULT, result
    return self
end


local function writeValues(streamId, values)
    local paths = {}
    for path, value in pairs(values or {}) do
        if VALUE_TYPES[type(value)] ~= nil then paths[#paths + 1] = path end
    end
    table.sort(paths)
    local count = math.min(#paths, MAX_VALUES)
    streamWriteUIntN(streamId, count, 10)
    for index = 1, count do
        local path = paths[index]
        local value = values[path]
        streamWriteString(streamId, path)
        streamWriteUIntN(streamId, VALUE_TYPES[type(value)], 2)
        if type(value) == "boolean" then
            streamWriteBool(streamId, value)
        elseif type(value) == "number" then
            streamWriteFloat32(streamId, value)
        else
            streamWriteString(streamId, value)
        end
    end
end


local function readValues(streamId)
    local values = {}
    for _ = 1, streamReadUIntN(streamId, 10) do
        local path = streamReadString(streamId)
        local valueType = streamReadUIntN(streamId, 2)
        if valueType == VALUE_TYPES.boolean then
            values[path] = streamReadBool(streamId)
        elseif valueType == VALUE_TYPES.number then
            values[path] = streamReadFloat32(streamId)
        else
            values[path] = streamReadString(streamId)
        end
    end
    return values
end


function ADS_VehicleSetupEvent:writeStream(streamId, connection)
    streamWriteUIntN(streamId, self.kind, 2)
    if self.kind == KINDS.REQUEST then
        NetworkUtil.writeNodeObject(streamId, self.vehicle)
        writeValues(streamId, self.values)
    elseif self.kind == KINDS.MODEL then
        streamWriteString(streamId, self.key)
        writeValues(streamId, self.values)
    else
        streamWriteString(streamId, tostring(self.result))
    end
end


function ADS_VehicleSetupEvent:readStream(streamId, connection)
    self.kind = streamReadUIntN(streamId, 2)
    if self.kind == KINDS.REQUEST then
        self.vehicle = NetworkUtil.readNodeObject(streamId)
        self.values = readValues(streamId)
    elseif self.kind == KINDS.MODEL then
        self.key = streamReadString(streamId)
        self.values = readValues(streamId)
    else
        self.result = streamReadString(streamId)
    end
    self:run(connection)
end


local function isAdminConnection(connection)
    local user = ADS_Utils.getConnectionUser(connection)
    return user ~= nil and user:getIsMasterUser() == true
end


function ADS_VehicleSetupEvent:run(connection)
    if self.kind == KINDS.REQUEST then
        if connection:getIsServer() then return end
        local result = ADS_VehicleSetup.handleRequest(self.vehicle, self.values, isAdminConnection(connection))
        connection:sendEvent(ADS_VehicleSetupEvent.newResult(result))
    elseif self.kind == KINDS.MODEL then
        -- The host already applied the model before broadcasting it.
        if not connection:getIsServer() then return end
        ADS_VehicleSetup.applyModelValues(self.key, self.values)
    elseif connection:getIsServer() then
        ADS_VehicleSetup.onResult(self.result)
    end
end


function ADS_VehicleSetupEvent.sendRequest(vehicle, values)
    if g_client ~= nil then
        g_client:getServerConnection():sendEvent(ADS_VehicleSetupEvent.newRequest(vehicle, values))
    end
end


function ADS_VehicleSetupEvent.broadcastModel(key, values)
    if g_server ~= nil then
        g_server:broadcastEvent(ADS_VehicleSetupEvent.newModel(key, values))
    end
end

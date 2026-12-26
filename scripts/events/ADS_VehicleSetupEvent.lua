-- ADS_VehicleSetupEvent
-- EDIT carries only changed paths, with a separate tag for clearing an override.
-- REQUEST still replaces a whole model. MODEL always sends the full confirmed
-- state on broadcast and join. RESULT answers the requesting administrator.

ADS_VehicleSetupEvent = {}
local ADS_VehicleSetupEvent_mt = Class(ADS_VehicleSetupEvent, Event)

InitEventClass(ADS_VehicleSetupEvent, "ADS_VehicleSetupEvent")

ADS_VehicleSetupEvent.KINDS = {EDIT = 0, REQUEST = 1, MODEL = 2, RESULT = 3}
local KINDS = ADS_VehicleSetupEvent.KINDS
local VALUE_TYPES = {reset = 0, boolean = 1, number = 2, string = 3}
local MAX_VALUES = 1023


function ADS_VehicleSetupEvent.emptyNew()
    return Event.new(ADS_VehicleSetupEvent_mt)
end


function ADS_VehicleSetupEvent.newRequest(vehicle, values, isEdit)
    local self = ADS_VehicleSetupEvent.emptyNew()
    self.kind = isEdit and KINDS.EDIT or KINDS.REQUEST
    self.vehicle, self.values = vehicle, values or {}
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


local function writeValues(streamId, values, isEdit)
    local paths = {}
    for path, value in pairs(values or {}) do
        if VALUE_TYPES[type(value)] ~= nil or (isEdit and value == ADS_VehicleSetup.RESET_VALUE) then
            paths[#paths + 1] = path
        end
    end
    table.sort(paths)
    local count = math.min(#paths, MAX_VALUES)
    streamWriteUIntN(streamId, count, 10)
    for index = 1, count do
        local path = paths[index]
        local value = values[path]
        streamWriteString(streamId, path)
        streamWriteUIntN(streamId, VALUE_TYPES[type(value)] or VALUE_TYPES.reset, 2)
        if type(value) == "boolean" then
            streamWriteBool(streamId, value)
        elseif type(value) == "number" then
            streamWriteFloat32(streamId, value)
        elseif type(value) == "string" then
            streamWriteString(streamId, value)
        end
    end
end


local function readValues(streamId)
    local values = {}
    for _ = 1, streamReadUIntN(streamId, 10) do
        local path = streamReadString(streamId)
        local valueType = streamReadUIntN(streamId, 2)
        if valueType == VALUE_TYPES.reset then
            values[path] = ADS_VehicleSetup.RESET_VALUE
        elseif valueType == VALUE_TYPES.boolean then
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
    if self.kind == KINDS.REQUEST or self.kind == KINDS.EDIT then
        NetworkUtil.writeNodeObject(streamId, self.vehicle)
        writeValues(streamId, self.values, self.kind == KINDS.EDIT)
    elseif self.kind == KINDS.MODEL then
        streamWriteString(streamId, self.key)
        writeValues(streamId, self.values)
    else
        streamWriteString(streamId, tostring(self.result))
    end
end


function ADS_VehicleSetupEvent:readStream(streamId, connection)
    self.kind = streamReadUIntN(streamId, 2)
    if self.kind == KINDS.REQUEST or self.kind == KINDS.EDIT then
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
    if self.kind == KINDS.REQUEST or self.kind == KINDS.EDIT then
        if connection:getIsServer() then return end
        local result = ADS_VehicleSetup.handleRequest(self.vehicle, self.values, isAdminConnection(connection), self.kind == KINDS.EDIT)
        connection:sendEvent(ADS_VehicleSetupEvent.newResult(result))
    elseif self.kind == KINDS.MODEL then
        -- The host already applied the model before broadcasting it.
        if not connection:getIsServer() then return end
        ADS_VehicleSetup.applyModelValues(self.key, self.values)
    elseif connection:getIsServer() then
        ADS_VehicleSetup.onResult(self.result)
    end
end


function ADS_VehicleSetupEvent.sendRequest(vehicle, values, isEdit)
    if g_client ~= nil then
        g_client:getServerConnection():sendEvent(ADS_VehicleSetupEvent.newRequest(vehicle, values, isEdit))
    end
end


function ADS_VehicleSetupEvent.broadcastModel(key, values)
    if g_server ~= nil then
        g_server:broadcastEvent(ADS_VehicleSetupEvent.newModel(key, values))
    end
end

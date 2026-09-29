-- ADS_WorkshopStateSyncEvent
-- Delivers workshop state records from the server to every client. Changes
-- of one frame are batched per module + scope + key by ADS_WorkshopState.

ADS_WorkshopStateSyncEvent = {}
local ADS_WorkshopStateSyncEvent_mt = Class(ADS_WorkshopStateSyncEvent, Event)

InitEventClass(ADS_WorkshopStateSyncEvent, "ADS_WorkshopStateSyncEvent")


function ADS_WorkshopStateSyncEvent.emptyNew()
    return Event.new(ADS_WorkshopStateSyncEvent_mt)
end


function ADS_WorkshopStateSyncEvent.new(moduleId, scope, key, version, payload)
    local self = ADS_WorkshopStateSyncEvent.emptyNew()
    self.moduleId = moduleId or ""
    self.scope = scope or ADS_WorkshopState.SCOPES.GLOBAL
    self.key = key or "global"
    self.version = math.floor(tonumber(version) or 1)
    self.payload = payload or ""
    return self
end


function ADS_WorkshopStateSyncEvent:writeStream(streamId, connection)
    streamWriteString(streamId, self.moduleId)
    streamWriteString(streamId, self.scope)
    streamWriteString(streamId, self.key)
    streamWriteInt32(streamId, self.version)
    streamWriteString(streamId, self.payload)
end


function ADS_WorkshopStateSyncEvent:readStream(streamId, connection)
    self.moduleId = streamReadString(streamId)
    self.scope = streamReadString(streamId)
    self.key = streamReadString(streamId)
    self.version = streamReadInt32(streamId)
    self.payload = streamReadString(streamId)
    self:run(connection)
end


function ADS_WorkshopStateSyncEvent:run(connection)
    if connection == nil or not connection:getIsServer() then
        return
    end

    ADS_WorkshopState.applySync(
        self.moduleId,
        self.scope,
        self.key,
        self.version,
        self.payload
    )
end

-- ADS_WorkshopActionEvent
-- Player actions on the workshop state (ADS_WorkshopState.registerAction):
-- a client sends a vehicle and/or target farm request, and the server answers
-- with the result. The payload travels in the shared state data encoding.

ADS_WorkshopActionEvent = {}
local ADS_WorkshopActionEvent_mt = Class(ADS_WorkshopActionEvent, Event)

InitEventClass(ADS_WorkshopActionEvent, "ADS_WorkshopActionEvent")


function ADS_WorkshopActionEvent.emptyNew()
    return Event.new(ADS_WorkshopActionEvent_mt)
end


function ADS_WorkshopActionEvent.new(isResult, actionId, requestId, vehicle,
    payload, ok, reason, farmId)
    local self = ADS_WorkshopActionEvent.emptyNew()
    self.isResult = isResult == true
    self.actionId = actionId or ""
    self.requestId = math.floor(tonumber(requestId) or 0)
    self.vehicle = vehicle
    local numericFarmId = tonumber(farmId)
    if numericFarmId ~= nil and numericFarmId == numericFarmId
        and numericFarmId ~= math.huge and numericFarmId ~= -math.huge
        and numericFarmId % 1 == 0 then
        self.farmId = numericFarmId
    else
        self.farmId = nil
    end
    self.payload = payload or ""
    self.ok = ok == true
    self.reason = reason or ""
    return self
end


function ADS_WorkshopActionEvent.newRequest(actionId, requestId, vehicle, payload, farmId)
    return ADS_WorkshopActionEvent.new(
        false,
        actionId,
        requestId,
        vehicle,
        payload,
        false,
        "",
        farmId
    )
end


function ADS_WorkshopActionEvent.newResult(requestId, ok, reason)
    return ADS_WorkshopActionEvent.new(true, "", requestId, nil, "", ok, reason, nil)
end


function ADS_WorkshopActionEvent:writeStream(streamId, connection)
    streamWriteBool(streamId, self.isResult)
    streamWriteString(streamId, self.actionId)
    streamWriteInt32(streamId, self.requestId)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteBool(streamId, self.farmId ~= nil)
    if self.farmId ~= nil then
        streamWriteInt32(streamId, self.farmId)
    end
    streamWriteString(streamId, self.payload)
    streamWriteBool(streamId, self.ok)
    streamWriteString(streamId, self.reason)
end


function ADS_WorkshopActionEvent:readStream(streamId, connection)
    self.isResult = streamReadBool(streamId)
    self.actionId = streamReadString(streamId)
    self.requestId = streamReadInt32(streamId)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    if streamReadBool(streamId) then
        self.farmId = streamReadInt32(streamId)
    else
        self.farmId = nil
    end
    self.payload = streamReadString(streamId)
    self.ok = streamReadBool(streamId)
    self.reason = streamReadString(streamId)
    self:run(connection)
end


function ADS_WorkshopActionEvent:run(connection)
    if self.isResult then
        -- Server -> client result; getIsServer marks the server connection.
        if connection:getIsServer() then
            ADS_WorkshopState.handleActionResult(self)
        end
        return
    end
    if connection:getIsServer() then
        return
    end

    local requestId, ok, reason = ADS_WorkshopState.handleActionRequest(self, connection)
    ADS_WorkshopActionEvent.sendResult(connection, requestId, ok, reason)
end


function ADS_WorkshopActionEvent.sendResult(connection, requestId, ok, reason)
    if connection == nil then
        return
    end
    connection:sendEvent(ADS_WorkshopActionEvent.newResult(requestId, ok, reason))
end

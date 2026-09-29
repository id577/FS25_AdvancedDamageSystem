-- ADS_WorkshopActionEvent
-- Player actions on the workshop state (ADS_WorkshopState.registerAction):
-- a client sends a request, the server answers with the result. The payload
-- travels in the shared ADS_WorkshopState data encoding.

ADS_WorkshopActionEvent = {}
local ADS_WorkshopActionEvent_mt = Class(ADS_WorkshopActionEvent, Event)

InitEventClass(ADS_WorkshopActionEvent, "ADS_WorkshopActionEvent")


function ADS_WorkshopActionEvent.emptyNew()
    return Event.new(ADS_WorkshopActionEvent_mt)
end


function ADS_WorkshopActionEvent.new(isResult, actionId, requestId, vehicle,
    payload, ok, reason)
    local self = ADS_WorkshopActionEvent.emptyNew()
    self.isResult = isResult == true
    self.actionId = actionId or ""
    self.requestId = math.floor(tonumber(requestId) or 0)
    self.vehicle = vehicle
    self.payload = payload or ""
    self.ok = ok == true
    self.reason = reason or ""
    return self
end


function ADS_WorkshopActionEvent.newRequest(actionId, requestId, vehicle, payload)
    return ADS_WorkshopActionEvent.new(
        false,
        actionId,
        requestId,
        vehicle,
        payload,
        false,
        ""
    )
end


function ADS_WorkshopActionEvent.newResult(requestId, ok, reason)
    return ADS_WorkshopActionEvent.new(true, "", requestId, nil, "", ok, reason)
end


function ADS_WorkshopActionEvent:writeStream(streamId, connection)
    streamWriteBool(streamId, self.isResult)
    streamWriteString(streamId, self.actionId)
    streamWriteInt32(streamId, self.requestId)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteString(streamId, self.payload)
    streamWriteBool(streamId, self.ok)
    streamWriteString(streamId, self.reason)
end


function ADS_WorkshopActionEvent:readStream(streamId, connection)
    self.isResult = streamReadBool(streamId)
    self.actionId = streamReadString(streamId)
    self.requestId = streamReadInt32(streamId)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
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

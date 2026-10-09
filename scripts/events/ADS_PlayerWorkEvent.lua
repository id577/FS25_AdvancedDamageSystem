-- Self-service work session (ADS_PlayerWorkshop, stage B5).
-- Client -> server: the player starts or stops working on a vehicle (reason:
-- why the client stopped, M.STOP_REASONS). Server -> client: the session of
-- that player started (active) or ended (reason for the message).
ADS_PlayerWorkEvent = {}
local ADS_PlayerWorkEvent_mt = Class(ADS_PlayerWorkEvent, Event)

InitEventClass(ADS_PlayerWorkEvent, "ADS_PlayerWorkEvent")

function ADS_PlayerWorkEvent.emptyNew()
    return Event.new(ADS_PlayerWorkEvent_mt)
end

function ADS_PlayerWorkEvent.new(vehicle, active, reason)
    local self = ADS_PlayerWorkEvent.emptyNew()
    self.vehicle = vehicle
    self.active = active == true
    self.reason = tostring(reason or "")
    return self
end

function ADS_PlayerWorkEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteBool(streamId, self.active)
    streamWriteString(streamId, self.reason)
end

function ADS_PlayerWorkEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.active = streamReadBool(streamId)
    self.reason = streamReadString(streamId)
    self:run(connection)
end

function ADS_PlayerWorkEvent:run(connection)
    if self.vehicle == nil or ADS_PlayerWorkshop == nil then
        return
    end
    if not connection:getIsServer() then
        -- Received by the server from a client.
        ADS_PlayerWorkshop.onSessionRequest(self.vehicle, self.active, self.reason, connection)
    else
        ADS_PlayerWorkshop.onSessionState(self.vehicle, self.active, self.reason)
    end
end

function ADS_PlayerWorkEvent.sendToServer(vehicle, start, reason)
    if g_client ~= nil then
        g_client:getServerConnection():sendEvent(ADS_PlayerWorkEvent.new(vehicle, start, reason))
    end
end

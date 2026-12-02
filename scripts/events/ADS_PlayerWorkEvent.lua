-- Self-service work session (ADS_PlayerWorkshop, stage B5).
-- Client -> server: the player starts or stops working on a vehicle (reason:
-- why the client stopped, M.STOP_REASONS). Server -> client: the session of
-- that player started (active) or ended (reason for the message).
ADS_PlayerWorkEvent = {}
ADS_PlayerWorkEvent.ACTION_SESSION = 0
ADS_PlayerWorkEvent.ACTION_MINIGAME_STEP = 1
ADS_PlayerWorkEvent.ACTION_AUTO_DISMANTLE = 2
local ADS_PlayerWorkEvent_mt = Class(ADS_PlayerWorkEvent, Event)

InitEventClass(ADS_PlayerWorkEvent, "ADS_PlayerWorkEvent")

function ADS_PlayerWorkEvent.emptyNew()
    return Event.new(ADS_PlayerWorkEvent_mt)
end

function ADS_PlayerWorkEvent.new(vehicle, active, reason)
    local self = ADS_PlayerWorkEvent.emptyNew()
    self.vehicle = vehicle
    self.actionType = ADS_PlayerWorkEvent.ACTION_SESSION
    self.active = active == true
    self.reason = tostring(reason or "")
    self.quality = 0
    return self
end

function ADS_PlayerWorkEvent.newMiniGameStep(vehicle, quality)
    local self = ADS_PlayerWorkEvent.emptyNew()
    self.vehicle = vehicle
    self.actionType = ADS_PlayerWorkEvent.ACTION_MINIGAME_STEP
    self.active = false
    self.reason = ""
    self.quality = math.max(math.floor(tonumber(quality) or 0), 0)
    return self
end

function ADS_PlayerWorkEvent.newAutoDismantle(vehicle, enabled)
    local self = ADS_PlayerWorkEvent.emptyNew()
    self.vehicle = vehicle
    self.actionType = ADS_PlayerWorkEvent.ACTION_AUTO_DISMANTLE
    self.active = enabled == true
    self.reason = ""
    self.quality = 0
    return self
end

function ADS_PlayerWorkEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteUInt8(streamId, self.actionType or ADS_PlayerWorkEvent.ACTION_SESSION)
    if self.actionType == ADS_PlayerWorkEvent.ACTION_MINIGAME_STEP then
        streamWriteUInt8(streamId, self.quality or 0)
    elseif self.actionType == ADS_PlayerWorkEvent.ACTION_AUTO_DISMANTLE then
        streamWriteBool(streamId, self.active)
    else
        streamWriteBool(streamId, self.active)
        streamWriteString(streamId, self.reason)
    end
end

function ADS_PlayerWorkEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.actionType = streamReadUInt8(streamId)
    if self.actionType == ADS_PlayerWorkEvent.ACTION_MINIGAME_STEP then
        self.quality = streamReadUInt8(streamId)
        self.active = false
        self.reason = ""
    elseif self.actionType == ADS_PlayerWorkEvent.ACTION_AUTO_DISMANTLE then
        self.active = streamReadBool(streamId)
        self.reason = ""
        self.quality = 0
    else
        self.active = streamReadBool(streamId)
        self.reason = streamReadString(streamId)
        self.quality = 0
    end
    self:run(connection)
end

function ADS_PlayerWorkEvent:run(connection)
    if self.vehicle == nil or ADS_PlayerWorkshop == nil then
        return
    end
    if self.actionType == ADS_PlayerWorkEvent.ACTION_MINIGAME_STEP then
        if not connection:getIsServer() and ADS_PlayerWorkshop.onMiniGameStep ~= nil then
            ADS_PlayerWorkshop.onMiniGameStep(self.vehicle, self.quality, connection)
        end
        return
    elseif self.actionType == ADS_PlayerWorkEvent.ACTION_AUTO_DISMANTLE then
        if not connection:getIsServer() then
            if ADS_PlayerWorkshop.onAutoDismantleRequest ~= nil then
                ADS_PlayerWorkshop.onAutoDismantleRequest(self.vehicle, self.active, connection)
            end
        elseif ADS_PlayerWorkshop.onAutoDismantleState ~= nil then
            ADS_PlayerWorkshop.onAutoDismantleState(self.vehicle, self.active)
        end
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

function ADS_PlayerWorkEvent.sendMiniGameStep(vehicle, quality)
    if g_client ~= nil then
        g_client:getServerConnection():sendEvent(ADS_PlayerWorkEvent.newMiniGameStep(vehicle, quality))
    end
end

function ADS_PlayerWorkEvent.sendAutoDismantle(vehicle, enabled)
    if g_client ~= nil then
        g_client:getServerConnection():sendEvent(ADS_PlayerWorkEvent.newAutoDismantle(vehicle, enabled))
    end
end

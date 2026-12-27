-- Self-service work session (ADS_PlayerWorkshop, stage B5).
-- Client -> server: the player starts or stops working on a vehicle (reason:
-- why the client stopped, M.STOP_REASONS). Server -> client: the session of
-- that player started (active) or ended (reason for the message).
-- Session requests and replies bind that vehicle to a particular order.
-- Steps identify their order, procedure and predicted starting count. Only
-- refusals need a reply. Resuming a penalty uses the session reply itself.
ADS_PlayerWorkEvent = {}
ADS_PlayerWorkEvent.ACTION_SESSION = 0
ADS_PlayerWorkEvent.ACTION_MINIGAME_STEP = 1
ADS_PlayerWorkEvent.ACTION_AUTO_DISMANTLE = 2
ADS_PlayerWorkEvent.ACTION_MINIGAME_REJECTED = 3
local ADS_PlayerWorkEvent_mt = Class(ADS_PlayerWorkEvent, Event)

InitEventClass(ADS_PlayerWorkEvent, "ADS_PlayerWorkEvent")

function ADS_PlayerWorkEvent.emptyNew()
    return Event.new(ADS_PlayerWorkEvent_mt)
end

function ADS_PlayerWorkEvent.new(vehicle, active, reason, progress, orderId)
    local self = ADS_PlayerWorkEvent.emptyNew()
    self.vehicle = vehicle
    self.actionType = ADS_PlayerWorkEvent.ACTION_SESSION
    self.active = active == true
    self.reason = tostring(reason or "")
    self.orderId = orderId
    self.progress = progress
    self.quality = 0
    return self
end

function ADS_PlayerWorkEvent.newMiniGameStep(vehicle, quality, progress)
    local self = ADS_PlayerWorkEvent.emptyNew()
    self.vehicle = vehicle
    self.actionType = ADS_PlayerWorkEvent.ACTION_MINIGAME_STEP
    self.active = false
    self.reason = ""
    self.quality = math.max(math.floor(tonumber(quality) or 0), 0)
    self.progress = progress
    return self
end

function ADS_PlayerWorkEvent.newMiniGameRejection(vehicle, progress)
    local self = ADS_PlayerWorkEvent.emptyNew()
    self.vehicle = vehicle
    self.actionType = ADS_PlayerWorkEvent.ACTION_MINIGAME_REJECTED
    self.progress = progress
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

local function writeProgress(streamId, progress, action)
    streamWriteInt32(streamId, progress.orderId)
    streamWriteInt32(streamId, progress.procedureId)
    streamWriteUInt8(streamId, progress.hits)
    if action ~= ADS_PlayerWorkEvent.ACTION_SESSION then
        streamWriteInt32(streamId, progress.stepId)
    end
    if action ~= ADS_PlayerWorkEvent.ACTION_MINIGAME_STEP then
        streamWriteInt32(streamId, progress.penaltyMs)
        streamWriteBool(streamId, progress.pendingExtract == true)
    end
end

local function readProgress(streamId, action)
    local progress = {}
    progress.orderId = streamReadInt32(streamId)
    progress.procedureId = streamReadInt32(streamId)
    progress.hits = streamReadUInt8(streamId)
    if action ~= ADS_PlayerWorkEvent.ACTION_SESSION then
        progress.stepId = streamReadInt32(streamId)
    end
    if action ~= ADS_PlayerWorkEvent.ACTION_MINIGAME_STEP then
        progress.penaltyMs = streamReadInt32(streamId)
        progress.pendingExtract = streamReadBool(streamId)
    end
    return progress
end

function ADS_PlayerWorkEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteUInt8(streamId, self.actionType or ADS_PlayerWorkEvent.ACTION_SESSION)
    if self.actionType == ADS_PlayerWorkEvent.ACTION_MINIGAME_STEP then
        streamWriteUInt8(streamId, self.quality or 0)
        writeProgress(streamId, self.progress, self.actionType)
    elseif self.actionType == ADS_PlayerWorkEvent.ACTION_MINIGAME_REJECTED then
        writeProgress(streamId, self.progress, self.actionType)
    elseif self.actionType == ADS_PlayerWorkEvent.ACTION_AUTO_DISMANTLE then
        streamWriteBool(streamId, self.active)
    else
        streamWriteBool(streamId, self.active)
        -- Qualify the reason in its existing field, including the empty
        -- reason of a start. The optional penalty payload stays unchanged.
        streamWriteString(streamId, self.orderId and (self.orderId .. ":" .. self.reason) or self.reason)
        if self.active then
            streamWriteBool(streamId, self.progress ~= nil)
            if self.progress ~= nil then writeProgress(streamId, self.progress, self.actionType) end
        end
    end
end

function ADS_PlayerWorkEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.actionType = streamReadUInt8(streamId)
    if self.actionType == ADS_PlayerWorkEvent.ACTION_MINIGAME_STEP then
        self.quality = streamReadUInt8(streamId)
        self.progress = readProgress(streamId, self.actionType)
        self.active = false
        self.reason = ""
    elseif self.actionType == ADS_PlayerWorkEvent.ACTION_MINIGAME_REJECTED then
        self.progress = readProgress(streamId, self.actionType)
    elseif self.actionType == ADS_PlayerWorkEvent.ACTION_AUTO_DISMANTLE then
        self.active = streamReadBool(streamId)
        self.reason = ""
        self.quality = 0
    else
        self.active = streamReadBool(streamId)
        self.reason = streamReadString(streamId)
        local orderId, reason = string.match(self.reason, "^(%d+):(.*)$")
        if orderId ~= nil then
            self.orderId, self.reason = tonumber(orderId), reason
        end
        if self.active and streamReadBool(streamId) then
            self.progress = readProgress(streamId, self.actionType)
        end
        self.quality = 0
    end
    self:run(connection)
end

function ADS_PlayerWorkEvent:run(connection)
    if self.vehicle == nil or ADS_PlayerWorkshop == nil then
        return
    end
    if self.actionType == ADS_PlayerWorkEvent.ACTION_MINIGAME_STEP then
        if not connection:getIsServer() then
            ADS_PlayerWorkshop.receiveMiniGameStep(self.vehicle, self.quality, self.progress, connection)
        end
        return
    elseif self.actionType == ADS_PlayerWorkEvent.ACTION_MINIGAME_REJECTED then
        if connection:getIsServer() then
            ADS_PlayerWorkshop.onMiniGameRejection(self.vehicle, self.progress)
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
        ADS_PlayerWorkshop.onSessionRequest(self.vehicle, self.active, self.reason, connection, self.orderId)
    else
        ADS_PlayerWorkshop.onSessionState(self.vehicle, self.active, self.reason, self.progress, self.orderId)
    end
end

function ADS_PlayerWorkEvent.sendToServer(vehicle, start, reason, orderId)
    if g_client ~= nil then
        g_client:getServerConnection():sendEvent(ADS_PlayerWorkEvent.new(vehicle, start, reason, nil, orderId))
    end
end

function ADS_PlayerWorkEvent.sendMiniGameStep(vehicle, quality, progress)
    if g_client ~= nil then
        g_client:getServerConnection():sendEvent(ADS_PlayerWorkEvent.newMiniGameStep(vehicle, quality, progress))
    end
end

function ADS_PlayerWorkEvent.sendAutoDismantle(vehicle, enabled)
    if g_client ~= nil then
        g_client:getServerConnection():sendEvent(ADS_PlayerWorkEvent.newAutoDismantle(vehicle, enabled))
    end
end

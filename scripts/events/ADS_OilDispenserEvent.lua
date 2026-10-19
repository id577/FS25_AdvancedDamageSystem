ADS_OilDispenserEvent = {}
local ADS_OilDispenserEvent_mt = Class(ADS_OilDispenserEvent, Event)

InitEventClass(ADS_OilDispenserEvent, "ADS_OilDispenserEvent")

-- Client -> server: BARREL_TRANSFER (drum pallet <-> trolley), POUR_REQUEST (gun start/stop),
-- PALLET_REMOVE (empty ADS drum or part pallet), USED_FLUIDS (dealer pickup
-- or joint dealer delivery of fluids/parts, or nearby fluid/part disposal,
-- ADS_UsedFluids). The confirmed quote signature is checked by the server.
-- Server -> client: FEEDBACK (requesting connection).
ADS_OilDispenserEvent.ACTION = {
    BARREL_TRANSFER = 1,
    POUR_REQUEST = 2,
    FEEDBACK = 3,
    PALLET_REMOVE = 4,
    USED_FLUIDS = 5
}

local ACTION_NUM_BITS = 3
local FEEDBACK_NUM_BITS = 4
local ACTION = ADS_OilDispenserEvent.ACTION


function ADS_OilDispenserEvent.emptyNew()
    return Event.new(ADS_OilDispenserEvent_mt)
end


function ADS_OilDispenserEvent.new(action)
    local self = ADS_OilDispenserEvent.emptyNew()
    self.action = action
    return self
end


function ADS_OilDispenserEvent:writeStream(streamId, connection)
    streamWriteUIntN(streamId, self.action, ACTION_NUM_BITS)

    if self.action == ACTION.BARREL_TRANSFER then
        NetworkUtil.writeNodeObject(streamId, self.pallet)
        NetworkUtil.writeNodeObject(streamId, self.trolley)
        streamWriteBool(streamId, self.isUnload == true)

    elseif self.action == ACTION.POUR_REQUEST then
        NetworkUtil.writeNodeObject(streamId, self.handTool)
        if streamWriteBool(streamId, self.isStart == true) then
            NetworkUtil.writeNodeObject(streamId, self.vehicle)
        end

    elseif self.action == ACTION.FEEDBACK then
        streamWriteUIntN(streamId, self.feedback or 1, FEEDBACK_NUM_BITS)

    elseif self.action == ACTION.PALLET_REMOVE then
        NetworkUtil.writeNodeObject(streamId, self.pallet)

    elseif self.action == ACTION.USED_FLUIDS then
        NetworkUtil.writeNodeObject(streamId, self.pallet)
        streamWriteBool(streamId, self.isDelivery == true)
        streamWriteString(streamId, self.quoteSignature or "")
        streamWriteBool(streamId, self.selection ~= nil)
        if self.selection ~= nil then
            streamWriteUIntN(streamId, #self.selection, 16)
            for _, object in ipairs(self.selection) do NetworkUtil.writeNodeObject(streamId, object) end
        end
    end
end


function ADS_OilDispenserEvent:readStream(streamId, connection)
    self.action = streamReadUIntN(streamId, ACTION_NUM_BITS)

    if self.action == ACTION.BARREL_TRANSFER then
        self.pallet = NetworkUtil.readNodeObject(streamId)
        self.trolley = NetworkUtil.readNodeObject(streamId)
        self.isUnload = streamReadBool(streamId)

    elseif self.action == ACTION.POUR_REQUEST then
        self.handTool = NetworkUtil.readNodeObject(streamId)
        self.isStart = streamReadBool(streamId)
        if self.isStart then
            self.vehicle = NetworkUtil.readNodeObject(streamId)
        end

    elseif self.action == ACTION.FEEDBACK then
        self.feedback = streamReadUIntN(streamId, FEEDBACK_NUM_BITS)

    elseif self.action == ACTION.PALLET_REMOVE then
        self.pallet = NetworkUtil.readNodeObject(streamId)

    elseif self.action == ACTION.USED_FLUIDS then
        self.pallet = NetworkUtil.readNodeObject(streamId)
        self.isDelivery = streamReadBool(streamId)
        self.quoteSignature = streamReadString(streamId)
        self.selection = nil
        if streamReadBool(streamId) then
            self.selection = {}
            for index = 1, streamReadUIntN(streamId, 16) do
                self.selection[index] = NetworkUtil.readNodeObject(streamId)
            end
        end
    end

    self:run(connection)
end


function ADS_OilDispenserEvent:run(connection)
    if connection ~= nil and not connection:getIsServer() then
        -- Received on the server from a client: the sender is resolved from
        -- the connection, never trusted from the payload.
        local mission = g_currentMission
        local player = mission ~= nil and mission.connectionsToPlayer ~= nil and mission.connectionsToPlayer[connection] or nil
        if player == nil then
            return
        end

        if self.action == ACTION.BARREL_TRANSFER then
            ADS_OilBarrels.transferBarrelServer(self.pallet, self.trolley, self.isUnload, connection)
        elseif self.action == ACTION.PALLET_REMOVE then
            ADS_OilBarrels.removePalletServer(self.pallet, connection)
        elseif self.action == ACTION.USED_FLUIDS then
            if self.isDelivery then
                ADS_UsedFluids.deliverServer(self.pallet, connection, self.quoteSignature, self.selection)
            elseif self.selection == nil and (self.quoteSignature == nil or self.quoteSignature == "")
                and ADS_UsedFluids.isPart(self.pallet) then
                ADS_UsedFluids.disposePartServer(self.pallet, connection)
            else
                ADS_UsedFluids.pickupServer(self.pallet, connection, self.quoteSignature, self.selection)
            end
        elseif self.action == ACTION.POUR_REQUEST then
            if not ADS_OilBarrels.isGun(self.handTool) or self.handTool:getCarryingPlayer() ~= player then
                return
            end
            if self.isStart then
                ADS_OilBarrels.startGunPourServer(player, self.handTool, self.vehicle, connection)
            else
                ADS_OilBarrels.stopGunPourServer(self.handTool, nil)
            end
        end
        return
    end

    if self.action == ACTION.FEEDBACK then
        ADS_OilBarrels.showGunFeedback(self.feedback)
    end
end


function ADS_OilDispenserEvent.sendBarrelTransfer(pallet, trolley, isUnload)
    if g_client == nil then
        return
    end

    local event = ADS_OilDispenserEvent.new(ACTION.BARREL_TRANSFER)
    event.pallet = pallet
    event.trolley = trolley
    event.isUnload = isUnload
    g_client:getServerConnection():sendEvent(event)
end


function ADS_OilDispenserEvent.sendPalletRemove(pallet)
    if g_client == nil then
        return
    end

    local event = ADS_OilDispenserEvent.new(ACTION.PALLET_REMOVE)
    event.pallet = pallet
    g_client:getServerConnection():sendEvent(event)
end


--- isDelivery: joint dealer handover; false: fluid pickup or part disposal.
function ADS_OilDispenserEvent.sendUsedFluidsRequest(pallet, isDelivery, quoteSignature, selection)
    if g_client == nil then
        return
    end

    local event = ADS_OilDispenserEvent.new(ACTION.USED_FLUIDS)
    event.pallet = pallet
    event.isDelivery = isDelivery
    event.quoteSignature = quoteSignature
    event.selection = selection
    g_client:getServerConnection():sendEvent(event)
end


function ADS_OilDispenserEvent.sendPourRequest(handTool, vehicle, isStart)
    if g_client == nil then
        return
    end

    local event = ADS_OilDispenserEvent.new(ACTION.POUR_REQUEST)
    event.handTool = handTool
    event.vehicle = vehicle
    event.isStart = isStart
    g_client:getServerConnection():sendEvent(event)
end


function ADS_OilDispenserEvent.sendFeedback(connection, feedback)
    if connection == nil then
        return
    end

    local event = ADS_OilDispenserEvent.new(ACTION.FEEDBACK)
    event.feedback = feedback
    connection:sendEvent(event)
end

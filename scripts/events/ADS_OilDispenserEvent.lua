ADS_OilDispenserEvent = {}
local ADS_OilDispenserEvent_mt = Class(ADS_OilDispenserEvent, Event)

InitEventClass(ADS_OilDispenserEvent, "ADS_OilDispenserEvent")

-- FLOW_STEP changes the current pour only. Starts include the selected step.
-- Client -> server: BARREL_TRANSFER (drum pallet <-> trolley; the chosen place,
-- 0 for the automatic choice), DRUM_HAND (light drum: take it from this place
-- into the hands, or put the held one there), DRUM_GROUND (set the trolley's
-- drum on the ground at x, z; the server checks the spot), POUR_REQUEST (gun start/stop;
-- the drum index follows the target, 0 for a vehicle or station),
-- PALLET_REMOVE (empty ADS drum or part pallet), USED_FLUIDS (dealer pickup
-- or joint dealer delivery of fluids/parts, or discounted part collection,
-- ADS_UsedFluids). The confirmed quote signature is checked by the server.
-- Server -> client: FEEDBACK (requesting connection).
ADS_OilDispenserEvent.ACTION = {
    FLOW_STEP = 0,
    BARREL_TRANSFER = 1,
    POUR_REQUEST = 2,
    FEEDBACK = 3,
    PALLET_REMOVE = 4,
    USED_FLUIDS = 5,
    DRUM_HAND = 6,
    DRUM_GROUND = 7
}

local ACTION_NUM_BITS = 3
local FEEDBACK_NUM_BITS = 4
local PLACE_NUM_BITS = 3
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
        streamWriteUIntN(streamId, self.place or 0, PLACE_NUM_BITS)

    elseif self.action == ACTION.DRUM_HAND then
        NetworkUtil.writeNodeObject(streamId, self.pallet)
        streamWriteUIntN(streamId, self.place, PLACE_NUM_BITS)
        streamWriteBool(streamId, self.isPlacing == true)

    elseif self.action == ACTION.DRUM_GROUND then
        NetworkUtil.writeNodeObject(streamId, self.trolley)
        streamWriteFloat32(streamId, self.x)
        streamWriteFloat32(streamId, self.z)

    elseif self.action == ACTION.FLOW_STEP then
        NetworkUtil.writeNodeObject(streamId, self.handTool)
        streamWriteUIntN(streamId, self.flowStep, 4)

    elseif self.action == ACTION.POUR_REQUEST then
        NetworkUtil.writeNodeObject(streamId, self.handTool)
        if streamWriteBool(streamId, self.isStart == true) then
            NetworkUtil.writeNodeObject(streamId, self.vehicle)
            streamWriteUIntN(streamId, self.drumIndex or 0, 3)
            streamWriteUIntN(streamId, self.flowStep or 0, 4)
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
        local place = streamReadUIntN(streamId, PLACE_NUM_BITS)
        self.place = place > 0 and place or nil

    elseif self.action == ACTION.DRUM_HAND then
        self.pallet = NetworkUtil.readNodeObject(streamId)
        self.place = streamReadUIntN(streamId, PLACE_NUM_BITS)
        self.isPlacing = streamReadBool(streamId)

    elseif self.action == ACTION.DRUM_GROUND then
        self.trolley = NetworkUtil.readNodeObject(streamId)
        self.x = streamReadFloat32(streamId)
        self.z = streamReadFloat32(streamId)

    elseif self.action == ACTION.FLOW_STEP then
        self.handTool = NetworkUtil.readNodeObject(streamId)
        self.flowStep = streamReadUIntN(streamId, 4)

    elseif self.action == ACTION.POUR_REQUEST then
        self.handTool = NetworkUtil.readNodeObject(streamId)
        self.isStart = streamReadBool(streamId)
        if self.isStart then
            self.vehicle = NetworkUtil.readNodeObject(streamId)
            local drumIndex = streamReadUIntN(streamId, 3)
            self.drumIndex = drumIndex > 0 and drumIndex or nil
            self.flowStep = streamReadUIntN(streamId, 4)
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
            ADS_OilBarrels.transferBarrelServer(self.pallet, self.trolley, self.isUnload, connection, self.place)
        elseif self.action == ACTION.DRUM_HAND then
            if self.isPlacing then
                ADS_BarrelPallet.placeDrumServer(self.pallet, self.place, player, connection)
            else
                ADS_BarrelPallet.takeDrumServer(self.pallet, self.place, player, connection)
            end
        elseif self.action == ACTION.DRUM_GROUND then
            ADS_OilBarrels.unloadToGroundServer(self.trolley, self.x, self.z, connection)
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
        elseif self.action == ACTION.FLOW_STEP then
            ADS_OilBarrels.setGunFlowServer(player, self.handTool, self.flowStep)
        elseif self.action == ACTION.POUR_REQUEST then
            if not ADS_OilBarrels.isGun(self.handTool) or self.handTool:getCarryingPlayer() ~= player then
                return
            end
            if self.isStart then
                ADS_OilBarrels.startGunPourServer(player, self.handTool, self.vehicle, connection, self.drumIndex, self.flowStep)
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


function ADS_OilDispenserEvent.sendBarrelTransfer(pallet, trolley, isUnload, place)
    if g_client == nil then
        return
    end

    local event = ADS_OilDispenserEvent.new(ACTION.BARREL_TRANSFER)
    event.pallet = pallet
    event.trolley = trolley
    event.isUnload = isUnload
    event.place = place
    g_client:getServerConnection():sendEvent(event)
end


--- isPlacing: put the held drum on this place; false: take the drum there.
function ADS_OilDispenserEvent.sendDrumRequest(pallet, place, isPlacing)
    if g_client == nil then
        return
    end

    local event = ADS_OilDispenserEvent.new(ACTION.DRUM_HAND)
    event.pallet, event.place, event.isPlacing = pallet, place, isPlacing
    g_client:getServerConnection():sendEvent(event)
end


function ADS_OilDispenserEvent.sendGroundUnload(trolley, x, z)
    if g_client == nil then
        return
    end

    local event = ADS_OilDispenserEvent.new(ACTION.DRUM_GROUND)
    event.trolley, event.x, event.z = trolley, x, z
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


--- isDelivery: joint dealer handover; false: fluid/discounted part pickup.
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


function ADS_OilDispenserEvent.sendFlowStep(handTool, step)
    local event = ADS_OilDispenserEvent.new(ACTION.FLOW_STEP)
    event.handTool, event.flowStep = handTool, step
    g_client:getServerConnection():sendEvent(event)
end

function ADS_OilDispenserEvent.sendPourRequest(handTool, vehicle, isStart, drumIndex, flowStep)
    if g_client == nil then
        return
    end

    local event = ADS_OilDispenserEvent.new(ACTION.POUR_REQUEST)
    event.handTool = handTool
    event.vehicle = vehicle
    event.drumIndex, event.flowStep = drumIndex, flowStep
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

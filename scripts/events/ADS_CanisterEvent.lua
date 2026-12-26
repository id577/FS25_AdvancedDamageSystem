ADS_CanisterEvent = {}
local ADS_CanisterEvent_mt = Class(ADS_CanisterEvent, Event)

InitEventClass(ADS_CanisterEvent, "ADS_CanisterEvent")

-- Client -> server: GRIP_REQUEST, RELEASE_REQUEST, POUR_REQUEST / PUMP_REQUEST (start/stop; a drum
-- pallet comes with the index of the drum, 0 in POUR_REQUEST is a vehicle),
-- INSTALL_REQUEST (put the carried part into the targeted vehicle),
-- DISMANTLE_REQUEST / DISMANTLE_POINT_REQUEST (dialog removal / reachable service-point removal),
-- DESTROY_REQUEST (destroy the item held in a firm grip).
-- Server -> client: PARK_STATE (broadcast), FEEDBACK (requesting connection).
ADS_CanisterEvent.ACTION = {
    GRIP_REQUEST = 1,
    RELEASE_REQUEST = 2,
    PARK_STATE = 3,
    FEEDBACK = 4,
    POUR_REQUEST = 5,
    INSTALL_REQUEST = 6,
    DISMANTLE_REQUEST = 7,
    DESTROY_REQUEST = 8,
    DISMANTLE_POINT_REQUEST = 9,
    PUMP_REQUEST = 10
}

-- 4 bits: action values up to 15.
local ACTION_NUM_BITS = 4
-- The install block reasons ride along as FEEDBACK INSTALL_BLOCK_BASE +
-- ADS_Consumables.PART_BLOCK_REASONS (codes up to 31).
local FEEDBACK_NUM_BITS = 5
local ACTION = ADS_CanisterEvent.ACTION


function ADS_CanisterEvent.emptyNew()
    return Event.new(ADS_CanisterEvent_mt)
end


function ADS_CanisterEvent.new(action)
    local self = ADS_CanisterEvent.emptyNew()
    self.action = action
    return self
end


local function writePose(streamId, x, y, z, rotY)
    if streamWriteBool(streamId, x ~= nil) then
        streamWriteFloat32(streamId, x)
        streamWriteFloat32(streamId, y)
        streamWriteFloat32(streamId, z)
        streamWriteFloat32(streamId, rotY or 0)
    end
end


local function readPose(streamId)
    if streamReadBool(streamId) then
        return streamReadFloat32(streamId), streamReadFloat32(streamId), streamReadFloat32(streamId), streamReadFloat32(streamId)
    end
    return nil, nil, nil, nil
end


function ADS_CanisterEvent:writeStream(streamId, connection)
    streamWriteUIntN(streamId, self.action, ACTION_NUM_BITS)

    if self.action == ACTION.GRIP_REQUEST then
        NetworkUtil.writeNodeObject(streamId, self.vehicle)

    elseif self.action == ACTION.RELEASE_REQUEST then
        NetworkUtil.writeNodeObject(streamId, self.handTool)
        writePose(streamId, self.x, self.y, self.z, self.rotY)

    elseif self.action == ACTION.PARK_STATE then
        NetworkUtil.writeNodeObject(streamId, self.vehicle)
        streamWriteBool(streamId, self.isParked == true)
        writePose(streamId, self.x, self.y, self.z, self.rotY)

    elseif self.action == ACTION.FEEDBACK then
        streamWriteUIntN(streamId, self.feedback or 1, FEEDBACK_NUM_BITS)

    elseif self.action == ACTION.POUR_REQUEST or self.action == ACTION.PUMP_REQUEST then
        NetworkUtil.writeNodeObject(streamId, self.handTool)
        if streamWriteBool(streamId, self.isStart == true) then
            NetworkUtil.writeNodeObject(streamId, self.vehicle)
            streamWriteUIntN(streamId, self.index or 0, 3)
        end

    elseif self.action == ACTION.INSTALL_REQUEST then
        NetworkUtil.writeNodeObject(streamId, self.handTool)
        NetworkUtil.writeNodeObject(streamId, self.vehicle)

    elseif self.action == ACTION.DISMANTLE_REQUEST or self.action == ACTION.DISMANTLE_POINT_REQUEST then
        NetworkUtil.writeNodeObject(streamId, self.vehicle)
        streamWriteString(streamId, self.consumableKey or "")

    elseif self.action == ACTION.DESTROY_REQUEST then
        NetworkUtil.writeNodeObject(streamId, self.handTool)
    end
end


function ADS_CanisterEvent:readStream(streamId, connection)
    self.action = streamReadUIntN(streamId, ACTION_NUM_BITS)

    if self.action == ACTION.GRIP_REQUEST then
        self.vehicle = NetworkUtil.readNodeObject(streamId)

    elseif self.action == ACTION.RELEASE_REQUEST then
        self.handTool = NetworkUtil.readNodeObject(streamId)
        self.x, self.y, self.z, self.rotY = readPose(streamId)

    elseif self.action == ACTION.PARK_STATE then
        self.vehicle = NetworkUtil.readNodeObject(streamId)
        self.isParked = streamReadBool(streamId)
        self.x, self.y, self.z, self.rotY = readPose(streamId)

    elseif self.action == ACTION.FEEDBACK then
        self.feedback = streamReadUIntN(streamId, FEEDBACK_NUM_BITS)

    elseif self.action == ACTION.POUR_REQUEST or self.action == ACTION.PUMP_REQUEST then
        self.handTool = NetworkUtil.readNodeObject(streamId)
        self.isStart = streamReadBool(streamId)
        if self.isStart then
            self.vehicle = NetworkUtil.readNodeObject(streamId)
            local index = streamReadUIntN(streamId, 3)
            self.index = index > 0 and index or nil
        end

    elseif self.action == ACTION.INSTALL_REQUEST then
        self.handTool = NetworkUtil.readNodeObject(streamId)
        self.vehicle = NetworkUtil.readNodeObject(streamId)

    elseif self.action == ACTION.DISMANTLE_REQUEST or self.action == ACTION.DISMANTLE_POINT_REQUEST then
        self.vehicle = NetworkUtil.readNodeObject(streamId)
        self.consumableKey = streamReadString(streamId)

    elseif self.action == ACTION.DESTROY_REQUEST then
        self.handTool = NetworkUtil.readNodeObject(streamId)
    end

    self:run(connection)
end


function ADS_CanisterEvent:run(connection)
    if connection ~= nil and not connection:getIsServer() then
        -- Received on the server from a client: the sender is resolved from
        -- the connection, never trusted from the payload.
        local mission = g_currentMission
        local player = mission ~= nil and mission.connectionsToPlayer ~= nil and mission.connectionsToPlayer[connection] or nil
        local players = mission ~= nil and mission.playerSystem or nil
        if player == nil and players ~= nil and players.getPlayerByConnection ~= nil then
            player = players:getPlayerByConnection(connection)
        end
        if player == nil then
            return
        end

        if self.action == ACTION.GRIP_REQUEST then
            ADS_Canisters.gripServer(player, self.vehicle, connection)
        elseif self.action == ACTION.RELEASE_REQUEST then
            ADS_Canisters.releaseServer(player, self.handTool, self.x, self.y, self.z, self.rotY)
        elseif self.action == ACTION.PUMP_REQUEST then
            ADS_DrumPump.requestServer(player, self.handTool, self.vehicle, self.index, self.isStart)
        elseif self.action == ACTION.POUR_REQUEST then
            if self.handTool == nil or not ADS_Canisters.isCanisterHandTool(self.handTool)
                or self.handTool:getCarryingPlayer() ~= player then
                return
            end
            if self.isStart then
                ADS_Canisters.startPourServer(player, self.handTool, self.vehicle, connection, self.index)
            else
                ADS_Canisters.stopPourServer(self.handTool, nil)
            end
        elseif self.action == ACTION.INSTALL_REQUEST then
            if self.handTool == nil or not ADS_Canisters.isCanisterHandTool(self.handTool)
                or self.handTool:getCarryingPlayer() ~= player then
                return
            end
            ADS_Canisters.installServer(player, self.handTool, self.vehicle, connection)
        elseif self.action == ACTION.DISMANTLE_REQUEST or self.action == ACTION.DISMANTLE_POINT_REQUEST then
            ADS_ConsumablePack.dismantleToHandServer(player, self.vehicle, self.consumableKey, connection,
                self.action == ACTION.DISMANTLE_POINT_REQUEST)
        elseif self.action == ACTION.DESTROY_REQUEST then
            if self.handTool == nil or not ADS_Canisters.isCanisterHandTool(self.handTool)
                or self.handTool:getCarryingPlayer() ~= player then
                return
            end
            ADS_Canisters.destroyServer(player, self.handTool)
        end
        return
    end

    if self.action == ACTION.PARK_STATE then
        if self.vehicle ~= nil then
            ADS_Canisters.applyParkLocal(self.vehicle, self.isParked, self.x, self.y, self.z, self.rotY)
        end
    elseif self.action == ACTION.FEEDBACK then
        ADS_Canisters.showFeedback(self.feedback)
    end
end


function ADS_CanisterEvent.sendGripRequest(vehicle)
    if g_client == nil then
        return
    end

    local event = ADS_CanisterEvent.new(ACTION.GRIP_REQUEST)
    event.vehicle = vehicle
    g_client:getServerConnection():sendEvent(event)
end


function ADS_CanisterEvent.sendReleaseRequest(handTool, x, y, z, rotY)
    if g_client == nil then
        return
    end

    local event = ADS_CanisterEvent.new(ACTION.RELEASE_REQUEST)
    event.handTool = handTool
    event.x, event.y, event.z, event.rotY = x, y, z, rotY
    g_client:getServerConnection():sendEvent(event)
end


function ADS_CanisterEvent.sendPumpRequest(handTool, pallet, index, isStart)
    if g_client == nil then return end
    local event = ADS_CanisterEvent.new(ACTION.PUMP_REQUEST)
    event.handTool, event.vehicle, event.index, event.isStart = handTool, pallet, index, isStart
    g_client:getServerConnection():sendEvent(event)
end

function ADS_CanisterEvent.sendPourRequest(handTool, vehicle, isStart, drumIndex)
    if g_client == nil then
        return
    end

    local event = ADS_CanisterEvent.new(ACTION.POUR_REQUEST)
    event.handTool = handTool
    event.vehicle = vehicle
    event.index = drumIndex
    event.isStart = isStart
    g_client:getServerConnection():sendEvent(event)
end


function ADS_CanisterEvent.broadcastParkState(vehicle, isParked, x, y, z, rotY)
    if g_server == nil then
        return
    end

    local event = ADS_CanisterEvent.new(ACTION.PARK_STATE)
    event.vehicle = vehicle
    event.isParked = isParked
    event.x, event.y, event.z, event.rotY = x, y, z, rotY
    g_server:broadcastEvent(event, false)
end


function ADS_CanisterEvent.sendInstallRequest(handTool, vehicle)
    if g_client == nil then
        return
    end

    local event = ADS_CanisterEvent.new(ACTION.INSTALL_REQUEST)
    event.handTool = handTool
    event.vehicle = vehicle
    g_client:getServerConnection():sendEvent(event)
end


function ADS_CanisterEvent.sendDismantleRequest(vehicle, consumableKey, atPoint)
    if g_client == nil then
        return
    end

    local event = ADS_CanisterEvent.new(atPoint and ACTION.DISMANTLE_POINT_REQUEST or ACTION.DISMANTLE_REQUEST)
    event.vehicle = vehicle
    event.consumableKey = consumableKey
    g_client:getServerConnection():sendEvent(event)
end


function ADS_CanisterEvent.sendDestroyRequest(handTool)
    if g_client == nil then
        return
    end

    local event = ADS_CanisterEvent.new(ACTION.DESTROY_REQUEST)
    event.handTool = handTool
    g_client:getServerConnection():sendEvent(event)
end


function ADS_CanisterEvent.sendFeedback(connection, feedback)
    if connection == nil then
        return
    end

    local event = ADS_CanisterEvent.new(ACTION.FEEDBACK)
    event.feedback = feedback
    connection:sendEvent(event)
end

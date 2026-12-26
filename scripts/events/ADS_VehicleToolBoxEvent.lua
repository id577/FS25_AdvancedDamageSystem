-- Vehicle tool box (ADS_VehicleToolBox).
-- Client -> server: REQUEST (vehicle, action: 0 = put the held item in, n = take slot n;
-- the selected item on take or the bare-hand item just released on store,
-- if any; the compartment the client chose, 0 for none).
-- Server -> clients: STATE (slot item ids of one or more vehicles; broadcast on
-- every change and sent to a joining client), SLOT_CHANGED (same snapshot
-- for a refused take, only to the requester), PICKUP (owner takes the parts
-- box placed in front of them into the bare hands), FEEDBACK (refusal text).
ADS_VehicleToolBoxEvent = ADS_VehicleToolBoxEvent or {}
local M = ADS_VehicleToolBoxEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_VehicleToolBoxEvent")

M.TYPE = { REQUEST = 1, STATE = 2, PICKUP = 3, FEEDBACK = 4, SLOT_CHANGED = 5 }
local TYPE_BITS = 3

function M.emptyNew()
    return Event.new(eventMt)
end

local function new(eventType)
    local event = M.emptyNew()
    event.eventType = eventType
    return event
end

function M:writeStream(streamId, connection)
    streamWriteUIntN(streamId, self.eventType, TYPE_BITS)
    if self.eventType == M.TYPE.REQUEST then
        NetworkUtil.writeNodeObject(streamId, self.vehicle)
        streamWriteUInt8(streamId, self.action)
        if streamWriteBool(streamId, self.item ~= nil) then
            NetworkUtil.writeNodeObject(streamId, self.item)
        end
        streamWriteUInt8(streamId, self.compartment or 0)
    elseif self.eventType == M.TYPE.STATE or self.eventType == M.TYPE.SLOT_CHANGED then
        streamWriteUInt16(streamId, #self.states)
        for _, state in ipairs(self.states) do
            NetworkUtil.writeNodeObjectId(streamId, state.vehicleId)
            streamWriteUInt8(streamId, state.count)
            for slot = 1, state.count do
                local id = state.ids[slot] or 0
                if streamWriteBool(streamId, id ~= 0) then
                    NetworkUtil.writeNodeObjectId(streamId, id)
                end
            end
        end
    elseif self.eventType == M.TYPE.PICKUP then
        NetworkUtil.writeNodeObject(streamId, self.item)
    elseif self.eventType == M.TYPE.FEEDBACK then
        streamWriteUInt8(streamId, self.code)
    end
end

function M:readStream(streamId, connection)
    self.eventType = streamReadUIntN(streamId, TYPE_BITS)
    if self.eventType == M.TYPE.REQUEST then
        self.vehicle = NetworkUtil.readNodeObject(streamId)
        self.action = streamReadUInt8(streamId)
        if streamReadBool(streamId) then
            self.item = NetworkUtil.readNodeObject(streamId)
        end
        self.compartment = streamReadUInt8(streamId)
    elseif self.eventType == M.TYPE.STATE or self.eventType == M.TYPE.SLOT_CHANGED then
        self.states = {}
        local numStates = streamReadUInt16(streamId)
        for _ = 1, numStates do
            local state = { vehicleId = NetworkUtil.readNodeObjectId(streamId), ids = {} }
            state.count = streamReadUInt8(streamId)
            for slot = 1, state.count do
                state.ids[slot] = streamReadBool(streamId) and NetworkUtil.readNodeObjectId(streamId) or 0
            end
            table.insert(self.states, state)
        end
    elseif self.eventType == M.TYPE.PICKUP then
        self.item = NetworkUtil.readNodeObject(streamId)
    elseif self.eventType == M.TYPE.FEEDBACK then
        self.code = streamReadUInt8(streamId)
    end
    self:run(connection)
end

function M:run(connection)
    if self.eventType == M.TYPE.REQUEST then
        if not connection:getIsServer() and self.vehicle ~= nil and self.vehicle:getIsSynchronized() then
            local player = g_currentMission.connectionsToPlayer[connection]
            ADS_VehicleToolBox.requestServer(self.vehicle, player, self.action, connection, self.item, self.compartment)
        end
    elseif self.eventType == M.TYPE.STATE or self.eventType == M.TYPE.SLOT_CHANGED then
        if not connection:getIsServer() then return end
        for _, state in ipairs(self.states or {}) do
            ADS_VehicleToolBox.applyNetworkState(state.vehicleId, state.count, state.ids)
            if self.eventType == M.TYPE.SLOT_CHANGED then
                ADS_VehicleToolBox.onSlotChanged(NetworkUtil.getObject(state.vehicleId))
            end
        end
    elseif self.eventType == M.TYPE.PICKUP then
        ADS_VehicleToolBox.pickUpLocal(self.item)
    elseif self.eventType == M.TYPE.FEEDBACK then
        ADS_VehicleToolBox.showFeedback(self.code)
    end
end

function M.sendRequest(vehicle, action, item, compartment)
    local event = new(M.TYPE.REQUEST)
    event.vehicle, event.action, event.item, event.compartment = vehicle, action, item, compartment or 0
    g_client:getServerConnection():sendEvent(event)
end

local function buildState(vehicle)
    local count, ids = ADS_VehicleToolBox.getNetworkState(vehicle)
    return { vehicleId = NetworkUtil.getObjectId(vehicle), count = count, ids = ids }
end

function M.broadcastState(vehicle)
    if g_server == nil or vehicle == nil or vehicle.isDeleted then return end
    local event = new(M.TYPE.STATE)
    event.states = { buildState(vehicle) }
    g_server:broadcastEvent(event, false)
end

function M.sendSlotChanged(connection, vehicle)
    local event = new(M.TYPE.SLOT_CHANGED)
    event.states = {buildState(vehicle)}
    connection:sendEvent(event)
end

function M.sendStates(connection, vehicles)
    local event = new(M.TYPE.STATE)
    event.states = {}
    for _, vehicle in ipairs(vehicles) do
        table.insert(event.states, buildState(vehicle))
    end
    connection:sendEvent(event)
end

function M.sendPickUp(connection, item)
    local event = new(M.TYPE.PICKUP)
    event.item = item
    connection:sendEvent(event)
end

function M.sendFeedback(connection, code)
    local event = new(M.TYPE.FEEDBACK)
    event.code = code
    connection:sendEvent(event)
end

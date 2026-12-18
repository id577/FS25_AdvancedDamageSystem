-- The driver requests preheating. Only the server starts the cycle and
-- publishes heating, ready and cutoff transitions for either starting aid.
-- Joining clients read the same phase from the initial electrical stream.
ADS_GlowPlugEvent = {}
local M = ADS_GlowPlugEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_GlowPlugEvent")

function M.emptyNew()
    return Event.new(eventMt)
end

function M:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    if not connection:getIsServer() then
        streamWriteBool(streamId, self.active)
        if self.active then streamWriteBool(streamId, self.ready) end
    end
end

function M:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    if connection:getIsServer() then
        self.active = streamReadBool(streamId)
        self.ready = self.active and streamReadBool(streamId)
    end
    self:run(connection)
end

function M:run(connection)
    local vehicle = self.vehicle
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or not vehicle:getIsSynchronized() then return end

    if connection:getIsServer() then
        spec.glowPlugActive = self.active
        spec.glowPlugReady = self.ready
        return
    end

    local enterable = vehicle.spec_enterable
    local users = g_currentMission ~= nil and g_currentMission.userManager or nil
    if not vehicle.isServer or enterable == nil or not vehicle:getIsControlled() or users == nil then return end

    -- Attachable may forward its network owner to the towing vehicle. Check
    -- the occupant of this cab so controlling the root never grants access here.
    local userId = users:getUserIdByConnection(connection)
    if userId ~= nil and enterable.controllerUserId == userId then
        ADS_GlowPlugs.start(vehicle)
    end
end

function M.request(vehicle)
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil
        or vehicle.getIsEnteredForInput == nil or not vehicle:getIsEnteredForInput() then
        return false
    end

    if g_server ~= nil then
        return ADS_GlowPlugs.start(vehicle)
    end
    if g_client == nil then return false end

    local event = M.emptyNew()
    event.vehicle = vehicle
    g_client:getServerConnection():sendEvent(event)
    return true
end

function M.sync(vehicle)
    if g_server == nil or not vehicle.isServer then return end

    local event = M.emptyNew()
    event.vehicle = vehicle
    event.active = vehicle.spec_AdvancedDamageSystem.glowPlugActive == true
    event.ready = vehicle.spec_AdvancedDamageSystem.glowPlugReady == true
    g_server:broadcastEvent(event, false, nil, vehicle)
end

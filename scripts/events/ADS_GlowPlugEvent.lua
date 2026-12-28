-- The driver requests preheating. Only the server starts the cycle and
-- publishes heating, ready and cutoff transitions for either starting aid.
-- Joining clients read the same phase from the initial electrical stream.
-- A refusal goes only to the requesting driver and never changes the phase.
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

    if ADS_Utils.connectionDrivesVehicle(connection, vehicle) then
        local started, warning = ADS_GlowPlugs.start(vehicle)
        if not started and warning ~= nil then
            local reply = ADS_GlowPlugRefusalEvent.emptyNew()
            reply.vehicle, reply.warning = vehicle, warning
            connection:sendEvent(reply)
        end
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

-- ==========================================================
--                     PREHEAT REFUSAL
-- ==========================================================

ADS_GlowPlugRefusalEvent = {}
local M = ADS_GlowPlugRefusalEvent
local refusalMt = Class(M, Event)
InitEventClass(M, "ADS_GlowPlugRefusalEvent")

function M.emptyNew()
    return Event.new(refusalMt)
end

function M:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteString(streamId, self.warning)
end

function M:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.warning = streamReadString(streamId)
    self:run(connection)
end

function M:run(connection)
    if not connection:getIsServer() or ADS_Utils.isHeadlessServer() then return end
    local vehicle = self.vehicle
    if vehicle ~= nil and vehicle:getIsSynchronized() and vehicle:getIsEnteredForInput()
        and not ADS_GlowPlugs.isActive(vehicle) then
        g_currentMission:showBlinkingWarning(g_i18n:getText(self.warning), 2500)
    end
end

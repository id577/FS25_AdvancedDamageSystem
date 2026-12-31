-- The driver requests preheating. Only the server starts the cycle and
-- publishes heating, ready and cutoff transitions for either starting aid.
-- Joining clients read the same phase from the initial electrical stream.
-- A refusal goes only to the requesting driver and never changes the phase.
-- A cycle that loses power uses the same private warning after cutoff.
ADS_GlowPlugEvent = {}
local M = ADS_GlowPlugEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_GlowPlugEvent")

function M.emptyNew()
    return Event.new(eventMt)
end

local function showWarning(warning)
    local duration = warning == "ads_preheat_insufficient_power" and 3500 or 2500
    g_currentMission:showBlinkingWarning(g_i18n:getText(warning), duration)
end

local function sendWarning(connection, vehicle, warning)
    local reply = ADS_GlowPlugRefusalEvent.emptyNew()
    reply.vehicle, reply.warning = vehicle, warning
    connection:sendEvent(reply)
end

-- A different driver may be in the cab by the time the heater switches off.
function M.warnDriver(vehicle, warning)
    if ADS_Utils.isLocalVehicleDriver(vehicle) then
        showWarning(warning)
        return
    end
    if not g_server or not g_currentMission.connectionsToPlayer then return end
    for connection in pairs(g_currentMission.connectionsToPlayer) do
        if ADS_Utils.connectionDrivesVehicle(connection, vehicle) then
            sendWarning(connection, vehicle, warning)
            return
        end
    end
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
            sendWarning(connection, vehicle, warning)
        end
    end
end

function M.request(vehicle)
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil
        or vehicle.getIsEnteredForInput == nil or not vehicle:getIsEnteredForInput() then
        return false
    end

    if g_server ~= nil then
        local started, warning = ADS_GlowPlugs.start(vehicle)
        if not started and warning then M.warnDriver(vehicle, warning) end
        return started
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
        showWarning(self.warning)
    end
end

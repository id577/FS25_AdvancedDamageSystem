-- Remote button edges are valid only while the sender drives this cab.
-- Hosts already apply the input locally and never loop it back.
-- A refused start can reach the server only as a button edge.
ADS_StartButtonEvent = {}
local ADS_StartButtonEvent_mt = Class(ADS_StartButtonEvent, Event)

InitEventClass(ADS_StartButtonEvent, "ADS_StartButtonEvent")


function ADS_StartButtonEvent.emptyNew()
    return Event.new(ADS_StartButtonEvent_mt)
end


function ADS_StartButtonEvent.new(vehicle, isDown, isHeld, isUp)
    local self = ADS_StartButtonEvent.emptyNew()
    self.vehicle = vehicle
    self.isDown = isDown == true
    self.isHeld = isHeld == true
    self.isUp = isUp == true
    return self
end


function ADS_StartButtonEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteBool(streamId, self.isDown)
    streamWriteBool(streamId, self.isHeld)
    streamWriteBool(streamId, self.isUp)
end


function ADS_StartButtonEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.isDown = streamReadBool(streamId)
    self.isHeld = streamReadBool(streamId)
    self.isUp = streamReadBool(streamId)
    self:run(connection)
end


function ADS_StartButtonEvent:run(connection)
    local vehicle = self.vehicle
    if not ADS_Utils.connectionDrivesVehicle(connection, vehicle) or not vehicle:getIsSynchronized() then
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    if (self.isDown or self.isHeld) and AdvancedDamageSystem.flushInactiveSimulation ~= nil then
        AdvancedDamageSystem.flushInactiveSimulation(vehicle)
    end
    local pressed = self.isHeld and not spec.startButtonHeld
    spec.startButtonDown = self.isDown
    spec.startButtonHeld = self.isHeld
    spec.startButtonUp = self.isUp
    if pressed and ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.onDepletedStarterInput ~= nil then
        ADS_VehiclePerformance.onDepletedStarterInput(vehicle)
    end
    if not self.isHeld and ADS_VehiclePerformance ~= nil
            and ADS_VehiclePerformance.resetStarterAttempt ~= nil then
        -- The driver already stopped locally. An echo could cancel a rapid retry.
        ADS_VehiclePerformance.resetStarterAttempt(vehicle, connection)
    end
end


function ADS_StartButtonEvent.send(vehicle, isDown, isHeld, isUp)
    if not vehicle.isServer and g_client ~= nil then
        g_client:getServerConnection():sendEvent(ADS_StartButtonEvent.new(vehicle, isDown, isHeld, isUp))
    end
end


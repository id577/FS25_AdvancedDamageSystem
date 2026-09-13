-- ADS_VehicleChangeStatusEvent
-- Announces ADS state transitions and refreshes client presentation state.

ADS_VehicleChangeStatusEvent = {}
local ADS_VehicleChangeStatusEvent_mt = Class(ADS_VehicleChangeStatusEvent, Event)
MessageType.ADS_VEHICLE_CHANGE_STATUS = nextMessageTypeId()

InitEventClass(ADS_VehicleChangeStatusEvent, "ADS_VehicleChangeStatusEvent")


local function isValidVehicle(vehicle)
    return vehicle ~= nil
        and vehicle:getIsSynchronized()
        and vehicle.spec_AdvancedDamageSystem ~= nil
end


local function canRelay(connection, vehicle)
    if connection == nil or connection:getIsServer() or not isValidVehicle(vehicle) then
        return false
    end

    local userId = g_currentMission.userManager:getUserIdByConnection(connection)
    local farm = g_farmManager:getFarmByUserId(userId)
    return farm ~= nil and farm.farmId == vehicle:getOwnerFarmId()
end


local function notifyOwner(vehicle, text)
    if text == nil or text == "" or g_currentMission == nil
        or g_currentMission:getFarmId() ~= vehicle.ownerFarmId then
        return
    end

    if g_currentMission.hud ~= nil then
        g_currentMission.hud:addSideNotification({ 1, 1, 1, 1 }, text)
    end
    if ADS_Audio ~= nil then
        ADS_Audio.play2D("ui.maintenance.completed")
    end
end


function ADS_VehicleChangeStatusEvent.emptyNew()
    return Event.new(ADS_VehicleChangeStatusEvent_mt)
end


function ADS_VehicleChangeStatusEvent.new(vehicle, notificationText)
    local self = ADS_VehicleChangeStatusEvent.emptyNew()
    self.vehicle = vehicle
    self.notificationText = notificationText or ""
    return self
end


function ADS_VehicleChangeStatusEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteString(streamId, self.notificationText or "")
end


function ADS_VehicleChangeStatusEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.notificationText = streamReadString(streamId)
    self:run(connection)
end


function ADS_VehicleChangeStatusEvent:run(connection)
    if connection == nil then
        return
    end

    if connection:getIsServer() then
        if not isValidVehicle(self.vehicle) then
            return
        end
        self.vehicle:reconcileEffectLifecycle()
        notifyOwner(self.vehicle, self.notificationText)
        g_messageCenter:publish(MessageType.ADS_VEHICLE_CHANGE_STATUS, self.vehicle)
        return
    end

    if canRelay(connection, self.vehicle) then
        g_server:broadcastEvent(
            ADS_VehicleChangeStatusEvent.new(self.vehicle, self.notificationText),
            nil,
            connection,
            self.vehicle
        )
    end
end


function ADS_VehicleChangeStatusEvent.send(vehicle, notificationText)
    if g_server ~= nil then
        g_server:broadcastEvent(ADS_VehicleChangeStatusEvent.new(vehicle, notificationText or ""), nil, nil, vehicle)
    end
end

ADS_WorkOrderCancelEvent = {}
local ADS_WorkOrderCancelEvent_mt = Class(ADS_WorkOrderCancelEvent, Event)

InitEventClass(ADS_WorkOrderCancelEvent, "ADS_WorkOrderCancelEvent")

function ADS_WorkOrderCancelEvent.emptyNew()
    return Event.new(ADS_WorkOrderCancelEvent_mt)
end

function ADS_WorkOrderCancelEvent.new(vehicle)
    local self = ADS_WorkOrderCancelEvent.emptyNew()
    self.vehicle = vehicle
    return self
end

function ADS_WorkOrderCancelEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
end

function ADS_WorkOrderCancelEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self:run(connection)
end

local function canManageVehicle(connection, vehicle)
    if connection:getIsServer() or vehicle == nil or not vehicle:getIsSynchronized()
        or vehicle.spec_AdvancedDamageSystem == nil then
        return false
    end
    local userId = g_currentMission.userManager:getUserIdByConnection(connection)
    local farm = g_farmManager:getFarmByUserId(userId)
    -- The farm the order serves: the owner, or the customer of an inspection
    -- of a listed UEY vehicle (the yard itself is the spectator farm).
    return farm ~= nil and farm.farmId ~= FarmManager.SPECTATOR_FARM_ID
        and farm.farmId == ADS_Workshop.getServiceFarmId(vehicle, vehicle.spec_AdvancedDamageSystem.workOrder)
end

function ADS_WorkOrderCancelEvent:run(connection)
    if canManageVehicle(connection, self.vehicle) then
        local success, result = self.vehicle:cancelWorkOrder()
        connection:sendEvent(ADS_WorkOrderResultEvent.new(
            success,
            success and "" or tostring(result or "workOrderFailed")
        ))
    end
end

function ADS_WorkOrderCancelEvent.send(vehicle)
    if g_client ~= nil then
        g_client:getServerConnection():sendEvent(ADS_WorkOrderCancelEvent.new(vehicle))
    end
end

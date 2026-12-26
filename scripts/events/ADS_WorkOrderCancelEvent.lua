-- Client cancellation targets one order on one vehicle, even if a replacement
-- starts while the confirmation is open or the request is in flight.
ADS_WorkOrderCancelEvent = {}
local ADS_WorkOrderCancelEvent_mt = Class(ADS_WorkOrderCancelEvent, Event)

InitEventClass(ADS_WorkOrderCancelEvent, "ADS_WorkOrderCancelEvent")

function ADS_WorkOrderCancelEvent.emptyNew()
    return Event.new(ADS_WorkOrderCancelEvent_mt)
end

function ADS_WorkOrderCancelEvent.new(vehicle, workOrderId)
    local self = ADS_WorkOrderCancelEvent.emptyNew()
    self.vehicle = vehicle
    self.workOrderId = workOrderId or 0
    return self
end

function ADS_WorkOrderCancelEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteInt32(streamId, self.workOrderId)
end

function ADS_WorkOrderCancelEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.workOrderId = streamReadInt32(streamId)
    self:run(connection)
end

local function canManageVehicle(connection, vehicle)
    if connection:getIsServer() or vehicle == nil or not vehicle:getIsSynchronized()
        or ADS_Maintenance.getVehicleSpec(vehicle) == nil then
        return false
    end
    local userId = g_currentMission.userManager:getUserIdByConnection(connection)
    local farm = g_farmManager:getFarmByUserId(userId)
    -- The farm the order serves: the owner, or the customer of an inspection
    -- of a listed UEY vehicle (the yard itself is the spectator farm).
    local order = ADS_Maintenance.getVehicleSpec(vehicle).workOrder
    return farm ~= nil and farm.farmId ~= FarmManager.SPECTATOR_FARM_ID
        and (farm.farmId == ADS_Workshop.getServiceFarmId(vehicle, order)
            or (order ~= nil and order.mechanicFarmId == farm.farmId
                and ADS_Workshop.hasServicePartner(vehicle, farm.farmId)))
end

function ADS_WorkOrderCancelEvent:run(connection)
    if canManageVehicle(connection, self.vehicle) then
        local success, result = self.vehicle:cancelWorkOrder(self.workOrderId)
        if not success and result == "workOrderNotCancellable" then
            -- The displayed order may have ended or been replaced.
            ADS_Maintenance.raiseDirty(self.vehicle)
        end
        connection:sendEvent(ADS_WorkOrderResultEvent.new(
            success,
            success and "" or tostring(result or "workOrderFailed")
        ))
    elseif not connection:getIsServer() then
        connection:sendEvent(ADS_WorkOrderResultEvent.new(false, "permissionDenied"))
    end
end

function ADS_WorkOrderCancelEvent.send(vehicle, workOrderId)
    if g_client ~= nil then
        g_client:getServerConnection():sendEvent(ADS_WorkOrderCancelEvent.new(vehicle, workOrderId))
    end
end

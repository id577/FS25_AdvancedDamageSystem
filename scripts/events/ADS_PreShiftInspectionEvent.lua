-- Client -> server: a finished pre-shift point, or an empty point ID for
-- the hidden-marker sweep. Implements submit their date after a completed inspection.
-- Only the server measures and stores observations.

ADS_PreShiftInspectionEvent = {IMPLEMENT_REPORT = "implementReport"}
local ADS_PreShiftInspectionEvent_mt = Class(ADS_PreShiftInspectionEvent, Event)
InitEventClass(ADS_PreShiftInspectionEvent, "ADS_PreShiftInspectionEvent")

-- Same position-lag allowance as the impact-wrench zone request.
local DISTANCE_TOLERANCE = 1

function ADS_PreShiftInspectionEvent.emptyNew()
    return Event.new(ADS_PreShiftInspectionEvent_mt)
end

function ADS_PreShiftInspectionEvent.new(vehicle, pointId)
    local self = ADS_PreShiftInspectionEvent.emptyNew()
    self.vehicle, self.pointId = vehicle, pointId
    return self
end

function ADS_PreShiftInspectionEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteString(streamId, self.pointId)
end

function ADS_PreShiftInspectionEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.pointId = streamReadString(streamId)
    self:run(connection)
end

local function apply(vehicle, pointId, player, farmId)
    if vehicle == nil or vehicle.isDeleted or not vehicle.isServer or vehicle.rootNode == nil
        or vehicle.rootNode == 0 or not vehicle:getIsSynchronized()
        or player == nil or player.isDeleted or player.rootNode == nil or player.rootNode == 0
        or farmId == nil or farmId == FarmManager.SPECTATOR_FARM_ID
        or type(pointId) ~= "string" or #pointId > 96 then return false end

    local implement = pointId == ADS_PreShiftInspectionEvent.IMPLEMENT_REPORT
    if implement then
        if vehicle.spec_AdvancedDamageSystem ~= nil or ADS_ImplementState == nil
            or not ADS_ImplementState.isSupportedTillageImplement(vehicle)
            or not ADS_ServicePoints.canOpenVehicleMenu(vehicle, player) then return false end
    elseif vehicle.spec_AdvancedDamageSystem == nil or not ADS_ServicePoints.canInspect(vehicle, player) then
        return false
    end
    if (player.getIsInVehicle ~= nil and player:getIsInVehicle())
        or (player.getHeldHandTool ~= nil and player:getHeldHandTool() ~= nil)
        or (player.getAreHandsHoldingObject ~= nil and player:getAreHandsHoldingObject())
        or (vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted())
        or (vehicle.getCurrentStatus ~= nil and vehicle:getCurrentStatus() ~= AdvancedDamageSystem.STATUS.READY) then
        return false
    end

    local x, y, z = getWorldTranslation(player.rootNode)
    local distance = ADS_Utils.getDistanceToVehicleBounds(vehicle, x, y, z)
    if distance == nil or distance > ADS_Config.SERVICE_POINTS.INSPECTION_USE_DISTANCE + DISTANCE_TOLERANCE then
        return false
    end
    if implement then return ADS_Maintenance.recordImplementPreShiftInspection(vehicle) end
    return ADS_Maintenance.recordPreShiftInspection(vehicle, pointId)
end

function ADS_PreShiftInspectionEvent:run(connection)
    if g_server == nil or connection == nil or connection:getIsServer() then return end
    local mission = g_currentMission
    local userId = mission.userManager:getUserIdByConnection(connection)
    local farm = userId ~= nil and g_farmManager:getFarmByUserId(userId) or nil
    local player = mission.connectionsToPlayer ~= nil and mission.connectionsToPlayer[connection] or nil
    return apply(self.vehicle, self.pointId, player, farm ~= nil and farm.farmId or nil)
end

function ADS_PreShiftInspectionEvent.send(vehicle, pointId)
    if g_server ~= nil then
        return apply(vehicle, pointId, g_localPlayer, g_currentMission:getFarmId())
    end
    if g_client ~= nil then
        g_client:getServerConnection():sendEvent(ADS_PreShiftInspectionEvent.new(vehicle, pointId))
        return true
    end
    return false
end

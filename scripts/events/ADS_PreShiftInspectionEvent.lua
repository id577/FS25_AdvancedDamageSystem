-- Client -> server: a finished pre-shift point, or an empty point ID for
-- the hidden-marker sweep. Implements submit individual observations as well
-- as IMPLEMENT_REPORT on a completed inspection. A working header or a
-- mounted loader sends its own point identity under the carrier's rules.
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

    local implementReport = pointId == ADS_PreShiftInspectionEvent.IMPLEMENT_REPORT
    local inspectionVehicle = vehicle
    if pointId == "implementJointLubrication" and ADS_ImplementState ~= nil
        and ADS_ImplementState.isMountedFrontLoader(vehicle) then
        local tractor = vehicle.getAttacherVehicle ~= nil and vehicle:getAttacherVehicle() or nil
        if tractor == nil or ADS_ImplementState.getAttachedFrontLoader(tractor) ~= vehicle
            or not tractor:getIsSynchronized() then return false end
        inspectionVehicle = tractor
    end
    local combine = ADS_Headers ~= nil and ADS_Headers.getCombine(vehicle) or nil
    if combine ~= nil then
        if pointId == "" or implementReport or not combine:getIsSynchronized()
            or ADS_Maintenance.getWorkshopHeader(combine) ~= vehicle
            or not ADS_ServicePoints.canInspect(vehicle, player) then return false end
        inspectionVehicle = combine
    end
    local isSupportedImplement = vehicle.spec_AdvancedDamageSystem == nil
        and ADS_ImplementState ~= nil and ADS_ImplementState.isStandaloneServiceImplement(vehicle)
    if implementReport then
        if not isSupportedImplement or not ADS_ServicePoints.canOpenVehicleMenu(vehicle, player) then
            return false
        end
    elseif inspectionVehicle.spec_AdvancedDamageSystem ~= nil then
        if not ADS_ServicePoints.canInspect(inspectionVehicle, player) then
            return false
        end
    elseif isSupportedImplement and pointId ~= "" then
        if not ADS_ServicePoints.canInspect(vehicle, player) then
            return false
        end
    else
        return false
    end
    if (player.getIsInVehicle ~= nil and player:getIsInVehicle())
        or (player.getHeldHandTool ~= nil and player:getHeldHandTool() ~= nil)
        or (player.getAreHandsHoldingObject ~= nil and player:getAreHandsHoldingObject())
        or (inspectionVehicle.getIsMotorStarted ~= nil and inspectionVehicle:getIsMotorStarted())
        or (inspectionVehicle.getCurrentStatus ~= nil
            and inspectionVehicle:getCurrentStatus() ~= AdvancedDamageSystem.STATUS.READY) then
        return false
    end

    local x, y, z = getWorldTranslation(player.rootNode)
    local distance = ADS_Utils.getDistanceToVehicleBounds(vehicle, x, y, z)
    local maxDistance = ADS_Config.SERVICE_POINTS.INSPECTION_USE_DISTANCE + DISTANCE_TOLERANCE
    if (distance == nil or distance > maxDistance) and combine ~= nil then
        distance = ADS_Utils.getDistanceToVehicleBounds(combine, x, y, z)
    end
    if distance == nil or distance > maxDistance then return false end
    if implementReport then
        local recordedKnowledge = ADS_Maintenance.recordPreShiftInspection(vehicle, "")
        local recordedDate = ADS_Maintenance.recordImplementPreShiftInspection(vehicle)
        return recordedDate or recordedKnowledge
    end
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

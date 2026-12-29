-- ADS_InspectionZoneEvent
-- Client -> server: the player finished (or stopped) the impact wrench scan of
-- an inspection zone (ADS_Maintenance, FIELD ZONE INSPECTION). count: how many
-- of the zone's components, in reveal order, the scan finished. The server
-- checks the farm, the wrench in the player's hands and the distance, then
-- records each finished node. The knowledge stream synchronizes partial
-- results; only the completed sweep uses ADS_LogEntrySyncEvent.
-- The event always identifies the scanned object. For a mounted loader the
-- server resolves the same-farm carrier again for access and working distance.
-- The farm validated on the server also supplies the workshop equipment.

ADS_InspectionZoneEvent = {}
local ADS_InspectionZoneEvent_mt = Class(ADS_InspectionZoneEvent, Event)

InitEventClass(ADS_InspectionZoneEvent, "ADS_InspectionZoneEvent")

-- Metres beyond the work zone the server tolerates for a player position that
-- lags behind the client.
local DISTANCE_TOLERANCE = 1

function ADS_InspectionZoneEvent.emptyNew()
    return Event.new(ADS_InspectionZoneEvent_mt)
end

function ADS_InspectionZoneEvent.new(vehicle, zoneId, inspectionLevel, count)
    local self = ADS_InspectionZoneEvent.emptyNew()
    self.vehicle = vehicle
    self.zoneId = tostring(zoneId or "")
    self.inspectionLevel = math.floor(tonumber(inspectionLevel) or 0)
    self.count = math.floor(tonumber(count) or 0)
    return self
end

function ADS_InspectionZoneEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteString(streamId, self.zoneId)
    streamWriteUInt8(streamId, math.clamp(self.inspectionLevel, 0, 255))
    streamWriteUInt8(streamId, math.clamp(self.count, 0, 255))
end

function ADS_InspectionZoneEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.zoneId = streamReadString(streamId)
    self.inspectionLevel = streamReadUInt8(streamId)
    self.count = streamReadUInt8(streamId)
    self:run(connection)
end

-- The requesting farm may inspect the vehicle: its owner, a service partner,
-- or any farm the yard lets inspect a listed UEY vehicle.
local function isFarmAllowed(vehicle, farmId)
    if farmId == nil or farmId == FarmManager.SPECTATOR_FARM_ID then
        return false
    end
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then
        return ADS_UsedVehicles.canFarmOrderInspection(vehicle, farmId)
    end
    return vehicle:getOwnerFarmId() == farmId or ADS_Workshop.hasServicePartner(vehicle, farmId)
end

local function isPlayerAtVehicle(player, vehicle)
    if player == nil or player.rootNode == nil or player.rootNode == 0
        or (player.getIsInVehicle ~= nil and player:getIsInVehicle())
        or player.getHeldHandTool == nil
        or not ADS_PlayerWorkshop.isImpactWrench(player:getHeldHandTool()) then
        return false
    end
    local x, y, z = getWorldTranslation(player.rootNode)
    local distance = ADS_Utils.getDistanceToVehicleBounds(vehicle, x, y, z)
    return distance ~= nil and distance <= ADS_PlayerWorkshop.getWorkZone() + DISTANCE_TOLERANCE
end

function ADS_InspectionZoneEvent:run(connection)
    if connection == nil or connection:getIsServer() then
        return
    end
    local vehicle = self.vehicle
    if vehicle == nil or vehicle.isDeleted or not vehicle:getIsSynchronized()
        or ADS_Maintenance.getVehicleSpec(vehicle) == nil then
        return
    end
    local mission = g_currentMission
    local userId = mission.userManager:getUserIdByConnection(connection)
    local farm = userId ~= nil and g_farmManager:getFarmByUserId(userId) or nil
    local farmId = farm ~= nil and farm.farmId or nil
    local players = mission.connectionsToPlayer
    local player = players ~= nil and players[connection] or nil
    local host = ADS_Maintenance.getInspectionZoneHost(vehicle)
    if host == nil or not isFarmAllowed(host, farmId)
        or not isPlayerAtVehicle(player, host) then
        return
    end
    ADS_Maintenance.applyInspectionZone(vehicle, self.zoneId, self.inspectionLevel, self.count, farmId)
end

--- Records a zone scan: directly on the server, as a request from a client.
function ADS_InspectionZoneEvent.send(vehicle, zoneId, inspectionLevel, count)
    if vehicle == nil or zoneId == nil then
        return false
    end
    if g_server ~= nil then
        local farmId = g_currentMission:getFarmId()
        return ADS_Maintenance.applyInspectionZone(vehicle, zoneId, inspectionLevel, count, farmId) ~= nil
    end
    if g_client ~= nil then
        g_client:getServerConnection():sendEvent(
            ADS_InspectionZoneEvent.new(vehicle, zoneId, inspectionLevel, count))
        return true
    end
    return false
end

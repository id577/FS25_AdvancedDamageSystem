-- ADS_VehicleExclusionEvent
-- Server-to-client event for synchronising the player-controlled ADS exclusion flag.
-- When ADS resumes, send the history and pedal limit omitted for players
-- who joined during exclusion. The other fields use the normal dirty groups.
-- ADS_VehicleExclusionRequestEvent
-- Client-to-server request from the fleet menu to exclude a vehicle from ADS or
-- include it again. The rules below are shared by the menu buttons and the server.

ADS_VehicleExclusionEvent = {}
local ADS_VehicleExclusionEvent_mt = Class(ADS_VehicleExclusionEvent, Event)

InitEventClass(ADS_VehicleExclusionEvent, "ADS_VehicleExclusionEvent")


function ADS_VehicleExclusionEvent.emptyNew()
    return Event.new(ADS_VehicleExclusionEvent_mt)
end


function ADS_VehicleExclusionEvent.new(vehicle, isExcludedByPlayer)
    local self = ADS_VehicleExclusionEvent.emptyNew()
    self.vehicle = vehicle
    self.isExcludedByPlayer = isExcludedByPlayer == true
    if not self.isExcludedByPlayer then
        -- Later log and throttle events must follow this snapshot, even if
        -- another player changes the vehicle before the packet is written.
        self.logPayloads = ADS_Maintenance.serializeLogEntries(vehicle)
        local spec = vehicle.spec_AdvancedDamageSystem
        self.pedalLimit = AdvancedDamageSystem.sanitizeNumber(spec.acceleratorPedalLimit, 1, 0, 1)
    end
    return self
end


function ADS_VehicleExclusionEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteBool(streamId, self.isExcludedByPlayer)
    if not self.isExcludedByPlayer then
        ADS_Maintenance.writeLogStream(self.vehicle, streamId, self.logPayloads)
        streamWriteFloat32(streamId, self.pedalLimit)
    end
end


function ADS_VehicleExclusionEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.isExcludedByPlayer = streamReadBool(streamId)
    if not self.isExcludedByPlayer then
        local discard = self.vehicle == nil or not connection:getIsServer() or not self.vehicle:getIsSynchronized()
        self.entries = ADS_Maintenance.readLogEntries(streamId, discard)
        self.pedalLimit = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), 1, 0, 1)
    end
    self:run(connection)
end


function ADS_VehicleExclusionEvent:run(connection)
    if not connection:getIsServer() then
        return
    end

    local vehicle = self.vehicle
    if vehicle == nil or not vehicle:getIsSynchronized() or vehicle.setADSPlayerExcluded == nil then
        return
    end

    local changed = vehicle:setADSPlayerExcluded(self.isExcludedByPlayer, true)
    if changed and not self.isExcludedByPlayer and not vehicle:getIsADSExcluded() then
        ADS_Maintenance.replaceLogEntries(vehicle, self.entries)
        vehicle.spec_AdvancedDamageSystem.acceleratorPedalLimit = self.pedalLimit
        ADS_LogEntrySyncEvent.refreshDialogs(vehicle)
    end
end


function ADS_VehicleExclusionEvent.sendToClients(vehicle, isExcludedByPlayer)
    local info = g_currentMission ~= nil and g_currentMission.missionDynamicInfo or nil
    if g_server == nil or (info ~= nil and info.isMultiplayer == false) then return end
    g_server:broadcastEvent(ADS_VehicleExclusionEvent.new(vehicle, isExcludedByPlayer), nil, nil, vehicle)
end


-- ==========================================================
--                      PLAYER REQUEST
-- ==========================================================

ADS_VehicleExclusionRequestEvent = {}
local ADS_VehicleExclusionRequestEvent_mt = Class(ADS_VehicleExclusionRequestEvent, Event)

InitEventClass(ADS_VehicleExclusionRequestEvent, "ADS_VehicleExclusionRequestEvent")

local SERVICE_STATES = {"INSPECTION", "MAINTENANCE", "REPAIR"}

local function getExclusionTarget(vehicle)
    if vehicle == nil or vehicle.isDeleted then return nil end
    if vehicle.spec_AdvancedDamageSystem ~= nil then
        if not AdvancedDamageSystem.getIsExclusionLockedByDefault(vehicle) then
            return vehicle.spec_AdvancedDamageSystem, vehicle.setADSPlayerExcluded
        end
        return nil
    end
    -- Supported implements have a separate setter and replicate via their dirty stream.
    return ADS_Maintenance.getVehicleSpec(vehicle), vehicle.setADSImplementPlayerExcluded
end

local function isInService(spec)
    local order = spec.workOrder
    if order ~= nil and order.status == ADS_Maintenance.WORK_ORDER_STATUS.RUNNING then
        return true
    end
    for _, stateName in ipairs(SERVICE_STATES) do
        if spec.currentState == AdvancedDamageSystem.STATUS[stateName] then
            return true
        end
    end
    return false
end

-- Admins and the farm manager of the owning farm may change the flag.
local function isFarmManager(userId, farmId)
    local farm = userId ~= nil and g_farmManager ~= nil and g_farmManager:getFarmById(farmId) or nil
    local player = farm ~= nil and type(farm.userIdToPlayer) == "table" and farm.userIdToPlayer[userId] or nil
    return player ~= nil and player.isFarmManager == true
end

local function canUserChange(vehicle, userId, isMasterUser)
    local mission = g_currentMission
    if mission == nil or mission.missionDynamicInfo == nil or not mission.missionDynamicInfo.isMultiplayer then
        return true
    end
    return isMasterUser == true or isFarmManager(userId, vehicle:getOwnerFarmId())
end

-- Whether the vehicle's exclusion flag can be set to isExcluded at all.
function ADS_VehicleExclusionRequestEvent.canSetExcluded(vehicle, isExcluded)
    local spec, setExcluded = getExclusionTarget(vehicle)
    if spec == nil or setExcluded == nil or (spec.isExcludedByPlayer == true) == (isExcluded == true) then
        return false
    end
    -- A running workshop job keeps the vehicle in ADS until it finishes.
    return not isExcluded or not isInService(spec)
end

-- Local check for the menu buttons; the server repeats it with the sender.
function ADS_VehicleExclusionRequestEvent.canLocalPlayerSetExcluded(vehicle, isExcluded)
    local mission = g_currentMission
    return mission ~= nil and ADS_VehicleExclusionRequestEvent.canSetExcluded(vehicle, isExcluded)
        and canUserChange(vehicle, mission.playerUserId, mission.isMasterUser)
end

function ADS_VehicleExclusionRequestEvent.emptyNew()
    return Event.new(ADS_VehicleExclusionRequestEvent_mt)
end

function ADS_VehicleExclusionRequestEvent.new(vehicle, isExcluded)
    local self = ADS_VehicleExclusionRequestEvent.emptyNew()
    self.vehicle = vehicle
    self.isExcluded = isExcluded == true
    return self
end

function ADS_VehicleExclusionRequestEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteBool(streamId, self.isExcluded)
end

function ADS_VehicleExclusionRequestEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.isExcluded = streamReadBool(streamId)
    self:run(connection)
end

function ADS_VehicleExclusionRequestEvent:run(connection)
    local vehicle = self.vehicle
    if connection == nil or connection:getIsServer() or vehicle == nil or not vehicle:getIsSynchronized()
            or not ADS_VehicleExclusionRequestEvent.canSetExcluded(vehicle, self.isExcluded) then
        return
    end

    local user, userId = ADS_Utils.getConnectionUser(connection)
    if user == nil or not canUserChange(vehicle, userId, user:getIsMasterUser()) then
        return
    end

    local _, setExcluded = getExclusionTarget(vehicle)
    setExcluded(vehicle, self.isExcluded)
end

function ADS_VehicleExclusionRequestEvent.send(vehicle, isExcluded)
    if not ADS_VehicleExclusionRequestEvent.canLocalPlayerSetExcluded(vehicle, isExcluded) then
        return false
    end

    if g_server ~= nil then
        local _, setExcluded = getExclusionTarget(vehicle)
        return setExcluded(vehicle, isExcluded) == true
    end

    g_client:getServerConnection():sendEvent(ADS_VehicleExclusionRequestEvent.new(vehicle, isExcluded))
    return true
end

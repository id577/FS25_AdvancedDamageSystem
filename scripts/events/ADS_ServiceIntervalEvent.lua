ADS_ServiceIntervalRequestEvent = {}
local ADS_ServiceIntervalRequestEvent_mt = Class(ADS_ServiceIntervalRequestEvent, Event)
InitEventClass(ADS_ServiceIntervalRequestEvent, "ADS_ServiceIntervalRequestEvent")

ADS_ServiceIntervalSyncEvent = {}
local ADS_ServiceIntervalSyncEvent_mt = Class(ADS_ServiceIntervalSyncEvent, Event)
InitEventClass(ADS_ServiceIntervalSyncEvent, "ADS_ServiceIntervalSyncEvent")

local function refreshDialog(vehicle)
    if ADS_ServiceIntervalDialog ~= nil and ADS_ServiceIntervalDialog.refreshVehicle ~= nil then
        ADS_ServiceIntervalDialog.refreshVehicle(vehicle)
    end
end

local function broadcastState(vehicle)
    if g_server == nil or vehicle == nil then
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    g_server:broadcastEvent(
        ADS_ServiceIntervalSyncEvent.new(
            vehicle,
            spec.serviceIntervalHours,
            spec.serviceIntervalResetOperatingHours
        ),
        nil,
        nil,
        vehicle
    )
end

function ADS_ServiceIntervalRequestEvent.emptyNew()
    return Event.new(ADS_ServiceIntervalRequestEvent_mt)
end

function ADS_ServiceIntervalRequestEvent.new(vehicle, intervalHours, shouldSetInterval, shouldResetCounter)
    local self = ADS_ServiceIntervalRequestEvent.emptyNew()
    self.vehicle = vehicle
    self.intervalHours = tonumber(intervalHours) or 0
    self.shouldSetInterval = shouldSetInterval == true
    self.shouldResetCounter = shouldResetCounter == true
    return self
end

function ADS_ServiceIntervalRequestEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteBool(streamId, self.shouldSetInterval)
    streamWriteFloat32(streamId, self.intervalHours)
    streamWriteBool(streamId, self.shouldResetCounter)
end

function ADS_ServiceIntervalRequestEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.shouldSetInterval = streamReadBool(streamId)
    self.intervalHours = streamReadFloat32(streamId)
    self.shouldResetCounter = streamReadBool(streamId)
    self:run(connection)
end

local function canManageVehicle(connection, vehicle)
    if connection:getIsServer() or vehicle == nil or not vehicle:getIsSynchronized()
            or vehicle.spec_AdvancedDamageSystem == nil
            or vehicle.updateServiceInterval == nil then
        return false
    end

    local userId = g_currentMission.userManager:getUserIdByConnection(connection)
    local farm = g_farmManager:getFarmByUserId(userId)
    return farm ~= nil and farm.farmId == vehicle:getOwnerFarmId()
end

function ADS_ServiceIntervalRequestEvent:run(connection)
    if not canManageVehicle(connection, self.vehicle) then
        return
    end

    if self.vehicle:updateServiceInterval(
            self.intervalHours,
            self.shouldSetInterval,
            self.shouldResetCounter
        ) then
        broadcastState(self.vehicle)
    end
end

function ADS_ServiceIntervalRequestEvent.send(vehicle, intervalHours, shouldSetInterval, shouldResetCounter)
    if vehicle == nil or vehicle.updateServiceInterval == nil then
        return false
    end

    if g_server ~= nil then
        local updated = vehicle:updateServiceInterval(
            intervalHours,
            shouldSetInterval,
            shouldResetCounter
        )
        if updated then
            broadcastState(vehicle)
            refreshDialog(vehicle)
        end
        return updated
    end

    if g_client ~= nil then
        g_client:getServerConnection():sendEvent(ADS_ServiceIntervalRequestEvent.new(
            vehicle,
            intervalHours,
            shouldSetInterval,
            shouldResetCounter
        ))
        return true
    end

    return false
end

function ADS_ServiceIntervalSyncEvent.emptyNew()
    return Event.new(ADS_ServiceIntervalSyncEvent_mt)
end

function ADS_ServiceIntervalSyncEvent.new(vehicle, intervalHours, resetOperatingHours)
    local self = ADS_ServiceIntervalSyncEvent.emptyNew()
    self.vehicle = vehicle
    self.intervalHours = tonumber(intervalHours) or 0
    self.resetOperatingHours = tonumber(resetOperatingHours) or 0
    return self
end

function ADS_ServiceIntervalSyncEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteFloat32(streamId, self.intervalHours)
    streamWriteFloat32(streamId, self.resetOperatingHours)
end

function ADS_ServiceIntervalSyncEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.intervalHours = streamReadFloat32(streamId)
    self.resetOperatingHours = streamReadFloat32(streamId)
    self:run(connection)
end

function ADS_ServiceIntervalSyncEvent:run(connection)
    if not connection:getIsServer() or self.vehicle == nil
            or self.vehicle.applyServiceIntervalState == nil then
        return
    end

    self.vehicle:applyServiceIntervalState(self.intervalHours, self.resetOperatingHours)
    refreshDialog(self.vehicle)
end

-- ==========================================================
--                    FLEET SERVICE INTERVAL SCALING
-- ==========================================================

ADS_ServiceIntervalRescaleEvent = {}
local ADS_ServiceIntervalRescaleEvent_mt = Class(ADS_ServiceIntervalRescaleEvent, Event)
InitEventClass(ADS_ServiceIntervalRescaleEvent, "ADS_ServiceIntervalRescaleEvent")

function ADS_ServiceIntervalRescaleEvent.emptyNew()
    return Event.new(ADS_ServiceIntervalRescaleEvent_mt)
end

function ADS_ServiceIntervalRescaleEvent.new(isResponse, changedCount)
    local self = ADS_ServiceIntervalRescaleEvent.emptyNew()
    self.isResponse = isResponse == true
    self.changedCount = math.max(math.floor(tonumber(changedCount) or 0), 0)
    return self
end

function ADS_ServiceIntervalRescaleEvent:writeStream(streamId, connection)
    streamWriteBool(streamId, self.isResponse)
    streamWriteInt32(streamId, self.changedCount)
end

function ADS_ServiceIntervalRescaleEvent:readStream(streamId, connection)
    self.isResponse = streamReadBool(streamId)
    self.changedCount = streamReadInt32(streamId)
    self:run(connection)
end

function ADS_ServiceIntervalRescaleEvent:run(connection)
    if connection:getIsServer() then
        if self.isResponse and ADS_SettingsPage ~= nil then
            ADS_SettingsPage.showRescaleServiceIntervalsResult(self.changedCount)
        end
        return
    end

    if self.isResponse or g_currentMission == nil or g_currentMission.userManager == nil then
        return
    end
    local userId = g_currentMission.userManager:getUserIdByConnection(connection)
    local user = g_currentMission.userManager:getUserByUserId(userId)
    if user == nil or not user:getIsMasterUser() then
        return
    end

    local changedCount = ADS_Maintenance.rescaleServiceIntervals()
    connection:sendEvent(ADS_ServiceIntervalRescaleEvent.new(true, changedCount))
end

function ADS_ServiceIntervalRescaleEvent.sendToServer()
    if g_client == nil or g_currentMission == nil or not g_currentMission.isMasterUser then
        return false
    end
    g_client:getServerConnection():sendEvent(ADS_ServiceIntervalRescaleEvent.new(false, 0))
    return true
end

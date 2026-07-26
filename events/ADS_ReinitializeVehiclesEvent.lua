-- ADS_ReinitializeVehiclesEvent
-- Admin client-to-server request for fleet reinitialization and a compact
-- server-to-requesting-client result response.

ADS_ReinitializeVehiclesEvent = {}
local ADS_ReinitializeVehiclesEvent_mt = Class(ADS_ReinitializeVehiclesEvent, Event)

InitEventClass(ADS_ReinitializeVehiclesEvent, "ADS_ReinitializeVehiclesEvent")


function ADS_ReinitializeVehiclesEvent.emptyNew()
    return Event.new(ADS_ReinitializeVehiclesEvent_mt)
end


function ADS_ReinitializeVehiclesEvent.new(isResponse, reinitializedCount, busyCount, skippedCount)
    local self = ADS_ReinitializeVehiclesEvent.emptyNew()
    self.isResponse = isResponse == true
    self.reinitializedCount = math.max(math.floor(tonumber(reinitializedCount) or 0), 0)
    self.busyCount = math.max(math.floor(tonumber(busyCount) or 0), 0)
    self.skippedCount = math.max(math.floor(tonumber(skippedCount) or 0), 0)
    return self
end


function ADS_ReinitializeVehiclesEvent:writeStream(streamId, connection)
    streamWriteBool(streamId, self.isResponse)
    streamWriteUInt16(streamId, math.min(self.reinitializedCount, 65535))
    streamWriteUInt16(streamId, math.min(self.busyCount, 65535))
    streamWriteUInt16(streamId, math.min(self.skippedCount, 65535))
end


function ADS_ReinitializeVehiclesEvent:readStream(streamId, connection)
    self.isResponse = streamReadBool(streamId)
    self.reinitializedCount = streamReadUInt16(streamId)
    self.busyCount = streamReadUInt16(streamId)
    self.skippedCount = streamReadUInt16(streamId)
    self:run(connection)
end


local function showResult(reinitializedCount, busyCount, skippedCount)
    if ADS_InGameSettings ~= nil and ADS_InGameSettings.showReinitializeVehiclesResult ~= nil then
        ADS_InGameSettings.showReinitializeVehiclesResult(reinitializedCount, busyCount, skippedCount)
    end
end


function ADS_ReinitializeVehiclesEvent:run(connection)
    if connection:getIsServer() then
        if self.isResponse then
            showResult(self.reinitializedCount, self.busyCount, self.skippedCount)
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

    local reinitializedCount, busyCount, skippedCount = AdvancedDamageSystem.reinitializeAllVehicles()
    connection:sendEvent(ADS_ReinitializeVehiclesEvent.new(true, reinitializedCount, busyCount, skippedCount))
end


function ADS_ReinitializeVehiclesEvent.sendToServer()
    if g_client == nil or g_currentMission == nil or not g_currentMission.isMasterUser then
        return false
    end

    g_client:getServerConnection():sendEvent(ADS_ReinitializeVehiclesEvent.new(false, 0, 0, 0))
    return true
end

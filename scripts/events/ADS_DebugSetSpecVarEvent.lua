-- ADS_DebugSetSpecVarEvent
-- Client-to-server request for changing a whitelisted ADS specialization field.

ADS_DebugSetSpecVarEvent = {}
local ADS_DebugSetSpecVarEvent_mt = Class(ADS_DebugSetSpecVarEvent, Event)

InitEventClass(ADS_DebugSetSpecVarEvent, "ADS_DebugSetSpecVarEvent")

function ADS_DebugSetSpecVarEvent.emptyNew()
    return Event.new(ADS_DebugSetSpecVarEvent_mt)
end

function ADS_DebugSetSpecVarEvent.new(vehicle, fieldId, value)
    local self = ADS_DebugSetSpecVarEvent.emptyNew()
    self.vehicle = vehicle
    self.fieldId = fieldId or ""
    self.value = value
    return self
end

function ADS_DebugSetSpecVarEvent:writeStream(streamId, connection)
    local hasVehicle = self.vehicle ~= nil
    streamWriteBool(streamId, hasVehicle)
    if hasVehicle then
        NetworkUtil.writeNodeObject(streamId, self.vehicle)
    end
    streamWriteString(streamId, self.fieldId or "")

    local field = ADS_DebugTools ~= nil and ADS_DebugTools.getField(self.fieldId) or nil
    local fieldType = field ~= nil and field.type or "string"
    streamWriteString(streamId, fieldType)
    if fieldType == "boolean" then
        streamWriteBool(streamId, self.value == true)
    elseif fieldType == "number" then
        streamWriteFloat32(streamId, tonumber(self.value) or 0)
    else
        streamWriteString(streamId, tostring(self.value or ""))
    end
end

function ADS_DebugSetSpecVarEvent:readStream(streamId, connection)
    if streamReadBool(streamId) then
        self.vehicle = NetworkUtil.readNodeObject(streamId)
    end
    self.fieldId = streamReadString(streamId)
    local fieldType = streamReadString(streamId)
    if fieldType == "boolean" then
        self.value = streamReadBool(streamId)
    elseif fieldType == "number" then
        self.value = streamReadFloat32(streamId)
    else
        self.value = streamReadString(streamId)
    end
    self:run(connection)
end

local function connectionIsAuthorized(connection)
    if g_currentMission == nil or g_currentMission.userManager == nil then
        return false
    end
    local userId = g_currentMission.userManager:getUserIdByConnection(connection)
    local user = g_currentMission.userManager:getUserByUserId(userId)
    if user ~= nil and user.getIsMasterUser ~= nil and user:getIsMasterUser() then
        return true, true
    end
    local farm = g_farmManager ~= nil and g_farmManager:getFarmByUserId(userId) or nil
    if farm ~= nil and farm.userIdToPlayer ~= nil then
        local player = farm.userIdToPlayer[userId]
        return player ~= nil and player.isFarmManager == true, false
    end
    return false, false
end

function ADS_DebugSetSpecVarEvent:run(connection)
    if connection == nil then
        return
    end

    -- Apply the authoritative server update on clients.
    if connection:getIsServer() then
        if self.vehicle ~= nil and self.vehicle.spec_AdvancedDamageSystem ~= nil
                and ADS_DebugTools ~= nil and ADS_DebugTools.getField(self.fieldId) ~= nil then
            ADS_DebugTools.setValue(self.vehicle, self.fieldId, self.value)
        end
        return
    end

    local isAllowed, isMasterUser = connectionIsAuthorized(connection)
    if not isAllowed then
        return
    end

    local vehicle = self.vehicle
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil then
        return
    end
    local field = ADS_DebugTools ~= nil and ADS_DebugTools.getField(self.fieldId) or nil
    if field == nil then
        return
    end

    -- Restrict edits to vehicles belonging to the requesting farm where possible.
    local userId = g_currentMission.userManager:getUserIdByConnection(connection)
    local farm = g_farmManager ~= nil and g_farmManager:getFarmByUserId(userId) or nil
    if not isMasterUser and farm ~= nil and vehicle.getOwnerFarmId ~= nil
            and vehicle:getOwnerFarmId() ~= farm.farmId then
        return
    end

    if ADS_DebugTools.setValue(vehicle, self.fieldId, self.value) and g_server ~= nil then
        g_server:broadcastEvent(
            ADS_DebugSetSpecVarEvent.new(vehicle, self.fieldId, self.value),
            nil,
            nil,
            vehicle
        )
    end
end

function ADS_DebugSetSpecVarEvent.sendToServer(vehicle, fieldId, value)
    if g_client ~= nil then
        g_client:getServerConnection():sendEvent(ADS_DebugSetSpecVarEvent.new(vehicle, fieldId, value))
    end
end

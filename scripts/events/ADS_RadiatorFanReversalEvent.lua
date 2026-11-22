-- ADS_RadiatorFanReversalEvent
-- Driver request for one reversible-fan blow-out cycle (held input in the cab).
-- The server validates the farm and runs ADS_Consumables.startRadiatorFanReversal;
-- a refused cycle returns its reason code to the requesting client only. A
-- started cycle needs no reply: the fan dust and audio packets show it.

ADS_RadiatorFanReversalEvent = {}
local ADS_RadiatorFanReversalEvent_mt = Class(ADS_RadiatorFanReversalEvent, Event)
InitEventClass(ADS_RadiatorFanReversalEvent, "ADS_RadiatorFanReversalEvent")

local function getReasonIndex(reason)
    for index, code in ipairs(ADS_Consumables.FAN_REVERSAL_REASONS) do
        if code == reason then
            return index
        end
    end
    return 1
end

local function showRefusal(reason)
    if g_currentMission == nil or reason == nil then
        return
    end
    g_currentMission:showBlinkingWarning(g_i18n:getText("ads_fan_reversal_" .. reason), 2000)
end

local function canManageVehicle(connection, vehicle)
    if connection == nil or connection:getIsServer() or vehicle == nil
        or not vehicle:getIsSynchronized()
        or vehicle.spec_AdvancedDamageSystem == nil then
        return false
    end

    local userId = g_currentMission.userManager:getUserIdByConnection(connection)
    local farm = g_farmManager:getFarmByUserId(userId)
    return farm ~= nil and farm.farmId == vehicle:getOwnerFarmId()
end

function ADS_RadiatorFanReversalEvent.emptyNew()
    return Event.new(ADS_RadiatorFanReversalEvent_mt)
end

--- reasonIndex is 0 for a client request, otherwise the server's refusal
--- (index of ADS_Consumables.FAN_REVERSAL_REASONS).
function ADS_RadiatorFanReversalEvent.new(vehicle, reasonIndex)
    local self = ADS_RadiatorFanReversalEvent.emptyNew()
    self.vehicle = vehicle
    self.reasonIndex = math.floor(tonumber(reasonIndex) or 0)
    return self
end

function ADS_RadiatorFanReversalEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteUInt8(streamId, self.reasonIndex)
end

function ADS_RadiatorFanReversalEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.reasonIndex = streamReadUInt8(streamId)
    self:run(connection)
end

function ADS_RadiatorFanReversalEvent:run(connection)
    if connection:getIsServer() then
        -- Reply on the client.
        showRefusal(ADS_Consumables.FAN_REVERSAL_REASONS[self.reasonIndex])
        return
    end

    if self.reasonIndex ~= 0 or not canManageVehicle(connection, self.vehicle) then
        return
    end
    local started, reason = ADS_Consumables.startRadiatorFanReversal(self.vehicle)
    if not started then
        connection:sendEvent(ADS_RadiatorFanReversalEvent.new(self.vehicle, getReasonIndex(reason)))
    end
end

--- Starts a cycle directly on the server (single player, host) or asks the
--- server for it. Refusals are shown to the local driver.
function ADS_RadiatorFanReversalEvent.request(vehicle)
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil then
        return false
    end

    if g_server ~= nil then
        local started, reason = ADS_Consumables.startRadiatorFanReversal(vehicle)
        if not started then
            showRefusal(reason)
        end
        return started
    end

    if g_client ~= nil then
        g_client:getServerConnection():sendEvent(ADS_RadiatorFanReversalEvent.new(vehicle, 0))
        return true
    end
    return false
end

-- ==========================================================
--                    AUTOMATIC BLOW-OUT
-- ==========================================================

-- Clients request an interval; the authoritative value travels in the
-- consumables stream, including on join.
ADS_RadiatorFanSettingsEvent = {}
local M = ADS_RadiatorFanSettingsEvent
local settingsEventMt = Class(M, Event)
InitEventClass(M, "ADS_RadiatorFanSettingsEvent")

function M.emptyNew()
    return Event.new(settingsEventMt)
end

function M.new(vehicle, minutes)
    local self = M.emptyNew()
    self.vehicle = vehicle
    self.minutes = minutes
    return self
end

function M:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteUInt8(streamId, self.minutes)
end

function M:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.minutes = streamReadUInt8(streamId)
    self:run(connection)
end

function M:run(connection)
    if canManageVehicle(connection, self.vehicle) then
        ADS_Consumables.setRadiatorFanAutoInterval(self.vehicle, self.minutes)
    end
end

function M.getLocalBlockReason(vehicle)
    local reason = ADS_Consumables.getRadiatorFanSettingsBlockReason(vehicle)
    if reason ~= nil then return reason end
    if g_currentMission == nil or g_currentMission:getFarmId() ~= vehicle:getOwnerFarmId() then
        return "unavailable"
    end
    return nil
end

function M.send(vehicle, minutes)
    if M.getLocalBlockReason(vehicle) ~= nil or not ADS_Consumables.isRadiatorFanAutoIntervalValid(minutes) then
        return false
    end
    if g_server ~= nil then
        return ADS_Consumables.setRadiatorFanAutoInterval(vehicle, minutes)
    end
    if g_client == nil then return false end
    g_client:getServerConnection():sendEvent(M.new(vehicle, minutes))
    return true
end

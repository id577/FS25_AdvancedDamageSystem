ADS_EvacuationEvent = {}
local M = ADS_EvacuationEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_EvacuationEvent")

ADS_EvacuationResultEvent = {}
local Result = ADS_EvacuationResultEvent
local resultMt = Class(Result, Event)
InitEventClass(Result, "ADS_EvacuationResultEvent")
local REFUND_PREFIX = "refunded:"

function M.emptyNew()
    return Event.new(eventMt)
end

function M.new(vehicle, placeable, price, requestId, instant)
    local event = M.emptyNew()
    event.vehicle, event.placeable = vehicle, placeable
    event.toWorkshop = placeable ~= nil
    event.price, event.requestId = price, requestId
    event.instant = instant == true
    return event
end

function M:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    if streamWriteBool(streamId, self.requestId ~= nil) == false then return end
    if streamWriteBool(streamId, self.toWorkshop) then
        NetworkUtil.writeNodeObject(streamId, self.placeable)
    end
    streamWriteInt32(streamId, self.price)
    streamWriteUInt16(streamId, self.requestId)
    streamWriteBool(streamId, self.instant)
end

function M:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    if not streamReadBool(streamId) then
        self:run(connection)
        return
    end
    self.toWorkshop = streamReadBool(streamId)
    if self.toWorkshop then self.placeable = NetworkUtil.readNodeObject(streamId) end
    self.price = streamReadInt32(streamId)
    self.requestId = streamReadUInt16(streamId)
    self.instant = streamReadBool(streamId)
    self:run(connection)
end

local function execute(event, player, farmId, connection)
    if event.requestId == nil then
        return ADS_Evacuation.cancel(event.vehicle, player, farmId, connection)
    end
    return ADS_Evacuation.evacuate(event.vehicle, player, farmId, connection,
        event.toWorkshop, event.placeable, event.price, event.instant)
end

local function showRefund(reason)
    local mission = g_currentMission
    if mission == nil or ADS_Utils.isHeadlessServer() then return end
    local text = string.format(g_i18n:getText("ads_evacuation_refunded"),
        g_i18n:getText("ads_evacuation_" .. reason))
    if ADS_Hud ~= nil and ADS_Hud.showSideNotice ~= nil
        and ADS_Hud.showSideNotice(g_i18n:getText("ads_ws_evacuation"), text, "info", "transport") then
        return
    end
    if mission.hud ~= nil and mission.hud.addSideNotification ~= nil then
        mission.hud:addSideNotification({1, 1, 1, 1}, text)
    else
        mission:showBlinkingWarning(text, 4000)
    end
end

local function showResult(requestId, reason)
    if requestId ~= nil then
        ADS_EvacuationDialog.onResult(requestId, reason)
    elseif reason ~= nil and reason:sub(1, #REFUND_PREFIX) == REFUND_PREFIX then
        showRefund(reason:sub(#REFUND_PREFIX + 1))
    elseif reason ~= nil then
        ADS_Evacuation.showWarning(reason)
    end
end

function M:run(connection)
    if connection:getIsServer() then return end
    local mission = g_currentMission
    if mission == nil then return end
    local player = mission.connectionsToPlayer ~= nil and mission.connectionsToPlayer[connection] or nil
    local userId = mission.userManager:getUserIdByConnection(connection)
    local farm = userId ~= nil and g_farmManager:getFarmByUserId(userId) or nil
    local reason = execute(self, player, farm ~= nil and farm.farmId or nil, connection)
    connection:sendEvent(Result.new(self.requestId, reason))
end

function M.send(vehicle, placeable, price, requestId, instant)
    local event = M.new(vehicle, placeable, price, requestId, instant)
    if g_server ~= nil then
        showResult(requestId, execute(event, g_localPlayer, g_currentMission:getFarmId()))
    elseif g_client ~= nil then
        g_client:getServerConnection():sendEvent(event)
    else
        showResult(requestId, "noPermission")
    end
end

function Result.emptyNew()
    return Event.new(resultMt)
end

function Result.new(requestId, reason)
    local event = Result.emptyNew()
    event.requestId, event.reason = requestId, reason or ""
    return event
end

-- Refunds belong to the paying farm even if the vehicle was sold or removed.
function Result.sendRefund(farmId, reason)
    local mission = g_currentMission
    if g_localPlayer ~= nil and mission:getFarmId() == farmId then
        showRefund(reason)
    end
    local event = Result.new(nil, REFUND_PREFIX .. reason)
    for connection in pairs(mission.connectionsToPlayer or {}) do
        if not connection:getIsLocal() then
            local userId = mission.userManager:getUserIdByConnection(connection)
            local farm = userId ~= nil and g_farmManager:getFarmByUserId(userId) or nil
            if farm ~= nil and farm.farmId == farmId then connection:sendEvent(event) end
        end
    end
end

function Result:writeStream(streamId, connection)
    if streamWriteBool(streamId, self.requestId ~= nil) then
        streamWriteUInt16(streamId, self.requestId)
    end
    streamWriteString(streamId, self.reason)
end

function Result:readStream(streamId, connection)
    if streamReadBool(streamId) then self.requestId = streamReadUInt16(streamId) end
    self.reason = streamReadString(streamId)
    self:run(connection)
end

function Result:run(connection)
    if connection:getIsServer() then
        showResult(self.requestId, self.reason ~= "" and self.reason or nil)
    end
end

-- A request can reach the server before the player's copy of the order.
-- The vanilla driver's and passenger's request handlers allow direct entry.
local function guardEntry(eventClass)
    if eventClass == nil then return end
    eventClass.run = Utils.overwrittenFunction(eventClass.run, function(event, superFunc, connection)
        if not connection:getIsServer() and ADS_Evacuation.getPending(event.object) ~= nil then
            connection:sendEvent(Result.new(nil, "inProgress"))
            return
        end
        return superFunc(event, connection)
    end)
end

guardEntry(VehicleEnterRequestEvent)
guardEntry(EnterablePassengerEnterRequestEvent)

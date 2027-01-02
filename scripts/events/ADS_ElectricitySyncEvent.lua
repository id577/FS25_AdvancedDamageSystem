-- ==========================================================
--                    FARM ELECTRICITY READINGS
-- ==========================================================
-- Inventory and nearby meters share one poll per farm member. The server replies only to
-- the requesting member and only when its acknowledged snapshot differs.
-- Repeating an unacknowledged snapshot needs no subscription or timer.
-- Only include the three generation fields when any of them is nonzero.
-- Paid bills are separate one-shot events, independent of display polling.

ADS_ElectricitySyncEvent = ADS_ElectricitySyncEvent or {}
local M = ADS_ElectricitySyncEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_ElectricitySyncEvent")

local serverPolls = setmetatable({}, {__mode = "k"})
local clientPoll = {nextRequestAt = 0, requestId = 0, revision = 0}
local lastBillMonth = {}

local function isFarmId(farmId)
    return type(farmId) == "number" and farmId > 0 and farmId ~= FarmManager.SPECTATOR_FARM_ID
        and farmId < 2 ^ FarmManager.FARM_ID_SEND_NUM_BITS and farmId == math.floor(farmId)
end

local function getLocalFarmId()
    return g_currentMission ~= nil and g_currentMission:getFarmId() or nil
end

local function getServerConnection()
    return g_client ~= nil and g_client:getServerConnection() or nil
end

function M.reset()
    serverPolls = setmetatable({}, {__mode = "k"})
    clientPoll = {nextRequestAt = 0, requestId = 0, revision = 0}
    lastBillMonth = {}
end

-- Discard delayed replies even if the same farm ID is reused while both displays
-- are closed. Preserve the request counter and throttle across these transitions.
function M.invalidateReading()
    clientPoll.farmId, clientPoll.reading = nil, nil
end

function M.onPlayerFarmChanged(_, player)
    if player ~= nil and player == g_localPlayer then M.invalidateReading() end
end

function M.emptyNew()
    return Event.new(eventMt)
end

function M.getFarmReading(farmId)
    if g_server ~= nil then return nil end

    local localFarmId = getLocalFarmId()
    local connection = getServerConnection()
    local poll = clientPoll
    if poll.connection ~= connection then
        poll.connection = connection
        poll.nextRequestAt = 0
        poll.farmId = nil
    end
    if poll.farmId ~= localFarmId then
        poll.farmId = localFarmId
        poll.firstRequestId = poll.requestId + 1
        poll.appliedRequestId, poll.revision, poll.reading = 0, 0, nil
    end
    if connection == nil or farmId ~= localFarmId or not isFarmId(farmId) then return nil end

    if g_time >= poll.nextRequestAt then
        poll.nextRequestAt = g_time + ADS_Config.ELECTRICITY.DISPLAY_UPDATE_MS
        poll.requestId = poll.requestId + 1
        local event = M.emptyNew()
        event.farmId, event.requestId, event.revision = farmId, poll.requestId, poll.revision
        connection:sendEvent(event)
    end
    return poll.reading
end

function M:writeStream(streamId, connection)
    streamWriteUIntN(streamId, self.farmId, FarmManager.FARM_ID_SEND_NUM_BITS)
    streamWriteUInt32(streamId, self.requestId)
    streamWriteUInt32(streamId, self.revision)
    if connection:getIsServer() then return end

    local reading = self.reading
    streamWriteBool(streamId, reading ~= nil)
    if reading ~= nil then
        streamWriteFloat32(streamId, reading.kw)
        streamWriteFloat32(streamId, reading.kWh)
        streamWriteFloat32(streamId, reading.cost)
        streamWriteFloat32(streamId, reading.lifetimeKWh)
        streamWriteFloat32(streamId, reading.dayKWh)
        streamWriteFloat32(streamId, reading.nightKWh)
        if streamWriteBool(streamId, reading.generatedKW > 0 or reading.generatedKWh > 0 or reading.savedCost > 0) then
            streamWriteFloat32(streamId, reading.generatedKW)
            streamWriteFloat32(streamId, reading.generatedKWh)
            streamWriteFloat32(streamId, reading.savedCost)
        end
    end
end

local function getWireReading(reading)
    if reading == nil then return nil end
    return {
        kw = ADS_Utils.toFloat32(reading.kw), kWh = ADS_Utils.toFloat32(reading.kWh),
        cost = ADS_Utils.toFloat32(reading.cost), lifetimeKWh = ADS_Utils.toFloat32(reading.lifetimeKWh),
        dayKWh = ADS_Utils.toFloat32(reading.dayKWh), nightKWh = ADS_Utils.toFloat32(reading.nightKWh),
        generatedKW = ADS_Utils.toFloat32(reading.generatedKW or 0),
        generatedKWh = ADS_Utils.toFloat32(reading.generatedKWh or 0),
        savedCost = ADS_Utils.toFloat32(reading.savedCost or 0)
    }
end

local function sameReading(a, b)
    return a == b or (a ~= nil and b ~= nil and a.kw == b.kw and a.kWh == b.kWh
        and a.cost == b.cost and a.lifetimeKWh == b.lifetimeKWh
        and a.dayKWh == b.dayKWh and a.nightKWh == b.nightKWh
        and a.generatedKW == b.generatedKW and a.generatedKWh == b.generatedKWh and a.savedCost == b.savedCost)
end

local function reply(connection, farmId, requestId, revision)
    local playerSystem = g_currentMission ~= nil and g_currentMission.playerSystem or nil
    if g_server == nil or playerSystem == nil or requestId == 0 then return end

    local poll = serverPolls[connection]
    if poll == nil then
        poll = {nextRequestAt = 0, revision = 0}
        serverPolls[connection] = poll
    end
    if g_time < poll.nextRequestAt then return end
    -- Permit arrival jitter for clients polling at the full display interval.
    poll.nextRequestAt = g_time + ADS_Config.ELECTRICITY.DISPLAY_UPDATE_MS * 0.5

    local player = playerSystem:getPlayerByConnection(connection)
    local ownerId = player and (player.farmId or (player.getFarmId and player:getFarmId()))
    if ownerId ~= farmId or not isFarmId(farmId) then return end

    local reading = getWireReading(ADS_Electricity.getFarmReading(farmId))
    if poll.farmId ~= farmId or not sameReading(poll.reading, reading) then
        poll.farmId, poll.revision, poll.reading = farmId, requestId, reading
    end
    if revision == poll.revision or (reading == nil and revision == 0) then return end

    local event = M.emptyNew()
    event.farmId, event.requestId, event.revision = farmId, requestId, poll.revision
    event.reading = poll.reading
    connection:sendEvent(event)
end

function M:readStream(streamId, connection)
    local farmId = streamReadUIntN(streamId, FarmManager.FARM_ID_SEND_NUM_BITS)
    local requestId = streamReadUInt32(streamId)
    local revision = streamReadUInt32(streamId)
    if not connection:getIsServer() then
        reply(connection, farmId, requestId, revision)
        return
    end

    local reading
    if streamReadBool(streamId) then
        reading = {
            kw = streamReadFloat32(streamId), kWh = streamReadFloat32(streamId),
            cost = streamReadFloat32(streamId), lifetimeKWh = streamReadFloat32(streamId),
            dayKWh = streamReadFloat32(streamId), nightKWh = streamReadFloat32(streamId),
            generatedKW = 0, generatedKWh = 0, savedCost = 0
        }
        if streamReadBool(streamId) then
            reading.generatedKW = streamReadFloat32(streamId)
            reading.generatedKWh = streamReadFloat32(streamId)
            reading.savedCost = streamReadFloat32(streamId)
        end
    end
    local poll = clientPoll
    if g_server == nil and connection == poll.connection and connection == getServerConnection()
        and farmId == poll.farmId and farmId == getLocalFarmId()
        and requestId >= poll.firstRequestId and requestId <= poll.requestId and requestId > poll.appliedRequestId then
        poll.appliedRequestId, poll.revision, poll.reading = requestId, revision, reading
    end
end

-- ==========================================================
--                 MONTHLY PAYMENT NOTIFICATION
-- ==========================================================

ADS_ElectricityBillEvent = ADS_ElectricityBillEvent or {}
local M = ADS_ElectricityBillEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_ElectricityBillEvent")

function M.emptyNew()
    return Event.new(eventMt)
end

local function displayValue(value, money)
    -- A short tool run can cost less than the smallest displayed unit.
    local hundredths = math.floor(value * 100 + 0.5)
    local decimals = hundredths % 100 == 0 and hundredths > 0 and 0 or 2
    local rounded = math.max(1, hundredths) / 100
    local text = money and g_i18n:formatMoney(rounded, decimals, true) or g_i18n:formatNumber(rounded, decimals)
    return hundredths == 0 and "< " .. text or text
end

local function showBill(event)
    if ADS_Utils.isHeadlessServer() or getLocalFarmId() ~= event.farmId then return end
    -- The server closes skipped months in order. Never replay a bill, even
    -- after a farm switch, and keep identical charges in different months.
    local last = lastBillMonth[event.farmId]
    if last ~= nil and event.month <= last then return end
    lastBillMonth[event.farmId] = event.month
    local amount = displayValue(event.amount, true)
    local usage = displayValue(event.kWh, false)
    if ADS_Hud ~= nil and ADS_Hud.showSideNotice ~= nil
        and ADS_Hud.showSideNotice(g_i18n:getText("ads_electricityExpense"),
            string.format(g_i18n:getText("ads_electricityBill_details"), amount, usage), "info", "power") then
        return
    end
    local text = string.format(g_i18n:getText("ads_electricityBill"), amount, usage)
    g_currentMission:addIngameNotification(FSBaseMission.INGAME_NOTIFICATION_CRITICAL, text)
end

function M.send(farmId, month, amount, kWh)
    if g_server == nil or not isFarmId(farmId) then return end
    local event = M.emptyNew()
    event.farmId, event.month = farmId, month
    event.amount, event.kWh = ADS_Utils.toFloat32(amount), ADS_Utils.toFloat32(kWh)
    -- Remote farm members only. A listen host or solo player takes the local path.
    g_currentMission:broadcastEventToFarm(event, farmId, false)
    showBill(event)
end

function M:writeStream(streamId, connection)
    streamWriteUIntN(streamId, self.farmId, FarmManager.FARM_ID_SEND_NUM_BITS)
    streamWriteUInt32(streamId, self.month)
    streamWriteFloat32(streamId, self.amount)
    streamWriteFloat32(streamId, self.kWh)
end

function M:readStream(streamId, connection)
    self.farmId = streamReadUIntN(streamId, FarmManager.FARM_ID_SEND_NUM_BITS)
    self.month = streamReadUInt32(streamId)
    self.amount = streamReadFloat32(streamId)
    self.kWh = streamReadFloat32(streamId)
    if g_server == nil and connection:getIsServer() and connection == getServerConnection() then
        showBill(self)
    end
end

-- Regression coverage for inspection history and finish clocks. Lua 5.1:
-- dofile("tests/ADS_InspectionHistoryTimeTest.lua")
local assertions = 0
local function equal(actual, expected, message)
    assertions = assertions + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function near(actual, expected, message)
    assertions = assertions + 1
    assert(math.abs(actual - expected) < 0.000001, message .. ": " .. tostring(actual))
end
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
AdvancedDamageSystem = {
    STATUS = {READY = "ready", BROKEN = "broken", INSPECTION = "inspection",
        MAINTENANCE = "maintenance", REPAIR = "repair"},
    WORKSHOP = {DEALER = "dealer"}, INSPECTION_TYPES = {VISUAL = "visual", COMPLETE = "complete"}
}
g_currentMission = {environment = {currentDay = 1, dayTime = 14 * 3600000},
    missionInfo = {timeScale = 1}}
local alwaysOpen, openHour, closeHour = true, 8, 19
ADS_Workshop = {
    getAbsoluteHours = function()
        local env = g_currentMission.environment
        return env.currentDay * 24 + env.dayTime / 3600000
    end,
    resolveContext = function(value) return value end,
    isAlwaysAvailable = function() return alwaysOpen end,
    getScheduleHours = function() return openHour, closeHour end,
    getRealSecondsPerWorkHour = function() return 0 end,
    canProgressWorkOrder = function() return true end
}
g_i18n = {getText = function(_, key)
    return ({ads_spec_tomorrow_at = "tomorrow ", ads_spec_day_after_tommorow_at = "after tomorrow ",
        ads_spec_in_days_at = "in {days} days "})[key] or key
end}
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Maintenance.lua")
local M = ADS_Maintenance
M.markDirty = function() end
local vehicle = {isServer = true, spec_AdvancedDamageSystem = {maintenanceLog = {}}}
local spec = vehicle.spec_AdvancedDamageSystem
local baseline = {type = "inspection", isVisible = false, date = {day = 1, month = 1, year = 1},
    conditionData = {operatingHours = 0}}
local completed = {type = "inspection", isVisible = true, isCompleted = true,
    date = {day = 2, month = 2, year = 1}, conditionData = {operatingHours = 12}}
spec.maintenanceLog = {baseline, completed}
equal(M.getLastInspectionDate(vehicle), completed.date, "completed inspection without snapshot updates date")
equal(M.getLastInspectionOperatingHours(vehicle), 12, "hour counter uses same inspection")
completed.isLegacyEntry = true
equal(M.getLastInspectionDate(vehicle), completed.date, "legacy measurements do not invalidate timestamps")
local serialized = ADS_Utils.serializeMaintenanceLogEntry(completed)
spec.maintenanceLog[2] = ADS_Utils.deserializeMaintenanceLogEntry(serialized)
equal(M.getLastInspectionDate(vehicle).day, 2, "date survives history save/network codec")
equal(M.getLastInspectionOperatingHours(vehicle), 12, "hours survive history codec")
for _, entry in ipairs({
    {type = "inspection", isCompleted = false, isVisible = true},
    {type = "inspection", isCompleted = true, isVisible = false, procedureType = "inspection"},
    {type = "inspection", isCompleted = true, isVisible = true, isManualService = true},
    {type = "repair", isCompleted = true, isVisible = true}
}) do
    spec.maintenanceLog[3] = entry
    equal(M.getLastInspectionDate(vehicle).day, 2, "unfinished, hidden and non-inspection receipts are skipped")
end

spec.currentState, spec.workshopType = "inspection", "dealer"
spec.maintenanceTimer, spec.maintenanceClockHours = 61000, ADS_Workshop.getAbsoluteHours()
spec.pendingProgressTotalTime, spec.pendingProgressElapsedTime = 61000, 0
spec.workOrder = {status = M.WORK_ORDER_STATUS.RUNNING, workshopType = "dealer",
    procedures = {{status = M.PROCEDURE_STATUS.RUNNING, duration = 61000, remainingTime = 61000}}}
local originalFinish, originalDays = M.getServiceFinishTime(vehicle)
equal(ADS_Utils.formatFinishTime(originalFinish, originalDays), "14:01", "initial finish")
for _, scale in ipairs({1, 60, 360, 1200}) do
    g_currentMission.missionInfo.timeScale = scale
    for _ = 1, 3 do
        g_currentMission.environment.dayTime = g_currentMission.environment.dayTime + scale
        near(M.getServiceFinishTime(vehicle), originalFinish, "ETA stays fixed between simulation ticks")
    end
    M.processWorkOrder(vehicle, 3)
    near(M.getServiceFinishTime(vehicle), originalFinish, "ETA stays fixed after accelerated progress")
end
spec.workOrder = nil
near(M.getServiceFinishTime(vehicle), originalFinish, "legacy service uses same sampled clock")

alwaysOpen = false
g_currentMission.environment.dayTime = 18.5 * 3600000
spec.maintenanceTimer, spec.maintenanceClockHours = 3600000, ADS_Workshop.getAbsoluteHours()
local finish, days = M.getServiceFinishTime(vehicle)
near(finish, 8.5, "dealer closes before completion")
equal(days, 1, "dealer completes next day")
g_currentMission.environment.dayTime = 18.6 * 3600000
near(M.getServiceFinishTime(vehicle), 8.5, "dealer ETA stable between ticks")
spec.workOrder = {status = M.WORK_ORDER_STATUS.RUNNING, workshopType = "dealer",
    hold = {untilHours = 24 + 18.75}}
finish, days = M.getServiceFinishTime(vehicle)
near(finish, 8.75, "hold release and schedule both respected")
equal(days, 1, "held order completes next day")
alwaysOpen = true
spec.workOrder.hold = nil
spec.maintenanceClockHours, spec.maintenanceTimer = 24 + 23.5, 3600000
g_currentMission.environment.currentDay, g_currentMission.environment.dayTime = 2, 0.1 * 3600000
finish, days = M.getServiceFinishTime(vehicle)
near(finish, 0.5, "midnight preserves absolute finish")
equal(days, 0, "days ahead follows current day")
equal(ADS_Utils.formatFinishTime(14 + 59.8 / 60, 0), "15:00", "round minutes into next hour")
equal(ADS_Utils.formatFinishTime(23 + 59.8 / 60, 0), "tomorrow 00:00", "round across midnight")

-- Exercise the actual state stream with typed packets; the presentation clock
-- is sampled locally and must not add a field to the established protocol.
AdvancedDamageSystem.sanitizeNumber = function(value, fallback, minimum, maximum)
    return math.clamp(tonumber(value) or fallback, minimum or -math.huge, maximum or math.huge)
end
ADS_Config = {MAINTENANCE = {DEFAULT_INTERVAL = 5}, getConsumablesWearIntervalHours = function() return 5 end}
ADS_Workshop.normalizeType = function(value) return value end
for _, valueType in ipairs({"String", "Bool", "Float32", "Int32"}) do
    local packetType = valueType
    _G["streamWrite" .. packetType] = function(packet, value)
        packet[#packet + 1] = {packetType, value}
    end
    _G["streamRead" .. packetType] = function(packet)
        packet.cursor = (packet.cursor or 0) + 1
        local field = packet[packet.cursor]
        equal(field[1], packetType, "network field types match")
        return field[2]
    end
end
spec.workOrder = nil
local packet = {}
M.writeStream(vehicle, packet)
local client = {spec_AdvancedDamageSystem = {}}
M.readStream(client, packet)
equal(packet.cursor, #packet, "network consumes every written field")
equal(client.spec_AdvancedDamageSystem.maintenanceTimer, spec.maintenanceTimer, "network preserves remaining work")
near(client.spec_AdvancedDamageSystem.maintenanceClockHours, ADS_Workshop.getAbsoluteHours(), "client samples receipt clock")
local clientFinish = M.getServiceFinishTime(client)
g_currentMission.environment.dayTime = g_currentMission.environment.dayTime + 60000
near(M.getServiceFinishTime(client), clientFinish, "client ETA stays fixed until another packet")
print(string.format("ADS inspection history/time: %d assertions passed", assertions))

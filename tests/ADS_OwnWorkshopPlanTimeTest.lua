-- Upgrade deadlines survive calendar rebasing, saves and server synchronization.
-- Run: python tests/run_tests.py ADS_OwnWorkshopPlanTimeTest.lua
local assertions = 0
local function equal(actual, expected, message)
    assertions = assertions + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
AdvancedDamageSystem = {}
addModEventListener = function() end
g_i18n = {getText = function(_, key) return key end}
local isServer = true
local farm = {farmId = 1, money = 1000000}
g_farmManager = {
    getFarms = function() return {farm} end,
    getFarmById = function() return farm end
}
local environment = {currentDay = 96, currentMonotonicDay = 10, dayTime = 3 * 3600000,
    daysPerPeriod = 8, currentYear = 1, currentPeriod = 12}
g_currentMission = {environment = environment, getIsServer = function() return isServer end,
    missionInfo = {savegameDirectory = "testSavegame"}}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
dofile("scripts/core/workshop/ADS_OwnWorkshop.lua")
local W, S, O = ADS_Workshop, ADS_WorkshopState, ADS_OwnWorkshop
local config = ADS_Config.MAINTENANCE.OWN_WORKSHOP
config.SALARY_MULTIPLIER = 0
local balance = 0
W.changeFarmBalance = function(_, amount) balance = balance + amount end

-- The actual action validator, state mutation and server scan run together.
equal(S.executeServerAction(O.ACTION_START_PLAN, {items = {
    {kind = "hire", target = "mechanic"},
    {kind = "train", target = "mechanic"},
    {kind = "train", target = "mechanic"},
    {kind = "hire", target = "diagnostician"},
    {kind = "train", target = "diagnostician"},
    {kind = "buy", target = "lift"}
}}, {farmId = 1}), true, "plan accepted")
local paidBalance = balance
local record = O.getRecord(1)
equal(record.plan[1].untilHours, 267, "hire uses monotonic day")
equal(record.plan[2].status, "waiting", "training waits for hire")
equal(record.plan[4].untilHours, 267, "other profession runs in parallel")
equal(record.plan[6].untilHours, 267, "equipment uses same clock")

environment.currentDay, environment.daysPerPeriod = 13, 1
O.processServer()
equal(record.plan[1].untilHours - O.getPlanAbsoluteHours(), 24, "calendar decrease adds no delay")
environment.currentDay, environment.daysPerPeriod = 156, 12
O.processServer()
equal(record.plan[1].untilHours - O.getPlanAbsoluteHours(), 24, "calendar increase skips no work")
environment.currentMonotonicDay = 11
O.processServer()
equal(record.staff.mechanic, 1, "hire finishes after one elapsed day")
equal(record.staff.diagnostician, 1, "parallel hire completes")
equal(record.equipment.lift, true, "installation completes")
equal(record.plan[1].untilHours, 315, "first training starts for two days")
equal(record.plan[2].status, "waiting", "third level remains queued")
equal(record.plan[3].untilHours, 315, "parallel training has same deadline")

-- XML mock exercises the shared serializer and real load/save entry points.
local savedValues
local function xml(values)
    return {
        setInt = function(_, key, value) values[key] = value end,
        setString = function(_, key, value) values[key] = value end,
        getInt = function(_, key, fallback) return values[key] or fallback end,
        getString = function(_, key, fallback) return values[key] or fallback end,
        hasProperty = function(_, key)
            for candidate in pairs(values) do
                if string.sub(candidate, 1, #key) == key then return true end
            end
            return false
        end,
        save = function() savedValues = values end,
        delete = function() end
    }
end
XMLFile = {create = function() return xml({}) end,
    loadIfExists = function() return xml(savedValues) end}
fileExists = function() return savedValues ~= nil end
equal(S.saveToXMLFile(), true, "running plan saved")
local entryKey = "adsWorkshops.module(0).entry(0)"
equal(savedValues[entryKey .. "#version"], 2, "clock version saved")
environment.currentDay = 999
equal(S.loadFromXMLFile(), true, "plan reloaded after calendar rebase")
record = O.getRecord(1)
equal(record.plan[1].untilHours, 315, "new deadline is not migrated again")
equal(record.plan[1].untilHours - O.getPlanAbsoluteHours(), 48, "saved remainder preserved")

-- The real page builds its row, staff banner and whole-plan estimate from
-- the same clock, even when the calendar and monotonic days differ greatly.
g_i18n.formatMoney = function(_, value) return tostring(value) end
local durationTexts = {ads_spec_day_s = "day(s)", ads_spec_hour_s = "hour(s)",
    ads_spec_minute_s = "minute(s)", ads_spec_duration_format_hours = "%d %s",
    ads_spec_duration_format_minutes = "%d %s", ads_spec_duration_format_combined = "%s and %s"}
g_i18n.getText = function(_, key) return durationTexts[key] or key end
local vehicle = {getOwnerFarmId = function() return 1 end}
ADS_WorkshopDialog = {helpers = {
    getLocalizedText = function(_, fallback) return fallback end,
    getWorkshopContext = function() return W.getContext(AdvancedDamageSystem.WORKSHOP.OWN, vehicle) end
}}
dofile("gui/dialogs/workshop/ADS_WorkshopManagePage.lua")
local page = setmetatable({vehicle = vehicle, buildStorageSections = function() return {} end},
    {__index = ADS_WorkshopDialog})
page:buildManageData()
equal(page.planSections[1].rows[1].status, "2 day(s)  left", "GUI shows server remainder")
equal(page.planSummary.ready, "4 day(s) ", "GUI includes queued third level")
equal(page.manageSections[2].cards[1].status, "training: 2 d", "staff banner uses same clock")
environment.currentDay = 13
page:buildManageData()
equal(page.planSections[1].rows[1].status, "2 day(s)  left", "calendar rebase leaves GUI remainder unchanged")
equal(page.planSummary.ready, "4 day(s) ", "calendar rebase leaves plan estimate unchanged")

-- Join and update events use the unchanged stream layout and versioned payload.
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
for _, kind in ipairs({"String", "Int32"}) do
    _G["streamWrite" .. kind] = function(stream, value) stream[#stream + 1] = value end
    _G["streamRead" .. kind] = function(stream)
        stream.cursor = (stream.cursor or 0) + 1
        return stream[stream.cursor]
    end
end
dofile("scripts/events/ADS_WorkshopStateSyncEvent.lua")
local joining = {}
S.synchronize({sendEvent = function(_, event) joining[#joining + 1] = event end})
equal(#joining, 1, "join receives farm plan")
local stream = {}
joining[1]:writeStream(stream)
isServer = false
ADS_WorkshopStateSyncEvent.emptyNew():readStream(stream, {getIsServer = function() return true end})
equal(stream.cursor, #stream, "join stream fully consumed")
equal(O.getRecord(1).plan[1].untilHours, 315, "client receives monotonic deadline")
equal(S.update(O.STATE_MODULE, 1, function(data) data.plan = {} end), false, "client cannot alter plan")
isServer = true
environment.currentMonotonicDay = 13
O.processServer()
record = O.getRecord(1)
equal(record.staff.mechanic, 2, "fast-forward completes level two")
equal(record.staff.diagnostician, 2, "parallel training completes")
equal(record.plan[1].untilHours, 363, "level three starts after level two")
local updates = {}
g_server = {broadcastEvent = function(_, event) updates[#updates + 1] = event end}
S.flushPendingSync()
equal(#updates, 1, "server queues plan update")
stream = {}
updates[1]:writeStream(stream)
isServer = false
ADS_WorkshopStateSyncEvent.emptyNew():readStream(stream, {getIsServer = function() return true end})
equal(stream.cursor, #stream, "update stream fully consumed")
equal(O.getRecord(1).staff.mechanic, 2, "client receives completed level")
equal(O.getRecord(1).plan[1].untilHours, 363, "client receives next deadline")
isServer = true
environment.currentMonotonicDay = 15
O.processServer()
equal(O.getRecord(1).staff.mechanic, 3, "full training chain completes")
equal(#O.getRecord(1).plan, 0, "finished plan removed")
equal(balance, paidBalance, "clock changes charge no extra money")

-- Old saves retain normal remainders and cap inflated waits without changing
-- levels, waiting items, costs, equipment or settings.
environment.currentDay, environment.currentMonotonicDay, environment.dayTime = 13, 20, 0
local legacy = {staff = {mechanic = 1}, equipment = {lift = true},
    settings = {partsSource = "buy"}, nextPlanId = 7, paidMonth = 24, bays = {}, plan = {
    {id = 1, kind = "train", target = "mechanic", level = 2, cost = 3000, status = "running", untilHours = 2331},
    {id = 2, kind = "train", target = "mechanic", level = 3, cost = 6000, status = "waiting"},
    {id = 3, kind = "train", target = "diagnostician", level = 2, status = "running", untilHours = 330},
    {id = 4, kind = "hire", target = "bodyworker", status = "running", untilHours = 300},
    {id = 5, kind = "buy", target = "crane", status = "running", untilHours = 1000},
    {id = 6, kind = "hire", target = "receptionist", status = "running", untilHours = 1000}
}}
savedValues = {["adsWorkshops#version"] = 1, ["adsWorkshops.module(0)#id"] = O.STATE_MODULE,
    [entryKey .. "#key"] = "1", [entryKey .. "#scope"] = "farm", [entryKey .. "#version"] = 1,
    [entryKey] = S.serializeData(legacy)}
equal(S.loadFromXMLFile(), true, "legacy save migrated")
record = O.getRecord(1)
equal(record.plan[1].untilHours, 528, "inflated training capped at 48 hours")
equal(record.plan[2].status, "waiting", "queued level preserved")
equal(record.plan[2].untilHours, nil, "queued level has no deadline")
equal(record.plan[3].untilHours, 498, "normal 18-hour remainder preserved")
equal(record.plan[4].untilHours, 480, "overdue hire ready for server completion")
equal(record.plan[5].untilHours, 504, "inflated equipment wait capped")
equal(record.plan[6].untilHours, 504, "inflated hire wait capped")
equal(record.staff.mechanic, 1, "migration preserves staff level")
equal(record.plan[1].cost, 3000, "migration preserves paid cost")
equal(record.equipment.lift, true, "migration preserves equipment")
equal(record.settings.partsSource, "buy", "migration preserves settings")
equal(record.paidMonth, 24, "migration preserves salary month")
equal(record.nextPlanId, 7, "migration preserves plan identity")
equal(S.saveToXMLFile(), true, "migrated record saved")
equal(savedValues[entryKey .. "#version"], 2, "migration persisted")
environment.currentDay = 200
equal(S.loadFromXMLFile(), true, "migrated record reloaded")
equal(O.getRecord(1).plan[1].untilHours, 528, "migration is applied only once")
environment.currentDay = 13
config.UPGRADE_TIME_MULTIPLIER = 2
local scaled = S.getModule(O.STATE_MODULE).migrate(S.deserializeData(S.serializeData(legacy)), 1)
equal(scaled.plan[1].untilHours, 576, "migration respects configured training duration")
equal(scaled.plan[5].untilHours, 528, "migration respects configured installation duration")
config.UPGRADE_TIME_MULTIPLIER = 0
local instant = S.getModule(O.STATE_MODULE).migrate(S.deserializeData(S.serializeData(legacy)), 1)
equal(instant.plan[1].untilHours, 480, "zero duration migrates without wait")

-- Cancellation uses the stored payment, including after a save/load, and
-- removes queued trainings without completing the running procedure.
config.UPGRADE_TIME_MULTIPLIER = 1
config.SALARY_MULTIPLIER = 1
config.EQUIPMENT_PRICE_MULTIPLIER = 1
equal(S.update(O.STATE_MODULE, 1, function(data)
    data.staff, data.equipment, data.plan = {}, {}, {}
    data.nextPlanId = 1
end), true, "reset upgrade state")
local openingBalance = balance
equal(S.executeServerAction(O.ACTION_START_PLAN, {items = {
    {kind = "hire", target = "mechanic"},
    {kind = "train", target = "mechanic"},
    {kind = "train", target = "mechanic"},
    {kind = "buy", target = "lift"},
    {kind = "buy", target = "crane"}
}}, {farmId = 1}), true, "cancellable plan started")
record = O.getRecord(1)
local trainingRefund = record.plan[2].cost + record.plan[3].cost
local liftRefund, craneRefund = record.plan[4].cost, record.plan[5].cost
equal(balance, openingBalance - trainingRefund - liftRefund - craneRefund, "plan charged once")
environment.dayTime = 3600000
equal(S.saveToXMLFile(), true, "partly elapsed plan saved")
equal(S.loadFromXMLFile(), true, "partly elapsed plan restored")
record = O.getRecord(1)

local unauthorized = {farmId = 1, senderFarmId = 1, userId = 7,
    senderFarm = {userIdToPlayer = {[7] = {isFarmManager = false}}}}
equal(S.executeAction(unauthorized, O.ACTION_CANCEL_PLAN_ITEM, {id = 1}), false,
    "farm worker cannot cancel running hire")
unauthorized.senderFarm.userIdToPlayer[7].isFarmManager = true
unauthorized.senderFarmId = 2
equal(S.executeAction(unauthorized, O.ACTION_CANCEL_PLAN_ITEM, {id = 1}), false,
    "another farm cannot cancel running hire")
equal(#record.plan, 5, "rejected cancellation preserves the plan")
local chargedBalance = balance
config.SALARY_MULTIPLIER, config.EQUIPMENT_PRICE_MULTIPLIER = 0, 0
equal(S.executeServerAction(O.ACTION_CANCEL_PLAN_ITEM, {id = 1}, {farmId = 1}), true,
    "running hire cancelled")
equal(record.staff.mechanic, nil, "cancelled hire adds no employee")
equal(#record.plan, 2, "dependent trainings removed, parallel purchases retained")
equal(balance, chargedBalance + trainingRefund, "queued trainings refunded at paid prices")
equal(S.executeServerAction(O.ACTION_CANCEL_PLAN_ITEM, {id = 1}, {farmId = 1}), false,
    "repeated cancellation rejected")
equal(balance, chargedBalance + trainingRefund, "repeated cancellation gives no second refund")
equal(S.executeServerAction(O.ACTION_CANCEL_PLAN_ITEM, {id = 4}, {farmId = 1}), true,
    "running installation cancelled")
equal(record.equipment.lift, nil, "cancelled installation adds no equipment")
equal(balance, openingBalance - craneRefund, "installation refunded at saved price")
equal(record.plan[1].id, 5, "unrelated installation remains")
equal(S.executeServerAction(O.ACTION_CANCEL_PLAN_ITEM, {id = 5}, {farmId = 1}), true,
    "last installation cancelled")
equal(balance, openingBalance, "all cancelled payments returned")

config.SALARY_MULTIPLIER = 1
equal(S.update(O.STATE_MODULE, 1, function(data) data.staff.mechanic = 1 end), true,
    "existing employee prepared")
equal(S.executeServerAction(O.ACTION_START_PLAN, {items = {
    {kind = "train", target = "mechanic"}, {kind = "train", target = "mechanic"}
}}, {farmId = 1}), true, "training chain started")
local runningId, queuedId = record.plan[1].id, record.plan[2].id
local runningCost = record.plan[1].cost
equal(S.executeServerAction(O.ACTION_CANCEL_PLAN_ITEM, {id = queuedId}, {farmId = 1}), true,
    "waiting training still cancellable")
equal(record.plan[1].id, runningId, "cancelling queued training keeps running training")
equal(balance, openingBalance - runningCost, "only queued payment refunded")
equal(S.executeServerAction(O.ACTION_CANCEL_PLAN_ITEM, {id = runningId}, {farmId = 1}), true,
    "running training cancelled")
equal(record.staff.mechanic, 1, "training cancellation preserves attained level")
equal(balance, openingBalance, "running training fully refunded")
equal(#record.plan, 0, "cancelled plan is empty")

updates = {}
S.flushPendingSync()
equal(#updates, 1, "cancellation queues farm synchronization")
stream = {}
updates[1]:writeStream(stream)
isServer = false
ADS_WorkshopStateSyncEvent.emptyNew():readStream(stream, {getIsServer = function() return true end})
equal(stream.cursor, #stream, "cancellation stream fully consumed")
equal(#O.getRecord(1).plan, 0, "client receives cancelled plan")
equal(O.getRecord(1).staff.mechanic, 1, "client retains attained level")
isServer = true
config.SALARY_MULTIPLIER = 0
environment.currentMonotonicDay = environment.currentMonotonicDay + 10
O.processServer()
equal(#O.getRecord(1).plan, 0, "cancelled procedures stay removed after their deadlines")
equal(O.getRecord(1).staff.mechanic, 1, "cancelled training never grants its level")
equal(O.getRecord(1).equipment.lift, nil, "cancelled installation never grants equipment")
-- Disabling management preserves purchases and freezes paid upgrades across
-- month changes, saves and client sync; re-enabling resumes their remainder.
config.SALARY_MULTIPLIER = 1
equal(S.update(O.STATE_MODULE, 1, function(data)
    data.staff.bodyworker = 2
    data.equipment.crane = true
end), true, "existing staff and equipment prepared")
local composition = S.serializeData({staff = O.getRecord(1).staff, equipment = O.getRecord(1).equipment})
equal(S.executeServerAction(O.ACTION_START_PLAN, {items = {
    {kind = "train", target = "mechanic"}, {kind = "buy", target = "lift"}
}}, {farmId = 1}), true, "upgrades prepared before disabling management")
local beforeDisable = balance
local now = O.getPlanAbsoluteHours()
local remaining = O.getRecord(1).plan[1].untilHours - now
local oldContext = W.getContext(AdvancedDamageSystem.WORKSHOP.OWN, vehicle)
config.MANAGEMENT_ENABLED = false
ADS_Config.notifyConfigValuesChanged()
record = O.getRecord(1)
equal(record.managementPausedAtHours, now, "toggle immediately freezes plans")
equal(record.staff.mechanic, 1, "stored staff remains unchanged")
equal(record.equipment.lift, nil, "stored equipment remains unchanged")
for _, role in ipairs(O.getRoles()) do
    equal(O.getStaffLevel(record, role), O.MAX_LEVEL, "effective staff fully trained")
end
for _, equipmentId in ipairs(O.getEquipmentIds()) do
    equal(O.hasEquipment(record, equipmentId), true, "effective equipment available")
end
equal(O.getMonthlySalary(record), 0, "disabled staff has no wages")
equal(W.getContext(AdvancedDamageSystem.WORKSHOP.OWN, vehicle) ~= oldContext, true,
    "toggle invalidates cached effects")
equal(S.executeServerAction(O.ACTION_START_PLAN, {items = {
    {kind = "sell", target = "lift"}
}}, {farmId = 1}), false, "server rejects changes to virtual equipment")
equal(S.executeServerAction(O.ACTION_CANCEL_PLAN_ITEM, {id = record.plan[1].id}, {farmId = 1}),
    false, "server rejects changes to paused plan")
equal(S.executeServerAction(O.ACTION_SET_SETTING,
    {key = O.SETTINGS.PARTS_SOURCE, value = O.PARTS_SOURCES.BUY}, {farmId = 1}),
    true, "parts setting remains available")
equal(S.executeServerAction(O.ACTION_SET_SETTING,
    {key = O.SETTINGS.REMOVED_PARTS, value = O.REMOVED_PARTS.SELL}, {farmId = 1}),
    true, "removed-parts preference uses the shared state action")
page:buildManageData()
equal(#page.manageSections, 1, "staff and equipment sections hidden")
equal(#page.manageSections[1].rows, 2, "info block remains above settings")
equal(page.manageSections[1].rows[1].template, "infoBlockTemplate", "warning uses black info block")
local settings = page.manageSections[1].rows[2].settings
equal(#settings, 3, "parts source, used parts and removed-parts settings remain")
equal(settings[2].key, O.SETTINGS.USED_PARTS, "used parts setting remains")
equal(settings[2].disabled, false, "virtual storekeeper unlocks used parts")
equal(settings[1].key, O.SETTINGS.PARTS_SOURCE, "parts source remains")
equal(settings[1].disabled, false, "virtual storekeeper unlocks parts source")
equal(settings[3].key, O.SETTINGS.REMOVED_PARTS, "removed-parts setting remains")
equal(settings[3].disabled, false, "virtual storekeeper unlocks removed-parts setting")
equal(#page.planSections, 0, "paused upgrade plan hidden")
environment.currentMonotonicDay = environment.currentMonotonicDay + 60
environment.currentYear = environment.currentYear + 1
O.processServer()
equal(balance, beforeDisable, "disabled months charge no salary")
equal(O.getRecord(1).staff.mechanic, 1, "paused training grants no levels")
equal(O.getRecord(1).equipment.lift, nil, "paused installation grants no equipment")
equal(S.saveToXMLFile(), true, "paused state saved")
equal(S.loadFromXMLFile(), true, "paused state reloaded")
equal(O.getRecord(1).managementPausedAtHours, now, "pause survives save/load")
equal(O.getRemovedPartsMode(O.getRecord(1)), O.REMOVED_PARTS.SELL, "sale mode survives save/load")
joining = {}
S.synchronize({sendEvent = function(_, event) joining[#joining + 1] = event end})
stream = {}
joining[1]:writeStream(stream)
isServer = false
ADS_WorkshopStateSyncEvent.emptyNew():readStream(stream, {getIsServer = function() return true end})
equal(stream.cursor, #stream, "paused state stream fully consumed")
equal(O.getRecord(1).managementPausedAtHours, now, "client receives pause")
equal(O.getRemovedPartsMode(O.getRecord(1)), O.REMOVED_PARTS.SELL, "joining client receives sale mode")
equal(O.getStaffLevel(O.getRecord(1), "mechanic"), 3, "client uses effective level")
isServer = true
config.MANAGEMENT_ENABLED = true
ADS_Config.notifyConfigValuesChanged()
record = O.getRecord(1)
equal(record.managementPausedAtHours, nil, "re-enabling clears pause")
equal(O.getStaffLevel(record, "mechanic"), 1, "original staff restored")
equal(O.hasEquipment(record, "lift"), false, "original equipment restored")
equal(S.serializeData({staff = record.staff, equipment = record.equipment}), composition,
    "entire purchased composition restored exactly")
equal(record.plan[1].untilHours - O.getPlanAbsoluteHours(), remaining, "training remainder restored")
equal(balance, beforeDisable, "re-enabling charges no back pay")
page:buildManageData()
equal(#page.manageSections, 3, "management sections restored")
equal(#page.manageSections[1].rows[2].settings, 4, "management settings restored")
equal(record.settings[O.SETTINGS.REMOVED_PARTS], O.REMOVED_PARTS.SELL, "preference stays saved without staff")
equal(O.getRemovedPartsMode(record), O.REMOVED_PARTS.KEEP, "no hired storekeeper means keeping parts")
environment.currentMonotonicDay = environment.currentMonotonicDay + remaining / 24
O.processServer()
equal(O.getRecord(1).staff.mechanic, 2, "resumed training completes normally")
equal(O.getRecord(1).equipment.lift, true, "resumed installation completes normally")
environment.currentPeriod = environment.currentPeriod + 1
O.processServer()
equal(balance, beforeDisable - O.getMonthlySalary(O.getRecord(1)), "normal wages resume")

-- Contractor pauses only the internal roster and its paid plans. Equipment,
-- save/load and client snapshots continue through the same state module.
local function setHours(hours)
    environment.currentMonotonicDay = math.floor(hours / 24)
    environment.dayTime = (hours % 24) * 3600000
end
local function setModes(management, contractor)
    config.MANAGEMENT_ENABLED = management
    config.CONTRACTOR_STAFF_ENABLED = contractor
    ADS_Config.notifyConfigValuesChanged()
end
local function prepareContractorPlan()
    g_modIsLoaded = {FS25_TheContractor = true}
    setModes(true, false)
    setHours(2400)
    environment.currentYear, environment.currentPeriod = 10, 1
    equal(S.update(O.STATE_MODULE, 1, function(data)
        data.staff = {mechanic = 1, bodyworker = 2}
        data.equipment, data.plan, data.bays = {}, {}, {}
        data.nextPlanId, data.paidMonth = 1, O.getMonthIndex()
        data.managementPausedAtHours, data.staffPausedAtHours = nil, nil
    end), true, "prepare saved ADS roster")
    equal(S.executeServerAction(O.ACTION_START_PLAN, {items = {
        {kind = "train", target = "mechanic"},
        {kind = "buy", target = "lift"},
        {kind = "hire", target = "diagnostician"},
        {kind = "train", target = "diagnostician"}
    }}, {farmId = 1}), true, "prepare mixed equipment and staff plan")
    return balance
end

g_modIsLoaded = nil
equal(O.isContractorInstalled(), false, "missing mod registry is safe")
config.CONTRACTOR_STAFF_ENABLED = true
equal(O.isContractorStaffEnabled(), false, "default preference alone enables no integration")
equal(O.isInternalStaffEnabled(), true, "ADS staff stays active without Contractor")
local contractorBalance = prepareContractorPlan()
setHours(2406)
setModes(true, true)
record = O.getRecord(1)
equal(record.staffPausedAtHours, 2406, "external mode pauses staff at toggle time")
equal(record.managementPausedAtHours, nil, "equipment has no global pause")
equal(record.staff.mechanic, 1, "stored mechanic is not transferred or removed")
equal(record.staff.bodyworker, 2, "other stored professions are preserved")
equal(O.getStaffLevel(record, "mechanic"), 0, "saved staff grants no external-mode benefits")
equal(O.getMonthlySalary(record), 0, "saved staff draws no salary")
local preservedPlan = S.serializeData({record.plan[1], record.plan[3], record.plan[4]})
for _, kind in ipairs({"hire", "train", "fire"}) do
    local ok, reason = S.executeServerAction(O.ACTION_START_PLAN,
        {items = {{kind = kind, target = "mechanic"}}}, {farmId = 1})
    equal(ok, false, "external mode rejects internal " .. kind)
    equal(reason, "ownStaffManagedByContractor", "rejected staff action explains external management")
end
equal(S.executeServerAction(O.ACTION_CANCEL_PLAN_ITEM, {id = record.plan[1].id}, {farmId = 1}),
    false, "paused staff plans cannot be cancelled")
equal(S.executeServerAction(O.ACTION_START_PLAN, {items = {
    {kind = "buy", target = "crane"}
}}, {farmId = 1}), true, "equipment can still be purchased")
equal(S.executeServerAction(O.ACTION_CANCEL_PLAN_ITEM,
    {id = O.getRecord(1).plan[5].id}, {farmId = 1}), true, "equipment plans can still be cancelled")
equal(balance, contractorBalance, "cancelled equipment refunds its payment")
setHours(2880)
environment.currentPeriod = 3
O.processServer()
record = O.getRecord(1)
equal(record.equipment.lift, true, "equipment installation completes during external management")
equal(S.serializeData(record.plan), preservedPlan, "running and queued staff plans remain unchanged")
equal(balance, contractorBalance, "paused months incur no ADS wages")
page:buildManageData()
equal(page.manageSections[2].cards[1].status, "Staff unavailable", "GUI explains missing provider")
equal(page.manageSections[2].cards[1].actionEnabled, false, "GUI disables navigation when Contractor menu is unavailable")
equal(page.planSections[1].rows[1].running, false, "paused staff has no progress spinner")
equal(page.planSections[1].rows[1].planId, nil, "paused staff has no cancel button")
equal(page.planSummary.salary, "0/month", "GUI forecasts no internal wages")

equal(S.saveToXMLFile(), true, "paused staff saved")
equal(S.loadFromXMLFile(), true, "paused staff restored")
equal(O.getRecord(1).staffPausedAtHours, 2406, "staff pause survives save/load")
joining = {}
S.synchronize({sendEvent = function(_, event) joining[#joining + 1] = event end})
stream = {}
joining[1]:writeStream(stream)
isServer = false
ADS_WorkshopStateSyncEvent.emptyNew():readStream(stream, {getIsServer = function() return true end})
equal(stream.cursor, #stream, "paused-state stream fully consumed")
equal(O.getRecord(1).staffPausedAtHours, 2406, "client receives exact staff pause")
equal(O.getRecord(1).staff.bodyworker, 2, "client receives preserved internal roster")
isServer = true
setModes(true, false)
record = O.getRecord(1)
equal(record.staffPausedAtHours, nil, "switching back clears staff pause")
equal(O.getStaffLevel(record, "mechanic"), 1, "original mechanic is effective again")
equal(record.plan[1].untilHours - O.getPlanAbsoluteHours(), 42, "training resumes with original remainder")
equal(record.plan[2].untilHours - O.getPlanAbsoluteHours(), 18, "hiring resumes with original remainder")
equal(record.plan[3].status, "waiting", "queued training still waits for hire")
equal(balance, contractorBalance, "switching back incurs no back pay")
environment.currentPeriod = 4
O.processServer()
equal(balance, contractorBalance - O.getMonthlySalary(record), "normal payroll resumes next month")
setHours(2922)
O.processServer()
equal(O.getRecord(1).staff.mechanic, 2, "resumed training finishes")
equal(O.getRecord(1).staff.diagnostician, 1, "resumed hiring finishes")

-- Full management disable takes precedence. Every overlap order preserves
-- the same remainder, without applying the shared pause to staff twice.
for _, fullFirst in ipairs({false, true}) do
    contractorBalance = prepareContractorPlan()
    setHours(2406)
    if fullFirst then setModes(false, false) else setModes(true, true) end
    setHours(2412)
    setModes(false, true)
    equal(O.isContractorStaffEnabled(), false, "global disable overrides external management")
    equal(O.getStaffLevel(O.getRecord(1), "mechanic"), 3, "global disable retains virtual full staff")
    setHours(2880)
    environment.currentPeriod = 5
    O.processServer()
    equal(S.saveToXMLFile(), true, "overlapping pauses saved")
    equal(S.loadFromXMLFile(), true, "overlapping pauses restored")
    setModes(true, true)
    record = O.getRecord(1)
    local equipmentRemainder = fullFirst and 18 or 12
    equal(record.plan[2].untilHours - O.getPlanAbsoluteHours(), equipmentRemainder,
        "equipment resumes only its global pause")
    setHours(2904)
    O.processServer()
    equal(O.getRecord(1).equipment.lift, true, "equipment progresses while staff stays paused")
    -- Removing the mod restores ADS staff without erasing the saved preference.
    g_modIsLoaded.FS25_TheContractor = false
    ADS_Config.notifyConfigValuesChanged()
    record = O.getRecord(1)
    equal(config.CONTRACTOR_STAFF_ENABLED, true, "removing mod preserves integration preference")
    equal(O.isInternalStaffEnabled(), true, "removing mod restores internal staff")
    equal(record.plan[1].untilHours - O.getPlanAbsoluteHours(), 42, "overlap counts each paused hour once")
    equal(record.plan[2].untilHours - O.getPlanAbsoluteHours(), 18, "paused hire remainder survives overlap")
    equal(balance, contractorBalance, "overlap and mod removal incur no wages")
end

contractorBalance = prepareContractorPlan()
setHours(2406)
setModes(true, true)
setHours(2412)
setModes(false, true)
setHours(2880)
setModes(false, false)
setModes(true, false)
equal(O.getRecord(1).plan[1].untilHours - O.getPlanAbsoluteHours(), 42,
    "disabling Contractor during global pause preserves staff remainder")
equal(O.getRecord(1).plan[2].untilHours - O.getPlanAbsoluteHours(), 12,
    "disabling Contractor during global pause preserves equipment remainder")
equal(balance, contractorBalance, "nested mode changes never charge back pay")

-- A prerequisite can follow its dependent in the saved plan. A change to
-- the time multiplier can also let a later hire finish before installation.
S.reset()
local function plan(items)
    return S.executeServerAction(O.ACTION_START_PLAN, {items = items}, {farmId = 1})
end
local function cancel(id)
    return S.executeServerAction(O.ACTION_CANCEL_PLAN_ITEM, {id = id}, {farmId = 1})
end
config.UPGRADE_TIME_MULTIPLIER, config.EQUIPMENT_PRICE_MULTIPLIER = 1, 1
equal(plan({{kind = "buy", target = "partsStorage"}, {kind = "hire", target = "storekeeper"},
    {kind = "hire", target = "mechanic"}, {kind = "train", target = "mechanic"},
    {kind = "hire", target = "bodyworker"}, {kind = "buy", target = "lift"}}),
    true, "same plan can hire the mechanic in any position")
local paid = balance
equal(S.saveToXMLFile(), true, "dependent plan saved")
equal(S.loadFromXMLFile(), true, "dependent plan restored")
record = O.getRecord(1)
local savedPlan = S.serializeData(record.plan)
equal(cancel(3), false, "cannot cancel mechanic before dependent hires")
setModes(true, true)
equal(cancel(1), false, "paused storekeeper still requires storage")
equal(S.serializeData(record.plan), savedPlan, "rejections preserve deadlines and paid training")
equal(balance, paid, "rejections do not refund training or equipment")
setModes(true, false)
equal(cancel(2), true, "storekeeper hire can be cancelled")
equal(cancel(3), false, "remaining bodyworker still requires mechanic")
equal(cancel(1), true, "storage no longer needed")
equal(cancel(5), true, "last dependent hire cancelled")
equal(cancel(3), true, "mechanic and its queued training now cancellable")
equal(#record.plan, 1, "unrelated equipment still installing")
equal(cancel(6), true, "unrelated installation remains cancellable")
equal(balance, contractorBalance, "only cancelled items refunded at original cost")
equal(plan({{kind = "hire", target = "mechanic"}, {kind = "buy", target = "partsStorage"}}),
    true, "slow prerequisites ordered")
config.UPGRADE_TIME_MULTIPLIER = 0
equal(plan({{kind = "hire", target = "storekeeper"}}), true, "later hire completes immediately")
equal(record.staff.storekeeper, 1, "hire already finished")
equal(cancel(7), false, "active storekeeper needs the mechanic")
equal(cancel(8), false, "active storekeeper needs storage")
setHours(2904)
O.processServer()
equal(record.staff.mechanic, 1, "protected mechanic completes")
equal(record.equipment.partsStorage, true, "protected storage completes")
equal(plan({{kind = "fire", target = "storekeeper"}}), true, "confirmed dismissal releases prerequisites")
paid = balance
local accepted, reason = plan({{kind = "fire", target = "mechanic"}, {kind = "hire", target = "diagnostician"}})
equal(accepted, false, "cannot use a dismissed mechanic for a later hire")
equal(reason, "ownPlanNeedsMechanic", "missing mechanic reported")
equal(balance, paid, "rejected plan charges no severance")
equal(record.staff.mechanic, 1, "rejected plan leaves mechanic employed")
equal(record.staff.diagnostician, nil, "rejected plan grants no specialist")
print("Own workshop plan time: " .. assertions .. " assertions passed")

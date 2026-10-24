-- Calendar scaling stays consistent across queue limits, forecasts and badges.
-- Run: python tests/run_tests.py ADS_DealerQueueTest.lua
local assertions = 0
local function equal(actual, expected, message)
    assertions = assertions + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function near(actual, expected, message)
    assertions = assertions + 1
    assert(math.abs(actual - expected) < 0.000001, message)
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
AdvancedDamageSystem = {}
addModEventListener = function() end
g_i18n = {getText = function(_, key) return key end}
local environment = {currentPeriod = 6, currentDay = 1, daysPerPeriod = 3}
g_currentMission = {environment = environment}
ADS_Maintenance = {PROCEDURE_TYPES = {INSPECTION = "inspection"}}
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
dofile("scripts/core/workshop/ADS_DealerWorkshop.lua")

local W, Q = ADS_Workshop, ADS_DealerQueue
local config = ADS_Config.MAINTENANCE.DEALER_QUEUE
local ctx = {features = {seasonalQueue = true}}
local inspection = {type = "inspection"}
local function queueBadge()
    for _, badge in ipairs(W.collectBadges(ctx)) do
        if badge.id == "dealerQueue" then return badge end
    end
    error("dealer queue badge missing")
end
config.DAILY_VARIATION = 0
for _, sample in ipairs({{1, 4}, {2, 8}, {3, 12}, {6, 12}, {28, 12}}) do
    environment.daysPerPeriod = sample[1]
    near(Q.getQueueHours(Q.KIND_WORK), sample[2], "peak work queue")
    near(Q.getQueueHours(Q.KIND_INSPECTION), sample[2] / 24, "inspection scales equally")
    near(W.collectStartDelay(ctx, nil, {quotes = {{type = "repair"}}}),
        sample[2], "work delay uses scaled queue")
    near(W.collectStartDelay(ctx, nil, {quotes = {inspection}}),
        sample[2] / 24, "inspection delay uses scaled queue")
    near(W.collectStartDelay(ctx, nil, {quotes = {inspection}, followUpPlanned = true}),
        sample[2], "follow-up forecast includes whole scaled queue")
    equal(queueBadge().tone, W.BADGE_TONES.WARNING, "peak stays a long queue")
end

config.DAILY_VARIATION = 0.3
for period = 1, 12 do
    environment.currentPeriod = period
    for day = 1, 5 do
        environment.currentDay = day
        environment.daysPerPeriod = 3
        local work = Q.getQueueHours(Q.KIND_WORK)
        local inspectionHours = Q.getQueueHours(Q.KIND_INSPECTION)
        local tone = queueBadge().tone
        environment.daysPerPeriod = 1
        near(Q.getQueueHours(Q.KIND_WORK), work / 3, "daily work variation scales")
        near(Q.getQueueHours(Q.KIND_INSPECTION), inspectionHours / 3,
            "daily inspection variation scales")
        equal(queueBadge().tone, tone, "calendar keeps seasonal badge tone")
    end
end
config.DAILY_VARIATION = 0
environment.daysPerPeriod = 1
environment.currentPeriod = 10
near(Q.getQueueHours(Q.KIND_WORK), 0.11, "winter minimum also shrinks")
equal(queueBadge().tone, W.BADGE_TONES.NEUTRAL, "winter queue stays short")
near(Q.getQueueHours(Q.KIND_INSPECTION), 0, "zero inspection queue preserved")
environment.currentPeriod = 6
config.WORK_HOURS[6] = 100
config.INSPECTION_HOURS[6] = 100
near(Q.getQueueHours(Q.KIND_WORK), 4, "work maximum shrinks")
near(Q.getQueueHours(Q.KIND_INSPECTION), 1 / 6, "inspection maximum shrinks")

local heldUntil
ADS_Maintenance.setWorkOrderHold = function(_, _, untilHours) heldUntil = untilHours end
W.getAbsoluteHours = function() return 100 end
W.emit(W.EVENTS.PROCEDURE_COMPLETED, ctx, {isServer = true},
    {followUpRepair = 1, procedures = {inspection}}, inspection)
near(heldUntil, 100 + 4 - 1 / 6, "follow-up holds only remaining scaled queue")
near(W.collectStartDelay(ctx, nil, {quotes = {{type = "repair"}},
    options = {Q.EXPRESS_OPTION_ID}}), 0, "express skips queue")
near(W.collectStartDelay({features = {}}, nil, {quotes = {{type = "repair"}}}),
    0, "other workshops unaffected")
config.ENABLED = false
near(Q.getQueueHours(Q.KIND_WORK), 0, "disabled queue stays zero")
equal(#W.collectBadges(ctx), 0, "disabled queue hides badge")
print(string.format("ADS_DealerQueueTest: %d assertions passed", assertions))

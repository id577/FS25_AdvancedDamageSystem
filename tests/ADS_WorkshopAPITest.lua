-- Workshop API tests for scripts/core/workshop/ADS_Workshop.lua: type, parameter,
-- modifier, rule, quote adjuster and event registries plus the schedule.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_WorkshopAPITest.lua")
local function assertEqual(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

AdvancedDamageSystem = {
    STATUS = {
        READY = "ads_spec_state_ready",
        INSPECTION = "ads_spec_state_inspection",
        MAINTENANCE = "ads_spec_state_maintenance",
        REPAIR = "ads_spec_state_repair",
        BROKEN = "ads_spec_state_broken"
    },
    INSPECTION_TYPES = {
        VISUAL = "ads_spec_inspection_types_visual",
        STANDARD = "ads_spec_inspection_types_standard",
        COMPLETE = "ads_spec_inspection_types_complete"
    },
    PART_TYPES = {
        OEM = "ads_spec_part_types_oem",
        USED = "ads_spec_part_types_used",
        AFTERMARKET = "ads_spec_part_types_aftermarket",
        PREMIUM = "ads_spec_part_types_premium"
    },
    sanitizeNumber = function(value, fallback, minimum, maximum)
        value = tonumber(value) or fallback or 0
        if minimum then value = math.max(value, minimum) end
        if maximum then value = math.min(value, maximum) end
        return value
    end
}

g_currentMission = {
    environment = {dayTime = 18 * 3600000, currentDay = 5, currentPeriod = 3, currentYear = 2027},
    missionInfo = {timeScale = 1}
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")

-- Type registry.
assertEqual(ADS_Workshop.getTypeKey(AdvancedDamageSystem.WORKSHOP.MOBILE), "MOBILE", "type key lookup")
assertEqual(ADS_Workshop.isValidType("bogus"), false, "invalid type rejected")
assertEqual(ADS_Workshop.getTypes()[3].key, "OWN", "types ordered by order field")

-- Parameter resolution: name:CATEGORY -> name -> default.
ADS_Workshop.registerParameter("smokeParam", {default = 7})
local ctx = ADS_Workshop.getContext(AdvancedDamageSystem.WORKSHOP.MOBILE, nil)
assertEqual(ADS_Workshop.getValue(ctx, "smokeParam"), 7, "parameter default")
assertEqual(ADS_Workshop.getValue(ctx, "smokeParam", "fluid"), 7, "category falls back to default")
assertEqual(ADS_Workshop.getLaborRate(ctx),
    ADS_Config.MAINTENANCE.WORKSHOP.TYPES.MOBILE.pricing.laborRatePerHour,
    "mobile labor rate from type definition")
assertEqual(ADS_Workshop.getDurationMultiplier(ctx, "fluid"), 1, "duration multiplier")

-- Modifier ops in priority order.
ADS_Workshop.registerModifierProvider("smokeProvider", function(providerCtx)
    return {
        {id = "b", priority = 10, source = "smoke", effects = {
            {param = "smokeParam", op = "mul", value = 2},
            {param = "smokeParam", category = "fluid", op = "add", value = 5},
            {feature = "quickFix", op = "enable"}
        }},
        {id = "a", priority = 10, source = "smoke", effects = {
            {param = "smokeParam", op = "min", value = 20},
            {param = "priceMultiplier", op = "max", value = 1.0}
        }}
    }
end)
ctx = ADS_Workshop.getContext(AdvancedDamageSystem.WORKSHOP.MOBILE, nil)
assertEqual(ADS_Workshop.getValue(ctx, "smokeParam"), 40, "modifiers apply by priority then id (min then mul)")
assertEqual(ADS_Workshop.getValue(ctx, "smokeParam", "fluid"), 45, "category effect composes on the generic value")
assertEqual(ADS_Workshop.hasFeature(ctx, "quickFix"), true, "feature enabled by modifier")
assertEqual(ADS_Workshop.getPriceMultiplier(ctx), 1.0, "max caps the price multiplier")

-- Schedule: 18:00 with 8-19 dealer hours is open; 2h of work takes 15h.
assertEqual(ADS_Workshop.isOpen(AdvancedDamageSystem.WORKSHOP.DEALER), true, "dealer open at 18:00")
assertEqual(ADS_Workshop.getCalendarDurationHours(AdvancedDamageSystem.WORKSHOP.DEALER, 2 * 3600000), 15, "work crosses the closing hour")
assertEqual(ADS_Workshop.isAlwaysAvailable(AdvancedDamageSystem.WORKSHOP.MOBILE), true, "mobile runs 24/7")
assertEqual(ADS_Workshop.getCalendarDurationHours(AdvancedDamageSystem.WORKSHOP.MOBILE, 2 * 3600000), 2, "always available skips the closed hours")

-- Access rules.
local ok, reason = ADS_Workshop.checkProcedure(ctx, nil, {}, {
    category = "fluid", equipmentLevel = 1, features = {"quickFix"}
})
assertEqual(ok, true, "rules pass for the mobile equipment level")
ok, reason = ADS_Workshop.checkProcedure(ctx, nil, {}, {category = "fluid", equipmentLevel = 3})
assertEqual(reason, "workshopEquipmentInsufficient", "equipment rule reports its reason")
ok, reason = ADS_Workshop.checkProcedure(ctx, nil, {}, {category = "fluid", features = {"vehicleCleaning"}})
assertEqual(reason, "workshopFeatureMissing", "feature rule reports its reason")
ok, reason = ADS_Workshop.checkProcedure(ctx, nil, {}, {category = "fluid", features = {"vehicleCleaning"},
    featureReason = "additionalWorksNotOffered"})
assertEqual(reason, "additionalWorksNotOffered", "feature rule reports the work's own reason")

-- Quote adjusters and lifecycle events.
local lines = ADS_Workshop.collectQuoteAdjustmentLines(ctx, nil, {}, {price = 100})
assertEqual(#lines, 0, "no adjusters registered yet")
ADS_Workshop.registerQuoteAdjuster("smokeAdjuster", {priority = 10, adjust = function(adjustCtx, vehicle, procedure, quote)
    return {{id = "smoke", labelKey = "smoke", kind = "discount", amount = -10}}
end})
lines = ADS_Workshop.collectQuoteAdjustmentLines(ctx, nil, {}, {price = 100})
assertEqual(lines[1].amount, -10, "adjuster line collected")

local received = nil
local listener = function(...)
    received = {...}
end
ADS_Workshop.addListener(ADS_Workshop.EVENTS.WORK_ORDER_FINISHED, listener)
ADS_Workshop.emit(ADS_Workshop.EVENTS.WORK_ORDER_FINISHED, ctx, "vehicle", "order", "completed")
assertEqual(received[4], "completed", "event delivered to the listener")
assertEqual(ADS_Workshop.removeListener(ADS_Workshop.EVENTS.WORK_ORDER_FINISHED, listener), true, "listener removed")

-- Type detection and request resolution.
assertEqual(
    ADS_Workshop.detectWorkshopType({isMobileWorkshop = true}),
    AdvancedDamageSystem.WORKSHOP.MOBILE,
    "workshop screen detection"
)
local resolved, resolveError = ADS_Workshop.resolveRequestedType(nil, "bogus", nil)
assertEqual(resolved, nil, "invalid requested type rejected")
assertEqual(resolveError, "invalidWorkshopType", "request rejection reason")
assertEqual(
    ADS_Workshop.resolveRequestedType(nil, "DEALER", nil),
    AdvancedDamageSystem.WORKSHOP.DEALER,
    "a registry key request resolves to the canonical id"
)
assertEqual(ADS_Workshop.normalizeType("OWN"), AdvancedDamageSystem.WORKSHOP.OWN, "key normalizes to id")
assertEqual(ADS_Workshop.normalizeType("bogus"), nil, "unknown type does not normalize")

-- Context signatures track values, features and modifiers.
local baseSignature = ADS_Workshop.getContextSignature(ctx)
assertEqual(baseSignature, ADS_Workshop.getContextSignature(ctx), "signature is stable")
local otherSignature = ADS_Workshop.getContextSignature(
    ADS_Workshop.getContext(AdvancedDamageSystem.WORKSHOP.OWN, nil)
)
assertEqual(baseSignature ~= otherSignature, true, "signature changes with the type")

-- Progress rules gate the work order after the schedule rule.
local progressReason = nil
ADS_Workshop.registerProgressRule("smokeQueue", {priority = 10, check = function()
    return false, "workshopQueueFull"
end})
local progressOk, queueReason = ADS_Workshop.canProgressWorkOrder(
    ADS_Workshop.getContext(AdvancedDamageSystem.WORKSHOP.MOBILE, nil),
    nil,
    {}
)
assertEqual(progressOk, false, "a progress rule can stop the order")
assertEqual(queueReason, "workshopQueueFull", "the progress rule reason is reported")

-- startDelayHours shifts the work time start; zero keeps the old results.
local delayCtx = ADS_Workshop.getContext(AdvancedDamageSystem.WORKSHOP.DEALER, nil)
assertEqual(
    ADS_Workshop.getCalendarDurationHours(delayCtx, 2 * 3600000),
    15,
    "no delay keeps the dealer calendar duration"
)
ADS_Workshop.registerModifierProvider("smokeDelayProvider", function()
    return {{id = "smokeDelay", priority = 5, effects = {
        {param = "startDelayHours", op = "add", value = 3}
    }}}
end)
delayCtx = ADS_Workshop.getContext(AdvancedDamageSystem.WORKSHOP.DEALER, nil)
assertEqual(
    ADS_Workshop.getCalendarDurationHours(delayCtx, 2 * 3600000),
    16,
    "the start delay is added to the calendar duration"
)

-- The mobile workshop screen sets both vanilla flags; the mobile one wins.
assertEqual(
    ADS_Workshop.detectWorkshopType({isOwnWorkshop = true, isMobileWorkshop = true}),
    AdvancedDamageSystem.WORKSHOP.MOBILE,
    "the mobile screen flags take priority over the own workshop flag"
)

-- Forced completion passes ignoreSchedule instead of opening the workshop:
-- only the schedule check is skipped, the progress rules still run and see
-- the options.
g_currentMission.environment.dayTime = 23 * 3600000
ADS_Workshop.registerProgressRule("smokeQueue", {priority = 10, check = function(ruleCtx, ruleVehicle, workOrder, options)
    return type(options) == "table" and options.ignoreSchedule == true, "workshopQueueFull"
end})
local closedCtx = ADS_Workshop.getContext(AdvancedDamageSystem.WORKSHOP.DEALER, nil)
local closedOk, closedReason = ADS_Workshop.canProgressWorkOrder(closedCtx, nil, {})
assertEqual(closedOk, false, "a closed workshop stops the order")
assertEqual(closedReason, "workshopClosed", "the schedule reason is reported first")
local forcedOk = ADS_Workshop.canProgressWorkOrder(closedCtx, nil, {}, {ignoreSchedule = true})
assertEqual(forcedOk, true, "ignoreSchedule skips the schedule but keeps the progress rules")
g_currentMission.environment.dayTime = 18 * 3600000

-- The working hours live in the context parameters; closeHour <= openHour
-- marks a shift running through the midnight.
ADS_Workshop.registerModifierProvider("smokeScheduleProvider", function()
    return {{id = "smokeSchedule", priority = 5, effects = {
        {param = "openHour", op = "set", value = 20},
        {param = "closeHour", op = "set", value = 4}
    }}}
end)
local nightCtx = ADS_Workshop.getContext(AdvancedDamageSystem.WORKSHOP.DEALER, nil)
assertEqual(ADS_Workshop.isOpen(nightCtx, 18 * 3600000), false, "a midnight shift is closed between its hours")
assertEqual(ADS_Workshop.isOpen(nightCtx, 21 * 3600000), true, "a midnight shift is open after its opening hour")
assertEqual(ADS_Workshop.isOpen(nightCtx, 2 * 3600000), true, "a midnight shift is open before its closing hour")

-- The environment messages drive the context cache and the time events.
local subscriptions = {}
g_messageCenter = {
    subscribe = function(_, messageType, callback, target)
        subscriptions[#subscriptions + 1] = {
            messageType = messageType, callback = callback, target = target
        }
    end,
    unsubscribeAll = function(_, target)
        for index = #subscriptions, 1, -1 do
            if subscriptions[index].target == target then
                table.remove(subscriptions, index)
            end
        end
    end
}
MessageType = {HOUR_CHANGED = "h", DAY_CHANGED = "d", PERIOD_CHANGED = "p"}
g_currentMission.getIsServer = function() return true end
assertEqual(ADS_Workshop.attachMessageCenter(), true, "the time messages are subscribed")
assertEqual(#subscriptions, 3, "hour, day and period messages are subscribed")
local publishedTimeEvents = {}
ADS_Workshop.addListener(ADS_Workshop.EVENTS.DAY_CHANGED, function(timeInfo)
    publishedTimeEvents[#publishedTimeEvents + 1] = timeInfo
end)
local beforeTimeEvent = ADS_Workshop.getContext(AdvancedDamageSystem.WORKSHOP.DEALER, nil)
for _, subscription in ipairs(subscriptions) do
    if subscription.messageType == MessageType.DAY_CHANGED then
        subscription.callback(subscription.target)
    end
end
assertEqual(#publishedTimeEvents, 1, "the day change emits its time event")
assertEqual(publishedTimeEvents[1].hour ~= nil, true, "the time event carries the time info")
assertEqual(
    ADS_Workshop.getContext(AdvancedDamageSystem.WORKSHOP.DEALER, nil) ~= beforeTimeEvent,
    true,
    "a time event drops the cached contexts"
)
ADS_Workshop.detachMessageCenter()
assertEqual(#subscriptions, 0, "detach removes the subscriptions")

-- The single money entry charges the farm account on the server.
local balanceChanges = {}
g_farmManager = {
    getFarmById = function(_, farmId)
        return farmId == 7 and {
            changeBalance = function(_, amount)
                balanceChanges[#balanceChanges + 1] = amount
            end
        } or nil
    end
}
MoneyType = {VEHICLE_RUNNING_COSTS = 10}
assertEqual(ADS_Workshop.changeFarmBalance(7, -250), true, "a farm balance change applies")
assertEqual(balanceChanges[1], -250, "the farm account is charged")
assertEqual(ADS_Workshop.changeFarmBalance(9, -250), false, "an unknown farm is rejected")
assertEqual(ADS_Workshop.changeFarmBalance(7, 0), true, "a zero change is a no-op")

-- Registry removals drop their entries, preserve the ordered registry and
-- advance the quote epoch through the context revision.
local removalRevision = ADS_Workshop.getRevision()
ADS_Workshop.registerModifierProvider("smokeRemovalProvider", function()
    return {{id = "smokeRemoval", effects = {{feature = "removalFeature", op = "enable"}}}}
end)
assertEqual(ADS_Workshop.unregisterModifierProvider("smokeRemovalProvider"), true, "modifier provider removed")
assertEqual(ADS_Workshop.unregisterModifierProvider("smokeRemovalProvider"), false, "missing modifier provider rejected")
assertEqual(ADS_Workshop.getRevision(), removalRevision + 2, "modifier registration and removal revise contexts")

ADS_Workshop.registerRule("smokeRemovalRule", {priority = 1, check = function()
    return false, "removedRule"
end})
ok, reason = ADS_Workshop.checkProcedure(ctx, nil, {}, {})
assertEqual(reason, "removedRule", "registered removal rule is active")
assertEqual(ADS_Workshop.unregisterRule("smokeRemovalRule"), true, "rule removed")
ok, reason = ADS_Workshop.checkProcedure(ctx, nil, {}, {})
assertEqual(ok, true, "removed rule is no longer evaluated")

ADS_Workshop.registerQuoteAdjuster("smokeRemovalAdjuster", {priority = 1, adjust = function()
    return {{id = "removedAdjuster", amount = 1}}
end})
lines = ADS_Workshop.collectQuoteAdjustmentLines(ctx, nil, {}, {price = 100})
assertEqual(lines[1].id, "removedAdjuster", "registered removal adjuster is active")
assertEqual(ADS_Workshop.unregisterQuoteAdjuster("smokeRemovalAdjuster"), true, "quote adjuster removed")
lines = ADS_Workshop.collectQuoteAdjustmentLines(ctx, nil, {}, {price = 100})
assertEqual(#lines, 1, "removed quote adjuster no longer contributes")

ADS_Workshop.registerProgressRule("smokeRemovalProgress", {priority = 1, check = function()
    return false, "removedProgress"
end})
assertEqual(ADS_Workshop.unregisterProgressRule("smokeRemovalProgress"), true, "progress rule removed")
assertEqual(ADS_Workshop.unregisterProgressRule("smokeRemovalProgress"), false, "missing progress rule rejected")

-- A transfer updates the context, its signature and epoch once. A repeated
-- read with the same owner must reuse the revision and cache entry.
local ownerVehicle = {uniqueId = "smoke-owner", ownerFarmId = 1}
function ownerVehicle:getOwnerFarmId()
    return self.ownerFarmId
end
local ownerContextBefore = ADS_Workshop.getContext(AdvancedDamageSystem.WORKSHOP.OWN, ownerVehicle)
local ownerSignatureBefore = ADS_Workshop.getContextSignature(ownerContextBefore)
local ownerEpochBefore = ADS_Workshop.getQuoteEpoch()
local ownerRevisionBefore = ADS_Workshop.getRevision()
ownerVehicle.ownerFarmId = 2
local ownerContextAfter = ADS_Workshop.getContext(AdvancedDamageSystem.WORKSHOP.OWN, ownerVehicle)
assertEqual(ownerContextAfter.farmId, 2, "transferred owner is resolved")
assertEqual(ownerSignatureBefore ~= ADS_Workshop.getContextSignature(ownerContextAfter), true, "owner changes the context signature")
assertEqual(ownerEpochBefore ~= ADS_Workshop.getQuoteEpoch(), true, "owner changes the quote epoch")
assertEqual(ADS_Workshop.getRevision(), ownerRevisionBefore + 1, "owner transfer revises contexts once")
ADS_Workshop.getContext(AdvancedDamageSystem.WORKSHOP.OWN, ownerVehicle)
assertEqual(ADS_Workshop.getRevision(), ownerRevisionBefore + 1, "unchanged owner does not revise contexts again")

print("ADS_WorkshopAPITest: PASS")

ADS_DealerQueue = ADS_DealerQueue or {}

local M = ADS_DealerQueue

-- ==========================================================
--                  DEALER SEASONAL QUEUE
-- ==========================================================
--
-- Built on the workshop API only (ADS_Config.MAINTENANCE.DEALER_QUEUE):
--   - a start delay holds a new order at a workshop with the
--     "seasonalQueue" feature for the queue of the current period: the work
--     queue for an order with repair or service work, the (much shorter)
--     inspection queue for an inspection only;
--   - an inspection that plans follow-up work holds the order again when it
--     completes, for the rest of the work queue, so that work waits for its
--     workshop bay while an inspection without findings is not slowed down;
--   - the "dealerExpress" order option skips both waits for a surcharge on
--     the labor price of every procedure;
--   - a badge on the workshop type plate shows the current work queue.
--
-- The queue length is a pure function of the game period and day, so the
-- server and every client resolve the same values without shared state.

M.FEATURE = "seasonalQueue"
M.EXPRESS_OPTION_ID = "dealerExpress"
M.HOLD_LABEL = "ads_ws_hold_dealer_queue"

M.KIND_WORK = "work"
M.KIND_INSPECTION = "inspection"

-- ==========================================================
--                        QUEUE LENGTH
-- ==========================================================

local function getConfig()
    return ADS_Config.MAINTENANCE.DEALER_QUEUE or {}
end

local function isEnabled()
    return getConfig().ENABLED ~= false
end

local function getEnvironment()
    return g_currentMission ~= nil and g_currentMission.environment or nil
end

local function getPeriod()
    local environment = getEnvironment()
    local period = environment ~= nil and tonumber(environment.currentPeriod) or 1
    return math.clamp(math.floor(period or 1), 1, 12)
end

-- Deterministic day factor in [1 - variation, 1 + variation]: the classic
-- sine hash of the day number, identical on the server and the clients.
local function getDayFactor()
    local environment = getEnvironment()
    local day = environment ~= nil and tonumber(environment.currentDay) or 0
    local variation = math.clamp(tonumber(getConfig().DAILY_VARIATION) or 0, 0, 1)
    local hash = math.sin((day or 0) * 12.9898 + 78.233) * 43758.5453
    local random = hash - math.floor(hash)
    return 1 + variation * (2 * random - 1)
end

--- Queue length in game hours for the kind of order ("work" or
--- "inspection") at the current period and day.
function M.getQueueHours(kind)
    if not isEnabled() then
        return 0
    end
    local config = getConfig()
    local hoursByPeriod = kind == M.KIND_INSPECTION
        and config.INSPECTION_HOURS or config.WORK_HOURS
    local base = math.max(tonumber(hoursByPeriod ~= nil
        and hoursByPeriod[getPeriod()]) or 0, 0)
    local range = kind == M.KIND_INSPECTION
        and config.INSPECTION_HOURS_RANGE or config.WORK_HOURS_RANGE
    local minimum = math.max(tonumber(range ~= nil and range[1]) or 0, 0)
    local maximum = math.max(tonumber(range ~= nil and range[2]) or math.huge, minimum)
    return math.clamp(base * getDayFactor(), minimum, maximum)
end

local function hasQueue(ctx)
    return isEnabled() and ADS_Workshop.hasFeature(ctx, M.FEATURE)
end

local function hasExpress(options)
    for _, optionId in ipairs(options or {}) do
        if optionId == M.EXPRESS_OPTION_ID then
            return true
        end
    end
    return false
end

-- An order is an inspection order while it contains nothing but
-- inspections; any other procedure makes it a work order.
local function getOrderKind(order)
    local procedureTypes = ADS_Maintenance.PROCEDURE_TYPES
    for _, quote in ipairs(order ~= nil and order.quotes or {}) do
        local procedure = quote.procedure or quote.descriptor or quote
        if procedure ~= nil and procedure.type ~= procedureTypes.INSPECTION then
            return M.KIND_WORK
        end
    end
    return M.KIND_INSPECTION
end

-- ==========================================================
--                       QUEUE AND HOLDS
-- ==========================================================

ADS_Workshop.registerStartDelay("dealerQueue", {
    priority = 10,
    getDelay = function(ctx, vehicle, order)
        if not hasQueue(ctx) or hasExpress(order.options) then
            return 0
        end
        -- A forecast of an inspection with planned follow-up work counts the
        -- whole work queue: the inspection queue now and the rest after it.
        local kind = order.followUpPlanned == true
            and M.KIND_WORK or getOrderKind(order)
        return M.getQueueHours(kind), M.HOLD_LABEL
    end
})

-- The second wait of an inspection order: when the inspection completes and
-- the order plans follow-up work, the rest of the work queue holds that
-- work. The hold does not matter when the inspection found nothing, because
-- the order completes right away.
ADS_Workshop.addListener(ADS_Workshop.EVENTS.PROCEDURE_COMPLETED,
    function(ctx, vehicle, workOrder, procedure)
        if vehicle == nil or not vehicle.isServer or workOrder == nil
            or type(procedure) ~= "table"
            or procedure.type ~= ADS_Maintenance.PROCEDURE_TYPES.INSPECTION
            or not hasQueue(ctx) or hasExpress(workOrder.options) then
            return
        end
        if (tonumber(workOrder.followUpRepair) or 0) <= 0
            and (tonumber(workOrder.followUpMaintenance) or 0) <= 0 then
            return
        end
        -- An order that already carried work waited the work queue at its
        -- start.
        for _, pending in ipairs(workOrder.procedures or {}) do
            if pending ~= procedure
                and pending.type ~= ADS_Maintenance.PROCEDURE_TYPES.INSPECTION then
                return
            end
        end
        local remaining = M.getQueueHours(M.KIND_WORK)
            - M.getQueueHours(M.KIND_INSPECTION)
        if remaining > 0 then
            ADS_Maintenance.setWorkOrderHold(
                vehicle,
                M.HOLD_LABEL,
                ADS_Workshop.getAbsoluteHours() + remaining
            )
        end
    end)

-- ==========================================================
--                       EXPRESS SERVICE
-- ==========================================================

ADS_Workshop.registerOrderOption(M.EXPRESS_OPTION_ID, {
    priority = 10,
    labelKey = "ads_ws_option_express",
    descriptionKey = "ads_ws_option_express_description",
    isVisible = function(ctx, vehicle)
        return hasQueue(ctx)
    end,
    isAvailable = function(ctx, vehicle)
        if M.getQueueHours(M.KIND_WORK) <= 0
            and M.getQueueHours(M.KIND_INSPECTION) <= 0 then
            return false, "dealerQueueEmpty"
        end
        return true
    end
})

-- Labor share of a quote: the labor price where the procedure bills it
-- separately, otherwise the part of the price that is neither material nor
-- part (an inspection or an additional work bills labor only).
local function getLaborBase(quote)
    local labor = tonumber(quote.laborPrice) or 0
    if labor > 0 then
        return labor
    end
    return math.max((tonumber(quote.price) or 0)
        - (tonumber(quote.materialPrice) or 0)
        - (tonumber(quote.partPrice) or 0), 0)
end

-- Express service is one surcharge on the whole order, listed once.
ADS_Workshop.registerPriceLine(M.EXPRESS_OPTION_ID, {
    icon = "workshop_express.dds",
    aggregate = true
})

ADS_Workshop.registerQuoteAdjuster(M.EXPRESS_OPTION_ID, {
    priority = 20,
    adjust = function(ctx, vehicle, procedure, quote, options)
        if quote == nil or not hasQueue(ctx)
            or not hasExpress(options ~= nil and options.orderOptions or nil) then
            return nil
        end
        local surcharge = getLaborBase(quote)
            * math.max(tonumber(getConfig().EXPRESS_LABOR_SURCHARGE) or 0, 0)
        if surcharge <= 0 then
            return nil
        end
        return {{
            id = M.EXPRESS_OPTION_ID,
            labelKey = "ads_ws_express_line",
            kind = "surcharge",
            amount = surcharge
        }}
    end
})

-- ==========================================================
--                           BADGE
-- ==========================================================

ADS_Workshop.registerBadge("dealerQueue", {
    priority = 20,
    getBadge = function(ctx, vehicle)
        if not hasQueue(ctx) then
            return nil
        end
        local config = getConfig()
        local hours = M.getQueueHours(M.KIND_WORK)
        local tones = ADS_Workshop.BADGE_TONES
        if hours < 1 / 6 then
            return {textKey = "ads_ws_badge_queue_none", tone = tones.POSITIVE}
        end
        local tone = tones.NOTICE
        if hours < (tonumber(config.SHORT_HOURS) or 2) then
            tone = tones.NEUTRAL
        elseif hours >= (tonumber(config.LONG_HOURS) or 6) then
            tone = tones.WARNING
        end
        if hours < 1 then
            return {
                textKey = "ads_ws_badge_queue_minutes",
                args = {math.max(math.floor(hours * 60 / 5 + 0.5) * 5, 5)},
                tone = tone
            }
        end
        return {
            textKey = "ads_ws_badge_queue_hours",
            args = {math.floor(hours + 0.5)},
            tone = tone
        }
    end
})

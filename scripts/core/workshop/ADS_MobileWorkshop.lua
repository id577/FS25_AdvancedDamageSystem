ADS_MobileWorkshop = ADS_MobileWorkshop or {}

local M = ADS_MobileWorkshop

-- ==========================================================
--                     MOBILE WORKSHOP
-- ==========================================================
--
-- Built on the workshop API only (ADS_Config.MAINTENANCE.MOBILE_WORKSHOP).
-- A workshop type with the "fieldService" feature:
--   - charges a non-refundable call-out fee on an order (order charge);
--   - bills a labor surcharge outside the dealer working hours (quote
--     adjuster, listed once per order);
--   - tells the player all of this on the workshop type plate (badges).
-- Every order waits for the mechanic to arrive (also when the window is
-- opened from the pre-shift inspection). The arrival time moves inside the
-- configured range once per game hour and is longer at night.
-- The call-out fee and the arrival apply to the first visit only: while the
-- mechanic is still on site (a mobile work finished on the vehicle the same
-- game day and the vehicle ran at most ON_SITE_OPERATING_HOURS since) the
-- next order starts right away without a fee. A vehicle scoped state module
-- remembers the monotonic day of the last finished mobile work, so a change
-- in month length cannot bring an earlier visit back.
-- A workshop type with the "quickFix" feature or own mobile staff at a stopped
-- Field Service Skid offers the quick fix of a component fault. Each visible active
-- fault of the component loses part of its breakdown progress, once per fault, for a
-- share of the repair price. A vehicle scoped state module remembers the
-- faults that already had their quick fix; the server forgets a fault once
-- it is no longer active, so a new fault gets its own quick fix.
-- Quick-fix work time follows the global service duration setting; its
-- normative labor and price stay independent of that setting.
--
-- The labor markup of the mobile workshop itself is plain type pricing
-- (ADS_Config WORKSHOP.TYPES.MOBILE.pricing), and what it may repair is
-- decided by its serviceLimits.

M.FIELD_SERVICE_FEATURE = "fieldService"
M.QUICK_FIX_FEATURE = "quickFix"
M.STATE_MODULE = "mobileQuickFix"
M.VISIT_STATE_MODULE = "mobileVisit"
M.CALL_OUT_ID = "mobileCallOut"
M.OFF_HOURS_ID = "mobileOffHours"
M.ARRIVAL_ID = "mobileArrival"
M.HOLD_LABEL = "ads_ws_hold_mobile_arrival"

local SCAN_INTERVAL_MS = 2000

-- Clients receive the operating time as a Float32 of milliseconds (a step of
-- ~32 ms at 75 h, seconds at thousands of hours) and only on a dirty update,
-- while the server stores the exact visit hour. The counter never runs
-- backwards, so a small negative difference is replication error; it must
-- not drop the client's on-site state, or the order total shown with the
-- call-out fee differs from the server's and the start is refused.
local ON_SITE_CLOCK_TOLERANCE_HOURS = 0.01

-- ==========================================================
--                          HELPERS
-- ==========================================================

local function getConfig()
    return ADS_Config.MAINTENANCE.MOBILE_WORKSHOP or {}
end

local function getQuickFixConfig()
    return getConfig().QUICK_FIX or {}
end

local function isEnabled()
    return getConfig().ENABLED ~= false
end

local function hasFieldService(ctx)
    return isEnabled() and ADS_Workshop.hasFeature(ctx, M.FIELD_SERVICE_FEATURE)
end

--- Whether the quick fix is offered by the workshop of this context.
function M.isQuickFixOffered(ctx, vehicle)
    if ctx == nil or not isEnabled() then
        return false
    end
    if ADS_Workshop.hasFeature(ctx, M.QUICK_FIX_FEATURE) then
        return true
    end
    if ctx.type == AdvancedDamageSystem.WORKSHOP.OWN_MOBILE and ADS_FieldServiceSkid ~= nil
        and ADS_OwnWorkshop ~= nil and ADS_OwnWorkshop.getSite ~= nil then
        local site = ADS_OwnWorkshop.getSite(vehicle or ctx.vehicle)
        return site ~= nil and site.fieldServiceSkid ~= nil
    end
    return false
end

local function getGlobalPriceMultiplier()
    return math.max(tonumber(ADS_Config.MAINTENANCE.GLOBAL_SERVICE_PRICE_MULTIPLIER) or 1, 0)
end

--- Whether the context time lies outside the working hours of the shift.
--- The mobile workshop inherits the dealer hours, so this is the dealer
--- closing time.
function M.isOffHours(ctx)
    local time = ctx ~= nil and ctx.time or nil
    return not ADS_Workshop.isInWorkingHours(ctx, time ~= nil and time.dayTime or nil)
end

function M.getCallOutFee()
    return math.max(tonumber(getConfig().CALL_OUT_FEE) or 0, 0) * getGlobalPriceMultiplier()
end

function M.getOffHoursSurcharge()
    return math.max(tonumber(getConfig().OFF_HOURS_LABOR_SURCHARGE) or 0, 0)
end

-- Deterministic value in [0, 1) for the game hour of the context: the
-- classic sine hash of the absolute hour, identical on the server and every
-- client, so the forecast in the window matches the started order.
local function getHourRandom(ctx)
    local time = ctx ~= nil and ctx.time or {}
    local absoluteHour = (tonumber(time.day) or 0) * 24
        + math.floor(tonumber(time.hour) or 0)
    local hash = math.sin(absoluteHour * 12.9898 + 78.233) * 43758.5453
    return hash - math.floor(hash)
end

--- Arrival time of the mechanic in game hours for a new order, rounded to
--- five minutes; 0 without field service or while the mechanic is still on
--- site.
function M.getArrivalHours(ctx, vehicle)
    if ctx == nil or not hasFieldService(ctx) or M.isMechanicOnSite(vehicle) then
        return 0
    end
    local config = getConfig()
    local range = M.isOffHours(ctx) and config.OFF_HOURS_ARRIVAL_MINUTES
        or config.ARRIVAL_MINUTES
    local minimum = math.max(tonumber(range ~= nil and range[1]) or 0, 0)
    local maximum = math.max(tonumber(range ~= nil and range[2]) or minimum, minimum)
    local minutes = minimum + (maximum - minimum) * getHourRandom(ctx)
    return math.floor(minutes / 5 + 0.5) * 5 / 60
end

-- ==========================================================
--                        SITE VISIT
-- ==========================================================

local function getCurrentDay()
    local environment = g_currentMission ~= nil and g_currentMission.environment or nil
    return environment ~= nil and (tonumber(environment.currentMonotonicDay)
        or tonumber(environment.currentDay)) or nil
end

ADS_WorkshopState.registerModule(M.VISIT_STATE_MODULE, {
    scope = ADS_WorkshopState.SCOPES.VEHICLE,
    version = 2,
    createDefault = function()
        return {}
    end,
    migrate = function(data, fromVersion)
        if fromVersion < 2 and data.day ~= nil then
            -- Only a visit from the loaded calendar day can still be active.
            local environment = g_currentMission ~= nil and g_currentMission.environment or nil
            data.day = environment ~= nil and tonumber(data.day) == tonumber(environment.currentDay)
                and getCurrentDay() or nil
        end
        return data
    end
})

local function getOperatingHours(vehicle)
    if vehicle ~= nil and vehicle.getOperatingTime ~= nil then
        return math.max((tonumber(vehicle:getOperatingTime()) or 0) / 3600000, 0)
    end
    return 0
end

--- Whether the mobile mechanic is still at the vehicle: a mobile work
--- finished on it the same game day and it ran at most
--- ON_SITE_OPERATING_HOURS since.
function M.isMechanicOnSite(vehicle)
    local key = ADS_WorkshopState.getVehicleKey(vehicle)
    if key == nil then
        return false
    end
    local visit = ADS_WorkshopState.get(M.VISIT_STATE_MODULE, key) or {}
    local day = getCurrentDay()
    if visit.day == nil or day == nil or tonumber(visit.day) ~= day then
        return false
    end
    local ranHours = getOperatingHours(vehicle) - (tonumber(visit.opHours) or 0)
    return ranHours >= -ON_SITE_CLOCK_TOLERANCE_HOURS
        and ranHours <= math.max(tonumber(getConfig().ON_SITE_OPERATING_HOURS) or 0, 0)
end

-- Every finished mobile procedure renews the visit.
ADS_Workshop.addListener(ADS_Workshop.EVENTS.PROCEDURE_COMPLETED,
    function(ctx, vehicle, workOrder, procedure)
        if vehicle == nil or not vehicle.isServer or vehicle.uniqueId == nil
            or not hasFieldService(ctx) then
            return
        end
        local day = getCurrentDay()
        local opHours = getOperatingHours(vehicle)
        ADS_WorkshopState.update(M.VISIT_STATE_MODULE, vehicle.uniqueId, function(data)
            data.day = day
            data.opHours = opHours
        end)
    end)

local function needsCallOut(ctx, vehicle)
    return hasFieldService(ctx) and not M.isMechanicOnSite(vehicle)
end

-- ==========================================================
--                  CALL-OUT, NIGHT RATE, ARRIVAL
-- ==========================================================

ADS_Workshop.registerPriceLineIcon(M.CALL_OUT_ID, "workshop_type_mobile.dds")

ADS_Workshop.registerOrderCharge(M.CALL_OUT_ID, {
    priority = 10,
    refundable = false,
    getLines = function(ctx, vehicle, order)
        if not needsCallOut(ctx, vehicle) or #(order.quotes or {}) == 0 then
            return nil
        end
        local fee = M.getCallOutFee()
        if fee <= 0 then
            return nil
        end
        return {{
            id = M.CALL_OUT_ID,
            labelKey = "ads_ws_mobile_call_out_line",
            kind = "surcharge",
            amount = fee
        }}
    end
})

-- The night rate is one surcharge on the whole order, listed once.
ADS_Workshop.registerPriceLine(M.OFF_HOURS_ID, {
    icon = "workshop_night_rate.dds",
    aggregate = true
})

ADS_Workshop.registerQuoteAdjuster(M.OFF_HOURS_ID, {
    priority = 25,
    adjust = function(ctx, vehicle, procedure, quote, options)
        if quote == nil or not hasFieldService(ctx) or not M.isOffHours(ctx) then
            return nil
        end
        local surcharge = ADS_Workshop.getQuoteLaborBase(quote) * M.getOffHoursSurcharge()
        if surcharge <= 0 then
            return nil
        end
        return {{
            id = M.OFF_HOURS_ID,
            labelKey = "ads_ws_mobile_off_hours_line",
            kind = "surcharge",
            amount = surcharge
        }}
    end
})

ADS_Workshop.registerStartDelay(M.ARRIVAL_ID, {
    priority = 20,
    getDelay = function(ctx, vehicle, order)
        return M.getArrivalHours(ctx, vehicle), M.HOLD_LABEL
    end
})

-- ==========================================================
--                         QUICK FIX
-- ==========================================================

ADS_WorkshopState.registerModule(M.STATE_MODULE, {
    scope = ADS_WorkshopState.SCOPES.VEHICLE,
    version = 1,
    createDefault = function()
        return {}
    end
})

-- Shared empty record of vehicles without a quick fix; never mutated.
local NO_FIXED_BREAKDOWNS = {}

-- Faults of the vehicle that already had their quick fix: {[breakdownId] =
-- true} (read only).
local function getFixedBreakdowns(vehicle)
    local key = ADS_WorkshopState.getVehicleKey(vehicle)
    if key == nil then
        return NO_FIXED_BREAKDOWNS
    end
    return ADS_WorkshopState.peek(M.STATE_MODULE, key) or NO_FIXED_BREAKDOWNS
end

-- A hidden fault on the same component cannot unlock another visit or
-- consume its one quick fix when a different fault has been diagnosed.
local function getComponentBreakdowns(vehicle, componentId)
    local breakdowns = {}
    if vehicle == nil or vehicle.getActiveBreakdowns == nil then
        return breakdowns
    end
    for breakdownId, breakdown in pairs(vehicle:getActiveBreakdowns() or {}) do
        if ADS_Maintenance.isConfirmedComponentFault(breakdownId, breakdown, componentId) then
            breakdowns[#breakdowns + 1] = {
                id = breakdownId,
                progress = math.clamp(tonumber(breakdown.breakdownProgress) or 0, 0, 1)
            }
        end
    end
    table.sort(breakdowns, function(first, second)
        return tostring(first.id) < tostring(second.id)
    end)
    return breakdowns
end

-- Active faults of a component that did not have their quick fix yet.
local function getOpenBreakdowns(vehicle, componentId)
    local fixed = getFixedBreakdowns(vehicle)
    local open = {}
    for _, breakdown in ipairs(getComponentBreakdowns(vehicle, componentId)) do
        if fixed[breakdown.id] ~= true then
            open[#open + 1] = breakdown
        end
    end
    return open
end

local QUICK_FIX = ADS_Maintenance.PROCEDURE_TYPES.QUICK_FIX_COMPONENT
local REPAIR = ADS_Maintenance.PROCEDURE_TYPES.REPAIR_COMPONENT

ADS_Workshop.registerRule(M.QUICK_FIX_FEATURE, {priority = 20, check = function(ctx, vehicle, procedure)
    if procedure ~= nil and procedure.type == QUICK_FIX and not M.isQuickFixOffered(ctx, vehicle) then
        return false, "workshopFeatureMissing"
    end
    return true
end})

ADS_Maintenance.registerProcedureType(QUICK_FIX, {
    priority = 21,
    getCategory = function(procedure)
        return ADS_Workshop.WORK_CATEGORIES.COMPONENT_REPAIR
    end,
    validate = function(vehicle, procedure, ctx)
        local definition = ADS_Components.getComponentDefinition(procedure.targetId)
        if definition == nil
            or ADS_Components.getComponentState(vehicle, procedure.targetId) == nil then
            return false, "componentNotFound"
        end
        if definition.workshop == nil or definition.workshop.quickFixAllowed == false then
            return false, "quickFixNotAllowed"
        elseif not ADS_Maintenance.hasConfirmedComponentFault(vehicle, procedure.targetId) then
            return false, "quickFixNoFault"
        elseif ADS_Maintenance.hasTerminalComponentBreakdown(vehicle, procedure.targetId) then
            -- Preserve the public code while identifying the exact refusal for help.
            return false, "quickFixNotAllowed", {quickFixRestriction = "quickFixTerminalDamage"}
        end
        if #getOpenBreakdowns(vehicle, procedure.targetId) == 0 then
            return false, "quickFixAlreadyApplied"
        end
        return true
    end,
    -- The quick fix needs no equipment and no maintainability: it is the one
    -- work the mobile workshop can always do.
    getRequirements = function(vehicle, procedure)
        return {
            category = ADS_Workshop.WORK_CATEGORIES.COMPONENT_REPAIR,
            equipmentLevel = 1,
            serviceClass = "quickFix",
            operation = "repair",
            trade = ADS_Workshop.TRADES.MECHANICAL
        }
    end,
    -- A share of the repair price at the labor rate of this workshop and a
    -- fixed normative time.
    quote = function(vehicle, procedure, ctx)
        local repairHandler = ADS_Maintenance.getProcedureTypeHandler(REPAIR)
        local repairQuote = repairHandler ~= nil and repairHandler.quote ~= nil
            and repairHandler.quote(vehicle, {type = REPAIR, targetId = procedure.targetId}, ctx)
            or nil
        if repairQuote == nil then
            return nil, "calculationFailed"
        end
        local config = getQuickFixConfig()
        local price = ADS_Workshop.getQuoteLaborBase(repairQuote)
            * math.max(tonumber(config.PRICE_SHARE) or 0, 0)
        local spec = ADS_Maintenance.getVehicleSpec(vehicle)
        local maintainability = math.max(
            tonumber(spec ~= nil and spec.maintainability) or 1,
            0.001
        )
        local laborHours = math.max(tonumber(config.LABOR_HOURS) or 0, 0) / maintainability
        return {
            price = price,
            materialPrice = 0,
            partPrice = 0,
            laborPrice = price,
            laborHours = laborHours,
            duration = math.max(
                laborHours * 3600000
                    * math.max(tonumber(ADS_Config.MAINTENANCE.GLOBAL_SERVICE_TIME_MULTIPLIER) or 1, 0)
                    * ADS_Workshop.getDurationMultiplier(
                        ctx,
                        ADS_Workshop.WORK_CATEGORIES.COMPONENT_REPAIR
                    ),
                1000
            )
        }
    end,
    apply = function(vehicle, workOrder, procedure)
        local open = getOpenBreakdowns(vehicle, procedure.targetId)
        if #open == 0 or vehicle.setBreakdownProgress == nil then
            return false
        end
        local reduction = math.max(tonumber(getQuickFixConfig().PROGRESS_REDUCTION) or 0, 0)
        for _, breakdown in ipairs(open) do
            vehicle:setBreakdownProgress(
                breakdown.id,
                math.max(breakdown.progress - reduction, 0),
                true
            )
        end
        if vehicle.uniqueId ~= nil then
            ADS_WorkshopState.update(M.STATE_MODULE, vehicle.uniqueId, function(data)
                for _, breakdown in ipairs(open) do
                    data[breakdown.id] = true
                end
            end)
        end
        return true
    end,
    getLogServiceType = function(procedure)
        return AdvancedDamageSystem.STATUS.REPAIR
    end
})

-- ==========================================================
--                           BADGES
-- ==========================================================

local function getLaborMarkupPercent(ctx)
    local multiplier = ADS_Workshop.getLaborMultiplier(
        ctx,
        ADS_Workshop.WORK_CATEGORIES.COMPONENT_REPAIR
    )
    return math.floor((multiplier - 1) * 100 + 0.5)
end

local function formatMoney(amount)
    if g_i18n ~= nil and g_i18n.formatMoney ~= nil then
        return g_i18n:formatMoney(amount, 0, true, false)
    end
    return tostring(math.floor(amount + 0.5))
end

ADS_Workshop.registerBadge(M.CALL_OUT_ID, {
    priority = 10,
    getBadge = function(ctx, vehicle)
        if not hasFieldService(ctx) then
            return nil
        end
        local markup = getLaborMarkupPercent(ctx)
        local tones = ADS_Workshop.BADGE_TONES
        if M.isMechanicOnSite(vehicle) then
            return {
                textKey = "ads_ws_badge_mobile_on_site",
                args = {markup},
                tone = tones.POSITIVE
            }
        end
        if markup > 0 then
            return {
                textKey = "ads_ws_badge_mobile_rate",
                args = {formatMoney(M.getCallOutFee()), markup},
                tone = tones.NEUTRAL
            }
        end
        return {
            textKey = "ads_ws_badge_mobile_call_out",
            args = {formatMoney(M.getCallOutFee())},
            tone = tones.NEUTRAL
        }
    end
})

ADS_Workshop.registerBadge(M.OFF_HOURS_ID, {
    priority = 11,
    getBadge = function(ctx, vehicle)
        if not hasFieldService(ctx) or not M.isOffHours(ctx)
            or M.getOffHoursSurcharge() <= 0 then
            return nil
        end
        return {
            textKey = "ads_ws_badge_mobile_off_hours",
            args = {math.floor(M.getOffHoursSurcharge() * 100 + 0.5)},
            tone = ADS_Workshop.BADGE_TONES.WARNING
        }
    end
})

ADS_Workshop.registerBadge(M.ARRIVAL_ID, {
    priority = 12,
    getBadge = function(ctx, vehicle)
        local hours = M.getArrivalHours(ctx, vehicle)
        if hours <= 0 then
            return nil
        end
        return {
            textKey = "ads_ws_badge_mobile_arrival",
            args = {math.floor(hours * 60 + 0.5)},
            tone = ADS_Workshop.BADGE_TONES.NEUTRAL
        }
    end
})

-- ==========================================================
--                        SERVER SCAN
-- ==========================================================

-- A fault that is no longer active (repaired, replaced or resolved) loses
-- its quick fix mark, so the next fault of the component gets its own quick
-- fix.
local function scanVehicle(vehicle)
    if vehicle == nil or not vehicle.isServer then
        return
    end
    if vehicle.uniqueId == nil
        or vehicle.getActiveBreakdowns == nil then
        return
    end
    local fixed = getFixedBreakdowns(vehicle)
    if next(fixed) == nil then
        return
    end
    local active = vehicle:getActiveBreakdowns() or {}
    local stale = {}
    for breakdownId in pairs(fixed) do
        if type(active[breakdownId]) ~= "table" then
            stale[#stale + 1] = breakdownId
        end
    end
    if #stale == 0 then
        return
    end
    ADS_WorkshopState.update(M.STATE_MODULE, vehicle.uniqueId, function(data)
        for _, breakdownId in ipairs(stale) do
            data[breakdownId] = nil
        end
    end)
end

local scanner = {elapsed = 500}

function scanner:loadMap()
    self.elapsed = 500
end

function scanner:deleteMap()
    self.elapsed = 0
end

function scanner:update(dt)
    self.elapsed = self.elapsed + (tonumber(dt) or 0)
    if self.elapsed < SCAN_INTERVAL_MS then
        return
    end
    self.elapsed = 0
    if g_currentMission == nil
        or g_currentMission.getIsServer == nil
        or not g_currentMission:getIsServer()
        or ADS_Main == nil or ADS_Main.vehicles == nil then
        return
    end
    for _, vehicle in pairs(ADS_Main.vehicles) do
        scanVehicle(vehicle)
    end
end

addModEventListener(scanner)

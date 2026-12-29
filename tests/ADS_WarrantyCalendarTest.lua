-- Month changes must preserve all warranty dates, including inherited
-- coverage, without extending the machine's operating-hour allowance.
math.clamp = function(n, lo, hi) return math.min(math.max(n, lo), hi) end
AdvancedDamageSystem = {PART_TYPES = {OEM = "oem"}}
addModEventListener = function() end
local env = {}
g_currentMission = {environment = env, getIsServer = function() return true end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
ADS_Maintenance = {PROCEDURE_TYPES = {REPLACE_COMPONENT = "replace", REPAIR_COMPONENT = "repair", INSPECTION = "inspect"}}
ADS_Components = {
    getApplicableComponents = function() return {} end,
    getComponentDefinition = function() return {nominalLife = 1} end,
    getComponentState = function() return {partType = "oem"} end
}
dofile("scripts/core/workshop/ADS_DealerWorkshop.lua")
local W, S, A = ADS_Workshop, ADS_WorkshopState, ADS_Warranty
local types = ADS_Maintenance.PROCEDURE_TYPES
local function machine(id, age)
    return {uniqueId = id, isServer = true, age = age, spec_AdvancedDamageSystem = {},
        hours = 2, getOperatingTime = function(self) return self.hours * 3600000 end}
end

local function date(month, days, fraction, elapsedDay)
    env.currentYear, env.currentPeriod = math.floor(month / 12) + 1, month % 12 + 1
    env.currentDayInPeriod = math.floor(fraction * days) + 1
    env.daysPerPeriod, env.currentDay = days, month * days + env.currentDayInPeriod
    env.dayTime, env.currentMonotonicDay = (fraction * days % 1) * 86400000, elapsedDay
end

local function finish(vehicle, kind, component, covered)
    local dealer = W.getContext(AdvancedDamageSystem.WORKSHOP.DEALER)
    W.emit(W.EVENTS.PROCEDURE_COMPLETED, dealer, vehicle, {}, {
        type = kind, targetId = component, partType = "oem",
        priceLines = covered and {{id = A.PRICE_LINE_ID}} or nil
    })
end

for i, change in ipairs({{1, 3}, {3, 1}, {1, 1}}) do
    local days, nextDays = change[1], change[2]
    date(11, days, 0.5, 40)
    local young, old = machine("young" .. i, 0), machine("old" .. i, 120)
    A.refresh(young)
    A.refresh(old)
    finish(old, types.REPLACE_COMPONENT, "radiator")
    finish(old, types.REPAIR_COMPONENT, "starterMotor")
    local limit = A.getRecord(young).factory.opHoursLimit
    local issued = S.serializeData(A.getRecord(young))
    date(12, nextDays, 0, 40 + math.ceil(days / 2))
    assert(A.getFactoryWarrantyRemaining(young).months == 11.5, "half a month elapsed across the year")
    assert(A.getVehicleStatus(young).remainingHours == 11.5 * nextDays * 24, "badge uses today's months")
    assert(S.serializeData(A.getRecord(young)) == issued, "calendar change does not dirty the record")
    assert(A.getActiveCoverage(old, "radiator") and A.getActiveCoverage(old, "starterMotor"))
    finish(young, types.REPLACE_COMPONENT, "radiator", true)
    local part = A.getRecord(young).components.radiator
    assert(part.opHoursLimit == limit and A.getExpiryCalendarHours(part) == A.getExpiryCalendarHours(A.getRecord(young).factory),
        "warranty replacement inherits both original limits")
    young.hours = limit
    assert(not A.isFactoryWarrantyActive(young) and not A.getActiveCoverage(young, "radiator"))
    young.hours = 2
    date(17, nextDays, 0.5, 40 + math.ceil(days / 2) + math.floor(5.5 * nextDays))
    env.dayTime = env.dayTime - 1000
    assert(A.getActiveCoverage(old, "starterMotor"), "one second of repair coverage left")
    env.dayTime = env.dayTime + 1000
    assert(not A.getActiveCoverage(old, "starterMotor"), "repair expires exactly six months after issue")
    assert(A.getActiveCoverage(old, "radiator"), "part remains under its separate warranty")
    date(23, nextDays, 0.5, env.currentMonotonicDay + 6 * nextDays)
    env.dayTime = env.dayTime - 1000
    assert(A.isFactoryWarrantyActive(young) and A.getActiveCoverage(young, "radiator") and A.getActiveCoverage(old, "radiator"))
    env.dayTime = env.dayTime + 1000
    assert(not A.isFactoryWarrantyActive(young) and not A.getActiveCoverage(young, "radiator") and not A.getActiveCoverage(old, "radiator"))
end

-- This particular start time makes the double-precision difference
-- slightly larger than 12 months. The dealer must still display 12.
date(11, 2, 0.5, 24)
env.dayTime = 86399000
local fresh = machine("badge", 0)
A.refresh(fresh)
g_i18n = {getText = function(_, key)
    if key == "ads_ws_badge_warranty_factory" then return "%d" end
    return key
end}
local displayed
for _, badge in ipairs(W.collectBadges(W.getContext(AdvancedDamageSystem.WORKSHOP.DEALER), fresh)) do
    if badge.id == A.STATE_MODULE then displayed = badge.text end
end
assert(displayed == "12", "no extra month on the warranty badge")

-- A v4 save has calendar hours but no original month length. Keep its
-- current remainder and verdict, then cross two more changes and rejoin.
date(5, 3, 0.5, 53)
local legacy = machine("legacy", 3)
local function entry(months)
    return {expiresAt = W.getCalendarHours() + months * 72, opHoursLimit = 20, covered = true}
end
local data = {initialized = true, factory = entry(4), components = {radiator = entry(6)},
    repairs = {starterMotor = entry(-1), fan = entry(2)}}
data.components.radiator.installedAt, data.components.radiator.voided = W.getCalendarHours(), true
assert(S.applySync(A.STATE_MODULE, "vehicle", legacy.uniqueId, 4, S.serializeData(data)))
assert(A.getFactoryWarrantyRemaining(legacy).months == 4)
local saved = S.serializeData(A.getRecord(legacy))
date(6, 1, 0, 55)
assert(S.applySync(A.STATE_MODULE, "vehicle", legacy.uniqueId, S.getModule(A.STATE_MODULE).version, saved))
assert(A.getFactoryWarrantyRemaining(legacy).months == 3.5)
assert(A.getVehicleStatus(legacy).voidedComponents == 1, "v4 verdict survives migration")
assert(A.getExpiryCalendarHours(A.getRecord(legacy).repairs.starterMotor) < W.getCalendarHours())
assert(A.getExpiryCalendarHours(A.getRecord(legacy).repairs.fan) == W.getCalendarHours() + 36)
date(9, 7, 0, 58)
assert(A.getFactoryWarrantyRemaining(legacy).months == 0.5, "another change keeps the same expiry")
assert(A.getExpiryCalendarHours(A.getRecord(legacy).repairs.fan) < W.getCalendarHours())

-- A denied engine claim explains pressure-related operation separately from
-- routine maintenance violations and contributes no extra price line charge.
local engine = machine("engine", 1)
local componentId = "cylinderPistonCranktrain"
local assessment = {requiresRepair = true, operationReason = "lowEngineOilPressure"}
ADS_Components.getComponentMaintenanceAssessment = function(_, id, forFailure)
    assert(id == componentId and forFailure, "warranty uses the frozen component claim")
    return assessment
end
engine.getActiveBreakdowns = function()
    return {{componentId = componentId}}
end
A.refresh(engine)
local dealer = W.getContext(AdvancedDamageSystem.WORKSHOP.DEALER)
local procedure = {type = types.REPAIR_COMPONENT, targetId = componentId}
local function claimLine()
    return W.collectQuoteAdjustmentLines(dealer, engine, procedure, {price = 2000})[1]
end
assert(A.getClaimDenialReason(engine, componentId) == "lowEngineOilPressure")
assert(A.isClaimDenied(engine, componentId))
assert(A.getActiveCoverage(engine, "radiator"), "another component stays covered")
local line = claimLine()
assert(line.id == "warrantyDenied" and line.amount == 0)
assert(line.labelKey == "ads_ws_warranty_claim_denied_low_engine_oil_pressure")
assessment.operationReason = nil
assert(claimLine().labelKey == "ads_ws_warranty_claim_denied", "maintenance keeps its generic explanation")
assessment.requiresRepair = false
assert(claimLine().id == A.PRICE_LINE_ID, "eligible fault gets the warranty discount")
assessment.requiresRepair = true
engine.hours = A.getRecord(engine).factory.opHoursLimit
assert(A.getClaimDenialReason(engine, componentId) == nil and claimLine() == nil,
    "expired coverage has no claim denial line")
print("ADS_WarrantyCalendarTest: PASS")

-- Every workshop procedure must apply the service duration setting once,
-- without changing prices or normative labor. Instant inspections bypass it.
-- Run with a Lua 5.1 host: dofile("tests/ADS_ServiceDurationTest.lua")

local function near(actual, expected, label)
    assert(type(actual) == "number" and math.abs(actual - expected) < 0.000001,
        label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken"},
    INSPECTION_TYPES = {VISUAL = "visual", STANDARD = "standard", COMPLETE = "complete"},
    sanitizeNumber = function(value, fallback, minimum, maximum)
        value = tonumber(value) or fallback or 0
        if minimum ~= nil then value = math.max(value, minimum) end
        if maximum ~= nil then value = math.min(value, maximum) end
        return value
    end
}
addModEventListener = function() end
ADS_Components = {
    getComponentDefinition = function()
        return {workshop = {priceRatio = 0.1, laborHours = {repair = 2, replacement = 4}}}
    end,
    getComponentState = function() return {resource = 0.8, stress = 0.2} end,
    getConfiguredVehiclePrice = function() return 100000 end
}
ADS_VehicleProfile = {getFluidCapacity = function() return 20 end}
ADS_Consumables = {
    getConsumableState = function() return {level = 0.5} end,
    getLubricationPointGrams = function() return 100 end
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/core/workshop/ADS_MobileWorkshop.lua")

local M = ADS_Maintenance
local P = M.PROCEDURE_TYPES
do
    local config = ADS_Config.MAINTENANCE
    local originalMultiplier = config.CONSUMABLES_WEAR_MULTIPLIER
    local originalPackages = config.WORKSHOP.SERVICE_PACKAGES
    config.CONSUMABLES_WEAR_MULTIPLIER = 1
    near(M.getRecommendedConsumableReplacementIntervalHours("motorOil"), 5, "basic oil cadence")
    near(M.getRecommendedConsumableReplacementIntervalHours("oilFilter"), 5, "basic oil filter cadence")
    near(M.getRecommendedConsumableReplacementIntervalHours("transmissionHydraulicOil"), 20, "full oil cadence")
    near(M.getRecommendedConsumableReplacementIntervalHours("transmissionHydraulicOilFilter"), 10, "seasonal filter cadence")
    near(M.getRecommendedConsumableReplacementIntervalHours("coolant"), 20, "full coolant cadence")
    config.CONSUMABLES_WEAR_MULTIPLIER = 2
    near(M.getRecommendedConsumableReplacementIntervalHours("motorOil"), 2.5, "wear setting changes recommendation")
    near(M.getRecommendedConsumableReplacementIntervalHours("coolant"), 10, "wear setting scales full service")
    config.WORKSHOP.SERVICE_PACKAGES = {
        {id = "later", intervalMultiplier = 8, actionIds = {"consumable_motorOil_replace"}},
        {id = "topup", intervalMultiplier = 0.1, actionIds = {"consumable_motorOil_top_up"}},
        {id = "earlier", intervalMultiplier = 3, actionIds = {"consumable_motorOil_replace"}},
        {id = "disabled", intervalMultiplier = 0, actionIds = {"consumable_motorOil_replace"}},
        {id = "invalid", intervalMultiplier = math.huge, actionIds = {"consumable_motorOil_replace"}}
    }
    near(M.getRecommendedConsumableReplacementIntervalHours("motorOil"), 7.5, "earliest replacement package wins")
    assert(M.getRecommendedConsumableReplacementIntervalHours("coolant") == nil, "unconfigured item has no invented interval")
    assert(M.getRecommendedConsumableReplacementIntervalHours(nil) == nil, "missing item has no interval")
    config.WORKSHOP.SERVICE_PACKAGES = {}
    assert(M.getRecommendedConsumableReplacementIntervalHours("motorOil") == nil, "empty schedule has no interval")
    config.CONSUMABLES_WEAR_MULTIPLIER = originalMultiplier
    config.WORKSHOP.SERVICE_PACKAGES = originalPackages
end
local vehicle = {
    age = 1,
    spec_AdvancedDamageSystem = {maintainability = 0.8},
    getPrice = function() return 100000 end,
    getWearTotalAmount = function() return 0.5 end,
    getActiveBreakdowns = function() return {} end
}
local dealer = ADS_Workshop.getContext(AdvancedDamageSystem.WORKSHOP.DEALER, vehicle)
local mobile = ADS_Workshop.getContext(AdvancedDamageSystem.WORKSHOP.MOBILE, vehicle)
local cases = {
    {type = P.REPAIR_COMPONENT, targetId = "engine"},
    {type = P.REPLACE_COMPONENT, targetId = "engine", partType = AdvancedDamageSystem.PART_TYPES.OEM},
    {type = P.QUICK_FIX_COMPONENT, targetId = "engine", ctx = mobile},
    {type = P.REPLACE_FLUID, targetId = "motorOil"},
    {type = P.TOP_UP_FLUID, targetId = "coolant"},
    {type = P.REPLACE_CONSUMABLE, targetId = "oilFilter"},
    {type = P.REPLACE_CONSUMABLE, targetId = "airFilter"},
    {type = P.REPLACE_CONSUMABLE, targetId = "battery"},
    {type = P.LUBRICATE, targetId = "workUnitLubrication"},
    {type = P.INSPECTION, inspectionLevel = M.INSPECTION_LEVELS.COMPONENTS},
    {type = P.ADDITIONAL_WORK, targetId = "bodyProtectiveTreatment"},
    {type = P.ADDITIONAL_WORK, targetId = "fullRepaint"},
    {type = P.ADDITIONAL_WORK, targetId = "reversibleCoolingFan"}
}
local config = ADS_Config.MAINTENANCE
config.INSTANT_INSPECTION = false
config.GLOBAL_SERVICE_TIME_MULTIPLIER = 1
for _, case in ipairs(cases) do
    case.consumableQuality = "ORIGINAL"
    case.handler = assert(M.getProcedureTypeHandler(case.type))
    case.baseline = assert(case.handler.quote(vehicle, case, case.ctx or dealer))
end
for _, multiplier in ipairs({0.1, 2, 3}) do
    config.GLOBAL_SERVICE_TIME_MULTIPLIER = multiplier
    for _, case in ipairs(cases) do
        local quote = assert(case.handler.quote(vehicle, case, case.ctx or dealer))
        local label = case.type .. ": " .. tostring(case.targetId)
        near(quote.duration, case.baseline.duration * multiplier, label .. " duration")
        near(quote.price, case.baseline.price, label .. " price")
        if case.type ~= P.INSPECTION and case.type ~= P.ADDITIONAL_WORK then
            near(quote.laborHours, case.baseline.laborHours, label .. " normative labor")
        end
    end
end
config.INSTANT_INSPECTION = true
local instant = M.getProcedureTypeHandler(P.INSPECTION).quote(vehicle,
    {inspectionLevel = M.INSPECTION_LEVELS.COMPONENTS}, dealer)
near(instant.duration, 1000, "instant inspection bypasses the duration setting")

print("ADS_ServiceDurationTest: PASS")

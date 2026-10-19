-- Workshop work prices scale labor and fixed services, preserving materials,
-- reference prices, resale, work time and free self-service.
-- Run with a Lua 5.1 host: dofile("tests/ADS_WorkshopLaborPriceTest.lua")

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
g_currentModDirectory = ""
g_currentModName = "ADS_TEST"
ADS_Components = {
    getComponentDefinition = function()
        return {workshop = {priceRatio = 0.1, laborHours = {repair = 2, replacement = 4}}}
    end,
    getComponentState = function() return {resource = 0.8, stress = 0.2} end,
    getConfiguredVehiclePrice = function(target) return target.price or 100000 end,
    raiseDirty = function() return false end
}
ADS_VehiclePerformance = {raiseDirty = function() return false end}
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
dofile("scripts/items/ADS_Canisters.lua")
dofile("scripts/core/ADS_PartsShop.lua")

local M, P = ADS_Maintenance, ADS_Maintenance.PROCEDURE_TYPES
local vehicle = {
    age = 1, spec_AdvancedDamageSystem = {maintainability = 0.8},
    getPrice = function(self) return self.price or 100000 end,
    getWearTotalAmount = function() return 0.5 end,
    getActiveBreakdowns = function() return {} end
}
local dealer = ADS_Workshop.getContext(AdvancedDamageSystem.WORKSHOP.DEALER, vehicle)
local mobile = ADS_Workshop.getContext(AdvancedDamageSystem.WORKSHOP.MOBILE, vehicle)
local player = ADS_Workshop.getContext(AdvancedDamageSystem.WORKSHOP.PLAYER, vehicle)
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
    {type = P.INSPECTION, inspectionLevel = M.INSPECTION_LEVELS.COMPONENTS, fixed = true},
    {type = P.ADDITIONAL_WORK, targetId = "bodyProtectiveTreatment", fixed = true},
    {type = P.ADDITIONAL_WORK, targetId = "fullRepaint", fixed = true},
    {type = P.ADDITIONAL_WORK, targetId = "reversibleCoolingFan"}
}

local function references()
    return {
        part = M.getPartPrice(vehicle, "engine", AdvancedDamageSystem.PART_TYPES.OEM),
        labor = M.getComponentLaborPrice(vehicle, "engine", "repair"),
        paint = M.getPaintRestorationPrice(vehicle),
        filter = M.getFilterPrice(vehicle, "oilFilter", "ORIGINAL"),
        fluid = M.getFluidPricePerLiter("motorOil", "ORIGINAL"),
        graded = M.getGradedConsumablePrice("airFilter", "M", "ORIGINAL"),
        grease = M.getGreasePricePerGram("ORIGINAL"),
        canister = ADS_Canisters.getCanisterPrice("motorOil", "ORIGINAL"),
        retail = ADS_PartsShop.getUnitPrice(vehicle, "engine", "OEM"),
        resale = ADS_PartsShop.getPartResaleInfo(vehicle, "engine", "OEM", 0.7).value,
        filterResale = ADS_PartsShop.getPartResaleInfo(vehicle, "oilFilter", "OEM", 0.7).value,
        batteryResale = ADS_PartsShop.getPartResaleInfo(vehicle, "battery", "OEM", 0.7, "M").value
    }
end

local config = ADS_Config.MAINTENANCE
config.GLOBAL_SERVICE_PRICE_MULTIPLIER = 1
local baseReferences = references()
local baseCallOut = ADS_MobileWorkshop.getCallOutFee()
for _, case in ipairs(cases) do
    case.consumableQuality = "ORIGINAL"
    case.handler = assert(M.getProcedureTypeHandler(case.type))
    case.baseline = assert(case.handler.quote(vehicle, case, case.ctx or dealer))
end
for _, multiplier in ipairs({0.1, 2, 3}) do
    config.GLOBAL_SERVICE_PRICE_MULTIPLIER = multiplier
    for _, case in ipairs(cases) do
        local base = case.baseline
        local quote = assert(case.handler.quote(vehicle, case, case.ctx or dealer))
        local label = case.type .. ": " .. tostring(case.targetId)
        local expected = case.fixed and base.price * multiplier
            or base.price + base.laborPrice * (multiplier - 1)
        near(quote.price, expected, label .. " payment")
        near(quote.partPrice or 0, base.partPrice or 0, label .. " part")
        near(quote.materialPrice or 0, base.materialPrice or 0, label .. " material")
        near(quote.duration, base.duration, label .. " duration")
        near(quote.laborHours or quote.hours, base.laborHours or base.hours, label .. " normative hours")
    end
    for key, price in pairs(references()) do
        near(price, baseReferences[key], "stable reference: " .. key)
    end
    near(ADS_MobileWorkshop.getCallOutFee(), baseCallOut * multiplier, "call-out service")
    near(M.getComponentLaborPrice(vehicle, "engine", "repair", player), 0, "free self-repair")
    local ownFilter = M.calculateConsumableProcedure(vehicle, P.REPLACE_CONSUMABLE, "oilFilter", "ORIGINAL", player)
    near(ownFilter.totalPrice, 0, "self-service charges no labor or prepaid material")
end

-- Base price limits must not swallow the work price setting on cheap or
-- expensive vehicles. Legacy service quotes follow the same setting.
for _, price in ipairs({1000, 10000000}) do
    vehicle.price = price
    config.GLOBAL_SERVICE_PRICE_MULTIPLIER = 1
    local inspection = M.getProcedureTypeHandler(P.INSPECTION)
    local descriptor = {inspectionLevel = M.INSPECTION_LEVELS.COMPONENTS}
    local baseInspection = inspection.quote(vehicle, descriptor, dealer).price
    local baseWork = M.getAdditionalWorkQuote(vehicle, "bodyProtectiveTreatment", dealer).price
    local baseLegacy = M.getServicePrice(vehicle, AdvancedDamageSystem.STATUS.MAINTENANCE)
    for _, multiplier in ipairs({0.1, 3}) do
        config.GLOBAL_SERVICE_PRICE_MULTIPLIER = multiplier
        near(inspection.quote(vehicle, descriptor, dealer).price, baseInspection * multiplier,
            "inspection scales after its base price limits")
        near(M.getAdditionalWorkQuote(vehicle, "bodyProtectiveTreatment", dealer).price,
            baseWork * multiplier, "fixed service scales after its base price limits")
        near(M.getServicePrice(vehicle, AdvancedDamageSystem.STATUS.MAINTENANCE),
            baseLegacy * multiplier, "legacy service scales after its base price floor")
    end
end
vehicle.price = nil

-- The server charges the quoted price once; later changes to the setting
-- cannot rewrite a paid order, its serialized price or its refund.
config.GLOBAL_SERVICE_PRICE_MULTIPLIER = 2
FarmManager = {SPECTATOR_FARM_ID = 0}
g_currentMission = {environment = {dayTime = 12 * 3600000, currentDay = 1}}
local farm = {money = 1000000}
function farm:changeBalance(amount) self.money = self.money + amount end
g_farmManager = {getFarmById = function() return farm end}
vehicle.isServer = true
vehicle.getOwnerFarmId = function() return 1 end
vehicle.getIsOperating = function() return false end
vehicle.spec_AdvancedDamageSystem.currentState = AdvancedDamageSystem.STATUS.READY
vehicle.spec_AdvancedDamageSystem.nextWorkOrderId = 1
vehicle.spec_AdvancedDamageSystem.maintenanceLog = {}
local descriptor = {type = P.INSPECTION, inspectionLevel = M.INSPECTION_LEVELS.COMPONENTS}
local expected = M.quoteProcedure(vehicle, descriptor, dealer).price
local started, order = M.submitWorkOrder(vehicle, AdvancedDamageSystem.WORKSHOP.DEALER,
    {descriptor}, false, nil, nil, expected)
assert(started, tostring(order))
near(order.totalPrice, expected, "the server keeps the quoted total")
near(farm.money, 1000000 - expected, "the server charges exactly the quoted total")
config.GLOBAL_SERVICE_PRICE_MULTIPLIER = 3
local restored = M.deserializeWorkOrder(M.serializeWorkOrder(order))
near(restored.paidAmount, expected, "a changed setting preserves the serialized payment")
local cancelled, refund = M.cancelWorkOrder(vehicle)
assert(cancelled, tostring(refund))
near(refund, expected, "cancellation refunds the original payment")
near(farm.money, 1000000, "a setting change creates no refund profit or loss")

print("ADS_WorkshopLaborPriceTest: PASS")

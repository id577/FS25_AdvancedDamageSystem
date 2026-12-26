-- Public failure estimates against real component, workshop and warranty rules.
-- Run: python tests/run_tests.py ADS_VehicleRepairEstimateTest.lua
local function equal(actual, expected, label)
    assert(actual == expected, label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function near(actual, expected, label)
    assert(type(actual) == "number" and math.abs(actual - expected) < 0.000001, label)
end
math.clamp = function(n, lo, hi) return math.min(math.max(n, lo), hi) end
AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken"},
    INSPECTION_TYPES = {STANDARD = "standard", VISUAL = "visual", COMPLETE = "complete"},
    getVehicleCapability = function() return false end,
    sanitizeNumber = function(n, fallback, lo, hi)
        n = tonumber(n) or fallback or 0
        if lo then n = math.max(n, lo) end
        if hi then n = math.min(n, hi) end
        return n
    end
}
FarmManager = {SPECTATOR_FARM_ID = 0}
VehiclePropertyState = {LEASED = 3}
EconomyManager = {DEFAULT_LEASING_DEPOSIT_FACTOR = 0.02}
MathUtil = {round = function(n) return math.floor(n + 0.5) end}
Utils = {
    overwrittenFunction = function(base, fn) return function(self, ...) return fn(self, base, ...) end end,
    prependedFunction = function(base, fn) return function(self, ...) fn(self, ...); return base(self, ...) end end
}
SellVehicleEvent, ShopController, Mission00 = {run = function() end}, {sell = function() end}, {load = function() end}
addModEventListener = function() end
g_currentMission = {
    environment = {dayTime = 8 * 3600000, currentDay = 1, currentPeriod = 3, currentYear = 2027},
    getIsServer = function() return true end,
    addMoneyChange = function() error("an estimate must never charge money") end
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Components.lua")
dofile("scripts/core/ADS_Consumables.lua")
ADS_Components.getConfiguredVehiclePrice = function(v) return v:getPrice() end
ADS_Consumables.isConsumableApplicable = function(v, key)
    return v.spec_AdvancedDamageSystem.consumables[key] ~= nil
end
ADS_VehicleProfile = {getFluidCapacity = function() return 10 end}
ADS_VehiclePerformance = {isComponentBreakdown = function(id) return id ~= "RUNTIME" end}
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/core/workshop/ADS_DealerWorkshop.lua")
dofile("scripts/ADS_Leasing.lua")
ADS_Leasing.preLoad()
local M, P = ADS_Maintenance, ADS_Maintenance.PROCEDURE_TYPES
local serial = 0
local function vehicle()
    serial = serial + 1
    return {
        uniqueId = "estimate" .. serial, isServer = true, propertyState = 3, age = 0, faults = {},
        spec_AdvancedDamageSystem = {
            maintainability = 1,
            components = {
                radiator = {resource = 0.9, stress = 0, partType = AdvancedDamageSystem.PART_TYPES.OEM},
                cylinderPistonCranktrain = {resource = 0.9, stress = 0, partType = AdvancedDamageSystem.PART_TYPES.OEM}
            },
            consumables = {motorOil = {level = 1, quality = 1}, oilFilter = {clogging = 0},
                airFilter = {clogging = 0, installed = true}, coolant = {level = 1, quality = 1}}
        },
        getActiveBreakdowns = function(self) return self.faults end,
        getIsADSExcluded = function(self) return self.excluded == true end,
        getPrice = function() return 100000 end,
        getOperatingTime = function() return 0 end,
        getOwnerFarmId = function() return 1 end
    }
end
local function estimate(v) return assert(M.getVehicleRepairEstimate(v)) end
local function quote(v, operation, componentId, partType)
    return M.quoteProcedure(v, {type = operation, targetId = componentId, partType = partType},
        AdvancedDamageSystem.WORKSHOP.DEALER)
end

local value, reason = M.getVehicleRepairEstimate(nil)
equal(value, nil, "missing vehicle is unavailable")
equal(reason, "invalidVehicle", "missing vehicle reason")
equal(M.getVehicleRepairEstimate({}), nil, "non ADS vehicle is unavailable")
local v = vehicle()
v.excluded = true
value, reason = M.getVehicleRepairEstimate(v)
equal(value, nil, "excluded vehicle is unavailable")
equal(reason, "adsExcluded", "excluded vehicle reason")
v.excluded = nil
local result = estimate(v)
equal(result.basePrice, 0, "healthy vehicle base price")
equal(result.totalPrice, 0, "healthy vehicle payable price")
equal(#result.components, 0, "ordinary wear is not a repair")
v.faults = {RUNTIME = {componentId = "radiator"}, INVALID = true}
equal(estimate(v).totalPrice, 0, "runtime effects and malformed failures are excluded")

v.faults = {A = {componentId = "radiator", breakdownProgress = 0.2}, B = {componentId = "radiator", breakdownProgress = 0.7}}
result = estimate(v)
equal(#result.components, 1, "multiple failures count once")
equal(quote(v, P.REPAIR_COMPONENT, "radiator").allowed, false,
    "pricing undisclosed damage does not authorize an order")
equal(M.quoteProcedure(v, result.components[1].procedure, AdvancedDamageSystem.WORKSHOP.DEALER,
    {recoveryEstimate = true}).allowed, false, "an estimate descriptor and client options cannot authorize repair")
equal(result.components[1].procedure.type, P.REPAIR_COMPONENT, "repair selected")
near(result.totalPrice, quote(v, P.REPAIR_COMPONENT, "radiator").price, "same price as workshop")
equal(result.warrantyCoverage, 0, "uninitialized warranty is not invented")
v.faults.A = nil
near(estimate(v).totalPrice, result.totalPrice, "duplicate does not change the price")
v.faults.B.breakdownProgress = 1
result = estimate(v)
equal(result.components[1].procedure.type, P.REPLACE_COMPONENT, "terminal failure needs replacement")
near(result.totalPrice, quote(v, P.REPLACE_COMPONENT, "radiator").price, "replacement price matches workshop")
v.faults.B.breakdownProgress = 0
v.spec_AdvancedDamageSystem.components.radiator.resource = 0.1
equal(estimate(v).components[1].procedure.type, P.REPLACE_COMPONENT, "low resource needs replacement")

-- Each seeding assembly must have a priced recovery path even at terminal damage.
for id, basePrice in pairs({
    seedOpeners = 12000, seedRowUnits = 18000, seedMeter = 10000,
    seedMechanicalMeterDrive = 3000, seedElectricMeterDrive = 6000, seedHydraulicMeterDrive = 5000,
    seedMechanicalFan = 4000, seedHydraulicFan = 6000, seedDistribution = 5000
}) do
    local drill = vehicle()
    drill.spec_AdvancedDamageSystem.components = {
        [id] = {resource = 0.8, stress = 0, partType = AdvancedDamageSystem.PART_TYPES.OEM}
    }
    drill.faults.A = {componentId = id, breakdownProgress = 0.5}
    near(M.getPartPrice(drill, id, AdvancedDamageSystem.PART_TYPES.OEM), basePrice, id .. " set price")
    local expected = id == "seedOpeners" and P.REPLACE_COMPONENT or P.REPAIR_COMPONENT
    equal(estimate(drill).components[1].procedure.type, expected, id .. " recovery")
    if expected == P.REPAIR_COMPONENT then
        assert(M.getComponentLaborPrice(drill, id, "repair", nil, 0.5) > 0, id .. " repair labor")
    end
    drill.faults.A.breakdownProgress = 1
    local terminal = estimate(drill)
    equal(terminal.components[1].procedure.type, P.REPLACE_COMPONENT, id .. " terminal recovery")
    assert(terminal.totalPrice > 0 and M.getComponentLaborPrice(drill, id, "replacement") > 0,
        id .. " replacement includes labor")
end

-- Mixed rows, deterministic ordering, warranty tiers and no mutation.
v = vehicle()
v.faults = {A = {componentId = "radiator"}, B = {componentId = "cylinderPistonCranktrain"}}
ADS_Warranty.refresh(v)
result = estimate(v)
equal(#result.components, 2, "two affected components")
equal(result.components[1].componentId, "cylinderPistonCranktrain", "rows sorted by component id")
near(result.warrantyCoverage, result.basePrice, "factory warranty covers both repairs")
near(result.totalPrice, 0, "covered estimate is free")
local coverage = ADS_Warranty.getRecord(v)
ADS_WorkshopState.update(ADS_Warranty.STATE_MODULE, v.uniqueId, function(data)
    local part = ADS_Utils.deepCopy(coverage.factory)
    part.installedAt = 0
    part.partType = AdvancedDamageSystem.PART_TYPES.PREMIUM
    part.maintenanceExposureHours = 0
    data.components = {radiator = part}
end)
v.spec_AdvancedDamageSystem.components.radiator.resource = 0.1
result = estimate(v)
equal(result.components[2].procedure.partType, AdvancedDamageSystem.PART_TYPES.PREMIUM,
    "replacement uses covered part tier")
near(result.warrantyCoverage, result.basePrice, "covered replacement is free")
ADS_WorkshopState.update(ADS_Warranty.STATE_MODULE, v.uniqueId, function(data)
    data.factory.voided = true
end)
result = estimate(v)
assert(result.totalPrice > 0 and result.warrantyCoverage > 0, "covered and uncovered components coexist")
near(result.basePrice, result.totalPrice + result.warrantyCoverage, "mixed estimate reconciles")
near(result.warrantyCoverage, result.components[2].basePrice, "only the separate part warranty remains")

local beforeState = ADS_WorkshopState.serializeData(ADS_Warranty.getRecord(v))
local beforeVehicle = ADS_WorkshopState.serializeData(v.spec_AdvancedDamageSystem)
local refresh = ADS_Warranty.refresh
ADS_Warranty.refresh = function() error("an estimate must not refresh warranty") end
v.isServer = false
local clientEstimate = estimate(v)
equal(ADS_WorkshopState.serializeData(ADS_Warranty.getRecord(v)), beforeState, "warranty record unchanged")
equal(ADS_WorkshopState.serializeData(v.spec_AdvancedDamageSystem), beforeVehicle, "vehicle state unchanged")
near(clientEstimate.basePrice, result.basePrice, "client uses synchronized coverage")
v.isServer = true
ADS_Warranty.refresh = refresh
local returned = ADS_Leasing.getReturnBreakdown(v)
near(returned.raw.repairs, result.basePrice, "leasing uses the same base price")
near(returned.raw.warranty, result.warrantyCoverage, "leasing uses the same warranty coverage")
v.spec_AdvancedDamageSystem.consumables.motorOil.level = 0
near(estimate(v).basePrice, result.basePrice, "consumable recovery is separate from failure repair")
v.spec_AdvancedDamageSystem.consumables.motorOil.level = 1

ADS_Config.MAINTENANCE.WARRANTY.ENABLED = false
result = estimate(v)
equal(result.warrantyCoverage, 0, "disabled warranty does not discount")
near(result.basePrice, result.totalPrice, "uncovered total equals base")
local snapshot = result.totalPrice
ADS_Config.MAINTENANCE.GLOBAL_SERVICE_PRICE_MULTIPLIER = 2
local updated = estimate(v)
assert(updated.totalPrice > snapshot, "estimate follows work price setting")
equal(result.totalPrice, snapshot, "previous estimate is an independent snapshot")

ADS_Workshop.registerRule("estimateBlocked", {priority = 1, check = function()
    return false, "workshopServiceUnavailable"
end})
result = estimate(v)
equal(result.components[1].allowed, false, "workshop restriction is reported")
equal(result.components[1].reason, "workshopServiceUnavailable", "workshop reason is preserved")
assert(result.totalPrice > 0, "blocked work is still priced")
ADS_Workshop.unregisterRule("estimateBlocked")
v.faults.INVALID = {componentId = "missingComponent"}
value, reason = M.getVehicleRepairEstimate(v)
equal(value, nil, "invalid component cannot produce a partial estimate")
equal(reason, "componentNotFound", "invalid component reason")
ADS_UsedVehicles = {isVehicleForSale = function() return true end}
value, reason = M.getVehicleRepairEstimate(v)
equal(value, nil, "for-sale vehicle is unavailable")
equal(reason, "vehicleForSale", "for-sale reason")
ADS_UsedVehicles = nil

local registered = {}
SpecializationUtil = {registerFunction = function(_, name, fn) registered[name] = fn end}
M.registerFunctions({})
equal(registered.getADSRepairEstimate, M.getVehicleRepairEstimate, "vehicle API uses the same function")
print("ADS_VehicleRepairEstimateTest: PASS")

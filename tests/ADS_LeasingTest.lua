-- Long-term lease return accounting against real workshop prices, warranty
-- and the shared save/network codec. Run with a Lua 5.1+ host.
local function equal(actual, expected, message)
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function near(actual, expected, message)
    assert(math.abs(actual - expected) < 0.000001, message)
end
math.clamp = function(n, lo, hi) return math.min(math.max(n, lo), hi) end
AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken"},
    PART_TYPES = {OEM = "oem", USED = "used", AFTERMARKET = "aftermarket", PREMIUM = "premium"},
    INSPECTION_TYPES = {STANDARD = "standard", VISUAL = "visual", COMPLETE = "complete"},
    STATES = {UNKNOWN = "unknown", TERRIBLE = "terrible", BAD = "bad", NORMAL = "normal", GOOD = "good", EXCELLENT = "excellent"},
    getVehicleCapability = function() return false end,
    sanitizeNumber = function(n, fallback, lo, hi)
        n = tonumber(n) or fallback or 0
        if lo then n = math.max(n, lo) end
        if hi then n = math.min(n, hi) end
        return n
    end
}
VehiclePropertyState = {OWNED = 1, LEASED = 3}
FarmManager = {SPECTATOR_FARM_ID = 0}
Farm = {PERMISSION = {SELL_VEHICLE = "sell"}}
MoneyType = {VEHICLE_RUNNING_COSTS = "costs"}
EconomyManager = {DEFAULT_LEASING_DEPOSIT_FACTOR = 0.02}
MathUtil = {round = function(n) return math.floor(n + 0.5) end}
Utils = {
    overwrittenFunction = function(base, fn) return function(self, ...) return fn(self, base, ...) end end,
    prependedFunction = function(base, fn) return function(self, ...) fn(self, ...); return base(self, ...) end end
}
SellVehicleEvent = {run = function() end}
ShopController = {sell = function() end}
Mission00 = {load = function() end}
addModEventListener = function() end
g_currentMission = {
    missionInfo = {timeScale = 1, savegameDirectory = "test"},
    environment = {dayTime = 8 * 3600000, currentDay = 1, currentPeriod = 3, currentYear = 2027, daysPerPeriod = 3},
    getIsServer = function(self) return self.server ~= false end,
    getHasPlayerPermission = function(self) return self.permission ~= false end,
    addMoneyChange = function() end
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Components.lua")
dofile("scripts/core/ADS_Consumables.lua")
ADS_Components.getConfiguredVehiclePrice = function(v) return v.newPrice or v:getPrice() end
-- Vehicle profiles are fixed in this fixture; pricing and recommendations
-- still run through the production modules.
ADS_Consumables.isConsumableApplicable = function(v, key)
    return v.spec_AdvancedDamageSystem.consumables[key] ~= nil
end
ADS_VehicleProfile = {getFluidCapacity = function() return 10 end}
ADS_VehiclePerformance = {
    ConditionRegistry = {FAIL = {kind = "COMPONENT"}, FAIL2 = {kind = "COMPONENT"},
        ENGINE_SEIZURE = {kind = "COMPONENT", componentId = "cylinderPistonCranktrain"}},
    isComponentBreakdown = function(id) return id == "FAIL" or id == "FAIL2" or id == "ENGINE_SEIZURE" end
}
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/core/workshop/ADS_DealerWorkshop.lua")
dofile("scripts/ADS_Leasing.lua")
ADS_Leasing.preLoad()
local M, types = ADS_Leasing, ADS_Maintenance.PROCEDURE_TYPES
local serial = 0
local function vehicle()
    serial = serial + 1
    local v = {
        uniqueId = "lease" .. serial, propertyState = 3, isServer = true, age = 0,
        hours = 0, dirt = 0, faults = {}, running = true,
        spec_AdvancedDamageSystem = {
            maintainability = 1, activeIndicators = {},
            components = {
                radiator = {resource = 0.9, stress = 0, partType = "oem"},
                cylinderPistonCranktrain = {resource = 0.9, stress = 0, partType = "oem"}
            },
            consumables = {
                motorOil = {level = 1, quality = 1}, oilFilter = {clogging = 0},
                airFilter = {clogging = 0, installed = true},
                coolant = {level = 1, quality = 1}
            }
        }
    }
    function v:getOperatingTime() return self.hours * 3600000 end
    function v:getIsMotorStarted() return self.running end
    function v:getLastSpeed() return self.moving and 10 or 0 end
    function v:getMotorLoadPercentage() return self.idling and 0 or 0.5 end
    function v:getIsOperating() return self.running end
    function v:isUnderService() return self.servicing == true end
    function v:getPrice() return 100000 end
    function v:getDirtAmount() return self.dirt end
    function v:getIsADSExcluded() return self.excluded == true end
    function v:getOwnerFarmId() return 1 end
    function v:getFullName() return self.uniqueId end
    function v:getIsInUse() return self.inUse == true end
    function v:getActiveBreakdowns() return self.faults end
    v.spec_AdvancedDamageSystem.activeBreakdowns = v.faults
    return v
end
-- Use actual registered dependencies and activity rules while restricting
-- this fixture to components it carries.
ADS_Components.getApplicableComponents = function(v)
    local definitions = {}
    for id in pairs(v.spec_AdvancedDamageSystem.components) do
        local definition = ADS_Components.getComponentDefinition(id)
        if definition ~= nil then definitions[#definitions + 1] = definition end
    end
    return definitions
end
local function price(v, procedureType, target)
    return ADS_Maintenance.quoteProcedure(v, {type = procedureType, targetId = target}, AdvancedDamageSystem.WORKSHOP.DEALER).price
end
local function setStress(v, total, maintenance, id)
    local state = v.spec_AdvancedDamageSystem.components[id or "cylinderPistonCranktrain"]
    state.totalStress, state.maintenanceStress = total, maintenance
    state.stressBaseline, state.maintenanceStressBaseline = 0, 0
    state.stressHistory = {engineLubricationDeficit = maintenance, engineLoad = total - maintenance}
end
local function fail(v, id, name)
    v.spec_AdvancedDamageSystem.activeBreakdowns = v.faults
    ADS_Components.recordMaintenanceFailure(v, id)
    v.faults[name or "FAIL"] = {componentId = id, breakdownProgress = 0}
end
local v = vehicle()
equal(M.getReturnBreakdown(v).display.total, 0, "clean healthy return without deposit")
equal(ADS_Warranty.isFactoryWarrantyActive(v), true, "whole-vehicle header has factory coverage")
do
    local record = ADS_Warranty.getRecord(v)
    local before = ADS_WorkshopState.serializeData(record)
    local remaining = ADS_Warranty.getFactoryWarrantyRemaining(v)
    near(remaining.months, (record.factory.expiresAt - ADS_Workshop.getAbsoluteHours()) / 72,
        "header warranty term follows actual calendar settings and recorded deadline")
    near(remaining.operatingHours, record.factory.opHoursLimit - v.hours,
        "header warranty hours use this vehicle's remaining recorded coverage")
    equal(ADS_WorkshopState.serializeData(record), before, "reading remaining warranty never changes the record")
    local oldHours = v.hours
    v.hours = record.factory.opHoursLimit
    equal(ADS_Warranty.getFactoryWarrantyRemaining(v), nil, "warranty remainder is absent at the exact hour limit")
    v.hours = oldHours
end
ADS_Config.MAINTENANCE.WARRANTY.ENABLED = false
equal(ADS_Warranty.isFactoryWarrantyActive(v), false, "disabled warranty hides whole-vehicle header chip")
equal(ADS_Warranty.getFactoryWarrantyRemaining(v), nil, "disabled warranty has no header remainder")
ADS_Config.MAINTENANCE.WARRANTY.ENABLED = true
v.dirt = 1
equal(M.getReturnBreakdown(v).display.total, -600, "full wash without deposit")
g_modIsLoaded = {FS25_ExtendedLeasing = true}
local result = M.getReturnBreakdown(v)
equal(result.display.total, 1400, "Extended Leasing deposit shown")
equal(result.charge.total, 0, "deposit and wash charged externally once")
g_modIsLoaded = {}
v.dirt = 0
v.faults = {FAIL = {componentId = "radiator"}, FAIL2 = {componentId = "radiator"}}
result = M.getReturnBreakdown(v)
assert(result.raw.repairs > 0, "fault priced before warranty")
near(result.raw.warranty, result.raw.repairs, "factory warranty covers repair")
equal(result.charge.total, -MathUtil.round(result.raw.repairs * 0.2), "surcharge remains under warranty; duplicate faults billed once")
local duplicatePrice = result.raw.repairs
v.faults.FAIL2 = nil
near(M.getReturnBreakdown(v).raw.repairs, duplicatePrice, "one procedure per component")
v.spec_AdvancedDamageSystem.components.radiator.resource = 0.1
result = M.getReturnBreakdown(v)
assert(result.raw.repairs > duplicatePrice, "unrepairable component replaced")
near(result.raw.repairs, result.raw.warranty, "replacement tier covered by warranty")
v.faults = {}
equal(M.getReturnBreakdown(v).raw.repairs, 0, "ordinary component wear not billed")

-- Both thresholds are inclusive; ordinary wear and small contributions are free.
v = vehicle()
M.getReturnBreakdown(v)
v.hours = 100
setStress(v, 2, 0)
equal(M.getReturnBreakdown(v).raw.preventiveRepairs, 0, "ordinary stress is not neglect")
setStress(v, 0.09, 0.09)
equal(M.getReturnBreakdown(v).raw.preventiveRepairs, 0, "small absolute contribution is tolerated")
setStress(v, 0.401, 0.10)
equal(M.getReturnBreakdown(v).raw.preventiveRepairs, 0, "share below 25 percent is tolerated")
setStress(v, 0.4, 0.1)
local preventive = M.getReturnBreakdown(v)
local repairPrice = price(v, types.REPAIR_COMPONENT, "cylinderPistonCranktrain")
near(preventive.raw.preventiveRepairs, repairPrice, "qualified healthy component needs ordinary dealer repair")
near(preventive.raw.servicePenalty, repairPrice, "legacy result key aliases preventive recovery")
equal(preventive.raw.repairs, 0, "public failure estimate still excludes healthy components")
equal(preventive.raw.breakdownPenalty, 0, "preventive repair has no 20 percent surcharge")
equal(#preventive.raw.preventiveComponents, 1, "one preventive job per component")
near(preventive.charge.total, -repairPrice, "only preventive price is billed")
local before = ADS_WorkshopState.serializeData(v.spec_AdvancedDamageSystem.components)
M.getReturnBreakdown(v)
M.refreshService(v)
equal(ADS_WorkshopState.serializeData(v.spec_AdvancedDamageSystem.components), before, "previews cannot apply repair")
equal(ADS_Warranty.getVehicleStatus(v).factoryActive, false, "normal warranty hour expiry remains in force")

v.hours = 0
ADS_Warranty.refresh(v)
equal(ADS_Warranty.getVehicleStatus(v).factoryActive, true, "stress alone never cancels factory coverage")
v.spec_AdvancedDamageSystem.consumables.motorOil.level = 1
-- Servicing consumables alone cannot remove a component's past exposure.
near(M.getReturnBreakdown(v).raw.preventiveRepairs, repairPrice, "healthy consumables cannot erase preventive need")
v.spec_AdvancedDamageSystem.components.cylinderPistonCranktrain.resource = 0.1
local replaced = M.getReturnBreakdown(v)
equal(replaced.raw.preventiveComponents[1].procedure.type, types.REPLACE_COMPONENT, "low resource requires replacement")
assert(replaced.raw.preventiveRepairs > repairPrice, "replacement includes the new part")
equal(replaced.raw.breakdownPenalty, 0, "preventive replacement has no return surcharge")
v.spec_AdvancedDamageSystem.components.cylinderPistonCranktrain.resource = 0.9
local definition = ADS_Components.getComponentDefinition("cylinderPistonCranktrain")
definition.workshop.repairAllowed = false
equal(M.getReturnBreakdown(v).raw.preventiveComponents[1].procedure.type, types.REPLACE_COMPONENT,
    "nonrepairable component requires replacement")
definition.workshop.repairAllowed = true
function v:removeBreakdown(...) for _, id in ipairs({...}) do self.faults[id] = nil end end
v.spec_AdvancedDamageSystem.activeBreakdowns = v.faults
assert(ADS_Components.repairComponent(v, "cylinderPistonCranktrain"))
equal(M.getReturnBreakdown(v).raw.preventiveRepairs, 0, "proper repair before return closes the charge")
near(v.spec_AdvancedDamageSystem.components.cylinderPistonCranktrain.totalStress, 0.4, "repair preserves lifetime history")

-- Warranty decisions apply to the frozen claim, with no cancellation elsewhere.
v = vehicle()
M.getReturnBreakdown(v)
setStress(v, 0.4, 0.1)
fail(v, "cylinderPistonCranktrain")
fail(v, "radiator", "FAIL2")
local bill = M.getReturnBreakdown(v)
local estimate = ADS_Maintenance.getVehicleRepairEstimate(v)
equal(#estimate.components, 2, "both physical failures are priced")
equal(bill.raw.preventiveRepairs, 0, "physical repair excludes duplicate preventive recovery")
assert(ADS_Warranty.isClaimDenied(v, "cylinderPistonCranktrain"), "qualified claim is declined")
assert(ADS_Warranty.getActiveCoverage(v, "radiator") ~= nil, "unrelated claim keeps coverage")
equal(ADS_Warranty.getVehicleStatus(v).factoryActive, true, "declined claim does not void factory term")
equal(ADS_Warranty.isFactoryWarrantyActive(v), true, "one declined claim retains whole-vehicle header chip")
equal(ADS_Warranty.getVehicleStatus(v).deniedClaims, 1, "one declined claim is reported")
near(bill.raw.breakdownPenalty, MathUtil.round(bill.raw.repairs * 0.2), "physical failures retain return surcharge")
local deniedQuote = ADS_Maintenance.quoteProcedure(v, {type = types.REPAIR_COMPONENT,
    targetId = "cylinderPistonCranktrain"}, AdvancedDamageSystem.WORKSHOP.DEALER)
equal(deniedQuote.lines[1].id, "warrantyDenied", "quote explains the declined claim")
equal(deniedQuote.lines[1].amount, 0, "explanation does not add another fee")
local dealer = ADS_Workshop.resolveContext(AdvancedDamageSystem.WORKSHOP.DEALER, v)
local badges = ADS_Workshop.collectBadges(dealer, v, 20)
local denialBadge = false
for _, badge in ipairs(badges) do denialBadge = denialBadge or badge.id == "warrantyClaims" end
assert(denialBadge, "dealer badge explains claim denial")
v.spec_AdvancedDamageSystem.components.cylinderPistonCranktrain.defect = true
bill = M.getReturnBreakdown(v)
near(bill.raw.warranty, bill.raw.repairs, "factory defect takes priority over neglect")
equal(ADS_Warranty.isClaimDenied(v, "cylinderPistonCranktrain"), false, "defective part claim is covered")
v.faults = {}
v.spec_AdvancedDamageSystem.activeBreakdowns = v.faults
equal(M.getReturnBreakdown(v).raw.preventiveRepairs, 0, "factory defect cannot create preventive bill")

do
    local id = "cylinderPistonCranktrain"
    local pressure = vehicle()
    local part = pressure.spec_AdvancedDamageSystem.components[id]
    setStress(pressure, 0.30, 0)
    part.operationStress, part.operationReason = 0.20, "lowEngineOilPressure"
    M.refreshService(pressure)
    equal(M.getReturnBreakdown(pressure).raw.preventiveRepairs, 0, "pre-lease pressure damage excluded")
    setStress(pressure, 0.55, 0)
    part.operationStress = 0.29
    equal(M.getReturnBreakdown(pressure).raw.preventiveRepairs, 0, "minor pressure stress tolerated")
    part.operationStress = 0.30
    near(M.getReturnBreakdown(pressure).raw.preventiveRepairs, repairPrice,
        "continued low pressure incurs one preventive repair")
    fail(pressure, id, "ENGINE_SEIZURE")
    equal(ADS_Warranty.getClaimDenialReason(pressure, id), "lowEngineOilPressure",
        "frozen ignored warning explains this claim")
    local pressureBill = M.getReturnBreakdown(pressure)
    assert(pressureBill.raw.repairs > 0 and pressureBill.raw.warranty == 0, "seizure costs one uncovered repair")
    equal(pressureBill.raw.preventiveRepairs, 0, "seizure already billed as a fault")
    part.defect = true
    equal(ADS_Warranty.getClaimDenialReason(pressure, id), nil, "defect overrides pressure stress")
end

local postFailure = vehicle()
M.getReturnBreakdown(postFailure)
fail(postFailure, "cylinderPistonCranktrain")
setStress(postFailure, 0.5, 0.5)
local postBill = M.getReturnBreakdown(postFailure)
near(postBill.raw.warranty, postBill.raw.repairs, "post-failure neglect cannot revoke original claim")
equal(postBill.raw.preventiveRepairs, 0, "one recovery even after post-failure operation")

local priorOwner = vehicle()
setStress(priorOwner, 2, 0.1)
M.refreshService(priorOwner)
equal(M.getReturnBreakdown(priorOwner).raw.preventiveRepairs, 0, "pre-lease history is outside liability")
setStress(priorOwner, 2.4, 0.2)
equal(ADS_Components.getComponentMaintenanceAssessment(priorOwner, "cylinderPistonCranktrain").requiresRepair,
    false, "whole part history can dilute a recent lease contribution")
assert(M.getReturnBreakdown(priorOwner).raw.preventiveRepairs > 0, "only this lease's stress determines its share")
local leaseRepair = ADS_Maintenance.quoteProcedure(priorOwner, {type = types.REPAIR_COMPONENT,
    targetId = "cylinderPistonCranktrain"}, AdvancedDamageSystem.WORKSHOP.DEALER)
equal(leaseRepair.allowed, true, "player can complete the required preventive repair before returning")
priorOwner.faults.FAIL = {componentId = "cylinderPistonCranktrain", breakdownProgress = 0.55, isVisible = false}
equal(M.getReturnBreakdown(priorOwner).raw.preventiveRepairs, 0, "a failure supersedes the preventive charge")
equal(ADS_Maintenance.quoteProcedure(priorOwner, leaseRepair.procedure, AdvancedDamageSystem.WORKSHOP.DEALER).allowed,
    false, "an old preventive quote cannot authorize a hidden failure")
priorOwner.faults.FAIL = nil
local leasePayload = ADS_WorkshopState.serializeData(M.getServiceRecord(priorOwner))
local serverPreventive = M.getReturnBreakdown(priorOwner).raw.preventiveRepairs
g_currentMission.server, priorOwner.isServer = false, false
assert(ADS_WorkshopState.applySync("leasing", "vehicle", priorOwner.uniqueId, 3, leasePayload))
near(M.getServiceRecord(priorOwner).componentBaselines.cylinderPistonCranktrain.totalStress, 2,
    "lease start baseline survives the shared synchronization codec")
near(M.getReturnBreakdown(priorOwner).raw.preventiveRepairs, serverPreventive,
    "client preview uses the same lease period and price")
g_currentMission.server, priorOwner.isServer = true, true

-- Old time debt and blanket cancellations have no part-specific evidence.
local legacy = vehicle()
M.getReturnBreakdown(legacy)
local oldWarranty = ADS_Utils.deepCopy(ADS_Warranty.getRecord(legacy))
oldWarranty.factory.voided = true
oldWarranty.factory.maintenanceBadMs = {motorOil = 10000}
local oldExpiry = oldWarranty.factory.expiresAt
assert(ADS_WorkshopState.applySync("warranty", "vehicle", legacy.uniqueId, 3,
    ADS_WorkshopState.serializeData(oldWarranty)))
equal(ADS_Warranty.getVehicleStatus(legacy).factoryActive, true, "legacy automatic cancellation is removed")
equal(ADS_Warranty.getRecord(legacy).factory.expiresAt, oldExpiry, "migration never extends warranty term")
equal(ADS_Warranty.getRecord(legacy).factory.maintenanceBadMs, nil, "old consumable baseline is retired")
assert(ADS_WorkshopState.applySync("leasing", "vehicle", legacy.uniqueId, 2,
    ADS_WorkshopState.serializeData({initialized = true, penaltyTotal = 5000,
        componentPenalties = {cylinderPistonCranktrain = 5000}})))
equal(M.getServiceRecord(legacy).penaltyTotal, 0, "legacy time debt is retired")
equal(M.getReturnBreakdown(legacy).raw.servicePenalty, 0, "old time debt creates no new bill")
M.recordMaintenanceExposure(legacy, {cylinderPistonCranktrain = 100})
equal(M.getServiceRecord(legacy).penaltyTotal, 0, "compatibility exposure callback cannot accrue debt")

-- Consumable restoration and its existing surcharge remain independent.
local drained = vehicle()
drained.spec_AdvancedDamageSystem.consumables.motorOil.level = 0
local drainedBill = M.getReturnBreakdown(drained)
near(drainedBill.raw.consumables, price(drained, types.TOP_UP_FLUID, "motorOil"), "empty good oil requires top-up")
near(drainedBill.raw.consumablePenalty, MathUtil.round(drainedBill.raw.consumables * 0.25),
    "consumable return surcharge stays at 25 percent")
equal(drainedBill.raw.preventiveRepairs, 0, "bad consumable without generated stress has no preventive bill")
drained.spec_AdvancedDamageSystem.consumables.motorOil.level = 0.7999
near(M.getReturnBreakdown(drained).raw.consumables, price(drained, types.TOP_UP_FLUID, "motorOil"),
    "lease return still requires an oil top-up below 80 percent")
drained.spec_AdvancedDamageSystem.consumables.motorOil = {level = 0.8, quality = 0.5}
equal(M.getReturnBreakdown(drained).raw.consumables, 0, "exact return thresholds are tolerated")
drained.spec_AdvancedDamageSystem.consumables.oilFilter.clogging = 0.65
local filterBill = M.getReturnBreakdown(drained)
near(filterBill.raw.consumables, price(drained, types.REPLACE_CONSUMABLE, "oilFilter"),
    "a clogged engine oil filter still requires replacement on return")
equal(filterBill.raw.preventiveRepairs, 0, "filter replacement alone cannot trigger a preventive repair")
local excluded = vehicle()
excluded.excluded = true
setStress(excluded, 1, 1)
equal(M.getReturnBreakdown(excluded).charge.total, 0, "excluded vehicles have no lease charges")

local farm = {balance = 100000}
function farm:changeBalance(amount) self.balance = self.balance + amount end
g_farmManager = {getFarmById = function() return farm end}
local connection = {getIsServer = function() return false end}
local function returnVehicle(event)
    event.vehicle.isDeleted = true
    event.vehicle.spec_AdvancedDamageSystem = nil
end
v = vehicle()
v.dirt = 1
M.onSellVehicleEventRun({vehicle = v}, function() end, connection)
equal(farm.balance, 100000, "rejected return does not debit")
v.inUse = true
M.onSellVehicleEventRun({vehicle = v}, function() end, connection)
equal(farm.balance, 100000, "vehicle in use not billed")
v.inUse = false
g_currentMission.permission = false
M.onSellVehicleEventRun({vehicle = v}, function() end, connection)
equal(farm.balance, 100000, "unauthorized return not billed")
g_currentMission.permission = true
M.onSellVehicleEventRun({vehicle = v}, returnVehicle, connection)
equal(farm.balance, 99400, "snapshot billed after actual deletion")
M.onSellVehicleEventRun({vehicle = v}, function() end, connection)
equal(farm.balance, 99400, "repeat return not billed")
v = vehicle()
v.dirt = 1
M.onSellVehicleEventRun({vehicle = v}, function(event)
    event.vehicle.markedForDeletion = true
end, connection)
equal(farm.balance, 98800, "queued deletion confirms successful return")
M.onSellVehicleEventRun({vehicle = v}, function() end, connection)
equal(farm.balance, 98800, "queued return cannot be billed twice")
v = vehicle()
v.dirt = 1
v.faults = {FAIL = {componentId = "radiator"}}
g_modIsLoaded.FS25_ExtendedLeasing = true
local bill = M.getReturnBreakdown(v)
local balance = farm.balance
M.onSellVehicleEventRun({vehicle = v}, function(event)
    returnVehicle(event)
    farm:changeBalance(1400) -- Extended Leasing's own deposit minus wash
end, connection)
near(farm.balance - balance, bill.display.total, "combined mods match displayed total without duplication")

do
    local function nativeSale(event, saleConnection)
        if event.vehicle:getIsInUse(saleConnection) then return "inUse" end
        event.vehicle.markedForDeletion = true
        return "sold"
    end
    local notice
    InfoDialog = {show = function(message) notice = message end}
    g_i18n = {getText = function(_, key) return key end}
    ShopDisplayItem = {NO_CONCRETE_ITEM = {}}
    for _, propertyState in ipairs({VehiclePropertyState.OWNED, VehiclePropertyState.LEASED}) do
        local serviced = vehicle()
        serviced.propertyState, serviced.dirt = propertyState, 1
        local nativeGetIsInUse = serviced.getIsInUse
        local spec = serviced.spec_AdvancedDamageSystem
        spec.workOrder = {status = ADS_Maintenance.WORK_ORDER_STATUS.RUNNING}
        local startingBalance = farm.balance
        local event = {vehicle = serviced}
        equal(M.onSellVehicleEventRun(event, nativeSale, connection), "inUse", "server rejects sale or return during service")
        equal(serviced.markedForDeletion, nil, "rejected sale keeps the vehicle")
        equal(farm.balance, startingBalance, "rejected sale or return has no charge")
        equal(serviced.getIsInUse, nativeGetIsInUse, "server restores normal occupancy checks")
        notice = nil
        M.onShopControllerSell({}, function() error("sale confirmation must not open") end, {}, serviced)
        equal(notice, "ads_work_order_vehicle_sale_blocked", "garage shows the ADS service reason")
        notice = nil
        M.onWorkshopSell({vehicle = serviced}, function() error("workshop sale must not open") end)
        equal(notice, "ads_work_order_vehicle_sale_blocked", "workshop shows the ADS service reason")
        spec.workOrder.status = ADS_Maintenance.WORK_ORDER_STATUS.COMPLETED
        M.onSellVehicleEventRun(event, nativeSale, connection)
        equal(serviced.markedForDeletion, true, "sale or return proceeds after service is complete")
    end
end
print("ADS_LeasingTest: PASS")

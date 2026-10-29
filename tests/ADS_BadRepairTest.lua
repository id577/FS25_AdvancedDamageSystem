-- Poor repair and the dealer repair warranty (F2b, claude/own-workshop-staff-spec.md):
-- a repair can leave 50-90% of the component stress; the chance is 4% for a
-- simple and 6% for a complex component, scaled by the executor; a dealer
-- repair covers a repeated failure for 6 months or 10% of the lifespan.
-- Run with: node tmp/lua-check/run-lua.js tests/ADS_BadRepairTest.lua

local function equal(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

unpack = unpack or table.unpack
table.unpack = table.unpack or unpack
math.log10 = math.log10 or function(value) return math.log(value) / math.log(10) end
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance",
        REPAIR = "repair", BROKEN = "broken"},
    sanitizeNumber = function(value, fallback, minimum, maximum)
        local result = tonumber(value) or tonumber(fallback) or 0
        if minimum ~= nil then result = math.max(result, minimum) end
        if maximum ~= nil then result = math.min(result, maximum) end
        return result
    end,
    getVehicleCapability = function() return false end,
    getIsElectricVehicle = function() return false end
}
ADS_Factors = {get = function() return 0 end, getEventCount = function() return 0 end}
ADS_VehiclePerformance = {
    ConditionRegistry = {}, CONDITION_KINDS = {COMPONENT = "component"},
    beginEffectUpdateBatch = function() end, endEffectUpdateBatch = function() end,
    resolveEffectForComponent = function() return 1 end,
    didCrossEffectThreshold = function() return false end,
    didResolvedEffectBucketChange = function() return false end,
    raiseDirty = function() end, markDirty = function() end
}
g_currentMission = {
    environment = {dayTime = 2 * 3600000, currentDay = 5, currentPeriod = 3, currentYear = 2027},
    missionInfo = {timeScale = 1}
}
g_i18n = {getText = function(_, key) return key end}
g_time = 0
addModEventListener = function() end

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Components.lua")
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/core/workshop/ADS_OwnWorkshop.lua")
g_currentModName = "ADS_TEST"
g_currentModDirectory = ""
dofile("scripts/items/ADS_SparePartsBox.lua")
dofile("scripts/core/workshop/ADS_PlayerWorkshop.lua")
ADS_Consumables = ADS_Consumables or {}
ADS_Consumables.getMaintenanceComponentHours = function() return 0 end
ADS_Consumables.getMaintenanceRecord = ADS_Consumables.getMaintenanceRecord or function() return {badMs = {}} end
dofile("scripts/core/workshop/ADS_DealerWorkshop.lua")


local W = ADS_Workshop
local M = ADS_Maintenance
local O = ADS_OwnWorkshop
local TYPES = AdvancedDamageSystem.WORKSHOP
local function near(actual, expected, message)
    if math.abs(actual - expected) > 1e-9 then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end
local function def(id) return ADS_Components.getComponentDefinition(id) end
local vehicle = {spec_AdvancedDamageSystem = {maintainability = 1.0}, getOwnerFarmId = function() return 1 end}

-- Component class: heavy equipment (crane, lift, machining, bench) is complex.
equal(M.isComplexRepair(def("hitchLiftCylinders"), vehicle), false, "hitch cylinders repair is simple")
equal(M.isComplexRepair(def("cylinderPistonCranktrain"), vehicle), true, "engine overhaul is complex")
equal(M.isComplexRepair(def("radiator"), vehicle), false, "welding is simple")
equal(M.isComplexRepair(def("brakeMechanisms"), vehicle), false, "brake service with a jack is simple")
equal(M.isComplexRepair(def("engineWiringHarness"), vehicle), false, "a scanner is simple")
equal(M.isComplexRepair(def("turbocharger"), vehicle), true, "a test bench is complex")
equal(M.isComplexRepair(def("torqueConverter"), vehicle), true, "a lift is complex")

-- Chances per workshop: dealer and player x1, mobile van x1.5.
local dealer = W.getContext(TYPES.DEALER, vehicle, {noCache = true})
near(M.getBadRepairChance(dealer, vehicle, def("hitchLiftCylinders")), 0.04, "dealer simple")
near(M.getBadRepairChance(dealer, vehicle, def("cylinderPistonCranktrain")), 0.06, "dealer complex")
local mobile = W.getContext(TYPES.MOBILE, vehicle, {noCache = true})
near(M.getBadRepairChance(mobile, vehicle, def("hitchLiftCylinders")), 0.06, "mobile simple")

-- Own workshop: the multiplier of the trade specialist.
local fake = {values = {}}
local function staffCtx(mechanic, diagnostician)
    local ctx = {values = {}}
    ctx.values["repairDefectMultiplier:" .. W.TRADES.MECHANICAL] = mechanic
    ctx.values["repairDefectMultiplier:" .. W.TRADES.ELECTRICAL] = diagnostician
    return ctx
end
near(M.getBadRepairChance(staffCtx(2, 1), vehicle, def("cylinderPistonCranktrain")), 0.12, "mechanic level 1 complex")
near(M.getBadRepairChance(staffCtx(0, 2), vehicle, def("hitchLiftCylinders")), 0, "mechanic level 3 never")
near(W.getRepairDefectMultiplier(fake, W.TRADES.MECHANICAL), 1, "no value: install multiplier")
local cfg = ADS_Config.MAINTENANCE.OWN_WORKSHOP.STAFF
equal(cfg.mechanic.INSTALL_DEFECT_MULTIPLIER[2], 2.0, "mechanic level 1 doubles")
print("ADS_BadRepair: chances passed")

-- Applying a repair: a poor one keeps 50-90% of the stress and no restore.
local handlers
for index = 1, 50 do
    local name, value = debug.getupvalue(M.registerProcedureType, index)
    if name == nil then break end
    if name == "procedureTypeHandlers" then handlers = value end
end
local repairType = handlers[M.PROCEDURE_TYPES.REPAIR_COMPONENT]
local captured
local target = {spec_AdvancedDamageSystem = {maintainability = 1.0},
    getOwnerFarmId = function() return 1 end,
    getActiveBreakdowns = function() return {} end,
    repairADSComponent = function(_, _, options) captured = options; return true end}
local poor = staffCtx(100, 100)
poor.values["repairRestoreMin:" .. W.TRADES.MECHANICAL] = 0.05
poor.values["repairRestoreMax:" .. W.TRADES.MECHANICAL] = 0.20
local procedure = {type = M.PROCEDURE_TYPES.REPAIR_COMPONENT, targetId = "hitchLiftCylinders"}
repairType.apply(target, {}, procedure, poor)
equal(procedure.badRepair, true, "certain poor repair")
equal(captured.remainingStress >= 0.5 and captured.remainingStress <= 0.9, true, "stress share kept")
equal(captured.restoreResource, 0, "no resource bonus")
local good = staffCtx(0, 0)
good.values["repairRestoreMin:" .. W.TRADES.MECHANICAL] = 0.05
good.values["repairRestoreMax:" .. W.TRADES.MECHANICAL] = 0.20
procedure = {type = M.PROCEDURE_TYPES.REPAIR_COMPONENT, targetId = "hitchLiftCylinders"}
repairType.apply(target, {}, procedure, good)
equal(procedure.badRepair, false, "a master never fails")
equal(captured.remainingStress, 0, "stress cleared")
equal(captured.restoreResource >= 0.05 and captured.restoreResource <= 0.20, true, "resource bonus")
print("ADS_BadRepair: repair apply passed")

-- Dealer repair warranty: 6 months or 10% of the component lifespan, scaled
-- per tier of the part in place; it settles a repeated repair only.
;(function()
    local Wr = ADS_Warranty
    g_currentMission.getIsServer = function() return true end
    local partType = AdvancedDamageSystem.PART_TYPES.OEM
    local getState = ADS_Components.getComponentState
    ADS_Components.getComponentState = function() return {partType = partType} end
    local opHours = 50
    local broken = true
    local old = {uniqueId = "badRepairOld", isServer = true, age = 120,
        spec_AdvancedDamageSystem = {maintainability = 1.0},
        getOwnerFarmId = function() return 1 end,
        getOperatingTime = function() return opHours * 3600000 end,
        getActiveBreakdowns = function()
            return broken and {{componentId = "hitchLiftCylinders"}} or {}
        end}
    local repair = {type = M.PROCEDURE_TYPES.REPAIR_COMPONENT, targetId = "hitchLiftCylinders"}
    equal(Wr.getActiveCoverage(old, "hitchLiftCylinders"), nil, "old vehicle: no coverage")
    W.emit(W.EVENTS.PROCEDURE_COMPLETED, dealer, old, {}, repair)
    local coverage, kind = Wr.getActiveCoverage(old, "hitchLiftCylinders")
    equal(kind, "repair", "dealer repair covers the work")
    local life = ADS_Config.COMPONENTS.VEHICLE_LIFESPAN or ADS_Config.COMPONENTS.DEFAULT_VEHICLE_LIFESPAN
    near(coverage.opHoursLimit - opHours,
        life * def("hitchLiftCylinders").nominalLife * 0.1, "10% of the lifespan")
    equal(Wr.isProcedureCovered(dealer, old, repair), true, "repeated failure repaired for free")
    equal(Wr.isProcedureCovered(dealer, old, {type = M.PROCEDURE_TYPES.REPLACE_COMPONENT,
        targetId = "hitchLiftCylinders", partType = partType}), false, "no free replacement")
    broken = false
    equal(Wr.isProcedureCovered(dealer, old, repair), false, "nothing to repair")
    opHours = coverage.opHoursLimit + 1
    equal(Wr.getActiveCoverage(old, "hitchLiftCylinders"), nil, "coverage runs out")

    -- No coverage from the mobile van or for a used part.
    opHours = 50
    W.emit(W.EVENTS.PROCEDURE_COMPLETED, mobile, old, {}, {type = M.PROCEDURE_TYPES.REPAIR_COMPONENT,
        targetId = "ptoDriveShaft"})
    equal(Wr.getActiveCoverage(old, "ptoDriveShaft"), nil, "mobile repair: no warranty")
    partType = AdvancedDamageSystem.PART_TYPES.USED
    W.emit(W.EVENTS.PROCEDURE_COMPLETED, dealer, old, {}, {type = M.PROCEDURE_TYPES.REPAIR_COMPONENT,
        targetId = "workEquipmentHydraulicCylinders"})
    equal(Wr.getActiveCoverage(old, "workEquipmentHydraulicCylinders"), nil, "used part: no warranty")
    ADS_Components.getComponentState = getState
    print("ADS_BadRepair: dealer repair warranty passed")
end)()

-- Full repaint price (F3): 4000 + 3% of the new price, 5000..40000, rounded
-- to thousands; the own bodyworker pays a share of it.
;(function()
    local repaint = M.getAdditionalWorkDefinition("fullRepaint")
    equal(M.getDealerRepaintPrice(repaint, 100000), 7000, "tractor for 100k")
    equal(M.getDealerRepaintPrice(repaint, 300000), 13000, "tractor for 300k")
    equal(M.getDealerRepaintPrice(repaint, 600000), 22000, "combine for 600k")
    equal(M.getDealerRepaintPrice(repaint, 10000), 5000, "minimum")
    equal(M.getDealerRepaintPrice(repaint, 2000000), 40000, "maximum")
    equal(M.getDealerRepaintPrice(repaint, 116000), 7000, "rounded to thousands")
    local shares = ADS_Config.MAINTENANCE.OWN_WORKSHOP.STAFF.bodyworker.REPAINT_PRICE
    equal(shares[2] == 1 and shares[3] == 0.5 and shares[4] == 0.2, true, "bodyworker levels")
    local painted = {spec_AdvancedDamageSystem = {maintainability = 1.0, workshopType = TYPES.DEALER},
        getPrice = function() return 300000 end, getWearTotalAmount = function() return 0.1 end,
        getOwnerFarmId = function() return 1 end}
    local quote = M.getAdditionalWorkQuote(painted, "fullRepaint", TYPES.DEALER)
    equal(quote.price, 13000, "dealer quote")
    print("ADS_BadRepair: repaint price passed")
end)()

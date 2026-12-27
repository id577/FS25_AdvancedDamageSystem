-- Physical replacement lifecycle: return the old part only on success, at
-- the consumed source, including stock parts across save/network round trips.
-- Run: node tmp/lua-check/run-lua.js tests/ADS_RemovedPartsTest.lua
unpack = unpack or table.unpack
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken"},
    sanitizeNumber = function(value, fallback, minimum, maximum)
        value = tonumber(value) or tonumber(fallback) or 0
        if minimum ~= nil then value = math.max(value, minimum) end
        if maximum ~= nil then value = math.min(value, maximum) end
        return value
    end,
    getVehicleCapability = function() return false end
}
ADS_VehiclePerformance = {ConditionRegistry = {}, CONDITION_KINDS = {COMPONENT = "component"}}
g_currentMission = {
    environment = {dayTime = 2 * 3600000, currentDay = 5, currentPeriod = 3, currentYear = 2027},
    missionInfo = {timeScale = 1}
}
g_i18n = {getText = function(_, key) return key end}
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
addModEventListener = function() end
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Components.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/items/ADS_SparePartsBox.lua")
dofile("scripts/core/workshop/ADS_PlayerWorkshop.lua")
ADS_OwnWorkshop, ADS_Consumables = {}, {}

local function equal(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

local M, P, W = ADS_Maintenance, ADS_PlayerWorkshop, ADS_Workshop
local types = M.PROCEDURE_TYPES
local PLAYER, OWN, DEALER = AdvancedDamageSystem.WORKSHOP.PLAYER,
    AdvancedDamageSystem.WORKSHOP.OWN, AdvancedDamageSystem.WORKSHOP.DEALER
local SPEC = "spec_ADS_TEST.adsSparePartsBox"
local returned = {}
local removedComponents = {}
local getComponentState = ADS_Components.getComponentState
local installed = {resource = 0.23, stress = 0.19}
local consumable = {clogging = 0.72, tier = "PREMIUM"}
local succeeds = true
g_server = {}
function getWorldTranslation(node) return node.x, node.y, node.z end
ADS_OwnWorkshop.needsPhysicalParts = function(ctx) return ctx.definition.key == "OWN" end
ADS_OwnWorkshop.isStaffType = function(typeId) return typeId == OWN end
ADS_SparePartsBox.spawnBox = function(vehicle, id, tier, options)
    returned[#returned + 1] = {id = id, tier = tier, options = options}
    return true
end
ADS_ConsumablePack = {spawnRemovedPartServer = function(vehicle, id, state, position)
    returned[#returned + 1] = {id = id, state = state, position = position}
    return true
end}
ADS_Components.getComponentState = function() return installed end
ADS_Consumables.getConsumableState = function() return consumable end
ADS_Consumables.getStateTier = function(state) return state.tier end
ADS_Consumables.extractPartState = function()
    return {grade = "M", quality = "PREMIUM", health = 0.4, soc = 0.3}
end
-- Keep scheduling and the maintenance journal outside this lifecycle test.
W.canProgressWorkOrder = function() return true end
P.updateServerSession = function() end
M.addEntryToMaintenanceLog = function() end
M.cancelWorkOrder = function(vehicle) vehicle.spec_AdvancedDamageSystem.workOrder.status = M.WORK_ORDER_STATUS.CANCELLED end
for _, procedureType in ipairs({types.REPLACE_COMPONENT, types.REPLACE_CONSUMABLE}) do
    M.getProcedureTypeHandler(procedureType).apply = function()
        if not succeeds then return false end
        installed.resource, installed.stress, installed.partType, consumable.clogging = 1, 0,
            AdvancedDamageSystem.PART_TYPES.OEM, 0
        consumable.tier = "ORIGINAL"
        return true
    end
end

local function runReplacement(workshopType, targetId, procedureType, stock, originalTier)
    local procedure = {type = procedureType, targetId = targetId, partType = AdvancedDamageSystem.PART_TYPES.OEM,
        consumableQuality = "ORIGINAL", duration = 1, remainingTime = 1, partBoxId = not stock and "source" or nil}
    if stock then
        procedure.stockCost = 100
        procedure.stockPartPosition = {12, 2, 8}
        procedure.stockPartState = {grade = "M", quality = "ORIGINAL", health = 1, soc = 0.9}
    end
    local order = {id = 1, status = M.WORK_ORDER_STATUS.RUNNING, workshopType = workshopType,
        procedures = {procedure, {type = types.REPAIR_COMPONENT, targetId = "radiator", duration = 100000, remainingTime = 100000}},
        completedProcedures = {}}
    local vehicle = {isServer = true, uniqueId = "tractor", configFileName = "tractor.xml",
        spec_AdvancedDamageSystem = {workOrder = order, maintenanceLog = {}, activeBreakdowns = {}},
        updateConditionLevel = function() end, reconcileEffectLifecycle = function() end,
        getOwnerFarmId = function() return 1 end}
    local box = {uniqueId = "source", rootNode = {x = 12, y = 2, z = 8},
        getOwnerFarmId = vehicle.getOwnerFarmId,
        [SPEC] = {state = {componentId = targetId, tier = "OEM", vehicleModel = "tractor.xml"},
            reservation = {vehicleId = "tractor", workOrderId = 1}},
        delete = function(self) self.isDeleted = true end}
    g_currentMission.vehicleSystem = {vehicles = {vehicle, box}}
    installed.resource, installed.stress, consumable.clogging = 0.23, 0.19, 0.72
    installed.partType = AdvancedDamageSystem.PART_TYPES[originalTier or "OEM"]
    installed.defect, installed.defectRevealed = true, true
    consumable.tier = originalTier or "PREMIUM"
    local before = #returned
    M.processWorkOrder(vehicle, 1, {ignoreSchedule = true})
    return returned[#returned], #returned - before, box, order
end

for _, workshopType in ipairs({PLAYER, OWN}) do
    for _, originalTier in ipairs({"OEM", "PREMIUM", "AFTERMARKET", "USED"}) do
        local result, count, box = runReplacement(workshopType, "radiator", types.REPLACE_COMPONENT, nil, originalTier)
        equal(count, 1, "one old component returned")
        equal(result.tier, originalTier == "USED" and "OEM" or originalTier, "original component tier retained")
        equal(result.options.partState.resource, 0.23, "snapshot precedes replacement")
        equal(result.options.partState.stress, 0.19, "old stress retained")
        equal(result.options.partState.defect, true, "returned part retains the actual defect")
        equal(result.options.partState.defectRevealed, true, "returned part retains the discovery")
        equal(result.options.position[1], 12, "return uses new box position")
        equal(result.options.position[2], 2, "return preserves shelf height")
        equal(result.options.cost, 0, "no new purchase cost")
        equal(result.options.isUsed, true, "removed part is marked used independently of its original tier")
        equal(box.isDeleted, true, "new box consumed at completion")
        removedComponents[#removedComponents + 1] = result
    end
end
local result, count = runReplacement(PLAYER, "fuelFilter", types.REPLACE_CONSUMABLE)
equal(count, 1, "boxed filter returned")
equal(result.tier, "PREMIUM", "old filter retains its quality instead of the replacement quality")
equal(math.abs(result.options.partState.resource - 0.28) < 0.000001, true, "filter condition follows old clogging")
for quality, tier in pairs({ORIGINAL = "OEM", LIZARD = "AFTERMARKET", PREMIUM = "PREMIUM"}) do
    local result = runReplacement(OWN, "fuelFilter", types.REPLACE_CONSUMABLE, nil, quality)
    equal(result.tier, tier, "boxed filter quality mapping: " .. quality)
end
result, count = runReplacement(OWN, "battery", types.REPLACE_CONSUMABLE, true)
equal(count, 1, "stock battery returned")
equal(result.position[1], 12, "stock return uses saved source position")
equal(result.state.health, 0.4, "stock return preserves old health")
result, count = runReplacement(DEALER, "radiator", types.REPLACE_COMPONENT)
equal(count, 0, "dealer-supplied parts produce no item")
succeeds = false
local _, count, box = runReplacement(PLAYER, "radiator", types.REPLACE_COMPONENT)
equal(count, 0, "failed replacement produces no item")
equal(box.isDeleted, nil, "failed replacement does not consume new box")
succeeds = true

-- Maintenance sells only after success, falling back to the old-item return.
local sales = 0
ADS_OwnWorkshop.sellRemovedPartServer = function(ctx, vehicle, procedure, removed)
    if ctx.type ~= OWN then return false end
    equal(removed.state.resource, 0.23, "sale uses old resource")
    equal(removed.tier, "PREMIUM", "sale uses old tier")
    sales = sales + 1
    return true
end
result, count, box = runReplacement(OWN, "radiator", types.REPLACE_COMPONENT, nil, "PREMIUM")
equal(count, 0, "successful automatic sale spawns no duplicate")
equal(sales, 1, "one sale per successful replacement")
equal(box.isDeleted, true, "automatic sale still consumes new part")
succeeds = false
runReplacement(OWN, "radiator", types.REPLACE_COMPONENT, nil, "PREMIUM")
equal(sales, 1, "failed replacement cannot sell anything")
succeeds = true
ADS_OwnWorkshop.sellRemovedPartServer = function() return false end
result, count = runReplacement(OWN, "radiator", types.REPLACE_COMPONENT)
equal(count, 1, "failed credit keeps the physical part")

-- Storekeeper purchases have no physical source box, but the old part must
-- still be available for either keeping or selling.
ADS_OwnWorkshop.needsPhysicalParts = function() return false end
local drop = ADS_Utils.getDropPositionBesideVehicle
ADS_Utils.getDropPositionBesideVehicle = function() return 7, 2, 9 end
local boughtVehicle = {isServer = true, spec_AdvancedDamageSystem = {activeBreakdowns = {}}}
installed.resource, installed.stress, installed.partType = 0.5, 0.2, AdvancedDamageSystem.PART_TYPES.PREMIUM
local bought = P.getRemovedProcedurePart({type = OWN}, boughtVehicle, {procedures = {}},
    {type = types.REPLACE_COMPONENT, targetId = "radiator"})
equal(bought.state.resource, 0.5, "catalog replacement retains the old part")
equal(bought.tier, "PREMIUM", "catalog replacement retains the old tier")
equal(bought.position[1], 7, "catalog part returned beside vehicle")
bought = P.getRemovedProcedurePart({type = OWN}, boughtVehicle, {procedures = {}},
    {type = types.REPLACE_CONSUMABLE, targetId = "battery"})
equal(bought.state.health, 0.4, "catalog battery replacement retains old health")
ADS_Utils.getDropPositionBesideVehicle = drop
ADS_OwnWorkshop.needsPhysicalParts = function(ctx) return ctx.definition.key == "OWN" end

-- The same serializer is used for savegames and network state. Empty optional
-- values retain field alignment, while older procedures keep their layout.
for _, partState in ipairs({{grade = "M", quality = "PREMIUM", health = 0.8, soc = 0.6},
    {grade = "L", quality = "LIZARD", clogging = 0.7, permanentClogging = 0.4}}) do
    local procedure = {type = types.REPLACE_CONSUMABLE, targetId = partState.health and "battery" or "airFilter",
        stockCost = 123.45, stockPartState = partState, stockPartPosition = {-12.5, 2.25, 84.125}}
    local order = {id = 4, workshopType = OWN, procedures = {procedure}, completedProcedures = {procedure}}
    local encoded = M.serializeWorkOrder(order)
    local restored = M.deserializeWorkOrder(encoded)
    for _, p in ipairs({restored.procedures[1], restored.completedProcedures[1]}) do
        equal(p.stockPartPosition[1], -12.5, "source position survives reload")
        equal(p.stockPartPosition[2], 2.25, "source height survives reload")
        for key, value in pairs(partState) do equal(p.stockPartState[key], value, "part state survives reload: " .. key) end
    end
    equal(M.serializeWorkOrder(restored), encoded, "save/network serialization is symmetrical")
    procedure.stockPartPosition, procedure.stockPartState = nil, nil
    restored = M.deserializeWorkOrder(M.serializeWorkOrder(order))
    equal(restored.procedures[1].stockCost, 123.45, "legacy stock cost retained")
    equal(restored.procedures[1].stockPartPosition, nil, "older orders have no source position")
end

-- The stock source is gone by completion: remember its position before use.
local source = {isServer = true, rootNode = {x = 6, y = 3, z = 9}, getOwnerFarmId = function() return 1 end}
ADS_ConsumablePack.takePartServer = function(object)
    object.isDeleted, object.rootNode = true, nil
    return {grade = "M", quality = "ORIGINAL", health = 1, soc = 1}, 50
end
local savedScan = P.scanParts
P.scanParts = function()
    return {stock = {{object = source, kind = "pack", key = "battery", tier = "ORIGINAL", grade = "M", amount = 1}}}
end
local ok, cost, state, position = P.takeStock({isServer = true, getOwnerFarmId = source.getOwnerFarmId},
    {kind = "pack", key = "battery", tier = "ORIGINAL", grade = "M", amount = 1})
P.scanParts = savedScan
equal(ok, true, "stock part consumed")
equal(source.isDeleted, true, "source removed")
equal(position[2], 3, "source position captured before deletion")
equal(cost, 50, "purchase cost unchanged")

-- Reinstall each returned component through the actual component installer.
-- A removed PREMIUM/AFTERMARKET part must retain both quality and condition.
ADS_Components.getComponentState = getComponentState
ADS_Components.recalculateSystemResources = function() end
local target = {isServer = true, spec_AdvancedDamageSystem = {
    components = {radiator = {}}, activeBreakdowns = {}
}}
for _, removed in ipairs(removedComponents) do
    equal(ADS_Components.replaceComponent(target, "radiator", AdvancedDamageSystem.PART_TYPES[removed.tier], {
        partState = removed.options.partState, defectMultiplier = 0
    }), true, "returned component can be installed")
    local installed = getComponentState(target, "radiator")
    equal(installed.partType, AdvancedDamageSystem.PART_TYPES[removed.tier], "reinstallation retains original tier")
    equal(installed.resource, 0.23, "reinstallation retains resource")
    equal(installed.stress, 0.19, "reinstallation retains stress")
    equal(ADS_Components.isPartDefectRevealed(target, "radiator"), true, "reinstallation restores the discovery")
end
print("ADS_RemovedParts: replacement lifecycle, condition, source positions and save/network symmetry passed")

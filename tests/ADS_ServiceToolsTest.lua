-- Tools of component work (F1, claude/part-service-requirements.md): the
-- registry lists what a repair or a replacement physically needs, every
-- place has a kit (dealer, mobile van, player, own workshop by its bought
-- equipment) and one rule compares them. Maintainability decides the
-- scanner of simple and complex vehicles.
-- Run with: node tmp/lua-check/run-lua.js tests/ADS_ServiceToolsTest.lua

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

local W = ADS_Workshop
local M = ADS_Maintenance
local O = ADS_OwnWorkshop
local TYPES = AdvancedDamageSystem.WORKSHOP

local function tools(id, operation, vehicle)
    return table.concat(M.getComponentRequiredTools(ADS_Components.getComponentDefinition(id),
        operation, vehicle) or {"nil"}, ",")
end
local function vehicleWith(maintainability)
    return {spec_AdvancedDamageSystem = {maintainability = maintainability}, getOwnerFarmId = function() return 1 end}
end

-- Registry: every component lists its tools, hand tools left out.
equal(tools("cylinderPistonCranktrain", "repair"), "heavyCrane,machining", "engine overhaul")
equal(tools("cylinderPistonCranktrain", "replacement"), "heavyCrane", "engine change")
equal(tools("turbocharger", "replacement"), "", "a turbo changes with hand tools")
equal(ADS_Components.getComponentDefinition("thermostat").workshop.repairAllowed, false, "a thermostat is not repaired")

-- A complete drive can be changed in the field even when rebuilding it needs a bench.
for id, rule in pairs({
    seedOpeners = {"", false}, seedRowUnits = {"welding,machining", true},
    seedMeter = {"machining", true}, seedMechanicalMeterDrive = {"", true},
    seedElectricMeterDrive = {"bench", false}, seedHydraulicMeterDrive = {"bench", false},
    seedMechanicalFan = {"machining", true}, seedHydraulicFan = {"bench", false},
    seedDistribution = {"", true}
}) do
    equal(tools(id, "repair"), rule[1], id .. " repair tools")
    equal(tools(id, "replacement"), id == "seedRowUnits" and "lightCrane" or "", id .. " replacement tools")
    equal(ADS_Components.getComponentDefinition(id).workshop.quickFixAllowed, rule[2], id .. " mobile quick fix")
end

-- Maintainability: the scanner of the injection on simple vehicles, the
-- calibration of a clutch on complex ones.
equal(tools("injectorSet", "replacement", vehicleWith(1.0)), "scanner", "injector codes on an average vehicle")
equal(tools("injectorSet", "replacement", vehicleWith(1.25)), "", "mechanical injection needs no scanner")
equal(tools("dryClutchPack", "replacement", vehicleWith(1.0)), "heavyCrane", "average clutch change")
equal(tools("dryClutchPack", "replacement", vehicleWith(0.8)), "heavyCrane,scanner", "complex vehicle calibrates")
equal(tools("dryClutchPack", "replacement"), "heavyCrane", "no vehicle: average")

-- Kits.
local dealer = W.getContext(TYPES.DEALER, nil)
local mobile = W.getContext(TYPES.MOBILE, nil)
local player = W.getContext(TYPES.PLAYER, nil)
local function missing(ctx, vehicle, list)
    return table.concat(W.getMissingTools(ctx, vehicle, list), ",")
end
equal(missing(dealer, nil, {"heavyCrane", "machining", "bench", "welding"}), "", "the dealer has everything")
equal(missing(mobile, nil, {"jack", "lightCrane", "scanner", "welding"}), "", "the van kit")
equal(missing(mobile, nil, {"lift", "heavyCrane", "machining", "bench"}), "lift,heavyCrane,machining,bench",
    "no workshop tools in the van")
equal(missing(player, nil, {"jack", "scanner"}), "", "the player has a jack and a scanner")
equal(missing(player, nil, {"lightCrane"}), "lightCrane", "no crane in the field")

-- Brake work stays available with the player's basic kit, without a crane.
for _, procedureType in ipairs({M.PROCEDURE_TYPES.REPAIR_COMPONENT, M.PROCEDURE_TYPES.REPLACE_COMPONENT}) do
    local brakeRequirements = M.getProcedureTypeHandler(procedureType).getRequirements(
        vehicleWith(1.0), {type = procedureType, targetId = "brakeMechanisms"})
    equal(missing(player, nil, brakeRequirements.tools), "", "brake work needs no workshop crane")
end

-- The rule names the missing tools.
local requirements = {category = W.WORK_CATEGORIES.COMPONENT_REPLACEMENT, operation = "replacement",
    tools = {"heavyCrane", "scanner"}}
local ok, reason, args = W.checkProcedure(mobile, nil, {}, requirements)
equal(ok, false, "the van cannot change a gearbox")
equal(reason, "workshopToolMissing", "reason")
equal(args[1], "$l10n_ads_ws_tool_heavyCrane", "missing tool named")

-- Service class follows the van kit.
local quote = M.getProcedureTypeHandler(M.PROCEDURE_TYPES.REPLACE_COMPONENT).getRequirements(
    vehicleWith(1.0), {type = M.PROCEDURE_TYPES.REPLACE_COMPONENT, targetId = "cylinderHeadValveTrain"})
equal(quote.serviceClass, "field", "a cylinder head changes in the field with the van crane")
equal(quote.equipmentLevel, nil, "no equipment level for component work")
quote = M.getProcedureTypeHandler(M.PROCEDURE_TYPES.REPAIR_COMPONENT).getRequirements(
    vehicleWith(1.0), {type = M.PROCEDURE_TYPES.REPAIR_COMPONENT, targetId = "cylinderHeadValveTrain"})
equal(quote.serviceClass, "shop", "valve seats need the machining shop")

-- Own workshop: the bought equipment adds its tools.
local equipment = {}
local originalHasEquipment = O.hasEquipment
O.hasEquipment = function(record, id) return equipment[id] == true end
local record = {}
local set = O.getEquipmentTools(record)
equal(next(set), nil, "nothing bought")
equipment.crane = true
equipment.diagnosticBench = true
set = O.getEquipmentTools(record)
equal(set.lightCrane and set.heavyCrane and set.scanner and set.bench, true, "crane and bench tools")
equal(set.machining, nil, "no machining shop yet")
equipment.machiningShop = true
equal(O.getEquipmentTools(record).machining, true, "the machining shop")
O.hasEquipment = originalHasEquipment
equal(O.getEquipmentConfig("weldingStation").TOOLS[1], "welding", "the welding station")

print("ADS_ServiceTools: registry, maintainability, kits and the tools rule passed")

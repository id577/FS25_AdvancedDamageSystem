-- Verify the catalog against the gameplay registries used by the dialog.
local function assertEqual(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance",
        REPAIR = "repair", BROKEN = "broken"},
    WORKSHOP = {DEALER = "dealer"},
    getHasCrawlerTracks = function() return false end,
    hasCVTTransmission = function() return false end,
    getVehicleCapability = function() return false end,
    TRANSMISSION_TYPES = {
        UNKNOWN = "unknown",
        MANUAL = "manual",
        MANUAL_POWERSHIFT = "manual_powershift",
        POWERSHIFT = "powershift",
        AUTOMATIC = "automatic",
        VARIABLE = "variable"
    }
}
VehicleMotor = {TRANSMISSION_TYPE = {POWERSHIFT = 1}}
Event = {}
Class = function() return {} end
InitEventClass = function() end
g_i18n = {
    hasText = function(_, key) return key == "ads_component_alternator" end,
    getText = function(self, key)
        assert(self:hasText(key), "missing localization lookup: " .. key)
        return "Alternator"
    end
}
local texts = {
    catalog_effect_threshold = "From %.0f%% — %s",
    catalog_effect_sources = "Sources — %s",
    catalog_tyre_inner = "Tyre — %s",
    catalog_tyre_front_left = "front left",
    catalog_minutes = "min"
}
ADS_TestLabDialog = {t = function(key) return texts[key] or key end}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehicleProfile.lua")
dofile("scripts/core/ADS_Electrical.lua")
dofile("scripts/core/ADS_VehiclePerformance.lua")
dofile("scripts/core/ADS_Components.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/core/ADS_ImplementState.lua")
dofile("scripts/events/ADS_TestLabEvent.lua")
dofile("gui/dialogs/ADS_TestLabCatalog.lua")

local function find(rows, id, action)
    for _, row in ipairs(rows) do
        if row.id == id and row.action == action then return row end
    end
end

local M = ADS_TestLabCatalog
local tyre = {
    id = "tyre_axisFrontLeft_inner",
    mount = "axisFrontLeft",
    role = "inner",
    systemId = "tyres",
    state = {resource = 0.4}
}
local tractor = {
    isServer = true,
    spec_motorized = {},
    getMotor = function() return {} end,
    spec_AdvancedDamageSystem = {
        vehicleProfile = {transmissionType = AdvancedDamageSystem.TRANSMISSION_TYPES.UNKNOWN},
        components = {
            alternator = {resource = 0.6, stress = 0.2, defect = true},
            turbocharger = {resource = 0.2, installed = false}
        },
        tyres = {byId = {[tyre.id] = tyre}, records = {"slot"}, byRecord = {slot = tyre}},
        activeBreakdowns = {
            ALTERNATOR_FAILURE = {breakdownProgress = 1, componentId = "alternator"},
            COLD_ENGINE = {breakdownProgress = 0.5}
        },
        debugEffects = {ALTERNATOR_OUTPUT_MODIFIER = {value = -0.5}}
    }
}
local components = M.rows(tractor, "components")
local alternator = assert(find(components, "alternator", "resource"))
assertEqual(alternator.name, "Alternator", "existing component localization")
assertEqual(alternator.value, 0.6, "resource uses native fraction")
assertEqual(alternator.stress, 0.2, "component stress")
assertEqual(alternator.defect, true, "component defect")
assertEqual(alternator.failures[1].id, "ALTERNATOR_FAILURE", "component fault selector")
assertEqual(find(components, "turbocharger", "resource"), nil, "dismantled parts are omitted")
local tyreRow = assert(find(components, tyre.id, "resource"))
assertEqual(tyreRow.name, "Tyre — front left", "fitted tyre label uses its position")
assertEqual(tyreRow.value, 0.4, "fitted tyre resource uses live state")
assertEqual(tyreRow.stress, nil, "tyres only expose the resource editor")

local alternatorBreakdown = assert(find(alternator.failures, "ALTERNATOR_FAILURE", "breakdown"))
assertEqual(alternatorBreakdown.value, 1, "active progress")
assert(alternatorBreakdown.detail:find("From 100%%"), "terminal progress is described")
assertEqual(#tyreRow.failures, 0, "tyres have no fault picker")
assertEqual(#M.effectTicks(tractor, tyreRow), 0, "no engine wear ticks on tyres")
local injectorTicks = M.effectTicks(tractor, {action = "resource", id = "injectorSet"})
assertEqual(#injectorTicks, 6, "all distinct injector wear thresholds")
for i, resource in ipairs({0.10, 0.20, 0.25, 0.30, 0.35, 0.40}) do
    assert(math.abs(injectorTicks[i] - resource) < 0.00001, "resource runs opposite to wear")
end
assertEqual(find(components, "TURBOCHARGER_FAILURE", "breakdown"), nil, "absent installed owner")
assertEqual(find(components, "COLD_ENGINE", "breakdown"), nil, "runtime state has no edit row")
assertEqual(#M.rows(tractor, "breakdowns"), 0, "removed breakdown tab returns no rows")
assertEqual(find(components, "FUEL_LINE_AIR_LEAK", "breakdown"), nil, "standalone faults are not components")
assertEqual(#components, 2, "one installed component and one tyre")
local preview = ADS_VehiclePerformance.previewComponentEffects
local before = preview(tractor, alternator.id, alternator.value, alternator.activeFailures)
local draft = preview(tractor, alternator.id, 0.2, {ALTERNATOR_FAILURE = 0.5})
local changes = M.effectChanges(before, draft)
assertEqual(#changes, 3, "wear and breakdown contributions merge by effect")
local output = assert(find(changes, "ALTERNATOR_OUTPUT_MODIFIER"))
assertEqual(output.current, "-100%", "terminal failure dominates partial reduction")
assertEqual(output.draft, "-47.5%", "core minimum aggregation chooses the stronger source")
assertEqual(output.direction, -1, "less lost output is an improvement")
local charge = assert(find(changes, "ALTERNATOR_CHARGE_DROPOUT_EFFECT"))
assertEqual(charge.current, "2 min")
assertEqual(charge.draft, "10.5 min")
assertEqual(charge.direction, -1, "a longer interval means fewer interruptions")
local wear = preview(tractor, alternator.id, 0.2, {})
local healthy = preview(tractor, alternator.id, 0.6, {})
assertEqual(next(healthy), nil, "manual effects, baseline smoke and other faults are excluded")
local added = assert(find(M.effectChanges(healthy, wear), "ALTERNATOR_OUTPUT_MODIFIER"))
assertEqual(added.current, "—")
assertEqual(added.draft, "-7.25%", "quantized quadratic wear value")
assertEqual(added.direction, 1)
local removed = assert(find(M.effectChanges(wear, healthy), "ALTERNATOR_OUTPUT_MODIFIER"))
assertEqual(removed.draft, "—")
assertEqual(removed.direction, -1)
assertEqual(M.effectChanges(wear, wear)[1].direction, 0, "unchanged effects stay neutral")
assertEqual(tractor.spec_AdvancedDamageSystem.components.alternator.resource, 0.6, "wear preview is read-only")
assertEqual(tractor.spec_AdvancedDamageSystem.activeBreakdowns.ALTERNATOR_FAILURE.breakdownProgress, 1,
    "failure preview is read-only")

local effects = M.rows(tractor, "effects")
local dropout = assert(find(effects, "ALTERNATOR_CHARGE_DROPOUT_EFFECT", "effect"))
assertEqual(dropout.min, 0.1, "effect registry lower bound")
assertEqual(dropout.max, 120, "effect registry upper bound")
assert(dropout.hasParameters, "effect schema exposes required parameters")
assertEqual(dropout.extra, "duration=1500", "inactive effect gets an applicable registry default")
assertEqual(find(effects, "IMPLEMENT_WORK_AREA_SKIP", "effect"), nil, "implement effect omitted")
assertEqual(find(effects, "TURBO_WHISTLE_NOISE_EFFECT", "effect"), nil, "uninstalled effect owner")

local active = M.rows(tractor, "active")
assert(find(active, "ALTERNATOR_FAILURE", "breakdown"), "active breakdown can be edited")
assert(find(active, "COLD_ENGINE"), "runtime state is read-only")
local manual = assert(find(active, "ALTERNATOR_OUTPUT_MODIFIER", "effect"))
assertEqual(manual.value, -0.5, "manual row exposes manual value")
local resolved = assert(find(active, "ALTERNATOR_OUTPUT_MODIFIER"))
assertEqual(resolved.value, -1, "read-only row exposes resolved value")
assert(resolved.detail:find("Alternator"), "resolved row lists natural owner")
assert(resolved.detail:find("catalog_manual_effects"), "resolved row identifies manual source")

tractor.spec_AdvancedDamageSystem.activeBreakdowns.ALTERNATOR_FAILURE = nil
tractor.spec_AdvancedDamageSystem.activeBreakdowns.ENGINE_SEIZURE = {breakdownProgress = 0.3}
tractor.spec_AdvancedDamageSystem.components.cylinderPistonCranktrain = {resource = 0.55}
components = M.rows(tractor, "components")
local engine = assert(find(components, "cylinderPistonCranktrain", "resource"))
assertEqual(#engine.failures, 1, "condition-triggered failures never appear in the component picker")
assertEqual(engine.failures[1].id, "CYLINDER_PISTON_CRANKTRAIN_FAILURE", "only the stress-triggered fault remains")
local seizure = preview(tractor, engine.id, engine.value, engine.activeFailures)
assertEqual(seizure.ENGINE_FAILURE.value, true, "condition-triggered faults are included in active effects")
assert(find(M.rows(tractor, "active"), "ENGINE_SEIZURE", "breakdown"), "active seizure remains accessible")
tractor.spec_AdvancedDamageSystem.adsVehicleCapabilities = {harvestProfile = {id = "cotton", unloading = "module"}}
tractor.spec_AdvancedDamageSystem.components.cottonPickingUnit = {resource = 0.8}
local cotton = assert(find(M.rows(tractor, "components"), "cottonPickingUnit", "resource"))
assertEqual(#cotton.failures, 2, "both selectable cotton picking failures can be triggered by stress")

local implement = {
    spec_AdvancedDamageSystemImplement = {
        components = {seedRowUnits = {resource = 1}},
        implementCapabilities = {seeding = {}},
        debugEffects = {IMPLEMENT_WORK_AREA_SKIP = {value = 0.25, mode = 1, duration = 250}}
    }
}
effects = M.rows(implement, "effects")
local skip = assert(find(effects, "IMPLEMENT_WORK_AREA_SKIP", "effect"))
assertEqual(skip.extra, "duration=250 mode=1 period=1400 pos=0.5", "explicit values override defaults")
assertEqual(skip.originalExtra, "duration=250 mode=1", "original active extras remain separate")
assertEqual(implement.spec_AdvancedDamageSystemImplement.debugEffects.IMPLEMENT_WORK_AREA_SKIP.pos, nil)
local side = assert(find(effects, "IMPLEMENT_SIDE_PULL", "effect"))
assertEqual(side.extra, "maxRatio=0.45")
assertEqual(side.originalExtra, "")
assertEqual(find(effects, "BRAKE_FORCE_MODIFIER", "effect"), nil, "motorized effect omitted")
assertEqual(find(M.rows(implement, "components"), "FUEL_LINE_AIR_LEAK", "breakdown"), nil,
    "motorized standalone breakdown omitted")
local loader = {
    spec_AdvancedDamageSystemImplement = {
        components = {workEquipmentHydraulicCylinders = {resource = 0.75}},
        implementCapabilities = {isTractorFrontLoader = true}
    }
}
local loaderEffects = M.rows(loader, "effects")
assert(find(loaderEffects, "WORK_EQUIPMENT_CYLINDER_LEAKAGE_EFFECT", "effect"),
    "loader offers its shared boom effect")
assertEqual(find(loaderEffects, "BRAKE_FORCE_MODIFIER", "effect"), nil, "loader omits tractor brakes")
assertEqual(find(loaderEffects, "IMPLEMENT_WORK_AREA_SKIP", "effect"), nil, "loader omits tillage effect")
assertEqual(#M.rows(nil, "active"), 0, "missing target clears rows")

print("ADS Test Lab catalog fixtures passed")

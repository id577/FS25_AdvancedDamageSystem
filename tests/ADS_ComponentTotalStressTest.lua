-- Lifetime operational stress and factor attribution: lifecycle, persistence and HUD.
-- Run: python tests/run_tests.py ADS_ComponentTotalStressTest.lua
local checks = 0
local function equal(actual, expected, label)
    checks = checks + 1
    assert(actual == expected, label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function near(actual, expected, label)
    checks = checks + 1
    assert(math.abs(actual - expected) < 0.000000001, label .. ": " .. tostring(actual))
end
local function upvalue(fn, wanted)
    for index = 1, 100 do
        local name, value = debug.getupvalue(fn, index)
        if name == wanted then return value end
        if name == nil then break end
    end
    error("Missing upvalue: " .. wanted)
end
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
AdvancedDamageSystem = {PART_TYPES = {OEM = "OEM", USED = "USED", PREMIUM = "PREMIUM"}}
ADS_VehiclePerformance = {
    ConditionRegistry = {}, CONDITION_KINDS = {COMPONENT = "component"},
    beginEffectUpdateBatch = function() end, endEffectUpdateBatch = function() end,
    invalidateResolvedEffects = function() end, markDirty = function() end,
    didCrossEffectThreshold = function() return false end,
    didResolvedEffectBucketChange = function() return false end
}
local load, event, factorValues = 1, 0, nil
ADS_Factors = {
    get = function(_, id) return factorValues ~= nil and (factorValues[id] or 0) or load end,
    consumeEventImpact = function() local value = event; event = 0; return value end,
    DEFINITIONS_BY_ID = {}
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Components.lua")
dofile("gui/hud/ADS_DebugPanel.lua")
local M = ADS_Components
local hour = 3600000
ADS_Config.COMPONENTS.DEFAULT_VEHICLE_LIFESPAN = 100
ADS_Config.COMPONENTS.VEHICLE_LIFESPAN = 100
ADS_Config.COMPONENTS.SYSTEM_STRESS_GLOBAL_MULTIPLIER = 1
ADS_Config.COMPONENTS.PART_TIERS.OEM = {WEAR_RATE_MULTIPLIER = 1, STRESS_MULTIPLIER = 1, DEFECT_CHANCE = 0}
local definition = {
    id = "alternator", nominalLife = 1, stressMultiplier = 10,
    activityMode = M.ACTIVITY_MODES.ALWAYS, idleMode = false,
    wearFactors = {engineLoad = 1}, eventWearFactors = {shock = {stress = 0.2}},
    wearEffects = {}, failureModes = {}, workshop = {repairAllowed = true}
}
M.COMPONENTS_BY_ID.alternator = definition
local function vehicle(state)
    local result = {
        isServer = true, dirtyCount = 0,
        spec_AdvancedDamageSystem = {components = {alternator = state or {
            resource = 1, stress = 0, totalStress = 0, partType = "OEM"
        }}, reliability = 1, activeBreakdowns = {}, adsDirtyFlag_components = 1},
        getIsADSExcluded = function(self) return self.excluded == true end,
        isUnderService = function(self) return self.servicing == true end,
        raiseDirtyFlags = function(self) self.dirtyCount = self.dirtyCount + 1 end,
        reconcileEffectLifecycle = function() end
    }
    return result
end
local function state(subject) return subject.spec_AdvancedDamageSystem.components.alternator end
local function historyRow(subject, factorId)
    for _, row in ipairs(M.getComponentStressHistory(subject, "alternator")) do
        if row.factorId == factorId then return row end
    end
    error("Missing stress history factor: " .. factorId)
end
local function checkHistoryTotal(subject)
    local total, share = 0, 0
    for _, row in ipairs(M.getComponentStressHistory(subject, "alternator")) do
        total, share = total + row.stress, share + row.share
    end
    near(total, state(subject).totalStress, "history contributions sum to lifetime stress")
    near(share, state(subject).totalStress > 0 and 1 or 0, "history shares sum to one")
end
local v = vehicle()
M.update(v, hour)
near(state(v).totalStress, 0.1, "hourly operational stress is counted")
event = 1
M.update(v, hour)
near(state(v).totalStress, 0.4, "event and hourly stress are both counted")
M.update(v, hour)
near(state(v).totalStress, 0.5, "an event is consumed only once")
near(historyRow(v, "engineLoad").stress, 0.3, "hourly factor has its own history")
near(historyRow(v, "shock").stress, 0.2, "event has its own history")
near(historyRow(v, "engineLoad").share, 0.6, "factor share uses full lifetime stress")
checkHistoryTotal(v)
state(v).resource, state(v).stress = 0.5, 0.49
event = 1
M.update(v, hour)
near(state(v).stress, state(v).resource, "live stress reaches its resource ceiling")
near(state(v).totalStress, 0.8, "lifetime stress counts full generation before capping")
for _ = 1, 3 do M.update(v, hour) end
near(state(v).totalStress, 1.1, "lifetime stress can exceed one hundred percent")

local failure = {kind = "component", effects = {}}
ADS_VehiclePerformance.ConditionRegistry.fixture = failure
v.spec_AdvancedDamageSystem.activeBreakdowns.fixture = {componentId = "alternator", breakdownProgress = 0}
M.update(v, hour)
near(state(v).totalStress, 1.2, "operating a failed component still counts its load")
load = 0
state(v).stress = 0
M.update(v, hour)
near(state(v).totalStress, 1.2, "forcing live stress for a failure adds no lifetime stress")
v.spec_AdvancedDamageSystem.activeBreakdowns = {}
ADS_Config.COMPONENTS.STRESS_RECOVERY_RATE = 10
state(v).stress = 0.2
M.update(v, hour)
near(state(v).stress, 0.1, "live stress recovers")
near(state(v).totalStress, 1.2, "recovery never subtracts lifetime stress")
load = 1
v.servicing, event = true, 1
M.update(v, hour)
near(state(v).totalStress, 1.2, "servicing creates no hourly or event stress")
v.servicing = false
M.update(v, hour, {inactive = true, isUnderRoof = false})
near(state(v).totalStress, 1.2, "parked passive wear creates no stress")
near(historyRow(v, "shock").stress, 0.4, "service and parked time do not replay events")
checkHistoryTotal(v)

-- The accelerated wear above can take the part below the workshop repair limit.
state(v).resource = ADS_Config.MAINTENANCE.COMPONENT_MIN_REPAIR_RESOURCE
equal(M.repairComponent(v, "alternator"), true, "repair succeeds")
near(state(v).totalStress, 1.2, "repair preserves lifetime stress")
equal(M.replaceComponent(v, "alternator", "OEM"), true, "new part installs")
near(state(v).totalStress, 1.2, "new part preserves lifetime stress")
equal(M.replaceComponent(v, "alternator", "USED", {
    partState = {resource = 0.8, stress = 0.3, totalStress = 100}
}), true, "used boxed part installs")
near(state(v).stress, 0.3, "used part carries its live stress")
near(state(v).totalStress, 1.2, "used part imports neither initial nor lifetime stress")
M.update(v, hour)
near(state(v).totalStress, 1.3, "counting continues after replacement")
near(historyRow(v, "engineLoad").stress, 0.9, "repair and replacement preserve factor history")
near(historyRow(v, "shock").stress, 0.4, "used part does not import factor history")
checkHistoryTotal(v)
v.isServer = false
M.update(v, hour)
near(state(v).totalStress, 1.3, "clients never generate lifetime stress")
v.isServer, v.excluded = true, true
M.update(v, hour)
near(state(v).totalStress, 1.3, "excluded vehicles never generate lifetime stress")
v.excluded = false
M.initializeSyncState(v)
local dirtyBefore = v.dirtyCount
state(v).totalStress = state(v).totalStress + 0.0001
equal(M.markDirty(v), false, "a tiny sub-epsilon change stays unflagged immediately")
equal(v.dirtyCount, dirtyBefore, "dirty flag is not raised for sub-epsilon change")
state(v).totalStress = state(v).totalStress + 0.006
equal(M.markDirty(v), true, "accumulated total-only changes mark synchronized state dirty")
equal(v.dirtyCount, dirtyBefore + 1, "dirty flag is raised")

-- The same serializer must preserve all fields in savegames and both streams.
M.getApplicableComponents = function() return {definition} end
local values = {}
local xml = {
    setValue = function(_, key, value) values[key] = value end,
    getValue = function(_, key, fallback) if values[key] ~= nil then return values[key] end; return fallback end
}
state(v).defect, state(v).lastStressTime = true, 7.125
M.saveState(v, xml, "ads")
local restored = vehicle()
M.loadState(restored, xml, "ads")
near(state(restored).totalStress, state(v).totalStress, "save/load retains lifetime stress and precision")
near(state(restored).stress, state(v).stress, "save/load retains live stress separately")
equal(state(restored).defect, true, "defect field retains its index")
near(historyRow(restored, "engineLoad").stress, historyRow(v, "engineLoad").stress,
    "save/load preserves factor attribution")
near(historyRow(restored, "shock").stress, historyRow(v, "shock").stress,
    "save/load preserves event attribution")
local function write(stream, value) stream[#stream + 1] = value end
local function read(stream) stream.index = (stream.index or 0) + 1; return stream[stream.index] end
streamWriteUInt8, streamWriteString = write, write
streamReadUInt8, streamReadString = read, read
streamWriteBool = function(stream, value) write(stream, value); return value end
streamReadBool = read
bitAND = function(a, b) return a == b and a or 0 end
local stream = {}
M.writeStream(v, stream)
M.readStream(restored, stream)
equal(stream.index, #stream, "initial stream is read in full")
near(state(restored).totalStress, state(v).totalStress, "initial stream retains lifetime stress")
near(historyRow(restored, "shock").stress, 0.4, "initial stream preserves event history")
state(v).totalStress = 123.456789123
stream = {}
M.writeUpdateStream(v, stream, 1)
M.readUpdateStream(restored, stream)
equal(stream.index, #stream, "update stream is read in full")
near(state(restored).totalStress, state(v).totalStress, "update stream retains unbounded lifetime stress")
near(historyRow(restored, "engineLoad").stress, 0.9, "update stream preserves factor history")
stream = {}
M.writeUpdateStream(v, stream, 0)
M.readUpdateStream(restored, stream)
equal(#stream, 1, "clean update writes only its presence flag")
for _, legacy in ipairs({
    {2, "alternator|0.8|0.25|0.3|0.7|OEM|2.125"},
    {3, "alternator|0.8|0.25|0.3|0.7|OEM|2.125"},
    {4, "alternator|0.8|0.3|OEM|2.125"},
    {5, "alternator|0.8|0.3|OEM|2.125|1"}
}) do
    values["ads#componentStateVersion"], values["ads#componentsState"] = legacy[1], legacy[2]
    M.loadState(restored, xml, "ads")
    near(state(restored).totalStress, 0, "legacy saves start counting at zero")
    near(state(restored).stress, 0.3, "legacy live stress is not imported into total")
    near(state(restored).resource, 0.8, "legacy resource is preserved")
    near(state(restored).lastStressTime, 2.125, "legacy last stress time is preserved")
    equal(state(restored).defect, legacy[1] == 5, "legacy defect compatibility")
end
values["ads#componentStateVersion"] = 6
values["ads#componentsState"] = "alternator|0.8|0.3|OEM|2.125|1|2.5"
M.loadState(restored, xml, "ads")
near(state(restored).totalStress, 2.5, "version 6 keeps the existing lifetime counter")
local oldHistory = M.getComponentStressHistory(restored, "alternator")
equal(#oldHistory, 1, "version 6 has one pre-tracking entry")
equal(oldHistory[1].isUnattributed, true, "legacy stress is explicitly unattributed")
near(oldHistory[1].stress, 2.5, "legacy stress is not assigned invented causes")
state(restored).defect = false
M.update(restored, hour)
near(historyRow(restored, "engineLoad").stress, 0.1, "tracking starts with newly generated stress")
near(M.getComponentStressHistory(restored, "alternator")[1].stress, 2.5,
    "new generation leaves the pre-tracking amount unchanged")
checkHistoryTotal(restored)
M.saveState(restored, xml, "ads")
local legacyRestored = vehicle()
M.loadState(legacyRestored, xml, "ads")
checkHistoryTotal(legacyRestored)
equal(M.getComponentStressHistory(legacyRestored, "alternator")[1].isUnattributed, true,
    "pre-tracking history survives another save/load")
for _, invalid in ipairs({"-1", "nan", "inf", "bad"}) do
    values["ads#componentStateVersion"] = 7
    values["ads#componentsState"] = "alternator|0.8|0.3|OEM|2.125|0|" .. invalid .. "|"
    M.loadState(restored, xml, "ads")
    near(state(restored).totalStress, 0, "invalid lifetime stress gets a safe default")
    near(state(restored).resource, 0.8, "invalid lifetime stress does not discard the saved part")
end
M.initializeFromOperatingHours(restored, 1000)
near(state(restored).totalStress, 0, "estimated historical use creates no lifetime stress")
equal(#M.getComponentStressHistory(restored, "alternator"), 0, "generated past use invents no factor history")
M.initializeFromConditionLevel(restored, 0.5, 0)
near(state(restored).totalStress, 0, "generated initial condition creates no lifetime stress")

-- Oil, part, defect, lifespan, reliability and effect multipliers are counted
-- at the time of generation; changing them must never rewrite old entries.
definition.wearFactors = {engineLoad = 2, engineOverheat = 1, engineLubricationDeficit = 0}
factorValues = {engineLoad = 0.5, engineOverheat = 0.25}
ADS_Consumables = {getOilStressProfile = function(_, key)
    equal(key, "motorOil", "attribution uses the part's lubricating oil")
    return {engineLoad = 0.5, engineOverheat = 2}, 1.5
end}
ADS_Config.COMPONENTS.VEHICLE_LIFESPAN = 50
ADS_Config.COMPONENTS.SYSTEM_STRESS_GLOBAL_MULTIPLIER = 2
ADS_Config.COMPONENTS.PART_TIERS.PREMIUM = {WEAR_RATE_MULTIPLIER = 1, STRESS_MULTIPLIER = 0.5}
ADS_Config.COMPONENTS.DEFECT = {WEAR_RATE_MULTIPLIER = 1, STRESS_MULTIPLIER = 3}
ADS_VehiclePerformance.resolveEffectForComponent = function() return 0.5 end
local scaled = vehicle({resource = 1, stress = 0, totalStress = 0, partType = "PREMIUM", defect = true})
scaled.spec_AdvancedDamageSystem.reliability = 2
event = 0.5
M.update(scaled, hour)
near(historyRow(scaled, "engineLoad").stress, 0.1125, "load history includes every multiplier")
near(historyRow(scaled, "engineOverheat").stress, 0.1125, "heat history uses its own oil multiplier")
near(historyRow(scaled, "shock").stress, 0.15, "event history uses discrete impact modifiers")
near(state(scaled).totalStress, 0.375, "scaled contributions preserve total stress")
checkHistoryTotal(scaled)
equal(#M.getComponentStressHistory(scaled, "alternator"), 3, "zero contributions add no history rows")
local hourlyBefore = historyRow(scaled, "engineLoad").stress
ADS_Config.COMPONENTS.SYSTEM_STRESS_GLOBAL_MULTIPLIER = 0
M.update(scaled, hour)
near(historyRow(scaled, "engineLoad").stress, hourlyBefore, "new settings never rewrite the past")

ADS_Factors.FACTOR_ALIASES = {oldLoad = "engineLoad"}
values["ads#componentStateVersion"] = 7
values["ads#componentsState"] = "alternator|0.8|0.3|OEM|2.125|0|1|oldLoad:0.2,engineLoad:0.3,retiredFactor:0.5,bad:nan,negative:-1,broken"
M.loadState(restored, xml, "ads")
near(historyRow(restored, "engineLoad").stress, 0.5, "factor aliases merge into their canonical history")
near(historyRow(restored, "retiredFactor").stress, 0.5, "removed factors retain their historical contribution")
equal(#M.getComponentStressHistory(restored, "alternator"), 2, "malformed and negative history entries are ignored")
checkHistoryTotal(restored)
M.saveState(restored, xml, "ads")
local savedHistory = values["ads#componentsState"]
M.saveState(restored, xml, "ads")
equal(values["ads#componentsState"], savedHistory, "history serialization has stable field ordering")
M.initializeSyncState(restored)
state(restored).stressHistory.engineLoad = 0.4
state(restored).stressHistory.retiredFactor = 0.6
equal(M.markDirty(restored), true, "attribution-only changes mark state dirty")

-- Many small updates and a single equivalent interval give the same history.
ADS_Config.COMPONENTS.VEHICLE_LIFESPAN = 100
ADS_Config.COMPONENTS.SYSTEM_STRESS_GLOBAL_MULTIPLIER = 1
ADS_VehiclePerformance.resolveEffectForComponent = nil
ADS_Consumables = nil
factorValues = nil
definition.wearFactors = {engineLoad = 1}
local smallSteps, largeStep = vehicle(), vehicle()
for _ = 1, 100 do M.update(smallSteps, hour / 100) end
M.update(largeStep, hour)
near(historyRow(smallSteps, "engineLoad").stress, historyRow(largeStep, "engineLoad").stress,
    "attribution respects the owning timer's accumulated time")
checkHistoryTotal(smallSteps)

local buildView = upvalue(ADS_DebugPanel.drawActiveVehicleHUD, "buildComponentDebugView")
local buildLayout = upvalue(ADS_DebugPanel.drawActiveVehicleHUD, "buildComponentGridLayout")
local drawGrid = upvalue(ADS_DebugPanel.drawActiveVehicleHUD, "drawComponentGrid")
g_i18n = {getText = function(_, key)
    if key == "ads_debug_total_stress_short" then return "TS%" end
    if key == "ads_debug_total_stress_label" then return "Lifetime operational stress" end
    if key == "ads_debug_event_impact_format" then return "%s: %.3f %.3f %.2f" end
    return key
end}
state(restored).totalStress = 123.456789123
local view = buildView(restored, restored.spec_AdvancedDamageSystem)
near(view.entriesById.alternator.totalStress, 123.456789123, "HUD uses synchronized total without a cap")
local texts = {}
getTextWidth = function(size, text) return size * #text * 0.25 end
drawGrid({
    gridWidth = 0.90, gridX = 0, topY = 1, lineHeight = 0.012, textSize = 0.007,
    self = {debugSelectedComponentId = "alternator"}, vehicle = restored,
    registerButton = function() end, queueRectangle = function() end,
    queueText = function(x, y, size, text) texts[#texts + 1] = text end
}, view, buildLayout(view, 0.012))
local header, row, detail = false, false, false
for _, text in ipairs(texts) do
    header = header or text == "TS%"
    row = row or text == "12345.68"
    detail = detail or string.find(text, "Lifetime operational stress 12345.68%", 1, true) ~= nil
end
equal(header, true, "grid has a lifetime stress column")
equal(row, true, "component row displays the unbounded total in percent")
equal(detail, true, "selected component explains lifetime stress")

-- Selected history fits the reserved panel area in both supported fixture
-- languages, including old stress and factors absent from today's definition.
for _, language in ipairs({"en", "ru"}) do
    local file = assert(io.open("translations/l10n_" .. language .. ".xml", "r"))
    local translations = {}
    for key, value in string.gmatch(file:read("*a"), '<text name="([^"]+)" text="([^"]*)"') do
        translations[key] = value
    end
    file:close()
    g_i18n.getText = function(_, key) return assert(translations[key], "Missing translation: " .. key) end
    state(restored).stressHistory = {engineLoad = 100, __unattributed = 23.456789123}
    view = buildView(restored, restored.spec_AdvancedDamageSystem, "alternator")
    local layout = buildLayout(view, 0.012)
    local unselectedLayout = buildLayout(buildView(restored, restored.spec_AdvancedDamageSystem), 0.012)
    near(layout.totalHeight - unselectedLayout.totalHeight, 5 * 0.012,
        "panel reserves title, headings, rows and separation")
    local commands = {}
    local context = {
        gridWidth = 0.90, gridX = 0, topY = 1, lineHeight = 0.012, textSize = 0.007,
        self = {debugSelectedComponentId = "alternator"}, vehicle = restored,
        registerButton = function() end, queueRectangle = function() end,
        queueText = function(x, y, size, text)
            commands[#commands + 1] = {x = x, y = y, size = size, text = text}
        end
    }
    drawGrid(context, view, layout)
    local title, legacyLabel, factorAmount = false, false, false
    for _, command in ipairs(commands) do
        title = title or command.text == translations.ads_debug_stress_history_title
        legacyLabel = legacyLabel or command.text == translations.ads_debug_stress_history_unattributed
        factorAmount = factorAmount or command.text == "10000.000"
        equal(command.y >= context.topY - layout.totalHeight, true, "history stays within reserved panel height")
        if command.text == translations.ads_debug_stress_history_unattributed then
            equal(command.x + getTextWidth(command.size, command.text) < context.gridWidth * 0.65,
                true, "legacy factor name fits before numeric columns")
        end
    end
    equal(title, true, "selected component shows the translated history title")
    equal(legacyLabel, true, "selected component shows pre-tracking stress")
    equal(factorAmount, true, "selected component shows each factor's lifetime contribution")
    state(restored).stressHistory, state(restored).totalStress = {}, 0
    view = buildView(restored, restored.spec_AdvancedDamageSystem, "alternator")
    commands = {}
    drawGrid(context, view, buildLayout(view, 0.012))
    local emptyLabel = false
    for _, command in ipairs(commands) do
        emptyLabel = emptyLabel or command.text == translations.ads_debug_stress_history_empty
    end
    equal(emptyLabel, true, "empty history explains that no stress has accumulated")
    state(restored).totalStress = 123.456789123
end
print("Component total stress: " .. checks .. " checks passed")

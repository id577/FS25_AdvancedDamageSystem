-- Inspection depth must survive grouping, work receipts and reopening history.
-- Run with: python tests/run_tests.py ADS_InspectionLogTest.lua
local checks = 0
local function equal(actual, expected, label)
    checks = checks + 1
    assert(actual == expected, label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
Class = function() return {} end
MessageDialog = {}
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
g_modsDirectory = "C:/Mods/"
g_baseDirectory = "C:/Game/"
g_currentMission = {time = 0, environment = {currentDay = 1, dayTime = 0}}
FillType = {ELECTRICCHARGE = 777}
VehicleMotor = {TRANSMISSION_TYPE = {POWERSHIFT = 1}}
AttacherJoints = {JOINTTYPE_IMPLEMENT = 1}
Logging = {warning = function() end}
MotorState = {OFF = 0, IGNITION = 1, ON = 2}
g_i18n = {
    getText = function(_, key) return key end,
    formatMoney = function(_, value) return tostring(value) end
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")
dofile("gui/dialogs/ADS_MaintenanceLogDialog.lua")
local M, D = ADS_Maintenance, ADS_MaintenanceLogDialog
local P, L = M.PROCEDURE_TYPES, M.INSPECTION_LEVELS
local originalLifespan = ADS_Config.COMPONENTS.VEHICLE_LIFESPAN
ADS_Config.COMPONENTS.VEHICLE_LIFESPAN = 200
equal(ADS_Components.getComponentNominalLifeHours("radiator"), 200, "radiator nominal life follows the configured lifespan")
equal(ADS_Components.getComponentNominalLifeHours("coolantPump"), 170, "component nominal life applies its individual lifespan factor")
equal(ADS_Components.getComponentNominalLifeHours("thermostat"), 180, "thermostat nominal life uses its regulation-life factor")
equal(ADS_Components.getComponentNominalLifeHours("starterMotor"), nil, "event-based components do not invent an hourly life")
equal(ADS_Components.getComponentNominalLifeCycles("starterMotor"), 600, "starter cycle life follows lifespan and its individual resource factor")
equal(ADS_Components.getComponentNominalLifeCycles("radiator"), nil, "hour-based parts do not invent a cycle life")
equal(ADS_Components.getComponentNominalLifeCycles("unknownComponent"), nil, "unknown parts have no cycle-life estimate")
equal(ADS_Components.getComponentNominalLifeHours("unknownComponent"), nil, "unknown components have no nominal-life estimate")
ADS_Config.COMPONENTS.VEHICLE_LIFESPAN = originalLifespan
local definitions = {
    ADS_Components.getComponentDefinition("radiator"),
    ADS_Components.getComponentDefinition("starterMotor")
}
ADS_Components.getApplicableComponents = function() return definitions end
AdvancedDamageSystem.getVehicleCapability = function() return false end

local function conditionData()
    return {
        operatingHours = 10, condition = 0.73, service = 0.82,
        batterySoc = 0.67, batteryHealth = 0.73,
        components = {
            radiator = {resource = 0.73, efficiency = 0.87, stress = 0.31},
            starterMotor = {resource = 0.43, efficiency = 0.73, stress = 0.17}
        },
        consumables = {
            motorOil = {level = 0.87, quality = 0.73},
            transmissionHydraulicOil = {level = 0.63, quality = 0.31},
            coolant = {level = 0.91, quality = 0.62},
            chassisLubrication = {level = 0.3},
            workUnitLubrication = {level = 0.55},
            harvestDriveLubrication = {level = 0.35},
            harvestProcessingLubrication = {level = 0.45},
            harvestUnloadingLubrication = {level = 0.78},
            loaderLubrication = {level = 0.76},
            hitchLubrication = {level = 0.9},
            ptoLubrication = {level = 0.6},
            implementJointLubrication = {level = 0.8},
            implementBearingLubrication = {level = 0.7},
            implementChainLubrication = {level = 0.6},
            hydraulicOil = {level = 0.75, quality = 0.85},
            gearOil = {level = 0.86, quality = 0.68},
            hydraulicOilFilter = {clogging = 0.25},
            oilFilter = {clogging = 0.27},
            airFilter = {clogging = 0.18},
            fuelFilter = {clogging = 0.41},
            transmissionHydraulicOilFilter = {clogging = 0.62},
            battery = {charge = 0.67, health = 0.73}
        },
        activeBreakdowns = {}, selectedBreakdowns = {},
        activeEffects = {FUEL_CONSUMPTION_MODIFIER = {value = 0.23}}
    }
end

local function inspection(level, orderId, data)
    data = data or conditionData()
    local detailed = level >= L.CONSUMABLES
    local snapshot = table.concat({
        "2", tostring(level),
        ADS_Utils.encodeOptionalFloat(detailed and data.condition or nil),
        ADS_Utils.encodeOptionalFloat(detailed and data.service or nil),
        ADS_Utils.encodeDelimitedString(ADS_Utils.serializeBreakdowns({})),
        ADS_Utils.encodeDelimitedString(ADS_Utils.serializeConsumablesSnapshot(data.consumables)),
        ADS_Utils.encodeDelimitedString(ADS_Utils.serializeComponentSnapshot(detailed and data.components or nil))
    }, "|")
    return {
        id = 1, type = "inspection", procedureType = P.INSPECTION,
        inspectionLevel = level, inspectionSnapshot = snapshot, workOrderId = orderId or 1,
        isVisible = true, isCompleted = true, conditionData = data, price = 100
    }
end

local function work(procedureType, targetId, orderId)
    return {
        id = 2, type = "maintenance", procedureType = procedureType,
        targetId = targetId, workOrderId = orderId or 1,
        isVisible = true, isCompleted = true, conditionData = conditionData(), price = 50
    }
end

local function vehicleWith(entries)
    local vehicle = {spec_AdvancedDamageSystem = {maintenanceLog = entries}}
    function vehicle:getMotor() return {peakMotorPower = 100} end
    function vehicle:getOperatingTime() return 99 * 3600000 end
    function vehicle:getActiveBreakdowns()
        return {FUTURE_FAULT = {componentId = "radiator", isVisible = true}}
    end
    return vehicle
end

local function dialogFor(entries)
    local dialog = {vehicle = vehicleWith(entries), selectedLogIndex = 1}
    dialog.getSelectedLogEntry = D.getSelectedLogEntry
    D.rebuildVisibleLogData(dialog)
    D.rebuildHistoricalData(dialog)
    return dialog
end

local function rowFor(sections, id)
    for _, section in ipairs(sections) do
        for _, row in ipairs(section.items) do
            if row.consumableKey == id or row.componentId == id then
                return row
            end
        end
    end
    error("Missing row: " .. id)
end

local function specFor(dialog, key)
    for _, spec in ipairs(D.buildHistoricalVehicleSpecs(dialog.vehicle, dialog.selectedEntry, true)) do
        if spec.key == key then return spec end
    end
    error("Missing spec: " .. key)
end

local visual = dialogFor({inspection(L.BREAKDOWNS)})
equal(#visual.componentSections, 0, "visual inspection reveals no component measurements")
equal(#visual.consumableSections, 3, "visual inspection reveals every consumable section")
for _, key in ipairs({"motorOil", "transmissionHydraulicOil", "coolant"}) do
    local row = rowFor(visual.consumableSections, key)
    local expected = string.format("%d%%", conditionData().consumables[key].level * 100 + 0.5)
    equal(row.metrics[1].value, expected, "visual fluid level is exact: " .. key)
    equal(row.metrics[2].noData, false, "visual inspection reveals fluid quality: " .. key)
    equal(row.metrics[2].value, "", "visual fluid quality remains approximate: " .. key)
    equal(visual.selectedEntry.conditionData.consumables[key].quality, conditionData().consumables[key].quality,
        "visual inspection confirms fluid quality: " .. key)
end
for _, key in ipairs({"oilFilter", "airFilter", "fuelFilter", "transmissionHydraulicOilFilter"}) do
    local metric = rowFor(visual.consumableSections, key).metrics[1]
    equal(metric.noData, false, "visual inspection reveals filter condition: " .. key)
    equal(metric.value, "", "visual filter condition remains approximate: " .. key)
    equal(visual.selectedEntry.conditionData.consumables[key].clogging, conditionData().consumables[key].clogging,
        "visual inspection confirms filter contamination: " .. key)
end
equal(rowFor(visual.consumableSections, "battery").metrics[1].noData, false, "visual inspection reveals battery condition")
equal(rowFor(visual.consumableSections, "battery").metrics[2].noData, false, "visual inspection reveals battery charge")
equal(visual.selectedEntry.conditionData.condition, nil, "visual condition stays unknown")
equal(specFor(visual, "ads_report_system_condition_power").ratio, nil, "visual performance stays unknown")
equal(visual.selectedEntry.conditionData.activeBreakdowns.FUTURE_FAULT, nil, "current faults never enter history")

local visualFaultEntry = inspection(L.BREAKDOWNS)
local fields = {}
for field in string.gmatch(visualFaultEntry.inspectionSnapshot .. "|", "(.-)|") do
    fields[#fields + 1] = field
end
fields[5] = ADS_Utils.encodeDelimitedString(ADS_Utils.serializeBreakdowns({
    RADIATOR_FAILURE = {componentId = "radiator", isVisible = true}
}))
visualFaultEntry.inspectionSnapshot = table.concat(fields, "|")
local visualFault = rowFor(dialogFor({visualFaultEntry}).componentSections, "radiator")
equal(visualFault.status, "ads_ws_component_status_fault", "visual inspection keeps its confirmed fault")
equal(visualFault.metrics[1].noData, true, "a visible fault does not measure resource")
equal(visualFault.metrics[3].noData, true, "a visible fault does not measure stress")

local standard = dialogFor({inspection(L.CONSUMABLES)})
local radiator = rowFor(standard.componentSections, "radiator")
equal(radiator.metrics[1].value, "", "standard resource has no exact percentage")
equal(radiator.metrics[1].barValue, 0.8, "standard resource uses 20%-band ceiling segments")
equal(radiator.metrics[2].value, "", "standard efficiency has no exact percentage")
equal(radiator.metrics[2].barValue, 1, "standard efficiency uses 20%-band ceiling segments")
equal(radiator.metrics[3].noData, true, "standard inspection reveals no stress reading")
equal(radiator.metrics[3].barValue, nil, "standard stress is unknown rather than a zero or approximate bar")
equal(standard.selectedEntry.confirmedData.items.components.radiator.fields.stress, nil,
    "legacy standard snapshots cannot expose stored stress")
equal(standard.selectedEntry.confirmedData.items.components.radiator.sources.stress, nil,
    "standard inspection is not a stress confirmation source")
equal(rowFor(standard.consumableSections, "motorOil").metrics[1].value, "87%", "fluid level remains directly observable")
for _, key in ipairs({"motorOil", "transmissionHydraulicOil", "coolant"}) do
    for index = 1, 2 do
        local visualMetric = rowFor(visual.consumableSections, key).metrics[index]
        local standardMetric = rowFor(standard.consumableSections, key).metrics[index]
        equal(visualMetric.value, standardMetric.value, "visual and standard fluid values match: " .. key)
        equal(visualMetric.barValue, standardMetric.barValue, "visual and standard fluid bars match: " .. key)
        equal(visualMetric.noData, standardMetric.noData, "visual and standard fluid availability matches: " .. key)
    end
end
equal(rowFor(standard.consumableSections, "motorOil").metrics[2].value, "", "standard fluid quality is approximate")
equal(rowFor(standard.consumableSections, "oilFilter").metrics[1].value, "", "standard filter condition is approximate")
for _, key in ipairs({"oilFilter", "airFilter", "fuelFilter", "transmissionHydraulicOilFilter"}) do
    local visualMetric = rowFor(visual.consumableSections, key).metrics[1]
    local standardMetric = rowFor(standard.consumableSections, key).metrics[1]
    equal(visualMetric.value, standardMetric.value, "visual and standard filter values match: " .. key)
    equal(visualMetric.barValue, standardMetric.barValue, "visual and standard filter bars match: " .. key)
    equal(visualMetric.noData, standardMetric.noData, "visual and standard filter availability matches: " .. key)
end
equal(rowFor(standard.consumableSections, "battery").metrics[2].value, "", "standard battery charge is approximate")
equal(specFor(standard, "ads_report_system_condition_power").ratio, 1, "standard basic performance is available")
equal(specFor(standard, "ads_report_system_condition_consumption").value, nil, "standard detailed performance stays unknown")
local chainRow = rowFor(visual.consumableSections, "implementChainLubrication")
local workRow = rowFor(visual.consumableSections, "workUnitLubrication")
assert(chainRow ~= workRow and chainRow.name ~= workRow.name, "grease points retain separate log rows")
equal(chainRow.icon, "images/icons/service/consumables/oilChain.dds", "chain log shows the oiler and chain")
assert(chainRow.icon ~= workRow.icon, "chain oil and grease remain distinct")
local consumableCount = 0
for key in pairs(ADS_Consumables.REPLACEABLE_KEYS) do
    consumableCount = consumableCount + 1
    local expected = assert(conditionData().consumables[key], "fixture covers every consumable: " .. key)
    local visualRow, standardRow = rowFor(visual.consumableSections, key), rowFor(standard.consumableSections, key)
    assert(visualRow.icon ~= nil and standardRow.icon == visualRow.icon, "inspection icons match: " .. key)
    equal(visualRow.status, standardRow.status, "visual and standard recommendations match: " .. key)
    equal(#visualRow.metrics, #standardRow.metrics, "visual and standard metric count matches: " .. key)
    for index, metric in ipairs(standardRow.metrics) do
        equal(visualRow.metrics[index].value, metric.value, "visual and standard displayed values match: " .. key)
        equal(visualRow.metrics[index].barValue, metric.barValue, "visual and standard bars match: " .. key)
        equal(visualRow.metrics[index].noData, metric.noData, "visual and standard knowledge matches: " .. key)
    end
    for field, value in pairs(expected) do
        equal(visual.selectedEntry.conditionData.consumables[key][field], value, "visual inspection records every consumable field: " .. key .. "." .. field)
    end
end
equal(consumableCount, 22, "all replacement consumables are covered")
equal(specFor(visual, "ads_report_vehicle_spec_battery_charge").value,
    specFor(standard, "ads_report_vehicle_spec_battery_charge").value, "known battery charge is also visible in historical specifications")

local complete = dialogFor({inspection(L.COMPONENTS)})
radiator = rowFor(complete.componentSections, "radiator")
equal(radiator.metrics[1].value, "73%", "full resource is exact")
equal(radiator.metrics[2].value, "87%", "full efficiency is exact")
equal(radiator.metrics[3].value, "42%", "full stress is exact")
equal(rowFor(complete.consumableSections, "motorOil").metrics[2].value, "73%", "full fluid quality is exact")
for _, key in ipairs({"oilFilter", "airFilter", "fuelFilter", "transmissionHydraulicOilFilter"}) do
    equal(rowFor(complete.consumableSections, key).metrics[1].value,
        string.format("%d%%", (1 - conditionData().consumables[key].clogging) * 100 + 0.5),
        "full filter condition remains exact: " .. key)
end
equal(rowFor(complete.consumableSections, "battery").metrics[2].value, "67%", "full battery charge is exact")
equal(specFor(complete, "ads_report_system_condition_consumption").value, 1.23, "full detailed performance is available")

local previousFull = inspection(L.COMPONENTS, 1)
local changedStandardData = conditionData()
changedStandardData.components.radiator.resource = 0.61
changedStandardData.components.radiator.stress = 0.59
local laterStandard = inspection(L.CONSUMABLES, 2, changedStandardData)
laterStandard.id = 2
local lowerDepthVehicle = vehicleWith({previousFull, laterStandard})
local lowerDepth = M.getConfirmedData(lowerDepthVehicle)
equal(lowerDepth.items.components.radiator.fields.resource, 0.61, "standard inspection still refreshes component resource")
equal(lowerDepth.items.components.radiator.fields.stress, 0.31, "standard inspection preserves the earlier full stress reading")
equal(lowerDepth.items.components.radiator.sources.stress.level, L.COMPONENTS, "preserved stress retains its full-diagnostics source")
equal(lowerDepth.items.components.radiator.sources.resource.level, L.CONSUMABLES, "resource retains its new standard source")
equal(laterStandard.conditionData.components.radiator.stress, 0.59, "reading old snapshots does not rewrite saved history")
equal(D.resolveHistoricalEntry(lowerDepthVehicle, laterStandard).conditionData.components.radiator.stress, nil,
    "a separate standard visit cannot borrow an earlier visit's stress reading")

local changed = conditionData()
for _, key in ipairs({"motorOil", "transmissionHydraulicOil", "coolant"}) do
    changed.consumables[key].level = 0.41
    changed.consumables[key].quality = 0.01
end
for _, key in ipairs({"oilFilter", "airFilter", "fuelFilter", "transmissionHydraulicOilFilter"}) do
    changed.consumables[key].clogging = 0.99
end
changed.consumables.battery.charge = 0.01
changed.consumables.battery.health = 0.22
for _, key in ipairs({"workUnitLubrication", "chassisLubrication", "loaderLubrication", "hitchLubrication", "ptoLubrication"}) do
    changed.consumables[key].level = 0.01
end
changed.components.radiator.resource = 0.01
local laterVisual = inspection(L.BREAKDOWNS, 2, changed)
laterVisual.id = 2
local mixedVehicle = vehicleWith({previousFull, laterVisual})
local refreshed = M.getConfirmedData(mixedVehicle)
for _, key in ipairs({"motorOil", "transmissionHydraulicOil", "coolant"}) do
    local record = refreshed.items.consumables[key]
    equal(record.fields.level, 0.41, "new visual check refreshes the fluid level: " .. key)
    equal(record.fields.quality, 0.01, "new visual check refreshes the fluid quality: " .. key)
    equal(record.sources.level.level, L.BREAKDOWNS, "fluid level carries the new visual source: " .. key)
    equal(record.sources.quality.level, L.BREAKDOWNS, "quality carries the new visual source: " .. key)
    equal(M.isConfirmedFieldExact(record, "quality"), false, "new visual quality is approximate like standard quality: " .. key)
end
for _, key in ipairs({"oilFilter", "airFilter", "fuelFilter", "transmissionHydraulicOilFilter"}) do
    local record = refreshed.items.consumables[key]
    equal(record.fields.clogging, 0.99, "new visual inspection refreshes filter measurements: " .. key)
    equal(record.sources.clogging.level, L.BREAKDOWNS, "filter carries the new visual source: " .. key)
    equal(M.isConfirmedFieldExact(record, "clogging"), false, "visual filter assessment remains approximate: " .. key)
end
equal(refreshed.items.consumables.battery.fields.charge, 0.01, "visual inspection refreshes battery charge")
equal(refreshed.items.consumables.battery.fields.health, 0.22, "visual inspection refreshes battery condition")
equal(M.isConfirmedFieldExact(refreshed.items.consumables.battery, "health"), false, "visual battery readings remain approximate like standard readings")
for _, key in ipairs({"workUnitLubrication", "chassisLubrication", "loaderLubrication", "hitchLubrication", "ptoLubrication"}) do
    equal(refreshed.items.consumables[key].fields.level, 0.01, "visual inspection refreshes every grease point: " .. key)
    equal(refreshed.items.consumables[key].sources.level.level, L.BREAKDOWNS, "grease level uses the latest visual source: " .. key)
end
equal(refreshed.items.components.radiator.fields.resource, 0.73, "visual fluid check preserves component measurements")
equal(D.resolveHistoricalEntry(mixedVehicle, previousFull).conditionData.consumables.motorOil.level, 0.87,
    "later visual readings cannot rewrite an earlier visit")

local inspected = inspection(L.CONSUMABLES)
local topUp = work(P.TOP_UP_FLUID, "motorOil")
topUp.conditionData.consumables.motorOil.level = 1
topUp.conditionData.consumables.motorOil.quality = 0.11
local grouped = dialogFor({inspected, topUp})
equal(#grouped.logData, 1, "inspection and follow-up still form one record")
equal(grouped.logData[1].totalCost, 150, "grouped prices stay intact")
equal(grouped.selectedEntry.inspectionLevel, L.CONSUMABLES, "work cannot upgrade inspection depth")
equal(rowFor(grouped.componentSections, "radiator").metrics[1].value, "", "follow-up does not expose exact resource")
equal(grouped.selectedEntry.conditionData.consumables.motorOil.level, 1, "top-up confirms achieved level")
equal(grouped.selectedEntry.conditionData.consumables.motorOil.quality, 0.73, "top-up does not measure quality")
equal(specFor(grouped, "ads_report_system_condition_consumption").value, nil, "follow-up does not unlock detailed performance")
equal(inspected.conditionData.components.radiator.resource, 0.73, "stored snapshots are not rewritten")
equal(topUp.inspectionLevel, nil, "presentation does not change stored work metadata")

local replacement = work(P.REPLACE_COMPONENT, "radiator")
local repaired = dialogFor({inspection(L.CONSUMABLES), work(P.REPAIR_COMPONENT, "radiator")})
equal(rowFor(repaired.componentSections, "radiator").metrics[3].value, "42%", "repair confirms its own resulting stress after a standard inspection")
equal(rowFor(repaired.componentSections, "starterMotor").metrics[3].noData, true, "repair does not reveal other components' stress")
local mixed = dialogFor({inspection(L.CONSUMABLES), replacement})
equal(rowFor(mixed.componentSections, "radiator").metrics[1].value, "73%", "replacement confirms its own part exactly")
equal(rowFor(mixed.componentSections, "starterMotor").metrics[1].value, "", "replacement leaves other parts approximate")

-- The component history keeps what every single visit measured or did.
do
    local first, visual, repair = inspection(L.COMPONENTS, 1), inspection(L.BREAKDOWNS, 2), work(P.REPAIR_COMPONENT, "radiator", 3)
    local replaced, last = work(P.REPLACE_COMPONENT, "radiator", 4), inspection(L.CONSUMABLES, 5)
    local hidden = work(P.REPAIR_COMPONENT, "radiator", 6)
    hidden.isCompleted = false
    replaced.conditionData.components.radiator.resource = 1
    last.conditionData.operatingHours = 20
    local historyVehicle = vehicleWith({first, visual, repair, replaced, hidden, last})
    local radiator = M.getConfirmedComponentHistory(historyVehicle, last).radiator
    equal(#radiator, 4, "a visual check measures nothing and an unfinished work is no event")
    equal(radiator[1].isResourceExact, true, "full diagnostics are exact")
    equal(string.format("%.2f", radiator[1].stressRatio), "0.42", "full diagnostics measure the load")
    equal(radiator[2].procedureType, P.REPAIR_COMPONENT, "a repair is an event")
    equal(radiator[2].resource, nil, "a repair measures no resource")
    equal(string.format("%.2f", radiator[2].stressRatio), "0.42", "its load is relative to the last known resource")
    equal(radiator[3].isNewPart, true, "a replacement starts a new part")
    equal(radiator[3].resource, 1, "the new part has its own resource")
    equal(radiator[4].isResourceExact, false, "a standard inspection stays approximate")
    equal(radiator[4].stressRatio, nil, "a standard inspection cannot reveal the load")
    equal(radiator[4].operatingHours, 20, "an event keeps its hours")
    equal(#M.getConfirmedComponentHistory(historyVehicle, last).starterMotor, 2, "works say nothing about other parts")
    equal(#M.getConfirmedComponentHistory(historyVehicle, first).radiator, 1, "later visits stay out of an earlier one")
    local repairOnly = M.getConfirmedComponentHistory(vehicleWith({repair}), repair).radiator
    equal(repairOnly[1].stressRatio, nil, "without a known resource the load stays unknown")
end

local workOnly = dialogFor({work(P.TOP_UP_FLUID, "motorOil")})
equal(#workOnly.componentSections, 0, "work without inspection does not diagnose other components")
equal(workOnly.selectedEntry.conditionData.consumables.motorOil.quality, nil, "work-only quality stays unknown")
equal(specFor(workOnly, "ads_report_system_condition_consumption").value, nil, "work-only performance stays unknown")

local oldEntry, laterEntry = inspection(L.CONSUMABLES), inspection(L.COMPONENTS, 2)
laterEntry.id = 1 -- Old saves can repeat IDs; identity, not ID, bounds a record.
local futureWork = work(P.REPLACE_COMPONENT, "radiator", 2)
local vehicle = vehicleWith({oldEntry, laterEntry, futureWork})
local oldReport = D.resolveHistoricalEntry(vehicle, oldEntry)
equal(oldReport.inspectionLevel, L.CONSUMABLES, "later diagnostics cannot upgrade an old visit")
equal(M.isConfirmedFieldExact(oldReport.confirmedData.items.components.radiator, "resource"), false,
    "later work cannot make an old visit exact")
local laterReport = D.resolveHistoricalEntry(vehicle, laterEntry)
equal(laterReport.inspectionLevel, L.COMPONENTS, "repeated IDs do not truncate later records")

local baseline = inspection(L.CONSUMABLES)
baseline.procedureType, baseline.inspectionLevel, baseline.inspectionSnapshot = nil, nil, nil
baseline.workOrderId, baseline.isVisible = nil, false
local baselineReport = D.resolveHistoricalEntry(vehicleWith({baseline}), baseline)
equal(M.isConfirmedFieldExact(baselineReport.confirmedData.items.components.radiator, "resource"), false,
    "initial vehicle knowledge remains approximate")

local manual = work(P.TOP_UP_FLUID, "motorOil")
manual.isManualService = true
local manualReport = D.resolveHistoricalEntry(vehicleWith({manual}), manual)
equal(manualReport.conditionData, nil, "manual receipts remain works-only")

-- The completion message must use the same consumable recommendations at
-- either depth, rather than claiming that a visual check found no issues.
local function upvalue(fn, wanted)
    for index = 1, 100 do
        local name, value = debug.getupvalue(fn, index)
        if name == wanted then return value end
        if name == nil then break end
    end
    error("Missing tested closure: " .. wanted)
end
local outcome = upvalue(upvalue(M.processWorkOrder, "notifyInspectionCompleted"), "getInspectionOutcomeKey")
local originalCreateSnapshot = ADS_Components.createComponentSnapshot
local originalServiceInterval, originalServiceElapsed = M.getServiceInterval, M.getServiceIntervalElapsedHours
ADS_Components.createComponentSnapshot = function() return ADS_Utils.deepCopy(conditionData().components) end
M.getServiceInterval = function() return 20 end
M.getServiceIntervalElapsedHours = function() return 4 end
local inspectionVehicle = vehicleWith({})
inspectionVehicle.spec_AdvancedDamageSystem.consumables = conditionData().consumables
inspectionVehicle.getActiveBreakdowns = function() return {} end
inspectionVehicle.getConditionLevel = function() return 0.73 end
for _, level in ipairs({L.BREAKDOWNS, L.CONSUMABLES, L.COMPONENTS}) do
    local success, snapshot = M.getProcedureTypeHandler(P.INSPECTION).apply(inspectionVehicle, {}, {inspectionLevel = level})
    equal(success, true, "inspection procedure succeeds at each depth")
    if level == L.BREAKDOWNS then
        equal(snapshot.components, nil, "new visual inspections do not measure components")
    else
        equal(snapshot.components.radiator.stress, level == L.COMPONENTS and 0.31 or nil,
            "new inspection snapshots record stress only after full diagnostics")
        equal(snapshot.components.radiator.resource, 0.73, "component resource is still recorded by standard and full inspections")
        equal(snapshot.components.radiator.efficiency, 0.87, "component efficiency is still recorded by standard and full inspections")
        equal(M.getLastInspectionSnapshot(inspectionVehicle).components.radiator.stress,
            level == L.COMPONENTS and 0.31 or nil, "the public snapshot API does not expose standard inspection stress")
        local saved = inspection(level)
        saved.inspectionSnapshot = inspectionVehicle.spec_AdvancedDamageSystem.lastInspectionSnapshot
        equal(M.getConfirmedData(vehicleWith({saved})).items.components.radiator.fields.stress,
            level == L.COMPONENTS and 0.31 or nil, "stress visibility survives the serialized inspection round trip")
    end
end
ADS_Components.createComponentSnapshot = originalCreateSnapshot
M.getServiceInterval, M.getServiceIntervalElapsedHours = originalServiceInterval, originalServiceElapsed
local originalApplicable = ADS_Consumables.isConsumableApplicable
ADS_Consumables.isConsumableApplicable = function() return true end
for key in pairs(ADS_Consumables.REPLACEABLE_KEYS) do
    local kind = ADS_Consumables.getConsumableKind(key)
    for _, case in ipairs({{1, "all_good"}, {0.6, "recommended"}, {0.1, "critical"}}) do
        local state = kind == "filter" and {clogging = 1 - case[1]}
            or kind == "battery" and {health = case[1], charge = 0}
            or kind == "fluid" and {level = 1, quality = case[1]} or {level = case[1]}
        local snapshot = {consumables = {[key] = state}, components = {}, breakdowns = {}}
        local inspectedVehicle = {spec_AdvancedDamageSystem = {consumables = {[key] = state}}}
        local expected = "ads_ws_notification_inspection_" .. case[2]
        equal(outcome(inspectedVehicle, L.BREAKDOWNS, snapshot), expected, "visual completion reports the consumable result: " .. key)
        equal(outcome(inspectedVehicle, L.CONSUMABLES, snapshot), expected, "standard completion reports the same result: " .. key)
    end
end
ADS_Consumables.isConsumableApplicable = originalApplicable
for _, level in ipairs({L.BREAKDOWNS, L.CONSUMABLES}) do
    local legacyData = conditionData()
    legacyData.consumables.battery = {tierIndex = 2}
    local legacy = dialogFor({inspection(level, 7, legacyData)})
    equal(specFor(legacy, "ads_report_vehicle_spec_battery_charge").value, 0.67,
        "legacy battery scalar readings use the same visual/standard fallback")
end

-- The base dialog owns cursor visibility whether opened from gameplay or a menu.
local cursorVisible, moneyListener
MessageDialog.onOpen = function(self)
    self.lastMouseCursorState = cursorVisible
    cursorVisible = true
end
MessageDialog.onClose = function(self)
    cursorVisible = self.lastMouseCursorState
end
D.superClass = function() return MessageDialog end
D.INSTANCE = setmetatable({updateScreen = function() end}, {__index = D})
ADS_VehicleSummaryTooltip = {hide = function() end}
MessageType = {MONEY_CHANGED = "moneyChanged"}
g_messageCenter = {
    subscribe = function(_, _, _, listener) moneyListener = listener end,
    unsubscribeAll = function() moneyListener = nil end
}
g_gui = {showDialog = function(_, name)
    equal(name, "ADS_MaintenanceLogDialog", "the GUI opens the maintenance log")
    D.INSTANCE:onOpen()
end}
for _, initialCursor in ipairs({false, true}) do
    cursorVisible = initialCursor
    D.show(vehicle)
    equal(cursorVisible, true, "opening the log shows the cursor")
    equal(moneyListener, D.INSTANCE, "the open log listens for money changes")
    D.INSTANCE:onClose()
    equal(cursorVisible, initialCursor, "closing the log restores the previous cursor")
    equal(moneyListener, nil, "the closed log removes its subscriptions")
end

print(string.format("ADS_InspectionLogTest: PASS (%d checks)", checks))

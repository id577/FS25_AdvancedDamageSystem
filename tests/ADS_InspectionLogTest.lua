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
            oilFilter = {clogging = 0.27},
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
            if row.icon ~= nil and string.find(row.icon, "/" .. id .. ".dds", 1, true) then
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
equal(#visual.consumableSections, 1, "visual inspection reveals the fluid section")
for _, key in ipairs({"motorOil", "transmissionHydraulicOil", "coolant"}) do
    local row = rowFor(visual.consumableSections, key)
    local expected = string.format("%d%%", conditionData().consumables[key].level * 100 + 0.5)
    equal(row.metrics[1].value, expected, "visual fluid level is exact: " .. key)
    equal(row.metrics[2].noData, false, "visual inspection reveals fluid quality: " .. key)
    equal(row.metrics[2].value, "", "visual fluid quality remains approximate: " .. key)
    equal(visual.selectedEntry.conditionData.consumables[key].quality, conditionData().consumables[key].quality,
        "visual inspection confirms fluid quality: " .. key)
end
equal(visual.selectedEntry.conditionData.consumables.oilFilter, nil, "visual inspection does not measure internal filters")
equal(visual.selectedEntry.conditionData.consumables.battery, nil, "visual inspection does not measure the battery")
equal(visual.selectedEntry.conditionData.consumables.chassisLubrication, nil, "fluid-level checks do not reveal grease measurements")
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
equal(radiator.metrics[1].barValue, 0.8, "standard resource uses five rounded segments")
equal(radiator.metrics[2].value, "", "standard efficiency has no exact percentage")
equal(radiator.metrics[2].barValue, 0.8, "standard efficiency bar is approximate")
equal(radiator.metrics[3].value, "", "standard stress has no exact percentage")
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
equal(rowFor(standard.consumableSections, "battery").metrics[2].value, "", "standard battery charge is approximate")
equal(specFor(standard, "ads_report_system_condition_power").ratio, 1, "standard basic performance is available")
equal(specFor(standard, "ads_report_system_condition_consumption").value, nil, "standard detailed performance stays unknown")

local complete = dialogFor({inspection(L.COMPONENTS)})
radiator = rowFor(complete.componentSections, "radiator")
equal(radiator.metrics[1].value, "73%", "full resource is exact")
equal(radiator.metrics[2].value, "87%", "full efficiency is exact")
equal(radiator.metrics[3].value, "42%", "full stress is exact")
equal(rowFor(complete.consumableSections, "motorOil").metrics[2].value, "73%", "full fluid quality is exact")
equal(rowFor(complete.consumableSections, "battery").metrics[2].value, "67%", "full battery charge is exact")
equal(specFor(complete, "ads_report_system_condition_consumption").value, 1.23, "full detailed performance is available")

local previousFull = inspection(L.COMPONENTS, 1)
local changed = conditionData()
for _, key in ipairs({"motorOil", "transmissionHydraulicOil", "coolant"}) do
    changed.consumables[key].level = 0.41
    changed.consumables[key].quality = 0.01
end
changed.consumables.oilFilter.clogging = 0.99
changed.consumables.battery.charge = 0.01
changed.consumables.chassisLubrication.level = 0.01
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
equal(refreshed.items.consumables.oilFilter.fields.clogging, 0.27, "visual fluid check preserves filter measurements")
equal(refreshed.items.consumables.battery.fields.charge, 0.67, "visual fluid check preserves battery measurements")
equal(refreshed.items.consumables.chassisLubrication.fields.level, 0.3, "visual fluid check preserves grease measurements")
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
local mixed = dialogFor({inspection(L.CONSUMABLES), replacement})
equal(rowFor(mixed.componentSections, "radiator").metrics[1].value, "73%", "replacement confirms its own part exactly")
equal(rowFor(mixed.componentSections, "starterMotor").metrics[1].value, "", "replacement leaves other parts approximate")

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

print(string.format("ADS_InspectionLogTest: PASS (%d checks)", checks))

-- Impact wrench zone inspection tests for scripts/core/ADS_Maintenance.lua
-- (FIELD ZONE INSPECTION): zone membership, scan plan, the scoped log record
-- and how the confirmed data reads it next to full inspections.
-- Run with: python tests/run_tests.py ADS_InspectionZonesTest.lua

local function assertEqual(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

local function assertNear(actual, expected, tolerance, message)
    if type(actual) ~= "number" or math.abs(actual - expected) > tolerance then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair",
        BROKEN = "broken"},
    INSPECTION_TYPES = {STANDARD = "standard", VISUAL = "visual", COMPLETE = "complete"},
    PART_TYPES = {OEM = "oem", USED = "used", AFTERMARKET = "aftermarket", PREMIUM = "premium"},
    sanitizeNumber = function(value, fallback)
        return tonumber(value) or tonumber(fallback) or 0
    end
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")

-- ==========================================================
--               EVERY ASSEMBLY BELONGS TO A ZONE
-- ==========================================================

local zonesConfig = ADS_Config.MAINTENANCE.PLAYER_WORKSHOP.INSPECTION_ZONES
local assemblyZones, componentZones = {}, {}
for _, zone in ipairs(zonesConfig.LIST) do
    for _, assemblyId in ipairs(zone.assemblies or {}) do
        assertEqual(assemblyZones[assemblyId], nil, "assembly " .. assemblyId .. " is in one zone only")
        assemblyZones[assemblyId] = zone.id
    end
    for _, componentId in ipairs(zone.components or {}) do
        assertEqual(componentZones[componentId], nil, "component " .. componentId .. " is moved once")
        componentZones[componentId] = zone.id
    end
    assertEqual(type(zone.anchors), "table", zone.id .. " has anchors")
end
local registryFile = assert(io.open("scripts/core/ADS_Components.lua", "r"))
local registrySource = registryFile:read("*a")
registryFile:close()
-- An assembly outside every zone must have all its components moved to zones.
local registryAssemblies = 0
local position = 1
while true do
    local first, last, assemblyId = string.find(registrySource, "assembly%(\"([%w_]+)\"", position)
    if first == nil then break end
    registryAssemblies = registryAssemblies + 1
    local nextStart = string.find(registrySource, "%f[%w]assembly%(\"", last) or #registrySource
    local systemStart = string.find(registrySource, "%f[%w]system%(\"", last)
    if systemStart ~= nil and systemStart < nextStart then nextStart = systemStart end
    if assemblyZones[assemblyId] == nil then
        local body = string.sub(registrySource, last, nextStart)
        local found = 0
        for componentId in string.gmatch(body, "\n%s*id = \"(%l[%w]*)\"") do
            found = found + 1
            assertEqual(type(componentZones[componentId]), "string",
                "component " .. componentId .. " of assembly " .. assemblyId .. " has a zone")
        end
        assertEqual(found > 0, true, "assembly " .. assemblyId .. " is in a zone or its components are moved")
    end
    position = last + 1
end
assertEqual(registryAssemblies > 15, true, "the registry assemblies were read")
for componentId in pairs(componentZones) do
    assertEqual(string.find(registrySource, "id = \"" .. componentId .. "\"", 1, true) ~= nil, true,
        "moved component " .. componentId .. " exists in the registry")
end

-- ==========================================================
--                         FIXTURES
-- ==========================================================

local function component(id, assemblyId, difficulty)
    return {id = id, assemblyId = assemblyId, name = id, workshop = {diagnosticDifficulty = difficulty}}
end

local COMPONENTS = {
    component("cylinderPistonCranktrain", "engineCore", 0.6),
    component("radiator", "coolingCircuit", 0.2),
    component("thermostat", "coolingCircuit", 0.3),
    component("alternator", "powerGenerationAndStarting", 0.5),
    component("starterMotor", "powerGenerationAndStarting", 0.4),
    component("frontDriveAxle", "frontAxle", 0.5)
}
local COMPONENTS_BY_ID = {}
for _, definition in ipairs(COMPONENTS) do COMPONENTS_BY_ID[definition.id] = definition end

local componentState = {}
local present = {}
local function resetComponents()
    for _, definition in ipairs(COMPONENTS) do
        present[definition.id] = true
        componentState[definition.id] = {resource = 0.9, stress = 0.2, efficiency = 1, breakdownProgress = 0,
            partType = "oem", resourceState = "good"}
    end
    present.frontDriveAxle = false
end
resetComponents()

ADS_Components = {
    ORDERED_COMPONENTS = COMPONENTS,
    getComponentDefinition = function(componentId)
        local definition = COMPONENTS_BY_ID[componentId]
        return definition ~= nil and {id = componentId, systemId = "engine"} or nil
    end,
    hasComponent = function(_, componentId) return present[componentId] == true end,
    getComponentStressRatio = function(fields) return fields ~= nil and fields.stress or nil end,
    createComponentSnapshot = function()
        local snapshot = {}
        for componentId, state in pairs(componentState) do
            if present[componentId] then snapshot[componentId] = ADS_Utils.shallowCopy(state) end
        end
        return snapshot
    end,
    raiseDirty = function() return false end
}

ADS_VehiclePerformance = {
    ConditionRegistry = {
        RADIATOR_FAILURE = {kind = "component", componentId = "radiator"},
        CRANKTRAIN_FAILURE = {kind = "component", componentId = "cylinderPistonCranktrain"}
    },
    CONDITION_KINDS = {COMPONENT = "component"},
    raiseDirty = function() return false end,
    createEffectSnapshot = function() return {} end
}

g_currentMission = {environment = {currentDayInPeriod = 3, currentPeriod = 5, currentYear = 2}}

dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Maintenance.lua")
local M = ADS_Maintenance
local LEVELS = M.INSPECTION_LEVELS

-- The self-service quote and real time are workshop rules tested elsewhere.
local quoteAllowed = {true, true, false}
M.getInspectionZoneQuote = function(_, level)
    return {allowed = quoteAllowed[level], reason = "playerWorkshopRequired",
        duration = 3600000 * ({0.1, 1, 4})[level]}
end
ADS_Workshop.resolveContext = function() return {} end
ADS_Workshop.getRealSecondsPerWorkHour = function() return 60 end

local function makeVehicle()
    local vehicle = {
        spec_AdvancedDamageSystem = {
            maintenanceLog = {},
            consumables = {battery = {health = 1}},
            activeIndicators = {},
            workshopType = "dealer"
        },
        isServer = true,
        age = 1,
        _hours = 10,
        _motor = false,
        _breakdowns = {}
    }
    function vehicle:getOperatingTime() return self._hours * 3600000 end
    function vehicle:getActiveBreakdowns() return self._breakdowns end
    function vehicle:setBreakdownVisible(id, visible) self._breakdowns[id].isVisible = visible end
    function vehicle:getIsMotorStarted() return self._motor end
    function vehicle:getCurrentStatus() return AdvancedDamageSystem.STATUS.READY end
    function vehicle:getConditionLevel() return 0.8 end
    return vehicle
end

-- ==========================================================
--                  ZONES AND SCAN PLAN
-- ==========================================================

assertEqual(M.getInspectionZoneId("starterMotor"), "engine", "the starter is moved to the engine zone")
assertEqual(M.getInspectionZoneId("alternator"), "engineFront", "the alternator is moved to the belt drive")
assertEqual(M.getInspectionZoneId("thermostat"), "engineFront", "a component follows its assembly")

local vehicle = makeVehicle()
local zones = M.getInspectionZones(vehicle)
assertEqual(#zones, 2, "zones without a component of the vehicle are left out")
assertEqual(zones[1].id, "engine", "zones keep the configured order")
assertEqual(zones[1].components[1].id, "cylinderPistonCranktrain", "components keep the registry order")
assertEqual(zones[1].components[2].id, "starterMotor", "a moved component joins its zone")

local engineScan = M.getInspectionZoneScan(vehicle, "engine", LEVELS.CONSUMABLES)
local frontScan = M.getInspectionZoneScan(vehicle, "engineFront", LEVELS.CONSUMABLES)
-- Standard inspection: 1 norm hour, 60 real seconds; weights 1.0 and 1.0.
assertNear(engineScan.duration + frontScan.duration, 60000, 0.01, "all zones take one inspection")
assertNear(engineScan.duration, 30000, 0.01, "a zone takes its diagnostic share")
assertNear(engineScan.steps[1].finishMs, 18000, 0.01, "a component finishes after its own share")
assertNear(engineScan.steps[2].finishMs, 30000, 0.01, "the last component ends the scan")
local visualScan = M.getInspectionZoneScan(vehicle, "engine", LEVELS.BREAKDOWNS)
assertNear(visualScan.duration, 3000, 0.01, "the visual zone scan is short")
local configuredMin = zonesConfig.MIN_SCAN_MS
zonesConfig.MIN_SCAN_MS = 5000
assertNear(M.getInspectionZoneScan(vehicle, "engine", LEVELS.BREAKDOWNS).duration, 5000, 0.01,
    "a zone scan lasts at least MIN_SCAN_MS")
zonesConfig.MIN_SCAN_MS = configuredMin

-- ==========================================================
--                      BLOCKED SCANS
-- ==========================================================

local _, refused = M.getInspectionZoneBlock(vehicle, LEVELS.COMPONENTS)
assertEqual(refused ~= nil and refused.reason, "playerWorkshopRequired", "the quote refuses a depth")
assertEqual(M.applyInspectionZone(vehicle, "engine", LEVELS.COMPONENTS), nil, "a refused depth records nothing")
vehicle._motor = true
assertEqual(M.getInspectionZoneBlock(vehicle, LEVELS.CONSUMABLES), "ads_field_inspection_engine_must_be_stopped",
    "a running engine blocks the scan")
assertEqual(M.applyInspectionZone(vehicle, "engine", LEVELS.CONSUMABLES), nil, "nothing is recorded while running")
vehicle._motor = false
assertEqual(M.applyInspectionZone(vehicle, "frontAxle", LEVELS.CONSUMABLES), nil, "an absent zone records nothing")
assertEqual(#vehicle.spec_AdvancedDamageSystem.maintenanceLog, 0, "blocked scans leave the log alone")

-- ==========================================================
--                 SCOPED RECORD AND MERGING
-- ==========================================================

-- An earlier full standard inspection confirmed a radiator and a cranktrain fault.
vehicle._breakdowns = {
    RADIATOR_FAILURE = {componentId = "radiator", stage = 1, isVisible = false},
    CRANKTRAIN_FAILURE = {componentId = "cylinderPistonCranktrain", stage = 1, isVisible = false}
}
-- The full record is built through the real procedure handler.
local fullLog = vehicle.spec_AdvancedDamageSystem.maintenanceLog
local handler = M.getProcedureTypeHandler(M.PROCEDURE_TYPES.INSPECTION)
local _, fullResult = handler.apply(vehicle, nil, {inspectionLevel = LEVELS.CONSUMABLES})
assertEqual(fullResult.scope, nil, "a workshop inspection has no scope")
assertEqual(fullResult.consumables ~= nil, true, "a workshop inspection reads the consumables")
local fullEntry = M.addEntryToMaintenanceLog(vehicle, AdvancedDamageSystem.STATUS.INSPECTION,
    AdvancedDamageSystem.INSPECTION_TYPES.STANDARD, "NONE", false, 0, true, {
        procedureType = M.PROCEDURE_TYPES.INSPECTION,
        inspectionLevel = LEVELS.CONSUMABLES,
        inspectionSnapshot = vehicle.spec_AdvancedDamageSystem.lastInspectionSnapshot
    })
fullEntry.isVisible = true
assertEqual(#fullLog, 1, "one full record")

-- Later the radiator fault is repaired outside the log and the hours run on.
vehicle._breakdowns.RADIATOR_FAILURE = nil
vehicle._hours = 12
componentState.radiator.resource = 0.3
componentState.cylinderPistonCranktrain.resource = 0.5

local zoneEntry = M.applyInspectionZone(vehicle, "engineFront", LEVELS.CONSUMABLES, 1)
assertEqual(#fullLog, 2, "a zone scan adds a record")
assertEqual(zoneEntry.type, AdvancedDamageSystem.STATUS.INSPECTION, "the record is an inspection")
assertEqual(zoneEntry.isVisible, true, "the record is listed in the log")
assertEqual(zoneEntry.conditionData.components.radiator ~= nil, true, "the record keeps its scope reading")
assertEqual(zoneEntry.conditionData.components.cylinderPistonCranktrain, nil,
    "the record keeps no reading outside its scope")
assertEqual(next(zoneEntry.conditionData.consumables), nil, "the record keeps no consumable reading")
assertEqual(zoneEntry.location, AdvancedDamageSystem.WORKSHOP.PLAYER, "the player did the zone scan")
assertEqual(M.isZoneInspectionEntry(zoneEntry), true, "the record is a zone inspection")
assertEqual(M.isZoneInspectionEntry(fullEntry), false, "a workshop record is not")
local snapshot = M.getInspectionSnapshotFromLogEntry(vehicle, zoneEntry)
assertEqual(snapshot.scope.radiator, true, "the finished component is in the scope")
assertEqual(snapshot.scope.thermostat, nil, "an unfinished component is not")
assertEqual(snapshot.consumables, nil, "a zone does not read the consumables")
assertEqual(snapshot.condition, nil, "a zone does not read the vehicle condition")
assertEqual(snapshot.components.radiator.resource, 0.3, "the zone reads its component")
assertEqual(snapshot.components.cylinderPistonCranktrain, nil, "the zone reads only its scope")
assertEqual(snapshot.components.radiator.stress, nil, "the standard depth does not read the load")

local report = M.getConfirmedData(vehicle)
assertEqual(report.latestInspection.entry, fullEntry, "a zone scan is not the latest inspection of the vehicle")
assertEqual(report.items.breakdowns.RADIATOR_FAILURE, nil, "the zone sweeps the faults of its scope")
assertEqual(report.items.breakdowns.CRANKTRAIN_FAILURE ~= nil, true, "faults outside the scope stay confirmed")
assertEqual(report.items.components.radiator.fields.resource, 0.3, "the zone reading is confirmed")
assertEqual(report.items.components.cylinderPistonCranktrain.fields.resource, 0.9,
    "components outside the scope keep the earlier reading")
assertEqual(M.getConfirmedComponentCoverage(report, "radiator").entry, zoneEntry, "the zone covers its component")
assertEqual(M.getConfirmedComponentCoverage(report, "thermostat").entry, fullEntry,
    "an unfinished component keeps the full inspection coverage")
assertEqual(M.getConfirmedComponentStatus(report, "radiator"), M.COMPONENT_STATUS.ATTENTION,
    "the workshop status rule reads the zone result")

-- The next zone at the same depth while the vehicle stands extends the record.
local merged = M.applyInspectionZone(vehicle, "engineFront", LEVELS.CONSUMABLES)
assertEqual(merged, zoneEntry, "the same depth while standing extends the record")
assertEqual(#fullLog, 2, "no new record")
local engineEntry = M.applyInspectionZone(vehicle, "engine", LEVELS.CONSUMABLES)
assertEqual(engineEntry, zoneEntry, "another zone extends it too")
snapshot = M.getInspectionSnapshotFromLogEntry(vehicle, zoneEntry)
assertEqual(snapshot.scope.thermostat and snapshot.scope.starterMotor and snapshot.scope.radiator, true,
    "the merged scope holds every scanned component")
assertEqual(snapshot.breakdowns.CRANKTRAIN_FAILURE ~= nil, true, "the engine zone finds its fault")
report = M.getConfirmedData(vehicle)
assertEqual(report.items.components.cylinderPistonCranktrain.fields.resource, 0.5, "the merged reading is confirmed")
assertEqual(M.getConfirmedComponentStatus(report, "cylinderPistonCranktrain"), M.COMPONENT_STATUS.FAULT,
    "a found fault resolves to the fault status")

-- The record's own report treats the zone as that visit's inspection.
local logReport = M.getConfirmedLogData(vehicle, zoneEntry)
assertEqual(logReport.level, LEVELS.CONSUMABLES, "the log report has the zone depth")
assertEqual(logReport.condition, nil, "the log report has no vehicle condition")

-- The log window shows the zone record without whole-vehicle readings.
Class = Class or function(members) return {__index = members} end
MessageDialog = MessageDialog or {}
g_currentModDirectory = g_currentModDirectory or ""
zoneEntry.conditionData.activeEffects = {ENGINE_TORQUE_MODIFIER = {value = -0.3}}
zoneEntry.conditionData.batterySoc, zoneEntry.conditionData.batteryHealth = 0.4, 0.5
dofile("gui/dialogs/ADS_MaintenanceLogDialog.lua")
local resolved = ADS_MaintenanceLogDialog.resolveHistoricalEntry(vehicle, zoneEntry)
assertEqual(resolved.conditionData.activeEffects, nil, "a zone record shows no vehicle performance")
assertEqual(resolved.conditionData.batterySoc, nil, "a zone record shows no battery charge")
assertEqual(resolved.conditionData.components.radiator ~= nil, true, "a zone record shows its component")
local resolvedScope = M.getInspectionSnapshotFromLogEntry(vehicle, zoneEntry).scope
for componentId in pairs(resolved.conditionData.components) do
    assertEqual(resolvedScope[componentId], true, "a zone record shows nothing outside its scope: " .. componentId)
end
local resolvedFull = ADS_MaintenanceLogDialog.resolveHistoricalEntry(vehicle, fullEntry)
assertEqual(resolvedFull.conditionData.activeEffects ~= nil, true, "a full record keeps its performance")

-- A different depth or operating hours start a new record.
local visualEntry = M.applyInspectionZone(vehicle, "engineFront", LEVELS.BREAKDOWNS)
assertEqual(visualEntry ~= zoneEntry and #fullLog == 3, true, "another depth starts a new record")
report = M.getConfirmedData(vehicle)
assertEqual(report.items.components.radiator.fields.resource, 0.3,
    "a visual zone keeps the earlier standard reading")
assertEqual(report.items.components.radiator.lastSource.level, LEVELS.CONSUMABLES,
    "the kept reading keeps its depth")
assertEqual(M.getConfirmedComponentCoverage(report, "radiator").level, LEVELS.BREAKDOWNS,
    "the visual zone is the latest look at the component")
vehicle._hours = 13
local laterEntry = M.applyInspectionZone(vehicle, "engineFront", LEVELS.BREAKDOWNS)
assertEqual(laterEntry ~= visualEntry and #fullLog == 4, true, "operating hours start a new record")

-- A full inspection afterwards covers everything again.
local _, againResult = handler.apply(vehicle, nil, {inspectionLevel = LEVELS.CONSUMABLES})
local againEntry = M.addEntryToMaintenanceLog(vehicle, AdvancedDamageSystem.STATUS.INSPECTION,
    AdvancedDamageSystem.INSPECTION_TYPES.STANDARD, "NONE", false, 0, true, {
        procedureType = M.PROCEDURE_TYPES.INSPECTION,
        inspectionLevel = LEVELS.CONSUMABLES,
        inspectionSnapshot = vehicle.spec_AdvancedDamageSystem.lastInspectionSnapshot
    })
againEntry.isVisible = true
assertEqual(againResult.scope, nil, "the full result has no scope")
report = M.getConfirmedData(vehicle)
assertEqual(M.getConfirmedComponentCoverage(report, "radiator").entry, againEntry,
    "a full inspection replaces the zone coverage")

print("ADS inspection zone tests passed")

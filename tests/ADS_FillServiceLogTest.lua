-- ads_fillServiceLog: the generated history must read like a real one, leave
-- today's log dates untouched and refuse machines whose log must not change.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_FillServiceLogTest.lua")
local function equal(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
function addConsoleCommand() end
function addModEventListener() end
AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken"},
    INSPECTION_TYPES = {VISUAL = "visual", STANDARD = "standard", COMPLETE = "complete"},
    STATES = {UNKNOWN = "u", TERRIBLE = "t", BAD = "b", NORMAL = "n", GOOD = "g", EXCELLENT = "e"},
    getVehicleCapability = function(_, name) return name == "frontAxleSteeringLubricationEnabled" end,
    flushInactiveSimulation = function() end,
    sanitizeNumber = function(value, fallback, minimum, maximum)
        value = tonumber(value) or fallback or 0
        if minimum ~= nil then value = math.max(value, minimum) end
        if maximum ~= nil then value = math.min(value, maximum) end
        return value
    end
}
AdvancedDamageSystemImplement = {flushInactiveSimulation = function() end}
FarmManager = {SPECTATOR_FARM_ID = 0}
MathUtil = {round = function(n) return math.floor(n + 0.5) end}
Logging = {error = function(...) error(string.format(...)) end}
local mission = {
    environment = {dayTime = 12 * 3600000, currentDay = 5, currentDayInPeriod = 2, daysPerPeriod = 3,
        currentPeriod = 3, currentYear = 4},
    getIsServer = function() return true end,
    addMoneyChange = function() error("a test history must never charge money") end
}
g_currentMission = mission
g_dedicatedServer = {} -- no dialog in this test

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehiclePerformance.lua")
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/core/ADS_ImplementState.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/core/ADS_Components.lua")
dofile("scripts/core/workshop/ADS_DealerWorkshop.lua")
dofile("scripts/core/workshop/ADS_MobileWorkshop.lua")
dofile("scripts/ADS_ConsoleCommands.lua")
local M, VP, C = ADS_Maintenance, ADS_VehiclePerformance, ADS_Components
C.getConfiguredVehiclePrice = function() return 100000 end
ADS_VehicleProfile = {getFluidCapacity = function() return 10 end}
ADS_VehicleState = {
    setTrackedOperatingTime = function(vehicle, time, isLoading)
        equal(isLoading, true, "a leased machine is not billed for test hours")
        vehicle.operatingTime = time
        vehicle.spec_AdvancedDamageSystem.realOperatingTime = time
    end,
    raiseDirty = function() end
}
local forSale, contracts = {}, {}
ADS_UsedVehicles = {isVehicleForSale = function(vehicle) return forSale[vehicle] == true end}
ADS_RepairContracts = {isWorkLocked = function() return false end,
    isContractVehicle = function(vehicle) return contracts[vehicle] == true end}
ADS_Consumables.normalizeState = function() end

-- Clients receive the log only through these events.
local clientLog = {}
local function send(_, entry)
    clientLog[#clientLog + 1] = assert(ADS_Utils.deserializeMaintenanceLogEntry(ADS_Utils.serializeMaintenanceLogEntry(entry)))
end
ADS_LogEntrySyncEvent = {
    replaceOnClients = function(vehicle, entry) clientLog = {} send(vehicle, entry) end,
    sendToClients = send, updateOnClients = send
}

local function makeMachine(specName, componentIds, consumables)
    local spec = {currentState = "ready", plannedState = "ready", maintainability = 1, reliability = 1, components = {},
        consumables = consumables, batterySoc = 0.8, nextWorkOrderId = 5, adsDirtyFlag_breakdowns = 1}
    local vehicle = {isServer = true, age = 3, operatingTime = 7 * 3600000, uniqueId = specName, [specName] = spec,
        getActiveBreakdowns = VP.getActiveBreakdowns, hasBreakdown = VP.hasBreakdown, addBreakdown = VP.addBreakdown,
        removeBreakdown = VP.removeBreakdown, setBreakdownVisible = VP.setBreakdownVisible,
        getIsADSExcluded = function(self) return self.excluded == true end,
        raiseDirtyFlags = function() end, reconcileEffectLifecycle = function() end, updateConditionLevel = function() end,
        getConditionLevel = function() return 0.7 end, getPrice = function() return 100000 end,
        getOperatingTime = function(self) return self.operatingTime end,
        setOperatingTime = function(self, time, isLoading)
            equal(isLoading, true, "an implement is not billed for test hours")
            self.operatingTime = time
        end,
        getOwnerFarmId = function() return 1 end, getFullName = function() return "Machine" end,
        addEntryToMaintenanceLog = M.addEntryToMaintenanceLog,
        repairADSComponent = C.repairComponent, replaceADSComponent = C.replaceComponent,
        topUpFluid = ADS_Consumables.topUpFluid, replaceFluid = ADS_Consumables.replaceFluid,
        replaceADSConsumable = ADS_Consumables.replaceConsumable, lubricateADSPoint = ADS_Consumables.lubricatePoint,
        tightenADSFasteners = ADS_Consumables.tightenFasteners}
    if specName == "spec_AdvancedDamageSystem" then
        spec.realOperatingTime = vehicle.operatingTime
        VP.initializeState(vehicle)
        M.resetLog(vehicle)
    else
        spec.activeBreakdowns, spec.maintenanceLog = {}, {}
    end
    for _, id in ipairs(componentIds) do
        assert(C.getComponentDefinition(id) ~= nil, id)
        spec.components[id] = {resource = 0.8, stress = 0, partType = AdvancedDamageSystem.PART_TYPES.OEM}
    end
    return vehicle, spec
end

local function fluid() return {level = 0.9, quality = 0.9, tier = "ORIGINAL"} end
local function filter() return {clogging = 0.1, tier = "ORIGINAL", installed = true} end
local function makeTractor()
    local vehicle, spec = makeMachine("spec_AdvancedDamageSystem",
        {"cylinderPistonCranktrain", "injectorSet", "mainHydraulicPump", "powershiftGearSet", "radiator", "coolantPump", "starterMotor", "alternator", "thermostat", "brakeMechanisms"},
        {motorOil = fluid(), transmissionHydraulicOil = fluid(), coolant = fluid(), oilFilter = filter(),
            airFilter = filter(), fuelFilter = filter(), transmissionHydraulicOilFilter = filter(),
            battery = {health = 0.9, tier = "ORIGINAL", installed = true}, chassisLubrication = {level = 0.9}})
    vehicle.spec_wearable = {wearableNodes = {{wearAmount = 0.5}}}
    vehicle.getWearTotalAmount = function() return 0.5 end
    vehicle.setNodeWearAmount = function(_, node, amount) node.wearAmount = amount end
    return vehicle, spec
end

local messages = {}
print = function(text) messages[#messages + 1] = tostring(text) end
local commands = AdvancedDamageSystem.ConsoleCommands
local function fill(vehicle, arguments)
    messages = {}
    commands._overrideVehicle = vehicle
    commands:fillServiceLog(arguments)
    commands._overrideVehicle = nil
    return messages[1] or ""
end
local function getRecords(spec)
    local keys, count = {}, 0
    for _, entry in ipairs(spec.maintenanceLog) do
        local key = M.getLogRecordKey(entry)
        if entry.isVisible and not keys[key] then keys[key], count = true, count + 1 end
    end
    return count
end

for seed = 1, 25 do
    math.randomseed(seed)
    local tractor, spec = makeTractor()
    VP.addBreakdown(tractor, "RADIATOR_FAILURE", {breakdownProgress = 0.5})
    M.addEntryToMaintenanceLog(tractor, "repair", "old", "NONE", false, 1).isVisible = true
    assert(fill(tractor):find("12 test visits", 1, true), "the command reports the result: " .. messages[1])
    local log = spec.maintenanceLog
    equal(getRecords(spec), 12, "one record per visit")
    equal(M.getBaselineLogEntry(tractor), log[1], "the log starts with a hidden baseline")
    equal(log[1].conditionData.operatingHours, 7, "the baseline keeps the hours before the history")
    assert(M.getConfirmedData(tractor).operatingHours > 7, "hours were added")

    local procedures, grades, fixed, lastDate, lastHours = {}, {}, 0, -math.huge, 0
    for index, entry in ipairs(log) do
        equal(entry.id, index, "entry ids follow the log")
        local date = entry.date.year * 1000 + entry.date.month * 40 + entry.date.day
        local hours = entry.operatingHours or entry.conditionData.operatingHours
        assert(date >= lastDate and hours >= lastHours, "dates and hours only grow")
        assert(date < 4 * 1000 + 3 * 40, "every visit is before the current month")
        assert(entry.price >= 0, "price")
        lastDate, lastHours = date, hours
        procedures[entry.procedureType or "baseline"] = true
        grades[entry.optionTwo] = true
        if entry.type == "repair" then fixed = fixed + #entry.conditionData.selectedBreakdowns end
        M.getConfirmedLogData(tractor, entry)
    end
    for _, id in ipairs({"inspection", "repairComponent", "replaceComponent", "replaceFluid", "replaceConsumable",
        "topUpFluid", "lubricate", "additionalWork", "blowOut", "orderCharges"}) do
        equal(procedures[id], true, "the history shows " .. id)
    end
    for _, tier in ipairs({"OEM", "AFTERMARKET", "PREMIUM", "USED"}) do
        equal(grades[AdvancedDamageSystem.PART_TYPES[tier]], true, "the history shows part tier " .. tier)
    end
    assert(fixed >= 2, "repairs fix faults")
    for id in pairs(tractor:getActiveBreakdowns()) do
        assert(log[#log].conditionData.activeBreakdowns[id] ~= nil, "no hidden fault survives the new history: " .. id)
    end
    local faults, statuses = 0, {}
    for _ in pairs(log[#log].conditionData.activeBreakdowns) do faults = faults + 1 end
    equal(faults, 1, "the last diagnosis reports one open fault")
    local report = M.getConfirmedData(tractor)
    for id in pairs(spec.components) do statuses[M.getConfirmedComponentStatus(report, id)] = true end
    for _, status in ipairs({"FAULT", "REPLACEMENT", "PREVENTIVE_REPAIR"}) do
        equal(statuses[M.COMPONENT_STATUS[status]], true, "the last diagnosis shows status " .. status)
    end
    equal(#clientLog, #log, "clients receive every entry once")
    for index, entry in ipairs(log) do
        equal(clientLog[index].id, entry.id, "client order")
        equal(ADS_Utils.serializeDate(clientLog[index].date), ADS_Utils.serializeDate(entry.date), "client date")
    end
    -- Later real works keep today's date.
    local entry = M.recordManualService(tractor, "lubricate", "chassisLubrication", nil, 0)
    equal(ADS_Utils.serializeDate(entry.date), "2,3,4", "the date override ends with the command")
end

-- An implement has no service packages and no blow-out.
for seed = 1, 10 do
    math.randomseed(seed)
    local spec
    local ids = {}
    for _, definition in ipairs(C.ORDERED_COMPONENTS) do
        if definition.systemId ~= nil and definition.systemId:lower():find("implement") and #ids < 4 then ids[#ids + 1] = definition.id end
    end
    local plow
    plow, spec = makeMachine("spec_AdvancedDamageSystemImplement", ids, {implementJointLubrication = {level = 0.9},
        implementBearingLubrication = {level = 0.9}, implementFasteners = {level = 0.9}})
    spec.implementCapabilities = {tillageProfile = "plow"}
    assert(#ids > 0, "implement components")
    assert(fill(plow, "14"):find("14 test visits", 1, true), "an implement is supported: " .. messages[1])
    equal(getRecords(spec), 14, "an implement gets every visit")
    assert(plow.operatingTime > 7 * 3600000, "implement hours were added")
end

-- Refusals change nothing.
local refused, refusedSpec = makeTractor()
local function assertRefused(message, arguments)
    assert(fill(refused, arguments):find("ADS Error", 1, true), message)
    equal(#refusedSpec.maintenanceLog, 0, message)
    equal(refused.operatingTime, 7 * 3600000, message)
end
for _, arguments in ipairs({"0", "41", "many"}) do assertRefused("invalid visit count " .. arguments, arguments) end
refused.excluded = true
assertRefused("excluded")
refused.excluded, refusedSpec.currentState = false, "repair"
assertRefused("in service")
refusedSpec.currentState, forSale[refused] = "ready", true
assertRefused("for sale")
forSale[refused], contracts[refused] = nil, true
assertRefused("repair contract")
equal(pcall(M.runAtLogDate, {day = 1, month = 1, year = 1}, function() error("stop") end), false, "errors pass through")
contracts[refused] = nil
equal(ADS_Utils.serializeDate(M.addEntryToMaintenanceLog(refused, "repair", "x", "NONE", false, 0).date), "2,3,4",
    "a failed callback restores today's date")

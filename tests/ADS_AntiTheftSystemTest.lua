-- Contractor installation gate, authority, persistence and network round trips.
-- Run: python tests/run_tests.py ADS_AntiTheftSystemTest.lua
local checks = 0
local function equal(actual, expected, label)
    checks = checks + 1
    assert(actual == expected, label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
g_modsDirectory = "C:/Mods/"
g_baseDirectory = "C:/Game/"
g_currentMission = {time = 0}
FillType = {ELECTRICCHARGE = 777}
VehicleMotor = {TRANSMISSION_TYPE = {POWERSHIFT = 1}}
AttacherJoints = {JOINTTYPE_IMPLEMENT = 1}
Logging = {warning = function() end}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")

local M, P = ADS_Maintenance, ADS_VehiclePerformance
local workId, stateId = "antiTheftSystem", "ANTI_THEFT_SYSTEM"
local handler = M.getProcedureTypeHandler(M.PROCEDURE_TYPES.ADDITIONAL_WORK)
local procedure = {type = M.PROCEDURE_TYPES.ADDITIONAL_WORK, targetId = workId}
local function makeVehicle(isServer)
    local vehicle = {
        isServer = isServer, spec_drivable = {}, price = 200000,
        spec_AdvancedDamageSystem = {maintainability = 1, adsDirtyFlag_breakdowns = 1},
        getPrice = function(self) return self.price end,
        getIsADSExcluded = function() return false end,
        getActiveBreakdowns = P.getActiveBreakdowns,
        hasBreakdown = P.hasBreakdown,
        addBreakdown = P.addBreakdown,
        removeBreakdown = P.removeBreakdown,
        reconcileEffectLifecycle = P.reconcileEffectLifecycle,
        recalculateAndApplyIndicators = P.recalculateAndApplyIndicators,
        raiseDirtyFlags = function(self) self.dirty = true end
    }
    P.initializeState(vehicle)
    return vehicle
end

local vehicle = makeVehicle(true)
equal(vehicle:hasBreakdown(stateId), false, "new vehicle has no anti-theft system")
for _, case in ipairs({
    {label = "registry unavailable", allowed = false},
    {label = "neither mod", loaded = {}, allowed = false},
    {label = "both disabled", loaded = {FS25_TheContractor = false, FS25_DM_RealisticFarmFinance = false}, allowed = false},
    {label = "Contractor only", loaded = {FS25_TheContractor = true}, allowed = true},
    {label = "RFA only", loaded = {FS25_DM_RealisticFarmFinance = true}, allowed = true},
    {label = "both mods", loaded = {FS25_TheContractor = true, FS25_DM_RealisticFarmFinance = true}, allowed = true}
}) do
    g_modIsLoaded = case.loaded
    local candidate = makeVehicle(true)
    equal(M.isAdditionalWorkApplicable(candidate, workId), case.allowed, case.label .. " workshop card")
    equal(handler.validate(candidate, procedure), case.allowed, case.label .. " order validation")
    equal(M.applyAdditionalWork(candidate, workId), case.allowed, case.label .. " installation")
    equal(candidate:hasBreakdown(stateId), case.allowed, case.label .. " installed state")
end
g_modIsLoaded = {FS25_DM_RealisticFarmFinance = true}

local implement = makeVehicle(true)
implement.spec_drivable = nil
equal(M.isAdditionalWorkApplicable(implement, workId), false, "non-drivable implement is ineligible")
equal(M.applyAdditionalWork(implement, workId), false, "cannot install on ineligible implement")
equal(M.applyAdditionalWork(makeVehicle(false), workId), false, "client cannot install state")

equal(M.applyAdditionalWork(vehicle, workId), true, "work installs the system")
equal(vehicle:hasBreakdown(stateId), true, "Contractor can query installed state")
equal(vehicle.dirty, true, "installation raises network dirty flag")
equal(M.isAdditionalWorkActive(vehicle, workId), true, "card shows installed system")
local valid, reason = handler.validate(vehicle, procedure)
equal(valid, false, "duplicate purchase is rejected")
equal(reason, "additionalWorkAlreadyActive", "duplicate purchase reason")
equal(vehicle.spec_AdvancedDamageSystem.activeBreakdowns[stateId].breakdownProgress, 1,
    "installation is complete")

local definition = P.getConditionDefinition(stateId)
equal(next(definition.effects), nil, "system has no ADS simulation effects")
equal(definition.registryId, P.getConditionDefinition("ENGINE_WARMUP").registryId + 1,
    "network ID is appended after existing states")
equal(definition.state.checkActivate(makeVehicle(true)), false, "system never activates spontaneously")

local xml = {values = {}}
function xml:setValue(key, value) self.values[key] = value end
function xml:getValue(key, fallback) return self.values[key] or fallback end
P.saveState(vehicle, xml, "vehicle.ads")
g_modIsLoaded = {}
local restored = makeVehicle(true)
P.loadState(restored, xml, "vehicle.ads")
equal(restored:hasBreakdown(stateId), true, "save/load retains installation without either mod")
equal(definition.state.isApplicable(restored), true, "disabled mod does not invalidate purchased system")
equal(definition.state.checkActivate(restored), true, "runtime state retains installation")
equal(M.isAdditionalWorkApplicable(restored, workId), false, "new installation stays blocked")
local legacy = makeVehicle(true)
P.loadState(legacy, xml, "oldVehicle.ads")
equal(legacy:hasBreakdown(stateId), false, "old save defaults to no system")

local stream = {values = {}, position = 0}
streamWriteString = function(id, value) table.insert(id.values, value) end
streamReadString = function(id) id.position = id.position + 1; return id.values[id.position] end
streamWriteBool = function(id, value) table.insert(id.values, value); return value end
streamReadBool = streamReadString
bitAND = function(left, right) return left == right and left or 0 end
local client = makeVehicle(false)
P.writeStream(vehicle, stream)
P.readStream(client, stream)
equal(client:hasBreakdown(stateId), true, "joining client receives installation")
equal(stream.position, #stream.values, "initial stream consumes all fields")
stream = {values = {}, position = 0}
P.writeUpdateStream(vehicle, stream, 1)
local updateClient = makeVehicle(false)
P.readUpdateStream(updateClient, stream)
equal(updateClient:hasBreakdown(stateId), true, "update stream synchronizes installation")
equal(stream.position, #stream.values, "update stream consumes all fields")

g_modIsLoaded.FS25_TheContractor = true
ADS_Config.MAINTENANCE.GLOBAL_SERVICE_PRICE_MULTIPLIER = 1
ADS_Config.MAINTENANCE.GLOBAL_SERVICE_TIME_MULTIPLIER = 1
for _, case in ipairs({{5000, 800}, {200000, 1200}, {1000000, 1500}}) do
    local quoted = makeVehicle(true)
    quoted.price = case[1]
    local quote = assert(M.getAdditionalWorkQuote(quoted, workId, AdvancedDamageSystem.WORKSHOP.DEALER))
    equal(quote.price, case[2], "price follows vehicle value within installation budget")
    equal(quote.hours, 2, "base installation takes two hours")
end
local baseQuote = M.getAdditionalWorkQuote(vehicle, workId, AdvancedDamageSystem.WORKSHOP.DEALER)
ADS_Config.MAINTENANCE.GLOBAL_SERVICE_PRICE_MULTIPLIER = 2
ADS_Config.MAINTENANCE.GLOBAL_SERVICE_TIME_MULTIPLIER = 3
local scaledQuote = M.getAdditionalWorkQuote(vehicle, workId, AdvancedDamageSystem.WORKSHOP.DEALER)
equal(scaledQuote.price, baseQuote.price * 2, "service price setting scales installation")
equal(scaledQuote.duration, baseQuote.duration * 3, "service time setting scales installation")
equal(M.getAdditionalWorkDefinition(workId).description, "", "description awaits Ozz approval")

g_modIsLoaded = {}
local removeId = "removeAntiTheftSystem"
local removeProcedure = {type = procedure.type, targetId = removeId}
equal(M.getAdditionalWorkAction(restored, workId).id, removeId, "installed system offers removal with neither mod loaded")
equal(handler.validate(restored, removeProcedure), true, "server accepts removal with neither mod loaded")
equal(M.applyAdditionalWork(updateClient, removeId), false, "client cannot remove the system")
equal(updateClient:hasBreakdown(stateId), true, "rejected client request retains the system")
restored.dirty = nil
equal(M.applyAdditionalWork(restored, removeId), true, "workshop removes the system with neither mod loaded")
equal(restored:hasBreakdown(stateId), false, "removal clears the equipment mark")
equal(restored.dirty, true, "removal raises the performance dirty flag")
equal(handler.validate(restored, removeProcedure), false, "server rejects a stale removal order")
equal(vehicle:hasBreakdown(stateId), true, "removal only affects the serviced vehicle")

P.saveState(restored, xml, "removed.ads")
P.loadState(legacy, xml, "removed.ads")
equal(legacy:hasBreakdown(stateId), false, "removed system stays absent after save/load")
stream = {values = {}, position = 0}
P.writeUpdateStream(restored, stream, 1)
P.readUpdateStream(updateClient, stream)
equal(updateClient:hasBreakdown(stateId), false, "connected client sees removal")
equal(stream.position, #stream.values, "removal update consumes all fields")

print(string.format("ADS_AntiTheftSystemTest: PASS (%d checks)", checks))

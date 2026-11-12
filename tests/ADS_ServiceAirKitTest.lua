-- Service air kit (workshop upgrade) and the blow gun's air outlet: applicability, factory air,
-- installation, network id, save/load and where the outlet point sits.
-- Run: python tests/run_tests.py ADS_ServiceAirKitTest.lua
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

local M, P, V = ADS_Maintenance, ADS_VehiclePerformance, ADS_VehicleProfile
local workId, stateId = "serviceAirKit", "SERVICE_AIR_KIT"
local handler = M.getProcedureTypeHandler(M.PROCEDURE_TYPES.ADDITIONAL_WORK)
local procedure = {type = M.PROCEDURE_TYPES.ADDITIONAL_WORK, targetId = workId}
local motor = {}
local function makeVehicle(isServer, extra)
    local vehicle = {
        isServer = isServer, price = 200000,
        configFileName = "C:/Mods/FS25_Test/vehicles/tractor.xml",
        spec_AdvancedDamageSystem = {maintainability = 1, adsDirtyFlag_breakdowns = 1},
        getMotor = function() return motor end,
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
    for key, value in pairs(extra or {}) do vehicle[key] = value end
    P.initializeState(vehicle)
    return vehicle
end

-- No onboard air: the kit is offered and installs.
local vehicle = makeVehicle(true)
equal(V.getHasAirCompressor(vehicle), false, "plain vehicle has no factory air")
equal(V.hasServiceAir(vehicle), false, "no service air before the kit")
equal(M.isAdditionalWorkApplicable(vehicle, workId), true, "kit offered without factory air")
equal(handler.validate(vehicle, procedure), true, "server accepts the kit order")
equal(M.applyAdditionalWork(vehicle, workId), true, "work installs the kit")
equal(vehicle:hasBreakdown(stateId), true, "installation mark stored")
equal(V.hasServiceAir(vehicle), true, "kit gives service air")
equal(M.isAdditionalWorkActive(vehicle, workId), true, "card shows the installed kit")
equal(handler.validate(vehicle, procedure), false, "duplicate purchase is rejected")

-- Factory air (red trailer supply coupling): the card stays visible with the reason.
local coupled = makeVehicle(true, {spec_connectionHoses = {targetNodesByType = {airDoubleRed = {{node = 1}}}}})
equal(V.hasServiceAir(coupled), true, "supply coupling counts as service air")
local reason = M.getAdditionalWorkUnavailableReason(coupled, workId)
equal(reason, "additionalWorkAirFactoryFitted", "factory air names its reason")
equal(M.applyAdditionalWork(coupled, workId), false, "kit not installed over factory air")

-- No engine: no compressor drive.
local trailer = makeVehicle(true, {getMotor = function() return nil end})
equal(M.isAdditionalWorkApplicable(trailer, workId), false, "vehicle without engine gets no kit")

local definition = P.getConditionDefinition(stateId)
equal(next(definition.effects), nil, "kit has no simulation effects")
equal(definition.registryId, P.getConditionDefinition("LOW_SEPARATE_HYDRAULIC_LUBRICATION").registryId + 1,
    "network ID is appended after existing states")
equal(definition.state.checkActivate(makeVehicle(true)), false, "kit never activates spontaneously")

local xml = {values = {}}
function xml:setValue(key, value) self.values[key] = value end
function xml:getValue(key, fallback) return self.values[key] or fallback end
P.saveState(vehicle, xml, "vehicle.ads")
local restored = makeVehicle(true)
P.loadState(restored, xml, "vehicle.ads")
equal(restored:hasBreakdown(stateId), true, "save/load retains the kit")
equal(V.hasServiceAir(restored), true, "restored kit still gives service air")
local legacy = makeVehicle(true)
P.loadState(legacy, xml, "oldVehicle.ads")
equal(legacy:hasBreakdown(stateId), false, "old save defaults to no kit")

local def = M.getAdditionalWorkDefinition(workId)
equal(def.section, "upgrades", "kit lives in the Upgrades section")
equal(def.exclusiveGroup, "serviceAirKit", "single-member group shows the installed kit")

print(string.format("ADS_ServiceAirKitTest: PASS (%d checks)", checks))

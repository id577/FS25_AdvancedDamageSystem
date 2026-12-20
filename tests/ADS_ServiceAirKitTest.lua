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

local removeKitId = "removeServiceAirKit"
local disableOutletId, enableOutletId = "disableServiceAirOutlet", "enableServiceAirOutlet"
local function validate(target, targetId)
    return handler.validate(target, {type = procedure.type, targetId = targetId})
end

equal(M.getAdditionalWorkAction(legacy, workId).id, workId, "stock vehicle offers installation")
equal(M.getAdditionalWorkAction(restored, workId).id, removeKitId, "retrofit offers removal")
equal(validate(restored, removeKitId), true, "server accepts retrofit removal")
equal(M.applyAdditionalWork(restored, disableOutletId), false, "factory outlet action cannot disable a retrofit")
equal(M.applyAdditionalWork(restored, removeKitId), true, "workshop removes the retrofit")
equal(restored:hasBreakdown(stateId), false, "retrofit removal clears the installation mark")
equal(V.hasServiceAir(restored), false, "retrofit removal takes away service air")
equal(M.getAdditionalWorkAction(restored, workId).id, workId, "removed kit can be installed again")
equal(validate(restored, removeKitId), false, "server rejects a stale removal order")
equal(V.hasServiceAir(vehicle), true, "removal only affects the serviced vehicle")

equal(M.getAdditionalWorkAction(coupled, workId).id, disableOutletId, "factory equipment offers outlet disable")
equal(M.applyAdditionalWork(coupled, removeKitId), false, "factory hardware cannot be removed as a kit")
equal(validate(coupled, enableOutletId), false, "server rejects enabling an already enabled factory outlet")
coupled.dirty = nil
equal(M.applyAdditionalWork(coupled, disableOutletId), true, "workshop disables the factory outlet")
equal(V.getHasAirCompressor(coupled), true, "factory compressor remains fitted")
equal(V.hasServiceAir(coupled), false, "the disabled outlet supplies no service air")
equal(coupled.dirty, true, "outlet disable raises the performance dirty flag")
equal(M.getAdditionalWorkAction(coupled, workId).id, enableOutletId, "disabled outlet offers enable")
equal(validate(coupled, disableOutletId), false, "server rejects redundant outlet disable")
equal(M.applyAdditionalWork(coupled, workId), false, "the disabled factory outlet does not allow kit installation")

P.saveState(coupled, xml, "factory.ads")
local restoredFactory = makeVehicle(true, {spec_connectionHoses = coupled.spec_connectionHoses})
P.loadState(restoredFactory, xml, "factory.ads")
equal(V.getHasAirCompressor(restoredFactory), true, "save/load preserves factory compressor capability")
equal(V.hasServiceAir(restoredFactory), false, "save/load preserves the disabled outlet")
equal(M.applyAdditionalWork(restoredFactory, enableOutletId), true, "workshop enables the factory outlet")
equal(V.hasServiceAir(restoredFactory), true, "factory outlet supplies service air again")
equal(V.hasServiceAir(coupled), false, "outlet enable only affects the serviced vehicle")
equal(validate(restoredFactory, enableOutletId), false, "server rejects redundant outlet enable")

print(string.format("ADS_ServiceAirKitTest: PASS (%d checks)", checks))

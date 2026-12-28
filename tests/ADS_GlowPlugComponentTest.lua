-- Diesel cold-start wear, preheater applicability, cycle wear, additive stress, failure progression,
-- save/stream compatibility and replacement-only workshop service.
local function equal(actual, expected, message)
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

local function near(actual, expected, message)
    assert(math.abs(actual - expected) < 0.000001,
        message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

AdvancedDamageSystem = {
    PART_TYPES = {OEM = "OEM", USED = "USED"},
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance",
        REPAIR = "repair", BROKEN = "broken"},
    TRANSMISSION_TYPES = {MANUAL = "manual"},
    getHasCrawlerTracks = function() return false end
}
FillType = {DIESEL = 1, PETROL = 2, METHANE = 3, ELECTRICCHARGE = 4, RED_DIESEL = 5}
ADS_Thermal = {getCoolingFanSpeed = function() return 0 end}
ADS_VehiclePerformance = {
    CONDITION_KINDS = {COMPONENT = "component"},
    ConditionRegistry = {
        GLOW_PLUG_FAILURE = {kind = "component", componentId = "glowPlugSet", progressMultiplier = 1},
        INTAKE_AIR_HEATER_FAILURE = {kind = "component", componentId = "intakeAirHeater", progressMultiplier = 1},
        INJECTOR_SET_FAILURE = {kind = "component", componentId = "injectorSet", progressMultiplier = 1}
    }
}
addModEventListener = function() end
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehicleProfile.lua")
dofile("scripts/core/ADS_Factors.lua")
dofile("scripts/core/ADS_Components.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/core/workshop/ADS_MobileWorkshop.lua")

local C = ADS_Components
local F = ADS_Factors
local config = ADS_Config.COMPONENTS.GLOW_PLUGS
local componentId = "glowPlugSet"
local failureId = "GLOW_PLUG_FAILURE"
local definition = C.getComponentDefinition(componentId)
local hour = 3600000
local function part(resource)
    return {resource = resource, stress = 0, partType = "OEM"}
end

local function vehicle(fuel)
    return {
        isServer = true,
        isRunning = false,
        getMotor = function() return {} end,
        getIsMotorStarted = function(self) return self.isRunning end,
        getIsADSExcluded = function() return false end,
        getActiveBreakdowns = function(self) return self.spec_AdvancedDamageSystem.activeBreakdowns end,
        hasBreakdown = function(self, id) return self:getActiveBreakdowns()[id] ~= nil end,
        addBreakdown = function(self, id, state) self:getActiveBreakdowns()[id] = state; return true end,
        removeBreakdown = function(self, id) self:getActiveBreakdowns()[id] = nil end,
        spec_motorized = {consumers = {{fillType = fuel}}},
        spec_AdvancedDamageSystem = {
            reliability = 1, dynamicMotorLoad = 1, activeBreakdowns = {},
            vehicleProfile = {catalogResolved = true, catalogValues = {}, catalogSources = {},
                featureValues = {}, featureSources = {}, transmissionType = "manual"},
            components = {injectorSet = part(1)}
        }
    }
end

local function tick(v, dt, inactive)
    F.update(v, dt, inactive)
    C.update(v, dt, {inactive = inactive})
end

local function plugs(v)
    return C.getComponentState(v, componentId)
end

-- Compare identical operating time to isolate the extra wear from cold fuel.
do
    local function runForOneMinute(temperature)
        local tractor = vehicle(FillType.DIESEL)
        local spec = tractor.spec_AdvancedDamageSystem
        spec.components = {highPressureFuelPump = part(1), injectorSet = part(1)}
        spec.fuelState = {temperature = temperature, level = 0.5}
        tractor.isRunning = true
        tick(tractor, 60000)
        return spec.components
    end
    local warm, cold = runForOneMinute(0), runForOneMinute(-15)
    near(warm.highPressureFuelPump.resource - cold.highPressureFuelPump.resource, 4 / (95 * 60),
        "cold fuel adds four minutes of pump wear per minute at full load")
    near(warm.injectorSet.resource - cold.injectorSet.resource, 3 / (85 * 60),
        "cold fuel adds three minutes of injector wear per minute at full load")
end

do
    local tractor = vehicle(FillType.DIESEL)
    local spec = tractor.spec_AdvancedDamageSystem
    local starter = part(1)
    spec.components = {starterMotor = starter}
    spec.isUnderRoof, spec.isCranking = true, true
    F.recordEvent(tractor, "starterAttempt", 1)
    for i = 1, 20 do tick(tractor, 250) end
    near(starter.resource, 1 - 1 / 300, "five seconds cost one ordinary attempt")
    near(starter.stress, 0, "a short attempt adds no cranking stress")
    for i = 21, 90 do tick(tractor, 250) end
    local loss = 1 - starter.resource
    assert(loss > 0.007 and loss < 0.008, "22.5 seconds cost just over two ordinary attempts")
    assert(starter.stress > 0.04, "prolonged cranking stresses the starter")
end

local v = vehicle(FillType.DIESEL)
C.reconcileInstalledComponents(v)
equal(C.isComponentInstalled(v, componentId), true, "native diesel with a manual gearbox has glow plugs")
equal(C.getComponentNominalLifeCycles(componentId), 200, "nominal life is displayed in cycles")
equal(C.getComponentNominalLifeHours(componentId), nil, "nominal life has no hourly estimate")
equal(C.ASSEMBLIES_BY_ID[definition.assemblyId].id, "coldStart", "component belongs to cold starting")
for _, fuel in ipairs({FillType.PETROL, FillType.METHANE, FillType.ELECTRICCHARGE, 99}) do
    local other = vehicle(fuel)
    C.reconcileInstalledComponents(other)
    equal(plugs(other), nil, "non-diesel or unresolved fuel does not have glow plugs")
end
local redDiesel = vehicle(FillType.RED_DIESEL)
C.reconcileInstalledComponents(redDiesel)
equal(C.isComponentInstalled(redDiesel, componentId), true, "converted red diesel retains glow plugs")
local declaredDiesel = vehicle(99)
local profile = declaredDiesel.spec_AdvancedDamageSystem.vehicleProfile
profile.catalogValues["engine.fuelType"] = "diesel"
profile.catalogSources["engine.fuelType"] = "catalog:test"
C.reconcileInstalledComponents(declaredDiesel)
equal(C.isComponentInstalled(declaredDiesel, componentId), true, "declared diesel works without native fuel data")

-- Limit the simulated fixture to the two parts involved in glow plug stress.
local spec = v.spec_AdvancedDamageSystem
spec.components = {glowPlugSet = plugs(v), injectorSet = part(1)}
v.isRunning = true
tick(v, hour)
near(plugs(v).resource, 1, "healthy engine running time does not wear glow plugs")
v.isRunning = false
F.recordEvent(v, "glowCycle", 1)
F.recordEventImpact(v, "glowOverheat", 0.5)
tick(v, 250, true)
near(plugs(v).resource, 1, "parked time does not consume newly queued events")
tick(v, 250)
near(plugs(v).resource, 1 - 1 / 200, "one heating cycle uses half a percent of nominal resource")
near(plugs(v).stressHistory.glowOverheat, 0.5 * config.OVERHEAT_STRESS, "overheating is attributed as event stress")
tick(v, 250)
near(plugs(v).totalStress, 0.5 * config.OVERHEAT_STRESS, "event stress is consumed once")

local injector = spec.components.injectorSet
injector.resource = 0.125
tick(v, hour)
near(F.get(v, "glowInjectorStress"), 0, "injectors do not stress glow plugs with the engine off")
injector.resource = 0.125
v.isRunning = true
tick(v, hour)
near(F.get(v, "glowInjectorStress"), 0.125, "injector wear stress rises quadratically above 75% wear")
near(plugs(v).resource, 1 - 1 / 200, "injector stress does not consume a glow cycle")
near(plugs(v).stressHistory.glowInjectorStress, 0.125 * config.INJECTOR_STRESS_MULTIPLIER / 100,
    "injector stress is attributed separately from overheating")
injector.resource = 1
spec.activeBreakdowns.INJECTOR_SET_FAILURE = {componentId = "injectorSet", breakdownProgress = 0.5}
spec.dynamicMotorLoad = 0
tick(v, 250)
near(F.get(v, "glowInjectorStress"), 0.575 * config.INJECTOR_MIN_LOAD_INFLUENCE,
    "failed injector spray scales with progress and still contributes at idle")
spec.activeBreakdowns.INJECTOR_SET_FAILURE = nil
injector.stress = 0

v.isRunning = false
plugs(v).stress = 0
F.recordEvent(v, "glowCycle", 199)
tick(v, 250)
near(plugs(v).resource, 0, "remaining cycles exhaust the component")
near(v:getActiveBreakdowns()[failureId].breakdownProgress, 1, "exhaustion creates a terminal failure")

plugs(v).resource = 0.5
v:getActiveBreakdowns()[failureId].breakdownProgress = 0.2
injector.resource = 1
v.isRunning = true
tick(v, hour)
near(v:getActiveBreakdowns()[failureId].breakdownProgress, 0.2, "healthy warm operation does not progress a plug fault")
v.isRunning = false
F.recordEvent(v, "glowCycle", 1)
tick(v, 250)
local progress = v:getActiveBreakdowns()[failureId].breakdownProgress
near(progress, 0.2 + config.BREAKDOWN_PROGRESS_PER_CYCLE / plugs(v).resource,
    "a reused failing set progresses at its condition-adjusted rate")

local M = ADS_Maintenance
local repair = M.getProcedureTypeHandler(M.PROCEDURE_TYPES.REPAIR_COMPONENT)
local quickFix = M.getProcedureTypeHandler(M.PROCEDURE_TYPES.QUICK_FIX_COMPONENT)
local replace = M.getProcedureTypeHandler(M.PROCEDURE_TYPES.REPLACE_COMPONENT)
local procedure = {targetId = componentId, type = M.PROCEDURE_TYPES.REPLACE_COMPONENT}
local allowed, reason = repair.validate(v, procedure)
equal(allowed, false, "normal repair is blocked")
equal(reason, "repairNotAllowed", "normal repair reports the component restriction")
allowed, reason = quickFix.validate(v, procedure)
equal(allowed, false, "mobile quick fix is blocked")
equal(reason, "quickFixNotAllowed", "mobile quick fix reports the component restriction")
equal(C.repairComponent(v, componentId), false, "direct component repair cannot bypass the restriction")
replace.normalize(procedure)
equal(replace.validate(v, procedure), true, "the failed set is eligible for normal replacement")
local requirements = replace.getRequirements(v, procedure)
equal(requirements.serviceClass, "field", "full replacement can be done in the field")
equal(#requirements.tools, 0, "full replacement uses the ordinary hand-tool workflow")
equal(C.replaceComponent(v, componentId, "OEM", {defectMultiplier = 0}), true, "full replacement fits a healthy set")
near(plugs(v).resource, 1, "new set restores full resource")
equal(v:hasBreakdown(failureId), false, "full replacement clears the old fault")

local values = {}
local xml = {
    getValue = function(_, key, default) local value = values[key]; if value == nil then return default end; return value end,
    setValue = function(_, key, value) values[key] = value end
}
spec.components = {injectorSet = part(0.55)}
C.saveState(v, xml, "ads")
local restored = vehicle(FillType.DIESEL)
C.loadState(restored, xml, "ads")
near(plugs(restored).resource, 1, "introducing the new part to older saves gives a healthy set")
near(C.getComponentState(restored, "injectorSet").resource, 0.55, "older parts keep their saved resource")

plugs(restored).resource = 0.63
C.saveState(restored, xml, "ads")
C.loadState(v, xml, "ads")
near(plugs(v).resource, 0.63, "save and reload preserve glow plug resource")
streamWriteUInt8 = function(stream, value) stream[#stream + 1] = value end
streamWriteString = streamWriteUInt8
streamReadUInt8 = function(stream) return table.remove(stream, 1) end
streamReadString = streamReadUInt8
local stream = {}
C.writeStream(v, stream)
local client = vehicle(FillType.DIESEL)
client.isServer = false
C.readStream(client, stream)
near(plugs(client).resource, 0.63, "replica reads the installed set")
equal(#stream, 0, "normal component stream fields are read symmetrically")

-- A revised factory profile can remove a set that existed in an earlier save.
local revised = vehicle(FillType.DIESEL)
local revisedProfile = revised.spec_AdvancedDamageSystem.vehicleProfile
revisedProfile.catalogValues["components.glowPlugSet"] = false
revisedProfile.catalogSources["components.glowPlugSet"] = "catalog:vehicle"
C.loadState(revised, xml, "ads")
revised:addBreakdown(failureId, {breakdownProgress = 1})
revised:addBreakdown("INJECTOR_SET_FAILURE", {breakdownProgress = 0.4})
C.finalizeLoadedState(revised)
equal(plugs(revised), nil, "factory exclusion removes a saved set")
equal(revised:hasBreakdown(failureId), false, "a removed set cannot leave a permanent fault")
near(C.getComponentState(revised, "injectorSet").resource, 0.55, "other parts keep their saved wear")
equal(revised:hasBreakdown("INJECTOR_SET_FAILURE"), true, "unrelated failures survive")

local intakeId, intakeFault = "intakeAirHeater", "INTAKE_AIR_HEATER_FAILURE"
local intakePath, glowPath = "components.intakeAirHeater", "components.glowPlugSet"
local intakeConfig = ADS_Config.COMPONENTS.INTAKE_HEATER
local function declare(v, path, value, source)
    local profile = v.spec_AdvancedDamageSystem.vehicleProfile
    profile.catalogValues[path], profile.catalogSources[path] = value, source or "catalog:vehicle"
end
local function heater(v)
    return C.getComponentState(v, intakeId)
end
equal(heater(redDiesel), nil, "diesels still need an explicit intake heater declaration")
equal(C.getComponentNominalLifeCycles(intakeId), 300, "heater lifetime is expressed in cycles")
equal(C.getComponentNominalLifeHours(intakeId), nil, "heater has no hourly lifetime")

local factoryHeater = vehicle(FillType.DIESEL)
declare(factoryHeater, intakePath, true)
C.loadState(factoryHeater, xml, "ads")
factoryHeater:addBreakdown(failureId, {breakdownProgress = 0.8})
C.finalizeLoadedState(factoryHeater)
near(heater(factoryHeater).resource, 1, "introducing the heater replaces old plugs with a healthy heater")
equal(plugs(factoryHeater), nil, "a heater-only declaration excludes default glow plugs")
equal(factoryHeater:hasBreakdown(failureId), false, "switching hardware removes the former glow plug fault")
declare(factoryHeater, glowPath, true)
C.reconcileInstalledComponents(factoryHeater)
equal(plugs(factoryHeater), nil, "same-layer conflict still selects a single intake heater")
declare(factoryHeater, glowPath, true, ADS_VehicleProfile.PLAYER_SOURCE)
C.reconcileInstalledComponents(factoryHeater)
equal(C.isComponentInstalled(factoryHeater, componentId), true, "an explicit player choice enables glow plugs")
equal(heater(factoryHeater), nil, "player plugs displace the factory heater")
declare(factoryHeater, glowPath, false)
declare(factoryHeater, intakePath, false, ADS_VehicleProfile.PLAYER_SOURCE)
C.reconcileInstalledComponents(factoryHeater)
equal(plugs(factoryHeater), nil, "disabling the heater preserves the factory exclusion of plugs")
equal(heater(factoryHeater), nil, "the player can remove the factory intake heater")

local petrol = vehicle(FillType.PETROL)
declare(petrol, intakePath, true, ADS_VehicleProfile.PLAYER_SOURCE)
C.reconcileInstalledComponents(petrol)
equal(heater(petrol), nil, "petrol never allows an intake heater")

local intake = vehicle(FillType.DIESEL)
declare(intake, intakePath, true, ADS_VehicleProfile.PLAYER_SOURCE)
C.reconcileInstalledComponents(intake)
equal(plugs(intake), nil, "player heater displaces the default glow plugs")
local intakeSpec = intake.spec_AdvancedDamageSystem
intakeSpec.components = {intakeAirHeater = heater(intake), injectorSet = part(0.125)}
intakeSpec.activeBreakdowns.INJECTOR_SET_FAILURE = {componentId = "injectorSet", breakdownProgress = 0.5}
intake.isRunning = true
tick(intake, hour)
near(heater(intake).resource, 1, "running with a worn and failed injector does not wear the heater")
near(heater(intake).totalStress or 0, 0, "injectors do not stress the heater")
near(F.get(intake, "glowInjectorStress"), 0, "heater-only engines omit injector spray stress")
intake.isRunning = false
F.recordEvent(intake, "intakeHeatCycle", 1)
F.recordEventImpact(intake, "intakeOverheat", 0.5)
F.recordEvent(intake, "glowCycle", 1)
F.recordEventImpact(intake, "glowOverheat", 0.5)
tick(intake, 250)
near(heater(intake).resource, 1 - 1 / 300, "heater counts only its own cycles")
near(heater(intake).totalStress, 0.5 * intakeConfig.OVERHEAT_STRESS, "heater counts only its own overheating")
near(heater(intake).stressHistory.intakeOverheat, 0.5 * intakeConfig.OVERHEAT_STRESS, "overheating is attributed to the heater")
tick(intake, 250)
near(heater(intake).totalStress, 0.5 * intakeConfig.OVERHEAT_STRESS, "heater stress is consumed once")

C.saveState(intake, xml, "ads")
local savedHeater = vehicle(FillType.DIESEL)
declare(savedHeater, intakePath, true)
C.loadState(savedHeater, xml, "ads")
near(heater(savedHeater).resource, heater(intake).resource, "heater resource survives save and load")
C.writeStream(savedHeater, stream)
C.readStream(client, stream)
near(heater(client).resource, heater(intake).resource, "a joining client receives heater resource")
equal(plugs(client), nil, "component stream replaces the previous setup")
equal(#stream, 0, "the stream remains symmetric for a heater")

F.recordEvent(intake, "intakeHeatCycle", 299)
tick(intake, 250)
near(heater(intake).resource, 0, "heater exhausts after 300 heating cycles")
near(intake:getActiveBreakdowns()[intakeFault].breakdownProgress, 1, "heater exhausts with its dedicated terminal fault")
local heaterReplacement = {targetId = intakeId, type = M.PROCEDURE_TYPES.REPLACE_COMPONENT}
equal(repair.validate(intake, heaterReplacement), false, "heater repair is blocked")
equal(quickFix.validate(intake, heaterReplacement), false, "heater quick fix is blocked")
replace.normalize(heaterReplacement)
equal(replace.validate(intake, heaterReplacement), true, "heater is eligible for full replacement")
equal(C.replaceComponent(intake, intakeId, "OEM", {defectMultiplier = 0}), true, "full replacement fits a healthy heater")
near(heater(intake).resource, 1, "new heater restores full resource")
equal(intake:hasBreakdown(intakeFault), false, "replacing the heater clears its failure")
print("ADS_GlowPlugComponentTest passed")

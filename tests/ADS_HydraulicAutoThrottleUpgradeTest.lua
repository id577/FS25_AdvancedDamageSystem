-- Hydraulic auto-throttle (workshop upgrade): applicability on factory-less vs
-- factory-fitted vs non-hydraulic vehicles, installation, effective simulation
-- mode (stepped), model-level preservation, network id and save/load.
-- Run: python tests/run_tests.py ADS_HydraulicAutoThrottleUpgradeTest.lua
local checks = 0
local function equal(actual, expected, label)
    checks = checks + 1
    assert(actual == expected, label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function check(value, label)
    checks = checks + 1
    assert(value, label)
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
g_time = 0
FillType = {ELECTRICCHARGE = 777}
MotorState = {ON = 2}
VehicleMotor = {TRANSMISSION_TYPE = {POWERSHIFT = 1, GEARBOX = 2}}
AttacherJoints = {JOINTTYPE_IMPLEMENT = 1}
Logging = {warning = function() end}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")

local M, P, H = ADS_Maintenance, ADS_VehiclePerformance, ADS_Hydraulic
local workId, stateId = "hydraulicAutoThrottle", "HYDRAULIC_AUTO_THROTTLE"
local handler = M.getProcedureTypeHandler(M.PROCEDURE_TYPES.ADDITIONAL_WORK)
local procedure = {type = M.PROCEDURE_TYPES.ADDITIONAL_WORK, targetId = workId}

local function makeVehicle(isServer, extra)
    local motor = {
        minRpm = 800,
        maxRpm = 2200,
        rpmLimit = 2200,
        peakMotorPower = 110 / 1.36,
        getLastModulatedMotorRpm = function() return 800 end
    }
    local vehicle = {
        isServer = isServer,
        price = 150000,
        motorStarted = true,
        configFileName = "C:/Mods/FS25_Test/vehicles/tractor.xml",
        spec_AdvancedDamageSystem = {
            maintainability = 1,
            adsDirtyFlag_breakdowns = 1,
            year = 2005,
            transmissionTemperature = 50,
            adsVehicleCapabilities = {hydraulicsEnabled = true},
            components = {mainHydraulicPump = {resource = 1, condition = 1, installed = true}},
            implements = {}
        },
        getMotor = function() return motor end,
        getIsMotorStarted = function(self) return self.motorStarted end,
        getMotorState = function() return MotorState.ON end,
        getTotalMass = function() return 6 end,
        getLastSpeed = function() return 0 end,
        getPrice = function(self) return self.price end,
        getFullName = function() return "Test Tractor" end,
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

-- Plain tractor without factory auto-throttle: offered, validates and installs.
local vehicle = makeVehicle(true)
vehicle.spec_AdvancedDamageSystem.year = 1985
equal(H.hasFactoryAutoThrottle(vehicle), false, "plain tractor has no factory auto-throttle")
equal(H.getEffectiveAutoThrottleMode(vehicle), "none", "effective mode is none before install")
equal(M.isAdditionalWorkApplicable(vehicle, workId), true, "upgrade offered without factory auto-throttle")
equal(handler.validate(vehicle, procedure), true, "server accepts the upgrade order")
equal(M.applyAdditionalWork(vehicle, workId), true, "work installs the auto-throttle kit")
equal(vehicle:hasBreakdown(stateId), true, "installation mark stored")
local installedMode, installedSource = H.getEffectiveAutoThrottleMode(vehicle)
equal(installedMode, "stepped", "installed kit enables stepped auto-throttle")
equal(installedSource, "workshop", "effective source identifies workshop retrofit")
local modelMode = H.resolveAutoThrottleMode(vehicle)
equal(modelMode, "none", "model-level resolution stays unchanged for VehicleSetup")
equal(M.isAdditionalWorkActive(vehicle, workId), true, "card shows the installed kit")
equal(handler.validate(vehicle, procedure), false, "duplicate purchase is rejected")

-- Installed upgrade survives reconcileEffectLifecycle (no false stripping by isApplicable).
vehicle:reconcileEffectLifecycle()
equal(vehicle:hasBreakdown(stateId), true, "reconcile preserves installed kit")

-- Live simulation uses the workshop upgrade under active hydraulic load and still
-- respects transient console overrides.
local foldTool = {
    configFileName = "C:/Mods/FS25_Test/tools/plow.xml",
    folding = true,
    spec_foldable = {foldingParts = {{animationName = "fold"}}},
    getIsAnimationPlaying = function(self) return self.folding end,
    getTotalMass = function() return 2 end,
    getFullName = function() return "Test Plow" end
}
H.setOverride(foldTool, "strokeFlowLpm", 35)
vehicle.spec_AdvancedDamageSystem.implementObjects = {vehicle, foldTool}
vehicle.spec_AdvancedDamageSystem.implementParents = {nil, vehicle}
vehicle.spec_AdvancedDamageSystem.implementJointDescs = {}
vehicle.spec_AdvancedDamageSystem.implements = {
    {name = "Tractor", mass = 6, isHead = true},
    {name = "Test Plow", mass = 2, isHead = false}
}
H.update(vehicle, 200)
local atState = H.getAutoThrottleState(vehicle)
check(atState ~= nil and atState.mode == "stepped", "simulation activates stepped mode")
equal(atState.source, "workshop", "simulation reports workshop source")
check(atState.requestedRpm > 800, "stepped workshop kit raises target RPM under fold load")

H.setOverride(vehicle, "autoThrottle", "none")
local overrideMode, overrideSource = H.getEffectiveAutoThrottleMode(vehicle)
equal(overrideMode, "none", "console off overrides workshop kit")
equal(overrideSource, "console", "override source is console")
H.setOverride(vehicle, "autoThrottle", nil)
equal(M.isAdditionalWorkApplicable(makeVehicle(true, {
    adsHydraulicOverrides = {autoThrottle = "proportional"},
    spec_AdvancedDamageSystem = {
        maintainability = 1, adsDirtyFlag_breakdowns = 1, year = 1985,
        adsVehicleCapabilities = {hydraulicsEnabled = true},
        components = {mainHydraulicPump = {resource = 1, condition = 1, installed = true}},
        implements = {}
    }
}), workId), true, "transient console override does not mimic factory fitment")

-- Factory-fitted auto-throttle (model setup / catalog declaration): stays visible with reason.
local factoryProp = makeVehicle(true, {configFileName = "C:/Mods/FS25_Test/vehicles/factoryprop.xml"})
ADS_VehicleSetup.applyModelValues(ADS_VehicleProfile.getCatalogKey(factoryProp), {
    ["hydraulics.autoThrottle"] = "proportional"
})
ADS_VehicleProfile.refreshCatalog(factoryProp)
equal(H.hasFactoryAutoThrottle(factoryProp), true, "catalog/model proportional counts as factory fitment")
equal(M.getAdditionalWorkUnavailableReason(factoryProp, workId), "additionalWorkAutoThrottleFactoryFitted",
    "factory proportional names its reason")
equal(M.applyAdditionalWork(factoryProp, workId), false, "kit not installed over factory proportional")

local factoryStep = makeVehicle(true, {configFileName = "C:/Mods/FS25_Test/vehicles/factorystep.xml"})
ADS_VehicleSetup.applyModelValues(ADS_VehicleProfile.getCatalogKey(factoryStep), {
    ["hydraulics.autoThrottle"] = "stepped"
})
ADS_VehicleProfile.refreshCatalog(factoryStep)
equal(M.getAdditionalWorkUnavailableReason(factoryStep, workId), "additionalWorkAutoThrottleFactoryFitted",
    "factory stepped names its reason")

-- No work hydraulics: unavailable with dedicated reason.
local noHyd = makeVehicle(true)
noHyd.spec_AdvancedDamageSystem.adsVehicleCapabilities = {hydraulicsEnabled = false}
equal(M.getAdditionalWorkUnavailableReason(noHyd, workId), "additionalWorkNoWorkHydraulics",
    "vehicle without hydraulics gets dedicated reason")

local noPump = makeVehicle(true)
noPump.spec_AdvancedDamageSystem.components = {}
equal(M.getAdditionalWorkUnavailableReason(noPump, workId), "additionalWorkNoWorkHydraulics",
    "vehicle without mainHydraulicPump gets dedicated reason")

-- No engine: motor unavailable reason.
local trailer = makeVehicle(true, {getMotor = function() return nil end})
equal(M.getAdditionalWorkUnavailableReason(trailer, workId), "additionalWorkNoEngine",
    "vehicle without engine gets no kit")

-- Condition definition & persistence checks.
local definition = P.getConditionDefinition(stateId)
equal(next(definition.effects), nil, "kit has no passive breakdown effects")
equal(definition.registryId, P.getConditionDefinition("SHARED_OIL_OVERFILL").registryId + 1,
    "network ID is appended after existing states")
equal(definition.state.checkActivate(makeVehicle(true)), false, "kit never activates spontaneously")

local xml = {values = {}}
function xml:setValue(key, value) self.values[key] = value end
function xml:getValue(key, fallback) return self.values[key] or fallback end
P.saveState(vehicle, xml, "vehicle.ads")
local restored = makeVehicle(true)
restored.spec_AdvancedDamageSystem.year = 1985
P.loadState(restored, xml, "vehicle.ads")
equal(restored:hasBreakdown(stateId), true, "save/load retains the kit")
equal(H.getEffectiveAutoThrottleMode(restored), "stepped", "restored kit keeps stepped mode active")
local legacy = makeVehicle(true)
legacy.spec_AdvancedDamageSystem.year = 1985
P.loadState(legacy, xml, "oldVehicle.ads")
equal(legacy:hasBreakdown(stateId), false, "old save defaults to no kit")

-- Config metadata checks.
local def = M.getAdditionalWorkDefinition(workId)
equal(def.section, "upgrades", "kit lives in the Upgrades section")
equal(def.exclusiveGroup, "hydraulicAutoThrottle", "single-member group shows the installed kit")
equal(def.icon, "workshop_hydraulic_auto_throttle.dds", "kit uses its dedicated workshop icon")

print(string.format("ADS_HydraulicAutoThrottleUpgradeTest: PASS (%d checks)", checks))

-- Engine firmware needs an electronic engine control unit; the refusal names
-- the missing unit, and a legacy firmware can still be rolled back.
-- Run: python tests/run_tests.py ADS_EngineFirmwareEcuTest.lua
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

local M, P, C = ADS_Maintenance, ADS_VehiclePerformance, ADS_Components
local ECU = C.APPLICABILITY.ELECTRONIC_ENGINE_CONTROL
local NO_ECU = "additionalWorkRequires_electronicEngineControl"
local handler = M.getProcedureTypeHandler(M.PROCEDURE_TYPES.ADDITIONAL_WORK)

-- The year/catalog heuristic has its own tests; here the unit is a fixture.
local isApplicable = C.isApplicable
C.isApplicable = function(vehicle, applicability)
    if applicability == ECU then
        return vehicle ~= nil and vehicle.hasEcu == true
    end
    return isApplicable(vehicle, applicability)
end

local function makeVehicle(options)
    local vehicle = {
        isServer = true, price = 200000, hasEcu = options.ecu == true,
        spec_AdvancedDamageSystem = {maintainability = 1, adsDirtyFlag_breakdowns = 1,
            adsVehicleCapabilities = {isElectricVehicle = options.electric == true}},
        getPrice = function(self) return self.price end,
        getMotor = function() return options.motor ~= false and {} or nil end,
        getIsADSExcluded = function() return false end,
        getActiveBreakdowns = P.getActiveBreakdowns,
        hasBreakdown = P.hasBreakdown,
        addBreakdown = P.addBreakdown,
        removeBreakdown = P.removeBreakdown,
        reconcileEffectLifecycle = P.reconcileEffectLifecycle,
        recalculateAndApplyIndicators = P.recalculateAndApplyIndicators,
        raiseDirtyFlags = function() end
    }
    P.initializeState(vehicle)
    return vehicle
end
local function validate(vehicle, workId)
    return handler.validate(vehicle, {type = M.PROCEDURE_TYPES.ADDITIONAL_WORK, targetId = workId})
end

local modern = makeVehicle({ecu = true})
for _, workId in ipairs({"engineChipTuning", "engineEconomyFirmware"}) do
    equal(M.getAdditionalWorkUnavailableReason(modern, workId), nil, workId .. " fits an ECU engine")
    equal(validate(modern, workId), true, workId .. " is accepted with an ECU")
end

local mechanical = makeVehicle({ecu = false})
for _, workId in ipairs({"engineChipTuning", "engineEconomyFirmware", "engineFactoryFirmware"}) do
    equal(M.getAdditionalWorkUnavailableReason(mechanical, workId), NO_ECU, workId .. " names the missing ECU")
    equal(M.isAdditionalWorkApplicable(mechanical, workId), false, workId .. " card is not applicable")
    local valid, reason = validate(mechanical, workId)
    equal(valid, false, workId .. " server validation refuses")
    equal(reason, NO_ECU, workId .. " server reason names the ECU")
end
local applied, applyReason = M.applyAdditionalWork(mechanical, "engineChipTuning")
equal(applied, false, "firmware is not written without an ECU")
equal(applyReason, NO_ECU, "apply returns the ECU reason")
equal(mechanical:hasBreakdown("ENGINE_POWER_FIRMWARE"), false, "no state is installed")

-- A firmware installed before the requirement can be reset to factory.
mechanical.spec_AdvancedDamageSystem.activeBreakdowns.ENGINE_POWER_FIRMWARE = {breakdownProgress = 1}
equal(M.getAdditionalWorkUnavailableReason(mechanical, "engineFactoryFirmware"), nil,
    "factory reset rolls back a legacy firmware")
equal(validate(mechanical, "engineFactoryFirmware"), true, "factory reset is accepted")
equal(M.getAdditionalWorkUnavailableReason(mechanical, "engineEconomyFirmware"), NO_ECU,
    "legacy firmware does not unlock the other preset")

local electric = makeVehicle({ecu = false, electric = true})
local motorless = makeVehicle({ecu = false, motor = false})
equal(M.getAdditionalWorkUnavailableReason(electric, "engineChipTuning"),
    "additionalWorkElectricDrive", "electric drive is named before the ECU")
equal(M.getAdditionalWorkUnavailableReason(motorless, "engineChipTuning"),
    "additionalWorkNoEngine", "a vehicle without a motor is named")
equal(M.getAdditionalWorkUnavailableReason(motorless, "transmissionFieldTuning"),
    "additionalWorkNoEngine", "transmission tuning names the missing motor")
equal(M.getAdditionalWorkUnavailableReason(mechanical, "transmissionFieldTuning"), nil,
    "transmission tuning does not need the engine ECU")

-- The other works name what the vehicle lacks as well.
equal(M.getAdditionalWorkUnavailableReason(modern, "fullRepaint"), "additionalWorkNoPaint",
    "repaint names the missing paintwork")
equal(M.getAdditionalWorkUnavailableReason(modern, "bodyProtectiveTreatment"), "additionalWorkNoPaint",
    "body treatment names the missing paintwork")
g_modIsLoaded = {}
local modReason, modArgs = M.getAdditionalWorkUnavailableReason(modern, "antiTheftSystem")
equal(modReason, "additionalWorkRequiresMod", "anti-theft names the missing mod")
equal(modArgs ~= nil and modArgs[1], "The Contractor / Realistic Farm Administration",
    "anti-theft names both supported mods")
g_modIsLoaded.FS25_DM_RealisticFarmFinance = true
equal(M.getAdditionalWorkUnavailableReason(modern, "antiTheftSystem"), "additionalWorkNotDrivable",
    "Realistic Farm Administration alone satisfies the mod requirement")
g_modIsLoaded.FS25_DM_RealisticFarmFinance = nil
g_modIsLoaded.FS25_TheContractor = true
equal(M.getAdditionalWorkUnavailableReason(modern, "antiTheftSystem"), "additionalWorkNotDrivable",
    "anti-theft names the missing driver seat")
modern.spec_drivable = {}
equal(M.getAdditionalWorkUnavailableReason(modern, "antiTheftSystem"), nil, "anti-theft fits a drivable vehicle")
local requirements = handler.getRequirements(modern, {type = M.PROCEDURE_TYPES.ADDITIONAL_WORK,
    targetId = "engineChipTuning"})
equal(requirements.featureReason, "additionalWorksNotOffered", "workshops without the works say where they are done")

print(string.format("ADS_EngineFirmwareEcuTest: PASS (%d checks)", checks))

-- Workshops install the heater as persistent equipment. Fuel and feature settings
-- gate purchases while the existing condition streams carry the equipment mark.
local function equal(actual, expected, label)
    assert(actual == expected, label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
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
FillType = {DIESEL = 1, RED_DIESEL = 2, PETROL = 3, ELECTRICCHARGE = 4, METHANE = 5}
VehicleMotor = {TRANSMISSION_TYPE = {POWERSHIFT = 1}}
AttacherJoints = {JOINTTYPE_IMPLEMENT = 1}
Logging = {warning = function() end}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")

local maintenance, performance, profile = ADS_Maintenance, ADS_VehiclePerformance, ADS_VehicleProfile
local workId, stateId = "engineBlockHeater", "ENGINE_BLOCK_HEATER"
local workType = maintenance.PROCEDURE_TYPES.ADDITIONAL_WORK
local procedure = {type = workType, targetId = workId}
local handler = maintenance.getProcedureTypeHandler(workType)
local motor = {}

local function makeVehicle(fillType, isServer)
    local vehicle = {
        isServer = isServer,
        configFileName = "C:/Mods/FS25_BlockHeaterTest/vehicles/tractor.xml",
        spec_motorized = {consumers = {{fillType = fillType}}},
        spec_AdvancedDamageSystem = {
            maintainability = 1,
            adsDirtyFlag_breakdowns = 1,
            adsVehicleCapabilities = {isElectricVehicle = fillType == FillType.ELECTRICCHARGE}
        },
        getMotor = function() return motor end,
        getIsADSExcluded = function() return false end,
        getActiveBreakdowns = performance.getActiveBreakdowns,
        hasBreakdown = performance.hasBreakdown,
        addBreakdown = performance.addBreakdown,
        removeBreakdown = performance.removeBreakdown,
        setBreakdownProgress = performance.setBreakdownProgress,
        reconcileEffectLifecycle = performance.reconcileEffectLifecycle,
        recalculateAndApplyIndicators = performance.recalculateAndApplyIndicators,
        raiseDirtyFlags = function(self, flag) self.dirtyMask = flag end
    }
    performance.initializeState(vehicle)
    return vehicle
end

local vehicle = makeVehicle(FillType.DIESEL, true)
local definition = maintenance.getAdditionalWorkDefinition(workId)
equal(definition.section, "upgrades", "heater card section")
equal(definition.stateId, stateId, "heater card condition")
equal(profile.hasEngineBlockHeater(vehicle), false, "heater absent by default")
equal(handler.validate(vehicle, procedure), true, "diesel accepts heater order")
equal(maintenance.applyAdditionalWork(vehicle, workId), true, "heater installation")
equal(profile.hasEngineBlockHeater(vehicle), true, "installed heater found by profile")
equal(maintenance.isAdditionalWorkActive(vehicle, workId), true, "card reflects installation")
equal(handler.validate(vehicle, procedure), false, "duplicate order rejected")
equal(vehicle.dirtyMask, 1, "installation raises breakdowns dirty flag")
equal(maintenance.isAdditionalWorkApplicable(makeVehicle(FillType.RED_DIESEL, true), workId), true, "red diesel accepts heater")

for _, fillType in ipairs({FillType.PETROL, FillType.METHANE, 99}) do
    local incompatible = makeVehicle(fillType, true)
    equal(maintenance.getAdditionalWorkUnavailableReason(incompatible, workId),
        "additionalWorkEngineBlockHeaterDieselOnly", "non-diesel engine rejected")
    equal(maintenance.applyAdditionalWork(incompatible, workId), false, "apply rejects non-diesel engine")
end

local electric = makeVehicle(FillType.ELECTRICCHARGE, true)
equal(maintenance.getAdditionalWorkUnavailableReason(electric, workId),
    "additionalWorkElectricDrive", "electric drive rejected")
local trailer = makeVehicle(nil, true)
trailer.getMotor = nil
equal(maintenance.getAdditionalWorkUnavailableReason(trailer, workId),
    "additionalWorkNoEngine", "vehicle without an engine rejected")

local initialStream = {}
streamWriteString = function(stream, value) stream.value = value end
streamReadString = function(stream) return stream.value end
performance.writeStream(vehicle, initialStream)
local lateJoiner = makeVehicle(FillType.DIESEL, false)
performance.readStream(lateJoiner, initialStream)
equal(profile.hasEngineBlockHeater(lateJoiner), true, "joining client sees installed heater")

local updateStream = {}
streamWriteBool = function(stream, value) stream.dirty = value return value end
streamReadBool = function(stream) return stream.dirty end
bitAND = function(left, right) equal(left, right, "dirty group mask") return left end
performance.writeUpdateStream(vehicle, updateStream, vehicle.dirtyMask)
local connectedClient = makeVehicle(FillType.DIESEL, false)
equal(performance.readUpdateStream(connectedClient, updateStream), true, "client consumed installation update")
equal(profile.hasEngineBlockHeater(connectedClient), true, "connected client sees installed heater")

local xml = {values = {}}
function xml:setValue(key, value) self.values[key] = value end
function xml:getValue(key, fallback) return self.values[key] or fallback end
performance.saveState(vehicle, xml, "vehicle.ads")

ADS_Config.ENGINE_BLOCK_HEATER.ENABLED = false
local restored = makeVehicle(FillType.DIESEL, true)
performance.loadState(restored, xml, "vehicle.ads")
equal(profile.hasEngineBlockHeater(restored), true, "existing heater survives disabled feature and save/load")
performance.syncRuntimeStates(restored, 100)
equal(profile.hasEngineBlockHeater(restored), true, "runtime sync preserves paid hardware while disabled")
local oldSave = makeVehicle(FillType.DIESEL, true)
performance.loadState(oldSave, xml, "oldVehicle.ads")
equal(profile.hasEngineBlockHeater(oldSave), false, "old save keeps stock equipment")
equal(maintenance.getAdditionalWorkUnavailableReason(oldSave, workId),
    "additionalWorkEngineBlockHeaterDisabled", "disabled feature blocks new installations")
local removeId = "removeEngineBlockHeater"
local removeProcedure = {type = workType, targetId = removeId}
equal(maintenance.getAdditionalWorkAction(restored, workId).id, removeId, "installed heater offers removal")
equal(handler.validate(restored, removeProcedure), true, "server accepts removal with the feature disabled")
equal(maintenance.applyAdditionalWork(connectedClient, removeId), false, "client cannot remove a heater")
equal(profile.hasEngineBlockHeater(connectedClient), true, "rejected client request retains the heater")
vehicle.dirtyMask = nil
equal(maintenance.applyAdditionalWork(vehicle, removeId), true, "workshop removes the heater with the feature disabled")
equal(vehicle.dirtyMask, 1, "removal raises the breakdowns dirty flag")
equal(profile.hasEngineBlockHeater(vehicle), false, "removal clears the hardware mark")
equal(profile.hasEngineBlockHeater(restored), true, "removal only affects the serviced vehicle")
equal(handler.validate(vehicle, removeProcedure), false, "server rejects a stale removal order")
performance.writeUpdateStream(vehicle, updateStream, vehicle.dirtyMask)
equal(performance.readUpdateStream(connectedClient, updateStream), true, "client consumed removal update")
equal(profile.hasEngineBlockHeater(connectedClient), false, "connected client sees the removed heater")
performance.saveState(vehicle, xml, "removed.ads")
performance.loadState(oldSave, xml, "removed.ads")
equal(profile.hasEngineBlockHeater(oldSave), false, "a removed heater stays absent after save/load")

ADS_Config.ENGINE_BLOCK_HEATER.ENABLED = true

-- While the outlet models are being prepared, the host can exercise the
-- production thermal path with a fitted machine. Real cables stay in control.
dofile("scripts/ADS_ConsoleCommands.lua")
local commands = AdvancedDamageSystem.ConsoleCommands
g_currentMission.getIsServer = function() return true end
g_currentMission.environment = {currentDay = 1, dayTime = 0}
g_sleepManager = {isSleeping = false}
g_localPlayer = {getCurrentVehicle = function() return restored end}
restored.getIsMotorStarted = function() return false end
local spec = restored.spec_AdvancedDamageSystem
spec.rawEngineTemperature, spec.testLabThermalOverrides = -10, {ambient = -10}
commands:blockHeater("on")
assert(ADS_Thermal.getEngineBlockHeaterSource(restored).testSupply)
g_currentMission.environment.dayTime = 15 * 60000
commands:blockHeater("off")
equal(spec.rawEngineTemperature, 5, "host test settles elapsed game time")
local outlet = {}
assert(ADS_Thermal.connectEngineBlockHeater(restored, outlet))
commands:blockHeater("off")
equal(ADS_Thermal.getEngineBlockHeaterSource(restored), outlet, "test command cannot release a physical cable")

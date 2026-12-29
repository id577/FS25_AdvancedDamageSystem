-- Pressure starvation, oil-film effects, strict acoustic/risk thresholds, and
-- the runtime state carried to clients through the existing breakdown stream.
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

AdvancedDamageSystem = {}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehiclePerformance.lua")
dofile("scripts/core/ADS_Consumables.lua")

ADS_Components = {hasComponentSystem = function(_, id) return id == "engine" end}

local M = ADS_VehiclePerformance
local pressureState, lubricationState = "LOW_ENGINE_OIL_PRESSURE", "LOW_ENGINE_LUBRICATION"
local seizure, knock, burn = "ENGINE_SEIZURE_CHANCE", "ENGINE_KNOCKING_NOISE_EFFECT", "MOTOR_OIL_CONSUMPTION_MODIFIER"
local oilStates = {}
for _, entry in ipairs(M.RUNTIME_STATE_DEFINITIONS) do
    if entry.id == pressureState or entry.id == lubricationState then
        oilStates[#oilStates + 1] = entry
    end
end
M.RUNTIME_STATE_DEFINITIONS = oilStates

local function makeVehicle(isServer)
    local spec = {
        adsDirtyFlag_breakdowns = 8,
        consumables = { motorOil = {level = 1, quality = 1} },
        engineLubricationLevel = 1,
        dynamicMotorLoad = 1,
    }
    local vehicle = {
        isServer = isServer,
        running = true,
        dirty = 0,
        reconciled = 0,
        spec_AdvancedDamageSystem = spec,
        addBreakdown = M.addBreakdown,
        setBreakdownProgress = M.setBreakdownProgress,
        removeBreakdown = M.removeBreakdown,
        getActiveBreakdowns = M.getActiveBreakdowns,
        hasBreakdown = M.hasBreakdown,
        getIsADSExcluded = function() return false end,
        getIsMotorStarted = function(self) return self.running end,
        reconcileEffectLifecycle = function(self) self.reconciled = self.reconciled + 1 end,
        raiseDirtyFlags = function(self, mask)
            assert(mask == self.spec_AdvancedDamageSystem.adsDirtyFlag_breakdowns)
            self.dirty = self.dirty + 1
        end,
    }
    M.initializeState(vehicle)
    return vehicle, spec
end

local function near(actual, expected, message)
    local tolerance = 1e-8 * math.max(1, math.abs(expected))
    assert(actual ~= nil and math.abs(actual - expected) <= tolerance,
        string.format("%s: expected %.12g, got %s", message, expected, tostring(actual)))
end

local vehicle, spec = makeVehicle(true)
local function syncPressure(ratio, ready)
    spec.engineOilPressureSampled = true
    spec.engineOilPressureFactor = math.min(ratio, 1)
    spec.engineOilPressureRatio = ready ~= false and ratio or nil
    M.syncRuntimeStates(vehicle, 100)
end

local function value(id)
    local effect = M.resolveEffect(vehicle, id)
    return effect and effect.value
end

-- Cold pressure, the lamp and the seizure roll all use one sample.
do
    local unit, state = makeVehicle(true)
    local motor = {minRpm = 800, maxRpm = 2200, lastMotorRpm = 2200}
    function unit:getMotor() return motor end
    state.engineTemperature = 0
    local function step(level)
        state.consumables.motorOil.level = level
        ADS_Consumables.updateEngineOilPressure(unit, 100)
        M.syncRuntimeStates(unit, 100)
        return M.getOilPressureWarning(state)
    end
    local low, critical = step(0.25)
    assert(low and critical and M.resolveEffect(unit, knock), "severe cold underfill causes flashing and knock")
    local mean = M.resolveEffect(unit, seizure).value
    near(1 - math.exp(-1 / mean), 0.0078283813, "cold seizure probability per minute at full load")
    low, critical = step(0.4)
    assert(low and not critical and not M.resolveEffect(unit, seizure), "moderate deficit gives steady red")
    assert(not step(0.8), "covering the pickup clears the warning")
end

-- Pump damage can only affect the engine through the pressure sample.
do
    local pump = "ENGINE_OIL_PUMP_FAILURE"
    local unit, state = makeVehicle(true)
    local motor = {minRpm = 800, maxRpm = 2200, lastMotorRpm = 2200}
    function unit:getMotor() return motor end
    state.engineTemperature = 90
    state.activeBreakdowns[pump] = {componentId = "engineOilPump", breakdownProgress = 0.3}
    local function step()
        ADS_Consumables.updateEngineOilPressure(unit, 100)
        M.syncRuntimeStates(unit, 100)
    end
    local function effect(id) return M.resolveEffect(unit, id) end
    step()
    assert(state.engineOilPressureBar > 2.5 and not effect(knock) and not effect("ENGINE_MAX_HEAT_MODIFIER")
        and not effect("ENGINE_HEAT_MODIFIER"), "adequate pressure causes no knock or extra heat")
    unit:setBreakdownProgress(pump, 1)
    assert(not effect("ENGINE_FAILURE") and not effect("ENGINE_MAX_HEAT_MODIFIER") and not effect(knock),
        "a failed pump has no direct stop, heat or knock effect")
    step()
    near(state.engineOilPressureBar, 0, "total delivery loss")
    assert(effect(seizure) and effect(knock) and effect("ENGINE_HEAT_MODIFIER") and not effect("ENGINE_FAILURE"),
        "zero pressure triggers starvation and poor lubrication without forcing a seizure")
    unit:removeBreakdown(pump)
    step()
    near(state.engineOilPressureBar, 3.5, "repair restores pressure")
    assert(not effect(seizure) and not effect(knock), "pressure recovery immediately ends starvation")
end

syncPressure(0, false)
assert(not vehicle:hasBreakdown(pressureState) and value(seizure) == nil,
    "a pressure reading during startup cannot activate starvation or seizure")

spec.engineLubricationLevel = 0.15
syncPressure(1.4)
near(value("ENGINE_HEAT_MODIFIER"), 0.49, "poor oil gives continuous squared extra heat")
near(value("ENGINE_TORQUE_MODIFIER"), -0.049, "poor oil gives continuous squared torque loss")
near(value("FUEL_CONSUMPTION_MODIFIER"), 0.0784, "poor oil gives continuous squared fuel penalty")
assert(value(burn) == nil and value(seizure) == nil and value(knock) == nil,
    "poor film strength alone cannot trigger the starvation effects")

syncPressure(0.8)
near(value(burn), 0.02, "oil burn follows squared pressure deficit")
assert(value(knock) == nil and value(seizure) == nil)
local dirty = vehicle.dirty
local revision = spec.effectRevision
syncPressure(0.8)
assert(vehicle.dirty == dirty and spec.effectRevision == revision, "unchanged pressure costs no effect revision or packet")

syncPressure(0.6)
assert(value(knock) == nil, "knock starts strictly below 60% pressure")
dirty = vehicle.dirty
local reconciled = vehicle.reconciled
syncPressure(0.6 - 0.0000001)
assert(value(knock) >= 0.10)
assert(vehicle.dirty == dirty + 1 and vehicle.reconciled == reconciled + 1,
    "crossing the knock threshold updates immediately despite matching progress buckets")

syncPressure(0.5)
assert(value(knock) ~= nil and value(seizure) == nil, "seizure risk starts strictly below half pressure")
syncPressure(0.5 - 0.0000001)
assert(value(seizure) > 120, "small pressure deficits below the threshold produce rare incidents")

local replica = makeVehicle(false)
streamWriteString = function(stream, payload) stream.value = payload end
streamReadString = function(stream) return stream.value end
local stream = {}
M.writeStream(vehicle, stream)
local changed, lifecycle = M.readStream(replica, stream)
assert(changed and lifecycle and M.resolveEffect(replica, seizure) ~= nil,
    "late joins preserve which side of the seizure threshold the server measured")

-- A joining client has no gauge sample yet. Follow the same server fault
-- on subsequent packets, including tiny deficits stored as zero progress.
do
    local client = replica.spec_AdvancedDamageSystem
    local function warning(low, critical)
        local a, b = M.getOilPressureWarning(client)
        assert(a == low and b == critical, "oil warning must match the replicated pressure stage")
        local hostLow, hostCritical = M.getOilPressureWarning(spec)
        assert(a == hostLow and b == hostCritical, "host and client disagree on the oil warning")
    end
    warning(true, true)
    streamWriteBool = function(packet, flag) packet.present = flag; return flag end
    streamReadBool = function(packet) return packet.present end
    bitAND = function(a, b) return a == b and a or 0 end
    local function transfer(ratio, low, critical)
        local before = vehicle.dirty
        syncPressure(ratio)
        assert(vehicle.dirty > before, "pressure stage change requests an update")
        M.writeUpdateStream(vehicle, stream, spec.adsDirtyFlag_breakdowns)
        assert(M.readUpdateStream(replica, stream))
        warning(low, critical)
    end
    client.engineOilPressureSampled, client.engineOilPressureFactor = true, 0.4975
    transfer(0.5, true, false)
    transfer(1, false, false)
    client.engineOilPressureFactor = 1
    transfer(0.99999, true, false)
    near(client.activeBreakdowns[pressureState].breakdownProgress, 0, "tiny deficit rounds to zero")
    transfer(0.5 - 0.0000001, true, true)
    transfer(1, false, false)
end

syncPressure(0.2)
local pressureRate = 0.27 * (1 - 2 * 0.2) ^ 2.5
near(value(seizure), 1 / pressureRate, "full-load pressure-based mean")
revision = spec.effectRevision
spec.dynamicMotorLoad = 0
near(value(seizure), 1 / (pressureRate * 0.25), "changing only load recalculates the mean")
spec.dynamicMotorLoad = 1.15
near(value(seizure), 1 / (pressureRate * (0.25 + 0.75 * 1.15)), "risk includes overload through 115 percent")
assert(spec.effectRevision == revision, "load affects only the existing seizure calculation")
spec.debugEffects[seizure] = {value = 1}
M.invalidateResolvedEffects(vehicle)
near(value(seizure), 1, "other contributors still use the minimum mean")
spec.debugEffects[seizure] = nil
M.invalidateResolvedEffects(vehicle)

local save = {}
local xml = {
    setValue = function(_, key, stored) save[key] = stored end,
    getValue = function(_, key, default) return save[key] or default end,
}
M.saveState(vehicle, xml, "vehicle")
assert(not save["vehicle#breakdowns"]:find(pressureState, 1, true))
local loaded = makeVehicle(true)
save["vehicle#breakdowns"] = stream.value
M.loadState(loaded, xml, "vehicle")
assert(not loaded:hasBreakdown(pressureState), "startup does not inherit starvation from a save")

syncPressure(0)
spec.dynamicMotorLoad = 1
local handler = M.EffectRegistry[seizure].handler
handler.apply(vehicle, nil, handler)
local roll = spec.activeFunctions[seizure]
local originalAdd, originalRandom = vehicle.addBreakdown, math.random
local seizures = 0
vehicle.addBreakdown = function(_, id)
    assert(id == "ENGINE_SEIZURE")
    seizures = seizures + 1
end
math.random = function() return 0.25 end
roll(vehicle, 60000)
assert(seizures == 0, "one minute at zero pressure has probability 1-exp(-0.27), below 25%")
math.random = function() return 0.23 end
roll(vehicle, 60000)
assert(seizures == 1, "the same probability is above 23%")
vehicle.running = false
roll(vehicle, 60000)
assert(seizures == 1, "a stopped engine cannot seize")
vehicle.running = true
syncPressure(1)
math.random = function() error("recovery must immediately stop seizure rolls") end
roll(vehicle, 60000)
assert(not vehicle:hasBreakdown(pressureState) and value(burn) == nil and value(knock) == nil)
vehicle.addBreakdown, math.random = originalAdd, originalRandom

syncPressure(0.9997)
assert(vehicle:hasBreakdown(pressureState), "a small positive deficit remains active")
local unchanged = spec.effectRevision
syncPressure(0.9997)
assert(spec.effectRevision == unchanged, "a tiny deficit does not oscillate around the default release threshold")

local overwritten = {}
SpecializationUtil = {
    registerOverwrittenFunction = function(_, name, method) overwritten[name] = method end,
}
M.registerOverwrittenFunctions({})
MotorState = {OFF = 0, ON = 1, STARTING = 2}
vehicle.motorState = MotorState.ON
vehicle.getMotorState = function(self) return self.motorState end
syncPressure(0.2)
overwritten.setMotorState(vehicle, function(self, state)
    self.motorState = state
    self.running = false
end, MotorState.OFF)
assert(spec.engineOilPressureSampled == false and spec.engineOilPressureRatio == nil,
    "shutdown clears the pressure sample before the next update")
assert(not vehicle:hasBreakdown(pressureState) and value(seizure) == nil,
    "shutdown removes starvation before the vehicle sleeps")

M.removeBreakdown(vehicle, lubricationState)
local function oilLampAt(level)
    spec.consumables.motorOil.level = level
    M.recalculateAndApplyIndicators(vehicle)
    local indicator = spec.activeIndicators.oil
    return indicator and indicator.color
end
assert(oilLampAt(0.6901) == nil)
assert(oilLampAt(0.69) == M.COLORS.WARNING)
assert(oilLampAt(0.3501) == M.COLORS.WARNING)
assert(oilLampAt(0.35) == M.COLORS.CRITICAL, "motor oil level flags are independent of mechanical deficit states")
assert(oilLampAt(0.90) == nil, "topping up clears the level flag immediately")

print("ADS_OilPressureEffectsTest passed")

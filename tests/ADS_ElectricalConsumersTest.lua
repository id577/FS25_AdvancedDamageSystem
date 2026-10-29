-- Consumer voltage must reach every undervoltage state; a missing registry
-- used to disable all seven states while only CAB produced a validation error.
local assertions = 0
local function equal(actual, expected, message)
    assertions = assertions + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function near(actual, expected, message)
    assertions = assertions + 1
    assert(math.abs(actual - expected) < 1e-9,
        message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
g_modsDirectory = "C:/Mods/"
g_baseDirectory = "C:/Game/"
g_currentMission = {time = 10000, missionInfo = {timeScale = 1}, environment = {weather = {forecast = {
    getCurrentWeather = function() return {temperature = 20} end
}}}}
g_sleepManager = {isSleeping = false}
FillType = {ELECTRICCHARGE = 777}
VehicleMotor = {TRANSMISSION_TYPE = {POWERSHIFT = 1}}
AttacherJoints = {JOINTTYPE_IMPLEMENT = 1}
Logging = {warning = function() end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")
local P, E = ADS_VehiclePerformance, ADS_Electrical
local consumers = ADS_Config.ELECTRICAL.CONSUMERS
equal(P.validateRegistries(), true, "complete production registries validate")

local function makeVehicle(started)
    local vehicle = {isServer = true, started = started == true,
        spec_AdvancedDamageSystem = {
            components = {}, year = 2025,
            consumables = {battery = {installed = true, health = 1, tier = "ORIGINAL"}}
        },
        spec_lights = {maxLightStateMask = 7},
        getIsADSExcluded = function() return false end,
        getIsMotorStarted = function(self) return self.started end,
        getMotorState = function(self) return self.started and 4 or 1 end,
        getMotorRpmPercentage = function() return 1 end,
        getLightsTypesMask = function() return 7 end,
        getActiveBreakdowns = P.getActiveBreakdowns,
        getMotor = function() return nil end,
        raiseDirtyFlags = function() end
    }
    E.initializeState(vehicle)
    P.initializeState(vehicle)
    return vehicle
end

local vehicle = makeVehicle(true)
local spec = vehicle.spec_AdvancedDamageSystem
spec.engineRunningSinceMs = 0
spec.electricalConsumers = {}
local count = 0
for id, condition in pairs(P.ConditionRegistry) do
    local consumerId = condition.electricalConsumerId
    if consumerId ~= nil then
        count = count + 1
        local config = assert(consumers[consumerId], consumerId .. " is configured")
        local state = {voltageV = 14}
        spec.electricalConsumers[consumerId] = state
        vehicle.started = consumerId ~= "STARTER"
        near(condition.state.calculateProgress(vehicle), 0, id .. " stays healthy at charging voltage")
        state.voltageV = (config.degradeV + config.failV) / 2
        near(condition.state.calculateProgress(vehicle), 0.5, id .. " degrades on its terminal voltage")
        equal(condition.state.checkDeactivate(vehicle), false, id .. " stays active below recovery")
        state.voltageV = 0
        near(condition.state.calculateProgress(vehicle), 1, id .. " fails without supply")
        state.voltageV = (config.degradeV + config.recoverV) / 2
        near(condition.state.calculateProgress(vehicle), 0, id .. " penalty fades before clearing")
        equal(condition.state.checkDeactivate(vehicle), false, id .. " retains recovery hysteresis")
        state.voltageV = config.recoverV
        equal(condition.state.checkDeactivate(vehicle), true, id .. " clears at recovery voltage")
    end
end
equal(count, 7, "all seven consumer states are exercised")

-- Cranking must suppress other consumers, while the starter remains effective.
vehicle.started = false
spec.isCranking = true
for id, condition in pairs(P.ConditionRegistry) do
    if condition.electricalConsumerId ~= nil then
        spec.electricalConsumers[condition.electricalConsumerId].voltageV = 0
        near(condition.state.calculateProgress(vehicle), id == "STARTER_UNDERVOLTAGE" and 1 or 0,
            id .. " respects the crank gate")
    end
end
spec.electricalConsumers.STARTER.voltageV = 14
equal(P.ConditionRegistry.STARTER_UNDERVOLTAGE.state.checkDeactivate(vehicle), false,
    "starter recovery cannot abort an ongoing crank")
spec.isCranking = false
vehicle.started = true
spec.engineRunningSinceMs = g_currentMission.time
near(P.ConditionRegistry.ECU_UNDERVOLTAGE.state.calculateProgress(vehicle), 0,
    "running consumer waits for post-start recovery")
g_currentMission.time = g_currentMission.time + ADS_Config.ELECTRICAL.START_GATE_MS
near(P.ConditionRegistry.ECU_UNDERVOLTAGE.state.calculateProgress(vehicle), 1,
    "running consumer reacts after the start gate")

-- Solve the real battery model: circuits observe existing loads, not extra loads.
math.random = function() return 0.5 end
vehicle = makeVehicle(true)
spec = vehicle.spec_AdvancedDamageSystem
E.updateBatteryChargingModel(vehicle, 250)
near(spec.iLoads, 18 + 20 + 12 + 1, "consumer registry does not duplicate current budgets")
for consumerId, config in pairs(consumers) do
    local state = assert(E.getConsumerState(vehicle, consumerId), consumerId .. " receives supply state")
    if config.prospective == "crank" then
        near(state.circuitDropV, 0.5, "starter circuit anticipates the 250 A crank")
    else
        near(state.voltageV, spec.systemVoltageV - state.servedA * config.circuitOhm,
            consumerId .. " sees its circuit voltage drop")
    end
end
near(spec.electricalConsumers.STARTER.demandA, 0, "idle starter draws no current")
equal(spec.electricalConsumers.STARTER.isProspective, true, "starter estimates prospective crank voltage")
assert(E.getConsumerVoltage(vehicle, "STARTER") < spec.systemVoltageV,
    "starter estimates load sag before the crank begins")
spec.activeBreakdowns.CAB_CLIMATE_UNDERVOLTAGE = {breakdownProgress = 1}
P.invalidateResolvedEffects(vehicle)
E.updateBatteryChargingModel(vehicle, 250)
near(spec.loadComponentsA.cab, 0, "failed cab consumer sheds its current")
near(spec.iLoads, 18 + 20 + 1, "cab shedding preserves other consumer loads")
spec.activeBreakdowns.CAB_CLIMATE_UNDERVOLTAGE = nil
P.invalidateResolvedEffects(vehicle)
E.updateBatteryChargingModel(vehicle, 250)
near(spec.loadComponentsA.cab, 12, "cab load returns after undervoltage clears")

-- Screenshot regression: charge 88.5%, health 61.1%, resting voltage 12.6 V.
-- Starter limits are on the crank-voltage scale: a warm, worn original battery
-- still cranks normally, a worse one starts slowly without a voltage warning.
local function parkedStarterVehicle(health, tier)
    local parked = makeVehicle(false)
    local parkedSpec = parked.spec_AdvancedDamageSystem
    parked.getLightsTypesMask = function() return 0 end
    parkedSpec.batterySoc, parkedSpec.batteryTempC = 0.885, 20
    parkedSpec.consumables.battery.health = health
    parkedSpec.consumables.battery.tier = tier
    for _ = 1, 40 do
        g_currentMission.time = g_currentMission.time + 250
        E.updateBatteryChargingModel(parked, 250)
    end
    return parked, parkedSpec
end
local starterState = P.ConditionRegistry.STARTER_UNDERVOLTAGE.state
vehicle, spec = parkedStarterVehicle(0.611, "ORIGINAL")
assert(spec.batteryTerminalVoltageV > 12.6 and spec.batterySoc > 0.88, "battery remains charged")
near(spec.crankSourceRintOhm, 0.00889, "battery health still affects resistance as before")
near(starterState.calculateProgress(vehicle), 0, "worn original battery still cranks normally when warm")

vehicle, spec = parkedStarterVehicle(1.0, "ORIGINAL")
equal(starterState.checkDeactivate(vehicle), true, "a sound battery clears the starter prediction")

vehicle, spec = parkedStarterVehicle(0.5, "LIZARD")
local starterProgress = starterState.calculateProgress(vehicle)
assert(starterProgress > 0.1 and starterProgress < 0.5, "worn budget battery predicts a slow crank")
equal(starterState.checkDeactivate(vehicle), false, "slow-crank prediction persists while parked")
spec.activeBreakdowns.STARTER_UNDERVOLTAGE = {breakdownProgress = starterProgress}
P.invalidateResolvedEffects(vehicle)
local starterEffect = assert(P.resolveEffect(vehicle, "ENGINE_HARD_START_MODIFIER"))
assert(starterEffect.value > 0, "existing hard-start mechanics remain active")
equal(starterEffect.metadata.message, nil, "prediction carries no HUD or side voltage warning")
for _, indicator in ipairs(P.ConditionRegistry.STARTER_UNDERVOLTAGE.indicators) do
    assert(indicator.startProgress >= 0.5, "battery lamp waits for possible engagement failure")
end

-- References without targeted effects (ECU, etc.) must also fail validation.
local function validate()
    P._registryValidationCompleted = false
    local messages = {}
    local nativePrint = print
    print = function(message) table.insert(messages, tostring(message)) end
    local valid = P.validateRegistries()
    print = nativePrint
    return valid, table.concat(messages, "\n")
end
for _, consumerId in ipairs({"LIGHTS", "CAB", "ECU", "FUEL_SOLENOID", "TCU", "VALVES", "STARTER"}) do
    local config = consumers[consumerId]
    consumers[consumerId] = nil
    local valid, messages = validate()
    equal(valid, false, consumerId .. " cannot be omitted silently")
    assert(messages:find("unknown electrical consumer '" .. consumerId .. "'", 1, true),
        "validation identifies missing " .. consumerId)
    consumers[consumerId] = config
end
local original = consumers.CAB
for _, invalid in ipairs({false, {}, {failV = 12, degradeV = 11, recoverV = 12, circuitOhm = 0},
    {failV = 9, degradeV = 11, recoverV = 10, circuitOhm = 0},
    {failV = 9, degradeV = 11, recoverV = 12, circuitOhm = -1},
    {failV = 9, degradeV = math.huge, recoverV = 12, circuitOhm = 0},
    {failV = 0/0, degradeV = 11, recoverV = 12, circuitOhm = 0}}) do
    consumers.CAB = invalid
    equal(validate(), false, "malformed consumer settings are rejected")
end
consumers.CAB = original
equal(validate(), true, "restored production configuration validates")
print("ADS electrical consumer tests passed: " .. assertions .. " assertions")

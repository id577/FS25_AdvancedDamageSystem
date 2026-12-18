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
g_i18n = {getText = function(_, key) return key end}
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
-- Use the live runtime loop so delayed activation, release and the effect
-- cache are exercised in addition to the pre-start voltage curve.
do
    local tractor = makeVehicle(false)
    local state = tractor.spec_AdvancedDamageSystem
    tractor.addBreakdown, tractor.removeBreakdown = P.addBreakdown, P.removeBreakdown
    tractor.setBreakdownProgress = P.setBreakdownProgress
    tractor.getLightsTypesMask = function() return 0 end
    local all = P.RUNTIME_STATE_DEFINITIONS
    P.RUNTIME_STATE_DEFINITIONS = {}
    for _, entry in ipairs(all) do
        if entry.state.beforeCrank then table.insert(P.RUNTIME_STATE_DEFINITIONS, entry) end
    end
    equal(#P.RUNTIME_STATE_DEFINITIONS, 3, "cold and both voltage states registered")
    local id = "ENGINE_HARD_START_MODIFIER"
    local function step(dt)
        P.syncRuntimeStates(tractor, dt or 100)
        local effect = P.resolveEffect(tractor, id)
        return effect and effect.value
    end
    state.electricalLabOverrides = {freezeCharge = 1, batteryTempC = 20}
    state.batterySoc = 0.35
    E.updateBatteryChargingModel(tractor, 250)
    equal(step(), nil, "35 percent is above 12 V")
    state.batterySoc = 0.34
    E.updateBatteryChargingModel(tractor, 250)
    near(step(), 0.5, "34 percent independently causes hard starting on a healthy warm battery")
    equal(P.resolveEffect(tractor, "STARTER_ENGAGEMENT_FAILURE_EFFECT"), nil, "low charge alone cannot fail engagement")
    state.crankSourceOcvV = 12
    equal(step(), nil, "12 V clears the charge delay")
    state.crankSourceOcvV = 11.9
    near(step(), 1.05, "discharged source contributes before cranking")
    state.electricalConsumers.STARTER.voltageV = 7.5
    near(step(1500), 6, "stronger predicted drop replaces charge delay")
    local runtime = {status = "CRANKING"}
    state.effectRuntime[id] = runtime
    state.crankSourceOcvV = 12.7
    state.electricalConsumers.STARTER.voltageV = 11
    near(step(2500), 6, "cranking snapshot survives voltage recovery")
    runtime.status = "PASSED"
    near(step(500), 6, "catch interval keeps the effect alive")
    runtime.status = "IDLE"
    tractor.started, state.isCranking = true, true
    equal(step(), nil, "running clears both causes even before the crank flag refreshes")
    state.crankSourceOcvV = 11.8
    equal(step(), nil, "low charge cannot reactivate on a running engine")
    tractor.started, state.isCranking = false, false
    near(step(), 2.975, "stopping reassesses the current source")
    state.crankSourceOcvV = 12.7
    state.electricalConsumers.STARTER.voltageV = 7.5
    equal(step(1400), nil, "jump assistance removes the charge penalty")
    tractor.started = true
    equal(step(), nil, "running clears a pending loaded voltage timer")
    tractor.started = false
    equal(step(), nil, "rapid restart waits for a new assessment")
    state.isCranking = true
    state.crankSourceOcvV = 11.7
    equal(step(2000), nil, "native crank cannot add a voltage penalty")
    state.isCranking = false
    near(step(), 6, "cancelled attempt rechecks before retry")
    state.batteryTerminalsDisconnected = true
    equal(step(), nil, "isolated battery clears stale voltage")
    state.batteryTerminalsDisconnected = false
    state.crankSourceOcvV = 12.7
    state.electricalConsumers.STARTER.voltageV = 11
    state.vehicleProfile = {featureValues = {["engine.fuelType"] = "diesel"}}
    state.rawEngineTemperature = -99
    equal(step(), nil, "uninitialized temperature cannot force manual cranking")
    state.rawEngineTemperature = 4.99
    near(step(), 0, "cold marker activates just below five degrees without adding another cause")
    runtime.status = "CRANKING"
    state.rawEngineTemperature = 5
    near(step(), 0, "warming cannot remove a live crank")
    runtime.status = "IDLE"
    equal(step(), nil, "cancelled warm retry needs no manual crank")
    state.rawEngineTemperature = -15
    state.crankSourceOcvV = 11.9
    near(step(), 1.05, "cold marker preserves the battery contribution")
    tractor.started = true
    equal(step(), nil, "running clears cold and battery causes together")
    P.RUNTIME_STATE_DEFINITIONS = all
end

-- Resolve wear, faults and predicted voltage through the production registry.
do
    local tractor = makeVehicle(false)
    local state = tractor.spec_AdvancedDamageSystem
    local id = "ENGINE_HARD_START_MODIFIER"
    local function resolve()
        return P.resolveEffect(tractor, id, true)
    end
    for part, remaining in pairs({starterMotor = 0.15, highPressureFuelPump = 0.15, injectorSet = 0.10}) do
        state.components = {[part] = {resource = remaining + 0.001}}
        equal(resolve(), nil, part .. " below wear threshold")
        state.components[part].resource = remaining
        near(resolve().value, 0.5, part .. " starts at half a second")
    end
    state.components = {starterMotor = {resource = 0.251}}
    equal(P.resolveEffect(tractor, "STARTER_CURRENT_DRAW_MODIFIER", true), nil, "normal starter current")
    state.components.starterMotor.resource = 0.25
    near(P.resolveEffect(tractor, "STARTER_CURRENT_DRAW_MODIFIER", true).value, 0.05, "current rises before hard start")
    state.components.starterMotor.resource = 0
    near(resolve().value, 3, "fully worn starter")
    state.activeBreakdowns.STARTER_MOTOR_FAILURE = {breakdownProgress = 0, componentId = "starterMotor"}
    near(resolve().value, 4, "starter fault supersedes wear")
    near(P.previewComponentEffects(tractor, "starterMotor", 0, {STARTER_MOTOR_FAILURE = 0})[id].value,
        4, "lab preview groups wear and failure too")
    state.activeBreakdowns.STARTER_UNDERVOLTAGE = {breakdownProgress = 1}
    near(resolve().value, 7, "six seconds of undervoltage plus one quarter of four")
    state.components.highPressureFuelPump = {resource = 0}
    state.activeBreakdowns.HIGH_PRESSURE_FUEL_PUMP_FAILURE = {breakdownProgress = 0}
    near(resolve().value, 7.5, "pump wear and fault counted once even without saved component ID")
    state.activeBreakdowns.ENGINE_WIRING_HARNESS_FAILURE = {breakdownProgress = 0}
    state.activeBreakdowns.INJECTOR_SET_FAILURE = {breakdownProgress = 0.4}
    state.activeBreakdowns.FUEL_LINE_AIR_LEAK = {breakdownProgress = 1}
    near(resolve().value, 9, "secondary contribution capped at half the dominant cause")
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

vehicle = makeVehicle(true)
spec = vehicle.spec_AdvancedDamageSystem
spec.activeBreakdowns.ECU_UNDERVOLTAGE = {breakdownProgress = 1}
P.recalculateAndApplyIndicators(vehicle)
equal(spec.activeIndicators.battery.color, P.COLORS.CRITICAL, "undervoltage still lights the battery lamp")
equal(spec.activeIndicators.battery.breakdownSoundSeverity, nil, "undervoltage contributes no sound severity")
spec.activeBreakdowns.ALTERNATOR_FAILURE = {breakdownProgress = 0.5}
P.recalculateAndApplyIndicators(vehicle)
equal(spec.activeIndicators.battery.breakdownSoundSeverity, P.COLOR_PRIORITY[P.COLORS.WARNING],
    "undervoltage does not increase alternator warning sound severity")
spec.activeBreakdowns.ENGINE_WIRING_HARNESS_FAILURE = {breakdownProgress = 0.5}
P.recalculateAndApplyIndicators(vehicle)
equal(spec.activeIndicators.battery.breakdownSoundSeverity, P.COLOR_PRIORITY[P.COLORS.WARNING],
    "moderate wiring failure keeps the warning sound severity")
spec.activeBreakdowns.ENGINE_WIRING_HARNESS_FAILURE.breakdownProgress = 0.75
P.recalculateAndApplyIndicators(vehicle)
equal(spec.activeIndicators.battery.breakdownSoundSeverity, P.COLOR_PRIORITY[P.COLORS.CRITICAL],
    "critical wiring failure increases battery warning sound severity")

-- Parked battery isolation must survive saves and both electrical streams.
dofile("scripts/core/ADS_ServicePoints.lua")
dofile("scripts/core/ADS_Audio.lua")
dofile("gui/hud/ADS_ServicePointHud.lua")
vehicle, spec = parkedStarterVehicle(1, "ORIGINAL")
vehicle.getOwnerFarmId = function() return 1 end
vehicle.getLastSpeed = function() return 0 end
vehicle.rootNode = 1
spec.adsDirtyFlag_electrical = 4
local dirtyCount = 0
vehicle.raiseDirtyFlags = function(_, flag)
    equal(flag, spec.adsDirtyFlag_electrical, "electrical dirty flag")
    dirtyCount = dirtyCount + 1
end
local player = {
    farmId = 1, rootNode = 2,
    getIsInVehicle = function() return false end,
    getIsHoldingHandTool = function() return false end,
    getAreHandsHoldingObject = function() return false end
}
local getDistanceToVehicleBounds = ADS_Utils.getDistanceToVehicleBounds
local hasComponentSystem = ADS_Components.hasComponentSystem
local hasServicePartner = ADS_Workshop.hasServicePartner
local flushInactiveSimulation = AdvancedDamageSystem.flushInactiveSimulation
getWorldTranslation = function() return 0, 0, 0 end
local distance = 1
ADS_Utils.getDistanceToVehicleBounds = function() return distance end
ADS_Components.hasComponentSystem = function(_, systemId) return systemId == "electrical" end
ADS_Workshop.hasServicePartner = function() return false end
local previousStates = {}
AdvancedDamageSystem.flushInactiveSimulation = function(target)
    previousStates[#previousStates + 1] = E.areBatteryTerminalsDisconnected(target)
end

equal(E.hasBatteryTerminals(vehicle), true, "installed battery appears in the setup menu")
equal(ADS_ServicePointHud.getSetupWheelOptions(vehicle)[2].label, "ads_battery_terminals_disconnect",
    "connected terminals offer the disconnect action")
local connectedSubLabel, connectedSubColor = ADS_ServicePointHud.getSetupWheelSubLabel(
    vehicle, ADS_ServicePointHud.getSetupWheelOptions(vehicle)[2], {})
equal(connectedSubLabel, "ads_battery_terminals_status_connected",
    "connected terminals report green connection status")
assert(connectedSubColor ~= nil and connectedSubColor[2] > connectedSubColor[1],
    "connected status subtitle uses green color")
local blockedSubLabel, blockedSubColor = ADS_ServicePointHud.getSetupWheelSubLabel(
    vehicle, ADS_ServicePointHud.getSetupWheelOptions(vehicle)[2], {blockKey = "ads_battery_terminals_remove_external_power"})
equal(blockedSubLabel, "ads_battery_terminals_remove_external_power",
    "block warning takes priority over terminal state subtitle")
equal(blockedSubColor, nil, "block warning keeps default orange warning color")
local intervalSubLabel, intervalSubColor = ADS_ServicePointHud.getSetupWheelSubLabel(
    vehicle, ADS_ServicePointHud.getSetupWheelOptions(vehicle)[1], {})
equal(intervalSubLabel, nil, "other setup options have no status subtitle")
equal(intervalSubColor, nil, "other setup options have no subtitle color")
spec.consumables.battery.installed = false
equal(E.hasBatteryTerminals(vehicle), false, "removed battery has no terminal action")
equal(#ADS_ServicePointHud.getSetupWheelOptions(vehicle), 2,
    "removed battery leaves the service interval and fan settings actions")
spec.consumables.battery.installed = true
vehicle.started = true
equal(E.setBatteryTerminalsServer(vehicle, player, true), false, "running engine prevents disconnection")
vehicle.started = false
spec.isCranking = true
equal(E.setBatteryTerminalsServer(vehicle, player, true), false, "cranking prevents disconnection")
spec.isCranking = false
player.farmId = 2
equal(E.setBatteryTerminalsServer(vehicle, player, true), false, "server validates farm access")
player.farmId = 1
distance = ADS_Config.SERVICE_POINTS.INSPECTION_USE_DISTANCE + 1
equal(E.setBatteryTerminalsServer(vehicle, player, true), false, "server checks player reach")
distance = 1
spec.externalPowerConnection = {}
equal(E.getBatteryTerminalsBlockKey(vehicle, player), "ads_battery_terminals_remove_external_power",
    "external power must be removed first")
spec.externalPowerConnection = nil

Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
dofile("scripts/events/ADS_BatteryTerminalsEvent.lua")
local terminalEvent = ADS_BatteryTerminalsEvent
local sounded, broadcast = {}, {}
local audioVehicle = vehicle
local play = ADS_Audio.play
ADS_Audio.play = function(target, id)
    equal(target, audioVehicle, "terminal sound belongs to the vehicle")
    sounded[#sounded + 1] = id
end
g_localPlayer = player
g_server = {broadcastEvent = function(_, event, sendLocal, _, target)
    equal(sendLocal, false, "host audio is played only once")
    equal(target, vehicle, "broadcast uses vehicle scope")
    broadcast[#broadcast + 1] = event
end}
vehicle.isClient = true
local charge = spec.batteryChargeAh
local soc = spec.batterySoc
equal(terminalEvent.send(vehicle, true), true, "host can disconnect the terminals")
equal(ADS_ServicePointHud.getSetupWheelOptions(vehicle)[2].label, "ads_battery_terminals_connect",
    "disconnected terminals offer the reconnect action")
local disconnectedSubLabel, disconnectedSubColor = ADS_ServicePointHud.getSetupWheelSubLabel(
    vehicle, ADS_ServicePointHud.getSetupWheelOptions(vehicle)[2], {})
equal(disconnectedSubLabel, "ads_battery_terminals_status_disconnected",
    "disconnected terminals report orange disconnection status")
assert(disconnectedSubColor ~= nil and disconnectedSubColor[1] > disconnectedSubColor[2],
    "disconnected status subtitle uses orange color")
equal(terminalEvent.send(vehicle, true), false, "duplicate request has no effect")
equal(dirtyCount, 1, "first action synchronizes the electrical state")
equal(#broadcast, 1, "only successful changes send audio")
equal(sounded[1], "vehicle.batteryTerminals.disconnect", "disconnect uses the clamp release sound")
equal(previousStates[1], false, "elapsed parking is settled before disconnection")
near(spec.systemVoltageV, 0, "disconnect cuts vehicle power immediately")
for _, inactive in ipairs({false, true}) do
    g_currentMission.time = g_currentMission.time + 3600000
    E.updateBatteryChargingModel(vehicle, 3600000, inactive)
    near(spec.batteryChargeAh, charge, "isolated battery keeps its charge while parked")
    near(spec.batterySoc, soc, "isolated battery keeps its state of charge while parked")
    near(spec.debugData.battery.iNet, 0, "isolated battery has zero leakage current")
    near(spec.iLoads, 0, "parked vehicle draws no current with terminals disconnected")
    near(E.getConsumerVoltage(vehicle, "STARTER"), 0, "no power reaches the starter")
end
near(starterState.calculateProgress(vehicle), 0, "intentional isolation does not report a starter fault")
P.startMotor(vehicle, function() error("disconnected battery must block the starter") end)
equal(E.isValidPowerPair(vehicle, makeVehicle(false)), false, "disconnected battery cannot be jumped")
equal(E.isValidMobileChargerTarget(vehicle), false, "disconnected battery cannot be charged through vehicle cables")
local voltage, testedSoc = E.getBatteryTesterReadout(vehicle)
assert(voltage > 0, "battery tester still measures the battery itself")
near(testedSoc, soc, "battery tester reads actual charge")

local values = {}
local xml = {
    setValue = function(_, key, value) values[key] = value end,
    getValue = function(_, key, default)
        if values[key] == nil then return default end
        return values[key]
    end
}
local restored = makeVehicle(false)
E.saveState(vehicle, xml, "vehicle")
E.loadState(restored, xml, "vehicle")
equal(E.areBatteryTerminalsDisconnected(restored), true, "saved isolation survives reload")
near(restored.spec_AdvancedDamageSystem.systemVoltageV, 0, "reloaded isolation cuts bus voltage")
values["vehicle#batteryTerminalsDisconnected"] = nil
E.loadState(restored, xml, "vehicle")
equal(E.areBatteryTerminalsDisconnected(restored), false, "old saves default to connected terminals")

local function writer(kind)
    return function(stream, value)
        stream[#stream + 1] = {kind, value}
        return value
    end
end
local function reader(kind)
    return function(stream)
        local field = table.remove(stream, 1)
        equal(field[1], kind, "matching stream type")
        return field[2]
    end
end
streamWriteFloat32, streamReadFloat32 = writer("float"), reader("float")
streamWriteBool, streamReadBool = writer("bool"), reader("bool")
NetworkUtil = {writeNodeObject = writer("node"), readNodeObject = reader("node")}
bitAND = function(a, b) return a == b and a or 0 end
local stream = {}
E.writeStream(vehicle, stream)
E.readStream(restored, stream)
equal(#stream, 0, "initial electrical stream is fully read")
equal(E.areBatteryTerminalsDisconnected(restored), true, "joining client learns terminal state")
equal(#sounded, 1, "joining the session does not replay the terminal sound")

local clientConnection = {getIsServer = function() return false end}
g_currentMission.connectionsToPlayer = {[clientConnection] = player}
terminalEvent.new(vehicle, false):writeStream(stream)
terminalEvent.emptyNew():readStream(stream, clientConnection)
equal(#stream, 0, "terminal event is fully read")
equal(sounded[2], "vehicle.batteryTerminals.connect", "reconnect uses the clamp connection sound")
equal(previousStates[2], true, "elapsed parking is settled before reconnection")
equal(dirtyCount, 2, "reconnection also marks the state dirty")
E.writeUpdateStream(vehicle, stream, spec.adsDirtyFlag_electrical)
E.readUpdateStream(restored, stream)
equal(#stream, 0, "electrical update stream is fully read")
equal(E.areBatteryTerminalsDisconnected(restored), false, "connected client learns the new state")
restored.isServer, restored.isClient = false, true
audioVehicle = restored
terminalEvent.new(restored, broadcast[2].disconnected):writeStream(stream)
terminalEvent.emptyNew():readStream(stream, {getIsServer = function() return true end})
equal(sounded[3], "vehicle.batteryTerminals.connect", "remote client plays the server's connection sound")
equal(#broadcast, 2, "remote playback does not send another state change")
equal(E.isValidMobileChargerTarget(vehicle), true, "charging is available again")
g_currentMission.time = g_currentMission.time + 3600000
E.updateBatteryChargingModel(vehicle, 3600000, true)
assert(spec.batteryChargeAh < charge and spec.iLoads > 0, "reconnected battery resumes parked current draw")

ADS_Audio.play = play
ADS_Utils.getDistanceToVehicleBounds = getDistanceToVehicleBounds
ADS_Components.hasComponentSystem = hasComponentSystem
ADS_Workshop.hasServicePartner = hasServicePartner
AdvancedDamageSystem.flushInactiveSimulation = flushInactiveSimulation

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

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
            vehicleProfile = {electronicEngineControl = true, hasCabTerminal = true},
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

-- Public methods are available across mod environments on the power source.
do
    local random = math.random
    math.random = function() return 0.5 end
    local v, other = makeVehicle(false), makeVehicle(false)
    local state = v.spec_AdvancedDamageSystem
    v.getLightsTypesMask = function() return 0 end
    local saved = SpecializationUtil
    SpecializationUtil = {registerFunction = function(target, name, fn) target[name] = fn end}
    E.registerFunctions(v)
    SpecializationUtil = saved
    local pump, lamp = "ModA.pump", "ModB.lamp"
    v.isServer = false
    equal(v:adsSetElectricalConsumer(pump, 10), false, "client cannot set demand")
    equal(v:adsGetElectricalBusVoltage(), nil, "remote client cannot sample the server bus")
    v.isServer = true
    equal(v:adsSetElectricalConsumer(" ", 10), false, "blank id rejected")
    equal(v:adsSetElectricalConsumer(pump, 10), true, "add pump")
    equal(v:adsSetElectricalConsumer(lamp, 2), true, "independent lamp")
    equal(v:adsSetElectricalConsumer(pump, 10), true, "idempotent demand")
    for _, bad in ipairs({-1, math.huge, 0/0, "5", ADS_Config.ELECTRICAL.MAX_EXTERNAL_LOAD_A}) do
        equal(v:adsSetElectricalConsumer(pump, bad), false, "invalid or excessive combined demand")
    end
    equal(v:adsGetElectricalConsumerSupply(pump), nil, "no invented supply before solve")
    equal(E.getElectricalConsumerSupply(other, pump), nil, "ids local to power source")
    local initial = state.batterySoc
    v:updateBatteryChargingModel(1000)
    near(state.iLoads, 12, "additive key-off draw")
    equal(state.batterySoc < initial, true, "draw discharges parked battery")
    local volts, amps = v:adsGetElectricalConsumerSupply(pump)
    near(volts, E.toDisplayVoltage(v, state.systemVoltageV), "physical bus voltage")
    near(amps, 10, "pump only")
    v.started = true
    v:adsSetElectricalConsumer(pump, 20)
    other.getLightsTypesMask = v.getLightsTypesMask
    -- Keep automatic terminal switching out of the running-load comparison.
    state.vehicleProfile.hasCabTerminal = false
    other.spec_AdvancedDamageSystem.vehicleProfile.hasCabTerminal = false
    other.started = true
    E.updateBatteryChargingModel(other, 250)
    v:updateBatteryChargingModel(250)
    near(state.iLoads - other.spec_AdvancedDamageSystem.iLoads, 22, "running demand replaces prior value")
    v:adsSetElectricalConsumer(pump, 0)
    equal(v:adsGetElectricalConsumerSupply(pump), nil, "pump removed")
    v.started = false
    state.batteryTerminalsDisconnected = true
    v:updateBatteryChargingModel(250)
    volts, amps = v:adsGetElectricalConsumerSupply(lamp)
    near(volts, 0, "isolated bus")
    near(amps, 0, "no current without power")
    state.batteryTerminalsDisconnected = false
    state.adsUpdateSchedule = {lastUpdateTime = g_currentMission.time - 500}
    local before = state.batterySoc
    v:adsSetElectricalConsumer(lamp, 0)
    near(state.iLoads, 2, "switch settles previous load")
    equal(state.batterySoc < before, true, "final partial interval billed")
    equal(state.externalLoadA, nil, "last removal releases wake condition")
    local settled = state.batterySoc
    v:updateBatteryChargingModel(500)
    near(state.batterySoc, settled, "settled interval cannot be billed twice")
    local limited = makeVehicle(true)
    local motor = {maxRpm = 2000, getLastModulatedMotorRpm = function() return 2000 end}
    limited.getMotor = function() return motor end
    local limitState = limited.spec_AdvancedDamageSystem
    limitState.consumables.battery.installed = false
    local profile = limitState.vehicleProfile
    profile.catalogResolved, profile.catalogSources = true, {}
    profile.catalogValues = {["electrical.nominalVoltage"] = 24}
    local busV, nominal = v:adsGetElectricalBusVoltage()
    near(nominal, 12, "default nominal rating without a load")
    near(busV, state.systemVoltageV, "voltage probe needs no registered load")
    equal(state.externalElectricalLoads, nil, "probe does not create demand")
    E.setElectricalConsumer(limited, pump, 800)
    E.updateBatteryChargingModel(limited, 250)
    volts, amps = E.getElectricalConsumerSupply(limited, pump)
    near(volts, limitState.systemVoltageV * 2, "24 V bus uses physical volts")
    equal(amps > 0 and amps < 800, true, "alternator alone serves only part of demand")
    near(amps, 800 * limitState.busServedRatio, "proportional share of limited supply")
    busV, nominal = E.getElectricalBusVoltage(limited)
    near(nominal, 24, "nominal voltage follows the vehicle catalog")
    near(busV, volts, "consumer and voltage probe use the same physical bus")
    limited.isDeleted = true
    equal(E.getElectricalBusVoltage(limited), nil, "deleted power source")
    equal(E.getElectricalConsumerSupply(limited, pump), nil, "no stale current on deleted source")
    equal(E.setElectricalConsumer(limited, pump, 1), false, "deleted vehicle rejects new loads")
    math.random = random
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

-- The key comes from FS. Occupancy, preheating and a running engine are
-- independent; the full reference load still includes electronics only once.
do
    local oldMotorState = MotorState
    MotorState = {OFF = 1, IGNITION = 2, STARTING = 3, ON = 4}
    local v = makeVehicle(false)
    local state, key = v.spec_AdvancedDamageSystem, MotorState.OFF
    v.getMotorState = function() return key end
    v.getLightsTypesMask = function() return 0 end
    local function step(expected, msg, inactive)
        E.updateBatteryChargingModel(v, 250, inactive)
        near(state.loadComponentsA.base, expected, msg)
    end
    step(0, "key-off standby belongs only to calendar time")
    key = MotorState.IGNITION
    step(0, "settle previous parked interval before ignition", true)
    step(5, "powered ignition, ECU and terminal")
    key = MotorState.STARTING
    step(5, "cranking retains electronics without billing running systems")
    key = MotorState.ON
    v.started = true
    step(18, "fully equipped engine running")
    state.vehicleProfile.electronicEngineControl, state.vehicleProfile.hasCabTerminal = false, false
    step(14.5, "mechanical machine has no ECU or terminal load")
    local ecu = P.ConditionRegistry.ECU_UNDERVOLTAGE.state.isApplicable
    local solenoid = P.ConditionRegistry.FUEL_SOLENOID_UNDERVOLTAGE.state.isApplicable
    equal(ecu(v), false, "explicit mechanical injection overrides a recent year")
    equal(solenoid(v), true, "mechanical injection uses its fuel shutoff")
    key, v.started = MotorState.IGNITION, false
    step(1.5, "basic ignition")
    state.vehicleProfile.electronicEngineControl, state.vehicleProfile.hasCabTerminal = true, true
    state.year = 1985
    equal(ecu(v), true, "explicit ECU overrides an old year")
    equal(solenoid(v), false, "engine undervoltage effects are mutually exclusive")
    step(5, "old vehicle with ECU draws the same switched current")
    state.year = 2025
    local unknown = makeVehicle(true)
    local missing = unknown.spec_AdvancedDamageSystem
    missing.vehicleProfile.electronicEngineControl, missing.year = nil, 1985
    equal(ecu(unknown), false, "unknown equipment uses the component fallback")
    equal(missing.vehicleProfile.electronicEngineControl, false, "resolved mechanical control is cached")
    local function volts(value)
        state.systemVoltageV = value
        E.syncEquipmentPower(v)
    end
    volts(10)
    step(3.5, "terminal cuts first")
    volts(9)
    step(2.3, "panel cuts before ECU")
    volts(8.5)
    step(0.3, "unpowered control unit sheds only its load")
    volts(10.9)
    step(2.3, "no chatter before recovery")
    -- Each actual solve also recharges the bus from the healthy test battery.
    -- Establish the brownout again before testing the second recovery edge.
    volts(9)
    volts(11)
    step(3.5, "panel reboots before terminal")
    volts(10)
    volts(11.5)
    step(5, "terminal recovers")
    MotorState = oldMotorState
end

-- Mixed native groups can contain the instrument screen, ignition switch,
-- gear selector and pedals. Only electrical readouts gain the extra gate.
do
    local oldDashboard, oldUtil = Dashboard, SpecializationUtil
    local types = {VISIBILITY = 1, ROT = 2, TEXT = 3, EMITTER = 4, NUMBER = 5, SLIDER = 6}
    Dashboard = {TYPES = types}
    local load
    SpecializationUtil = {registerOverwrittenFunction = function(_, name, fn)
        if name == "loadDashboardFromXML" then load = fn end
    end}
    E.registerOverwrittenFunctions({functions = {}})
    local v = makeVehicle(true)
    local state, updates = v.spec_AdvancedDamageSystem, 0
    v.isClient = true
    local function entry(kind, name, node, electronic, group)
        local entry = {groups = {{electronicsRunning = electronic, name = group}}, displayTypeIndex = types[kind],
            valueType = name ~= nil and {name = name} or nil}
        local xml = {getString = function() return node end}
        assert(load(v, function() return true end, xml, "vehicle.dashboard.default.dashboard(0)", entry))
        return entry
    end
    local screen = entry("VISIBILITY", nil, "terminalDisplayDecal", true)
    local gauge = entry("SLIDER", "rpm", "rpmArc", true)
    equal(#entry("ROT", "accelerationAxis", "pedal", true).groups, 1, "pedal group untouched")
    equal(#entry("ROT", "movingDirection", "selector", true).groups, 1, "gear selector untouched")
    equal(#entry("ROT", "rpm", "mechanicalGauge", false).groups, 1, "mechanical gauge untouched")
    equal(#entry("TEXT", "fillLevel", "workshopMeter", false).groups, 1, "independent meter untouched")
    function v:updateDashboards(list, dt, forced)
        updates = updates + 1
        assert(#list == 1 and forced and dt == 0)
    end
    local function voltage(value)
        state.systemVoltageV = value
        E.syncDisplayPower(v)
    end
    voltage(10)
    equal(screen.groups[2].isActive, false, "terminal dark")
    equal(gauge.groups[2].isActive, true, "instrument still working")
    for i = 1, 30 do voltage(10.3) end
    equal(updates, 1, "no forced redraw in unchanged recovery band")
    voltage(0)
    equal(gauge.groups[2].isActive, false, "electrical gauge dark")
    voltage(11.1)
    equal(gauge.groups[2].isActive, true, "electrical gauge restored")
    equal(screen.groups[2].isActive, false, "terminal waits")
    voltage(12)
    equal(screen.groups[2].isActive, true, "terminal restored")
    equal(updates, 4, "one refresh per circuit transition")
    v.updateDashboards = function() end
    local media = entry("TEXT", "time", "ic25MediaClock", true, "DAILY_IGNITION")
    local exterior = entry("EMITTER", nil, "runningRear", true, "DAILY_IGNITION")
    local fuel = entry("ROT", "fillLevelPct", "needleFuel", true)
    voltage(9)
    equal(fuel.groups[2].isActive, false, "electric fuel needle returns to idle")
    equal(exterior.groups[2].isActive, true, "exterior lights independent of instrument relay")
    voltage(11.1)
    equal(media.groups[2].isActive, false, "media text follows terminal")
    state.vehicleProfile.hasCabTerminal = false
    E.refreshTerminalGroup(v)
    equal(media.groups[2].isActive, true, "override routes integrated screen to panel supply")
    voltage(8)
    E.syncDisplayPower(v, nil, true)
    equal(fuel.groups[2].isActive, true, "excluding vehicle releases ADS visual gate")
    Dashboard, SpecializationUtil = oldDashboard, oldUtil
end

-- Exercise the registered native hooks, including FS rebuilding automatic
-- light bits on every mask write and restarting wipers on finish callbacks.
do
    local oldLights, oldUtil = Lights, SpecializationUtil
    Lights = {TURNLIGHT_OFF = 0, TURNLIGHT_LEFT = 1, TURNLIGHT_HAZARD = 3}
    local hooks = {}
    SpecializationUtil = {registerOverwrittenFunction = function(_, name, fn) hooks[name] = fn end}
    E.registerOverwrittenFunctions({functions = {getIsActiveForWipers = true}})
    SpecializationUtil = oldUtil
    local v = makeVehicle(false)
    local state, lamps = v.spec_AdvancedDamageSystem, v.spec_lights
    local cfg = ADS_Config.ELECTRICAL
    lamps.maxLightStateMask, lamps.turnLightState, lamps.lightsTypesMask = 31, 0, 0
    v.getRootVehicle = function(self) return self end
    v.getLightsTypesMask = function() return lamps.lightsTypesMask end
    local maskCalls = 0
    local function nativeMask(_, mask)
        maskCalls = maskCalls + 1
        lamps.lightsTypesMask = mask % 32 + (lamps.brakeLightsVisibility and 32 or 0)
            + (lamps.reverseLightsVisibility and 64 or 0) + (lamps.turnLightState ~= 0 and 128 or 0)
        return true
    end
    function v:setLightsTypesMask(...) return P.setLightsTypesMask(self, nativeMask, ...) end
    for name, field in pairs({setBeaconLightsVisibility = "beaconLightsActive", setTurnLightState = "turnLightState",
        setBrakeLightsVisibility = "brakeLightsVisibility", setReverseLightsVisibility = "reverseLightsVisibility"}) do
        v[name] = function(self, value)
            return hooks[name](self, function(_, new)
                lamps[field] = new
                if field ~= "beaconLightsActive" then self:setLightsTypesMask(lamps.lightsTypesMask) end
                return true
            end, value)
        end
    end
    v.spec_honk = {isPlaying = false}
    function v:playHonk(...) return hooks.playHonk(self, function(_, on) self.spec_honk.isPlaying = on end, ...) end
    local moving, speed, position = false, 1, 0.6
    v.spec_wipers = {hasWipers = true, wipers = {{animName = "sweep"}}}
    function v:getIsAnimationPlaying() return moving end
    function v:getAnimationSpeed() return speed end
    function v:getAnimationTime() return position end
    function v:playAnimation(...)
        return hooks.playAnimation(self, function(_, name, rate, at)
            if name == "sweep" then moving, speed, position = true, rate, at end
            return true
        end, ...)
    end
    function v:stopAnimation() moving = false self:playAnimation("sweep", -1, 1, true) end
    local function step(elapsed)
        g_currentMission.time = g_currentMission.time + (elapsed or 250)
        E.updateBatteryChargingModel(v, 250)
    end
    v:setBeaconLightsVisibility(true)
    step()
    near(state.iLoads, cfg.BEACON_CURRENT_A, "parked beacon alone drains in real time")
    v:setLightsTypesMask(6)
    v:setTurnLightState(1)
    v:setBrakeLightsVisibility(true)
    v:setReverseLightsVisibility(true)
    step()
    local steady = 2 * cfg.LIGHTS_CURRENT_PER_LEVEL_A + cfg.BEACON_CURRENT_A
        + cfg.BRAKE_LIGHT_CURRENT_A + cfg.REVERSE_LIGHT_CURRENT_A
    near(state.loadComponentsA.lights, steady + cfg.TURN_SIDE_CURRENT_A * cfg.TURN_DUTY, "mixed groups and one indicator")
    v:setTurnLightState(3)
    v:playHonk(true)
    g_currentMission.time = g_currentMission.time + 50
    v:playHonk(false)
    v:playAnimation("sweep", 1, position, true)
    step(200)
    near(state.loadComponentsA.lights, steady + 2 * cfg.TURN_SIDE_CURRENT_A * cfg.TURN_DUTY, "hazards once per side")
    near(state.loadComponentsA.cab, cfg.WIPERS_CURRENT_A + cfg.HORN_CURRENT_A / 5, "50 ms horn between solves")
    step()
    near(state.loadComponentsA.cab, cfg.WIPERS_CURRENT_A, "short press billed once")
    v:playHonk(true)
    state.batteryTerminalsDisconnected = true
    step()
    equal(lamps.lightsTypesMask, 0, "automatic bits stay dark")
    equal(lamps.beaconLightsActive, false, "beacon out")
    equal(lamps.turnLightState, 0, "turn sound off")
    equal(v.spec_honk.isPlaying, false, "playing horn stops")
    equal(moving, false, "finish callback cannot restart wiper")
    local calls = maskCalls
    v:setLightsTypesMask(7)
    v:setTurnLightState(1)
    v:setBeaconLightsVisibility(true)
    v:setBrakeLightsVisibility(false)
    v:playHonk(true)
    step()
    equal(maskCalls, calls, "no repeated native writes without power")
    equal(v.spec_honk.isPlaying, false, "cannot honk without power")
    equal(lamps.beaconLightsActive, false, "cannot restart beacon")
    equal(v:playAnimation("door", 1, 0, true), true, "unrelated animation preserved")
    near(state.iLoads, 0, "isolated parked vehicle draws nothing")
    state.batteryTerminalsDisconnected = false
    for i = 1, 6 do step() end
    equal(lamps.lightsTypesMask, 6 + 64 + 128, "restores switches while respecting brake release")
    equal(lamps.beaconLightsActive, true, "beacon restored")
    equal(lamps.turnLightState, 3, "hazards restored")
    equal(v.spec_honk.isPlaying, false, "momentary horn never latched")
    equal(moving, true, "wiper resumes")
    near(position, 0.6, "wiper position retained")
    state.batterySoc, state.batteryChargeAh = 0, 0
    step()
    near(state.systemVoltageV, 0, "empty battery OCV cannot supply bus")
    equal(lamps.lightsTypesMask, 0, "empty battery extinguishes lamps")
    v.started = true
    step()
    equal(lamps.beaconLightsActive, false, "running engine without generator output is insufficient")
    local motor = {maxRpm = 2000, getLastModulatedMotorRpm = function() return 2000 end}
    v.getMotor = function() return motor end
    for i = 1, 6 do step() end
    equal(lamps.beaconLightsActive, true, "working alternator powers equipment")
    v.started = false
    state.consumables.battery.installed = false
    E.setChargeState(v, 0, 0)
    equal(lamps.beaconLightsActive, false, "dismantling battery cuts power immediately")
    state.consumables.battery.installed = true
    state.debugEffects = {LIGHTS_FAILURE = {value = 1}}
    P.invalidateResolvedEffects(v)
    E.setFullyCharged(v)
    equal(lamps.lightsTypesMask, 0, "restoring voltage respects active lighting failure")
    state.debugEffects = {}
    P.invalidateResolvedEffects(v)
    P.EffectRegistry.LIGHTS_FAILURE.handler.remove(v)
    equal(lamps.lightsTypesMask, 6 + 64 + 128, "lighting failure release restores pending switches")

    -- Exclusion is also delivered to clients by the vehicle exclusion event.
    -- Check the native hooks before another voltage sample is available.
    local oldSoundManager = g_soundManager
    g_soundManager = {stopSample = function() end}
    local A = AdvancedDamageSystem
    v.isClient, v.isServer = true, false
    v.getIsADSExcluded = A.getIsADSExcluded
    v.reconcileEffectLifecycle = function() end
    state.adsVehicleCapabilities = {}
    v.spec_motorized = {samples = {reverseDrive = {}}, reverseDriveThreshold = 3.25}
    state.terminalGroup, state.instrumentGroup, state.runningLightGroup =
        {isActive = true}, {isActive = true}, {isActive = true}
    function v:updateDashboards() end
    v:playAnimation("sweep", 1, 0.6, true)
    state.systemVoltageV, state.lightsBrownoutShed = 0, true
    state.debugEffects = {LIGHTS_FAILURE = {value = 1}}
    P.invalidateResolvedEffects(v)
    E.syncEquipmentPower(v)
    equal(v.spec_motorized.reverseDriveThreshold, math.huge, "reverse alarm muted before exclusion")
    equal(moving, false, "wiper paused before exclusion")
    local function allowed() return true end
    equal(hooks.getCanToggleLight(v, allowed), false, "lights blocked before exclusion")
    equal(hooks.getIsActiveForWipers(v, allowed), false, "wipers blocked before exclusion")
    assert(A.setADSPlayerExcluded(v, true, true))
    equal(lamps.lightsTypesMask, 6 + 64 + 128, "native switches restored despite the old ADS failure")
    equal(lamps.beaconLightsActive, true, "beacon restored on exclusion")
    equal(lamps.turnLightState, 3, "hazards restored on exclusion")
    equal(hooks.getCanToggleLight(v, allowed), true, "native light permission restored")
    equal(hooks.getIsActiveForWipers(v, allowed), true, "native wiper permission restored")
    equal(moving, true, "paused wiper resumes on exclusion")
    near(position, 0.6, "exclusion keeps sweep position")
    near(v.spec_motorized.reverseDriveThreshold, 3.25, "custom reverse threshold restored")
    assert(state.terminalGroup.isActive and state.instrumentGroup.isActive and state.runningLightGroup.isActive)
    v:playAnimation("sweep", -2, 0.5, true)
    near(speed, -2, "stale low voltage cannot slow native wipers")
    v:playHonk(true)
    equal(v.spec_honk.isPlaying, true, "excluded horn uses native controls")
    v:setLightsTypesMask(4)
    E.syncEquipmentPower(v)
    equal(lamps.lightsTypesMask, 4 + 64 + 128, "excluded vehicle keeps new native light requests")
    assert(A.setADSPlayerExcluded(v, false, true))
    equal(moving, false, "rejoining with zero volts pauses wipers again")
    equal(v.spec_honk.isPlaying, false, "rejoining with zero volts stops the horn")
    equal(lamps.lightsTypesMask, 0, "last bus voltage applies immediately on return")
    equal(state.instrumentGroup.isActive, false, "instruments lose power again")
    equal(state.terminalGroup.isActive, false, "terminal loses power again")
    equal(state.runningLightGroup.isActive, false, "running lights lose power again")
    state.systemVoltageV, state.debugEffects = 12.6, {}
    P.invalidateResolvedEffects(v)
    E.syncEquipmentPower(v)
    equal(lamps.lightsTypesMask, 4 + 64 + 128, "recovery uses the latest native switch positions")
    near(v.spec_motorized.reverseDriveThreshold, 3.25, "repeat cutoff preserves the original threshold")
    g_soundManager = oldSoundManager
    Lights = oldLights
end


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

-- A real two-second crank leaves the terminal meter low. Only lost charge
-- and the live starter circuit should carry over into an immediate retry.
do
    local pitch, charge = P.getStarterPitchTarget(vehicle), spec.batteryChargeAh
    spec.isCranking = true
    for i = 1, 8 do
        g_currentMission.time = g_currentMission.time + 250
        E.updateBatteryChargingModel(vehicle, 250)
    end
    spec.isCranking = false
    g_currentMission.time = g_currentMission.time + 100
    E.updateBatteryChargingModel(vehicle, 100)
    assert(spec.batteryTerminalVoltageV < 12.2 and spec.batteryChargeAh < charge)
    near(P.getStarterPitchTarget(vehicle), pitch, "no false weak battery after an immediate retry")
end

vehicle, spec = parkedStarterVehicle(0.5, "LIZARD")
local starterProgress = starterState.calculateProgress(vehicle)
assert(P.getStarterPitchTarget(vehicle) < -0.08, "a charged but weak battery still slows the starter")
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

equal(E.hasBatteryTerminals(vehicle), true, "installed battery appears in the wheel")
local wheelOption = ADS_ServicePointHud.getBatteryTerminalOption
equal(wheelOption(vehicle).label, "ads_battery_terminals_disconnect",
    "connected terminals offer the disconnect action")
local connectedSubLabel, connectedSubColor = ADS_ServicePointHud.getInspectionOptionSubLabel(
    vehicle, wheelOption(vehicle), {})
equal(connectedSubLabel, "ads_battery_terminals_status_connected",
    "connected terminals report green connection status")
assert(connectedSubColor ~= nil and connectedSubColor[2] > connectedSubColor[1],
    "connected status subtitle uses green color")
local blockedSubLabel, blockedSubColor, blockedKind = ADS_ServicePointHud.getInspectionOptionSubLabel(
    vehicle, wheelOption(vehicle), {blockKey = "ads_battery_terminals_remove_external_power"})
equal(blockedSubLabel, "ads_battery_terminals_remove_external_power",
    "block warning takes priority over terminal state subtitle")
equal(blockedSubColor, nil, "block reason overrides the terminal state colour")
equal(blockedKind, "blocked", "terminal refusal uses the blocked caption")
local otherSubLabel, otherSubColor = ADS_ServicePointHud.getInspectionOptionSubLabel(
    vehicle, {action = "vehicleInfo"}, {})
equal(otherSubLabel, nil, "other wheel options have no status subtitle")
equal(otherSubColor, nil, "other wheel options have no subtitle color")
spec.consumables.battery.installed = false
equal(E.hasBatteryTerminals(vehicle), false, "removed battery has no terminal action")
equal(wheelOption(vehicle), nil, "removed battery leaves the wheel without the terminals")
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
equal(wheelOption(vehicle).label, "ads_battery_terminals_connect",
    "disconnected terminals offer the reconnect action")
local disconnectedSubLabel, disconnectedSubColor = ADS_ServicePointHud.getInspectionOptionSubLabel(
    vehicle, wheelOption(vehicle), {})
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
do
    local server, peer = makeVehicle(false), makeVehicle(false)
    local source, target = server.spec_AdvancedDamageSystem, peer.spec_AdvancedDamageSystem
    peer.isServer = false
    streamWriteString, streamReadString = writer("string"), reader("string")
    source.systemVoltageV = 8.9
    E.syncEquipmentPower(server)
    source.systemVoltageV = 10.8
    E.syncEquipmentPower(server)
    local packet = {}
    E.writeStream(server, packet)
    P.writeStream(server, packet)
    E.readStream(peer, packet)
    P.readStream(peer, packet)
    equal(#packet, 0, "join packet fully consumed")
    equal(target.instrumentsOff, true, "late join restores dropped panel within recovery band")
    equal(target.cabTerminalOff, true, "late join restores dropped terminal")
    equal(next(target.activeBreakdowns), nil, "brownout is not a recorded failure")
    local changes = 0
    source.adsDirtyFlag_electrical = 1
    server.raiseDirtyFlags = function() changes = changes + 1 end
    source.systemVoltageV = 10.999
    E.initializeSyncState(server)
    source.systemVoltageV = 11.001
    E.syncEquipmentPower(server)
    E.markDirty(server)
    E.markDirty(server)
    equal(changes, 1, "small threshold crossing bypasses epsilon exactly once")
    E.writeUpdateStream(server, packet, 1)
    E.readUpdateStream(peer, packet)
    equal(target.instrumentsOff, false, "client panel recovers from electrical update")
    equal(target.cabTerminalOff, true, "terminal remains off in recovery band")
    source.systemVoltageV, target.systemVoltageV = 12, 12
    E.syncDisplayPower(server)
    E.syncDisplayPower(peer)
    source.adsDirtyFlag_breakdowns = 2
    local latchUpdates = 0
    server.raiseDirtyFlags = function(_, flag) if flag == 2 then latchUpdates = latchUpdates + 1 end end
    source.systemVoltageV = 8.8
    E.syncDisplayPower(server)
    source.systemVoltageV = 10.5
    E.syncDisplayPower(server)
    equal(latchUpdates, 1, "coalesced sag schedules one latch snapshot")
    E.writeUpdateStream(server, packet, 1)
    P.writeUpdateStream(server, packet, 2)
    E.readUpdateStream(peer, packet)
    P.readUpdateStream(peer, packet)
    equal(#packet, 0, "combined update consumed")
    equal(target.instrumentsOff, true, "short sag is retained despite partial recovery")
end

local stream = {}
E.writeStream(vehicle, stream)
E.readStream(restored, stream)
equal(#stream, 0, "initial electrical stream is fully read")
equal(restored.spec_AdvancedDamageSystem.signalLightsOff, true, "late join has no lighting power")
equal(restored.spec_AdvancedDamageSystem.accessoriesOff, true, "late join has no accessory power")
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
equal(restored.spec_AdvancedDamageSystem.signalLightsOff, false, "replicated voltage restores lighting")
equal(restored.spec_AdvancedDamageSystem.accessoriesOff, false, "replicated voltage restores accessories")
equal(E.areBatteryTerminalsDisconnected(restored), false, "connected client learns the new state")
restored.isServer, restored.isClient = false, true
audioVehicle = restored
terminalEvent.new(restored, broadcast[2].disconnected):writeStream(stream)
terminalEvent.emptyNew():readStream(stream, {getIsServer = function() return true end})
equal(sounded[3], "vehicle.batteryTerminals.connect", "remote client plays the server's connection sound")
equal(#broadcast, 2, "remote playback does not send another state change")
equal(E.isValidMobileChargerTarget(vehicle), true, "charging is available again")
g_currentMission.time = g_currentMission.time + 3600000
E.updateBatteryChargingModel(vehicle, 3600000, true, 1)
assert(spec.batterySoc < soc and spec.iLoads == 0, "reconnected battery resumes calendar drain only")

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

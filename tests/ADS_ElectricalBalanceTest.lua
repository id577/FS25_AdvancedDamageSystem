-- Exercise real electrical solves, scheduler transitions and the motor state hook.
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
math.random = function() return 0.5 end
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
g_modsDirectory = "C:/Mods/"
g_baseDirectory = "C:/Game/"
g_sleepManager = {isSleeping = false}
FillType = {ELECTRICCHARGE = 777}
VehicleMotor = {TRANSMISSION_TYPE = {POWERSHIFT = 1}}
AttacherJoints = {JOINTTYPE_IMPLEMENT = 1}
MotorState = {OFF = 1, IGNITION = 2, STARTING = 3, ON = 4}
Logging = {warning = function() end}
g_i18n = {getText = function(_, key) return key end}
getWorldTranslation = function(node) return node, 0, 0 end
entityExists = function() return true end
MathUtil = {vector3Length = function(x, y, z) return math.sqrt(x * x + y * y + z * z) end}

local ambient = 25
local env = {dayTime = 0, currentPeriod = 1, daysPerPeriod = 1,
    weather = {forecast = {getCurrentWeather = function() return {temperature = ambient} end}}}
g_currentMission = {time = 0, missionInfo = {timeScale = 1}, environment = env}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")
local A, E, P, C = AdvancedDamageSystem, ADS_Electrical, ADS_VehiclePerformance, ADS_Config.ELECTRICAL
local referenceAh = 150 * C.BATTERY_USABLE_CAPACITY_FACTOR
local hooks = {}
SpecializationUtil = {registerOverwrittenFunction = function(target, name, fn) target[name] = fn end}
P.registerOverwrittenFunctions(hooks)

local function close(actual, expected, message)
    assert(type(actual) == "number" and math.abs(actual - expected) < 1e-8,
        string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
end

local function at(time)
    g_currentMission.time = time
    env.dayTime = time * g_currentMission.missionInfo.timeScale
end

local function make(soc, node, temperature)
    local vehicle = {
        isServer = true, mode = MotorState.OFF, rootNode = node or 1,
        getIsADSExcluded = A.getIsADSExcluded,
        reconcileEffectLifecycle = function() end,
        getMotorState = function(self) return self.mode end,
        getIsMotorStarted = function(self) return self.mode == MotorState.ON end,
        getMotor = function()
            return {maxRpm = 2000, getLastModulatedMotorRpm = function() return 2000 end}
        end,
        getLastSpeed = function() return 0 end,
        getActiveBreakdowns = P.getActiveBreakdowns,
        raiseDirtyFlags = function() end,
        updateBatteryChargingModel = E.updateBatteryChargingModel,
        updateBatteryConsumable = function() end,
        adsUpdate = function(self, dt, options)
            E.updateBatterySystems(self, dt, options and options.inactive, options and options.batteryMonths,
                options and options.batteryCalendarTime)
        end,
        spec_AdvancedDamageSystem = {
            adsVehicleCapabilities = {}, isExcludedByPlayer = false,
            adsDirtyFlag_electrical = 1, vehicleProfile = {electronicEngineControl = false, hasCabTerminal = false},
            components = {alternator = {resource = 1}},
            consumables = {battery = {installed = true, health = 1, tier = "ORIGINAL"}}
        }
    }
    E.initializeState(vehicle)
    P.initializeState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.batterySoc, spec.batteryCapacityAh = soc, 150
    spec.batteryTempC, spec.rawEngineTemperature = temperature or ambient, temperature or ambient
    E.rescaleBatteryChargeFromSoc(vehicle)
    return vehicle, spec
end

local function setMotorState(vehicle, mode)
    hooks.setMotorState(vehicle, function(self, requested) self.mode = requested end, mode)
end

local failures = {}
local function check(name, run)
    ambient = 25
    C.STORAGE_DISCHARGE_FACTOR = 0
    g_currentMission.missionInfo.timeScale = 1
    at(0)
    local ok, message = xpcall(run, debug.traceback)
    if not ok then failures[#failures + 1] = name .. "\n" .. message end
end

check("standalone battery inputs are shared only within one solve", function()
    local vehicle, spec = make(1, 1, -25)
    spec.consumables.battery.health = 0.75
    local function step(inactive)
        local sizes, voltages, resistances = 0, 0, 0
        at(g_currentMission.time + 250)
        debug.sethook(function()
            local info = debug.getinfo(2, "nf")
            if info.name == "getBatterySizeScale" then sizes = sizes + 1 end
            if info.name == "getBatteryOpenCircuitVoltage" then voltages = voltages + 1 end
            if info.func == E.getBatteryResistanceFactor then resistances = resistances + 1 end
        end, "c")
        local ok, err = pcall(E.updateBatteryChargingModel, vehicle, 250, inactive)
        debug.sethook()
        assert(ok, err)
        assert(sizes == 1 and voltages == 1 and resistances == 1, "one calculation per standalone step")
    end

    -- The battery stays cold during a short crank even in warmer air.
    vehicle.mode, spec.isCranking = MotorState.STARTING, true
    step(false)
    local dbg = spec.debugData.battery
    local coldOhm = C.RINT_REF_OHM * 1.9 * E.getBatteryResistanceFactor(0.75)
    assert(spec.batteryTempC > -25 and spec.batteryTempC < ambient, "the cold battery warms gradually")
    assert(spec.crankSourceRintOhm == coldOhm, "starter uses initial temperature")
    assert(dbg.termLoadDropV == dbg.termDischargeA * coldOhm, "terminals use the same cold resistance")
    assert(spec.batterySoc < 1 and spec.batteryOpenCircuitVoltageV < C.OCV_FULL_V, "voltage uses final charge")

    vehicle.mode, spec.isCranking = MotorState.OFF, false
    spec.consumables.battery.health, spec.batteryTempC = 1, ambient
    assert(E.setLabOverride(vehicle, "batteryNominalAh", 225))
    step(true)
    assert(spec.crankSourceRintOhm == C.RINT_REF_OHM / 1.5, "parked step sees new size, health and temperature")
    E.clearLabOverrides(vehicle)
    vehicle.mode = MotorState.ON
    step(false)
    assert(spec.crankSourceRintOhm == C.RINT_REF_OHM, "running step sees restored capacity")
end)

check("mixed-temperature jumper transfer", function()
    local warm, warmSpec = make(0.9, 1)
    local cold, coldSpec = make(0.1, 2, -20)
    assert(E.setLabOverride(cold, "batteryTempC", -20))
    A.updateScheduledSimulation(warm, 250)
    A.updateScheduledSimulation(cold, 250)
    g_currentMission.adsInitialSetup = {vehicles = {[warm] = {}, [cold] = {}}}
    assert(E.establishExternalPowerConnection(warm, cold))
    assert(next(g_currentMission.adsInitialSetup.vehicles) == nil, "both connected batteries are protected from setup")
    g_currentMission.adsInitialSetup = nil
    for i = 1, 240 do
        at(i * 250)
        A.updateScheduledSimulation(warm, 250)
        A.updateScheduledSimulation(cold, 250)
    end
    assert(warmSpec.batterySoc < 0.9 and coldSpec.batterySoc > 0.1, "the batteries actually exchange current")
    assert(E.clearExternalPowerConnection(warm, cold))
    assert(E.setLabOverride(cold, "batteryTempC", 25))
    close(warmSpec.batteryChargeAh + coldSpec.batteryChargeAh, referenceAh, "available charge after warming")
end)

check("jumper pair releases only beyond its configured reach", function()
    local receiver, receiverSpec = make(0.1, 1)
    local donor, donorSpec = make(0.9, 2)
    local limit = ADS_Config.HAND_TOOLS.JUMPER_CABLES_MAX_CONNECTION_DISTANCE
    local releases = 0
    adsHandTools = {
        onJumperPairOutOfRange = function(first, second)
            assert(first == receiver and second == donor)
            assert(receiverSpec.externalPowerConnection == nil and donorSpec.externalPowerConnection == nil)
            releases = releases + 1
        end
    }

    assert(E.establishExternalPowerConnection(receiver, donor))
    donor.mode = MotorState.ON
    receiver.getLastSpeed = function() return 5 end
    donor.getLastSpeed = function() return 8 end
    donor.rootNode = receiver.rootNode + limit
    at(250)
    E.updateBatteryChargingModel(receiver, 250)
    assert(receiverSpec.externalPowerConnection == donor and donorSpec.externalPowerConnection == receiver)
    assert(releases == 0, "a running engine and movement within reach keep both leads connected")

    donor.rootNode = receiver.rootNode + limit + 0.01
    at(500)
    E.updateBatteryChargingModel(receiver, 250)
    assert(releases == 1, "an overextended pair releases once")
    adsHandTools = nil
end)

check("cold alternator charging and warm discharge", function()
    local vehicle, spec = make(0.5)
    assert(E.setLabOverride(vehicle, "batteryTempC", -20))
    vehicle.mode = MotorState.ON
    at(60000)
    E.updateBatteryChargingModel(vehicle, 60000)
    local chargedAh = E.getLabTelemetry(vehicle).batteryCurrentA / 60
    assert(chargedAh > 0, "the running alternator supplies a net charge")
    close((spec.batterySoc - 0.5) * referenceAh, chargedAh, "cold battery records the supplied Ah")

    vehicle.mode = MotorState.OFF
    assert(E.setLabOverride(vehicle, "batteryTempC", 25))
    assert(E.setLabOverride(vehicle, "extraLoadA", chargedAh * 60))
    at(120000)
    E.updateBatteryChargingModel(vehicle, 60000)
    close(spec.batterySoc, 0.5, "discharging the same Ah restores the initial SOC")
end)

for _, offset in ipairs({0, 125}) do
    check("jumper load with " .. offset .. " ms schedule offset", function()
        local first, firstSpec = make(0.5, 1)
        local second, secondSpec = make(0.5, 2)
        A.updateScheduledSimulation(first, 250)
        A.updateScheduledSimulation(second, 250)
        assert(E.setLabOverride(first, "extraLoadA", 36))
        assert(E.establishExternalPowerConnection(first, second))
        for i = 1, 240 do
            at(i * 250 - offset)
            A.updateScheduledSimulation(first, 250)
            at(i * 250)
            A.updateScheduledSimulation(second, 250)
        end
        close((1 - firstSpec.batterySoc - secondSpec.batterySoc) * referenceAh, 36 * 60 / 3600,
            "both battery currents cover the load for exactly one minute")
    end)
end

check("empty battery with a 36 A load", function()
    local vehicle, spec = make(0)
    assert(E.setLabOverride(vehicle, "extraLoadA", 36))
    at(250)
    E.updateBatteryChargingModel(vehicle, 250)
    local readings = E.getLabTelemetry(vehicle)
    close(readings.systemV, 0, "empty bus")
    close(readings.batteryCurrentA, 0, "empty battery supplies no current")
    close(spec.busServedRatio, 0, "load remains unserved")
    close(readings.unservedA, 36, "all requested current remains unserved")
    close(E.getConsumerVoltage(vehicle, "STARTER"), 0, "starter has no power")
    assert(readings.batteryOpenCircuitV > 0, "the tester still sees open-circuit voltage")
end)

check("jumper starter rejects an empty donor", function()
    local receiver = make(0, 1)
    local empty = make(0, 2)
    local dead = P.ConditionRegistry.DEAD_BATTERY.state.calculateProgress
    assert(E.establishExternalPowerConnection(receiver, empty))
    assert(E.setLabOverride(receiver, "extraLoadA", 36))
    at(250)
    E.updateBatteryChargingModel(receiver, 250)
    close(E.getConsumerVoltage(receiver, "STARTER"), 0, "two empty batteries leave the starter unpowered")
    close(dead(receiver), 1, "dead battery prevents starting from an empty donor")
    close(E.getLabTelemetry(receiver).externalCurrentA, 0, "empty leads deliver no current")
    close(E.getLabTelemetry(receiver).unservedA, 36, "the connected load remains unserved")
    P.startMotor(receiver, function() error("empty pair reached native start") end, true, true)
end)

check("jumper starter accepts a healthy donor", function()
    local receiver = make(0, 1)
    local healthy = make(1, 2)
    local dead = P.ConditionRegistry.DEAD_BATTERY.state.calculateProgress
    assert(E.establishExternalPowerConnection(receiver, healthy))
    assert(E.getConsumerVoltage(receiver, "STARTER") > 0, "power arrives before the first tick")
    at(250)
    E.updateBatteryChargingModel(receiver, 250)
    assert(E.getConsumerVoltage(receiver, "STARTER") > 0, "a healthy donor supplies the starter")
    close(dead(receiver), 0, "a healthy donor clears the dead-battery condition")
    local started = false
    P.startMotor(receiver, function() started = true end, true, true)
    assert(started, "a confirmed attempt with a working donor can reach native start")
    assert(E.clearExternalPowerConnection(receiver, healthy))
    close(E.getConsumerVoltage(receiver, "STARTER"), 0, "removing the leads cuts starter power immediately")
    P.startMotor(receiver, function() error("stale donor allowed native start") end, true, true)
end)

check("empty receiver and charged donor share a load", function()
    local receiver, a = make(0, 1)
    local donor, b = make(1, 2)
    A.updateScheduledSimulation(receiver, 250)
    A.updateScheduledSimulation(donor, 250)
    assert(E.setLabOverride(receiver, "extraLoadA", 36))
    assert(E.establishExternalPowerConnection(receiver, donor))
    at(125)
    A.updateScheduledSimulation(receiver, 250)
    at(200)
    assert(E.clearExternalPowerConnection(receiver, donor))
    close((1 - a.batterySoc - b.batterySoc) * referenceAh, 36 * 200 / 3600000, "donor covers the full load")
    at(250)
    A.updateScheduledSimulation(donor, 250)
    A.updateScheduledSimulation(receiver, 250)
    close((1 - a.batterySoc - b.batterySoc) * referenceAh, 36 * 200 / 3600000, "unpowered receiver stops consuming")
end)

check("mobile charger releases the starter immediately", function()
    local vehicle = make(0)
    local charger = {}
    A.updateScheduledSimulation(vehicle, 250)
    g_currentMission.adsInitialSetup = {vehicles = {[vehicle] = {}}}
    assert(E.establishMobileChargerConnection(vehicle, charger))
    assert(not g_currentMission.adsInitialSetup.vehicles[vehicle], "charging protects a briefly used machine")
    g_currentMission.adsInitialSetup = nil
    assert(E.getConsumerVoltage(vehicle, "STARTER") > 0)
    at(10)
    assert(E.clearMobileChargerConnection(vehicle, charger))
    close(E.getConsumerVoltage(vehicle, "STARTER"), 0, "charger no longer supplies the starter")
    close(E.getLabTelemetry(vehicle).systemV, 0, "charger no longer supplies the bus")
end)

check("parked isolated battery reporting", function()
    local vehicle, spec = make(0.5)
    spec.batteryTerminalsDisconnected = true
    ambient, spec.rawEngineTemperature = -20, -20
    at(3600000)
    E.updateBatteryChargingModel(vehicle, 3600000, true)
    local readings = E.getLabTelemetry(vehicle)
    assert(readings.batteryTempC < -19, "the isolated battery cools")
    close(readings.batterySoc, 0.5, "cooling preserves SOC while isolated")
    close(readings.batteryChargeAh, 0.5 * referenceAh * (1 - (25 - readings.batteryTempC) * 0.004),
        "available charge reflects the new temperature on the same tick")
end)

check("charger connected on the last 10 ms of an active step", function()
    g_currentMission.missionInfo.timeScale = 360
    local vehicle, spec = make(0.5)
    A.updateScheduledSimulation(vehicle, 250)
    assert(not spec.adsUpdateSchedule.slow)
    at(240)
    assert(E.establishMobileChargerConnection(vehicle, {}))
    at(250)
    A.updateScheduledSimulation(vehicle, 250)
    close((spec.batterySoc - 0.5) * referenceAh, 10 * 360 * 10 / 3600000,
        "the mobile charger supplies 10 A for just the connected interval")
end)

check("charger disconnected after the first 10 ms of an active step", function()
    g_currentMission.missionInfo.timeScale = 360
    local vehicle, spec = make(0.5)
    local charger = {}
    A.updateScheduledSimulation(vehicle, 250)
    assert(E.establishMobileChargerConnection(vehicle, charger))
    at(10)
    assert(E.clearMobileChargerConnection(vehicle, charger))
    at(250)
    A.updateScheduledSimulation(vehicle, 250)
    close((spec.batterySoc - 0.5) * referenceAh, 10 * 360 * 10 / 3600000,
        "disconnect settles the pending charging interval")
end)

check("ignition switched on for the last 10 ms of an active step", function()
    local vehicle, spec = make(0.5)
    spec.vehicleProfile.electronicEngineControl, spec.vehicleProfile.hasCabTerminal = true, true
    A.updateScheduledSimulation(vehicle, 250)
    assert(not spec.adsUpdateSchedule.slow)
    at(240)
    setMotorState(vehicle, MotorState.IGNITION)
    at(250)
    A.updateScheduledSimulation(vehicle, 250)
    close((0.5 - spec.batterySoc) * referenceAh, 5 * 10 / 3600000, "ignition consumes 5 A for just the last 10 ms")
end)

check("donor starts after the pair has been parked", function()
    ambient = 20
    C.STORAGE_DISCHARGE_FACTOR = 1
    local donor, donorSpec = make(1, 1)
    local receiver, receiverSpec = make(1, 2)
    A.updateScheduledSimulation(donor, 250)
    A.updateScheduledSimulation(receiver, 250)
    assert(E.establishExternalPowerConnection(donor, receiver))
    at(240)
    env.dayTime = 0.1 * 86400000
    setMotorState(donor, MotorState.ON)
    local parkedSoc = 1.8 * 0.97 ^ 0.1 - 0.8
    close(donorSpec.batterySoc, parkedSoc, "donor settles its parked interval before starting")
    close(receiverSpec.batterySoc, parkedSoc, "receiver settles its parked interval before the donor starts")
end)

check("running donor charges once across offset updates and stops between ticks", function()
    local donor, a = make(0.5, 1)
    local receiver, b = make(0.5, 2)
    A.updateScheduledSimulation(donor, 250)
    A.updateScheduledSimulation(receiver, 250)
    assert(E.establishExternalPowerConnection(donor, receiver))
    at(40)
    setMotorState(donor, MotorState.ON)
    local expectedAh = 0
    local function countCharge(ms)
        local netA = a.iAltAvail + b.iAltAvail - a.iLoads - b.iLoads
        assert(netA > 0, "running donor charges the pair")
        expectedAh = expectedAh + netA * ms / 3600000
    end
    at(125)
    A.updateScheduledSimulation(receiver, 250)
    countCharge(85)
    at(250)
    A.updateScheduledSimulation(donor, 250)
    countCharge(125)
    at(300)
    setMotorState(donor, MotorState.OFF)
    countCharge(50)
    at(375)
    A.updateScheduledSimulation(receiver, 250)
    close((a.batterySoc + b.batterySoc - 1) * referenceAh, expectedAh, "only the running interval adds charge")
end)

check("excluded time is never charged on return", function()
    local v, s = make(0.5)
    A.updateScheduledSimulation(v, 250)
    at(250)
    assert(A.setADSPlayerExcluded(v, true, true))
    local soc = s.batterySoc
    at(60250)
    v.mode = MotorState.IGNITION
    assert(A.setADSPlayerExcluded(v, false, true))
    at(60500)
    A.updateScheduledSimulation(v, 250)
    assert(s.iLoads > 0)
    close((soc - s.batterySoc) * referenceAh, s.iLoads * 250 / 3600000, "only the first active tick is billed")
end)

check("exclusion disconnects both ends and preserves the settled charge", function()
    local receiver, a = make(0.1, 1)
    local donor, b = make(0.9, 2)
    A.updateScheduledSimulation(receiver, 250)
    A.updateScheduledSimulation(donor, 250)
    assert(E.establishExternalPowerConnection(receiver, donor))
    at(125)
    assert(A.setADSPlayerExcluded(receiver, true, true))
    assert(a.externalPowerConnection == nil and b.externalPowerConnection == nil)
    assert(a.batterySoc > 0.1, "transfer up to exclusion is retained")
    local before = a.batterySoc
    at(1125)
    A.updateScheduledSimulation(donor, 250)
    close(a.batterySoc, before, "the connected partner no longer charges the excluded battery")
    assert(not E.isValidPowerPair(donor, receiver) and not E.isValidPowerPair(receiver, donor))
    assert(not E.establishMobileChargerConnection(receiver, {}))
    assert(A.setADSPlayerExcluded(receiver, false, true))
    assert(E.establishExternalPowerConnection(receiver, donor))
    at(1250)
    A.updateScheduledSimulation(donor, 250)
    assert(a.batterySoc > before, "a fresh connection works after returning")
end)

check("exclusion closes the charger interval and clears the source", function()
    local v, s = make(0.5)
    A.updateScheduledSimulation(v, 250)
    local charger = {}
    assert(E.establishMobileChargerConnection(v, charger))
    at(100)
    assert(A.setADSPlayerExcluded(v, true, true))
    assert(s.externalPowerConnection == nil and not E.hasExternalStartPower(v))
    close((s.batterySoc - 0.5) * referenceAh, 10 * 100 / 3600000, "charger supplied only the connected time")
end)

assert(#failures == 0, table.concat(failures, "\n\n"))

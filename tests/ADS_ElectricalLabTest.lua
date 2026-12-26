local function close(actual, expected, message)
    assert(type(actual) == "number" and math.abs(actual - expected) < 1e-8,
        string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
end

math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
math.random = function() return 0.5 end
AdvancedDamageSystem = {isFiniteNumber = function(value)
    return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end}
ADS_Consumables = {
    isConsumableApplicable = function() return true end,
    isConsumableInstalled = function(vehicle) return vehicle.spec_AdvancedDamageSystem.consumables.battery.installed end
}
ADS_VehiclePerformance = {resolveEffect = function() return nil end}
g_currentMission = {time = 0, missionInfo = {timeScale = 1}, environment = {weather = {forecast = {
    getCurrentWeather = function() return {temperature = 25} end
}}}}
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_Electrical.lua")

local E = ADS_Electrical
local config = ADS_Config.ELECTRICAL
ADS_Config.DEBUG = false
local function makeVehicle(isServer)
    local vehicle = {
        isServer = isServer,
        dirtyCount = 0,
        spec_AdvancedDamageSystem = {
            consumables = {battery = {installed = true, health = 1, tier = "ORIGINAL"}}, adsDirtyFlag_electrical = 1
        },
        getIsMotorStarted = function(self) return self.started == true end,
        getMotor = function()
            return {maxRpm = 2000, getLastModulatedMotorRpm = function() return 2000 end}
        end,
        raiseDirtyFlags = function(self, flag)
            assert(flag == 1)
            self.dirtyCount = self.dirtyCount + 1
        end
    }
    E.initializeState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.batterySoc = 0.5
    spec.batteryTempC = 25
    return vehicle, spec
end

local function advance(vehicle, dt, inactive)
    g_currentMission.time = g_currentMission.time + dt
    E.updateBatteryChargingModel(vehicle, dt, inactive)
    return E.getLabTelemetry(vehicle)
end

local vehicle, spec = makeVehicle(true)
local untouched = makeVehicle(true)
local client, clientSpec = makeVehicle(false)
assert(not E.setLabOverride(client, "extraLoadA", 200))
assert(not E.setLabOverride(vehicle, "extraLoadA", -1))
assert(not E.setLabOverride(vehicle, "extraLoadA", 0/0))
assert(not E.setLabOverride(vehicle, "freezeCharge", 0.5))
assert(not E.setLabOverride(vehicle, "unknown", 0))
assert(E.setLabOverride(vehicle, "batteryTempC", -40))
assert(E.setLabOverride(vehicle, "batteryNominalAh", 300))
assert(E.setLabOverride(vehicle, "alternatorRatedA", 75))
assert(E.setLabOverride(vehicle, "extraLoadA", 100))
assert(E.setLabOverride(vehicle, "crankingA", 400))
assert(E.setLabOverride(vehicle, "freezeCharge", 1))
assert(E.setLabOverride(vehicle, "freezeCharge", 1) and vehicle.dirtyCount == 6)
close(E.getLabReading(untouched, "batteryNominalAh"), config.BATTERY_NOMINAL_CAPACITY, "capacity is local to the vehicle")

local readings = advance(vehicle, 1000, true)
local coldCapacityAh = 300 * 0.74 * config.BATTERY_USABLE_CAPACITY_FACTOR
close(readings.batteryEffectiveAh, coldCapacityAh, "nominal capacity and the cold temperature enter the real solve")
close(readings.batteryChargeAh, 0.5 * coldCapacityAh, "test capacity changes preserve state of charge")
close(readings.batteryTempC, -40, "effective temperature remains forced through thermal updates")
assert(spec.batteryTempC >= 25, "underlying temperature continues to evolve from ambient and current")
close(readings.loadA, 100, "fixed extra current drains the connected parked bus")
close(readings.batteryCurrentA, -readings.loadA, "current still flows while charge is frozen")
close(readings.batterySoc, 0.5, "frozen SOC survives parked electrical loads")
close(E.getConsumerState(vehicle, "STARTER").circuitDropV, 400 * config.CONSUMERS.STARTER.circuitOhm / 2,
    "starter voltage anticipates the forced cranking current")

spec.isCranking = true
readings = advance(vehicle, 250)
close(readings.crankingA, 400, "forced cranking current enters the active starter load")
spec.isCranking = false
vehicle.started = true
readings = advance(vehicle, 250)
close(readings.alternatorAvailableA, 75, "forced nameplate rating enters the running alternator available output")
close(readings.alternatorDeliveredA, 75, "load uses all alternator current when demand exceeds supply")
assert(readings.batteryCurrentA < 0)
vehicle.started = false

spec.externalPowerConnection = {kind = "mobileCharger", object = {}}
assert(E.setLabOverride(vehicle, "extraLoadA", nil))
readings = advance(vehicle, 1000)
assert(readings.externalCurrentA > 0 and readings.batteryCurrentA > 0)
close(readings.batteryChargeAh, 0.5 * coldCapacityAh, "frozen charge also ignores the mobile charger's positive current")
spec.externalPowerConnection = nil

assert(E.setLabOverride(vehicle, "terminalsDisconnected", 1))
readings = advance(vehicle, 1000, true)
close(readings.systemV, 0, "temporary terminal isolation cuts parked bus voltage")
close(readings.batteryCurrentA, 0, "temporary terminal isolation cuts battery current")
assert(readings.batteryTerminalV > 0 and not spec.batteryTerminalsDisconnected)

local values = {}
local xml = {
    setValue = function(_, key, value) values[key] = value end,
    getValue = function(_, key, default) if values[key] ~= nil then return values[key] end return default end
}
E.saveState(vehicle, xml, "vehicle")
assert(values["vehicle#batteryTerminalsDisconnected"] == false)
close(values["vehicle#batteryTempC"], spec.batteryTempC, "forced battery temperature never goes to the save")
close(values["vehicle#batteryChargeAh"], 0.5 * config.BATTERY_NOMINAL_CAPACITY * config.BATTERY_USABLE_CAPACITY_FACTOR,
    "saved charge uses normal battery capacity and temperature")

streamWriteBool = function(stream, value) table.insert(stream, {"bool", value}); return value end
streamWriteFloat32 = function(stream, value) table.insert(stream, {"float", value}) end
streamReadBool = function(stream) local field = table.remove(stream, 1); assert(field[1] == "bool"); return field[2] end
streamReadFloat32 = function(stream) local field = table.remove(stream, 1); assert(field[1] == "float"); return field[2] end
bitAND = function(a, b) return a == b and a or 0 end
local stream = {}
E.writeStream(vehicle, stream)
E.readStream(client, stream)
assert(#stream == 0 and E.areBatteryTerminalsDisconnected(client) and not clientSpec.batteryTerminalsDisconnected)
for id in pairs(E.LAB_LIMITS) do
    assert(E.getLabOverride(client, id) == E.getLabOverride(vehicle, id))
end
assert(E.getLabTelemetry(client).batteryCurrentA == nil)
close(E.getLabTelemetry(client).batteryTempC, -40, "explicit battery temperature is available on clients")

assert(E.clearLabOverrides(vehicle))
assert(not E.areBatteryTerminalsDisconnected(vehicle))
E.writeUpdateStream(vehicle, stream, spec.adsDirtyFlag_electrical)
E.readUpdateStream(client, stream)
assert(#stream == 0 and not E.areBatteryTerminalsDisconnected(client) and clientSpec.electricalLabOverrides == nil)
assert(E.getLabTelemetry(client).batteryTempC == nil)
assert(type(E.getLabReading(client, "batteryTempC")) == "number")
readings = advance(vehicle, 1000, true)
close(readings.batterySoc, 0.5, "no parked discharge without elapsed calendar time")
E.updateBatteryChargingModel(vehicle, 1000, true, 0.01)
assert(spec.batterySoc < 0.5 and readings.batteryTempC >= 25)

spec.batteryTerminalsDisconnected = true
assert(E.setLabOverride(vehicle, "terminalsDisconnected", 0))
assert(not E.areBatteryTerminalsDisconnected(vehicle))
assert(E.setLabOverride(vehicle, "terminalsDisconnected", nil))
assert(E.areBatteryTerminalsDisconnected(vehicle))

local recipient, recipientSpec = makeVehicle(true)
local donor, donorSpec = makeVehicle(true)
recipientSpec.batterySoc, donorSpec.batterySoc = 0.1, 0.9
recipientSpec.externalPowerConnection, donorSpec.externalPowerConnection = donor, recipient
assert(E.setLabOverride(recipient, "freezeCharge", 1))
readings = advance(recipient, 250)
assert(readings.batteryCurrentA > 0 and readings.externalCurrentA > 0)
close(readings.batterySoc, 0.1, "frozen battery charge is maintained with jump leads connected")
assert(donorSpec.batterySoc < 0.9, "unfrozen donor battery still supplies the jump leads")
close(E.getLabTelemetry(donor).externalCurrentA, -readings.externalCurrentA, "jumper current is balanced across the pair")

ADS_Thermal = {getLabOverride = function(target, id) return target == untouched and id == "ambient" and 50 or nil end}
local warmed = advance(untouched, 1000, true)
assert(warmed.batteryTempC > 25 and warmed.batteryTempC < 50,
    "vehicle-specific ambient override warms the battery gradually")

spec.consumables.battery.installed = false
assert(not E.setLabOverride(vehicle, "batteryTempC", -40))
assert(E.getLabReading(vehicle, "batteryTempC") == nil)
assert(E.setLabOverride(vehicle, "alternatorRatedA", 0))

-- Consume glow-plug current through the same solve as the regular circuits.
local glowPlugA = config.MOBILE_CHARGER_MAX_OUTPUT_A + 20
local preheating, preheatingSpec = makeVehicle(true)
local idle = advance(preheating, 1000)
preheatingSpec.glowPlugCycle = {startedAt = g_currentMission.time, durationMs = 12000, currentA = glowPlugA}
preheatingSpec.glowPlugActive = true
readings = advance(preheating, 1000)
close(readings.loadA, idle.loadA + glowPlugA, "preheating enters the load budget once")
close(readings.batteryChargeAh, idle.batteryChargeAh - readings.loadA / 3600,
    "battery supplies the glow plugs over real time")
assert(preheatingSpec.rawSystemVoltageV < idle.systemV, "loaded bus voltage sags during preheating")
readings = advance(preheating, 1000, true)
close(readings.loadA, idle.loadA, "historical parked interval excludes new glow-plug demand")

preheatingSpec.externalPowerConnection = {kind = "mobileCharger", object = {}}
readings = advance(preheating, 1000)
close(readings.externalCurrentA, config.MOBILE_CHARGER_MAX_OUTPUT_A, "charger supplies what it can")
close(readings.batteryCurrentA, readings.externalCurrentA - readings.loadA, "battery covers remaining glow demand")
preheatingSpec.externalPowerConnection = nil

-- Change the real temperature between solves. A lab override would rescale
-- charge on its own and hide losses during a natural cold/warm cycle.
do
    local parked, battery = makeVehicle(true)
    battery.batteryTerminalsDisconnected = true
    battery.rawEngineTemperature = 25
    close(advance(parked, 3600000, true).batteryTempC, 25, "cold engine adds no heat at ambient")
    battery.rawEngineTemperature = 75
    assert(advance(parked, 60000, true).batteryTempC > 25, "residual engine heat still warms a parked battery")

    local forecast = g_currentMission.environment.weather.forecast
    local normalWeather = forecast.getCurrentWeather
    for _, initialSoc in ipairs({1, 0.5}) do
        local machine, state = makeVehicle(true)
        state.batterySoc = initialSoc
        local warm = advance(machine, 1000, true)
        forecast.getCurrentWeather = function() return {temperature = -15} end
        state.batteryTempC = -15
        local cold = advance(machine, 1000, true)
        forecast.getCurrentWeather = normalWeather
        assert(cold.batteryEffectiveAh < warm.batteryEffectiveAh and cold.internalResistanceOhm > warm.internalResistanceOhm)
        close(cold.batterySoc, warm.batterySoc - cold.loadA / 3600 / warm.batteryEffectiveAh,
            "cooling keeps SOC except for actual discharge")
        state.batteryTempC = 25
        local thawed = advance(machine, 1000, true)
        close(thawed.batteryChargeAh, cold.batterySoc * warm.batteryEffectiveAh - thawed.loadA / 3600,
            "warming restores availability without refunding real loads")
    end
end

do
    local originalResolve = ADS_VehiclePerformance.resolveEffect
    ADS_VehiclePerformance.resolveEffect = function(machine, id)
        if id == "ALTERNATOR_OUTPUT_MODIFIER" then return {value = machine.outputScale - 1} end
    end
    local machine, state = makeVehicle(true)
    machine.started, machine.outputScale = true, 0.14
    state.consumables.battery.installed = false
    local weak = advance(machine, 250)
    close(weak.alternatorDeliveredA, 14, "weak alternator still delivers current")
    assert(state.rawSystemVoltageV > 0 and state.rawSystemVoltageV < config.ALTERNATOR_MIN_REGULATED_VOLTAGE,
        "weak alternator supports a reduced bus voltage without a battery")
    local weakV = state.rawSystemVoltageV
    assert(E.setLabOverride(machine, "extraLoadA", 250))
    advance(machine, 250)
    assert(state.rawSystemVoltageV > 0 and state.rawSystemVoltageV < weakV,
        "excess demand lowers the voltage without erasing a live source")
    assert(E.setLabOverride(machine, "extraLoadA", nil))
    machine.outputScale = 0
    advance(machine, 250)
    close(state.rawSystemVoltageV, 0, "total failure leaves no bus supply")

    local function jumpVoltage(stoppedScale)
        local running, a = makeVehicle(true)
        local stopped, b = makeVehicle(true)
        running.started, running.outputScale, stopped.outputScale = true, 0.5, stoppedScale
        a.externalPowerConnection, b.externalPowerConnection = stopped, running
        advance(stopped, 250)
        close(b.iAltAvail, 0, "stopped alternator supplies no current")
        close(a.rawSystemVoltageV, b.rawSystemVoltageV, "both ends of the leads share one voltage")
        return a.rawSystemVoltageV
    end
    close(jumpVoltage(1), jumpVoltage(0), "stopped alternator condition cannot regulate jumper voltage")
    ADS_VehiclePerformance.resolveEffect = originalResolve
end

local function solveJumpPair(preheatMs)
    local receiver, receiverSpec = makeVehicle(true)
    local source, sourceSpec = makeVehicle(true)
    receiverSpec.batterySoc, sourceSpec.batterySoc = 0.1, 0.9
    receiverSpec.externalPowerConnection, sourceSpec.externalPowerConnection = source, receiver
    if preheatMs > 0 then
        receiverSpec.glowPlugActive = true
        receiverSpec.glowPlugCycle = {
            startedAt = g_currentMission.time + 250 - preheatMs, durationMs = 12000, currentA = glowPlugA
        }
    end
    advance(receiver, 250)
    return E.getLabTelemetry(receiver), sourceSpec.batteryChargeAh, receiverSpec.rawSystemVoltageV
end
local idleJump, idleDonorAh = solveJumpPair(0)
local glowJump, glowDonorAh, glowJumpV = solveJumpPair(250)
local partialJump = solveJumpPair(125)
close(glowJump.loadA, idleJump.loadA + glowPlugA, "paired solve includes glow demand once")
close(partialJump.loadA, idleJump.loadA + glowPlugA * 0.5, "paired solve weights a short preheat interval")
assert(glowDonorAh < idleDonorAh, "jumper donor shares the preheat demand")
local solo, soloSpec = makeVehicle(true)
soloSpec.batterySoc, soloSpec.glowPlugActive = 0.1, true
soloSpec.glowPlugCycle = {startedAt = g_currentMission.time, durationMs = 12000, currentA = glowPlugA}
advance(solo, 250)
assert(glowJumpV > soloSpec.rawSystemVoltageV, "jumper donor also raises loaded voltage for heating")

local timed, timedSpec = makeVehicle(true)
local initial = advance(timed, 1000)
local cycle = {startedAt = g_currentMission.time + 750, durationMs = 1500, currentA = glowPlugA}
timedSpec.glowPlugCycle, timedSpec.glowPlugActive = cycle, true
readings = advance(timed, 1000)
close(readings.loadA, initial.loadA + glowPlugA * 0.25, "first solve charges only the elapsed quarter second")
cycle.stoppedAt = g_currentMission.time + 100
timedSpec.glowPlugActive = false
readings = advance(timed, 1000)
close(readings.loadA, initial.loadA + glowPlugA * 0.1, "early crank keeps the draw before the cutoff")
readings = advance(timed, 1000)
close(readings.loadA, initial.loadA, "expired draw does not recur on subsequent solves")

timedSpec.glowPlugCycle = {startedAt = g_currentMission.time, durationMs = 3000, currentA = glowPlugA}
timedSpec.glowPlugActive = true
advance(timed, 2500)
readings = advance(timed, 1000)
close(readings.loadA, initial.loadA + glowPlugA * 0.5, "last solve stops billing exactly at automatic cutoff")

E.writeStream(preheating, stream)
E.readStream(client, stream)
assert(#stream == 0 and clientSpec.glowPlugActive, "joining client sees an active preheat")
assert(not clientSpec.glowPlugReady)
preheatingSpec.glowPlugReady = true
E.writeStream(preheating, stream)
E.readStream(client, stream)
assert(#stream == 0 and clientSpec.glowPlugReady and clientSpec.glowPlugActive, "join in READY")
preheatingSpec.glowPlugActive = false
preheatingSpec.glowPlugReady = false
E.writeUpdateStream(preheating, stream, preheatingSpec.adsDirtyFlag_electrical)
E.readUpdateStream(client, stream)
assert(#stream == 0 and clientSpec.glowPlugActive, "electrical dirty updates leave the event-driven state alone")
E.writeStream(preheating, stream)
E.readStream(client, stream)
assert(#stream == 0 and not clientSpec.glowPlugActive, "joining after cutoff sees the inactive glow state")
assert(not clientSpec.glowPlugReady)

-- One 500 ms pulse at the end of each 2 s READY period. Charge exactly
-- once across arbitrary electrical ticks, even when cranking mid-pulse.
local function gridDemand(steps, cutoff)
    local machine, spec = makeVehicle(true)
    local baseline = advance(machine, 1000).loadA
    local start = g_currentMission.time
    spec.glowPlugCycle = {intake = true, startedAt = start, durationMs = 5000,
        readyUntil = start + 15000, currentA = 135, stoppedAt = cutoff and start + cutoff}
    local total = 0
    for _, ms in ipairs(steps) do
        total = total + (advance(machine, ms).loadA - baseline) * ms / 135
    end
    return total
end
close(gridDemand({16000}), 7500, "full heating and five pulses across one solve")
close(gridDemand({4900, 130, 1020, 731, 1517, 789, 3302, 3581}), 7500, "uneven solves")
close(gridDemand({5200, 1300, 150, 500, 3000}, 6725), 5225, "cranking cuts pulse at 225 ms")
close(gridDemand({5000, 1500}), 5000, "first READY interval is unpowered")

print("ADS_ElectricalLabTest: electrical overrides, live solve, glow-plug load, save and replication passed")

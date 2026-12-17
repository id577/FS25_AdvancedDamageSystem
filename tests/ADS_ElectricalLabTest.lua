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
close(readings.loadA, 100 + config.IDLE_CURRENT_A * 2, "fixed extra current drains the connected parked bus")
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
assert(readings.batterySoc < 0.5 and readings.batteryTempC >= 25)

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
assert(warmed.batteryTempC >= 50, "vehicle-specific ambient override enters battery heating")

spec.consumables.battery.installed = false
assert(not E.setLabOverride(vehicle, "batteryTempC", -40))
assert(E.getLabReading(vehicle, "batteryTempC") == nil)
assert(E.setLabOverride(vehicle, "alternatorRatedA", 0))

print("ADS_ElectricalLabTest: electrical overrides, live solve, save and replication passed")

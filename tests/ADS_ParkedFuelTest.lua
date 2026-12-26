-- Server tank temperature follows parked game time and survives a save.
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")
local VehicleState = ADS_VehicleState

-- TypeManager may register listeners before initSpecialization installs
-- compatibility aliases. FS25 rejects a missing method at registration.
local listeners = {}
SpecializationUtil = {registerEventListener = function(vehicleType, name, class)
    assert(type(class[name]) == "function", "missing listener at startup: " .. name)
    assert(vehicleType[name] == nil, "duplicate listener: " .. name)
    vehicleType[name] = class
end}
AdvancedDamageSystem.registerEventListeners(listeners)
SpecializationUtil = nil
local fuelListener = assert(listeners.onFillUnitFillLevelChanged)

local function makeVehicle(isServer, temperature)
    return {isServer = isServer, spec_AdvancedDamageSystem = {
        fuelState = {temperature = temperature, level = 0.6, currentUsageRatio = 0}
    }}
end

local function makeXml()
    local values = {}
    return {
        setValue = function(_, key, value) values[key] = value end,
        getValue = function(_, key) return values[key] end,
        hasProperty = function(_, key) return values[key] ~= nil end
    }
end

local function near(actual, expected, message)
    assert(type(actual) == "number" and math.abs(actual - expected) < 1e-8,
        message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

local key = "vehicle.AdvancedDamageSystem"
local fuelKey = key .. "#fuelTemperature"
local vehicle = makeVehicle(true, 32)
local spec = vehicle.spec_AdvancedDamageSystem
local tauSeconds = 1.99 * 3600 -- 60% full
VehicleState.advanceParkedFuelTemperature(vehicle, tauSeconds, -12, -12)
near(spec.fuelState.temperature, -12 + 44 * math.exp(-1), "tank cooling over one game-time constant")
assert(spec.fuelState.level == 0.6 and spec.fuelState.currentUsageRatio == 0)

local probed = makeVehicle(true, 32)
VehicleState.updateRoomFuelTemperature(probed, tauSeconds, -12, false)
near(probed.spec_AdvancedDamageSystem.fuelState.temperature, spec.fuelState.temperature,
    "parked tank in the room probe uses the same thermal time constant")

local split = makeVehicle(true, 0)
local whole = makeVehicle(true, 0)
VehicleState.advanceParkedFuelTemperature(split, 3600, -20, 0)
VehicleState.advanceParkedFuelTemperature(split, 3600, 0, 20)
VehicleState.advanceParkedFuelTemperature(whole, 7200, -20, 20)
near(split.spec_AdvancedDamageSystem.fuelState.temperature, whole.spec_AdvancedDamageSystem.fuelState.temperature,
    "split and uninterrupted cooling through a linear air change agree")

local save = makeXml()
VehicleState.saveState(vehicle, save, key)
local reloaded = makeVehicle(true)
VehicleState.loadState(reloaded, save, key)
local reloadedFuel = reloaded.spec_AdvancedDamageSystem.fuelState
near(reloadedFuel.temperature, spec.fuelState.temperature, "warm tank survives a reload")
VehicleState.advanceParkedFuelTemperature(reloaded, tauSeconds, -12, -12)
near(reloadedFuel.temperature, -12 + 44 * math.exp(-2), "reloaded tank continues cooling")

spec.roomProbe = {fuelTemperature = 0}
VehicleState.saveState(vehicle, save, key)
VehicleState.loadState(reloaded, save, key)
near(reloadedFuel.temperature, 0, "room probe saves the original measured temperature, including zero")

spec.roomProbe = {}
save = makeXml()
VehicleState.saveState(vehicle, save, key)
assert(not save:hasProperty(fuelKey), "room probe leaves an originally unmeasured tank unmeasured")
VehicleState.loadState(reloaded, save, key)
assert(reloadedFuel.temperature == nil, "old saves leave the tank unmeasured until the first thermal step")
VehicleState.advanceParkedFuelTemperature(reloaded, tauSeconds, -14, -14)
near(reloadedFuel.temperature, -14, "unmeasured tank starts at ambient")

for _, point in ipairs({{0.1, 1.30}, {0.25, 1.50}, {0.5, 1.85}, {0.75, 2.20}, {1, 2.55}}) do
    local tank = makeVehicle(true, -20)
    tank.spec_AdvancedDamageSystem.fuelState.level = point[1]
    VehicleState.advanceParkedFuelTemperature(tank, 3600, 20, 20)
    near(tank.spec_AdvancedDamageSystem.fuelState.temperature, 20 - 40 * math.exp(-1 / point[2]),
        "warming at tank fraction " .. point[1])
end

FillType = {DIESEL = 1, RED_DIESEL = 2, DEF = 3}
local env = {currentMonotonicDay = 1, dayTime = 0}
g_currentMission = {environment = env}
VehicleState.installCompatibilityAliases()
local function makeTank(temperature, liters, kind)
    local tank = makeVehicle(true, temperature)
    local state = tank.spec_AdvancedDamageSystem
    state.heatedRoom = {temperature = -10}
    state.fuelState.needsLevelSample = true
    tank.getConsumerFillUnitIndex = function(_, id) if id == kind then return 2 end end
    tank.getFillUnitFillLevel = function(self, index) assert(index == 2) return self.liters end
    tank.getFillUnitCapacity = function() return 100 end
    tank.getIsSynchronized = function(self) return not self.loading end
    tank.getIsMotorStarted = function(self) return self.running end
    tank.getIsADSExcluded = function(self) return self.excluded end
    tank.liters = liters
    function tank:deliver(amount, requested)
        self.liters = self.liters + amount
        fuelListener.onFillUnitFillLevelChanged(self, 2, requested or amount, kind, nil, nil, amount)
    end
    ADS_Thermal.resetParkedClock(tank)
    return tank, state.fuelState
end

local tank, fuel = makeTank(30, 25, FillType.DIESEL)
env.dayTime = 3600000
tank:deliver(50)
local mixed = -10 + 40 * math.exp(-1 / 1.50) / 3
near(fuel.temperature, mixed, "only the original 25 L cooled before refilling")
near(fuel.level, 0.75, "refill refreshes the parked level immediately")
assert(tank.spec_AdvancedDamageSystem.parkedThermalMs == 86400000, "pump leaves the fleet clock alone")
env.dayTime = 7200000
ADS_Thermal.flushParked(tank)
near(fuel.temperature, -10 + (mixed + 10) * math.exp(-1 / 2.20), "next tick integrates only the remaining time")

local red, redFuel = makeTank(30, 25, FillType.RED_DIESEL)
red:deliver(25)
red:deliver(50, 100)
near(redFuel.temperature, 0, "red diesel mixes actual deliveries including a partial final fill")
red:deliver(-75)
near(redFuel.temperature, 0, "draining leaves the remaining temperature unchanged")
near(redFuel.level, 0.25, "draining changes subsequent inertia")
red:deliver(-25)
red:deliver(10)
near(redFuel.temperature, -10, "empty tank adopts delivery temperature")
local active, activeFuel = makeTank(-30, 50, FillType.DIESEL)
active.running = true
active:deliver(50)
near(activeFuel.temperature, -20, "refill warms a colder tank while running")

local idle, idleFuel = makeTank(30, 50, FillType.DIESEL)
env.dayTime = env.dayTime + 3600000
ADS_Thermal.flushParked(idle)
near(idleFuel.temperature, -10 + 40 * math.exp(-1 / 1.85), "first parked tick reads the native volume")
local original = idleFuel.temperature
local event = AdvancedDamageSystem.onFillUnitFillLevelChanged
event(idle, 1, 20, FillType.DIESEL, nil, nil, 20)
event(idle, 2, 20, FillType.DEF, nil, nil, 20)
event(idle, 2, 20, FillType.DIESEL, nil, nil, 0)
idle.loading = true
idle:deliver(10)
idle.loading, idle.excluded = false, true
idle:deliver(10)
idle.excluded, idle.isServer = false, false
idle:deliver(10)
near(idleFuel.temperature, original, "other units, DEF, rejected fills, load, exclusion and clients are ignored")

-- A continuous pump settles the old fuel between deliveries. A delayed main
-- tick must neither age the fresh fuel twice nor advance unrelated nodes early.
local pump, pumpFuel = makeTank(30, 25, FillType.DIESEL)
local pumpSpec = pump.spec_AdvancedDamageSystem
pumpSpec.rawEngineTemperature, pumpSpec.engineTemperature = 80, 80
local difference = 40
for i = 1, 60 do
    env.dayTime = env.dayTime + 1000
    local oldLiters = pump.liters
    local tau = 1.85 + (oldLiters / 100 - 0.5) * 1.4
    difference = difference * math.exp(-1 / (3600 * tau)) * oldLiters / (oldLiters + 1)
    pump:deliver(1)
end
near(pumpSpec.rawEngineTemperature, 80, "continuous pumping does not run other thermal nodes")
ADS_Thermal.flushParked(pump)
near(pumpFuel.temperature, -10 + difference, "one minute of continuous pumping")
near(pumpSpec.rawEngineTemperature, -10 + 90 * math.exp(-60 / (3600 * 3.2)), "normal engine schedule")
local mixedSave = makeXml()
VehicleState.saveState(pump, mixedSave, key)
VehicleState.loadState(reloaded, mixedSave, key)
near(reloadedFuel.temperature, pumpFuel.temperature, "mixed temperature survives reload")

local missing, missingFuel = makeTank(30, 25, FillType.DIESEL)
local queries = 0
missing.getFillUnitCapacity = function() queries = queries + 1 return 0 end
for i = 1, 10 do VehicleState.advanceParkedFuelTemperature(missing, 360, -10, -10) end
near(missingFuel.temperature, -10 + 40 * math.exp(-1 / 1.85), "unknown tank uses reference inertia")
assert(queries == 1, "leave retries to scheduled fuel snapshots")

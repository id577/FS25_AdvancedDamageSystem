-- Cross-module temperature initialization, including the first server room lookup.
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
local env = {currentDay = 1, dayTime = 0, weather = {forecast = {
    getCurrentWeather = function() return {temperature = -20} end
}}}
g_currentMission = {time = 0, missionInfo = {timeScale = 1}, environment = env}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")
local T, E, V = ADS_Thermal, ADS_Electrical, ADS_VehicleState

local function makeXml(values)
    return {
        hasProperty = function(_, key) return values[key:match("#(.+)")] ~= nil end,
        getValue = function(_, key, default)
            local value = values[key:match("#(.+)")]
            if value == nil then return default end
            return value
        end,
        setValue = function(_, key, value) values[key:match("#(.+)")] = value end
    }
end

local function loadVehicle(values, room, removed, client)
    local s = {
        adsVehicleCapabilities = {}, components = {}, fuelState = {level = 0.5},
        consumables = {battery = {installed = not removed, health = 1, tier = "ORIGINAL"}},
        adsDirtyFlag_electrical = 1, adsDirtyFlag_thermal = 2
    }
    local v = {
        isServer = not client, spec_AdvancedDamageSystem = s, adsSeparateHydraulicCircuit = true,
        getIsMotorStarted = function() return false end,
        getIsADSExcluded = function(self) return self.excluded == true end,
        dirty = {}, raiseDirtyFlags = function(self, flag) self.dirty[flag] = true end
    }
    T.initializeState(v)
    E.initializeState(v)
    local restore
    if values then
        local xml = makeXml(values)
        V.loadState(v, xml, "v")
        T.loadState(v, xml, "v")
        restore = E.loadState(v, xml, "v")
    end
    if room then s.heatedRoom = {temperature = room} end
    T.finalizeLoadedState(v)
    E.finalizeLoadedState(v, restore)
    T.initializeSyncState(v)
    E.initializeSyncState(v)
    return v, s
end

local function checkNodes(s, engine, transmission, hydraulic, battery, fuel)
    assert(s.engineTemperature == engine and s.rawEngineTemperature == engine, "engine")
    assert(s.transmissionTemperature == transmission and s.rawTransmissionTemperature == transmission, "transmission")
    assert(s.hydraulicOilTemperature == hydraulic and s.rawHydraulicOilTemperature == hydraulic, "hydraulics")
    assert(s.batteryTempC == battery, "battery")
    assert(s.fuelState.temperature == fuel, "fuel")
end

local function enterRoom(v, temperature)
    T.flushParked(v, true)
    v.spec_AdvancedDamageSystem.heatedRoom = {temperature = temperature}
    T.resetParkedClock(v)
end

local v, s = loadVehicle()
checkNodes(s, -20, -20, -20, -20, -20)
local coldAh = s.batteryChargeAh
assert(coldAh > 0)
v, s = loadVehicle({}, 12)
checkNodes(s, 12, 12, 12, 12, 12)
assert(s.batteryChargeAh > coldAh)
v, s = loadVehicle({engineTemperature = 0, transmissionTemperature = 42, batterySoc = 0.6,
    fuelTemperature = 0, batteryTerminalsDisconnected = true})
checkNodes(s, 0, 42, 42, -20, 0)
coldAh = s.batteryChargeAh
enterRoom(v, 12)
checkNodes(s, 0, 42, 42, 12, 0)
assert(s.batteryTerminalsDisconnected and s.batterySoc == 0.6 and s.batteryChargeAh > coldAh)
assert(v.dirty[1] and not v.dirty[2], "only available charge changed")

local saved = {}
for _, owner in ipairs({V, T, E}) do owner.saveState(v, makeXml(saved), "v") end
v, s = loadVehicle(saved, 27)
checkNodes(s, 0, 42, 42, 12, 0)
assert(s.batterySoc == 0.6 and s.batteryChargeAh == saved.batteryChargeAh)
v, s = loadVehicle({engineTemperature = -80, transmissionTemperature = -99,
    hydraulicOilTemperature = 51, batteryTempC = 0, batterySoc = 0, fuelTemperature = math.huge})
enterRoom(v, 14)
checkNodes(s, -80, 14, 51, 0, 14)
assert(s.batteryChargeAh == 0 and s.batterySoc == 0 and v.dirty[2] and not v.dirty[1])
v, s = loadVehicle({engineTemperature = 0/0, transmissionTemperature = math.huge,
    hydraulicOilTemperature = -99, batteryTempC = -math.huge, fuelTemperature = 0/0}, 9)
checkNodes(s, 9, 9, 9, 9, 9)
s.fuelState.temperature = 0/0
V.advanceParkedFuelTemperature(v, 30, 7, 7)
assert(s.fuelState.temperature == 7)
s.fuelState.temperature = math.huge
V.updateFuelTemperature(v, 1000, false, 5)
assert(s.fuelState.temperature == 5)

v, s = loadVehicle({batteryTempC = 22, batterySoc = 0.6, batteryChargeAh = 80}, nil, true)
env.dayTime = env.dayTime + 100
enterRoom(v, 15)
checkNodes(s, 15, 15, 15, nil, 15)
assert(s.batteryChargeAh == 0 and s.batterySoc == 0)
enterRoom(v, 25)
checkNodes(s, 15, 15, 15, nil, 15)

-- A real parked interval, driver entry or exclusion ends the initial lookup window.
for _, action in ipairs({
    function(vehicle) env.dayTime = env.dayTime + 3600000 T.flushParked(vehicle) end,
    function(vehicle) AdvancedDamageSystem.onEnterVehicle(vehicle, true) end,
    function(vehicle)
        vehicle.excluded = true
        T.resetParkedClock(vehicle)
        vehicle.excluded = false
        T.resetParkedClock(vehicle)
    end
}) do
    v, s = loadVehicle()
    action(v)
    enterRoom(v, 18)
    checkNodes(s, -20, -20, -20, -20, -20)
end
v, s = loadVehicle(nil, nil, false, true)
assert(not s.initialThermalReadings and not s.parkedThermalMs and s.batteryChargeAh == nil)
print("ADS_ThermalLoadTest: PASS")

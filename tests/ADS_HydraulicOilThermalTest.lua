-- Separate hydraulic oil node (ADS_Thermal): which machines get it, warm-up at
-- idle and at work, tank size, engine off, save/load and the network stream.
-- Run: python tests/run_tests.py ADS_HydraulicOilThermalTest.lua
local checks = 0
local function check(condition, message)
    checks = checks + 1
    if not condition then error(message, 2) end
end
local function equal(actual, expected, message)
    check(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function near(actual, expected, tolerance, message)
    check(math.abs(actual - expected) <= tolerance, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
AdvancedDamageSystem = {
    isFiniteNumber = function(value)
        return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
    end,
    getVehicleCapability = function(vehicle, name)
        return name == "hydraulicsEnabled" and vehicle.hydraulicsEnabled ~= false
    end,
    getIsElectricVehicle = function() return false end,
    hasCVTTransmission = function() return false end,
    hasCVTAddon = function() return false end,
    TRANSMISSION_TYPES = {MANUAL = "manual", VARIABLE = "variable", CVT = "variable"}
}
ADS_Components = {hasComponent = function(vehicle, id) return id == "mainHydraulicPump" and vehicle.hasPump ~= false end}
ADS_VehiclePerformance = {
    resolveEffect = function() return nil end,
    getEffectRuntime = function() return nil end
}
ADS_VehicleProfile = {
    HYDRAULIC_FIELDS = {sharedTransmissionCircuit = "boolean", pumpType = "string"},
    getObjectCatalogValue = function(object, path)
        local value = object.catalog ~= nil and object.catalog[path] or nil
        return value, value ~= nil and "catalog:vehicle" or nil
    end,
    getFluidCapacityFamily = function(vehicle) return vehicle.family end,
    getFluidCapacity = function(vehicle, key) return key == "hydraulicOil" and (vehicle.hydraulicLiters or 0) or 0 end,
    getThermostatType = function() return "electronic" end,
    getTransmissionType = function() return "manual" end,
    getCoolingFanDrive = function() return "electronic" end
}
local ambient = 15
g_currentMission = {environment = {weather = {forecast = {
    getCurrentWeather = function() return {temperature = ambient} end
}}}}
g_sleepManager = {isSleeping = false}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Hydraulic.lua")
dofile("scripts/core/ADS_Thermal.lua")
local T = ADS_Thermal
local H = ADS_Hydraulic

local function makeVehicle(options)
    local motor = {
        getMaxRpm = function() return 2200 end,
        getLastModulatedMotorRpm = function(self) return 800 + 1400 * self.rpmRatio end,
        rpmRatio = options.rpm or 0
    }
    local vehicle = {
        isServer = true, family = options.family, catalog = options.catalog,
        hydraulicLiters = options.liters or 100, hydraulicsEnabled = options.hydraulicsEnabled,
        motorStarted = options.motorStarted ~= false,
        spec_AdvancedDamageSystem = {year = 2020, radiatorClogging = 0, dynamicMotorLoad = options.load or 0,
            adsVehicleCapabilities = {},
            consumables = {coolant = {level = 1, quality = 1, tier = "ORIGINAL"}}},
        getMotor = function() return motor end,
        getIsMotorStarted = function(self) return self.motorStarted end,
        getMotorRpmPercentage = function() return motor.rpmRatio end,
        getMotorLoadPercentage = function() return options.load or 0 end,
        getLastSpeed = function() return options.speed or 0 end
    }
    T.initializeState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.engineTemperature, spec.rawEngineTemperature = ambient, ambient
    spec.transmissionTemperature, spec.rawTransmissionTemperature = ambient, ambient
    vehicle.updateEngineThermalModel = T.updateEngineThermalModel
    vehicle.updateTransmissionThermalModel = T.updateTransmissionThermalModel
    return vehicle
end

local function step(vehicle)
    T.updateThermalSystems(vehicle, 250, false)
    T.getSmoothedTemperature(vehicle, 250)
end

-- Seconds until the raw hydraulic oil reaches each temperature (nil: not within the limit).
local function warmUp(vehicle, targets, seconds)
    local reached = {}
    for index = 1, seconds * 4 do
        step(vehicle)
        local temperature = vehicle.spec_AdvancedDamageSystem.rawHydraulicOilTemperature
        for _, target in ipairs(targets) do
            if reached[target] == nil and temperature ~= nil and temperature >= target then
                reached[target] = index / 4
            end
        end
    end
    return reached
end

-- ----------------------------------------------------------
--                    WHICH MACHINES
-- ----------------------------------------------------------

check(H.getSharedCircuitEstimate("tractor") and H.getSharedCircuitEstimate("heavyTractor")
    and H.getSharedCircuitEstimate("light"), "tractors and light vehicles share by default")
check(not H.getSharedCircuitEstimate("loader") and not H.getSharedCircuitEstimate("harvester")
    and not H.getSharedCircuitEstimate("telehandler") and not H.getSharedCircuitEstimate("truck")
    and not H.getSharedCircuitEstimate("agricultural"), "other machines are separate by default")
check(H.getSharedCircuitEstimate(nil), "an unresolved family keeps the shared circuit")

local tractor = makeVehicle({family = "tractor"})
equal(H.hasSeparateCircuit(tractor), false, "uncatalogued tractor shares the transmission oil")
local fendt = makeVehicle({family = "tractor", catalog = {["hydraulics.sharedTransmissionCircuit"] = false}})
equal(H.hasSeparateCircuit(fendt), true, "catalog declares a separate tractor circuit")
local loader = makeVehicle({family = "loader"})
equal(H.hasSeparateCircuit(loader), true, "a wheel loader has separate hydraulics")
H.setOverride(loader, "sharedTransmissionCircuit", true)
equal(H.hasSeparateCircuit(loader), false, "an override resets the cached circuit")
H.clearOverrides(loader)
equal(H.hasSeparateCircuit(loader), true, "clearing the override restores the circuit")
equal(H.hasSeparateCircuit(makeVehicle({family = "truck", hydraulicsEnabled = false})), false,
    "no work hydraulics, no separate node")
local unresolved = makeVehicle({family = nil})
equal(H.hasSeparateCircuit(unresolved), false, "an unresolved profile has no node yet")
equal(unresolved.adsSeparateHydraulicCircuit, nil, "an unresolved profile is not cached")
local pumpData = H.resolvePump(makeVehicle({family = "harvester"}))
equal(pumpData.sharedTransmissionCircuit, false, "resolvePump reports the family estimate")
equal(pumpData.sources.sharedTransmissionCircuit, "estimate", "estimate source")

-- A shared circuit never starts the node; its oil temperature stays the transmission one.
for _ = 1, 40 do step(tractor) end
equal(tractor.spec_AdvancedDamageSystem.hydraulicOilTemperature, nil, "shared circuit has no oil node")

-- ----------------------------------------------------------
--                       WARM-UP
-- ----------------------------------------------------------

local idle = makeVehicle({family = "loader", liters = 100})
local idleTimes = warmUp(idle, {25, 30}, 600)
check(idleTimes[25] ~= nil and idleTimes[25] >= 70 and idleTimes[25] <= 220,
    "idle warm-up to 25 C takes about two minutes: " .. tostring(idleTimes[25]))
check(idleTimes[30] ~= nil and idleTimes[30] >= 130 and idleTimes[30] <= 360,
    "idle warm-up to 30 C takes about three minutes: " .. tostring(idleTimes[30]))
local idleSpec = idle.spec_AdvancedDamageSystem
for _ = 1, 20 * 240 do step(idle) end
check(idleSpec.rawHydraulicOilTemperature > 32 and idleSpec.rawHydraulicOilTemperature < 60,
    "idle settles between 32 and 60 C: " .. tostring(idleSpec.rawHydraulicOilTemperature))
check(idleSpec.hydraulicOilTemperature ~= nil, "the smoothed temperature follows the node")
near(H.getOilTemperature(idle, {sharedTransmissionCircuit = false}), idleSpec.hydraulicOilTemperature, 1e-9,
    "the simulation reads the node")
check(idleSpec.debugData.hydraulicOilTemp.coldness < 0.2, "warm oil has little cold idle heat")

local revved = makeVehicle({family = "loader", liters = 100, rpm = 1.0})
local revvedTimes = warmUp(revved, {25}, 600)
check(revvedTimes[25] ~= nil and revvedTimes[25] < idleTimes[25], "higher rpm warms the oil faster")

local bigTank = makeVehicle({family = "loader", liters = 250})
local bigTimes = warmUp(bigTank, {25}, 900)
check(bigTimes[25] ~= nil and bigTimes[25] > idleTimes[25] * 1.5, "a bigger tank warms slower")
near(T.getHydraulicOilMass(bigTank), 2.5, 1e-9, "tank mass is capped")
near(T.getHydraulicOilMass(makeVehicle({family = "loader", liters = 0})), 1, 1e-9,
    "an unknown tank uses the reference mass")

-- Simulation heat for the separate node is not scaled by engine power.
local simulation = {pump = {enginePowerKw = 200}, pumpLossHeatKw = 2, valveHeatKw = 0}
local scaledHeat = T.getHydraulicSimulationHeat(simulation)
local unscaledHeat = T.getHydraulicSimulationHeat(simulation, true)
near(unscaledHeat, 2 * ADS_Config.THERMAL.HYDRAULIC.HEAT_PER_KW, 1e-9, "unscaled pump heat")
near(scaledHeat, unscaledHeat * 0.5, 1e-9, "transmission heat stays scaled by power")

-- Engine off: slow cooling, never below ambient.
idle.motorStarted = false
local hotTemperature = idleSpec.rawHydraulicOilTemperature
for _ = 1, 60 * 4 do step(idle) end
check(idleSpec.rawHydraulicOilTemperature < hotTemperature, "a stopped machine cools")
check(idleSpec.rawHydraulicOilTemperature > hotTemperature - 10, "without circulation it cools slowly")
for _ = 1, 600 * 4 do step(idle) end
check(idleSpec.rawHydraulicOilTemperature >= ambient, "never below ambient")

-- ----------------------------------------------------------
--                  SAVE / LOAD AND STREAM
-- ----------------------------------------------------------

local function makeXml()
    local values = {}
    return {
        values = values,
        setValue = function(_, key, value) values[key] = value end,
        getValue = function(_, key, default)
            if values[key] == nil then return default end
            return values[key]
        end
    }
end

local saved = makeVehicle({family = "loader"})
local savedSpec = saved.spec_AdvancedDamageSystem
for _ = 1, 40 do step(saved) end
savedSpec.hydraulicOilTemperature, savedSpec.hydraulicOilCoolerFlow = 47.5, 0.25
local xml = makeXml()
T.saveState(saved, xml, "v")
equal(xml.values["v#hydraulicOilTemperature"], 47.5, "node temperature saved")
local loaded = makeVehicle({family = "loader"})
T.loadState(loaded, xml, "v")
T.finalizeLoadedState(loaded)
equal(loaded.spec_AdvancedDamageSystem.hydraulicOilTemperature, 47.5, "node temperature loaded")
equal(loaded.spec_AdvancedDamageSystem.rawHydraulicOilTemperature, 47.5, "raw follows the loaded value")
equal(loaded.spec_AdvancedDamageSystem.hydraulicOilCoolerFlow, 0.25, "cooler bypass loaded")

local sharedXml = makeXml()
T.saveState(tractor, sharedXml, "v")
equal(sharedXml.values["v#hydraulicOilTemperature"], nil, "a shared circuit saves no node")

-- An old save of a separate machine starts the node from the transmission oil.
local legacy = makeVehicle({family = "loader"})
legacy.spec_AdvancedDamageSystem.transmissionTemperature = 60
legacy.spec_AdvancedDamageSystem.rawTransmissionTemperature = 60
T.updateThermalSystems(legacy, 250, false)
check(math.abs(legacy.spec_AdvancedDamageSystem.rawHydraulicOilTemperature - 60) < 1,
    "a new node starts from the transmission oil")

local queue, readIndex = {}, 0
local function push(value) queue[#queue + 1] = value; return value end
local function pop() readIndex = readIndex + 1; return queue[readIndex] end
streamWriteFloat32, streamWriteUInt8, streamWriteBool = function(_, v) push(v) end, function(_, v) push(v) end,
    function(_, v) return push(v) end
streamReadFloat32, streamReadUInt8, streamReadBool = pop, pop, pop

T.writeStream(saved, 1)
local client = makeVehicle({family = "loader"})
client.isServer = false
T.readStream(client, 1, true)
equal(readIndex, #queue, "stream reads exactly what was written")
near(client.spec_AdvancedDamageSystem.rawHydraulicOilTemperature, savedSpec.rawHydraulicOilTemperature, 1e-6,
    "client receives the node temperature")
near(client.spec_AdvancedDamageSystem.hydraulicOilCoolerFlow, 0.25, 1e-6, "client receives the cooler bypass")

queue, readIndex = {}, 0
T.writeStream(tractor, 1)
T.readStream(client, 1, false)
equal(readIndex, #queue, "stream without a node is symmetric")
equal(client.spec_AdvancedDamageSystem.hydraulicOilTemperature, nil, "client drops a removed node")

print(string.format("ADS_HydraulicOilThermalTest: PASS (%d checks)", checks))

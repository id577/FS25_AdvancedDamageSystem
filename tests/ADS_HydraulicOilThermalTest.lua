-- Separate hydraulic oil node (ADS_Thermal): which machines get it, warm-up at
-- idle and at work, catalog duty scenarios in both circuits, save/load and stream.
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
        local value = object.catalog and object.catalog[path]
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

-- A thermal substep shares its inputs across coolers. Changes between steps
-- must take effect immediately, even when the previous circuit was shared.
do
    local v = makeVehicle({family = "tractor", rpm = 0.75, load = 0.8})
    local spec = v.spec_AdvancedDamageSystem
    local function sample(dt, expectedSteps, separate, clogging, running)
        v.motorStarted = running
        spec.radiatorClogging = clogging
        local dirtCalls, circuitCalls = 0, 0
        debug.sethook(function()
            local info = debug.getinfo(2, "nf")
            if info.name == "getRadiatorDirtFactor" then dirtCalls = dirtCalls + 1 end
            if info.func == T.hasHydraulicOilNode then circuitCalls = circuitCalls + 1 end
        end, "c")
        T.updateThermalSystems(v, dt, not running)
        debug.sethook()
        equal(circuitCalls, expectedSteps, "one circuit check per thermal substep")
        equal(dirtCalls, running and expectedSteps or 0, "one dirt calculation per running substep")
        equal(spec.rawHydraulicOilTemperature ~= nil, separate, "current hydraulic circuit")
        local factor = T.getRadiatorCoolingMultiplier(clogging)
        if running then equal(spec.debugData.engineTemp.radiatorDirtFactor, factor, "engine dirt") end
        if separate then
            equal(spec.debugData.hydraulicOilTemp.dirtFactor, running and factor or 1, "hydraulic dirt")
        end
    end
    local dt = ADS_Config.MAIN.UPDATE_DELAY
    sample(dt, 1, false, 0.3, true)
    H.setOverride(v, "sharedTransmissionCircuit", false)
    sample(3 * dt, 3, true, 0.9, true)
    sample(2000, 1, true, 1, false)
    H.clearOverrides(v)
    sample(dt, 1, false, 0, true)
end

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

-- The common cooler also serves the gearbox, independent of engine size.
local sample = {pumpHeat = 0.2, spillHeat = 0.3, loweringHeat = 0.1}
near(T.getHydraulicSimulationHeat(sample, true), 0.6, 1e-9, "separate heat in cooler fractions")
check(T.getHydraulicSimulationHeat(sample, false) < 0.6, "shared heat uses only the allocated cooler capacity")

-- Exercise the actual card data path: all three nonzero sources are shown,
-- then cleared together when the engine stops. No GUI or renderer is mocked in.
local cardVehicle = makeVehicle({family = "loader"})
local cardSpec = cardVehicle.spec_AdvancedDamageSystem
cardSpec.rawHydraulicOilTemperature = 70
cardSpec.hydraulicState = {isRunning = true, pumpHeat = 0.17, spillHeat = 0.31, loweringHeat = 0.22}
g_i18n = {getText = function(_, key) return key end}
for _, running in ipairs({true, false}) do
    T.updateHydraulicOilThermalModel(cardVehicle, 250, cardSpec, running, 1, 20, 0)
    local entry = T.getHydraulicOilDebugEntry(cardVehicle, cardSpec)
    for i, value in ipairs({0.17, 0.31, 0.22}) do
        near(entry.heatSources[i].value, running and value or 0, 1e-9, "card shows integrated source " .. i)
    end
end

-- Engine off: slow cooling, never below ambient.
idle.motorStarted = false
local hotTemperature = idleSpec.rawHydraulicOilTemperature
for _ = 1, 60 * 4 do step(idle) end
check(idleSpec.rawHydraulicOilTemperature < hotTemperature, "a stopped machine cools")
check(idleSpec.rawHydraulicOilTemperature > hotTemperature - 10, "without circulation it cools slowly")
for _ = 1, 600 * 4 do step(idle) end
check(idleSpec.rawHydraulicOilTemperature >= ambient, "never below ambient")

-- ----------------------------------------------------------
--                   THERMAL SCENARIOS
-- ----------------------------------------------------------

ADS_VehicleCatalog = {vehicles = {}}
dofile("scripts/core/catalog/tractorsS.lua")
dofile("scripts/core/catalog/loaders.lua")
dofile("scripts/core/catalog/harvesters.lua")
local machines = {
    {"Rex 4", "landini/seriesREX4/seriesREX4", "rearLift", 50},
    {"JCB 541-70", "jcb/series547/series547", "boomLift", 100},
    {"ROPA Tiger 6S", "ropa/tiger6S/tiger6S", "frontLift", 250}
}
local scenarios = {
    {name = "normal", load = 0.70, ambient = 20, flow = 0.65, driveLoad = 0.30},
    {name = "edge", load = 1, ambient = 20, bypass = 1, driveLoad = 0.54},
    {name = "harsh", load = 0.94, ambient = 32, dirt = 0.70, bypass = 0.84, driveLoad = 0.34},
    {name = "fault", load = 0.94, ambient = 32, dirt = 0.70, bypass = 0.84, driveLoad = 0.34, fault = true}
}

local function runScenario(machine, scenario, separate, direction)
    local config = ADS_Config.HYDRAULICS.SIMULATION
    local catalog = {}
    for key, value in pairs(ADS_VehicleCatalog.vehicles["basegame:data/vehicles/" .. machine[2] .. ".xml"].features.hydraulics) do
        catalog["hydraulics." .. key] = value
        ADS_VehicleProfile.HYDRAULIC_FIELDS[key] = type(value)
    end
    catalog["hydraulics.sharedTransmissionCircuit"] = not separate
    local vehicle = makeVehicle({family = "tractor", catalog = catalog, rpm = 1, liters = machine[4]})
    local spec = vehicle.spec_AdvancedDamageSystem
    local pump = H.resolvePump(vehicle)
    local loadKg = scenario.load * pump[machine[3]]
    local pressure = pump.relief * loadKg / pump[machine[3]]
    local flow = (scenario.flow or 0.08) * pump.maxFlow
    check(T.hasHydraulicOilNode(vehicle) == separate, "scenario configured the requested circuit")
    local limits = separate and ADS_Config.FACTORS.HYDRAULIC_OVERHEAT.SEPARATE or ADS_Config.FACTORS.HYDRAULIC_OVERHEAT.SHARED
    local threshold = limits.TEMPERATURE_THRESHOLD
    local temperatureField = separate and "rawHydraulicOilTemperature" or "rawTransmissionTemperature"
    -- Matched gearbox and traction duty isolate pump size in the shared-oil comparison.
    local driveLoad = scenario.driveLoad
    ADS_VehiclePerformance.resolveEffect = function(_, id)
        if scenario.fault then
            if id == "FAN_CLUTCH_MODIFIER" then return {value = -0.35} end
            if id == "HYDRAULIC_HEAT_MODIFIER" then return {value = 0.10} end
        end
    end
    spec.rawEngineTemperature = 90
    spec.coolingFan.engagement = 1
    spec.oilCoolerFlow, spec.hydraulicOilCoolerFlow = 1, 1
    local ratedTemperature = separate and ADS_Config.THERMAL.HYDRAULIC_OIL.OIL_COOLER_FULL_OPEN_TEMP
        or ADS_Config.THERMAL.TRANSMISSION.OIL_COOLER_FULL_OPEN_TEMP
    spec[temperatureField] = scenario.name == "normal" and ratedTemperature or threshold
    local function updateHydraulics()
        local raised = direction ~= "down"
        local consumers = {{functionId = "lift", direction = direction or "up", required = raised and pressure or config.LOWERING_PRESSURE_BAR,
            loadPressure = pressure, demand = raised and flow or flow * config.LOWERING_FLOW_SHARE.LIFT, loweringSpeed = 1}}
        if scenario.bypass then
            -- A high-flow, low-pressure branch on the same valve bank while the
            -- loaded branch holds pressure. A destroked LS pump *alone* will not do this.
            consumers[2] = {functionId = "motor", direction = "neutral", required = 0.02 * pump.relief,
                demand = scenario.bypass * pump.maxFlow}
        end
        local state = H.solve(pump, consumers, {rpm = pump.ratedRpm, oilTemperature = spec[temperatureField],
            pumpLeakage = scenario.fault and 0.16 or 0, valveLeakage = scenario.fault and 0.10 or 0,
            oilQuality = scenario.fault and 0.4 or 1, oilLevel = scenario.fault and 0.70 or 1})
        state.pump, state.isRunning = pump, true
        spec.hydraulicState = state
    end
    local function thermalStep()
        if separate then
            return T.updateHydraulicOilThermalModel(vehicle, 250, spec, true, 1, scenario.ambient, scenario.dirt or 0)
        end
        return T.updateTransmissionThermalModel(vehicle, 250, spec, true, driveLoad, 1, scenario.ambient,
            scenario.dirt or 0, false)
    end
    updateHydraulics()
    local dbg = thermalStep()
    local balanceRatio = dbg.totalHeat / dbg.totalCooling
    local label = machine[1] .. (separate and " separate " or " shared ") .. scenario.name
    if scenario.name == "normal" then
        check(balanceRatio <= 0.60, label .. " consumes at most 60% of rated cooling")
        if separate then near(dbg.totalCooling, 1, 1e-9, "clean cooler reference equals one") end
    end
    spec[temperatureField] = 60
    local snapshotTime = 0
    for _ = 1, 20 * 60 * 4 do
        snapshotTime = snapshotTime + 250
        while snapshotTime >= 200 do
            updateHydraulics()
            snapshotTime = snapshotTime - 200
        end
        dbg = thermalStep()
    end
    ADS_VehiclePerformance.resolveEffect = function() return nil end
    local temperature = spec[temperatureField]
    local critical = ADS_Config.FACTORS.HYDRAULIC_OVERHEAT.INDICATOR_CRITICAL_TEMPERATURE
    if scenario.name == "normal" then
        check(temperature < threshold, label .. " settles below yellow")
    elseif scenario.fault then
        check(temperature > critical, label .. " reaches red")
    else
        check(temperature >= threshold and temperature < critical, label .. " reaches yellow, not red")
    end
    return balanceRatio, temperature
end

for _, machine in ipairs(machines) do
    for _, separate in ipairs({true, false}) do
        local output, previous = {}, 0
        for _, scenario in ipairs(scenarios) do
            local ratio, temperature = runScenario(machine, scenario, separate)
            check(temperature > previous, "successive scenarios must get hotter")
            previous = temperature
            output[#output + 1] = string.format("%s %.1f%% / %.1f C", scenario.name, ratio * 100, temperature)
        end
        local ratio, temperature = runScenario(machine, scenarios[1], separate, "down")
        output[#output + 1] = string.format("lowering %.1f%% / %.1f C", ratio * 100, temperature)
        print(machine[1] .. (separate and " separate: " or " shared: ") .. table.concat(output, " | "))
    end
end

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
savedSpec.testLabFrozenTemperatures = {rawHydraulicOilTemperature = true, rawEngineTemperature = true}
T.saveState(saved, xml, "v")
equal(xml.values["v#hydraulicOilTemperature"], 47.5, "node temperature saved")
local loaded = makeVehicle({family = "loader"})
loaded.spec_AdvancedDamageSystem.testLabFrozenTemperatures = {rawEngineTemperature = true}
T.loadState(loaded, xml, "v")
equal(loaded.spec_AdvancedDamageSystem.testLabFrozenTemperatures, nil, "a loaded save resumes temperature simulation")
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

local held = makeVehicle({family = "loader", load = 0.8})
local hs = held.spec_AdvancedDamageSystem
hs.rawEngineTemperature, hs.engineTemperature = -12.5, -12.5
hs.rawTransmissionTemperature, hs.transmissionTemperature = 95, 95
hs.rawHydraulicOilTemperature, hs.hydraulicOilTemperature = 80, 80
hs.testLabFrozenTemperatures = {rawEngineTemperature = true, rawHydraulicOilTemperature = true}
step(held)
equal(hs.engineTemperature, -12.5, "held below ambient")
equal(hs.rawHydraulicOilTemperature, 80, "held hydraulic oil")
check(hs.rawTransmissionTemperature ~= 95, "independent transmission model still runs")
hs.testLabFrozenTemperatures.rawTransmissionTemperature = true
local trans = hs.rawTransmissionTemperature
g_sleepManager.isSleeping = true
T.updateThermalSystems(held, 10000, true)
T.getSmoothedTemperature(held, 10000)
g_sleepManager.isSleeping = false
equal(hs.transmissionTemperature, trans, "hold survives sleep and smoothing")
equal(hs.engineTemperature, -12.5, "engine hold survives parking")
equal(hs.hydraulicOilTemperature, 80, "oil hold survives parking")
hs.testLabFrozenTemperatures = nil
step(held)
check(hs.rawEngineTemperature > -12.5 and hs.rawEngineTemperature < ambient and hs.rawHydraulicOilTemperature ~= 80,
    "release resumes simulation without snapping the cold engine up to air temperature")

-- Fixed controls change the live cooling terms while the automatic positions
-- and the three independently held temperatures remain available.
local lab = makeVehicle({family = "loader"})
local ls = lab.spec_AdvancedDamageSystem
ls.rawEngineTemperature, ls.engineTemperature = 105, 105
ls.rawTransmissionTemperature, ls.transmissionTemperature = 100, 100
ls.rawHydraulicOilTemperature, ls.hydraulicOilTemperature = 95, 95
ls.testLabFrozenTemperatures = {
    rawEngineTemperature = true, rawTransmissionTemperature = true, rawHydraulicOilTemperature = true
}
ls.adsDirtyFlag_thermal = 4
local dirtyCount = 0
lab.raiseDirtyFlags = function(_, flag)
    equal(flag, ls.adsDirtyFlag_thermal, "only the thermal state is marked dirty")
    dirtyCount = dirtyCount + 1
end

check(T.setLabOverride(lab, "thermostat", 1), "open the thermostat")
check(T.setLabOverride(lab, "fan", 1), "force full fan at idle")
check(T.setLabOverride(lab, "transmissionCooler", 1), "open the transmission cooler")
check(T.setLabOverride(lab, "hydraulicCooler", 1), "open the hydraulic cooler")
check(T.setLabOverride(lab, "ambient", -40), "override the surrounding air")
equal(dirtyCount, 5, "changes synchronize immediately")
check(T.setLabOverride(lab, "ambient", -40), "setting the same override succeeds")
check(not T.setLabOverride(lab, "ambient", -61), "out-of-range ambient rejected")
check(not T.setLabOverride(lab, "fan", 0 / 0), "non-finite fan rejected")
check(not T.setLabOverride(lab, "unknown", 0), "unknown control rejected")
equal(dirtyCount, 5, "unchanged and invalid requests do not dirty the stream")
equal(T.getLabReading(lab, "ambient"), -40, "effective ambient is overridden")
equal(T.getLabReading(tractor, "ambient"), ambient, "nearby machine uses weather")
equal(T.getEnvironmentTemperature(), ambient, "weather is unchanged")
equal(T.getLabReading(tractor, "hydraulicCooler"), nil, "shared oil has no independent cooler")
check(not T.setLabOverride(tractor, "hydraulicCooler", 1), "shared oil rejects an independent cooler override")

step(lab)
local engine = ls.debugData.engineTemp
local transmission = ls.debugData.transmissionTemp
local hydraulic = ls.debugData.hydraulicOilTemp
local engineCooling, transmissionCooling, hydraulicCooling = engine.radiatorCooling,
    transmission.radiatorCooling, hydraulic.coolerCooling
local engineConvection, transmissionConvection, hydraulicConvection = engine.convectionCooling,
    transmission.convectionCooling, hydraulic.convectionCooling
equal(engine.fanFlow, 1, "airflow uses the fixed fan speed at idle")
equal(T.getCoolingFanSpeed(lab), 1, "fan presentation uses the fixed speed at idle")
equal(ls.rawEngineTemperature, 105, "engine hold remains active")
equal(ls.rawTransmissionTemperature, 100, "transmission hold remains active")
equal(ls.rawHydraulicOilTemperature, 95, "hydraulic hold remains active")

T.setLabOverride(lab, "fan", 0)
step(lab)
equal(engine.fanFlow, 0, "fixed zero fan speed is distinct from automatic")
check(engine.radiatorCooling < engineCooling and transmission.radiatorCooling < transmissionCooling
    and hydraulic.coolerCooling < hydraulicCooling, "fixed fan speed affects all three radiators")

T.setLabOverride(lab, "fan", 1)
T.setLabOverride(lab, "thermostat", 0)
T.setLabOverride(lab, "transmissionCooler", 0)
T.setLabOverride(lab, "hydraulicCooler", 0)
step(lab)
check(engine.radiatorCooling < engineCooling and transmission.radiatorCooling < transmissionCooling
    and hydraulic.coolerCooling < hydraulicCooling, "closed valves reduce radiator cooling at fixed fan speed")
equal(T.getLabReading(lab, "thermostat"), 0, "thermostat reading shows the fixed opening")
check(ls.thermostatState > 0 and ls.oilCoolerFlow > 0 and ls.hydraulicOilCoolerFlow > 0,
    "automatic positions keep tracking temperatures beneath overrides")

T.setLabOverride(lab, "ambient", 60)
step(lab)
check(engine.convectionCooling < engineConvection and transmission.convectionCooling < transmissionConvection
    and hydraulic.convectionCooling < hydraulicConvection, "all three nodes use the virtual air temperature")
lab.motorStarted = false
equal(T.getLabReading(lab, "fan"), 0, "parked fan remains stopped")
equal(T.getLabOverride(lab, "fan"), 1, "parked fan retains its override")

local labXml = makeXml()
T.saveState(lab, labXml, "v")
T.loadState(lab, labXml, "v")
equal(T.getLabOverride(lab, "ambient"), nil, "loading clears session overrides")
check(T.getLabReading(lab, "thermostat") > 0 and T.getLabReading(lab, "transmissionCooler") > 0,
    "saving and loading retains automatic positions")
check(T.setLabOverride(lab, "ambient", -40), "set cold air again")
equal(T.getEnvironmentTemperature(lab), -40, "warm-up exhaust uses the vehicle air override")
check(T.getEnvironmentTemperature() ~= -40, "weather stays independent")
ls.rawEngineTemperature, ls.engineTemperature = -12.5, -12.5
T.getSmoothedTemperature(lab, 250)
equal(ls.engineTemperature, -12.5, "smoothing uses the virtual air floor")

T.setLabOverride(saved, "fan", 0)
T.setLabOverride(saved, "ambient", -60)
T.writeStream(saved, 1)
local client = makeVehicle({family = "loader"})
client.isServer = false
T.readStream(client, 1, true)
equal(readIndex, #queue, "stream reads exactly what was written")
local received = client.spec_AdvancedDamageSystem.testLabFrozenTemperatures
check(received.rawEngineTemperature and not received.rawTransmissionTemperature and received.rawHydraulicOilTemperature,
    "late join receives separate temperature holds")
near(client.spec_AdvancedDamageSystem.rawHydraulicOilTemperature, savedSpec.rawHydraulicOilTemperature, 1e-6,
    "client receives the node temperature")
near(client.spec_AdvancedDamageSystem.hydraulicOilCoolerFlow, 0.25, 1e-6, "client receives the cooler bypass")
equal(T.getLabOverride(client, "fan"), 0, "late join receives a fixed zero fan speed")
equal(T.getLabReading(client, "ambient"), -60, "late join uses the virtual air setting")
check(not T.setLabOverride(client, "ambient", 0), "client cannot change the override directly")

T.setLabOverride(saved, "fan", nil)
queue, readIndex = {}, 0
T.writeStream(saved, 1)
T.readStream(client, 1, false)
equal(readIndex, #queue, "partial release stream is symmetric")
equal(T.getLabOverride(client, "fan"), nil, "client clears the released control")
equal(T.getLabOverride(client, "ambient"), -60, "client retains independent controls")

queue, readIndex = {}, 0
T.writeStream(tractor, 1)
T.readStream(client, 1, false)
equal(readIndex, #queue, "stream without a node is symmetric")
equal(client.spec_AdvancedDamageSystem.testLabFrozenTemperatures, nil, "release is replicated")
equal(T.getLabOverride(client, "ambient"), nil, "client clears all released controls")
equal(client.spec_AdvancedDamageSystem.hydraulicOilTemperature, nil, "client drops a removed node")

print(string.format("ADS_HydraulicOilThermalTest: PASS (%d checks)", checks))

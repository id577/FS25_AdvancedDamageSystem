-- The production thermal step reports energy for each settled mission interval.
local function near(actual, expected, message)
    assert(math.abs(actual - expected) < 1e-8, message .. ": " .. actual .. " ~= " .. expected)
end

math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
AdvancedDamageSystem = {
    getIsElectricVehicle = function() return false end,
    hasCVTTransmission = function() return false end,
    flushInactiveSimulation = function() end
}
ADS_VehicleProfile = {hasEngineBlockHeater = function() return true end}
local ambient = 0
local environment = {
    currentMonotonicDay = 3, dayTime = 0,
    weather = {forecast = {getCurrentWeather = function() return {temperature = ambient} end}}
}
g_currentMission = {environment = environment, missionDynamicInfo = {isMultiplayer = false}}
ADS_Electrical = {updateRoomBatteryTemperature = function() end}
ADS_VehicleState = {updateRoomFuelTemperature = function() end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_Thermal.lua")
local thermal = ADS_Thermal
local config = ADS_Config.ENGINE_BLOCK_HEATER
local meter = {
    addEnergy = function(vehicle, kWh)
        assert(vehicle.isServer and kWh > 0)
        vehicle.kWh = vehicle.kWh + kWh
        vehicle.energyUpdates = vehicle.energyUpdates + 1
    end
}
ADS_Electricity = meter

local function advanceMinutes(minutes)
    environment.dayTime = environment.dayTime + minutes * 60000
end

local function makeVehicle(temperature)
    local spec = {}
    local vehicle = {
        isServer = true, kWh = 0, energyUpdates = 0, spec_AdvancedDamageSystem = spec,
        getIsADSExcluded = function() return false end,
        getIsMotorStarted = function(self) return self.started == true end,
        getMotor = function() return {} end,
        getMotorLoadPercentage = function() return 0 end,
        getMotorRpmPercentage = function() return 0 end,
        updateEngineThermalModel = function() end,
        updateTransmissionThermalModel = function() end
    }
    thermal.initializeState(vehicle)
    spec.rawEngineTemperature, spec.engineTemperature = temperature, temperature
    return vehicle, spec
end

-- Partial warm-up, then both full power and hold in one step. The final
-- half hour is settled by unplugging, with no replay at the same timestamp.
do
    local vehicle, spec = makeVehicle(0)
    local outlet = {}
    thermal.resetParkedClock(vehicle)
    advanceMinutes(60)
    assert(thermal.connectEngineBlockHeater(vehicle, outlet))
    near(vehicle.kWh, 0, "no energy before connection")
    near(thermal.getEngineBlockHeaterLoadKW(vehicle), 1.5, "rated warm-up load")
    advanceMinutes(20)
    thermal.updateThermalSystems(vehicle, 2500, true)
    near(vehicle.kWh, 0.5, "unscaled warm-up interval")
    near(spec.rawEngineTemperature, 20, "warm-up rate")
    advanceMinutes(70)
    thermal.flushParked(vehicle)
    near(vehicle.kWh, 1.25, "split at the target")
    near(spec.rawEngineTemperature, 40, "target temperature")
    near(thermal.getEngineBlockHeaterLoadKW(vehicle), 0.3, "thermostat hold load")
    thermal.flushParked(vehicle)
    thermal.updateThermalSystems(vehicle, 2500, true)
    assert(vehicle.energyUpdates == 2, "no duplicate settlement at the same mission time")
    advanceMinutes(30)
    assert(thermal.disconnectEngineBlockHeater(vehicle, outlet))
    near(vehicle.kWh, 1.4, "settle energy through disconnection")
    advanceMinutes(60)
    thermal.flushParked(vehicle)
    near(vehicle.kWh, 1.4, "no load after disconnection")
end

-- The full overnight jump applies across midnight at the game clock rate.
do
    local vehicle, spec = makeVehicle(0)
    environment.dayTime = 23 * 3600000
    ADS_Config.THERMAL.PARKED_SPEED = 3
    assert(thermal.connectEngineBlockHeater(vehicle, {}))
    environment.currentMonotonicDay = environment.currentMonotonicDay + 1
    environment.dayTime = 7 * 3600000
    thermal.updateThermalSystems(vehicle, 2500, true)
    near(vehicle.kWh, 3.2, "eight-hour sleep with independent passive speed")
    near(spec.rawEngineTemperature, 40, "overnight temperature")
end

-- A hot engine spends part of the interval coasting at zero current.
-- The parked multiplier affects that crossing, while hold uses game hours.
do
    local vehicle, spec = makeVehicle(80)
    ADS_Config.THERMAL.PARKED_SPEED = 2
    assert(thermal.connectEngineBlockHeater(vehicle, {}))
    near(thermal.getEngineBlockHeaterLoadKW(vehicle), 0, "no load above the target")
    advanceMinutes(60)
    thermal.flushParked(vehicle)
    assert(spec.rawEngineTemperature > 40)
    assert(vehicle.energyUpdates == 0)
    advanceMinutes(120)
    thermal.flushParked(vehicle)
    local coastingHours = ADS_Config.THERMAL.PARKED_TAU_H.ENGINE / 2 * math.log(2)
    near(vehicle.kWh, (3 - coastingHours) * 0.3, "hold begins at the passive cooling crossing")
    near(spec.rawEngineTemperature, 40, "coasting settles to the target")
end

-- Changing ambient affects thermostat duty throughout the sampled interval.
do
    local normalHoldWatts = config.HOLD_W_PER_DEGREE
    config.HOLD_W_PER_DEGREE = 50
    ambient = 60
    local warmVehicle = makeVehicle(40)
    assert(thermal.connectEngineBlockHeater(warmVehicle, {}))
    advanceMinutes(60)
    thermal.flushParked(warmVehicle)
    assert(warmVehicle.energyUpdates == 0, "warm ambient turns the heater off")
    local vehicle = makeVehicle(40)
    assert(thermal.connectEngineBlockHeater(vehicle, {}))
    ambient = -20
    advanceMinutes(60)
    thermal.flushParked(vehicle)
    near(vehicle.kWh, (30 * 0.75 + 30 * 1.5) / 80, "linear hold duty with both limits")
    config.HOLD_W_PER_DEGREE = normalHoldWatts
    ambient = 30
    local warming = makeVehicle(40)
    assert(thermal.connectEngineBlockHeater(warming, {}))
    ambient = 50
    advanceMinutes(60)
    thermal.flushParked(warming)
    near(warming.kWh, 0.01875, "hold only during the first half hour before the air reaches target")
    ambient = 0
end

-- A paused clock, diagnostic freezes and probe time never add energy.
do
    local vehicle, spec = makeVehicle(0)
    assert(thermal.connectEngineBlockHeater(vehicle, {}))
    thermal.updateThermalSystems(vehicle, 60000, true)
    assert(vehicle.energyUpdates == 0, "real dt during a pause")
    spec.testLabFrozenTemperatures = {rawEngineTemperature = true}
    advanceMinutes(15)
    thermal.flushParked(vehicle)
    assert(vehicle.energyUpdates == 0, "frozen engine")
    spec.testLabFrozenTemperatures = nil
    spec.isCranking = true
    advanceMinutes(1)
    thermal.flushParked(vehicle)
    assert(vehicle.energyUpdates == 0, "starter cranking")
    spec.isCranking = false
    thermal.updateRoomExposure(vehicle, ambient, 0)
    thermal.updateRoomExposure(vehicle, ambient, 600)
    assert(vehicle.energyUpdates == 0, "accelerated diagnostic clock")
    thermal.clearRoomExposure(vehicle)
    advanceMinutes(5)
    ADS_Electricity = nil
    thermal.flushParked(vehicle)
    ADS_Electricity = meter
    advanceMinutes(5)
    thermal.flushParked(vehicle)
    near(vehicle.kWh, 0.125, "normal warm-up resumes")
    vehicle.started = true
    advanceMinutes(5)
    thermal.updateThermalSystems(vehicle, 250)
    near(vehicle.kWh, 0.125, "no load with engine started")
end

-- A saved vehicle lead registers only when it actually reconnects. A
-- diagnostic supply cannot keep billing the stale socket until retraction.
do
    dofile("scripts/core/ADS_FarmGeneration.lua")
    dofile("scripts/core/ADS_Electricity.lua")
    dofile("scripts/items/ADS_PowerOutlet.lua")
    local outlet, grid = ADS_PowerOutlet, ADS_Electricity
    local vehicle = makeVehicle(0)
    vehicle.rootNode, vehicle.getLastSpeed = 1, function() return 0 end
    g_currentMission.isMissionStarted = true
    g_currentMission.vehicleSystem = {getVehicleByUniqueId = function(_, id)
        assert(id == "saved")
        return vehicle
    end}
    ADS_ServicePoints = {
        getHeaterSocketOffset = function() return 0 end,
        getOffsetPosition = function() return 0, 0, 0 end
    }
    function getWorldTranslation() return 0, 0, 0 end
    local socket = {isServer = true, rootNode = 2, getOwnerFarmId = function() return 4 end,
        raiseDirtyFlags = function() end, adsPowerOutlet = {node = 2, savedVehicleId = "saved"}}
    outlet.onFinalizePlacement(socket)
    assert(thermal.getEngineBlockHeaterSource(vehicle) == socket)
    advanceMinutes(20)
    local row = grid.getReadings()[4]
    near(row.kw, 1.5, "attached heater")
    near(row.kWh, 0.5, "restored connection starts at zero")
    advanceMinutes(20)
    assert(thermal.disconnectEngineBlockHeater(vehicle, socket))
    assert(thermal.connectEngineBlockHeater(vehicle, {testSupply = true}))
    advanceMinutes(30)
    near(grid.getReadings()[4].kWh, 1, "disconnected vehicle must not bill a laboratory supply")
    outlet.update(config.CHECK_INTERVAL_MS)
    near(grid.getReadings()[4].kw, 0, "a different heat source cannot draw from the socket")
    assert(outlet.getConnectedOutlet(vehicle) == socket)
    outlet.onDelete(socket)

    local function restoreAt(hour, temperature)
        grid.reset()
        environment.currentMonotonicDay = environment.currentMonotonicDay + 1
        environment.dayTime = hour * 3600000
        local spec
        vehicle, spec = makeVehicle(temperature)
        vehicle.rootNode, vehicle.getLastSpeed = 1, function() return 0 end
        socket.adsPowerOutlet.savedVehicleId = "saved"
        outlet.onFinalizePlacement(socket)
        assert(thermal.getEngineBlockHeaterSource(vehicle) == socket)
        return spec
    end

    -- Warm-up ends before 21:00, then the thermostat holds through the night.
    local spec = restoreAt(20, 0)
    environment.currentMonotonicDay = environment.currentMonotonicDay + 1
    environment.dayTime = 8 * 3600000
    local slept = grid.getReadings()[4]
    near(slept.dayKWh, 1.4, "daytime includes warm-up and hold")
    near(slept.nightKWh, 3.0, "nighttime contains only hold")
    near(slept.kWh, 4.4, "splitting a sleeping interval preserves total energy")
    near(spec.rawEngineTemperature, 40, "splitting energy preserves the engine temperature")
    outlet.onDelete(socket)

    -- Hold duty changes with ambient over the whole parked step.
    restoreAt(6, 40)
    ambient = 20
    advanceMinutes(120)
    local warming = grid.getReadings()[4]
    near(warming.nightKWh, 0.2625, "hold uses colder early air before 07:00")
    near(warming.dayKWh, 0.1875, "hold uses warmer later air after 07:00")
    outlet.onDelete(socket)

    -- Simultaneous 7 kW base load leaves 1 kW for the heater. Only the
    -- warm-up exceeds that margin, even though its nightly average fits.
    ADS_RoomProbe = {gameTimeMs = function() return environment.currentMonotonicDay * 86400000 + environment.dayTime end}
    ambient = 0
    restoreAt(20, 0)
    local unit = {order = 1, liters = 100}
    local station = {isServer = true, adsWasteOilGenerator = unit, getOwnerFarmId = function() return 4 end}
    grid.connect(station)
    grid.setGeneratorRunning(station, unit, true)
    grid.setLoad(station, 7)
    advanceMinutes(120)
    local generated = grid.getReadings()[4]
    near(generated.kWh, 1/3, "warm-up power in excess of the remaining generator output")
    near(generated.kWh + generated.generatedKWh, 14 + 1 + 0.4, "hold and warm-up both reach the meter")
    outlet.onDelete(socket)

    -- Exactly the same overnight warm-up on the last day of the month.
    -- Full-power heating is all on the old bill, only hold remains after midnight.
    ambient = 0
    restoreAt(20, 0)
    environment.currentYear, environment.currentPeriod = 1, 5
    environment.currentDayInPeriod, environment.daysPerPeriod = 1, 1
    g_server, g_time = {}, 0
    local payments = 0
    MoneyType = {register = function(stat) return stat end}
    g_farmManager = {getFarmById = function(_, id) return id == 4 and {} end}
    function g_currentMission:addMoney(amount, id, kind, add, show)
        assert(id == 4 and kind == "adsElectricityCosts" and add == false and show == false)
        near(-amount, 0.31, "warm-up and hold before midnight")
        payments = payments + 1
    end
    local notices = 0
    ADS_ElectricityBillEvent = {send = function(id, month, amount, kWh)
        assert(id == 4 and month == 17)
        near(amount, 0.31, "heater bill")
        near(kWh, slept.kWh - 2.4, "only heating before midnight goes on this bill")
        notices = notices + 1
    end}
    grid.loadMap()
    grid.startMission()
    environment.currentPeriod = 6
    environment.currentMonotonicDay = environment.currentMonotonicDay + 1
    environment.dayTime = 8 * 3600000
    grid.onCalendarChanged()
    grid.onCalendarChanged()
    local morning = grid.getReadings()[4]
    assert(payments == 1 and notices == 1)
    near(morning.lifetimeKWh, slept.kWh, "month rollover preserves the full overnight energy")
    near(morning.kWh, 2.4, "hold after midnight")
    near(morning.cost, 0.27, "night and day hold after midnight")
    outlet.onDelete(socket)

    -- FS25 sets isDeleting before onPreDelete. Sell between two thermal
    -- ticks, while the tractor still has valid native components.
    restoreAt(7, 0)
    g_currentModDirectory, g_currentModName, source = "", "FS25_AdvancedDamageSystem", dofile
    addModEventListener, addConsoleCommand = function() end, function() end
    dofile("scripts/ADS_Utils.lua")
    dofile("scripts/core/ADS_Specialization.lua")
    local callbacks = {}
    SpecializationUtil = {registerEventListener = function(_, name, specialization)
        callbacks[name] = specialization[name]
    end}
    AdvancedDamageSystem.registerEventListeners({})
    advanceMinutes(1)
    vehicle.isDeleting = true
    vehicle.spec_AdvancedDamageSystem.adsDirtyFlag_thermal = 1
    vehicle.raiseDirtyFlags = function() error("thermal replication during deletion") end
    callbacks.onPreDelete(vehicle)
    assert(thermal.getEngineBlockHeaterSource(vehicle) == nil)
    vehicle.isDeleted = true
    vehicle.getIsMotorStarted = function() error("motor accessed after deletion") end
    advanceMinutes(1)
    outlet.update(config.CHECK_INTERVAL_MS)
    local final = grid.getReadings()[4]
    near(final.lifetimeKWh, 0.025, "only the minute before removal was consumed")
    near(final.kw, 0, "automatic cable retraction ends the load")
end

print("ADS block heater energy test passed")

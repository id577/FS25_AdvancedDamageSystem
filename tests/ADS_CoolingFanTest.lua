-- Cooling fan airflow (concept: Etrigo): a full fan keeps the former radiator
-- ceiling, drive failures cap the fan down to zero and ram air replaces it.
local assertions = 0
local function near(actual, expected, tolerance, message)
    assertions = assertions + 1
    assert(math.abs(actual - expected) <= tolerance, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function check(condition, message)
    assertions = assertions + 1
    assert(condition, message)
end
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
AdvancedDamageSystem = {
    isFiniteNumber = function(value)
        return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
    end,
    getVehicleCapability = function() return false end,
    getIsElectricVehicle = function() return false end,
    hasCVTTransmission = function() return false end,
    hasCVTAddon = function() return false end,
    TRANSMISSION_TYPES = {MANUAL = "manual", VARIABLE = "variable", CVT = "variable"}
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Thermal.lua")
local effects = {}
ADS_VehiclePerformance = {
    resolveEffect = function(_, id) return effects[id] end,
    getEffectRuntime = function() return nil end
}
ADS_VehicleProfile = {
    getThermostatType = function() return "electronic" end,
    getTransmissionType = function() return "manual" end,
    getCoolingFanDrive = function(vehicle) return vehicle.fanDrive end
}
g_currentMission = {environment = {weather = {forecast = {
    getCurrentWeather = function() return {temperature = 25} end
}}}}
g_sleepManager = {isSleeping = false}

local function makeVehicle(fanDrive, load, speed, rpmRatio)
    local motor = {
        getMaxRpm = function() return 2200 end,
        getLastModulatedMotorRpm = function() return 2200 * rpmRatio end
    }
    local vehicle = {
        isServer = true, fanDrive = fanDrive,
        spec_AdvancedDamageSystem = {year = 2020, radiatorClogging = 0, dynamicMotorLoad = load,
            consumables = {coolant = {level = 1, quality = 1, tier = "ORIGINAL"}}},
        getMotor = function() return motor end,
        getIsMotorStarted = function() return true end,
        getMotorRpmPercentage = function() return rpmRatio end,
        getMotorLoadPercentage = function() return load end,
        getLastSpeed = function() return speed end
    }
    ADS_Thermal.initializeState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.engineTemperature, spec.rawEngineTemperature = 25, 25
    spec.transmissionTemperature, spec.rawTransmissionTemperature = 25, 25
    vehicle.updateEngineThermalModel = ADS_Thermal.updateEngineThermalModel
    vehicle.updateTransmissionThermalModel = ADS_Thermal.updateTransmissionThermalModel
    return vehicle
end

local function runMinutes(vehicle, minutes)
    for _ = 1, minutes * 240 do
        ADS_Thermal.updateThermalSystems(vehicle, 250, false)
        ADS_Thermal.getSmoothedTemperature(vehicle, 250)
    end
    return vehicle.spec_AdvancedDamageSystem
end

-- Diagnostic ceiling: a healthy drive keeps the former maximum, a dead one
-- leaves the radiator base factor.
near(ADS_Thermal.estimateMaximumCooling({}), 1.0, 1e-9, "healthy fan keeps the cooling ceiling")
near(ADS_Thermal.estimateMaximumCooling({FAN_CLUTCH_MODIFIER = -1.0}),
    ADS_Config.THERMAL.FAN.RADIATOR_BASE_FACTOR, 1e-9, "dead drive leaves the base radiator factor")

-- Electronic clutch: full engagement under heavy work, slip-only drag at light load.
local heavy = runMinutes(makeVehicle("electronic", 1.0, 8, 1.0), 40)
check(heavy.coolingFan.engagement > 0.99, "electronic clutch fully engages at full load")
check(heavy.debugData.engineTemp.radiatorAirflowFactor > 0.99, "full fan at rated speed restores the full radiator factor")
local light = runMinutes(makeVehicle("electronic", 0.0, 0, 0.4), 40)
near(light.coolingFan.engagement, ADS_Config.THERMAL.FAN.MIN_ENGAGEMENT, 1e-6, "electronic clutch idles at slip drag")
check(light.engineTemperature < ADS_Config.FACTORS.ENGINE_OVERHEAT.TEMPERATURE_THRESHOLD, "light work stays below overheat")

-- Bimetallic clutch engages proportionally inside its band; direct drive is always on.
local bimetal = runMinutes(makeVehicle("thermostatic", 0.6, 8, 0.8), 40)
check(bimetal.coolingFan.engagement > ADS_Config.THERMAL.FAN.MIN_ENGAGEMENT, "bimetal clutch engages under load")
local direct = runMinutes(makeVehicle("direct", 0.0, 0, 0.4), 5)
near(direct.coolingFan.engagement, 1.0, 1e-9, "direct drive is always engaged")
check(direct.debugData.engineTemp.fanRpmFactor < 1.0, "a belt-driven fan delivers less air at low rpm")

-- Ram air at full speed replaces a dead fan.
effects.FAN_CLUTCH_MODIFIER = {value = -1.0}
local ram = runMinutes(makeVehicle("electronic", 0.5, ADS_Config.THERMAL.FAN.RAM_AIR_FULL_SPEED, 1.0), 1)
near(ram.debugData.engineTemp.fanFlow, 0.0, 1e-9, "dead drive delivers no fan flow")
near(ram.debugData.engineTemp.radiatorAirflowFactor, 1.0, 1e-9, "full ram air restores the radiator factor")
effects.FAN_CLUTCH_MODIFIER = nil

-- Blow-out: after the blade adjustment the clutch spins up to 100% within
-- the audible acceleration, whatever the temperature.
local blowOut = makeVehicle("electronic", 0.0, 0, 1.0)
local blowOutSpec = runMinutes(blowOut, 1)
check(blowOutSpec.coolingFan.engagement < 0.2, "cold electronic clutch idles before the blow-out")
local reversalAudio = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.AUDIO
blowOutSpec.radiatorFanReversal = {active = true, elapsed = 0}
for _ = 1, 4 do ADS_Thermal.updateThermalSystems(blowOut, 250, false) end
check(blowOutSpec.coolingFan.engagement < 0.2, "blade adjustment does not spin the fan up")
blowOutSpec.radiatorFanReversal.elapsed = reversalAudio.PREPARATION_DURATION
local steps = math.ceil(reversalAudio.ACCELERATION_DURATION / 250)
for _ = 1, steps do ADS_Thermal.updateThermalSystems(blowOut, 250, false) end
near(blowOutSpec.coolingFan.engagement, 1.0, 1e-9, "blow-out spins the fan up to 100%")
effects.FAN_CLUTCH_MODIFIER = {value = -0.6}
ADS_Thermal.updateThermalSystems(blowOut, 250, false)
near(ADS_Thermal.getCoolingFanDriveLimit(blowOut), 0.4, 1e-9, "drive restriction is shared with cleaning")
near(blowOutSpec.coolingFanSpeedCommand, 0.4, 1e-9, "blow-out cannot override a damaged drive")
near(ADS_Thermal.getCoolingFanSpeed(blowOut), 0.4, 1e-9, "presentation uses the restricted fan speed")
effects.FAN_CLUTCH_MODIFIER = {value = -1}
near(ADS_Thermal.getCoolingFanSpeed(blowOut), 0, 1e-9, "full failure immediately caps a stale command")
ADS_Thermal.updateThermalSystems(blowOut, 250, false)
near(blowOutSpec.coolingFanSpeedCommand, 0, 1e-9, "full failure prevents forced fan rotation")
effects.FAN_CLUTCH_MODIFIER = nil
blowOutSpec.radiatorFanReversal.active = false
ADS_Thermal.updateThermalSystems(blowOut, 250, false)
check(blowOutSpec.coolingFan.engagement < 1.0, "after the blow-out the clutch releases gradually")

-- Presentation speed: clutch x drive from the server, rpm from the client.
check(heavy.coolingFanSpeedCommand > 0.99, "engaged clutch is networked as full command")
local slow = makeVehicle("direct", 0.0, 0, 0.5)
runMinutes(slow, 1)
near(ADS_Thermal.getCoolingFanSpeed(slow), 0.5, 1e-6, "fan rotation follows engine rpm")

-- Fan command survives the thermal stream, including the optional oil node flag.
local stream = {}
streamWriteFloat32 = function(_, value) stream[#stream + 1] = value end
streamWriteUInt8 = function(_, value) stream[#stream + 1] = value end
streamWriteBool = streamWriteUInt8
local readIndex = 0
local function readNext() readIndex = readIndex + 1; return stream[readIndex] end
streamReadFloat32, streamReadUInt8, streamReadBool = readNext, readNext, readNext
local sender = makeVehicle("electronic", 0.0, 0, 1.0)
sender.spec_AdvancedDamageSystem.coolingFanSpeedCommand = 0.6
ADS_Thermal.writeStream(sender, 1)
local receiver = makeVehicle("electronic", 0.0, 0, 1.0)
ADS_Thermal.readStream(receiver, 1, true)
check(readIndex == #stream, "thermal stream reads every written field")
near(receiver.spec_AdvancedDamageSystem.coolingFanSpeedCommand, 153 / 255, 1e-9, "fan command survives the stream")

print(string.format("ADS_CoolingFanTest: PASS (%d assertions)", assertions))

-- Tests temperature initialization and ownership of the vanilla temperature.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_ThermalInitializationTest.lua")

local function assertEqual(actual, expected, message)
    if actual ~= expected then
        error(string.format(
            "%s: expected %s, got %s",
            message,
            tostring(expected),
            tostring(actual)
        ))
    end
end

AdvancedDamageSystem = {
    sanitizeNumber = function(value, fallback, minValue, maxValue)
        local result = tonumber(value)
        if result == nil then
            result = tonumber(fallback) or 0
        end
        if minValue ~= nil then
            result = math.max(result, minValue)
        end
        if maxValue ~= nil then
            result = math.min(result, maxValue)
        end
        return result
    end
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_Thermal.lua")

local M = ADS_Thermal

local currentWeatherTemperature = 15
g_currentMission = {
    environment = {
        weather = {
            forecast = {
                getCurrentWeather = function()
                    return {temperature = currentWeatherTemperature}
                end
            }
        }
    }
}

local function makeVehicle()
    return {
        isServer = true,
        spec_AdvancedDamageSystem = {}
    }
end

-- A freshly created vehicle starts at the unset sentinel and must be lifted
-- to the ambient temperature before any model reads it.
local vehicle = makeVehicle()
M.initializeState(vehicle)
local spec = vehicle.spec_AdvancedDamageSystem
assertEqual(spec.engineTemperature, -99, "initial unset engine temperature")

M.finalizeLoadedState(vehicle)
assertEqual(spec.engineTemperature, 15, "unset engine temperature becomes ambient")
assertEqual(spec.rawEngineTemperature, 15, "unset raw engine temperature becomes ambient")
assertEqual(spec.transmissionTemperature, 15, "unset transmission temperature becomes ambient")
assertEqual(spec.rawTransmissionTemperature, 15, "unset raw transmission temperature becomes ambient")

-- Loaded values must be preserved.
spec.engineTemperature = 40
spec.transmissionTemperature = 30
M.finalizeLoadedState(vehicle)
assertEqual(spec.engineTemperature, 40, "loaded engine temperature is preserved")
assertEqual(spec.rawEngineTemperature, 40, "raw engine temperature follows the loaded value")
assertEqual(spec.transmissionTemperature, 30, "loaded transmission temperature is preserved")

-- Dashboard mods must see the same decision as the writer, including live exclusions.
AdvancedDamageSystem.getVehicleCapabilities = function(v)
    return v.spec_AdvancedDamageSystem.adsVehicleCapabilities
end
SpecializationUtil = {registerFunction = function(t, name, fn) t[name] = fn end}
M.registerFunctions(vehicle)
vehicle.spec_motorized = {motorTemperature = {}}
local function checkOwnership(expected)
    vehicle.spec_motorized.motorTemperature.value = 12
    assertEqual(vehicle:getIsADSEngineTemperatureManaged(), expected, "public temperature ownership")
    assertEqual(M.syncVanillaMotorTemperature(vehicle), expected, "temperature write")
    assertEqual(vehicle.spec_motorized.motorTemperature.value, expected and 40 or 12, "vanilla temperature")
end
checkOwnership(false)
local capabilities = {}
spec.adsVehicleCapabilities = capabilities
checkOwnership(true)
for _, key in ipairs({"isADSExcluded", "isElectricVehicle", "hasCVTAddon"}) do
    capabilities[key] = true
    checkOwnership(false)
    capabilities[key] = false
    checkOwnership(true)
end
vehicle.spec_motorized = nil
assertEqual(vehicle:getIsADSEngineTemperatureManaged(), false, "missing motorized specialization")

print("ADS_ThermalInitializationTest: PASS")

-- Tests the unset temperature sentinel handling in ADS_Thermal.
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

print("ADS_ThermalInitializationTest: PASS")

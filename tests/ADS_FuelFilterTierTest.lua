-- Fuel filter tier balance tests (scripts/core/ADS_Consumables.lua): the
-- clogging follows the fuel pumped through the filter, and each tier reaches
-- ~47% in one 10 h seasonal interval of the work it is rated for.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_FuelFilterTierTest.lua")

local function assertTrue(condition, message)
    if not condition then
        error(message)
    end
end

local function assertNear(actual, expected, tolerance, message)
    if type(actual) ~= "number" or math.abs(actual - expected) > tolerance then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

math.clamp = math.clamp or function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

AdvancedDamageSystem = {
    sanitizeNumber = function(value, fallback, minValue, maxValue)
        local result = tonumber(value)
        if result == nil or result ~= result then
            result = tonumber(fallback) or 0
        end
        if minValue ~= nil then
            result = math.max(result, minValue)
        end
        if maxValue ~= nil then
            result = math.min(result, maxValue)
        end
        return result
    end,
    getVehicleCapability = function()
        return false
    end,
    getIsElectricVehicle = function()
        return false
    end
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Consumables.lua")

local M = ADS_Consumables

-- Fuel usage ratio (share of the maximum fuel flow) of light, medium and
-- heavy work.
local FUEL_USAGE = {
    light = 0.35,
    medium = 0.60,
    heavy = 0.95
}

local function cloggingAfterHours(tier, fuelUsage, hours)
    local spec = {
        fuelState = {smoothedUsageRatio = fuelUsage, currentUsageRatio = fuelUsage},
        consumables = {
            fuelFilter = {clogging = 0.0, tier = tier}
        }
    }
    local vehicle = {
        isServer = true,
        spec_AdvancedDamageSystem = spec,
        getIsMotorStarted = function()
            return true
        end
    }
    local stepMs = 60 * 1000
    for _ = 1, math.floor(hours * 60) do
        M.updateFuelFilterConsumable(vehicle, stepMs)
    end
    return spec.consumables.fuelFilter.clogging
end

assertNear(cloggingAfterHours("LIZARD", FUEL_USAGE.light, 10), 0.47, 0.02,
    "a Lizard filter is rated for one seasonal interval of light work")
assertNear(cloggingAfterHours("ORIGINAL", FUEL_USAGE.medium, 10), 0.47, 0.02,
    "an Original filter is rated for one seasonal interval of medium work")
assertNear(cloggingAfterHours("PREMIUM", FUEL_USAGE.heavy, 10), 0.47, 0.02,
    "a Premium filter is rated for one seasonal interval of heavy work")
assertTrue(cloggingAfterHours("PREMIUM", FUEL_USAGE.light, 20) < 0.5,
    "a Premium filter lasts two seasonal intervals of light work")
assertTrue(cloggingAfterHours("LIZARD", FUEL_USAGE.heavy, 10) > 0.8,
    "heavy work chokes a Lizard filter within one interval")
assertTrue(cloggingAfterHours("ORIGINAL", 0.05, 10) < cloggingAfterHours("ORIGINAL", FUEL_USAGE.light, 10),
    "idling pumps less fuel and clogs the filter slower")

print("ADS_FuelFilterTierTest: PASS")

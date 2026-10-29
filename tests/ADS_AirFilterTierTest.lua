-- Air filter tier balance tests (scripts/core/ADS_Consumables.lua): the
-- clogging follows the dust (road x1, field work with a lowered implement x2,
-- harvesting x3), and each tier reaches ~47% in one 5 h basic interval of the
-- work it is rated for.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_AirFilterTierTest.lua")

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

local WORK = {
    road = {onField = false, lowered = false, harvesting = false},
    field = {onField = true, lowered = true, harvesting = false},
    harvest = {onField = true, lowered = true, harvesting = true}
}

local function cloggingAfterHours(tier, work, hours)
    local spec = {
        dynamicMotorLoad = 0.6,
        engineTemperature = 88,
        isImplementLowered = work.lowered,
        isHarvesting = work.harvesting,
        fuelState = {smoothedUsageRatio = 0.35},
        consumables = {
            motorOil = {level = 1.0, quality = 1.0, tier = "ORIGINAL"},
            oilFilter = {clogging = 0.0, tier = "ORIGINAL"},
            airFilter = {clogging = 0.0, tier = tier, installed = true},
            engineDeposits = {level = 0.0}
        }
    }
    local vehicle = {
        isServer = true,
        spec_AdvancedDamageSystem = spec,
        getIsMotorStarted = function()
            return true
        end,
        getLastSpeed = function()
            return 10
        end,
        getIsOnField = function()
            return work.onField
        end
    }
    local stepMs = 60 * 1000
    for _ = 1, math.floor(hours * 60) do
        M.updateEngineConsumables(vehicle, stepMs)
    end
    return spec.consumables.airFilter.clogging
end

assertNear(cloggingAfterHours("LIZARD", WORK.road, 5), 0.47, 0.02,
    "a Lizard air filter is rated for one basic interval on the road")
assertNear(cloggingAfterHours("PREMIUM", WORK.field, 5), 0.47, 0.02,
    "a Premium air filter is rated for one basic interval of field work in dust")
-- Original is rated for mixed field work: between the road and full dust.
local originalRoad = cloggingAfterHours("ORIGINAL", WORK.road, 5)
local originalField = cloggingAfterHours("ORIGINAL", WORK.field, 5)
assertTrue(originalRoad < 0.47 and originalField > 0.5,
    "an Original air filter copes with mixed field work only")
assertTrue(cloggingAfterHours("PREMIUM", WORK.road, 10) < 0.5,
    "a Premium air filter lasts two basic intervals on the road")
assertTrue(cloggingAfterHours("LIZARD", WORK.field, 5) > 0.9,
    "field dust chokes a Lizard air filter within one interval")
assertTrue(cloggingAfterHours("PREMIUM", WORK.harvest, 5) > 0.5,
    "harvesting overloads even a Premium air filter within the interval")

print("ADS_AirFilterTierTest: PASS")

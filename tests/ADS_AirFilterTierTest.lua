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
    road = {dust = 0.375, debris = 0.0, mud = 0.0, load = 0.35},
    field = {dust = 1.90, debris = 0.0, mud = 0.0, load = 0.85},
    harvest = {dust = 2.09, debris = 2.50, mud = 0.0, load = 0.90}
}

local function cloggingAfterHours(tier, work, hours)
    local spec = {
        dynamicMotorLoad = work.load,
        engineTemperature = 88,
        cloggingSources = {dust = work.dust, debris = work.debris, mud = work.mud},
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
        end
    }
    local stepMs = 60 * 1000
    for _ = 1, math.floor(hours * 60) do
        M.updateEngineConsumables(vehicle, stepMs)
    end
    return spec.consumables.airFilter.clogging, spec.consumables.airFilter.permanentClogging
end

local lizardRoadCur, lizardRoadPerm = cloggingAfterHours("LIZARD", WORK.road, 5)
assertTrue(lizardRoadCur < 0.5 and lizardRoadPerm < 0.25,
    "even a Lizard air filter easily survives a basic interval on the road")
local origFieldCur, origFieldPerm = cloggingAfterHours("ORIGINAL", WORK.field, 5)
assertTrue(origFieldCur > 0.5 and origFieldPerm < 0.62,
    "an Original air filter needs blow-out during heavy tillage and stays near 50-60% permanent")
local premFieldCur, premFieldPerm = cloggingAfterHours("PREMIUM", WORK.field, 5)
assertTrue(premFieldPerm < 0.45,
    "a Premium air filter retains comfortable permanent headroom after heavy tillage")
local lizardFieldCur, lizardFieldPerm = cloggingAfterHours("LIZARD", WORK.field, 5)
assertTrue(lizardFieldPerm > 0.65 and lizardFieldCur >= 1.0,
    "heavy tillage overloads a Lizard air filter within one interval")
local premHarvestCur, premHarvestPerm = cloggingAfterHours("PREMIUM", WORK.harvest, 5)
assertTrue(premHarvestCur > 0.5 and premHarvestPerm < 0.50,
    "extreme harvesting requires blow-out on Premium without exhausting its permanent life")

print("ADS_AirFilterTierTest: PASS")

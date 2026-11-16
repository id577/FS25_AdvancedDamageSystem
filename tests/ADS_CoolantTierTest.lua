-- Coolant tier balance tests: coolant ageing by tier and engine temperature
-- (scripts/core/ADS_Consumables.lua). The engine temperature of each tier
-- comes from the thermal model: the thermostat holds 90 C in light work, and
-- the cooling efficiency of the tier sets how hot heavy, hot work runs.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_CoolantTierTest.lua")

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
local TIERS = {"LIZARD", "ORIGINAL", "PREMIUM"}

-- Engine temperatures of the thermal model per coolant tier.
local ENGINE_TEMPERATURES = {
    light = {LIZARD = 90.0, ORIGINAL = 90.0, PREMIUM = 90.0},
    medium = {LIZARD = 96.7, ORIGINAL = 92.8, PREMIUM = 90.2},
    heavy = {LIZARD = 108.2, ORIGINAL = 103.7, PREMIUM = 100.7}
}

-- Hours until the coolant quality reaches the bad-quality threshold; the
-- level is kept full so that boiling does not stop the run.
local function hoursToBadQuality(tier, engineTemperature)
    local spec = {
        engineTemperature = engineTemperature,
        consumables = {
            coolant = {level = 1.0, quality = 1.0, tier = tier}
        }
    }
    local vehicle = {
        isServer = true,
        spec_AdvancedDamageSystem = spec,
        getIsMotorStarted = function()
            return true
        end
    }
    local stepMs = 5 * 60 * 1000
    local elapsedMs = 0
    local threshold = ADS_Config.THERMAL.COOLANT_BAD_QUALITY_THRESHOLD
    while spec.consumables.coolant.quality > threshold and elapsedMs < 100 * 3600 * 1000 do
        M.updateCoolantConsumable(vehicle, stepMs)
        spec.consumables.coolant.level = 1.0
        elapsedMs = elapsedMs + stepMs
    end
    return elapsedMs / (3600 * 1000)
end

local hours = {}
for name, temperatures in pairs(ENGINE_TEMPERATURES) do
    hours[name] = {}
    for _, tier in ipairs(TIERS) do
        hours[name][tier] = hoursToBadQuality(tier, temperatures[tier])
    end
end

assertNear(hours.light.LIZARD, 20.0, 0.6, "Lizard coolant lasts the 20 h full-service interval of light work")
assertTrue(hours.light.LIZARD < hours.light.ORIGINAL and hours.light.ORIGINAL < hours.light.PREMIUM,
    "light work keeps the tier order of coolant life")
assertTrue(hours.light.PREMIUM / hours.light.LIZARD < 1.25,
    "in light work the tiers stay close together")
assertTrue(hours.heavy.LIZARD / hours.light.LIZARD < 0.55,
    "heavy, hot work breaks cheap coolant down")
assertTrue(hours.heavy.PREMIUM / hours.light.PREMIUM > 0.95,
    "premium coolant hardly reacts to heavy work")

-- Overfill: a cold engine keeps the excess, a warm one vents it back to MAX.
do
    local function makeOverfilled(engineTemperature)
        local spec = {
            engineTemperature = engineTemperature,
            consumables = {coolant = {level = M.getFluidLevelCeiling("coolant"), quality = 1.0, tier = "ORIGINAL"}}
        }
        return {isServer = true, spec_AdvancedDamageSystem = spec, getIsMotorStarted = function() return true end}
    end
    local cold, warm = makeOverfilled(40), makeOverfilled(90)
    for _ = 1, 15 do
        M.updateCoolantConsumable(cold, 60 * 1000)
        M.updateCoolantConsumable(warm, 60 * 1000)
    end
    assertNear(cold.spec_AdvancedDamageSystem.consumables.coolant.level, M.getFluidLevelCeiling("coolant"), 0.0001,
        "a cold engine keeps the overfill")
    local warmLevel = warm.spec_AdvancedDamageSystem.consumables.coolant.level
    assertTrue(warmLevel > 1.0 and warmLevel < 1.015, "a warm engine vents the excess almost back to MAX in 15 min")
end

print("ADS_CoolantTierTest: PASS")

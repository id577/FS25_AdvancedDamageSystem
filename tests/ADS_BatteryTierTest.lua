-- Battery tier balance tests (scripts/core/ADS_Consumables.lua): the base
-- ageing of the tiers differs little, while the sensitivity to vibration,
-- heat and deep discharge separates them under heavy work.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_BatteryTierTest.lua")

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

-- Light: road, cool weather. Medium: field work. Heavy: rough field or
-- forest in summer heat with the battery often drained by the electrics.
local CONDITIONS = {
    light = {soc = 0.9, tempC = 42, vibration = 0.0, fieldMultiplier = 1.0},
    medium = {soc = 0.9, tempC = 47, vibration = 0.257, fieldMultiplier = 2.0},
    heavy = {soc = 0.09, tempC = 57, vibration = 0.346, fieldMultiplier = 2.0}
}

local function hoursToHalfHealth(tier, condition)
    local spec = {
        batterySoc = condition.soc,
        batteryTempC = condition.tempC,
        chassisVibState = {smoothed = condition.vibration, fieldMultiplier = condition.fieldMultiplier},
        consumables = {
            battery = {health = 1.0, tier = tier, installed = true}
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
    while spec.consumables.battery.health > 0.5 and elapsedMs < 200 * 3600 * 1000 do
        M.updateBatteryConsumable(vehicle, stepMs)
        elapsedMs = elapsedMs + stepMs
    end
    return elapsedMs / (3600 * 1000)
end

local hours = {}
for name, condition in pairs(CONDITIONS) do
    hours[name] = {}
    for _, tier in ipairs(TIERS) do
        hours[name][tier] = hoursToHalfHealth(tier, condition)
    end
end
print(string.format("battery hours to 50%%: light %.1f/%.1f/%.1f medium %.1f/%.1f/%.1f heavy %.1f/%.1f/%.1f",
    hours.light.LIZARD, hours.light.ORIGINAL, hours.light.PREMIUM,
    hours.medium.LIZARD, hours.medium.ORIGINAL, hours.medium.PREMIUM,
    hours.heavy.LIZARD, hours.heavy.ORIGINAL, hours.heavy.PREMIUM))

for name, tierHours in pairs(hours) do
    assertTrue(tierHours.LIZARD < tierHours.ORIGINAL and tierHours.ORIGINAL < tierHours.PREMIUM,
        name .. " work keeps the tier order of battery life")
end
assertNear(hours.light.LIZARD, 22.4, 1.0, "a Lizard battery lasts ~22 h of light work")
assertTrue(hours.light.PREMIUM / hours.light.LIZARD < 1.5,
    "in light work the tiers stay close together")
assertTrue(hours.heavy.LIZARD / hours.light.LIZARD < 0.35,
    "rough, hot work with deep discharges kills a cheap battery")
assertTrue(hours.heavy.PREMIUM / hours.light.PREMIUM > 0.55,
    "a premium battery resists heavy work")

-- Price check: per hour a Lizard battery is cheapest in light work and a
-- Premium battery is cheapest in heavy work.
local pricing = ADS_Config.MAINTENANCE.CONSUMABLE_PRICING
local prices = pricing.GRADED_CONSUMABLES.battery
do
    local m = prices.PRICES.M
    local function perHour(name, tier)
        return m[tier] / hours[name][tier]
    end
    assertTrue(perHour("light", "LIZARD") < perHour("light", "ORIGINAL")
        and perHour("light", "ORIGINAL") < perHour("light", "PREMIUM"),
        "in light work the cheaper battery costs less per hour")
    assertTrue(perHour("heavy", "PREMIUM") < perHour("heavy", "ORIGINAL")
        and perHour("heavy", "ORIGINAL") < perHour("heavy", "LIZARD"),
        "in heavy work the premium battery costs less per hour")
end

print("ADS_BatteryTierTest: PASS")

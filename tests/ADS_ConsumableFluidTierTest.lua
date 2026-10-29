-- Fluid tier mixing tests for scripts/core/ADS_Consumables.lua.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_ConsumableFluidTierTest.lua")

local function assertEqual(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

local function assertNear(actual, expected, tolerance, message)
    if type(actual) ~= "number" or math.abs(actual - expected) > tolerance then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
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
    end,
    getVehicleCapability = function()
        return false
    end
}

ADS_Components = {
    hasComponentSystem = function()
        return true
    end,
    getComponentSystemResource = function()
        return 1.0
    end
}

ADS_VehicleProfile = {
    getFluidCapacity = function()
        return 100
    end
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_Consumables.lua")

local M = ADS_Consumables

local FLUID_KEYS = {"motorOil", "transmissionHydraulicOil", "coolant"}
local TIERS = {"LIZARD", "ORIGINAL", "PREMIUM"}

local function weakestTier(firstTier, secondTier)
    return M.OIL_TIERS[math.min(M.OIL_TIERS[firstTier], M.OIL_TIERS[secondTier])]
end

local function makeVehicle(level, tier)
    return {
        isServer = true,
        spec_AdvancedDamageSystem = {
            consumables = {
                motorOil = {
                    level = level,
                    quality = 1.0,
                    tier = tier
                },
                transmissionHydraulicOil = {
                    level = level,
                    quality = 1.0,
                    tier = tier
                },
                coolant = {
                    level = level,
                    quality = 1.0,
                    tier = tier
                }
            }
        }
    }
end

-- A real drain preserves the previous tier for compatibility, but the first
-- manual pour afterwards establishes the supplied tier. Later pour frames
-- retain it instead of falling back to the tier recorded before draining.
for _, fluidKey in ipairs(FLUID_KEYS) do
    for _, addedTier in ipairs(TIERS) do
        local manualVehicle = makeVehicle(1.0, "ORIGINAL")
        assertEqual(M.drainFluid(manualVehicle, fluidKey), true,
            "a full drain succeeds for " .. fluidKey)
        assertEqual(manualVehicle.spec_AdvancedDamageSystem.consumables[fluidKey].tier, "ORIGINAL",
            "a full drain preserves the recorded tier for " .. fluidKey)
        assertEqual(M.addFluidVolume(manualVehicle, fluidKey, 10, addedTier, true), 10,
            "the first manual pour adds its requested volume for " .. fluidKey)
        assertEqual(manualVehicle.spec_AdvancedDamageSystem.consumables[fluidKey].tier, addedTier,
            "an empty manual fill adopts its supplied tier for " .. fluidKey)
        assertEqual(M.addFluidVolume(manualVehicle, fluidKey, 10, addedTier, true), 10,
            "the following manual pour adds its requested volume for " .. fluidKey)
        assertEqual(manualVehicle.spec_AdvancedDamageSystem.consumables[fluidKey].tier, addedTier,
            "a multi-frame manual fill retains its tier for " .. fluidKey)
    end
end

-- A nonzero remnant is still a mixture, even when it is tiny. Check every
-- existing/additional tier pair through the manual volume API.
for _, existingTier in ipairs(TIERS) do
    for _, addedTier in ipairs(TIERS) do
        local mixedVehicle = makeVehicle(0.0001, existingTier)
        assertEqual(M.addFluidVolume(mixedVehicle, "motorOil", 1, addedTier, true), 1,
            "a partial manual refill adds its requested volume")
        assertEqual(mixedVehicle.spec_AdvancedDamageSystem.consumables.motorOil.tier,
            weakestTier(existingTier, addedTier),
            "manual mixing uses the weakest tier for " .. existingTier .. "+" .. addedTier)
    end
end

local clientVehicle = makeVehicle(0.0, "ORIGINAL")
clientVehicle.isServer = false
assertEqual(M.addFluidVolume(clientVehicle, "motorOil", 10, "PREMIUM", true), 0,
    "a client cannot change fluid state")
assertEqual(clientVehicle.spec_AdvancedDamageSystem.consumables.motorOil.tier, "ORIGINAL",
    "a client-side no-op preserves the recorded tier")

-- Workshop top-up uses the same central tier calculation. Its random service
-- level is pinned here to verify all empty-fill and mixed-tier outcomes.
local savedMinimum = ADS_Config.CONSUMABLES.FLUID_SERVICE_LEVEL_MIN
local savedMaximum = ADS_Config.CONSUMABLES.FLUID_SERVICE_LEVEL_MAX
ADS_Config.CONSUMABLES.FLUID_SERVICE_LEVEL_MIN = 0.96
ADS_Config.CONSUMABLES.FLUID_SERVICE_LEVEL_MAX = 0.96
for _, fluidKey in ipairs(FLUID_KEYS) do
    for _, addedTier in ipairs(TIERS) do
        local workshopVehicle = makeVehicle(0.0, "ORIGINAL")
        assertEqual(M.topUpFluid(workshopVehicle, fluidKey, addedTier), true,
            "an empty workshop top-up succeeds for " .. fluidKey)
        assertEqual(workshopVehicle.spec_AdvancedDamageSystem.consumables[fluidKey].tier, addedTier,
            "an empty workshop fill adopts its supplied tier for " .. fluidKey)
        assertNear(workshopVehicle.spec_AdvancedDamageSystem.consumables[fluidKey].level, 0.96, 0.0001,
            "the workshop uses its configured service level for " .. fluidKey)
    end
end
for _, existingTier in ipairs(TIERS) do
    for _, addedTier in ipairs(TIERS) do
        local mixedVehicle = makeVehicle(0.0001, existingTier)
        assertEqual(M.topUpFluid(mixedVehicle, "motorOil", addedTier), true,
            "a partial workshop top-up succeeds")
        assertEqual(mixedVehicle.spec_AdvancedDamageSystem.consumables.motorOil.tier,
            weakestTier(existingTier, addedTier),
            "workshop mixing uses the weakest tier for " .. existingTier .. "+" .. addedTier)
    end
end
ADS_Config.CONSUMABLES.FLUID_SERVICE_LEVEL_MIN = savedMinimum
ADS_Config.CONSUMABLES.FLUID_SERVICE_LEVEL_MAX = savedMaximum

for _, fluidKey in ipairs(FLUID_KEYS) do
    for _, addedTier in ipairs(TIERS) do
        local replacementVehicle = makeVehicle(0.4, "LIZARD")
        assertEqual(M.replaceFluid(replacementVehicle, fluidKey, addedTier), true,
            "a fluid replacement succeeds for " .. fluidKey)
        assertEqual(replacementVehicle.spec_AdvancedDamageSystem.consumables[fluidKey].tier, addedTier,
            "a full replacement keeps its supplied tier for " .. fluidKey)
    end
end

print("ADS_ConsumableFluidTierTest: PASS")

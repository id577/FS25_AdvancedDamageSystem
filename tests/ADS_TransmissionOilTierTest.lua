-- Transmission/hydraulic oil tier balance tests: oil ageing by tier, load and
-- transmission temperature, the filter capacity and bypass
-- (scripts/core/ADS_Consumables.lua) and the oil film
-- protection of the transmission, final drive and hydraulic components
-- (ADS_Consumables.getOilStressProfile used by scripts/core/ADS_Components.lua).
-- Run with a Lua 5.1+ host: dofile("tests/ADS_TransmissionOilTierTest.lua")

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
    end,
    hasCVTTransmission = function()
        return false
    end
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Consumables.lua")

local M = ADS_Consumables
local TIERS = {"LIZARD", "ORIGINAL", "PREMIUM"}
local OIL = "transmissionHydraulicOil"

local function makeVehicle(tier, quality, motorOilTier)
    local spec = {
        consumables = {
            motorOil = {level = 1.0, quality = 1.0, tier = motorOilTier or "ORIGINAL"},
            transmissionHydraulicOil = {level = 1.0, quality = quality or 1.0, tier = tier},
            transmissionHydraulicOilFilter = {clogging = 0.0, tier = "ORIGINAL"}
        }
    }
    local vehicle = {
        isServer = true,
        spec_AdvancedDamageSystem = spec
    }
    vehicle.getIsMotorStarted = function()
        return true
    end
    return vehicle
end

-- ----------------------------------------------------------
--                    OIL FILM PROTECTION
-- ----------------------------------------------------------

local expectedScales = {LIZARD = 1.5, ORIGINAL = 1.0, PREMIUM = 0.7}
for _, tier in ipairs(TIERS) do
    assertNear(M.getOilStressScale(makeVehicle(tier, 1.0), OIL, "pullOverload"),
        expectedScales[tier], 0.0001, "fresh " .. tier .. " oil scales the pull overload factor")
    assertNear(M.getOilStressScale(makeVehicle(tier, 0.75), OIL, "heavyLift"),
        expectedScales[tier] * 1.25, 0.0001, "half-aged " .. tier .. " oil protects the hydraulics worse")
end
assertNear(M.getOilStressScale(makeVehicle("LIZARD", 1.0), OIL, "wheelSlip"), 1.0, 0.0001,
    "factors outside the oil film protection are not scaled")
assertNear(M.getOilStressScale(makeVehicle("PREMIUM", 1.0, "LIZARD"), "motorOil", "engineLoad"), 1.5, 0.0001,
    "the engine keeps the protection of its own oil")

-- ----------------------------------------------------------
--                   OIL AGEING BY TIER
-- ----------------------------------------------------------

-- Transmission temperatures of the transmission thermal model: the oil cooler
-- holds 70-80 C in normal work; heavy draft with slip or heat goes above 95 C.
local CONDITIONS = {
    light = {load = 0.60, temperature = 76, fuelUsage = 0.35},
    medium = {load = 0.88, temperature = 86, fuelUsage = 0.60},
    heavy = {load = 0.97, temperature = 98, fuelUsage = 0.95}
}

local function applyCondition(vehicle, condition)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.dynamicMotorLoad = condition.load
    spec.transmissionTemperature = condition.temperature
    spec.fuelState = {smoothedUsageRatio = condition.fuelUsage}
    return spec
end

-- Hours until the oil quality reaches the bad-quality threshold. The filter is
-- replaced every 10 h as in the seasonal service; a Premium filter then never
-- reaches its bypass, so only the oil is compared.
local function hoursToBadQuality(tier, condition, filterTier)
    local vehicle = makeVehicle(tier, 1.0)
    local spec = applyCondition(vehicle, condition)
    spec.consumables.transmissionHydraulicOilFilter.tier = filterTier or "PREMIUM"
    local stepMs = 5 * 60 * 1000
    local elapsedMs = 0
    local threshold = ADS_Config.CONSUMABLES.HYDRAULIC_OIL_BAD_QUALITY_THRESHOLD
    while spec.consumables[OIL].quality > threshold and elapsedMs < 100 * 3600 * 1000 do
        M.updateTransmissionHydraulicConsumables(vehicle, stepMs)
        elapsedMs = elapsedMs + stepMs
        if elapsedMs % (10 * 3600 * 1000) == 0 then
            spec.consumables.transmissionHydraulicOilFilter.clogging = 0.0
        end
    end
    return elapsedMs / (3600 * 1000)
end

local hours = {}
for name, condition in pairs(CONDITIONS) do
    hours[name] = {}
    for _, tier in ipairs(TIERS) do
        hours[name][tier] = hoursToBadQuality(tier, condition)
    end
end

assertNear(hours.light.LIZARD, 20.0, 0.6,
    "Lizard oil lasts the 20 h full-service interval of light work")
assertTrue(hours.light.LIZARD < hours.light.ORIGINAL and hours.light.ORIGINAL < hours.light.PREMIUM,
    "light work keeps the tier order of oil life")
assertTrue(hours.light.PREMIUM / hours.light.LIZARD < 1.25,
    "in light work the tiers stay close together")
assertTrue(hours.heavy.LIZARD / hours.light.LIZARD < 0.60,
    "heavy work breaks cheap oil down")
assertTrue(hours.heavy.PREMIUM / hours.light.PREMIUM > 0.90,
    "premium oil hardly reacts to heavy work")
assertTrue(hours.medium.ORIGINAL / hours.light.ORIGINAL > 0.95,
    "medium work stays within the Original oil temperature range")

-- ----------------------------------------------------------
--                 FILTER CAPACITY AND BYPASS
-- ----------------------------------------------------------

-- Each filter tier reaches ~47% clogging in one 10 h seasonal interval of the
-- work it is rated for.
local function filterCloggingAfterHours(filterTier, condition, hoursToRun)
    local vehicle = makeVehicle("ORIGINAL", 1.0)
    local spec = applyCondition(vehicle, condition)
    spec.consumables.transmissionHydraulicOilFilter.tier = filterTier
    local stepMs = 60 * 1000
    for _ = 1, math.floor(hoursToRun * 60) do
        M.updateTransmissionHydraulicConsumables(vehicle, stepMs)
    end
    return spec.consumables.transmissionHydraulicOilFilter.clogging
end

assertNear(filterCloggingAfterHours("LIZARD", CONDITIONS.light, 10), 0.47, 0.02,
    "a Lizard filter is rated for one seasonal interval of light work")
assertNear(filterCloggingAfterHours("ORIGINAL", CONDITIONS.medium, 10), 0.47, 0.02,
    "an Original filter is rated for one seasonal interval of medium work")
assertNear(filterCloggingAfterHours("PREMIUM", CONDITIONS.heavy, 10), 0.47, 0.02,
    "a Premium filter is rated for one seasonal interval of heavy work")

assertTrue(hoursToBadQuality("ORIGINAL", CONDITIONS.heavy, "LIZARD") < hours.heavy.ORIGINAL * 0.7,
    "an overloaded filter in heavy work shortens the oil life")

local function unfilteredShare(clogging, filterTier)
    local vehicle = makeVehicle("ORIGINAL", 1.0)
    local spec = applyCondition(vehicle, CONDITIONS.light)
    spec.consumables.transmissionHydraulicOilFilter.tier = filterTier or "ORIGINAL"
    spec.consumables.transmissionHydraulicOilFilter.clogging = clogging
    M.updateTransmissionHydraulicConsumables(vehicle, 1000)
    return 1 - spec.debugData.transmissionHydraulicConsumables.oilFilterCaptureShare
end
assertNear(unfilteredShare(0.45), 0.0, 0.0001, "a filter below the bypass threshold holds back everything")
assertNear(unfilteredShare(0.625), 0.5, 0.001, "a half-open Original bypass passes half of the contamination")
assertNear(unfilteredShare(0.75), 1.0, 0.0001, "an Original bypass is fully open at 75% clogging")
assertNear(unfilteredShare(0.75, "LIZARD"), 1.0, 0.0001, "a Lizard bypass is fully open at 75% clogging")
assertNear(unfilteredShare(0.75, "PREMIUM"), 0.5, 0.001, "the Premium bypass opens gradually up to full clogging")

-- ----------------------------------------------------------
--               COMPONENT WEAR HOOK
-- ----------------------------------------------------------

local factorValues = {pullOverload = 0.4, transmissionOverheat = 0.1, heavyLift = 0.3, engineLoad = 0.4}
ADS_Factors = {
    get = function(_, factorId)
        return factorValues[factorId] or 0
    end,
    getEventCount = function()
        return 0
    end
}
ADS_VehiclePerformance = {
    ConditionRegistry = {},
    CONDITION_KINDS = {COMPONENT = "component"},
    beginEffectUpdateBatch = function() end,
    endEffectUpdateBatch = function() end,
    resolveEffectForComponent = function()
        return 1.0
    end,
    didCrossEffectThreshold = function()
        return false
    end,
    didResolvedEffectBucketChange = function()
        return false
    end,
    raiseDirty = function() end,
    markDirty = function() end
}

dofile("scripts/core/ADS_Components.lua")
ADS_Components.isComponentActive = function()
    return true
end
ADS_Components.recalculateSystemResources = function() end
ADS_Components.markDirty = function() end

local function componentFactorWear(tier, quality, componentId)
    local vehicle = makeVehicle(tier, quality)
    vehicle.getIsADSExcluded = function()
        return false
    end
    vehicle.spec_AdvancedDamageSystem.components = {[componentId] = {}}
    ADS_Components.update(vehicle, 1000)
    return vehicle.spec_AdvancedDamageSystem.componentDebug[componentId].factorWearRate
end

for _, componentId in ipairs({"powershiftClutchPack", "differentialFinalDrive", "mainHydraulicPump"}) do
    local original = componentFactorWear("ORIGINAL", 1.0, componentId)
    assertNear(componentFactorWear("LIZARD", 1.0, componentId) / original, 1.5, 0.0001,
        "Lizard oil raises the load wear of " .. componentId)
    assertNear(componentFactorWear("PREMIUM", 1.0, componentId) / original, 0.7, 0.0001,
        "Premium oil lowers the load wear of " .. componentId)
end
assertNear(componentFactorWear("LIZARD", 1.0, "cylinderPistonCranktrain"),
    componentFactorWear("PREMIUM", 1.0, "cylinderPistonCranktrain"), 0.000001,
    "engine components ignore the transmission oil tier")

-- ----------------------------------------------------------
--                        OVERFILL
-- ----------------------------------------------------------

-- Above START_LEVEL the excess is pushed out through the breather and the
-- foamed oil lubricates worse, both quadratic up to the overfill ceiling.
do
    local vehicle = makeVehicle("ORIGINAL", 1.0)
    local spec = applyCondition(vehicle, CONDITIONS.light)
    local oil = spec.consumables[OIL]
    oil.level = M.getFluidLevelCeiling(OIL)
    M.updateTransmissionHydraulicConsumables(vehicle, 1)
    assert(spec.transmissionHydraulicLubricationLevel <= 1.0 - ADS_Config.RUNTIME_STATES.TRANSMISSION_OIL_OVERFILL.LUBRICATION_LOSS + 0.01,
        "fully overfilled oil foams and lubricates worse")
    local stepMs, elapsedMs = 60 * 1000, 0
    while oil.level > 1.15 and elapsedMs < 10 * 3600 * 1000 do
        M.updateTransmissionHydraulicConsumables(vehicle, stepMs)
        elapsedMs = elapsedMs + stepMs
    end
    assertNear(elapsedMs / 3600000, 1.0, 0.25, "the excess falls from the ceiling to 1.15 in about an engine hour")
    oil.level, oil.quality = 1.04, 1.0
    M.updateTransmissionHydraulicConsumables(vehicle, 1)
    assertNear(spec.transmissionHydraulicLubricationLevel, 1.0, 0.0001, "a level just above MAX has no effect")
end

print("ADS_TransmissionOilTierTest: PASS")

-- Motor oil tier balance tests: oil ageing by tier and load, the oil filter
-- capacity and bypass (scripts/core/ADS_Consumables.lua) and the oil film
-- protection of the
-- engine components (ADS_Consumables.getMotorOilEngineStressProfile used by
-- scripts/core/ADS_Components.lua).
-- Run with a Lua 5.1+ host: dofile("tests/ADS_MotorOilTierTest.lua")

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

local function makeVehicle(tier, quality)
    local spec = {
        consumables = {
            motorOil = {level = 1.0, quality = quality or 1.0, tier = tier},
            oilFilter = {clogging = 0.0, tier = "ORIGINAL"},
            airFilter = {clogging = 0.0, tier = "ORIGINAL", installed = true},
            engineDeposits = {level = 0.0}
        }
    }
    local vehicle = {
        isServer = true,
        spec_AdvancedDamageSystem = spec
    }
    vehicle.getIsMotorStarted = function()
        return true
    end
    vehicle.getLastSpeed = function()
        return 10
    end
    return vehicle
end

-- ----------------------------------------------------------
--                    OIL FILM PROTECTION
-- ----------------------------------------------------------

local expectedLoadScales = {LIZARD = 1.5, ORIGINAL = 1.0, PREMIUM = 0.7}
for _, tier in ipairs(TIERS) do
    assertNear(M.getMotorOilEngineStressScale(makeVehicle(tier, 1.0), "engineLoad"),
        expectedLoadScales[tier], 0.0001, "fresh " .. tier .. " oil scales the engine load factor")
    assertNear(M.getMotorOilEngineStressScale(makeVehicle(tier, 0.75), "engineLoad"),
        expectedLoadScales[tier] * 1.25, 0.0001, "half-aged " .. tier .. " oil protects worse")
    assertNear(M.getMotorOilEngineStressScale(makeVehicle(tier, 0.2), "engineLoad"),
        expectedLoadScales[tier] * 1.5, 0.0001, "the ageing increase of " .. tier .. " oil is capped")
end
assertNear(M.getMotorOilEngineStressScale(makeVehicle("LIZARD", 1.0), "airRestriction"), 1.0, 0.0001,
    "factors outside the oil film protection are not scaled")
assertTrue(M.getMotorOilEngineStressProfile({spec_AdvancedDamageSystem = {consumables = {}}}) == nil,
    "a vehicle without motor oil has no oil film profile")

-- ----------------------------------------------------------
--                   OIL AGEING BY TIER
-- ----------------------------------------------------------

local CONDITIONS = {
    light = {load = 0.60, temperature = 88, fuelUsage = 0.35},
    medium = {load = 0.88, temperature = 94, fuelUsage = 0.60},
    heavy = {load = 0.97, temperature = 102, fuelUsage = 0.95}
}

local function applyCondition(vehicle, condition)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.dynamicMotorLoad = condition.load
    spec.engineTemperature = condition.temperature
    spec.fuelState = {smoothedUsageRatio = condition.fuelUsage}
    return spec
end

-- Hours until the oil quality reaches the bad-quality threshold.
local function hoursToBadQuality(tier, condition, filterTier, filterClogging)
    local vehicle = makeVehicle(tier, 1.0)
    local spec = applyCondition(vehicle, condition)
    spec.consumables.oilFilter.tier = filterTier or "ORIGINAL"
    spec.consumables.oilFilter.clogging = filterClogging or 0.0
    local stepMs = 60 * 1000
    local elapsedMs = 0
    local threshold = ADS_Config.CONSUMABLES.MOTOR_OIL_BAD_QUALITY_THRESHOLD
    while spec.consumables.motorOil.quality > threshold and elapsedMs < 50 * 3600 * 1000 do
        M.updateEngineConsumables(vehicle, stepMs)
        elapsedMs = elapsedMs + stepMs
    end
    return elapsedMs / (3600 * 1000)
end

local lightHours = {}
local heavyHours = {}
for _, tier in ipairs(TIERS) do
    lightHours[tier] = hoursToBadQuality(tier, CONDITIONS.light)
    -- Heavy work with the filter rated for it, so only the oil is compared.
    heavyHours[tier] = hoursToBadQuality(tier, CONDITIONS.heavy, "PREMIUM")
end

assertTrue(lightHours.LIZARD >= 4.9 and lightHours.LIZARD <= 5.3,
    "Lizard oil lasts about 5 hours of light work, got " .. lightHours.LIZARD)
assertTrue(lightHours.LIZARD < lightHours.ORIGINAL and lightHours.ORIGINAL < lightHours.PREMIUM,
    "light work keeps the tier order of oil life")
assertTrue(lightHours.PREMIUM / lightHours.LIZARD < 1.25,
    "in light work the tiers stay close together")
assertTrue(heavyHours.LIZARD / lightHours.LIZARD < 0.70,
    "heavy work breaks cheap oil down")
assertTrue(heavyHours.PREMIUM / lightHours.PREMIUM > 0.90,
    "premium oil hardly reacts to heavy work")

-- ----------------------------------------------------------
--                OIL FILTER CAPACITY AND BYPASS
-- ----------------------------------------------------------

-- Each filter tier reaches ~47% clogging in one 5 h interval of the work it
-- is rated for.
local function filterCloggingAfterHours(filterTier, condition, hours)
    local vehicle = makeVehicle("ORIGINAL", 1.0)
    local spec = applyCondition(vehicle, condition)
    spec.consumables.oilFilter.tier = filterTier
    local stepMs = 60 * 1000
    for _ = 1, math.floor(hours * 60) do
        M.updateEngineConsumables(vehicle, stepMs)
    end
    return spec.consumables.oilFilter.clogging
end

assertNear(filterCloggingAfterHours("LIZARD", CONDITIONS.light, 5), 0.47, 0.02,
    "a Lizard filter is rated for one interval of light work")
assertNear(filterCloggingAfterHours("ORIGINAL", CONDITIONS.medium, 5), 0.47, 0.02,
    "an Original filter is rated for one interval of medium work")
assertNear(filterCloggingAfterHours("PREMIUM", CONDITIONS.heavy, 5), 0.47, 0.02,
    "a Premium filter is rated for one interval of heavy work")
assertTrue(filterCloggingAfterHours("LIZARD", CONDITIONS.heavy, 5) > 0.5,
    "heavy work overloads a Lizard filter within one interval")

-- Below the bypass threshold no contamination reaches the oil; above it the
-- valve opens progressively.
local function unfilteredShare(clogging, filterTier)
    local vehicle = makeVehicle("ORIGINAL", 1.0)
    local spec = applyCondition(vehicle, CONDITIONS.light)
    spec.consumables.oilFilter.tier = filterTier or "ORIGINAL"
    spec.consumables.oilFilter.clogging = clogging
    M.updateEngineConsumables(vehicle, 1000)
    return 1 - spec.debugData.engineConsumables.oilFilterCaptureShare
end
assertNear(unfilteredShare(0.45), 0.0, 0.0001, "a filter below the bypass threshold holds back everything")
assertNear(unfilteredShare(0.625), 0.5, 0.001, "a half-open Original bypass passes half of the contamination")
assertNear(unfilteredShare(0.75), 1.0, 0.0001, "an Original bypass is fully open at 75% clogging")
assertNear(unfilteredShare(0.75, "LIZARD"), 1.0, 0.0001, "a Lizard bypass is fully open at 75% clogging")
assertNear(unfilteredShare(0.75, "PREMIUM"), 0.5, 0.001, "the Premium bypass opens gradually up to full clogging")

assertTrue(hoursToBadQuality("ORIGINAL", CONDITIONS.heavy, "LIZARD") < heavyHours.ORIGINAL * 0.85,
    "an overloaded filter in heavy work shortens the oil life")

local cloggedFilterHours = hoursToBadQuality("ORIGINAL", CONDITIONS.light, "ORIGINAL", 1.0)
assertTrue(cloggedFilterHours < lightHours.ORIGINAL * 0.55,
    "a fully clogged filter roughly halves the oil life, got " .. cloggedFilterHours)

-- ----------------------------------------------------------
--               ENGINE COMPONENT WEAR HOOK
-- ----------------------------------------------------------

local factorValues = {engineLoad = 0.4, engineOverheat = 0.1, ptoSharpAngle = 0.0, vibration = 0.0}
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

local crankLizard = componentFactorWear("LIZARD", 1.0, "cylinderPistonCranktrain")
local crankOriginal = componentFactorWear("ORIGINAL", 1.0, "cylinderPistonCranktrain")
local crankPremium = componentFactorWear("PREMIUM", 1.0, "cylinderPistonCranktrain")
assertNear(crankLizard / crankOriginal, 1.5, 0.0001, "Lizard oil raises load and heat wear of the cranktrain")
assertNear(crankPremium / crankOriginal, 0.7, 0.0001, "Premium oil lowers load and heat wear of the cranktrain")
assertNear(componentFactorWear("ORIGINAL", 0.5, "cylinderPistonCranktrain") / crankOriginal, 1.5, 0.0001,
    "worn oil raises the cranktrain wear")
assertNear(componentFactorWear("LIZARD", 1.0, "ptoClutch"), componentFactorWear("PREMIUM", 1.0, "ptoClutch"),
    0.000001, "components outside the engine oil circuit ignore the oil tier")

print("ADS_MotorOilTierTest: PASS")

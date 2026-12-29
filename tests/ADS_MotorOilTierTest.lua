-- Motor oil balance: load-dependent burn, ageing by tier, filter capacity
-- and bypass, oil film protection and consumption from worn components.
-- Engine oil pressure limits the film once the shaft has spun up.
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
    assertNear(M.getOilStressScale(makeVehicle(tier, 1.0), "motorOil", "engineLoad"),
        expectedLoadScales[tier], 0.0001, "fresh " .. tier .. " oil scales the engine load factor")
    assertNear(M.getOilStressScale(makeVehicle(tier, 0.75), "motorOil", "engineLoad"),
        expectedLoadScales[tier] * 1.25, 0.0001, "half-aged " .. tier .. " oil protects worse")
    assertNear(M.getOilStressScale(makeVehicle(tier, 0.2), "motorOil", "engineLoad"),
        expectedLoadScales[tier] * 1.5, 0.0001, "the ageing increase of " .. tier .. " oil is capped")
end
assertNear(M.getOilStressScale(makeVehicle("LIZARD", 1.0), "motorOil", "airRestriction"), 1.0, 0.0001,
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

-- ----------------------------------------------------------
--               OIL CONSUMPTION FROM ENGINE WEAR
-- ----------------------------------------------------------

-- Replace the stress test stub so the real effect buckets and stacking apply.
ADS_VehiclePerformance = nil
dofile("scripts/core/ADS_VehiclePerformance.lua")

local function oilAfterHour(pistons, head, turbo, condition, tier)
    local vehicle = makeVehicle(tier or "ORIGINAL")
    local spec = applyCondition(vehicle, condition or CONDITIONS.light)
    if condition and condition.stationary then
        vehicle.getLastSpeed = function() return 0 end
    end
    ADS_VehiclePerformance.initializeState(vehicle)
    spec.components = {
        cylinderPistonCranktrain = {resource = pistons},
        cylinderHeadValveTrain = {resource = head},
        turbocharger = turbo and {resource = turbo} or nil
    }
    for _ = 1, 60 do
        M.updateEngineConsumables(vehicle, 60000)
    end
    return spec.consumables.motorOil, spec.consumables
end

local healthy = oilAfterHour(1, 1, 1)
local newEngineScale = 2 / 8.5625
assertNear(1 - healthy.level, 0.016 * newEngineScale, 1e-6, "new engine uses little oil")
local worn = oilAfterHour(0.275, 0.275, 0.275)
assertNear(worn.quality, healthy.quality, 1e-6, "oil burn alone does not age oil faster")

do
    local work = {load = 0.80, temperature = 90}
    for _, sample in ipairs({
        {1, 2}, {0.75, 4}, {0.55, 8}, {0.50, 11}, {0.40, 17}, {0.30, 26},
        {0.275, 28}, {0.20, 34}, {0.10, 40}, {0, 47}
    }) do
        local r = sample[1]
        local oil = oilAfterHour(r, r, r, work)
        assertNear((1 - oil.level) * 500, sample[2], 1e-6, "interval loss at resource " .. r)
    end
    local pistons = oilAfterHour(0.50, 1, 1, work)
    assertNear((1 - pistons.level) * 500, 2 + 9 * 17 / 33, 1e-6, "pistons contribute only their share")
    local atmospheric = oilAfterHour(0, 0, nil, work)
    assertNear((1 - atmospheric.level) * 500, 2 + 45 * 25 / 33, 1e-6, "no turbo contribution")
    local extreme = oilAfterHour(0, 0, 0, {load = 1.15, temperature = 90}, "LIZARD")
    assertNear(1 - extreme.level, 0.235260516, 1e-7, "extreme burn retains the full load response")
end

do
    local V = ADS_VehiclePerformance
    local id = "MOTOR_OIL_CONSUMPTION_MODIFIER"
    local unit = makeVehicle("ORIGINAL", 1)
    local spec = applyCondition(unit, CONDITIONS.light)
    V.initializeState(unit)
    spec.components = {cylinderPistonCranktrain = {resource = 1}}
    assertTrue(V.resolveEffect(unit, id) == nil, "no wear loss on a new engine")
    local def = ADS_Components.getComponentDefinition("cylinderPistonCranktrain", unit)
    spec.components.cylinderPistonCranktrain.resource = 0.9
    local first = V.resolveEffect(unit, id, true)
    spec.resolvedEffectCache[id] = {revision = spec.effectRevision, effect = first}
    spec.components.cylinderPistonCranktrain.resource = 0.89
    local changed, discrete = V.didResolvedEffectBucketChange(unit, def, 0.10, 0.11)
    assertTrue(not changed and not discrete and V.resolveEffect(unit, id).value > first.value,
        "small wear changes refresh oil alone without forcing a component packet")

    spec.activeBreakdowns.TURBOCHARGER_FAILURE = {componentId = "turbocharger", breakdownProgress = 1}
    spec.resolvedEffectCache = {}
    local extra = V.resolveEffect(unit, id).value
    assertNear(extra, 1 + (0.88 / 8.5625) * 17 / 33, 1e-6, "turbo failure stacks with wear")
    M.updateEngineConsumables(unit, 60000)
    assertNear(spec.debugData.engineConsumables.levelToReducePerInterval,
        0.08 * (newEngineScale + extra), 1e-6, "failure adds its full reference loss")
    spec.activeBreakdowns = {MOTOR_OIL_OVERFILL = {breakdownProgress = 1}}
    spec.resolvedEffectCache = {}
    M.updateEngineConsumables(unit, 60000)
    assertNear(spec.debugData.engineConsumables.levelToReducePerInterval,
        0.08 * (newEngineScale + 10), 1e-6, "overfill retains the original additive cap")
end

-- ----------------------------------------------------------
--                   OIL CONSUMPTION BY LOAD
-- ----------------------------------------------------------

local idle = {load = 0.15, temperature = 90, fuelUsage = 0.08, stationary = true}
local idling, idleState = oilAfterHour(1, 1, 1, idle)
assertNear(1 - idling.level, 0.0088 * newEngineScale, 1e-6, "idle at 15% load burns 55% of the reference rate")
assertNear(idleState.engineDeposits.level, 1, 1e-6, "reduced idle burn leaves deposits intact")
assertNear(1 - oilAfterHour(0.275, 0.275, 0.275, idle).level, (1 - worn.level) * 0.55, 1e-6, "wear still raises idle burn")
assertNear(1 - oilAfterHour(1, 1, 1, {load = 0, temperature = 90}).level, 0.0064 * newEngineScale, 1e-6,
    "running without load still burns oil")
assertNear(1 - oilAfterHour(1, 1, 1, {load = 0.15, temperature = 105}).level, 0.01136 * newEngineScale, 1e-6,
    "low load does not discount the heat penalty")

local _, reference = oilAfterHour(1, 1, 1)
local working, workState = oilAfterHour(1, 1, 1, {load = 0.80, temperature = 88, fuelUsage = 0.35})
assertNear(working.level, 0.996, 1e-6, "halfway from 60% to full load adds a quarter of full-load burn increase")
assertNear(working.quality, healthy.quality, 1e-6, "the burn curve does not advance oil ageing")
assertNear(workState.oilFilter.clogging, reference.oilFilter.clogging, 1e-6, "unchanged soot at equal fuel use")

-- Lizard matches Original through medium loads. Heat and ageing still use
-- Lizard's own response even when both oils burn at the same normal rate.
assertNear(1 - oilAfterHour(0.275, 0.275, 0.275, idle, "LIZARD").level, (1 - worn.level) * 0.55, 1e-6,
    "worn engines burn Lizard and Original equally at idle without overheating")
assertNear(1 - oilAfterHour(1, 1, 1, {load = 0.60, temperature = 105}, "LIZARD").level, 0.0275 * newEngineScale, 1e-6,
    "Lizard keeps its full heat penalty at moderate load")
local overloaded, overloadState = oilAfterHour(1, 1, 1, {load = 1.15, temperature = 90, fuelUsage = 0.95})
assertNear(overloaded.quality, 0.8045, 1e-6, "Original oil ageing under overload is unchanged")
assertNear(overloadState.oilFilter.clogging, 0.27846, 1e-6, "overload still fills the filter at the same rate")

-- Hourly loss per reference multiplier at 90 C, in tier order. The transition has flat blend
-- weights at both ends and reaches each tier's own rate at full load.
for _, sample in ipairs({
    {0.60, 0.016, 0.016, 0.0136},
    {0.80, 0.017125, 0.017125, 0.0139825},
    {0.85, 0.0186478, 0.0177578125, 0.01419765625},
    {0.90, 0.0221043, 0.01853125, 0.014460625},
    {0.95, 0.0269209, 0.01944531, 0.01477141},
    {1.00, 0.0313375, 0.0205, 0.01513},
    {1.05, 0.03477402, 0.02169531, 0.01553641},
    {1.10, 0.03861484, 0.02303125, 0.01599063},
    {1.15, 0.04285996, 0.02450781, 0.01649266}
}) do
    for index, tier in ipairs(TIERS) do
        local oil = oilAfterHour(1, 1, 1, {load = sample[1], temperature = 90}, tier)
        assertNear(1 - oil.level, sample[index + 1] * newEngineScale, 1e-6, tier .. " oil loss at load " .. sample[1])
    end
end

-- ----------------------------------------------------------
--                   ENGINE OIL PRESSURE
-- ----------------------------------------------------------

do
    local vehicle = makeVehicle("ORIGINAL")
    local spec = applyCondition(vehicle, CONDITIONS.light)
    ADS_VehiclePerformance.initializeState(vehicle)
    local oil = spec.consumables.motorOil
    local motor = {minRpm = 800, maxRpm = 2200}
    function vehicle:getMotor() return motor end
    local function sample(rpm, temperature, level)
        motor.lastMotorRpm, spec.engineTemperature, oil.level = rpm, temperature, level
        M.updateEngineOilPressure(vehicle)
        return spec.engineOilPressureBar, spec.engineOilPressureFactor
    end
    local function check(rpm, temperature, level, bar, factor, label)
        local pressure, adequacy = sample(rpm, temperature, level)
        assertNear(pressure, bar, 1e-6, label .. " pressure")
        assertNear(adequacy, factor, 1e-6, label .. " adequacy")
    end

    check(800, 90, 1, 1.5, 1, "warm idle")
    check(1500, 90, 1, 2.5, 1, "warm midrange")
    check(2200, 90, 0.8, 3.5, 1, "pickup still covered")
    check(2200, -15, 1, 6, 1, "cold relief valve")
    check(2200, 0, 0.8, 6, 1, "cold pickup still fully covered")
    check(2200, 0, 0.4, 2.375, 0.95, "cold bonus limited before pickup loss")
    assertNear(spec.engineOilFullPickupRatio, 2.4, 1e-6, "serviced comparison uses full pickup")
    check(800, 0, 0.4, 1.65, 1, "idle cold bonus below relief pressure")
    check(2200, 45, 0.4, 2.275, 0.91, "partly warmed oil")
    check(2200, 0, 0.25, 0.946250558, 0.378500223, "cold oil cannot conceal severe underfill")
    assertNear(spec.engineLubricationLevel, 0.189250112, 1e-6, "cold pressure limits the oil film")

    -- Test Lab must place its three marks on the same curve as the engine.
    for _, temperature in ipairs({0, 45, 89.999, 90, 120}) do
        sample(2200, temperature, 1)
        for _, delivery in ipairs({1, 0.53, 0}) do
            local maximum = M.previewEngineOilPressure(vehicle, 1, delivery)
            for _, limit in ipairs({1, 0.6, 0.5}) do
                local level = M.getOilInputsForLubrication("motorOil", limit * 0.5, vehicle, delivery)
                if maximum >= limit then
                    local ratio = M.previewEngineOilPressure(vehicle, level, delivery)
                    assertNear(ratio, limit, 1e-8, "pressure mark at " .. temperature .. " C")
                else
                    assertTrue(level == nil, "unreachable pressure has no level mark")
                end
            end
        end
    end
    check(2200, 120, 1, 2.275, 0.91, "hot oil")
    check(800, 90, 0.4, 0.75, 0.75, "starved idle")
    check(2200, 90, 0.4, 1.75, 0.7, "higher demand at rated speed")
    check(2200, 0, 0, 0, 0, "empty sump")
    assertTrue(spec.engineOilPressureSampled, "a dry running pump gives a real zero pressure reading")
    check(0, 90, 1, 0, 0, "no shaft rotation")
    assertTrue(not spec.engineOilPressureSampled, "no pressure warning before shaft rotation")
    spec.isCranking = true
    check(800, 90, 0, 0, 0, "cranking")
    assertTrue(not M.isEngineOilPressureActive(vehicle), "cranking cannot arm a seizure")
    spec.isCranking = false
    check(400, 90, 1, 0.75, 0.75, "below idle")
    assertTrue(not M.isEngineOilPressureActive(vehicle), "no starvation during spin-up")
    M.updateEngineOilPressure(vehicle, 2000)
    assertTrue(M.isEngineOilPressureActive(vehicle), "persistent low RPM is actionable")
    assertNear(spec.engineLubricationLevel, 0.375, 1e-6, "below idle after startup allowance")
    check(2200, 90, 0.54, 2.631234375, 1, "adequate pressure below MIN")
    assertNear(spec.engineLubricationLevel, 0.5656171875, 1e-6, "margin above minimum")
    check(2200, 90, 0.2, 0.546875, 0.21875, "critical starvation")
    assertNear(spec.engineLubricationLevel, 0.109375, 1e-6, "low pressure limits lubrication")

    oil.quality = 0.2
    M.updateEngineConsumables(vehicle, 0)
    check(2200, 90, 1, 3.5, 1, "degraded oil can retain pressure")
    assertNear(spec.engineLubricationLevel, 0.2, 1e-6, "pressure cannot mask poor lubrication")
    oil.quality = 1
    spec.activeBreakdowns.ENGINE_OIL_PUMP_FAILURE = {breakdownProgress = 0}
    ADS_VehiclePerformance.invalidateResolvedEffects(vehicle)
    check(2200, 90, 1, 2.8, 1, "pump failure onset")
    M.updateEngineConsumables(vehicle, 0)
    assertNear(spec.engineLubricationLevel, 0.65, 1e-6, "pump only affects lubrication through pressure")
    spec.components = {engineOilPump = {resource = 0.1}}
    spec.activeBreakdowns = {}
    ADS_VehiclePerformance.invalidateResolvedEffects(vehicle)
    check(2200, 90, 1, 3.052, 1, "natural pump wear")
    assertTrue(ADS_VehiclePerformance.resolveEffect(vehicle, "ENGINE_KNOCKING_NOISE_EFFECT") == nil,
        "natural pump wear alone cannot cause bearing knock")
    spec.activeBreakdowns.ENGINE_OIL_PUMP_FAILURE = {breakdownProgress = 0.7}
    ADS_VehiclePerformance.invalidateResolvedEffects(vehicle)
    check(2200, 90, 1, 1.85675, 0.7427, "failure supersedes pump wear")
    assertNear(spec.engineLubricationLevel, 0.37135, 1e-6, "no additive pump penalty")
    spec.components = {}
    spec.activeBreakdowns.ENGINE_OIL_PUMP_FAILURE.breakdownProgress = 0.9
    ADS_VehiclePerformance.invalidateResolvedEffects(vehicle)
    check(2200, 90, 1, 1.022, 0.4088, "late failure loses remaining delivery")
    spec.activeBreakdowns.ENGINE_OIL_PUMP_FAILURE.breakdownProgress = 1
    spec.activeBreakdowns.MOTOR_OIL_OVERFILL = {breakdownProgress = 1}
    ADS_VehiclePerformance.invalidateResolvedEffects(vehicle)
    check(2200, 90, 1.1, 0, 0, "overfill cannot restore delivery from a failed pump")
    check(2200, 0, 1, 0, 0, "cold oil cannot compensate for a failed pump")
    spec.activeBreakdowns = {}
    ADS_VehiclePerformance.invalidateResolvedEffects(vehicle)
    vehicle.isServer, vehicle.isClient = false, true
    check(2200, 90, 1, 3.5, 1, "client after repair")
    vehicle.getIsMotorStarted = function() return false end
    vehicle.getMotor = function() error("parked vehicle sampled RPM") end
    check(2200, 90, 1, 0, 0, "stopped with stale RPM")
    assertTrue(not spec.engineOilPressureSampled, "parked pressure cannot arm the next start")
end

print("ADS_MotorOilTierTest: PASS")

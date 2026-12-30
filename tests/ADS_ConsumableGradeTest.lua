-- Tests the size grades (S/M/L) of the air filter and the battery: grade
-- resolution in ADS_VehicleProfile, the battery capacity of each grade and the
-- fixed workshop prices per grade and quality tier in ADS_Maintenance.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_ConsumableGradeTest.lua")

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

local function assertTrue(value, message)
    if value ~= true then
        error(message)
    end
end

local function assertNear(actual, expected, message)
    if type(actual) ~= "number" or math.abs(actual - expected) > 0.000001 then
        error(string.format("%s: expected %.6f, got %s",
            message, expected, tostring(actual)))
    end
end

math.clamp = math.clamp or function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

AdvancedDamageSystem = {
    STATUS = {
        READY = "ready",
        INSPECTION = "inspection",
        MAINTENANCE = "maintenance",
        REPAIR = "repair",
        BROKEN = "broken"
    },
    WORKSHOP = {
        DEALER = "dealer",
        MOBILE = "mobile",
        OWN = "own",
        [1] = "dealer",
        [2] = "mobile",
        [3] = "own"
    },
    TRANSMISSION_TYPES = {UNKNOWN = "unknown"},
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
    getVehicleCapabilities = function(vehicle)
        return vehicle ~= nil and vehicle._capabilities or nil
    end
}

SpecializationUtil = {
    registerFunction = function() end
}

-- Brand reliability lookup is part of the profile refresh; no brand data here.
g_brandManager = {
    getBrandByIndex = function()
        return nil
    end
}

local function addNameAndBrand(vehicle)
    vehicle.getName = function()
        return "test vehicle"
    end
    vehicle.getBrand = function()
        return 1
    end
    return vehicle
end

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehicleProfile.lua")

ADS_VehiclePerformance = {
    resolveEffect = function()
        return nil
    end,
    isAlternatorChargeDropoutActive = function()
        return false
    end
}
dofile("scripts/core/ADS_Electrical.lua")

ADS_Components = {
    getConfiguredVehiclePrice = function(vehicle)
        return vehicle._price
    end
}

dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Maintenance.lua")

local profile = ADS_VehicleProfile
local maintenance = ADS_Maintenance
local GRADES = {"S", "M", "L"}
local TIERS = {"LIZARD", "ORIGINAL", "PREMIUM"}

local function makeXmlFile(values)
    return {
        getValue = function(_, key)
            return values[key]
        end
    }
end

local function makeVehicle(options)
    local vehicle = {
        spec_AdvancedDamageSystem = {maintainability = 1},
        configurations = {motor = 1},
        xmlFile = options.xmlFile,
        _price = options.price or 100000,
        _capabilities = {
            baseVehicleType = options.vehicleType or "tractor",
            resolvedVehicleType = options.resolvedType or options.vehicleType or "tractor",
            storeCategories = options.categories or {}
        }
    }
    addNameAndBrand(vehicle)
    if options.horsepower ~= nil then
        vehicle.getMotor = function()
            return {peakMotorPower = options.horsepower / 1.36}
        end
    end
    profile.initializeState(vehicle)
    profile.resolveConsumableGrades(vehicle)
    return vehicle
end

-- ==========================================================
--                     GRADE RESOLUTION
-- ==========================================================

local gradeCases = {
    {name = "small tractor", categories = {"tractorsS"}, expected = "S", source = "storeCategory"},
    {name = "medium tractor", categories = {"tractorsM"}, expected = "M", source = "storeCategory"},
    {name = "large tractor", categories = {"tractorsL"}, expected = "L", source = "storeCategory"},
    {name = "category match is case-insensitive", categories = {"TRACTORSL"}, expected = "L", source = "storeCategory"},
    {name = "truck", categories = {"trucks"}, resolvedType = "truck", expected = "L", source = "storeCategory"},
    {name = "combine", vehicleType = "combineDrivable", categories = {"harvesters"}, expected = "L", source = "storeCategory"},
    {name = "telehandler", vehicleType = "teleHandler", categories = {"teleLoaderVehicles"}, expected = "M", source = "storeCategory"},
    {name = "skid steer", vehicleType = "teleHandler", categories = {"skidSteerVehicles"}, expected = "S", source = "storeCategory"},
    {name = "car", vehicleType = "car", categories = {"cars"}, expected = "S", source = "storeCategory"},
    {name = "mod combine category", vehicleType = "combineDrivable", categories = {"myModCombines"}, expected = "L", source = "vehicleType"},
    {name = "mod small tractor by power", categories = {"myModTractors"}, horsepower = 100, expected = "S", source = "tractorPower"},
    {name = "mod medium tractor by power", categories = {"myModTractors"}, horsepower = 200, expected = "M", source = "tractorPower"},
    {name = "mod large tractor by power", categories = {"myModTractors"}, horsepower = 450, expected = "L", source = "tractorPower"},
    {name = "mod tractor without power data", categories = {"myModTractors"}, expected = "S", source = "default"},
    {name = "unknown vehicle", vehicleType = "somethingElse", categories = {"misc"}, horsepower = 500, expected = "S", source = "default"}
}

for _, case in ipairs(gradeCases) do
    local vehicle = makeVehicle(case)
    local sources = vehicle.spec_AdvancedDamageSystem.vehicleProfile.consumableGradeSources
    for _, consumableKey in ipairs({"airFilter", "battery"}) do
        assertEqual(profile.getConsumableGrade(vehicle, consumableKey), case.expected, case.name .. ": " .. consumableKey)
        assertEqual(sources[consumableKey], case.source, case.name .. ": " .. consumableKey .. " source")
    end
end

-- Only the air filter and the battery are graded.
local mediumTractor = makeVehicle({categories = {"tractorsM"}})
assertEqual(profile.getConsumableGrade(mediumTractor, "oilFilter"), nil, "oil filter is not graded")
assertEqual(profile.getConsumableGrade(mediumTractor, "motorOil"), nil, "motor oil is not graded")

-- A vehicle XML may override each graded consumable separately.
local overridden = makeVehicle({
    categories = {"tractorsS"},
    xmlFile = makeXmlFile({
        [profile.CONSUMABLE_GRADE_XML_KEY .. "#battery"] = "l",
        [profile.CONSUMABLE_GRADE_XML_KEY .. "#airFilter"] = "XL"
    })
})
assertEqual(profile.getConsumableGrade(overridden, "battery"), "L", "XML override of the battery grade")
assertEqual(profile.getConsumableGrade(overridden, "airFilter"), "S", "invalid XML grade falls back to the vehicle grade")
assertEqual(
    overridden.spec_AdvancedDamageSystem.vehicleProfile.consumableGradeSources.battery,
    "xml",
    "XML override source"
)

-- A battery replacement must never change the engine's starter class.
do
    local voices = ADS_Config.COMPONENTS.HARD_START.SOUND.PROFILES
    local function starter(vehicle, electronic, fuel)
        local spec = vehicle.spec_AdvancedDamageSystem
        spec.adsVehicleCapabilities = vehicle._capabilities
        spec.vehicleProfile.electronicEngineControl = electronic
        spec.vehicleProfile.catalogValues["engine.fuelType"] = fuel or "diesel"
        return profile.getStarterSoundProfile(vehicle)
    end
    for _, electronic in ipairs({true, false}) do
        local small, s = starter(overridden, electronic)
        local medium, m = starter(mediumTractor, electronic)
        local large, l = starter(makeVehicle({categories={"tractorsL"}}), electronic)
        local combine, c = starter(makeVehicle({vehicleType="combineDrivable", categories={"harvesters"}, horsepower=510}), electronic)
        local _, custom = starter(makeVehicle({categories={"custom"}, horsepower=450}), electronic)
        assertTrue(small == medium and large == medium and s > m and m > l, "starter size preserved")
        assertTrue(large == combine and c == l and custom == l, "heavy harvesters and mod tractors")
        assertEqual(small, electronic and voices.ELECTRONIC or voices.MECHANICAL, "injection type")
    end
    local car = makeVehicle({resolvedType="car", categories={"cars"}})
    local truck = makeVehicle({resolvedType="truck", categories={"trucks"}})
    assertEqual(starter(car, true), voices.CAR, "Daily uses light road recordings")
    assertEqual(starter(truck, true), voices.TRUCK, "modern truck")
    assertEqual(starter(truck, false), voices.MECHANICAL, "mechanical truck retains individual firings")
    assertEqual(starter(car, true, "gasoline"), nil, "non-diesel engine keeps original sounds")
end

-- Before capabilities are resolved the default grade applies.
local unresolved = addNameAndBrand({spec_AdvancedDamageSystem = {}})
profile.initializeState(unresolved)
assertEqual(profile.getConsumableGrade(unresolved, "battery"), "S", "initial state uses the default grade")

-- ==========================================================
--                  BATTERY CAPACITY PER GRADE
-- ==========================================================

local capacities = ADS_Config.ELECTRICAL.BATTERY_GRADE_CAPACITY_AH
assertEqual(capacities.M, ADS_Config.ELECTRICAL.BATTERY_NOMINAL_CAPACITY, "grade M is the reference battery")
for _, case in ipairs({{"tractorsS", "S"}, {"tractorsM", "M"}, {"tractorsL", "L"}}) do
    local vehicle = makeVehicle({categories = {case[1]}})
    assertEqual(vehicle.spec_AdvancedDamageSystem.batteryCapacityAh, capacities[case[2]], "battery capacity of grade " .. case[2])
end
assertEqual(overridden.spec_AdvancedDamageSystem.batteryCapacityAh, capacities.L, "battery capacity follows the battery override")
assertTrue(capacities.S < capacities.M and capacities.M < capacities.L, "battery capacity grows with the grade")

-- The global output setting describes the M battery. The electrical owner
-- derives the vehicle rating from battery size alone and rounds it to 5 A.
local expectedAlternatorCurrent = {S = 75, M = 100, L = 150}
for _, case in ipairs({{"tractorsS", "S"}, {"tractorsM", "M"}, {"tractorsL", "L"}}) do
    local vehicle = makeVehicle({categories = {case[1]}})
    assertEqual(ADS_Electrical.getNominalAlternatorCurrent(vehicle),
        expectedAlternatorCurrent[case[2]],
        "alternator output follows battery size " .. case[2])
end

local electricalVehicle = makeVehicle({categories = {"tractorsM"}})
electricalVehicle.spec_AdvancedDamageSystem.batterySoc = 0.05
electricalVehicle.spec_AdvancedDamageSystem.consumables = {
    battery = {health = 0.1, tier = "PREMIUM"}
}
assertEqual(ADS_Electrical.getNominalAlternatorCurrent(electricalVehicle), 100,
    "battery quality, health and charge do not change alternator rating")

local originalAlternatorOutput = ADS_Config.ELECTRICAL.ALT_MAX_OUTPUT
ADS_Config.ELECTRICAL.ALT_MAX_OUTPUT = 120
assertEqual(ADS_Electrical.getNominalAlternatorCurrent(electricalVehicle), 120,
    "the M alternator follows the configurable reference output")
electricalVehicle.spec_AdvancedDamageSystem.batteryCapacityAh = capacities.S
assertEqual(ADS_Electrical.getNominalAlternatorCurrent(electricalVehicle), 90,
    "a changed reference output still scales by battery size")
ADS_Config.ELECTRICAL.ALT_MAX_OUTPUT = originalAlternatorOutput

-- ==========================================================
--             ELECTRICAL LOADS FOLLOW BATTERY SIZE
-- ==========================================================

local savedConsumablesForElectrical = ADS_Consumables
local savedDebug = ADS_Config.DEBUG
local savedRandom = math.random
local savedMission = g_currentMission
local savedBitAnd = bitAND
local savedGetUEYItem = AdvancedDamageSystem.getUEYItem
local runtimeCategoryByGrade = {S = "tractorsS", M = "tractorsM", L = "tractorsL"}
ADS_Consumables = {isConsumableInstalled = function() return false end}
ADS_Config.DEBUG = true
math.random = function() return 0.5 end
bitAND = function(value) return value end
local runtimeAmbientTemp = 0
g_currentMission = {
    time = 1,
    environment = {weather = {forecast = {
        getCurrentWeather = function() return {temperature = runtimeAmbientTemp} end
    }}}
}

local function makeElectricalRuntimeVehicle(grade, started, cranking, ueyStock)
    local vehicle = makeVehicle({categories = {runtimeCategoryByGrade[grade]}})
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.vehicleProfile = spec.vehicleProfile or {}
    spec.vehicleProfile.electronicEngineControl, spec.vehicleProfile.hasCabTerminal = true, true
    spec.extraCurrentPeak = 10
    spec.isCranking = cranking == true
    spec.debugData = {}
    spec.systemVoltageV = 12.7
    spec.batteryTerminalVoltageV = 12.7
    spec.consumables = {battery = {health = 0.2, tier = "PREMIUM"}}
    spec.batterySoc = 0.1
    vehicle.spec_lights = {maxLightStateMask = 23}
    vehicle._ueyStock = ueyStock == true
    function vehicle:getLightsTypesMask() return 7 end
    function vehicle:getIsMotorStarted() return started == true end
    function vehicle:getMotor()
        return {maxRpm = 2000,
            getLastModulatedMotorRpm = function() return 2000 end}
    end
    return vehicle
end

AdvancedDamageSystem.getUEYItem = function(vehicle)
    return vehicle._ueyStock and {} or nil
end

local expectedScale = {S = 110 / 150, M = 1, L = 225 / 150}
for _, grade in ipairs(GRADES) do
    local vehicle = makeElectricalRuntimeVehicle(grade, true, false, false)
    ADS_Electrical.updateBatteryChargingModel(vehicle, 100)
    local spec = vehicle.spec_AdvancedDamageSystem
    local dbg = spec.debugData.battery
    local scale = expectedScale[grade]
    assertNear(dbg.baseLoadA, 13.3 * scale, grade .. " running base load")
    assertNear(dbg.ecuA, 2 * scale, grade .. " ECU")
    assertNear(dbg.instrumentA, 1.2 * scale, grade .. " instruments")
    assertNear(dbg.terminalA, 1.5 * scale, grade .. " terminal")
    assertNear(dbg.lightsLoadA, 20 * scale, grade .. " level-three lights")
    assertNear(dbg.cabFanA, 12 * scale, grade .. " cab fan")
    assertNear(dbg.winterHeaterA, 20 * scale, grade .. " winter heater")
    assertNear(dbg.peakPulseA, 6 * scale, grade .. " ordinary current pulse")
    assertNear(spec.iLoads, 76 * scale, grade .. " total running load")

    local consumers = ADS_Electrical.getDebugDisplayEntry(vehicle).consumers
    local consumerSum = 0
    local expectedMaximum = {
        ["base systems"] = 13.3 * scale,
        lights = (80 / 3) * scale,
        ["cab fan"] = 12 * scale,
        ["winter heater"] = 20 * scale,
        ["current pulse"] = 30 * scale
    }
    for _, metric in ipairs(consumers) do
        consumerSum = consumerSum + metric.value
        assertTrue(metric.maximum >= metric.value,
            grade .. " " .. metric.label .. " fits its debug range")
        if expectedMaximum[metric.label] ~= nil then
            assertNear(metric.maximum, expectedMaximum[metric.label],
                grade .. " " .. metric.label .. " debug maximum")
        end
    end
    assertNear(consumerSum, spec.iLoads,
        grade .. " debug consumers sum to total load")

    local randomCall = 0
    math.random = function()
        randomCall = randomCall + 1
        return randomCall == 1 and 0.96 or 0.5
    end
    local peakVehicle = makeElectricalRuntimeVehicle(grade, true, false, false)
    ADS_Electrical.updateBatteryChargingModel(peakVehicle, 100)
    assertNear(peakVehicle.spec_AdvancedDamageSystem.debugData.battery.peakPulseA,
        15 * scale, grade .. " peak pulse scales its full modeled current")
    math.random = function() return 0.5 end

    local crankingVehicle = makeElectricalRuntimeVehicle(grade, false, true, false)
    ADS_Electrical.updateBatteryChargingModel(crankingVehicle, 100)
    local crankDbg = crankingVehicle.spec_AdvancedDamageSystem.debugData.battery
    assertNear(crankDbg.crankingLoadA, 250 * scale,
        grade .. " starter current is size-scaled exactly once")
    local runningVehicle = makeElectricalRuntimeVehicle(grade, true, true, false)
    ADS_Electrical.updateBatteryChargingModel(runningVehicle, 100)
    assertNear(runningVehicle.spec_AdvancedDamageSystem.debugData.battery.crankingLoadA, 0,
        grade .. " stale cranking flag cannot draw starter current after start")

    local stoppedVehicle = makeElectricalRuntimeVehicle(grade, false, false, false)
    function stoppedVehicle:getLightsTypesMask() return 0 end
    ADS_Electrical.updateBatteryChargingModel(stoppedVehicle, 100)
    assertNear(stoppedVehicle.spec_AdvancedDamageSystem.iLoads, 0,
        grade .. " no additional real-time idle load")

    local ueyVehicle = makeElectricalRuntimeVehicle(grade, false, false, true)
    function ueyVehicle:getLightsTypesMask() return 0 end
    ADS_Electrical.updateBatteryChargingModel(ueyVehicle, 100)
    assertNear(ueyVehicle.spec_AdvancedDamageSystem.iLoads, 0,
        grade .. " UEY stock keeps zero idle load")
end

runtimeAmbientTemp = -15
local deepColdVehicle = makeElectricalRuntimeVehicle("M", true, false, false)
ADS_Electrical.updateBatteryChargingModel(deepColdVehicle, 100)
assertNear(deepColdVehicle.spec_AdvancedDamageSystem.debugData.battery.winterHeaterA,
    40, "deep-cold heater keeps the existing demand curve")
local deepColdConsumers = ADS_Electrical.getDebugDisplayEntry(deepColdVehicle).consumers
for _, metric in ipairs(deepColdConsumers) do
    if metric.label == "winter heater" then
        assertNear(metric.maximum, 40,
            "heater debug range expands to the actual cold-weather demand")
    end
end
runtimeAmbientTemp = 0

local independentVehicle = makeElectricalRuntimeVehicle("M", true, false, false)
ADS_Electrical.updateBatteryChargingModel(independentVehicle, 100)
local independentLoadA = independentVehicle.spec_AdvancedDamageSystem.iLoads
independentVehicle.spec_AdvancedDamageSystem.consumables.battery.health = 1
independentVehicle.spec_AdvancedDamageSystem.consumables.battery.tier = "LIZARD"
independentVehicle.spec_AdvancedDamageSystem.batterySoc = 1
ADS_Electrical.updateBatteryChargingModel(independentVehicle, 100)
assertNear(independentVehicle.spec_AdvancedDamageSystem.iLoads, independentLoadA,
    "battery quality, health and charge do not change electrical loads")

ADS_Config.ELECTRICAL.ALT_MAX_OUTPUT = 0
local zeroAlternatorVehicle = makeElectricalRuntimeVehicle("M", true, false, false)
ADS_Electrical.updateBatteryChargingModel(zeroAlternatorVehicle, 100)
assertNear(zeroAlternatorVehicle.spec_AdvancedDamageSystem.iAltRaw, 0,
    "a zero alternator setting produces no current")
assertNear(zeroAlternatorVehicle.spec_AdvancedDamageSystem.iLoads, 76,
    "a zero alternator setting does not remove electrical loads")
ADS_Config.ELECTRICAL.ALT_MAX_OUTPUT = originalAlternatorOutput

ADS_Consumables = savedConsumablesForElectrical
ADS_Config.DEBUG = savedDebug
math.random = savedRandom
g_currentMission = savedMission
bitAND = savedBitAnd
AdvancedDamageSystem.getUEYItem = savedGetUEYItem

-- ==========================================================
--                        PRICING
-- ==========================================================

local REPLACE = maintenance.PROCEDURE_TYPES.REPLACE_CONSUMABLE
local graded = ADS_Config.MAINTENANCE.CONSUMABLE_PRICING.GRADED_CONSUMABLES
local categoryByGrade = {S = "tractorsS", M = "tractorsM", L = "tractorsL"}

for _, consumableKey in ipairs({"airFilter", "battery"}) do
    local definition = graded[consumableKey]
    for gradeIndex, grade in ipairs(GRADES) do
        for tierIndex, tier in ipairs(TIERS) do
            local price = definition.PRICES[grade][tier]
            assertTrue(type(price) == "number" and price > 0, consumableKey .. " " .. grade .. " " .. tier .. " has a price")
            if tierIndex > 1 then
                assertTrue(price > definition.PRICES[grade][TIERS[tierIndex - 1]], consumableKey .. " " .. grade .. ": tiers are ordered")
            end
            if gradeIndex > 1 then
                assertTrue(price > definition.PRICES[GRADES[gradeIndex - 1]][tier], consumableKey .. " " .. tier .. ": grades are ordered")
            end

            -- The quote does not depend on the vehicle price.
            for _, vehiclePrice in ipairs({20000, 100000, 900000}) do
                local vehicle = makeVehicle({categories = {categoryByGrade[grade]}, price = vehiclePrice})
                local quote = maintenance.calculateConsumableProcedure(vehicle, REPLACE, consumableKey, tier, AdvancedDamageSystem.WORKSHOP.DEALER)
                local label = string.format("%s %s %s at %d", consumableKey, grade, tier, vehiclePrice)
                assertTrue(quote ~= nil, label .. ": quote exists")
                assertEqual(quote.materialPrice, price, label .. ": material price")
                assertEqual(quote.grade, grade, label .. ": quote grade")
                assertEqual(quote.baseLaborHours, definition.LABOR_HOURS[grade], label .. ": labor hours")
            end
            assertEqual(maintenance.getGradedConsumablePrice(consumableKey, grade, tier), price, consumableKey .. " shop price " .. grade .. " " .. tier)
        end
    end
end

-- Shop price lookups accept lowercase input and reject unknown data.
assertEqual(maintenance.getGradedConsumablePrice("battery", "m", "premium"), graded.battery.PRICES.M.PREMIUM, "shop price normalizes input")
assertEqual(maintenance.getGradedConsumablePrice("battery", "XL", "PREMIUM"), nil, "unknown grade has no shop price")
assertEqual(maintenance.getGradedConsumablePrice("oilFilter", "M", "PREMIUM"), nil, "oil filter has no graded shop price")

-- Workshop work prices leave material and retail prices unchanged.
local originalMultiplier = ADS_Config.MAINTENANCE.GLOBAL_SERVICE_PRICE_MULTIPLIER
ADS_Config.MAINTENANCE.GLOBAL_SERVICE_PRICE_MULTIPLIER = 2
local largeTractor = makeVehicle({categories = {"tractorsL"}})
local doubledQuote = maintenance.calculateConsumableProcedure(largeTractor, REPLACE, "airFilter", "ORIGINAL", AdvancedDamageSystem.WORKSHOP.DEALER)
assertEqual(doubledQuote.materialPrice, graded.airFilter.PRICES.L.ORIGINAL, "work price setting preserves the workshop material price")
assertEqual(maintenance.getGradedConsumablePrice("airFilter", "L", "ORIGINAL"), graded.airFilter.PRICES.L.ORIGINAL, "work price setting preserves the shop price")
ADS_Config.MAINTENANCE.GLOBAL_SERVICE_PRICE_MULTIPLIER = originalMultiplier

-- Graded consumables are replaced, never topped up.
assertEqual(
    maintenance.calculateConsumableProcedure(largeTractor, maintenance.PROCEDURE_TYPES.TOP_UP_FLUID, "battery", "ORIGINAL", AdvancedDamageSystem.WORKSHOP.DEALER),
    nil,
    "battery cannot be topped up"
)

-- Filters that are not graded keep the vehicle-price scaling.
local cheapQuote = maintenance.calculateConsumableProcedure(makeVehicle({categories = {"tractorsM"}, price = 20000}), REPLACE, "oilFilter", "ORIGINAL", AdvancedDamageSystem.WORKSHOP.DEALER)
local expensiveQuote = maintenance.calculateConsumableProcedure(makeVehicle({categories = {"tractorsM"}, price = 900000}), REPLACE, "oilFilter", "ORIGINAL", AdvancedDamageSystem.WORKSHOP.DEALER)
assertTrue(cheapQuote.materialPrice < expensiveQuote.materialPrice, "oil filter still scales with the vehicle price")
assertEqual(cheapQuote.grade, nil, "oil filter quote carries no grade")

-- Workshop greasing: the grease the point takes at the cartridge price per
-- gram of the chosen quality; a bigger point and a better grease cost more.
local LUBRICATE = maintenance.PROCEDURE_TYPES.LUBRICATE
local pricing = ADS_Config.MAINTENANCE.CONSUMABLE_PRICING
local savedConsumables = ADS_Consumables
local pointGrams = 120
ADS_Consumables = { getLubricationPointGrams = function() return pointGrams end }
local greaseTractor = makeVehicle({categories = {"tractorsM"}})
local greaseQuotes = {}
for _, tier in ipairs(TIERS) do
    greaseQuotes[tier] = maintenance.calculateConsumableProcedure(greaseTractor, LUBRICATE, "workUnitLubrication", tier, AdvancedDamageSystem.WORKSHOP.DEALER)
    assertTrue(greaseQuotes[tier] ~= nil and greaseQuotes[tier].quality == tier, "lubrication quote for " .. tier)
end
local perGram = pricing.GREASE_CARTRIDGES.ORIGINAL / pricing.GREASE_CARTRIDGE_GRAMS
local materialMultiplier = greaseQuotes.ORIGINAL.materialPrice / (pointGrams * perGram)
assertTrue(math.abs(maintenance.getGreasePricePerGram("original") - perGram) < 1e-9, "price per gram from the cartridge")
assertTrue(greaseQuotes.LIZARD.materialPrice < greaseQuotes.ORIGINAL.materialPrice
    and greaseQuotes.ORIGINAL.materialPrice < greaseQuotes.PREMIUM.materialPrice, "grease price follows the quality")
assertTrue(math.abs(greaseQuotes.PREMIUM.materialPrice / greaseQuotes.ORIGINAL.materialPrice
    - pricing.GREASE_CARTRIDGES.PREMIUM / pricing.GREASE_CARTRIDGES.ORIGINAL) < 1e-6, "tiers scale like cartridges")
assertTrue(greaseQuotes.LIZARD.laborPrice == greaseQuotes.PREMIUM.laborPrice, "labour does not depend on the grease")
pointGrams = 360
local bigQuote = maintenance.calculateConsumableProcedure(greaseTractor, LUBRICATE, "workUnitLubrication", "ORIGINAL", AdvancedDamageSystem.WORKSHOP.DEALER)
assertTrue(math.abs(bigQuote.materialPrice - 360 * perGram * materialMultiplier) < 1e-6, "a bigger point takes more grease")
ADS_Consumables = savedConsumables

print("ADS_ConsumableGradeTest: PASS")

-- Automatic inspection follow-up tests for scripts/core/ADS_Maintenance.lua.
-- The follow-up planner must reproduce the workshop recommendation tables,
-- expand the configured service packages and materialize the work together
-- with its payment once the inspection procedure has finished.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_InspectionFollowUpTest.lua")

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
    assertEqual(value == true, true, message)
end

local function assertNil(value, message)
    if value ~= nil then
        error(string.format("%s: expected nil, got %s", message, tostring(value)))
    end
end

local function assertNear(actual, expected, tolerance, message)
    if type(actual) ~= "number" or math.abs(actual - expected) > tolerance then
        error(string.format(
            "%s: expected %s, got %s",
            message,
            tostring(expected),
            tostring(actual)
        ))
    end
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

-- math.log10 exists in the game's Lua 5.1 runtime but not in newer hosts.
math.log10 = math.log10 or function(value)
    return math.log(value, 10)
end

AdvancedDamageSystem = {
    STATUS = {
        READY = "ready",
        INSPECTION = "inspection",
        MAINTENANCE = "maintenance",
        REPAIR = "repair",
        BROKEN = "broken"
    },
    INSPECTION_TYPES = {
        STANDARD = "standard",
        VISUAL = "visual",
        COMPLETE = "complete"
    },
    PART_TYPES = {
        OEM = "oem",
        USED = "used",
        AFTERMARKET = "aftermarket",
        PREMIUM = "premium"
    },
    STATES = {
        UNKNOWN = "unknown",
        TERRIBLE = "terrible",
        BAD = "bad",
        NORMAL = "normal",
        GOOD = "good",
        EXCELLENT = "excellent"
    },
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
    getVehicleCapability = function(vehicle, capability)
        local capabilities = vehicle._capabilities
        return capabilities ~= nil and capabilities[capability] == true
    end
}

MoneyType = {VEHICLE_RUNNING_COSTS = "vehicleRunningCosts"}
FarmManager = {SPECTATOR_FARM_ID = 0}

g_currentMission = {
    missionInfo = {timeScale = 1},
    environment = {
        dayTime = 8 * 3600000,
        currentDayInPeriod = 1,
        currentPeriod = 3,
        currentYear = 2027
    },
    addMoneyChange = function()
    end
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Components.lua")
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/core/ADS_ServicePoints.lua")

-- Which components a concrete vehicle has is decided by the vehicle profile,
-- a subsystem of its own: the follow-up rules are pinned against a fixed set
-- of real component definitions.
local TEST_COMPONENT_IDS = {
    "radiator",
    "coolantPump",
    "starterMotor",
    "turbocharger",
    "thermostat"
}
ADS_Components.getApplicableComponents = function()
    local result = {}
    for _, componentId in ipairs(TEST_COMPONENT_IDS) do
        result[#result + 1] = ADS_Components.getComponentDefinition(componentId)
    end
    return result
end

-- Store item pricing needs the game managers; the tests quote from the
-- configured vehicle price directly.
ADS_Components.getConfiguredVehiclePrice = function(vehicle)
    return vehicle:getPrice()
end

ADS_VehiclePerformance = {
    CONDITION_KINDS = {STATE = "STATE", COMPONENT = "COMPONENT"},
    ConditionRegistry = {
        RADIATOR_FAILURE = {kind = "COMPONENT", componentId = "radiator"},
        COOLANT_PUMP_FAILURE = {kind = "COMPONENT", componentId = "coolantPump"},
        THERMOSTAT_STATE = {kind = "STATE", componentId = "thermostat"}
    },
    isComponentBreakdown = function(breakdownId)
        local definition = ADS_VehiclePerformance.ConditionRegistry[breakdownId]
        return definition ~= nil
            and definition.kind == ADS_VehiclePerformance.CONDITION_KINDS.COMPONENT
    end,
    createEffectSnapshot = function()
        return {}
    end,
    raiseDirty = function()
        return false
    end
}

dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Maintenance.lua")
local M = ADS_Maintenance

local localizedNotifications = {}
ADS_VehicleChangeStatusEvent = {
    send = function()
    end,
    sendLocalized = function(_, textKey, arguments)
        localizedNotifications[#localizedNotifications + 1] = {
            textKey = textKey,
            arguments = arguments
        }
    end
}

local function makeFarm(balance)
    local farm = {balance = balance}
    function farm:getBalance()
        return self.balance
    end
    function farm:changeBalance(amount)
        self.balance = self.balance + amount
    end
    return farm
end

local currentFarm = nil
g_farmManager = {
    getFarmById = function()
        return currentFarm
    end
}

local CLEAN_CONSUMABLES = {
    motorOil = {level = 1.0, quality = 1.0, tier = "ORIGINAL"},
    oilFilter = {clogging = 0.0, tier = "ORIGINAL", installed = true},
    airFilter = {clogging = 0.0, tier = "ORIGINAL", installed = true},
    fuelFilter = {clogging = 0.0, tier = "ORIGINAL", installed = true},
    transmissionHydraulicOil = {level = 1.0, quality = 1.0, tier = "ORIGINAL"},
    transmissionHydraulicOilFilter = {clogging = 0.0, tier = "ORIGINAL", installed = true},
    coolant = {level = 1.0, quality = 1.0, tier = "ORIGINAL"},
    battery = {health = 1.0, tier = "ORIGINAL", installed = true},
    workUnitLubrication = {level = 1.0},
    chassisLubrication = {level = 1.0},
    loaderLubrication = {level = 1.0},
    hitchLubrication = {level = 1.0}
}

-- Consumables that carry findings: a clogged oil filter, a dismantled air
-- filter, low coolant and a dry lubrication point.
local FINDING_CONSUMABLES = {
    motorOil = {level = 1.0, quality = 1.0, tier = "ORIGINAL"},
    oilFilter = {clogging = 0.6, tier = "ORIGINAL", installed = true},
    airFilter = {clogging = 0.0, tier = "ORIGINAL", installed = false},
    fuelFilter = {clogging = 0.0, tier = "ORIGINAL", installed = true},
    transmissionHydraulicOil = {level = 1.0, quality = 1.0, tier = "ORIGINAL"},
    transmissionHydraulicOilFilter = {clogging = 0.0, tier = "ORIGINAL", installed = true},
    coolant = {level = 0.5, quality = 1.0, tier = "ORIGINAL"},
    battery = {health = 0.55, tier = "ORIGINAL", installed = true},
    workUnitLubrication = {level = 0.4},
    chassisLubrication = {level = 1.0},
    loaderLubrication = {level = 1.0},
    hitchLubrication = {level = 1.0}
}

local function makeVehicle(options)
    options = options or {}
    local vehicle = {
        spec_AdvancedDamageSystem = {
            currentState = AdvancedDamageSystem.STATUS.READY,
            workshopType = AdvancedDamageSystem.WORKSHOP.DEALER,
            maintenanceLog = {},
            activeIndicators = {},
            pendingSelectedBreakdowns = {},
            realOperatingTime = 0,
            reliability = 1,
            maintainability = 1,
            year = 2027,
            batterySoc = 1,
            nextWorkOrderId = 1,
            serviceIntervalHours = 5,
            serviceIntervalResetOperatingHours = 0,
            components = options.components or {
                radiator = {resource = 0.9, stress = 0.0, efficiency = 1.0},
                coolantPump = {resource = 0.9, stress = 0.0, efficiency = 1.0},
                starterMotor = {resource = 0.9, stress = 0.0, efficiency = 1.0},
                turbocharger = {resource = 0.9, stress = 0.0, efficiency = 1.0},
                thermostat = {resource = 0.9, stress = 0.0, efficiency = 1.0}
            },
            consumables = options.consumables or FINDING_CONSUMABLES
        },
        isServer = true,
        age = 1,
        _hours = options.hours or 0,
        _breakdowns = options.breakdowns or {},
        _capabilities = options.capabilities or {workUnitLubricationEnabled = true}
    }

    function vehicle:getOperatingTime()
        return self._hours * 60 * 60 * 1000
    end

    function vehicle:getActiveBreakdowns()
        return self._breakdowns
    end

    function vehicle:getPrice()
        return 100000
    end

    function vehicle:getConditionLevel()
        return 0.9
    end

    function vehicle:getIsOperating()
        return false
    end

    function vehicle:getOwnerFarmId()
        return 1
    end

    function vehicle:getFullName()
        return "Test Vehicle"
    end

    function vehicle:setBreakdownVisible(breakdownId, isVisible)
        local breakdown = self._breakdowns[breakdownId]
        if breakdown ~= nil then
            breakdown.isVisible = isVisible == true
        end
        return true
    end

    function vehicle:updateConditionLevel()
    end

    function vehicle:reconcileEffectLifecycle()
    end

    function vehicle:repairADSComponent()
        return true
    end

    function vehicle:replaceADSComponent()
        return true
    end

    function vehicle:topUpFluid()
        return true
    end

    function vehicle:replaceFluid()
        return true
    end

    function vehicle:replaceADSConsumable()
        return true
    end

    function vehicle:lubricateADSPoint()
        return true
    end

    return vehicle
end

local function findQuote(quotes, procedureType, targetId)
    local count = 0
    local found = nil
    for _, quote in ipairs(quotes) do
        if quote.descriptor.type == procedureType
            and quote.descriptor.targetId == targetId then
            count = count + 1
            found = quote
        end
    end
    return found, count
end

local function findQuotesForTarget(quotes, targetId)
    local result = {}
    for _, quote in ipairs(quotes) do
        if quote.descriptor.targetId == targetId then
            result[#result + 1] = quote
        end
    end
    return result
end

local function findDescriptor(descriptors, procedureType, targetId)
    for _, descriptor in ipairs(descriptors) do
        if descriptor.type == procedureType and descriptor.targetId == targetId then
            return descriptor
        end
    end
    return nil
end

local function hasProcedure(workOrder, procedureType, targetId)
    for _, procedure in ipairs(workOrder.procedures or {}) do
        if procedure.type == procedureType and procedure.targetId == targetId then
            return true
        end
    end
    return false
end

local REPAIR = M.FOLLOW_UP.REPAIR
local MAINTENANCE = M.FOLLOW_UP.MAINTENANCE
local PROCEDURES = M.PROCEDURE_TYPES

-- ==========================================================
--                 SERVICE DURATION SETTING
-- ==========================================================

do
    local config = ADS_Config.MAINTENANCE
    local savedMultiplier = config.GLOBAL_SERVICE_TIME_MULTIPLIER
    local savedInstantInspection = config.INSTANT_INSPECTION
    local vehicle = makeVehicle({
        breakdowns = {
            RADIATOR_FAILURE = {
                breakdownProgress = 0.5, isVisible = true, componentId = "radiator"
            }
        }
    })
    local workshop = AdvancedDamageSystem.WORKSHOP.DEALER
    local descriptors = {
        {type = PROCEDURES.REPAIR_COMPONENT, targetId = "radiator"},
        {type = PROCEDURES.REPLACE_COMPONENT, targetId = "starterMotor"},
        {type = PROCEDURES.REPLACE_FLUID, targetId = "motorOil", consumableQuality = "ORIGINAL"},
        {type = PROCEDURES.TOP_UP_FLUID, targetId = "coolant", consumableQuality = "ORIGINAL"},
        {type = PROCEDURES.REPLACE_CONSUMABLE, targetId = "oilFilter", consumableQuality = "ORIGINAL"},
        {type = PROCEDURES.REPLACE_CONSUMABLE, targetId = "airFilter", consumableQuality = "ORIGINAL"},
        {type = PROCEDURES.LUBRICATE, targetId = "workUnitLubrication", consumableQuality = "ORIGINAL"},
        {type = PROCEDURES.INSPECTION, inspectionLevel = M.INSPECTION_LEVELS.COMPONENTS}
    }
    config.INSTANT_INSPECTION = false
    config.GLOBAL_SERVICE_TIME_MULTIPLIER = 1
    local baseline = {}
    for index, descriptor in ipairs(descriptors) do
        baseline[index] = M.quoteProcedure(vehicle, descriptor, workshop)
        assertTrue(baseline[index].allowed, "duration baseline is allowed: " .. descriptor.type)
    end
    local additional = M.getAdditionalWorkQuote(vehicle, "bodyProtectiveTreatment", workshop)

    for _, multiplier in ipairs({0.1, 2, 3}) do
        config.GLOBAL_SERVICE_TIME_MULTIPLIER = multiplier
        for index, descriptor in ipairs(descriptors) do
            local quote = M.quoteProcedure(vehicle, descriptor, workshop)
            local label = descriptor.type .. ": " .. tostring(descriptor.targetId)
            assertTrue(quote.allowed, "scaled procedure is allowed: " .. label)
            assertNear(quote.duration, baseline[index].duration * multiplier, 0.001,
                "service setting scales the duration exactly once: " .. label)
            assertNear(quote.workHours, baseline[index].workHours * multiplier, 0.000001,
                "the displayed work hours follow the duration: " .. label)
            assertNear(quote.price, baseline[index].price, 0.001,
                "the duration setting leaves the price unchanged: " .. label)
        end
        local scaledAdditional = M.getAdditionalWorkQuote(vehicle, "bodyProtectiveTreatment", workshop)
        assertNear(scaledAdditional.duration, additional.duration * multiplier, 0.001,
            "additional work applies the setting exactly once")
        assertNear(scaledAdditional.price, additional.price, 0.001,
            "additional work keeps its price")
    end

    config.GLOBAL_SERVICE_TIME_MULTIPLIER = 2
    currentFarm = makeFarm(1000000)
    local started, order = M.submitWorkOrder(vehicle, workshop, {descriptors[1]}, false)
    assertTrue(started, "an order with the scaled duration starts")
    assertNear(order.totalDuration, baseline[1].duration * 2, 0.001,
        "the started order keeps the quoted duration")
    assertNear(vehicle.spec_AdvancedDamageSystem.maintenanceTimer, order.totalDuration, 0.001,
        "the actual timer uses the scaled duration")
    M.processWorkOrder(vehicle, baseline[1].duration)
    assertNear(order.procedures[1].remainingTime, baseline[1].duration, 0.001,
        "a doubled repair is only halfway done after its original duration")

    config.INSTANT_INSPECTION = true
    local instant = M.quoteProcedure(makeVehicle(), descriptors[#descriptors], workshop)
    assertTrue(instant.allowed, "instant inspection is allowed")
    assertNear(instant.duration, 1000, 0.001, "instant inspection bypasses the duration setting")
    config.GLOBAL_SERVICE_TIME_MULTIPLIER = savedMultiplier
    config.INSTANT_INSPECTION = savedInstantInspection
end

-- ==========================================================
--                  CLASSIFICATION RULES
-- ==========================================================

assertEqual(
    M.getComponentRecommendation(M.COMPONENT_STATUS.FAULT),
    "critical",
    "a detected fault is critical work"
)
assertEqual(
    M.getComponentRecommendation(M.COMPONENT_STATUS.REPLACEMENT),
    "critical",
    "a component at the end of its life is critical work"
)
assertEqual(
    M.getComponentRecommendation(M.COMPONENT_STATUS.PREVENTIVE_REPAIR),
    "recommended",
    "preventive repair is recommended work"
)
assertEqual(
    M.getComponentRecommendation(M.COMPONENT_STATUS.ATTENTION),
    "recommended",
    "a monitored component is recommended work"
)
assertNil(
    M.getComponentRecommendation(M.COMPONENT_STATUS.NORMAL),
    "a normal component needs no work"
)

assertEqual(ADS_Consumables.getConsumableKind("motorOil"), "fluid", "motor oil is a fluid")
assertEqual(
    ADS_Consumables.getConsumableKind("workUnitLubrication"),
    "lubrication",
    "lubrication points are their own kind"
)
assertEqual(ADS_Consumables.getConsumableKind("battery"), "battery", "the battery is its own kind")
assertEqual(ADS_Consumables.getConsumableKind("oilFilter"), "filter", "filters are the default kind")

-- ==========================================================
--                    FOLLOW-UP SCOPES
-- ==========================================================

local scopedVehicle = makeVehicle({
    components = {
        -- A visible component fault: always repaired.
        radiator = {resource = 0.9, stress = 0.0, efficiency = 1.0},
        -- A fault below the repair floor: only a replacement removes it.
        coolantPump = {resource = 0.25, stress = 0.0, efficiency = 1.0},
        -- No fault, resource at the end of its life.
        starterMotor = {resource = 0.15, stress = 0.0, efficiency = 1.0},
        -- High accumulated stress: preventive replacement.
        turbocharger = {resource = 0.5, stress = 0.45, efficiency = 1.0},
        -- A runtime state on a healthy component is not a breakdown.
        thermostat = {resource = 0.9, stress = 0.0, efficiency = 1.0}
    },
    consumables = FINDING_CONSUMABLES,
    breakdowns = {
        RADIATOR_FAILURE = {
            breakdownProgress = 0.5,
            isVisible = true,
            isSelectedForRepair = true,
            componentId = "radiator"
        },
        COOLANT_PUMP_FAILURE = {
            breakdownProgress = 0.5,
            isVisible = true,
            isSelectedForRepair = true,
            componentId = "coolantPump"
        },
        THERMOSTAT_STATE = {
            breakdownProgress = 0.5,
            isVisible = true,
            isSelectedForRepair = true,
            componentId = "thermostat"
        }
    }
})

local criticalQuotes = M.getInspectionFollowUpQuotes(
    scopedVehicle,
    REPAIR.CRITICAL,
    MAINTENANCE.NONE,
    AdvancedDamageSystem.WORKSHOP.DEALER,
    M.INSPECTION_LEVELS.COMPONENTS
)

local radiatorQuote, radiatorCount = findQuote(
    criticalQuotes,
    PROCEDURES.REPAIR_COMPONENT,
    "radiator"
)
assertTrue(radiatorQuote ~= nil, "a visible fault is repaired")
assertEqual(radiatorCount, 1, "a visible fault is repaired exactly once")

local _, pumpCount = findQuote(criticalQuotes, PROCEDURES.REPLACE_COMPONENT, "coolantPump")
assertEqual(pumpCount, 1, "a fault below the repair floor falls back to replacement")
assertNil(
    (findQuote(criticalQuotes, PROCEDURES.REPAIR_COMPONENT, "coolantPump")),
    "an unrepairable component is never quoted for repair"
)

assertTrue(
    (findQuote(criticalQuotes, PROCEDURES.REPLACE_COMPONENT, "starterMotor")) ~= nil,
    "a depleted component is critical work"
)
assertNil(
    (findQuote(criticalQuotes, PROCEDURES.REPLACE_COMPONENT, "turbocharger")),
    "preventive work is not critical work"
)
assertEqual(#findQuotesForTarget(criticalQuotes, "thermostat"), 0,
    "a runtime state is never follow-up work")

assertTrue(
    (findQuote(criticalQuotes, PROCEDURES.REPLACE_CONSUMABLE, "oilFilter")) ~= nil,
    "a clogged filter is critical work"
)
assertTrue(
    (findQuote(criticalQuotes, PROCEDURES.REPLACE_CONSUMABLE, "airFilter")) ~= nil,
    "a dismantled consumable is critical work"
)
assertTrue(
    (findQuote(criticalQuotes, PROCEDURES.TOP_UP_FLUID, "coolant")) ~= nil,
    "a low fluid is topped up"
)
assertTrue(
    (findQuote(criticalQuotes, PROCEDURES.LUBRICATE, "workUnitLubrication")) ~= nil,
    "a dry lubrication point is lubricated"
)
assertNil(
    (findQuote(criticalQuotes, PROCEDURES.REPLACE_CONSUMABLE, "battery")),
    "a battery that only needs monitoring is not critical work"
)
assertEqual(#criticalQuotes, 7,
    "the critical scope quotes exactly the critical table work")

local allQuotes = M.getInspectionFollowUpQuotes(
    scopedVehicle,
    REPAIR.ALL,
    MAINTENANCE.NONE,
    AdvancedDamageSystem.WORKSHOP.DEALER,
    M.INSPECTION_LEVELS.COMPONENTS
)
assertTrue(
    (findQuote(allQuotes, PROCEDURES.REPLACE_COMPONENT, "turbocharger")) ~= nil,
    "the full scope adds the preventive replacement"
)
assertTrue(
    (findQuote(allQuotes, PROCEDURES.REPLACE_CONSUMABLE, "battery")) ~= nil,
    "the full scope adds consumables that only need monitoring"
)
assertEqual(#allQuotes, #criticalQuotes + 2, "the full scope only adds recommended work")

do
    local consumables = ADS_Utils.deepCopy(FINDING_CONSUMABLES)
    local vehicle = makeVehicle({consumables = consumables})
    local function hasOilTopUp(level, scope)
        consumables.motorOil.level = level
        local quotes = M.getInspectionFollowUpQuotes(vehicle, scope, MAINTENANCE.NONE,
            AdvancedDamageSystem.WORKSHOP.DEALER, M.INSPECTION_LEVELS.COMPONENTS)
        return findQuote(quotes, PROCEDURES.TOP_UP_FLUID, "motorOil") ~= nil
    end
    assertTrue(hasOilTopUp(0.749, REPAIR.CRITICAL), "oil below 75 percent requires a top-up")
    assertTrue(not hasOilTopUp(0.75, REPAIR.CRITICAL), "75 percent is no longer critical")
    assertTrue(hasOilTopUp(0.75, REPAIR.ALL), "MIN recommends a top-up")
    assertTrue(hasOilTopUp(0.799, REPAIR.ALL), "just below 80 percent still recommends a top-up")
    assertTrue(not hasOilTopUp(0.80, REPAIR.ALL), "80 percent no longer recommends a top-up")
end

assertEqual(
    #M.getInspectionFollowUpQuotes(
        scopedVehicle,
        REPAIR.NONE,
        MAINTENANCE.NONE,
        AdvancedDamageSystem.WORKSHOP.DEALER,
        M.INSPECTION_LEVELS.COMPONENTS
    ),
    0,
    "without follow-up options no work is planned"
)

-- ==========================================================
--                      SERVICE PACKAGES
-- ==========================================================

local basic = M.getServicePackageDescriptors("basic")
assertEqual(#basic, 11, "the basic package includes separate shaft and harvester grease points")
assertTrue(findDescriptor(basic, PROCEDURES.LUBRICATE, "ptoLubrication") ~= nil, "basic service includes PTO grease")
assertEqual(basic[1].targetId, "motorOil", "the basic package starts with the engine oil")
assertEqual(basic[1].type, PROCEDURES.REPLACE_FLUID, "the engine oil is replaced")
assertEqual(basic[2].targetId, "oilFilter", "the basic package replaces the oil filter")
assertEqual(basic[2].type, PROCEDURES.REPLACE_CONSUMABLE, "the oil filter is a consumable")
assertEqual(basic[3].targetId, "airFilter", "the basic package replaces the air filter")
assertEqual(basic[3].type, PROCEDURES.REPLACE_CONSUMABLE, "the air filter is a consumable")
assertEqual(basic[4].type, PROCEDURES.LUBRICATE, "the basic package lubricates the remaining points")

do
    local consumables = ADS_Utils.deepCopy(FINDING_CONSUMABLES)
    local points = {
        {key = "harvestDriveLubrication", tier = "PREMIUM", grams = 60, hours = 0.15},
        {key = "harvestProcessingLubrication", tier = "PREMIUM", grams = 90, hours = 0.15},
        {key = "harvestUnloadingLubrication", tier = "LIZARD", grams = 30, hours = 0.10}
    }
    for _, point in ipairs(points) do
        consumables[point.key] = {level = 0.3, tier = "ORIGINAL", greaseShares = {ORIGINAL = 1}}
    end
    local vehicle = makeVehicle({consumables = consumables})
    vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities = {
        workUnitLubricationEnabled = true, harvestProfile = {id = "grain", unloading = "auger"}
    }
    local workshop = AdvancedDamageSystem.WORKSHOP.DEALER
    local quotes = M.getInspectionFollowUpQuotes(vehicle, REPAIR.ALL, MAINTENANCE.BASIC,
        workshop, M.INSPECTION_LEVELS.COMPONENTS)
    assertNil(findQuote(quotes, PROCEDURES.LUBRICATE, "workUnitLubrication"),
        "no quote is made for the old combined point of a split harvester")
    local hours = 0
    for _, point in ipairs(points) do
        local quote, count = findQuote(quotes, PROCEDURES.LUBRICATE, point.key)
        assertEqual(count, 1, "recommended and package work quote the same point once")
        assertEqual(quote.descriptor.consumableQuality, point.tier, "automatic work uses the point's recommended grease")
        assertNear(quote.materialPrice, point.grams * M.getGreasePricePerGram(point.tier), 0.000001,
            "automatic work charges a full refill even when the point contains grease")
        local explicit = M.quoteProcedure(vehicle,
            {type = PROCEDURES.LUBRICATE, targetId = point.key, consumableQuality = "ORIGINAL"}, workshop)
        assertTrue(explicit.allowed, "each point can be ordered separately")
        assertEqual(explicit.procedure.consumableQuality, "ORIGINAL", "an explicit grease type takes precedence")
        assertNear(explicit.laborHours, point.hours, 0.000001, "each point has its own normative labor")
        hours = hours + explicit.laborHours
    end
    assertNear(hours, 0.4, 0.000001, "the three points take 24 minutes of normative labor")
    vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities.harvestProfile.unloading = nil
    quotes = M.getInspectionFollowUpQuotes(vehicle, REPAIR.ALL, MAINTENANCE.BASIC,
        workshop, M.INSPECTION_LEVELS.COMPONENTS)
    assertNil(findQuote(quotes, PROCEDURES.LUBRICATE, "harvestUnloadingLubrication"),
        "automatic orders skip a missing unloading point")
end

do
    local points = ADS_Utils.deepCopy(FINDING_CONSUMABLES)
    points.hitchLubrication = {level = 0.1, tier = "LIZARD"}
    points.ptoLubrication = {level = 0.2, tier = "LIZARD"}
    local tractor = makeVehicle({consumables = points, capabilities = {
        hitchLubricationEnabled = true, ptoLubricationEnabled = true}})
    local function quotes()
        return M.getInspectionFollowUpQuotes(tractor, REPAIR.ALL, MAINTENANCE.BASIC,
            AdvancedDamageSystem.WORKSHOP.DEALER, M.INSPECTION_LEVELS.COMPONENTS)
    end
    local work = quotes()
    local hitch, hitchCount = findQuote(work, PROCEDURES.LUBRICATE, "hitchLubrication")
    local shaft, shaftCount = findQuote(work, PROCEDURES.LUBRICATE, "ptoLubrication")
    assertEqual(hitchCount, 1, "one automatic linkage service")
    assertEqual(shaftCount, 1, "one automatic shaft service")
    assertEqual(hitch.descriptor.consumableQuality, "ORIGINAL", "load grease on rear links")
    assertEqual(shaft.descriptor.consumableQuality, "PREMIUM", "bearing grease on shaft")
    local function labor(quote)
        return M.quoteProcedure(tractor, quote.descriptor, AdvancedDamageSystem.WORKSHOP.DEALER).laborHours
    end
    assertNear(labor(hitch) + labor(shaft), 0.1, 0.000001, "same total workshop labor")
    tractor._capabilities.ptoLubricationEnabled = false
    assertNil(findQuote(quotes(), PROCEDURES.LUBRICATE, "ptoLubrication"), "no shaft service without an outlet")
end

local full = M.getServicePackageDescriptors("full")
assertTrue(
    findDescriptor(full, PROCEDURES.REPLACE_FLUID, "coolant") ~= nil,
    "the full package replaces the coolant"
)

-- A fluid finding asks for a top-up while the package replaces the fluid: the
-- replacement wins and the fluid is only serviced once.
local combinedQuotes = M.getInspectionFollowUpQuotes(
    scopedVehicle,
    REPAIR.CRITICAL,
    MAINTENANCE.FULL,
    AdvancedDamageSystem.WORKSHOP.DEALER,
    M.INSPECTION_LEVELS.COMPONENTS
)
local coolantQuotes = findQuotesForTarget(combinedQuotes, "coolant")
assertEqual(#coolantQuotes, 1, "the coolant is serviced once")
assertEqual(coolantQuotes[1].descriptor.type, PROCEDURES.REPLACE_FLUID,
    "a package replacement supersedes a top-up")
assertEqual(#findQuotesForTarget(combinedQuotes, "oilFilter"), 1,
    "the oil filter is serviced once")

-- ==========================================================
--                  WORK ORDER MATERIALIZATION
-- ==========================================================

local inspectionDescriptor = {
    type = PROCEDURES.INSPECTION,
    inspectionLevel = M.INSPECTION_LEVELS.COMPONENTS
}

currentFarm = makeFarm(1000000)
local servicedVehicle = makeVehicle({
    breakdowns = {
        RADIATOR_FAILURE = {
            breakdownProgress = 0.5,
            isVisible = true,
            isSelectedForRepair = true,
            componentId = "radiator"
        }
    }
})
local balanceBeforeOrder = currentFarm.balance
local started, workOrder = M.submitWorkOrder(
    servicedVehicle,
    AdvancedDamageSystem.WORKSHOP.DEALER,
    {inspectionDescriptor},
    false,
    REPAIR.CRITICAL,
    MAINTENANCE.BASIC
)
assertTrue(started, "the inspection work order starts")
assertEqual(#workOrder.procedures, 1, "only the inspection is planned up front")
assertEqual(workOrder.followUpRepair, REPAIR.CRITICAL, "the repair scope is kept")
assertEqual(workOrder.followUpMaintenance, MAINTENANCE.BASIC, "the maintenance scope is kept")

local inspectionDurationMs = workOrder.procedures[1].duration
local balanceAfterStart = currentFarm.balance
assertNear(
    balanceBeforeOrder - balanceAfterStart,
    workOrder.paidAmount,
    0.001,
    "the inspection is charged when the work order starts"
)

local completionReceipt, completedCursor
local function captureReceipt(_, observedVehicle)
    if observedVehicle ~= servicedVehicle then return end
    local receipts
    receipts, completedCursor = M.getWorkshopReceipts(observedVehicle, 0)
    completionReceipt = receipts[1]
end
ADS_Workshop.addListener(ADS_Workshop.EVENTS.PROCEDURE_COMPLETED, captureReceipt)
M.processWorkOrder(servicedVehicle, inspectionDurationMs)
ADS_Workshop.removeListener(ADS_Workshop.EVENTS.PROCEDURE_COMPLETED, captureReceipt)
assertTrue(completionReceipt ~= nil, "receipt is already available in the procedure event")
assertEqual(completionReceipt.sequence, completedCursor, "procedure advances the receipt cursor")
assertEqual(completionReceipt.workOrderId, workOrder.id, "receipt is linked to its work order")
assertEqual(completionReceipt.payerFarmId, servicedVehicle:getOwnerFarmId(), "actual payer is recorded")
assertNear(completionReceipt.cashAmount, balanceBeforeOrder - balanceAfterStart, 0.001,
    "cash reflects the completed inspection's prepayment")
assertEqual(completionReceipt.stockCost, 0, "inspection consumes no valued workshop stock")
assertTrue(next(completionReceipt.inspection.breakdowns) ~= nil, "receipt captures diagnosed faults")
local bothNotification = localizedNotifications[#localizedNotifications]
assertEqual(bothNotification.textKey, "ads_ws_notification_inspection_critical_followup",
    "critical inspection with both follow-up scopes uses the combined notification")
assertEqual(bothNotification.arguments[2],
    "$l10n_ads_ws_notification_followup_repair_and_maintenance",
    "the follow-up notification reports both kinds of appended work")
assertEqual(#workOrder.completedProcedures, 1, "the inspection has finished")
-- radiator repair, oil filter and air filter replacement, coolant top-up,
-- work unit lubrication and the motor oil replacement from the package.
assertEqual(#workOrder.procedures, 6, "the follow-up work is appended")
assertTrue(
    hasProcedure(workOrder, PROCEDURES.REPAIR_COMPONENT, "radiator"),
    "the detected fault is part of the follow-up work"
)
assertTrue(
    hasProcedure(workOrder, PROCEDURES.REPLACE_FLUID, "motorOil"),
    "the service package work is part of the follow-up"
)
assertEqual(workOrder.completedProcedures[1].type, PROCEDURES.INSPECTION,
    "the inspection is the completed procedure")
for index, procedure in ipairs(workOrder.procedures) do
    assertTrue(procedure.paid, "appended follow-up work is already paid")
    assertEqual(
        procedure.status,
        index == 1 and M.PROCEDURE_STATUS.RUNNING or M.PROCEDURE_STATUS.PENDING,
        "the next follow-up procedure runs and the rest wait"
    )
end
assertEqual(workOrder.resetServiceInterval, true,
    "a follow-up motor oil replacement resets the service interval")
assertNear(
    workOrder.paidAmount,
    workOrder.totalPrice,
    0.001,
    "the whole work order is paid"
)
assertNear(
    balanceBeforeOrder - currentFarm.balance,
    workOrder.totalPrice,
    0.001,
    "the farm pays exactly the work order total"
)
local appendedDuration = 0
for _, procedure in ipairs(workOrder.procedures) do
    appendedDuration = appendedDuration + procedure.duration
end
assertNear(
    servicedVehicle.spec_AdvancedDamageSystem.pendingProgressTotalTime,
    inspectionDurationMs + appendedDuration,
    0.001,
    "the progress total covers inspection and follow-up"
)
assertNear(
    servicedVehicle.spec_AdvancedDamageSystem.maintenanceTimer,
    appendedDuration,
    0.001,
    "the remaining service time covers the follow-up work"
)

-- Without money for the follow-up work the whole batch is cancelled.
currentFarm = makeFarm(1000000)
local poorVehicle = makeVehicle({
    breakdowns = {
        RADIATOR_FAILURE = {
            breakdownProgress = 0.5,
            isVisible = true,
            isSelectedForRepair = true,
            componentId = "radiator"
        }
    }
})
local poorStarted, poorOrder = M.submitWorkOrder(
    poorVehicle,
    AdvancedDamageSystem.WORKSHOP.DEALER,
    {inspectionDescriptor},
    false,
    REPAIR.CRITICAL,
    MAINTENANCE.BASIC
)
assertTrue(poorStarted, "the inspection itself is affordable")
currentFarm.balance = 0
M.processWorkOrder(poorVehicle, poorOrder.procedures[1].duration)
assertEqual(localizedNotifications[#localizedNotifications].textKey,
    "ads_ws_notification_inspection_critical",
    "cancelled follow-up work is not announced as starting")
assertEqual(#poorOrder.procedures, 0, "an unaffordable follow-up batch is cancelled")
assertEqual(#poorOrder.completedProcedures, 1, "the inspection is still completed")
assertEqual(poorOrder.resetServiceInterval, false,
    "a cancelled follow-up does not reset the service interval")
assertNear(
    poorOrder.paidAmount,
    poorOrder.totalPrice,
    0.001,
    "a cancelled follow-up does not charge money"
)
assertNear(currentFarm.balance, 0, 0.001,
    "a cancelled follow-up leaves the balance untouched")
assertEqual(poorOrder.status, M.WORK_ORDER_STATUS.COMPLETED,
    "the work order completes once only the inspection is left")

-- A fault repair on a clean vehicle never touches the service interval.
currentFarm = makeFarm(1000000)
local repairVehicle = makeVehicle({
    consumables = CLEAN_CONSUMABLES,
    breakdowns = {
        RADIATOR_FAILURE = {
            breakdownProgress = 0.5,
            isVisible = true,
            isSelectedForRepair = true,
            componentId = "radiator"
        }
    }
})
local repairStarted, repairOrder = M.submitWorkOrder(
    repairVehicle,
    AdvancedDamageSystem.WORKSHOP.DEALER,
    {inspectionDescriptor},
    false,
    REPAIR.CRITICAL,
    MAINTENANCE.NONE
)
assertTrue(repairStarted, "the repair-only order starts")
M.processWorkOrder(repairVehicle, repairOrder.procedures[1].duration)
local repairNotification = localizedNotifications[#localizedNotifications]
assertEqual(repairNotification.textKey,
    "ads_ws_notification_inspection_critical_followup",
    "repair-only follow-up is appended to the critical result")
assertEqual(repairNotification.arguments[2],
    "$l10n_ads_ws_notification_followup_repair",
    "repair-only follow-up reports identified-issue work")
assertEqual(#repairOrder.procedures, 1, "only the fault repair is appended")
assertEqual(repairOrder.resetServiceInterval, false,
    "repairs do not reset the service interval")

-- Consumable recommendations are repair work too, even though they do not
-- name a component in the notification.
currentFarm = makeFarm(1000000)
local consumableRepairState = ADS_Utils.deepCopy(CLEAN_CONSUMABLES)
consumableRepairState.airFilter.installed = false
local consumableRepairVehicle = makeVehicle({consumables = consumableRepairState})
local consumableRepairStarted, consumableRepairOrder = M.submitWorkOrder(
    consumableRepairVehicle,
    AdvancedDamageSystem.WORKSHOP.DEALER,
    {inspectionDescriptor},
    false,
    REPAIR.CRITICAL,
    MAINTENANCE.NONE
)
assertTrue(consumableRepairStarted, "the consumable repair order starts")
M.processWorkOrder(
    consumableRepairVehicle,
    consumableRepairOrder.procedures[1].duration
)
assertEqual(localizedNotifications[#localizedNotifications].arguments[2],
    "$l10n_ads_ws_notification_followup_repair",
    "a critical consumable recommendation reports identified-issue work")

-- The completion notification has three inspection outcomes and only names
-- procedures that actually started after the inspection.
currentFarm = makeFarm(1000000)
local cleanVehicle = makeVehicle({consumables = CLEAN_CONSUMABLES})
local cleanStarted, cleanOrder = M.submitWorkOrder(
    cleanVehicle,
    AdvancedDamageSystem.WORKSHOP.DEALER,
    {inspectionDescriptor},
    false,
    REPAIR.CRITICAL,
    MAINTENANCE.NONE
)
assertTrue(cleanStarted, "the clean inspection starts")
M.processWorkOrder(cleanVehicle, cleanOrder.procedures[1].duration)
assertEqual(localizedNotifications[#localizedNotifications].textKey,
    "ads_ws_notification_inspection_all_good",
    "a clean inspection reports no findings")

currentFarm = makeFarm(1000000)
local recommendedVehicle = makeVehicle({
    consumables = CLEAN_CONSUMABLES,
    components = {
        radiator = {resource = 0.9, stress = 0.0, efficiency = 1.0},
        coolantPump = {resource = 0.9, stress = 0.0, efficiency = 1.0},
        starterMotor = {resource = 0.9, stress = 0.0, efficiency = 1.0},
        turbocharger = {resource = 0.5, stress = 0.45, efficiency = 1.0},
        thermostat = {resource = 0.9, stress = 0.0, efficiency = 1.0}
    }
})
local recommendedStarted, recommendedOrder = M.submitWorkOrder(
    recommendedVehicle,
    AdvancedDamageSystem.WORKSHOP.DEALER,
    {inspectionDescriptor},
    false,
    REPAIR.NONE,
    MAINTENANCE.NONE
)
assertTrue(recommendedStarted, "the recommended-findings inspection starts")
M.processWorkOrder(recommendedVehicle, recommendedOrder.procedures[1].duration)
assertEqual(localizedNotifications[#localizedNotifications].textKey,
    "ads_ws_notification_inspection_recommended",
    "preventive component work produces the recommendation outcome")

currentFarm = makeFarm(1000000)
local criticalConsumables = ADS_Utils.deepCopy(CLEAN_CONSUMABLES)
criticalConsumables.airFilter.installed = false
local criticalConsumableVehicle = makeVehicle({consumables = criticalConsumables})
local criticalConsumableStarted, criticalConsumableOrder = M.submitWorkOrder(
    criticalConsumableVehicle,
    AdvancedDamageSystem.WORKSHOP.DEALER,
    {inspectionDescriptor},
    false,
    REPAIR.NONE,
    MAINTENANCE.NONE
)
assertTrue(criticalConsumableStarted, "the critical-consumable inspection starts")
M.processWorkOrder(
    criticalConsumableVehicle,
    criticalConsumableOrder.procedures[1].duration
)
assertEqual(localizedNotifications[#localizedNotifications].textKey,
    "ads_ws_notification_inspection_critical",
    "a missing consumable produces the critical outcome")

currentFarm = makeFarm(1000000)
local visualVehicle = makeVehicle({consumables = FINDING_CONSUMABLES})
local visualStarted, visualOrder = M.submitWorkOrder(
    visualVehicle,
    AdvancedDamageSystem.WORKSHOP.DEALER,
    {{type = PROCEDURES.INSPECTION, inspectionLevel = M.INSPECTION_LEVELS.BREAKDOWNS}},
    false,
    REPAIR.NONE,
    MAINTENANCE.NONE
)
assertTrue(visualStarted, "the visual inspection starts")
M.processWorkOrder(visualVehicle, visualOrder.procedures[1].duration)
assertEqual(localizedNotifications[#localizedNotifications].textKey,
    "ads_ws_notification_inspection_critical",
    "a visual inspection reports the missing air filter")

currentFarm = makeFarm(1000000)
local maintenanceVehicle = makeVehicle({consumables = CLEAN_CONSUMABLES})
local maintenanceStarted, maintenanceOrder = M.submitWorkOrder(
    maintenanceVehicle,
    AdvancedDamageSystem.WORKSHOP.DEALER,
    {inspectionDescriptor},
    false,
    REPAIR.CRITICAL,
    MAINTENANCE.BASIC
)
assertTrue(maintenanceStarted, "the maintenance follow-up inspection starts")
M.processWorkOrder(maintenanceVehicle, maintenanceOrder.procedures[1].duration)
local maintenanceNotification = localizedNotifications[#localizedNotifications]
assertEqual(maintenanceNotification.textKey,
    "ads_ws_notification_inspection_all_good_followup",
    "maintenance follow-up is appended to the inspection result")
assertEqual(maintenanceNotification.arguments[2],
    "$l10n_ads_ws_notification_followup_maintenance",
    "a repair option without findings reports only appended maintenance")
M.processWorkOrder(maintenanceVehicle, 1000000000)
assertEqual(localizedNotifications[#localizedNotifications].textKey,
    "ads_ws_notification_work_completed",
    "completed non-inspection work reports overall success")

-- ==========================================================
--                  WORK ORDER SERIALIZATION
-- ==========================================================

local serialized = M.serializeWorkOrder(repairOrder)
local restored = M.deserializeWorkOrder(serialized)
assertEqual(restored.followUpRepair, REPAIR.CRITICAL,
    "the repair scope survives serialization")
assertEqual(restored.followUpMaintenance, MAINTENANCE.NONE,
    "the maintenance scope survives serialization")
assertEqual(#restored.procedures, #repairOrder.procedures,
    "the pending procedures survive serialization")

-- Version 2 orders predate the follow-up plan: they load with both scopes off.
local legacySource = {}
for key, value in pairs(repairOrder) do
    legacySource[key] = value
end
legacySource.version = 2
local legacyPayload = M.serializeWorkOrder(legacySource)
    :gsub("|[^|]*|[^|]*$", "")
local legacyOrder = M.deserializeWorkOrder(legacyPayload)
assertTrue(legacyOrder ~= nil, "a version 2 order still loads")
assertEqual(legacyOrder.followUpRepair, 0, "a version 2 order has no repair follow-up")
assertEqual(legacyOrder.followUpMaintenance, 0,
    "a version 2 order has no maintenance follow-up")

assertNil(
    M.deserializeWorkOrder(serialized .. "|99"),
    "an unknown work order layout is rejected"
)

-- The quote adjustment lines are the optional last procedure field; a
-- procedure without them keeps the previous 14 field layout and version 2
-- orders with 11 field procedures still load.
local linedOrder = {
    version = M.WORK_ORDER_VERSION,
    id = 7,
    status = M.WORK_ORDER_STATUS.DRAFT,
    workshopType = AdvancedDamageSystem.WORKSHOP.DEALER,
    nextProcedureId = 2,
    paidAmount = 0,
    totalPrice = 75,
    totalDuration = 3600000,
    procedures = {
        {
            id = 1,
            type = PROCEDURES.REPAIR_COMPONENT,
            targetId = "engine",
            price = 75,
            duration = 3600000,
            remainingTime = 3600000,
            status = M.PROCEDURE_STATUS.PENDING,
            paid = true,
            priceLines = {
                {id = "warranty", labelKey = "ads_ws_warranty_discount",
                    kind = "discount", amount = -25.5}
            }
        }
    },
    completedProcedures = {}
}
local linedRestored = M.deserializeWorkOrder(M.serializeWorkOrder(linedOrder))
assertEqual(linedRestored.procedures[1].priceLines[1].amount, -25.5,
    "the price lines survive the procedure serialization")
assertEqual(linedRestored.procedures[1].priceLines[1].labelKey, "ads_ws_warranty_discount",
    "the price line label survives the procedure serialization")

linedRestored.procedures[1].priceLines = nil
local plainRestored = M.deserializeWorkOrder(M.serializeWorkOrder(linedRestored))
assertEqual(plainRestored.procedures[1].priceLines, nil,
    "a procedure without price lines keeps the plain layout")

local legacyProcedure = table.concat({
    "1",
    ADS_Utils.encodeDelimitedString(PROCEDURES.REPAIR_COMPONENT),
    ADS_Utils.encodeDelimitedString("engine"),
    "",
    "",
    "0",
    "75.000000",
    "3600000.000",
    "3600000.000",
    ADS_Utils.encodeDelimitedString(M.PROCEDURE_STATUS.PENDING),
    "1"
}, ",")
local legacyProcedureOrder = table.concat({
    "2",
    "8",
    ADS_Utils.encodeDelimitedString(M.WORK_ORDER_STATUS.DRAFT),
    ADS_Utils.encodeDelimitedString(AdvancedDamageSystem.WORKSHOP.DEALER),
    "2",
    "75.000000",
    "75.000000",
    "3600000.000",
    ADS_Utils.encodeDelimitedString(ADS_Utils.encodeDelimitedString(legacyProcedure)),
    ""
}, "|")
local legacyProcedureRestored = M.deserializeWorkOrder(legacyProcedureOrder)
assertTrue(legacyProcedureRestored ~= nil, "an order with an 11 field procedure still loads")
assertEqual(legacyProcedureRestored.procedures[1].price, 75,
    "the legacy procedure fields are read")
assertEqual(legacyProcedureRestored.procedures[1].priceLines, nil,
    "a legacy procedure carries no price lines")

-- ==========================================================
--                  EVENT PAYLOAD SYMMETRY
-- ==========================================================

-- The request event carries the follow-up scopes to the server, so its stream
-- layout has to stay strictly symmetric.
local streamBuffer = {}
local streamCursor = 1
local function writeStreamValue(value)
    streamBuffer[#streamBuffer + 1] = value
end
local function readStreamValue()
    local value = streamBuffer[streamCursor]
    streamCursor = streamCursor + 1
    return value
end

Class = function(class, parent)
    if parent ~= nil then
        setmetatable(class, {__index = parent})
    end
    return {__index = class}
end
Event = {
    new = function(eventMt)
        return setmetatable({}, eventMt)
    end
}
InitEventClass = function()
end
NetworkUtil = {
    writeNodeObject = function(_, object)
        writeStreamValue(object)
    end,
    readNodeObject = function()
        return readStreamValue()
    end
}
streamWriteString = function(_, value)
    writeStreamValue(value)
end
streamWriteBool = function(_, value)
    writeStreamValue(value)
end
streamWriteUInt8 = function(_, value)
    writeStreamValue(value)
end
streamWriteUInt16 = function(_, value)
    writeStreamValue(value)
end
streamWriteFloat32 = function(_, value)
    writeStreamValue(value)
end
streamReadString = function()
    return readStreamValue()
end
streamReadBool = function()
    return readStreamValue()
end
streamReadUInt8 = function()
    return readStreamValue()
end
streamReadUInt16 = function()
    return readStreamValue()
end
streamReadFloat32 = function()
    return readStreamValue()
end

dofile("scripts/events/ADS_WorkOrderRequestEvent.lua")
-- A price refusal logs the mismatch and resends the settings.
Logging = {info = function() end}
ADS_SettingsSyncEvent = {synchronize = function() end}

-- Serialization checks bypass dispatch. The header tests also run the server.
local runRequest = ADS_WorkOrderRequestEvent.run
ADS_WorkOrderRequestEvent.run = function()
end

streamBuffer = {}
streamCursor = 1
local request = ADS_WorkOrderRequestEvent.new(
    servicedVehicle,
    AdvancedDamageSystem.WORKSHOP.DEALER,
    {inspectionDescriptor},
    true,
    REPAIR.ALL,
    MAINTENANCE.SEASONAL,
    1234.5
)
request:writeStream(nil, nil)
local received = ADS_WorkOrderRequestEvent.emptyNew()
received:readStream(nil, nil)

assertEqual(received.followUpRepair, REPAIR.ALL, "the repair scope survives the network")
assertEqual(received.followUpMaintenance, MAINTENANCE.SEASONAL,
    "the maintenance scope survives the network")
assertEqual(received.resetServiceInterval, true, "the interval flag survives the network")
assertEqual(received.expectedTotalPrice, 1234.5, "the expected price survives the network")
assertEqual(#received.descriptors, 1, "the inspection descriptor survives the network")
assertEqual(received.descriptors[1].type, PROCEDURES.INSPECTION,
    "the descriptor type survives the network")
assertEqual(received.descriptors[1].inspectionLevel, M.INSPECTION_LEVELS.COMPONENTS,
    "the inspection level survives the network")

local clamped = ADS_WorkOrderRequestEvent.new(
    servicedVehicle,
    AdvancedDamageSystem.WORKSHOP.DEALER,
    {},
    false,
    REPAIR.MAX + 5,
    MAINTENANCE.MAX + 5
)
assertEqual(clamped.followUpRepair, REPAIR.MAX, "the repair scope is clamped")
assertEqual(clamped.followUpMaintenance, MAINTENANCE.MAX, "the maintenance scope is clamped")
assertEqual(clamped.expectedTotalPrice, nil, "an unsent expected price stays unset")

-- Mounted loader lubrication is billed through the tractor and stays bound to
-- the same loader in the request, in a saved order, and at completion.
do
    local oldImplementState, oldJoints = ADS_ImplementState, AttacherJoints
    ADS_ImplementState = nil
    dofile("scripts/core/ADS_ImplementState.lua")
    AttacherJoints = {JOINTTYPE_ATTACHABLEFRONTLOADER = 5}
    local key = "implementJointLubrication"
    local function makeLoader(id)
        local loader = {isServer = true, uniqueId = id,
            getOwnerFarmId = function() return 1 end,
            lubricateADSPoint = ADS_Consumables.lubricatePoint,
            spec_AdvancedDamageSystemImplement = {
                implementCapabilities = {isTractorFrontLoader = true}, maintainability = 1, reliability = 1
            }}
        ADS_Consumables.initializeImplementState(loader)
        M.initializeState(loader)
        ADS_Consumables.getConsumableState(loader, key).level = 0.4
        return loader
    end
    local tractor = makeVehicle({consumables = CLEAN_CONSUMABLES})
    local original, replacement = makeLoader("vehicleLoader1"), makeLoader("vehicleLoader2")
    local attachment = {object = original, jointDescIndex = 1}
    local function getAttacherVehicle(loader)
        if attachment.object == loader then return tractor end
    end
    original.getAttacherVehicle = getAttacherVehicle
    replacement.getAttacherVehicle = getAttacherVehicle
    tractor.spec_attacherJoints = {attacherJoints = {{jointType = 5}}, attachedImplements = {attachment}}
    local workshop = AdvancedDamageSystem.WORKSHOP.DEALER
    local descriptor = {type = PROCEDURES.LUBRICATE, targetId = key, attachmentId = original.uniqueId,
        consumableQuality = "PREMIUM"}
    streamBuffer, streamCursor = {}, 1
    local loaderRequest = ADS_WorkOrderRequestEvent.new(tractor, workshop, {descriptor}, false)
    loaderRequest:writeStream(nil, nil)
    local loaderReceived = ADS_WorkOrderRequestEvent.emptyNew()
    loaderReceived:readStream(nil, nil)
    local receivedDescriptor = loaderReceived.descriptors[1]
    assertEqual(receivedDescriptor.targetId, key, "request retains the grease key")
    assertEqual(receivedDescriptor.attachmentId, original.uniqueId, "request signs the same loader instance")
    local quote = M.quoteProcedure(tractor, receivedDescriptor, workshop)
    assertTrue(quote.allowed, "tractor workshop accepts mounted loader lubrication")
    original.spec_attachable = {detachingInProgress = true}
    assertTrue(not M.quoteProcedure(tractor, receivedDescriptor, workshop).allowed,
        "a loader already being detached cannot be added to a new order")
    original.spec_attachable.detachingInProgress = false
    local greasePrice = ADS_Consumables.getLubricationPointGrams(original, key) * M.getGreasePricePerGram("PREMIUM")
    assertNear(quote.unitPrice, greasePrice, 0.0001, "quote sizes grease on the loader")

    currentFarm = makeFarm(1000000)
    local ok, order = M.submitWorkOrder(tractor, workshop, {receivedDescriptor}, false)
    assertTrue(ok, "submit the mounted loader as part of the tractor order")
    assertEqual(M.getFrontLoaderWorkOrder(original), order, "pending lubrication protects the attached loader")
    assertTrue(M.isVehicleSaleBlocked(original), "the loader cannot be sold while its tractor order is active")
    assertTrue(M.isVehicleSaleBlocked(tractor), "the tractor cannot be sold while the order is active")
    assertTrue(not M.isVehicleSaleBlocked(replacement), "the spare loader can still be sold")
    local savedOrder = M.deserializeWorkOrder(M.serializeWorkOrder(order))
    assertEqual(savedOrder.procedures[1].attachmentId, original.uniqueId, "reloaded order retains the loader identity")
    attachment.object = replacement
    assertTrue(not M.quoteProcedure(tractor, receivedDescriptor, workshop).allowed, "stale quote rejects another loader")
    local applied, reason = M.processWorkOrder(tractor, order.procedures[1].duration)
    assertTrue(not applied and reason == "procedureFailed", "running order fails safely when the loader is swapped")
    assertEqual(ADS_Consumables.getConsumableState(replacement, key).level, 0.4, "replacement loader is never greased by the old order")
    assertEqual(ADS_Consumables.getConsumableState(original, key).level, 0.4, "detached loader is not serviced remotely")

    attachment.object = original
    local retry, retriedOrder = M.submitWorkOrder(tractor, workshop, {receivedDescriptor}, false)
    assertTrue(retry, "start the order again with its loader attached")
    M.processWorkOrder(tractor, retriedOrder.procedures[1].duration)
    assertEqual(ADS_Consumables.getConsumableState(original, key).level, 1, "workshop fills the specified loader")
    assertEqual(ADS_Consumables.getGreaseTier(original, key), "PREMIUM", "workshop installs the chosen grease quality")
    assertNil(M.getFrontLoaderWorkOrder(original), "completion releases the mounted loader")

    local cylinder = "workEquipmentHydraulicCylinders"
    local pins = "workEquipmentPinsBushings"
    local failure = "WORK_EQUIPMENT_HYDRAULIC_CYLINDERS_FAILURE"
    local oldImplementSpecialization = AdvancedDamageSystemImplement
    AdvancedDamageSystemImplement = {flushInactiveSimulation = function() end}
    local getApplicableComponents = ADS_Components.getApplicableComponents
    ADS_Components.getApplicableComponents = function(vehicle)
        if vehicle.spec_AdvancedDamageSystemImplement ~= nil then
            return {ADS_Components.getComponentDefinition(cylinder), ADS_Components.getComponentDefinition(pins)}
        end
        return getApplicableComponents(vehicle)
    end
    ADS_VehiclePerformance.ConditionRegistry[failure] = {kind = "COMPONENT", componentId = cylinder}

    local function prepareLoader(vehicle)
        local spec = vehicle.spec_AdvancedDamageSystemImplement
        spec.components = {
            [cylinder] = {resource = 0.55, stress = 0.2, efficiency = 1, partType = AdvancedDamageSystem.PART_TYPES.OEM},
            [pins] = {resource = 0.48, stress = 0.2, efficiency = 1, partType = AdvancedDamageSystem.PART_TYPES.OEM}
        }
        spec.activeIndicators = {}
        spec.maintenanceLog = {}
        vehicle._breakdowns = {[failure] = {componentId = cylinder, breakdownProgress = 0.55, isVisible = false}}
        spec.activeBreakdowns = vehicle._breakdowns
        vehicle.getActiveBreakdowns = tractor.getActiveBreakdowns
        vehicle.setBreakdownVisible = tractor.setBreakdownVisible
        vehicle.getConditionLevel = tractor.getConditionLevel
        vehicle.getOperatingTime = function() return 0 end
        vehicle.getPrice = function() return 8000 end
        vehicle.getIsADSExcluded = function() return true end
        vehicle.getFullName = function(self) return self.uniqueId end
        vehicle.removeBreakdown = function(self, ...)
            for _, id in ipairs({...}) do self._breakdowns[id] = nil end
        end
        vehicle.repairADSComponent = ADS_Components.repairComponent
        vehicle.replaceADSComponent = ADS_Components.replaceComponent
        return spec
    end
    local originalSpec, replacementSpec = prepareLoader(original), prepareLoader(replacement)
    local repair = {type = PROCEDURES.REPAIR_COMPONENT, targetId = cylinder, attachmentId = original.uniqueId}
    local replace = {type = PROCEDURES.REPLACE_COMPONENT, targetId = pins, attachmentId = original.uniqueId}
    local replaceQuote = M.quoteProcedure(tractor, replace, workshop)
    assertTrue(replaceQuote.allowed, "tractor workshop accepts replacement on attached loader")
    local modelQuote = M.getComponentReplacementQuote(original, pins, AdvancedDamageSystem.PART_TYPES.OEM,
        ADS_Workshop.resolveContext(workshop, tractor))
    assertNear(replaceQuote.partPrice, modelQuote.partPrice, 0.001, "replacement is priced on the loader model")
    assertEqual(M.quoteProcedure(original, replace, workshop).reason, "invalidVehicle",
        "loader keeps using the tractor workshop")

    streamBuffer, streamCursor = {}, 1
    local componentRequest = ADS_WorkOrderRequestEvent.new(tractor, workshop, {repair, replace}, false)
    componentRequest:writeStream(nil, nil)
    local receivedComponents = ADS_WorkOrderRequestEvent.emptyNew()
    receivedComponents:readStream(nil, nil)
    assertEqual(receivedComponents.descriptors[1].attachmentId, original.uniqueId, "repair instance survives the request")
    assertEqual(receivedComponents.descriptors[2].attachmentId, original.uniqueId, "replacement instance survives the request")
    assertEqual(receivedComponents.descriptors[2].targetId, pins, "replacement component survives the request")

    local diagnosisStarted, diagnosis = M.submitWorkOrder(tractor, workshop, {inspectionDescriptor},
        false, REPAIR.CRITICAL, MAINTENANCE.NONE)
    assertTrue(diagnosisStarted, "tractor diagnosis starts with the loader attached")
    assertEqual(diagnosis.procedures[1].attachmentId, original.uniqueId, "diagnosis records the attached loader")
    assertEqual(M.getFrontLoaderWorkOrder(original), diagnosis, "diagnosis holds the exact loader being inspected")
    M.processWorkOrder(tractor, diagnosis.procedures[1].duration)
    assertTrue(original._breakdowns[failure].isVisible, "diagnosis reveals the attached loader failure")
    assertEqual(replacement._breakdowns[failure].isVisible, false, "diagnosis does not reveal the spare loader failure")
    local originalReport = M.getLastInspectionReport(original)
    assertNear(originalReport.items.components[cylinder].fields.resource, 0.55, 0.001,
        "loader diagnosis keeps its own cylinder reading")
    assertNil(M.getLastInspectionReport(tractor).items.components[cylinder], "loader readings stay out of tractor records")
    assertEqual(diagnosis.procedures[1].type, PROCEDURES.REPAIR_COMPONENT, "diagnosis queues the supported repair")
    assertEqual(diagnosis.procedures[1].attachmentId, original.uniqueId, "follow-up repair retains the diagnosed loader")
    assertEqual(localizedNotifications[#localizedNotifications].textKey, "ads_ws_notification_inspection_critical_followup",
        "tractor inspection reports the critical finding and scheduled repair on the loader")
    M.processWorkOrder(tractor, diagnosis.procedures[1].duration)
    assertNil(original._breakdowns[failure], "workshop repair clears the loader failure")
    assertTrue(replacement._breakdowns[failure] ~= nil, "workshop repair cannot clear failure on another loader")

    local replacing, replaceOrder = M.submitWorkOrder(tractor, workshop, {replace}, false)
    assertTrue(replacing, "loader replacement starts with the original loader attached (" .. tostring(replaceOrder) .. ")")
    local restoredReplace = M.deserializeWorkOrder(M.serializeWorkOrder(replaceOrder))
    assertEqual(restoredReplace.procedures[1].attachmentId, original.uniqueId, "replacement identity survives save data")
    attachment.object = replacement
    assertEqual(M.quoteProcedure(tractor, replace, workshop).reason, "componentNotFound", "replacement rejects a stale target")
    local completed, refusal = M.processWorkOrder(tractor, replaceOrder.procedures[1].duration)
    assertTrue(not completed and refusal == "procedureFailed", "swapping loaders invalidates the running replacement")
    assertNear(originalSpec.components[pins].resource, 0.48, 0.001, "detached loader remains untouched")
    assertNear(replacementSpec.components[pins].resource, 0.48, 0.001, "substitute loader remains untouched")
    attachment.object = original
    replacing, replaceOrder = M.submitWorkOrder(tractor, workshop, {replace}, false)
    assertTrue(replacing, "replacement can start again after reattaching the original loader")
    M.processWorkOrder(tractor, replaceOrder.procedures[1].duration)
    assertEqual(originalSpec.components[pins].resource, 1, "replacement installs new pins on the original loader")
    local receipt = tractor.spec_AdvancedDamageSystem.lastLogEntry
    assertEqual(receipt.attachmentId, original.uniqueId, "the tractor receipt identifies the serviced loader")
    local syncedReceipt = ADS_Utils.deserializeMaintenanceLogEntry(ADS_Utils.serializeMaintenanceLogEntry(receipt))
    assertEqual(syncedReceipt.attachmentId, original.uniqueId, "the target identity survives receipt synchronization")
    assertNil(M.getLastInspectionReport(tractor).items.components[pins],
        "loader receipt does not mark tractor components as replaced")
    assertEqual(M.getLastInspectionReport(original).items.components[pins].fields.resource, 1,
        "the loader retains its replacement confirmation")

    local grease = {type = PROCEDURES.LUBRICATE, targetId = key, consumableQuality = "ORIGINAL"}
    local standaloneReplacement = {type = PROCEDURES.REPLACE_COMPONENT, targetId = pins}
    assertEqual(M.quoteProcedure(original, standaloneReplacement, workshop).reason, "invalidVehicle",
        "a mounted loader cannot start its own work order")
    attachment.object = nil
    original.updateConditionLevel = tractor.updateConditionLevel
    assertTrue(M.isWorkshopVehicle(original), "detached loader can be selected in the workshop")
    assertEqual(M.supportsServicePackages(original), false, "detached loader does not offer tractor service packages")
    assertEqual(ADS_Consumables.isConsumableApplicable(original, "implementBearingLubrication"), false,
        "the loader has no implement bearing grease point")
    assertEqual(ADS_Consumables.isConsumableApplicable(original, "chassisLubrication"), false,
        "the loader has no tractor grease point")
    ADS_Consumables.getConsumableState(original, key).level = 0.3
    originalSpec.components[pins].resource = 0.5
    local standalone, standaloneOrder = M.submitWorkOrder(original, workshop,
        {inspectionDescriptor, standaloneReplacement, grease}, false)
    assertTrue(standalone, "detached loader accepts diagnosis, replacement and lubrication (" .. tostring(standaloneOrder) .. ")")
    assertEqual(M.getFrontLoaderWorkOrder(original), standaloneOrder, "the own order protects the detached loader")
    assertTrue(M.isVehicleSaleBlocked(original), "standalone service blocks sale")
    assertTrue(M.processWorkOrder(original, standaloneOrder.totalDuration), "standalone order completes")
    assertTrue(not M.isVehicleSaleBlocked(original), "the detached loader can be sold again after service")
    assertEqual(originalSpec.components[pins].resource, 1, "standalone work replaces the loader part")
    assertEqual(ADS_Consumables.getConsumableState(original, key).level, 1, "standalone work greases the loader")
    assertNear(ADS_Consumables.getConsumableState(replacement, key).level, 0.4, 0.001,
        "standalone work leaves the other loader alone")

    originalSpec.components[pins].resource = 0.5
    standalone, standaloneOrder = M.submitWorkOrder(original, workshop, {standaloneReplacement}, false)
    assertTrue(standalone, "detached loader accepts another job")
    attachment.object = original
    assertEqual(select(2, M.processWorkOrder(original, standaloneOrder.totalDuration)), "invalidVehicle",
        "unexpected forced mounting still cancels the separate running work order safely")
    assertEqual(originalSpec.components[pins].resource, 0.5, "a cancelled standalone job does not replace the part")

    -- Wrench scans follow the actual boom while the tractor supplies the work context.
    do
        local boom = makeLoader("inspectionBoom")
        local spec = prepareLoader(boom)
        boom.getAttacherVehicle = getAttacherVehicle
        attachment.object = boom
        local level = M.INSPECTION_LEVELS.CONSUMABLES
        local zone = "workEquipment"
        local tractorEntries = #tractor.spec_AdvancedDamageSystem.maintenanceLog
        assertEqual(M.getInspectionZoneHost(boom), tractor, "mounted diagnosis uses the tractor")
        assertTrue(not M.isWorkshopVehicle(boom), "zone access never opens an independent workshop order")
        local plan = assert(M.getInspectionZoneScan(boom, zone, level))
        assertEqual(#plan.steps, 2, "both hydraulic cylinders and pins are in the boom scan")
        do
            local oldSeconds = ADS_Workshop.getRealSecondsPerWorkHour
            ADS_Workshop.getRealSecondsPerWorkHour = function() return 60 end
            local hour = {duration = 3600000}
            local config = ADS_Config.MAINTENANCE.PLAYER_WORKSHOP.INSPECTION_ZONES
            local function scan(quote)
                return assert(M.getInspectionZoneScan(boom, zone, level, quote or hour))
            end
            local tractorMs = 0
            for _, carrierZone in ipairs(M.getInspectionZones(tractor)) do
                tractorMs = tractorMs + M.getInspectionZoneScan(tractor, carrierZone.id, level, hour).duration
            end
            assertNear(tractorMs, 60000, 0.001, "the loader does not shorten the tractor's inspection")
            local mounted = scan()
            assertNear(mounted.duration, 24000, 0.001, "two loader components take two fifths of this tractor's time")
            assertNear(mounted.steps[2].finishMs, mounted.duration, 0.001, "the final reading ends the shorter scan")
            local pinState = spec.components[pins]
            spec.components[pins] = nil
            assertNear(scan().duration, mounted.duration / 2, 0.001, "one component takes half the time")
            spec.components[pins] = pinState
            assertEqual(scan({duration = 1000}).duration, config.MIN_SCAN_MS, "short scans retain the minimum")
            local referenceMs = 120000 / config.FRONT_LOADER_REFERENCE_COMPONENTS
            local components = tractor.spec_AdvancedDamageSystem.components
            tractor.spec_AdvancedDamageSystem.components = {}
            assertNear(scan().duration, referenceMs, 0.001, "a carrier without scannable components uses the reference")
            tractor.spec_AdvancedDamageSystem.components = components
            attachment.object = nil
            assertNear(scan().duration, referenceMs, 0.001, "a detached boom uses the reference tractor")
            assertNear(scan({duration = 4 * hour.duration}).duration, 4 * referenceMs, 0.001, "depth still scales time")
            attachment.object = boom
            ADS_Workshop.getRealSecondsPerWorkHour = oldSeconds
        end
        local motor = tractor.getIsMotorStarted
        tractor.getIsMotorStarted = function() return true end
        assertNil(M.applyInspectionZone(boom, zone, level), "the carrier must be stopped")
        tractor.getIsMotorStarted = motor
        boom.spec_attachable = {detachingInProgress = true}
        assertNil(M.applyInspectionZone(boom, zone, level), "a detaching boom cannot be scanned")
        boom.spec_attachable.detachingInProgress = false
        assertEqual(M.applyInspectionZone(boom, zone, level, 1), true, "partial scan stays open on this boom")
        assertTrue(M.getOpenZoneInspectionScope(boom, level)[plan.steps[1].componentId], "first reading saved")
        assertNil(M.getOpenZoneInspectionScope(replacement, level), "another boom has no partial scan")
        -- The client names the boom. The server independently checks the carrier.
        dofile("scripts/events/ADS_InspectionZoneEvent.lua")
        local oldUser, oldPlayers = g_currentMission.userManager, g_currentMission.connectionsToPlayer
        local oldFarm, oldWorkshop = g_farmManager.getFarmByUserId, ADS_PlayerWorkshop
        local oldPosition, oldDistance = getWorldTranslation, ADS_Utils.getDistanceToVehicleBounds
        local peer = {getIsServer = function() return false end}
        local held, distance, farmId = true, 10, 1
        g_currentMission.userManager = {getUserIdByConnection = function() return 1 end}
        g_currentMission.connectionsToPlayer = {[peer] = {rootNode = 7, getHeldHandTool = function() return held end}}
        g_farmManager.getFarmByUserId = function() return {farmId = farmId} end
        ADS_PlayerWorkshop = {getWorkZone = function() return 3 end, isImpactWrench = function(tool) return tool end}
        getWorldTranslation = function() return 0, 0, 0 end
        ADS_Utils.getDistanceToVehicleBounds = function(target)
            assertEqual(target, tractor, "mounted auto-inspection uses the tractor work zone")
            return distance
        end
        boom.getIsSynchronized = function() return true end
        local event = ADS_InspectionZoneEvent.new(boom, zone, level, 2)
        event:run(peer)
        distance, farmId = 1, 2
        event:run(peer)
        farmId, held = 1, false
        event:run(peer)
        assertEqual(#spec.maintenanceLog, 0, "distance, farm and wrench are checked on the server")
        held = true
        streamBuffer, streamCursor = {}, 1
        event:writeStream(1, peer)
        ADS_InspectionZoneEvent.emptyNew():readStream(1, peer)
        assertEqual(streamCursor, #streamBuffer + 1, "zone request stream stays symmetric")
        g_currentMission.userManager, g_currentMission.connectionsToPlayer = oldUser, oldPlayers
        g_farmManager.getFarmByUserId, ADS_PlayerWorkshop = oldFarm, oldWorkshop
        getWorldTranslation, ADS_Utils.getDistanceToVehicleBounds = oldPosition, oldDistance
        assertEqual(#spec.maintenanceLog, 1, "the boom records its own inspection")
        assertEqual(#tractor.spec_AdvancedDamageSystem.maintenanceLog, tractorEntries, "no tractor scan was completed")
        assertTrue(M.getLastInspectionReport(boom).items.components[pins] ~= nil, "report includes pins")
        attachment.object = nil
        assertEqual(M.getInspectionZoneHost(boom), boom, "detached boom has its own context")
        assertTrue(type(M.applyInspectionZone(boom, zone, level)) == "table", "detached scan completes")
        assertEqual(#spec.maintenanceLog, 2, "detachment retains previous diagnosis")
        attachment.object = original
    end

    -- A combine order diagnoses the attached header's consumables and
    -- components, then repairs them before finishing its combine operation.
    dofile("scripts/core/ADS_Headers.lua")
    local combine = makeVehicle({consumables = CLEAN_CONSUMABLES})
    local cutter = makeLoader("vehicleHeader")
    local cutterSpec = prepareLoader(cutter)
    cutterSpec.implementCapabilities = {header = {kind = "auger", gearOilLiters = 8, workComponentId = "headerKnife"}}
    cutterSpec.consumables = nil
    ADS_Consumables.initializeImplementState(cutter)
    local oil = ADS_Consumables.getConsumableState(cutter, "gearOil")
    oil.level, oil.quality = 0.6, 0.65
    cutter.getIsADSExcluded = function() return false end
    cutter.getAttacherVehicle = function() return combine end
    cutter.updateConditionLevel = combine.updateConditionLevel
    cutter.replaceFluid = ADS_Consumables.replaceFluid
    combine.spec_combine = {attachedCutters = {[cutter] = true}}
    cutterSpec.components = {
        headerKnife = {resource = 0.55, stress = 0.2, efficiency = 1, partType = AdvancedDamageSystem.PART_TYPES.OEM}
    }
    local getImplementComponents = ADS_Components.getApplicableComponents
    ADS_Components.getApplicableComponents = function(vehicle)
        if vehicle == cutter then return {ADS_Components.getComponentDefinition("headerKnife")} end
        return getImplementComponents(vehicle)
    end
    local headerFailure = "HEADER_KNIFE_FAILURE"
    cutter._breakdowns = {[headerFailure] = {componentId = "headerKnife", breakdownProgress = 0.55, isVisible = false}}
    cutterSpec.activeBreakdowns = cutter._breakdowns
    ADS_VehiclePerformance.ConditionRegistry[headerFailure] = {kind = "COMPONENT", componentId = "headerKnife"}

    local function testUndiagnosedHeader()
        local descriptor = {type = PROCEDURES.REPAIR_COMPONENT, targetId = "headerKnife", attachmentId = cutter.uniqueId}
        local hidden = cutter._breakdowns[headerFailure]
        cutter._breakdowns[headerFailure] = nil
        local healthy = M.quoteProcedure(combine, descriptor, workshop)
        assertEqual(healthy.reason, "componentAlreadyRepaired", "no confirmed repair target")
        cutter._breakdowns[headerFailure] = hidden
        for _, progress in ipairs({0.55, 1}) do
            hidden.breakdownProgress = progress
            local quote = M.quoteProcedure(combine, descriptor, workshop)
            assertEqual(quote.allowed, false, "hidden header failure cannot be ordered")
            assertEqual(quote.reason, healthy.reason, "refusal does not disclose hidden damage")
        end
        hidden.breakdownProgress = 0.55
        local state = cutterSpec.components.headerKnife
        state.stressBaseline, state.maintenanceStressBaseline = 0, 0
        state.totalStress, state.maintenanceStress = 0.4, 0.3
        assertTrue(ADS_Components.getComponentMaintenanceAssessment(cutter, "headerKnife").requiresRepair,
            "fixture has a physical maintenance deficit")
        assertEqual(M.quoteProcedure(combine, descriptor, workshop).allowed, false,
            "unreported maintenance stress cannot reveal the hidden fault")
        state.totalStress, state.maintenanceStress = nil, nil
        state.stressBaseline, state.maintenanceStressBaseline = nil, nil
        local balance = currentFarm.balance
        local accepted, reason = M.submitWorkOrder(combine, workshop, {inspectionDescriptor, descriptor},
            false, REPAIR.ALL, MAINTENANCE.NONE)
        assertEqual(accepted, false, "requesting a future diagnosis is not a diagnosis")
        assertEqual(reason, healthy.reason, "mixed order refuses the hidden repair")
        assertEqual(currentFarm.balance, balance, "rejected mixed order costs nothing")
        assertNil(M.getWorkOrder(combine), "no draft after refusal")
        assertEqual(hidden.isVisible, false, "refusal does not reveal the fault")
        local parent = cutter.getAttacherVehicle
        cutter.getAttacherVehicle = function() return nil end
        descriptor.attachmentId = nil
        assertEqual(M.quoteProcedure(cutter, descriptor, workshop).reason, healthy.reason,
            "detaching the header cannot bypass diagnosis")
        cutter.getAttacherVehicle = parent
    end
    testUndiagnosedHeader()

    local diagnostic, cutterOrder = M.submitWorkOrder(combine, workshop, {inspectionDescriptor},
        false, REPAIR.NONE, MAINTENANCE.NONE)
    assertTrue(diagnostic, "combined diagnostic starts (" .. tostring(cutterOrder) .. ")")
    assertEqual(cutterOrder.procedures[1].attachmentId, cutter.uniqueId, "diagnostic binds the attached cutter")
    M.processWorkOrder(combine, cutterOrder.procedures[1].duration)
    local cutterReport = M.getLastInspectionReport(cutter)
    assertTrue(cutter._breakdowns[headerFailure].isVisible, "combined diagnostic reveals the cutter fault")
    assertNear(cutterReport.items.consumables.gearOil.fields.level, 0.6, 0.001, "cutter report keeps its gear oil reading")
    assertNear(cutterReport.items.components.headerKnife.fields.resource, 0.55, 0.001, "cutter report keeps its knife reading")
    assertNil(M.getLastInspectionReport(combine).items.components.headerKnife,
        "the combine does not inherit cutter readings")

    local work = {
        {type = PROCEDURES.REPAIR_COMPONENT, targetId = "headerKnife", attachmentId = cutter.uniqueId},
        {type = PROCEDURES.REPLACE_FLUID, targetId = "gearOil", attachmentId = cutter.uniqueId},
        {type = PROCEDURES.REPLACE_FLUID, targetId = "motorOil"}
    }
    local started, sharedOrder = M.submitWorkOrder(combine, workshop, work, false)
    assertTrue(started, "combined repair and fluids start (" .. tostring(sharedOrder) .. ")")
    M.processWorkOrder(combine, sharedOrder.procedures[1].duration)
    assertNil(cutter._breakdowns[headerFailure], "combined repair clears the cutter fault")
    M.processWorkOrder(combine, sharedOrder.procedures[1].duration)
    assertTrue(oil.level >= 0.9, "combined replacement fills the cutter's own oil")
    assertEqual(sharedOrder.procedures[1].attachmentId, nil, "only combine work remains")
    assertTrue(M.getHeaderWorkOrder(cutter) == sharedOrder, "the running combine order still holds its serviced cutter")
    M.processWorkOrder(combine, sharedOrder.totalDuration)
    assertNil(M.getHeaderWorkOrder(cutter), "completion releases the cutter and combine")

    local function testHeaderRequests()
        local E = ADS_WorkOrderRequestEvent
        local function writeRequest(list, price, shop, followUp)
            streamBuffer, streamCursor = {}, 1
            E.new(combine, shop or workshop, list, false, followUp or 0, 0, price):writeStream(nil, nil)
        end
        -- Client-local IDs can differ from the synchronized identity.
        local serverId = cutter.uniqueId
        cutter.uniqueId, cutterSpec.serverUniqueId = "clientOnly", serverId
        local _, id = M.getWorkshopHeader(combine)
        assertEqual(id, serverId, "dialog uses server identity")
        local function job(kind, key)
            return {type = kind, targetId = key, attachmentId = id}
        end
        local jobs = {
            job(PROCEDURES.INSPECTION, ""),
            job(PROCEDURES.REPAIR_COMPONENT, "headerKnife"),
            job(PROCEDURES.REPLACE_COMPONENT, "headerKnife"),
            job(PROCEDURES.QUICK_FIX_COMPONENT, "headerKnife"),
            job(PROCEDURES.LUBRICATE, "implementJointLubrication"),
            job(PROCEDURES.LUBRICATE, "implementBearingLubrication"),
            job(PROCEDURES.LUBRICATE, "implementChainLubrication"),
            job(PROCEDURES.TIGHTEN_FASTENERS, "implementFasteners"),
            job(PROCEDURES.TOP_UP_FLUID, "gearOil"),
            job(PROCEDURES.REPLACE_FLUID, "gearOil"),
            job(PROCEDURES.TOP_UP_FLUID, "hydraulicOil"),
            job(PROCEDURES.REPLACE_FLUID, "hydraulicOil"),
            job(PROCEDURES.REPLACE_CONSUMABLE, "hydraulicOilFilter"),
            {type = PROCEDURES.REPLACE_FLUID, targetId = "hydraulicOil"},
            {type = PROCEDURES.ADDITIONAL_WORK, targetId = "custom@operation"}
        }
        writeRequest(jobs)
        local decoded = E.emptyNew()
        decoded:readStream(nil, nil)
        assertEqual(streamCursor, #streamBuffer + 1, "request consumed all fields")
        for index, expected in ipairs(jobs) do
            local actual = decoded.descriptors[index]
            local label = expected.type .. "/" .. expected.targetId
            assertEqual(actual.type, expected.type, label .. " action")
            assertEqual(actual.targetId, expected.targetId, label .. " target")
            assertEqual(actual.attachmentId, expected.attachmentId, label .. " attachment")
        end

        cutter.uniqueId, cutterSpec.serverUniqueId = serverId, nil

        -- Exercise the real network event, including permissions, billing and execution.
        local oldUser, oldFarm = g_currentMission.userManager, g_farmManager.getFarmByUserId
        g_currentMission.userManager = {getUserIdByConnection = function(_, peer) return peer.userId end}
        g_farmManager.getFarmByUserId = function(_, userId) return {farmId = userId} end
        combine.submitWorkOrder = M.submitWorkOrder
        combine.getIsSynchronized = function() return true end
        local function receive(reason, farm)
            local balance = currentFarm.balance
            local result
            local peer = {userId = farm or 1, getIsServer = function() return false end,
                sendEvent = function(_, event) result = event end}
            local incoming = E.emptyNew()
            incoming.run = runRequest
            incoming:readStream(nil, peer)
            assertEqual(result.errorCode, reason or "", "server result")
            assertEqual(result.success, reason == nil, "server acceptance")
            local order = M.getVehicleSpec(combine).workOrder
            if reason then
                assertEqual(currentFarm.balance, balance, "rejected request never charges")
            else
                assertNear(balance - currentFarm.balance, order.totalPrice, 0.001, "one charge for the order")
            end
            return order
        end
        local function total(list, shop)
            local quotes = {}
            local ctx = ADS_Workshop.getContext(shop or workshop, combine)
            for i, descriptor in ipairs(list) do
                quotes[i] = M.quoteProcedure(combine, descriptor, ctx)
                assertTrue(quotes[i].allowed, "local quote " .. tostring(quotes[i].reason))
            end
            return M.calculateOrderTotals(combine, ctx, quotes, {ids = {}}).totalPrice
        end
        -- A new, hidden failure after service is not covered by the old finding.
        local knifeRepair = job(PROCEDURES.REPAIR_COMPONENT, "headerKnife")
        writeRequest({knifeRepair})
        assertNil(receive("componentAlreadyRepaired"), "healthy cutter has no target")
        local blade = {componentId = "headerKnife", breakdownProgress = 0.55, isVisible = false}
        cutter._breakdowns[headerFailure] = blade
        writeRequest({knifeRepair}, nil, nil, REPAIR.ALL)
        assertNil(receive("componentAlreadyRepaired"), "remote repair rejected before charging")
        assertEqual(blade.isVisible, false, "no diagnostic side effect on rejection")
        local diagnosticJob = job(PROCEDURES.INSPECTION, "")
        diagnosticJob.inspectionLevel = inspectionDescriptor.inspectionLevel
        writeRequest({diagnosticJob}, nil, nil, REPAIR.CRITICAL)
        local automatic = receive()
        M.processWorkOrder(combine, automatic.procedures[1].duration)
        assertTrue(blade.isVisible, "completed diagnosis reveals the new fault")
        assertEqual(automatic.procedures[1].type, PROCEDURES.REPAIR_COMPONENT, "automatic repair after diagnosis")
        assertEqual(automatic.procedures[1].attachmentId, id, "automatic repair targets the cutter")
        M.processWorkOrder(combine, automatic.procedures[1].duration)
        assertNil(cutter._breakdowns[headerFailure], "automatic repair resolves the diagnosed fault")
        local replacement = job(PROCEDURES.REPLACE_COMPONENT, "headerKnife")
        replacement.partType = AdvancedDamageSystem.PART_TYPES.OEM
        assertTrue(M.quoteProcedure(combine, replacement, workshop).allowed,
            "a known resource reading still permits preventive replacement without a fault")

        -- Both machines have a tank with the same key.
        local oldHydraulic = ADS_Hydraulic
        ADS_Hydraulic = {hasSeparateCircuit = function(v) return v == combine end}
        local carrierOil = {level = 0.35, quality = 0.4, tier = "ORIGINAL"}
        local spec = M.getVehicleSpec(combine)
        spec.consumables.hydraulicOil = carrierOil
        local profile = cutterSpec.implementCapabilities.header
        profile.hydraulicOilLiters = 12
        ADS_Consumables.initializeImplementState(cutter)
        local headerOil = ADS_Consumables.getConsumableState(cutter, "hydraulicOil")
        headerOil.level, headerOil.quality = 0.45, 0.55
        local change = job(PROCEDURES.REPLACE_FLUID, "hydraulicOil")
        local both = {change, {type = PROCEDURES.REPLACE_FLUID, targetId = "hydraulicOil"}}
        combine.replaceFluid = ADS_Consumables.replaceFluid
        local price = total(both)
        local wrong = job(PROCEDURES.REPLACE_FLUID, "implementBearingLubrication")
        assertEqual(M.quoteProcedure(combine, wrong, workshop).allowed, false, "grease is not a fluid replacement")
        writeRequest({wrong})
        receive("componentNotFound")
        writeRequest({{type = PROCEDURES.INSPECTION, attachmentId = "",
            inspectionLevel = inspectionDescriptor.inspectionLevel}})
        receive("actionNotFound")
        writeRequest({job(PROCEDURES.REPLACE_CONSUMABLE, "hydraulicOilFilter")})
        receive("componentNotFound")

        writeRequest({change})
        receive("permissionDenied", 2)
        writeRequest({change})
        local owner = cutter.getOwnerFarmId
        cutter.getOwnerFarmId = function() return 2 end
        receive("componentNotFound")
        cutter.getOwnerFarmId = owner
        writeRequest({change})
        cutter.spec_attachable = {detachingInProgress = true}
        receive("componentNotFound")
        cutter.spec_attachable = nil
        writeRequest(both, price)
        local other = makeLoader("otherHeader")
        other.spec_AdvancedDamageSystemImplement.implementCapabilities = {header = profile}
        other.getAttacherVehicle = cutter.getAttacherVehicle
        combine.spec_combine.attachedCutters = {[other] = true}
        receive("componentNotFound")
        combine.spec_combine.attachedCutters = {[cutter] = true}
        writeRequest(both, price + 10)
        receive("priceChanged")
        writeRequest({change, change})
        receive("duplicateProcedure")
        assertNil(spec.workOrder, "no draft retained on rejection")
        assertEqual(headerOil.level, 0.45, "rejection leaves header oil alone")
        assertEqual(carrierOil.level, 0.35, "rejection leaves combine oil alone")
        writeRequest(both, price)
        local order = receive()
        assertEqual(order.procedures[1].attachmentId, id, "header tank first")
        assertNil(order.procedures[2].attachmentId, "combine tank second")
        writeRequest(both, price)
        assertEqual(receive("vehicleAlreadyServiced"), order, "second request keeps current job")
        M.processWorkOrder(combine, order.procedures[1].duration)
        assertTrue(headerOil.level >= 0.9, "first operation serviced the header")
        assertEqual(carrierOil.level, 0.35, "first operation did not touch combine tank")
        M.processWorkOrder(combine, order.totalDuration)
        assertNil(M.getHeaderWorkOrder(cutter), "header released after order")
        assertTrue(carrierOil.level >= 0.9, "second operation serviced the combine")

        -- Reuse the same remote client and header ID behind a mounted Combine.
        local receiver = {
            spec_combine = combine.spec_combine, spec_attachable = {}, spec_AdvancedDamageSystemImplement = {},
            getAttacherVehicle = function() return combine end, getOwnerFarmId = function(self) return self.farm end,
            farm = 1, getIsADSExcluded = function() return true end
        }
        local oldMotor, oldJoints, oldParent = combine.spec_motorized, combine.spec_attacherJoints, cutter.getAttacherVehicle
        combine.spec_combine, combine.spec_motorized = nil, {}
        combine.spec_attacherJoints = {attachedImplements = {{object = receiver}}}
        cutter.getAttacherVehicle = function() return receiver end
        headerOil.level, headerOil.quality = 0.45, 0.55
        writeRequest({change})
        receiver.farm = 2
        receive("componentNotFound")
        receiver.farm = 1
        writeRequest({change})
        receiver.spec_attachable.detachingInProgress = true
        receive("componentNotFound")
        receiver.spec_attachable.detachingInProgress = false
        writeRequest({change}, total({change}))
        local mountedOrder = receive()
        assertEqual(M.getHeaderWorkOrder(receiver), mountedOrder, "carrier order holds the intermediate hitch")
        assertEqual(M.getHeaderWorkOrder(cutter), mountedOrder, "carrier order holds the cutter")
        assertEqual(mountedOrder.procedures[1].attachmentId, id, "remote service retains cutter identity")
        M.processWorkOrder(combine, mountedOrder.totalDuration)
        assertTrue(headerOil.level >= 0.9, "tractor order reaches mounted header")
        assertNil(M.getHeaderWorkOrder(receiver), "completion releases intermediate hitch")
        combine.spec_combine, combine.spec_motorized, combine.spec_attacherJoints = receiver.spec_combine, oldMotor, oldJoints
        cutter.getAttacherVehicle = oldParent
        spec.consumables.hydraulicOil = nil
        ADS_Hydraulic = oldHydraulic

        -- A mobile quick fix must affect the cutter's own breakdown and history.
        local oldServer = g_currentMission.getIsServer
        cutter._breakdowns[headerFailure] = {componentId = "headerKnife", breakdownProgress = 0.55, isVisible = true}

        dofile("scripts/core/workshop/ADS_WorkshopState.lua")
        local oldListener = addModEventListener
        addModEventListener = function() end
        dofile("scripts/core/workshop/ADS_MobileWorkshop.lua")
        addModEventListener = oldListener
        local quick = {job(PROCEDURES.QUICK_FIX_COMPONENT, "headerKnife")}
        local mobile = AdvancedDamageSystem.WORKSHOP.MOBILE
        combine.uniqueId = "combine"
        g_currentMission.getIsServer = function() return true end
        cutter.setBreakdownProgress = function(self, key, progress) self._breakdowns[key].breakdownProgress = progress end
        local fault = cutter._breakdowns[headerFailure]
        fault.isVisible = false
        for _, progress in ipairs({0.55, 1}) do
            fault.breakdownProgress = progress
            writeRequest(quick, nil, mobile)
            assertNil(receive("quickFixNoFault"), "no mobile order or call-out charge for an unknown fault")
            assertEqual(fault.breakdownProgress, progress, "denied quick fix preserves damage")
        end
        fault.isVisible, fault.breakdownProgress = true, 0.55
        local secondFault = {componentId = "headerKnife", breakdownProgress = 0.35, isVisible = false}
        ADS_VehiclePerformance.ConditionRegistry.otherKnifeFault = ADS_VehiclePerformance.ConditionRegistry[headerFailure]
        cutter._breakdowns.otherKnifeFault = secondFault
        writeRequest(quick, total(quick, mobile), mobile)
        receive()
        assertTrue(M.forceFinishService(combine), "complete mobile order")
        assertTrue(cutter._breakdowns[headerFailure].breakdownProgress < 0.55, "quick fix reaches header")
        assertEqual(M.quoteProcedure(combine, quick[1], mobile).allowed, false, "header quick fix already used")
        assertEqual(secondFault.breakdownProgress, 0.35, "quick fix does not touch an unknown fault on the same part")
        writeRequest(quick, nil, mobile)
        assertNil(receive("quickFixAlreadyApplied"), "a hidden fault does not unlock another visit")
        secondFault.isVisible = true
        assertTrue(M.quoteProcedure(combine, quick[1], mobile).allowed, "newly visible fault retains its quick fix")
        ADS_VehiclePerformance.ConditionRegistry.otherKnifeFault = nil
        g_currentMission.getIsServer = oldServer
        g_currentMission.userManager, g_farmManager.getFarmByUserId = oldUser, oldFarm
    end
    testHeaderRequests()
    ADS_VehiclePerformance.ConditionRegistry[headerFailure] = nil
    ADS_Headers = nil

    ADS_Components.getApplicableComponents = getApplicableComponents
    ADS_VehiclePerformance.ConditionRegistry[failure] = nil
    AdvancedDamageSystemImplement = oldImplementSpecialization
    ADS_ImplementState, AttacherJoints = oldImplementState, oldJoints
end

-- ==========================================================
--              INSPECTION DIALOG OPTION STATES
-- ==========================================================

-- MultiTextOption states are one-based while the follow-up levels start at
-- zero: the dialog has to translate at the boundary, and both follow-up
-- options must default to "no".
g_currentModDirectory = ""
g_i18n = {
    getText = function(_, key) return key end,
    formatMoney = function(_, value) return tostring(value) end
}
MessageDialog = {
    new = function(_, customMt)
        return setmetatable({}, customMt)
    end,
    close = function()
    end
}

dofile("gui/dialogs/workshop/ADS_WorkOrderConfirmationDialog.lua")
dofile("gui/dialogs/workshop/ADS_InspectionSetupDialog.lua")

local pendingConfirmation
ADS_WorkOrderConfirmationDialog.show = function(options)
    pendingConfirmation = options
end

local defaultDialog = ADS_InspectionSetupDialog.new()
assertEqual(defaultDialog.repairFollowupState, 1, "auto repair defaults to no")
assertEqual(defaultDialog.maintenanceFollowupState, 1, "auto maintenance defaults to no")

local function captureSubmittedOptions(repairState, maintenanceState)
    local captured = nil
    local dialog = ADS_InspectionSetupDialog.new()
    dialog.vehicle = makeVehicle()
    function dialog.vehicle:submitWorkOrder(workshopType, descriptors,
        resetServiceInterval, repairLevel, maintenanceLevel, expectedTotalPrice,
        orderOptions)
        captured = {
            workshopType = workshopType,
            descriptors = descriptors,
            resetServiceInterval = resetServiceInterval,
            repairLevel = repairLevel,
            maintenanceLevel = maintenanceLevel,
            expectedTotalPrice = expectedTotalPrice,
            orderOptions = orderOptions
        }
        return true, {}
    end
    dialog.workshopType = AdvancedDamageSystem.WORKSHOP.DEALER
    dialog.inspectionType = "standard"
    dialog.repairFollowupState = repairState
    dialog.maintenanceFollowupState = maintenanceState
    g_server = {}
    g_currentMission.getFarmId = function() return 1 end
    pendingConfirmation = nil
    dialog:onClickStart()
    assertNil(captured, "the inspection waits for confirmation")
    assertTrue(pendingConfirmation ~= nil, "the inspection opens the shared confirmation")
    assertEqual(pendingConfirmation.mode, "start", "the confirmation starts a work order")
    assertTrue(#pendingConfirmation.procedures > 0, "the confirmation presents the inspection")
    assertTrue(pendingConfirmation.callback(false, {}), "confirmation submits the inspection")
    assertTrue(captured.expectedTotalPrice > 0, "the request includes the confirmed price")
    assertEqual(#captured.orderOptions, 0, "the request keeps the selected order options")
    g_server = nil
    return captured
end

local noneOptions = captureSubmittedOptions(1, 1)
assertEqual(noneOptions.repairLevel, REPAIR.NONE,
    "the no repair option submits no repair work")
assertEqual(noneOptions.maintenanceLevel, MAINTENANCE.NONE,
    "the no maintenance option submits no maintenance work")
assertEqual(noneOptions.descriptors[1].type, PROCEDURES.INSPECTION,
    "the dialog always submits the inspection")

local criticalOptions = captureSubmittedOptions(2, 2)
assertEqual(criticalOptions.repairLevel, REPAIR.CRITICAL,
    "the critical repair option submits critical work")
assertEqual(criticalOptions.maintenanceLevel, MAINTENANCE.BASIC,
    "the basic maintenance option submits the basic package")

local allOptions = captureSubmittedOptions(3, 4)
assertEqual(allOptions.repairLevel, REPAIR.ALL,
    "the all repair option submits every recommendation")
assertEqual(allOptions.maintenanceLevel, MAINTENANCE.FULL,
    "the full maintenance option submits the full package")

-- Extensions can remove their procedure types, while the built-in ids stay
-- protected for existing work orders and the standard workshop UI.
local procedureRevision = ADS_Workshop.getRevision()
ADS_Maintenance.registerProcedureType("smokeExternalProcedure", {priority = 99})
assertEqual(ADS_Maintenance.getProcedureTypeHandler("smokeExternalProcedure").priority, 99,
    "external procedure type registered")
assertEqual(ADS_Workshop.getRevision(), procedureRevision + 1,
    "external procedure registration revises quotes")
assertEqual(ADS_Maintenance.unregisterProcedureType("smokeExternalProcedure"), true,
    "external procedure type removed")
assertEqual(ADS_Workshop.getRevision(), procedureRevision + 2,
    "external procedure removal revises quotes")
assertNil(ADS_Maintenance.getProcedureTypeHandler("smokeExternalProcedure"),
    "removed external procedure type is absent")
assertNil(ADS_Maintenance.PROCEDURE_PRIORITY.smokeExternalProcedure,
    "removed external procedure priority is absent")
local removedBuiltIn, builtInReason = ADS_Maintenance.unregisterProcedureType(PROCEDURES.INSPECTION)
assertEqual(removedBuiltIn, false, "built-in procedure type remains protected")
assertEqual(builtInReason, "builtInProcedureType", "built-in removal reports its reason")

-- Supported tillage implements record procedure receipts and completion
-- settlements through the same workshop lifecycle.
do
    dofile("scripts/core/ADS_ImplementState.lua")
    local savedImplModule = AdvancedDamageSystemImplement
    AdvancedDamageSystemImplement = AdvancedDamageSystemImplement or {
        flushInactiveSimulation = function() end
    }
    if AdvancedDamageSystemImplement.flushInactiveSimulation == nil then
        AdvancedDamageSystemImplement.flushInactiveSimulation = function() end
    end

    local implement = makeVehicle({
        components = {
            plowShares = {
                installed = true,
                resource = 0.5,
                stress = 0.1,
                efficiency = 0.85,
                partType = AdvancedDamageSystem.PART_TYPES.OEM
            }
        },
        consumables = {}
    })
    local implSpec = implement.spec_AdvancedDamageSystem
    implement.spec_AdvancedDamageSystem = nil
    implement.spec_AdvancedDamageSystemImplement = implSpec
    implSpec.implementCapabilities = {
        tillageProfile = ADS_ImplementState.TILLAGE_PROFILES.PLOW
    }
    implement.getIsADSExcluded = function() return false end
    implement.getLastSpeed = function() return 0 end
    implement.getRootVehicle = function(self) return self end

    currentFarm = makeFarm(1000000)
    local implBalanceBefore = currentFarm.balance
    local implStarted, implOrder = M.submitWorkOrder(
        implement,
        AdvancedDamageSystem.WORKSHOP.DEALER,
        {inspectionDescriptor},
        false,
        REPAIR.NONE,
        MAINTENANCE.NONE
    )
    assertTrue(implStarted, "implement inspection work order starts")
    local implPaid = implOrder.paidAmount
    assertNear(implBalanceBefore - currentFarm.balance, implPaid, 0.001,
        "implement inspection charges farm on start")

    local implProcReceipt, implProcCursor
    local function captureImplReceipt(_, observedVehicle)
        if observedVehicle ~= implement then return end
        local receipts
        receipts, implProcCursor = M.getWorkshopReceipts(observedVehicle, 0)
        implProcReceipt = receipts[1]
    end
    ADS_Workshop.addListener(ADS_Workshop.EVENTS.PROCEDURE_COMPLETED, captureImplReceipt)
    M.processWorkOrder(implement, implOrder.procedures[1].duration)
    ADS_Workshop.removeListener(ADS_Workshop.EVENTS.PROCEDURE_COMPLETED, captureImplReceipt)

    assertTrue(implProcReceipt ~= nil, "implement procedure receipt is available in PROCEDURE_COMPLETED")
    assertEqual(implProcReceipt.kind, "procedure", "implement procedure receipt kind")
    assertEqual(implProcReceipt.sequence, 1, "implement procedure gets sequence 1")
    assertEqual(implProcCursor, 1, "implement cursor advances on procedure completion")
    assertEqual(implProcReceipt.workOrderId, implOrder.id, "implement procedure receipt links work order")
    assertEqual(implProcReceipt.payerFarmId, implement:getOwnerFarmId(), "implement procedure payer recorded")
    assertNear(implProcReceipt.cashAmount, implPaid, 0.001, "implement procedure cash matches prepayment")
    assertEqual(implProcReceipt.stockCost, 0, "implement inspection consumes no stock")
    assertTrue(implProcReceipt.inspection ~= nil and implProcReceipt.inspection.level ~= nil,
        "implement procedure receipt captures inspection snapshot")

    local allImplReceipts, latestImplCursor = M.getWorkshopReceipts(implement, 0)
    assertEqual(#allImplReceipts, 2, "implement records procedure and final settlement")
    assertEqual(latestImplCursor, 2, "implement settlement advances cursor to 2")
    assertEqual(allImplReceipts[1].sequence, 1, "first implement receipt is procedure")
    assertEqual(allImplReceipts[2].kind, "settlement", "second implement receipt is settlement")
    assertEqual(allImplReceipts[2].sequence, 2, "settlement gets sequence 2")
    assertEqual(allImplReceipts[2].status, M.WORK_ORDER_STATUS.COMPLETED, "implement settlement status is completed")
    assertEqual(allImplReceipts[2].payerFarmId, implement:getOwnerFarmId(), "implement settlement payer recorded")
    assertNear(allImplReceipts[2].netCashAmount, implPaid, 0.001, "implement settlement retains net cash")
    assertEqual(allImplReceipts[2].refundAmount, 0, "completed implement order has zero refund")

    local incrementalImpl, incCursor = M.getWorkshopReceipts(implement, 1)
    assertEqual(#incrementalImpl, 1, "incremental cursor returns only new settlement")
    assertEqual(incrementalImpl[1].sequence, 2, "incremental record is settlement")
    assertEqual(incCursor, 2, "incremental query returns latest cursor")

    -- Step 8: Inspection minimum prices ($8 / $20 / $100), unclamped repair hours, and disabled service packages on implements.
    assertEqual(M.supportsServicePackages(makeVehicle({})), true, "motorized vehicles support service packages")
    assertEqual(M.supportsServicePackages(implement), false, "implements disable service packages")

    implement.price = 12000
    implement.getPrice = function() return 12000 end
    local visualQ = M.quoteProcedure(implement, {
        type = PROCEDURES.INSPECTION,
        inspectionLevel = M.INSPECTION_LEVELS.BREAKDOWNS
    }, AdvancedDamageSystem.WORKSHOP.DEALER)
    local standardQ = M.quoteProcedure(implement, {
        type = PROCEDURES.INSPECTION,
        inspectionLevel = M.INSPECTION_LEVELS.CONSUMABLES
    }, AdvancedDamageSystem.WORKSHOP.DEALER)
    local completeQ = M.quoteProcedure(implement, {
        type = PROCEDURES.INSPECTION,
        inspectionLevel = M.INSPECTION_LEVELS.COMPONENTS
    }, AdvancedDamageSystem.WORKSHOP.DEALER)
    assertEqual(visualQ.price, 8, "cheap implement visual inspection respects $8 floor")
    assertEqual(standardQ.price, 20, "cheap implement standard inspection respects $20 floor")
    assertEqual(completeQ.price, 100, "cheap implement complete inspection respects $100 floor")

    local bigTractor = makeVehicle({})
    bigTractor.getPrice = function() return 200000 end
    assertEqual(M.quoteProcedure(bigTractor, {
        type = PROCEDURES.INSPECTION,
        inspectionLevel = M.INSPECTION_LEVELS.BREAKDOWNS
    }, AdvancedDamageSystem.WORKSHOP.DEALER).price, 20, "$200k tractor visual inspection stays $20")
    assertEqual(M.quoteProcedure(bigTractor, {
        type = PROCEDURES.INSPECTION,
        inspectionLevel = M.INSPECTION_LEVELS.CONSUMABLES
    }, AdvancedDamageSystem.WORKSHOP.DEALER).price, 200, "$200k tractor standard inspection stays $200")
    assertEqual(M.quoteProcedure(bigTractor, {
        type = PROCEDURES.INSPECTION,
        inspectionLevel = M.INSPECTION_LEVELS.COMPONENTS
    }, AdvancedDamageSystem.WORKSHOP.DEALER).price, 800, "$200k tractor complete inspection stays $800")

    implement.spec_AdvancedDamageSystemImplement.components.implementHydraulicHoses = {
        installed = true, resource = 0.8, stress = 0.1, efficiency = 1.0, partType = AdvancedDamageSystem.PART_TYPES.OEM
    }
    implement.spec_AdvancedDamageSystemImplement.activeBreakdowns = {
        IMPLEMENT_HYDRAULIC_HOSES_FAILURE = {
            breakdownProgress = 0.5, isVisible = true, componentId = "implementHydraulicHoses"
        }
    }
    local hoseRepairQ = M.quoteProcedure(implement, {
        type = PROCEDURES.REPAIR_COMPONENT,
        targetId = "implementHydraulicHoses"
    }, AdvancedDamageSystem.WORKSHOP.DEALER)
    assertNear(hoseRepairQ.laborHours, 0.6, 0.001, "unclamped hose repair quote keeps 0.6 laborHours")

    local implFollowUp = M.getInspectionFollowUpQuotes(
        implement,
        REPAIR.NONE,
        MAINTENANCE.MAX,
        AdvancedDamageSystem.WORKSHOP.DEALER,
        M.INSPECTION_LEVELS.COMPONENTS
    )
    assertEqual(#implFollowUp, 0, "implements return zero follow-up service package quotes")

    implement.spec_AdvancedDamageSystemImplement.workOrder = nil
    local okPkgOrder, pkgOrder = M.submitWorkOrder(
        implement,
        AdvancedDamageSystem.WORKSHOP.DEALER,
        {inspectionDescriptor},
        false,
        REPAIR.NONE,
        MAINTENANCE.MAX
    )
    assertTrue(okPkgOrder, "implement inspection order submits safely even if maintenance arg passed")
    assertEqual(pkgOrder.followUpMaintenance, MAINTENANCE.NONE,
        "implement workOrder clamps followUpMaintenance to NONE")

    -- An automatic repair chosen for an implement runs after its inspection.
    local hoseFault = "IMPLEMENT_HYDRAULIC_HOSES_FAILURE"
    assertTrue(M.cancelWorkOrder(implement), "previous implement order is cancelled")
    implSpec.workOrder = nil
    local savedApplicable = ADS_Components.getApplicableComponents
    ADS_Components.getApplicableComponents = function()
        return {ADS_Components.getComponentDefinition("implementHydraulicHoses")}
    end
    ADS_VehiclePerformance.ConditionRegistry[hoseFault] = {kind = "COMPONENT", componentId = "implementHydraulicHoses"}
    implement._breakdowns = implSpec.activeBreakdowns
    implement._breakdowns[hoseFault].isVisible = false
    implement.removeBreakdown = function(self, ...)
        for _, id in ipairs({...}) do self._breakdowns[id] = nil end
    end
    implement.repairADSComponent = ADS_Components.repairComponent
    local repairStarted, repairOrder = M.submitWorkOrder(
        implement,
        AdvancedDamageSystem.WORKSHOP.DEALER,
        {inspectionDescriptor},
        false,
        REPAIR.CRITICAL,
        MAINTENANCE.NONE
    )
    assertTrue(repairStarted, "implement inspection with automatic repair starts")
    assertEqual(repairOrder.followUpRepair, REPAIR.CRITICAL, "implement order keeps the automatic repair")
    local inspectionPaid = repairOrder.paidAmount
    M.processWorkOrder(implement, repairOrder.procedures[1].duration)
    local hoseRepair
    for _, procedure in ipairs(repairOrder.procedures) do
        if procedure.targetId == "implementHydraulicHoses" then hoseRepair = procedure end
    end
    assertTrue(hoseRepair ~= nil, "implement inspection plans the hose repair")
    assertEqual(hoseRepair.type, PROCEDURES.REPAIR_COMPONENT, "the implement fault is repaired")
    assertTrue(repairOrder.paidAmount > inspectionPaid, "the implement repair is charged")
    M.processWorkOrder(implement, 1000 * 3600000)
    assertEqual(repairOrder.status, M.WORK_ORDER_STATUS.COMPLETED, "implement repair order completes")
    assertNil(implSpec.activeBreakdowns[hoseFault], "automatic repair removes the implement fault")
    ADS_VehiclePerformance.ConditionRegistry[hoseFault] = nil
    ADS_Components.getApplicableComponents = savedApplicable

    -- Implement discount: half the motorized price and half its upper limit.
    local function inspectionPrices(target, price)
        target.getPrice = function() return price end
        local prices = {}
        for index, level in ipairs({M.INSPECTION_LEVELS.BREAKDOWNS,
            M.INSPECTION_LEVELS.CONSUMABLES, M.INSPECTION_LEVELS.COMPONENTS}) do
            prices[index] = M.quoteProcedure(target, {
                type = PROCEDURES.INSPECTION, inspectionLevel = level
            }, AdvancedDamageSystem.WORKSHOP.DEALER).price
        end
        return table.concat(prices, "/")
    end
    assertEqual(inspectionPrices(bigTractor, 200000), "20/200/800", "motorized inspection prices")
    assertEqual(inspectionPrices(implement, 200000), "10/100/400", "implement inspection prices")
    assertEqual(inspectionPrices(bigTractor, 2000000), "100/400/1600", "motorized upper limits")
    assertEqual(inspectionPrices(implement, 2000000), "50/200/800", "implement upper limits")
    assertEqual(inspectionPrices(implement, 1000), "8/20/100", "implement lower limits")

    AdvancedDamageSystemImplement = savedImplModule
end

-- Exercise real staff work orders with a shelf holding just enough grease
-- for the boom. The carrier and loader have different mass and service rates.
do
    dofile("scripts/core/ADS_ImplementState.lua")
    dofile("scripts/core/workshop/ADS_PlayerWorkshop.lua")
    local P = ADS_PlayerWorkshop
    AdvancedDamageSystemImplement = {flushInactiveSimulation = function() end}
    ADS_OwnWorkshop = {needsPhysicalParts = function() return true end, isStaffType = function() return true end}
    ToolType = {UNDEFINED = 0}
    AttacherJoints = {JOINTTYPE_ATTACHABLEFRONTLOADER = 5}
    g_currentMission.environment.dayTime = 12 * 3600000
    currentFarm = makeFarm(1000000)
    local carrier, loader = makeVehicle(), makeVehicle()
    carrier.uniqueId = "stockCarrier"
    carrier.spec_AdvancedDamageSystem.maintainability = 1.25
    loader.spec_AdvancedDamageSystem = nil
    loader.spec_AdvancedDamageSystemImplement = {
        implementCapabilities = {isTractorFrontLoader = true}, maintainability = 0.8, reliability = 1
    }
    loader.uniqueId = "stockLoader"
    loader.lubricateADSPoint = ADS_Consumables.lubricatePoint
    ADS_Consumables.initializeImplementState(loader)
    M.initializeState(loader)
    local joint = {object = loader, jointDescIndex = 1}
    carrier.spec_attacherJoints = {attacherJoints = {{jointType = 5}}, attachedImplements = {joint}}
    function loader:getAttacherVehicle() if joint.object == self then return carrier end end
    ADS_VehicleProfile = ADS_VehicleProfile or {}
    ADS_VehicleProfile.getOwnMassTons = function(subject) return subject == loader and 0.8 or 12 end

    local key = "implementJointLubrication"
    local descriptor = {type = PROCEDURES.LUBRICATE, targetId = key, consumableQuality = "PREMIUM"}
    local mounted = {type = descriptor.type, targetId = key, consumableQuality = "PREMIUM", attachmentId = loader.uniqueId}
    local amount = ADS_Consumables.getLubricationPointGrams(loader, key)
    local workshop = AdvancedDamageSystem.WORKSHOP.DEALER
    local mountedQuote = M.calculateConsumableProcedure(carrier, descriptor.type, key, "PREMIUM", workshop)
    local detachedQuote = M.calculateConsumableProcedure(loader, descriptor.type, key, "PREMIUM", workshop)
    assertNear(mountedQuote.materialPrice, amount * M.getGreasePricePerGram("PREMIUM"), 0.001,
        "mounted quote buys the loader's grease volume")
    assertNear(detachedQuote.baseLaborHours, 0.25, 0.001, "detached loader uses the boom labor norm")
    assertNear(mountedQuote.duration, detachedQuote.duration, 0.001, "both quotes use the same loader maintainability")
    assertNear(mountedQuote.totalPrice, detachedQuote.totalPrice, 0.001, "same grease and labor in the same workshop")
    assertNear(P.getStockNeed(carrier, mounted).amount, amount, 0.001, "stock uses the same mounted loader volume")
    assertNear(P.getStockNeed(loader, descriptor).amount, amount, 0.001, "standalone stock uses the same volume")

    local box = {level = amount}
    function box:getOwnerFarmId() return 1 end
    function box:getFillUnitFillLevel() return self.level end
    function box:addFillUnitFillLevel(_, _, delta) self.level = self.level + delta end
    function P.scanParts()
        return {parts = {}, boxes = {}, stock = {{object = box, kind = P.STOCK_KINDS.GREASE,
            key = "grease", tier = "PREMIUM", amount = box.level, fillUnitIndex = 1, fillTypeIndex = 1}}}
    end
    local stockDebits = 0
    ADS_ServiceMaterial = {consumeCost = function(_, grams) stockDebits = stockDebits + 1; return grams end}
    local state = ADS_Consumables.getConsumableState(loader, key)
    state.level = 0.4
    local started, order = M.submitWorkOrder(carrier, workshop, {mounted}, false)
    assertTrue(started, "mounted order can start with one loader-sized dose in storage (" .. tostring(order) .. ")")
    M.processWorkOrder(carrier, order.totalDuration / 2)
    assertTrue(order.procedures[1].remainingTime < order.totalDuration, "mounted lubrication has started")
    assertNear(box.level, amount, 0.001, "starting lubrication does not draw from stock")
    assertTrue(M.cancelWorkOrder(carrier), "cancel the half-complete order")
    assertNear(box.level, amount, 0.001, "cancelled mounted order leaves the grease in storage")

    started, order = M.submitWorkOrder(carrier, workshop, {mounted}, false)
    assertTrue(started, "retry accepts the same dose")
    M.processWorkOrder(carrier, order.totalDuration / 2)
    order = M.deserializeWorkOrder(M.serializeWorkOrder(order))
    carrier.spec_AdvancedDamageSystem.workOrder = order
    assertNil(order.procedures[1].stockCost, "save and load keep incomplete grease unspent")
    box.level = 0
    assertTrue(not M.forceFinishService(carrier), "missing grease prevents completion even if time is skipped")
    assertEqual(order.status, M.WORK_ORDER_STATUS.RUNNING, "lack of stock keeps the order pending")
    assertNear(state.level, 0.4, 0.001, "an empty shelf does not fill the grease point")
    box.level = amount
    assertTrue(M.forceFinishService(carrier), "restocked grease completes the reloaded order")
    assertNear(box.level, 0, 0.001, "successful lubrication consumes one dose")
    assertNear(state.level, 1, 0.001, "successful lubrication fills the mounted loader")
    assertEqual(stockDebits, 1, "a completed step charges stock once across cancellation and reload")

    joint.object = nil
    assertNil(P.getStockNeed(carrier, mounted), "the removed loader's need is never sized on the tractor")
    state.level, box.level = 0.4, amount
    local applyGrease = loader.lubricateADSPoint
    loader.lubricateADSPoint = function() return false end
    started, order = M.submitWorkOrder(loader, workshop, {descriptor}, false)
    assertTrue(started, "the detached loader can order its own grease")
    assertTrue(not M.forceFinishService(loader), "the detached loader rejects failed lubrication")
    assertNear(box.level, amount, 0.001, "failed application leaves material in storage")
    loader.lubricateADSPoint = applyGrease

    started, order = M.submitWorkOrder(loader, workshop, {descriptor}, false)
    assertTrue(started, "the detached loader can try again")
    order.procedures[1].stockCost = 8 -- A legacy save already took grease at the start.
    box.level = 0
    assertTrue(M.forceFinishService(loader), "already-accounted legacy grease still completes")
    assertNear(state.level, 1, 0.001, "the detached loader receives its grease")
    assertEqual(stockDebits, 1, "legacy stock is not debited again")
end

print("ADS_InspectionFollowUpTest: PASS")

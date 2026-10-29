-- Early-response repair pricing tests. A component repair (REPAIR_COMPONENT)
-- carries the damage scope multiplier: 0.8 at a fresh breakdown up to 1.2 as
-- it approaches terminal, neutral at 50% progress. The multiplier follows the
-- maximum breakdown progress of the component, is frozen when the procedure
-- enters the work order, and never touches replacement prices. A terminal
-- breakdown (100% progress) blocks the repair entirely: only a replacement
-- remains.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_EarlyResponsePricingTest.lua")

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

local function assertClose(actual, expected, message)
    if type(actual) ~= "number" or math.abs(actual - expected) > 0.01 then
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

Class = function()
    return {}
end
MessageDialog = {}
g_currentModDirectory = ""

g_i18n = {
    getText = function(_, key)
        return key
    end,
    formatMoney = function(_, value)
        return tostring(value)
    end
}

AdvancedDamageSystem = {
    STATUS = {
        READY = "ready",
        INSPECTION = "inspection",
        MAINTENANCE = "maintenance",
        REPAIR = "repair",
        BROKEN = "broken"
    },
    STATES = {
        EXCELLENT = "excellent",
        GOOD = "good",
        NORMAL = "normal",
        BAD = "bad",
        TERRIBLE = "terrible",
        UNKNOWN = "unknown"
    },
    WORKSHOP = {
        DEALER = "dealer",
        MOBILE = "mobile",
        OWN = "own",
        [1] = "dealer",
        [2] = "mobile",
        [3] = "own"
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
    end
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")

-- New vehicle price 300000 and priceRatio 0.105 give a component base price
-- of 31500. With 2 repair and 4 replacement normo-hours the base quotes are
-- 31500 * 0.2 * 2 = 12600 for a repair and 31500 + 31500 * 0.2 * 4 = 56700
-- for an OEM replacement.
ADS_Components = {
    getComponentDefinition = function(componentId)
        if componentId ~= "engine" then
            return nil
        end
        return {
            id = "engine",
            name = "ads_component_engine",
            workshop = {
                repairAllowed = true,
                usedPartAllowed = true,
                priceRatio = 0.105,
                laborHours = {repair = 2.0, replacement = 4.0}
            }
        }
    end,
    getComponentState = function(_, componentId)
        if componentId ~= "engine" then
            return nil
        end
        return {resource = 0.8, stress = 0.2, partType = "oem"}
    end,
    getConfiguredVehiclePrice = function()
        return 300000
    end,
    raiseDirty = function()
        return false
    end
}

ADS_VehiclePerformance = {
    raiseDirty = function()
        return false
    end
}

dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Maintenance.lua")

local BASE_REPAIR_PRICE = 12600
local BASE_REPLACEMENT_PRICE = 56700

local function makeBreakdown(progress)
    return {componentId = "engine", breakdownProgress = progress, isVisible = true}
end

local function makeVehicle(breakdowns)
    local vehicle = {
        spec_AdvancedDamageSystem = {
            maintainability = 1,
            workshopType = AdvancedDamageSystem.WORKSHOP.DEALER
        },
        isServer = true,
        age = 1,
        _breakdowns = breakdowns or {}
    }
    function vehicle:getActiveBreakdowns()
        return self._breakdowns
    end
    function vehicle:getPrice()
        return 300000
    end
    return vehicle
end

local function getMultiplier(vehicle)
    return ADS_Maintenance.getComponentDamageScopeMultiplier(vehicle, "engine")
end

local repairDescriptor = {
    type = ADS_Maintenance.PROCEDURE_TYPES.REPAIR_COMPONENT,
    targetId = "engine"
}
local replaceDescriptor = {
    type = ADS_Maintenance.PROCEDURE_TYPES.REPLACE_COMPONENT,
    targetId = "engine"
}

-- ==========================================================
--            ANCHOR POINTS AND MONOTONICITY
-- ==========================================================

local previousMultiplier = 0
for _, case in ipairs({
    {progress = 0.00, multiplier = 0.8},
    {progress = 0.25, multiplier = 0.9},
    {progress = 0.50, multiplier = 1.0},
    {progress = 0.75, multiplier = 1.1},
    {progress = 1.00, multiplier = 1.2}
}) do
    local multiplier = getMultiplier(makeVehicle({
        FAILURE = makeBreakdown(case.progress)
    }))
    assertClose(
        multiplier,
        case.multiplier,
        string.format("multiplier at %.0f%% progress", case.progress * 100)
    )
    assertTrue(
        multiplier >= previousMultiplier,
        "multiplier never decreases while the breakdown progresses"
    )
    previousMultiplier = multiplier
end

local freshMultiplier = getMultiplier(makeVehicle({}))
assertClose(freshMultiplier, 0.8, "a preventive repair quotes at the maximum bonus")

-- ==========================================================
--            MAX PROGRESS WINS, PER COMPONENT
-- ==========================================================

local diluted = getMultiplier(makeVehicle({
    TERMINAL = makeBreakdown(0.9),
    FRESH = makeBreakdown(0.0)
}))
assertClose(diluted, 1.16, "a fresh failure must not dilute the terminal surcharge")

local foreignFailure = makeVehicle({
    SLOW = {componentId = "radiator", breakdownProgress = 1.0, isVisible = true},
    ENGINE = makeBreakdown(0.2)
})
assertClose(
    getMultiplier(foreignFailure),
    0.88,
    "another component's breakdown does not affect the repair quote"
)

-- ==========================================================
--        QUOTED PRICE FOLLOWS, FROZEN ONCE IN THE ORDER
-- ==========================================================

local quoteVehicle = makeVehicle({FAILURE = makeBreakdown(0.2)})
local valid, _, earlyPrice, earlyDuration = ADS_Maintenance.validateWorkOrderProcedure(
    quoteVehicle,
    repairDescriptor,
    AdvancedDamageSystem.WORKSHOP.DEALER
)
assertTrue(valid, "the early repair procedure is accepted")
assertClose(earlyPrice, BASE_REPAIR_PRICE * 0.88, "repair quote carries the early bonus")

local orderVehicle = makeVehicle({FAILURE = makeBreakdown(0.2)})
orderVehicle.spec_AdvancedDamageSystem.workOrder = {
    status = ADS_Maintenance.WORK_ORDER_STATUS.DRAFT,
    workshopType = AdvancedDamageSystem.WORKSHOP.DEALER,
    nextProcedureId = 1,
    procedures = {},
    completedProcedures = {}
}
local procedure = ADS_Maintenance.addWorkOrderProcedure(orderVehicle, repairDescriptor)
assertClose(procedure.price, BASE_REPAIR_PRICE * 0.88, "the order stores the early quote")

orderVehicle._breakdowns.FAILURE.breakdownProgress = 0.9
assertClose(
    procedure.price,
    BASE_REPAIR_PRICE * 0.88,
    "the ordered price stays frozen while the breakdown progresses"
)
assertClose(
    orderVehicle.spec_AdvancedDamageSystem.workOrder.totalPrice,
    BASE_REPAIR_PRICE * 0.88,
    "the order total stays frozen while the breakdown progresses"
)

local validLate, _, latePrice, lateDuration = ADS_Maintenance.validateWorkOrderProcedure(
    orderVehicle,
    repairDescriptor,
    AdvancedDamageSystem.WORKSHOP.DEALER
)
assertTrue(validLate, "the late repair procedure is accepted")
assertClose(latePrice, BASE_REPAIR_PRICE * 1.16, "a fresh quote carries the terminal surcharge")
assertClose(
    earlyDuration,
    lateDuration,
    "the multiplier prices the repair but never its workshop time"
)

-- ==========================================================
--        TERMINAL BREAKDOWN BLOCKS THE REPAIR OPTION
-- ==========================================================

local terminalValid, terminalError = ADS_Maintenance.validateWorkOrderProcedure(
    makeVehicle({FAILURE = makeBreakdown(1.0)}),
    repairDescriptor,
    AdvancedDamageSystem.WORKSHOP.DEALER
)
assertEqual(terminalValid, false, "a terminal breakdown cannot be repaired")
assertEqual(terminalError, "repairNotAllowed", "the terminal breakdown is rejected as a repair")

local nearlyValid = ADS_Maintenance.validateWorkOrderProcedure(
    makeVehicle({FAILURE = makeBreakdown(0.99)}),
    repairDescriptor,
    AdvancedDamageSystem.WORKSHOP.DEALER
)
assertTrue(nearlyValid, "the repair option survives until the breakdown is fully terminal")

local mixedValid = ADS_Maintenance.validateWorkOrderProcedure(
    makeVehicle({
        TERMINAL = makeBreakdown(1.0),
        FRESH = makeBreakdown(0.2)
    }),
    repairDescriptor,
    AdvancedDamageSystem.WORKSHOP.DEALER
)
assertEqual(mixedValid, false, "one terminal breakdown blocks the repair of the whole component")

-- ==========================================================
--             REPLACEMENT PRICE IS PROGRESS-FREE
-- ==========================================================

local _, _, earlyReplacePrice = ADS_Maintenance.validateWorkOrderProcedure(
    makeVehicle({FAILURE = makeBreakdown(0.2)}),
    replaceDescriptor,
    AdvancedDamageSystem.WORKSHOP.DEALER
)
local _, _, terminalReplacePrice = ADS_Maintenance.validateWorkOrderProcedure(
    makeVehicle({FAILURE = makeBreakdown(1.0)}),
    replaceDescriptor,
    AdvancedDamageSystem.WORKSHOP.DEALER
)
assertClose(earlyReplacePrice, BASE_REPLACEMENT_PRICE, "early replacement costs the base price")
assertClose(terminalReplacePrice, BASE_REPLACEMENT_PRICE, "terminal replacement costs the base price")

print("ADS_EarlyResponsePricingTest: PASS")

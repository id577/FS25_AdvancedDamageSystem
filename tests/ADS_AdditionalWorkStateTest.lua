-- Additional-work state tests. They cover the single-choice engine firmware
-- and transmission tuning works: the catalog wiring, the installed condition
-- states on the vehicle, and the order-level grouping rules; and the
-- reversible cooling fan upgrade that replaces a component.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_AdditionalWorkStateTest.lua")

local assertionCount = 0

local function assertEqual(actual, expected, message)
    assertionCount = assertionCount + 1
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
    assertionCount = assertionCount + 1
    if value ~= true then
        error(string.format("%s: expected true, got %s", message, tostring(value)))
    end
end

local function assertFalse(value, message)
    assertionCount = assertionCount + 1
    if value ~= false then
        error(string.format("%s: expected false, got %s", message, tostring(value)))
    end
end

local function assertNil(value, message)
    assertionCount = assertionCount + 1
    if value ~= nil then
        error(string.format("%s: expected nil, got %s", message, tostring(value)))
    end
end

math.clamp = function(value, minimum, maximum)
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

g_i18n = {
    getText = function(_, key)
        return key
    end,
    formatMoney = function(_, value)
        return tostring(value)
    end
}

CONDITION_DEFINITIONS = {
    ENGINE_POWER_FIRMWARE = {
        kind = "state",
        state = {
            isApplicable = function(vehicle)
                return vehicle ~= nil and vehicle:getMotor() ~= nil
            end
        }
    },
    ENGINE_ECONOMY_FIRMWARE = {
        kind = "state",
        state = {
            isApplicable = function(vehicle)
                return vehicle ~= nil and vehicle:getMotor() ~= nil
            end
        }
    },
    FIELD_TRANSMISSION_TUNING = {
        kind = "state",
        state = {
            isApplicable = function(vehicle)
                return vehicle ~= nil and vehicle:getMotor() ~= nil
            end
        }
    },
    TRANSPORT_TRANSMISSION_TUNING = {
        kind = "state",
        state = {
            isApplicable = function(vehicle)
                return vehicle ~= nil and vehicle:getMotor() ~= nil
            end
        }
    },
    REVERSIBLE_COOLING_FAN = {
        kind = "state",
        state = {
            isApplicable = function(vehicle)
                return true
            end
        }
    },
    BODY_PROTECTIVE_TREATMENT = {
        kind = "state",
        state = {
            isApplicable = function(vehicle)
                return true
            end
        }
    }
}

ADS_Components = {
    getComponentDefinition = function()
        return nil
    end,
    getConfiguredVehiclePrice = function(vehicle)
        return vehicle:getPrice()
    end,
    raiseDirty = function()
        return false
    end
}

ADS_VehiclePerformance = {
    CONDITION_KINDS = {
        COMPONENT = "component",
        STATE = "state"
    },
    raiseDirty = function()
        return false
    end,
    getConditionDefinition = function(stateId)
        return CONDITION_DEFINITIONS[stateId]
    end
}

Wearable = {
    calculateRepaintPrice = function(price, wear)
        return price * math.sqrt(wear / 100) * 2
    end
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Maintenance.lua")

ADS_Maintenance.raiseDirty = function()
    return false
end

local ENGINE_STATE_BY_WORK = {
    engineChipTuning = "ENGINE_POWER_FIRMWARE",
    engineEconomyFirmware = "ENGINE_ECONOMY_FIRMWARE"
}

local TRANSMISSION_STATE_BY_WORK = {
    transmissionFieldTuning = "FIELD_TRANSMISSION_TUNING",
    transmissionTransportTuning = "TRANSPORT_TRANSMISSION_TUNING"
}

local BODY_STATE_BY_WORK = {
    bodyProtectiveTreatment = "BODY_PROTECTIVE_TREATMENT"
}

local function makeVehicle(options)
    options = options or {}
    local states = {}
    for _, stateId in ipairs(options.installed or {}) do
        states[stateId] = {breakdownProgress = 1.0}
    end
    local hasMotor = options.hasMotor ~= false
    local paintWear = options.paintWear or 0

    local vehicle = {
        spec_AdvancedDamageSystem = {
            workshopType = AdvancedDamageSystem.WORKSHOP.DEALER,
            maintainability = 1.0,
            activeBreakdowns = states
        },
        isServer = true
    }

    if options.hasWearable == true then
        vehicle.spec_wearable = {
            wearableNodes = options.wearableNodes or {{}, {}}
        }
        vehicle.paintResetCount = 0

        function vehicle:getWearTotalAmount()
            return paintWear
        end

        function vehicle:setNodeWearAmount(nodeData, wearAmount, force)
            nodeData.wearAmount = wearAmount
            self.paintResetCount = self.paintResetCount + 1
        end
    end

    function vehicle:hasBreakdown(breakdownId)
        return states[breakdownId] ~= nil
    end

    function vehicle:addBreakdown(breakdownId, optionsTable)
        if breakdownId == nil then
            return false
        end
        states[breakdownId] = {
            breakdownProgress = optionsTable ~= nil
                and optionsTable.breakdownProgress
                or 1.0
        }
        return true
    end

    function vehicle:removeBreakdown(...)
        for _, breakdownId in ipairs({...}) do
            states[breakdownId] = nil
        end
        return true
    end

    function vehicle:getActiveBreakdowns()
        return states
    end

    function vehicle:getMotor()
        return hasMotor and {} or nil
    end

    function vehicle:getPrice()
        return 200000
    end

    return vehicle
end

local function countInstalledStates(vehicle)
    local count = 0
    for _ in pairs(vehicle:getActiveBreakdowns()) do
        count = count + 1
    end
    return count
end

local function applyWork(vehicle, targetId, message)
    local success, errorCode = ADS_Maintenance.applyAdditionalWork(vehicle, targetId)
    assertTrue(success, message)
    assertNil(errorCode, message .. " carries no error code")
    return success
end

-- ==========================================================
--                       CATALOG WIRING
-- ==========================================================

local engineFactory = ADS_Maintenance.getAdditionalWorkDefinition("engineFactoryFirmware")
local engineChip = ADS_Maintenance.getAdditionalWorkDefinition("engineChipTuning")
local engineEconomy = ADS_Maintenance.getAdditionalWorkDefinition("engineEconomyFirmware")
local transmissionFactory = ADS_Maintenance.getAdditionalWorkDefinition("transmissionFactoryReset")
local transmissionField = ADS_Maintenance.getAdditionalWorkDefinition("transmissionFieldTuning")
local transmissionTransport = ADS_Maintenance.getAdditionalWorkDefinition("transmissionTransportTuning")
local bodyTreatment = ADS_Maintenance.getAdditionalWorkDefinition("bodyProtectiveTreatment")
local fullRepaint = ADS_Maintenance.getAdditionalWorkDefinition("fullRepaint")

assertTrue(
    engineFactory ~= nil and engineChip ~= nil and engineEconomy ~= nil,
    "the three engine works are defined"
)
assertTrue(
    transmissionFactory ~= nil
        and transmissionField ~= nil
        and transmissionTransport ~= nil,
    "the three transmission works are defined"
)
assertTrue(
    engineChip.exclusiveGroup ~= nil,
    "the engine works have an exclusive group"
)
assertEqual(
    engineFactory.exclusiveGroup,
    engineChip.exclusiveGroup,
    "the factory engine work shares the engine group"
)
assertEqual(
    engineEconomy.exclusiveGroup,
    engineChip.exclusiveGroup,
    "the economy engine work shares the engine group"
)
assertTrue(
    transmissionField.exclusiveGroup ~= nil,
    "the transmission works have an exclusive group"
)
assertEqual(
    transmissionFactory.exclusiveGroup,
    transmissionField.exclusiveGroup,
    "the factory transmission work shares the transmission group"
)
assertEqual(
    transmissionTransport.exclusiveGroup,
    transmissionField.exclusiveGroup,
    "the transport transmission work shares the transmission group"
)
assertTrue(
    engineChip.exclusiveGroup ~= transmissionField.exclusiveGroup,
    "engine and transmission use different exclusive groups"
)
assertNil(
    engineFactory.stateId,
    "the factory engine work installs no state of its own"
)
assertNil(
    transmissionFactory.stateId,
    "the factory transmission work installs no state of its own"
)
assertEqual(
    engineChip.stateId,
    "ENGINE_POWER_FIRMWARE",
    "the power firmware work installs its state"
)
assertEqual(
    engineEconomy.stateId,
    "ENGINE_ECONOMY_FIRMWARE",
    "the economy firmware work installs its state"
)
assertEqual(
    transmissionField.stateId,
    "FIELD_TRANSMISSION_TUNING",
    "the field tuning work installs its state"
)
assertEqual(
    transmissionTransport.stateId,
    "TRANSPORT_TRANSMISSION_TUNING",
    "the transport tuning work installs its state"
)
assertTrue(bodyTreatment ~= nil, "the body treatment work is defined")
assertEqual(
    bodyTreatment.stateId,
    "BODY_PROTECTIVE_TREATMENT",
    "the body treatment installs its state"
)
assertNil(
    bodyTreatment.exclusiveGroup,
    "the body treatment is not an exclusive choice"
)
assertTrue(fullRepaint ~= nil, "the full repaint work is defined")
assertNil(fullRepaint.stateId, "the full repaint installs no state")
assertNil(fullRepaint.exclusiveGroup, "the full repaint is not a grouped choice")
assertTrue(
    type(fullRepaint.repaintPrice) == "table",
    "the full repaint has a fixed dealer price rule (F3)"
)
assertTrue(
    fullRepaint.repaintsVehicle == true,
    "the full repaint resets the paint wear"
)
assertNil(fullRepaint.priceRatio, "the full repaint has no custom price ratio")
assertNil(fullRepaint.minPrice, "the full repaint has no custom minimum price")
assertNil(fullRepaint.maxPrice, "the full repaint has no custom maximum price")

-- ==========================================================
--            INSTALLING AND SWAPPING ENGINE FIRMWARE
-- ==========================================================

local vehicle = makeVehicle({hasMotor = true})

assertTrue(
    ADS_Maintenance.isAdditionalWorkActive(vehicle, "engineFactoryFirmware"),
    "the factory engine firmware is active on a fresh vehicle"
)
assertTrue(
    ADS_Maintenance.isAdditionalWorkActive(vehicle, "transmissionFactoryReset"),
    "the factory transmission tuning is active on a fresh vehicle"
)
for targetId in pairs(ENGINE_STATE_BY_WORK) do
    assertFalse(
        ADS_Maintenance.isAdditionalWorkActive(vehicle, targetId),
        "engine alternative " .. targetId .. " is inactive on a fresh vehicle"
    )
end
for targetId in pairs(TRANSMISSION_STATE_BY_WORK) do
    assertFalse(
        ADS_Maintenance.isAdditionalWorkActive(vehicle, targetId),
        "transmission alternative " .. targetId .. " is inactive on a fresh vehicle"
    )
end

applyWork(vehicle, "engineChipTuning", "the power firmware installs")
assertTrue(
    vehicle:hasBreakdown(ENGINE_STATE_BY_WORK.engineChipTuning),
    "the power firmware state is installed"
)
assertFalse(
    vehicle:hasBreakdown(ENGINE_STATE_BY_WORK.engineEconomyFirmware),
    "the economy firmware state is absent"
)
assertEqual(
    countInstalledStates(vehicle),
    1,
    "only the power firmware state is installed"
)
assertTrue(
    ADS_Maintenance.isAdditionalWorkActive(vehicle, "engineChipTuning"),
    "the power firmware is active"
)
assertFalse(
    ADS_Maintenance.isAdditionalWorkActive(vehicle, "engineFactoryFirmware"),
    "the factory engine firmware is no longer active"
)
assertFalse(
    ADS_Maintenance.isAdditionalWorkActive(vehicle, "engineEconomyFirmware"),
    "the economy firmware is not active"
)
assertTrue(
    ADS_Maintenance.isAdditionalWorkActive(vehicle, "transmissionFactoryReset"),
    "the transmission choice is independent of the engine choice"
)

applyWork(vehicle, "engineEconomyFirmware", "the economy firmware replaces the power firmware")
assertTrue(
    vehicle:hasBreakdown(ENGINE_STATE_BY_WORK.engineEconomyFirmware),
    "the economy firmware state is installed"
)
assertFalse(
    vehicle:hasBreakdown(ENGINE_STATE_BY_WORK.engineChipTuning),
    "the power firmware state is removed"
)
assertEqual(
    countInstalledStates(vehicle),
    1,
    "the swap keeps a single engine state"
)
assertFalse(
    ADS_Maintenance.isAdditionalWorkActive(vehicle, "engineFactoryFirmware"),
    "the factory engine firmware stays inactive after the swap"
)

applyWork(vehicle, "engineFactoryFirmware", "the factory firmware restores the stock calibration")
assertFalse(
    vehicle:hasBreakdown(ENGINE_STATE_BY_WORK.engineEconomyFirmware),
    "the economy firmware state is removed by the factory reset"
)
assertEqual(
    countInstalledStates(vehicle),
    0,
    "the factory choice leaves no firmware state behind"
)
assertTrue(
    ADS_Maintenance.isAdditionalWorkActive(vehicle, "engineFactoryFirmware"),
    "the factory engine firmware is active again"
)
assertTrue(
    ADS_Maintenance.isAdditionalWorkActive(vehicle, "transmissionFactoryReset"),
    "the transmission factory tuning stayed active throughout"
)

local unknownSuccess, unknownError = ADS_Maintenance.applyAdditionalWork(
    vehicle,
    "unknownAdditionalWork"
)
assertFalse(unknownSuccess, "an unknown work cannot be applied")
assertEqual(
    unknownError,
    "additionalWorkNotFound",
    "an unknown work reports its error code"
)

-- ==========================================================
--                         APPLICABILITY
-- ==========================================================

local motorlessVehicle = makeVehicle({hasMotor = false})
local motorVehicle = makeVehicle({hasMotor = true})
for targetId, _ in pairs(ENGINE_STATE_BY_WORK) do
    assertFalse(
        ADS_Maintenance.isAdditionalWorkApplicable(motorlessVehicle, targetId),
        targetId .. " is not applicable without a motor"
    )
    assertTrue(
        ADS_Maintenance.isAdditionalWorkApplicable(motorVehicle, targetId),
        targetId .. " is applicable with a motor"
    )
end
for targetId, _ in pairs(TRANSMISSION_STATE_BY_WORK) do
    assertFalse(
        ADS_Maintenance.isAdditionalWorkApplicable(motorlessVehicle, targetId),
        targetId .. " is not applicable without a motor"
    )
    assertTrue(
        ADS_Maintenance.isAdditionalWorkApplicable(motorVehicle, targetId),
        targetId .. " is applicable with a motor"
    )
end
assertFalse(
    ADS_Maintenance.isAdditionalWorkApplicable(motorlessVehicle, "engineFactoryFirmware"),
    "the factory engine work is not applicable without a motor"
)
assertFalse(
    ADS_Maintenance.isAdditionalWorkApplicable(motorlessVehicle, "transmissionFactoryReset"),
    "the factory transmission work is not applicable without a motor"
)
assertTrue(
    ADS_Maintenance.isAdditionalWorkApplicable(motorlessVehicle, "bodyProtectiveTreatment"),
    "the body treatment is applicable without a motor"
)
assertTrue(
    ADS_Maintenance.isAdditionalWorkApplicable(motorVehicle, "bodyProtectiveTreatment"),
    "the body treatment is applicable with a motor"
)

-- ==========================================================
--                  ORDER PROCEDURE VALIDATION
-- ==========================================================

local validationVehicle = makeVehicle({hasMotor = true})
applyWork(validationVehicle, "engineChipTuning", "the validation vehicle gets the power firmware")

local activeValid, activeError = ADS_Maintenance.validateWorkOrderProcedure(
    validationVehicle,
    {type = "additionalWork", targetId = "engineChipTuning"},
    AdvancedDamageSystem.WORKSHOP.DEALER
)
assertFalse(activeValid, "an already installed work is rejected")
assertEqual(
    activeError,
    "additionalWorkAlreadyActive",
    "the already active work reports its error code"
)

local switchValid, switchProcedure = ADS_Maintenance.validateWorkOrderProcedure(
    validationVehicle,
    {type = "additionalWork", targetId = "engineEconomyFirmware"},
    AdvancedDamageSystem.WORKSHOP.DEALER
)
assertTrue(switchValid, "switching to the economy firmware is accepted")
assertEqual(
    switchProcedure.targetId,
    "engineEconomyFirmware",
    "the accepted procedure keeps its target"
)

local factoryValid = ADS_Maintenance.validateWorkOrderProcedure(
    validationVehicle,
    {type = "additionalWork", targetId = "engineFactoryFirmware"},
    AdvancedDamageSystem.WORKSHOP.DEALER
)
assertTrue(
    factoryValid,
    "the factory engine work is accepted while an alternative is installed"
)

local motorlessValid, motorlessError = ADS_Maintenance.validateWorkOrderProcedure(
    motorlessVehicle,
    {type = "additionalWork", targetId = "engineChipTuning"},
    AdvancedDamageSystem.WORKSHOP.DEALER
)
assertFalse(motorlessValid, "an engine work is rejected without a motor")
assertEqual(
    motorlessError,
    "additionalWorkNotApplicable",
    "the non-applicable work reports its error code"
)

-- ==========================================================
--                    ORDER GROUP CONFLICTS
-- ==========================================================

local orderVehicle = makeVehicle({hasMotor = true})
orderVehicle.spec_AdvancedDamageSystem.workOrder = {
    status = ADS_Maintenance.WORK_ORDER_STATUS.DRAFT,
    workshopType = AdvancedDamageSystem.WORKSHOP.DEALER,
    nextProcedureId = 1,
    procedures = {},
    completedProcedures = {},
    paidAmount = 0,
    totalPrice = 0,
    totalDuration = 0,
    suppliesPrice = 0,
    resetServiceInterval = false
}

local firstProcedure, firstError = ADS_Maintenance.addWorkOrderProcedure(
    orderVehicle,
    {type = "additionalWork", targetId = "engineChipTuning"}
)
assertTrue(firstProcedure ~= nil, "the first engine work enters the order")
assertNil(firstError, "the first engine work reports no error")

local conflictEconomy, conflictEconomyError = ADS_Maintenance.addWorkOrderProcedure(
    orderVehicle,
    {type = "additionalWork", targetId = "engineEconomyFirmware"}
)
assertNil(conflictEconomy, "a second engine work is rejected")
assertEqual(
    conflictEconomyError,
    "additionalWorkGroupConflict",
    "the second engine work reports the group conflict"
)

-- The factory calibration counts as installed while no alternative state is on
-- the vehicle, so a stock vehicle cannot order it back in yet. Validation
-- rejects it before the group check can run.
local stockFactory, stockFactoryError = ADS_Maintenance.addWorkOrderProcedure(
    orderVehicle,
    {type = "additionalWork", targetId = "engineFactoryFirmware"}
)
assertNil(stockFactory, "the factory engine work cannot enter a stock vehicle's order")
assertEqual(
    stockFactoryError,
    "additionalWorkAlreadyActive",
    "the factory engine work is already active on a stock vehicle"
)

local transmissionProcedure, transmissionError = ADS_Maintenance.addWorkOrderProcedure(
    orderVehicle,
    {type = "additionalWork", targetId = "transmissionFieldTuning"}
)
assertTrue(transmissionProcedure ~= nil, "the transmission work enters the same order")
assertNil(transmissionError, "the transmission work reports no error")

local duplicate, duplicateError = ADS_Maintenance.addWorkOrderProcedure(
    orderVehicle,
    {type = "additionalWork", targetId = "engineChipTuning"}
)
assertNil(duplicate, "the same engine work cannot enter the order twice")
assertEqual(
    duplicateError,
    "duplicateProcedure",
    "the repeated work reports the duplicate"
)

-- The factory choice becomes orderable once a firmware alternative is
-- installed, and then the group conflict applies like it does for the others.
applyWork(
    orderVehicle,
    "engineChipTuning",
    "the order vehicle gets the power firmware before the factory check"
)
local conflictFactory, conflictFactoryError = ADS_Maintenance.addWorkOrderProcedure(
    orderVehicle,
    {type = "additionalWork", targetId = "engineFactoryFirmware"}
)
assertNil(conflictFactory, "the factory engine work is rejected next to an alternative")
assertEqual(
    conflictFactoryError,
    "additionalWorkGroupConflict",
    "the factory engine work reports the group conflict"
)

local removed, _ = ADS_Maintenance.removeWorkOrderProcedure(
    orderVehicle,
    firstProcedure.id
)
assertTrue(removed, "the first engine work is removed from the order")

local economyProcedure, economyError = ADS_Maintenance.addWorkOrderProcedure(
    orderVehicle,
    {type = "additionalWork", targetId = "engineEconomyFirmware"}
)
assertTrue(economyProcedure ~= nil, "the economy firmware enters after the removal")
assertNil(economyError, "the economy firmware reports no error")

local engineWorkCount = 0
local engineWorkTarget = nil
for _, procedure in ipairs(orderVehicle.spec_AdvancedDamageSystem.workOrder.procedures) do
    local definition = ADS_Maintenance.getAdditionalWorkDefinition(procedure.targetId)
    if definition ~= nil and definition.exclusiveGroup == "engineFirmware" then
        engineWorkCount = engineWorkCount + 1
        engineWorkTarget = procedure.targetId
    end
end
assertEqual(engineWorkCount, 1, "the order keeps exactly one engine work")
assertEqual(
    engineWorkTarget,
    "engineEconomyFirmware",
    "the remaining engine work is the economy firmware"
)

-- ==========================================================
--                    REPEATABLE BODY WORK
-- ==========================================================

local bodyVehicle = makeVehicle({hasMotor = true})
applyWork(bodyVehicle, "engineChipTuning", "the body vehicle gets the power firmware")
applyWork(
    bodyVehicle,
    "bodyProtectiveTreatment",
    "the body treatment installs next to the firmware"
)
assertTrue(
    bodyVehicle:hasBreakdown(BODY_STATE_BY_WORK.bodyProtectiveTreatment),
    "the body treatment state is installed"
)
assertTrue(
    bodyVehicle:hasBreakdown(ENGINE_STATE_BY_WORK.engineChipTuning),
    "the firmware state is untouched by the body treatment"
)
assertFalse(
    bodyVehicle:hasBreakdown(ENGINE_STATE_BY_WORK.engineEconomyFirmware),
    "no economy firmware state appears next to the power firmware"
)
assertFalse(
    ADS_Maintenance.isAdditionalWorkActive(
        bodyVehicle,
        "bodyProtectiveTreatment"
    ),
    "the body treatment is not a single-choice state"
)
assertTrue(
    ADS_Maintenance.isAdditionalWorkActive(bodyVehicle, "engineChipTuning"),
    "the power firmware stays active next to the body treatment"
)
applyWork(
    bodyVehicle,
    "bodyProtectiveTreatment",
    "the body treatment can be applied again"
)
assertTrue(
    bodyVehicle:hasBreakdown(BODY_STATE_BY_WORK.bodyProtectiveTreatment),
    "the repeated body treatment keeps its state"
)

-- ==========================================================
--                    FULL REPAINT WORK (F3)
-- ==========================================================

local noPaintVehicle = makeVehicle({hasMotor = true})
local paintVehicle = makeVehicle({
    hasMotor = true,
    hasWearable = true,
    paintWear = 0.25
})

assertFalse(
    ADS_Maintenance.isAdditionalWorkApplicable(noPaintVehicle, "fullRepaint"),
    "the full repaint is not applicable without wearable paint data"
)
assertTrue(
    ADS_Maintenance.isAdditionalWorkApplicable(paintVehicle, "fullRepaint"),
    "the full repaint is applicable with wearable paint data"
)

local dealerQuote = ADS_Maintenance.getAdditionalWorkQuote(paintVehicle, "fullRepaint")
assertTrue(dealerQuote ~= nil, "the dealer repaint quote exists")
assertEqual(
    dealerQuote.price,
    10000,
    "the dealer repaint: 4000 + 3% of 200000, rounded to thousands"
)
local mobileQuote = ADS_Maintenance.getAdditionalWorkQuote(
    paintVehicle,
    "fullRepaint",
    AdvancedDamageSystem.WORKSHOP.MOBILE
)
assertTrue(mobileQuote ~= nil, "the mobile repaint quote exists")
assertEqual(
    mobileQuote.price,
    10000,
    "the repaint ignores the general price multiplier"
)
local ownQuote = ADS_Maintenance.getAdditionalWorkQuote(
    paintVehicle,
    "fullRepaint",
    AdvancedDamageSystem.WORKSHOP.OWN
)
assertTrue(ownQuote ~= nil, "the own-workshop repaint quote exists")
assertEqual(
    ownQuote.price,
    10000,
    "the own workshop without a skilled bodyworker pays the dealer price"
)

local missingQuote, missingQuoteError = ADS_Maintenance.getAdditionalWorkQuote(
    noPaintVehicle,
    "fullRepaint"
)
assertNil(missingQuote, "the repaint quote without wearable data is rejected")
assertEqual(
    missingQuoteError,
    "additionalWorkNotApplicable",
    "the missing repaint quote reports its error code"
)

local noPaintValid, noPaintError = ADS_Maintenance.validateWorkOrderProcedure(
    noPaintVehicle,
    {type = "additionalWork", targetId = "fullRepaint"},
    AdvancedDamageSystem.WORKSHOP.DEALER
)
assertFalse(noPaintValid, "the repaint procedure is rejected without wearable data")
assertEqual(
    noPaintError,
    "additionalWorkNoPaint",
    "the rejected repaint procedure reports its error code"
)

local repaintValid, repaintProcedure = ADS_Maintenance.validateWorkOrderProcedure(
    paintVehicle,
    {type = "additionalWork", targetId = "fullRepaint"},
    AdvancedDamageSystem.WORKSHOP.DEALER
)
assertTrue(repaintValid, "the repaint procedure is accepted with wearable data")
assertEqual(
    repaintProcedure.targetId,
    "fullRepaint",
    "the accepted repaint procedure keeps its target"
)

local paintNodes = {
    {wearAmount = 0.8},
    {wearAmount = 0.4}
}
local repaintVehicle = makeVehicle({
    hasMotor = true,
    hasWearable = true,
    paintWear = 0.25,
    wearableNodes = paintNodes
})
local repaintSuccess, repaintError = ADS_Maintenance.applyAdditionalWork(
    repaintVehicle,
    "fullRepaint"
)
assertTrue(repaintSuccess, "the repaint work applies to a wearable vehicle")
assertNil(repaintError, "the repaint work carries no error code")
for _, nodeData in ipairs(repaintVehicle.spec_wearable.wearableNodes) do
    assertEqual(nodeData.wearAmount, 0, "every paint node reaches zero wear")
end
assertTrue(repaintVehicle.paintResetCount > 0, "the repaint reports a reset count")

local noSetterVehicle = makeVehicle({
    hasMotor = true,
    hasWearable = true,
    paintWear = 0.25
})
noSetterVehicle.setNodeWearAmount = nil
local noSetterSuccess, noSetterError = ADS_Maintenance.applyAdditionalWork(
    noSetterVehicle,
    "fullRepaint"
)
assertFalse(noSetterSuccess, "the repaint fails without a node wear setter")
assertEqual(
    noSetterError,
    "additionalWorkNotApplicable",
    "the setter-less repaint reports its error code"
)

local noNodesVehicle = makeVehicle({
    hasMotor = true,
    hasWearable = true,
    paintWear = 0.25
})
noNodesVehicle.spec_wearable.wearableNodes = nil
local noNodesSuccess, noNodesError = ADS_Maintenance.applyAdditionalWork(
    noNodesVehicle,
    "fullRepaint"
)
assertFalse(noNodesSuccess, "the repaint fails without paint nodes")
assertEqual(
    noNodesError,
    "additionalWorkNotApplicable",
    "the node-less repaint reports its error code"
)

local bareRepaintSuccess, bareRepaintError = ADS_Maintenance.applyAdditionalWork(
    noPaintVehicle,
    "fullRepaint"
)
assertFalse(bareRepaintSuccess, "the repaint fails without wearable data")
assertEqual(
    bareRepaintError,
    "additionalWorkNoPaint",
    "the paint-less repaint reports its error code"
)

-- ==========================================================
--          REVERSIBLE COOLING FAN (COMPONENT UPGRADE)
-- ==========================================================

local fanWork = ADS_Maintenance.getAdditionalWorkDefinition("reversibleCoolingFan")
assertTrue(fanWork ~= nil, "the reversible fan upgrade is defined")
assertEqual(fanWork.section, "upgrades", "the upgrade has its own section")
assertEqual(fanWork.stateId, "REVERSIBLE_COOLING_FAN", "the upgrade installs its state")
assertEqual(fanWork.replacesComponent, "coolingFanDrive", "the upgrade replaces the fan drive")
assertTrue(fanWork.partPriceMultiplier > 1, "the upgraded part is dearer than the stock one")
assertEqual(
    ADS_Maintenance.getAdditionalWorkTrade(fanWork),
    ADS_Workshop.TRADES.MECHANICAL,
    "fitting the fan is mechanical work"
)

local fanDefinition = {workshop = {priceRatio = 0.01, laborHours = {repair = 1.5, replacement = 1.0}}}
local fanStates = {}
ADS_Components.getComponentDefinition = function(componentId)
    return componentId == "coolingFanDrive" and fanDefinition or nil
end
ADS_Components.getComponentState = function(vehicle, componentId)
    return componentId == "coolingFanDrive" and fanStates[vehicle] or nil
end

local function makeFanVehicle(options)
    local fanVehicle = makeVehicle(options)
    fanStates[fanVehicle] = {resource = 0.3, stress = 0.4}
    fanVehicle.replacements = {}
    function fanVehicle:replaceADSComponent(componentId, partType, replaceOptions)
        self.replacements[#self.replacements + 1] = {
            componentId = componentId,
            partType = partType,
            options = replaceOptions
        }
        fanStates[self] = {resource = 1.0, stress = 0.0}
        return true
    end
    return fanVehicle
end

local fanlessVehicle = makeVehicle({hasMotor = true})
assertFalse(
    ADS_Maintenance.isAdditionalWorkApplicable(fanlessVehicle, "reversibleCoolingFan"),
    "a vehicle without the fan drive cannot get the upgrade"
)

local fanVehicle = makeFanVehicle({hasMotor = true})
assertTrue(
    ADS_Maintenance.isAdditionalWorkApplicable(fanVehicle, "reversibleCoolingFan"),
    "a vehicle with the fan drive can get the upgrade"
)
assertFalse(
    ADS_Maintenance.isAdditionalWorkActive(fanVehicle, "reversibleCoolingFan"),
    "the upgrade is not active before installation"
)

local oem = AdvancedDamageSystem.PART_TYPES.OEM
local stockPart = ADS_Maintenance.getPartPrice(fanVehicle, "coolingFanDrive", oem)
local stockReplacement = ADS_Maintenance.getComponentReplacementQuote(
    fanVehicle, "coolingFanDrive", oem, AdvancedDamageSystem.WORKSHOP.DEALER)
local upgradeQuote = ADS_Maintenance.getAdditionalWorkQuote(fanVehicle, "reversibleCoolingFan")
assertTrue(stockPart > 0, "the stock fan drive has a price")
assertTrue(upgradeQuote.price > stockReplacement.price, "the upgrade costs more than a stock replacement")
assertTrue(upgradeQuote.hours > stockReplacement.laborHours, "the upgrade takes longer than a stock replacement")
assertEqual(upgradeQuote.partPrice, stockPart * fanWork.partPriceMultiplier, "the upgraded part price")

local fanSuccess, fanError = ADS_Maintenance.applyAdditionalWork(fanVehicle, "reversibleCoolingFan")
assertTrue(fanSuccess, "the upgrade installs")
assertNil(fanError, "the upgrade installs without an error code")
assertEqual(#fanVehicle.replacements, 1, "the upgrade replaces the component once")
assertEqual(fanVehicle.replacements[1].componentId, "coolingFanDrive", "the fan drive is replaced")
assertEqual(fanVehicle.replacements[1].partType, oem, "the new fan is a new OEM part")
assertEqual(fanStates[fanVehicle].resource, 1.0, "the new fan has a full resource")
assertTrue(fanVehicle:hasBreakdown("REVERSIBLE_COOLING_FAN"), "the upgrade state is installed")
assertTrue(
    ADS_Maintenance.isAdditionalWorkActive(fanVehicle, "reversibleCoolingFan"),
    "the installed upgrade is shown as active"
)
assertEqual(
    ADS_Maintenance.getPartPrice(fanVehicle, "coolingFanDrive", oem),
    stockPart * fanWork.partPriceMultiplier,
    "replacing the installed reversible fan buys the upgraded part"
)
assertEqual(
    ADS_Maintenance.getAdditionalWorkQuote(fanVehicle, "reversibleCoolingFan").partPrice,
    upgradeQuote.partPrice,
    "the upgrade quote does not apply the upgraded part price twice"
)
assertEqual(
    ADS_Maintenance.getPartPrice({vehiclePrice = 200000, maintainability = 1.0}, "coolingFanDrive", oem),
    stockPart,
    "a plain price source keeps the stock part price"
)

local failingFanVehicle = makeFanVehicle({hasMotor = true})
function failingFanVehicle:replaceADSComponent()
    return false
end
local failedSuccess, failedError = ADS_Maintenance.applyAdditionalWork(failingFanVehicle, "reversibleCoolingFan")
assertFalse(failedSuccess, "a failed part replacement fails the upgrade")
assertEqual(failedError, "additionalWorkInstallFailed", "the failed upgrade reports its error code")
assertFalse(
    failingFanVehicle:hasBreakdown("REVERSIBLE_COOLING_FAN"),
    "a failed replacement installs no upgrade state"
)

local fanWorkId = "reversibleCoolingFan"
local stockFanWorkId = "standardCoolingFan"
local stockFanProcedure = {type = ADS_Maintenance.PROCEDURE_TYPES.ADDITIONAL_WORK, targetId = stockFanWorkId}
assertEqual(ADS_Maintenance.getAdditionalWorkAction(failingFanVehicle, fanWorkId).id, fanWorkId,
    "stock fan drive offers the upgrade")
assertEqual(ADS_Maintenance.getAdditionalWorkAction(fanVehicle, fanWorkId).id, stockFanWorkId,
    "installed reversible fan offers the stock drive")
local stockFanQuote = ADS_Maintenance.quoteProcedure(fanVehicle, stockFanProcedure, AdvancedDamageSystem.WORKSHOP.DEALER)
assertTrue(stockFanQuote.allowed, "server accepts a stock fan order")
assertEqual(stockFanQuote.partPrice, stockPart, "the reversal quotes the stock OEM drive")

fanVehicle.spec_AdvancedDamageSystem.workOrder = {
    status = ADS_Maintenance.WORK_ORDER_STATUS.DRAFT,
    workshopType = AdvancedDamageSystem.WORKSHOP.DEALER,
    procedures = {{type = "repairComponent", targetId = "coolingFanDrive"}}
}
local duplicateDrive, duplicateError = ADS_Maintenance.addWorkOrderProcedure(fanVehicle, stockFanProcedure)
assertNil(duplicateDrive, "repair and conversion cannot both charge for the drive")
assertEqual(duplicateError, "componentProcedureConflict", "drive conflict is reported")
fanVehicle.spec_AdvancedDamageSystem.workOrder = nil

dofile("scripts/core/ADS_Consumables.lua")
local fanSpec = fanVehicle.spec_AdvancedDamageSystem
fanSpec.radiatorFanAutoIntervalMinutes, fanSpec.radiatorFanAutoElapsed = 15, 5000
fanSpec.radiatorFanReversal = {active = false, cooldownRemaining = 1000}
assertTrue(ADS_Maintenance.applyAdditionalWork(fanVehicle, stockFanWorkId), "the stock drive replaces the upgrade")
assertNil(fanSpec.radiatorFanReversal, "the stock drive retires the previous cycle")
assertEqual(fanSpec.radiatorFanAutoIntervalMinutes, 0, "the stock drive clears the schedule")
assertEqual(fanSpec.radiatorFanAutoElapsed, 0, "the stock drive clears the countdown")
assertEqual(#fanVehicle.replacements, 2, "the reversal replaces the component once more")
assertEqual(fanVehicle.replacements[2].componentId, "coolingFanDrive", "the reversal replaces the fan drive")
assertEqual(fanVehicle.replacements[2].partType, oem, "the stock drive is a new OEM part")
assertFalse(fanVehicle:hasBreakdown("REVERSIBLE_COOLING_FAN"), "the reversal clears the upgrade state")
assertEqual(ADS_Maintenance.getAdditionalWorkAction(fanVehicle, fanWorkId).id, fanWorkId,
    "the reversible fan becomes available again")
local staleFanQuote = ADS_Maintenance.quoteProcedure(fanVehicle, stockFanProcedure, AdvancedDamageSystem.WORKSHOP.DEALER)
assertFalse(staleFanQuote.allowed, "server rejects a stale stock fan order")
assertFalse(ADS_Maintenance.applyAdditionalWork(fanVehicle, stockFanWorkId), "a repeated reversal does not replace the drive")
assertEqual(#fanVehicle.replacements, 2, "the stale reversal did not replace the drive")

local failedReversal = makeFanVehicle({hasMotor = true, installed = {"REVERSIBLE_COOLING_FAN"}})
function failedReversal:replaceADSComponent()
    return false
end
assertFalse(ADS_Maintenance.applyAdditionalWork(failedReversal, stockFanWorkId), "a failed replacement fails the reversal")
assertTrue(failedReversal:hasBreakdown("REVERSIBLE_COOLING_FAN"), "a failed reversal retains the upgrade")

print("ADS_AdditionalWorkStateTest: assertions=" .. assertionCount)
print("ADS_AdditionalWorkStateTest: PASS")

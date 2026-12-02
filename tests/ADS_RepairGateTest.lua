-- Repair gate tests for scripts/core/ADS_Maintenance.lua and the workshop
-- component cards. A component repair needs a repair reason: an active fault
-- or an accumulated load the workshop has already revealed to the player. The
-- load is only revealed by the full diagnostics, so a basic inspection neither
-- shows the recommendation nor unlocks the repair.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_RepairGateTest.lua")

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
    end,
    formatNumber = function(_, value)
        return tostring(value)
    end,
    formatPeriod = function(_, month)
        return "M" .. tostring(month)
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
    end,
    getVehicleCapability = function()
        return false
    end
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")

-- The live component state and its definition are scenario knobs: the repair
-- limits read the live values while the repair reason reads the confirmed
-- report.
local LIVE_STATE = {
    resource = 0.8,
    stress = 0.2,
    efficiency = 0.9,
    partType = "oem",
    installed = true
}
local DEFINITION = {
    id = "radiator",
    name = "ads_component_radiator",
    systemId = "cooling",
    workshop = {
        repairAllowed = true,
        mobileRepairAllowed = false,
        priceRatio = 0.05,
        laborHours = {repair = 2.0, replacement = 2.0}
    }
}

ADS_Components = {
    getComponentMaintenanceAssessment = function() return {requiresRepair = false} end,
    getComponentDefinition = function(componentId)
        return componentId == "radiator" and DEFINITION or nil
    end,
    getComponentState = function(_, componentId)
        return componentId == "radiator" and LIVE_STATE or nil
    end,
    getComponentStressRatio = function(state)
        if state == nil then
            return nil
        end
        local resource = math.clamp(tonumber(state.resource) or 0, 0, 1)
        return math.clamp(
            (tonumber(state.stress) or 0) / math.max(resource, 0.10),
            0,
            1
        )
    end,
    getApplicableComponents = function()
        return {DEFINITION}
    end,
    createComponentSnapshot = function()
        return {}
    end,
    hasComponent = function()
        return false
    end,
    isApplicable = function()
        return false
    end,
    APPLICABILITY = {
        PTO = "pto"
    },
    raiseDirty = function()
        return false
    end,
    SYSTEMS_BY_ID = {
        cooling = {id = "cooling", name = "ads_spec_system_cooling"}
    }
}

ADS_VehiclePerformance = {
    ConditionRegistry = {
        RADIATOR_FAILURE = {kind = "component", componentId = "radiator"}
    },
    CONDITION_KINDS = {COMPONENT = "component"},
    raiseDirty = function()
        return false
    end,
    createEffectSnapshot = function()
        return {}
    end
}

dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Maintenance.lua")

ADS_Consumables = {
    isConsumableApplicable = function()
        return false
    end,
    canTopUpFluid = function()
        return true
    end,
    getConsumableKind = function()
        return "filter"
    end
}

dofile("gui/dialogs/ADS_MaintenanceLogDialog.lua")
dofile("gui/elements/ADS_ConsumableTooltip.lua")
dofile("gui/dialogs/workshop/ADS_WorkshopDialog.lua")

local M = ADS_Maintenance
local LEVELS = M.INSPECTION_LEVELS
local PROCEDURES = M.PROCEDURE_TYPES
local DEALER = AdvancedDamageSystem.WORKSHOP.DEALER
local MOBILE = AdvancedDamageSystem.WORKSHOP.MOBILE

local function serializeSnapshot(snapshot)
    return table.concat({
        "2",
        tostring(snapshot.level or 0),
        ADS_Utils.encodeOptionalFloat(snapshot.condition),
        ADS_Utils.encodeOptionalFloat(snapshot.service),
        ADS_Utils.encodeDelimitedString(
            ADS_Utils.serializeBreakdowns(snapshot.breakdowns or {})
        ),
        ADS_Utils.encodeDelimitedString(
            ADS_Utils.serializeConsumablesSnapshot(snapshot.consumables)
        ),
        ADS_Utils.encodeDelimitedString(
            ADS_Utils.serializeComponentSnapshot(snapshot.components)
        )
    }, "|")
end

local function makeInspectionEntry(id, hours, snapshot)
    return {
        id = id,
        type = AdvancedDamageSystem.STATUS.INSPECTION,
        optionOne = "standard",
        inspectionLevel = snapshot.level,
        inspectionSnapshot = serializeSnapshot(snapshot),
        isVisible = true,
        isCompleted = true,
        isLegacyEntry = false,
        date = {day = 15, month = 3, year = 2027},
        conditionData = {operatingHours = hours}
    }
end

local function makeWorkEntry(id, hours, procedureType, targetId, conditionData)
    conditionData = conditionData or {}
    conditionData.operatingHours = hours
    return {
        id = id,
        type = AdvancedDamageSystem.STATUS.MAINTENANCE,
        optionOne = procedureType,
        procedureType = procedureType,
        targetId = targetId,
        isVisible = true,
        isCompleted = true,
        isLegacyEntry = false,
        date = {day = 16, month = 3, year = 2027},
        conditionData = conditionData
    }
end

local function makeVehicle(options)
    options = options or {}
    local vehicle = {
        spec_AdvancedDamageSystem = {
            maintenanceLog = options.log or {},
            realOperatingTime = 0,
            maintainability = 1,
            consumables = {},
            workshopType = options.workshopType or DEALER
        },
        isServer = true,
        age = 1,
        configurations = {},
        _hours = 0.05,
        _breakdowns = options.breakdowns or {}
    }
    function vehicle:getOperatingTime()
        return self._hours * 60 * 60 * 1000
    end
    function vehicle:getActiveBreakdowns()
        return self._breakdowns
    end
    function vehicle:getLastInspectionReport()
        return M.getLastInspectionReport(self)
    end
    function vehicle:getMotor()
        return nil
    end
    function vehicle:getPrice()
        return 100000
    end
    return vehicle
end

local function componentState(resource, stress)
    return {
        radiator = {
            resource = resource,
            stress = stress,
            efficiency = 0.9,
            breakdownProgress = 0,
            partType = "oem",
            resourceState = "good"
        }
    }
end

local function makeInspectedVehicle(level, resource, stress, breakdowns)
    return makeVehicle({
        log = {
            makeInspectionEntry(1, 5.0, {
                level = level,
                condition = 0.85,
                service = 0.9,
                breakdowns = breakdowns or {},
                consumables = {},
                components = componentState(resource, stress)
            })
        }
    })
end

local function buildRows(vehicle)
    local dialog = {
        vehicle = vehicle,
        workshopType = DEALER,
        defaultConsumableQuality = "ORIGINAL",
        defaultComponentQuality = AdvancedDamageSystem.PART_TYPES.OEM,
        orderQualityById = {}
    }
    -- The real dialog resolves its methods through the class metatable.
    setmetatable(dialog, {__index = ADS_WorkshopDialog})
    ADS_WorkshopDialog.buildServiceData(dialog)
    return dialog
end

local function findRow(rows, id)
    for _, row in ipairs(rows or {}) do
        if row.componentId == id then
            return row
        end
    end
    return nil
end

local function repairCheck(vehicle, workshopType)
    return M.validateWorkOrderProcedure(vehicle, {
        type = PROCEDURES.REPAIR_COMPONENT,
        targetId = "radiator"
    }, workshopType)
end

local function assertRepairRestriction(vehicle, expected)
    local quote = M.quoteProcedure(vehicle, {
        type = PROCEDURES.REPAIR_COMPONENT,
        targetId = "radiator"
    }, DEALER)
    assertEqual(quote.allowed, false, "the detailed repair refusal still blocks the work")
    assertEqual(quote.reason, "repairNotAllowed", "the public refusal code stays compatible")
    assertEqual(quote.reasonArgs.repairRestriction, expected, "the quote identifies the actual repair restriction")
end

-- ==========================================================
--       THE FULL DIAGNOSTICS REVEALS THE LOAD AND THE WORK
-- ==========================================================

local revealedHigh = makeInspectedVehicle(LEVELS.COMPONENTS, 0.8, 0.7)
local report = M.getConfirmedData(revealedHigh)
local statusId, trigger = M.getConfirmedComponentStatus(report, "radiator")
assertEqual(
    statusId,
    M.COMPONENT_STATUS.PREVENTIVE_REPAIR,
    "a load near the failure threshold is a preventive repair"
)
assertEqual(
    trigger,
    M.STATUS_TRIGGERS.STRESS,
    "the finding behind the status is the accumulated load"
)
assertTrue(
    M.hasRevealedStressFinding(revealedHigh, "radiator", report),
    "a revealed high load opens the repair"
)
assertTrue(
    (repairCheck(revealedHigh, DEALER)),
    "the work order accepts the load repair without a breakdown"
)
local revealedRow = findRow(buildRows(revealedHigh).repairData, "radiator")
assertEqual(
    revealedRow.componentStatus,
    M.COMPONENT_STATUS.PREVENTIVE_REPAIR,
    "the workshop card shows the preventive repair status"
)
assertEqual(
    revealedRow.detailDescription,
    "The part is close to failure. Repair is required.",
    "the card states that the repair is required"
)

local revealedBand = makeInspectedVehicle(LEVELS.COMPONENTS, 0.8, 0.5)
local bandReport = M.getConfirmedData(revealedBand)
statusId, trigger = M.getConfirmedComponentStatus(bandReport, "radiator")
assertEqual(
    statusId,
    M.COMPONENT_STATUS.ATTENTION,
    "a load above the attention band is monitored"
)
assertEqual(
    trigger,
    M.STATUS_TRIGGERS.STRESS,
    "the monitored finding is the accumulated load"
)
assertTrue(
    M.hasRevealedStressFinding(revealedBand, "radiator", bandReport),
    "a revealed load band opens the repair"
)
assertEqual(
    findRow(buildRows(revealedBand).repairData, "radiator").detailDescription,
    "There are early signs of failure. Preventive repair is recommended.",
    "the card hints at the failure and names the preventive repair"
)

-- ==========================================================
--     LOWER INSPECTION LEVELS AND CALM LOAD STAY CLOSED
-- ==========================================================

local hiddenLoad = makeInspectedVehicle(LEVELS.CONSUMABLES, 0.8, 0.7)
local hiddenReport = M.getConfirmedData(hiddenLoad)
statusId, trigger = M.getConfirmedComponentStatus(hiddenReport, "radiator")
assertEqual(
    statusId,
    M.COMPONENT_STATUS.NORMAL,
    "a standard inspection reports no load finding"
)
assertEqual(
    trigger,
    nil,
    "no load finding exists below the full diagnostics"
)
assertEqual(
    M.hasRevealedStressFinding(hiddenLoad, "radiator", hiddenReport),
    false,
    "a hidden load does not unlock the repair"
)
assertEqual(
    (repairCheck(hiddenLoad, DEALER)),
    false,
    "the work order rejects the repair for an undiscovered load"
)

local unknown = makeVehicle({})
assertEqual(
    M.hasRevealedStressFinding(unknown, "radiator", M.getConfirmedData(unknown)),
    false,
    "an uninspected component unlocks nothing"
)

local calm = makeInspectedVehicle(LEVELS.COMPONENTS, 0.8, 0.2)
assertEqual(
    M.hasRevealedStressFinding(calm, "radiator", M.getConfirmedData(calm)),
    false,
    "a calm load unlocks nothing"
)
assertEqual(
    findRow(buildRows(calm).repairData, "radiator").componentStatus,
    M.COMPONENT_STATUS.NORMAL,
    "a calm load needs no work"
)

local worn = makeInspectedVehicle(LEVELS.COMPONENTS, 0.35, 0.0)
local wornReport = M.getConfirmedData(worn)
statusId, trigger = M.getConfirmedComponentStatus(wornReport, "radiator")
assertEqual(
    statusId,
    M.COMPONENT_STATUS.ATTENTION,
    "a worn resource is monitored"
)
assertEqual(
    trigger,
    M.STATUS_TRIGGERS.RESOURCE,
    "the monitored finding is the wear"
)
assertEqual(
    M.hasRevealedStressFinding(worn, "radiator", wornReport),
    false,
    "wear alone unlocks nothing"
)
assertEqual(
    findRow(buildRows(worn).repairData, "radiator").detailDescription,
    "The component should be monitored because its resource is approaching a service threshold.",
    "the wear card keeps the monitoring text"
)

-- ==========================================================
--        AN ACTIVE FAULT KEEPS REPAIRING THE COMPONENT
-- ==========================================================

local faultBreakdowns = {
    RADIATOR_FAILURE = {
        componentId = "radiator",
        breakdownProgress = 0.5,
        isVisible = true
    }
}
local faultVehicle = makeInspectedVehicle(
    LEVELS.COMPONENTS,
    0.8,
    0.2,
    faultBreakdowns
)
faultVehicle._breakdowns = faultBreakdowns
assertTrue(
    (repairCheck(faultVehicle, DEALER)),
    "an active fault keeps the repair available"
)
local faultRow = findRow(buildRows(faultVehicle).repairData, "radiator")
assertEqual(
    faultRow.componentStatus,
    M.COMPONENT_STATUS.FAULT,
    "the workshop card shows the fault"
)
local resolvedFaultVehicle = makeInspectedVehicle(
    LEVELS.COMPONENTS,
    0.8,
    0.2,
    faultBreakdowns
)
assertEqual(
    (repairCheck(resolvedFaultVehicle, DEALER)),
    false,
    "an eliminated fault leaves nothing to repair"
)

-- ==========================================================
--          THE WORKSHOP AND CONDITION LIMITS ARE KEPT
-- ==========================================================

local limited = makeInspectedVehicle(LEVELS.COMPONENTS, 0.8, 0.7)
LIVE_STATE.resource = 0.2
assertRepairRestriction(limited, "componentTooWorn")
assertEqual(
    (repairCheck(limited, DEALER)),
    false,
    "the repair floor is kept for the load reason"
)
LIVE_STATE.resource = 0.8
DEFINITION.workshop.repairAllowed = false
assertRepairRestriction(limited, "componentNotRepairable")
assertEqual(
    (repairCheck(limited, DEALER)),
    false,
    "a repair-averse component keeps its limit"
)
DEFINITION.workshop.repairAllowed = true
local originalMinimumResource = ADS_Config.MAINTENANCE.COMPONENT_MIN_REPAIR_RESOURCE
ADS_Config.MAINTENANCE.COMPONENT_MIN_REPAIR_RESOURCE = 0.85
assertRepairRestriction(limited, "componentTooWorn")
ADS_Config.MAINTENANCE.COMPONENT_MIN_REPAIR_RESOURCE = originalMinimumResource
limited._breakdowns = {RADIATOR_FAILURE = {componentId = "radiator", breakdownProgress = 1.0}}
assertRepairRestriction(limited, "componentTerminalDamage")
limited._breakdowns = {}
assertEqual(
    (repairCheck(limited, MOBILE)),
    false,
    "the mobile workshop keeps its limit"
)

-- ==========================================================
--   A WORKSHOP MEASUREMENT COUNTS AS REVEALED KNOWLEDGE
-- ==========================================================

local usedPart = makeVehicle({
    log = {
        makeInspectionEntry(1, 5.0, {
            level = LEVELS.COMPONENTS,
            condition = 0.85,
            service = 0.9,
            breakdowns = {},
            consumables = {},
            components = componentState(0.8, 0.0)
        }),
        makeWorkEntry(2, 5.1, PROCEDURES.REPLACE_COMPONENT, "radiator", {
            components = componentState(0.6, 0.55)
        })
    }
})
statusId, trigger = M.getConfirmedComponentStatus(
    M.getConfirmedData(usedPart),
    "radiator"
)
assertEqual(
    trigger,
    M.STATUS_TRIGGERS.STRESS,
    "an installed part carries its known load"
)
assertTrue(
    M.hasRevealedStressFinding(usedPart, "radiator", M.getConfirmedData(usedPart)),
    "a known load of a workshop part opens the repair"
)

local usedPartBasic = makeVehicle({
    log = {
        makeInspectionEntry(1, 5.0, {
            level = LEVELS.CONSUMABLES,
            condition = 0.85,
            service = 0.9,
            breakdowns = {},
            consumables = {},
            components = componentState(0.8, 0.0)
        }),
        makeWorkEntry(2, 5.1, PROCEDURES.REPLACE_COMPONENT, "radiator", {
            components = componentState(0.6, 0.55)
        })
    }
})
assertEqual(
    M.hasRevealedStressFinding(
        usedPartBasic,
        "radiator",
        M.getConfirmedData(usedPartBasic)
    ),
    false,
    "without the full diagnostics the load is not a workshop finding"
)

-- ==========================================================
--     APPROXIMATE INSPECTION BARS ALIGN WITH 20% BANDS
-- ==========================================================

for _, bandCase in ipairs({
    {value = 0.00, displayValue = 0.0, colorIndex = 1, statusId = M.COMPONENT_STATUS.REPLACEMENT},
    {value = 0.15, displayValue = 0.2, colorIndex = 1, statusId = M.COMPONENT_STATUS.REPLACEMENT},
    {value = 0.20, displayValue = 0.2, colorIndex = 1, statusId = M.COMPONENT_STATUS.REPLACEMENT},
    {value = 0.25, displayValue = 0.4, colorIndex = 2, statusId = M.COMPONENT_STATUS.ATTENTION},
    {value = 0.40, displayValue = 0.4, colorIndex = 2, statusId = M.COMPONENT_STATUS.NORMAL},
    {value = 0.45, displayValue = 0.6, colorIndex = 3, statusId = M.COMPONENT_STATUS.NORMAL},
    {value = 0.73, displayValue = 0.8, colorIndex = 4, statusId = M.COMPONENT_STATUS.NORMAL},
    {value = 0.87, displayValue = 1.0, colorIndex = 5, statusId = M.COMPONENT_STATUS.NORMAL},
    {value = 1.00, displayValue = 1.0, colorIndex = 5, statusId = M.COMPONENT_STATUS.NORMAL}
}) do
    local bandVehicle = makeInspectedVehicle(LEVELS.CONSUMABLES, bandCase.value, 0.0)
    local report = M.getConfirmedData(bandVehicle)
    local view = ADS_WorkshopDialog.getComponentStatusView(bandVehicle, report, "radiator")
    local resourceMetric = view.metrics[1]
    assertEqual(view.statusId, bandCase.statusId,
        string.format("standard band %.2f resolves expected status", bandCase.value))
    assertEqual(resourceMetric.barQuantized, true,
        string.format("standard band %.2f stays quantized", bandCase.value))
    assertTrue(math.abs(resourceMetric.displayValue - bandCase.displayValue) < 0.0001,
        string.format("workshop bar %.2f maps to %.1f (got %.1f)",
            bandCase.value, bandCase.displayValue, resourceMetric.displayValue))
    assertEqual(resourceMetric.barColorIndex, bandCase.colorIndex,
        string.format("workshop bar %.2f uses color %d", bandCase.value, bandCase.colorIndex))

    local logDialog = {
        vehicle = bandVehicle,
        selectedLogIndex = 1,
        getSelectedLogEntry = ADS_MaintenanceLogDialog.getSelectedLogEntry
    }
    ADS_MaintenanceLogDialog.rebuildVisibleLogData(logDialog)
    ADS_MaintenanceLogDialog.rebuildHistoricalData(logDialog)
    local logRow = logDialog.componentSections[1].items[1]
    assertTrue(math.abs(logRow.metrics[1].barValue - bandCase.displayValue) < 0.0001,
        string.format("log bar %.2f matches workshop %.1f (got %.1f)",
            bandCase.value, bandCase.displayValue, logRow.metrics[1].barValue))
end

print("ADS_RepairGateTest: PASS")

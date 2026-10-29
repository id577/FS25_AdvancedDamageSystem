-- Confirmed-data model tests for scripts/core/ADS_Maintenance.lua.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_ConfirmedDataTest.lua")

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

local COMPONENT_SYSTEMS = {
    radiator = "cooling",
    thermostat = "cooling",
    coolantPump = "cooling",
    coolingFanDrive = "cooling",
    alternator = "electrical"
}

ADS_Components = {
    getComponentDefinition = function(componentId)
        local systemId = COMPONENT_SYSTEMS[componentId]
        if systemId == nil then
            return nil
        end
        return { id = componentId, systemId = systemId }
    end,
    getComponentState = function()
        return nil
    end,
    createComponentSnapshot = function()
        return {}
    end,
    raiseDirty = function()
        return false
    end
}

ADS_VehiclePerformance = {
    ConditionRegistry = {
        RADIATOR_FAILURE = {kind = "component", componentId = "radiator"},
        THERMOSTAT_FAILURE = {kind = "component", componentId = "thermostat"}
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
local M = ADS_Maintenance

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
        optionOne = AdvancedDamageSystem.INSPECTION_TYPES.STANDARD,
        inspectionLevel = snapshot.level,
        inspectionSnapshot = serializeSnapshot(snapshot),
        isVisible = true,
        isCompleted = true,
        isLegacyEntry = false,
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
        conditionData = conditionData
    }
end

local function makeVehicle(options)
    local vehicle = {
        spec_AdvancedDamageSystem = {
            maintenanceLog = options.log or {},
            realOperatingTime = 0,
            engineTemperature = options.engineTemperature,
            transmissionTemperature = options.transmissionTemperature
        },
        isServer = true,
        age = 1,
        _hours = options.hours or 0,
        _breakdowns = options.breakdowns or {}
    }

    function vehicle:getOperatingTime()
        return self._hours * 60 * 60 * 1000
    end

    function vehicle:getActiveBreakdowns()
        return self._breakdowns
    end

    return vehicle
end

local function makeCompleteSnapshot(options)
    options = options or {}
    return {
        level = M.INSPECTION_LEVELS.COMPONENTS,
        condition = options.condition or 0.85,
        service = options.service or 0.9,
        breakdowns = options.breakdowns or {},
        consumables = options.consumables or {
            motorOil = {level = 0.6, quality = 0.9},
            oilFilter = {clogging = 0.4}
        },
        components = options.components or {
            radiator = {
                resource = 0.9,
                stress = 0.1,
                efficiency = 0.95,
                breakdownProgress = 0.0,
                partType = "oem",
                resourceState = "good"
            }
        }
    }
end

local function makeBaselineEntry(id, hours, conditionData)
    conditionData = conditionData or {}
    conditionData.operatingHours = hours
    return {
        id = id,
        type = AdvancedDamageSystem.STATUS.INSPECTION,
        optionOne = AdvancedDamageSystem.INSPECTION_TYPES.STANDARD,
        isVisible = false,
        isCompleted = true,
        isLegacyEntry = false,
        date = {day = 1, month = 8, year = 2027},
        conditionData = conditionData
    }
end

-- ==========================================================
--                INITIALIZATION BASELINE RECORD
-- ==========================================================

local baselineLog = {
    makeBaselineEntry(1, 5.0, {
        condition = 1.0,
        service = 1.0,
        components = {
            radiator = {
                resource = 0.8,
                stress = 0.2,
                efficiency = 0.9,
                breakdownProgress = 0,
                partType = "oem",
                resourceState = "good"
            }
        },
        consumables = {
            motorOil = {level = 0.9, quality = 1.0}
        },
        activeBreakdowns = {}
    })
}

local baselineVehicle = makeVehicle({hours = 5.05, log = baselineLog})
local baselineReport = M.getConfirmedData(baselineVehicle)
assertEqual(baselineReport.hasInspection, true, "baseline counts as the initial record")
assertEqual(baselineReport.hasData, true, "baseline provides the initial data")
assertEqual(
    baselineReport.latestInspection.level,
    0,
    "initial data has no inspection precision"
)
assertEqual(
    baselineReport.items.components.radiator.fields.resource,
    0.8,
    "baseline component state is confirmed"
)
assertEqual(
    baselineReport.items.components.radiator.sources.resource.level,
    0,
    "baseline source keeps zero precision"
)
assertEqual(
    baselineReport.items.consumables.motorOil.fields.quality,
    1.0,
    "baseline consumable state is confirmed"
)
assertEqual(
    baselineReport.condition,
    1.0,
    "baseline aggregate condition is confirmed"
)
assertEqual(
    baselineReport.inspectionStale,
    false,
    "a fresh baseline is not stale"
)
local baselineCondition, baselineExact = M.getLastInspectedCondition(baselineVehicle)
assertEqual(baselineCondition, 1.0, "aggregate condition comes from the baseline")
assertEqual(baselineExact, false, "initial data is not exact")
local baselineDate = M.getLastInspectionDate(baselineVehicle)
assertTrue(
    type(baselineDate) == "table" and baselineDate.year == 2027,
    "baseline date is reported as the last record"
)

baselineVehicle._hours = 6.0
local outdatedBaseline = M.getConfirmedData(baselineVehicle)
assertEqual(outdatedBaseline.inspectionStale, true, "baseline data can age")
assertEqual(
    outdatedBaseline.items.components.radiator.fields.resource,
    0.8,
    "aged baseline keeps its values"
)
assertEqual(
    outdatedBaseline.items.components.radiator.stale,
    true,
    "aged baseline is marked as outdated"
)
local agedCondition, _, agedStale = M.getLastInspectedCondition(baselineVehicle)
assertEqual(agedCondition, 1.0, "aged baseline condition survives")
assertEqual(agedStale, true, "aged baseline condition is marked stale")

-- A hidden fault must never be promoted from the baseline snapshot.
local hiddenFaultLog = {
    makeBaselineEntry(1, 5.0, {
        condition = 1.0,
        service = 1.0,
        components = {},
        consumables = {},
        activeBreakdowns = {
            THERMOSTAT_FAILURE = {
                componentId = "thermostat",
                breakdownProgress = 0.8,
                isVisible = false
            }
        }
    })
}
local hiddenFaultReport = M.getConfirmedData(makeVehicle({
    hours = 5.1,
    log = hiddenFaultLog
}))
assertNil(
    hiddenFaultReport.items.breakdowns.THERMOSTAT_FAILURE,
    "hidden faults stay hidden in the baseline data"
)

-- ==========================================================
--              CONFIRMED INSPECTION AND STALENESS
-- ==========================================================

local completeLog = {
    makeInspectionEntry(1, 10.0, makeCompleteSnapshot({
        breakdowns = {
            RADIATOR_FAILURE = {
                componentId = "radiator",
                breakdownProgress = 0.7,
                isVisible = true
            }
        }
    }))
}

local vehicle = makeVehicle({hours = 10.05, log = completeLog})
local report = M.getConfirmedData(vehicle)
assertEqual(report.hasInspection, true, "complete inspection is recognized")
assertEqual(report.hasData, true, "complete inspection provides data")
assertEqual(report.inspectionStale, false, "0.05 h after the inspection is fresh")
assertNear(report.inspectionStale and 1 or 0, 0, 0.0001, "fresh inspection flag")
assertNear(report.latestInspection.elapsedHours, 0.05, 0.0001, "elapsed hours")
assertEqual(report.condition, 0.85, "confirmed condition")
assertEqual(report.conditionExact, true, "complete inspection keeps exact condition")
assertTrue(report.items.breakdowns.RADIATOR_FAILURE ~= nil, "fault confirmed")
assertEqual(
    report.items.breakdowns.RADIATOR_FAILURE.source.kind,
    "inspection",
    "fault source is the inspection"
)
assertEqual(
    report.items.components.radiator.fields.resource,
    0.9,
    "component resource confirmed"
)
assertEqual(
    report.items.components.radiator.sources.resource.level,
    M.INSPECTION_LEVELS.COMPONENTS,
    "component source keeps the inspection level"
)
assertNear(
    report.items.components.radiator.freshness.elapsedHours,
    0.05,
    0.0001,
    "component age matches its source"
)

vehicle._hours = 11.0
local staleReport = M.getConfirmedData(vehicle)
assertEqual(staleReport.inspectionStale, true, "inspection becomes stale after 0.1 h")
assertEqual(
    staleReport.items.components.radiator.fields.resource,
    0.9,
    "stale data keeps the last confirmed value"
)
assertEqual(
    staleReport.items.components.radiator.stale,
    true,
    "stale data keeps a staleness mark"
)
assertEqual(
    staleReport.items.breakdowns.RADIATOR_FAILURE.present,
    true,
    "known fault stays known when data ages"
)
local conditionValue, conditionExact, conditionStale =
    M.getLastInspectedCondition(vehicle)
assertEqual(conditionValue, 0.85, "aggregate condition survives staleness")
assertEqual(conditionExact, true, "aggregate condition keeps its precision")
assertEqual(conditionStale, true, "aggregate condition is marked stale")

assertNear(M.getInspectionRecheckHours(), 0.1, 0.0001, "recheck threshold")

-- Reopening the workshop recomputes the same view without a new inspection.
vehicle._hours = 10.05
local reopenedReport = M.getConfirmedData(vehicle)
assertEqual(
    reopenedReport.items.components.radiator.fields.resource,
    0.9,
    "reopening keeps the confirmed measurement"
)
assertEqual(
    reopenedReport.latestInspection.entry,
    report.latestInspection.entry,
    "reopening keeps the same inspection record"
)

-- A short trip (0.08 operating hours) does not recommend a new inspection.
vehicle._hours = 10.08
local shortTripReport = M.getConfirmedData(vehicle)
assertEqual(
    shortTripReport.inspectionStale,
    false,
    "0.08 h after the inspection is still fresh"
)
assertEqual(
    shortTripReport.items.components.radiator.stale,
    false,
    "0.08 h does not mark the measurements as aged"
)

-- ==========================================================
--        DETAILED DIAGNOSTIC FOLLOWED BY VISUAL INSPECTION
-- ==========================================================

local visualAfterComplete = {
    makeInspectionEntry(1, 10.0, makeCompleteSnapshot({
        breakdowns = {
            RADIATOR_FAILURE = {
                componentId = "radiator",
                breakdownProgress = 0.7,
                isVisible = true
            }
        }
    })),
    makeInspectionEntry(2, 10.05, {
        level = M.INSPECTION_LEVELS.BREAKDOWNS,
        breakdowns = {
            THERMOSTAT_FAILURE = {
                componentId = "thermostat",
                breakdownProgress = 0.5,
                isVisible = true
            }
        },
        consumables = {
            motorOil = {level = 0.1, quality = 0.1}
        },
        components = nil
    })
}

local visualVehicle = makeVehicle({hours = 10.1, log = visualAfterComplete})
local visualReport = M.getConfirmedData(visualVehicle)
assertEqual(
    visualReport.latestInspection.level,
    M.INSPECTION_LEVELS.BREAKDOWNS,
    "latest inspection is the visual one"
)
assertEqual(
    visualReport.items.components.radiator.fields.resource,
    0.9,
    "visual inspection keeps the detailed component measurement"
)
assertEqual(
    visualReport.items.components.radiator.sources.resource.level,
    M.INSPECTION_LEVELS.COMPONENTS,
    "kept measurement keeps its original precision level"
)
assertEqual(
    visualReport.items.consumables.motorOil.fields.level,
    0.6,
    "visual inspection does not overwrite measured consumable values"
)
assertEqual(
    visualReport.items.consumables.motorOil.sources.level.level,
    M.INSPECTION_LEVELS.COMPONENTS,
    "kept consumable keeps its original inspection level"
)
assertNil(
    visualReport.items.breakdowns.RADIATOR_FAILURE,
    "newer fault sweep removes an old finding"
)
assertTrue(
    visualReport.items.breakdowns.THERMOSTAT_FAILURE ~= nil,
    "visual inspection confirms its own findings"
)
assertEqual(visualReport.condition, 0.85, "condition survives a visual inspection")

-- ==========================================================
--                     COMPLETED WORK
-- ==========================================================

local workLog = {
    makeInspectionEntry(1, 10.0, makeCompleteSnapshot({
        breakdowns = {
            RADIATOR_FAILURE = {
                componentId = "radiator",
                breakdownProgress = 0.7,
                isVisible = true
            }
        },
        components = {
            radiator = {
                resource = 0.5,
                stress = 0.4,
                efficiency = 0.7,
                breakdownProgress = 0.9,
                partType = "oem",
                resourceState = "normal"
            }
        }
    })),
    makeWorkEntry(2, 10.2, M.PROCEDURE_TYPES.TOP_UP_FLUID, "motorOil", {
        consumables = {
            motorOil = {level = 1.0, quality = 0.55, clogging = 0.0}
        }
    }),
    makeWorkEntry(3, 10.2, M.PROCEDURE_TYPES.REPLACE_CONSUMABLE, "oilFilter", {
        consumables = {
            oilFilter = {clogging = 0.0}
        }
    }),
    makeWorkEntry(4, 10.2, M.PROCEDURE_TYPES.REPAIR_COMPONENT, "radiator", {
        selectedBreakdowns = {"RADIATOR_FAILURE"},
        components = {
            radiator = {
                resource = 0.5,
                stress = 0.0,
                efficiency = 0.7,
                breakdownProgress = 0.0,
                partType = "oem",
                resourceState = "normal"
            }
        }
    })
}

local workVehicle = makeVehicle({hours = 10.3, log = workLog})
local workReport = M.getConfirmedData(workVehicle)
local motorOil = workReport.items.consumables.motorOil
assertEqual(motorOil.fields.level, 1.0, "top-up confirms the achieved level")
assertEqual(
    motorOil.sources.level.kind,
    "work",
    "top-up level source is the completed work"
)
assertEqual(motorOil.fields.quality, 0.9, "top-up keeps the measured quality")
assertEqual(
    motorOil.sources.quality.kind,
    "inspection",
    "quality stays with the last inspection"
)
assertNear(
    motorOil.sources.level.operatingHours,
    10.2,
    0.0001,
    "work source keeps its operating hours"
)
assertEqual(
    workReport.items.consumables.oilFilter.fields.clogging,
    0.0,
    "filter replacement confirms the replaced filter condition"
)
assertEqual(
    workReport.items.consumables.oilFilter.sources.clogging.kind,
    "work",
    "filter condition source is the replacement"
)
local radiator = workReport.items.components.radiator
assertEqual(radiator.fields.stress, 0.0, "repair confirms the stress reset")
assertEqual(radiator.sources.stress.kind, "work", "stress source is the repair")
assertEqual(
    radiator.fields.resource,
    0.5,
    "repair does not invent a new resource measurement"
)
assertEqual(
    radiator.sources.resource.level,
    M.INSPECTION_LEVELS.COMPONENTS,
    "resource keeps its inspection source"
)
assertNil(
    workReport.items.breakdowns.RADIATOR_FAILURE,
    "repair confirms the fault was eliminated"
)

-- ==========================================================
--      COMPONENT REPLACEMENT CONFIRMS THE AGGREGATE CONDITION
-- ==========================================================

-- The stored post-work condition of a replacement is the workshop's own
-- confirmation, so the report updates immediately instead of waiting for a
-- new inspection. A repair does not change the aggregate and must not
-- promote the reading captured while the work was running.
local replacementLog = {
    makeInspectionEntry(1, 10.0, makeCompleteSnapshot({
        condition = 0.60,
        service = 0.70,
        components = {
            radiator = {
                resource = 0.40,
                stress = 0.30,
                efficiency = 0.60,
                breakdownProgress = 0.2,
                partType = "oem",
                resourceState = "bad"
            }
        }
    })),
    makeWorkEntry(2, 10.1, M.PROCEDURE_TYPES.REPLACE_COMPONENT, "radiator", {
        condition = 0.95,
        components = {
            radiator = {
                resource = 1.0,
                stress = 0.0,
                efficiency = 1.0,
                breakdownProgress = 0.0,
                partType = "oem",
                resourceState = "excellent"
            }
        }
    })
}

local replacementVehicle = makeVehicle({hours = 10.15, log = replacementLog})
local replacementReport = M.getConfirmedData(replacementVehicle)
assertEqual(
    replacementReport.condition,
    0.95,
    "a replacement confirms the post-work aggregate condition"
)
assertEqual(
    replacementReport.conditionSource.kind,
    "work",
    "the aggregate condition source is the replacement"
)
assertEqual(
    replacementReport.conditionExact,
    true,
    "a work-confirmed condition keeps full precision"
)
assertEqual(
    replacementReport.conditionStale,
    false,
    "a fresh work confirmation is not stale"
)
local replacementCondition, replacementExact =
    M.getLastInspectedCondition(replacementVehicle)
assertEqual(
    replacementCondition,
    0.95,
    "the workshop reader returns the work-confirmed condition"
)
assertEqual(
    replacementExact,
    true,
    "the workshop reader keeps the work-confirmed precision"
)

local repairOnlyLog = {
    makeInspectionEntry(1, 10.0, makeCompleteSnapshot({condition = 0.60})),
    makeWorkEntry(2, 10.1, M.PROCEDURE_TYPES.REPAIR_COMPONENT, "radiator", {
        condition = 0.90,
        components = {
            radiator = {
                resource = 0.5,
                stress = 0.0
            }
        }
    })
}
local repairOnlyVehicle = makeVehicle({hours = 10.15, log = repairOnlyLog})
assertEqual(
    M.getConfirmedData(repairOnlyVehicle).condition,
    0.60,
    "a repair keeps the measured aggregate condition"
)

local clientReplacementLog = {}
for index, entry in ipairs(replacementLog) do
    clientReplacementLog[index] = ADS_Utils.deserializeMaintenanceLogEntry(
        ADS_Utils.serializeMaintenanceLogEntry(entry)
    )
end
local clientReplacementReport = M.getConfirmedData(makeVehicle({
    hours = 10.15,
    log = clientReplacementLog
}))
assertEqual(
    clientReplacementReport.condition,
    0.95,
    "clients receive the work-confirmed aggregate condition"
)

-- ==========================================================
--          CANCELLED, LEGACY AND FAILED DATA ARE IGNORED
-- ==========================================================

local cancelledInspection = makeInspectionEntry(1, 10.0, makeCompleteSnapshot())
cancelledInspection.isCompleted = false
local legacyInspection = makeInspectionEntry(2, 10.0, makeCompleteSnapshot())
legacyInspection.isLegacyEntry = true
local cancelledWork = makeWorkEntry(
    3,
    10.1,
    M.PROCEDURE_TYPES.REPLACE_CONSUMABLE,
    "oilFilter",
    {consumables = {oilFilter = {clogging = 0.0}}}
)
cancelledWork.isCompleted = false

local ignoredVehicle = makeVehicle({hours = 10.2, log = {
    cancelledInspection,
    legacyInspection,
    cancelledWork
}})
local ignoredReport = M.getConfirmedData(ignoredVehicle)
assertEqual(
    ignoredReport.hasData,
    false,
    "incomplete, legacy and failed records are not confirmed data"
)
assertNil(
    ignoredReport.items.consumables.oilFilter,
    "cancelled work does not confirm its target"
)

-- ==========================================================
--              LIVE VISIBLE AND HIDDEN FAULTS
-- ==========================================================

local liveVehicle = makeVehicle({
    hours = 10.0,
    breakdowns = {
        RADIATOR_FAILURE = {
            componentId = "radiator",
            breakdownProgress = 0.6,
            isVisible = true
        },
        THERMOSTAT_FAILURE = {
            componentId = "thermostat",
            breakdownProgress = 0.3,
            isVisible = false
        }
    }
})
local liveReport = M.getConfirmedData(liveVehicle)
assertTrue(
    liveReport.items.breakdowns.RADIATOR_FAILURE ~= nil,
    "visible live fault is player knowledge"
)
assertEqual(
    liveReport.items.breakdowns.RADIATOR_FAILURE.source.kind,
    "live",
    "live fault keeps a live source"
)
assertEqual(
    liveReport.items.breakdowns.RADIATOR_FAILURE.freshness.stale,
    false,
    "live fault is considered current"
)
assertNil(
    liveReport.items.breakdowns.THERMOSTAT_FAILURE,
    "hidden fault is never exposed"
)

-- ==========================================================
--            PLAYER-VISIBLE OVERHEAT SYMPTOM MARK
-- ==========================================================

local overheatingVehicle = makeVehicle({
    hours = 10.0,
    log = completeLog,
    engineTemperature = 130,
    transmissionTemperature = 120
})
local overheatingReport = M.getConfirmedData(overheatingVehicle)
assertEqual(
    overheatingReport.recheckSystems.cooling,
    true,
    "engine overheat marks the cooling system for recheck"
)
assertEqual(
    overheatingReport.recheckSystems.transmission,
    true,
    "transmission overheat marks the transmission for recheck"
)
assertEqual(
    overheatingReport.items.components.radiator.requiresRecheck,
    true,
    "affected component needs a fresh check"
)

-- ==========================================================
--        SERVER / CLIENT VIEW CONSISTENCY AFTER SYNC
-- ==========================================================

local clientLog = {}
for index, entry in ipairs(workLog) do
    local serialized = ADS_Utils.serializeMaintenanceLogEntry(entry)
    clientLog[index] = ADS_Utils.deserializeMaintenanceLogEntry(serialized)
end
local clientVehicle = makeVehicle({hours = 10.3, log = clientLog})
local clientReport = M.getConfirmedData(clientVehicle)
assertEqual(
    clientReport.items.consumables.motorOil.fields.level,
    1.0,
    "client sees the work-confirmed level"
)
assertEqual(
    clientReport.items.consumables.motorOil.sources.quality.kind,
    "inspection",
    "client keeps the inspection source for quality"
)
assertEqual(
    clientReport.items.components.radiator.fields.stress,
    0.0,
    "client sees the repaired component stress"
)
assertNil(
    clientReport.items.breakdowns.RADIATOR_FAILURE,
    "client sees the confirmed fault elimination"
)
assertEqual(
    clientReport.condition,
    0.85,
    "client sees the confirmed aggregate condition"
)

-- ==========================================================
--          INITIALIZATION CREATES THE BASELINE RECORD
-- ==========================================================

g_currentMission = {
    environment = {
        currentDayInPeriod = 1,
        currentPeriod = 8,
        currentYear = 2027
    }
}

local initVehicle = makeVehicle({hours = 5.0})
local initSpec = initVehicle.spec_AdvancedDamageSystem
initSpec.consumables = {
    motorOil = {level = 0.9, quality = 1.0},
    oilFilter = {clogging = 0.0},
    battery = {health = 1.0, charge = 1.0}
}
initSpec.components = {
    radiator = {
        resource = 0.9,
        stress = 0.1,
        efficiency = 0.95,
        partType = "oem",
        resourceState = "good"
    }
}
initSpec.activeBreakdowns = {}
initSpec.activeIndicators = {}
initSpec.pendingSelectedBreakdowns = {}
initSpec.reliability = 1
initSpec.maintainability = 1
initSpec.batterySoc = 1
initSpec.year = 1
function initVehicle:getConditionLevel()
    return 1.0
end
function initVehicle:addEntryToMaintenanceLog(...)
    return M.addEntryToMaintenanceLog(self, ...)
end
local originalCreateComponentSnapshot = ADS_Components.createComponentSnapshot
ADS_Components.createComponentSnapshot = function(vehicle)
    return vehicle.spec_AdvancedDamageSystem.components or {}
end

M.initializeState(initVehicle)
assertEqual(
    #initSpec.maintenanceLog,
    0,
    "initializeState only prepares the log"
)
M.ensureBaselineLogEntry(initVehicle)
ADS_Components.createComponentSnapshot = originalCreateComponentSnapshot

assertEqual(
    #initSpec.maintenanceLog,
    1,
    "initialization creates exactly one baseline record"
)
local initializedEntry = initSpec.maintenanceLog[1]
assertEqual(
    initializedEntry.type,
    AdvancedDamageSystem.STATUS.INSPECTION,
    "baseline record is an inspection record"
)
assertEqual(initializedEntry.isVisible, false, "baseline record stays hidden")
assertEqual(
    initializedEntry.conditionData.operatingHours,
    5.0,
    "baseline record captures the operating hours at initialization"
)
local initializedReport = M.getConfirmedData(initVehicle)
assertEqual(
    initializedReport.items.components.radiator.fields.resource,
    0.9,
    "immediately after initialization the confirmed data is available"
)
assertEqual(
    initializedReport.latestInspection.entry,
    initializedEntry,
    "the baseline is the first confirmed source"
)

-- ==========================================================
--        INCOMPLETE INITIAL RECORD IS REBUILT ON LOAD
-- ==========================================================

local incompleteVehicle = makeVehicle({hours = 5.2})
local incompleteSpec = incompleteVehicle.spec_AdvancedDamageSystem
incompleteSpec.components = {
    radiator = {
        resource = 0.9,
        stress = 0.1,
        efficiency = 0.95,
        partType = "oem",
        resourceState = "good"
    }
}
incompleteSpec.consumables = {battery = {health = 1.0, charge = 1.0}}
incompleteSpec.activeBreakdowns = {}
incompleteSpec.maintenanceLog = {
    makeBaselineEntry(1, 5.0, {
        condition = 0.8,
        service = 1.0,
        components = {},
        consumables = {},
        activeBreakdowns = {}
    })
}
function incompleteVehicle:getConditionLevel()
    return 0.8
end
local snapshotOverride = ADS_Components.createComponentSnapshot
ADS_Components.createComponentSnapshot = function(vehicle)
    return vehicle.spec_AdvancedDamageSystem.components
end
M.ensureBaselineLogEntry(incompleteVehicle)
ADS_Components.createComponentSnapshot = snapshotOverride

assertEqual(
    incompleteSpec.maintenanceLog[1].conditionData.components.radiator.resource,
    0.9,
    "an incomplete initial record is rebuilt from the finalized state"
)
assertEqual(
    incompleteSpec.maintenanceLog[1].conditionData.operatingHours,
    5.2,
    "the rebuilt initial record uses the current counter"
)

-- ==========================================================
--            INITIAL RECORD ACCESSOR FOR THE LOG VIEW
-- ==========================================================

assertEqual(
    M.getBaselineLogEntry(initVehicle),
    initializedEntry,
    "the initialization record is exposed to the log view"
)
assertNil(
    M.getBaselineLogEntry(vehicle),
    "a vehicle whose first record is an inspection has no initialization record"
)
assertNil(
    M.getBaselineLogEntry(makeVehicle({hours = 0})),
    "an empty log has no initialization record"
)

-- Old manual receipts with incidental snapshots must never update inspection
-- knowledge, including component measurements unrelated to the player's work.
table.insert(initSpec.maintenanceLog, {
    id = 2, type = AdvancedDamageSystem.STATUS.MAINTENANCE,
    isManualService = true, isVisible = true, isCompleted = true,
    procedureType = M.PROCEDURE_TYPES.REPLACE_COMPONENT, targetId = "radiator",
    conditionData = {operatingHours = 5.0, components = {radiator = {resource = 0.1}}}
})
local afterManualWork = M.getConfirmedData(initVehicle)
assertEqual(afterManualWork.items.components.radiator.fields.resource, 0.9,
    "manual receipts cannot promote incidental snapshots into inspection measurements")
assertEqual(afterManualWork.latestInspection.entry, initializedEntry,
    "manual receipts leave the last inspection source unchanged")

print("ADS_ConfirmedDataTest: PASS")

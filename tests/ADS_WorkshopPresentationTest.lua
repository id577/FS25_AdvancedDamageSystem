-- Workshop dialog assembly tests. They verify what the player actually gets
-- in the component and consumable cards for the confirmed-data scenarios.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_WorkshopPresentationTest.lua")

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

local function assertContains(haystack, needle, message)
    if type(haystack) ~= "string"
        or string.find(haystack, needle, 1, true) == nil then
        error(string.format(
            "%s: expected %q to contain %q",
            message,
            tostring(haystack),
            tostring(needle)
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
    TRANSMISSION_TYPES = {
        MANUAL_POWERSHIFT = "manual_powershift",
        POWERSHIFT = "powershift",
        AUTOMATIC = "automatic",
        VARIABLE = "variable"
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

local COMPONENT_DEFINITIONS = {
    radiator = {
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
}

ADS_Components = {
    getComponentMaintenanceAssessment = function() return {requiresRepair = false} end,
    getComponentDefinition = function(componentId)
        return COMPONENT_DEFINITIONS[componentId]
    end,
    getComponentState = function(_, componentId)
        if COMPONENT_DEFINITIONS[componentId] == nil then
            return nil
        end
        return {
            resource = 0.8,
            stress = 0.2,
            efficiency = 0.9,
            partType = "oem",
            installed = true
        }
    end,
    -- Mirrors ADS_Components.getComponentStressRatio.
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
        return {COMPONENT_DEFINITIONS.radiator}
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
    end,
    getGearStageEffectSupport = function(vehicle)
        return vehicle._gearStageEffectSupported == true
    end,
    getUnavailableGearStages = function(stageCount, value)
        stageCount = math.max(math.floor(tonumber(stageCount) or 0), 0)
        value = math.clamp(tonumber(value) or 0, 0, 1)
        local blockedCount = value >= 1 and stageCount
            or math.ceil(value * math.max(stageCount - 1, 0))
        local blocked = {}
        for index = 1, blockedCount do blocked[index] = index end
        return blocked
    end,
    estimateMaximumTransmissionLoss = function(activeEffects)
        local definitions = {
            {"TORQUE_CONVERTER_LOCKUP_SLIP_EFFECT", 0.6},
            {"TRANSMISSION_INTERNAL_DRAG_EFFECT", 0.6},
            {"DRIVE_AXLE_DRAG_EFFECT", 0.6},
            {"FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT", 1}
        }
        local total = 0
        for _, definition in ipairs(definitions) do
            local effect = activeEffects[definition[1]]
            if type(effect) == "table" and tonumber(effect.value) ~= nil then
                total = total + math.clamp(tonumber(effect.value), 0, 1) * definition[2]
            end
        end
        return math.clamp(total, 0, 1)
    end,
    estimateMaximumSpeed = function(factorySpeedMps, activeEffects)
        local factorySpeed = math.max(tonumber(factorySpeedMps) or 0, 0)
        local tuning = activeEffects.TRANSMISSION_RATIO_MODIFIER
        local metadata = type(tuning) == "table" and type(tuning.metadata) == "table"
            and tuning.metadata or {}
        local maxSpeed = math.max(tonumber(metadata.maxSpeed) or 0, 0)
        local maxSpeedLimit = math.max(
            tonumber(metadata.maxSpeedLimit)
                or ADS_Config.VEHICLE_PERFORMANCE.TRANSMISSION_RATIO_MAX_SPEED_INCREASE_LIMIT
                or 5,
            0
        )
        local lift = math.min(factorySpeed * maxSpeed, maxSpeedLimit / 3.6)
        local reductionEffect = activeEffects.MAX_SPEED_MODIFIER
        local reduction = type(reductionEffect) == "table"
            and tonumber(reductionEffect.value) or 0
        return (factorySpeed + lift) * (1 - math.clamp(reduction or 0, 0, 0.99))
    end
}

dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Maintenance.lua")

-- The size grade of the fixed-size consumables comes from the vehicle
-- profile; the workshop rows must carry the chip of the vehicle's own grade.
ADS_VehicleProfile = {
    getConsumableGrade = function(vehicle, consumableId)
        if consumableId == "airFilter" then return "M" end
        if consumableId == "battery" then return vehicle._batteryGrade or "M" end
        return nil
    end,
    getBatteryGradeCapacityAh = function(grade)
        return ({S = 110, M = 150, L = 225})[grade]
    end
}

dofile("scripts/core/ADS_Thermal.lua")
dofile("scripts/core/ADS_Electrical.lua")

ADS_Consumables = {
    getConsumableNameKey = function(_, _, defaultKey) return defaultKey end,
    getConsumableIcon = function(_, key) return "consumables/" .. key .. ".dds" end,
    OIL_TIERS = {
        LIZARD = 1, ORIGINAL = 2, PREMIUM = 3,
        [1] = "LIZARD", [2] = "ORIGINAL", [3] = "PREMIUM"
    },
    FLUID_KEYS = {motorOil = true},
    LUBRICATION_KEYS = {},
    REPLACEABLE_KEYS = {oilFilter = true, airFilter = true},
    isConsumableApplicable = function(_, consumableId)
        return consumableId == "oilFilter"
            or consumableId == "motorOil"
            or consumableId == "airFilter"
    end,
    getConsumableState = function(_, consumableId)
        return {level = 0.5, quality = 1, health = 1, clogging = 0, charge = 1}
    end,
    getTierIndex = function(tier)
        return tier ~= nil and ADS_Consumables.OIL_TIERS[string.upper(tostring(tier))]
            or nil
    end,
    getTierByIndex = function(tierIndex)
        return ADS_Consumables.OIL_TIERS[math.floor(tonumber(tierIndex) or 0)]
    end,
    getStateTier = function(state)
        if type(state) ~= "table" then return nil end
        local tierIndex = ADS_Consumables.getTierIndex(state.tier)
        return tierIndex ~= nil and ADS_Consumables.OIL_TIERS[tierIndex]
            or ADS_Consumables.getTierByIndex(state.tierIndex)
    end,
    canTopUpFluid = function()
        return true
    end,
    -- Mirrors ADS_Consumables.getConsumableKind for the applicable keys.
    getConsumableKind = function(consumableId)
        return consumableId == "motorOil" and "fluid" or "filter"
    end
}

dofile("gui/elements/ADS_VehicleSummaryTooltip.lua")
dofile("gui/dialogs/ADS_MaintenanceLogDialog.lua")
dofile("gui/elements/ADS_ConsumableTooltip.lua")
dofile("gui/dialogs/workshop/ADS_WorkshopDialog.lua")

local removedProviderCalls = 0
local providerRevision = ADS_Workshop.getRevision()
ADS_WorkshopDialog.registerOrderItemProvider("smokeRemovedProvider", {
    getItems = function()
        removedProviderCalls = removedProviderCalls + 1
        return {}
    end
})
assertEqual(ADS_Workshop.getRevision(), providerRevision + 1,
    "order item provider registration revises the open dialog context")
assertEqual(ADS_WorkshopDialog.unregisterOrderItemProvider("smokeRemovedProvider"), true,
    "order item provider removed")
assertEqual(ADS_Workshop.getRevision(), providerRevision + 2,
    "order item provider removal revises the open dialog context")
assertEqual(ADS_WorkshopDialog.unregisterOrderItemProvider("smokeRemovedProvider"), false,
    "missing order item provider rejected")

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
    local vehicle = {
        spec_AdvancedDamageSystem = {
            maintenanceLog = options.log or {},
            realOperatingTime = 0,
            maintainability = 1,
            engineTemperature = options.engineTemperature,
            transmissionTemperature = options.transmissionTemperature,
            consumables = {}
        },
        isServer = true,
        age = 1,
        configurations = {},
        _hours = options.hours or 0,
        _breakdowns = options.breakdowns or {},
        _motor = options.motor,
        _gearStageEffectSupported = options.gearStageEffectSupported,
        _batteryGrade = options.batteryGrade
    }

    function vehicle:getOperatingTime()
        return self._hours * 60 * 60 * 1000
    end

    function vehicle:getActiveBreakdowns()
        return self._breakdowns
    end

    function vehicle:getLastInspectionReport()
        return ADS_Maintenance.getLastInspectionReport(self)
    end

    function vehicle:getMotor()
        return self._motor
    end

    function vehicle:getPrice()
        return 100000
    end

    return vehicle
end

local function buildRows(vehicle)
    local dialog = {
        vehicle = vehicle,
        workshopType = AdvancedDamageSystem.WORKSHOP.DEALER,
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

-- Seeding groups are a display split within one inspection system.
;(function()
    local drill = makeVehicle({})
    local caps = {seeding = {}, tillageProfile = "discHarrow"}
    drill.spec_AdvancedDamageSystemImplement = {implementCapabilities = caps}
    local original = ADS_Components.getApplicableComponents
    local parts = {}
    local function add(id, assembly)
        local part = {id = id, name = id, systemId = "implementTillage", assemblyId = assembly,
            workshop = COMPONENT_DEFINITIONS.radiator.workshop}
        COMPONENT_DEFINITIONS[id] = part
        parts[#parts + 1] = part
    end
    add("harrowDiscs", "implementWorkingTools")
    add("implementHydraulicHoses", "implementHydraulics")
    add("implementFrame", "implementChassis")
    add("seedMeter", "implementSeeding")
    ADS_Components.getApplicableComponents = function() return parts end
    local originalApplicable = ADS_Consumables.isConsumableApplicable
    local originalGrease = ADS_Consumables.getRecommendedGreaseType
    ADS_Consumables.getRecommendedGreaseType = function() return "PREMIUM" end
    ADS_Consumables.isConsumableApplicable = function(vehicle, key)
        -- A stale third-party readout must not revive a retired menu row.
        if vehicle == drill then return key == "implementChainLubrication" or key == "seedMeterCleanliness" end
        return originalApplicable(vehicle, key)
    end
    local dialog = buildRows(drill)
    assertEqual(#dialog.maintenanceData, 1, "only chain grease is offered in the maintenance menu")
    assertEqual(dialog.maintenanceData[1].consumableKey, "implementChainLubrication", "chain service remains listed")
    local groups = dialog.repairSections
    assertEqual(#groups, 3, "combined drill has three repair groups")
    assertEqual(groups[1].id, "implementWorkingTools", "soil tools first")
    assertEqual(#groups[2].items, 2, "frame and hydraulics together")
    assertEqual(groups[3].items[1].componentId, "seedMeter", "meter in seeding group")
    caps.tillageProfile = "none"
    assertEqual(#buildRows(drill).repairSections, 2, "no soil heading without a tillage profile")
    ADS_Components.getApplicableComponents = original
    ADS_Consumables.isConsumableApplicable = originalApplicable
    ADS_Consumables.getRecommendedGreaseType = originalGrease
    for _, part in ipairs(parts) do COMPONENT_DEFINITIONS[part.id] = nil end
end)()

-- Removing a cart item must not recycle its clicked cell while the engine
-- still handles the click, or disturb the selection of other repair works.
;(function()
    local savedSuperClass = ADS_WorkshopDialog.superClass
    ADS_WorkshopDialog.superClass = function() return {update = function() end} end
    local inClick, refreshes = false, 0
    local function refresh()
        assertEqual(inClick, false, "list refresh happens after the click returns")
        refreshes = refreshes + 1
    end
    local dialog = setmetatable({
        workshopType = AdvancedDamageSystem.WORKSHOP.DEALER,
        isDialogOpen = true,
        orderSelection = {removed = true, retained = true},
        orderQualityById = {removed = "OEM", retained = "PREMIUM"},
        lastObservedCompletedCount = 0, lastObservedPendingCount = 0,
        lastObservedLogCount = 0, lastObservedHoldKey = "",
        syncOrderControls = refresh, refreshOrderSummary = refresh,
        setupServiceLists = refresh, updateHeaderTime = refresh
    }, {__index = ADS_WorkshopDialog})
    inClick = true
    dialog:onClickRemoveOrder({adsOrderId = "removed"})
    inClick = false
    assertEqual(refreshes, 0, "click leaves list cells intact")
    assertEqual(dialog.orderSelection.removed, false, "selected item removed")
    assertEqual(dialog.orderSelection.retained, true, "other work remains selected")
    assertNil(dialog.orderQualityById.removed, "removed quality cleared")
    assertEqual(dialog.orderQualityById.retained, "PREMIUM", "other quality preserved")
    dialog:update(1)
    assertEqual(refreshes, 4, "next update refreshes cart and service lists")
    assertEqual(dialog.orderSelection.retained, true, "refresh retains other work")
    dialog:update(1)
    assertEqual(refreshes, 4, "refresh is not repeated each frame")
    ADS_WorkshopDialog.superClass = savedSuperClass
    print("ADS_WorkshopPresentation: safe cart removal passed")
end)()

local function findConsumableRow(rows, consumableId)
    local suffix = "consumables/" .. consumableId .. ".dds"
    for _, row in ipairs(rows or {}) do
        if type(row.icon) == "string" and row.icon == suffix then
            return row
        end
    end
    return nil
end

local function makeBaselineEntry(id, hours, conditionData)
    conditionData = conditionData or {}
    conditionData.operatingHours = hours
    return {
        id = id,
        type = AdvancedDamageSystem.STATUS.INSPECTION,
        optionOne = "standard",
        isVisible = false,
        isCompleted = true,
        isLegacyEntry = false,
        date = {day = 1, month = 8, year = 2027},
        conditionData = conditionData
    }
end

-- ==========================================================
--        INITIAL RECORD: DATA IS PRESENT AND ONLY AGES
-- ==========================================================

local freshVehicle = makeVehicle({
    hours = 0.05,
    log = {
        makeBaselineEntry(1, 0.0, {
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
                oilFilter = {clogging = 0.1},
                motorOil = {level = 0.9, quality = 1.0}
            },
            activeBreakdowns = {}
        })
    }
})
local freshDialog = buildRows(freshVehicle)
assertEqual(freshDialog.confirmedData.hasData, true, "initial data is available")
local radiatorRow = findRow(freshDialog.repairData, "radiator")
assertTrue(
    radiatorRow.status ~= "Not inspected",
    "the initialization record avoids an unknown state"
)
assertEqual(
    radiatorRow.freshness,
    "",
    "current initial data carries no freshness mark"
)
assertNil(
    radiatorRow.detailStaleText,
    "current initial data needs no stale footer"
)

-- The graded consumables carry their size chip next to the quality tier, and
-- the parts without a size grade stay without one.
local airFilterRow = findConsumableRow(freshDialog.maintenanceData, "airFilter")
assertTrue(airFilterRow ~= nil, "the graded air filter has a maintenance row")
assertEqual(airFilterRow.sizeBadge.text, "M", "the air filter row carries the size grade")
assertEqual(
    airFilterRow.tierBadge,
    nil,
    "an unseen air filter carries no quality tier"
)
assertNil(
    findConsumableRow(freshDialog.maintenanceData, "oilFilter").sizeBadge,
    "a filter without a size grade carries no size chip"
)

local agedVehicle = makeVehicle({
    hours = 1.0,
    log = freshVehicle.spec_AdvancedDamageSystem.maintenanceLog
})
local agedDialog = buildRows(agedVehicle)
local agedRadiator = findRow(agedDialog.repairData, "radiator")
assertEqual(
    agedRadiator.freshnessState,
    "stale",
    "initial data becomes outdated over time"
)
assertContains(
    agedRadiator.detailStaleText,
    "Data current as of",
    "outdated initial data shows when it was recorded"
)

-- ==========================================================
--        STALE DATA STILL SHOWN AND MARKED, NOT HIDDEN
-- ==========================================================

local staleLog = {
    makeInspectionEntry(1, 5.0, {
        level = ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS,
        condition = 0.85,
        service = 0.9,
        breakdowns = {
            RADIATOR_FAILURE = {
                componentId = "radiator",
                breakdownProgress = 0.7,
                isVisible = true
            }
        },
        consumables = {
            oilFilter = {clogging = 0.3},
            motorOil = {level = 0.7, quality = 0.8}
        },
        components = {
            radiator = {
                resource = 0.8,
                stress = 0.2,
                efficiency = 0.9,
                breakdownProgress = 0.7,
                partType = "oem",
                resourceState = "good"
            }
        }
    })
}

-- The fault is no longer active on the vehicle, so the only evidence left is
-- the older inspection record. The card must keep it and mark the age.
local staleVehicle = makeVehicle({
    hours = 6.0,
    log = staleLog
})
local staleDialog = buildRows(staleVehicle)
local staleRadiator = findRow(staleDialog.repairData, "radiator")
assertEqual(staleRadiator.componentStatus, "fault", "known fault is still shown")
assertEqual(staleRadiator.freshnessState, "stale", "known fault is marked as aged")
assertEqual(staleRadiator.freshness, "Outdated", "compact row shows the muted mark")
assertEqual(
    staleRadiator.detailMetrics[1].value,
    "80%",
    "stale measurement value stays on screen"
)
assertContains(
    staleRadiator.detailDescription,
    "Elimination has not been confirmed.",
    "an unconfirmed elimination is called out"
)
assertContains(
    staleRadiator.detailStaleText,
    "Data current as of",
    "card footer states the date and counter of the outdated data"
)
assertContains(
    staleRadiator.detailStaleText,
    "15 M3 2027",
    "card footer uses the source date"
)
local staleFilter = findConsumableRow(staleDialog.maintenanceData, "oilFilter")
assertTrue(staleFilter ~= nil, "consumable row exists")
assertEqual(
    staleFilter.status,
    "No action required",
    "stale consumable keeps its state instead of becoming unknown"
)
assertEqual(staleFilter.freshnessState, "stale", "stale consumable is marked")
assertContains(
    staleFilter.detailStaleText,
    "Data current as of",
    "stale consumable footer states when the data was recorded"
)

local overviewRows = {}
for _, section in ipairs(staleDialog.overviewSections) do
    for _, row in ipairs(section.items) do
        overviewRows[#overviewRows + 1] = row
    end
end
assertTrue(#overviewRows > 0, "overview is not hidden when data is stale")

-- ==========================================================
--     OVERVIEW SECTIONS FOLLOW THEIR CONTENT AND PERFORMANCE
-- ==========================================================

local function findOverviewSection(dialog, sectionId)
    for _, section in ipairs(dialog.overviewSections or {}) do
        if section.id == sectionId then
            return section
        end
    end
    return nil
end

assertTrue(
    findOverviewSection(staleDialog, "critical") ~= nil,
    "critical recommendations appear when faults exist"
)

local nominalVehicle = makeVehicle({
    hours = 0.05,
    log = {
        makeBaselineEntry(1, 0.0, {
            condition = 1.0,
            service = 1.0,
            components = {
                radiator = {
                    resource = 1.0,
                    stress = 0.0,
                    efficiency = 1.0,
                    breakdownProgress = 0,
                    partType = "oem",
                    resourceState = "excellent"
                }
            },
            consumables = {
                oilFilter = {clogging = 0.0},
                motorOil = {level = 1.0, quality = 1.0}
            },
            activeBreakdowns = {}
        })
    }
})
local nominalDialog = buildRows(nominalVehicle)
assertEqual(
    findOverviewSection(nominalDialog, "critical"),
    nil,
    "empty critical section is not created"
)
assertEqual(
    findOverviewSection(nominalDialog, "recommended"),
    nil,
    "empty recommended section is not created"
)
local performanceSection = findOverviewSection(nominalDialog, "performance")
assertTrue(performanceSection ~= nil, "performance section is present")
assertEqual(
    performanceSection.titleColor[1],
    0.455,
    "performance title uses the green section color"
)
assertContains(
    performanceSection.metaText,
    "Updated:",
    "section header shows the data age"
)
assertContains(
    performanceSection.metaText,
    "NOW",
    "fresh data is marked as NOW"
)
assertTrue(
    #performanceSection.items >= 2,
    "performance readings are split into several rows"
)
for _, performanceRow in ipairs(performanceSection.items) do
    assertEqual(
        performanceRow.isPerformanceRow,
        true,
        "performance rows use the compact template"
    )
    assertTrue(
        #performanceRow.performanceCells <= 2,
        "at most two readings per performance row"
    )
    assertTrue(
        #performanceRow.performanceCells >= 1,
        "performance row carries readings"
    )
end
assertTrue(
    performanceSection.items[1].performanceCells[1].icon ~= nil,
    "performance cells keep their icon"
)
assertTrue(
    performanceSection.items[1].performanceCells[1].description ~= nil,
    "performance cells keep their description"
)

-- The two-column overview reads like a book: the left column runs to its end
-- before the right one starts, and the split lands between vehicle systems so
-- the related readings share one column.
local resolvedNominalEntry = ADS_MaintenanceLogDialog.resolveHistoricalEntry(
    nominalVehicle,
    nominalVehicle:getLastInspectionReport().latestInspection.entry
)
local expectedLabels = {}
for _, spec in ipairs(ADS_MaintenanceLogDialog.buildHistoricalVehicleSpecs(
    nominalVehicle, resolvedNominalEntry, true)) do
    -- The stub i18n resolves to the fallback, which is the spec key itself.
    expectedLabels[#expectedLabels + 1] = spec.key
end
local readingOrder = {}
for _, performanceRow in ipairs(performanceSection.items) do
    readingOrder[#readingOrder + 1] = performanceRow.performanceCells[1].label
end
for _, performanceRow in ipairs(performanceSection.items) do
    if performanceRow.performanceCells[2] ~= nil then
        readingOrder[#readingOrder + 1] = performanceRow.performanceCells[2].label
    end
end
assertEqual(#readingOrder, #expectedLabels, "every reading appears exactly once")
for index = 1, #expectedLabels do
    assertEqual(readingOrder[index], expectedLabels[index],
        "the two-column overview keeps the reading order")
end
local firstRightCell = performanceSection.items[1].performanceCells[2]
if firstRightCell ~= nil then
    local lastLeftCell = performanceSection.items[#performanceSection.items].performanceCells[1]
    assertTrue(
        lastLeftCell.group ~= firstRightCell.group,
        "the column split lands between vehicle systems"
    )
end

assertContains(
    findOverviewSection(agedDialog, "performance").metaText,
    "ago",
    "outdated data age is shown in the section header"
)

-- ==========================================================
--     READINGS SHOW ONLY WHAT THE INSPECTION MEASURED
-- ==========================================================

local function makeMeasuredEntry(level, operatingHours)
    local entry = makeInspectionEntry(1, operatingHours, {
        level = level,
        condition = 1.0,
        service = 1.0,
        breakdowns = {},
        consumables = {},
        components = {}
    })
    entry.conditionData.activeEffects = {
        ENGINE_TORQUE_MODIFIER = {value = -0.1},
        FUEL_CONSUMPTION_MODIFIER = {value = 0.1},
        BRAKE_FORCE_MODIFIER = {value = -0.05},
        MAX_SPEED_MODIFIER = {value = 0.2}
    }
    entry.conditionData.batterySoc = 0.5
    return entry
end

local measuredVehicle = makeVehicle({
    hours = 5.5,
    motor = {peakMotorPower = 82, maxForwardSpeedOrigin = 15, forwardGears = {}}
})

local function specIsMeasured(entry, specKey)
    local resolvedEntry = ADS_MaintenanceLogDialog.resolveHistoricalEntry(measuredVehicle, entry)
    for _, spec in ipairs(ADS_MaintenanceLogDialog.buildHistoricalVehicleSpecs(
        measuredVehicle, resolvedEntry, true)) do
        if spec.key == specKey then
            return spec.ratio ~= nil or spec.value ~= nil or spec.currentValue ~= nil
        end
    end
    return nil
end

local visualEntry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.BREAKDOWNS, 5.0)
visualEntry.conditionData.batteryHealth = 0.5
visualEntry.conditionData.consumables = {battery = {tier = "ORIGINAL"}}
assertEqual(
    specIsMeasured(visualEntry, "ads_report_system_condition_power"),
    false,
    "the visual inspection records no power reading"
)
assertEqual(
    specIsMeasured(visualEntry, "ads_report_system_condition_max_speed"),
    false,
    "the visual inspection records no speed reading"
)
assertEqual(
    specIsMeasured(visualEntry, "ads_report_vehicle_spec_battery_charge"),
    true,
    "visual and standard inspections both record battery charge"
)
assertEqual(
    specIsMeasured(visualEntry, "ads_report_vehicle_spec_battery_capacity"),
    false,
    "the visual inspection records no battery capacity"
)

local standardEntry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.CONSUMABLES, 5.0)
standardEntry.conditionData.batteryHealth = 0.5
standardEntry.conditionData.consumables = {battery = {tier = "ORIGINAL"}}
assertEqual(
    specIsMeasured(standardEntry, "ads_report_system_condition_power"),
    true,
    "the standard inspection measures the engine power"
)
assertEqual(
    specIsMeasured(standardEntry, "ads_report_system_condition_brakes"),
    true,
    "the standard inspection measures the brakes"
)
assertEqual(
    specIsMeasured(standardEntry, "ads_report_system_condition_max_speed"),
    true,
    "the standard inspection measures the maximum speed"
)
assertEqual(
    specIsMeasured(standardEntry, "ads_report_vehicle_spec_battery_charge"),
    true,
    "the standard inspection measures the battery charge"
)
assertEqual(
    specIsMeasured(standardEntry, "ads_report_vehicle_spec_battery_capacity"),
    false,
    "the standard inspection leaves battery capacity unmeasured"
)
assertEqual(
    specIsMeasured(standardEntry, "ads_report_system_condition_consumption"),
    false,
    "the standard inspection leaves the fuel consumption unmeasured"
)
assertEqual(
    specIsMeasured(standardEntry, "ads_report_system_condition_steering"),
    false,
    "the standard inspection leaves the steering unmeasured"
)
assertEqual(
    specIsMeasured(standardEntry, "ads_report_system_condition_transmission"),
    false,
    "the standard inspection leaves the transmission unmeasured"
)

local completeEntry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
completeEntry.conditionData.batteryHealth = 0.5
completeEntry.conditionData.consumables = {battery = {tier = "ORIGINAL"}}
assertEqual(
    specIsMeasured(completeEntry, "ads_report_system_condition_consumption"),
    true,
    "the complete inspection measures the fuel consumption"
)
assertEqual(
    specIsMeasured(completeEntry, "ads_report_system_condition_steering"),
    true,
    "the complete inspection measures the steering"
)
assertEqual(
    specIsMeasured(completeEntry, "ads_report_system_condition_max_speed"),
    true,
    "the complete inspection measures the maximum speed"
)
assertEqual(
    specIsMeasured(completeEntry, "ads_report_vehicle_spec_battery_capacity"),
    true,
    "the complete inspection measures battery capacity"
)

local function findVehicleSpec(vehicle, entry, specKey)
    local resolvedEntry = ADS_MaintenanceLogDialog.resolveHistoricalEntry(vehicle, entry)
    for _, spec in ipairs(ADS_MaintenanceLogDialog.buildHistoricalVehicleSpecs(
        vehicle, resolvedEntry, true)) do
        if spec.key == specKey then return spec end
    end
    return nil
end

-- Harvest efficiency belongs only to vehicles with a harvest-processing
-- system. Keep the capability override local so the rest of this test keeps
-- using the default capability stub.
local harvestCapability = AdvancedDamageSystem.getVehicleCapability
AdvancedDamageSystem.getVehicleCapability = function(vehicle, capability)
    if capability == "hasHarvestProcessingSystem" then
        return vehicle._harvestProcessingSupported == true
    end
    return harvestCapability(vehicle, capability)
end

-- ==========================================================
--       COOLING USES THE SHARED THERMAL COEFFICIENT
-- ==========================================================

local coolingSpecKey = "ads_report_system_condition_cooling"
local function assertNear(actual, expected, message)
    assertTrue(type(actual) == "number" and math.abs(actual - expected) < 0.000001,
        string.format("%s: expected %.6f, got %s", message, expected, tostring(actual)))
end

-- ==========================================================
--     BATTERY CAPACITY USES SIZE, QUALITY AND HEALTH
-- ==========================================================

local batteryCapacitySpecKey = "ads_report_vehicle_spec_battery_capacity"
local batterySizes = {S = 110, M = 150, L = 225}
local batteryQualities = {LIZARD = 0.85, ORIGINAL = 1, PREMIUM = 1.2}

for grade, baseCapacityAh in pairs(batterySizes) do
    for tier, qualityMultiplier in pairs(batteryQualities) do
        local batteryVehicle = makeVehicle({batteryGrade = grade, hours = 5.5})
        batteryVehicle.getInspectionSnapshotFromLogEntry =
            ADS_Maintenance.getInspectionSnapshotFromLogEntry
        local batteryEntry = makeInspectionEntry(1, 5.0, {
            level = ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS,
            condition = 1,
            service = 1,
            breakdowns = {},
            consumables = {battery = {health = 0.5, tier = tier}},
            components = {}
        })
        local serializedBattery = ADS_Utils.deserializeConsumablesSnapshot(
            ADS_Utils.serializeConsumablesSnapshot({battery = {tier = tier}})
        ).battery
        assertEqual(ADS_Consumables.getStateTier(serializedBattery), tier,
            grade .. " battery keeps the " .. tier .. " tier through its numeric snapshot")

        local capacity = findVehicleSpec(batteryVehicle, batteryEntry,
            batteryCapacitySpecKey)
        local nominalCapacityAh = baseCapacityAh * qualityMultiplier
        assertNear(capacity.nominalValue, nominalCapacityAh,
            grade .. " " .. tier .. " battery uses its passport capacity")
        assertNear(capacity.ratio, 0.75,
            grade .. " " .. tier .. " battery health uses the curved capacity ratio")
        assertNear(capacity.currentValue, nominalCapacityAh * 0.75,
            grade .. " " .. tier .. " battery reports remaining Ah")
    end
end

local originalMediumVehicle = makeVehicle({batteryGrade = "M", hours = 5.5})
local originalMediumEntry = {
    inspectionLevel = ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS,
    conditionData = {
        batteryHealth = 0.5,
        consumables = {battery = {tier = "ORIGINAL"}},
        components = {}
    }
}
local originalMediumCapacity = findVehicleSpec(originalMediumVehicle,
    originalMediumEntry, batteryCapacitySpecKey)
assertNear(originalMediumCapacity.nominalValue, 150,
    "medium original battery has 150 Ah passport capacity")
assertNear(originalMediumCapacity.currentValue, 112.5,
    "half-health medium original battery retains 112.5 Ah")

local capacityHealthCases = {
    {-0.5, 0}, {0, 0}, {1, 1}, {1.5, 1}
}
for _, healthCase in ipairs(capacityHealthCases) do
    local entry = ADS_Utils.deepCopy(originalMediumEntry)
    entry.conditionData.batteryHealth = healthCase[1]
    local capacity = findVehicleSpec(originalMediumVehicle, entry,
        batteryCapacitySpecKey)
    assertNear(capacity.ratio, healthCase[2],
        "battery health is clamped before calculating capacity")
end
local missingHealthEntry = ADS_Utils.deepCopy(originalMediumEntry)
missingHealthEntry.conditionData.batteryHealth = nil
local missingHealthCapacity = findVehicleSpec(originalMediumVehicle,
    missingHealthEntry, batteryCapacitySpecKey)
assertNil(missingHealthCapacity.ratio, "missing battery health has no capacity ratio")
assertNil(missingHealthCapacity.currentValue, "missing battery health has no remaining Ah")
local liveMissingHealthCapacity = nil
for _, spec in ipairs(ADS_MaintenanceLogDialog.buildHistoricalVehicleSpecs(
    originalMediumVehicle, missingHealthEntry, false)) do
    if spec.key == batteryCapacitySpecKey then liveMissingHealthCapacity = spec end
end
assertNil(liveMissingHealthCapacity.ratio,
    "live presentation does not invent missing battery health")

-- ==========================================================
--    ALTERNATOR CURRENT USES THE RECORDED OUTPUT EFFECT
-- ==========================================================

local alternatorCurrentSpecKey = "ads_report_vehicle_spec_max_alternator_current"
local function readAlternatorCurrent(activeEffects, includeSnapshot, grade)
    local entry = {
        inspectionLevel = ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS,
        conditionData = {}
    }
    if includeSnapshot ~= false then
        entry.conditionData.activeEffects = activeEffects or {}
    end
    return findVehicleSpec(makeVehicle({batteryGrade = grade or "M", hours = 5.5}),
        entry, alternatorCurrentSpecKey)
end

local reducedAlternator = readAlternatorCurrent({
    ALTERNATOR_OUTPUT_MODIFIER = {value = -0.35}
})
assertNear(reducedAlternator.nominalValue, 100,
    "the medium battery has a 100 A alternator")
assertNear(reducedAlternator.currentValue, 65,
    "the output modifier directly reduces maximum current")
assertNear(reducedAlternator.ratio, 0.65,
    "the current bar compares current and nominal output")
assertEqual(#reducedAlternator.textKeys, 0,
    "a numeric reduction needs no misleading normal label")

local interruptedAlternator = readAlternatorCurrent({
    ALTERNATOR_OUTPUT_MODIFIER = {value = -0.35},
    ALTERNATOR_CHARGE_DROPOUT_EFFECT = {value = 2}
})
assertNear(interruptedAlternator.currentValue, 65,
    "charging interruptions do not reduce maximum current")
assertEqual(interruptedAlternator.textKeys[1],
    "ads_report_alternator_charging_interruptions",
    "a positive dropout effect adds the interruption symptom")

for _, inactiveDropout in ipairs({0, -2}) do
    local alternator = readAlternatorCurrent({
        ALTERNATOR_CHARGE_DROPOUT_EFFECT = {value = inactiveDropout}
    })
    assertNear(alternator.currentValue, alternator.nominalValue,
        "a non-positive dropout leaves maximum current unchanged")
    assertEqual(#alternator.textKeys, 0,
        "a non-positive dropout adds no symptom")
end

local failedAlternator = readAlternatorCurrent({
    ALTERNATOR_OUTPUT_MODIFIER = {value = -2},
    ALTERNATOR_CHARGE_DROPOUT_EFFECT = {value = 2}
})
assertNear(failedAlternator.currentValue, 0,
    "alternator output clamps at zero")
assertEqual(failedAlternator.textKeys[1], "ads_report_alternator_not_working",
    "complete output loss takes priority over interruptions")

local healthyLargeAlternator = readAlternatorCurrent({}, true, "L")
assertNear(healthyLargeAlternator.currentValue, 150,
    "a known empty effect snapshot reports the large alternator normally")
assertNear(healthyLargeAlternator.ratio, 1,
    "a known empty effect snapshot fills the alternator bar")
assertEqual(#healthyLargeAlternator.textKeys, 0,
    "a normal pair stays compact")

local unknownAlternator = readAlternatorCurrent({}, false)
assertNil(unknownAlternator.currentValue,
    "an absent historical effect snapshot leaves alternator current unavailable")
assertNil(unknownAlternator.ratio,
    "an absent historical effect snapshot leaves the alternator bar unavailable")

local recordedHealthEntry = ADS_Utils.deepCopy(originalMediumEntry)
recordedHealthEntry.conditionData.batteryHealth = nil
recordedHealthEntry.conditionData.consumables.battery.health = 0.5
assertNear(findVehicleSpec(originalMediumVehicle, recordedHealthEntry,
    batteryCapacitySpecKey).ratio, 0.75,
    "recorded battery state supplies historical health")

local invalidHealthEntry = ADS_Utils.deepCopy(originalMediumEntry)
invalidHealthEntry.conditionData.batteryHealth = "invalid"
assertNil(findVehicleSpec(originalMediumVehicle, invalidHealthEntry,
    batteryCapacitySpecKey).ratio, "invalid battery health is unavailable")

local historicalVehicle = makeVehicle({batteryGrade = "M", hours = 5.5})
historicalVehicle.spec_AdvancedDamageSystem.consumables.battery = {tier = "PREMIUM"}
local historicalEntry = ADS_Utils.deepCopy(originalMediumEntry)
historicalEntry.conditionData.consumables.battery.tier = "LIZARD"
local historicalCapacity = findVehicleSpec(historicalVehicle, historicalEntry,
    batteryCapacitySpecKey)
assertNear(historicalCapacity.nominalValue, 150 * 0.85,
    "history keeps the recorded quality after the live battery is replaced")

local unknownQualityEntry = ADS_Utils.deepCopy(originalMediumEntry)
unknownQualityEntry.conditionData.consumables.battery.tier = "UNKNOWN"
assertNear(findVehicleSpec(originalMediumVehicle, unknownQualityEntry,
    batteryCapacitySpecKey).nominalValue, 150,
    "unknown historical quality falls back to original")

local stableCapacityVehicle = makeVehicle({batteryGrade = "UNKNOWN", hours = 5.5})
stableCapacityVehicle.spec_AdvancedDamageSystem.batteryCapacityAh = 180
assertNear(findVehicleSpec(stableCapacityVehicle, originalMediumEntry,
    batteryCapacitySpecKey).nominalValue, 180,
    "stable vehicle capacity is used when its battery grade cannot be resolved")

assertNear(ADS_Thermal.estimateMaximumCooling({}), 1,
    "nominal cooling keeps the full radiator coefficient")
local restrictedMaximumCooling = ADS_Thermal.estimateMaximumCooling({
    THERMOSTAT_MAX_OPENING_LIMIT = {value = 0.8},
    FAN_CLUTCH_MODIFIER = {value = -0.25}
})
do
    local fan = ADS_Config.THERMAL.FAN
    local restrictedAirflow = fan.RADIATOR_BASE_FACTOR + (1 - fan.RADIATOR_BASE_FACTOR) * 0.75 ^ fan.AIRFLOW_EXPONENT
    assertNear(restrictedMaximumCooling, 0.8 * restrictedAirflow, "thermostat limits cooling at the reduced fan airflow")
end
assertNear(ADS_Thermal.estimateMaximumCooling({
    THERMOSTAT_STUCK_EFFECT = {value = -1}
}), 0.1, "a stuck-closed thermostat keeps the physical cooling floor")
assertNear(ADS_Thermal.estimateMaximumCooling({
    THERMOSTAT_STUCK_EFFECT = {value = 1},
    THERMOSTAT_MAX_OPENING_LIMIT = {value = 0.2}
}), 1, "a permanent stuck-open state overrides the opening limit")
assertNear(ADS_Thermal.estimateMaximumCooling({
    THERMOSTAT_MIN_OPENING_LIMIT = {value = 0.8},
    THERMOSTAT_MAX_OPENING_LIMIT = {value = 0.4}
}), 0.6, "conflicting opening limits collapse to their midpoint")

local function makeCoolingEntry(level, activeEffects)
    local entry = makeMeasuredEntry(level, 5.0)
    entry.conditionData.activeEffects = activeEffects
    return entry
end

local nominalCooling = findVehicleSpec(measuredVehicle, makeCoolingEntry(
    ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, {}), coolingSpecKey)
assertEqual(nominalCooling.kind, "text", "cooling can name thermostat symptoms")
assertEqual(nominalCooling.textKey, "ads_report_state_optimal",
    "nominal cooling is reported as optimal")
assertNear(nominalCooling.ratio, 1, "nominal cooling fills the bar")
assertEqual(nominalCooling.stdVisible, false,
    "cooling remains exclusive to a full inspection")

local restrictedCooling = findVehicleSpec(measuredVehicle, makeCoolingEntry(
    ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, {
        THERMOSTAT_MAX_OPENING_LIMIT = {value = 0.8},
        FAN_CLUTCH_MODIFIER = {value = -0.25},
        THERMOSTAT_RESPONSE_MODIFIER = {value = -0.4},
        THERMOSTAT_INTERMITTENT_STICK_EFFECT = {value = 12}
    }), coolingSpecKey)
assertNear(restrictedCooling.ratio, restrictedMaximumCooling,
    "the presentation uses the shared maximum-cooling estimate")
assertEqual(restrictedCooling.textKeys[1], "ads_report_cooling_reduced",
    "a restricted coefficient names reduced cooling")
assertEqual(restrictedCooling.textKeys[2], "ads_report_cooling_slow_response",
    "slow response is retained as a separate symptom")
assertEqual(restrictedCooling.textKeys[3], "ads_report_cooling_intermittent_sticking",
    "intermittent sticking is retained without reducing the maximum")

local incompleteClosure = findVehicleSpec(measuredVehicle, makeCoolingEntry(
    ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, {
        THERMOSTAT_MIN_OPENING_LIMIT = {value = 0.2}
    }), coolingSpecKey)
assertNear(incompleteClosure.ratio, 1,
    "incomplete closure does not reduce maximum cooling")
assertEqual(incompleteClosure.textKey, "ads_report_cooling_incomplete_closure",
    "incomplete closure is named")

local stuckClosedCooling = findVehicleSpec(measuredVehicle, makeCoolingEntry(
    ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, {
        THERMOSTAT_STUCK_EFFECT = {value = -1},
        THERMOSTAT_MIN_OPENING_LIMIT = {value = 0.3},
        THERMOSTAT_MAX_OPENING_LIMIT = {value = 0.6}
    }), coolingSpecKey)
assertNear(stuckClosedCooling.ratio, 0.1,
    "stuck-closed cooling shows the physical floor")
assertEqual(stuckClosedCooling.textKey, "ads_report_cooling_thermostat_stuck_closed",
    "stuck closed overrides opening-limit labels")

local stuckOpenCooling = findVehicleSpec(measuredVehicle, makeCoolingEntry(
    ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, {
        THERMOSTAT_STUCK_EFFECT = {value = 1},
        THERMOSTAT_MAX_OPENING_LIMIT = {value = 0.6}
    }), coolingSpecKey)
assertNear(stuckOpenCooling.ratio, 1, "stuck-open cooling keeps full maximum flow")
assertEqual(stuckOpenCooling.textKey, "ads_report_cooling_thermostat_stuck_open",
    "stuck open overrides opening-limit labels")

assertNil(findVehicleSpec(measuredVehicle, makeCoolingEntry(
    ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, nil), coolingSpecKey).ratio,
    "a missing effect snapshot leaves cooling unavailable")
for _, inspectionLevel in ipairs({
    ADS_Maintenance.INSPECTION_LEVELS.BREAKDOWNS,
    ADS_Maintenance.INSPECTION_LEVELS.CONSUMABLES
}) do
    assertNil(findVehicleSpec(measuredVehicle, makeCoolingEntry(inspectionLevel, {
        THERMOSTAT_MAX_OPENING_LIMIT = {value = 0.6}
    }), coolingSpecKey).ratio,
    "visual and standard inspections leave cooling unavailable")
end

local roundTrippedCoolingEffects = ADS_Utils.deserializeEffectSnapshot(
    ADS_Utils.serializeEffectSnapshot({THERMOSTAT_STUCK_EFFECT = {value = 1}}))
assertEqual(roundTrippedCoolingEffects.THERMOSTAT_STUCK_EFFECT.value, 1,
    "a numeric thermostat direction survives the historical snapshot round trip")
assertNear(ADS_Thermal.estimateMaximumCooling(roundTrippedCoolingEffects), 1,
    "the round-tripped thermostat direction remains usable")

-- ==========================================================
--       FLUID LOSSES SHOW ALL RECORDED EFFECTS
-- ==========================================================

local fluidLossSpecKey = "ads_report_system_condition_fluid_losses"
local function readFluidLossSpec(activeEffects, level)
    return findVehicleSpec(measuredVehicle, makeCoolingEntry(level
        or ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, activeEffects),
        fluidLossSpecKey)
end

local simultaneousFluidLosses = readFluidLossSpec({
    COOLANT_LEAK_RATE_MODIFIER = {value = 0.5},
    HYDRAULIC_OIL_CONSUMPTION_MODIFIER = {value = 40},
    MOTOR_OIL_CONSUMPTION_MODIFIER = {value = 9}
})
assertEqual(simultaneousFluidLosses.kind, "text",
    "fluid losses use symptom text")
assertEqual(simultaneousFluidLosses.textKeys[1], "ads_report_fluid_coolant_leak",
    "coolant loss is listed first")
assertEqual(simultaneousFluidLosses.textKeys[2],
    "ads_report_fluid_hydraulic_consumption",
    "hydraulic oil loss is listed second")
assertEqual(simultaneousFluidLosses.textKeys[3], "ads_report_fluid_oil_consumption",
    "engine oil loss is listed third")
assertNear(simultaneousFluidLosses.ratio, 0.1,
    "the strongest normalized loss controls the bar regardless of table order")
assertEqual(simultaneousFluidLosses.stdVisible, false,
    "fluid losses remain exclusive to a full inspection")

local zeroFluidLosses = readFluidLossSpec({
    COOLANT_LEAK_RATE_MODIFIER = {value = 0},
    HYDRAULIC_OIL_CONSUMPTION_MODIFIER = {value = 5},
    MOTOR_OIL_CONSUMPTION_MODIFIER = {value = -2}
})
assertEqual(#zeroFluidLosses.textKeys, 1,
    "zero and negative fluid effects are omitted")
assertEqual(zeroFluidLosses.textKey, "ads_report_fluid_hydraulic_consumption",
    "only a strictly positive fluid effect is named")
assertNear(zeroFluidLosses.ratio, 0.9,
    "the remaining positive effect controls the bar")

local nominalFluidLosses = readFluidLossSpec({})
assertEqual(nominalFluidLosses.textKey, "ads_report_state_optimal",
    "an empty effect snapshot reports optimal fluid losses")
assertNear(nominalFluidLosses.ratio, 1,
    "an empty effect snapshot fills the fluid-loss bar")

local missingFluidLosses = readFluidLossSpec(nil)
assertNil(missingFluidLosses.ratio,
    "a missing historical effect snapshot leaves fluid losses unavailable")

assertNear(readFluidLossSpec({
    COOLANT_LEAK_RATE_MODIFIER = {value = 3}
}).ratio, 0, "fluid losses above their reference rate clamp the bar to zero")
assertNear(readFluidLossSpec({
    HYDRAULIC_OIL_CONSUMPTION_MODIFIER = {value = 25}
}).ratio, 0.5, "fluid losses within their reference rate retain their proportion")

for _, inspectionLevel in ipairs({
    ADS_Maintenance.INSPECTION_LEVELS.BREAKDOWNS,
    ADS_Maintenance.INSPECTION_LEVELS.CONSUMABLES
}) do
    assertNil(readFluidLossSpec({
        COOLANT_LEAK_RATE_MODIFIER = {value = 1}
    }, inspectionLevel).ratio,
    "visual and standard inspections leave fluid losses unavailable")
end

-- ==========================================================
--           BATTERY CHARGE USES MEASURED STATE
-- ==========================================================

local batteryChargeSpecKey = "ads_report_vehicle_spec_battery_charge"
local function batteryChargeEntry(level, charge)
    return {inspectionLevel = level, conditionData = {
        batterySoc = charge,
        activeEffects = {
            ALTERNATOR_OUTPUT_MODIFIER = {value = -1},
            ALTERNATOR_CHARGE_DROPOUT_EFFECT = {value = 0.1},
            STARTER_CURRENT_DRAW_MODIFIER = {value = 3}
        }
    }}
end
for _, level in ipairs({ADS_Maintenance.INSPECTION_LEVELS.CONSUMABLES,
    ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS}) do
    for _, case in ipairs({{-1, 0}, {0, 0}, {0.5, 0.5}, {1, 1}, {2, 1}}) do
        local spec = findVehicleSpec(measuredVehicle,
            batteryChargeEntry(level, case[1]), batteryChargeSpecKey)
        assertEqual(spec.value, case[2],
            "battery charge reflects the measured state independently of effects")
        assertEqual(spec.kind, "ratio", "battery charge uses a percentage bar")
        assertEqual(spec.stdVisible, true, "standard inspections measure battery charge")
    end
    assertNil(findVehicleSpec(measuredVehicle, batteryChargeEntry(level, nil),
        batteryChargeSpecKey).value, "missing battery charge remains unavailable")
    assertNil(findVehicleSpec(measuredVehicle, batteryChargeEntry(level, "invalid"),
        batteryChargeSpecKey).value, "invalid battery charge remains unavailable")
end
assertEqual(findVehicleSpec(measuredVehicle, batteryChargeEntry(
    ADS_Maintenance.INSPECTION_LEVELS.BREAKDOWNS, 0.5), batteryChargeSpecKey).value, 0.5,
    "visual inspections reveal battery charge like standard inspections")
for _, spec in ipairs(ADS_MaintenanceLogDialog.buildHistoricalVehicleSpecs(
    measuredVehicle, batteryChargeEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, nil), false)) do
    if spec.key == batteryChargeSpecKey then
        assertNil(spec.value, "live presentation also requires a measured battery charge")
    end
end

local harvestSpecKey = "ads_report_system_condition_harvest"
local harvestVehicle = makeVehicle({hours = 5.5})
harvestVehicle._harvestProcessingSupported = true

for _, case in ipairs({
    {value = 0, expected = 1},
    {value = -0.05, expected = 0.95},
    {value = -0.4, expected = 0.6},
    {value = -1, expected = 0}
}) do
    local entry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
    entry.conditionData.activeEffects.YIELD_REDUCTION_MODIFIER = {value = case.value}
    assertEqual(
        findVehicleSpec(harvestVehicle, entry, harvestSpecKey).value,
        case.expected,
        "harvest efficiency applies the yield reduction modifier"
    )
end

local harvestEntry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
harvestEntry.conditionData.activeEffects.YIELD_REDUCTION_MODIFIER = nil
local harvestSpec = findVehicleSpec(harvestVehicle, harvestEntry, harvestSpecKey)
assertEqual(harvestSpec.kind, "ratio", "harvest efficiency is a ratio reading")
assertEqual(harvestSpec.stdVisible, false, "harvest efficiency is hidden from standard inspection")
assertEqual(harvestSpec.group, 5, "harvest efficiency belongs to work systems")
assertEqual(harvestSpec.value, 1, "a known snapshot without yield loss is nominal")

local missingHarvestEntry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
missingHarvestEntry.conditionData.activeEffects = nil
assertNil(
    findVehicleSpec(harvestVehicle, missingHarvestEntry, harvestSpecKey).value,
    "a missing strict historical effect snapshot leaves harvest efficiency unknown"
)

local emptyHarvestEntry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
emptyHarvestEntry.conditionData.activeEffects = {}
assertEqual(
    findVehicleSpec(harvestVehicle, emptyHarvestEntry, harvestSpecKey).value,
    1,
    "an empty historical effect snapshot reports nominal harvest efficiency"
)

for _, level in ipairs({
    ADS_Maintenance.INSPECTION_LEVELS.BREAKDOWNS,
    ADS_Maintenance.INSPECTION_LEVELS.CONSUMABLES
}) do
    local gatedEntry = makeMeasuredEntry(level, 5.0)
    gatedEntry.conditionData.activeEffects.YIELD_REDUCTION_MODIFIER = {value = -0.4}
    assertNil(
        findVehicleSpec(harvestVehicle, gatedEntry, harvestSpecKey).value,
        "visual and standard inspections leave harvest efficiency unmeasured"
    )
end

local nonHarvestVehicle = makeVehicle({hours = 5.5})
local nonHarvestEntry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
nonHarvestEntry.conditionData.activeEffects.YIELD_REDUCTION_MODIFIER = {value = -0.4}
assertNil(
    findVehicleSpec(nonHarvestVehicle, nonHarvestEntry, harvestSpecKey),
    "vehicles without harvest processing hide harvest efficiency"
)

AdvancedDamageSystem.getVehicleCapability = harvestCapability

local unloadingSpecKey = "ads_report_system_condition_unloading"
local unloadingCapability = AdvancedDamageSystem.getVehicleCapability
AdvancedDamageSystem.getVehicleCapability = function(vehicle, capability)
    if capability == "hasUnloadingAuger" then
        return vehicle._unloadingAugerSupported == true
    end
    return unloadingCapability(vehicle, capability)
end

local unloadingVehicle = makeVehicle({hours = 5.5})
unloadingVehicle._unloadingAugerSupported = true

local function makeUnloadingEntry(level, activeEffects)
    local entry = makeMeasuredEntry(level, 5.0)
    entry.conditionData.activeEffects = activeEffects
    return entry
end

local function readUnloadingSpec(activeEffects)
    return findVehicleSpec(unloadingVehicle, makeUnloadingEntry(
        ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, activeEffects), unloadingSpecKey)
end

for _, case in ipairs({
    {modifier = 0, expected = 1},
    {modifier = -0.5, expected = 0.5},
    {modifier = -0.9, expected = 0.1},
    {modifier = -1, expected = 0}
}) do
    local spec = readUnloadingSpec({
        UNLOADING_SPEED_MODIFIER = {value = case.modifier}
    })
    assertTrue(math.abs(spec.value - case.expected) < 0.0001,
        "the unloading reading follows the recorded speed modifier")
    assertEqual(spec.kind, "ratio", "unloading speed remains a numeric reading")
    assertEqual(spec.stdVisible, false,
        "the unloading reading remains exclusive to a full inspection")
    assertEqual(spec.group, 5, "the unloading reading stays in the work-systems group")
end

local nominalUnloading = readUnloadingSpec({})
assertEqual(nominalUnloading.value, 1,
    "an empty effect snapshot reports full unloading speed")

local missingUnloading = readUnloadingSpec(nil)
assertNil(missingUnloading.value,
    "a missing historical effect snapshot leaves unloading speed unavailable")
local emptyUnloading = readUnloadingSpec({})
assertEqual(emptyUnloading.value, 1,
    "an empty historical effect snapshot reports nominal unloading speed")

for _, speedModifier in ipairs({0, -0.5}) do
    local failedUnloading = readUnloadingSpec({
        UNLOADING_AUGER_FAILURE = true,
        UNLOADING_SPEED_MODIFIER = {value = speedModifier}
    })
    assertEqual(failedUnloading.kind, "text",
        "complete auger failure replaces the numeric unloading reading")
    assertEqual(failedUnloading.textKey, "ads_report_unloading_failed",
        "complete auger failure names the failed unloading system")
    assertEqual(failedUnloading.ratio, 0,
        "complete auger failure empties the unloading bar")
    assertEqual(failedUnloading.stdVisible, false,
        "complete auger failure remains exclusive to a full inspection")
    assertEqual(failedUnloading.group, 5,
        "complete auger failure stays in the work-systems group")
end

for _, failureValue in ipairs({true, {value = true}, {value = 1}}) do
    local failedUnloading = readUnloadingSpec({
        UNLOADING_AUGER_FAILURE = failureValue
    })
    assertEqual(failedUnloading.kind, "text",
        "every active unloading failure form is recognized")
    assertEqual(failedUnloading.ratio, 0,
        "every active unloading failure form empties the bar")
end

for _, failureValue in ipairs({false, 0, {value = false}, {value = 0}}) do
    local healthyUnloading = readUnloadingSpec({
        UNLOADING_AUGER_FAILURE = failureValue,
        UNLOADING_SPEED_MODIFIER = {value = -1}
    })
    assertEqual(healthyUnloading.kind, "ratio",
        "inactive failure markers keep the numeric unloading reading")
    assertEqual(healthyUnloading.value, 0,
        "a recorded zero speed remains distinct from a complete auger failure")
end

local roundTrippedUnloadingEffects = ADS_Utils.deserializeEffectSnapshot(
    ADS_Utils.serializeEffectSnapshot({UNLOADING_AUGER_FAILURE = {value = true}}))
local roundTrippedUnloading = readUnloadingSpec(roundTrippedUnloadingEffects)
assertEqual(roundTrippedUnloading.kind, "text",
    "a serialized unloading failure remains a text reading after loading")
assertEqual(roundTrippedUnloading.textKey, "ads_report_unloading_failed",
    "a serialized unloading failure keeps its failure label after loading")
assertEqual(roundTrippedUnloading.ratio, 0,
    "a serialized unloading failure still empties the bar after loading")

for _, inspectionLevel in ipairs({
    ADS_Maintenance.INSPECTION_LEVELS.BREAKDOWNS,
    ADS_Maintenance.INSPECTION_LEVELS.CONSUMABLES
}) do
    local gatedUnloading = findVehicleSpec(unloadingVehicle, makeUnloadingEntry(
        inspectionLevel, {UNLOADING_SPEED_MODIFIER = {value = -0.5}}), unloadingSpecKey)
    assertNil(gatedUnloading.value,
        "visual and standard inspections leave unloading speed unavailable")
end

local vehicleWithoutUnloading = makeVehicle({hours = 5.5})
assertNil(findVehicleSpec(vehicleWithoutUnloading, makeUnloadingEntry(
    ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, {
        UNLOADING_SPEED_MODIFIER = {value = -0.5}
    }), unloadingSpecKey),
    "a vehicle without an unloading auger hides the unloading reading")

AdvancedDamageSystem.getVehicleCapability = unloadingCapability

local maxSpeedSpecKey = "ads_report_system_condition_max_speed"
local factoryFiftyVehicle = makeVehicle({
    hours = 5.5,
    motor = {peakMotorPower = 82, maxForwardSpeedOrigin = 50 / 3.6, forwardGears = {}}
})
local tunedSpeedEntry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
tunedSpeedEntry.conditionData.activeEffects.MAX_SPEED_MODIFIER = nil
tunedSpeedEntry.conditionData.activeEffects.TRANSMISSION_RATIO_MODIFIER = {
    value = 0.08,
    metadata = {maxSpeed = 0.08, maxSpeedLimit = 5}
}
local tunedSpeedSpec = findVehicleSpec(factoryFiftyVehicle, tunedSpeedEntry, maxSpeedSpecKey)
assertTrue(math.abs(tunedSpeedSpec.currentValue - 54) < 0.0001,
    "the maximum-speed reading includes recorded transmission tuning")
assertTrue(math.abs(tunedSpeedSpec.ratio - 1.08) < 0.0001,
    "the raw maximum-speed ratio remains above one for the full text value")

local cappedSpeedVehicle = makeVehicle({
    hours = 5.5,
    motor = {peakMotorPower = 82, maxForwardSpeedOrigin = 100 / 3.6, forwardGears = {}}
})
local cappedSpeedSpec = findVehicleSpec(cappedSpeedVehicle, tunedSpeedEntry, maxSpeedSpecKey)
assertTrue(math.abs(cappedSpeedSpec.currentValue - 105) < 0.0001,
    "the maximum-speed reading applies the recorded lift cap")

tunedSpeedEntry.conditionData.activeEffects.MAX_SPEED_MODIFIER = {value = 0.2}
local reducedTunedSpeedSpec = findVehicleSpec(factoryFiftyVehicle, tunedSpeedEntry, maxSpeedSpecKey)
assertTrue(math.abs(reducedTunedSpeedSpec.currentValue - 43.2) < 0.0001,
    "the maximum-speed reading applies reduction after tuning")


local legacySpeedEntry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
legacySpeedEntry.conditionData.activeEffects.MAX_SPEED_MODIFIER = nil
legacySpeedEntry.conditionData.activeEffects.TRANSMISSION_RATIO_MODIFIER = {value = -0.08}
assertTrue(math.abs(findVehicleSpec(factoryFiftyVehicle, legacySpeedEntry,
    maxSpeedSpecKey).currentValue - 50) < 0.0001,
    "legacy tuning snapshots without metadata keep the factory speed")

local missingSpeedEntry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
missingSpeedEntry.conditionData.activeEffects = nil
assertNil(findVehicleSpec(factoryFiftyVehicle, missingSpeedEntry, maxSpeedSpecKey).currentValue,
    "a historical entry without an effect snapshot leaves maximum speed unavailable")
local emptySpeedEntry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
emptySpeedEntry.conditionData.activeEffects = {}
assertTrue(math.abs(findVehicleSpec(factoryFiftyVehicle, emptySpeedEntry,
    maxSpeedSpecKey).currentValue - 50) < 0.0001,
    "an empty historical effect snapshot reports the factory speed")

local brakeSpecKey = "ads_report_system_condition_brakes"
for _, case in ipairs({
    {effect = 0, expected = 1},
    {effect = -0.35, expected = 0.65},
    {effect = -0.85, expected = 0.15},
    {effect = -1, expected = 0}
}) do
    local entry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
    entry.conditionData.activeEffects.BRAKE_FORCE_MODIFIER = {value = case.effect}
    local spec = findVehicleSpec(measuredVehicle, entry, brakeSpecKey)
    assertTrue(math.abs(spec.value - case.expected) < 0.0001,
        "the brake reading maps the recorded force modifier to its health value")
    assertEqual(spec.stdVisible, true, "the brake reading is visible in standard inspections")
end

local missingBrakeEntry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
missingBrakeEntry.conditionData.activeEffects = nil
assertNil(findVehicleSpec(measuredVehicle, missingBrakeEntry, brakeSpecKey).value,
    "a historical entry without an effect snapshot leaves brakes unavailable")

local emptyBrakeEntry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
emptyBrakeEntry.conditionData.activeEffects = {}
assertEqual(findVehicleSpec(measuredVehicle, emptyBrakeEntry, brakeSpecKey).value, 1,
    "an empty historical effect snapshot reports full brake health")

local visualBrakeEntry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.BREAKDOWNS, 5.0)
assertNil(findVehicleSpec(measuredVehicle, visualBrakeEntry, brakeSpecKey).value,
    "a visual inspection leaves the brake reading unavailable")
assertTrue(findVehicleSpec(measuredVehicle, standardEntry, brakeSpecKey).value ~= nil,
    "a standard inspection measures the brakes")
assertTrue(findVehicleSpec(measuredVehicle, completeEntry, brakeSpecKey).value ~= nil,
    "a full inspection measures the brakes")

local hydraulicSpecKey = "ads_report_system_condition_hydraulic"
local originalHasComponent = ADS_Components.hasComponent
ADS_Components.hasComponent = function(_, componentId)
    return componentId == "mainHydraulicPump"
end

local function makeHydraulicEntry(level, activeEffects)
    local entry = makeMeasuredEntry(level, 5.0)
    entry.conditionData.activeEffects = activeEffects
    return entry
end

for _, case in ipairs({
    {modifier = 0, ratio = 1, textKey = "ads_report_state_optimal"},
    {modifier = -0.3, ratio = 0.7, textKey = "ads_report_hydraulic_slow"},
    {modifier = -0.9, ratio = 0.1, textKey = "ads_report_hydraulic_slow"},
    {modifier = -1, ratio = 0, textKey = "ads_report_hydraulic_no_movement"}
}) do
    local spec = findVehicleSpec(measuredVehicle, makeHydraulicEntry(
        ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, {
            HYDRAULIC_SPEED_MODIFIER = {value = case.modifier}
        }), hydraulicSpecKey)
    assertTrue(math.abs(spec.ratio - case.ratio) < 0.0001,
        "the hydraulic bar follows the recorded speed modifier")
    assertEqual(spec.textKey, case.textKey,
        "the hydraulic text distinguishes normal, slow and stopped movement")
    assertEqual(spec.kind, "text", "the hydraulic reading renders its symptom text")
    assertEqual(spec.stdVisible, false,
        "the hydraulic reading remains exclusive to a full inspection")
    assertEqual(spec.group, 4, "the hydraulic reading stays in the hydraulics group")
end

local driftOnlyHydraulic = findVehicleSpec(measuredVehicle, makeHydraulicEntry(
    ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, {
        HYDRAULIC_HOLD_DRIFT_EFFECT = {value = 0.4}
    }), hydraulicSpecKey)
assertEqual(driftOnlyHydraulic.ratio, 1,
    "load-holding drift does not reduce the hydraulic speed bar")
assertEqual(driftOnlyHydraulic.textKey, "ads_report_hydraulic_drift",
    "load-holding drift is shown as its own symptom")

local slowDriftingHydraulic = findVehicleSpec(measuredVehicle, makeHydraulicEntry(
    ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, {
        HYDRAULIC_SPEED_MODIFIER = {value = -0.3},
        HYDRAULIC_HOLD_DRIFT_EFFECT = {value = 0.4}
    }), hydraulicSpecKey)
assertTrue(math.abs(slowDriftingHydraulic.ratio - 0.7) < 0.0001,
    "drift does not alter the speed-derived hydraulic bar")
assertEqual(slowDriftingHydraulic.textKey, "ads_report_hydraulic_slow_and_drift",
    "slow operation and drift are both shown")

local stoppedDriftingHydraulic = findVehicleSpec(measuredVehicle, makeHydraulicEntry(
    ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, {
        HYDRAULIC_SPEED_MODIFIER = {value = -1},
        HYDRAULIC_HOLD_DRIFT_EFFECT = {value = 0.4}
    }), hydraulicSpecKey)
assertEqual(stoppedDriftingHydraulic.ratio, 0,
    "failed hydraulic movement empties the speed bar")
assertEqual(stoppedDriftingHydraulic.textKey,
    "ads_report_hydraulic_no_movement_and_drift",
    "failed movement retains the simultaneous drift symptom")

local zeroDriftHydraulic = findVehicleSpec(measuredVehicle, makeHydraulicEntry(
    ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, {
        HYDRAULIC_HOLD_DRIFT_EFFECT = {value = 0}
    }), hydraulicSpecKey)
assertEqual(zeroDriftHydraulic.ratio, 1, "zero drift keeps a full hydraulic bar")
assertEqual(zeroDriftHydraulic.textKey, "ads_report_state_optimal",
    "zero drift does not create a hydraulic symptom")

local missingHydraulicSnapshot = findVehicleSpec(measuredVehicle, makeHydraulicEntry(
    ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, nil), hydraulicSpecKey)
assertNil(missingHydraulicSnapshot.ratio,
    "a missing historical effect snapshot leaves hydraulics unavailable")
local emptyHydraulicSnapshot = findVehicleSpec(measuredVehicle, makeHydraulicEntry(
    ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, {}), hydraulicSpecKey)
assertEqual(emptyHydraulicSnapshot.ratio, 1,
    "an empty historical effect snapshot reports full hydraulic speed")
assertEqual(emptyHydraulicSnapshot.textKey, "ads_report_state_optimal",
    "an empty historical effect snapshot reports optimal hydraulics")

for _, inspectionLevel in ipairs({
    ADS_Maintenance.INSPECTION_LEVELS.BREAKDOWNS,
    ADS_Maintenance.INSPECTION_LEVELS.CONSUMABLES
}) do
    local gatedHydraulic = findVehicleSpec(measuredVehicle, makeHydraulicEntry(
        inspectionLevel, {HYDRAULIC_SPEED_MODIFIER = {value = -0.3}}), hydraulicSpecKey)
    assertNil(gatedHydraulic.ratio,
        "visual and standard inspections leave hydraulics unavailable")
end

ADS_Components.hasComponent = function()
    return false
end
assertNil(findVehicleSpec(measuredVehicle, makeHydraulicEntry(
    ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, {
        HYDRAULIC_SPEED_MODIFIER = {value = -0.3}
    }), hydraulicSpecKey),
    "a vehicle without the main hydraulic pump hides the hydraulic reading")
ADS_Components.hasComponent = originalHasComponent

local ptoSpecKey = "ads_report_system_condition_pto"
local originalIsApplicable = ADS_Components.isApplicable
ADS_Components.isApplicable = function(_, applicability)
    return applicability == ADS_Components.APPLICABILITY.PTO
end

local function makePtoEntry(level, activeEffects)
    local entry = makeMeasuredEntry(level, 5.0)
    entry.conditionData.activeEffects = activeEffects
    return entry
end

local function readPtoSpec(activeEffects)
    return findVehicleSpec(measuredVehicle, makePtoEntry(
        ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, activeEffects), ptoSpecKey)
end

local nominalPto = readPtoSpec({})
assertEqual(nominalPto.ratio, 1, "an empty effect snapshot reports full PTO transfer")
assertEqual(nominalPto.textKey, "ads_report_state_optimal",
    "an empty effect snapshot reports an optimal PTO")
assertEqual(nominalPto.kind, "text", "the PTO reading renders its symptom text")
assertEqual(nominalPto.stdVisible, false,
    "the PTO reading remains exclusive to a full inspection")
assertEqual(nominalPto.group, 4, "the PTO reading stays in the hydraulics group")

local missingPto = readPtoSpec(nil)
assertNil(missingPto.ratio,
    "a missing historical effect snapshot leaves PTO transfer unavailable")
assertEqual(missingPto.textKey, "ads_report_state_optimal",
    "a missing historical effect snapshot keeps the neutral PTO label")

local reducedPto = readPtoSpec({PTO_TORQUE_TRANSFER_MODIFIER = {value = -0.15}})
assertTrue(math.abs(reducedPto.ratio - 0.85) < 0.0001,
    "the PTO bar follows the recorded transfer modifier")
assertEqual(reducedPto.textKey, "ads_report_pto_reduced_transfer",
    "reduced PTO transfer is named as its own symptom")

local disengagingPto = readPtoSpec({PTO_AUTO_DISENGAGE_CHANCE = {value = 2}})
assertEqual(disengagingPto.ratio, 1,
    "automatic disengagement does not reduce the PTO transfer bar")
assertEqual(disengagingPto.textKey, "ads_report_pto_disengagement",
    "a positive chance names automatic PTO disengagement")
local zeroDisengagementPto = readPtoSpec({PTO_AUTO_DISENGAGE_CHANCE = {value = 0}})
assertEqual(zeroDisengagementPto.textKey, "ads_report_state_optimal",
    "a zero disengagement chance does not create a PTO symptom")

local combinedPto = readPtoSpec({
    PTO_TORQUE_TRANSFER_MODIFIER = {value = -0.15},
    PTO_AUTO_DISENGAGE_CHANCE = {value = 2}
})
assertTrue(math.abs(combinedPto.ratio - 0.85) < 0.0001,
    "automatic disengagement does not alter reduced PTO transfer")
assertEqual(combinedPto.textKey, "ads_report_pto_reduced_and_disengagement",
    "simultaneous PTO symptoms share the concise combined label")

for _, failureValue in ipairs({true, {value = true}, {value = 1}}) do
    local failedPto = readPtoSpec({
        PTO_FAILURE = failureValue,
        PTO_TORQUE_TRANSFER_MODIFIER = {value = -0.15},
        PTO_AUTO_DISENGAGE_CHANCE = {value = 2}
    })
    assertEqual(failedPto.ratio, 0, "every active PTO failure form empties the bar")
    assertEqual(failedPto.textKey, "ads_report_pto_failed",
        "PTO failure overrides every other symptom")
end

for _, inactiveFailure in ipairs({false, 0, {value = false}, {value = 0}}) do
    local healthyPto = readPtoSpec({PTO_FAILURE = inactiveFailure})
    assertEqual(healthyPto.ratio, 1, "an inactive PTO failure keeps full transfer")
    assertEqual(healthyPto.textKey, "ads_report_state_optimal",
        "an inactive PTO failure does not create a symptom")
end

local roundTrippedPtoEffects = ADS_Utils.deserializeEffectSnapshot(
    ADS_Utils.serializeEffectSnapshot({PTO_FAILURE = {value = true}}))
local roundTrippedPto = readPtoSpec(roundTrippedPtoEffects)
assertEqual(roundTrippedPto.ratio, 0,
    "a serialized boolean PTO failure still empties the bar after loading")
assertEqual(roundTrippedPto.textKey, "ads_report_pto_failed",
    "a serialized boolean PTO failure keeps its failure label after loading")

for _, case in ipairs({
    {modifier = -1, expected = 0, textKey = "ads_report_pto_reduced_transfer"},
    {modifier = -2, expected = 0, textKey = "ads_report_pto_reduced_transfer"},
    {modifier = 0.4, expected = 1, textKey = "ads_report_state_optimal"},
    {modifier = 2, expected = 1, textKey = "ads_report_state_optimal"}
}) do
    local clampedPto = readPtoSpec({
        PTO_TORQUE_TRANSFER_MODIFIER = {value = case.modifier}
    })
    assertEqual(clampedPto.ratio, case.expected,
        "the PTO transfer bar clamps recorded modifiers")
    assertEqual(clampedPto.textKey, case.textKey,
        "the PTO symptom follows transfer reduction rather than the clamped bar")
end

for _, inspectionLevel in ipairs({
    ADS_Maintenance.INSPECTION_LEVELS.BREAKDOWNS,
    ADS_Maintenance.INSPECTION_LEVELS.CONSUMABLES
}) do
    local gatedPto = findVehicleSpec(measuredVehicle, makePtoEntry(
        inspectionLevel, {PTO_TORQUE_TRANSFER_MODIFIER = {value = -0.15}}), ptoSpecKey)
    assertNil(gatedPto.ratio,
        "visual and standard inspections leave the PTO reading unavailable")
end

ADS_Components.isApplicable = function()
    return false
end
assertNil(readPtoSpec({PTO_TORQUE_TRANSFER_MODIFIER = {value = -0.15}}),
    "a vehicle without PTO applicability hides the PTO reading")
ADS_Components.isApplicable = originalIsApplicable

local function makeGearVehicle(transmissionType, forwardCount, reverseCount, supported)
    local motor = {peakMotorPower = 82, maxForwardSpeedOrigin = 15, forwardGears = {}}
    for index = 1, forwardCount do motor.forwardGears[index] = {} end
    if reverseCount ~= nil then
        motor.backwardGears = {}
        for index = 1, reverseCount do motor.backwardGears[index] = {} end
    end
    return makeVehicle({
        hours = 5.5,
        motor = motor,
        gearStageEffectSupported = supported,
        transmissionType = transmissionType
    })
end

local function makeGearEntry(level, unavailableValue, includeSnapshot)
    local entry = makeMeasuredEntry(level, 5.0)
    if includeSnapshot == false then
        entry.conditionData.activeEffects = nil
    else
        entry.conditionData.activeEffects = {
            GEAR_STAGE_UNAVAILABLE_EFFECT = {value = unavailableValue}
        }
    end
    return entry
end

local gearSpecKey = "ads_report_system_condition_available_gears"
for _, transmissionType in ipairs({
    AdvancedDamageSystem.TRANSMISSION_TYPES.MANUAL_POWERSHIFT,
    AdvancedDamageSystem.TRANSMISSION_TYPES.POWERSHIFT,
    AdvancedDamageSystem.TRANSMISSION_TYPES.AUTOMATIC
}) do
    local supportedVehicle = makeGearVehicle(transmissionType, 4, 2, true)
    assertTrue(findVehicleSpec(supportedVehicle,
        makeGearEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 0, true),
        gearSpecKey) ~= nil, transmissionType .. " exposes the available-stage reading")
end

local gearVehicle = makeGearVehicle(
    AdvancedDamageSystem.TRANSMISSION_TYPES.POWERSHIFT, 4, 2, true)
local zeroGearSpec = findVehicleSpec(gearVehicle,
    makeGearEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 0, true), gearSpecKey)
assertEqual(zeroGearSpec.currentValue, 6, "zero gear loss keeps all forward and reverse stages")
assertEqual(zeroGearSpec.nominalValue, 6, "gear total sums forward and reverse stages")
assertEqual(zeroGearSpec.ratio, 1, "zero gear loss keeps a full bar")

local partialGearSpec = findVehicleSpec(gearVehicle,
    makeGearEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 0.5, true), gearSpecKey)
assertEqual(partialGearSpec.currentValue, 3, "partial gear loss subtracts blocked stages in both directions")
assertEqual(partialGearSpec.ratio, 0.5, "partial gear loss keeps the available-over-total bar")

local fullGearSpec = findVehicleSpec(gearVehicle,
    makeGearEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 1, true), gearSpecKey)
assertEqual(fullGearSpec.currentValue, 0, "full gear loss leaves no selectable stage")
assertEqual(fullGearSpec.ratio, 0, "full gear loss empties the bar")

local inheritedReverseVehicle = makeGearVehicle(
    AdvancedDamageSystem.TRANSMISSION_TYPES.MANUAL_POWERSHIFT, 4, nil, true)
local inheritedReverseSpec = findVehicleSpec(inheritedReverseVehicle,
    makeGearEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 0.5, true), gearSpecKey)
assertEqual(inheritedReverseSpec.currentValue, 4,
    "a missing reverse list uses the forward stages for reverse")
assertEqual(inheritedReverseSpec.nominalValue, 8,
    "the inherited reverse stages are included in the total")

local unknownGearSpec = findVehicleSpec(gearVehicle,
    makeGearEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, nil, false), gearSpecKey)
assertNil(unknownGearSpec.currentValue,
    "a historical entry without an effect snapshot keeps available stages unknown")
assertNil(unknownGearSpec.ratio,
    "a historical entry without an effect snapshot keeps the gear bar unknown")

for _, inspectionLevel in ipairs({
    ADS_Maintenance.INSPECTION_LEVELS.BREAKDOWNS,
    ADS_Maintenance.INSPECTION_LEVELS.CONSUMABLES
}) do
    local gatedGearSpec = findVehicleSpec(gearVehicle,
        makeGearEntry(inspectionLevel, 0.5, true), gearSpecKey)
    assertNil(gatedGearSpec.currentValue,
        "visual and standard inspections leave the available-stage value unavailable")
    assertNil(gatedGearSpec.ratio,
        "visual and standard inspections leave the available-stage bar unavailable")
end

local unsupportedGearVehicle = makeGearVehicle(
    AdvancedDamageSystem.TRANSMISSION_TYPES.VARIABLE, 4, 2, false)
assertNil(findVehicleSpec(unsupportedGearVehicle,
    makeGearEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 0.5, true), gearSpecKey),
    "an unsupported gearbox hides the available-stage reading even with an effect")

local groupOnlyVehicle = makeGearVehicle(
    AdvancedDamageSystem.TRANSMISSION_TYPES.MANUAL_POWERSHIFT, 1, nil, false)
assertNil(findVehicleSpec(groupOnlyVehicle,
    makeGearEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 0.5, true), gearSpecKey),
    "a group-only gearbox hides the available-stage reading")

local transmissionLossSpecKey = "ads_report_system_condition_transmission_losses"
local weightedLossEntry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
weightedLossEntry.conditionData.activeEffects = {
    TORQUE_CONVERTER_LOCKUP_SLIP_EFFECT = {value = 0.1},
    TRANSMISSION_INTERNAL_DRAG_EFFECT = {value = 0.2},
    DRIVE_AXLE_DRAG_EFFECT = {value = 0.3},
    FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT = {value = 0.4}
}
local weightedLossSpec = findVehicleSpec(measuredVehicle, weightedLossEntry, transmissionLossSpecKey)
assertTrue(math.abs(weightedLossSpec.value - 0.76) < 0.0001,
    "the transmission-loss reading uses all four calibrated effect weights")
assertEqual(weightedLossSpec.ideal, 0, "the transmission-loss scale starts at zero")
assertEqual(weightedLossSpec.barMax, 100, "the transmission-loss bar is empty at 100 percent")
assertEqual(weightedLossSpec.low, 5, "transmission losses stay green through five percent")
assertEqual(weightedLossSpec.mid, 15, "transmission losses stay yellow through fifteen percent")
assertEqual(weightedLossSpec.high, 30, "transmission losses stay orange through thirty percent")

local cappedLossEntry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
cappedLossEntry.conditionData.activeEffects = {
    TORQUE_CONVERTER_LOCKUP_SLIP_EFFECT = {value = 1},
    TRANSMISSION_INTERNAL_DRAG_EFFECT = {value = 1},
    DRIVE_AXLE_DRAG_EFFECT = {value = 1},
    FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT = {value = 1}
}
assertEqual(findVehicleSpec(measuredVehicle, cappedLossEntry, transmissionLossSpecKey).value, 1,
    "summed transmission losses are capped at 100 percent")

local missingLossEntry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
missingLossEntry.conditionData.activeEffects = nil
assertNil(findVehicleSpec(measuredVehicle, missingLossEntry, transmissionLossSpecKey).value,
    "a missing historical effect snapshot leaves transmission losses unavailable")
local emptyLossEntry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
emptyLossEntry.conditionData.activeEffects = {}
assertEqual(findVehicleSpec(measuredVehicle, emptyLossEntry, transmissionLossSpecKey).value, 0,
    "an empty historical effect snapshot records zero transmission loss")

local transmissionLossColorCases = {
    {value = 0.0549, colorIndex = 5},
    {value = 0.0551, colorIndex = 3},
    {value = 0.1549, colorIndex = 3},
    {value = 0.1551, colorIndex = 2},
    {value = 0.3049, colorIndex = 2},
    {value = 0.3051, colorIndex = 1}
}
for _, case in ipairs(transmissionLossColorCases) do
    local entry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
    entry.conditionData.activeEffects = {
        FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT = {value = case.value}
    }
    local spec = findVehicleSpec(measuredVehicle, entry, transmissionLossSpecKey)
    assertEqual(spec.colorIndex, case.colorIndex,
        "transmission-loss colors follow the rounded displayed percent")
end

for _, inspectionLevel in ipairs({
    ADS_Maintenance.INSPECTION_LEVELS.BREAKDOWNS,
    ADS_Maintenance.INSPECTION_LEVELS.CONSUMABLES
}) do
    local gatedLossEntry = makeMeasuredEntry(inspectionLevel, 5.0)
    gatedLossEntry.conditionData.activeEffects = {
        FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT = {value = 0.5}
    }
    local gatedLossSpec = findVehicleSpec(measuredVehicle, gatedLossEntry, transmissionLossSpecKey)
    assertNil(gatedLossSpec.value,
        "visual and standard inspections leave transmission losses unavailable")
    assertNil(gatedLossSpec.colorIndex,
        "an unmeasured transmission-loss reading has no severity color")
end

-- The readings the chosen inspection depth displays lead the list and the
-- unmeasured ones follow below them.
local orderedStandardSpecs = ADS_MaintenanceLogDialog.buildHistoricalVehicleSpecs(
    measuredVehicle,
    ADS_MaintenanceLogDialog.resolveHistoricalEntry(measuredVehicle, standardEntry),
    true
)
local sawUnmeasured = false
for _, spec in ipairs(orderedStandardSpecs) do
    local measured = spec.ratio ~= nil or spec.value ~= nil
        or spec.currentValue ~= nil
    if measured then
        assertEqual(sawUnmeasured, false,
            "measured readings are listed before the unmeasured ones")
    end
    sawUnmeasured = sawUnmeasured or not measured
end

-- The fuel consumption of 110% must not collapse to "100%": the inverted
-- scale keeps its text above the unit ratio.
local consumptionDialog = buildRows(makeVehicle({
    hours = 5.5,
    log = {makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)}
}))
local consumptionValue = nil
local consumptionCell = nil
for _, performanceRow in ipairs(findOverviewSection(consumptionDialog, "performance").items) do
    for _, cellData in ipairs(performanceRow.performanceCells) do
        if cellData.label == "ads_report_system_condition_consumption" then
            consumptionValue = cellData.value
            consumptionCell = cellData
        end
    end
end
assertEqual(
    consumptionValue,
    "110%",
    "the fuel consumption text keeps its value above 100%"
)
assertTrue(
    consumptionCell ~= nil and math.abs(consumptionCell.barValue - 0.8) < 0.001,
    "the fuel consumption bar runs from 100% to 150%"
)
assertEqual(
    consumptionCell.colorIndex,
    3,
    "the fuel consumption of 110% reads as yellow"
)

-- The engine stability bar is a fixed step per symptom and ignores the effect
-- strength: seizure risk 0%, stalling 25%, hesitation 50%, hunting idle 75%.
local function readTextSpec(entry, specKey)
    local resolvedEntry = ADS_MaintenanceLogDialog.resolveHistoricalEntry(measuredVehicle, entry)
    for _, spec in ipairs(ADS_MaintenanceLogDialog.buildHistoricalVehicleSpecs(
        measuredVehicle, resolvedEntry, true)) do
        if spec.key == specKey then
            return spec.textKey, spec.ratio
        end
    end
    return nil, nil
end

-- Steering response is measured only by the sensitivity modifier. Static
-- bias supplies the pull symptom without reducing the response bar.
local steeringSpecKey = "ads_report_system_condition_steering"
local function makeSteeringEntry(activeEffects)
    local entry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
    entry.conditionData.activeEffects = activeEffects
    return entry
end

local steeringText, steeringRatio = readTextSpec(makeSteeringEntry({
    STEERING_SENSITIVITY_MODIFIER = {value = 0.25}
}), steeringSpecKey)
assertEqual(steeringText, "ads_report_steering_sensitivity_reduced",
    "reduced steering sensitivity names its concrete symptom")
assertEqual(steeringRatio, 0.75,
    "the sensitivity modifier alone controls the steering response bar")

steeringText, steeringRatio = readTextSpec(makeSteeringEntry({
    STEERING_STATIC_BIAS_EFFECT = {value = 0.03}
}), steeringSpecKey)
assertEqual(steeringText, "ads_report_steering_pull",
    "static steering bias is presented as steering pull")
assertEqual(steeringRatio, 1,
    "steering pull does not reduce the response bar")

steeringText, steeringRatio = readTextSpec(makeSteeringEntry({
    STEERING_SENSITIVITY_MODIFIER = {value = 0.25},
    STEERING_STATIC_BIAS_EFFECT = {value = 0.03}
}), steeringSpecKey)
assertEqual(steeringText, "ads_report_steering_sensitivity_reduced_and_pull",
    "combined steering symptoms name both reduced sensitivity and pull")
assertEqual(steeringRatio, 0.75,
    "combined symptoms keep the sensitivity-based response bar")

steeringText, steeringRatio = readTextSpec(makeSteeringEntry({
    STEERING_SENSITIVITY_MODIFIER = {value = 0},
    STEERING_STATIC_BIAS_EFFECT = {value = 0}
}), steeringSpecKey)
assertEqual(steeringText, "ads_report_state_optimal",
    "zero steering effects report an optimal state")
assertEqual(steeringRatio, 1,
    "zero steering effects report full response")

steeringText, steeringRatio = readTextSpec(makeSteeringEntry({}), steeringSpecKey)
assertEqual(steeringText, "ads_report_state_optimal",
    "an empty steering effect snapshot reports an optimal state")
assertEqual(steeringRatio, 1,
    "an empty steering effect snapshot reports full response")

local missingSteeringEntry = makeSteeringEntry({})
missingSteeringEntry.conditionData.activeEffects = nil
steeringText, steeringRatio = readTextSpec(missingSteeringEntry, steeringSpecKey)
assertEqual(steeringText, "ads_report_state_optimal",
    "a missing historical effect snapshot keeps the neutral steering label")
assertNil(steeringRatio,
    "a missing historical effect snapshot leaves steering unavailable")

steeringText, steeringRatio = readTextSpec(makeSteeringEntry({
    STEERING_SENSITIVITY_MODIFIER = {value = 0.95}
}), steeringSpecKey)
assertTrue(math.abs(steeringRatio - 0.05) < 0.001,
    "terminal sensitivity loss leaves a five-percent steering response")

for _, case in ipairs({
    {value = -0.4, expected = 1},
    {value = 1.4, expected = 0}
}) do
    steeringText, steeringRatio = readTextSpec(makeSteeringEntry({
        STEERING_SENSITIVITY_MODIFIER = {value = case.value}
    }), steeringSpecKey)
    assertEqual(steeringRatio, case.expected,
        "the steering response bar clamps the sensitivity modifier")
end

for _, level in ipairs({
    ADS_Maintenance.INSPECTION_LEVELS.BREAKDOWNS,
    ADS_Maintenance.INSPECTION_LEVELS.CONSUMABLES
}) do
    local gatedEntry = makeSteeringEntry({
        STEERING_SENSITIVITY_MODIFIER = {value = 0.25},
        STEERING_STATIC_BIAS_EFFECT = {value = 0.03}
    })
    gatedEntry.inspectionLevel = level
    steeringText, steeringRatio = readTextSpec(gatedEntry, steeringSpecKey)
    assertNil(steeringRatio,
        "visual and standard inspections leave steering unavailable")
end

local idleHuntingEntry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
idleHuntingEntry.conditionData.activeEffects.IDLE_HUNTING_EFFECT = {value = 0.9}
local stabilityText, stabilityRatio = readTextSpec(
    idleHuntingEntry, "ads_report_system_condition_engine_stability")
assertEqual(stabilityText, "ads_report_engine_idle_hunting",
    "the hunting idle is named as the stability state")
assertEqual(stabilityRatio, 0.75,
    "the hunting idle reads as a 75% bar")

local hesitationEntry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
hesitationEntry.conditionData.activeEffects.ENGINE_HESITATION_CHANCE = {value = 30}
stabilityText, stabilityRatio = readTextSpec(
    hesitationEntry, "ads_report_system_condition_engine_stability")
assertEqual(stabilityText, "ads_report_engine_hesitation",
    "the hesitation is named as the stability state")
assertEqual(stabilityRatio, 0.5,
    "the hesitation reads as a 50% bar regardless of its strength")

local seizureEntry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
seizureEntry.conditionData.activeEffects.ENGINE_SEIZURE_CHANCE = {value = 60}
seizureEntry.conditionData.activeEffects.IDLE_HUNTING_EFFECT = {value = 0.9}
stabilityText, stabilityRatio = readTextSpec(
    seizureEntry, "ads_report_system_condition_engine_stability")
assertEqual(stabilityText, "ads_report_engine_seizure",
    "the seizure risk overrides the milder symptoms")
assertEqual(stabilityRatio, 0,
    "the seizure risk reads as an empty bar")

-- A zero-delay hard-start entry (the cold-engine marker) reads as optimal, a
-- real delay scales the bar over ten seconds and a starter fault overrides it.
local coldMarkerEntry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
coldMarkerEntry.conditionData.activeEffects.ENGINE_HARD_START_MODIFIER = {value = 0}
local startingText, startingRatio = readTextSpec(
    coldMarkerEntry, "ads_report_system_condition_starting")
assertEqual(startingText, "ads_report_state_optimal",
    "the zero-delay cold-engine marker is not a hard start")
assertEqual(startingRatio, 1,
    "the zero-delay cold-engine marker reads as a full bar")

local hardStartEntry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
hardStartEntry.conditionData.activeEffects.ENGINE_HARD_START_MODIFIER = {value = 2}
startingText, startingRatio = readTextSpec(
    hardStartEntry, "ads_report_system_condition_starting")
assertEqual(startingText, "ads_report_starting_hard",
    "an added crank delay is named as the starting state")
assertTrue(math.abs(startingRatio - 0.8) < 0.001,
    "two added crank seconds read as an 80% bar")

local starterFaultEntry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
starterFaultEntry.conditionData.activeEffects.ENGINE_HARD_START_MODIFIER = {value = 2}
starterFaultEntry.conditionData.activeEffects.STARTER_ENGAGEMENT_FAILURE_EFFECT = {value = 1}
startingText, startingRatio = readTextSpec(
    starterFaultEntry, "ads_report_system_condition_starting")
assertEqual(startingText, "ads_report_starting_starter_fault",
    "the starter fault overrides the hard start")
assertEqual(startingRatio, 0.4,
    "the starter fault reads as a 40% bar")

-- Transmission symptoms share one health scale. The lowest clamped ratio
-- wins, while equal ratios keep the stable order of the presentation table.
local function makeTransmissionEntry(activeEffects)
    local entry = makeMeasuredEntry(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS, 5.0)
    entry.conditionData.activeEffects = activeEffects
    return entry
end

local transmissionCases = {
    {"CLUTCH_SLIP_EFFECT", 0.25, "ads_report_transmission_slipping", 0.75},
    {"GEAR_SHIFT_FAILURE_CHANCE", 0.4,
        "ads_report_transmission_shifting_impaired", 0.6},
    {"GEAR_REJECTION_CHANCE", 10, "ads_report_transmission_gear_rejection", 0.5},
    {"TRANSMISSION_ENGAGEMENT_LAG_AND_HARSH_EFFECT", 0.6,
        "ads_report_transmission_shift_delay", 0.4},
    {"CVT_SLIP_EFFECT", 0.7, "ads_report_transmission_cvt_slipping", 0.3},
    {"CVT_MAX_RATIO_MODIFIER", 0.8,
        "ads_report_transmission_cvt_ratio_limited", 0.2},
    {"CVT_PRESSURE_DROP_CHANCE", 1.5,
        "ads_report_transmission_cvt_pressure_instability", 0.75}
}
for _, case in ipairs(transmissionCases) do
    local textKey, ratio = readTextSpec(
        makeTransmissionEntry({[case[1]] = {value = case[2]}}),
        "ads_report_system_condition_transmission"
    )
    assertEqual(textKey, case[3], case[1] .. " names its concrete symptom")
    assertTrue(math.abs(ratio - case[4]) < 0.001,
        case[1] .. " keeps its transmission health formula")
end

local laterStrongestEntry = makeTransmissionEntry({
    CLUTCH_SLIP_EFFECT = {value = 0.2},
    CVT_SLIP_EFFECT = {value = 0.9}
})
local transmissionText, transmissionRatio = readTextSpec(
    laterStrongestEntry, "ads_report_system_condition_transmission")
assertEqual(transmissionText, "ads_report_transmission_cvt_slipping",
    "a stronger symptom later in the list is selected")
assertTrue(math.abs(transmissionRatio - 0.1) < 0.001,
    "the strongest symptom supplies the transmission bar")

local tiedTransmissionEntry = makeTransmissionEntry({
    CLUTCH_SLIP_EFFECT = {value = 0.5},
    GEAR_SHIFT_FAILURE_CHANCE = {value = 0.5}
})
transmissionText, transmissionRatio = readTextSpec(
    tiedTransmissionEntry, "ads_report_system_condition_transmission")
assertEqual(transmissionText, "ads_report_transmission_slipping",
    "equal transmission ratios keep the current effect order")
assertEqual(transmissionRatio, 0.5,
    "a tied transmission symptom keeps its shared ratio")

local nominalTransmissionEntry = makeTransmissionEntry({
    CLUTCH_SLIP_EFFECT = {value = 0},
    GEAR_SHIFT_FAILURE_CHANCE = {value = 0},
    GEAR_REJECTION_CHANCE = {value = 20},
    TRANSMISSION_ENGAGEMENT_LAG_AND_HARSH_EFFECT = {value = 0},
    CVT_SLIP_EFFECT = {value = 0},
    CVT_MAX_RATIO_MODIFIER = {value = 0},
    CVT_PRESSURE_DROP_CHANCE = {value = 2}
})
transmissionText, transmissionRatio = readTextSpec(
    nominalTransmissionEntry, "ads_report_system_condition_transmission")
assertEqual(transmissionText, "ads_report_state_optimal",
    "zero positive-scale and nominal inverse effects stay optimal")
assertEqual(transmissionRatio, 1,
    "nominal transmission effects show a full bar")

local extremeTransmissionEntry = makeTransmissionEntry({
    GEAR_SHIFT_FAILURE_CHANCE = {value = 3}
})
transmissionText, transmissionRatio = readTextSpec(
    extremeTransmissionEntry, "ads_report_system_condition_transmission")
assertEqual(transmissionText, "ads_report_transmission_shifting_impaired",
    "an extreme effect keeps its concrete symptom")
assertEqual(transmissionRatio, 0,
    "an extreme effect is clamped to an empty bar")

local inverseZeroEntry = makeTransmissionEntry({
    CVT_PRESSURE_DROP_CHANCE = {value = 0}
})
transmissionText, transmissionRatio = readTextSpec(
    inverseZeroEntry, "ads_report_system_condition_transmission")
assertEqual(transmissionText, "ads_report_transmission_cvt_pressure_instability",
    "inverse zero keeps its concrete symptom")
assertEqual(transmissionRatio, 0,
    "inverse zero keeps the preserved zero-ratio formula")

local missingTransmissionSnapshot = makeTransmissionEntry(nil)
transmissionText, transmissionRatio = readTextSpec(
    missingTransmissionSnapshot, "ads_report_system_condition_transmission")
assertEqual(transmissionText, "ads_report_state_optimal",
    "a historical entry without an effect snapshot keeps its fallback text")
assertNil(transmissionRatio,
    "a historical entry without an effect snapshot keeps the reading unknown")

local emptyTransmissionSnapshot = makeTransmissionEntry({})
transmissionText, transmissionRatio = readTextSpec(
    emptyTransmissionSnapshot, "ads_report_system_condition_transmission")
assertEqual(transmissionText, "ads_report_state_optimal",
    "an empty effect snapshot reports an optimal transmission")
assertEqual(transmissionRatio, 1,
    "an empty effect snapshot reports a measured full bar")

-- ==========================================================
--      WORK CONFIRMATIONS UPDATE ONLY THE AFFECTED READINGS
-- ==========================================================

local workLog = {
    makeInspectionEntry(1, 5.0, {
        level = ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS,
        condition = 0.85,
        service = 0.9,
        breakdowns = {},
        consumables = {
            oilFilter = {clogging = 0.3},
            motorOil = {level = 0.6, quality = 0.9}
        },
        components = {}
    }),
    makeWorkEntry(2, 5.1, ADS_Maintenance.PROCEDURE_TYPES.REPLACE_CONSUMABLE, "oilFilter", {
        consumables = {oilFilter = {clogging = 0.0}}
    }),
    makeWorkEntry(3, 5.1, ADS_Maintenance.PROCEDURE_TYPES.TOP_UP_FLUID, "motorOil", {
        consumables = {motorOil = {level = 1.0, quality = 0.55}}
    })
}

local workVehicle = makeVehicle({hours = 5.15, log = workLog})
local workDialog = buildRows(workVehicle)
local replacedFilter = findConsumableRow(workDialog.maintenanceData, "oilFilter")
assertContains(
    replacedFilter.detailDescription,
    "Replaced",
    "filter card shows the confirmed replacement"
)
assertEqual(
    replacedFilter.detailMetrics[1].value,
    "100%",
    "filter condition is confirmed by the replacement"
)
assertEqual(
    replacedFilter.freshness,
    "",
    "a current reading carries no freshness mark"
)
assertNil(
    replacedFilter.detailStaleText,
    "a current reading needs no stale footer"
)
local toppedOil = findConsumableRow(workDialog.maintenanceData, "motorOil")
assertContains(
    toppedOil.detailDescription,
    "Topped up",
    "oil card shows the confirmed top-up"
)
assertContains(
    toppedOil.detailDescription,
    "Quality:",
    "remaining old measurements are called out next to the work result"
)
assertTrue(toppedOil.sourceEntry ~= nil, "confirmed work points to its log entry")

-- ==========================================================
--     PLAYER-VISIBLE OVERHEAT MARKS THE AFFECTED SYSTEM
-- ==========================================================

local overheatVehicle = makeVehicle({
    hours = 10.0,
    log = {
        makeInspectionEntry(1, 5.0, {
            level = ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS,
            condition = 0.85,
            service = 0.9,
            breakdowns = {},
            consumables = {},
            components = {
                radiator = {
                    resource = 0.8,
                    stress = 0.2,
                    efficiency = 0.9,
                    breakdownProgress = 0.0,
                    partType = "oem",
                    resourceState = "good"
                }
            }
        })
    },
    engineTemperature = 130
})
local overheatDialog = buildRows(overheatVehicle)
local overheatRadiator = findRow(overheatDialog.repairData, "radiator")
assertEqual(
    overheatRadiator.freshnessState,
    "recheck",
    "overheating asks for a fresh check of its components"
)
assertEqual(
    overheatRadiator.freshness,
    "Recheck",
    "the recheck mark is visible in the row"
)
assertContains(
    overheatDialog.repairSections[1].title,
    "Recheck",
    "the affected system itself is marked"
)
assertEqual(removedProviderCalls, 0, "removed provider is absent from the ordered registry")

;(function()
    local tractor = makeVehicle({hours = 0})
    local loader = makeVehicle({hours = 0, log = {
        makeBaselineEntry(1, 0, {components = {
            radiator = {resource = 0.62, stress = 0.1, efficiency = 1, partType = "oem", resourceState = "normal"}
        }})
    }})
    function loader:getFullName() return "Quicke Q4M" end
    local getLubricationTarget = ADS_Maintenance.getLubricationTarget
    ADS_Maintenance.getLubricationTarget = function(vehicle, ...)
        if vehicle == tractor then return loader, "testLoader" end
        return getLubricationTarget(vehicle, ...)
    end
    local dialog = buildRows(tractor)
    local rootRow = findRow(dialog.repairData, "radiator")
    local loaderRow
    for _, row in ipairs(dialog.repairData) do
        if row.expansionKey == "component:radiator@testLoader" then loaderRow = row end
    end
    assertTrue(loaderRow ~= nil, "maintenance dialog includes the attached model's component row")
    assertEqual(loaderRow.sizeBadge.text, "Quicke Q4M", "the row identifies the attached loader")
    assertEqual(loaderRow.secondaryId, "component_radiator@testLoader_replace", "cart action is scoped to the loader")
    assertNear(loaderRow.resource, 0.62, "row uses the loader's diagnostic reading")
    assertEqual(rootRow.secondaryId, "component_radiator_replace", "tractor action keeps its original identifier")
    assertEqual(rootRow.sizeBadge, nil, "tractor action has no loader badge")
    ADS_Maintenance.getLubricationTarget = getLubricationTarget
    assertEqual(findRow(buildRows(tractor).repairData, "radiator").sizeBadge, nil,
        "tractor without attachment retains its normal component row")

    local oldImplementState = ADS_ImplementState
    dofile("scripts/core/ADS_ImplementState.lua")
    loader.spec_AdvancedDamageSystemImplement = loader.spec_AdvancedDamageSystem
    loader.spec_AdvancedDamageSystemImplement.implementCapabilities = {isTractorFrontLoader = true}
    loader.spec_AdvancedDamageSystem = nil
    local applicability = ADS_Consumables.isConsumableApplicable
    local getKind, getGrease = ADS_Consumables.getConsumableKind, ADS_Consumables.getRecommendedGreaseType
    local quoteProcedure = ADS_Maintenance.quoteProcedure
    local greaseKey = "implementJointLubrication"
    ADS_Consumables.isConsumableApplicable = function(vehicle, key)
        if vehicle == loader then return key == greaseKey end
        return applicability(vehicle, key)
    end
    ADS_Consumables.getConsumableKind = function(key)
        return key == greaseKey and "lubrication" or getKind(key)
    end
    ADS_Consumables.getRecommendedGreaseType = function() return "ORIGINAL" end
    ADS_Maintenance.quoteProcedure = function(vehicle, procedure, ...)
        if procedure.targetId == greaseKey then return {allowed = true, price = 1, workHours = 1} end
        return quoteProcedure(vehicle, procedure, ...)
    end
    local standalone = buildRows(loader)
    assertEqual(#standalone.maintenanceData, 1, "detached loader has only its grease point in maintenance")
    assertEqual(standalone.maintenanceData[1].consumableKey, greaseKey, "standalone action targets the loader grease")
    assertEqual(standalone.maintenanceData[1].tooltipConsumableKey, "loaderLubrication",
        "standalone grease uses the loader tooltip")
    assertEqual(standalone.maintenanceData[1].primaryId, "consumable_implementJointLubrication_lubricate",
        "detached item creates a direct work order without an attached loader ID")
    assertEqual(#standalone.repairData, 1, "detached loader lists its own component only")
    assertEqual(#standalone.additionalWorkSections, 0, "detached loader has no vehicle upgrade cards")
    ADS_Consumables.isConsumableApplicable = applicability
    ADS_Consumables.getConsumableKind, ADS_Consumables.getRecommendedGreaseType = getKind, getGrease
    ADS_Maintenance.quoteProcedure = quoteProcedure
    ADS_ImplementState = oldImplementState
end)()

-- Reuse the same rendered slot through installation, disabling and restoring.
;(function()
    local vehicle = makeVehicle({hours = 1})
    function vehicle:hasBreakdown(id) return self._breakdowns[id] == true end
    local dialog = buildRows(vehicle)
    dialog.orderSelection, dialog.additionalWorksList = {}, {}
    local function noop() end
    dialog.isManageList = function() return false end
    dialog.syncOrderControls, dialog.refreshOrderSummary = noop, noop
    dialog.setupServiceLists, dialog.updateHeaderTime = noop, noop
    local function text()
        return {textColor = {1, 1, 1, 1}, setText = function(self, value) self.value = value end,
            setTextColor = noop, setTextFocusedColor = noop, setTextHighlightedColor = noop, setTextSelectedColor = noop}
    end
    local button = {setVisible = noop, setSelected = noop,
        setDisabled = function(self, value) self.disabled = value end}
    local fields = {Status = text(), Action = text(), Note = text(), Title = text(), [""] = button}
    local function render()
        local count = 0
        for section, group in ipairs(dialog.additionalWorkSections) do
            for index, row in ipairs(group.items) do
                for slot, card in ipairs(row.cards) do
                    if card.definition.exclusiveGroup == "hydraulicAutoThrottle" then
                        count = count + 1
                        local cell = {getAttribute = function(_, name)
                            return fields[name:match("^card" .. slot .. "(.*)$")]
                        end}
                        dialog:populateCellForItemInSection(dialog.additionalWorksList, section, index, cell)
                    end
                end
            end
        end
        assertEqual(count, 1, "one card per upgrade")
    end
    render()
    assertEqual(button.adsAdditionalWorkId, "hydraulicAutoThrottle", "unfitted card offers installation")
    vehicle._breakdowns.HYDRAULIC_AUTO_THROTTLE = true
    dialog:buildServiceData()
    render()
    assertEqual(fields.Status.value, "Installed", "fitted kit keeps the installed status")
    assertEqual(fields.Title.value, "Hydraulic auto-throttle", "card title identifies the equipment")
    assertEqual(fields.Action.value, "ads_ws_additional_disable_auto_throttle_name", "button names the reverse action")
    assertTrue(not button.disabled and fields.Note.value:match("^%d") ~= nil, "reverse action is clickable and quoted")
    dialog:onClickAdditionalWork(button)
    render()
    assertTrue(dialog.orderSelection.additional_disableHydraulicAutoThrottle, "cart records the explicit action")
    assertEqual(fields.Status.value, "In order", "card confirms selection")
    assertEqual(fields.Action.value, "Remove from order", "a selected action can be undone")
    dialog:onClickAdditionalWork(button)
    assertEqual(dialog.orderSelection.additional_disableHydraulicAutoThrottle, false, "clicking again cancels selection")
    vehicle._breakdowns.HYDRAULIC_AUTO_THROTTLE_DISABLED = true
    dialog:buildServiceData()
    render()
    assertEqual(fields.Status.value, "Disabled", "switching off keeps a distinct status")
    assertEqual(button.adsAdditionalWorkId, "enableHydraulicAutoThrottle", "disabled card restores the original mode")
end)()

print("ADS_WorkshopPresentationTest: PASS")

-- ==========================================================
--                 SELF-SERVICE COMPONENT ACTIONS
-- ==========================================================

;(function()
    g_currentModName = "ADS_TEST"
    dofile("scripts/items/ADS_SparePartsBox.lua")
    dofile("scripts/core/workshop/ADS_PlayerWorkshop.lua")
    local selfDialog = buildRows(makeVehicle({hours = 1}))
    local function getComponentAction(id)
        local handler = ADS_WorkshopDialog.onClickOrderAction
        for index = 1, 100 do
            local name, value = debug.getupvalue(handler, index)
            if name == "ORDER_ITEM_BY_ID" then return assert(value["component_radiator_" .. id]) end
            if name == nil then break end
        end
        error("Missing workshop action registry")
    end
    selfDialog.workshopType = AdvancedDamageSystem.WORKSHOP.PLAYER
    selfDialog:buildServiceData()
    for _, id in ipairs({"repair", "replace"}) do
        local action = getComponentAction(id)
        assertEqual(action.disabled, true, "self-service " .. id .. " is disabled in the workshop window")
        assertEqual(action.handWork, true, "self-service " .. id .. " is marked as work at the vehicle")
        assertTrue(action.blockedReasonText ~= nil, "the action explains the impact-wrench workflow")
    end
end)()

-- Issue 361: the action button, the order and the service packages of the own
-- workshop staff agree on the stock material they use.
;(function()
    local P, C, M, W = ADS_PlayerWorkshop, ADS_Consumables, ADS_Maintenance, ADS_Workshop
    local saved = {}
    local function replace(owner, key, value)
        saved[#saved + 1] = {owner, key, owner[key]}
        owner[key] = value
    end
    local grease, oil = "workUnitLubrication", "motorOil"
    local amounts, buysMissing = {}, false
    local applicability, getKind, quoteProcedure = C.isConsumableApplicable, C.getConsumableKind, M.quoteProcedure
    replace(C, "isConsumableApplicable", function(vehicle, key) return key == grease or applicability(vehicle, key) end)
    replace(C, "getConsumableKind", function(key) return key == grease and "lubrication" or getKind(key) end)
    replace(C, "getRecommendedGreaseType", function() return "PREMIUM" end)
    replace(P, "usesPhysicalParts", function() return true end)
    replace(P, "isSelfService", function() return false end)
    replace(P, "canBuyMissingParts", function() return buysMissing end)
    replace(P, "getUsedPartsMode", function() return "any" end)
    replace(P, "getStockNeed", function(_, procedure)
        if procedure.targetId ~= grease and procedure.targetId ~= oil then return nil end
        return {kind = procedure.targetId == grease and "grease" or "fluid", key = procedure.targetId,
            tier = procedure.consumableQuality, amount = 60}
    end)
    replace(P, "getStockAmount", function(need) return amounts[need.key .. need.tier] or 0 end)
    replace(M, "quoteProcedure", function(vehicle, procedure, ctx, options)
        if procedure.targetId ~= grease and procedure.targetId ~= oil then
            return quoteProcedure(vehicle, procedure, ctx, options)
        end
        local allowed, reason, args = W.checkProcedure({}, vehicle, procedure, {}, options)
        if reason ~= nil and reason ~= "stockMaterialMissing" then error("unexpected refusal " .. reason) end
        return {allowed = allowed, reason = reason, reasonArgs = args, blockedByWorkshop = not allowed,
            procedure = procedure, price = 0, workHours = 1}
    end)
    local texts = {ads_ws_error_stockGreaseMissing = "No grease. Recommended: %s",
        ads_grease_type_premium = "Bearing grease"}
    local getText = g_i18n.getText
    replace(g_i18n, "getText", function(self, key) return texts[key] or getText(self, key) end)

    local function upvalue(handler, wanted)
        for index = 1, 200 do
            local name, value = debug.getupvalue(handler, index)
            if name == wanted then return value end
            if name == nil then break end
        end
        error("Missing workshop closure " .. wanted)
    end
    local getQuality = upvalue(ADS_WorkshopDialog.onClickOrderAction, "getOrderItemQuality")
    local getBlockReason = upvalue(upvalue(ADS_WorkshopDialog.populateCellForItemInSection,
        "populateServiceDetails"), "getWorkshopBlockReason")
    local dialog = buildRows(makeVehicle({hours = 1, log = {makeBaselineEntry(1, 1, {
        consumables = {[grease] = {level = 0.5}, [oil] = {level = 0.5, quality = 1}},
        components = {}, activeBreakdowns = {}
    })}}))
    dialog.partsInventory = {boxes = {}, stock = {}}
    dialog.syncOrderControls, dialog.refreshOrderSummary = function() end, function() end
    dialog.setupServiceLists, dialog.updateHeaderTime = function() end, function() end
    local greaseId, topUpId = "consumable_workUnitLubrication_lubricate", "consumable_motorOil_top_up"
    local function stock(values)
        amounts, dialog.orderSelection, dialog.orderQualityById = values, {}, {}
        dialog:buildServiceData()
        local items = upvalue(ADS_WorkshopDialog.onClickOrderAction, "ORDER_ITEM_BY_ID")
        return assert(items[greaseId]), assert(items[topUpId])
    end

    local lubricate = stock({[grease .. "LIZARD"] = 2000})
    assertEqual(lubricate.disabled, false, "another sufficient grease enables lubrication")
    assertEqual(getQuality(dialog, lubricate), "LIZARD", "the order takes the grease in stock")
    dialog:onClickServicePackage({name = "basic"})
    assertEqual(dialog.orderSelection[greaseId], true, "a service package includes the lubrication")
    assertEqual(dialog.orderQualityById[greaseId], "LIZARD", "a service package takes the grease in stock")
    dialog:onClickApplyQuality()
    assertEqual(dialog.orderQualityById[greaseId], "LIZARD", "applying a grade keeps the usable grease")

    lubricate = stock({[grease .. "LIZARD"] = 2000, [grease .. "PREMIUM"] = 60})
    assertEqual(getQuality(dialog, lubricate), "PREMIUM", "the recommended grease comes first")
    lubricate = stock({[grease .. "LIZARD"] = 2000, [grease .. "PREMIUM"] = 59})
    assertEqual(getQuality(dialog, lubricate), "LIZARD", "too little recommended grease is not chosen")
    dialog.orderQualityById[greaseId] = "PREMIUM"
    assertEqual(getQuality(dialog, lubricate), "PREMIUM", "a type picked by the player is kept")

    lubricate = stock({})
    assertEqual(lubricate.disabled, false, "lubrication can be planned without grease")
    assertEqual(getQuality(dialog, lubricate), "PREMIUM", "the plan keeps the recommended grease")
    local quote = M.quoteProcedure(dialog.vehicle, {type = M.PROCEDURE_TYPES.LUBRICATE, targetId = grease,
        consumableQuality = "PREMIUM"}, {}, {partsInventory = dialog.partsInventory})
    assertEqual(quote.allowed, false, "work still needs the grease")
    assertEqual(getBlockReason(dialog, quote), "No grease. Recommended: Bearing grease",
        "the shortage names the recommended grease")

    local _, topUp = stock({[oil .. "PREMIUM"] = 60})
    assertEqual(topUp.disabled, false, "another sufficient oil grade enables the top-up")
    assertEqual(getQuality(dialog, topUp), "PREMIUM", "the top-up takes the oil in stock")
    _, topUp = stock({[oil .. "LIZARD"] = 60, [oil .. "ORIGINAL"] = 60})
    assertEqual(getQuality(dialog, topUp), "ORIGINAL", "the default oil grade comes first")
    _, topUp = stock({})
    assertEqual(topUp.disabled, false, "a top-up can be planned without oil")

    buysMissing = true
    lubricate = stock({})
    assertEqual(lubricate.disabled, false, "the storekeeper buys missing grease")
    assertEqual(getQuality(dialog, lubricate), "PREMIUM", "the storekeeper buys the recommended grease")

    for index = #saved, 1, -1 do saved[index][1][saved[index][2]] = saved[index][3] end
    print("ADS_WorkshopPresentation: stock material choice passed")
end)()

-- A different vehicle's maintenance counters change the global quote epoch.
-- Rebuilding the self-service lists must preserve the player's open details.
;(function()
    local savedState, savedMission = ADS_WorkshopState, g_currentMission
    local savedSuperClass = ADS_WorkshopDialog.superClass
    dofile("gui/dialogs/workshop/ADS_WorkshopManagePage.lua")
    dofile("scripts/core/workshop/ADS_WorkshopState.lua")
    ADS_WorkshopState.registerModule("maintenanceCondition", {
        scope = "vehicle", version = 2,
        createDefault = function() return {badMs = {}, componentHours = {}} end
    })
    local vehicle = makeVehicle({hours = 1, log = {
        makeBaselineEntry(1, 1, {
            consumables = {oilFilter = {clogging = 0.95}},
            components = {radiator = {resource = 0.1, stress = 0, efficiency = 1,
                partType = "oem", resourceState = "terrible"}},
            activeBreakdowns = {}
        })
    }})
    vehicle.uniqueId = "viewedTractor"
    vehicle.rootNode = {x = 0, y = 0, z = 0}
    vehicle.size = {width = 3, length = 6}
    vehicle.getCurrentStatus = function() return "ready" end
    g_currentMission = {vehicleSystem = {vehicles = {}}}
    local dialog = buildRows(vehicle)
    dialog.workshopType = AdvancedDamageSystem.WORKSHOP.PLAYER
    dialog.partsInventory = ADS_PlayerWorkshop.scanParts(vehicle)
    dialog:buildServiceData()
    assertEqual(ADS_PlayerWorkshop.getLocation(vehicle), ADS_PlayerWorkshop.LOCATIONS.FIELD,
        "expansion regression uses field self-service")
    local function list()
        return {reloadData = function() end, setDataSource = function() end, setDelegate = function() end}
    end
    dialog.maintenanceList, dialog.repairList, dialog.overviewList = list(), list(), list()
    dialog.expandedServiceRows = {}
    local function position(sections, icon)
        for section, data in ipairs(sections) do
            for index, row in ipairs(data.items) do
                if row.icon == icon then return section, index, row end
            end
        end
        error("Missing service row: " .. icon)
    end
    local ms, mi, filter = position(dialog.maintenanceSections, "consumables/oilFilter.dds")
    local rs, ri = position(dialog.repairSections, "components/radiator.dds")
    local os, oi, overviewFilter = position(dialog.overviewSections, filter.icon)
    dialog:onClickExpandServiceRow({adsServiceRow = filter, adsServiceList = dialog.maintenanceList})
    dialog:onClickServiceRow(dialog.repairList, rs, ri)
    assertEqual(dialog:getCellTypeForItemInSection(dialog.overviewList, os, oi),
        "overviewRowTemplate", "maintenance expansion leaves overview collapsed")
    dialog:onClickExpandServiceRow({adsServiceRow = overviewFilter, adsServiceList = dialog.overviewList})
    dialog.isDialogOpen = true
    dialog.screenContextSignature = ADS_Workshop.getContextSignature(
        ADS_Workshop.getContext(dialog.workshopType, vehicle))
    dialog.screenQuoteEpoch = ADS_Workshop.getQuoteEpoch()
    dialog.lastObservedStatus = "ready"
    dialog.lastObservedCompletedCount, dialog.lastObservedPendingCount = 0, 0
    dialog.lastObservedLogCount = #vehicle.spec_AdvancedDamageSystem.maintenanceLog
    dialog.lastObservedHoldKey = ""
    dialog.updateHeaderTime = function() end
    dialog.updateScreen = function(self)
        self.screenContextSignature = ADS_Workshop.getContextSignature(
            ADS_Workshop.getContext(self.workshopType, vehicle))
        self.screenQuoteEpoch = ADS_Workshop.getQuoteEpoch()
    end
    dialog.syncOrderControls, dialog.refreshOrderSummary = function() end, function() end
    dialog.updateInspectionState = function() end
    ADS_WorkshopDialog.superClass = function() return {update = function() end} end
    local signature = dialog.screenContextSignature
    for step = 1, 3 do
        local payload = ADS_WorkshopState.serializeData({badMs = {motorOil = step * 250}, componentHours = {}})
        assertTrue(ADS_WorkshopState.applySync("maintenanceCondition", "vehicle", "otherTractor", 2, payload),
            "receive another vehicle's maintenance counters")
        dialog:update(1000)
        assertEqual(dialog.screenContextSignature, signature, "current workshop parameters stay unchanged")
        assertTrue(dialog.maintenanceSections[ms].items[mi] ~= filter, "refresh actually replaces row objects")
        assertEqual(dialog:getCellTypeForItemInSection(dialog.maintenanceList, ms, mi),
            "maintenanceExpandedRowTemplate", "filter details survive repeated synchronization")
        assertEqual(dialog:getCellTypeForItemInSection(dialog.repairList, rs, ri),
            "repairExpandedRowTemplate", "component details survive repeated synchronization")
        assertEqual(dialog:getCellTypeForItemInSection(dialog.overviewList, os, oi),
            "overviewExpandedRowTemplate", "overview details survive repeated synchronization")
    end
    dialog:onClickServiceRow(dialog.maintenanceList, ms, mi)
    dialog:buildServiceData()
    assertEqual(dialog:getCellTypeForItemInSection(dialog.maintenanceList, ms, mi),
        "maintenanceRowTemplate", "explicit collapse survives a rebuild")
    assertEqual(dialog:getCellTypeForItemInSection(dialog.overviewList, os, oi),
        "overviewExpandedRowTemplate", "maintenance collapse leaves overview expanded")
    ADS_WorkshopState, g_currentMission = savedState, savedMission
    ADS_WorkshopDialog.superClass = savedSuperClass
    print("ADS_WorkshopPresentation: expanded details survive unrelated synchronization")
end)()

-- C4: the executor switch of the own workshop.
;(function()
    local W = AdvancedDamageSystem.WORKSHOP
    local savedOwn, savedMission = ADS_OwnWorkshop, g_currentMission
    g_currentMission = {getFarmId = function() return 1 end}
    local staffCount, siteType = 0, W.OWN
    ADS_OwnWorkshop = {
        getRecord = function() return {} end,
        getStaffCount = function() return staffCount end,
        getGuestProvider = function() return nil end,
        isStaffType = function(workshopType) return workshopType == W.OWN or workshopType == W.OWN_MOBILE end,
        getSiteWorkshopType = function() return siteType end
    }
    local vehicle = {getOwnerFarmId = function() return 1 end}
    local function resolve(workshopType)
        local dialog = {workshopType = workshopType}
        ADS_WorkshopDialog.resolveExecutor(dialog, vehicle)
        return dialog
    end
    local d = resolve(W.PLAYER)
    assertEqual(d.workshopType, W.PLAYER, "the wrench opens with the player")
    assertEqual(d.executorSwitch, true, "the switch is offered in the own workshop")
    d = resolve(W.OWN)
    assertEqual(d.workshopType, W.PLAYER, "without staff the trigger opens with the player")
    staffCount = 1
    d = resolve(W.OWN)
    assertEqual(d.workshopType, W.OWN, "with staff the trigger opens with the staff")
    siteType = nil
    d = resolve(W.PLAYER)
    assertEqual(d.executorSwitch, false, "outside the own workshop there is no switch")
    d = resolve(W.DEALER)
    assertEqual(d.executorSwitch, false, "other workshops have no switch")
    ADS_OwnWorkshop, g_currentMission = savedOwn, savedMission
    print("ADS_WorkshopPresentation: executor switch passed")
end)()

-- C5: storage sections of the management page.
;(function()
    dofile("gui/dialogs/workshop/ADS_WorkshopManagePage.lua")
    local savedOwn = ADS_OwnWorkshop
    local function entry(group, key, kind, total, reserved, details)
        local result = {group = group, key = key, kind = kind, total = total, reserved = reserved or 0,
            details = details, detailIndex = {}}
        return result
    end
    local storage = {site = {}, radius = 30, entries = {}, list = {
        entry("parts", "turbocharger", "box", 2, 1, {
            {vehicleName = "Fendt", tier = "OEM", amount = 2, reserved = 0},
            {vehicleName = "Deutz", tier = "PREMIUM", amount = 0, reserved = 1}}),
        entry("fluids", "grease", "grease", 1200, 0, {{tier = "PREMIUM", amount = 1200, reserved = 0}}),
        entry("fluids", "motorOil", "fluid", 17.5, 0, {
            {tier = "PREMIUM", amount = 7.5, reserved = 0}, {tier = "ORIGINAL", amount = 10, reserved = 0}}),
        entry("consumables", "battery", "pack", 6, 0, {{grade = "M", tier = "ORIGINAL", amount = 6, reserved = 0}})
    }}
    ADS_OwnWorkshop = {getStorage = function() return storage end}
    local page = {expandedStorage = {motorOil = true, turbocharger = true}}
    local sections = ADS_WorkshopDialog.buildStorageSections(page)
    assertEqual(#sections, 3, "three storage groups")
    local fluids = sections[1].rows
    assertEqual(fluids[1].storageKey, "motorOil", "oil first")
    assertEqual(fluids[1].amount:sub(1, 5), "17.5 ", "oil total")
    assertEqual(fluids[2].template, "storageDetailTemplate", "expanded oil lines")
    assertEqual(fluids[2].tierBadge ~= nil, true, "quality badge on the line")
    assertEqual(fluids[4].storageKey, "grease", "grease after the oils")
    local parts = sections[3].rows
    assertEqual(#parts, 3, "part row and two vehicle lines")
    assertEqual(parts[2].name, "Deutz", "vehicles sorted by name")
    assertEqual(parts[2].amount ~= nil and parts[2].amount:find("ads_own_storage_reserved", 1, true) ~= nil
        or parts[2].amount:find("1", 1, true) ~= nil, true, "reserved count shown")
    storage.list = {}
    sections = ADS_WorkshopDialog.buildStorageSections(page)
    assertEqual(#sections, 1, "empty storage message")
    ADS_OwnWorkshop = savedOwn
    print("ADS_WorkshopPresentation: storage sections passed")
end)()

-- A failed population leaves SmoothList's section/index fields unassigned.
-- Use a real RoundCorner-style color table without an invented setColor API.
;(function()
    local savedGuiOverlay = GuiOverlay
    GuiOverlay = {STATE_FOCUSED = 1, STATE_HIGHLIGHTED = 2, STATE_SELECTED = 3, STATE_DISABLED = 4}
    local savedGuiUtils = GuiUtils
    local savedBounds = ADS_WorkshopDialog.helpers.setElementBoundsPx
    GuiUtils = {getNormalizedScreenValues = function() return {1, 1} end}
    ADS_WorkshopDialog.helpers.setElementBoundsPx = function(e, x, y, width, height)
        if e ~= nil then e.position = {x, y}; e.size = {width, height} end
    end
    local elements = {}
    local function element()
        local e = {}
        function e:setText(value) self.text = value end
        function e:setVisible(value) self.visible = value end
        function e:setDisabled(value) self.disabled = value end
        function e:setImageFilename(value) self.filename = value end
        function e:setImageColor(state, r, g, b, a)
            self.imageColors = self.imageColors or {}
            self.imageColors[state or 0] = {r, g, b, a}
        end
        function e:setTextColor(r, g, b, a) self.textColor = {r, g, b, a} end
        e.setTextFocusedColor = e.setTextColor
        e.setTextHighlightedColor = e.setTextColor
        e.setTextSelectedColor = e.setTextColor
        return e
    end
    elements.card1Banner = {color = {0, 0, 0, 1}}
    elements.card1InstalledFrame = element()
    elements.card1InstalledFrame.color = {0.22323, 0.40724, 0.00368, 1}
    elements.card1Border = element()
    elements.card1Border.color = {0.086, 0.086, 0.094, 1}
    local cell = {getAttribute = function(_, name)
        elements[name] = elements[name] or element()
        return elements[name]
    end}
    local card = {title = "Mechanic", status = "Hired", icon = "own_staff_mechanic.dds",
        active = true, levels = {}}
    for level = 1, 3 do
        card.levels[level] = {title = "Level " .. level, state = "Next", description = "Work",
            reached = level == 1, current = level == 1, requirement = "", details = ""}
    end
    local page = {manageSections = {{cards = {card}}}}
    ADS_WorkshopDialog.populateManageCell(page, {}, 1, 1, cell)
    assertEqual(elements.card1Banner.setColor, nil, "RoundCorner has no setColor method")
    assertNear(elements.card1Banner.color[1], elements.card1InstalledFrame.color[1], "active banner color")
    assertEqual(elements.card1Title.text, "Mechanic", "population reaches the card title")
    assertEqual(elements.card1Action.disabled, true, "population reaches the action button")
    assertNear(elements.card1Action.size[1], 298, "no remove button leaves a full width action")
    assertEqual(elements.card1Level1.visible, true, "staff level block visible")
    assertEqual(elements.card1InstalledFrame.visible, true, "hired card uses tuning frame")
    assertNear(elements.card1Icon.imageColors[0][1], elements.card1InstalledFrame.color[1],
        "hired icon uses the frame green")
    assertEqual(elements.card1Level1Icon.visible, true, "achieved level uses tick")
    assertEqual(elements.card1Level2LockedIcon.visible, true, "future level uses lock")
    assertNear(elements.card1Level1.position[2], elements.card1Level2.position[2]
        + elements.card1Level2.size[2], "level blocks have no gap")
    assertNear(elements.card1Level3.position[2], 42, "last level touches footer divider")
    local staffHeight = elements.card1.size[2]
    local boundaries = {}
    for level = 1, 3 do boundaries[level] = elements["card1Level" .. level].position[2] end
    card.levels[1].description = "Short"
    card.levels[2].description = "A longer benefit\nSecond line\nThird line"
    card.levels[2].requirement = "Required equipment"
    card.remove = {kind = "fire", target = "mechanic"}
    ADS_WorkshopDialog.populateManageCell(page, {}, 1, 1, cell)
    assertNear(elements.card1Action.size[1], 260, "visible fire button reserves action space")
    assertEqual(elements.card1Remove.visible, true, "fire button is visible")
    assertNear(elements.card1.size[2], staffHeight, "different content keeps the same card height")
    for level = 1, 3 do
        assertNear(elements["card1Level" .. level].position[2], boundaries[level],
            "different benefits keep the same level boundaries")
    end
    assertNear(elements.card1Status.textColor[1], 1, "active header text is white")
    page.manageSections[1].cards[1] = {title = "Lift", status = "Not owned",
        icon = "own_equipment_lift.dds", active = false, description = "Equipment"}
    ADS_WorkshopDialog.populateManageCell(page, {}, 1, 1, cell)
    assertNear(elements.card1Banner.color[1], elements.card1Border.color[1], "inactive reused banner color")
    assertEqual(elements.card1Description.visible, true, "equipment description visible")
    assertNear(elements.card1Action.size[1], 298, "reused equipment action expands without a sale button")
    assertEqual(elements.card1Remove.visible, false, "reused equipment hides the fire button")
    assertEqual(elements.card1Level1.visible, false, "reused staff level block hidden")
    assertEqual(elements.card1InstalledFrame.visible, false, "unowned card hides tuning frame")
    assertNear(elements.card1Icon.imageColors[0][1], 0.64, "unowned reused icon is grey")
    assertNear(elements.card1Icon.imageColors[GuiOverlay.STATE_FOCUSED][1], 0.64,
        "unowned icon stays grey on focus")
    assertNear(elements.card1.size[2], 192, "equipment uses compact card height")
    assertNear(elements.card1Description.size[2], 58, "compact equipment retains wrapped description space")
    assertNear(elements.card1FooterDivider.position[2], 42, "compact equipment footer follows the description")
    assertNear(elements.card1Status.textColor[1], 1, "inactive header text is white")
    page.manageSections[1].cards[1].remove = {kind = "sell", target = "lift"}
    ADS_WorkshopDialog.populateManageCell(page, {}, 1, 1, cell)
    assertNear(elements.card1Action.size[1], 260, "visible sale button reserves action space")
    assertEqual(elements.card1Remove.visible, true, "sale button is visible")
    GuiOverlay = savedGuiOverlay
    GuiUtils = savedGuiUtils
    ADS_WorkshopDialog.helpers.setElementBoundsPx = savedBounds
    print("ADS_WorkshopPresentation: RoundCorner card population passed")
end)()

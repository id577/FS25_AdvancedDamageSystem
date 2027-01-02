-- Automatic service uses the recommended grease separately for the rear links and PTO shaft.
-- Chain oil quotes and stock withdrawals cover only the missing volume.
-- Service state, work orders, history and fleet interval scaling. Interval scaling
-- preserves elapsed progress using a virtual counter origin and a saved server
-- wear-rate baseline; the existing streams synchronize the resulting state.
-- A first handover uses the chosen interval even when settings were changed
-- after onLoad. Explicit reinitialization retains a player's custom interval.
-- Player cancellations identify the displayed order before any settlement.
-- Insufficient funds for follow-up work use the cost warning on the local HUD.
-- Join and re-enable snapshots replace the entire client history and its
-- last-entry reference. Ordinary updates still send individual receipts.
-- Vehicle and implement updates separate orders and progress from the last
-- inspection, confirmed observations and partial zone sweep. Joins retain
-- the complete maintenance block.
-- A mounted front loader uses the tractor's inspection access and equipment.
-- Boom scan time scales with component count. The boom retains its own
-- zone readings, partial sweep and completed report.
-- Savegames and both vehicle streams retain confirmed self-service steps
-- and the automatic mode on the procedure that owns them.
-- Tuning cards select an explicit installation, removal or switch operation.
-- Recheck the requested action at completion, never invert a stale order.
-- Service origins and elapsed intervals use real operating hours. IOT scaling
-- belongs to presentation only; historical odometer readings stay unchanged.
-- Recover a wrapped service origin only when the oil record confirms it.
-- Manual material use shares the history model and groups by calendar date;
-- its price allocates an existing purchase and never charges the farm again.
-- A graded part issued to staff travels with the active procedure, including
-- its original farm and battery storage exposure. Only unissued jobs buy new.
-- Planned consumable replacement intervals follow the configured service packages
-- and current wear setting; UI clock scaling is applied only by the caller.
-- Manual receipts confirm only the serviced consumable fields; they never
-- capture vehicle condition, hidden faults or unrelated inspection data.
-- Repeated manual grease strokes share one line per point within the current
-- lubrication session, without moving confirmations before intervening work.
-- Installing a used air filter preserves its replacement counter and creates
-- no replacement receipt, whether installed by hand or from workshop stock.
-- Service fields share an XML/network description; full log packets replace
-- the client history only after every record has been read.
-- Physical component replacements read condition from the reserved box at
-- completion; workshop-supplied parts generate their condition normally.
-- Successful physical replacements return the removed part through the
-- player workshop API. Stock part condition, source position and the server's
-- current material shortage survive saves and use the same work order stream.
-- Timed holds use elapsed game hours. Older orders keep the time remaining
-- on their calendar clock at load, even if the month length has changed.
-- Loader lubrication uses the loader's labor norm and grease volume even when
-- the order belongs to its tractor. It draws storage grease at completion.
-- In STORAGE_FIRST the order-wide allocation determines both the upfront
-- material charge and which procedures draw from storage at completion.
-- Automatic harvester lubrication uses the recommendation of each assembly.
-- History timestamps include completed legacy inspections without measured data.
-- Pure work progress reaches clients at a real-time interval, independent of
-- the time scale. Every other change of the order is sent at once.
-- Finish forecasts use the clock sampled with the remaining service time.
-- Historical reports reuse field confirmations within the selected visit,
-- preserving inspection precision and excluding later work or live symptoms.
-- Visual and standard inspections confirm the same readings for every
-- consumable. Their precision is identical; full diagnostics remains exact.
-- A compact implement inspection records its latest date in the shared vehicle-scoped state.
-- Vehicle knowledge keeps one observation per field, independently of its history.
-- Engine starts expire only HUD presentation; recorded observations age by engine
-- hours. Completed work replaces only the fields it actually confirms.
-- Wrench nodes save readings immediately; only a complete sweep logs a visit
-- and confirms performance and all consumables at its selected depth.
-- Component resource and efficiency require standard inspection; accumulated
-- stress is measured only by full diagnostics. Earlier confirmed stress keeps
-- its own source when a shallower inspection refreshes the other fields.
-- Vehicle appraisal reuses list material and normative labor prices, without
-- farm discounts, warranty coverage, work-order validation or queue state.
-- The global service duration setting scales work time, preserving labor prices
-- and the instant-inspection override. Started orders keep their quoted duration.
-- Tillage implements use the same work orders, condition reports and receipts.
-- Their grease is always full until implement grease depletion is simulated.
-- Workshop work prices scale paid labor and fixed services only. Material list
-- prices and the appraisal references remain independent of that setting.
-- Integrations can estimate current component failures at dealer prices through
-- getVehicleRepairEstimate (vehicle:getADSRepairEstimate). It shares workshop
-- quotes, counts each component once and separates warranty from the payable
-- price; consumables, preventive work and whole-order charges stay separate.

-- Server integrations can read detached workshop receipts and historical
-- inspection findings with getWorkshopReceipts. Receipt sequences survive
-- reload and history resets; settlement amounts describe customer cash.
-- Save readers discard retired seed-meter service entries and inspection readings.
-- The carrier owns shared loader and header orders and receipts. Attached
-- implements retain their own component observations and service history.
-- Quotes and network requests share the same attachment target rules.
-- A header and its mounted harvester stay busy for the entire carrier order.
-- Targeted repair requires a live visible fault or a disclosed preventive
-- finding on the actual component owner. Recovery estimates price physical damage.
-- Workshop cards and vehicle summaries share the installed-equipment reasons.

ADS_Maintenance = ADS_Maintenance or {}

local M = ADS_Maintenance

--- Shared workshop state. A detachable boom also retains its diagnostic history.
function M.getVehicleSpec(vehicle)
    if vehicle == nil then return nil end
    if vehicle.spec_AdvancedDamageSystem ~= nil then return vehicle.spec_AdvancedDamageSystem end
    local spec = vehicle.spec_AdvancedDamageSystemImplement
    if spec ~= nil and ADS_ImplementState ~= nil
        and (ADS_ImplementState.isSupportedImplementProfile(spec.implementCapabilities)
            or (spec.implementCapabilities ~= nil and spec.implementCapabilities.isTractorFrontLoader == true)) then
        return spec
    end
    return nil
end

--- A detached boom is a workshop customer. A mounted boom is serviced on the carrier's order.
function M.isWorkshopVehicle(vehicle)
    if M.getVehicleSpec(vehicle) == nil or vehicle.isDeleted then return false end
    if ADS_ImplementState ~= nil and ADS_ImplementState.isTractorFrontLoader ~= nil
        and ADS_ImplementState.isTractorFrontLoader(vehicle) then
        return ADS_ImplementState.isSupportedFrontLoader(vehicle)
            and not ADS_ImplementState.isMountedFrontLoader(vehicle)
    end
    if ADS_Headers ~= nil and ADS_Headers.getCombine(vehicle) ~= nil then return false end
    return vehicle.getIsADSExcluded == nil or not vehicle:getIsADSExcluded()
end

function M.isServiceTargetRunning(vehicle)
    local carrier = vehicle.spec_AdvancedDamageSystemImplement ~= nil
        and vehicle.getRootVehicle ~= nil and vehicle:getRootVehicle() or vehicle
    return (vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() == true)
        or (carrier ~= vehicle and carrier.getIsMotorStarted ~= nil and carrier:getIsMotorStarted() == true)
end

local IMPLEMENT_INSPECTION_STATE = "implementInspection"

if ADS_WorkshopState ~= nil and ADS_WorkshopState.registerModule ~= nil then
    ADS_WorkshopState.registerModule(IMPLEMENT_INSPECTION_STATE, {scope = ADS_WorkshopState.SCOPES.VEHICLE})
end

if ADS_Workshop ~= nil and ADS_Workshop.registerProgressRule ~= nil then
    ADS_Workshop.registerProgressRule("stationaryImplement", {priority = 0, check = function(ctx, vehicle)
        if vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement ~= nil then
            if M.isServiceTargetRunning(vehicle) then
                return false, "engineRunning", {labelKey = "ads_ws_error_engineRunning"}
            end
            if vehicle.getLastSpeed ~= nil and vehicle:getLastSpeed() > 0.5 then
                return false, "vehicleMoving", {labelKey = "ads_vehicle_toolbox_moving"}
            end
        end
        return true
    end})
end

-- ==========================================================
--                        CONSTANTS
-- ==========================================================

-- AdvancedDamageSystem.WORKSHOP and everything workshop-type specific lives
-- in ADS_Workshop, which is loaded before this module.

AdvancedDamageSystem.PART_TYPES = {
    OEM = "ads_spec_part_types_oem",
    USED = "ads_spec_part_types_used",
    AFTERMARKET = "ads_spec_part_types_aftermarket",
    PREMIUM = "ads_spec_part_types_premium",
    [1] = "ads_spec_part_types_oem",
    [2] = "ads_spec_part_types_used",
    [3] = "ads_spec_part_types_aftermarket",
    [4] = "ads_spec_part_types_premium"
}

M.DEFAULTS = {
    CURRENT_STATE = AdvancedDamageSystem.STATUS.READY,
    PLANNED_STATE = AdvancedDamageSystem.STATUS.READY,
    WORKSHOP_TYPE = AdvancedDamageSystem.WORKSHOP.DEALER,
    MAINTENANCE_TIMER = 0,
    PROGRESS_STEP_INDEX = 0,
    PROGRESS_TOTAL_TIME = 0,
    PROGRESS_ELAPSED_TIME = 0
}

local SUPPORTED_SERVICE_STATES = {
    [AdvancedDamageSystem.STATUS.READY] = true,
    [AdvancedDamageSystem.STATUS.INSPECTION] = true,
    [AdvancedDamageSystem.STATUS.MAINTENANCE] = true,
    [AdvancedDamageSystem.STATUS.REPAIR] = true,
    [AdvancedDamageSystem.STATUS.BROKEN] = true
}

M.MIN_SERVICE_INTERVAL_HOURS = 1
M.MAX_SERVICE_INTERVAL_HOURS = 1000

M.SYNC_EPSILON = {
    TIMER = 500.0,
    PROGRESS = 500.0,
    OPERATING_HOURS = 0.001
}

M.WORK_ORDER_VERSION = 7

M.WORK_ORDER_STATUS = {
    DRAFT = "draft",
    RUNNING = "running",
    COMPLETED = "completed",
    CANCELLED = "cancelled"
}

M.PROCEDURE_STATUS = {
    PENDING = "pending",
    RUNNING = "running",
    COMPLETED = "completed",
    FAILED = "failed"
}

M.PROCEDURE_TYPES = {
    INSPECTION = "inspection",
    REPAIR_COMPONENT = "repairComponent",
    REPLACE_COMPONENT = "replaceComponent",
    DISMANTLE_COMPONENT = "dismantleComponent",
    INSTALL_COMPONENT = "installComponent",
    TOP_UP_FLUID = "topUpFluid",
    REPLACE_FLUID = "replaceFluid",
    REPLACE_CONSUMABLE = "replaceConsumable",
    LUBRICATE = "lubricate",
    TIGHTEN_FASTENERS = "tightenFasteners",
    REPAINT = "repaint",
    ADDITIONAL_WORK = "additionalWork",
    -- Registered by scripts/core/workshop/ADS_MobileWorkshop.lua.
    QUICK_FIX_COMPONENT = "quickFixComponent"
}

M.ORDER_CHARGE_LOG_PROCEDURE_TYPE = "orderCharges"

-- Hired-worker self-service (ADS_AIWorker): log-only blow-out procedure and
-- the entry location that keeps the worker's receipt apart from player works.
M.BLOW_OUT_LOG_PROCEDURE_TYPE = "blowOut"
M.WORKER_SERVICE_LOG_LOCATION = "WORKER"

-- Workshop type feature that offers the additional works (tuning and body
-- works); the workshop window hides their tab without it.
M.ADDITIONAL_WORKS_FEATURE = "additionalWorks"

M.INSPECTION_LEVELS = {
    BREAKDOWNS = 1,
    CONSUMABLES = 2,
    COMPONENTS = 3
}

-- Automatic follow-up work selected in the inspection setup dialog. The
-- dialog converts its one-based option states to these levels: the repair
-- scope picks the workshop recommendation tables (critical work only, or
-- every recommendation), and the maintenance scope indexes ADS_Config
-- SERVICE_PACKAGES by position.
M.FOLLOW_UP = {
    REPAIR = {
        NONE = 0,
        CRITICAL = 1,
        ALL = 2,
        MAX = 2
    },
    MAINTENANCE = {
        NONE = 0,
        BASIC = 1,
        SEASONAL = 2,
        FULL = 3,
        MAX = 3
    }
}

-- Derived table filled from the procedure type registry by
-- registerProcedureType, kept so external references keep working. Built-in
-- handlers cannot be removed; external handlers can be unregistered.
M.PROCEDURE_PRIORITY = {}

-- ==========================================================
--                   CONDITION STATUS RULES
-- ==========================================================

M.COMPONENT_STATUS = {
    NOT_INSPECTED = "notInspected",
    NO_VISIBLE_DEFECTS = "noVisibleDefects",
    NORMAL = "normal",
    ATTENTION = "attention",
    REPLACEMENT = "replacement",
    PREVENTIVE_REPAIR = "preventiveRepair",
    FAULT = "fault",
    DISMOUNTED = "dismounted",
    -- A defective part revealed by the complete inspection
    -- (scripts/core/workshop/ADS_DealerWorkshop.lua); an active fault still takes priority.
    DEFECT = "defect"
}

-- One status can be caused by different findings: a monitored component is
-- either worn or carries an accumulated load, and the workshop describes and
-- offers work for those findings differently.
M.STATUS_TRIGGERS = {
    FAULT = "fault",
    RESOURCE = "resource",
    STRESS = "stress"
}

-- Freshness is tracked separately from the technical condition. A node may
-- be confirmed as damaged or fault-free and still carry an outdated mark.
M.FRESHNESS = {
    CHECKED = "checked",
    STALE = "stale"
}

--- Resolves the component status shared by the workshop and the service log.
--- The second return names the finding behind the status, because the same
--- status may describe wear or an accumulated load and both the text and the
--- available work differ between those findings.
function M.getComponentStatusId(inspectionLevel, inspectionCurrent, hasFault,
    resource, stressRatio)
    if not inspectionCurrent then
        return M.COMPONENT_STATUS.NOT_INSPECTED
    end
    if hasFault then
        return M.COMPONENT_STATUS.FAULT, M.STATUS_TRIGGERS.FAULT
    end
    if inspectionLevel == M.INSPECTION_LEVELS.BREAKDOWNS then
        return M.COMPONENT_STATUS.NO_VISIBLE_DEFECTS
    end
    if resource == nil then
        return M.COMPONENT_STATUS.NOT_INSPECTED
    end

    local maintenanceConfig = ADS_Config.MAINTENANCE
    local replacementThreshold = tonumber(
        maintenanceConfig.COMPONENT_STATUS_REPLACEMENT_RESOURCE
    ) or 0.20
    local resourceAttentionThreshold = tonumber(
        maintenanceConfig.COMPONENT_STATUS_ATTENTION_RESOURCE
    ) or 0.40
    local preventiveStressThreshold = tonumber(
        maintenanceConfig.COMPONENT_STATUS_PREVENTIVE_STRESS_RATIO
    ) or 0.80
    local stressAttentionThreshold = tonumber(
        maintenanceConfig.COMPONENT_STATUS_ATTENTION_STRESS_RATIO
    ) or 0.60

    -- Component load is only measured by the full diagnostics; the lower
    -- inspection levels never report it as a finding.
    local hasStressReading = inspectionLevel >= M.INSPECTION_LEVELS.COMPONENTS
        and stressRatio ~= nil

    if resource <= replacementThreshold then
        return M.COMPONENT_STATUS.REPLACEMENT, M.STATUS_TRIGGERS.RESOURCE
    elseif hasStressReading and stressRatio > preventiveStressThreshold then
        return M.COMPONENT_STATUS.PREVENTIVE_REPAIR, M.STATUS_TRIGGERS.STRESS
    elseif hasStressReading and stressRatio > stressAttentionThreshold then
        return M.COMPONENT_STATUS.ATTENTION, M.STATUS_TRIGGERS.STRESS
    elseif resource < resourceAttentionThreshold then
        return M.COMPONENT_STATUS.ATTENTION, M.STATUS_TRIGGERS.RESOURCE
    end
    return M.COMPONENT_STATUS.NORMAL
end

--- Maps a component status to the workshop recommendation class used by the
--- overview tables: "critical" work and "recommended" work.
function M.getComponentRecommendation(statusId)
    if statusId == M.COMPONENT_STATUS.FAULT
        or statusId == M.COMPONENT_STATUS.REPLACEMENT
        or statusId == M.COMPONENT_STATUS.DEFECT
        or statusId == M.COMPONENT_STATUS.DISMOUNTED then
        return "critical"
    elseif statusId == M.COMPONENT_STATUS.PREVENTIVE_REPAIR
        or statusId == M.COMPONENT_STATUS.ATTENTION then
        return "recommended"
    end
    return nil
end

--- The source of the latest inspection that looked at a component: a zone
--- inspection of its zone or a full inspection, whichever came later. Nil
--- when no inspection covered it. Its freshness is resolved with the report.
function M.getConfirmedComponentCoverage(report, componentId)
    local coverage = report ~= nil and report.coverage or nil
    if coverage == nil then
        return nil
    end
    return coverage.components[componentId] or coverage.full
end

--- Resolves the workshop view of one component from the confirmed report: the
--- knowledge level that revealed its data, the confirmed condition and the
--- confirmed accumulated load. The workshop dialog and the repair gate share
--- this rule, so the recommendation the player reads and the repair the
--- workshop offers can never disagree. Returns the status id, the finding
--- behind it, the confirmed resource and the confirmed load ratio.
function M.getConfirmedComponentStatus(report, componentId)
    local items = report ~= nil and report.items or nil
    local record = items ~= nil and items.components ~= nil
        and items.components[componentId] or nil
    local fields = record ~= nil and record.fields or nil
    local hasFault = false
    for _, candidate in pairs(items ~= nil and items.breakdowns or {}) do
        if type(candidate) == "table" and candidate.present == true
            and type(candidate.breakdown) == "table"
            and candidate.breakdown.componentId == componentId then
            hasFault = true
            break
        end
    end
    local resource = fields ~= nil and tonumber(fields.resource) or nil
    if resource ~= nil then resource = math.clamp(resource, 0, 1) end
    local stressRatio = ADS_Components.getComponentStressRatio(fields)
    -- A confirmed fault resolves to the fault status on its own, so only the
    -- measurement knowledge decides the level. A workshop measurement carries
    -- no inspection level and falls back to the latest inspection that
    -- covered the component (a zone inspection covers only its scope).
    local knowledgeLevel = record ~= nil and record.lastSource ~= nil
        and (tonumber(record.lastSource.level) or 0) or 0
    if knowledgeLevel <= 0 then
        local covering = M.getConfirmedComponentCoverage(report, componentId)
        if covering ~= nil then
            knowledgeLevel = tonumber(covering.level) or 0
        else
            knowledgeLevel = tonumber(report.latestInspection ~= nil
                and report.latestInspection.level or 0) or 0
        end
    end
    local covered = M.getConfirmedComponentCoverage(report, componentId)
    local statusId, trigger = M.getComponentStatusId(
        knowledgeLevel,
        (record ~= nil and (record.fields.resource ~= nil or record.fields.stress ~= nil
            or (record.lastSource ~= nil and record.lastSource.origin ~= "preShift"))) or covered ~= nil or hasFault,
        hasFault,
        resource,
        stressRatio
    )
    return statusId, trigger, resource, stressRatio
end

--- Resolves the consumable recommendation shared by the workshop and the service log.
function M.getConsumableRecommendation(state, kind, consumableId)
    if state == nil then
        return nil, "unknown"
    end
    local level = tonumber(state.level)
    local quality = tonumber(state.quality)
    -- Coarse observations support the same actions without reconstructing a percentage.
    local dipstickLow = state.level == "ads_inspection_status_below_minimum" or state.level == "ads_inspection_status_absent"
    local dipstickNear = state.level == "ads_inspection_status_near_minimum"
    local qualityCritical = state.quality == "ads_inspection_status_oil_degraded"
        or state.quality == "ads_inspection_status_hydraulic_fluid_contaminated"
        or state.quality == "ads_inspection_status_coolant_depleted"
    local qualityWarning = state.quality == "ads_inspection_status_oil_darkened"
        or state.quality == "ads_inspection_status_hydraulic_fluid_cloudy"
        or state.quality == "ads_inspection_status_coolant_inhibitors_low"
    local clogging = tonumber(state.clogging)
    local health = tonumber(state.health)
    if kind == "fluid" then
        local minLevel, nearMinLevel = ADS_Config.getDipstickLevelThresholds(consumableId)
        if qualityCritical or (quality ~= nil and quality < 0.50) then
            return "critical", "replace"
        elseif dipstickLow or (level ~= nil and level < minLevel) then
            return "critical", "topUp"
        elseif dipstickNear or qualityWarning or (quality ~= nil and quality < 0.65)
            or (level ~= nil and level < nearMinLevel) then
            return "recommended", "attention"
        end
    else
        local criticalThreshold = tonumber(
            ADS_Config.MAINTENANCE.CONSUMABLE_STATUS_CRITICAL_CONDITION
        ) or 0.50
        local normalThreshold = tonumber(
            ADS_Config.MAINTENANCE.CONSUMABLE_STATUS_NORMAL_CONDITION
        ) or 0.65
        local condition = nil
        if kind == "filter" and clogging ~= nil then
            condition = 1 - clogging
        elseif kind == "battery" then
            condition = health
        else
            condition = level
        end
        if condition ~= nil then
            condition = math.clamp(condition, 0, 1)
        end
        local criticalReading = state.level == "ads_inspection_status_lubrication_required"
            or state.level == "ads_inspection_status_fasteners_loose"
            or state.clogging == "ads_inspection_status_filter_restricted"
            or state.health == "ads_inspection_status_battery_corrosion"
        local warningReading = state.level == "ads_inspection_status_lubricant_low"
            or state.level == "ads_inspection_status_fasteners_slightly_loose"
            or state.clogging == "ads_inspection_status_filter_loading"
            or state.health == "ads_inspection_status_battery_oxidation"
        if criticalReading or (condition ~= nil and condition < criticalThreshold) then
            return "critical", kind == "lubrication" and "lubricate"
                or kind == "fasteners" and "tighten"
                or "replace"
        elseif warningReading or (condition ~= nil and condition < normalThreshold) then
            return "recommended", "attention"
        end
    end
    return nil, "normal"
end

-- ==========================================================
--                          HELPERS
-- ==========================================================

local function log_dbg(...)
    if ADS_Config ~= nil and ADS_Config.DEBUG then
        local args = { ... }
        for i = 1, #args do
            args[i] = tostring(args[i])
        end
        print("[ADS_MAINTENANCE] " .. table.concat(args, " "))
    end
end

local function getSafeMissionTimeScale()
    local missionInfo = g_currentMission ~= nil and g_currentMission.missionInfo or nil
    local timeScale = missionInfo ~= nil and missionInfo.timeScale or 1
    if timeScale <= 0 then
        timeScale = 1
    end
    return timeScale
end

local function getServiceCounterOperatingHours(vehicle)
    if vehicle ~= nil and vehicle.getOperatingTime ~= nil then
        return math.max((tonumber(vehicle:getOperatingTime()) or 0) / (60 * 60 * 1000), 0)
    end

    if vehicle ~= nil and vehicle.getFormattedOperatingTime ~= nil then
        return math.max(tonumber(vehicle:getFormattedOperatingTime()) or 0, 0)
    end

    local spec = M.getVehicleSpec(vehicle)
    return math.max(spec ~= nil
        and (tonumber(spec.realOperatingTime) or 0) / (60 * 60 * 1000)
        or 0, 0)
end

-- Server-only save metadata: clients receive the resulting interval and origin
-- through the existing maintenance stream, never calculate fleet scaling.
local function getServiceIntervalWearMultiplier()
    return (tonumber(ADS_Config.MAINTENANCE.DEFAULT_INTERVAL) or 5)
        / ADS_Config.getConsumablesWearIntervalHours()
end

local function getDefaultServiceInterval()
    return AdvancedDamageSystem.sanitizeNumber(
        ADS_Config.getConsumablesWearIntervalHours(),
        ADS_Config.MAINTENANCE.DEFAULT_INTERVAL or 5,
        M.MIN_SERVICE_INTERVAL_HOURS,
        M.MAX_SERVICE_INTERVAL_HOURS
    )
end

local function getRunningWorkOrderState(workOrder)
    local procedure = workOrder ~= nil and workOrder.procedures ~= nil
        and workOrder.procedures[1] or nil

    if procedure ~= nil and procedure.type == M.PROCEDURE_TYPES.INSPECTION then
        return AdvancedDamageSystem.STATUS.INSPECTION
    end

    return AdvancedDamageSystem.STATUS.MAINTENANCE
end

local function setRunningWorkOrderState(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    local state = getRunningWorkOrderState(spec.workOrder)
    local changed = spec.currentState ~= state

    spec.workshopType = spec.workOrder.workshopType
    spec.currentState = state
    spec.plannedState = AdvancedDamageSystem.STATUS.READY
    return changed
end

local function getServiceStateValue(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return nil
    end

    local interval = M.getServiceInterval(vehicle)
    local threshold = math.clamp(
        tonumber(ADS_Config.MAINTENANCE.SERVICE_EXPIRED_THRESHOLD) or 0.5,
        0,
        0.9999
    )
    local elapsed = M.getServiceIntervalElapsedHours(vehicle)
    return math.clamp(1 - (elapsed / interval) * (1 - threshold), 0, 1)
end

local function canRaiseDirtyFlag(vehicle, spec, flag)
    return vehicle ~= nil and vehicle.isServer and spec ~= nil and flag ~= nil
end

local function syncFloatChanged(a, b, epsilon)
    local valueA = AdvancedDamageSystem.sanitizeNumber(a, 0)
    local valueB = AdvancedDamageSystem.sanitizeNumber(b, 0)
    return math.abs(valueA - valueB) > (epsilon or 0)
end

local function parseCsv(value)
    if value == nil or value == "" then
        return {}
    end

    local result = {}
    for item in string.gmatch(value, "([^,]+)") do
        table.insert(result, item)
    end
    return result
end

-- Stored workshop types are canonical ids (ADS_Workshop definition ids); a
-- recognized legacy value is normalized, an unknown one is kept as is.
local function normalizeStoredWorkshopType(value)
    return ADS_Workshop.normalizeType(value) or value
end

local function isBreakdownSelectedForPlayerRepair(breakdownId, breakdown, optionOne)
    local breakdownDef = ADS_VehiclePerformance.ConditionRegistry[breakdownId]
    if breakdownDef == nil
        or breakdownDef.kind ~= ADS_VehiclePerformance.CONDITION_KINDS.COMPONENT then
        return false
    end

    local isSelectedForStandardRepair = breakdown.isSelectedForRepair
        and breakdown.isVisible
        and (optionOne == AdvancedDamageSystem.REPAIR_TYPES.MEDIUM
            or optionOne == AdvancedDamageSystem.REPAIR_TYPES.HIGH)
    return isSelectedForStandardRepair
end

-- ==========================================================
--                    SCHEMA REGISTRATION
-- ==========================================================

local function nonNegativeValue(value)
    return AdvancedDamageSystem.sanitizeNumber(value, 0, 0)
end

local function optionalStreamString(value)
    if value ~= "" then
        return value
    end
    return nil
end

-- XML defaults retain the initialized state; stream defaults describe the wire
-- representation. The order of fields within each stream group is fixed.
local SERVICE_STATE_FIELDS = {
    { name = "currentState", xmlKey = "state", valueType = "STRING", description = "Current State",
        getDefault = function() return M.DEFAULTS.CURRENT_STATE end, streamGroup = "state", streamDefault = "" },
    { name = "plannedState", xmlKey = "plannedState", valueType = "STRING", description = "Planned State",
        getDefault = function() return M.DEFAULTS.PLANNED_STATE end, streamGroup = "state", streamDefault = "" },
    { name = "maintenanceTimer", valueType = "FLOAT", description = "Maintenance Timer", default = 0,
        milliseconds = true,
        encodeXML = nonNegativeValue,
        decodeXML = function(value, previous) return AdvancedDamageSystem.sanitizeNumber(value, previous or 0, 0) end,
        streamGroup = "state", streamNormalize = nonNegativeValue },
    { name = "lastInspectedPower", xmlKey = "lastInspPwr", valueType = "FLOAT", description = "Last Inspected Power", default = 1 },
    { name = "lastInspectedBrake", xmlKey = "lastInspBrk", valueType = "FLOAT", description = "Last Inspected Brake", default = 1 },
    { name = "lastInspectedYieldReduction", xmlKey = "lastInspYld", valueType = "FLOAT", description = "Last Inspected Yield Reduction", default = 1 },
    { name = "serviceOptionOne", valueType = "STRING", description = "Current Service Option One", default = "",
        streamGroup = "context", decodeStream = optionalStreamString },
    { name = "serviceOptionTwo", valueType = "STRING", description = "Current Service Option Two", default = "",
        streamGroup = "context", decodeStream = optionalStreamString },
    { name = "serviceOptionThree", valueType = "BOOL", description = "Current Service Option Three", default = false, streamGroup = "context" },
    { name = "workshopType", valueType = "STRING", description = "Workshop Type", default = "", xmlReadDefault = "",
        decodeXML = function(value, previous)
            if value == nil or value == "" then return previous end
            return normalizeStoredWorkshopType(value)
        end,
        streamGroup = "context",
        decodeStream = function(value) return optionalStreamString(normalizeStoredWorkshopType(value)) end },
    { name = "pendingSelectedBreakdowns", valueType = "STRING", description = "Pending Selected Breakdowns", xmlReadDefault = "",
        encodeXML = function(value) return table.concat(value or {}, ",") end, decodeXML = parseCsv },
    { name = "pendingServicePrice", valueType = "FLOAT", description = "Pending Service Price",
        encodeXML = function(value) return ADS_Utils.encodeOptionalFloat(value) end,
        decodeXML = function(value) return ADS_Utils.decodeOptionalFloat(value) end },
    { name = "pendingInspectionQueue", valueType = "STRING", description = "Pending Inspection Queue", xmlReadDefault = "",
        encodeXML = function(value) return table.concat(value or {}, ",") end, decodeXML = parseCsv },
    { name = "pendingRepairQueue", valueType = "STRING", description = "Pending Repair Queue", xmlReadDefault = "",
        encodeXML = function(value) return table.concat(value or {}, ",") end, decodeXML = parseCsv },
    { name = "pendingProgressStepIndex", valueType = "INT", description = "Pending Progress Step Index", default = 0, streamGroup = "progress" },
    { name = "pendingProgressTotalTime", valueType = "FLOAT", description = "Pending Progress Total Time", default = 0,
        milliseconds = true,
        streamGroup = "progress", streamNormalize = nonNegativeValue },
    { name = "pendingProgressElapsedTime", valueType = "FLOAT", description = "Pending Progress Elapsed Time", default = 0,
        milliseconds = true,
        streamGroup = "progress", streamNormalize = nonNegativeValue }
}

local LOG_HEADER_FIELDS = {
    { name = "id", valueType = "INT", description = "Entry ID", default = 0 },
    { name = "type", valueType = "STRING", description = "Maintenance Type", default = "" },
    { name = "price", valueType = "FLOAT", description = "Price", default = 0 },
    { name = "date", valueType = "STRING", description = "Date",
        encodeXML = function(value) return ADS_Utils.serializeDate(value) end,
        decodeXML = function(value) return ADS_Utils.deserializeDate(value) end }
}

local function registerXMLFields(schema, key, fields)
    for _, field in ipairs(fields) do
        schema:register(XMLValueType[field.valueType], key .. "#" .. (field.xmlKey or field.name), field.description)
    end
end

local function writeXMLFields(record, xmlFile, key, fields)
    for _, field in ipairs(fields) do
        local value = record[field.name]
        if field.encodeXML ~= nil then
            value = field.encodeXML(value)
        elseif field.getDefault ~= nil then
            value = value or field.getDefault()
        else
            value = value or field.default
        end
        xmlFile:setValue(key .. "#" .. (field.xmlKey or field.name), value)
    end
end

local function readXMLFields(record, xmlFile, key, fields, keepInitializedValues)
    for _, field in ipairs(fields) do
        local fallback
        if keepInitializedValues then fallback = record[field.name] end
        if field.xmlReadDefault ~= nil then fallback = field.xmlReadDefault end
        local path = key .. "#" .. (field.xmlKey or field.name)
        local value
        if field.milliseconds then
            value = ADS_Utils.readXMLMilliseconds(xmlFile, path, fallback)
        else
            value = xmlFile:getValue(path, fallback)
        end
        if field.decodeXML ~= nil then value = field.decodeXML(value, record[field.name]) end
        record[field.name] = value
    end
end

-- Server-only evidence fields. Keep them out of the maintenance display stream.
local RECEIPT_FIELDS = {
    {name = "receiptSequence", valueType = "INT"},
    {name = "payerFarmId", valueType = "INT"},
    {name = "cashAmount", valueType = "FLOAT"},
    {name = "stockCost", valueType = "FLOAT"}
}
local SETTLEMENT_FIELDS = {
    {name = "receiptSequence", valueType = "INT"},
    {name = "workOrderId", valueType = "INT"},
    {name = "payerFarmId", valueType = "INT"},
    {name = "status", valueType = "STRING"},
    {name = "netCashAmount", valueType = "FLOAT"},
    {name = "refundAmount", valueType = "FLOAT"},
    {name = "date", valueType = "STRING",
        encodeXML = function(value) return ADS_Utils.serializeDate(value) end,
        decodeXML = function(value) return value ~= nil and ADS_Utils.deserializeDate(value) or nil end}
}

local function nextReceiptSequence(spec)
    local sequence = spec.nextWorkshopReceiptSequence or 1
    spec.nextWorkshopReceiptSequence = sequence + 1
    return sequence
end

local function writeOptionalEvidence(record, xmlFile, key, fields)
    for _, field in ipairs(fields) do
        if record[field.name] ~= nil then
            local value = record[field.name]
            xmlFile:setValue(key .. "#" .. field.name,
                field.encodeXML ~= nil and field.encodeXML(value) or value)
        end
    end
end

function M.registerSavegameSchema(schemaSavegame, baseKey)
    registerXMLFields(schemaSavegame, baseKey, SERVICE_STATE_FIELDS)
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#serviceIntervalHours", "Player-selected service interval in real hours")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#serviceIntervalWearMultiplier", "Server-only wear rate used for the service interval")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#serviceIntervalResetOperatingHours", "Real-hour service counter origin (may be negative after scaling)")
    schemaSavegame:register(XMLValueType.BOOL, baseKey .. "#serviceIntervalUsesRealHours", "Service origin uses real hours instead of the IOT odometer")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#lastMaintenanceOperatingHours", "Legacy service interval baseline")
    schemaSavegame:register(XMLValueType.INT, baseKey .. "#nextWorkOrderId", "Next work order identifier")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#workOrder", "Active workshop work order")

    schemaSavegame:register(XMLValueType.INT, baseKey .. "#nextWorkshopReceiptSequence", "Next workshop receipt sequence")
    schemaSavegame:register(XMLValueType.INT, baseKey .. "#workshopReceiptPayerFarmId", "Current work order payer (zero if mixed)")
    registerXMLFields(schemaSavegame, baseKey .. ".workshopSettlements.entry(?)", SETTLEMENT_FIELDS)
    local logKey = baseKey .. ".maintenanceLog.entry(?)"
    registerXMLFields(schemaSavegame, logKey, RECEIPT_FIELDS)
    registerXMLFields(schemaSavegame, logKey, LOG_HEADER_FIELDS)
    schemaSavegame:register(XMLValueType.FLOAT, logKey .. "#hours", "Operating Hours (OLD)")
    schemaSavegame:register(XMLValueType.BOOL, logKey .. "#aftermarket", "Is Aftermarket Parts (OLD)")
    schemaSavegame:register(XMLValueType.STRING, logKey .. "#breakdowns", "Selected Breakdowns List (OLD)")
    schemaSavegame:register(XMLValueType.STRING, logKey .. "#info", "Additional Info (OLD)")
    schemaSavegame:register(XMLValueType.STRING, logKey .. "#location", "Workshop Location")
    schemaSavegame:register(XMLValueType.STRING, logKey .. "#optionOne", "Option One")
    schemaSavegame:register(XMLValueType.STRING, logKey .. "#optionTwo", "Option Two")
    schemaSavegame:register(XMLValueType.BOOL, logKey .. "#optionThree", "Option Three")
    schemaSavegame:register(XMLValueType.STRING, logKey .. "#isVisible", "is Visible in Log")
    schemaSavegame:register(XMLValueType.BOOL, logKey .. "#isCompleted", "Is Completed")
    schemaSavegame:register(XMLValueType.BOOL, logKey .. "#isLegacyEntry", "Legacy Migrated Entry Flag")
    schemaSavegame:register(XMLValueType.STRING, logKey .. "#procedureType", "Work order procedure type")
    schemaSavegame:register(XMLValueType.STRING, logKey .. "#targetId", "Work order procedure target")
    schemaSavegame:register(XMLValueType.STRING, logKey .. "#breakdownId", "Work order procedure breakdown")
    schemaSavegame:register(XMLValueType.INT, logKey .. "#workOrderId", "Work order identifier")
    schemaSavegame:register(XMLValueType.INT, logKey .. "#inspectionLevel", "Inspection data level")
    schemaSavegame:register(XMLValueType.STRING, logKey .. "#inspectionSnapshot", "Serialized inspection result")
    schemaSavegame:register(XMLValueType.STRING, logKey .. "#attachmentId", "Service receipt attachment identity")
    schemaSavegame:register(XMLValueType.STRING, logKey .. "#attachmentInspection", "Log entry of the attachment inspected on this visit")
    schemaSavegame:register(XMLValueType.STRING, logKey .. "#priceLines", "Quote adjustment lines")
    schemaSavegame:register(XMLValueType.BOOL, logKey .. "#isManualService", "Player-performed service, grouped by date")
    schemaSavegame:register(XMLValueType.FLOAT, logKey .. "#liters", "Fluid volume used by the player")
    schemaSavegame:register(XMLValueType.FLOAT, logKey .. "#operatingHours", "Manual work operating hours")
    schemaSavegame:register(XMLValueType.STRING, logKey .. "#servicedConsumables", "Confirmed result of manual consumable work")
    schemaSavegame:register(XMLValueType.BOOL, logKey .. "#unknownHistory", "Baseline of a vehicle with an unknown history")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#lastInspectionSnapshot", "Last inspection snapshot")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#inspectionKnowledge", "Shared field observations")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#pendingZoneInspection", "Unfinished zone sweep")

    local conditionKey = logKey .. ".conditionData"
    schemaSavegame:register(XMLValueType.INT, conditionKey .. "#year", "Vehicle Year")
    schemaSavegame:register(XMLValueType.FLOAT, conditionKey .. "#operatingHours", "Operating Hours")
    schemaSavegame:register(XMLValueType.FLOAT, conditionKey .. "#age", "Vehicle Age")
    schemaSavegame:register(XMLValueType.FLOAT, conditionKey .. "#condition", "Condition Level")
    schemaSavegame:register(XMLValueType.FLOAT, conditionKey .. "#service", "Service Level")
    schemaSavegame:register(XMLValueType.STRING, conditionKey .. "#activeBreakdowns", "Active Breakdowns")
    schemaSavegame:register(XMLValueType.STRING, conditionKey .. "#selectedBreakdowns", "Selected Breakdowns")
    schemaSavegame:register(XMLValueType.STRING, conditionKey .. "#activeEffects", "Active Effects")
    schemaSavegame:register(XMLValueType.STRING, conditionKey .. "#activeIndicators", "Active Indicators")
    schemaSavegame:register(XMLValueType.FLOAT, conditionKey .. "#reliability", "Reliability")
    schemaSavegame:register(XMLValueType.FLOAT, conditionKey .. "#maintainability", "Maintainability")
    schemaSavegame:register(XMLValueType.FLOAT, conditionKey .. "#batterySoc", "Battery State Of Charge")
    schemaSavegame:register(XMLValueType.FLOAT, conditionKey .. "#batteryHealth", "Battery health")
    schemaSavegame:register(XMLValueType.STRING, conditionKey .. "#consumables", "Consumables snapshot")
    schemaSavegame:register(XMLValueType.STRING, conditionKey .. "#components", "Components snapshot")
end

-- Keep the six original values in place for orders saved before stock tracking.
local STOCK_PART_STATE_FIELDS = {"grade", "quality", "health", "soc", "clogging", "permanentClogging",
    "batteryStorageExposure", "sourceFarmId", "targetId", "isUsed"}

local function serializeStockPartState(state)
    local fields = {}
    for _, field in ipairs(STOCK_PART_STATE_FIELDS) do
        fields[#fields + 1] = tostring(state[field] or "")
    end
    return ADS_Utils.encodeDelimitedString(table.concat(fields, ":"))
end

local function deserializeStockPartState(serialized)
    if serialized == nil or serialized == "" then
        return nil
    end
    local state, index = {}, 0
    for value in string.gmatch(ADS_Utils.decodeDelimitedString(serialized) .. ":", "(.-):") do
        index = index + 1
        local field = STOCK_PART_STATE_FIELDS[index]
        if field == nil then return nil end
        if field == "grade" or field == "quality" or field == "targetId" then
            state[field] = value ~= "" and value or nil
        elseif field == "isUsed" then
            state[field] = value == "true"
        else
            state[field] = tonumber(value)
        end
    end
    return (index == 6 or index == #STOCK_PART_STATE_FIELDS) and state or nil
end

local function serializeProcedure(procedure)
    local fields = {
        tostring(procedure.id or 0),
        ADS_Utils.encodeDelimitedString(procedure.type or ""),
        ADS_Utils.encodeDelimitedString(procedure.targetId or ""),
        ADS_Utils.encodeDelimitedString(procedure.breakdownId or ""),
        ADS_Utils.encodeDelimitedString(procedure.partType or ""),
        tostring(procedure.inspectionLevel or 0),
        string.format("%.6f", tonumber(procedure.price) or 0),
        string.format("%.3f", tonumber(procedure.duration) or 0),
        string.format("%.3f", tonumber(procedure.remainingTime) or 0),
        ADS_Utils.encodeDelimitedString(procedure.status or M.PROCEDURE_STATUS.PENDING),
        procedure.paid == true and "1" or "0",
        ADS_Utils.encodeDelimitedString(procedure.consumableQuality or ""),
        string.format("%.6f", tonumber(procedure.materialPrice) or 0),
        string.format("%.6f", tonumber(procedure.laborPrice) or 0)
    }
    -- Fields after the original 14 are optional. Keep the short layout
    -- when the procedure has no adjustments or additional state.
    if procedure.priceLines ~= nil and #procedure.priceLines > 0 then
        fields[15] = ADS_Utils.encodeDelimitedString(
            ADS_Utils.serializePriceLines(procedure.priceLines)
        )
    end
    -- The parts box of a self-service procedure (uniqueId) is field 16;
    -- field 15 is then written even without adjustments.
    if procedure.partBoxId ~= nil and procedure.partBoxId ~= "" then
        fields[15] = fields[15] or ""
        fields[16] = ADS_Utils.encodeDelimitedString(procedure.partBoxId)
    end
    -- The purchase cost of the material the staff took from the storage
    -- (D1) is field 17; its presence marks the material as taken.
    if procedure.stockCost ~= nil then
        fields[15] = fields[15] or ""
        fields[16] = fields[16] or ""
        fields[17] = string.format("%.6f", math.max(tonumber(procedure.stockCost) or 0, 0))
    end
    -- A loose stock part is consumed at the start. Keep its position for
    -- the removed part at completion, and its condition for installation.
    if procedure.stockPartPosition ~= nil or procedure.stockPartState ~= nil then
        for index = 15, 17 do fields[index] = fields[index] or "" end
        local position = procedure.stockPartPosition
        fields[18] = position ~= nil and string.format("%.6f:%.6f:%.6f", position[1], position[2], position[3]) or ""
        fields[19] = procedure.stockPartState ~= nil and serializeStockPartState(procedure.stockPartState) or ""
    end
    if procedure.attachmentId ~= nil then
        for index = 15, 19 do fields[index] = fields[index] or "" end
        fields[20] = ADS_Utils.encodeDelimitedString(procedure.attachmentId)
    end
    -- Only completed steps survive a pause. A held tool, penalty timers
    -- and local animation state belong to the current session.
    if (procedure.miniGameHits or 0) > 0 or procedure.autoDismantle == true then
        for index = 15, 20 do fields[index] = fields[index] or "" end
        fields[21] = tostring(procedure.miniGameHits or 0)
        fields[22] = procedure.autoDismantle == true and "1" or "0"
    end
    return table.concat(fields, ",")
end

local function deserializeProcedure(serialized)
    local fields = {}
    for field in string.gmatch(tostring(serialized or "") .. ",", "(.-),") do
        fields[#fields + 1] = field
    end
    if #fields ~= 11 and #fields ~= 14 and #fields ~= 15 and #fields ~= 16
        and #fields ~= 17 and #fields ~= 19 and #fields ~= 20 and #fields ~= 22 then
        return nil
    end
    local partBoxId = #fields >= 16 and ADS_Utils.decodeDelimitedString(fields[16]) or nil
    local stockPartPosition
    if #fields >= 19 and fields[18] ~= "" then
        local x, y, z = string.match(fields[18], "^([^:]+):([^:]+):([^:]+)$")
        if tonumber(x) ~= nil and tonumber(y) ~= nil and tonumber(z) ~= nil then
            stockPartPosition = {tonumber(x), tonumber(y), tonumber(z)}
        end
    end
    return {
        id = math.max(math.floor(tonumber(fields[1]) or 0), 0),
        type = ADS_Utils.decodeDelimitedString(fields[2]),
        targetId = ADS_Utils.decodeDelimitedString(fields[3]),
        breakdownId = ADS_Utils.decodeDelimitedString(fields[4]),
        partType = ADS_Utils.decodeDelimitedString(fields[5]),
        inspectionLevel = math.max(math.floor(tonumber(fields[6]) or 0), 0),
        price = math.max(tonumber(fields[7]) or 0, 0),
        duration = math.max(tonumber(fields[8]) or 0, 0),
        remainingTime = math.max(tonumber(fields[9]) or 0, 0),
        status = ADS_Utils.decodeDelimitedString(fields[10]),
        paid = fields[11] == "1",
        consumableQuality = #fields >= 12
            and ADS_Utils.decodeDelimitedString(fields[12]) or nil,
        materialPrice = #fields >= 13 and math.max(tonumber(fields[13]) or 0, 0) or 0,
        laborPrice = #fields >= 14 and math.max(tonumber(fields[14]) or 0, 0) or 0,
        priceLines = #fields >= 15 and fields[15] ~= "" and ADS_Utils.deserializePriceLines(
            ADS_Utils.decodeDelimitedString(fields[15])
        ) or nil,
        partBoxId = partBoxId ~= "" and partBoxId or nil,
        stockCost = #fields >= 17 and fields[17] ~= "" and math.max(tonumber(fields[17]) or 0, 0) or nil,
        stockPartPosition = stockPartPosition,
        stockPartState = #fields >= 19 and deserializeStockPartState(fields[19]) or nil,
        attachmentId = fields[20] ~= nil and fields[20] ~= "" and ADS_Utils.decodeDelimitedString(fields[20]) or nil,
        miniGameHits = math.max(math.floor(tonumber(fields[21]) or 0), 0),
        autoDismantle = fields[22] == "1"
    }
end

local function serializeProcedureList(procedures)
    local entries = {}
    for _, procedure in ipairs(procedures or {}) do
        entries[#entries + 1] = ADS_Utils.encodeDelimitedString(
            serializeProcedure(procedure)
        )
    end
    return table.concat(entries, ";")
end

local function deserializeProcedureList(serialized)
    local result = {}
    for entry in string.gmatch(tostring(serialized or ""), "([^;]+)") do
        local procedure = deserializeProcedure(ADS_Utils.decodeDelimitedString(entry))
        -- Drop a retired service without blocking other work in a saved order.
        if procedure ~= nil and procedure.type ~= "cleanSeedMeter" then
            result[#result + 1] = procedure
        end
    end
    return result
end

local function normalizeOrderOptions(options)
    local result = {}
    local seen = {}
    for _, optionId in ipairs(type(options) == "table" and options or {}) do
        optionId = tostring(optionId or "")
        if optionId ~= "" and not seen[optionId] then
            seen[optionId] = true
            result[#result + 1] = optionId
        end
    end
    return result
end

local function serializeOrderOptions(options)
    local entries = {}
    for _, optionId in ipairs(normalizeOrderOptions(options)) do
        entries[#entries + 1] = ADS_Utils.encodeDelimitedString(optionId)
    end
    return table.concat(entries, ";")
end

local function deserializeOrderOptions(serialized)
    local result = {}
    for entry in string.gmatch(tostring(serialized or ""), "([^;]+)") do
        result[#result + 1] = ADS_Utils.decodeDelimitedString(entry)
    end
    return normalizeOrderOptions(result)
end

local function serializeOrderLines(lines)
    local entries = {}
    for _, line in ipairs(lines or {}) do
        entries[#entries + 1] = table.concat({
            ADS_Utils.encodeDelimitedString(line.id or ""),
            ADS_Utils.encodeDelimitedString(line.labelKey or ""),
            ADS_Utils.encodeDelimitedString(line.kind or ""),
            string.format("%.6f", tonumber(line.amount) or 0),
            ADS_Utils.encodeDelimitedString(line.chargeId or ""),
            line.refundable == false and "0" or "1"
        }, ",")
    end
    return table.concat(entries, ";")
end

local function deserializeOrderLines(serialized)
    local result = {}
    for entry in string.gmatch(tostring(serialized or ""), "([^;]+)") do
        local fields = {}
        for field in string.gmatch(entry .. ",", "(.-),") do
            fields[#fields + 1] = field
        end
        if #fields == 6 then
            result[#result + 1] = {
                id = ADS_Utils.decodeDelimitedString(fields[1]),
                labelKey = ADS_Utils.decodeDelimitedString(fields[2]),
                kind = ADS_Utils.decodeDelimitedString(fields[3]),
                amount = tonumber(fields[4]) or 0,
                chargeId = ADS_Utils.decodeDelimitedString(fields[5]),
                refundable = fields[6] ~= "0"
            }
        end
    end
    return result
end

local function serializeWorkOrderHold(hold)
    if type(hold) ~= "table" or hold.labelKey == nil then
        return ""
    end
    local fields = {
        ADS_Utils.encodeDelimitedString(hold.labelKey),
        hold.untilHours ~= nil and string.format("%.6f", tonumber(hold.untilHours) or 0) or "",
        hold.explicit == true and "1" or "0"
    }
    -- Keep the shortage in slot four. The monotonic clock marker belongs
    -- only to timed holds and does not change the outer order layout.
    if hold.shortage ~= nil then
        fields[4] = ADS_Utils.encodeDelimitedString(hold.shortage)
    end
    if hold.untilHours ~= nil then
        fields[4] = fields[4] or ""
        fields[5] = "m"
    end
    return table.concat(fields, ",")
end

local function deserializeWorkOrderHold(serialized)
    if serialized == nil or serialized == "" then
        return nil
    end
    -- The explicit flag was added after the first version 5 layout, so a
    -- hold of two fields is read as a rule hold.
    local fields = {}
    for field in string.gmatch(serialized .. ",", "(.-),") do
        fields[#fields + 1] = field
    end
    local labelKey = ADS_Utils.decodeDelimitedString(fields[1] or "")
    if labelKey == "" then
        return nil
    end
    local untilHours = tonumber(fields[2])
    if untilHours ~= nil and fields[5] ~= "m" then
        -- The old deadline used currentDay. Rebase once, including elapsed
        -- deadlines, so a save or join cannot start the wait over again.
        untilHours = untilHours + (ADS_Workshop.getAbsoluteHours() - ADS_Workshop.getCalendarHours())
    end
    return {
        labelKey = labelKey,
        untilHours = untilHours,
        explicit = fields[3] == "1",
        shortage = fields[4] ~= nil and fields[4] ~= "" and ADS_Utils.decodeDelimitedString(fields[4]) or nil
    }
end

-- Copies a hold reported by a progress rule into the work order record.
-- The explicit flag marks holds set through M.setWorkOrderHold; the built-in
-- "explicitHold" progress rule keeps those until they expire or are cleared.
local function copyWorkOrderHold(hold)
    if type(hold) ~= "table" or hold.labelKey == nil then
        return nil
    end
    return {
        labelKey = hold.labelKey,
        untilHours = hold.untilHours ~= nil and tonumber(hold.untilHours) or nil,
        explicit = hold.explicit == true,
        shortage = hold.shortage
    }
end

local function serializeWorkOrder(workOrder)
    if workOrder == nil then
        return ""
    end
    local fields = {
        tostring(workOrder.version or M.WORK_ORDER_VERSION),
        tostring(workOrder.id or 0),
        ADS_Utils.encodeDelimitedString(workOrder.status or M.WORK_ORDER_STATUS.DRAFT),
        ADS_Utils.encodeDelimitedString(workOrder.workshopType or ""),
        tostring(workOrder.nextProcedureId or 1),
        string.format("%.6f", tonumber(workOrder.paidAmount) or 0),
        string.format("%.6f", tonumber(workOrder.totalPrice) or 0),
        string.format("%.3f", tonumber(workOrder.totalDuration) or 0),
        ADS_Utils.encodeDelimitedString(serializeProcedureList(workOrder.procedures)),
        ADS_Utils.encodeDelimitedString(serializeProcedureList(workOrder.completedProcedures)),
        string.format("%.6f", tonumber(workOrder.suppliesPrice) or 0),
        workOrder.resetServiceInterval == true and "1" or "0",
        tostring(workOrder.followUpRepair or 0),
        tostring(workOrder.followUpMaintenance or 0),
        ADS_Utils.encodeDelimitedString(serializeOrderOptions(workOrder.options)),
        ADS_Utils.encodeDelimitedString(serializeOrderLines(workOrder.orderLines)),
        ADS_Utils.encodeDelimitedString(serializeWorkOrderHold(workOrder.hold)),
        tostring(math.max(math.floor(tonumber(workOrder.customerFarmId) or 0), 0)),
        tostring(workOrder.guestCustomerFarmId or 0),
        tostring(workOrder.guestProviderFarmId or 0),
        ADS_Utils.encodeDelimitedString(workOrder.guestSiteKey or ""),
        tostring(workOrder.mechanicFarmId or 0)
    }
    local version = math.floor(tonumber(workOrder.version) or M.WORK_ORDER_VERSION)
    if version < 7 then
        fields[22], fields[21], fields[20], fields[19] = nil, nil, nil, nil
    end
    if version == 2 then
        fields[18], fields[17], fields[16], fields[15], fields[14], fields[13] = nil, nil, nil, nil, nil, nil
    elseif version == 3 or version == 4 then
        fields[18], fields[17], fields[16], fields[15] = nil, nil, nil, nil
    elseif version == 5 then
        fields[18] = nil
    end
    return table.concat(fields, "|")
end

-- Version 2 orders predate the automatic follow-up plan and therefore carry
-- 10 to 12 fields; versions 3 and 4 always write all 14 fields (the optional
-- quote adjustment lines live inside the procedures). Version 6 adds the
-- customer farm of an inspection of a listed UEY vehicle (0 = the owner).
-- Version 7 persists guest settlement and the partner farm's material source.
local WORK_ORDER_SERIALIZATION_LAYOUTS = {
    [2] = {[10] = true, [11] = true, [12] = true},
    [3] = {[14] = true},
    [4] = {[14] = true},
    [5] = {[17] = true},
    [6] = {[18] = true},
    [7] = {[22] = true}
}

local function deserializeWorkOrder(serialized)
    if serialized == nil or serialized == "" then
        return nil
    end
    local fields = {}
    for field in string.gmatch(serialized .. "|", "(.-)|") do
        fields[#fields + 1] = field
    end
    local version = tonumber(fields[1])
    local validLayout = WORK_ORDER_SERIALIZATION_LAYOUTS[version]
    if validLayout == nil or validLayout[#fields] ~= true then
        return nil
    end
    return {
        version = M.WORK_ORDER_VERSION,
        id = math.max(math.floor(tonumber(fields[2]) or 0), 0),
        status = ADS_Utils.decodeDelimitedString(fields[3]),
        workshopType = normalizeStoredWorkshopType(
            ADS_Utils.decodeDelimitedString(fields[4])
        ),
        nextProcedureId = math.max(math.floor(tonumber(fields[5]) or 1), 1),
        paidAmount = math.max(tonumber(fields[6]) or 0, 0),
        totalPrice = math.max(tonumber(fields[7]) or 0, 0),
        totalDuration = math.max(tonumber(fields[8]) or 0, 0),
        procedures = deserializeProcedureList(ADS_Utils.decodeDelimitedString(fields[9])),
        completedProcedures = deserializeProcedureList(ADS_Utils.decodeDelimitedString(fields[10])),
        suppliesPrice = #fields >= 11 and math.max(tonumber(fields[11]) or 0, 0) or 0,
        resetServiceInterval = #fields >= 12 and fields[12] == "1",
        followUpRepair = #fields >= 14
            and math.floor(tonumber(fields[13]) or 0) or 0,
        followUpMaintenance = #fields >= 14
            and math.floor(tonumber(fields[14]) or 0) or 0,
        options = #fields >= 15 and deserializeOrderOptions(
            ADS_Utils.decodeDelimitedString(fields[15])
        ) or {},
        orderLines = #fields >= 16 and deserializeOrderLines(
            ADS_Utils.decodeDelimitedString(fields[16])
        ) or {},
        hold = #fields >= 17 and deserializeWorkOrderHold(
            ADS_Utils.decodeDelimitedString(fields[17])
        ) or nil,
        customerFarmId = #fields >= 18
            and math.max(math.floor(tonumber(fields[18]) or 0), 0) or 0,
        guestCustomerFarmId = tonumber(fields[19]) or 0,
        guestProviderFarmId = tonumber(fields[20]) or 0,
        guestSiteKey = fields[21] ~= nil and ADS_Utils.decodeDelimitedString(fields[21]) or nil,
        mechanicFarmId = tonumber(fields[22]) or 0
    }
end

-- Exposed so the savegame compatibility of the layout can be pinned by tests.
M.serializeWorkOrder = serializeWorkOrder
M.deserializeWorkOrder = deserializeWorkOrder

local function getWorkOrderDirtySignature(workOrder)
    if workOrder == nil then
        return ""
    end
    local parts = {
        tostring(workOrder.id or 0),
        tostring(workOrder.status or ""),
        tostring(workOrder.paidAmount or 0),
        tostring(#(workOrder.procedures or {})),
        tostring(#(workOrder.completedProcedures or {})),
        serializeOrderOptions(workOrder.options),
        serializeOrderLines(workOrder.orderLines),
        serializeWorkOrderHold(workOrder.hold)
    }
    for _, procedure in ipairs(workOrder.procedures or {}) do
        parts[#parts + 1] = table.concat({
            tostring(procedure.id or 0),
            tostring(procedure.type or ""),
            tostring(procedure.status or ""),
            procedure.paid == true and "1" or "0",
            procedure.miniGameHits or 0,
            procedure.autoDismantle == true and "1" or "0"
        }, ",")
    end
    return table.concat(parts, "|")
end

-- ==========================================================
--                    STATE INITIALIZATION
-- ==========================================================

function M.resetPendingState(spec)
    spec.pendingSelectedBreakdowns = {}
    spec.pendingServicePrice = nil
    spec.pendingInspectionQueue = {}
    spec.pendingRepairQueue = {}
    spec.pendingProgressStepIndex = M.DEFAULTS.PROGRESS_STEP_INDEX
    spec.pendingProgressTotalTime = M.DEFAULTS.PROGRESS_TOTAL_TIME
    spec.pendingProgressElapsedTime = M.DEFAULTS.PROGRESS_ELAPSED_TIME
end

function M.initializeState(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    spec.maintenanceLog = {}
    spec.lastLogEntry = nil
    spec.lastInspectedPower = 1
    spec.lastInspectedBrake = 1
    spec.lastInspectedYieldReduction = 1
    spec.serviceIntervalHours = getDefaultServiceInterval()
    spec.serviceIntervalWearMultiplier = getServiceIntervalWearMultiplier()
    spec.serviceIntervalResetOperatingHours = 0
    spec.nextWorkOrderId = 1
    spec.nextWorkshopReceiptSequence = 1
    spec.workshopSettlements = {}
    spec.workOrder = nil
    spec.lastInspectionSnapshot = nil
    spec.inspectionKnowledge = {}
    spec.inspectionKnowledgePayload = nil
    spec.pendingZoneInspection = ""
    spec.maintenanceClockHours = nil
    M.resetServiceState(vehicle)
end

function M.resetServiceState(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    spec.maintenanceTimer = M.DEFAULTS.MAINTENANCE_TIMER
    spec.currentState = M.DEFAULTS.CURRENT_STATE
    spec.plannedState = M.DEFAULTS.PLANNED_STATE
    spec.workshopType = M.DEFAULTS.WORKSHOP_TYPE
    spec.serviceOptionOne = nil
    spec.serviceOptionTwo = nil
    spec.serviceOptionThree = false
    M.resetPendingState(spec)
end

function M.normalizeState(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    spec.maintenanceLog = spec.maintenanceLog or {}
    spec.maintenanceTimer = AdvancedDamageSystem.sanitizeNumber(
        spec.maintenanceTimer,
        M.DEFAULTS.MAINTENANCE_TIMER,
        0
    )
    spec.currentState = spec.currentState or M.DEFAULTS.CURRENT_STATE
    spec.plannedState = spec.plannedState or M.DEFAULTS.PLANNED_STATE
    if not SUPPORTED_SERVICE_STATES[spec.currentState] then
        spec.currentState = M.DEFAULTS.CURRENT_STATE
        spec.maintenanceTimer = M.DEFAULTS.MAINTENANCE_TIMER
        spec.serviceOptionOne = nil
        spec.serviceOptionTwo = nil
        spec.serviceOptionThree = false
        M.resetPendingState(spec)
    end
    if not SUPPORTED_SERVICE_STATES[spec.plannedState] then
        spec.plannedState = M.DEFAULTS.PLANNED_STATE
    end
    spec.workshopType = normalizeStoredWorkshopType(spec.workshopType)
        or spec.workshopType
        or M.DEFAULTS.WORKSHOP_TYPE
    if spec.serviceOptionOne == "" then spec.serviceOptionOne = nil end
    if spec.serviceOptionTwo == "" then spec.serviceOptionTwo = nil end
    if spec.serviceOptionThree == nil then spec.serviceOptionThree = false end
    if spec.currentState == AdvancedDamageSystem.STATUS.MAINTENANCE then
        spec.serviceOptionOne = AdvancedDamageSystem.MAINTENANCE_TYPES.STANDARD
    end
    spec.pendingSelectedBreakdowns = spec.pendingSelectedBreakdowns or {}
    spec.pendingInspectionQueue = spec.pendingInspectionQueue or {}
    spec.pendingRepairQueue = spec.pendingRepairQueue or {}
    spec.pendingProgressStepIndex = math.max(math.floor(tonumber(spec.pendingProgressStepIndex) or 0), 0)
    spec.pendingProgressTotalTime = AdvancedDamageSystem.sanitizeNumber(spec.pendingProgressTotalTime, 0, 0)
    spec.pendingProgressElapsedTime = AdvancedDamageSystem.sanitizeNumber(spec.pendingProgressElapsedTime, 0, 0)
    spec.serviceIntervalHours = AdvancedDamageSystem.sanitizeNumber(
        spec.serviceIntervalHours,
        getDefaultServiceInterval(),
        M.MIN_SERVICE_INTERVAL_HOURS,
        M.MAX_SERVICE_INTERVAL_HOURS
    )
    spec.serviceIntervalResetOperatingHours = AdvancedDamageSystem.sanitizeNumber(
        spec.serviceIntervalResetOperatingHours,
        0
    )
    spec.serviceIntervalWearMultiplier = AdvancedDamageSystem.sanitizeNumber(
        spec.serviceIntervalWearMultiplier, getServiceIntervalWearMultiplier(), 0.005
    )
    spec.nextWorkOrderId = math.max(math.floor(tonumber(spec.nextWorkOrderId) or 1), 1)
    if spec.workOrder ~= nil then
        spec.workOrder.version = M.WORK_ORDER_VERSION
        spec.workOrder.procedures = spec.workOrder.procedures or {}
        spec.workOrder.completedProcedures = spec.workOrder.completedProcedures or {}
        spec.workOrder.options = normalizeOrderOptions(spec.workOrder.options)
        spec.workOrder.orderLines = spec.workOrder.orderLines or {}
        spec.workOrder.resetServiceInterval = spec.workOrder.resetServiceInterval == true
        spec.workOrder.customerFarmId = math.max(math.floor(tonumber(spec.workOrder.customerFarmId) or 0), 0)
        spec.workOrder.nextProcedureId = math.max(
            math.floor(tonumber(spec.workOrder.nextProcedureId) or 1),
            1
        )
        local totalPrice = 0
        local totalDuration = 0
        local remainingDuration = 0
        for _, procedure in ipairs(spec.workOrder.procedures) do
            totalPrice = totalPrice + math.max(tonumber(procedure.price) or 0, 0)
            totalDuration = totalDuration + math.max(tonumber(procedure.duration) or 0, 0)
            remainingDuration = remainingDuration
                + math.max(tonumber(procedure.remainingTime) or 0, 0)
        end
        for _, procedure in ipairs(spec.workOrder.completedProcedures) do
            totalPrice = totalPrice + math.max(tonumber(procedure.price) or 0, 0)
            totalDuration = totalDuration + math.max(tonumber(procedure.duration) or 0, 0)
        end
        spec.workOrder.suppliesPrice = math.max(
            tonumber(spec.workOrder.suppliesPrice) or 0,
            0
        )
        local orderChargeTotal = 0
        for _, line in ipairs(spec.workOrder.orderLines) do
            orderChargeTotal = orderChargeTotal + (tonumber(line.amount) or 0)
        end
        spec.workOrder.totalPrice = math.max(
            totalPrice + spec.workOrder.suppliesPrice + orderChargeTotal,
            0
        )
        spec.workOrder.totalDuration = totalDuration
        if spec.workOrder.status == M.WORK_ORDER_STATUS.RUNNING then
            setRunningWorkOrderState(vehicle)
            spec.maintenanceTimer = remainingDuration
            spec.pendingProgressTotalTime = spec.workOrder.totalDuration
            spec.pendingProgressElapsedTime = math.max(
                spec.workOrder.totalDuration - remainingDuration,
                0
            )
            spec.pendingProgressStepIndex = #spec.workOrder.completedProcedures
            if spec.workOrder.procedures[1] ~= nil then
                spec.workOrder.procedures[1].status = M.PROCEDURE_STATUS.RUNNING
            end
        end
    end
end

-- ==========================================================
--                    VEHICLE KNOWLEDGE
-- ==========================================================

-- Same payload for XML and both streams. Rows contain identifiers and typed
-- scalar values, not a sequence of readings. Only a newer observation can
-- replace a field; exact and diagnostic readings win ties over visual ones.
local KNOWLEDGE_KINDS = {preShift = "preShift", zone = "inspection", order = "inspection",
    work = "work", initial = "inspection"}
local KNOWLEDGE_PRECISION = {verbal = 1, dipstick = 1, diagnostic = 2, exact = 3}

local function getKnowledgeKey(domain, id, field)
    return domain .. ":" .. id .. ":" .. field
end

local function serializeKnowledge(knowledge)
    local rows = {}
    for _, observation in pairs(knowledge or {}) do
        local source, value = observation.source, observation.value
        local encode = ADS_Utils.encodeDelimitedString
        rows[#rows + 1] = table.concat({observation.domain, encode(observation.id), encode(observation.field),
            type(value):sub(1, 1), encode(type(value) == "number" and string.format("%.17g", value) or value),
            source.origin, source.precision, source.level, string.format("%.17g", source.operatingHours),
            string.format("%.17g", source.time), ADS_Utils.serializeDate(source.date),
            encode(source.procedureType), source.entryId or 0, source.order or 0}, "|")
    end
    table.sort(rows)
    return table.concat(rows, ";")
end

local function getKnowledgePayload(spec)
    if spec.inspectionKnowledgePayload == nil then
        spec.inspectionKnowledgePayload = serializeKnowledge(spec.inspectionKnowledge)
    end
    return spec.inspectionKnowledgePayload
end

local function deserializeKnowledge(payload)
    local knowledge = {}
    for row in string.gmatch(payload or "", "[^;]+") do
        local fields = {}
        for field in string.gmatch(row .. "|", "(.-)|") do fields[#fields + 1] = field end
        local domain, id, field, valueType, value, origin, precision = unpack(fields)
        if #fields == 14 and KNOWLEDGE_KINDS[origin] ~= nil
            and KNOWLEDGE_PRECISION[precision] ~= nil then
            local decode = ADS_Utils.decodeDelimitedString
            id, field, value = decode(id), decode(field), decode(value)
            if valueType == "n" then value = tonumber(value)
            elseif valueType == "b" then value = value == "true"
            elseif valueType ~= "s" then value = nil end
            local hours, time, level = tonumber(fields[9]), tonumber(fields[10]), tonumber(fields[8])
            if value ~= nil and hours ~= nil and time ~= nil and level ~= nil
                and not (domain == "consumables" and id == "seedMeterCleanliness") then
                knowledge[getKnowledgeKey(domain, id, field)] = {domain = domain, id = id, field = field, value = value,
                    source = {kind = KNOWLEDGE_KINDS[origin], origin = origin, precision = precision,
                        level = level, operatingHours = hours, time = time, date = ADS_Utils.deserializeDate(fields[11]),
                        procedureType = decode(fields[12]), entryId = tonumber(fields[13]), order = tonumber(fields[14])}}
            end
        end
    end
    return knowledge
end

-- ==========================================================
--                      SAVE AND LOAD
-- ==========================================================

-- ----------------------------------------------------------
--                           STATE
-- ----------------------------------------------------------

function M.saveState(vehicle, xmlFile, key)
    local spec = M.getVehicleSpec(vehicle)
    writeXMLFields(spec, xmlFile, key, SERVICE_STATE_FIELDS)
    xmlFile:setValue(key .. "#inspectionKnowledge", getKnowledgePayload(spec))
    xmlFile:setValue(key .. "#pendingZoneInspection", ADS_Utils.encodeDelimitedString(spec.pendingZoneInspection or ""))
    xmlFile:setValue(key .. "#serviceIntervalWearMultiplier", AdvancedDamageSystem.sanitizeNumber(
        spec.serviceIntervalWearMultiplier, getServiceIntervalWearMultiplier(), 0.005
    ))
    xmlFile:setValue(key .. "#serviceIntervalHours", AdvancedDamageSystem.sanitizeNumber(
        spec.serviceIntervalHours,
        getDefaultServiceInterval(),
        M.MIN_SERVICE_INTERVAL_HOURS,
        M.MAX_SERVICE_INTERVAL_HOURS
    ))
    xmlFile:setValue(key .. "#serviceIntervalResetOperatingHours", AdvancedDamageSystem.sanitizeNumber(
        spec.serviceIntervalResetOperatingHours,
        0
    ))
    -- Save-format metadata only; the existing streams carry the converted origin.
    xmlFile:setValue(key .. "#serviceIntervalUsesRealHours", true)
    xmlFile:setValue(key .. "#nextWorkOrderId", spec.nextWorkOrderId or 1)
    xmlFile:setValue(key .. "#workOrder", serializeWorkOrder(spec.workOrder))
    xmlFile:setValue(key .. "#nextWorkshopReceiptSequence", spec.nextWorkshopReceiptSequence or 1)
    if spec.workOrder ~= nil and spec.workOrder.receiptPayerFarmId ~= nil then
        xmlFile:setValue(key .. "#workshopReceiptPayerFarmId", spec.workOrder.receiptPayerFarmId)
    end
    xmlFile:setValue(
        key .. "#lastInspectionSnapshot",
        ADS_Utils.encodeDelimitedString(spec.lastInspectionSnapshot or "")
    )
end

-- Remove the old field from opaque inspection strings before a save or stream
-- can write them back. Preserve the original version and all other fields.
local function discardRetiredMeterReading(payload)
    if not string.find(payload, "seedMeterCleanliness", 1, true) then return payload end
    local fields = {}
    for field in string.gmatch(payload .. "|", "(.-)|") do fields[#fields + 1] = field end
    local version = tonumber(fields[1])
    local index = version == 1 and 5 or (version ~= nil and version >= 2 and version <= 4 and 6 or nil)
    if index == nil or fields[index] == nil then return payload end
    local consumables = ADS_Utils.deserializeConsumablesSnapshot(ADS_Utils.decodeDelimitedString(fields[index]))
    fields[index] = ADS_Utils.encodeDelimitedString(ADS_Utils.serializeConsumablesSnapshot(consumables))
    return table.concat(fields, "|")
end

function M.loadState(vehicle, xmlFile, key, recoveredMs)
    local spec = M.getVehicleSpec(vehicle)
    readXMLFields(spec, xmlFile, key, SERVICE_STATE_FIELDS, true)
    spec.inspectionKnowledge = deserializeKnowledge(xmlFile:getValue(key .. "#inspectionKnowledge", ""))
    spec.inspectionKnowledgePayload = serializeKnowledge(spec.inspectionKnowledge)
    spec.pendingZoneInspection = ADS_Utils.decodeDelimitedString(xmlFile:getValue(key .. "#pendingZoneInspection", ""))
    spec.serviceIntervalWearMultiplier = AdvancedDamageSystem.sanitizeNumber(
        xmlFile:getValue(key .. "#serviceIntervalWearMultiplier"),
        getServiceIntervalWearMultiplier(), 0.005
    )
    local savedServiceInterval = xmlFile:getValue(key .. "#serviceIntervalHours")
    spec.serviceIntervalHours = AdvancedDamageSystem.sanitizeNumber(
        savedServiceInterval,
        getDefaultServiceInterval(),
        M.MIN_SERVICE_INTERVAL_HOURS,
        M.MAX_SERVICE_INTERVAL_HOURS
    )

    local savedResetOperatingHours = xmlFile:getValue(key .. "#serviceIntervalResetOperatingHours")
    if savedResetOperatingHours ~= nil
        and not xmlFile:getValue(key .. "#serviceIntervalUsesRealHours", false) then
        -- Older origins used the displayed odometer. Its historic time-scale
        -- changes were not saved, so convert elapsed hours at the loaded scale.
        local elapsedHours = math.max(
            getServiceCounterOperatingHours(vehicle) - (tonumber(savedResetOperatingHours) or 0), 0
        ) / ADS_Utils.getServiceIntervalDisplayScale()
        savedResetOperatingHours = ADS_Utils.getOperatingHours(vehicle) - elapsedHours
    elseif savedResetOperatingHours == nil then
        -- Before per-vehicle intervals this origin already used real hours.
        savedResetOperatingHours = xmlFile:getValue(key .. "#lastMaintenanceOperatingHours")
    elseif recoveredMs ~= nil then
        -- Some older saves already rebased the reminder to the wrapped clock.
        -- Preserve independent manual resets and virtual origins unless the
        -- same missing hours exactly explain the saved oil-change timestamp.
        local oilHours = xmlFile:getValue(key .. ".consumables.motorOil#replacementHours")
        local restored = savedResetOperatingHours + recoveredMs / 3600000
        if oilHours ~= nil and math.abs(restored - oilHours) <= oilHours * 2^-23 then
            savedResetOperatingHours = restored
        end
    end
    spec.serviceIntervalResetOperatingHours = AdvancedDamageSystem.sanitizeNumber(
        savedResetOperatingHours,
        0
    )
    spec.nextWorkOrderId = math.max(
        math.floor(xmlFile:getValue(key .. "#nextWorkOrderId", 1)),
        1
    )
    spec.workOrder = deserializeWorkOrder(xmlFile:getValue(key .. "#workOrder", ""))
    spec.nextWorkshopReceiptSequence = math.max(xmlFile:getValue(key .. "#nextWorkshopReceiptSequence", 1), 1)
    if spec.workOrder ~= nil then
        spec.workOrder.receiptPayerFarmId = xmlFile:getValue(key .. "#workshopReceiptPayerFarmId")
        -- Older orders have no issue date. Count only time after this save.
        for _, procedure in ipairs(spec.workOrder.procedures) do
            local part = procedure.stockPartState
            if procedure.targetId == "battery" and part ~= nil and part.batteryStorageExposure == nil then
                part.batteryStorageExposure = g_currentMission ~= nil and g_currentMission.adsSavedStorageExposure or 0
            end
        end
    end
    spec.lastInspectionSnapshot = ADS_Utils.decodeDelimitedString(
        xmlFile:getValue(key .. "#lastInspectionSnapshot", "")
    )
    if spec.lastInspectionSnapshot == "" then
        spec.lastInspectionSnapshot = nil
    else
        spec.lastInspectionSnapshot = discardRetiredMeterReading(spec.lastInspectionSnapshot)
    end
    local zoneKey, zoneSnapshot = spec.pendingZoneInspection:match("^([^/]+)/(.*)$")
    if zoneSnapshot ~= nil then
        spec.pendingZoneInspection = zoneKey .. "/" .. discardRetiredMeterReading(zoneSnapshot)
    end
    M.normalizeState(vehicle)
end

-- ----------------------------------------------------------
--                      MAINTENANCE LOG
-- ----------------------------------------------------------

function M.saveLog(vehicle, xmlFile, key)
    local spec = M.getVehicleSpec(vehicle)
    for i, settlement in ipairs(spec.workshopSettlements or {}) do
        local entryKey = string.format("%s.workshopSettlements.entry(%d)", key, i - 1)
        writeOptionalEvidence(settlement, xmlFile, entryKey, SETTLEMENT_FIELDS)
    end
    for i, entry in ipairs(spec.maintenanceLog or {}) do
        local entryKey = string.format("%s.maintenanceLog.entry(%d)", key, i - 1)
        writeXMLFields(entry, xmlFile, entryKey, LOG_HEADER_FIELDS)
        writeOptionalEvidence(entry, xmlFile, entryKey, RECEIPT_FIELDS)
        xmlFile:setValue(entryKey .. "#location", entry.location or "UNKNOWN")
        xmlFile:setValue(entryKey .. "#optionOne", entry.optionOne or "NONE")
        xmlFile:setValue(entryKey .. "#optionTwo", entry.optionTwo or "NONE")
        xmlFile:setValue(entryKey .. "#optionThree", entry.optionThree or false)
        xmlFile:setValue(entryKey .. "#isVisible", tostring(ADS_Utils.normalizeBoolValue(entry.isVisible, true)))
        xmlFile:setValue(entryKey .. "#isCompleted", ADS_Utils.normalizeBoolValue(entry.isCompleted, true))
        xmlFile:setValue(entryKey .. "#isLegacyEntry", ADS_Utils.normalizeBoolValue(entry.isLegacyEntry, false))
        xmlFile:setValue(entryKey .. "#procedureType", entry.procedureType or "")
        xmlFile:setValue(entryKey .. "#targetId", entry.targetId or "")
        xmlFile:setValue(entryKey .. "#attachmentId", entry.attachmentId or "")
        if entry.attachmentInspection ~= nil then
            xmlFile:setValue(entryKey .. "#attachmentInspection", entry.attachmentInspection)
        end
        xmlFile:setValue(entryKey .. "#breakdownId", entry.breakdownId or "")
        xmlFile:setValue(entryKey .. "#workOrderId", entry.workOrderId or 0)
        if entry.isManualService == true then
            xmlFile:removeProperty(entryKey .. ".conditionData")
            xmlFile:removeProperty(entryKey .. "#inspectionLevel")
            xmlFile:removeProperty(entryKey .. "#inspectionSnapshot")
        else
            xmlFile:setValue(entryKey .. "#inspectionLevel", entry.inspectionLevel or 0)
            xmlFile:setValue(entryKey .. "#inspectionSnapshot", entry.inspectionSnapshot or "")
        end
        xmlFile:setValue(entryKey .. "#priceLines", ADS_Utils.serializePriceLines(entry.priceLines))
        xmlFile:setValue(entryKey .. "#isManualService", entry.isManualService == true)
        xmlFile:setValue(entryKey .. "#liters", entry.liters or 0)
        xmlFile:setValue(entryKey .. "#servicedConsumables",
            ADS_Utils.serializeConsumablesSnapshot(entry.servicedConsumables))
        if entry.unknownHistory == true then
            xmlFile:setValue(entryKey .. "#unknownHistory", true)
        end
        if entry.isManualService == true then
            xmlFile:setValue(entryKey .. "#operatingHours", entry.operatingHours
                or (entry.conditionData ~= nil and entry.conditionData.operatingHours) or 0)
        end

        if entry.isManualService ~= true and entry.conditionData ~= nil then
            local conditionKey = entryKey .. ".conditionData"
            xmlFile:setValue(conditionKey .. "#year", entry.conditionData.year or 0)
            xmlFile:setValue(conditionKey .. "#operatingHours", entry.conditionData.operatingHours or 0)
            xmlFile:setValue(conditionKey .. "#age", entry.conditionData.age or 0)
            xmlFile:setValue(
                conditionKey .. "#condition",
                ADS_Utils.encodeOptionalFloat(entry.conditionData.condition)
            )
            xmlFile:setValue(
                conditionKey .. "#service",
                ADS_Utils.encodeOptionalFloat(entry.conditionData.service)
            )
            xmlFile:setValue(conditionKey .. "#reliability", entry.conditionData.reliability or 1)
            xmlFile:setValue(conditionKey .. "#maintainability", entry.conditionData.maintainability or 1)
            xmlFile:setValue(
                conditionKey .. "#components",
                ADS_Utils.serializeComponentSnapshot(entry.conditionData.components)
            )
            xmlFile:setValue(conditionKey .. "#batterySoc", entry.conditionData.batterySoc or 1)
            xmlFile:setValue(conditionKey .. "#batteryHealth", entry.conditionData.batteryHealth or 1)
            xmlFile:setValue(
                conditionKey .. "#consumables",
                ADS_Utils.serializeConsumablesSnapshot(entry.conditionData.consumables)
            )

            if entry.conditionData.activeBreakdowns ~= nil then
                xmlFile:setValue(
                    conditionKey .. "#activeBreakdowns",
                    ADS_Utils.serializeBreakdowns(entry.conditionData.activeBreakdowns)
                )
            end

            if entry.conditionData.selectedBreakdowns ~= nil and #entry.conditionData.selectedBreakdowns > 0 then
                xmlFile:setValue(
                    conditionKey .. "#selectedBreakdowns",
                    table.concat(entry.conditionData.selectedBreakdowns, ",")
                )
            end

            if entry.conditionData.activeEffects ~= nil then
                xmlFile:setValue(
                    conditionKey .. "#activeEffects",
                    ADS_Utils.serializeEffectSnapshot(entry.conditionData.activeEffects)
                )
            end

            if entry.conditionData.activeIndicators ~= nil then
                local indicatorIds = {}
                for indicatorId, _ in pairs(entry.conditionData.activeIndicators) do
                    table.insert(indicatorIds, tostring(indicatorId))
                end
                xmlFile:setValue(conditionKey .. "#activeIndicators", table.concat(indicatorIds, ","))
            end
        end
    end
end

local function loadWorkshopSettlements(spec, xmlFile, key)
    spec.workshopSettlements = {}
    local index = 0
    while true do
        local entryKey = string.format("%s.workshopSettlements.entry(%d)", key, index)
        if not xmlFile:hasProperty(entryKey) then break end
        local settlement = {}
        readXMLFields(settlement, xmlFile, entryKey, SETTLEMENT_FIELDS, false)
        if settlement.receiptSequence ~= nil then
            table.insert(spec.workshopSettlements, settlement)
        end
        index = index + 1
    end
end

function M.loadLog(vehicle, xmlFile, key)
    local spec = M.getVehicleSpec(vehicle)
    loadWorkshopSettlements(spec, xmlFile, key)
    spec.maintenanceLog = {}
    local index = 0

    while true do
        local entryKey = string.format("%s.maintenanceLog.entry(%d)", key, index)
        if not xmlFile:hasProperty(entryKey) then
            break
        end

        local entry = { conditionData = {} }
        readXMLFields(entry, xmlFile, entryKey, LOG_HEADER_FIELDS, false)
        readXMLFields(entry, xmlFile, entryKey, RECEIPT_FIELDS, false)
        local conditionKey = entryKey .. ".conditionData"

        if xmlFile:hasProperty(conditionKey)
            or xmlFile:getValue(entryKey .. "#isManualService", false) then
            entry.location = xmlFile:getValue(entryKey .. "#location", "UNKNOWN")
            entry.optionOne = xmlFile:getValue(entryKey .. "#optionOne", "NONE")
            entry.optionTwo = xmlFile:getValue(entryKey .. "#optionTwo", "NONE")
            entry.optionThree = xmlFile:getValue(entryKey .. "#optionThree", false)
            entry.isVisible = ADS_Utils.normalizeBoolValue(xmlFile:getValue(entryKey .. "#isVisible", true), true)
            entry.isCompleted = ADS_Utils.normalizeBoolValue(xmlFile:getValue(entryKey .. "#isCompleted", true), true)
            entry.isLegacyEntry = ADS_Utils.normalizeBoolValue(xmlFile:getValue(entryKey .. "#isLegacyEntry", false), false)
            entry.procedureType = xmlFile:getValue(entryKey .. "#procedureType", "")
            entry.targetId = xmlFile:getValue(entryKey .. "#targetId", "")
            entry.breakdownId = xmlFile:getValue(entryKey .. "#breakdownId", "")
            entry.workOrderId = xmlFile:getValue(entryKey .. "#workOrderId", 0)
            entry.isManualService = xmlFile:getValue(entryKey .. "#isManualService", false)
            entry.unknownHistory = xmlFile:getValue(entryKey .. "#unknownHistory", false) == true
            entry.liters = xmlFile:getValue(entryKey .. "#liters", 0)
            entry.servicedConsumables = ADS_Utils.deserializeConsumablesSnapshot(
                xmlFile:getValue(entryKey .. "#servicedConsumables", "")
            )
            entry.operatingHours = xmlFile:getValue(entryKey .. "#operatingHours")
            entry.inspectionLevel = xmlFile:getValue(entryKey .. "#inspectionLevel", 0)
            entry.inspectionSnapshot = discardRetiredMeterReading(xmlFile:getValue(entryKey .. "#inspectionSnapshot", ""))
            local attachmentId = xmlFile:getValue(entryKey .. "#attachmentId", "")
            entry.attachmentId = attachmentId ~= "" and attachmentId or nil
            local attachmentInspection = xmlFile:getValue(entryKey .. "#attachmentInspection", "")
            entry.attachmentInspection = attachmentInspection ~= "" and attachmentInspection or nil
            entry.priceLines = ADS_Utils.deserializePriceLines(
                xmlFile:getValue(entryKey .. "#priceLines", "")
            )
            if entry.isManualService == true then
                -- Earlier manual entries carried an incidental vehicle snapshot.
                -- Retain only their work timestamp when loading those saves.
                entry.operatingHours = entry.operatingHours
                    or xmlFile:getValue(conditionKey .. "#operatingHours", 0)
                entry.conditionData = nil
                entry.inspectionLevel = nil
                entry.inspectionSnapshot = nil
            else
                entry.conditionData.year = xmlFile:getValue(conditionKey .. "#year", 0)
                entry.conditionData.operatingHours = xmlFile:getValue(conditionKey .. "#operatingHours", 0)
                entry.conditionData.age = xmlFile:getValue(conditionKey .. "#age", 0)
                entry.conditionData.condition = ADS_Utils.decodeOptionalFloat(
                    xmlFile:getValue(conditionKey .. "#condition", -1)
                )
                entry.conditionData.service = ADS_Utils.decodeOptionalFloat(
                    xmlFile:getValue(conditionKey .. "#service", -1)
                )
                entry.conditionData.reliability = xmlFile:getValue(conditionKey .. "#reliability", 1)
                entry.conditionData.maintainability = xmlFile:getValue(conditionKey .. "#maintainability", 1)
                entry.conditionData.components = ADS_Utils.deserializeComponentSnapshot(
                    xmlFile:getValue(conditionKey .. "#components", "")
                )
                entry.conditionData.systems = {}
                entry.conditionData.batterySoc = xmlFile:getValue(conditionKey .. "#batterySoc", 1)
                entry.conditionData.batteryHealth = xmlFile:getValue(conditionKey .. "#batteryHealth", 1)
                entry.conditionData.consumables = ADS_Utils.deserializeConsumablesSnapshot(
                    xmlFile:getValue(conditionKey .. "#consumables", "")
                )
                entry.conditionData.activeBreakdowns = ADS_Utils.deserializeBreakdowns(
                    xmlFile:getValue(conditionKey .. "#activeBreakdowns", "")
                ) or {}
                entry.conditionData.selectedBreakdowns = ADS_Utils.parseCsvList(
                    xmlFile:getValue(conditionKey .. "#selectedBreakdowns", "")
                )
                entry.conditionData.activeEffects = ADS_Utils.deserializeEffectSnapshot(
                    xmlFile:getValue(conditionKey .. "#activeEffects", "")
                )
                entry.conditionData.activeIndicators = {}
                for _, indicatorId in ipairs(ADS_Utils.parseCsvList(
                    xmlFile:getValue(conditionKey .. "#activeIndicators", "")
                )) do
                    entry.conditionData.activeIndicators[indicatorId] = true
                end
            end
        else
            local legacyAftermarket = ADS_Utils.normalizeBoolValue(
                xmlFile:getValue(entryKey .. "#aftermarket", false),
                false
            )
            local legacyOperatingHours = ADS_Utils.normalizeNumberValue(
                xmlFile:getValue(entryKey .. "#hours", 0),
                0
            )
            local legacyBreakdowns = ADS_Utils.parseCsvList(
                xmlFile:getValue(entryKey .. "#breakdowns", "")
            )
            local optionOne = "NONE"
            local optionTwo = legacyAftermarket
                and AdvancedDamageSystem.PART_TYPES.AFTERMARKET
                or AdvancedDamageSystem.PART_TYPES.OEM

            if entry.type == AdvancedDamageSystem.STATUS.INSPECTION then
                optionOne = AdvancedDamageSystem.INSPECTION_TYPES.STANDARD
                optionTwo = "NONE"
            elseif entry.type == AdvancedDamageSystem.STATUS.MAINTENANCE then
                optionOne = AdvancedDamageSystem.MAINTENANCE_TYPES.STANDARD
            elseif entry.type == AdvancedDamageSystem.STATUS.REPAIR then
                optionOne = AdvancedDamageSystem.REPAIR_TYPES.MEDIUM
            else
                optionTwo = "NONE"
            end

            entry.location = "UNKNOWN"
            entry.optionOne = optionOne
            entry.optionTwo = optionTwo
            entry.optionThree = false
            entry.isVisible = true
            entry.isCompleted = true
            entry.isLegacyEntry = true
            entry.conditionData.year = spec.year or 0
            entry.conditionData.operatingHours = legacyOperatingHours
            entry.conditionData.age = vehicle.age or 0
            entry.conditionData.condition = 1
            entry.conditionData.service = 1
            entry.conditionData.systems = {}
            entry.conditionData.batterySoc = 1
            entry.conditionData.batteryHealth = 1
            entry.conditionData.consumables = {}
            entry.conditionData.activeBreakdowns = {}
            entry.conditionData.selectedBreakdowns = legacyBreakdowns
            entry.conditionData.activeEffects = {}
            entry.conditionData.activeIndicators = {}
            entry.conditionData.reliability = spec.reliability or 1
            entry.conditionData.maintainability = spec.maintainability or 1
        end

        if entry.procedureType ~= "cleanSeedMeter" then
            table.insert(spec.maintenanceLog, entry)
        end
        index = index + 1
    end
end

local function clearInspectionKnowledge(spec)
    if next(spec.inspectionKnowledge or {}) ~= nil then
        spec.inspectionKnowledgeRevision = (spec.inspectionKnowledgeRevision or 0) + 1
    end
    spec.inspectionKnowledge = {}
    spec.inspectionKnowledgePayload = nil
    spec.pendingZoneInspection = ""
end

function M.resetLog(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    clearInspectionKnowledge(spec)
    spec.maintenanceLog = {}
    spec.workshopSettlements = {}
    spec.lastLogEntry = nil
end

function M.addBaselineLogEntry(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    vehicle:addEntryToMaintenanceLog(
        AdvancedDamageSystem.STATUS.INSPECTION,
        AdvancedDamageSystem.INSPECTION_TYPES.STANDARD,
        "NONE",
        false,
        0
    )

    local entry = spec.maintenanceLog[#spec.maintenanceLog]
    if entry ~= nil then
        entry.isVisible = false
        entry.isCompleted = true
        if vehicle.spec_AdvancedDamageSystemImplement ~= nil then
            entry.conditionData.service = nil
        end
        spec.lastLogEntry = entry
    end
    return entry
end

function M.resetLogWithBaseline(vehicle)
    M.resetLog(vehicle)
    return M.addBaselineLogEntry(vehicle)
end

--- Server: the vehicle comes with an unknown history (a repair contract
--- vehicle of another farm). Its baseline keeps the log anchor (hours, year,
--- age) but no measurements: nothing is known until the first inspection, and
--- the baseline is no inspection date. The flag survives the save and the
--- network.
function M.setBaselineUnknown(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    if spec == nil or not vehicle.isServer then
        return false
    end
    local entry = M.getBaselineLogEntry(vehicle) or M.resetLogWithBaseline(vehicle)
    if entry == nil then
        return false
    end
    entry.unknownHistory = true
    clearInspectionKnowledge(spec)
    local conditionData = entry.conditionData or {}
    entry.conditionData = conditionData
    conditionData.condition = nil
    conditionData.service = nil
    conditionData.components = {}
    conditionData.consumables = {}
    conditionData.activeBreakdowns = {}
    conditionData.selectedBreakdowns = {}
    conditionData.activeEffects = {}
    conditionData.activeIndicators = {}
    spec.lastInspectionSnapshot = nil
    if ADS_LogEntrySyncEvent ~= nil and ADS_LogEntrySyncEvent.replaceOnClients ~= nil then
        ADS_LogEntrySyncEvent.replaceOnClients(vehicle, entry)
    end
    M.raiseLifecycleDirtyFlags(vehicle)
    return true
end

-- An initial record saved by an older or interrupted initialization can be
-- missing its component snapshot. Rebuild only those missing parts from the
-- now finalized vehicle state, so the record matches the initial condition.
local function refreshIncompleteBaseline(vehicle)
    if vehicle == nil or not vehicle.isServer then
        return false
    end
    local spec = M.getVehicleSpec(vehicle)
    local entry = spec ~= nil and spec.maintenanceLog ~= nil
        and spec.maintenanceLog[1] or nil
    if entry == nil
        or entry.unknownHistory == true
        or entry.isCompleted == false
        or entry.type ~= AdvancedDamageSystem.STATUS.INSPECTION
        or ADS_Utils.normalizeBoolValue(entry.isVisible, true) ~= false
        or (entry.inspectionSnapshot ~= nil and entry.inspectionSnapshot ~= "")
        or (entry.procedureType ~= nil and entry.procedureType ~= "") then
        return false
    end
    local conditionData = entry.conditionData
    if conditionData == nil
        or (conditionData.components ~= nil
            and next(conditionData.components) ~= nil) then
        return false
    end
    local components = ADS_Components ~= nil
        and ADS_Components.createComponentSnapshot ~= nil
        and ADS_Components.createComponentSnapshot(vehicle) or nil
    if components == nil or next(components) == nil then
        return false
    end

    conditionData.components = components
    conditionData.consumables = ADS_Utils.createConsumablesSnapshot(spec.consumables)
    local battery = spec.consumables ~= nil and spec.consumables.battery or nil
    if battery ~= nil then
        conditionData.batteryHealth = tonumber(battery.health)
            or conditionData.batteryHealth or 1
    end
    conditionData.condition = vehicle:getConditionLevel()
    conditionData.activeBreakdowns = ADS_Utils.deepCopy(vehicle:getActiveBreakdowns())
    conditionData.operatingHours = getServiceCounterOperatingHours(vehicle)
    local environment = g_currentMission ~= nil and g_currentMission.environment or nil
    if environment ~= nil then
        entry.date = {
            day = environment.currentDayInPeriod or 1,
            month = environment.currentPeriod,
            year = environment.currentYear
        }
    end
    if ADS_LogEntrySyncEvent ~= nil
        and ADS_LogEntrySyncEvent.replaceOnClients ~= nil then
        ADS_LogEntrySyncEvent.replaceOnClients(vehicle, entry)
    end
    return true
end

function M.ensureBaselineLogEntry(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    local log = spec.maintenanceLog
    if log == nil or #log == 0 then
        local entry = M.addBaselineLogEntry(vehicle)
        if entry ~= nil and vehicle.isServer and vehicle.isRegistered ~= false
            and (vehicle.getIsSynchronized == nil or vehicle:getIsSynchronized())
            and ADS_LogEntrySyncEvent ~= nil and ADS_LogEntrySyncEvent.replaceOnClients ~= nil then
            ADS_LogEntrySyncEvent.replaceOnClients(vehicle, entry)
        end
        return entry
    end
    if vehicle.spec_AdvancedDamageSystemImplement ~= nil and M.getBaselineLogEntry(vehicle) == nil then
        -- Older implements may already have workshop history. A reserved ID preserves
        -- the saved entries and lets their measurements take precedence over this snapshot.
        local latest = spec.lastLogEntry
        local entry = M.addBaselineLogEntry(vehicle)
        if entry ~= nil then
            table.remove(log)
            entry.id = 0
            table.insert(log, 1, entry)
            spec.lastLogEntry = latest
            if vehicle.isServer and vehicle.isRegistered ~= false
                and (vehicle.getIsSynchronized == nil or vehicle:getIsSynchronized())
                and ADS_LogEntrySyncEvent ~= nil and ADS_LogEntrySyncEvent.updateOnClients ~= nil then
                ADS_LogEntrySyncEvent.updateOnClients(vehicle, entry)
            end
        end
        return entry
    end
    refreshIncompleteBaseline(vehicle)
    return spec.maintenanceLog[1]
end

function M.resetLogCondition(vehicle, operatingHours)
    local spec = M.getVehicleSpec(vehicle)
    for i = #(spec.maintenanceLog or {}), 1, -1 do
        local entry = spec.maintenanceLog[i]
        if entry.type == AdvancedDamageSystem.STATUS.MAINTENANCE or entry.id == 1 then
            entry.conditionData.operatingHours = operatingHours
            entry.conditionData.condition = 1
            entry.conditionData.service = 1
            return entry, false
        end
    end

    local entry = M.addBaselineLogEntry(vehicle)
    if entry ~= nil then
        entry.conditionData.operatingHours = operatingHours
        entry.conditionData.condition = 1
        entry.conditionData.service = 1
    end
    return entry, true
end

-- ==========================================================
--                   NETWORK SYNCHRONIZATION
-- ==========================================================

-- ----------------------------------------------------------
--                       INITIAL STREAM
-- ----------------------------------------------------------

local STREAM_VALUE_FUNCTIONS = {
    STRING = { "streamWriteString", "streamReadString" },
    BOOL = { "streamWriteBool", "streamReadBool" },
    FLOAT = { "streamWriteFloat32", "streamReadFloat32" },
    INT = { "streamWriteInt32", "streamReadInt32" }
}

local function writeServiceFields(spec, streamId, group)
    for _, field in ipairs(SERVICE_STATE_FIELDS) do
        if field.streamGroup == group then
            local value = spec[field.name]
            if field.streamNormalize ~= nil then
                value = field.streamNormalize(value)
            else
                local fallback = field.default
                if field.streamDefault ~= nil then fallback = field.streamDefault end
                value = value or fallback
            end
            _G[STREAM_VALUE_FUNCTIONS[field.valueType][1]](streamId, value)
        end
    end
end

local function readServiceFields(spec, streamId, group)
    for _, field in ipairs(SERVICE_STATE_FIELDS) do
        if field.streamGroup == group then
            local value = _G[STREAM_VALUE_FUNCTIONS[field.valueType][2]](streamId)
            if field.streamNormalize ~= nil then value = field.streamNormalize(value) end
            if field.decodeStream ~= nil then value = field.decodeStream(value) end
            spec[field.name] = value
        end
    end
end

local function writeProgress(vehicle, streamId)
    local spec = M.getVehicleSpec(vehicle)
    writeServiceFields(spec, streamId, "progress")
    streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(
        spec.serviceIntervalHours,
        getDefaultServiceInterval(),
        M.MIN_SERVICE_INTERVAL_HOURS,
        M.MAX_SERVICE_INTERVAL_HOURS
    ))
    streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(
        spec.serviceIntervalResetOperatingHours,
        0
    ))
end

local function readProgress(vehicle, streamId)
    local spec = M.getVehicleSpec(vehicle)
    readServiceFields(spec, streamId, "progress")
    spec.serviceIntervalHours = AdvancedDamageSystem.sanitizeNumber(
        streamReadFloat32(streamId),
        getDefaultServiceInterval(),
        M.MIN_SERVICE_INTERVAL_HOURS,
        M.MAX_SERVICE_INTERVAL_HOURS
    )
    spec.serviceIntervalResetOperatingHours = AdvancedDamageSystem.sanitizeNumber(
        streamReadFloat32(streamId),
        0
    )
end

local function writeService(vehicle, spec, streamId)
    writeServiceFields(spec, streamId, "state")
    writeServiceFields(spec, streamId, "context")
    writeProgress(vehicle, streamId)
    streamWriteInt32(streamId, spec.nextWorkOrderId or 1)
    streamWriteString(streamId, serializeWorkOrder(spec.workOrder))
end

local function readService(vehicle, spec, streamId)
    readServiceFields(spec, streamId, "state")
    readServiceFields(spec, streamId, "context")
    readProgress(vehicle, streamId)
    spec.nextWorkOrderId = math.max(streamReadInt32(streamId), 1)
    spec.workOrder = deserializeWorkOrder(streamReadString(streamId))
    spec.maintenanceClockHours = ADS_Workshop.getAbsoluteHours()
end

local function writeInspection(spec, streamId)
    streamWriteString(streamId, spec.lastInspectionSnapshot or "")
    streamWriteString(streamId, getKnowledgePayload(spec))
    streamWriteString(streamId, spec.pendingZoneInspection or "")
end

local function readInspection(spec, streamId)
    local snapshot = streamReadString(streamId)
    spec.lastInspectionSnapshot = snapshot ~= "" and snapshot or nil
    local payload = streamReadString(streamId)
    if payload ~= spec.inspectionKnowledgePayload then
        spec.inspectionKnowledge = deserializeKnowledge(payload)
        spec.inspectionKnowledgePayload = payload
        spec.inspectionKnowledgeRevision = (spec.inspectionKnowledgeRevision or 0) + 1
    end
    spec.pendingZoneInspection = streamReadString(streamId)
end

function M.writeStream(vehicle, streamId)
    local spec = M.getVehicleSpec(vehicle)
    writeService(vehicle, spec, streamId)
    writeInspection(spec, streamId)
end

function M.readStream(vehicle, streamId)
    local spec = M.getVehicleSpec(vehicle)
    readService(vehicle, spec, streamId)
    readInspection(spec, streamId)
end

--- Freeze the entries once for every recipient of the same re-enable event.
function M.serializeLogEntries(vehicle)
    local log = M.getVehicleSpec(vehicle).maintenanceLog or {}
    local payloads = {}
    for index, entry in ipairs(log) do
        payloads[index] = ADS_Utils.serializeMaintenanceLogEntry(entry)
    end
    return payloads
end

function M.writeLogStream(vehicle, streamId, payloads)
    payloads = payloads or M.serializeLogEntries(vehicle)
    streamWriteUInt16(streamId, #payloads)
    for _, payload in ipairs(payloads) do
        streamWriteString(streamId, payload)
    end
end

--- Consume the complete block even if the event has no valid target.
function M.readLogEntries(streamId, discard)
    local entries = {}
    local count = streamReadUInt16(streamId)
    for index = 1, count do
        local payload = streamReadString(streamId)
        local decoded = not discard and ADS_Utils.deserializeMaintenanceLogEntry(payload) or nil
        if decoded ~= nil then
            entries[#entries + 1] = decoded
        end
    end
    return entries
end

function M.replaceLogEntries(vehicle, entries)
    local spec = M.getVehicleSpec(vehicle)
    spec.maintenanceLog = entries
    spec.lastLogEntry = entries[#entries]
end

function M.readLogStream(vehicle, streamId)
    M.replaceLogEntries(vehicle, M.readLogEntries(streamId))
end

-- ----------------------------------------------------------
--                       UPDATE STREAM
-- ----------------------------------------------------------

function M.writeUpdateStream(vehicle, streamId, dirtyMask, inspectionMask)
    local spec = M.getVehicleSpec(vehicle)
    local service = bitAND(dirtyMask, spec.adsDirtyFlag_maintenance) ~= 0
    -- Keep the idle path at one bit. A caller without connection tracking
    -- requests the complete block, including explicitly cleared observations.
    local inspection = bitAND(inspectionMask or dirtyMask, spec.adsDirtyFlag_maintenance) ~= 0
    if streamWriteBool(streamId, service or inspection) then
        if streamWriteBool(streamId, service) then writeService(vehicle, spec, streamId) end
        if streamWriteBool(streamId, inspection) then writeInspection(spec, streamId) end
    end
end

function M.readUpdateStream(vehicle, streamId)
    if not streamReadBool(streamId) then return end
    local spec = M.getVehicleSpec(vehicle)
    if streamReadBool(streamId) then readService(vehicle, spec, streamId) end
    if streamReadBool(streamId) then readInspection(spec, streamId) end
end

-- ==========================================================
--                       DIRTY TRACKING
-- ==========================================================

function M.initializeSyncState(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    spec._lastSyncMaintenance_currentState = spec.currentState
    spec._lastSyncMaintenance_plannedState = spec.plannedState
    spec._lastSyncMaintenance_timer = spec.maintenanceTimer
    spec._lastSyncMaintenance_optionOne = spec.serviceOptionOne
    spec._lastSyncMaintenance_optionTwo = spec.serviceOptionTwo
    spec._lastSyncMaintenance_optionThree = spec.serviceOptionThree
    spec._lastSyncMaintenance_workshopType = spec.workshopType
    spec._lastSyncMaintenance_progressElapsed = spec.pendingProgressElapsedTime
    spec._lastSyncMaintenance_progressStep = spec.pendingProgressStepIndex
    spec._lastSyncMaintenance_progressTotal = spec.pendingProgressTotalTime
    spec._lastSyncMaintenance_serviceIntervalHours = spec.serviceIntervalHours
    spec._lastSyncMaintenance_serviceIntervalResetHours = spec.serviceIntervalResetOperatingHours
    spec._lastSyncMaintenance_workOrder = getWorkOrderDirtySignature(spec.workOrder)
    spec._lastSyncMaintenance_nextWorkOrderId = spec.nextWorkOrderId
    spec._lastSyncMaintenance_inspectionSnapshot = spec.lastInspectionSnapshot
    spec._lastSyncMaintenance_knowledgeRevision = spec.inspectionKnowledgeRevision
    spec._lastSyncMaintenance_pendingZone = spec.pendingZoneInspection
    spec._lastSyncMaintenance_time = g_time
end

local function inspectionChanged(spec)
    return spec._lastSyncMaintenance_inspectionSnapshot ~= spec.lastInspectionSnapshot
        or spec._lastSyncMaintenance_knowledgeRevision ~= spec.inspectionKnowledgeRevision
        or spec._lastSyncMaintenance_pendingZone ~= spec.pendingZoneInspection
end

local function isProgressSyncDue(spec, intervalMs)
    local lastTime = spec._lastSyncMaintenance_time
    if g_time == nil or lastTime == nil or g_time < lastTime then
        return true
    end
    return g_time - lastTime >= (intervalMs or ADS_Config.MAINTENANCE.PROGRESS_SYNC_INTERVAL_MS)
end

--- progressIntervalMs overrides how often progress alone is sent.
function M.markDirty(vehicle, progressIntervalMs)
    local spec = M.getVehicleSpec(vehicle)
    if not canRaiseDirtyFlag(vehicle, spec, spec ~= nil and spec.adsDirtyFlag_maintenance or nil) then
        return false
    end

    if spec._lastSyncMaintenance_currentState ~= spec.currentState
        or spec._lastSyncMaintenance_plannedState ~= spec.plannedState
        or spec._lastSyncMaintenance_optionOne ~= spec.serviceOptionOne
        or spec._lastSyncMaintenance_optionTwo ~= spec.serviceOptionTwo
        or spec._lastSyncMaintenance_optionThree ~= spec.serviceOptionThree
        or spec._lastSyncMaintenance_workshopType ~= spec.workshopType
        or spec._lastSyncMaintenance_progressStep ~= spec.pendingProgressStepIndex
        or syncFloatChanged(
            spec._lastSyncMaintenance_progressTotal,
            spec.pendingProgressTotalTime,
            M.SYNC_EPSILON.PROGRESS
        )
        or syncFloatChanged(
            spec._lastSyncMaintenance_serviceIntervalHours,
            spec.serviceIntervalHours,
            M.SYNC_EPSILON.OPERATING_HOURS
        )
        or syncFloatChanged(
            spec._lastSyncMaintenance_serviceIntervalResetHours,
            spec.serviceIntervalResetOperatingHours,
            M.SYNC_EPSILON.OPERATING_HOURS
        )
        or spec._lastSyncMaintenance_workOrder ~= getWorkOrderDirtySignature(spec.workOrder)
        or spec._lastSyncMaintenance_nextWorkOrderId ~= spec.nextWorkOrderId
        or inspectionChanged(spec) then
        return M.raiseDirty(vehicle)
    end

    local progressChanged = syncFloatChanged(
        spec._lastSyncMaintenance_timer,
        spec.maintenanceTimer,
        M.SYNC_EPSILON.TIMER
    ) or syncFloatChanged(
        spec._lastSyncMaintenance_progressElapsed,
        spec.pendingProgressElapsedTime,
        M.SYNC_EPSILON.PROGRESS
    )
    if progressChanged and isProgressSyncDue(spec, progressIntervalMs) then
        return M.raiseDirty(vehicle)
    end

    return false
end

function M.raiseDirty(vehicle, forceInspection)
    local spec = M.getVehicleSpec(vehicle)
    if not canRaiseDirtyFlag(vehicle, spec, spec ~= nil and spec.adsDirtyFlag_maintenance or nil) then
        return false
    end

    if forceInspection or inspectionChanged(spec) then
        spec.adsSyncRevision_inspection = (spec.adsSyncRevision_inspection or 0) + 1
    end
    spec.adsSyncRevision_maintenance = (spec.adsSyncRevision_maintenance or 0) + 1
    vehicle:raiseDirtyFlags(spec.adsDirtyFlag_maintenance)
    M.initializeSyncState(vehicle)
    return true
end

function M.raiseLifecycleDirtyFlags(vehicle)
    local raised = M.raiseDirty(vehicle)
    raised = ADS_Components.raiseDirty(vehicle) or raised
    raised = ADS_VehiclePerformance.raiseDirty(vehicle) or raised
    return raised
end

-- ==========================================================
--                    SERVICE CALCULATIONS
-- ==========================================================

-- ----------------------------------------------------------
--                          PRICING
-- ----------------------------------------------------------

local function getConsumablePricingConfig()
    return ADS_Config.MAINTENANCE.CONSUMABLE_PRICING
end

local function getWorkshopWorkPriceMultiplier()
    return math.max(tonumber(ADS_Config.MAINTENANCE.GLOBAL_SERVICE_PRICE_MULTIPLIER) or 1, 0)
end

local function getWorkshopPricingVehiclePrice(vehicle)
    if ADS_Components ~= nil and ADS_Components.getConfiguredVehiclePrice ~= nil then
        local configuredPrice = ADS_Components.getConfiguredVehiclePrice(vehicle)
        if configuredPrice ~= nil and configuredPrice > 0 then
            return configuredPrice
        end
    end
    if vehicle ~= nil and vehicle.getPrice ~= nil then
        return AdvancedDamageSystem.sanitizeNumber(vehicle:getPrice(), 0, 0)
    end
    return 0
end

function M.normalizeConsumableQuality(quality)
    local config = getConsumablePricingConfig()
    local normalized = string.upper(tostring(
        quality or config.DEFAULT_QUALITY or "ORIGINAL"
    ))
    if config.QUALITY_MULTIPLIERS[normalized] == nil then
        return nil
    end
    return normalized
end

function M.getConsumableQualityMultiplier(quality)
    local config = getConsumablePricingConfig()
    quality = M.normalizeConsumableQuality(quality)
        or config.DEFAULT_QUALITY
        or "ORIGINAL"
    return AdvancedDamageSystem.sanitizeNumber(
        config.QUALITY_MULTIPLIERS[quality],
        1,
        0
    )
end

local function getConsumableVehiclePriceScale(vehicle, definition)
    local config = getConsumablePricingConfig()
    local referencePrice = AdvancedDamageSystem.sanitizeNumber(
        config.REFERENCE_VEHICLE_PRICE,
        100000,
        1
    )
    local vehiclePrice = math.max(getWorkshopPricingVehiclePrice(vehicle), 1)
    local exponent = AdvancedDamageSystem.sanitizeNumber(
        definition.VEHICLE_PRICE_EXPONENT,
        0
    )
    local minimum = AdvancedDamageSystem.sanitizeNumber(definition.SCALE_MIN, 0, 0)
    local maximum = AdvancedDamageSystem.sanitizeNumber(
        definition.SCALE_MAX,
        minimum,
        minimum
    )
    return math.clamp((vehiclePrice / referencePrice) ^ exponent, minimum, maximum)
end

local function getFluidAmount(vehicle, targetId, procedureType)
    local capacity = ADS_Consumables ~= nil and ADS_Consumables.getFluidCapacity ~= nil
        and ADS_Consumables.getFluidCapacity(vehicle, targetId)
        or (ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getFluidCapacity ~= nil
            and ADS_VehicleProfile.getFluidCapacity(vehicle, targetId)) or 0
    capacity = AdvancedDamageSystem.sanitizeNumber(capacity, 0, 0)
    if procedureType == M.PROCEDURE_TYPES.REPLACE_FLUID then
        return capacity
    end

    local state = ADS_Consumables ~= nil
        and ADS_Consumables.getConsumableState ~= nil
        and ADS_Consumables.getConsumableState(vehicle, targetId)
        or nil
    local level = AdvancedDamageSystem.sanitizeNumber(
        state ~= nil and state.level,
        1,
        0,
        1
    )
    -- A top-up is billed up to the nominal full level even though the
    -- physical service settles below it (ADS_Config FLUID_SERVICE_LEVEL_*).
    return capacity * (1 - level)
end

local function getFluidQuote(vehicle, procedureType, targetId, quality, definition)
    if procedureType ~= M.PROCEDURE_TYPES.TOP_UP_FLUID
        and procedureType ~= M.PROCEDURE_TYPES.REPLACE_FLUID then
        return nil
    end
    local operationKey = procedureType == M.PROCEDURE_TYPES.TOP_UP_FLUID
        and "TOP_UP"
        or "REPLACE"
    local liters = getFluidAmount(vehicle, targetId, procedureType)
    local materialKey = ADS_Consumables ~= nil and ADS_Consumables.getFluidMaterialKey ~= nil
        and ADS_Consumables.getFluidMaterialKey(vehicle, targetId) or targetId
    local material = materialKey ~= targetId and getConsumablePricingConfig().FLUIDS[materialKey] or definition
    local pricePerLiter = AdvancedDamageSystem.sanitizeNumber(
        material.PRICE_PER_LITER ~= nil and material.PRICE_PER_LITER[quality], 0, 0)
    return liters * pricePerLiter,
        AdvancedDamageSystem.sanitizeNumber(
            definition.LABOR_HOURS ~= nil and definition.LABOR_HOURS[operationKey],
            0,
            0
        ),
        liters,
        pricePerLiter
end

local function getFilterQuote(vehicle, procedureType, quality, definition)
    if procedureType ~= M.PROCEDURE_TYPES.REPLACE_CONSUMABLE then
        return nil
    end
    -- A filter may define its own tier spread; otherwise the shared one.
    local ownMultiplier = definition.QUALITY_MULTIPLIERS ~= nil
        and tonumber(definition.QUALITY_MULTIPLIERS[quality]) or nil
    local qualityMultiplier = ownMultiplier ~= nil and math.max(ownMultiplier, 0)
        or M.getConsumableQualityMultiplier(quality)
    local materialPrice = AdvancedDamageSystem.sanitizeNumber(
        definition.BASE_PRICE,
        0,
        0
    ) * getConsumableVehiclePriceScale(vehicle, definition)
        * qualityMultiplier
    return materialPrice,
        AdvancedDamageSystem.sanitizeNumber(definition.LABOR_HOURS, 0, 0),
        1,
        materialPrice
end

local function getGradedConsumableDefinition(targetId)
    local definitions = getConsumablePricingConfig().GRADED_CONSUMABLES
    return definitions ~= nil and definitions[targetId] or nil
end

local function normalizeGrade(definition, grade)
    local normalized = grade ~= nil and string.upper(tostring(grade)) or nil
    if normalized == nil or definition.PRICES == nil or definition.PRICES[normalized] == nil then
        return nil
    end
    return normalized
end

local function getVehicleConsumableGrade(vehicle, targetId)
    if ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getConsumableGrade ~= nil then
        return ADS_VehicleProfile.getConsumableGrade(vehicle, targetId)
    end
    local gradeConfig = ADS_Config.VEHICLE_PROFILE.CONSUMABLE_GRADES or {}
    return gradeConfig.DEFAULT_GRADE
end

local function getGradedMaterialPrice(definition, grade, quality)
    local gradePrices = definition.PRICES ~= nil and definition.PRICES[grade] or nil
    return AdvancedDamageSystem.sanitizeNumber(
        gradePrices ~= nil and gradePrices[quality],
        0,
        0
    )
end

-- Fixed-size parts (air filter, battery): the price is set per size grade and
-- quality tier and does not depend on the vehicle price.
local function getGradedQuote(vehicle, procedureType, targetId, quality, definition)
    if procedureType ~= M.PROCEDURE_TYPES.REPLACE_CONSUMABLE then
        return nil
    end
    local grade = normalizeGrade(definition, getVehicleConsumableGrade(vehicle, targetId))
    local materialPrice = getGradedMaterialPrice(definition, grade, quality)
    return materialPrice,
        AdvancedDamageSystem.sanitizeNumber(
            definition.LABOR_HOURS ~= nil and definition.LABOR_HOURS[grade],
            0,
            0
        ),
        1,
        materialPrice,
        grade
end

--- Price of one gram of grease in the given quality tier: the shop cartridge
--- price (GREASE_CARTRIDGES) divided by its content, or nil.
function M.getGreasePricePerGram(quality)
    local config = getConsumablePricingConfig()
    local prices = config.GREASE_CARTRIDGES
    quality = M.normalizeConsumableQuality(quality)
    local cartridgePrice = prices ~= nil and quality ~= nil and tonumber(prices[quality]) or nil
    local cartridgeGrams = tonumber(config.GREASE_CARTRIDGE_GRAMS) or 400
    if cartridgePrice == nil or cartridgeGrams <= 0 then
        return nil
    end
    return cartridgePrice / cartridgeGrams
end

--- List price per millilitre of chain oil in a single bottle.
function M.getChainOilPricePerMl()
    local config = getConsumablePricingConfig()
    local price = config.CHAIN_OIL_BOTTLES ~= nil and tonumber(config.CHAIN_OIL_BOTTLES[1]) or 0
    local capacity = tonumber(config.CHAIN_OIL_BOTTLE_ML) or 0
    return capacity > 0 and price / capacity or 0
end

--- Chain oil is topped up. Both the quote and stock need use the actual implement.
function M.getChainOilTopUpMl(target)
    if target == nil then return 0 end
    local state = ADS_Consumables.getConsumableState(target, "implementChainLubrication")
    if state == nil then return 0 end
    local level = AdvancedDamageSystem.sanitizeNumber(state.level, 1, 0, 1)
    return ADS_Consumables.getChainOilCapacityMl(target) * (1 - level)
end

-- The workshop pushes out the old grease and fills the whole point with the
-- chosen quality: the material is the grease the point takes (grams by vehicle
-- size, ADS_Consumables.getLubricationPointGrams) at the cartridge price per
-- gram. Without a vehicle the fixed MATERIAL_PRICE scaled by the tier's
-- cartridge price is the fallback.
local function getLubricationQuote(vehicle, procedureType, targetId, quality, definition)
    if procedureType ~= M.PROCEDURE_TYPES.LUBRICATE then
        return nil
    end
    if targetId == "implementChainLubrication" then
        local volume = M.getChainOilTopUpMl(vehicle)
        local unitPrice = M.getChainOilPricePerMl()
        local materialPrice = vehicle ~= nil and volume * unitPrice
            or AdvancedDamageSystem.sanitizeNumber(definition.MATERIAL_PRICE, 0, 0)
        return materialPrice, AdvancedDamageSystem.sanitizeNumber(definition.LABOR_HOURS, 0, 0),
            volume, unitPrice
    end
    local pricePerGram = M.getGreasePricePerGram(quality)
    local grams = vehicle ~= nil and ADS_Consumables ~= nil
        and ADS_Consumables.getLubricationPointGrams ~= nil
        and ADS_Consumables.getLubricationPointGrams(vehicle, targetId) or nil
    local materialPrice
    if pricePerGram ~= nil and grams ~= nil and grams > 0 then
        materialPrice = grams * pricePerGram
    else
        local originalPricePerGram = M.getGreasePricePerGram("ORIGINAL")
        local tierScale = (pricePerGram ~= nil and originalPricePerGram ~= nil and originalPricePerGram > 0)
            and pricePerGram / originalPricePerGram or 1
        materialPrice = AdvancedDamageSystem.sanitizeNumber(definition.MATERIAL_PRICE, 0, 0) * tierScale
    end
    return materialPrice,
        AdvancedDamageSystem.sanitizeNumber(definition.LABOR_HOURS, 0, 0),
        1,
        materialPrice
end

-- The tractor is the workshop customer. A mounted loader owns its grease,
-- components and diagnostic history. Orders retain that loader's identity.
function M.getWorkshopFrontLoader(vehicle, expectedAttachmentId)
    local loader = ADS_ImplementState ~= nil and ADS_ImplementState.getAttachedFrontLoader ~= nil
        and ADS_ImplementState.getAttachedFrontLoader(vehicle) or nil
    if loader == nil then return nil end
    -- A detach animation can already be in progress when a new order arrives.
    if loader.spec_attachable ~= nil and loader.spec_attachable.detachingInProgress then return nil end
    if vehicle.getOwnerFarmId ~= nil and loader.getOwnerFarmId ~= nil
        and vehicle:getOwnerFarmId() ~= loader:getOwnerFarmId() then return nil end

    local loaderSpec = loader.spec_AdvancedDamageSystemImplement
    local attachmentId = loaderSpec.serverUniqueId or loader.uniqueId
    if attachmentId == nil or attachmentId == "" or (expectedAttachmentId ~= nil and expectedAttachmentId ~= attachmentId) then
        return nil
    end
    return loader, attachmentId
end

-- Shared orders keep the implement's stable identity, even after the
-- operation that named it has completed.
function M.getWorkshopHeader(vehicle, expectedAttachmentId)
    if ADS_Headers == nil then return nil end
    local header, receiver = ADS_Headers.getAttachedHeader(vehicle)
    if header == nil then return nil end
    if receiver ~= vehicle then
        if receiver.spec_attachable.detachingInProgress then return nil end
        if vehicle.getOwnerFarmId ~= nil and receiver.getOwnerFarmId ~= nil
            and vehicle:getOwnerFarmId() ~= receiver:getOwnerFarmId() then return nil end
    end
    if header.spec_attachable ~= nil and header.spec_attachable.detachingInProgress then return nil end
    if vehicle.getOwnerFarmId ~= nil and header.getOwnerFarmId ~= nil
        and vehicle:getOwnerFarmId() ~= header:getOwnerFarmId() then return nil end
    local spec = header.spec_AdvancedDamageSystemImplement
    if spec == nil or spec.isExcludedByPlayer then return nil end
    local id = spec.serverUniqueId or header.uniqueId
    if id == nil or id == "" or (expectedAttachmentId ~= nil and expectedAttachmentId ~= id) then
        return nil
    end
    return header, id
end

function M.getWorkshopAttachment(vehicle, id)
    local header, headerId = M.getWorkshopHeader(vehicle, id)
    if header ~= nil then return header, headerId end
    return M.getWorkshopFrontLoader(vehicle, id)
end

function M.getLubricationTarget(vehicle, targetId, expectedAttachmentId)
    if expectedAttachmentId ~= nil then
        local header, id = M.getWorkshopHeader(vehicle, expectedAttachmentId)
        if header ~= nil then return header, id end
    end
    if targetId == "implementJointLubrication" and vehicle ~= nil and vehicle.spec_AdvancedDamageSystem ~= nil then
        if expectedAttachmentId == nil and ADS_Consumables.isConsumableApplicable(vehicle, targetId) then
            return vehicle
        end
        return M.getWorkshopFrontLoader(vehicle, expectedAttachmentId)
    end
    if expectedAttachmentId == nil then return vehicle end
end

local function isFrontLoader(vehicle)
    return ADS_ImplementState ~= nil and ADS_ImplementState.isTractorFrontLoader ~= nil
        and ADS_ImplementState.isTractorFrontLoader(vehicle)
end

function M.isFrontLoaderLubrication(vehicle, procedure)
    return procedure ~= nil and procedure.type == M.PROCEDURE_TYPES.LUBRICATE
        and procedure.targetId == "implementJointLubrication"
        and (isFrontLoader(vehicle) or (procedure.attachmentId ~= nil
            and M.getWorkshopFrontLoader(vehicle, procedure.attachmentId) ~= nil))
end

-- The request can be decoded before the server resolves the actual implement.
-- Its capabilities, owner and current connection are checked again at quote time.
M.ATTACHMENT_TARGET_KINDS = {
    [M.PROCEDURE_TYPES.INSPECTION] = "inspection",
    [M.PROCEDURE_TYPES.REPAIR_COMPONENT] = "component",
    [M.PROCEDURE_TYPES.REPLACE_COMPONENT] = "component",
    [M.PROCEDURE_TYPES.QUICK_FIX_COMPONENT] = "component",
    [M.PROCEDURE_TYPES.LUBRICATE] = "lubrication",
    [M.PROCEDURE_TYPES.TIGHTEN_FASTENERS] = "fasteners",
    [M.PROCEDURE_TYPES.TOP_UP_FLUID] = "fluid",
    [M.PROCEDURE_TYPES.REPLACE_FLUID] = "fluid",
    [M.PROCEDURE_TYPES.REPLACE_CONSUMABLE] = "filter"
}

local function matchesAttachmentTarget(kind, targetId)
    if kind == nil then return false end
    if kind == "inspection" then return targetId == nil or targetId == "" end
    if kind == "component" then return targetId ~= nil and targetId ~= "" end
    for _, key in ipairs(ADS_Consumables.IMPLEMENT_CONSUMABLE_KEYS) do
        if key == targetId then return ADS_Consumables.getConsumableKind(key) == kind end
    end
    return false
end

function M.getComponentProcedureTarget(vehicle, procedure)
    if procedure.attachmentId == nil then return vehicle end
    local kind = M.ATTACHMENT_TARGET_KINDS[procedure.type]
    if not matchesAttachmentTarget(kind, procedure.targetId) then return nil end
    local types = M.PROCEDURE_TYPES
    -- These handlers need the carrier and resolve the named implement themselves.
    if kind == "inspection" or kind == "lubrication" then return vehicle end
    local header = M.getWorkshopHeader(vehicle, procedure.attachmentId)
    if header ~= nil then
        if kind == "component" then
            if ADS_Components.hasComponent(header, procedure.targetId) then return header end
        elseif ADS_Consumables.isConsumableApplicable(header, procedure.targetId) then
            return header
        end
        return nil
    end
    if procedure.type == types.REPAIR_COMPONENT or procedure.type == types.REPLACE_COMPONENT then
        local loader = M.getWorkshopFrontLoader(vehicle, procedure.attachmentId)
        if loader ~= nil and ADS_Components.hasComponent(loader, procedure.targetId) then return loader end
    end
end

function M.calculateConsumableProcedure(vehicle, procedureType, targetId, quality, workshopType, lubricationTarget)
    local config = getConsumablePricingConfig()
    local ctx = ADS_Workshop.resolveContext(workshopType, vehicle)
    local categories = ADS_Workshop.WORK_CATEGORIES
    if procedureType == M.PROCEDURE_TYPES.LUBRICATE and targetId == "implementChainLubrication" then
        quality = "PREMIUM"
    else
        quality = M.normalizeConsumableQuality(quality)
    end
    if quality == nil then
        return nil, "invalidConsumableQuality"
    end
    if procedureType == M.PROCEDURE_TYPES.LUBRICATE and lubricationTarget == nil and vehicle ~= nil then
        lubricationTarget = M.getLubricationTarget(vehicle, targetId)
        if lubricationTarget == nil then return nil, "lubricationPointNotFound" end
    end
    local pricedVehicle = lubricationTarget or vehicle

    local materialPrice, laborHours, quantity, unitPrice, grade
    local category = categories.CONSUMABLE
    local definition = config.FLUIDS[targetId]
    if definition ~= nil then
        category = categories.FLUID
        materialPrice, laborHours, quantity, unitPrice = getFluidQuote(
            vehicle,
            procedureType,
            targetId,
            quality,
            definition
        )
    else
        definition = config.FILTERS[targetId]
        local gradedDefinition = getGradedConsumableDefinition(targetId)
        if definition ~= nil then
            materialPrice, laborHours, quantity, unitPrice = getFilterQuote(
                vehicle,
                procedureType,
                quality,
                definition
            )
        elseif gradedDefinition ~= nil then
            materialPrice, laborHours, quantity, unitPrice, grade = getGradedQuote(
                vehicle,
                procedureType,
                targetId,
                quality,
                gradedDefinition
            )
        else
            definition = config.LUBRICATION[targetId]
            if definition ~= nil then
                category = categories.LUBRICATION
                if targetId == "implementJointLubrication" and isFrontLoader(pricedVehicle) then
                    definition = config.LUBRICATION.loaderLubrication or definition
                end
                materialPrice, laborHours, quantity, unitPrice = getLubricationQuote(
                    pricedVehicle,
                    procedureType,
                    targetId,
                    quality,
                    definition
                )
            elseif config.FASTENERS and config.FASTENERS[targetId] and procedureType == M.PROCEDURE_TYPES.TIGHTEN_FASTENERS then
                definition = config.FASTENERS[targetId]
                category = categories.CONSUMABLE
                materialPrice = AdvancedDamageSystem.sanitizeNumber(definition.MATERIAL_PRICE, 0, 0)
                laborHours = AdvancedDamageSystem.sanitizeNumber(definition.LABOR_HOURS, 0.25, 0)
                quantity = 1
                unitPrice = materialPrice
            end
        end
    end
    if materialPrice == nil then
        return nil, "consumablePricingNotFound"
    end

    local spec = M.getVehicleSpec(pricedVehicle)
    local maintainability = AdvancedDamageSystem.sanitizeNumber(
        spec ~= nil and spec.maintainability,
        1,
        0.001
    )
    local adjustedLaborHours = laborHours / maintainability
    local laborPrice = adjustedLaborHours * ADS_Workshop.getLaborRate(ctx, category)
    materialPrice = materialPrice * ADS_Workshop.getMaterialMultiplier(ctx, category)
    laborPrice = laborPrice * getWorkshopWorkPriceMultiplier()

    return {
        quality = quality,
        materialPrice = materialPrice,
        laborPrice = laborPrice,
        totalPrice = materialPrice + laborPrice,
        baseLaborHours = laborHours,
        laborHours = adjustedLaborHours,
        duration = math.max(
            adjustedLaborHours * 3600000
                * math.max(tonumber(ADS_Config.MAINTENANCE.GLOBAL_SERVICE_TIME_MULTIPLIER) or 1, 0)
                * ADS_Workshop.getDurationMultiplier(ctx, category),
            1000
        ),
        quantity = quantity,
        unitPrice = unitPrice,
        grade = grade
    }
end

--- Material price of one filter of the vehicle in the given quality tier,
--- independent of workshop work prices: the material share of a workshop
--- replacement before discounts and the boxed filter's shop price.
--- nil for an unknown filter or quality.
function M.getFilterPrice(vehicle, targetId, quality)
    local definition = getConsumablePricingConfig().FILTERS[targetId]
    quality = M.normalizeConsumableQuality(quality)
    if definition == nil or quality == nil then
        return nil
    end
    local materialPrice = getFilterQuote(
        vehicle,
        M.PROCEDURE_TYPES.REPLACE_CONSUMABLE,
        quality,
        definition
    )
    return materialPrice
end

--- Material price of one litre of a service fluid in the given quality tier,
--- independent of workshop work prices. Shop canisters and the material share
--- of workshop quotes use this same reference.
function M.getFluidPricePerLiter(targetId, quality)
    local definition = getConsumablePricingConfig().FLUIDS[targetId]
    quality = M.normalizeConsumableQuality(quality)
    if definition == nil or definition.PRICE_PER_LITER == nil or quality == nil then
        return nil
    end
    local pricePerLiter = AdvancedDamageSystem.sanitizeNumber(
        definition.PRICE_PER_LITER[quality],
        0,
        0
    )
    return pricePerLiter
end

--- Material price of one fixed-size part (air filter, battery) of the given
--- size grade and quality tier, independent of workshop work prices.
--- Shop parts and the material share of workshop quotes use this reference.
function M.getGradedConsumablePrice(targetId, grade, quality)
    local definition = getGradedConsumableDefinition(targetId)
    if definition == nil then
        return nil
    end
    grade = normalizeGrade(definition, grade)
    quality = M.normalizeConsumableQuality(quality)
    if grade == nil or quality == nil then
        return nil
    end
    return getGradedMaterialPrice(definition, grade, quality)
end

--- List material value of a full consumable, with no workshop labor or discounts.
function M.getConsumableMaterialPrice(vehicle, targetId, quality)
    local config = getConsumablePricingConfig()
    if config.FLUIDS[targetId] ~= nil then
        local capacity = ADS_Consumables.getFluidCapacity ~= nil
            and ADS_Consumables.getFluidCapacity(vehicle, targetId) or ADS_VehicleProfile.getFluidCapacity(vehicle, targetId)
        local materialKey = ADS_Consumables.getFluidMaterialKey ~= nil
            and ADS_Consumables.getFluidMaterialKey(vehicle, targetId) or targetId
        return math.max(tonumber(capacity) or 0, 0) * (M.getFluidPricePerLiter(materialKey, quality) or 0)
    elseif config.FILTERS[targetId] ~= nil then
        return M.getFilterPrice(vehicle, targetId, quality) or 0
    elseif getGradedConsumableDefinition(targetId) ~= nil then
        return M.getGradedConsumablePrice(targetId, getVehicleConsumableGrade(vehicle, targetId), quality) or 0
    elseif config.LUBRICATION[targetId] ~= nil then
        if targetId == "implementChainLubrication" then
            return ADS_Consumables.getChainOilCapacityMl(vehicle) * M.getChainOilPricePerMl()
        end
        return ADS_Consumables.getLubricationPointGrams(vehicle, targetId)
            * (M.getGreasePricePerGram(quality) or 0)
    end
    return 0
end

--- Cosmetic restoration uses the base full repaint, without workshop work prices.
function M.getPaintRestorationPrice(vehicle)
    local definition = M.getAdditionalWorkDefinition("fullRepaint")
    return M.getDealerRepaintPrice(definition, getWorkshopPricingVehiclePrice(vehicle)) or 0
end

--- Shop supplies charge of an order with the given material total. With a
--- workshop context the charge follows its suppliesPriceMultiplier.
function M.calculateShopSupplies(materialTotal, ctx)
    materialTotal = AdvancedDamageSystem.sanitizeNumber(materialTotal, 0, 0)
    if materialTotal <= 0 then
        return 0
    end
    local definition = getConsumablePricingConfig().SHOP_SUPPLIES or {}
    local rate = AdvancedDamageSystem.sanitizeNumber(definition.MATERIAL_RATE, 0, 0)
    local minimum = AdvancedDamageSystem.sanitizeNumber(
        definition.MINIMUM_PER_ORDER,
        0,
        0
    )
    local multiplier = ctx ~= nil and ADS_Workshop.getSuppliesMultiplier(ctx) or 1
    return math.max(materialTotal * rate, minimum) * multiplier
end

-- ==========================================================
--                     ADDITIONAL WORKS
-- ==========================================================

function M.getAdditionalWorkDefinitions()
    local config = ADS_Config ~= nil and ADS_Config.MAINTENANCE or nil
    return config ~= nil and config.ADDITIONAL_WORKS or {}
end

function M.getAdditionalWorkDefinition(targetId)
    local config = ADS_Config ~= nil and ADS_Config.MAINTENANCE or nil
    local actions = config ~= nil and config.UPGRADE_ACTIONS or nil
    if actions ~= nil and actions[targetId] ~= nil then
        return actions[targetId]
    end
    for _, definition in ipairs(M.getAdditionalWorkDefinitions()) do
        if definition.id == targetId then
            return definition
        end
    end
    return nil
end

-- The condition state ids the work touches: its own state first, then the
-- states of its exclusive-group alternatives. A factory choice has no own
-- state, so applying it only clears the alternatives.
local function getAdditionalWorkStateIds(definition)
    local stateIds = {}
    if definition == nil then
        return stateIds
    end
    if definition.stateId ~= nil then
        stateIds[#stateIds + 1] = definition.stateId
    end
    if definition.exclusiveGroup ~= nil then
        for _, other in ipairs(M.getAdditionalWorkDefinitions()) do
            if other.id ~= definition.id
                and other.exclusiveGroup == definition.exclusiveGroup
                and other.stateId ~= nil then
                stateIds[#stateIds + 1] = other.stateId
            end
        end
    end
    return stateIds
end

--- Part price multiplier of an installed upgrade work that replaced the
--- component (replacesComponent), so replacing that part again buys the
--- upgraded one. Plain price sources carry no installed upgrades.
function M.getInstalledUpgradePartMultiplier(target, componentId)
    if type(target) ~= "table" or target.hasBreakdown == nil then
        return 1
    end
    for _, definition in ipairs(M.getAdditionalWorkDefinitions()) do
        if definition.replacesComponent == componentId and definition.stateId ~= nil
            and target:hasBreakdown(definition.stateId) == true then
            return math.max(tonumber(definition.partPriceMultiplier) or 1, 0)
        end
    end
    return 1
end

-- Firmware and tuning alternatives are single-choice: the installed variant
-- is marked as active, and the factory variant is active while no alternative
-- state is installed. Works without alternatives stay repeatable.
function M.isAdditionalWorkActive(vehicle, targetId)
    local definition = M.getAdditionalWorkDefinition(targetId)
    if definition == nil or definition.baseId ~= nil or definition.exclusiveGroup == nil
        or vehicle == nil or vehicle.hasBreakdown == nil then
        return false
    end
    if definition.stateId ~= nil then
        return vehicle:hasBreakdown(definition.stateId) == true
    end
    for _, other in ipairs(M.getAdditionalWorkDefinitions()) do
        if other.exclusiveGroup == definition.exclusiveGroup
            and other.stateId ~= nil
            and vehicle:hasBreakdown(other.stateId) == true then
            return false
        end
    end
    return true
end

-- A factory-fitted option has no workshop installation state.
function M.isAdditionalWorkInstalledReason(reason)
    return reason == "additionalWorkAlreadyActive"
        or reason == "additionalWorkAirFactoryFitted"
        or reason == "additionalWorkAutoThrottleFactoryFitted"
end

-- A fitted kit can be removed even when new purchases are disabled. Factory
-- air only exposes the outlet switch. Both throttle variants retain their mode.
function M.getAdditionalWorkAction(vehicle, baseId)
    local work = M.getAdditionalWorkDefinition(baseId)
    if work == nil or (work.remove == nil and work.disable == nil)
        or vehicle == nil or vehicle.hasBreakdown == nil then
        return work
    end
    local fitted = vehicle:hasBreakdown(work.stateId)
    if fitted and work.remove ~= nil then
        return work.remove
    end
    if work.disable ~= nil and (fitted
        or M.isAdditionalWorkInstalledReason(M.getAdditionalWorkUnavailableReason(vehicle, baseId))) then
        return vehicle:hasBreakdown(work.disabledState) and work.enable or work.disable
    end
    return work
end

-- Fallback refusal when nothing more specific is known.
local ADDITIONAL_WORK_NOT_APPLICABLE = "additionalWorkNotApplicable"
M.ADDITIONAL_WORK_NOT_APPLICABLE = ADDITIONAL_WORK_NOT_APPLICABLE

-- A work is applicable when its states exist on the vehicle. The check runs
-- through the condition registry so engine and transmission works stay
-- unavailable on vehicles without a motor. A state may name why it does not
-- fit (isApplicable returns false, reasonCode, reasonArgs); canInstall
-- overrides this check when purchase restrictions do not affect installed
-- equipment. The first named reason is kept.
local function getAdditionalWorkStatesReason(vehicle, definition)
    local stateIds = getAdditionalWorkStateIds(definition)
    if #stateIds == 0 then
        return nil
    end
    local conditionRegistry = ADS_VehiclePerformance ~= nil
        and ADS_VehiclePerformance.getConditionDefinition or nil
    if conditionRegistry == nil then
        return nil
    end
    local reason, reasonArgs = nil, nil
    for _, stateId in ipairs(stateIds) do
        local conditionDefinition = conditionRegistry(stateId)
        local state = conditionDefinition ~= nil and conditionDefinition.state or nil
        local canInstall = state ~= nil and (state.canInstall or state.isApplicable) or nil
        if canInstall == nil then
            return nil
        end
        local applicable, stateReason, stateReasonArgs = canInstall(vehicle)
        if applicable then
            return nil
        end
        if reason == nil and stateReason ~= nil then
            reason, reasonArgs = stateReason, stateReasonArgs
        end
    end
    return reason or ADDITIONAL_WORK_NOT_APPLICABLE, reasonArgs
end

-- The l10n name of the component a work replaces, as a reason argument.
local function getComponentReasonName(componentId)
    local componentDefinition = ADS_Components ~= nil and ADS_Components.getComponentDefinition ~= nil
        and ADS_Components.getComponentDefinition(componentId) or nil
    if componentDefinition ~= nil and componentDefinition.name ~= nil then
        return "$l10n_" .. componentDefinition.name
    end
    return tostring(componentId)
end

-- The vehicle hardware a work needs (requiredApplicability), for example the
-- electronic engine control unit a firmware is written to. A factory choice
-- with an installed alternative skips the check: it is the only way to roll
-- back a firmware installed before the requirement existed.
local function hasAdditionalWorkHardware(vehicle, definition)
    local applicability = definition.requiredApplicability
    if applicability == nil or ADS_Components == nil or ADS_Components.isApplicable == nil then
        return true
    end
    if definition.stateId == nil and definition.exclusiveGroup ~= nil
        and not M.isAdditionalWorkActive(vehicle, definition.id) then
        return true
    end
    return ADS_Components.isApplicable(vehicle, applicability) == true
end

--- Reason code (and its format arguments) a work cannot be ordered for on
--- this vehicle, or nil when it is applicable. The card shows the reason
--- (ads_ws_error_<code>) instead of hiding the work; server validation and
--- applyAdditionalWork return the same code.
function M.getAdditionalWorkUnavailableReason(vehicle, targetId)
    local definition = M.getAdditionalWorkDefinition(targetId)
    if definition == nil or vehicle == nil then
        return ADDITIONAL_WORK_NOT_APPLICABLE
    end
    local requiredMod = definition.requiredMod
    if requiredMod ~= nil then
        local modIds = type(requiredMod) == "table" and requiredMod or {requiredMod}
        local available = false
        for _, modId in ipairs(modIds) do
            if g_modIsLoaded ~= nil and g_modIsLoaded[modId] == true then
                available = true
                break
            end
        end
        if not available then
            return "additionalWorkRequiresMod", {definition.requiredModTitle or table.concat(modIds, " / ")}
        end
    end
    if definition.repaintsVehicle == true then
        return vehicle.spec_wearable == nil and "additionalWorkNoPaint" or nil
    end
    if definition.replacesComponent ~= nil and (ADS_Components == nil
        or ADS_Components.getComponentState == nil
        or ADS_Components.getComponentState(vehicle, definition.replacesComponent) == nil) then
        return "additionalWorkComponentMissing", {getComponentReasonName(definition.replacesComponent)}
    end
    if definition.baseId ~= nil then
        if M.getAdditionalWorkAction(vehicle, definition.baseId) ~= definition then
            return ADDITIONAL_WORK_NOT_APPLICABLE
        end
        return nil
    end
    local stateReason, stateReasonArgs = getAdditionalWorkStatesReason(vehicle, definition)
    if stateReason ~= nil then
        return stateReason, stateReasonArgs
    end
    if not hasAdditionalWorkHardware(vehicle, definition) then
        return "additionalWorkRequires_" .. tostring(definition.requiredApplicability)
    end
    return nil
end

function M.isAdditionalWorkApplicable(vehicle, targetId)
    return M.getAdditionalWorkUnavailableReason(vehicle, targetId) == nil
end

-- The vanilla repaintVehicle() also charges the vanilla price and writes farm
-- stats, so the work order repeats only the paint reset and its update stream:
-- setNodeWearAmount raises the wearable dirty flag with the forced write, and
-- the repainted message lets the vanilla UI react to the fresh paint.
local function resetVehiclePaintWear(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_wearable or nil
    if spec == nil or spec.wearableNodes == nil
        or vehicle.setNodeWearAmount == nil then
        return false
    end
    for _, nodeData in ipairs(spec.wearableNodes) do
        vehicle:setNodeWearAmount(nodeData, 0, true)
    end
    if g_messageCenter ~= nil and MessageType ~= nil
        and MessageType.VEHICLE_REPAINTED ~= nil then
        g_messageCenter:publish(MessageType.VEHICLE_REPAINTED, vehicle)
    end
    return true
end

-- Installing a work removes the states of its alternatives first, then adds
-- its own state. The factory choice only removes, which restores the stock
-- behaviour without any extra state. The repaint work resets the paint wear.
-- A work that replaces a component installs a new part first, with the
-- installation quality of the workshop context.
function M.applyAdditionalWork(vehicle, targetId, ctx)
    local definition = M.getAdditionalWorkDefinition(targetId)
    if definition == nil then
        return false, "additionalWorkNotFound"
    elseif vehicle == nil or vehicle.isServer ~= true or vehicle.addBreakdown == nil
        or vehicle.removeBreakdown == nil then
        return false, "invalidVehicle"
    end
    local unavailableReason = M.getAdditionalWorkUnavailableReason(vehicle, targetId)
    if unavailableReason ~= nil then
        return false, unavailableReason
    end
    if (definition.remove ~= nil or definition.disable ~= nil) and M.isAdditionalWorkActive(vehicle, targetId) then
        return false, "additionalWorkAlreadyActive"
    end

    if definition.replacesComponent ~= nil then
        if vehicle.replaceADSComponent == nil then
            return false, "invalidVehicle"
        end
        local defectMultiplier = ctx ~= nil and ADS_Workshop.getInstallDefectMultiplier ~= nil
            and ADS_Workshop.getInstallDefectMultiplier(ctx, ADS_Workshop.WORK_CATEGORIES.COMPONENT_REPLACEMENT)
            or nil
        if vehicle:replaceADSComponent(definition.replacesComponent,
            AdvancedDamageSystem.PART_TYPES.OEM, {defectMultiplier = defectMultiplier}) ~= true then
            return false, "additionalWorkInstallFailed"
        end
    end

    -- Only clear the reversible drive after the OEM replacement succeeded.
    -- Existing gun and power outlet handlers disconnect on loss of supply.
    if definition.baseId ~= nil then
        local base = M.getAdditionalWorkDefinition(definition.baseId)
        if definition.operation == "disable" then
            if vehicle:addBreakdown(base.disabledState, {breakdownProgress = 1.0}) ~= true then
                return false, "additionalWorkInstallFailed"
            end
        elseif definition.operation == "enable" then
            vehicle:removeBreakdown(base.disabledState)
        else
            if definition.replacesComponent == "coolingFanDrive" then
                ADS_Consumables.removeRadiatorFanReversal(vehicle)
            end
            vehicle:removeBreakdown(base.stateId)
        end
        return true
    end

    local removalIds = {}
    for _, stateId in ipairs(getAdditionalWorkStateIds(definition)) do
        if stateId ~= definition.stateId then
            removalIds[#removalIds + 1] = stateId
        end
    end
    if #removalIds > 0 then
        vehicle:removeBreakdown(unpack(removalIds))
    end
    if definition.stateId ~= nil
        and (vehicle.hasBreakdown == nil or not vehicle:hasBreakdown(definition.stateId)) then
        if vehicle:addBreakdown(definition.stateId, { breakdownProgress = 1.0 }) ~= true then
            return false, "additionalWorkInstallFailed"
        end
        -- A model override may have removed previously disabled factory equipment.
        if definition.disabledState ~= nil and vehicle:hasBreakdown(definition.disabledState) then
            vehicle:removeBreakdown(definition.disabledState)
        end
    end
    if definition.repaintsVehicle == true
        and not resetVehiclePaintWear(vehicle) then
        return false, "additionalWorkNotApplicable"
    end
    return true
end

-- The repaint is priced from the vanilla repaint formula at the current paint
-- wear, scaled down by the work's price divisor. Vehicles without wearable
-- paint data cannot be repainted and yield no quote.
--- Dealer price of a full repaint (F3): nearly fixed like a real one, a
--- base plus a share of the new vehicle price, clamped and rounded; the
--- paint wear does not matter.
function M.getDealerRepaintPrice(definition, newPrice)
    local rule = definition ~= nil and definition.repaintPrice or nil
    if type(rule) ~= "table" then
        return nil
    end
    local price = (tonumber(rule.BASE) or 0)
        + math.max(tonumber(newPrice) or 0, 0) * (tonumber(rule.NEW_PRICE_RATIO) or 0)
    local minimum = tonumber(rule.MIN) or 0
    price = math.clamp(price, minimum, math.max(tonumber(rule.MAX) or price, minimum))
    local step = math.max(tonumber(rule.ROUND) or 1, 1)
    return math.floor(price / step + 0.5) * step
end

function M.getAdditionalWorkQuote(vehicle, targetId, workshopType)
    if vehicle == nil or M.getVehicleSpec(vehicle) == nil then
        return nil, "invalidVehicle"
    end
    local definition = M.getAdditionalWorkDefinition(targetId)
    if definition == nil then
        return nil, "additionalWorkNotFound"
    end

    local config = ADS_Config.MAINTENANCE
    local categories = ADS_Workshop.WORK_CATEGORIES
    local newPrice = ADS_Components.getConfiguredVehiclePrice ~= nil
        and ADS_Components.getConfiguredVehiclePrice(vehicle)
        or (vehicle.getPrice ~= nil and vehicle:getPrice() or 0)
    newPrice = math.max(tonumber(newPrice) or 0, 0)

    local ctx = ADS_Workshop.resolveContext(
        workshopType or M.getVehicleSpec(vehicle).workshopType,
        vehicle
    )
    if definition.replacesComponent ~= nil then
        -- Both directions start from the stock price. Only the reversible
        -- drive adds a part and labor premium.
        if ADS_Components.getComponentState(vehicle, definition.replacesComponent) == nil then
            return nil, "additionalWorkNotApplicable"
        end
        local quote = M.getComponentReplacementQuote(vehicle, definition.replacesComponent,
            AdvancedDamageSystem.PART_TYPES.OEM, ctx, {
                listPart = true,
                partMultiplier = definition.partPriceMultiplier,
                laborMultiplier = definition.laborMultiplier
            })
        local total = math.ceil(quote.price / 10) * 10
        return {
            price = total,
            duration = quote.duration,
            hours = quote.laborHours,
            materialPrice = 0,
            partPrice = quote.partPrice,
            laborPrice = total - quote.partPrice
        }
    end

    local workshopMultiplier = ADS_Workshop.getPriceMultiplier(ctx, categories.ADDITIONAL_WORK)
    local price
    if definition.repaintPrice ~= nil then
        if vehicle.getWearTotalAmount == nil then
            return nil, "additionalWorkNotApplicable"
        end
        -- The repaint share replaces the workshop price multiplier: the
        -- dealer paints at the full price, the own bodyworker cheaper (F3).
        price = M.getDealerRepaintPrice(definition, newPrice)
            * math.max(tonumber(ADS_Workshop.getValue(ctx, "repaintPriceMultiplier")) or 1, 0)
    else
        price = newPrice
            * math.max(tonumber(definition.priceRatio) or 0, 0)
            * workshopMultiplier
        price = math.ceil(price / 10) * 10
        local minPrice = math.max(tonumber(definition.minPrice) or 0, 0)
        local maxPrice = math.max(tonumber(definition.maxPrice) or price, minPrice)
        price = math.clamp(price, minPrice, maxPrice)
    end
    -- Limits balance the base service; the setting scales the resulting work
    -- price even on cheap or expensive vehicles.
    price = math.ceil(price * getWorkshopWorkPriceMultiplier() / 10) * 10

    local hours = math.max(tonumber(definition.baseHours) or 0, 0)
        * math.max(tonumber(config.GLOBAL_SERVICE_TIME_MULTIPLIER) or 1, 0)
    return {
        price = price,
        duration = math.max(
            hours * 3600000 * ADS_Workshop.getDurationMultiplier(ctx, categories.ADDITIONAL_WORK),
            1000
        ),
        hours = hours,
        materialPrice = 0,
        laborPrice = price
    }
end

-- Shared by the legacy getServicePrice() and the INSPECTION procedure quote,
-- so both paths bill the inspection the same way.
local function calculateInspectionServicePrice(vehicle, inspectionType, ctx)
    local config = ADS_Config.MAINTENANCE
    local spec = M.getVehicleSpec(vehicle)
    local key = ADS_Utils.getNameByValue(AdvancedDamageSystem.INSPECTION_TYPES, inspectionType)
        or "STANDARD"
    local price = vehicle:getPrice()
    local workshopMultiplier = ADS_Workshop.getPriceMultiplier(
        ctx,
        ADS_Workshop.WORK_CATEGORIES.INSPECTION
    )
    local vehicleClassMultiplier = vehicle.spec_AdvancedDamageSystemImplement ~= nil
        and math.max(tonumber(config.IMPLEMENT_INSPECTION_PRICE_MULTIPLIER) or 1, 0)
        or 1
    local rawInspectionPrice = ((config.INSPECTION_PRICE_MULTIPLIERS[key] or 1)
        * vehicleClassMultiplier
        * price
        * 0.001)
        / spec.maintainability
    local inspectionPrice = rawInspectionPrice >= 20
        and (math.ceil(rawInspectionPrice / 10) * 10)
        or math.ceil(math.max(rawInspectionPrice, 0))
    local limits = config.INSPECTION_PRICE_LIMITS ~= nil
        and config.INSPECTION_PRICE_LIMITS[key]
        or nil
    if limits ~= nil then
        local minPrice = limits.min or inspectionPrice
        inspectionPrice = math.clamp(
            inspectionPrice,
            minPrice,
            math.max((limits.max or inspectionPrice) * vehicleClassMultiplier, minPrice)
        )
    end
    -- Limits apply to the base price. Work price settings and a free own
    -- workshop still hold at those limits.
    return math.ceil(inspectionPrice * math.max(workshopMultiplier, 0)
        * getWorkshopWorkPriceMultiplier() - 0.0001)
end

function M.getServicePrice(vehicle, serviceType, optionOne, optionTwo, optionThree, workshopTypeOverride)
    local price = vehicle:getPrice()
    local spec = M.getVehicleSpec(vehicle)
    local ageFactor = math.min(math.max(math.log10(vehicle.age), 1), 2)
    local config = ADS_Config.MAINTENANCE

    serviceType = serviceType or spec.currentState
    if serviceType == AdvancedDamageSystem.STATUS.READY then
        return 0
    end

    local ctx = ADS_Workshop.resolveContext(workshopTypeOverride or spec.workshopType, vehicle)
    local workshopMultiplier = ADS_Workshop.getPriceMultiplier(ctx)

    if serviceType == AdvancedDamageSystem.STATUS.INSPECTION then
        return calculateInspectionServicePrice(vehicle, optionOne, ctx)
    end

    if serviceType == AdvancedDamageSystem.STATUS.MAINTENANCE then
        local partKey = ADS_Utils.getNameByValue(AdvancedDamageSystem.PART_TYPES, optionTwo)
            or "OEM"
        local basePrice = math.ceil(math.max(
            ((config.PARTS_PRICE_MULTIPLIERS[partKey] or 1)
                * workshopMultiplier
                * price
                * ageFactor
                * 0.01
                / 10)
                / spec.maintainability,
            2
        )) * 10
        return math.ceil(basePrice * getWorkshopWorkPriceMultiplier() - 0.0001)
    end

    return 0
end

local function getPartMultiplier(partType)
    local key = ADS_Utils.getNameByValue(AdvancedDamageSystem.PART_TYPES, partType)
    return ADS_Config.MAINTENANCE.PARTS_PRICE_MULTIPLIERS[key] or 1
end

local function getInspectionType(inspectionLevel)
    if inspectionLevel == M.INSPECTION_LEVELS.BREAKDOWNS then
        return AdvancedDamageSystem.INSPECTION_TYPES.VISUAL
    elseif inspectionLevel == M.INSPECTION_LEVELS.CONSUMABLES then
        return AdvancedDamageSystem.INSPECTION_TYPES.STANDARD
    elseif inspectionLevel == M.INSPECTION_LEVELS.COMPONENTS then
        return AdvancedDamageSystem.INSPECTION_TYPES.COMPLETE
    end
end

function M.calculateOrderTotals(vehicle, ctx, quotes, orderOptions)
    ctx = ADS_Workshop.resolveContext(ctx, vehicle)
    local proceduresPrice = 0
    local workHours = 0
    local materialTotal = 0
    for _, quote in ipairs(quotes or {}) do
        local procedure = quote.procedure or quote.descriptor or quote
        proceduresPrice = proceduresPrice + math.max(tonumber(quote.price) or 0, 0)
        workHours = workHours + math.max(
            tonumber(quote.workHours)
                or ((tonumber(quote.duration) or 0) / 3600000),
            0
        )
        if procedure.type ~= M.PROCEDURE_TYPES.LUBRICATE
            and procedure.type ~= M.PROCEDURE_TYPES.TIGHTEN_FASTENERS then
            materialTotal = materialTotal + math.max(
                tonumber(quote.materialPrice) or 0,
                0
            )
        end
    end
    local suppliesPrice = M.calculateShopSupplies(materialTotal, ctx)
    local order = {
        quotes = quotes or {},
        options = normalizeOrderOptions(orderOptions),
        isStarted = type(orderOptions) == "table" and orderOptions.isStarted == true,
        followUpPlanned = type(orderOptions) == "table"
            and orderOptions.followUpPlanned == true
    }
    -- Stored order options are an array. Callers that need to provide the
    -- lifecycle flag pass a shallow wrapper with ids/isStarted.
    if type(orderOptions) == "table" and orderOptions.ids ~= nil then
        order.options = normalizeOrderOptions(orderOptions.ids)
    end
    -- Once an order has started, its charged whole-order lines are financial
    -- history. Reuse the persisted snapshot so later context changes or
    -- follow-up work cannot silently alter the paid invoice or its refund.
    local persistedOrderLines = type(orderOptions) == "table"
        and orderOptions.orderLines or nil
    local orderLines = order.isStarted and persistedOrderLines ~= nil
        and persistedOrderLines
        or (ADS_Workshop.collectOrderChargeLines ~= nil
            and ADS_Workshop.collectOrderChargeLines(ctx, vehicle, order) or {})
    local orderChargeTotal = 0
    for _, line in ipairs(orderLines) do
        orderChargeTotal = orderChargeTotal + (tonumber(line.amount) or 0)
    end
    -- A started order already waits through its hold; only a new order
    -- forecasts its start delay.
    local startDelayHours, startDelayLabel = 0, nil
    if not order.isStarted and ADS_Workshop.collectStartDelay ~= nil then
        startDelayHours, startDelayLabel = ADS_Workshop.collectStartDelay(ctx, vehicle, order)
    end
    return {
        startDelayHours = startDelayHours,
        startDelayLabel = startDelayLabel,
        proceduresPrice = proceduresPrice,
        suppliesPrice = suppliesPrice,
        orderLines = orderLines,
        totalPrice = math.max(proceduresPrice + suppliesPrice + orderChargeTotal, 0),
        workHours = workHours,
        materialPrice = materialTotal
    }
end

local function updateWorkOrderTotals(vehicle, workOrder, ctx)
    if workOrder == nil then
        return
    end
    local quotes = {}
    for _, procedures in ipairs({workOrder.procedures, workOrder.completedProcedures}) do
        for _, procedure in ipairs(procedures or {}) do
            quotes[#quotes + 1] = procedure
        end
    end
    local totals = M.calculateOrderTotals(
        vehicle,
        ctx or workOrder.workshopType,
        quotes,
        {
            ids = workOrder.options,
            isStarted = workOrder.status ~= M.WORK_ORDER_STATUS.DRAFT,
            orderLines = workOrder.orderLines
        }
    )
    workOrder.suppliesPrice = totals.suppliesPrice
    workOrder.orderLines = totals.orderLines
    workOrder.totalPrice = totals.totalPrice
    workOrder.totalDuration = totals.workHours * 3600000
    return totals
end

local function normalizeProcedureDescriptor(descriptor)
    descriptor = type(descriptor) == "table" and descriptor or {}
    return {
        type = descriptor.type,
        targetId = descriptor.targetId ~= nil and tostring(descriptor.targetId) or "",
        breakdownId = descriptor.breakdownId ~= nil and tostring(descriptor.breakdownId) or "",
        partType = descriptor.partType,
        consumableQuality = descriptor.consumableQuality,
        inspectionLevel = math.floor(tonumber(descriptor.inspectionLevel) or 0),
        partBoxId = descriptor.partBoxId ~= nil and descriptor.partBoxId ~= "" and tostring(descriptor.partBoxId) or nil,
        attachmentId = type(descriptor.attachmentId) == "string" and descriptor.attachmentId ~= ""
            and descriptor.attachmentId or nil
    }
end

local function hasDuplicateProcedure(workOrder, procedure)
    for _, existing in ipairs(workOrder.procedures or {}) do
        if existing.type == procedure.type
            and existing.targetId == procedure.targetId
            and existing.attachmentId == procedure.attachmentId
            and existing.breakdownId == procedure.breakdownId
            and existing.inspectionLevel == procedure.inspectionLevel then
            return true
        end
    end
    return false
end

-- A component takes one kind of work per order: a replacement or a quick
-- fix excludes every other work on the same component.
local function isExclusiveComponentWork(procedureType)
    return procedureType == M.PROCEDURE_TYPES.REPLACE_COMPONENT
        or procedureType == M.PROCEDURE_TYPES.DISMANTLE_COMPONENT
        or procedureType == M.PROCEDURE_TYPES.INSTALL_COMPONENT
        or procedureType == M.PROCEDURE_TYPES.QUICK_FIX_COMPONENT
end

-- A tuning order may replace the same drive listed in the repair tab.
local function getComponentWorkTarget(procedure)
    if procedure.type == M.PROCEDURE_TYPES.ADDITIONAL_WORK then
        local work = M.getAdditionalWorkDefinition(procedure.targetId)
        return work ~= nil and work.replacesComponent or nil, true
    elseif procedure.type == M.PROCEDURE_TYPES.REPAIR_COMPONENT then
        return procedure.targetId, false
    elseif isExclusiveComponentWork(procedure.type) then
        return procedure.targetId, true
    end
end

local function hasComponentReplacementConflict(workOrder, procedure)
    local component, exclusive = getComponentWorkTarget(procedure)
    if component == nil then return false end
    for _, existing in ipairs(workOrder.procedures or {}) do
        local other, otherExclusive = getComponentWorkTarget(existing)
        if other == component and existing.attachmentId == procedure.attachmentId
            and (exclusive or otherExclusive) then
            return true
        end
    end
    return false
end

local function hasFluidProcedureConflict(workOrder, procedure)
    if procedure.type ~= M.PROCEDURE_TYPES.TOP_UP_FLUID
        and procedure.type ~= M.PROCEDURE_TYPES.REPLACE_FLUID
        and procedure.type ~= M.PROCEDURE_TYPES.LUBRICATE then
        return false
    end
    for _, existing in ipairs(workOrder.procedures or {}) do
        if existing.targetId == procedure.targetId
            and existing.attachmentId == procedure.attachmentId
            and (existing.type == M.PROCEDURE_TYPES.TOP_UP_FLUID
                or existing.type == M.PROCEDURE_TYPES.REPLACE_FLUID
                or existing.type == M.PROCEDURE_TYPES.LUBRICATE) then
            return true
        end
    end
    return false
end

-- Firmware and tuning alternatives are single-choice, so an order keeps at
-- most one work of an exclusive group.
local function hasAdditionalWorkGroupConflict(workOrder, procedure)
    if procedure.type ~= M.PROCEDURE_TYPES.ADDITIONAL_WORK then
        return false
    end
    local definition = M.getAdditionalWorkDefinition(procedure.targetId)
    local exclusiveGroup = definition ~= nil and definition.exclusiveGroup or nil
    if exclusiveGroup == nil then
        return false
    end
    for _, existing in ipairs(workOrder.procedures or {}) do
        if existing.type == M.PROCEDURE_TYPES.ADDITIONAL_WORK then
            local existingDefinition = M.getAdditionalWorkDefinition(existing.targetId)
            if existingDefinition ~= nil
                and existingDefinition.exclusiveGroup == exclusiveGroup then
                return true
            end
        end
    end
    return false
end

-- The worst active breakdown of a component drives both the repair quote
-- and the terminal repair gate, so both resolve it through one scan.
local function getMaxComponentBreakdownProgress(vehicle, componentId)
    local progress = 0.0
    for _, breakdown in pairs(vehicle:getActiveBreakdowns() or {}) do
        if type(breakdown) == "table" and breakdown.componentId == componentId then
            progress = math.max(
                progress,
                AdvancedDamageSystem.sanitizeNumber(breakdown.breakdownProgress, 0.0, 0.0, 1.0)
            )
        end
    end
    return progress
end

-- A breakdown that reached 100% progress is terminal: its component can no
-- longer be repaired and needs a full replacement instead.
function M.hasTerminalComponentBreakdown(vehicle, componentId)
    return getMaxComponentBreakdownProgress(vehicle, componentId) >= 1.0
end

-- Accumulated load can justify repair once revealed to the player. The full
-- diagnostics must have measured the stress and the workshop must show the
-- finding as a recommendation. A basic inspection never measures component
-- load, so it neither shows such a recommendation nor unlocks the repair.
function M.hasRevealedStressFinding(vehicle, componentId, report)
    report = report or M.getConfirmedData(vehicle)
    local items = report ~= nil and report.items or nil
    local record = items ~= nil and items.components ~= nil
        and items.components[componentId] or nil
    if record == nil or not M.isConfirmedFieldExact(record, "stress") then
        return false
    end
    local statusId, trigger = M.getConfirmedComponentStatus(report, componentId)
    if trigger ~= M.STATUS_TRIGGERS.STRESS then
        return false
    end
    return M.getComponentRecommendation(statusId) ~= nil
end

-- A completed diagnosis promotes the actual failure to visible. A stale
-- report for an earlier failure on the same component cannot do that.
function M.isConfirmedComponentFault(breakdownId, breakdown, componentId)
    return type(breakdown) == "table" and breakdown.componentId == componentId
        and breakdown.isVisible == true and (ADS_VehiclePerformance == nil
            or ADS_VehiclePerformance.isComponentBreakdown == nil
            or ADS_VehiclePerformance.isComponentBreakdown(breakdownId))
end

-- The second result includes hidden damage for valuation. Lease return
-- charges a failed component once, never as a separate preventive repair.
function M.hasConfirmedComponentFault(vehicle, componentId)
    if vehicle == nil or vehicle.getActiveBreakdowns == nil then return false, false end
    local active = false
    for id, breakdown in pairs(vehicle:getActiveBreakdowns() or {}) do
        if type(breakdown) == "table" and breakdown.componentId == componentId then
            active = true
            if M.isConfirmedComponentFault(id, breakdown, componentId) then return true, true end
        end
    end
    return false, active
end

function M.hasComponentRepairTarget(vehicle, componentId, report)
    -- A preventive charge for the current lease is an independent reason
    -- to service the part before return. It never authorizes a quick fix.
    local confirmed, active = M.hasConfirmedComponentFault(vehicle, componentId)
    return confirmed
        or M.hasRevealedStressFinding(vehicle, componentId, report)
        or (not active and ADS_Leasing ~= nil
            and ADS_Leasing.getComponentMaintenanceAssessment(vehicle, componentId).requiresRepair)
end

-- Early-response pricing: a component repair is cheaper the earlier the
-- player reacts to a breakdown and more expensive once it is terminal. The
-- multiplier follows the maximum breakdown progress of the component's
-- active breakdowns (a failure without a progress counts as fresh) and is
-- piecewise linear through (0, 1-DISCOUNT_AT_ZERO), (NEUTRAL_PROGRESS, 1)
-- and (1, 1+SURCHARGE_AT_FULL), clamped to the configured multiplier range.
-- It prices REPAIR_COMPONENT only: a replacement always costs the base
-- price. Both the workshop dialog quote and the billed procedure price must
-- resolve the multiplier through this single helper.
function M.getComponentDamageScopeMultiplier(vehicle, componentId, breakdownProgress)
    local config = ADS_Config.MAINTENANCE.EARLY_RESPONSE or {}
    local discount = AdvancedDamageSystem.sanitizeNumber(config.DISCOUNT_AT_ZERO, 0.2, 0, 1)
    local surcharge = AdvancedDamageSystem.sanitizeNumber(config.SURCHARGE_AT_FULL, 0.2, 0, 1)
    local neutral = AdvancedDamageSystem.sanitizeNumber(config.NEUTRAL_PROGRESS, 0.5, 0, 1)

    local progress = breakdownProgress ~= nil
        and AdvancedDamageSystem.sanitizeNumber(breakdownProgress, 0, 0, 1)
        or getMaxComponentBreakdownProgress(vehicle, componentId)

    local multiplier = 1.0
    if progress <= neutral then
        if neutral > 0 then
            multiplier = 1.0 - discount * (neutral - progress) / neutral
        end
    elseif neutral < 1 then
        multiplier = 1.0 + surcharge * (progress - neutral) / (1 - neutral)
    end
    return math.clamp(
        multiplier,
        AdvancedDamageSystem.sanitizeNumber(config.MIN_MULTIPLIER, 1.0 - discount),
        AdvancedDamageSystem.sanitizeNumber(config.MAX_MULTIPLIER, 1.0 + surcharge)
    )
end

-- The single entry point for procedure quotes. This compatibility wrapper
-- keeps the historical return shape; new code should read ADS_Maintenance
-- .quoteProcedure, which also prices blocked positions.
function M.validateWorkOrderProcedure(vehicle, procedure, workshopType)
    if vehicle == nil or M.getVehicleSpec(vehicle) == nil then
        return false, "invalidVehicle"
    end

    local quote = M.quoteProcedure(vehicle, procedure, workshopType)
    if not quote.allowed then
        return false, quote.reason
    end
    return true, quote.procedure, quote.price, quote.duration, quote.materialPrice, quote.laborPrice
end

-- ==========================================================
--                   INSPECTION FOLLOW-UP
-- ==========================================================

-- The automatic follow-up work selected in the inspection setup dialog is
-- materialized from the results of the finished inspection: component and
-- consumable findings use the same classification rules as the workshop
-- recommendation tables, and the maintenance scope expands a configured
-- service package. Every candidate is quoted through
-- validateWorkOrderProcedure, so the planner is safe to run on clients for
-- the dialog estimate and on the server for the actual work order.

-- Consumable work implied by a finding or by a service package action id.
-- Lubrication points only ever lubricate; fluids replace or top up; the
-- remaining replaceable keys (filters, battery) replace.
local function getConsumableProcedureType(consumableId, operation)
    if ADS_Consumables == nil or consumableId == nil then
        return nil
    end
    if operation == "topUp" then
        if ADS_Consumables.FLUID_KEYS[consumableId] == true
            and ADS_Consumables.LUBRICATION_KEYS[consumableId] ~= true then
            return M.PROCEDURE_TYPES.TOP_UP_FLUID
        end
        return nil
    elseif ADS_Consumables.LUBRICATION_KEYS[consumableId] == true then
        return M.PROCEDURE_TYPES.LUBRICATE
    elseif ADS_Consumables.FASTENERS_KEYS ~= nil
        and ADS_Consumables.FASTENERS_KEYS[consumableId] == true then
        return M.PROCEDURE_TYPES.TIGHTEN_FASTENERS
    elseif ADS_Consumables.FLUID_KEYS[consumableId] == true then
        return M.PROCEDURE_TYPES.REPLACE_FLUID
    elseif ADS_Consumables.REPLACEABLE_KEYS[consumableId] == true then
        return M.PROCEDURE_TYPES.REPLACE_CONSUMABLE
    end
    return nil
end

local PACKAGE_ACTION_OPERATIONS = {
    replace = "replace",
    top_up = "topUp",
    lubricate = "lubricate"
}

local function getServicePackageList()
    return ADS_Config ~= nil and ADS_Config.MAINTENANCE ~= nil
        and ADS_Config.MAINTENANCE.WORKSHOP ~= nil
        and ADS_Config.MAINTENANCE.WORKSHOP.SERVICE_PACKAGES or {}
end

--- Workshop service packages currently apply only to motorized vehicles;
--- implements handle their maintenance lines explicitly on the work list.
function M.supportsServicePackages(vehicle)
    return vehicle ~= nil
        and vehicle.spec_AdvancedDamageSystem ~= nil
        and vehicle.spec_AdvancedDamageSystemImplement == nil
end

--- Planned replacement cadence in real operating hours, independent of the
--- vehicle's editable reminder. The earliest package replacing the item wins.
--- Greased points are asked for with the operation "lubricate".
function M.getRecommendedConsumableReplacementIntervalHours(consumableId, operation)
    if type(consumableId) ~= "string" or consumableId == "" then
        return nil
    end
    local replacementId = "consumable_" .. consumableId .. "_" .. (operation or "replace")
    local minimumMultiplier = nil
    for _, definition in ipairs(getServicePackageList()) do
        local multiplier = tonumber(definition.intervalMultiplier) or 1
        if multiplier > 0 and multiplier < math.huge then
            for _, actionId in ipairs(definition.actionIds or {}) do
                if actionId == replacementId then
                    minimumMultiplier = math.min(minimumMultiplier or multiplier, multiplier)
                    break
                end
            end
        end
    end
    if minimumMultiplier == nil then
        return nil
    end
    local interval = ADS_Config.getConsumablesWearIntervalHours() * minimumMultiplier
    return interval > 0 and interval < math.huge and interval or nil
end

--- Expands a configured workshop service package into work order descriptors.
function M.getServicePackageDescriptors(packageId, consumableQuality)
    local definition = nil
    for _, candidate in ipairs(getServicePackageList()) do
        if candidate.id == packageId then
            definition = candidate
            break
        end
    end

    local descriptors = {}
    for _, actionId in ipairs(definition ~= nil and definition.actionIds or {}) do
        local consumableId, operation = string.match(
            tostring(actionId),
            "^consumable_(%w+)_(%w+)$"
        )
        local procedureType = getConsumableProcedureType(
            consumableId,
            PACKAGE_ACTION_OPERATIONS[operation or ""]
        )
        if procedureType ~= nil then
            descriptors[#descriptors + 1] = {
                type = procedureType,
                targetId = consumableId,
                consumableQuality = consumableQuality
            }
        end
    end
    return descriptors
end

-- The follow-up work for a component follows its workshop status: an active
-- fault is repaired, a depleted or high-stress component is replaced, and a
-- component that only needs monitoring gets no work at all.
local FOLLOW_UP_COMPONENT_PROCEDURES = {
    [M.COMPONENT_STATUS.FAULT] = M.PROCEDURE_TYPES.REPAIR_COMPONENT,
    [M.COMPONENT_STATUS.REPLACEMENT] = M.PROCEDURE_TYPES.REPLACE_COMPONENT,
    [M.COMPONENT_STATUS.PREVENTIVE_REPAIR] = M.PROCEDURE_TYPES.REPLACE_COMPONENT,
    [M.COMPONENT_STATUS.DISMOUNTED] = M.PROCEDURE_TYPES.REPLACE_COMPONENT
}

local function getConsumableFollowUpDescriptor(vehicle, consumableId, state,
    recommendation, statusKind)
    if recommendation == "critical" then
        local operation = statusKind == "topUp" and "topUp"
            or statusKind == "lubricate" and "lubricate"
            or statusKind == "tighten" and "tighten"
            or "replace"
        local procedureType = getConsumableProcedureType(consumableId, operation)
        if procedureType == nil then
            return nil
        end
        return {type = procedureType, targetId = consumableId}
    elseif recommendation == "recommended" then
        local kind = ADS_Consumables.getConsumableKind(consumableId)
        if kind == "fluid" then
            -- Degraded quality needs a replacement; a healthy but low fluid
            -- is only topped up. A coarse reading has no number: a fluid whose
            -- level is fine was flagged for its quality.
            local _, nearMinLevel = ADS_Config.getDipstickLevelThresholds(consumableId)
            local isLevelLow = state.level == "ads_inspection_status_near_minimum"
                or (tonumber(state.level) or 1) < nearMinLevel
            if (tonumber(state.quality) or 1) < 0.65 or not isLevelLow then
                return {type = M.PROCEDURE_TYPES.REPLACE_FLUID, targetId = consumableId}
            elseif ADS_Consumables.canTopUpFluid(vehicle, consumableId) then
                return {type = M.PROCEDURE_TYPES.TOP_UP_FLUID, targetId = consumableId}
            end
        elseif kind == "lubrication" then
            if (tonumber(state.level) or 1) < 1 then
                return {type = M.PROCEDURE_TYPES.LUBRICATE, targetId = consumableId}
            end
        elseif kind == "fasteners" then
            if (tonumber(state.level) or 1) < 1 then
                return {type = M.PROCEDURE_TYPES.TIGHTEN_FASTENERS, targetId = consumableId}
            end
        else
            return {type = M.PROCEDURE_TYPES.REPLACE_CONSUMABLE, targetId = consumableId}
        end
    end
    return nil
end

local function appendFollowUpQuote(quotes, vehicle, workshopType, descriptor, orderOptions)
    if descriptor == nil or descriptor.type == nil then
        return
    end

    local pending = {}
    for _, quote in ipairs(quotes) do
        pending[#pending + 1] = quote.descriptor
    end
    local procedureQuote = M.quoteProcedure(vehicle, descriptor, workshopType, {
        orderOptions = normalizeOrderOptions(orderOptions)
    })
    if not procedureQuote.allowed then
        return
    end
    local procedure = procedureQuote.procedure

    local workOrder = {procedures = pending}
    if hasDuplicateProcedure(workOrder, procedure)
        or hasComponentReplacementConflict(workOrder, procedure)
        or hasAdditionalWorkGroupConflict(workOrder, procedure) then
        return
    end
    if hasFluidProcedureConflict(workOrder, procedure) then
        -- A replacement supersedes a top-up of the same fluid, which happens
        -- when a finding asks for a top-up and the service package replaces
        -- the fluid anyway.
        if procedure.type ~= M.PROCEDURE_TYPES.REPLACE_FLUID then
            return
        end
        for index, quote in ipairs(quotes) do
            if quote.descriptor.targetId == procedure.targetId
                and quote.descriptor.type == M.PROCEDURE_TYPES.TOP_UP_FLUID then
                quotes[index] = {
                    descriptor = procedure,
                    price = procedureQuote.price,
                    duration = procedureQuote.duration,
                    workHours = procedureQuote.workHours,
                    materialPrice = procedureQuote.materialPrice or 0,
                    laborPrice = procedureQuote.laborPrice or 0,
                    lines = procedureQuote.lines
                }
                return
            end
        end
        return
    end

    quotes[#quotes + 1] = {
        descriptor = procedure,
        price = procedureQuote.price,
        duration = procedureQuote.duration,
        workHours = procedureQuote.workHours,
        materialPrice = procedureQuote.materialPrice or 0,
        laborPrice = procedureQuote.laborPrice or 0,
        lines = procedureQuote.lines
    }
end

local function hasQuoteForTarget(quotes, targetId, attachmentId)
    for _, quote in ipairs(quotes) do
        if quote.descriptor.targetId == targetId and quote.descriptor.attachmentId == attachmentId then
            return true
        end
    end
    return false
end

-- An active fault is repaired while the component can still be repaired. A
-- component below the repair floor falls back to replacement, because that is
-- the only work that removes the fault.
local function appendComponentFollowUpQuote(quotes, vehicle, workshopType,
    componentId, statusId, orderOptions, attachmentId)
    local procedureType = FOLLOW_UP_COMPONENT_PROCEDURES[statusId]
    if procedureType == nil then
        return
    end
    appendFollowUpQuote(quotes, vehicle, workshopType, {
        type = procedureType,
        targetId = componentId,
        attachmentId = attachmentId
    }, orderOptions)
    if procedureType == M.PROCEDURE_TYPES.REPAIR_COMPONENT
        and not hasQuoteForTarget(quotes, componentId, attachmentId) then
        appendFollowUpQuote(quotes, vehicle, workshopType, {
            type = M.PROCEDURE_TYPES.REPLACE_COMPONENT,
            targetId = componentId,
            attachmentId = attachmentId
        }, orderOptions)
    end
end

local function normalizeFollowUpOption(value, maximum)
    return math.floor(AdvancedDamageSystem.sanitizeNumber(value, 0, 0, maximum))
end

--- Builds the quoted follow-up work for the results of a finished inspection.
--- repairOption selects the workshop recommendation scope (critical work only
--- or every recommendation), maintenanceOption expands the service package at
--- that index of ADS_Config WORKSHOP.SERVICE_PACKAGES. Invalid candidates are
--- silently dropped, because the inspection result is only known at runtime.
function M.getInspectionFollowUpQuotes(vehicle, repairOption, maintenanceOption,
    workshopType, inspectionLevel, orderOptions, inspectedAttachmentId)
    local quotes = {}
    if vehicle == nil or M.getVehicleSpec(vehicle) == nil then
        return quotes
    end

    repairOption = normalizeFollowUpOption(repairOption, M.FOLLOW_UP.REPAIR.MAX)
    maintenanceOption = normalizeFollowUpOption(maintenanceOption, M.FOLLOW_UP.MAINTENANCE.MAX)
    inspectionLevel = math.floor(tonumber(inspectionLevel) or 0)
    if repairOption <= M.FOLLOW_UP.REPAIR.NONE
        and maintenanceOption <= M.FOLLOW_UP.MAINTENANCE.NONE then
        return quotes
    end
    local includeRecommended = repairOption == M.FOLLOW_UP.REPAIR.ALL

    if repairOption > M.FOLLOW_UP.REPAIR.NONE
        and ADS_Components ~= nil and ADS_Consumables ~= nil then
        local loader = inspectedAttachmentId ~= nil and M.getWorkshopAttachment(vehicle, inspectedAttachmentId) or nil
        for _, target in ipairs({vehicle, loader}) do
            local attachmentId = target ~= vehicle and inspectedAttachmentId or nil
            for _, definition in ipairs(ADS_Components.getApplicableComponents(target)) do
                local state = ADS_Components.getComponentState(target, definition.id)
                if state ~= nil then
                    local statusId
                    if state.installed == false then
                        statusId = M.COMPONENT_STATUS.DISMOUNTED
                    else
                        local resource = math.clamp(tonumber(state.resource) or 1, 0, 1)
                        statusId = M.getComponentStatusId(
                            inspectionLevel,
                            true,
                            M.hasConfirmedComponentFault(target, definition.id),
                            resource,
                            ADS_Components.getComponentStressRatio(state)
                        )
                    end
                    local recommendation = M.getComponentRecommendation(statusId)
                    if recommendation ~= nil
                        and (recommendation == "critical" or includeRecommended) then
                        appendComponentFollowUpQuote(
                            quotes,
                            vehicle,
                            workshopType,
                            definition.id,
                            statusId,
                            orderOptions,
                            attachmentId
                        )
                    end
                end
            end
        end

        local header = inspectedAttachmentId ~= nil and M.getWorkshopHeader(vehicle, inspectedAttachmentId) or nil
        for _, target in ipairs({vehicle, header}) do
            local attachmentId = target ~= vehicle and inspectedAttachmentId or nil
            local consumableIds = {}
            for consumableId in pairs(M.getVehicleSpec(target).consumables or {}) do
                consumableIds[#consumableIds + 1] = consumableId
            end
            table.sort(consumableIds)
            for _, consumableId in ipairs(consumableIds) do
                local state = ADS_Consumables.getConsumableState(target, consumableId)
                if state ~= nil
                    and ADS_Consumables.isConsumableApplicable(target, consumableId) then
                    local recommendation, statusKind
                    if state.installed == false then
                        recommendation, statusKind = "critical", "dismantled"
                    else
                        recommendation, statusKind = M.getConsumableRecommendation(
                            state,
                            ADS_Consumables.getConsumableKind(consumableId),
                            consumableId
                        )
                    end
                    if recommendation ~= nil
                        and (recommendation == "critical" or includeRecommended) then
                        local descriptor = getConsumableFollowUpDescriptor(
                            target, consumableId, state, recommendation, statusKind)
                        if descriptor ~= nil then
                            descriptor.attachmentId = attachmentId
                            appendFollowUpQuote(quotes, vehicle, workshopType, descriptor, orderOptions)
                        end
                    end
                end
            end
        end
    end

    if maintenanceOption > M.FOLLOW_UP.MAINTENANCE.NONE
        and M.supportsServicePackages(vehicle) then
        local packageDefinition = getServicePackageList()[maintenanceOption]
        if packageDefinition ~= nil then
            for _, descriptor in ipairs(M.getServicePackageDescriptors(
                packageDefinition.id)) do
                appendFollowUpQuote(
                    quotes,
                    vehicle,
                    workshopType,
                    descriptor,
                    orderOptions
                )
            end
        end
    end

    return quotes
end

-- ----------------------------------------------------------
--                         SERVICE PLAN
-- ----------------------------------------------------------

--- Urgency of a service plan entry, the higher the sooner.
M.PLAN_URGENCY = {SOON = 1, ATTENTION = 2, NOW = 3}
M.PLAN_KINDS = {
    COMPONENT = "component",
    CONSUMABLE = "consumable",
    SERVICE = "service",
    INSPECTION = "inspection",
    WARRANTY = "warranty"
}

-- Dealer quote of one planned work and the work itself. A repair the part no longer allows falls
-- back to its replacement, as in the inspection follow-up.
function M.quotePlanProcedure(vehicle, descriptor)
    local dealer = AdvancedDamageSystem.WORKSHOP.DEALER
    local quote = M.quoteProcedure(vehicle, descriptor, dealer)
    if descriptor.type == M.PROCEDURE_TYPES.REPAIR_COMPONENT
        and not quote.allowed and not quote.blockedByWorkshop then
        descriptor = {type = M.PROCEDURE_TYPES.REPLACE_COMPONENT, targetId = descriptor.targetId}
        quote = M.quoteProcedure(vehicle, descriptor, dealer)
    end
    return quote, descriptor
end

-- Price of a quote for a plan or a weak spot and whether the warranty pays it.
-- The warranty also settles a fault nobody has found yet: a free work would give
-- it away, so such a part keeps the price without the warranty.
local function getPlanPrice(vehicle, quote, descriptor)
    local price = quote.price
    if price == nil or ADS_Warranty == nil or not ADS_Warranty.isQuoteCovered(quote) then return price, false end
    if M.hasConfirmedComponentFault(vehicle, descriptor.targetId)
        or ADS_Warranty.isDefectRevealed(vehicle, descriptor.targetId) then
        return price, true
    end
    for _, line in ipairs(quote.lines) do
        if line.id == ADS_Warranty.PRICE_LINE_ID then price = price - (tonumber(line.amount) or 0) end
    end
    return price, false
end

-- What the part, or the filter, fluid or grease of a planned work costs on its own.
local function getPlanSuppliesPrice(quote, descriptor)
    local price = tonumber(quote.partPrice) or 0
    if descriptor.type ~= M.PROCEDURE_TYPES.REPLACE_COMPONENT then
        price = price + (tonumber(quote.materialPrice) or 0)
    end
    return price
end

--- Operating hours until a consumable reaches its service limit, negative when
--- it is past it. Counts from the last exact reading, otherwise from the
--- replacement counter that every report shows. Nil without a planned interval.
--- The second result is the most a consumable flagged by an inspection has left.
function M.getConsumableServiceHours(vehicle, consumableId, record, currentHours)
    local kind = ADS_Consumables.getConsumableKind(consumableId)
    local life = M.getRecommendedConsumableReplacementIntervalHours(consumableId,
        kind == "lubrication" and "lubricate" or nil)
    if life == nil then return nil end
    local config = ADS_Config.MAINTENANCE
    local limit = tonumber(config.CONSUMABLE_STATUS_CRITICAL_CONDITION) or 0.50
    local normal = tonumber(config.CONSUMABLE_STATUS_NORMAL_CONDITION) or 0.65
    local flaggedHours = life * (normal - limit) / (1 - limit)
    local field = kind == "fluid" and "quality" or kind == "filter" and "clogging" or "level"
    local reading = record ~= nil and tonumber(record.fields[field]) or nil
    local source = record ~= nil and record.sources[field] or nil
    if reading ~= nil and source ~= nil and source.operatingHours ~= nil and M.isConfirmedSourceExact(source) then
        local condition = kind == "filter" and 1 - reading or reading
        return life * (condition - limit) / (1 - limit) - (currentHours - source.operatingHours), flaggedHours
    end
    local state = M.getVehicleSpec(vehicle).consumables[consumableId]
    local replacementHours = type(state) == "table" and tonumber(state.lastReplacementOperatingHours) or nil
    return replacementHours ~= nil and life - (currentHours - replacementHours) or nil, flaggedHours
end

--- Groups the consumable works and the regular service into workshop visits. A
--- visit starts with the first work that is needed and takes along everything
--- due within VISIT_WINDOW_FRACTION of the service interval after it. Each
--- visit: urgency, items (descriptor, statusKind), serviceUrgency/serviceHours
--- when the service counter asks for it.
function M.getServiceVisits(vehicle, report)
    local config, urgency = ADS_Config.MAINTENANCE, M.PLAN_URGENCY
    local interval = M.getServiceInterval(vehicle)
    local items, byId = {}, {}

    local function addItem(consumableId)
        local isLubrication = ADS_Consumables.getConsumableKind(consumableId) == "lubrication"
        local procedureType = getConsumableProcedureType(consumableId, isLubrication and "lubricate" or "replace")
        local item = {id = consumableId, renewal = procedureType ~= nil
            and {type = procedureType, targetId = consumableId} or nil}
        items[#items + 1] = item
        byId[consumableId] = item
        return item
    end

    for consumableId, state in pairs(M.getVehicleSpec(vehicle).consumables or {}) do
        if ADS_Consumables.isConsumableApplicable(vehicle, consumableId) then
            local record = report.items.consumables[consumableId]
            local fields = record ~= nil and record.fields or nil
            local recommendation, statusKind = M.getConsumableRecommendation(
                fields, ADS_Consumables.getConsumableKind(consumableId), consumableId)
            local isDismantled = type(state) == "table" and state.installed == false
            if isDismantled then
                recommendation, statusKind = "critical", "dismantled"
            end
            local descriptor = recommendation ~= nil and getConsumableFollowUpDescriptor(
                vehicle, consumableId, fields or {}, recommendation, statusKind) or nil
            local item = addItem(consumableId)
            local flaggedHours
            item.renewalHours, flaggedHours = M.getConsumableServiceHours(
                vehicle, consumableId, record, report.currentOperatingHours)
            item.hours = item.renewalHours
            if descriptor ~= nil then
                item.descriptor, item.statusKind = descriptor, statusKind
                item.urgency = isDismantled and urgency.NOW
                    or recommendation == "critical" and urgency.ATTENTION or urgency.SOON
                local isDue = recommendation == "critical" or descriptor.type == M.PROCEDURE_TYPES.TOP_UP_FLUID
                item.hours = isDue and 0 or math.max(math.min(item.renewalHours or 0, flaggedHours or 0), 0)
            end
        end
    end

    if M.supportsServicePackages(vehicle) then
        local elapsed = M.getServiceIntervalElapsedHours(vehicle)
        if interval > 0 and elapsed / interval >= config.SERVICE_INTERVAL_WARNING_FRACTION then
            local serviceHours = interval - elapsed
            local service = {id = "", urgency = elapsed > interval and urgency.NOW or urgency.SOON,
                hours = math.max(serviceHours, 0), serviceHours = serviceHours}
            items[#items + 1] = service
            -- The first package is the regular one: its works belong to this visit.
            local package = getServicePackageList()[1]
            for _, descriptor in ipairs(M.getServicePackageDescriptors(package ~= nil and package.id)) do
                if ADS_Consumables.isConsumableApplicable(vehicle, descriptor.targetId) then
                    local item = byId[descriptor.targetId] or addItem(descriptor.targetId)
                    item.descriptor = item.descriptor or descriptor
                    item.hours = math.min(item.hours or service.hours, service.hours)
                end
            end
        end
    end

    table.sort(items, function(a, b)
        local hoursA, hoursB = a.hours or math.huge, b.hours or math.huge
        if hoursA ~= hoursB then return hoursA < hoursB end
        return a.id < b.id
    end)

    local visits = {}
    local window = interval * config.SERVICE_PLAN.VISIT_WINDOW_FRACTION
    while true do
        local first = nil
        for _, item in ipairs(items) do
            if item.urgency ~= nil and not item.isPlanned then
                first = item
                break
            end
        end
        if first == nil then return visits end
        local visit = {urgency = 0, items = {}}
        local lastHours = first.hours + window
        for _, item in ipairs(items) do
            if not item.isPlanned and item.hours ~= nil and item.hours <= lastHours then
                item.isPlanned = true
                visit.urgency = math.max(visit.urgency, item.urgency or 0)
                if item.serviceHours ~= nil then
                    visit.serviceUrgency, visit.serviceHours = item.urgency, item.serviceHours
                else
                    -- A fluid that is low now and worn out soon is changed at once.
                    local isTopUp = item.descriptor ~= nil
                        and item.descriptor.type == M.PROCEDURE_TYPES.TOP_UP_FLUID
                    if item.descriptor == nil or isTopUp and item.renewalHours ~= nil
                        and item.renewalHours <= lastHours then
                        item.descriptor = item.renewal or item.descriptor
                    end
                    if item.descriptor ~= nil then visit.items[#visit.items + 1] = item end
                end
            end
        end
        visits[#visits + 1] = visit
    end
end

--- Works a vehicle needs, from confirmed data only: known faults, worn parts
--- by the workshop recommendations, consumables and the regular service grouped
--- into visits (getServiceVisits), the age of the last inspection and the end
--- of the factory warranty. An unconfirmed problem never appears here. Prices
--- are dealer estimates.
--- Most urgent first. Each entry: kind, urgency, and by kind targetId,
--- procedure, statusId/statusKind, price, isCovered (paid by the warranty),
--- workHours, suppliesPrice, hours, months; a visit has works with the same fields instead of one procedure.
function M.getServicePlan(vehicle, report)
    local plan = {}
    local spec = M.getVehicleSpec(vehicle)
    if spec == nil then return plan end
    report = report or M.getConfirmedData(vehicle)
    local urgency, kinds = M.PLAN_URGENCY, M.PLAN_KINDS

    local function addWork(kind, level, descriptor, statusId)
        local quote, procedure = M.quotePlanProcedure(vehicle, descriptor)
        local price, isCovered = getPlanPrice(vehicle, quote, procedure)
        plan[#plan + 1] = {kind = kind, urgency = level, targetId = descriptor.targetId,
            procedure = procedure, statusId = statusId, price = price, isCovered = isCovered,
            workHours = quote.workHours, suppliesPrice = getPlanSuppliesPrice(quote, procedure)}
    end

    for _, definition in ipairs(ADS_Components.getApplicableComponents(vehicle)) do
        local state = ADS_Components.getComponentState(vehicle, definition.id)
        local statusId = state ~= nil and state.installed == false and M.COMPONENT_STATUS.DISMOUNTED
            or M.getConfirmedComponentStatus(report, definition.id)
        local procedureType = FOLLOW_UP_COMPONENT_PROCEDURES[statusId]
            or (statusId == M.COMPONENT_STATUS.DEFECT and M.PROCEDURE_TYPES.REPLACE_COMPONENT) or nil
        if procedureType ~= nil then
            local isNow = statusId == M.COMPONENT_STATUS.FAULT or statusId == M.COMPONENT_STATUS.DISMOUNTED
            addWork(kinds.COMPONENT, isNow and urgency.NOW
                or M.getComponentRecommendation(statusId) == "critical" and urgency.ATTENTION
                or urgency.SOON, {type = procedureType, targetId = definition.id}, statusId)
        end
    end

    for _, visit in ipairs(M.getServiceVisits(vehicle, report)) do
        local works, workHours, price = {}, 0, 0
        for _, item in ipairs(visit.items) do
            local quote, procedure = M.quotePlanProcedure(vehicle, item.descriptor)
            works[#works + 1] = {targetId = item.descriptor.targetId, procedure = procedure,
                price = quote.price, workHours = quote.workHours, suppliesPrice = getPlanSuppliesPrice(quote, procedure)}
            price = price + (quote.price or 0)
            workHours = workHours + (quote.workHours or 0)
        end
        if #works == 1 and visit.serviceUrgency == nil then
            local entry = works[1]
            entry.kind, entry.urgency, entry.statusKind = kinds.CONSUMABLE, visit.urgency, visit.items[1].statusKind
            plan[#plan + 1] = entry
        else
            -- The counter is shown unless a work of the visit is more urgent.
            plan[#plan + 1] = {kind = kinds.SERVICE, urgency = visit.urgency, works = works, price = price,
                workHours = workHours, hours = visit.serviceUrgency == visit.urgency and visit.serviceHours or nil}
        end
    end

    local config = ADS_Config.MAINTENANCE
    local age = report.currentOperatingHours - M.getLastInspectionOperatingHours(vehicle)
    if not report.hasData or age >= M.getServiceInterval(vehicle) * config.SERVICE_PLAN.INSPECTION_AGE_FRACTION then
        local quote = M.quotePlanProcedure(vehicle, {type = M.PROCEDURE_TYPES.INSPECTION,
            inspectionLevel = M.INSPECTION_LEVELS.CONSUMABLES})
        plan[#plan + 1] = {kind = kinds.INSPECTION, urgency = urgency.SOON, neverInspected = not report.hasData,
            price = quote.price, workHours = quote.workHours}
    end

    local warranty = ADS_Warranty ~= nil and ADS_Warranty.getFactoryWarrantyRemaining(vehicle) or nil
    if warranty ~= nil and (warranty.months <= config.SERVICE_PLAN.WARRANTY_MONTHS
        or warranty.operatingHours <= config.SERVICE_PLAN.WARRANTY_HOURS) then
        plan[#plan + 1] = {kind = kinds.WARRANTY, urgency = urgency.SOON,
            hours = warranty.operatingHours, months = warranty.months}
    end

    table.sort(plan, function(a, b)
        if a.urgency ~= b.urgency then return a.urgency > b.urgency end
        if a.kind ~= b.kind then return a.kind < b.kind end
        return tostring(a.targetId) < tostring(b.targetId)
    end)
    return plan
end

-- The works that fix a weak spot, with dealer estimates: the repair only when
-- the workshop would accept it, and a top-up for a fluid that is just low.
local function getWeakSpotOffers(vehicle, spot)
    local types = M.PROCEDURE_TYPES
    local procedureTypes
    if spot.procedureType == types.REPLACE_COMPONENT then
        procedureTypes = {types.REPAIR_COMPONENT, types.REPLACE_COMPONENT}
    else
        local renewal = getConsumableProcedureType(spot.targetId, "replace")
        local canTopUp = spot.levelKey ~= nil and ADS_Consumables.canTopUpFluid(vehicle, spot.targetId)
        procedureTypes = canTopUp and {types.TOP_UP_FLUID, renewal} or {renewal}
    end
    local offers = {}
    for _, procedureType in ipairs(procedureTypes) do
        local descriptor = {type = procedureType, targetId = spot.targetId}
        local quote = M.quoteProcedure(vehicle, descriptor, AdvancedDamageSystem.WORKSHOP.DEALER)
        if quote.price ~= nil and (quote.allowed or quote.blockedByWorkshop) then
            local price, isCovered = getPlanPrice(vehicle, quote, descriptor)
            offers[#offers + 1] = {procedureType = procedureType, price = price, isCovered = isCovered}
        end
    end
    return offers
end

--- The weakest confirmed components and consumables of a vehicle, worst
--- first: targetId, procedureType (for its name), value 0-1, isExact, and
--- recommendation when only a coarse observation is known, levelKey (dipstick
--- band) for low fluids, offers (procedureType, price, isCovered) of the dealer. Items in
--- good order are left out.
function M.getWeakSpots(vehicle, report, limit)
    local spots = {}
    local spec = M.getVehicleSpec(vehicle)
    if spec == nil then return spots end
    report = report or M.getConfirmedData(vehicle)

    for _, definition in ipairs(ADS_Components.getApplicableComponents(vehicle)) do
        local statusId, _, resource, stressRatio = M.getConfirmedComponentStatus(report, definition.id)
        local record = report.items.components[definition.id]
        local value, field = resource, "resource"
        if stressRatio ~= nil and 1 - stressRatio < (value or 1) then
            value, field = math.max(1 - stressRatio, 0), "stress"
        end
        local hasFault = statusId == M.COMPONENT_STATUS.FAULT
        if hasFault or (value ~= nil and value < 0.8) then
            spots[#spots + 1] = {targetId = definition.id, procedureType = M.PROCEDURE_TYPES.REPLACE_COMPONENT,
                hasFault = hasFault, isLoad = field == "stress", value = hasFault and 0 or value,
                isExact = M.isConfirmedFieldExact(record, field)}
        end
    end

    for consumableId in pairs(spec.consumables or {}) do
        local record = report.items.consumables[consumableId]
        if record ~= nil and ADS_Consumables.isConsumableApplicable(vehicle, consumableId) then
            local fields = record.fields
            local value, isExact, weakField = nil, false, nil
            for _, field in ipairs({"level", "quality", "clogging", "health"}) do
                local reading = tonumber(fields[field])
                if reading ~= nil then
                    reading = math.clamp(field == "clogging" and 1 - reading or reading, 0, 1)
                    if value == nil or reading < value then
                        value, isExact, weakField = reading, M.isConfirmedFieldExact(record, field), field
                    end
                end
            end
            local kind = ADS_Consumables.getConsumableKind(consumableId)
            local recommendation, action = M.getConsumableRecommendation(fields, kind, consumableId)
            -- A coarse observation has no number: its recommendation stands in.
            local isCoarse = recommendation ~= nil and (value == nil or value >= 0.8)
            -- Low fluid is no wear, so the dipstick band names it, as in the inspection.
            local levelKey = nil
            if kind == "fluid" and weakField == "level" then
                local _, nearMinLevel = ADS_Config.getDipstickLevelThresholds(consumableId)
                if value < nearMinLevel then
                    levelKey = ADS_ServicePoints.getDipstickLevelKey(value, consumableId)
                end
            elseif isCoarse and action == "topUp" and type(fields.level) == "string" then
                levelKey = fields.level
            end
            if isCoarse then value = recommendation == "critical" and 0.1 or 0.5 end
            if value ~= nil and value < 0.8 then
                spots[#spots + 1] = {targetId = consumableId, procedureType = M.PROCEDURE_TYPES.REPLACE_CONSUMABLE,
                    value = value, isExact = isExact and not isCoarse, recommendation = isCoarse and recommendation or nil,
                    levelKey = levelKey}
            end
        end
    end

    table.sort(spots, function(a, b)
        if a.value ~= b.value then return a.value < b.value end
        return a.targetId < b.targetId
    end)
    while #spots > (limit or #spots) do table.remove(spots) end
    for _, spot in ipairs(spots) do spot.offers = getWeakSpotOffers(vehicle, spot) end
    return spots
end

-- ----------------------------------------------------------
--                         SCHEDULING
-- ----------------------------------------------------------

function M.getServiceDuration(vehicle, serviceType, optionOne, optionTwo, optionThree, workshopTypeOverride)
    local spec = M.getVehicleSpec(vehicle)
    local config = ADS_Config.MAINTENANCE
    local workshopType = workshopTypeOverride or spec.workshopType
    serviceType = serviceType or spec.currentState

    if serviceType == AdvancedDamageSystem.STATUS.READY then
        return 0
    end

    local workDurationHours = 0
    if spec.currentState ~= AdvancedDamageSystem.STATUS.READY
        and spec.currentState ~= AdvancedDamageSystem.STATUS.BROKEN then
        workDurationHours = spec.maintenanceTimer / 3600000
    else
        local totalDurationMs = 0

        if serviceType == AdvancedDamageSystem.STATUS.INSPECTION then
            local key = ADS_Utils.getNameByValue(AdvancedDamageSystem.INSPECTION_TYPES, optionOne)
            if config.INSTANT_INSPECTION then
                totalDurationMs = 1000
            else
                totalDurationMs = config.INSPECTION_TIME
                    * config.GLOBAL_SERVICE_TIME_MULTIPLIER
                    * config.INSPECTION_TIME_MULTIPLIERS[key]
                    / spec.maintainability
            end
        elseif serviceType == AdvancedDamageSystem.STATUS.MAINTENANCE then
            totalDurationMs = config.MAINTENANCE_TIME
                * config.GLOBAL_SERVICE_TIME_MULTIPLIER
                / spec.maintainability
        elseif serviceType == AdvancedDamageSystem.STATUS.REPAIR then
            local key = ADS_Utils.getNameByValue(AdvancedDamageSystem.REPAIR_TYPES, optionOne)
            local repairCount = 0
            for id, breakdown in pairs(vehicle:getActiveBreakdowns() or {}) do
                if isBreakdownSelectedForPlayerRepair(id, breakdown, optionOne) then
                    repairCount = repairCount + 1
                end
            end
            totalDurationMs = config.REPAIR_TIME
                * config.GLOBAL_SERVICE_TIME_MULTIPLIER
                * config.REPAIR_TIME_MULTIPLIERS[key]
                * repairCount
                / spec.maintainability
        end

        workDurationHours = totalDurationMs / 3600000
    end

    if workDurationHours <= 0 then
        return 0
    end

    -- The calendar expansion over the workshop working hours is shared with
    -- the work order durations.
    return ADS_Workshop.getCalendarDurationHours(
        workshopType,
        workDurationHours * 3600000,
        vehicle
    )
end

function M.getServiceFinishTime(vehicle, serviceType, optionOne, optionTwo, optionThree, workshopTypeOverride)
    local spec = M.getVehicleSpec(vehicle)
    serviceType = serviceType or spec.currentState

    if spec.currentState ~= AdvancedDamageSystem.STATUS.READY
        and spec.currentState ~= AdvancedDamageSystem.STATUS.BROKEN then
        return M.getWorkOrderFinishTime(vehicle, spec.maintenanceTimer,
            spec.workshopType, spec.workOrder)
    end

    local savedOptionOne, savedOptionTwo, savedOptionThree = vehicle:getLastServiceOptions()
    optionOne = optionOne or savedOptionOne
    optionTwo = optionTwo or savedOptionTwo
    if not optionThree then optionThree = savedOptionThree end

    if serviceType == AdvancedDamageSystem.STATUS.READY then
        return 0
    end

    local totalCalendarDuration = M.getServiceDuration(
        vehicle,
        serviceType,
        optionOne,
        optionTwo,
        optionThree,
        workshopTypeOverride
    )

    if totalCalendarDuration <= 0 then
        local currentTime = (g_currentMission.environment.dayTime / 3600000) % 24
        return currentTime, 0
    end

    local currentDayTime = g_currentMission.environment.dayTime / 3600000
    local finishDayTimeAbsolute = currentDayTime + totalCalendarDuration
    local currentDay = math.floor(currentDayTime / 24)
    local finishDay = math.floor(finishDayTimeAbsolute / 24)
    return finishDayTimeAbsolute % 24, finishDay - currentDay
end

--- Calendar hours until all works of the running service are done: the queue or
--- another hold with a known end, the closed hours and the works themselves.
function M.getServiceRemainingHours(vehicle)
    local finishTime, daysToAdd = M.getServiceFinishTime(vehicle)
    return math.max((daysToAdd or 0) * 24 + (finishTime or 0) - ADS_Workshop.getAbsoluteHours() % 24, 0)
end

--- Finish clock hour and days ahead. A running workOrder continues after its
--- hold; a new order counts extraDelayHours (its start delay, see
--- calculateOrderTotals) before the work.
function M.getWorkOrderFinishTime(vehicle, workDurationMs, workshopType, workOrder, extraDelayHours)
    local spec = M.getVehicleSpec(vehicle)
    local isRunningOrder = type(workOrder) == "table"
        and workOrder.status == M.WORK_ORDER_STATUS.RUNNING
    local isLegacyService = workOrder == nil and spec ~= nil and spec.workOrder == nil
        and spec.currentState ~= AdvancedDamageSystem.STATUS.READY
        and spec.currentState ~= AdvancedDamageSystem.STATUS.BROKEN
        and workshopType == spec.workshopType and workDurationMs == spec.maintenanceTimer
    if (isRunningOrder or isLegacyService) and ADS_Workshop.getAbsoluteHours ~= nil then
        local currentHours = ADS_Workshop.getAbsoluteHours()
        local startHours = currentHours
        if spec ~= nil and (workOrder == spec.workOrder or spec.workOrder == nil)
            and workshopType == spec.workshopType and workDurationMs == spec.maintenanceTimer then
            -- The clock advances between simulation ticks (and client packets).
            -- Pair remaining work with its sampled clock to keep the ETA stable.
            spec.maintenanceClockHours = spec.maintenanceClockHours or currentHours
            startHours = spec.maintenanceClockHours
        end
        if workOrder ~= nil and workOrder.hold ~= nil and workOrder.hold.untilHours ~= nil then
            startHours = math.max(startHours, tonumber(workOrder.hold.untilHours) or startHours)
        end
        local remaining = math.max(tonumber(workDurationMs) or 0, 0) / 3600000
        local ctx = ADS_Workshop.resolveContext(workshopType, vehicle)
        if ADS_Workshop.isAlwaysAvailable(ctx) then
            local finishHours = startHours + remaining
            return finishHours % 24,
                math.floor(finishHours / 24) - math.floor(currentHours / 24)
        end
        local openHour, closeHour = ADS_Workshop.getScheduleHours(ctx)
        local sessionLength = closeHour > openHour
            and closeHour - openHour or closeHour + 24 - openHour
        local finishHours = startHours
        local sessionOffset = (finishHours - openHour) % 24
        if sessionOffset >= sessionLength then
            finishHours = finishHours + 24 - sessionOffset
            sessionOffset = 0
        end
        while remaining > 0 do
            local available = sessionLength - sessionOffset
            if remaining <= available then
                finishHours = finishHours + remaining
                remaining = 0
            else
                finishHours = finishHours + available + 24 - sessionLength
                remaining = remaining - available
                sessionOffset = 0
            end
        end
        return finishHours % 24,
            math.floor(finishHours / 24) - math.floor(currentHours / 24)
    end
    return ADS_Workshop.getFinishTime(workshopType, workDurationMs, vehicle, extraDelayHours)
end

-- ==========================================================
--                     WORK ORDER API
-- ==========================================================

-- Apply the same measurement boundary to new inspections and old snapshots.
-- Leave historical records intact and never replace an earlier stress reading
-- with an unmeasured value from a shallower inspection.
local function getInspectedComponentFields(fields, inspectionLevel)
    if inspectionLevel >= M.INSPECTION_LEVELS.COMPONENTS or fields.stress == nil then
        return fields
    end
    local measured = ADS_Utils.shallowCopy(fields)
    measured.stress = nil
    return measured
end

-- Scoped snapshots use version 3 for a partial zone inspection and version 4
-- once all zones have been scanned and vehicle performance was measured.
-- Workshop inspections keep version 2.
local function serializeInspectionSnapshot(snapshot)
    if snapshot == nil then
        return ""
    end
    local version = 2
    if snapshot.scope ~= nil then
        version = snapshot.performanceMeasured and 4 or 3
    end
    local fields = {
        tostring(version),
        tostring(snapshot.level or 0),
        ADS_Utils.encodeOptionalFloat(snapshot.condition),
        ADS_Utils.encodeOptionalFloat(snapshot.service),
        ADS_Utils.encodeDelimitedString(
            ADS_Utils.serializeBreakdowns(snapshot.breakdowns or {})
        ),
        snapshot.consumables ~= nil and ADS_Utils.encodeDelimitedString(
            ADS_Utils.serializeConsumablesSnapshot(snapshot.consumables)
        ) or "",
        ADS_Utils.encodeDelimitedString(
            ADS_Utils.serializeComponentSnapshot(snapshot.components)
        )
    }
    if snapshot.scope ~= nil then
        local ids = {}
        for componentId in pairs(snapshot.scope) do
            ids[#ids + 1] = componentId
        end
        table.sort(ids)
        fields[8] = ADS_Utils.encodeDelimitedString(table.concat(ids, ","))
    end
    return table.concat(fields, "|")
end

local function deserializeInspectionSnapshot(serialized)
    if serialized == nil or serialized == "" then
        return nil
    end
    local fields = {}
    for field in string.gmatch(serialized .. "|", "(.-)|") do
        fields[#fields + 1] = field
    end
    local version = tonumber(fields[1])
    if (version ~= 1 and version ~= 2 and version ~= 3 and version ~= 4)
        or (version == 1 and #fields ~= 6)
        or (version == 2 and #fields ~= 7)
        or (version >= 3 and #fields ~= 8) then
        return nil
    end
    local level = math.floor(tonumber(fields[2]) or 0)
    local serviceField = version >= 2 and fields[4] or nil
    local breakdownField = version >= 2 and fields[5] or fields[4]
    local consumablesField = version >= 2 and fields[6] or fields[5]
    local componentsField = version >= 2 and fields[7] or fields[6]
    local scope = nil
    if version >= 3 then
        scope = {}
        for componentId in string.gmatch(ADS_Utils.decodeDelimitedString(fields[8]), "[^,]+") do
            scope[componentId] = true
        end
    end
    local consumables = ADS_Utils.deserializeConsumablesSnapshot(
        ADS_Utils.decodeDelimitedString(consumablesField)
    )
    local components = ADS_Utils.deserializeComponentSnapshot(
        ADS_Utils.decodeDelimitedString(componentsField)
    )
    for componentId, state in pairs(components or {}) do
        components[componentId] = getInspectedComponentFields(state, level)
    end

    -- Empty serialized sections mean "not inspected", not "inspected and no
    -- items found". Keeping those domains nil is what allows a later visual
    -- inspection to retain component readings from the preceding diagnostic.
    if consumablesField == "" then
        consumables = nil
    end
    if componentsField == "" then
        components = nil
    end

    return {
        level = level,
        condition = ADS_Utils.decodeOptionalFloat(fields[3]),
        service = ADS_Utils.decodeOptionalFloat(serviceField),
        breakdowns = ADS_Utils.deserializeBreakdowns(
            ADS_Utils.decodeDelimitedString(breakdownField)
        ) or {},
        consumables = consumables,
        components = components,
        scope = scope,
        performanceMeasured = version == 4
    }
end

-- The paying farm of a work order: the owner, or the customer stored in the
-- order of a listed UEY vehicle (ADS_Workshop.getServiceFarmId).
local function getServiceFarm(vehicle, workOrder)
    if vehicle == nil or g_farmManager == nil then
        return nil, nil
    end
    local farmId = ADS_Workshop.getServiceFarmId(vehicle, workOrder)
    if farmId == nil or farmId == FarmManager.SPECTATOR_FARM_ID then
        return nil, farmId
    end
    return g_farmManager:getFarmById(farmId), farmId
end

local function getFarmBalance(farm)
    if farm == nil then
        return 0
    elseif farm.getBalance ~= nil then
        return tonumber(farm:getBalance()) or 0
    end
    return tonumber(farm.money) or 0
end

-- The single money entry of the workshop paths lives in ADS_Workshop
-- .changeFarmBalance; this keeps the vehicle based call sites unchanged.
local function changeWorkOrderBalance(vehicle, amount, workOrder, starting)
    local _, farmId = getServiceFarm(vehicle, workOrder)
    if amount ~= 0 and ADS_Workshop.changeFarmBalance(farmId, amount) ~= true then
        return false
    end
    if starting then
        workOrder.receiptPayerFarmId = farmId
    elseif amount ~= 0 and workOrder.receiptPayerFarmId ~= nil
        and farmId ~= workOrder.receiptPayerFarmId then
        workOrder.receiptPayerFarmId = 0
    end
    return true
end

local function setVehicleWorkshopLock(vehicle, isLocked)
    local config = ADS_Config.MAINTENANCE
    if vehicle.spec_enterable ~= nil
        and vehicle.spec_enterable.setIsTabbable ~= nil
        and (not isLocked or config.PARK_VEHICLE) then
        vehicle.spec_enterable:setIsTabbable(not isLocked)
    end
end

local function finishWorkOrderLifecycle(vehicle, status, refundAmount)
    local spec = M.getVehicleSpec(vehicle)
    local workOrder = spec.workOrder
    if workOrder ~= nil then
        local provider = workOrder.guestProviderFarmId or 0
        -- The customer's prepayment covers the refund. Only the retained
        -- amount is settled with the provider once the order closes.
        if workOrder.status == M.WORK_ORDER_STATUS.RUNNING and provider > 0 then
            local catalogCosts = 0
            for _, procedure in ipairs(workOrder.completedProcedures or {}) do
                -- Parts bought by the order are an expense. Physical stock
                -- is consumed by the work itself and carries no catalog fee.
                catalogCosts = catalogCosts + math.max(
                    (procedure.price or 0) - (procedure.laborPrice or 0), 0)
            end
            ADS_Workshop.changeFarmBalance(provider, math.max(workOrder.paidAmount - catalogCosts, 0))
        end
        if workOrder.status == M.WORK_ORDER_STATUS.RUNNING then
            local settlements = spec.workshopSettlements or {}
            spec.workshopSettlements = settlements
            table.insert(settlements, {
                receiptSequence = nextReceiptSequence(spec),
                workOrderId = workOrder.id,
                payerFarmId = workOrder.receiptPayerFarmId,
                status = status,
                netCashAmount = workOrder.paidAmount,
                refundAmount = refundAmount or 0,
                date = g_currentMission ~= nil and g_currentMission.environment ~= nil and {
                    day = g_currentMission.environment.currentDayInPeriod or 1,
                    month = g_currentMission.environment.currentPeriod,
                    year = g_currentMission.environment.currentYear
                } or nil
            })
        end
        workOrder.status = status
        updateWorkOrderTotals(vehicle, workOrder)
    end
    spec.maintenanceTimer = 0
    spec.pendingProgressStepIndex = #(workOrder ~= nil and workOrder.completedProcedures or {})
    if status == M.WORK_ORDER_STATUS.COMPLETED then
        spec.pendingProgressElapsedTime = spec.pendingProgressTotalTime or 0
    end
    spec.currentState = AdvancedDamageSystem.STATUS.READY
    spec.plannedState = AdvancedDamageSystem.STATUS.READY
    setVehicleWorkshopLock(vehicle, false)
    M.raiseLifecycleDirtyFlags(vehicle)
    if ADS_VehicleChangeStatusEvent ~= nil then
        ADS_VehicleChangeStatusEvent.send(vehicle)
    end
    if workOrder ~= nil
        and (status == M.WORK_ORDER_STATUS.COMPLETED
            or status == M.WORK_ORDER_STATUS.CANCELLED) then
        ADS_Workshop.emit(
            ADS_Workshop.EVENTS.WORK_ORDER_FINISHED,
            ADS_Workshop.resolveContext(workOrder.workshopType, vehicle),
            vehicle,
            workOrder,
            status
        )
    end
end

local function getInspectedConsumables(vehicle, consumables)
    if vehicle.spec_AdvancedDamageSystemImplement ~= nil and ADS_Consumables ~= nil then
        consumables = {}
        local keys = ADS_Consumables.IMPLEMENT_CONSUMABLE_KEYS or ADS_Consumables.IMPLEMENT_LUBRICATION_KEYS
        for _, key in ipairs(keys) do
            consumables[key] = ADS_Consumables.getConsumableState(vehicle, key)
        end
    end
    local snapshot = ADS_Utils.createConsumablesSnapshot(consumables)
    if snapshot.battery ~= nil then
        snapshot.battery.charge = math.clamp(tonumber(M.getVehicleSpec(vehicle).batterySoc) or 1, 0, 1)
    end
    return snapshot
end

-- scope (optional, componentId -> true): a zone inspection
-- (FIELD ZONE INSPECTION) examines only these components. It reports their
-- faults and readings with the same depth rules and leaves out everything a
-- zone cannot see: other faults, the consumables (the pre-shift inspection
-- owns them) and the vehicle-wide condition and service values.
local function createInspectionResult(vehicle, inspectionLevel, scope)
    if inspectionLevel >= M.INSPECTION_LEVELS.COMPONENTS then
        ADS_Components.revealPartDefects(vehicle, scope)
    end
    local detectedBreakdowns = {}
    for breakdownId, breakdown in pairs(vehicle:getActiveBreakdowns() or {}) do
        local definition = ADS_VehiclePerformance.ConditionRegistry[breakdownId]
        local isDiagnosable = definition ~= nil
            and definition.kind == ADS_VehiclePerformance.CONDITION_KINDS.COMPONENT
        local detected = breakdown.isVisible == true or isDiagnosable
        if scope ~= nil and (type(breakdown) ~= "table" or breakdown.componentId == nil
            or scope[breakdown.componentId] ~= true) then
            detected = false
        end
        if detected then
            vehicle:setBreakdownVisible(breakdownId, true)
            detectedBreakdowns[breakdownId] = ADS_Utils.deepCopy(breakdown)
            detectedBreakdowns[breakdownId].isVisible = true
        end
    end

    -- Component values are omitted from a visual inspection so the UI can
    -- retain the last trustworthy component reading.
    local snapshot = {
        level = inspectionLevel,
        breakdowns = detectedBreakdowns,
        consumables = scope == nil and getInspectedConsumables(vehicle,
            M.getVehicleSpec(vehicle).consumables) or nil,
        scope = scope ~= nil and ADS_Utils.shallowCopy(scope) or nil
    }
    if inspectionLevel >= M.INSPECTION_LEVELS.CONSUMABLES then
        if scope == nil then
            snapshot.condition = vehicle:getConditionLevel()
            snapshot.service = getServiceStateValue(vehicle)
        end
        snapshot.components = ADS_Components.createComponentSnapshot(vehicle)
        for componentId, fields in pairs(snapshot.components or {}) do
            if scope ~= nil and scope[componentId] ~= true then
                snapshot.components[componentId] = nil
            else
                snapshot.components[componentId] = getInspectedComponentFields(fields, inspectionLevel)
            end
        end
    end
    return snapshot
end

-- ==========================================================
--                 QUOTES AND PROCEDURE TYPES
-- ==========================================================

-- Every work order procedure type is described by a handler: its work
-- category, intrinsic validation, workshop requirements, quote, apply step
-- and log service type. M.quoteProcedure is the single entry point that
-- normalizes a descriptor, runs the intrinsic checks and the ADS_Workshop
-- rules and prices the procedure through the resolved workshop context.
-- Workshop specific checks never live in the handlers; they are declared by
-- getRequirements() and decided by ADS_Workshop rules.

local procedureTypeHandlers = {}
local builtInProcedureTypes = {}
for _, typeId in pairs(M.PROCEDURE_TYPES) do
    builtInProcedureTypes[typeId] = true
end

local function invalidateWorkshopContexts()
    if ADS_Workshop ~= nil and ADS_Workshop.invalidateContexts ~= nil then
        ADS_Workshop.invalidateContexts()
    end
end

--- Registers a procedure type handler and derives M.PROCEDURE_PRIORITY from
--- its priority, so external references keep working.
function M.registerProcedureType(typeId, handler)
    handler = type(handler) == "table" and handler or {}
    procedureTypeHandlers[typeId] = handler
    if handler.priority ~= nil then
        M.PROCEDURE_PRIORITY[typeId] = handler.priority
    end
    invalidateWorkshopContexts()
    return handler
end

--- Removes an externally registered procedure type handler. Built-in handler
--- ids remain reserved so existing work orders and the standard workshop UI
--- keep their supported procedure types.
function M.unregisterProcedureType(typeId)
    if builtInProcedureTypes[typeId] then
        return false, "builtInProcedureType"
    end
    if procedureTypeHandlers[typeId] == nil then
        return false
    end
    procedureTypeHandlers[typeId] = nil
    M.PROCEDURE_PRIORITY[typeId] = nil
    invalidateWorkshopContexts()
    return true
end

function M.getProcedureTypeHandler(typeId)
    return procedureTypeHandlers[typeId]
end

-- Model and appraisal quotes carry the motor flag without a live vehicle.
-- Older price sources without the flag keep the standard implement rates.
local function getPricingTargetValues(target)
    if type(target) ~= "table" then
        return 0, 1
    end
    local spec = M.getVehicleSpec(target)
    if spec == nil then
        return math.max(tonumber(target.vehiclePrice) or 0, 0),
            math.max(tonumber(target.maintainability) or 1, 0.001), target.isMotorized == true
    end
    local newPrice = ADS_Components.getConfiguredVehiclePrice ~= nil
        and ADS_Components.getConfiguredVehiclePrice(target)
        or (target.getPrice ~= nil and target:getPrice() or 0)
    return math.max(tonumber(newPrice) or 0, 0),
        math.max(tonumber(spec.maintainability) or 1, 0.001), target.spec_AdvancedDamageSystem ~= nil
end

-- Shared pricing base of the component procedures: the component base price
-- is a configured share of the new vehicle price.
local function getComponentPricingData(vehicle, componentId)
    local config = ADS_Config.MAINTENANCE
    local definition = ADS_Components.getComponentDefinition(componentId)
    local workshopDefinition = definition ~= nil and definition.workshop or nil
    local newPrice, maintainability, motorized = getPricingTargetValues(vehicle)
    local componentPriceRatio = math.max(tonumber(
        workshopDefinition ~= nil and workshopDefinition.priceRatio
    ) or 0, 0)
    -- The whole carrier is included in the machine price. Scale parts and
    -- labor together without changing the registry weights used for wear.
    if motorized and definition ~= nil and definition.assemblyId == "mowerMechanisms" then
        componentPriceRatio = componentPriceRatio * ADS_Config.COMPONENTS.MOWER.SELF_PROPELLED_PRICE_FACTOR
    end
    return {
        workshopDefinition = workshopDefinition,
        laborHours = workshopDefinition ~= nil and workshopDefinition.laborHours or nil,
        componentBasePrice = newPrice * componentPriceRatio,
        maintainability = maintainability,
        laborPriceRatio = math.max(
            tonumber(config.COMPONENT_LABOR_PRICE_RATIO_PER_HOUR) or 0,
            0
        )
    }
end

--- Price of one new part of a component: the single part price formula of
--- the replacement quotes, the parts menu and the parts boxes. target is a
--- vehicle or a plain source {vehiclePrice, maintainability, isMotorized}; partType is an
--- AdvancedDamageSystem.PART_TYPES value. A workshop context (type id or
--- resolved ctx) applies its part price multiplier (a storekeeper discount);
--- without one the price is the list price. Returns 0 for a component
--- without workshop data. An installed upgrade that replaced the component
--- (M.getInstalledUpgradePartMultiplier) prices the upgraded part.
function M.getPartPrice(target, componentId, partType, workshopTypeOrCtx)
    local pricing = getComponentPricingData(target, componentId)
    local price = pricing.componentBasePrice * getPartMultiplier(partType)
        * M.getInstalledUpgradePartMultiplier(target, componentId)
    if workshopTypeOrCtx ~= nil then
        -- A plain source has no vehicle identity: it resolves the type
        -- context instead of caching a context per source table.
        local vehicle = type(target) == "table"
            and M.getVehicleSpec(target) ~= nil and target or nil
        local ctx = ADS_Workshop.resolveContext(workshopTypeOrCtx, vehicle)
        price = price * ADS_Workshop.getPartMultiplier(
            ctx,
            ADS_Workshop.WORK_CATEGORIES.COMPONENT_REPLACEMENT
        )
    end
    return price / pricing.maintainability
end

--- Shared normative labor price. A nil context is the undiscounted appraisal
--- reference; a workshop context supplies its labor multiplier and the work
--- price setting. A nil context must never let that setting affect appraisal.
function M.getComponentLaborPrice(vehicle, componentId, operation, ctx, breakdownProgress)
    local pricing = getComponentPricingData(vehicle, componentId)
    local hours = math.max(tonumber(pricing.laborHours ~= nil and pricing.laborHours[operation]) or 0, 0)
    local category = operation == "repair" and ADS_Workshop.WORK_CATEGORIES.COMPONENT_REPAIR
        or ADS_Workshop.WORK_CATEGORIES.COMPONENT_REPLACEMENT
    local scope = operation == "repair"
        and M.getComponentDamageScopeMultiplier(vehicle, componentId, breakdownProgress) or 1
    local multiplier = ctx ~= nil and ADS_Workshop.getLaborMultiplier(ctx, category) or 1
    if ctx ~= nil then
        multiplier = multiplier * getWorkshopWorkPriceMultiplier()
    end
    return pricing.componentBasePrice * pricing.laborPriceRatio * hours * scope * multiplier
        / pricing.maintainability, hours / pricing.maintainability
end

--- Quote of a component replacement: the shared part price plus the
--- replacement labor. options.partMultiplier and options.laborMultiplier
--- scale the part and the labor share (an upgrade that replaces the
--- component, priced against the part it replaces); options.listPart prices
--- the stock part, ignoring an installed upgrade.
function M.getComponentReplacementQuote(vehicle, componentId, partType, ctx, options)
    options = type(options) == "table" and options or {}
    local pricing = getComponentPricingData(vehicle, componentId)
    local category = ADS_Workshop.WORK_CATEGORIES.COMPONENT_REPLACEMENT
    local laborFactor = math.max(tonumber(options.laborMultiplier) or 1, 0)
    local replacementLaborHours = math.max(tonumber(
        pricing.laborHours ~= nil and pricing.laborHours.replacement
    ) or 0, 0) * laborFactor
    local partPrice = M.getPartPrice(vehicle, componentId, partType, ctx)
    if options.listPart == true then
        local installed = M.getInstalledUpgradePartMultiplier(vehicle, componentId)
        partPrice = installed > 0 and partPrice / installed or 0
    end
    partPrice = partPrice * math.max(tonumber(options.partMultiplier) or 1, 0)
    local laborPrice = M.getComponentLaborPrice(vehicle, componentId, "replacement", ctx) * laborFactor
    return {
        price = partPrice + laborPrice,
        materialPrice = 0,
        partPrice = partPrice,
        laborPrice = laborPrice,
        laborHours = replacementLaborHours / pricing.maintainability,
        duration = math.max(
            replacementLaborHours * 3600000 / pricing.maintainability
                * math.max(tonumber(ADS_Config.MAINTENANCE.GLOBAL_SERVICE_TIME_MULTIPLIER) or 1, 0)
                * ADS_Workshop.getDurationMultiplier(ctx, category),
            1000
        )
    }
end

--- Equipment level a component procedure needs. Definitions may carry an
--- explicit requiredEquipmentLevel; the legacy mobileRepairAllowed flag keeps
--- working for external definition edits (mobile capable work runs on the
--- basic equipment level).
local function getComponentRequiredEquipmentLevel(definition, operation)
    local workshopDefinition = definition ~= nil and definition.workshop or nil
    local levels = workshopDefinition ~= nil
        and workshopDefinition.requiredEquipmentLevel or nil
    local level = levels ~= nil and tonumber(levels[operation]) or nil
    if level == nil and workshopDefinition ~= nil then
        level = workshopDefinition.mobileRepairAllowed == true and 1 or 2
    end
    return level
end

-- ==========================================================
--                  TOOLS OF COMPONENT WORK (F1)
-- ==========================================================

local function getToolsConfig()
    local workshopConfig = ADS_Config.MAINTENANCE.WORKSHOP or {}
    return workshopConfig.TOOLS or {}
end

local function getVehicleMaintainability(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    return tonumber(spec ~= nil and spec.maintainability) or 1
end

--- Tools a component repair or replacement needs on this vehicle
--- (ADS_Workshop.TOOLS ids, hand tools left out). The registry lists them
--- per operation in workshop.requires; "scanner?" is needed except on a
--- simple vehicle, workshop.complexRequires adds tools on a complex one.
--- nil vehicle: the tools of an average vehicle. A definition without
--- requires (an external edit) maps its equipment level: field work needs
--- hand tools, workshop work a lift.
function M.getComponentRequiredTools(definition, operation, vehicle)
    local workshopDefinition = definition ~= nil and definition.workshop or nil
    if workshopDefinition == nil then
        return nil
    end
    local requires = workshopDefinition.requires
    if type(requires) ~= "table" then
        local level = getComponentRequiredEquipmentLevel(definition, operation)
        return (tonumber(level) or 1) > 1 and {ADS_Workshop.TOOLS.LIFT} or {}
    end
    local config = getToolsConfig()
    local maintainability = getVehicleMaintainability(vehicle)
    local simple = maintainability >= (tonumber(config.SIMPLE_MAINTAINABILITY) or math.huge)
    local complex = vehicle ~= nil
        and maintainability < (tonumber(config.COMPLEX_MAINTAINABILITY) or -math.huge)
    local tools, seen = {}, {}
    local function add(tool)
        if tool ~= nil and tool ~= ADS_Workshop.TOOLS.HAND and not seen[tool] then
            seen[tool] = true
            tools[#tools + 1] = tool
        end
    end
    for _, entry in ipairs(requires[operation] or {}) do
        local tool, optional = string.match(tostring(entry), "^([%w_]+)(%??)$")
        if tool ~= nil and not (optional == "?" and simple) then
            add(tool)
        end
    end
    local complexRequires = workshopDefinition.complexRequires
    if complex and type(complexRequires) == "table" then
        for _, tool in ipairs(complexRequires[operation] or {}) do
            add(tool)
        end
    end
    return tools
end

-- The tools of the mobile workshop van decide whether a work is field work.
local function isFieldToolSet(tools)
    for _, tool in ipairs(tools) do
        if not ADS_Workshop.typeKitHasTool("MOBILE", tool) then
            return false
        end
    end
    return true
end

local function getComponentServiceClass(definition, operation)
    local tools = M.getComponentRequiredTools(definition, operation, nil)
    if tools ~= nil then
        return isFieldToolSet(tools) and "field" or "shop"
    end
    local workshopDefinition = definition ~= nil and definition.workshop or nil
    local serviceClass = workshopDefinition ~= nil and workshopDefinition.serviceClass or nil
    if type(serviceClass) == "table" then
        serviceClass = serviceClass[operation]
    end
    if serviceClass ~= nil then
        return serviceClass
    end
    local equipmentLevel = getComponentRequiredEquipmentLevel(definition, operation)
    return equipmentLevel ~= nil and equipmentLevel <= 1 and "field" or "shop"
end

local function getConsumableServiceClass(targetId)
    local config = getConsumablePricingConfig()
    local definition = config.FLUIDS[targetId]
        or config.FILTERS[targetId]
        or config.LUBRICATION[targetId]
        or (config.FASTENERS ~= nil and config.FASTENERS[targetId] or nil)
        or getGradedConsumableDefinition(targetId)
    return definition ~= nil and definition.SERVICE_CLASS or "basic"
end

-- Trade of a component work: the definition may name one, mechanical by
-- default.
local function getComponentTrade(definition)
    local workshopDefinition = definition ~= nil and definition.workshop or nil
    return workshopDefinition ~= nil and workshopDefinition.trade
        or ADS_Workshop.TRADES.MECHANICAL
end

--- Whether the repair of a component counts as complex for the poor repair
--- chance: it needs heavy equipment - a heavy crane, a lift, machining or a
--- test bench (F2b). Welding, a scanner or a light crane stay simple.
local HEAVY_REPAIR_TOOLS = {heavyCrane = true, lift = true, machining = true, bench = true}

function M.isComplexRepair(definition, vehicle)
    for _, tool in ipairs(M.getComponentRequiredTools(definition, "repair", vehicle) or {}) do
        if HEAVY_REPAIR_TOOLS[tool] then
            return true
        end
    end
    return false
end

--- Chance that a repair of the component in this workshop turns out poor.
function M.getBadRepairChance(ctx, vehicle, definition)
    local config = ADS_Config.MAINTENANCE.BAD_REPAIR or {}
    local base = M.isComplexRepair(definition, vehicle)
        and tonumber(config.COMPLEX_CHANCE) or tonumber(config.SIMPLE_CHANCE)
    return math.clamp((base or 0)
        * ADS_Workshop.getRepairDefectMultiplier(ctx, getComponentTrade(definition)), 0, 1)
end

function M.rollBadRepair(ctx, vehicle, definition)
    local chance = M.getBadRepairChance(ctx, vehicle, definition)
    return chance > 0 and math.random() < chance
end

-- Body works belong to the body trade, firmware and gearbox tuning to the
-- diagnostics trade.
local function getAdditionalWorkTrade(definition)
    if definition ~= nil and definition.section == "body" then
        return ADS_Workshop.TRADES.BODY
    elseif definition ~= nil and definition.replacesComponent ~= nil then
        -- Fitting a replacement part is mechanical work, not a calibration.
        return ADS_Workshop.TRADES.MECHANICAL
    end
    return ADS_Workshop.TRADES.DIAGNOSTICS
end

M.getAdditionalWorkTrade = getAdditionalWorkTrade

--- Equipment level an inspection level needs (ADS_Workshop rules).
local function getInspectionRequiredEquipmentLevel(inspectionLevel)
    local config = ADS_Config.MAINTENANCE.WORKSHOP.INSPECTION_EQUIPMENT_LEVELS or {}
    return tonumber(config[math.floor(tonumber(inspectionLevel) or 0)]) or 1
end

local function quoteConsumableProcedure(vehicle, procedure, ctx)
    local lubricationTarget
    if procedure.type == M.PROCEDURE_TYPES.LUBRICATE then
        lubricationTarget = M.getLubricationTarget(vehicle, procedure.targetId, procedure.attachmentId)
        if lubricationTarget == nil then return nil, "lubricationPointNotFound" end
    end
    local quote, errorCode = M.calculateConsumableProcedure(
        vehicle,
        procedure.type,
        procedure.targetId,
        procedure.consumableQuality,
        ctx,
        lubricationTarget
    )
    if quote == nil then
        return nil, errorCode
    end
    return {
        price = quote.totalPrice,
        materialPrice = quote.materialPrice,
        partPrice = 0,
        laborPrice = quote.laborPrice,
        laborHours = quote.laborHours,
        duration = quote.duration,
        quality = quote.quality,
        quantity = quote.quantity,
        unitPrice = quote.unitPrice,
        grade = quote.grade
    }
end

local function collectResolvedBreakdownIds(vehicle, procedure)
    procedure.resolvedBreakdownIds = {}
    for breakdownId, breakdown in pairs(vehicle:getActiveBreakdowns() or {}) do
        if breakdown.componentId == procedure.targetId then
            procedure.resolvedBreakdownIds[#procedure.resolvedBreakdownIds + 1] = breakdownId
        end
    end
    table.sort(procedure.resolvedBreakdownIds)
end

M.registerProcedureType(M.PROCEDURE_TYPES.INSPECTION, {
    priority = 30,
    getCategory = function(procedure)
        return ADS_Workshop.WORK_CATEGORIES.INSPECTION
    end,
    validate = function(vehicle, procedure, ctx)
        if getInspectionType(procedure.inspectionLevel) == nil then
            return false, "invalidInspectionLevel"
        end
        local loader, attachmentId = M.getWorkshopAttachment(vehicle, procedure.attachmentId)
        if procedure.attachmentId ~= nil and loader == nil then return false, "componentNotFound" end
        procedure.attachmentId = attachmentId
        return true
    end,
    getRequirements = function(vehicle, procedure)
        return {
            category = ADS_Workshop.WORK_CATEGORIES.INSPECTION,
            equipmentLevel = getInspectionRequiredEquipmentLevel(procedure.inspectionLevel),
            serviceClass = "inspection",
            operation = "inspection:" .. tostring(procedure.inspectionLevel),
            trade = ADS_Workshop.TRADES.DIAGNOSTICS,
            features = {}
        }
    end,
    quote = function(vehicle, procedure, ctx)
        local inspectionType = getInspectionType(procedure.inspectionLevel)
        if inspectionType == nil then
            return nil, "invalidInspectionLevel"
        end
        local config = ADS_Config.MAINTENANCE
        local maintainability = math.max(
            tonumber(M.getVehicleSpec(vehicle).maintainability) or 1,
            0.001
        )
        local inspectionKey = ADS_Utils.getNameByValue(
            AdvancedDamageSystem.INSPECTION_TYPES,
            inspectionType
        )
        local workDuration = config.INSTANT_INSPECTION
            and 1000
            or config.INSPECTION_TIME
                * config.GLOBAL_SERVICE_TIME_MULTIPLIER
                * (config.INSPECTION_TIME_MULTIPLIERS[inspectionKey] or 1)
                / maintainability
        local price = calculateInspectionServicePrice(vehicle, inspectionType, ctx)
        local header = procedure.attachmentId ~= nil and M.getWorkshopHeader(vehicle, procedure.attachmentId) or nil
        if header ~= nil then
            price = price + calculateInspectionServicePrice(header, inspectionType, ctx)
            if not config.INSTANT_INSPECTION then
                workDuration = workDuration * (1 + maintainability
                    / math.max(tonumber(M.getVehicleSpec(header).maintainability) or 1, 0.001))
            end
        end
        return {
            price = price,
            materialPrice = 0,
            partPrice = 0,
            laborPrice = 0,
            laborHours = workDuration / 3600000,
            duration = math.max(
                workDuration * ADS_Workshop.getDurationMultiplier(
                    ctx,
                    ADS_Workshop.WORK_CATEGORIES.INSPECTION
                ),
                1000
            )
        }
    end,
    apply = function(vehicle, workOrder, procedure)
        local inspectionResult = createInspectionResult(vehicle, procedure.inspectionLevel)
        M.getVehicleSpec(vehicle).lastInspectionSnapshot =
            serializeInspectionSnapshot(inspectionResult)
        return true, inspectionResult
    end,
    getLogServiceType = function(procedure)
        return AdvancedDamageSystem.STATUS.INSPECTION
    end
})

M.registerProcedureType(M.PROCEDURE_TYPES.REPAIR_COMPONENT, {
    priority = 20,
    getCategory = function(procedure)
        return ADS_Workshop.WORK_CATEGORIES.COMPONENT_REPAIR
    end,
    validate = function(vehicle, procedure, ctx, recoveryEstimate)
        if procedure.attachmentId ~= nil and ADS_PlayerWorkshop ~= nil
            and ADS_PlayerWorkshop.isSelfService ~= nil and ADS_PlayerWorkshop.isSelfService(ctx) then
            return false, "workshopServiceUnavailable"
        end
        local definition = ADS_Components.getComponentDefinition(procedure.targetId)
        local state = ADS_Components.getComponentState(vehicle, procedure.targetId)
        if definition == nil or state == nil then
            return false, "componentNotFound"
        end
        if state.installed == false then
            return false, "componentDismantled"
        end
        local minimumRepairResource = tonumber(
            ADS_Config.MAINTENANCE.COMPONENT_MIN_REPAIR_RESOURCE
        ) or 0.40
        -- Keep the public refusal code stable; the quote carries the exact
        -- restriction so help does not duplicate these eligibility rules.
        if definition.workshop == nil or definition.workshop.repairAllowed ~= true then
            return false, "repairNotAllowed", {repairRestriction = "componentNotRepairable"}
        elseif (tonumber(state.resource) or 0) < minimumRepairResource then
            return false, "repairNotAllowed", {repairRestriction = "componentTooWorn"}
        elseif not recoveryEstimate and not M.hasComponentRepairTarget(vehicle, procedure.targetId) then
            return false, "componentAlreadyRepaired"
        elseif M.hasTerminalComponentBreakdown(vehicle, procedure.targetId) then
            return false, "repairNotAllowed", {repairRestriction = "componentTerminalDamage"}
        end
        return true
    end,
    getRequirements = function(vehicle, procedure)
        local definition = ADS_Components.getComponentDefinition(procedure.targetId)
        return {
            category = ADS_Workshop.WORK_CATEGORIES.COMPONENT_REPAIR,
            -- The tools decide the access (F1).
            tools = M.getComponentRequiredTools(definition, "repair", vehicle),
            serviceClass = getComponentServiceClass(definition, "repair"),
            operation = "repair",
            trade = getComponentTrade(definition),
            features = {}
        }
    end,
    quote = function(vehicle, procedure, ctx)
        local pricing = getComponentPricingData(vehicle, procedure.targetId)
        local category = ADS_Workshop.WORK_CATEGORIES.COMPONENT_REPAIR
        local repairLaborHours = math.max(tonumber(
            pricing.laborHours ~= nil and pricing.laborHours.repair
        ) or 0, 0)
        -- A repair bills labor only; the early-response multiplier prices how
        -- early the player reacts to the breakdown.
        local laborPrice = M.getComponentLaborPrice(vehicle, procedure.targetId, "repair", ctx)
        return {
            price = laborPrice,
            materialPrice = 0,
            partPrice = 0,
            laborPrice = laborPrice,
            laborHours = repairLaborHours / pricing.maintainability,
            duration = math.max(
                repairLaborHours * 3600000 / pricing.maintainability
                    * math.max(tonumber(ADS_Config.MAINTENANCE.GLOBAL_SERVICE_TIME_MULTIPLIER) or 1, 0)
                    * ADS_Workshop.getDurationMultiplier(ctx, category),
                1000
            )
        }
    end,
    apply = function(vehicle, workOrder, procedure, ctx)
        collectResolvedBreakdownIds(vehicle, procedure)
        -- A skilled specialist restores some resource (F2): a uniform random
        -- share between the min and max of the trade.
        local definition = ADS_Components.getComponentDefinition(procedure.targetId)
        local restoreMin, restoreMax = ADS_Workshop.getRepairRestore(ctx, getComponentTrade(definition))
        local restore = restoreMax > 0 and (restoreMin + math.random() * (restoreMax - restoreMin)) or 0
        local remainingStress = ADS_Workshop.getRepairRemainingStress(
            ctx,
            ADS_Workshop.WORK_CATEGORIES.COMPONENT_REPAIR
        )
        -- Poor repair (F2b): the failure goes away, most of the stress stays.
        procedure.badRepair = M.rollBadRepair(ctx, vehicle, definition)
        if procedure.badRepair then
            local config = ADS_Config.MAINTENANCE.BAD_REPAIR or {}
            local low = math.clamp(tonumber(config.REMAINING_STRESS_MIN) or 0.5, 0, 1)
            local high = math.clamp(tonumber(config.REMAINING_STRESS_MAX) or 0.9, low, 1)
            remainingStress = math.max(remainingStress, low + math.random() * (high - low))
            restore = 0
        end
        return vehicle:repairADSComponent(procedure.targetId, {
            remainingStress = remainingStress,
            restoreResource = restore,
            badRepair = procedure.badRepair
        })
    end,
    getLogServiceType = function(procedure)
        return AdvancedDamageSystem.STATUS.REPAIR
    end
})

--- Physical part demand of a normalized procedure. All workshops share
--- this descriptor; only self-service currently requires an actual box.
function M.getProcedurePartRequirement(procedure)
    if procedure.type == M.PROCEDURE_TYPES.REPLACE_COMPONENT
        or procedure.type == M.PROCEDURE_TYPES.INSTALL_COMPONENT then
        return {componentId = procedure.targetId, quantity = 1,
            tier = ADS_Utils.getNameByValue(AdvancedDamageSystem.PART_TYPES,
                procedure.partType or AdvancedDamageSystem.PART_TYPES.OEM),
            partBoxId = procedure.partBoxId}
    elseif procedure.type == M.PROCEDURE_TYPES.REPLACE_CONSUMABLE then
        local config = ADS_Config.SPARE_PARTS_BOX
        for _, part in ipairs(config.CONSUMABLE_PARTS or {}) do
            if part.id == procedure.targetId then
                return {componentId = procedure.targetId, quantity = 1,
                    tier = ADS_Utils.getNameByValue(config.CONSUMABLE_PART_QUALITIES,
                        procedure.consumableQuality or "ORIGINAL")}
            end
        end
    end
    return nil
end

M.registerProcedureType(M.PROCEDURE_TYPES.REPLACE_COMPONENT, {
    priority = 10,
    getCategory = function(procedure)
        return ADS_Workshop.WORK_CATEGORIES.COMPONENT_REPLACEMENT
    end,
    normalize = function(procedure)
        procedure.partType = procedure.partType or AdvancedDamageSystem.PART_TYPES.OEM
    end,
    validate = function(vehicle, procedure, ctx)
        if ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isSelfService ~= nil
            and ADS_PlayerWorkshop.isSelfService(ctx) then
            return false, "selfServiceUseDismantleInstall"
        end
        local definition = ADS_Components.getComponentDefinition(procedure.targetId)
        if definition == nil
            or ADS_Components.getComponentState(vehicle, procedure.targetId) == nil then
            return false, "componentNotFound"
        end
        if ADS_Utils.getNameByValue(AdvancedDamageSystem.PART_TYPES, procedure.partType) == nil then
            return false, "invalidPartType"
        end
        return true
    end,
    getRequirements = function(vehicle, procedure)
        local definition = ADS_Components.getComponentDefinition(procedure.targetId)
        return {
            category = ADS_Workshop.WORK_CATEGORIES.COMPONENT_REPLACEMENT,
            tools = M.getComponentRequiredTools(definition, "replacement", vehicle),
            serviceClass = getComponentServiceClass(definition, "replacement"),
            operation = "replacement",
            parts = M.getProcedurePartRequirement(procedure),
            -- Swapping a part is mechanical work, an electrical one too: only
            -- the repair of electronics needs the electrician (F2).
            trade = ADS_Workshop.TRADES.MECHANICAL,
            features = {}
        }
    end,
    quote = function(vehicle, procedure, ctx)
        -- The replacement splits into the part and the labor share; the part
        -- share is the shared part price (M.getPartPrice) of the requested
        -- part type in this workshop.
        return M.getComponentReplacementQuote(vehicle, procedure.targetId, procedure.partType, ctx)
    end,
    apply = function(vehicle, workOrder, procedure, ctx, orderVehicle)
        orderVehicle = orderVehicle or vehicle
        local partState, _, partCost
        if ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.procedureUsesPhysicalPart ~= nil
            and ADS_PlayerWorkshop.procedureUsesPhysicalPart(ctx, orderVehicle, procedure) then
            partState, _, partCost = ADS_PlayerWorkshop.getProcedurePartState(orderVehicle, workOrder, procedure)
            if partState == nil then
                return false
            end
        end
        collectResolvedBreakdownIds(vehicle, procedure)
        local replaced = vehicle:replaceADSComponent(procedure.targetId, procedure.partType, {
            partState = partState,
            defectMultiplier = ADS_Workshop.getInstallDefectMultiplier(
                ctx,
                ADS_Workshop.WORK_CATEGORIES.COMPONENT_REPLACEMENT
            )
        })
        if replaced and (tonumber(partCost) or 0) > 0 then
            procedure.stockCost = math.max(tonumber(procedure.stockCost) or 0, 0) + partCost
        end
        return replaced
    end,
    getLogServiceType = function(procedure)
        return AdvancedDamageSystem.STATUS.REPAIR
    end
})

M.registerProcedureType(M.PROCEDURE_TYPES.DISMANTLE_COMPONENT, {
    priority = 15,
    getCategory = function(procedure)
        return ADS_Workshop.WORK_CATEGORIES.COMPONENT_REPLACEMENT
    end,
    validate = function(vehicle, procedure, ctx)
        if ADS_PlayerWorkshop == nil or ADS_PlayerWorkshop.isSelfService == nil
            or not ADS_PlayerWorkshop.isSelfService(ctx) then
            return false, "selfServiceOnly"
        end
        local definition = ADS_Components.getComponentDefinition(procedure.targetId)
        local state = ADS_Components.getComponentState(vehicle, procedure.targetId)
        if definition == nil or state == nil then
            return false, "componentNotFound"
        end
        if state.installed == false then
            return false, "componentAlreadyDismantled"
        end
        if M.isServiceTargetRunning(vehicle) then
            return false, "engineRunning"
        end
        return true
    end,
    getRequirements = function(vehicle, procedure)
        local definition = ADS_Components.getComponentDefinition(procedure.targetId)
        return {
            category = ADS_Workshop.WORK_CATEGORIES.COMPONENT_REPLACEMENT,
            tools = M.getComponentRequiredTools(definition, "replacement", vehicle),
            serviceClass = getComponentServiceClass(definition, "replacement"),
            operation = "replacement",
            trade = ADS_Workshop.TRADES.MECHANICAL,
            features = {}
        }
    end,
    quote = function(vehicle, procedure, ctx)
        local share = ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.getDismantleTimeShare ~= nil
            and ADS_PlayerWorkshop.getDismantleTimeShare() or 0.45
        return M.getComponentReplacementQuote(vehicle, procedure.targetId,
            AdvancedDamageSystem.PART_TYPES.OEM, ctx, {laborMultiplier = share, partMultiplier = 0})
    end,
    apply = function(vehicle, workOrder, procedure, ctx)
        if vehicle.dismantleADSComponent == nil then
            return false
        end
        collectResolvedBreakdownIds(vehicle, procedure)
        local ok, removedSnapshot = vehicle:dismantleADSComponent(procedure.targetId)
        if not ok then
            return false
        end
        if ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.spawnDismantledComponentBox ~= nil then
            ADS_PlayerWorkshop.spawnDismantledComponentBox(vehicle, procedure.targetId, removedSnapshot)
        end
        return true
    end,
    getLogServiceType = function(procedure)
        return AdvancedDamageSystem.STATUS.REPAIR
    end
})

M.registerProcedureType(M.PROCEDURE_TYPES.INSTALL_COMPONENT, {
    priority = 12,
    getCategory = function(procedure)
        return ADS_Workshop.WORK_CATEGORIES.COMPONENT_REPLACEMENT
    end,
    normalize = function(procedure)
        procedure.partType = procedure.partType or AdvancedDamageSystem.PART_TYPES.OEM
    end,
    validate = function(vehicle, procedure, ctx)
        if ADS_PlayerWorkshop == nil or ADS_PlayerWorkshop.isSelfService == nil
            or not ADS_PlayerWorkshop.isSelfService(ctx) then
            return false, "selfServiceOnly"
        end
        local definition = ADS_Components.getComponentDefinition(procedure.targetId)
        local state = ADS_Components.getComponentState(vehicle, procedure.targetId)
        if definition == nil or state == nil then
            return false, "componentNotFound"
        end
        if state.installed ~= false then
            return false, "componentAlreadyInstalled"
        end
        if M.isServiceTargetRunning(vehicle) then
            return false, "engineRunning"
        end
        if ADS_Utils.getNameByValue(AdvancedDamageSystem.PART_TYPES, procedure.partType) == nil then
            return false, "invalidPartType"
        end
        return true
    end,
    getRequirements = function(vehicle, procedure)
        local definition = ADS_Components.getComponentDefinition(procedure.targetId)
        return {
            category = ADS_Workshop.WORK_CATEGORIES.COMPONENT_REPLACEMENT,
            tools = M.getComponentRequiredTools(definition, "replacement", vehicle),
            serviceClass = getComponentServiceClass(definition, "replacement"),
            operation = "replacement",
            parts = M.getProcedurePartRequirement(procedure),
            trade = ADS_Workshop.TRADES.MECHANICAL,
            features = {}
        }
    end,
    quote = function(vehicle, procedure, ctx)
        local share = ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.getInstallTimeShare ~= nil
            and ADS_PlayerWorkshop.getInstallTimeShare() or 0.55
        return M.getComponentReplacementQuote(vehicle, procedure.targetId,
            procedure.partType, ctx, {laborMultiplier = share, partMultiplier = 0})
    end,
    apply = function(vehicle, workOrder, procedure, ctx)
        local partState, boxTier, partCost
        if ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.usesPhysicalParts(ctx, vehicle) then
            partState, boxTier, partCost = ADS_PlayerWorkshop.getProcedurePartState(vehicle, workOrder, procedure)
            if partState == nil then
                return false
            end
        end
        local installPartType = boxTier ~= nil and AdvancedDamageSystem.PART_TYPES[boxTier] or procedure.partType
        procedure.partType = installPartType
        collectResolvedBreakdownIds(vehicle, procedure)
        local replaced = vehicle:replaceADSComponent(procedure.targetId, installPartType, {
            partState = partState,
            defectMultiplier = ADS_Workshop.getInstallDefectMultiplier(
                ctx,
                ADS_Workshop.WORK_CATEGORIES.COMPONENT_REPLACEMENT
            )
        })
        if replaced and (tonumber(partCost) or 0) > 0 then
            procedure.stockCost = math.max(tonumber(procedure.stockCost) or 0, 0) + partCost
        end
        return replaced
    end,
    getLogServiceType = function(procedure)
        return AdvancedDamageSystem.STATUS.REPAIR
    end
})

M.registerProcedureType(M.PROCEDURE_TYPES.TOP_UP_FLUID, {
    priority = 33,
    getCategory = function(procedure)
        return ADS_Workshop.WORK_CATEGORIES.FLUID
    end,
    normalize = function(procedure)
        procedure.consumableQuality = M.normalizeConsumableQuality(
            procedure.consumableQuality
        )
    end,
    validate = function(vehicle, procedure, ctx)
        if procedure.consumableQuality == nil then
            return false, "invalidConsumableQuality"
        end
        local state = ADS_Consumables.getConsumableState(vehicle, procedure.targetId)
        if state == nil
            or not ADS_Consumables.isConsumableApplicable(vehicle, procedure.targetId)
            or state.level == nil
            or ADS_Consumables.FLUID_KEYS[procedure.targetId] ~= true then
            return false, "fluidNotFound"
        elseif not ADS_Consumables.canTopUpFluid(vehicle, procedure.targetId) then
            return false, "fluidTopUpNotRequired"
        end
        return true
    end,
    getRequirements = function(vehicle, procedure)
        return {
            category = ADS_Workshop.WORK_CATEGORIES.FLUID,
            serviceClass = "basic",
            operation = "topUp",
            trade = ADS_Workshop.TRADES.MECHANICAL,
            features = {}
        }
    end,
    quote = quoteConsumableProcedure,
    apply = function(vehicle, workOrder, procedure)
        return vehicle:topUpFluid(procedure.targetId, procedure.consumableQuality)
    end,
    getLogServiceType = function(procedure)
        return AdvancedDamageSystem.STATUS.MAINTENANCE
    end
})

M.registerProcedureType(M.PROCEDURE_TYPES.REPLACE_FLUID, {
    priority = 32,
    getCategory = function(procedure)
        return ADS_Workshop.WORK_CATEGORIES.FLUID
    end,
    normalize = function(procedure)
        procedure.consumableQuality = M.normalizeConsumableQuality(
            procedure.consumableQuality
        )
    end,
    validate = function(vehicle, procedure, ctx)
        if procedure.consumableQuality == nil then
            return false, "invalidConsumableQuality"
        end
        if ADS_Consumables.getConsumableState(vehicle, procedure.targetId) == nil
            or not ADS_Consumables.isConsumableApplicable(vehicle, procedure.targetId)
            or ADS_Consumables.FLUID_KEYS[procedure.targetId] ~= true then
            return false, "fluidNotFound"
        end
        return true
    end,
    getRequirements = function(vehicle, procedure)
        return {
            category = ADS_Workshop.WORK_CATEGORIES.FLUID,
            serviceClass = getConsumableServiceClass(procedure.targetId),
            operation = "replace",
            trade = ADS_Workshop.TRADES.MECHANICAL,
            features = {}
        }
    end,
    quote = quoteConsumableProcedure,
    apply = function(vehicle, workOrder, procedure, ctx)
        -- The old fluid goes to waste drums or the storekeeper (ADS_UsedFluids);
        -- dealer and mobile workshops dispose of it themselves.
        local _, capacity, level = ADS_Consumables.getFluidRoomLiters(vehicle, procedure.targetId)
        local success = vehicle:replaceFluid(procedure.targetId, procedure.consumableQuality)
        if success and ADS_UsedFluids ~= nil then
            local key = ADS_Consumables.getFluidMaterialKey ~= nil
                and ADS_Consumables.getFluidMaterialKey(vehicle, procedure.targetId) or procedure.targetId
            ADS_UsedFluids.disposeServiceFluidServer(vehicle, key, capacity * level, ctx)
        end
        return success
    end,
    getLogServiceType = function(procedure)
        return AdvancedDamageSystem.STATUS.MAINTENANCE
    end
})

M.registerProcedureType(M.PROCEDURE_TYPES.REPLACE_CONSUMABLE, {
    priority = 31,
    getCategory = function(procedure)
        return ADS_Workshop.WORK_CATEGORIES.CONSUMABLE
    end,
    normalize = function(procedure)
        procedure.consumableQuality = M.normalizeConsumableQuality(
            procedure.consumableQuality
        )
    end,
    validate = function(vehicle, procedure, ctx)
        if procedure.consumableQuality == nil then
            return false, "invalidConsumableQuality"
        end
        if ADS_Consumables.getConsumableState(vehicle, procedure.targetId) == nil
            or not ADS_Consumables.isConsumableApplicable(vehicle, procedure.targetId)
            or ADS_Consumables.REPLACEABLE_KEYS[procedure.targetId] ~= true
            or ADS_Consumables.FLUID_KEYS[procedure.targetId] == true then
            return false, "consumableNotFound"
        end
        return true
    end,
    getRequirements = function(vehicle, procedure)
        return {
            category = ADS_Workshop.WORK_CATEGORIES.CONSUMABLE,
            serviceClass = getConsumableServiceClass(procedure.targetId),
            operation = "replace",
            parts = M.getProcedurePartRequirement(procedure),
            trade = ADS_Workshop.TRADES.MECHANICAL,
            features = {}
        }
    end,
    quote = quoteConsumableProcedure,
    apply = function(vehicle, workOrder, procedure)
        -- An issued part must either be fitted or returned by cancellation.
        -- A zero stock cost alone can also mean a prepaid purchase.
        if procedure.stockPartState ~= nil or procedure.stockPartPosition ~= nil then
            return ADS_Consumables.installWorkshopPart(vehicle, workOrder, procedure)
        end
        return vehicle:replaceADSConsumable(procedure.targetId, procedure.consumableQuality)
    end,
    getLogServiceType = function(procedure)
        return AdvancedDamageSystem.STATUS.MAINTENANCE
    end
})

M.registerProcedureType(M.PROCEDURE_TYPES.LUBRICATE, {
    priority = 34,
    getCategory = function(procedure)
        return ADS_Workshop.WORK_CATEGORIES.LUBRICATION
    end,
    normalize = function(procedure, vehicle)
        if procedure.targetId == "implementChainLubrication" then
            procedure.consumableQuality = "PREMIUM"
            return
        end
        local quality = procedure.consumableQuality
        if quality == nil and (procedure.targetId == "ptoLubrication" or procedure.targetId == "hitchLubrication"
            or (ADS_Consumables.getHarvestLubricationComponent ~= nil
                and ADS_Consumables.getHarvestLubricationComponent(vehicle, procedure.targetId) ~= nil)) then
            quality = ADS_Consumables.getRecommendedGreaseType(procedure.targetId, vehicle)
        end
        -- Other existing procedures retain the Original default.
        procedure.consumableQuality = M.normalizeConsumableQuality(quality)
    end,
    validate = function(vehicle, procedure, ctx)
        if procedure.consumableQuality == nil then
            return false, "invalidConsumableQuality"
        end
        local target, attachmentId = M.getLubricationTarget(vehicle, procedure.targetId, procedure.attachmentId)
        if target == nil then return false, "lubricationPointNotFound" end
        local state = ADS_Consumables.getConsumableState(target, procedure.targetId)
        if state == nil
            or not ADS_Consumables.isConsumableApplicable(target, procedure.targetId)
            or ADS_Consumables.LUBRICATION_KEYS[procedure.targetId] ~= true
            or state.level == nil then
            return false, "lubricationPointNotFound"
        elseif (tonumber(state.level) or 1) >= 1 then
            return false, "lubricationAlreadyFull"
        end
        procedure.attachmentId = attachmentId
        return true
    end,
    getRequirements = function(vehicle, procedure)
        return {
            category = ADS_Workshop.WORK_CATEGORIES.LUBRICATION,
            serviceClass = getConsumableServiceClass(procedure.targetId),
            operation = "lubricate",
            trade = ADS_Workshop.TRADES.MECHANICAL,
            features = {}
        }
    end,
    quote = quoteConsumableProcedure,
    apply = function(vehicle, workOrder, procedure, ctx)
        local target, attachmentId = M.getLubricationTarget(vehicle, procedure.targetId, procedure.attachmentId)
        if target == nil or attachmentId ~= procedure.attachmentId then return false end
        if M.isFrontLoaderLubrication(vehicle, procedure) and ADS_PlayerWorkshop ~= nil
            and ADS_PlayerWorkshop.takeProcedureStock ~= nil then
            return ADS_PlayerWorkshop.takeProcedureStock(ctx, vehicle, procedure, function()
                return target:lubricateADSPoint(procedure.targetId, procedure.consumableQuality)
            end)
        end
        return target:lubricateADSPoint(procedure.targetId, procedure.consumableQuality)
    end,
    getLogServiceType = function(procedure)
        return AdvancedDamageSystem.STATUS.MAINTENANCE
    end
})

M.registerProcedureType(M.PROCEDURE_TYPES.TIGHTEN_FASTENERS, {
    priority = 35,
    getCategory = function(procedure)
        return ADS_Workshop.WORK_CATEGORIES.CONSUMABLE
    end,
    validate = function(vehicle, procedure, ctx)
        local state = ADS_Consumables.getConsumableState(vehicle, procedure.targetId)
        if state == nil
            or not ADS_Consumables.isConsumableApplicable(vehicle, procedure.targetId)
            or ADS_Consumables.FASTENERS_KEYS == nil
            or ADS_Consumables.FASTENERS_KEYS[procedure.targetId] ~= true
            or state.level == nil then
            return false, "consumableNotFound"
        elseif (tonumber(state.level) or 1) >= 1 then
            return false, "fastenersAlreadyTight"
        end
        return true
    end,
    getRequirements = function(vehicle, procedure)
        return {
            category = ADS_Workshop.WORK_CATEGORIES.CONSUMABLE,
            serviceClass = getConsumableServiceClass(procedure.targetId),
            operation = "tighten",
            trade = ADS_Workshop.TRADES.MECHANICAL,
            features = {}
        }
    end,
    quote = quoteConsumableProcedure,
    apply = function(vehicle, workOrder, procedure)
        return vehicle:tightenADSFasteners(procedure.targetId)
    end,
    getLogServiceType = function(procedure)
        return AdvancedDamageSystem.STATUS.MAINTENANCE
    end
})

M.registerProcedureType(M.PROCEDURE_TYPES.ADDITIONAL_WORK, {
    priority = 50,
    getCategory = function(procedure)
        return ADS_Workshop.WORK_CATEGORIES.ADDITIONAL_WORK
    end,
    validate = function(vehicle, procedure, ctx)
        if M.getAdditionalWorkDefinition(procedure.targetId) == nil then
            return false, "additionalWorkNotFound"
        end
        local unavailableReason, unavailableArgs = M.getAdditionalWorkUnavailableReason(vehicle, procedure.targetId)
        if unavailableReason ~= nil then
            return false, unavailableReason, unavailableArgs
        elseif M.isAdditionalWorkActive(vehicle, procedure.targetId) then
            return false, "additionalWorkAlreadyActive"
        end
        return true
    end,
    getRequirements = function(vehicle, procedure)
        -- The operation is the section of the work (body, engine,
        -- transmission), so a workshop type can limit whole sections.
        local definition = M.getAdditionalWorkDefinition(procedure.targetId)
        return {
            category = ADS_Workshop.WORK_CATEGORIES.ADDITIONAL_WORK,
            serviceClass = "additionalWork",
            operation = definition ~= nil and definition.section or "additionalWork",
            trade = getAdditionalWorkTrade(definition),
            features = {M.ADDITIONAL_WORKS_FEATURE},
            -- Workshop types without the feature say where the works are done.
            featureReason = "additionalWorksNotOffered"
        }
    end,
    quote = function(vehicle, procedure, ctx)
        local quote, errorCode = M.getAdditionalWorkQuote(vehicle, procedure.targetId, ctx)
        if quote == nil then
            return nil, errorCode
        end
        return {
            price = quote.price,
            materialPrice = quote.materialPrice,
            partPrice = quote.partPrice or 0,
            laborPrice = quote.laborPrice,
            laborHours = quote.hours,
            duration = quote.duration
        }
    end,
    apply = function(vehicle, workOrder, procedure, ctx)
        return M.applyAdditionalWork(vehicle, procedure.targetId, ctx)
    end,
    getLogServiceType = function(procedure)
        return AdvancedDamageSystem.STATUS.MAINTENANCE
    end
})

-- The vanilla repaint is not migrated into a work order procedure yet and
-- keeps rejecting with the historical error code.
M.registerProcedureType(M.PROCEDURE_TYPES.REPAINT, {
    priority = 40,
    getCategory = function(procedure)
        return ADS_Workshop.WORK_CATEGORIES.ADDITIONAL_WORK
    end,
    validate = function(vehicle, procedure, ctx)
        return false, "unsupportedProcedure"
    end,
    getRequirements = function(vehicle, procedure)
        return {
            category = ADS_Workshop.WORK_CATEGORIES.ADDITIONAL_WORK,
            serviceClass = "additionalWork",
            operation = "additionalWork",
            trade = ADS_Workshop.TRADES.BODY,
            features = {}
        }
    end,
    quote = function(vehicle, procedure, ctx)
        return nil, "unsupportedProcedure"
    end,
    apply = function(vehicle, workOrder, procedure)
        return false
    end,
    getLogServiceType = function(procedure)
        return AdvancedDamageSystem.STATUS.MAINTENANCE
    end
})

-- The quote price never drops below zero, so a discount larger than the base
-- price is only applied up to the floor. The line sum always matches the
-- actually applied adjustment: the discount lines are shrunk from the last
-- one backwards and each trimmed line keeps its requestedAmount for display.
local function reconcilePriceLines(lines, appliedAdjustment)
    local total = 0
    for _, line in ipairs(lines) do
        total = total + (tonumber(line.amount) or 0)
    end
    local shortfall = (tonumber(appliedAdjustment) or 0) - total
    for index = #lines, 1, -1 do
        if shortfall <= 0 then
            break
        end
        local line = lines[index]
        local amount = tonumber(line.amount) or 0
        if amount < 0 then
            local take = math.min(-amount, shortfall)
            line.requestedAmount = line.requestedAmount or amount
            line.amount = amount + take
            shortfall = shortfall - take
        end
    end
end

--- The single entry point for procedure quotes. Returns:
---   {allowed, reason, procedure,          -- normalized copy
---    category, requirements,
---    price, materialPrice, partPrice, laborPrice, laborHours,
---    workHours,                           -- ms of work in hours, for the UI
---    duration,                            -- ms of work
---    lines}                               -- quote adjuster lines
--- The quote is priced whenever the price is computable, even for blocked
--- positions, so the UI can show the price of unavailable work. The options
--- table carries selected order options to quote adjusters.
local function quoteProcedure(vehicle, descriptor, workshopTypeOrCtx, options, recoveryEstimate)
    local quote = {
        allowed = false,
        reason = nil,
        reasonArgs = nil,
        blockedByWorkshop = false,
        procedure = normalizeProcedureDescriptor(descriptor),
        category = nil,
        requirements = {},
        price = nil,
        materialPrice = 0,
        partPrice = 0,
        laborPrice = 0,
        laborHours = 0,
        workHours = 0,
        duration = 0,
        lines = {},
        options = type(options) == "table" and options or {}
    }
    if M.getVehicleSpec(vehicle) == nil
        or (vehicle.spec_AdvancedDamageSystemImplement ~= nil and not M.isWorkshopVehicle(vehicle)) then
        quote.reason = "invalidVehicle"
        return quote
    end

    local handler = procedureTypeHandlers[quote.procedure.type]
    if handler == nil then
        quote.reason = "invalidProcedureType"
        return quote
    end
    if handler.normalize ~= nil then
        handler.normalize(quote.procedure, vehicle)
    end
    local ctx = ADS_Workshop.resolveContext(workshopTypeOrCtx, vehicle)
    local target = M.getComponentProcedureTarget(vehicle, quote.procedure)

    quote.category = handler.getCategory ~= nil
        and handler.getCategory(quote.procedure) or nil
    quote.requirements = handler.getRequirements ~= nil
        and handler.getRequirements(target or vehicle, quote.procedure) or {}
    if quote.requirements.category == nil then
        quote.requirements.category = quote.category
    end

    -- A listed UEY vehicle and an unapproved repair contract outrank every
    -- other refusal: until the purchase or the customer's approval, the only
    -- answer the player should see is that only an inspection is allowed.
    -- Then the intrinsic procedure checks, then the workshop rules.
    local valid, reason, reasonArgs = true, nil, nil
    if quote.procedure.type ~= M.PROCEDURE_TYPES.INSPECTION
        and ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then
        valid, reason = false, "vehicleForSale"
        quote.blockedByWorkshop = true
    elseif quote.procedure.type ~= M.PROCEDURE_TYPES.INSPECTION
        and ADS_RepairContracts ~= nil and ADS_RepairContracts.isWorkLocked ~= nil
        and ADS_RepairContracts.isWorkLocked(vehicle) then
        valid, reason = false, ADS_RepairContracts.WORK_LOCK_REASON
        quote.blockedByWorkshop = true
    elseif target ~= nil and target ~= vehicle and (M.isUnderService(target)
        or (ADS_RepairContracts ~= nil and ADS_RepairContracts.isWorkLocked ~= nil
            and ADS_RepairContracts.isWorkLocked(target))) then
        valid, reason = false, M.isUnderService(target) and "vehicleAlreadyServiced" or ADS_RepairContracts.WORK_LOCK_REASON
    elseif target == nil then
        valid, reason = false, "componentNotFound"
    elseif handler.validate ~= nil then
        valid, reason, reasonArgs = handler.validate(target, quote.procedure, ctx, recoveryEstimate)
    end
    -- Replacement, dismantling and installation must share availability.
    if valid == true and quote.requirements.category == ADS_Workshop.WORK_CATEGORIES.COMPONENT_REPLACEMENT then
        local component = ADS_Components.getComponentDefinition(quote.procedure.targetId)
        if component ~= nil and component.workshop ~= nil and component.workshop.replacementAllowed == false then
            valid, reason = false, "workshopServiceUnavailable"
        end
    end
    if valid == true then
        local ruleOk, ruleReason, ruleReasonArgs = ADS_Workshop.checkProcedure(
            ctx,
            vehicle,
            quote.procedure,
            quote.requirements,
            quote.options
        )
        if ruleOk ~= true then
            valid, reason, reasonArgs = false, ruleReason, ruleReasonArgs
            quote.blockedByWorkshop = true
        end
    end

    local baseQuote, quoteReason = nil, nil
    if handler.quote ~= nil and target ~= nil then
        baseQuote, quoteReason = handler.quote(target, quote.procedure, ctx)
    end
    if baseQuote == nil then
        if valid == true then
            valid, reason = false, quoteReason or "calculationFailed"
        end
    else
        quote.price = math.max(tonumber(baseQuote.price) or 0, 0)
        quote.materialPrice = math.max(tonumber(baseQuote.materialPrice) or 0, 0)
        quote.partPrice = math.max(tonumber(baseQuote.partPrice) or 0, 0)
        quote.laborPrice = math.max(tonumber(baseQuote.laborPrice) or 0, 0)
        quote.laborHours = math.max(tonumber(baseQuote.laborHours) or 0, 0)
        -- The trade specialist of the workshop scales the work time.
        quote.duration = math.max(
            (tonumber(baseQuote.duration) or 0) * ADS_Workshop.getTradeDurationMultiplier(
                ctx,
                quote.requirements.trade
            ),
            1000
        )
        for key, value in pairs(baseQuote) do
            if quote[key] == nil then
                quote[key] = value
            end
        end
        -- A part taken from a parts box was paid when the box was bought:
        -- the player, and the own workshop when sourced from storage (C3).
        if quote.requirements.parts ~= nil and ADS_PlayerWorkshop ~= nil
            and ADS_PlayerWorkshop.usesPhysicalParts ~= nil
            and ADS_PlayerWorkshop.usesPhysicalParts(ctx, vehicle) then
            local canBuyMissing = ADS_PlayerWorkshop.canBuyMissingParts ~= nil
                and ADS_PlayerWorkshop.canBuyMissingParts(ctx, vehicle)
            local fromStorage = not canBuyMissing
            if canBuyMissing then
                if options ~= nil and options.procedureFromStorage ~= nil then
                    fromStorage = options.procedureFromStorage == true
                else
                    local _, _, results = ADS_PlayerWorkshop.checkOrderParts(
                        vehicle,
                        {quote.procedure},
                        options ~= nil and options.partsInventory or nil,
                        {ctx = ctx, allowMissing = true}
                    )
                    fromStorage = results ~= nil and results[1] ~= nil and results[1].fromStorage == true
                end
            end
            if fromStorage then
                local boxed = quote.partPrice
                if quote.category == ADS_Workshop.WORK_CATEGORIES.CONSUMABLE then
                    boxed = boxed + quote.materialPrice
                    quote.materialPrice = 0
                end
                quote.partPrice = 0
                quote.price = math.max(quote.price - boxed, 0)
            end
        end
        -- Fluids, grease, chain oil, battery and air filter come from workshop storage
        -- when available (D1); in STORAGE_FIRST missing materials are bought.
        if quote.requirements.parts == nil and ADS_PlayerWorkshop ~= nil
            and ADS_PlayerWorkshop.usesStockMaterials ~= nil
            and ADS_PlayerWorkshop.isStockProcedure(quote.procedure)
            and ADS_PlayerWorkshop.usesStockMaterials(ctx, vehicle) then
            local canBuyMissing = ADS_PlayerWorkshop.canBuyMissingParts ~= nil
                and ADS_PlayerWorkshop.canBuyMissingParts(ctx, vehicle)
            local fromStorage = not canBuyMissing
            if canBuyMissing then
                if options ~= nil and options.stockFromStorage ~= nil then
                    fromStorage = options.stockFromStorage == true
                else
                    local need = ADS_PlayerWorkshop.getStockNeed(vehicle, quote.procedure, ctx)
                    local inv = options ~= nil and options.partsInventory or ADS_PlayerWorkshop.scanParts(vehicle, ctx)
                    local mode = ADS_PlayerWorkshop.getUsedPartsMode ~= nil
                        and ADS_PlayerWorkshop.getUsedPartsMode(ctx) or nil
                    fromStorage = need == nil
                        or ADS_PlayerWorkshop.getStockAmount(need, inv, mode) >= need.amount - 0.01
                end
            end
            if fromStorage then
                local material = tonumber(quote.materialPrice) or 0
                quote.materialPrice = 0
                quote.price = math.max(quote.price - material, 0)
            end
        end
    end

    -- Adjuster lines are added after the category rounding; the price never
    -- drops below zero. When the price floor cuts into the adjustment, the
    -- lines are reconciled with the actually applied amount.
    if quote.price ~= nil then
        local lines = ADS_Workshop.collectQuoteAdjustmentLines(
            ctx,
            vehicle,
            quote.procedure,
            quote,
            options
        )
        local basePrice = quote.price
        local adjustment = 0
        for _, line in ipairs(lines) do
            adjustment = adjustment + (tonumber(line.amount) or 0)
        end
        quote.price = math.max(basePrice + adjustment, 0)
        reconcilePriceLines(lines, quote.price - basePrice)
        quote.lines = lines
    end

    -- laborHours is the paid norm for the labor price; workHours is the real
    -- work time the schedule and the UI countdown follow.
    quote.workHours = math.max(tonumber(quote.duration) or 0, 0) / 3600000

    quote.allowed = valid == true
    quote.reason = valid == true and nil or reason
    quote.reasonArgs = valid == true and nil or reasonArgs
    return quote
end

function M.quoteProcedure(vehicle, descriptor, workshopTypeOrCtx, options)
    return quoteProcedure(vehicle, descriptor, workshopTypeOrCtx, options)
end

--- Read-only dealer estimate of current component failures, using the current
--- synchronized warranty record. Does not refresh warranty or create an order.
--- Returns {basePrice, warrantyCoverage, totalPrice, components}; basePrice is
--- before warranty but includes other quote adjustments. Each component row
--- carries componentId, procedure, the same price fields, allowed and reason.
--- Rows are sorted by component id; several failures of one component need one
--- procedure. Unrepairable components use the covered part tier or OEM.
--- Workshop access restrictions do not prevent pricing; allowed/reason on each
--- row describe availability. Returns nil, reason for an unsupported, excluded,
--- for-sale or unpriceable vehicle, never a misleading partial/zero estimate.
--- A healthy vehicle returns zero totals. No consumables or order-level charges.
--- Consumers that need a fixed contract value must store their own snapshot.
function M.getVehicleRepairEstimate(vehicle)
    if vehicle == nil or M.getVehicleSpec(vehicle) == nil
        or vehicle.getActiveBreakdowns == nil then
        return nil, "invalidVehicle"
    end
    if vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded() then
        return nil, "adsExcluded"
    end
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then
        return nil, "vehicleForSale"
    end

    local componentIds, seen = {}, {}
    for breakdownId, breakdown in pairs(vehicle:getActiveBreakdowns() or {}) do
        local componentId = type(breakdown) == "table" and breakdown.componentId or nil
        if componentId ~= nil and not seen[componentId]
            and ADS_VehiclePerformance.isComponentBreakdown(breakdownId) then
            seen[componentId] = true
            componentIds[#componentIds + 1] = componentId
        end
    end
    table.sort(componentIds)

    local result = {basePrice = 0, warrantyCoverage = 0, totalPrice = 0, components = {}}
    local ctx = ADS_Workshop.resolveContext(AdvancedDamageSystem.WORKSHOP.DEALER, vehicle)
    for _, componentId in ipairs(componentIds) do
        local quote = M.getComponentRecoveryQuote(vehicle, componentId, ctx)
        if quote.price == nil or (not quote.allowed and not quote.blockedByWorkshop) then
            return nil, quote.reason or "calculationFailed"
        end

        local coverage = 0
        for _, line in ipairs(quote.lines or {}) do
            if ADS_Warranty ~= nil and line.id == ADS_Warranty.PRICE_LINE_ID then
                coverage = coverage - (tonumber(line.amount) or 0)
            end
        end
        local price = math.max(tonumber(quote.price) or 0, 0)
        local row = {
            componentId = componentId,
            procedure = quote.procedure,
            basePrice = price + coverage,
            warrantyCoverage = coverage,
            totalPrice = price,
            allowed = quote.allowed,
            reason = quote.reason
        }
        result.components[#result.components + 1] = row
        result.basePrice = result.basePrice + row.basePrice
        result.warrantyCoverage = result.warrantyCoverage + row.warrantyCoverage
        result.totalPrice = result.totalPrice + row.totalPrice
    end
    return result
end

--- One source for repair/replacement selection in failure and preventive
--- return estimates. Quotes never apply work or reset the assessment period.
function M.getComponentRecoveryQuote(vehicle, componentId, workshopTypeOrCtx)
    local descriptor = {type = M.PROCEDURE_TYPES.REPAIR_COMPONENT, targetId = componentId}
    -- This read-only valuation is never selected by a descriptor or order option.
    local _, physicalDamage = M.hasConfirmedComponentFault(vehicle, componentId)
    local quote = quoteProcedure(vehicle, descriptor, workshopTypeOrCtx, nil, physicalDamage
        or ADS_Components.getComponentMaintenanceAssessment(vehicle, componentId).requiresRepair)
    if quote.reason == "repairNotAllowed" then
        local coveredPartType
        if ADS_Warranty ~= nil then
            local _, _, partType = ADS_Warranty.getActiveCoverage(vehicle, componentId)
            coveredPartType = partType
        end
        descriptor.type = M.PROCEDURE_TYPES.REPLACE_COMPONENT
        descriptor.partType = coveredPartType or AdvancedDamageSystem.PART_TYPES.OEM
        quote = M.quoteProcedure(vehicle, descriptor, workshopTypeOrCtx)
    end
    return quote
end

-- ==========================================================
--                   CONFIRMED DATA MODEL
-- ==========================================================

-- The workshop never presents live internal values. It shows the last
-- results the player actually obtained: measurements from completed
-- inspections and confirmations from successfully finished work. Each
-- confirmed value keeps its source, so precision, inspection level and age
-- stay available per node and per meter.

M.CONFIRMED_SOURCE_KINDS = {
    INSPECTION = "inspection",
    WORK = "work",
    LIVE = "live"
}

function M.getInspectionRecheckHours()
    local maintenanceConfig = ADS_Config ~= nil and ADS_Config.MAINTENANCE or nil
    return math.max(tonumber(
        maintenanceConfig ~= nil
            and maintenanceConfig.INSPECTION_RECHECK_OPERATING_HOURS
    ) or 0.1, 0)
end

-- The first record of every vehicle is the hidden baseline created at
-- initialization. It anchors the log and the ownership cost calculations and
-- acts as the initial confirmed state that can only age from there.
local function isBaselineLogEntry(entry)
    if entry == nil or entry.type ~= AdvancedDamageSystem.STATUS.INSPECTION then
        return false
    end
    local procedureType = entry.procedureType
    if procedureType ~= nil and procedureType ~= "" then
        return false
    end
    if entry.inspectionSnapshot ~= nil and entry.inspectionSnapshot ~= "" then
        return false
    end
    return ADS_Utils.normalizeBoolValue(entry.isVisible, true) == false
end

local function isConfirmedLogEntry(entry)
    if entry == nil or entry.isCompleted == false then
        return false
    end
    -- The tractor receipt does not measure its similarly named components.
    if entry.attachmentId ~= nil and entry.attachmentId ~= "" then return false end
    if entry.isManualService == true then
        local procedureType = entry.procedureType
        if procedureType ~= M.PROCEDURE_TYPES.TOP_UP_FLUID
            and procedureType ~= M.PROCEDURE_TYPES.LUBRICATE
            and procedureType ~= M.PROCEDURE_TYPES.TIGHTEN_FASTENERS
            and procedureType ~= M.PROCEDURE_TYPES.REPLACE_FLUID
            and procedureType ~= M.PROCEDURE_TYPES.REPLACE_CONSUMABLE then
            return false
        end
        if entry.servicedConsumables == nil
            or entry.servicedConsumables[entry.targetId] == nil then
            return false
        end
    end
    if ADS_Utils.normalizeBoolValue(entry.isLegacyEntry, false) then
        return false
    end
    if not ADS_Utils.normalizeBoolValue(entry.isVisible, true) then
        return isBaselineLogEntry(entry)
    end
    return true
end

-- The initialization record is a full data source but is intentionally kept
-- out of the service history list.
function M.getBaselineLogEntry(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    local entry = spec ~= nil and spec.maintenanceLog ~= nil
        and spec.maintenanceLog[1] or nil
    if isBaselineLogEntry(entry) then
        return entry
    end
    return nil
end

local function getConfirmedEntryOperatingHours(entry)
    if entry ~= nil and entry.isManualService == true then
        return tonumber(entry.operatingHours) or 0
    end
    local conditionData = entry ~= nil and entry.conditionData or nil
    return conditionData ~= nil
        and (tonumber(conditionData.operatingHours) or 0) or 0
end

local function getObservationTime(date, dayTime)
    date = date or {}
    return ((tonumber(date.year) or 0) * 512 + (tonumber(date.month) or 0) * 32
        + (tonumber(date.day) or 0)) * 24 + (tonumber(dayTime) or 0) / 3600000
end

local function createConfirmedSource(entry, kind)
    return {
        kind = kind,
        entry = entry,
        entryId = entry ~= nil and entry.id or nil,
        level = entry ~= nil
            and math.floor(tonumber(entry.inspectionLevel) or 0) or 0,
        operatingHours = getConfirmedEntryOperatingHours(entry),
        date = entry ~= nil and entry.date or nil,
        time = getObservationTime(entry ~= nil and entry.date or nil),
        procedureType = entry ~= nil and entry.procedureType or nil,
        targetId = entry ~= nil and entry.targetId or nil
    }
end

local function createLiveSource()
    return {
        kind = M.CONFIRMED_SOURCE_KINDS.LIVE,
        entry = nil,
        entryId = nil,
        level = 0,
        operatingHours = nil,
        date = nil
    }
end

local function isConfirmedInspectionEntry(entry)
    if entry == nil then
        return false
    end
    -- Empty strings appear after a save/load or network round trip of entries
    -- that predate the procedureType field, so they are treated as unset.
    local procedureType = entry.procedureType
    if procedureType == nil or procedureType == "" then
        if entry.type ~= AdvancedDamageSystem.STATUS.INSPECTION then
            return false
        end
        if isBaselineLogEntry(entry) then
            return true
        end
        return entry.inspectionSnapshot ~= nil
            and entry.inspectionSnapshot ~= ""
    end
    return procedureType == M.PROCEDURE_TYPES.INSPECTION
end

local function createConfirmedRecord()
    return {
        fields = {},
        sources = {},
        lastSource = nil
    }
end

local function isNewerSource(source, previous, ignorePrecision)
    if previous == nil or (previous.origin == "initial" and previous.entryId == 0) then return true end
    local hoursDelta = (source.operatingHours or 0) - (previous.operatingHours or 0)
    -- Log entries and the stream can round the odometer to different precision.
    if math.abs(hoursDelta) > 0.0001 then return hoursDelta > 0 end
    local timeDelta = (source.time or 0) - (previous.time or 0)
    if timeDelta ~= 0 then return timeDelta > 0 end
    local function rank(observation)
        return KNOWLEDGE_PRECISION[observation.precision] or (M.isConfirmedSourceExact(observation) and 3 or 2)
    end
    if not ignorePrecision and rank(source) ~= rank(previous) then return rank(source) > rank(previous) end
    return (source.order or source.entryId or 0) >= (previous.order or previous.entryId or 0)
end

local function updateConfirmedRecord(record, source, fields, compareSources)
    local updated = false
    for field, value in pairs(fields or {}) do
        if not compareSources or isNewerSource(source, record.sources[field]) then
            record.fields[field] = value
            record.sources[field] = source
            updated = true
        end
    end
    if updated and (not compareSources or isNewerSource(source, record.lastSource)) then
        record.lastSource = source
    end
end

--- Freshness of one confirmation source relative to the vehicle counter.
function M.getConfirmedSourceFreshness(source, currentOperatingHours, recheckHours)
    if source == nil then
        return { state = nil, elapsedHours = nil, stale = false }
    end
    if source.kind == M.CONFIRMED_SOURCE_KINDS.LIVE then
        return { state = M.FRESHNESS.CHECKED, elapsedHours = 0, stale = false }
    end
    local elapsedHours = math.max(
        (tonumber(currentOperatingHours) or 0)
            - (tonumber(source.operatingHours) or 0),
        0
    )
    local stale = elapsedHours > (
        tonumber(recheckHours) or M.getInspectionRecheckHours()
    )
    return {
        state = stale and M.FRESHNESS.STALE or M.FRESHNESS.CHECKED,
        elapsedHours = elapsedHours,
        stale = stale
    }
end

-- A player-visible symptom, such as an active overheat warning, marks the
-- affected system as needing a fresh check. Only runtime signals the game
-- already shows in the HUD or in a side notification are used, so the mark
-- never exposes a hidden diagnosis.
local function collectSymptomRecheckSystems(vehicle, report)
    local spec = M.getVehicleSpec(vehicle)
    local factors = ADS_Config ~= nil and ADS_Config.FACTORS or nil
    if spec == nil or factors == nil then
        return
    end
    local engineOverheat = factors.ENGINE_OVERHEAT
    local engineTemperature = tonumber(spec.engineTemperature)
    if engineTemperature ~= nil and engineOverheat ~= nil then
        local threshold = (tonumber(engineOverheat.TEMPERATURE_THRESHOLD) or 95)
            + (tonumber(engineOverheat.WARNING_TEMPERATURE_OFFSET) or 5)
        if engineTemperature >= threshold then
            report.recheckSystems.cooling = true
        end
    end
    local transmissionOverheat = factors.TRANSMISSION_OVERHEAT
    local transmissionTemperature = tonumber(spec.transmissionTemperature)
    if transmissionTemperature ~= nil and transmissionOverheat ~= nil then
        local threshold = (tonumber(transmissionOverheat.TEMPERATURE_THRESHOLD)
            or 95) + 5
        if transmissionTemperature >= threshold then
            report.recheckSystems.transmission = true
        end
    end
end

-- Installing a new part changes the aggregate condition, and the work entry
-- stores the post-procedure reading. That reading is the workshop's own
-- confirmation of the resulting vehicle condition, so it supersedes the
-- older inspection value. Repairs and consumable work do not change the
-- aggregate, so they never replace it.
local function getWorkConfirmedCondition(entry)
    if entry == nil
        or (entry.procedureType ~= M.PROCEDURE_TYPES.REPLACE_COMPONENT
            and entry.procedureType ~= M.PROCEDURE_TYPES.INSTALL_COMPONENT) then
        return nil
    end
    return tonumber(entry.conditionData ~= nil
        and entry.conditionData.condition or nil)
end

--- A confirmation is exact when the source measured the value directly: a
--- completed procedure or the full diagnostics. The lower inspection levels
--- carry rounded readings and never count as exact.
function M.isConfirmedSourceExact(source)
    if source == nil then
        return false
    end
    return source.kind == M.CONFIRMED_SOURCE_KINDS.WORK
        or source.level >= M.INSPECTION_LEVELS.COMPONENTS
end

function M.isConfirmedFieldExact(record, field)
    local source = record ~= nil and record.sources ~= nil
        and record.sources[field] or nil
    return M.isConfirmedSourceExact(source)
end

local function applyConfirmedWork(entry, procedureType, breakdowns,
    consumables, components)
    -- Old manual receipts may contain incidental vehicle snapshots. Only the
    -- explicit, target-only work result is allowed to update confirmed data.
    local conditionData = entry ~= nil and (entry.isManualService == true
        and {consumables = entry.servicedConsumables} or entry.conditionData) or nil
    local targetId = entry ~= nil and entry.targetId or nil
    if conditionData == nil or targetId == nil or targetId == "" then
        return
    end
    local source = createConfirmedSource(entry, M.CONFIRMED_SOURCE_KINDS.WORK)
    source.origin = "work"
    if procedureType == M.PROCEDURE_TYPES.REPAIR_COMPONENT
        or procedureType == M.PROCEDURE_TYPES.REPLACE_COMPONENT
        or procedureType == M.PROCEDURE_TYPES.DISMANTLE_COMPONENT
        or procedureType == M.PROCEDURE_TYPES.INSTALL_COMPONENT then
        for _, breakdownId in ipairs(conditionData.selectedBreakdowns or {}) do
            breakdowns[breakdownId] = nil
        end
    end

    if procedureType == M.PROCEDURE_TYPES.REPLACE_COMPONENT
        or procedureType == M.PROCEDURE_TYPES.INSTALL_COMPONENT then
        local state = conditionData.components ~= nil
            and conditionData.components[targetId] or nil
        if state ~= nil then
            local record = components[targetId] or createConfirmedRecord()
            components[targetId] = record
            updateConfirmedRecord(record, source, state)
        end
    elseif procedureType == M.PROCEDURE_TYPES.REPAIR_COMPONENT then
        -- A repair removes the resolved faults and reduces the accumulated
        -- stress to what the workshop quality leaves (the recorded state after
        -- the work). It does not create a new resource measurement, so the
        -- previous confirmed resource keeps its own source and age.
        local state = conditionData.components ~= nil
            and conditionData.components[targetId] or nil
        local record = components[targetId] or createConfirmedRecord()
        components[targetId] = record
        updateConfirmedRecord(record, source, {
            stress = state ~= nil and tonumber(state.stress) or 0.0
        })
    elseif procedureType == M.PROCEDURE_TYPES.TOP_UP_FLUID
        or procedureType == M.PROCEDURE_TYPES.LUBRICATE
        or procedureType == M.PROCEDURE_TYPES.TIGHTEN_FASTENERS then
        -- The achieved level is confirmed; the quality assessment stays with
        -- the last inspection that actually measured it.
        local state = conditionData.consumables ~= nil
            and conditionData.consumables[targetId] or nil
        if state ~= nil and state.level ~= nil then
            local record = consumables[targetId] or createConfirmedRecord()
            consumables[targetId] = record
            local updatedFields = { level = state.level }
            if procedureType == M.PROCEDURE_TYPES.TIGHTEN_FASTENERS then
                updatedFields.lastReplacementOperatingHours = state.lastReplacementOperatingHours
            end
            updateConfirmedRecord(record, source, updatedFields)
        end
    elseif procedureType == M.PROCEDURE_TYPES.REPLACE_FLUID
        or procedureType == M.PROCEDURE_TYPES.REPLACE_CONSUMABLE then
        local state = conditionData.consumables ~= nil
            and conditionData.consumables[targetId] or nil
        if state ~= nil then
            local record = consumables[targetId] or createConfirmedRecord()
            consumables[targetId] = record
            updateConfirmedRecord(record, source, state)
        end
    end

    return getWorkConfirmedCondition(entry), source
end

-- The baseline entry has no inspection snapshot. Its stored condition data
-- becomes the initial confirmed state at reduced precision; hidden faults are
-- never promoted from it.
local function buildBaselineSnapshot(entry)
    local conditionData = entry ~= nil and entry.conditionData or nil
    if conditionData == nil or entry.unknownHistory == true then
        return nil
    end
    local breakdowns = {}
    for breakdownId, breakdown in pairs(conditionData.activeBreakdowns or {}) do
        if type(breakdown) == "table" and breakdown.isVisible == true then
            breakdowns[breakdownId] = ADS_Utils.deepCopy(breakdown)
        end
    end
    return {
        level = 0,
        condition = conditionData.condition,
        service = conditionData.service,
        breakdowns = breakdowns,
        consumables = conditionData.consumables,
        components = conditionData.components
    }
end

local function createObservationSource(vehicle, origin, level, precision, entry)
    local env = g_currentMission ~= nil and g_currentMission.environment or nil
    local date = entry ~= nil and entry.date or (env ~= nil and env.currentPeriod ~= nil
        and env.currentYear ~= nil and {day = env.currentDayInPeriod or 1, month = env.currentPeriod,
            year = env.currentYear} or nil)
    local source = {kind = KNOWLEDGE_KINDS[origin], origin = origin, level = level or 0,
        date = date, time = getObservationTime(date, env ~= nil and env.dayTime or nil),
        operatingHours = getServiceCounterOperatingHours(vehicle), precision = precision,
        entryId = entry ~= nil and entry.id or nil, procedureType = entry ~= nil and entry.procedureType or nil,
        order = entry ~= nil and entry.id or #(M.getVehicleSpec(vehicle).maintenanceLog or {}) + 0.5}
    source.precision = precision or (M.isConfirmedSourceExact(source) and "exact" or "diagnostic")
    return source
end

local function rememberFields(vehicle, domain, id, fields, source)
    local spec = M.getVehicleSpec(vehicle)
    local knowledge = spec.inspectionKnowledge or {}
    spec.inspectionKnowledge = knowledge
    local changed = false
    for field, value in pairs(fields or {}) do
        local valueType = type(value)
        if valueType == "number" or valueType == "string" or valueType == "boolean" then
            local key = getKnowledgeKey(domain, id, field)
            local previous = knowledge[key]
            if isNewerSource(source, previous ~= nil and previous.source or nil, domain == "coverage") then
                knowledge[key] = {domain = domain, id = id, field = field, value = value, source = source}
                changed = true
            end
        end
    end
    if changed then
        spec.inspectionKnowledgePayload = nil
        spec.inspectionKnowledgeRevision = (spec.inspectionKnowledgeRevision or 0) + 1
    end
    return changed
end

local function rememberInspection(vehicle, snapshot, source)
    local coverage = snapshot.scope or {}
    if snapshot.scope == nil then
        for componentId in pairs(M.getVehicleSpec(vehicle).components or {}) do coverage[componentId] = true end
    end
    local faultsByComponent = {}
    for id, fault in pairs(snapshot.breakdowns or {}) do
        if fault.componentId ~= nil then
            local faults = faultsByComponent[fault.componentId] or {}
            faults[id] = fault
            faultsByComponent[fault.componentId] = faults
        end
    end
    for componentId in pairs(coverage) do
        rememberFields(vehicle, "coverage", componentId,
            {breakdowns = ADS_Utils.serializeBreakdowns(faultsByComponent[componentId] or {})}, source)
    end
    for id, fields in pairs(snapshot.components or {}) do
        rememberFields(vehicle, "components", id, getInspectedComponentFields(fields, source.level), source)
    end
    for id, fields in pairs(snapshot.consumables or {}) do
        rememberFields(vehicle, "consumables", id, fields, source)
    end
    rememberFields(vehicle, "vehicle", "vehicle", {condition = snapshot.condition, service = snapshot.service}, source)
end

-- Reuse exactly the target selection of the history report, including its
-- level-only work results and fault removals. No incidental snapshot fields.
local function rememberCompletedEntry(vehicle, entry)
    if not vehicle.isServer or not isConfirmedLogEntry(entry) then return end
    local snapshot = deserializeInspectionSnapshot(entry.inspectionSnapshot)
    if snapshot ~= nil then
        rememberInspection(vehicle, snapshot, createObservationSource(vehicle,
            snapshot.scope ~= nil and "zone" or "order", snapshot.level, nil, entry))
    elseif entry.procedureType ~= nil then
        local consumables, components = {}, {}
        local condition = applyConfirmedWork(entry, entry.procedureType, {}, consumables, components)
        local source = createObservationSource(vehicle, "work", 0, nil, entry)
        for id, record in pairs(consumables) do rememberFields(vehicle, "consumables", id, record.fields, source) end
        for id, record in pairs(components) do rememberFields(vehicle, "components", id, record.fields, source) end
        rememberFields(vehicle, "vehicle", "vehicle", {condition = condition}, source)
        local lifecycleChanged = false
        local types = M.PROCEDURE_TYPES
        if entry.targetId ~= nil and (entry.procedureType == types.REPAIR_COMPONENT
            or entry.procedureType == types.REPLACE_COMPONENT or entry.procedureType == types.INSTALL_COMPONENT
            or entry.procedureType == types.DISMANTLE_COMPONENT) then
            local removedIds = entry.conditionData ~= nil and entry.conditionData.selectedBreakdowns or {}
            for _, id in ipairs(removedIds) do
                lifecycleChanged = rememberFields(vehicle, "breakdowns", id, {present = false}, source) or lifecycleChanged
            end
            local spec = M.getVehicleSpec(vehicle)
            local previous = (spec.inspectionKnowledge or {})[getKnowledgeKey("components", entry.targetId, "visualFinding")]
            if previous ~= nil and previous.value ~= false and (entry.procedureType ~= types.REPAIR_COMPONENT or #removedIds > 0) then
                local stillVisible = false
                for _, finding in ipairs(ADS_ServicePoints.getVisualFindings(vehicle)) do
                    if finding.componentId == entry.targetId and finding.textKey == previous.value then stillVisible = true end
                end
                if not stillVisible then
                    lifecycleChanged = rememberFields(vehicle, "components", entry.targetId, {visualFinding = false}, source)
                        or lifecycleChanged
                end
            end
        end
        if not lifecycleChanged and next(consumables) == nil and next(components) == nil and condition == nil then return end
    else
        return
    end
    M.raiseDirty(vehicle)
end

-- The compact report only records its completion date.
function M.recordImplementPreShiftInspection(vehicle)
    if ADS_ImplementState == nil or not ADS_ImplementState.isStandaloneServiceImplement(vehicle)
        or not vehicle.isServer then return false end

    local env = g_currentMission ~= nil and g_currentMission.environment or nil
    local key = ADS_WorkshopState.getVehicleKey(vehicle)
    if key == nil or env == nil or env.currentPeriod == nil or env.currentYear == nil then return false end

    local day = env.currentDayInPeriod or 1
    local month = env.currentPeriod
    local year = env.currentYear
    local previous = M.getLastInspectionDate(vehicle)
    if previous ~= nil and previous.day == day and previous.month == month and previous.year == year then
        return true
    end
    return ADS_WorkshopState.update(IMPLEMENT_INSPECTION_STATE, key, function(record)
        record.date = {day = day, month = month, year = year}
    end)
end

-- Pre-shift carries no hidden component state. Fluid level and visible quality
-- are recorded as non-exact readings; other points keep their verbal class.
-- Geometry supplies the whitelist and applicability; findings are resolved
-- from the very same external symptom list that the local inspection shows.
function M.recordPreShiftInspection(vehicle, pointId)
    if vehicle == nil or not vehicle.isServer or M.getVehicleSpec(vehicle) == nil then return false end
    if type(pointId) ~= "string" then return false end
    local verbal = createObservationSource(vehicle, "preShift", 0, "verbal")
    local changed = false
    local attachmentChanged = false
    local function rememberPoint(id)
        if ADS_ServicePoints.getInspectionFluidOffset(vehicle, id) ~= nil then
            -- Fluids are recorded as readings, like any other inspection: the
            -- workshop shows the exact level and a 5-segment quality bar (the
            -- pre-shift source is never exact). Quality hidden by a low level
            -- in the plaque is not confirmed.
            local _, _, _, visibleQuality = ADS_ServicePoints.getVisualFluidReading(vehicle, id)
            local state = (M.getVehicleSpec(vehicle).consumables or {})[id] or {}
            local dipstick = ADS_Utils.shallowCopy(verbal)
            dipstick.precision = "dipstick"
            local levelChanged = rememberFields(vehicle, "consumables", id, {level = tonumber(state.level)}, dipstick)
            local qualityChanged = visibleQuality ~= nil
                and rememberFields(vehicle, "consumables", id, {quality = tonumber(state.quality)}, verbal) or false
            return levelChanged or qualityChanged
        end
        if ADS_ServicePoints.getInspectionPointOffset(vehicle, id) == nil then return false end
        local value = ADS_ServicePoints.getVisualPointCondition(vehicle, id, false)
        if id == "hydraulicOilFilter" then
            local state = (M.getVehicleSpec(vehicle).consumables or {})[id] or {}
            return rememberFields(vehicle, "consumables", id, {installed = state.installed ~= false}, verbal)
        end
        if id == "radiator" or id == "airIntake" then
            return rememberFields(vehicle, "exterior", id, {clogging = value}, verbal)
        end
        local field = id == "airFilter" and "clogging" or id == "battery" and "health" or "level"
        return rememberFields(vehicle, "consumables", id, {[field] = value}, verbal)
    end
    if pointId == "" then
        if ADS_Mowers ~= nil and ADS_Mowers.getProfile(vehicle) ~= nil then
            changed = rememberPoint("gearOil") or changed
            if vehicle.spec_AdvancedDamageSystem ~= nil then
                changed = rememberPoint("implementJointLubrication") or changed
                changed = rememberPoint("implementChainLubrication") or changed
                changed = rememberPoint("implementFasteners") or changed
            else
                changed = rememberPoint("hydraulicOil") or changed
                changed = rememberPoint("hydraulicOilFilter") or changed
            end
        end
        if vehicle.spec_AdvancedDamageSystemImplement ~= nil then
            if ADS_Headers ~= nil and ADS_Headers.getProfile(vehicle) ~= nil then
                for _, id in ipairs(ADS_ServicePoints.HEADER_FLUID_KEYS) do changed = rememberPoint(id) or changed end
                changed = rememberPoint("hydraulicOilFilter") or changed
            end
            for _, id in ipairs(ADS_ServicePoints.LUBRICATION_POINT_KEYS) do changed = rememberPoint(id) or changed end
            for _, id in ipairs(ADS_ServicePoints.IMPLEMENT_FASTENERS_KEYS or {}) do
                changed = rememberPoint(id) or changed
            end
        else
            for _, id in ipairs(ADS_ServicePoints.DRAIN_KEYS) do changed = rememberPoint(id) or changed end
            for _, id in ipairs(ADS_ServicePoints.INSPECTION_POINT_KEYS) do changed = rememberPoint(id) or changed end
            local loader = ADS_ImplementState ~= nil and ADS_ImplementState.getAttachedFrontLoader ~= nil
                and ADS_ImplementState.getAttachedFrontLoader(vehicle) or nil
            if loader ~= nil then
                attachmentChanged = M.recordPreShiftInspection(loader, "implementJointLubrication")
            end
            local header = M.getWorkshopHeader(vehicle)
            if header ~= nil then
                attachmentChanged = M.recordPreShiftInspection(header, "") or attachmentChanged
            end
        end
    elseif not pointId:find("^finding:") then
        changed = rememberPoint(pointId)
    end
    if pointId == "" or pointId:find("^finding:") then
        local seen = {}
        for _, finding in ipairs(ADS_ServicePoints.getVisualFindings(vehicle)) do
            if pointId == "" or pointId == "finding:" .. finding.componentId then
                seen[finding.componentId] = true
                changed = rememberFields(vehicle, "components", finding.componentId,
                    {visualFinding = finding.textKey}, verbal) or changed
            end
        end
        for _, previous in pairs(M.getVehicleSpec(vehicle).inspectionKnowledge or {}) do
            if previous.field == "visualFinding" and previous.value ~= false and not seen[previous.id]
                and (pointId == "" or pointId == "finding:" .. previous.id) then
                changed = rememberFields(vehicle, "components", previous.id, {visualFinding = false}, verbal) or changed
            end
        end
    end
    if changed then M.raiseDirty(vehicle) end
    return changed or attachmentChanged
end

function M.getRecordedPointSource(vehicle, id)
    local spec = M.getVehicleSpec(vehicle)
    local knowledge = spec ~= nil and spec.inspectionKnowledge or nil
    if knowledge == nil then return nil end
    local fields = {"level", "quality", "health", "clogging"}
    local source = nil
    for _, field in ipairs(fields) do
        local observation = knowledge[getKnowledgeKey("consumables", id, field)]
        if observation ~= nil and isNewerSource(observation.source, source) then source = observation.source end
    end
    return source
end

local function mergeKnowledge(spec, consumables, components, exterior, breakdowns, coverage, fullCoverage)
    local removals = {}
    for _, observation in pairs(spec.inspectionKnowledge or {}) do
        local domain, id, field = observation.domain, observation.id, observation.field
        local source, value = observation.source, observation.value
        if source.entry == nil and source.entryId ~= nil and source.entryId > 0 and spec.maintenanceLog ~= nil then
            local log = spec.maintenanceLog
            -- A migrated implement may have a baseline with ID 0 before the existing entries.
            local offset = log[1] ~= nil and log[1].id == 0 and 1 or 0
            local entry = log[source.entryId]
            if offset == 1 and (entry == nil or entry.id ~= source.entryId) then
                entry = log[source.entryId + offset]
            end
            if entry ~= nil and entry.id == source.entryId then source.entry = entry end
        end
        local records = (domain == "consumables" and consumables) or (domain == "components" and components)
            or (domain == "exterior" and exterior)
        if records then
            local record = records[id] or createConfirmedRecord()
            records[id] = record
            updateConfirmedRecord(record, source, {[field] = value}, true)
        elseif domain == "coverage" and isNewerSource(source, coverage[id] or fullCoverage, true) then
            coverage[id] = source
            for faultId, fault in pairs(breakdowns) do
                if fault.breakdown.componentId == id and isNewerSource(source, fault.source, true) then
                    breakdowns[faultId] = nil
                end
            end
            for faultId, fault in pairs(ADS_Utils.deserializeBreakdowns(value)) do
                breakdowns[faultId] = {breakdown = fault, source = source, present = true}
            end
        elseif domain == "breakdowns" then
            removals[id] = source
        end
    end
    for id, removal in pairs(removals) do
        if breakdowns[id] ~= nil and isNewerSource(removal, breakdowns[id].source) then breakdowns[id] = nil end
    end
end

-- A supplied entry list describes a historical record; live symptoms must
-- never be added to it, even when the vehicle has changed since that visit.
local function buildConfirmedData(vehicle, logEntries)
    local spec = M.getVehicleSpec(vehicle)
    local report = {
        hasInspection = false,
        hasData = false,
        inspectionStale = false,
        recheckHours = M.getInspectionRecheckHours(),
        currentOperatingHours = logEntries ~= nil
            and getConfirmedEntryOperatingHours(logEntries[#logEntries])
            or getServiceCounterOperatingHours(vehicle),
        latestInspection = nil,
        recheckSystems = {},
        items = {
            breakdowns = {},
            consumables = {},
            components = {},
            exterior = {}
        },
        legacyBreakdowns = {},
        legacyConsumables = {},
        legacyComponents = {}
    }
    if spec == nil then
        return report
    end

    local breakdowns = {}
    local consumables = {}
    local components = {}
    local condition = nil
    local conditionSource = nil
    local service = nil
    local serviceSource = nil
    -- The latest inspection that looked at each component: a full inspection
    -- covers all of them, a zone inspection only its scope.
    local coverage = {}
    local fullCoverage = nil

    for _, entry in ipairs(logEntries or spec.maintenanceLog or {}) do
        if isConfirmedLogEntry(entry) then
            local procedureType = entry.procedureType
            if isConfirmedInspectionEntry(entry) then
                local snapshot = deserializeInspectionSnapshot(
                    entry.inspectionSnapshot
                )
                local isBaseline = false
                if snapshot == nil and isBaselineLogEntry(entry) then
                    snapshot = buildBaselineSnapshot(entry)
                    isBaseline = snapshot ~= nil
                end
                if snapshot ~= nil then
                    local source = createConfirmedSource(
                        entry,
                        M.CONFIRMED_SOURCE_KINDS.INSPECTION
                    )
                    source.origin = isBaseline and "initial" or (snapshot.scope ~= nil and "zone" or "order")
                    local snapshotLevel = tonumber(snapshot.level) or source.level
                    source.level = source.level > 0
                        and math.min(source.level, snapshotLevel) or snapshotLevel
                    local scope = snapshot.scope
                    local measuredPerformance = scope == nil or snapshot.performanceMeasured
                    if measuredPerformance or logEntries ~= nil then
                        local inspection = {
                            entry = entry,
                            snapshot = snapshot,
                            source = source,
                            level = source.level,
                            date = entry.date,
                            operatingHours = source.operatingHours,
                            inspectionType = entry.optionOne
                        }
                        -- The workshop report keeps its vehicle-wide confirmation
                        -- separate from the performance readings of completed zone scans.
                        if scope == nil or logEntries ~= nil then
                            report.hasInspection = true
                            report.latestInspection = inspection
                        end
                        if measuredPerformance then
                            report.latestPerformanceInspection = inspection
                        end
                    end
                    if scope == nil then
                        -- A completed inspection is a full fault sweep: it
                        -- confirms which known faults still exist.
                        breakdowns = {}
                        coverage = {}
                        fullCoverage = source
                    else
                        -- A zone inspection sweeps the faults of its scope.
                        for breakdownId, record in pairs(breakdowns) do
                            local componentId = record.breakdown ~= nil
                                and record.breakdown.componentId or nil
                            if componentId ~= nil and scope[componentId] == true then
                                breakdowns[breakdownId] = nil
                            end
                        end
                        for componentId in pairs(scope) do
                            coverage[componentId] = source
                        end
                    end
                    for breakdownId, breakdown in pairs(snapshot.breakdowns or {}) do
                        breakdowns[breakdownId] = {
                            breakdown = ADS_Utils.deepCopy(breakdown),
                            source = source,
                            present = true
                        }
                    end
                    -- All consumables use the same confirmation and precision
                    -- rules at visual and standard depth. Components below
                    -- still require their own inspection depth.
                    local measurementLevel = source.level
                    if isBaseline or measurementLevel >= M.INSPECTION_LEVELS.BREAKDOWNS then
                        for consumableId, state in pairs(snapshot.consumables or {}) do
                            local record = consumables[consumableId] or createConfirmedRecord()
                            consumables[consumableId] = record
                            updateConfirmedRecord(record, source, state)
                        end
                    end
                    if isBaseline
                        or measurementLevel >= M.INSPECTION_LEVELS.CONSUMABLES then
                        for componentId, state in pairs(snapshot.components or {}) do
                            local record = components[componentId]
                                or createConfirmedRecord()
                            components[componentId] = record
                            updateConfirmedRecord(record, source, getInspectedComponentFields(state, measurementLevel))
                        end
                        if snapshot.condition ~= nil then
                            condition = snapshot.condition
                            conditionSource = source
                        end
                        if snapshot.service ~= nil then
                            service = snapshot.service
                            serviceSource = source
                        end
                    end
                end
            elseif procedureType ~= nil and procedureType ~= "" then
                local workCondition, workSource = applyConfirmedWork(
                    entry,
                    procedureType,
                    breakdowns,
                    consumables,
                    components
                )
                if workCondition ~= nil then
                    condition = workCondition
                    conditionSource = workSource
                end
            end
        end
    end

    local exterior = report.items.exterior
    if logEntries == nil then
        -- The old out-of-band snapshot has no date. Use it only to fill missing fields.
        local fallback = report.latestInspection == nil and deserializeInspectionSnapshot(spec.lastInspectionSnapshot) or nil
        if fallback ~= nil and fallback.scope == nil then
            local source = createConfirmedSource(nil, M.CONFIRMED_SOURCE_KINDS.INSPECTION)
            source.level = fallback.level
            if condition == nil and fallback.condition ~= nil then condition, conditionSource = fallback.condition, source end
            if service == nil and fallback.service ~= nil then service, serviceSource = fallback.service, source end
            for _, pair in ipairs({{consumables, fallback.consumables}, {components, fallback.components}}) do
                for id, fields in pairs(pair[2] or {}) do
                    local record = pair[1][id] or createConfirmedRecord()
                    pair[1][id] = record
                    for field, value in pairs(fields) do
                        if record.sources[field] == nil then updateConfirmedRecord(record, source, {[field] = value}, true) end
                    end
                end
            end
        end
        mergeKnowledge(spec, consumables, components, exterior, breakdowns, coverage, fullCoverage)
        local knowledge = spec.inspectionKnowledge or {}
        local observedCondition = knowledge[getKnowledgeKey("vehicle", "vehicle", "condition")]
        local observedService = knowledge[getKnowledgeKey("vehicle", "vehicle", "service")]
        if observedCondition ~= nil and isNewerSource(observedCondition.source, conditionSource) then
            condition, conditionSource = observedCondition.value, observedCondition.source
        end
        if observedService ~= nil and isNewerSource(observedService.source, serviceSource) then
            service, serviceSource = observedService.value, observedService.source
        end
    end

    -- Faults visible on the vehicle right now are player knowledge even when
    -- they appeared after the last inspection. Hidden faults are intentionally
    -- not promoted into the report.
    for breakdownId, breakdown in pairs(logEntries == nil
        and vehicle:getActiveBreakdowns() or {}) do
        if type(breakdown) == "table" and breakdown.isVisible == true then
            breakdowns[breakdownId] = {
                breakdown = ADS_Utils.deepCopy(breakdown),
                source = createLiveSource(),
                present = true
            }
        end
    end

    if logEntries == nil then
        collectSymptomRecheckSystems(vehicle, report)
    end

    local currentOperatingHours = report.currentOperatingHours
    local recheckHours = report.recheckHours
    local staleObservations = 0
    local function resolveFreshness(source)
        return M.getConfirmedSourceFreshness(
            source,
            currentOperatingHours,
            recheckHours
        )
    end

    for breakdownId, record in pairs(breakdowns) do
        record.freshness = resolveFreshness(record.source)
        report.items.breakdowns[breakdownId] = record
        report.legacyBreakdowns[breakdownId] = record.breakdown
    end
    for _, record in pairs(exterior) do
        record.freshness = resolveFreshness(record.lastSource)
        if record.freshness.stale then staleObservations = staleObservations + 1 end
    end
    -- Only measured readings can make a consumable row outdated. Bookkeeping
    -- fields (tier index and similar) keep an old source but are never shown as
    -- observations, so they must not overrule a fresh pre-shift reading.
    local measuredConsumableFields = {level = true, quality = true, clogging = true, health = true, charge = true}
    -- A row is judged by the readings it actually shows. The pre-shift check
    -- refreshes only these; secondary fields (battery charge, leftovers of an
    -- old snapshot) keep their own old source and must not overrule it.
    local primaryConsumableFields = {
        motorOil = {level = true, quality = true},
        coolant = {level = true, quality = true},
        transmissionHydraulicOil = {level = true, quality = true},
        hydraulicOil = {level = true, quality = true},
        airFilter = {clogging = true},
        battery = {health = true}
    }
    for consumableId, record in pairs(consumables) do
        record.freshness = resolveFreshness(record.lastSource)
        record.stale = false
        local judged = primaryConsumableFields[consumableId] or measuredConsumableFields
        -- A low fluid level hides the quality class from the pre-shift check, so
        -- quality keeps its old source. A fresh pre-shift level reading then
        -- stands for the row instead of the unobserved quality.
        local levelSource = record.sources.level
        local freshPreShiftLevel = levelSource ~= nil and levelSource.origin == "preShift"
            and not resolveFreshness(levelSource).stale
        for field, source in pairs(record.sources) do
            if judged[field] and not (field == "quality" and freshPreShiftLevel)
                and resolveFreshness(source).stale then
                record.stale = true
                staleObservations = staleObservations + 1
                break
            end
        end
        report.items.consumables[consumableId] = record
        report.legacyConsumables[consumableId] = record.fields
    end
    for componentId, record in pairs(components) do
        record.freshness = resolveFreshness(record.lastSource)
        record.stale = false
        for _, source in pairs(record.sources) do
            if resolveFreshness(source).stale then
                record.stale = true
                staleObservations = staleObservations + 1
                break
            end
        end
        local definition = ADS_Components ~= nil
            and ADS_Components.getComponentDefinition ~= nil
            and ADS_Components.getComponentDefinition(componentId) or nil
        if definition ~= nil
            and report.recheckSystems[definition.systemId] == true then
            record.requiresRecheck = true
        end
        report.items.components[componentId] = record
        report.legacyComponents[componentId] = record.fields
    end
    report.fieldFreshness = staleObservations
    report.coverage = {components = coverage, full = fullCoverage}
    for _, source in pairs(coverage) do
        source.freshness = source.freshness or resolveFreshness(source)
    end
    if fullCoverage ~= nil then
        fullCoverage.freshness = fullCoverage.freshness or resolveFreshness(fullCoverage)
    end

    if report.hasInspection
        or next(exterior) ~= nil
        or next(report.legacyBreakdowns) ~= nil
        or next(report.legacyConsumables) ~= nil
        or next(report.legacyComponents) ~= nil
        or condition ~= nil
        or service ~= nil then
        report.hasData = true
    end

    if report.latestInspection ~= nil then
        local freshness = resolveFreshness(report.latestInspection.source)
        report.latestInspection.elapsedHours = freshness.elapsedHours
        report.latestInspection.stale = freshness.stale == true
        report.inspectionStale = freshness.stale == true
    end

    if report.latestPerformanceInspection ~= nil then
        local freshness = resolveFreshness(report.latestPerformanceInspection.source)
        report.latestPerformanceInspection.elapsedHours = freshness.elapsedHours
        report.latestPerformanceInspection.stale = freshness.stale == true
        if report.latestInspection == nil or not freshness.stale then
            report.inspectionStale = freshness.stale == true
        end
    end

    -- Compatibility view for existing consumers.
    report.level = report.latestInspection ~= nil
        and report.latestInspection.level or 0
    report.entry = report.latestInspection ~= nil
        and report.latestInspection.entry or nil
    report.date = report.latestInspection ~= nil
        and report.latestInspection.date or nil
    report.operatingHours = report.latestInspection ~= nil
        and report.latestInspection.operatingHours or 0
    report.inspectionType = report.latestInspection ~= nil
        and report.latestInspection.inspectionType or nil
    report.breakdowns = next(report.legacyBreakdowns) ~= nil
        and report.legacyBreakdowns or nil
    report.consumables = next(report.legacyConsumables) ~= nil
        and report.legacyConsumables or nil
    report.components = next(report.legacyComponents) ~= nil
        and report.legacyComponents or nil
    report.condition = condition
    report.service = service
    report.conditionSource = conditionSource
    report.serviceSource = serviceSource
    local conditionFreshness = resolveFreshness(conditionSource)
    local serviceFreshness = resolveFreshness(serviceSource)
    report.conditionStale = conditionFreshness.stale == true
    report.serviceStale = serviceFreshness.stale == true
    report.conditionExact = M.isConfirmedSourceExact(conditionSource)
    report.serviceExact = serviceSource ~= nil
        and serviceSource.level >= M.INSPECTION_LEVELS.COMPONENTS
    report.breakdownsStale = false
    report.consumablesStale = false
    report.componentsStale = false
    for _, record in pairs(report.items.breakdowns) do
        report.breakdownsStale = report.breakdownsStale
            or record.freshness.stale == true
    end
    for _, record in pairs(report.items.consumables) do
        report.consumablesStale = report.consumablesStale or record.stale == true
    end
    for _, record in pairs(report.items.components) do
        report.componentsStale = report.componentsStale or record.stale == true
    end
    return report
end

local function getLatestConfirmedMeasurement(vehicle, field)
    local spec = M.getVehicleSpec(vehicle)
    local maintenanceLog = spec ~= nil and spec.maintenanceLog or nil
    if maintenanceLog == nil then
        return nil, nil
    end
    for index = #maintenanceLog, 1, -1 do
        local entry = maintenanceLog[index]
        if isConfirmedLogEntry(entry) then
            if isConfirmedInspectionEntry(entry) then
                local snapshot = deserializeInspectionSnapshot(entry.inspectionSnapshot)
                if snapshot ~= nil and snapshot[field] ~= nil then
                    return snapshot[field], createConfirmedSource(
                        entry,
                        M.CONFIRMED_SOURCE_KINDS.INSPECTION
                    )
                end
                if isBaselineLogEntry(entry) and entry.unknownHistory ~= true then
                    local value = entry.conditionData ~= nil
                        and entry.conditionData[field] or nil
                    if value ~= nil then
                        return value, createConfirmedSource(
                            entry,
                            M.CONFIRMED_SOURCE_KINDS.INSPECTION
                        )
                    end
                end
            elseif field == "condition" then
                local value = getWorkConfirmedCondition(entry)
                if value ~= nil then
                    return value, createConfirmedSource(
                        entry,
                        M.CONFIRMED_SOURCE_KINDS.WORK
                    )
                end
            end
        end
    end
    return nil, nil
end

local function isUsedAirFilterReplacement(vehicle, procedureType, targetId)
    return procedureType == M.PROCEDURE_TYPES.REPLACE_CONSUMABLE and targetId == "airFilter"
        and ADS_Consumables.isUsedAirFilter(ADS_Consumables.getConsumableState(vehicle, targetId))
end

-- attachmentInspection names the entry of an implement inspected on the same
-- visit as "entryId:uniqueId", so the visit's report can show its readings.
local function addProcedureLogEntry(vehicle, workOrder, procedure, inspectionSnapshot, observationOnly, attachmentInspection)
    if isUsedAirFilterReplacement(vehicle, procedure.type, procedure.targetId) then return end
    local inspectionType = getInspectionType(procedure.inspectionLevel)
    local handler = M.getProcedureTypeHandler(procedure.type)
    local serviceType = handler ~= nil and handler.getLogServiceType ~= nil
        and handler.getLogServiceType(procedure)
        or AdvancedDamageSystem.STATUS.MAINTENANCE

    M.addEntryToMaintenanceLog(
        vehicle,
        serviceType,
        inspectionType or procedure.type,
        procedure.partType or procedure.consumableQuality or "NONE",
        false,
        -- Material from the workshop storage was paid when it was bought; the
        -- log keeps its cost with the service (D1).
        observationOnly and 0 or (tonumber(procedure.price) or 0) + math.max(tonumber(procedure.stockCost) or 0, 0),
        true,
        {
            procedureType = procedure.type,
            targetId = procedure.targetId,
            breakdownId = procedure.breakdownId,
            workOrderId = not observationOnly and workOrder.id or nil,
            attachmentId = not observationOnly and inspectionSnapshot == nil and procedure.attachmentId or nil,
            attachmentInspection = attachmentInspection,
            location = workOrder.workshopType or M.getVehicleSpec(vehicle).workshopType,
            inspectionLevel = procedure.inspectionLevel,
            inspectionSnapshot = inspectionSnapshot,
            priceLines = not observationOnly and procedure.priceLines or nil
        }
    )
    local spec = M.getVehicleSpec(vehicle)
    local log = spec.maintenanceLog
    local entry = log[#log]
    if entry ~= nil then
        if not observationOnly then
            entry.receiptSequence = nextReceiptSequence(spec)
            entry.payerFarmId = workOrder.receiptPayerFarmId
            entry.cashAmount = procedure.paid == true and procedure.price or nil
            entry.stockCost = math.max(tonumber(procedure.stockCost) or 0, 0)
        end
        if entry.attachmentId == nil and procedure.resolvedBreakdownIds ~= nil then
            local activeBreakdowns = vehicle:getActiveBreakdowns() or {}
            entry.conditionData.selectedBreakdowns = {}
            for _, breakdownId in ipairs(procedure.resolvedBreakdownIds) do
                if activeBreakdowns[breakdownId] == nil then
                    table.insert(entry.conditionData.selectedBreakdowns, breakdownId)
                end
            end
        end
        if inspectionSnapshot ~= nil then
            local snapshot = deserializeInspectionSnapshot(inspectionSnapshot)
            entry.conditionData.activeBreakdowns = snapshot.breakdowns or {}
            entry.conditionData.condition = snapshot.condition
            entry.conditionData.service = snapshot.service
            entry.conditionData.consumables = snapshot.consumables
            entry.conditionData.components = snapshot.components
            local inspectedBattery = snapshot.consumables ~= nil
                and snapshot.consumables.battery or nil
            entry.conditionData.batterySoc = inspectedBattery ~= nil
                and (tonumber(inspectedBattery.charge)
                    or entry.conditionData.batterySoc) or nil
            entry.conditionData.batteryHealth = inspectedBattery ~= nil
                and (tonumber(inspectedBattery.health)
                    or entry.conditionData.batteryHealth) or nil
        end
        entry.isVisible = true
        rememberCompletedEntry(vehicle, entry)
        if vehicle.isServer and ADS_LogEntrySyncEvent ~= nil then
            ADS_LogEntrySyncEvent.sendToClients(vehicle, entry)
        end
    end
    return entry
end

--- The header or front loader inspected together with its carrier on the visit
--- of a carrier's log entry and the attachment's own entry of that visit, or nil.
function M.getInspectedAttachment(entry)
    local entryId, uniqueId = string.match(entry ~= nil and entry.attachmentInspection or "", "^(%d+):(.+)$")
    local vehicleSystem = g_currentMission ~= nil and g_currentMission.vehicleSystem or nil
    if entryId == nil or vehicleSystem == nil then return nil end
    for _, vehicle in ipairs(vehicleSystem.vehicles or {}) do
        local spec = vehicle.spec_AdvancedDamageSystemImplement
        if spec ~= nil and (spec.serverUniqueId or vehicle.uniqueId) == uniqueId
            and (isFrontLoader(vehicle) or ADS_Headers ~= nil and ADS_Headers.getProfile(vehicle) ~= nil) then
            for _, candidate in ipairs(spec.maintenanceLog or {}) do
                if candidate.id == tonumber(entryId) then return vehicle, candidate end
            end
        end
    end
    return nil
end

local function copyOrderChargeLogLines(lines, nonRefundableOnly)
    local result = {}
    local total = 0
    for _, line in ipairs(lines or {}) do
        if not nonRefundableOnly or line.refundable == false then
            result[#result + 1] = {
                id = line.id,
                labelKey = line.labelKey,
                kind = line.kind,
                amount = tonumber(line.amount) or 0,
                requestedAmount = line.requestedAmount ~= nil
                    and tonumber(line.requestedAmount) or nil
            }
            total = total + (tonumber(line.amount) or 0)
        end
    end
    return result, total
end

local function findOrderChargeLogEntry(vehicle, workOrderId)
    local spec = M.getVehicleSpec(vehicle)
    for index = #(spec ~= nil and spec.maintenanceLog or {}), 1, -1 do
        local entry = spec.maintenanceLog[index]
        if entry.workOrderId == workOrderId
            and entry.procedureType == M.ORDER_CHARGE_LOG_PROCEDURE_TYPE then
            return entry
        end
    end
    return nil
end

local function addOrderChargeLogEntry(vehicle, workOrder)
    local lines, total = copyOrderChargeLogLines(workOrder.orderLines, false)
    if #lines == 0 then
        return nil
    end
    M.addEntryToMaintenanceLog(
        vehicle,
        AdvancedDamageSystem.STATUS.MAINTENANCE,
        M.ORDER_CHARGE_LOG_PROCEDURE_TYPE,
        "NONE",
        false,
        total,
        false,
        {
            procedureType = M.ORDER_CHARGE_LOG_PROCEDURE_TYPE,
            workOrderId = workOrder.id,
            priceLines = lines
        }
    )
    local entry = M.getVehicleSpec(vehicle).lastLogEntry
    if entry ~= nil then
        entry.isVisible = true
        if vehicle.isServer and ADS_LogEntrySyncEvent ~= nil
            and ADS_LogEntrySyncEvent.sendToClients ~= nil then
            ADS_LogEntrySyncEvent.sendToClients(vehicle, entry)
        end
    end
    return entry
end

local function settleCancelledOrderChargeLogEntry(vehicle, workOrder)
    local entry = findOrderChargeLogEntry(vehicle, workOrder.id)
    if entry == nil then
        return
    end
    local lines, total = copyOrderChargeLogLines(workOrder.orderLines, true)
    entry.priceLines = #lines > 0 and lines or nil
    entry.price = total
    entry.isVisible = #lines > 0
    if vehicle.isServer and ADS_LogEntrySyncEvent ~= nil
        and ADS_LogEntrySyncEvent.updateOnClients ~= nil then
        ADS_LogEntrySyncEvent.updateOnClients(vehicle, entry)
    end
end

local function applyWorkOrderProcedure(vehicle, workOrder, procedure)
    local handler = M.getProcedureTypeHandler(procedure.type)
    if handler == nil or handler.apply == nil then
        return false
    end
    local target = M.getComponentProcedureTarget(vehicle, procedure)
    if target == nil then return false end

    -- The workshop context lets a handler apply workshop dependent work
    -- quality (the stress a repair leaves, the defect chance of a part).
    local ctx = ADS_Workshop.resolveContext(
        workOrder.workshopType or M.getVehicleSpec(vehicle).workshopType,
        vehicle
    )
    local removedPart = ADS_PlayerWorkshop ~= nil
        and ADS_PlayerWorkshop.getRemovedProcedurePart(ctx, vehicle, workOrder, procedure) or nil
    local success, inspectionResult = handler.apply(target, workOrder, procedure, ctx, vehicle)
    if not success then
        return false
    end
    if removedPart ~= nil then
        local sold = ADS_OwnWorkshop ~= nil and ADS_OwnWorkshop.sellRemovedPartServer ~= nil
            and ADS_OwnWorkshop.sellRemovedPartServer(ctx, target, procedure, removedPart)
        if not sold then
            ADS_PlayerWorkshop.returnRemovedProcedurePart(target, procedure, removedPart)
        end
    end
    if target ~= vehicle and ADS_Headers ~= nil and ADS_Headers.getProfile(target) ~= nil then
        if target.updateConditionLevel ~= nil then target:updateConditionLevel() end
        if target.reconcileEffectLifecycle ~= nil then target:reconcileEffectLifecycle() end
    end
    vehicle:updateConditionLevel()
    if vehicle.reconcileEffectLifecycle ~= nil then
        vehicle:reconcileEffectLifecycle()
    end
    -- The carrier's entry refers to the attachment's one, so that comes first.
    local attachmentInspection, attachmentEntryKey
    if target == vehicle and procedure.type == M.PROCEDURE_TYPES.INSPECTION and procedure.attachmentId ~= nil then
        local loader, attachmentId = M.getWorkshopAttachment(vehicle, procedure.attachmentId)
        if loader ~= nil then
            local scope
            if M.getWorkshopFrontLoader(vehicle, procedure.attachmentId) == loader then
                scope = {}
                for _, definition in ipairs(ADS_Components.getApplicableComponents(loader)) do scope[definition.id] = true end
            end
            local result = createInspectionResult(loader, procedure.inspectionLevel, scope)
            M.getVehicleSpec(loader).lastInspectionSnapshot = serializeInspectionSnapshot(result)
            -- This covers the loader's entire component list in a workshop diagnosis.
            result.scope = nil
            local entry = addProcedureLogEntry(loader, workOrder, procedure, serializeInspectionSnapshot(result), true)
            if entry ~= nil then attachmentEntryKey = string.format("%d:%s", entry.id, attachmentId) end
            attachmentInspection = {vehicle = loader, snapshot = result}
        end
    end
    addProcedureLogEntry(
        vehicle,
        workOrder,
        procedure,
        inspectionResult ~= nil and serializeInspectionSnapshot(inspectionResult) or nil,
        false,
        attachmentEntryKey
    )
    if target ~= vehicle then
        addProcedureLogEntry(target, workOrder, procedure, nil, true)
    elseif procedure.type == M.PROCEDURE_TYPES.LUBRICATE and procedure.attachmentId ~= nil then
        local header = M.getWorkshopHeader(vehicle, procedure.attachmentId)
        if header ~= nil then addProcedureLogEntry(header, workOrder, procedure, nil, true) end
    end
    return true, inspectionResult, attachmentInspection
end

function M.createWorkOrder(vehicle, workshopType, followUpRepair, followUpMaintenance, orderOptions, actorFarmId)
    if vehicle == nil or M.getVehicleSpec(vehicle) == nil or not vehicle.isServer then
        return nil, "serverOnly"
    end
    if vehicle.spec_AdvancedDamageSystemImplement ~= nil then
        if not M.isWorkshopVehicle(vehicle) then return nil, "invalidVehicle" end
        if M.isServiceTargetRunning(vehicle) then return nil, "engineRunning" end
        if vehicle.getLastSpeed ~= nil and vehicle:getLastSpeed() > 0.5 then return nil, "vehicleMoving" end
    end
    -- A listed vehicle takes an inspection order of a customer farm only
    -- (its procedures are checked by quoteProcedure): the order stores that
    -- farm for its payment and plans no follow-up work.
    local customerFarmId = nil
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then
        customerFarmId = ADS_UsedVehicles.getCustomerFarmId(vehicle)
        if customerFarmId == nil then
            return nil, "vehicleForSale"
        end
    end
    local spec = M.getVehicleSpec(vehicle)
    if spec.currentState ~= AdvancedDamageSystem.STATUS.READY
        or (spec.maintenanceTimer or 0) > 0 then
        return nil, "vehicleAlreadyServiced"
    end
    if spec.workOrder ~= nil
        and (spec.workOrder.status == M.WORK_ORDER_STATUS.DRAFT
            or spec.workOrder.status == M.WORK_ORDER_STATUS.RUNNING) then
        return nil, "workOrderExists"
    end
    workshopType = workshopType or AdvancedDamageSystem.WORKSHOP.DEALER
    local resolvedType, resolveError = ADS_Workshop.resolveRequestedType(
        vehicle,
        workshopType,
        nil
    )
    if resolvedType == nil then
        return nil, resolveError or "invalidWorkshopType"
    end
    workshopType = resolvedType

    local ctx = ADS_Workshop.resolveContext(workshopType, vehicle)
    local validOptions, optionError = ADS_Workshop.validateOrderOptions(
        ctx,
        vehicle,
        normalizeOrderOptions(orderOptions)
    )
    if validOptions ~= true then
        return nil, optionError or "orderOptionUnavailable"
    end

    local guestProvider, guestSiteKey
    if ctx.guestService then
        guestProvider, guestSiteKey = ADS_OwnWorkshop.getGuestProvider(vehicle)
        local placeable, point = ADS_Workshop.getWorkshopSite(vehicle, nil, guestSiteKey)
        if placeable == nil or not ADS_Workshop.isGuestWorkshopOpen(placeable, point)
            or placeable:getOwnerFarmId() ~= guestProvider then
            return nil, "ownWorkshopNotInZone"
        end
    end

    local workOrder = {
        version = M.WORK_ORDER_VERSION,
        id = spec.nextWorkOrderId,
        status = M.WORK_ORDER_STATUS.DRAFT,
        workshopType = workshopType,
        nextProcedureId = 1,
        paidAmount = 0,
        totalPrice = 0,
        totalDuration = 0,
        suppliesPrice = 0,
        options = normalizeOrderOptions(orderOptions),
        orderLines = {},
        hold = nil,
        resetServiceInterval = false,
        customerFarmId = customerFarmId or 0,
        guestCustomerFarmId = guestProvider ~= nil and vehicle:getOwnerFarmId() or 0,
        guestProviderFarmId = guestProvider or 0,
        guestSiteKey = guestSiteKey,
        mechanicFarmId = actorFarmId ~= nil and ADS_Workshop.hasServicePartner(vehicle, actorFarmId)
            and actorFarmId or 0,
        followUpRepair = customerFarmId ~= nil and M.FOLLOW_UP.REPAIR.NONE or normalizeFollowUpOption(
            followUpRepair,
            M.FOLLOW_UP.REPAIR.MAX
        ),
        followUpMaintenance = (customerFarmId ~= nil or not M.supportsServicePackages(vehicle))
            and M.FOLLOW_UP.MAINTENANCE.NONE
            or normalizeFollowUpOption(
                followUpMaintenance,
                M.FOLLOW_UP.MAINTENANCE.MAX
            ),
        procedures = {},
        completedProcedures = {}
    }
    spec.nextWorkOrderId = spec.nextWorkOrderId + 1
    spec.workOrder = workOrder
    M.raiseDirty(vehicle)
    return workOrder
end

function M.getWorkOrder(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    return spec ~= nil and spec.workOrder or nil
end

--- The loader may have its own order, or appear in the carrier's remaining
--- procedures. Completed procedures are moved out of this list.
function M.getFrontLoaderWorkOrder(loader)
    if ADS_ImplementState == nil or ADS_ImplementState.isTractorFrontLoader == nil
        or not ADS_ImplementState.isTractorFrontLoader(loader) then return nil end
    local order = M.getWorkOrder(loader)
    if order ~= nil and order.status == M.WORK_ORDER_STATUS.RUNNING then return order end

    local carrier = loader.getAttacherVehicle ~= nil and loader:getAttacherVehicle() or nil
    order = M.getWorkOrder(carrier)
    if order == nil or order.status ~= M.WORK_ORDER_STATUS.RUNNING then return nil end

    local spec = loader.spec_AdvancedDamageSystemImplement
    local attachmentId = spec.serverUniqueId or loader.uniqueId
    if attachmentId == nil or attachmentId == "" then return nil end
    for _, procedure in ipairs(order.procedures or {}) do
        if procedure.attachmentId == attachmentId and procedure.status ~= M.PROCEDURE_STATUS.COMPLETED
            and procedure.status ~= M.PROCEDURE_STATUS.FAILED then
            return order
        end
    end
end

-- FS25 asks only the selected implement for hitch permission. Both the
-- cutter and any intermediate harvester must stay through the last operation.
function M.getHeaderWorkOrder(header)
    if ADS_Headers == nil then return nil end
    if ADS_Headers.getProfile(header) == nil then
        header = ADS_Headers.getMountedCutter(header)
        if header == nil then return nil end
    end
    local order = M.getWorkOrder(header)
    if order ~= nil and order.status == M.WORK_ORDER_STATUS.RUNNING then return order end
    order = M.getWorkOrder(ADS_Headers.getCombine(header))
    if order ~= nil and order.status == M.WORK_ORDER_STATUS.RUNNING then return order end
end

function M.getLastInspectionSnapshot(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    local report = buildConfirmedData(vehicle)
    if report.latestInspection ~= nil then
        return report.latestInspection.snapshot
    end
    return deserializeInspectionSnapshot(spec ~= nil and spec.lastInspectionSnapshot or nil)
end

function M.getConfirmedData(vehicle)
    return buildConfirmedData(vehicle)
end

-- Reuse the workshop's field confirmations and precision rules for one log
-- record. Later work confirms only its own target and fields, never a full
-- diagnostic of every part captured in the internal condition snapshot.
function M.getConfirmedLogData(vehicle, entry)
    local entries = {}
    local recordKey = M.getLogRecordKey(entry)
    local spec = M.getVehicleSpec(vehicle)
    for _, candidate in ipairs(spec ~= nil and spec.maintenanceLog or {}) do
        if M.getLogRecordKey(candidate) == recordKey then
            entries[#entries + 1] = candidate
        end
        if candidate == entry then
            return buildConfirmedData(vehicle, entries)
        end
    end
    return buildConfirmedData(vehicle, {entry})
end

local COMPONENT_WORK_TYPES = {
    [M.PROCEDURE_TYPES.REPAIR_COMPONENT] = true,
    [M.PROCEDURE_TYPES.QUICK_FIX_COMPONENT] = true,
    [M.PROCEDURE_TYPES.REPLACE_COMPONENT] = true,
    [M.PROCEDURE_TYPES.DISMANTLE_COMPONENT] = true,
    [M.PROCEDURE_TYPES.INSTALL_COMPONENT] = true
}

--- What the log tells about every component over time, oldest first, up to the
--- given entry: the readings of each inspection and the works on the part.
--- Every event holds only what its own entry measured, with the precision of
--- that entry; a value it did not measure is nil. Returns
--- {componentId = {{procedureType, date, operatingHours, resource,
--- isResourceExact, stressRatio, isStressExact, isNewPart}, ...}}, where
--- procedureType is nil for an inspection.
function M.getConfirmedComponentHistory(vehicle, lastEntry)
    local spec = M.getVehicleSpec(vehicle)
    local history, knownResource = {}, {}
    local function addEvent(entry, componentId, record, procedureType)
        local fields = record ~= nil and record.fields or {}
        local resource = tonumber(fields.resource)
        knownResource[componentId] = resource or knownResource[componentId]
        -- The accumulated load is relative to the resource, which a repair
        -- leaves unmeasured; the last confirmed one stands in, as in the report.
        local stressRatio = nil
        if fields.stress ~= nil and knownResource[componentId] ~= nil then
            stressRatio = ADS_Components.getComponentStressRatio({
                resource = knownResource[componentId], stress = fields.stress
            })
        end
        if procedureType == nil and resource == nil and stressRatio == nil then return end
        local events = history[componentId] or {}
        history[componentId] = events
        events[#events + 1] = {
            procedureType = procedureType,
            date = entry.date,
            operatingHours = getConfirmedEntryOperatingHours(entry),
            resource = resource,
            isResourceExact = M.isConfirmedFieldExact(record, "resource"),
            stressRatio = stressRatio,
            isStressExact = M.isConfirmedFieldExact(record, "stress"),
            isNewPart = procedureType == M.PROCEDURE_TYPES.REPLACE_COMPONENT
                or procedureType == M.PROCEDURE_TYPES.INSTALL_COMPONENT
        }
    end
    for _, entry in ipairs(spec ~= nil and spec.maintenanceLog or {}) do
        if isConfirmedLogEntry(entry) then
            if isConfirmedInspectionEntry(entry) then
                for componentId, record in pairs(buildConfirmedData(vehicle, {entry}).items.components) do
                    addEvent(entry, componentId, record, nil)
                end
            elseif COMPONENT_WORK_TYPES[entry.procedureType] and (entry.targetId or "") ~= "" then
                addEvent(entry, entry.targetId,
                    buildConfirmedData(vehicle, {entry}).items.components[entry.targetId], entry.procedureType)
            end
        end
        if entry == lastEntry then break end
    end
    return history
end

function M.getLastInspectionReport(vehicle)
    return buildConfirmedData(vehicle)
end

--- Returns detached evidence for this server vehicle. An omitted cursor includes
--- pre-API workshop rows (no sequence). Pass the returned cursor to read changes.
--- Procedure prices include stock value in recordedCost; cash and stock are
--- separate when recorded. Settlement totals reconcile customer-side cash only;
--- use the order charge lines separately from completed procedure amounts.
--- Legacy order charge rows have a recorded cost but no verified settlement.
function M.getWorkshopReceipts(vehicle, afterSequence)
    local spec = M.getVehicleSpec(vehicle)
    if spec == nil or vehicle.isServer ~= true then return nil, "unavailable" end
    if afterSequence ~= nil and (type(afterSequence) ~= "number" or afterSequence < 0
        or afterSequence % 1 ~= 0) then return nil, "invalidCursor" end

    local settlements = {}
    for _, settlement in ipairs(spec.workshopSettlements or {}) do
        settlements[settlement.workOrderId] = settlement
    end
    local records = {}
    local function include(sequence)
        return afterSequence == nil or (sequence ~= nil and sequence > afterSequence)
    end
    for _, entry in ipairs(spec.maintenanceLog or {}) do
        if not entry.isManualService and not entry.isLegacyEntry
            and entry.workOrderId ~= nil and entry.workOrderId > 0
            and entry.procedureType ~= nil and entry.procedureType ~= ""
            and include(entry.receiptSequence) then
            local isCharge = entry.procedureType == M.ORDER_CHARGE_LOG_PROCEDURE_TYPE
            local settlement = settlements[entry.workOrderId]
            -- New orders use the settlement's cursor for charge adjustments
            -- so incremental callers never consume a provisional charge.
            local activeOrder = spec.workOrder
            local orderOpen = isCharge and activeOrder ~= nil and activeOrder.id == entry.workOrderId
                and activeOrder.status == M.WORK_ORDER_STATUS.RUNNING
            if not isCharge or afterSequence == nil and settlement == nil and not orderOpen then
                records[#records + 1] = {
                    kind = isCharge and "legacyOrderCharge" or "procedure",
                    sequence = entry.receiptSequence,
                    logId = entry.id,
                    workOrderId = entry.workOrderId,
                    date = ADS_Utils.deepCopy(entry.date),
                    workshopType = entry.location,
                    procedureType = entry.procedureType,
                    targetId = entry.targetId,
                    attachmentId = entry.attachmentId,
                    breakdownId = entry.breakdownId,
                    grade = entry.optionTwo,
                    completed = entry.isCompleted == true,
                    payerFarmId = entry.payerFarmId ~= 0 and entry.payerFarmId or nil,
                    recordedCost = entry.price,
                    cashAmount = entry.cashAmount,
                    stockCost = entry.stockCost,
                    priceLines = ADS_Utils.deepCopy(entry.priceLines),
                    inspection = M.getInspectionSnapshotFromLogEntry(vehicle, entry)
                }
            end
        end
    end
    for _, settlement in ipairs(spec.workshopSettlements or {}) do
        if include(settlement.receiptSequence) then
            local record = ADS_Utils.deepCopy(settlement)
            record.kind = "settlement"
            record.sequence = record.receiptSequence
            record.receiptSequence = nil
            if record.payerFarmId == 0 then record.payerFarmId = nil end
            local charge = findOrderChargeLogEntry(vehicle, settlement.workOrderId)
            record.orderChargeAmount = charge ~= nil and charge.price or 0
            record.orderChargeLines = charge ~= nil and ADS_Utils.deepCopy(charge.priceLines) or nil
            records[#records + 1] = record
        end
    end
    table.sort(records, function(first, second)
        if first.sequence == nil and second.sequence == nil then
            return first.logId < second.logId
        end
        if first.sequence == nil then return true end
        if second.sequence == nil then return false end
        return first.sequence < second.sequence
    end)
    return records, (spec.nextWorkshopReceiptSequence or 1) - 1
end

function M.getInspectionSnapshotFromLogEntry(vehicle, entry)
    if entry == nil then
        return nil
    end
    return deserializeInspectionSnapshot(entry.inspectionSnapshot)
end

-- ==========================================================
--                  FIELD ZONE INSPECTION
-- ==========================================================
-- The impact wrench inspects a vehicle zone by zone (ADS_ServicePointHud). A
-- zone groups components that sit together on the machine
-- (ADS_Config.MAINTENANCE.PLAYER_WORKSHOP.INSPECTION_ZONES): every component
-- belongs to the zone of its assembly unless a zone names it explicitly.
-- A zone scan is the self-service inspection of the chosen depth limited to
-- the zone, so nothing about it is a separate rule:
--   - the self-service inspection quote decides whether the depth is
--     available at this place (the field kit stops below the complete one);
--   - createInspectionResult with a scope decides what the depth reveals;
--   - the result is an inspection log record, read by buildConfirmedData
--     within its scope like any other inspection.
-- Scanning all zones records the same performance readings as a workshop
-- inspection of that depth. Consumable checks still use their own points.
-- A vehicle's inspection time is split by diagnostic difficulty. A front
-- loader adds one average tractor component time per component. Each zone
-- takes at least MIN_SCAN_MS. Components appear in order, so an interrupted scan
-- keeps the ones it finished. Consecutive zone scans at one depth while the
-- vehicle stands (no operating hours in between, the same day) extend one
-- log record instead of filling the log with one record per zone.

local zoneIndex = nil

local function getZoneConfig()
    local playerConfig = ADS_Config.MAINTENANCE.PLAYER_WORKSHOP or {}
    return playerConfig.INSPECTION_ZONES or {}
end

-- Built on first use: ADS_Components is loaded after this module. A build
-- without the component registry is not kept.
local function getZoneIndex()
    if zoneIndex ~= nil then
        return zoneIndex
    end
    local index = {byId = {}, componentZone = {}}
    local byAssembly = {}
    for order, definition in ipairs(getZoneConfig().LIST or {}) do
        local zone = {id = definition.id, order = order, definition = definition}
        index.byId[zone.id] = zone
        for _, assemblyId in ipairs(definition.assemblies or {}) do
            byAssembly[assemblyId] = zone.id
        end
        for _, componentId in ipairs(definition.components or {}) do
            index.componentZone[componentId] = zone.id
        end
    end
    local registry = ADS_Components ~= nil and ADS_Components.ORDERED_COMPONENTS or nil
    for _, component in ipairs(registry or {}) do
        if index.componentZone[component.id] == nil then
            index.componentZone[component.id] = byAssembly[component.assemblyId]
        end
    end
    if registry ~= nil and #registry > 0 then
        zoneIndex = index
    end
    return index
end

--- The zone a component belongs to, or nil for a component no zone covers.
function M.getInspectionZoneId(componentId)
    return getZoneIndex().componentZone[componentId]
end

local function getComponentDiagnosticWeight(definition)
    local workshop = definition ~= nil and definition.workshop or nil
    local weight = tonumber(workshop ~= nil and workshop.diagnosticDifficulty or nil)
        or tonumber(getZoneConfig().DEFAULT_DIAGNOSTIC_DIFFICULTY) or 0.5
    return math.max(weight, 0.01)
end

--- The zones of a vehicle with its components (registry order), each with
--- its diagnostic weight. Zones without a component of the vehicle are left
--- out. Cheap enough for periodic callers; it is not cached because the
--- presence of components follows the vehicle state.
function M.getInspectionZones(vehicle)
    local result = {}
    if vehicle == nil or M.getVehicleSpec(vehicle) == nil or ADS_Components == nil then
        return result
    end
    local index = getZoneIndex()
    local byId = {}
    for _, component in ipairs(ADS_Components.ORDERED_COMPONENTS or {}) do
        local zoneId = index.componentZone[component.id]
        if zoneId ~= nil and ADS_Components.hasComponent(vehicle, component.id) then
            local zone = byId[zoneId]
            if zone == nil then
                local base = index.byId[zoneId]
                zone = {id = zoneId, order = base.order, definition = base.definition,
                    components = {}, weight = 0}
                byId[zoneId] = zone
                result[#result + 1] = zone
            end
            zone.components[#zone.components + 1] = component
            zone.weight = zone.weight + getComponentDiagnosticWeight(component)
        end
    end
    table.sort(result, function(a, b) return a.order < b.order end)
    return result
end

function M.getInspectionZone(vehicle, zoneId, zones)
    for _, zone in ipairs(zones or M.getInspectionZones(vehicle)) do
        if zone.id == zoneId then
            return zone
        end
    end
    return nil
end

--- Mounted booms share the tractor's wrench session, never its scan history.
function M.getInspectionZoneHost(vehicle)
    if vehicle == nil or vehicle.isDeleted then return nil end
    if not isFrontLoader(vehicle) then return vehicle end
    if not ADS_ImplementState.isSupportedFrontLoader(vehicle)
        or (vehicle.spec_attachable ~= nil and vehicle.spec_attachable.detachingInProgress) then return nil end
    local tractor = vehicle.getAttacherVehicle ~= nil and vehicle:getAttacherVehicle() or nil
    if tractor == nil then return vehicle end
    if M.getWorkshopFrontLoader(tractor) == vehicle then return tractor end
end

--- The self-service inspection quote of a depth at this vehicle: allowed,
--- reason (ADS_Workshop.formatReason) and duration of the whole inspection.
--- The workshop equipment belongs to the scanning farm. The server passes
--- the validated request farm explicitly, including on a listen host.
function M.getInspectionZoneQuote(vehicle, inspectionLevel, inspectionFarmId)
    local host = M.getInspectionZoneHost(vehicle)
    if host == nil then return {allowed = false, reason = "invalidVehicle"} end
    if inspectionFarmId == nil and g_localPlayer ~= nil then
        local mission = g_currentMission
        inspectionFarmId = mission ~= nil and mission.getFarmId ~= nil and mission:getFarmId() or g_localPlayer.farmId
    end
    return M.quoteProcedure(host, {
        type = M.PROCEDURE_TYPES.INSPECTION,
        inspectionLevel = inspectionLevel
    }, AdvancedDamageSystem.WORKSHOP.PLAYER, {inspectionFarmId = inspectionFarmId})
end

--- Why a zone scan of this depth cannot run now: an l10n key, or the refused
--- quote (its reason through ADS_Workshop.formatReason). Nil when it can.
--- The vehicle conditions are those of the pre-shift inspection points.
function M.getInspectionZoneBlock(vehicle, inspectionLevel, inspectionFarmId)
    local host = M.getInspectionZoneHost(vehicle)
    if host == nil or M.getVehicleSpec(vehicle) == nil then
        return "ads_service_point_unavailable"
    end
    if M.isServiceTargetRunning(host) then
        return "ads_field_inspection_engine_must_be_stopped"
    end
    if (vehicle.getCurrentStatus ~= nil and vehicle:getCurrentStatus() ~= AdvancedDamageSystem.STATUS.READY)
        or (host ~= vehicle and M.getCurrentStatus(host) ~= AdvancedDamageSystem.STATUS.READY) then
        return "ads_ws_work_status_active"
    end
    local quote = M.getInspectionZoneQuote(host, inspectionLevel, inspectionFarmId)
    if not quote.allowed then
        return nil, quote
    end
    return nil
end

--- The scan plan of a zone: duration (real ms) and, per component in reveal
--- order, the time its reading is finished. quote: the inspection quote of
--- this depth (M.getInspectionZoneQuote), taken when the caller has it.
function M.getInspectionZoneScan(vehicle, zoneId, inspectionLevel, quote)
    local host = M.getInspectionZoneHost(vehicle)
    if host == nil then return nil end
    local zones = M.getInspectionZones(vehicle)
    local zone, totalWeight = nil, 0
    for _, candidate in ipairs(zones) do
        totalWeight = totalWeight + candidate.weight
        if candidate.id == zoneId then
            zone = candidate
        end
    end
    if zone == nil or totalWeight <= 0 then
        return nil
    end
    quote = quote or M.getInspectionZoneQuote(host, inspectionLevel)
    local ctx = ADS_Workshop.resolveContext(AdvancedDamageSystem.WORKSHOP.PLAYER, host)
    local secondsPerHour = ADS_Workshop.getRealSecondsPerWorkHour(ctx)
    if secondsPerHour <= 0 and ADS_PlayerWorkshop ~= nil then
        secondsPerHour = ADS_PlayerWorkshop.getSecondsPerNormHour()
    end
    local inspectionMs = math.max(tonumber(quote ~= nil and quote.duration or 0) or 0, 0)
        * math.max(secondsPerHour, 0) / 3600
    local config = getZoneConfig()
    local zoneMs = inspectionMs * zone.weight / totalWeight
    if isFrontLoader(vehicle) then
        local count = 0
        if host ~= vehicle then
            for _, hostZone in ipairs(M.getInspectionZones(host)) do
                count = count + #hostZone.components
            end
        end
        if count == 0 then
            count = math.max(tonumber(config.FRONT_LOADER_REFERENCE_COMPONENTS) or 1, 1)
        end
        zoneMs = inspectionMs * #zone.components / count
    end
    local duration = math.max(zoneMs, tonumber(config.MIN_SCAN_MS) or 1000)
    local steps, elapsedWeight = {}, 0
    for _, component in ipairs(zone.components) do
        elapsedWeight = elapsedWeight + getComponentDiagnosticWeight(component)
        steps[#steps + 1] = {componentId = component.id,
            finishMs = duration * elapsedWeight / zone.weight}
    end
    return {zone = zone, duration = duration, steps = steps}
end

local function coversAllInspectionZones(zones, scope)
    for _, zone in ipairs(zones) do
        for _, component in ipairs(zone.components) do
            if scope[component.id] ~= true then
                return false
            end
        end
    end
    return true
end

-- The log record a zone scan extends: the last record, if it is a zone
-- inspection of this depth on the same day with no operating hours since.
local function getLegacyOpenZoneInspectionEntry(vehicle, inspectionLevel, zones)
    local spec = M.getVehicleSpec(vehicle)
    local log = spec ~= nil and spec.maintenanceLog or {}
    local entry = log[#log]
    if entry == nil or entry.isCompleted == false
        or entry.procedureType ~= M.PROCEDURE_TYPES.INSPECTION
        or math.floor(tonumber(entry.inspectionLevel) or 0) ~= inspectionLevel
        or entry.conditionData == nil then
        return nil
    end
    local snapshot = deserializeInspectionSnapshot(entry.inspectionSnapshot)
    if snapshot == nil or snapshot.scope == nil or snapshot.performanceMeasured then
        return nil
    end
    local hours = tonumber(entry.conditionData.operatingHours) or -1
    if math.abs(hours - getServiceCounterOperatingHours(vehicle)) > 0.0001 then
        return nil
    end
    local environment = g_currentMission ~= nil and g_currentMission.environment or nil
    local date = entry.date or {}
    if environment == nil or date.day ~= (environment.currentDayInPeriod or 1)
        or date.month ~= environment.currentPeriod or date.year ~= environment.currentYear then
        return nil
    end
    -- A legacy entry may cover every zone without a measured performance snapshot.
    if coversAllInspectionZones(zones or M.getInspectionZones(vehicle), snapshot.scope) then
        return nil
    end
    return entry, snapshot
end

local function getZoneSweepKey(vehicle)
    local env = g_currentMission ~= nil and g_currentMission.environment or nil
    if env == nil or env.currentPeriod == nil or env.currentYear == nil then return "" end
    local log = M.getVehicleSpec(vehicle).maintenanceLog or {}
    return string.format("%s:%.4f:%d", ADS_Utils.serializeDate({day = env.currentDayInPeriod or 1,
        month = env.currentPeriod, year = env.currentYear}), getServiceCounterOperatingHours(vehicle), #log)
end

local function getPendingZoneInspection(vehicle, inspectionLevel, zones)
    local payload = M.getVehicleSpec(vehicle).pendingZoneInspection or ""
    local key, snapshot = payload:match("^([^/]+)/(.*)$")
    if snapshot ~= nil and key == getZoneSweepKey(vehicle) then
        local result = deserializeInspectionSnapshot(snapshot)
        if result ~= nil and result.level == inspectionLevel then return result end
        return nil
    end
    -- Legacy partial rows are read as starting progress only, never updated.
    local _, legacy = getLegacyOpenZoneInspectionEntry(vehicle, inspectionLevel, zones)
    return legacy
end

function M.getOpenZoneInspectionScope(vehicle, inspectionLevel)
    local snapshot = getPendingZoneInspection(vehicle, inspectionLevel)
    return snapshot ~= nil and snapshot.scope or nil
end

-- Merges a newer zone result into an older one of the same depth: the newer
-- scope replaces the faults and readings of its components.
local function mergeZoneSnapshot(previous, result)
    local merged = {
        level = result.level,
        breakdowns = {},
        components = previous.components,
        scope = ADS_Utils.shallowCopy(previous.scope)
    }
    for breakdownId, breakdown in pairs(previous.breakdowns or {}) do
        if type(breakdown) ~= "table" or result.scope[breakdown.componentId] ~= true then
            merged.breakdowns[breakdownId] = breakdown
        end
    end
    for breakdownId, breakdown in pairs(result.breakdowns or {}) do
        merged.breakdowns[breakdownId] = breakdown
    end
    if result.components ~= nil then
        merged.components = merged.components or {}
        for componentId, fields in pairs(result.components) do
            merged.components[componentId] = fields
        end
    end
    for componentId in pairs(result.scope) do
        merged.scope[componentId] = true
    end
    return merged
end

--- Server: records the scan of a zone. count: how many of its components
--- (in reveal order) were finished; nil for all of them. Returns true for
--- an unfinished sweep, the log entry on completion, or nil if blocked.
function M.applyInspectionZone(vehicle, zoneId, inspectionLevel, count, inspectionFarmId)
    if vehicle == nil or not vehicle.isServer or getInspectionType(inspectionLevel) == nil then
        return nil
    end
    local zones = M.getInspectionZones(vehicle)
    local zone = M.getInspectionZone(vehicle, zoneId, zones)
    if zone == nil then
        return nil
    end
    local blockKey, blockQuote = M.getInspectionZoneBlock(vehicle, inspectionLevel, inspectionFarmId)
    if blockKey ~= nil or blockQuote ~= nil then
        return nil
    end
    count = math.min(math.floor(tonumber(count) or #zone.components), #zone.components)
    if count <= 0 then
        return nil
    end
    local previous = getPendingZoneInspection(vehicle, inspectionLevel, zones)
    local scope = {}
    for i = 1, count do
        scope[zone.components[i].id] = true
    end
    local result = createInspectionResult(vehicle, inspectionLevel, scope)
    local source = createObservationSource(vehicle, "zone", inspectionLevel)
    rememberInspection(vehicle, result, source)
    if previous ~= nil then result = mergeZoneSnapshot(previous, result) end
    local spec = M.getVehicleSpec(vehicle)
    result.performanceMeasured = coversAllInspectionZones(zones, result.scope)
    if not result.performanceMeasured then
        spec.pendingZoneInspection = getZoneSweepKey(vehicle) .. "/" .. serializeInspectionSnapshot(result)
        M.raiseDirty(vehicle)
        return true
    end

    spec.pendingZoneInspection = ""
    local entry = M.addEntryToMaintenanceLog(vehicle, AdvancedDamageSystem.STATUS.INSPECTION,
        getInspectionType(inspectionLevel), "NONE", false, 0, true,
        {procedureType = M.PROCEDURE_TYPES.INSPECTION, inspectionLevel = inspectionLevel,
            location = AdvancedDamageSystem.WORKSHOP.PLAYER})
    local conditionData = entry.conditionData
    conditionData.activeBreakdowns = result.breakdowns
    conditionData.components = result.components or {}
    -- Preserve the existing completed-zone result: even a visual sweep
    -- records all consumables, along with the current performance snapshot.
    local inspectedConsumables = getInspectedConsumables(vehicle, spec.consumables)
    result.consumables = inspectedConsumables
    conditionData.consumables = inspectedConsumables
    local battery = inspectedConsumables.battery
    conditionData.batterySoc = battery ~= nil and battery.charge or nil
    conditionData.batteryHealth = battery ~= nil and battery.health or nil
    -- A sweep of every zone examined the whole machine, so it confirms the
    -- vehicle-wide condition and service with the same depth rule as a
    -- workshop inspection.
    if inspectionLevel >= M.INSPECTION_LEVELS.CONSUMABLES then
        result.condition = vehicle:getConditionLevel()
        result.service = getServiceStateValue(vehicle)
    end
    entry.inspectionSnapshot = serializeInspectionSnapshot(result)
    entry.isVisible = true
    local completion = createObservationSource(vehicle, "zone", inspectionLevel, nil, entry)
    for id, fields in pairs(inspectedConsumables) do
        rememberFields(vehicle, "consumables", id, fields, completion)
    end
    rememberFields(vehicle, "vehicle", "vehicle", {condition = result.condition, service = result.service}, completion)
    M.raiseDirty(vehicle)
    if ADS_LogEntrySyncEvent ~= nil then ADS_LogEntrySyncEvent.sendToClients(vehicle, entry) end
    return entry
end

-- The quote adjustment lines of a procedure are copied on write, so a later
-- quote can never reach into a stored procedure.
local function copyPriceLines(lines)
    if lines == nil or #lines == 0 then
        return nil
    end
    local result = {}
    for index, line in ipairs(lines) do
        result[index] = {
            id = line.id,
            labelKey = line.labelKey,
            kind = line.kind,
            amount = tonumber(line.amount) or 0,
            requestedAmount = line.requestedAmount ~= nil
                and tonumber(line.requestedAmount) or nil
        }
    end
    return result
end

local function appendProcedure(workOrder, procedure, price, duration,
    materialPrice, laborPrice, isPaid, priceLines)
    procedure.id = workOrder.nextProcedureId
    procedure.price = price
    procedure.materialPrice = materialPrice or 0
    procedure.laborPrice = laborPrice or 0
    procedure.duration = duration
    procedure.remainingTime = duration
    procedure.status = M.PROCEDURE_STATUS.PENDING
    procedure.paid = isPaid == true
    procedure.priceLines = copyPriceLines(priceLines)
    workOrder.nextProcedureId = workOrder.nextProcedureId + 1
    workOrder.procedures[#workOrder.procedures + 1] = procedure
    return procedure
end

--- Server: applies the works of an already finished order at once and writes
--- the same log entries as a real one. Nothing is charged, scheduled or
--- announced; works the workshop would refuse are skipped. Works on attached
--- implements are skipped too, because those keep their own state and history.
--- Combine with runAtLogDate for a past visit. Returns the applied work count.
function M.recordPastWorkOrder(vehicle, workshopType, descriptors)
    local spec = M.getVehicleSpec(vehicle)
    if spec == nil or not vehicle.isServer then
        return 0
    end
    local ctx = ADS_Workshop.resolveContext(workshopType, vehicle)
    local workOrder = {id = spec.nextWorkOrderId or 1, workshopType = workshopType, options = {}}
    local appliedCount = 0
    for _, descriptor in ipairs(descriptors) do
        -- Quoted one by one: an inspection reveals the fault the next work repairs.
        local quote = M.quoteProcedure(vehicle, descriptor, ctx)
        local procedure = quote.procedure
        if procedure.type == M.PROCEDURE_TYPES.INSPECTION then
            procedure.attachmentId = nil
        end
        if quote.allowed and procedure.attachmentId == nil then
            if workOrder.orderLines == nil then
                spec.nextWorkOrderId = workOrder.id + 1
                workOrder.orderLines = M.calculateOrderTotals(vehicle, ctx, {quote}).orderLines
                addOrderChargeLogEntry(vehicle, workOrder)
            end
            procedure.price = quote.price
            procedure.priceLines = copyPriceLines(quote.lines)
            if applyWorkOrderProcedure(vehicle, workOrder, procedure) then
                appliedCount = appliedCount + 1
            end
        end
    end
    return appliedCount
end

function M.addWorkOrderProcedure(vehicle, descriptor)
    if vehicle == nil or M.getVehicleSpec(vehicle) == nil or not vehicle.isServer then
        return nil, "serverOnly"
    end
    local workOrder = M.getVehicleSpec(vehicle).workOrder
    if workOrder == nil or workOrder.status ~= M.WORK_ORDER_STATUS.DRAFT then
        return nil, "workOrderNotEditable"
    end
    local quote = M.quoteProcedure(vehicle, descriptor, workOrder.workshopType, {
        orderOptions = workOrder.options
    })
    if not quote.allowed then
        return nil, quote.reason
    end
    local procedure = quote.procedure
    if hasDuplicateProcedure(workOrder, procedure) then
        return nil, "duplicateProcedure"
    elseif hasComponentReplacementConflict(workOrder, procedure) then
        return nil, "componentProcedureConflict"
    elseif hasFluidProcedureConflict(workOrder, procedure) then
        return nil, "fluidProcedureConflict"
    elseif hasAdditionalWorkGroupConflict(workOrder, procedure) then
        return nil, "additionalWorkGroupConflict"
    end

    appendProcedure(
        workOrder,
        procedure,
        quote.price,
        quote.duration,
        quote.materialPrice,
        quote.laborPrice,
        false,
        quote.lines
    )
    updateWorkOrderTotals(vehicle, workOrder)
    M.raiseDirty(vehicle)
    return procedure
end

function M.removeWorkOrderProcedure(vehicle, procedureId)
    if vehicle == nil or M.getVehicleSpec(vehicle) == nil or not vehicle.isServer then
        return false, "serverOnly"
    end
    local workOrder = M.getVehicleSpec(vehicle).workOrder
    if workOrder == nil or workOrder.status ~= M.WORK_ORDER_STATUS.DRAFT then
        return false, "workOrderNotEditable"
    end
    procedureId = math.floor(tonumber(procedureId) or -1)
    for index, procedure in ipairs(workOrder.procedures) do
        if procedure.id == procedureId then
            table.remove(workOrder.procedures, index)
            updateWorkOrderTotals(vehicle, workOrder)
            M.raiseDirty(vehicle)
            return true, procedure
        end
    end
    return false, "procedureNotFound"
end

-- ----------------------------------------------------------
--                  AUTOMATIC FOLLOW-UP WORK
-- ----------------------------------------------------------

local function notifyFollowUpCancelled(charge)
    if ADS_Hud == nil or ADS_Hud.showNotification == nil or g_i18n == nil or ADS_Utils.isHeadlessServer() then
        return
    end
    ADS_Hud.showNotification(string.format(
        g_i18n:getText("ads_ws_followup_cancelled_notification"),
        g_i18n:formatMoney(math.floor(charge), 0, true, false)
    ), 6000, nil, nil, "funds")
end

-- Materializes the follow-up work of the work order once its inspection has
-- finished: the inspection results decide which procedures are added. The
-- whole batch is charged together and either runs completely or not at all,
-- so an insufficient balance cancels every follow-up procedure.
local function appendFollowUpProcedures(vehicle, workOrder, inspectionLevel, inspectedAttachmentId)
    local spec = M.getVehicleSpec(vehicle)
    if (tonumber(workOrder.followUpRepair) or 0) <= M.FOLLOW_UP.REPAIR.NONE
        and (tonumber(workOrder.followUpMaintenance) or 0)
            <= M.FOLLOW_UP.MAINTENANCE.NONE then
        return {}
    end

    local quotes = M.getInspectionFollowUpQuotes(
        vehicle,
        workOrder.followUpRepair,
        workOrder.followUpMaintenance,
        workOrder.workshopType,
        inspectionLevel,
        workOrder.options,
        inspectedAttachmentId
    )
    if #quotes == 0 then
        return {}
    end

    local appended = {}
    for _, quote in ipairs(quotes) do
        local procedure = quote.descriptor
        if not hasDuplicateProcedure(workOrder, procedure)
            and not hasComponentReplacementConflict(workOrder, procedure)
            and not hasFluidProcedureConflict(workOrder, procedure)
            and not hasAdditionalWorkGroupConflict(workOrder, procedure) then
            appended[#appended + 1] = appendProcedure(
                workOrder,
                procedure,
                quote.price,
                quote.duration,
                quote.materialPrice,
                quote.laborPrice,
                true,
                quote.lines
            )
        end
    end
    if #appended == 0 then
        return {}
    end

    updateWorkOrderTotals(vehicle, workOrder)
    local charge = math.max(
        (tonumber(workOrder.totalPrice) or 0) - (tonumber(workOrder.paidAmount) or 0),
        0
    )
    local farm = getServiceFarm(vehicle, workOrder)
    if charge > 0
        and (getFarmBalance(farm) < charge
            or not changeWorkOrderBalance(vehicle, -charge, workOrder)) then
        for index = #workOrder.procedures, #workOrder.procedures - #appended + 1, -1 do
            table.remove(workOrder.procedures, index)
        end
        updateWorkOrderTotals(vehicle, workOrder)
        notifyFollowUpCancelled(charge)
        return {}
    end
    workOrder.paidAmount = (tonumber(workOrder.paidAmount) or 0) + charge

    local appendedDuration = 0
    for _, procedure in ipairs(appended) do
        appendedDuration = appendedDuration
            + math.max(tonumber(procedure.duration) or 0, 0)
        -- A motor oil replacement is the standard trigger for the service
        -- interval reset, the same as a manual workshop order.
        if workOrder.resetServiceInterval ~= true
            and procedure.type == M.PROCEDURE_TYPES.REPLACE_FLUID
            and procedure.targetId == "motorOil" then
            workOrder.resetServiceInterval = true
        end
    end

    spec.maintenanceTimer = math.max(tonumber(spec.maintenanceTimer) or 0, 0)
        + appendedDuration
    spec.pendingProgressTotalTime = math.max(
        tonumber(spec.pendingProgressTotalTime) or 0,
        0
    ) + appendedDuration
    M.raiseDirty(vehicle)
    return appended
end

local function procedureMatchesDescriptor(procedure, descriptor)
    local normalizedProcedure = normalizeProcedureDescriptor(procedure)
    local normalizedDescriptor = normalizeProcedureDescriptor(descriptor)
    return normalizedProcedure.type == normalizedDescriptor.type
        and normalizedProcedure.targetId == normalizedDescriptor.targetId
        and normalizedProcedure.attachmentId == normalizedDescriptor.attachmentId
        and normalizedProcedure.breakdownId == normalizedDescriptor.breakdownId
        and normalizedProcedure.partType == normalizedDescriptor.partType
        and normalizedProcedure.consumableQuality == normalizedDescriptor.consumableQuality
        and normalizedProcedure.inspectionLevel == normalizedDescriptor.inspectionLevel
end

local function hasMatchingFollowUpQuote(procedure, quotes)
    for _, quote in ipairs(quotes or {}) do
        if procedureMatchesDescriptor(procedure, quote.descriptor) then
            return true
        end
    end
    return false
end

-- Classify the procedures that were actually appended, rather than the
-- selected options. A repair and maintenance package may share one procedure,
-- in which case it represents both kinds of planned work.
local function getFollowUpNotificationKey(vehicle, workOrder, inspectionLevel,
    procedures, inspectedAttachmentId)
    if procedures == nil or #procedures == 0 then
        return nil
    end

    local repairQuotes = M.getInspectionFollowUpQuotes(
        vehicle,
        workOrder.followUpRepair,
        M.FOLLOW_UP.MAINTENANCE.NONE,
        workOrder.workshopType,
        inspectionLevel,
        workOrder.options,
        inspectedAttachmentId
    )
    local maintenanceQuotes = M.getInspectionFollowUpQuotes(
        vehicle,
        M.FOLLOW_UP.REPAIR.NONE,
        workOrder.followUpMaintenance,
        workOrder.workshopType,
        inspectionLevel
    )
    local hasRepair, hasMaintenance = false, false
    for _, procedure in ipairs(procedures or {}) do
        hasRepair = hasRepair or hasMatchingFollowUpQuote(procedure, repairQuotes)
        hasMaintenance = hasMaintenance
            or hasMatchingFollowUpQuote(procedure, maintenanceQuotes)
    end

    if hasRepair and hasMaintenance then
        return "ads_ws_notification_followup_repair_and_maintenance"
    elseif hasRepair then
        return "ads_ws_notification_followup_repair"
    elseif hasMaintenance then
        return "ads_ws_notification_followup_maintenance"
    end
    return nil
end

local function getInspectionOutcomeKey(vehicle, inspectionLevel, snapshot)
    snapshot = snapshot or deserializeInspectionSnapshot(
        M.getVehicleSpec(vehicle).lastInspectionSnapshot or ""
    )
    local highestRecommendation = nil
    local faultedComponents = {}
    for breakdownId, breakdown in pairs(snapshot.breakdowns or {}) do
        local isComponentBreakdown = ADS_VehiclePerformance ~= nil
            and ADS_VehiclePerformance.isComponentBreakdown ~= nil
            and ADS_VehiclePerformance.isComponentBreakdown(breakdownId)
        if type(breakdown) == "table" and isComponentBreakdown then
            highestRecommendation = "critical"
            if breakdown.componentId ~= nil then
                faultedComponents[breakdown.componentId] = true
            end
        end
    end

    if inspectionLevel >= M.INSPECTION_LEVELS.CONSUMABLES then
        for _, definition in ipairs(ADS_Components.getApplicableComponents(vehicle)) do
            local state = snapshot.components ~= nil
                and snapshot.components[definition.id] or nil
            if state ~= nil then
                local statusId = M.getComponentStatusId(
                    inspectionLevel,
                    true,
                    faultedComponents[definition.id] == true,
                    tonumber(state.resource),
                    ADS_Components.getComponentStressRatio(state)
                )
                local recommendation = M.getComponentRecommendation(statusId)
                if recommendation == "critical" then
                    highestRecommendation = "critical"
                elseif recommendation == "recommended"
                    and highestRecommendation == nil then
                    highestRecommendation = "recommended"
                end
            end
        end
    end

    if inspectionLevel >= M.INSPECTION_LEVELS.BREAKDOWNS then
        for consumableId, state in pairs(snapshot.consumables or {}) do
            if ADS_Consumables.isConsumableApplicable(vehicle, consumableId) then
                local currentState = ADS_Consumables.getConsumableState(
                    vehicle,
                    consumableId
                )
                local recommendation = currentState ~= nil
                    and currentState.installed == false and "critical"
                    or M.getConsumableRecommendation(
                        state,
                        ADS_Consumables.getConsumableKind(consumableId),
                        consumableId
                    )
                if recommendation == "critical" then
                    highestRecommendation = "critical"
                elseif recommendation == "recommended"
                    and highestRecommendation == nil then
                    highestRecommendation = "recommended"
                end
            end
        end
    end

    return "ads_ws_notification_inspection_" .. (highestRecommendation or "all_good")
end

local function notifyInspectionCompleted(vehicle, procedure, inspectionSnapshot,
    followUpProcedures, attachmentInspection)
    if ADS_VehicleChangeStatusEvent == nil
        or ADS_VehicleChangeStatusEvent.sendLocalized == nil then
        return
    end
    local level = procedure.inspectionLevel
    local textKey = getInspectionOutcomeKey(vehicle, level, inspectionSnapshot)
    if attachmentInspection ~= nil and textKey ~= "ads_ws_notification_inspection_critical" then
        local loaderKey = getInspectionOutcomeKey(
            attachmentInspection.vehicle, level, attachmentInspection.snapshot
        )
        if textKey == "ads_ws_notification_inspection_all_good"
            or loaderKey == "ads_ws_notification_inspection_critical" then
            textKey = loaderKey
        end
    end
    local followUpKey = getFollowUpNotificationKey(
        vehicle,
        M.getVehicleSpec(vehicle).workOrder,
        level,
        followUpProcedures,
        attachmentInspection ~= nil and procedure.attachmentId or nil
    )
    if followUpKey ~= nil then
        textKey = textKey .. "_followup"
    end
    ADS_VehicleChangeStatusEvent.sendLocalized(
        vehicle,
        textKey,
        followUpKey ~= nil and {vehicle:getFullName(), "$l10n_" .. followUpKey}
            or {vehicle:getFullName()}
    )
end

local function workOrderHasNonInspectionWork(workOrder)
    for _, procedure in ipairs(workOrder.completedProcedures or {}) do
        if procedure.type ~= M.PROCEDURE_TYPES.INSPECTION then
            return true
        end
    end
    return false
end

-- The authoritative invoice of a refused draft, in the order the client
-- listed the work. The shape follows calculateOrderTotals and quoteProcedure,
-- so the confirmation window presents it like a local quote.
local function buildOrderQuote(workOrder, totals)
    local procedures = {}
    for index, procedure in ipairs(workOrder.procedures) do
        procedures[index] = {
            id = procedure.id,
            type = procedure.type,
            targetId = procedure.targetId,
            price = procedure.price,
            materialPrice = procedure.materialPrice,
            laborPrice = procedure.laborPrice,
            workHours = (tonumber(procedure.duration) or 0) / 3600000,
            lines = copyPriceLines(procedure.priceLines)
        }
    end
    table.sort(procedures, function(first, second) return first.id < second.id end)
    return {
        procedures = procedures,
        suppliesPrice = totals.suppliesPrice,
        orderLines = copyPriceLines(totals.orderLines) or {},
        totalPrice = totals.totalPrice,
        workHours = totals.workHours,
        startDelayHours = totals.startDelayHours,
        priceMultiplier = getWorkshopWorkPriceMultiplier()
    }
end

--- One log line of a quote for a price mismatch. vehicle adds the inputs of
--- this peer and must be nil for a quote received from the other one.
function M.describeOrderQuote(vehicle, quote)
    local parts = {string.format("total=%.2f supplies=%.2f priceMultiplier=%.2f",
        tonumber(quote.totalPrice) or 0, tonumber(quote.suppliesPrice) or 0,
        tonumber(quote.priceMultiplier) or getWorkshopWorkPriceMultiplier())}
    local spec = vehicle ~= nil and M.getVehicleSpec(vehicle) or nil
    if spec ~= nil then
        local capacities = spec.fluidCapacities or {}
        parts[#parts + 1] = string.format(
            "maintainability=%.2f oil=%.1fL utto=%.1fL hydraulic=%.1fL coolant=%.1fL",
            tonumber(spec.maintainability) or 1, tonumber(capacities.motorOilLiters) or 0,
            tonumber(capacities.transmissionHydraulicOilLiters) or 0,
            tonumber(capacities.hydraulicOilLiters) or 0, tonumber(capacities.coolantLiters) or 0)
    end
    for _, quoted in ipairs(quote.procedures or {}) do
        local procedure = quoted.procedure or quoted
        parts[#parts + 1] = string.format("%s:%s price=%.2f material=%.2f labor=%.2f",
            tostring(procedure.type), tostring(procedure.targetId), tonumber(quoted.price) or 0,
            tonumber(quoted.materialPrice) or 0, tonumber(quoted.laborPrice) or 0)
    end
    for _, line in ipairs(quote.orderLines or {}) do
        parts[#parts + 1] = string.format("%s=%.2f", tostring(line.id), tonumber(line.amount) or 0)
    end
    return table.concat(parts, " | ")
end

--- Starts the draft of the vehicle. A refusal with "priceChanged" also returns
--- the server quote; the player has to confirm it in a new request.
function M.startWorkOrder(vehicle, expectedTotalPrice)
    if vehicle == nil or M.getVehicleSpec(vehicle) == nil or not vehicle.isServer then
        return false, "serverOnly"
    end
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle)
        and not ADS_UsedVehicles.isWorkOrderAllowed(vehicle, M.getVehicleSpec(vehicle).workOrder) then
        return false, "vehicleForSale"
    end
    if vehicle.spec_AdvancedDamageSystemImplement ~= nil then
        AdvancedDamageSystemImplement.flushInactiveSimulation(vehicle)
    elseif AdvancedDamageSystem.flushInactiveSimulation ~= nil then
        AdvancedDamageSystem.flushInactiveSimulation(vehicle)
    end
    local spec = M.getVehicleSpec(vehicle)
    local workOrder = spec.workOrder
    if workOrder == nil or workOrder.status ~= M.WORK_ORDER_STATUS.DRAFT then
        return false, "workOrderNotReady"
    elseif #workOrder.procedures == 0 then
        return false, "emptyWorkOrder"
    elseif spec.currentState ~= AdvancedDamageSystem.STATUS.READY
        or (spec.maintenanceTimer or 0) > 0 then
        return false, "vehicleAlreadyServiced"
    end

    local ctx = ADS_Workshop.resolveContext(workOrder.workshopType, vehicle)
    local validOptions, optionReason = ADS_Workshop.validateOrderOptions(
        ctx,
        vehicle,
        workOrder.options
    )
    if validOptions ~= true then
        return false, optionReason or "orderOptionUnavailable"
    end
    local canProgress, progressReason, initialHold = ADS_Workshop.canProgressWorkOrder(
        ctx,
        vehicle,
        workOrder
    )
    if not canProgress and initialHold == nil then
        return false, progressReason or "workshopClosed"
    end

    -- Fresh allocation is shared with the dialog. Never accept a client
    -- snapshot or count one box twice; the same allocation is reserved below.
    local partsInventory = nil
    local partsAllocation = nil
    local stockPlan = nil
    local canBuyMissing = false
    if ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.usesPhysicalParts(ctx, vehicle) then
        canBuyMissing = ADS_PlayerWorkshop.canBuyMissingParts ~= nil
            and ADS_PlayerWorkshop.canBuyMissingParts(ctx, vehicle)
        partsInventory = ADS_PlayerWorkshop.scanParts(vehicle, ctx)
        local partsOk, partsReason, allocation = ADS_PlayerWorkshop.checkOrderParts(
            vehicle, workOrder.procedures, partsInventory, {ctx = ctx, allowMissing = canBuyMissing})
        if not partsOk then
            return false, partsReason
        end
        partsAllocation = allocation
        -- The staff needs the materials of the whole order on the shelves (D1);
        -- in STORAGE_FIRST missing materials are bought instead of blocking.
        if ADS_PlayerWorkshop.usesStockMaterials ~= nil and ADS_PlayerWorkshop.usesStockMaterials(ctx, vehicle) then
            local stockOk, stockReason, plan = ADS_PlayerWorkshop.checkOrderStock(
                vehicle, workOrder.procedures, partsInventory, ctx, {allowMissing = canBuyMissing})
            if not stockOk then
                return false, stockReason
            end
            stockPlan = plan
        end
    end

    -- Re-quote every procedure against the fresh context: the stored prices
    -- are only valid for the state they were quoted at.
    for index, procedure in ipairs(workOrder.procedures) do
        -- False means buy. A nil decision would recheck the full inventory
        -- for this line, including material allocated to previous lines.
        local stockFromStorage = stockPlan and stockPlan[index]
        local quote = M.quoteProcedure(vehicle, procedure, ctx, {
            orderOptions = workOrder.options,
            partsInventory = partsInventory,
            procedureFromStorage = partsAllocation ~= nil and partsAllocation[index] ~= nil
                and partsAllocation[index].fromStorage or nil,
            stockFromStorage = stockFromStorage
        })
        if not quote.allowed then
            return false, quote.reason
        end
        procedure.price = quote.price
        procedure.materialPrice = quote.materialPrice
        procedure.laborPrice = quote.laborPrice
        procedure.duration = quote.duration
        procedure.remainingTime = quote.duration
        procedure.priceLines = copyPriceLines(quote.lines)
        -- Bought stock materials are paid upfront in procedure.price; mark
        -- stockCost = 0 so takeProcedureStock does not draw from the shelves.
        if canBuyMissing and stockFromStorage == false then
            procedure.stockCost = 0
        end
    end
    table.sort(workOrder.procedures, function(first, second)
        local firstPriority = M.PROCEDURE_PRIORITY[first.type] or 999
        local secondPriority = M.PROCEDURE_PRIORITY[second.type] or 999
        return firstPriority == secondPriority and first.id < second.id
            or firstPriority < secondPriority
    end)
    local totals = updateWorkOrderTotals(vehicle, workOrder, ctx)

    -- The client pays exactly the sum it saw in the confirmation window; a
    -- drifted price cancels the draft instead of charging a surprise amount.
    -- Prices carry cents, so a tiny rounding difference is tolerated.
    if expectedTotalPrice ~= nil and math.abs(
        (tonumber(workOrder.totalPrice) or 0) - (tonumber(expectedTotalPrice) or 0)
    ) > 1 then
        return false, "priceChanged", buildOrderQuote(workOrder, totals)
    end

    if (workOrder.mechanicFarmId or 0) > 0
        and (workOrder.totalPrice > 0 or not ADS_Workshop.hasServicePartner(vehicle, workOrder.mechanicFarmId)) then
        return false, "permissionDenied"
    end

    -- Self-service: the boxes are reserved before any money moves; a failed
    -- payment frees them again.
    if partsAllocation ~= nil then
        local reservedOk, reservedReason = ADS_PlayerWorkshop.reserveOrderParts(vehicle, workOrder, partsAllocation)
        if not reservedOk then
            return false, reservedReason
        end
    end
    local farm = getServiceFarm(vehicle, workOrder)
    local paymentReason = nil
    if farm == nil then
        paymentReason = "farmNotFound"
    elseif workOrder.totalPrice > 0 and getFarmBalance(farm) < workOrder.totalPrice then
        paymentReason = "insufficientFunds"
    elseif not changeWorkOrderBalance(vehicle, -workOrder.totalPrice, workOrder, true) then
        paymentReason = "paymentFailed"
    end
    if paymentReason ~= nil then
        if partsAllocation ~= nil then
            ADS_PlayerWorkshop.releaseOrderParts(vehicle, workOrder)
        end
        return false, paymentReason
    end

    for _, procedure in ipairs(workOrder.procedures) do
        procedure.paid = true
        procedure.status = M.PROCEDURE_STATUS.PENDING
        procedure.remainingTime = procedure.duration
    end
    workOrder.paidAmount = workOrder.totalPrice
    workOrder.status = M.WORK_ORDER_STATUS.RUNNING
    workOrder.hold = copyWorkOrderHold(initialHold)
    -- The start delay of the order (a dealer queue, a mobile workshop trip)
    -- becomes an explicit hold, unless a progress rule already holds the
    -- order longer.
    local startDelayQuotes = {}
    for _, procedure in ipairs(workOrder.procedures) do
        startDelayQuotes[#startDelayQuotes + 1] = {procedure = procedure}
    end
    local startDelayHours, startDelayLabel = ADS_Workshop.collectStartDelay(ctx, vehicle, {
        quotes = startDelayQuotes,
        options = workOrder.options or {}
    }, {holdOnly = true})
    if startDelayHours > 0 and startDelayLabel ~= nil then
        local untilHours = ADS_Workshop.getAbsoluteHours() + startDelayHours
        local currentUntil = workOrder.hold ~= nil
            and tonumber(workOrder.hold.untilHours) or nil
        if workOrder.hold == nil or (currentUntil ~= nil and currentUntil < untilHours) then
            workOrder.hold = {
                labelKey = startDelayLabel,
                untilHours = untilHours,
                explicit = true
            }
        end
    end
    workOrder.procedures[1].status = M.PROCEDURE_STATUS.RUNNING
    setRunningWorkOrderState(vehicle)
    -- An implement has no engine to stop. Shut down its own drive as soon
    -- as payment succeeds, before the next scheduled implement update.
    if vehicle.spec_mower ~= nil then ADS_Mowers.stopBlockedWork(vehicle) end
    addOrderChargeLogEntry(vehicle, workOrder)
    spec.maintenanceTimer = workOrder.totalDuration
    spec.maintenanceClockHours = ADS_Workshop.getAbsoluteHours()
    spec.pendingProgressStepIndex = 0
    spec.pendingProgressTotalTime = workOrder.totalDuration
    spec.pendingProgressElapsedTime = 0
    if vehicle.stopMotor ~= nil and vehicle:getIsOperating() then
        vehicle:stopMotor()
    end
    -- Self-service work keeps the vehicle selectable with Tab (the player
    -- works on it and may switch to another vehicle).
    if not (ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isSelfService(ctx)) then
        setVehicleWorkshopLock(vehicle, true)
    end
    M.raiseDirty(vehicle)
    if ADS_VehicleChangeStatusEvent ~= nil then
        ADS_VehicleChangeStatusEvent.send(vehicle)
    end
    ADS_Workshop.emit(ADS_Workshop.EVENTS.WORK_ORDER_STARTED, ctx, vehicle, workOrder)
    return true, workOrder
end

function M.submitWorkOrder(vehicle, workshopType, descriptors, resetServiceInterval, followUpRepair, followUpMaintenance, expectedTotalPrice, orderOptions, actorFarmId)
    if vehicle == nil or M.getVehicleSpec(vehicle) == nil or not vehicle.isServer then
        return false, "serverOnly"
    elseif type(descriptors) ~= "table" or #descriptors == 0 then
        return false, "emptyWorkOrder"
    elseif actorFarmId ~= nil and not ADS_Workshop.canSubmitAsFarm(vehicle, workshopType, actorFarmId) then
        return false, "permissionDenied"
    end

    local workOrder, errorCode = M.createWorkOrder(
        vehicle,
        workshopType,
        followUpRepair,
        followUpMaintenance,
        orderOptions,
        actorFarmId
    )
    if workOrder == nil then
        return false, errorCode
    end
    workOrder.resetServiceInterval = resetServiceInterval == true
        and (tonumber(workOrder.customerFarmId) or 0) == 0
    if (workOrder.mechanicFarmId or 0) > 0 then
        workOrder.followUpRepair = M.FOLLOW_UP.REPAIR.NONE
        workOrder.followUpMaintenance = M.FOLLOW_UP.MAINTENANCE.NONE
    end

    for _, descriptor in ipairs(descriptors) do
        local procedure, procedureError = M.addWorkOrderProcedure(vehicle, descriptor)
        if procedure == nil then
            M.getVehicleSpec(vehicle).workOrder = nil
            M.raiseDirty(vehicle)
            return false, procedureError
        end
    end

    local started, result, serverQuote = M.startWorkOrder(vehicle, expectedTotalPrice)
    if not started then
        M.getVehicleSpec(vehicle).workOrder = nil
        M.raiseDirty(vehicle)
        return false, result, serverQuote
    end
    return true, result
end

-- Internal lifecycle calls cancel the current order. Player requests must
-- still match the order shown when the action was offered.
function M.cancelWorkOrder(vehicle, expectedWorkOrderId)
    if vehicle == nil or M.getVehicleSpec(vehicle) == nil or not vehicle.isServer then
        return false, "serverOnly"
    end
    local workOrder = M.getVehicleSpec(vehicle).workOrder
    if workOrder == nil
        or (expectedWorkOrderId ~= nil and (expectedWorkOrderId <= 0 or workOrder.id ~= expectedWorkOrderId))
        or (workOrder.status ~= M.WORK_ORDER_STATUS.DRAFT
            and workOrder.status ~= M.WORK_ORDER_STATUS.RUNNING) then
        return false, "workOrderNotCancellable"
    end

    local refund, finishReturns = 0, nil
    if workOrder.status == M.WORK_ORDER_STATUS.RUNNING then
        for _, procedure in ipairs(workOrder.procedures) do
            if procedure.paid and procedure.status ~= M.PROCEDURE_STATUS.COMPLETED then
                refund = refund + procedure.price
            end
        end
        for _, line in ipairs(workOrder.orderLines or {}) do
            if line.refundable ~= false then
                refund = refund + (tonumber(line.amount) or 0)
            end
        end
        refund = math.max(refund, 0)
        if (workOrder.guestProviderFarmId or 0) > 0 then
            refund = math.min(refund, workOrder.paidAmount)
        end
        if ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.prepareStockReturns ~= nil then
            finishReturns = ADS_PlayerWorkshop.prepareStockReturns(vehicle, workOrder)
            if finishReturns == false then return false, "refundFailed" end
        end
        if refund > 0 and not changeWorkOrderBalance(vehicle, refund, workOrder) then
            if finishReturns ~= nil then finishReturns(false) end
            return false, "refundFailed"
        end
        for _, procedure in ipairs(workOrder.procedures) do
            if procedure.status ~= M.PROCEDURE_STATUS.COMPLETED then
                procedure.paid = false
                procedure.stockPartState, procedure.stockPartPosition = nil, nil
            end
        end
        workOrder.paidAmount = math.max(workOrder.paidAmount - refund, 0)
        settleCancelledOrderChargeLogEntry(vehicle, workOrder)
    end
    if ADS_PlayerWorkshop ~= nil then
        ADS_PlayerWorkshop.releaseOrderParts(vehicle, workOrder)
    end
    finishWorkOrderLifecycle(vehicle, M.WORK_ORDER_STATUS.CANCELLED, refund)
    if finishReturns ~= nil then finishReturns(true) end
    return true, refund
end

local function workOrderHoldEquals(first, second)
    if first == nil or second == nil then
        return first == second
    end
    return first.labelKey == second.labelKey
        and first.shortage == second.shortage
        and tonumber(first.untilHours) == tonumber(second.untilHours)
        and (first.explicit == true) == (second.explicit == true)
end

--- Server only: keeps a running work order waiting with a player visible
--- status (labelKey) until the absolute game hour untilHours, or until
--- clearWorkOrderHold when untilHours is nil. The built-in "explicitHold"
--- progress rule of ADS_Workshop enforces the hold, so mechanics can set it
--- from event listeners (e.g. after an inspection) without their own rule.
function M.setWorkOrderHold(vehicle, labelKey, untilHours)
    local spec = M.getVehicleSpec(vehicle)
    if spec == nil or not vehicle.isServer then
        return false, "serverOnly"
    elseif spec.workOrder == nil
        or spec.workOrder.status ~= M.WORK_ORDER_STATUS.RUNNING then
        return false, "workOrderNotRunning"
    end
    labelKey = tostring(labelKey or "")
    if labelKey == "" then
        return false, "invalidHold"
    end
    local hold = {
        labelKey = labelKey,
        untilHours = untilHours ~= nil and tonumber(untilHours) or nil,
        explicit = true
    }
    if workOrderHoldEquals(spec.workOrder.hold, hold) then
        return true, false
    end
    spec.workOrder.hold = hold
    M.raiseDirty(vehicle)
    return true, true
end

function M.clearWorkOrderHold(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    if spec == nil or not vehicle.isServer then
        return false, "serverOnly"
    elseif spec.workOrder == nil then
        return false, "workOrderNotFound"
    elseif spec.workOrder.hold == nil then
        return true, false
    end
    spec.workOrder.hold = nil
    M.raiseDirty(vehicle)
    return true, true
end

local function updateWorkOrderProgressHold(vehicle, ctx, workOrder, options)
    local canProgress, progressReason, holdInfo = ADS_Workshop.canProgressWorkOrder(
        ctx,
        vehicle,
        workOrder,
        options
    )
    if not canProgress then
        if progressReason == "workshopClosed" then
            -- The schedule has priority over extension rules. Probe the rules
            -- during closed hours so a queue/arrival hold remains current.
            local _, _, scheduledHold = ADS_Workshop.canProgressWorkOrder(
                ctx, vehicle, workOrder, {ignoreSchedule = true})
            holdInfo = scheduledHold
        end
        if not workOrderHoldEquals(workOrder.hold, holdInfo) then
            workOrder.hold = copyWorkOrderHold(holdInfo)
            M.raiseDirty(vehicle)
        end
        return false
    end
    if workOrder.hold ~= nil then
        workOrder.hold = nil
        M.raiseDirty(vehicle)
    end
    return true
end

local function hasMissingComponentTarget(vehicle, procedure)
    if procedure == nil or procedure.attachmentId == nil then return false end
    local target
    if procedure.type == M.PROCEDURE_TYPES.INSPECTION then
        target = M.getWorkshopAttachment(vehicle, procedure.attachmentId)
    elseif procedure.type == M.PROCEDURE_TYPES.LUBRICATE then
        target = M.getLubricationTarget(vehicle, procedure.targetId, procedure.attachmentId)
    else
        target = M.getComponentProcedureTarget(vehicle, procedure)
    end
    if target ~= nil then return false end
    procedure.status = M.PROCEDURE_STATUS.FAILED
    M.cancelWorkOrder(vehicle)
    return true
end

--- Advances a running work order. options.ignoreSchedule skips the working
--- hours check (the forced completion path); see
--- ADS_Workshop.canProgressWorkOrder.
function M.processWorkOrder(vehicle, dt, options)
    if vehicle == nil or M.getVehicleSpec(vehicle) == nil or not vehicle.isServer then
        return false
    end
    local spec = M.getVehicleSpec(vehicle)
    local workOrder = spec.workOrder
    if workOrder == nil or workOrder.status ~= M.WORK_ORDER_STATUS.RUNNING then
        return false
    end
    if (ADS_ImplementState ~= nil and ADS_ImplementState.isMountedFrontLoader ~= nil
        and ADS_ImplementState.isMountedFrontLoader(vehicle))
        or (ADS_Headers ~= nil and ADS_Headers.getCombine(vehicle) ~= nil) then
        M.cancelWorkOrder(vehicle)
        return false, "invalidVehicle"
    end
    spec.maintenanceClockHours = ADS_Workshop.getAbsoluteHours()
    local ctx = ADS_Workshop.resolveContext(workOrder.workshopType, vehicle)
    if ADS_PlayerWorkshop ~= nil then
        ADS_PlayerWorkshop.updateServerSession(ctx, vehicle)
    end
    local firstProcedure = workOrder.procedures[1]
    if hasMissingComponentTarget(vehicle, firstProcedure) then
        return false, "procedureFailed", firstProcedure
    end
    if not updateWorkOrderProgressHold(vehicle, ctx, workOrder, options) then return true end

    -- A workshop that works in real time (the player in person) is not
    -- sped up by the time scale: one norm hour takes realSecondsPerWorkHour.
    local realSecondsPerWorkHour = ADS_Workshop.getRealSecondsPerWorkHour(ctx)
    local elapsed = math.max(tonumber(dt) or 0, 0) * getSafeMissionTimeScale()
    if realSecondsPerWorkHour > 0 then
        elapsed = math.max(tonumber(dt) or 0, 0) * 3600 / realSecondsPerWorkHour
    end
    local stateChanged = false
    local guard = #workOrder.procedures + 1
    while elapsed > 0 and #workOrder.procedures > 0 and guard > 0 do
        guard = guard - 1
        local procedure = workOrder.procedures[1]
        -- A single tick can finish several operations. Recheck the next
        -- trade before spending the remaining time on a different specialist.
        if procedure ~= firstProcedure then
            if hasMissingComponentTarget(vehicle, procedure) then
                return false, "procedureFailed", procedure
            end
            if not updateWorkOrderProgressHold(vehicle, ctx, workOrder, options) then break end
        end
        -- Self-service: a procedure begins only with its parts box at hand.
        if ADS_PlayerWorkshop ~= nil
            and not ADS_PlayerWorkshop.canBeginProcedure(ctx, vehicle, workOrder, procedure, options) then
            break
        end
        if procedure.status == M.PROCEDURE_STATUS.PENDING then
            procedure.status = M.PROCEDURE_STATUS.RUNNING
        end
        local remaining = math.max(tonumber(procedure.remainingTime) or procedure.duration, 0)
        local manualBoltLocked = ADS_PlayerWorkshop ~= nil
            and ADS_PlayerWorkshop.isManualDismantleLocked ~= nil
            and ADS_PlayerWorkshop.isManualDismantleLocked(ctx, procedure, options)
        if manualBoltLocked and remaining > 0 then
            break
        end
        local progressed = math.min(elapsed, remaining)
        procedure.remainingTime = remaining - progressed
        elapsed = elapsed - progressed
        spec.maintenanceTimer = math.max((spec.maintenanceTimer or 0) - progressed, 0)
        spec.pendingProgressElapsedTime = math.min(
            (spec.pendingProgressElapsedTime or 0) + progressed,
            spec.pendingProgressTotalTime or 0
        )

        if procedure.remainingTime <= 0 then
            local procedureApplied, inspectionSnapshot, attachmentInspection = applyWorkOrderProcedure(
                vehicle,
                workOrder,
                procedure
            )
            if not procedureApplied then
                procedure.status = M.PROCEDURE_STATUS.FAILED
                M.cancelWorkOrder(vehicle)
                return false, "procedureFailed", procedure
            end
            procedure.status = M.PROCEDURE_STATUS.COMPLETED
            ADS_Workshop.emit(
                ADS_Workshop.EVENTS.PROCEDURE_COMPLETED,
                ctx,
                vehicle,
                workOrder,
                procedure
            )
            table.remove(workOrder.procedures, 1)
            workOrder.completedProcedures[#workOrder.completedProcedures + 1] = procedure
            spec.pendingProgressStepIndex = #workOrder.completedProcedures
            -- The inspection results decide the automatic follow-up work, so
            -- the planned work is materialized only now.
            if procedure.type == M.PROCEDURE_TYPES.INSPECTION then
                local followUpProcedures = appendFollowUpProcedures(
                    vehicle,
                    workOrder,
                    procedure.inspectionLevel,
                    attachmentInspection ~= nil and procedure.attachmentId or nil
                )
                notifyInspectionCompleted(
                    vehicle,
                    procedure,
                    inspectionSnapshot,
                    followUpProcedures,
                    attachmentInspection
                )
            end
            if workOrder.procedures[1] ~= nil then
                workOrder.procedures[1].status = M.PROCEDURE_STATUS.RUNNING
                stateChanged = setRunningWorkOrderState(vehicle) or stateChanged
            end
        else
            break
        end
    end

    if #workOrder.procedures == 0 then
        local notifyWorkCompleted = workOrderHasNonInspectionWork(workOrder)
        if workOrder.resetServiceInterval == true and vehicle.spec_AdvancedDamageSystem ~= nil then
            spec.serviceIntervalResetOperatingHours = ADS_Utils.getOperatingHours(vehicle)
        end
        finishWorkOrderLifecycle(vehicle, M.WORK_ORDER_STATUS.COMPLETED)
        if notifyWorkCompleted
            and ADS_VehicleChangeStatusEvent ~= nil
            and ADS_VehicleChangeStatusEvent.sendLocalized ~= nil then
            ADS_VehicleChangeStatusEvent.sendLocalized(
                vehicle,
                "ads_ws_notification_work_completed",
                {vehicle:getFullName()}
            )
        end
    else
        -- The player watches their own work on the HUD, so it needs finer steps.
        M.markDirty(vehicle, realSecondsPerWorkHour > 0
            and ADS_Config.MAINTENANCE.PLAYER_PROGRESS_SYNC_INTERVAL_MS or nil)
        if stateChanged and ADS_VehicleChangeStatusEvent ~= nil then
            ADS_VehicleChangeStatusEvent.send(vehicle)
        end
    end
    return true
end

-- ==========================================================
--                    SERVICE LIFECYCLE
-- ==========================================================

-- ----------------------------------------------------------
--                     FORCE COMPLETION
-- ----------------------------------------------------------

function M.forceFinishService(vehicle)
    if vehicle == nil or M.getVehicleSpec(vehicle) == nil or not vehicle.isServer then
        return false
    end

    local spec = M.getVehicleSpec(vehicle)
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle)
        and (spec.workOrder == nil or spec.workOrder.status ~= M.WORK_ORDER_STATUS.RUNNING
            or not ADS_UsedVehicles.isWorkOrderAllowed(vehicle, spec.workOrder)) then
        return false
    end

    if spec.workOrder ~= nil and spec.workOrder.status == M.WORK_ORDER_STATUS.RUNNING then
        local guard = #spec.workOrder.procedures + 1
        while spec.workOrder.status == M.WORK_ORDER_STATUS.RUNNING and guard > 0 do
            guard = guard - 1
            local current = spec.workOrder.procedures[1]
            local remaining = current ~= nil and current.remainingTime or 0
            M.processWorkOrder(
                vehicle,
                math.max(remaining / getSafeMissionTimeScale() + 1, 1),
                {ignoreSchedule = true}
            )
        end
        return spec.workOrder.status == M.WORK_ORDER_STATUS.COMPLETED
    end
    if spec.currentState == AdvancedDamageSystem.STATUS.READY then
        return false
    end

    local remainingMs = math.max(spec.maintenanceTimer or 0, 0)
    local forceDt = math.max(math.ceil(remainingMs / getSafeMissionTimeScale()) + 1, 1)

    local ok, err = pcall(function()
        vehicle:processService(forceDt, {ignoreSchedule = true})
    end)

    if not ok then
        log_dbg(string.format(
            "Failed to force-finish service for '%s': %s",
            vehicle:getFullName(),
            tostring(err)
        ))
        return false
    end

    if spec.currentState ~= AdvancedDamageSystem.STATUS.READY then
        spec.pendingProgressElapsedTime = spec.pendingProgressTotalTime or 0
        spec.maintenanceTimer = 0
        vehicle:completeService()
    end

    return true
end

-- ----------------------------------------------------------
--                       SERVICE START
-- ----------------------------------------------------------

function M.initService(vehicle, serviceType, workshopType, optionOne, optionTwo, optionThree)
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then
        return
    end
    local spec = M.getVehicleSpec(vehicle)
    local states = AdvancedDamageSystem.STATUS
    local config = ADS_Config.MAINTENANCE
    local totalTimeMs = 0

    if serviceType ~= states.INSPECTION
        and serviceType ~= states.MAINTENANCE
        and serviceType ~= states.REPAIR then
        return
    end

    if vehicle:getCurrentStatus() ~= states.READY or (spec.maintenanceTimer or 0) ~= 0 then
        return
    end

    if ADS_Main ~= nil
        and ADS_Main.isWorkshopTypeOpen ~= nil
        and not ADS_Main:isWorkshopTypeOpen(workshopType, vehicle) then
        return
    end

    if AdvancedDamageSystem.flushInactiveSimulation ~= nil then
        AdvancedDamageSystem.flushInactiveSimulation(vehicle)
    end
    if vehicle.spec_enterable ~= nil
        and vehicle.spec_enterable.setIsTabbable ~= nil
        and config.PARK_VEHICLE then
        vehicle.spec_enterable:setIsTabbable(false)
    end

    if vehicle:getIsOperating() then
        vehicle:stopMotor()
    end

    if serviceType == states.MAINTENANCE then
        optionOne = AdvancedDamageSystem.MAINTENANCE_TYPES.STANDARD
    end

    spec.currentState = serviceType
    spec.plannedState = states.READY
    spec.workshopType = normalizeStoredWorkshopType(workshopType)
    spec.serviceOptionOne = optionOne
    spec.serviceOptionTwo = optionTwo
    spec.serviceOptionThree = optionThree
    M.resetPendingState(spec)

    if serviceType == states.INSPECTION or serviceType == states.MAINTENANCE then
        if serviceType == states.INSPECTION then
            local key = ADS_Utils.getNameByValue(AdvancedDamageSystem.INSPECTION_TYPES, optionOne)
            if config.INSTANT_INSPECTION then
                totalTimeMs = 1000
            else
                totalTimeMs = config.INSPECTION_TIME
                    * config.GLOBAL_SERVICE_TIME_MULTIPLIER
                    * config.INSPECTION_TIME_MULTIPLIERS[key]
            end
        end

        for id, breakdown in pairs(vehicle:getActiveBreakdowns()) do
            if breakdown ~= nil and not breakdown.isVisible then
                table.insert(spec.pendingInspectionQueue, id)
            end
        end
    end

    if serviceType == states.MAINTENANCE then
        totalTimeMs = config.MAINTENANCE_TIME
            * config.GLOBAL_SERVICE_TIME_MULTIPLIER
    elseif serviceType == states.REPAIR then
        local key = ADS_Utils.getNameByValue(AdvancedDamageSystem.REPAIR_TYPES, optionOne)
        local idsToRepair = {}
        for id, breakdown in pairs(vehicle:getActiveBreakdowns()) do
            if isBreakdownSelectedForPlayerRepair(id, breakdown, optionOne) then
                table.insert(idsToRepair, id)
            end
        end

        spec.pendingRepairQueue = ADS_Utils.shallowCopy(idsToRepair)
        totalTimeMs = config.REPAIR_TIME
            * config.GLOBAL_SERVICE_TIME_MULTIPLIER
            * config.REPAIR_TIME_MULTIPLIERS[key]
            * #idsToRepair
    end

    spec.pendingSelectedBreakdowns = {}
    spec.pendingServicePrice = 0

    if totalTimeMs > 0 then
        local adjustedTotalTimeMs = totalTimeMs / spec.maintainability
        spec.maintenanceTimer = adjustedTotalTimeMs
        spec.maintenanceClockHours = ADS_Workshop.getAbsoluteHours()
        spec.pendingProgressTotalTime = adjustedTotalTimeMs
        spec.pendingProgressElapsedTime = 0
        spec.pendingProgressStepIndex = 0
        log_dbg(string.format(
            "%s initiated for %s, will take %.2f seconds. Next planned state: %s",
            spec.currentState,
            vehicle:getFullName(),
            spec.maintenanceTimer / 1000,
            spec.plannedState
        ))
    else
        spec.currentState = states.READY
        M.resetPendingState(spec)
    end

    M.raiseDirty(vehicle)
end

-- ----------------------------------------------------------
--                    SERVICE PROCESSING
-- ----------------------------------------------------------

--- Advances the legacy service path. options.ignoreSchedule skips the working
--- hours check (the forced completion path), so no caller has to fake the
--- global workshop state any more.
function M.processService(vehicle, dt, options)
    local spec = M.getVehicleSpec(vehicle)
    if spec.workOrder ~= nil and spec.workOrder.status == M.WORK_ORDER_STATUS.RUNNING then
        return M.processWorkOrder(vehicle, dt, options)
    end
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then
        return
    end
    local states = AdvancedDamageSystem.STATUS
    local vehicleState = vehicle:getCurrentStatus()
    spec.maintenanceClockHours = ADS_Workshop.getAbsoluteHours()

    if vehicleState == states.READY
        or (not (type(options) == "table" and options.ignoreSchedule == true)
            and ADS_Main ~= nil
            and ADS_Main.isWorkshopTypeOpen ~= nil
            and not ADS_Main:isWorkshopTypeOpen(spec.workshopType, vehicle)) then
        return
    end

    local timeScale = getSafeMissionTimeScale()
    local previousTimer = spec.maintenanceTimer or 0
    spec.maintenanceTimer = previousTimer - dt * timeScale
    local progressed = math.max(previousTimer - math.max(spec.maintenanceTimer, 0), 0)

    if spec.pendingProgressTotalTime > 0 then
        spec.pendingProgressElapsedTime = math.min(
            (spec.pendingProgressElapsedTime or 0) + progressed,
            spec.pendingProgressTotalTime
        )
    end

    local serviceType = spec.currentState

    if serviceType == states.INSPECTION or serviceType == states.MAINTENANCE then
        local steps = #spec.pendingInspectionQueue

        if steps > 0 and spec.pendingProgressTotalTime > 0 then
            local targetStep = math.min(
                steps,
                math.floor((spec.pendingProgressElapsedTime / spec.pendingProgressTotalTime) * steps)
            )
            while spec.pendingProgressStepIndex < targetStep do
                spec.pendingProgressStepIndex = spec.pendingProgressStepIndex + 1
                local breakdownId = spec.pendingInspectionQueue[spec.pendingProgressStepIndex]
                local breakdown = vehicle:getActiveBreakdowns()[breakdownId]

                if breakdown ~= nil and not breakdown.isVisible then
                    local definition = ADS_VehiclePerformance.ConditionRegistry[breakdownId]
                    if definition ~= nil
                        and definition.kind == ADS_VehiclePerformance.CONDITION_KINDS.COMPONENT then
                        vehicle:setBreakdownVisible(breakdownId, true)
                        table.insert(spec.pendingSelectedBreakdowns, breakdownId)
                    end
                end
            end
        end

    elseif serviceType == states.REPAIR then
        local steps = #spec.pendingRepairQueue
        if steps > 0 and spec.pendingProgressTotalTime > 0 then
            local targetStep = math.min(
                steps,
                math.floor((spec.pendingProgressElapsedTime / spec.pendingProgressTotalTime) * steps)
            )
            while spec.pendingProgressStepIndex < targetStep do
                spec.pendingProgressStepIndex = spec.pendingProgressStepIndex + 1
                local breakdownId = spec.pendingRepairQueue[spec.pendingProgressStepIndex]
                if breakdownId ~= nil and vehicle:getActiveBreakdowns()[breakdownId] ~= nil then
                    table.insert(spec.pendingSelectedBreakdowns, breakdownId)
                    vehicle:removeBreakdown(breakdownId)
                    -- TODO(component workshop): reduce the repaired component's stress.
                end
            end
        end

        -- TODO(component workshop): interpolate repaired component stress.
        vehicle:updateConditionLevel()
    end

    if (spec.maintenanceTimer or 0) <= 0 then
        spec.maintenanceTimer = 0
        vehicle:completeService()
    end
end

-- ----------------------------------------------------------
--                    SERVICE COMPLETION
-- ----------------------------------------------------------

local function showServiceNotice(vehicle, text, kind, icon)
    local mission = g_currentMission
    if ADS_Utils.isHeadlessServer() or mission.hud == nil
        or vehicle:getOwnerFarmId() ~= mission:getFarmId() then
        return
    end
    local name = vehicle:getFullName()
    if ADS_Hud ~= nil and ADS_Hud.showSideNotice ~= nil
        and ADS_Hud.showSideNotice(name, text, kind, icon) then
        return
    end
    if mission.hud.addSideNotification ~= nil then
        mission.hud:addSideNotification({ 1, 1, 1, 1 }, name .. ": " .. text)
    end
end

function M.completeService(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    local states = AdvancedDamageSystem.STATUS
    local serviceType = spec.currentState
    local optionOne = spec.serviceOptionOne
    local optionTwo = spec.serviceOptionTwo
    local optionThree = spec.serviceOptionThree
    local selectedBreakdowns = ADS_Utils.shallowCopy(spec.pendingSelectedBreakdowns or {})
    local plannedRepairCandidateIds = {}

    if serviceType == states.REPAIR then
        -- TODO(component workshop): apply the final repaired-component stress targets.
        if optionThree == true then
            spec.plannedState = states.MAINTENANCE
        end
    end

    if serviceType == states.INSPECTION or serviceType == states.MAINTENANCE then
        local needRepair = #selectedBreakdowns > 0
        for _, breakdownId in ipairs(selectedBreakdowns) do
            table.insert(plannedRepairCandidateIds, breakdownId)
        end

        for breakdownId, breakdown in pairs(vehicle:getActiveBreakdowns()) do
            if breakdown.isVisible and breakdown.isSelectedForRepair then
                needRepair = true
                table.insert(plannedRepairCandidateIds, breakdownId)
            end
        end

        if optionThree and needRepair then
            for _, breakdownId in ipairs(plannedRepairCandidateIds) do
                local breakdown = vehicle:getActiveBreakdowns()[breakdownId]
                if breakdown ~= nil and breakdown.isVisible then
                    vehicle:setBreakdownSelectedForRepair(breakdownId, true)
                end
            end
            spec.plannedState = states.REPAIR
        end
    end

    spec.pendingSelectedBreakdowns = selectedBreakdowns
    if vehicle.reconcileEffectLifecycle ~= nil then
        vehicle:reconcileEffectLifecycle()
    end
    vehicle:addEntryToMaintenanceLog(
        serviceType,
        optionOne,
        optionTwo,
        optionThree,
        spec.pendingServicePrice,
        true
    )

    local lastEntry = spec.maintenanceLog ~= nil and spec.maintenanceLog[#spec.maintenanceLog] or nil
    if lastEntry ~= nil then
        lastEntry.isVisible = true
    end

    if vehicle.spec_enterable ~= nil and vehicle.spec_enterable.setIsTabbable ~= nil then
        vehicle.spec_enterable:setIsTabbable(true)
    end

    if serviceType ~= states.INSPECTION then
        -- Dealer and own workshops wash the vehicle after the work; the
        -- mobile workshop has no cleaning equipment.
        local ctx = ADS_Workshop.getContext(spec.workshopType, vehicle)
        if ADS_Workshop.hasFeature(ctx, "vehicleCleaning") then
            vehicle:setDirtAmount(0)
            if ADS_Consumables ~= nil and ADS_Consumables.blowOutRadiatorAndAirIntake ~= nil then
                ADS_Consumables.blowOutRadiatorAndAirIntake(vehicle)
            end
        end
    end
    if serviceType == states.MAINTENANCE then
        ADS_Consumables.restoreAfterMaintenance(vehicle)
    end

    -- TODO(component workshop): replace the removed transmission stress cap with
    -- a repair effect on the component referenced by the breakdown.

    local completionMessage = string.format(
        g_i18n:getText("ads_spec_maintenance_complete_notification"), g_i18n:getText(serviceType))

    if serviceType == states.INSPECTION or serviceType == states.MAINTENANCE then
        local visibleBreakdownCount = 0
        for breakdownId, breakdown in pairs(vehicle:getActiveBreakdowns()) do
            if breakdown.isVisible then
                visibleBreakdownCount = visibleBreakdownCount + 1
            end
        end

        if visibleBreakdownCount == 0 then
            completionMessage = completionMessage
                .. ". "
                .. g_i18n:getText("ads_spec_inspection_no_issues_detected_notification")
        else
            completionMessage = completionMessage
                .. ". "
                .. string.format(
                    g_i18n:getText("ads_spec_inspection_issues_detected_notification"),
                    visibleBreakdownCount
                )
        end
    end

    showServiceNotice(vehicle, completionMessage, "success", "done")
    local completionText = vehicle:getFullName() .. ": " .. completionMessage

    if g_currentMission:getFarmId() == vehicle.ownerFarmId
        and ADS_Main.samples ~= nil
        and ADS_Main.samples.maintenanceCompleted2D ~= nil then
        if ADS_Audio ~= nil then
            ADS_Audio.play2D("ui.maintenance.completed")
        end
    end

    if vehicle.isServer and lastEntry ~= nil then
        ADS_LogEntrySyncEvent.sendToClients(vehicle, lastEntry)
    end

    spec.maintenanceTimer = 0
    M.resetPendingState(spec)
    spec.serviceOptionOne = nil
    spec.serviceOptionTwo = nil
    spec.serviceOptionThree = false

    M.raiseDirty(vehicle)

    if spec.plannedState ~= states.READY then
        local nextServiceType = spec.plannedState
        spec.plannedState = states.READY
        spec.currentState = states.READY
        local nextOptionOne
        local nextOptionTwo

        if nextServiceType == states.REPAIR then
            nextOptionOne = AdvancedDamageSystem.REPAIR_TYPES.MEDIUM
            nextOptionTwo = AdvancedDamageSystem.PART_TYPES.OEM
        elseif nextServiceType == states.MAINTENANCE then
            nextOptionOne = AdvancedDamageSystem.MAINTENANCE_TYPES.STANDARD
            nextOptionTwo = AdvancedDamageSystem.PART_TYPES.OEM
        end

        if nextServiceType == states.REPAIR then
            local repairQueueCount = 0
            for breakdownId, breakdown in pairs(vehicle:getActiveBreakdowns()) do
                if isBreakdownSelectedForPlayerRepair(
                    breakdownId,
                    breakdown,
                    AdvancedDamageSystem.REPAIR_TYPES.MEDIUM
                ) then
                    repairQueueCount = repairQueueCount + 1
                end
            end

            if repairQueueCount == 0 then
                ADS_VehicleChangeStatusEvent.send(vehicle, completionText)
                return
            end
        end

        local nextPrice = vehicle:getServicePrice(
            nextServiceType,
            nextOptionOne,
            nextOptionTwo,
            false
        )

        if g_currentMission:getMoney() >= nextPrice then
            vehicle:initService(
                nextServiceType,
                spec.workshopType,
                nextOptionOne,
                nextOptionTwo,
                false
            )
            local started = spec.currentState == nextServiceType
                and (spec.maintenanceTimer or 0) > 0

            if started then
                if nextPrice > 0 then
                    g_currentMission:addMoney(
                        -nextPrice,
                        vehicle:getOwnerFarmId(),
                        MoneyType.VEHICLE_RUNNING_COSTS,
                        true,
                        true
                    )
                end
                local nextServiceText = string.format(
                    g_i18n:getText("ads_spec_next_planned_service_notification"),
                    g_i18n:getText(nextServiceType)
                )
                showServiceNotice(vehicle, nextServiceText, "info", "repair")
            end
            ADS_VehicleChangeStatusEvent.send(vehicle, completionText)
        else
            local notEnoughMoneyText = string.format(
                g_i18n:getText("ads_spec_next_planned_service_not_enouth_money_notification"),
                g_i18n:getText(nextServiceType)
            )
            showServiceNotice(vehicle, notEnoughMoneyText, "warning", "repair")
            ADS_VehicleChangeStatusEvent.send(vehicle, completionText)
        end
    else
        spec.currentState = states.READY
        ADS_VehicleChangeStatusEvent.send(vehicle, completionText)
    end
end

-- ----------------------------------------------------------
--                   SERVICE CANCELLATION
-- ----------------------------------------------------------

function M.cancelService(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    if spec.workOrder ~= nil and spec.workOrder.status == M.WORK_ORDER_STATUS.RUNNING then
        return M.cancelWorkOrder(vehicle)
    end
    local states = AdvancedDamageSystem.STATUS
    local serviceType = spec.currentState
    if serviceType == states.READY then
        return
    end

    local optionOne = spec.serviceOptionOne
    local optionTwo = spec.serviceOptionTwo
    local optionThree = spec.serviceOptionThree
    spec.pendingSelectedBreakdowns = ADS_Utils.shallowCopy(spec.pendingSelectedBreakdowns or {})
    if vehicle.reconcileEffectLifecycle ~= nil then
        vehicle:reconcileEffectLifecycle()
    end
    vehicle:addEntryToMaintenanceLog(
        serviceType,
        optionOne,
        optionTwo,
        optionThree,
        spec.pendingServicePrice,
        false
    )

    local lastEntry = spec.maintenanceLog ~= nil and spec.maintenanceLog[#spec.maintenanceLog] or nil
    if lastEntry ~= nil then
        lastEntry.isVisible = true
    end

    if vehicle.spec_enterable ~= nil and vehicle.spec_enterable.setIsTabbable ~= nil then
        vehicle.spec_enterable:setIsTabbable(true)
    end

    local cancelMessage = string.format(
        g_i18n:getText("ads_spec_maintenance_cancelled_notification"),
        g_i18n:getText(serviceType)
    )

    showServiceNotice(vehicle, cancelMessage, "info", "repair")

    if vehicle.isServer and lastEntry ~= nil then
        ADS_LogEntrySyncEvent.sendToClients(vehicle, lastEntry)
    end

    spec.maintenanceTimer = 0
    spec.plannedState = states.READY
    spec.currentState = states.READY
    M.resetPendingState(spec)
    spec.serviceOptionOne = nil
    spec.serviceOptionTwo = nil
    spec.serviceOptionThree = false

    M.raiseDirty(vehicle)

    ADS_VehicleChangeStatusEvent.send(vehicle, vehicle:getFullName() .. ": " .. cancelMessage)
end

-- ==========================================================
--                      MAINTENANCE LOG
-- ==========================================================

-- ----------------------------------------------------------
--                      ADDING ENTRIES
-- ----------------------------------------------------------

-- Set only while runAtLogDate runs its callback.
local logDateOverride = nil

local function getLogDate()
    if logDateOverride ~= nil then
        return ADS_Utils.shallowCopy(logDateOverride)
    end
    local environment = g_currentMission.environment
    return {
        day = environment.currentDayInPeriod or 1,
        month = environment.currentPeriod,
        year = environment.currentYear
    }
end

--- Runs the callback with every new log entry dated {day, month, year} instead
--- of today. Used to generate a test history (ads_fillServiceLog).
function M.runAtLogDate(date, callback)
    logDateOverride = date
    local success, result = pcall(callback)
    logDateOverride = nil
    if not success then
        error(result, 0)
    end
    return result
end

function M.addEntryToMaintenanceLog(vehicle, serviceType, optionOne, optionTwo, optionThree, price, isCompleted, metadata)
    local spec = M.getVehicleSpec(vehicle)
    if spec == nil then
        return
    end

    local realHours = getServiceCounterOperatingHours(vehicle)

    metadata = type(metadata) == "table" and metadata or {}
    local entry = {
        id = #(spec.maintenanceLog or {}) + 1,
        type = serviceType,
        price = price ~= nil
            and price
            or vehicle:getServicePrice(serviceType, optionOne, optionTwo, optionThree),
        location = metadata.location or spec.workshopType,
        date = getLogDate(),
        optionOne = optionOne,
        optionTwo = optionTwo or "NONE",
        optionThree = optionThree,
        isVisible = false,
        isCompleted = isCompleted ~= false,
        isLegacyEntry = false,
        procedureType = metadata.procedureType,
        targetId = metadata.targetId,
        attachmentId = metadata.attachmentId,
        attachmentInspection = metadata.attachmentInspection,
        breakdownId = metadata.breakdownId,
        workOrderId = metadata.workOrderId,
        inspectionLevel = metadata.isManualService ~= true and metadata.inspectionLevel or nil,
        inspectionSnapshot = metadata.isManualService ~= true and metadata.inspectionSnapshot or nil,
        priceLines = metadata.priceLines,
        isManualService = metadata.isManualService,
        operatingHours = metadata.isManualService == true and realHours or nil,
        -- A player work is a receipt, not a vehicle inspection.
        conditionData = metadata.isManualService ~= true and {
            year = spec.year,
            operatingHours = realHours,
            age = vehicle.age or 0,
            condition = vehicle:getConditionLevel(),
            -- TODO(component report): replace the legacy fields with component data.
            service = 1.0,
            systems = {},
            components = ADS_Components.createComponentSnapshot(vehicle),
            consumables = getInspectedConsumables(vehicle, spec.consumables),
            batterySoc = tonumber(spec.batterySoc) or 1,
            batteryHealth = spec.consumables ~= nil and spec.consumables.battery ~= nil
                and tonumber(spec.consumables.battery.health) or 1,
            activeBreakdowns = ADS_Utils.deepCopy(vehicle:getActiveBreakdowns()),
            selectedBreakdowns = ADS_Utils.shallowCopy(spec.pendingSelectedBreakdowns or {}),
            activeEffects = ADS_VehiclePerformance.createEffectSnapshot(vehicle),
            activeIndicators = ADS_Utils.shallowCopy(spec.activeIndicators),
            reliability = spec.reliability,
            maintainability = spec.maintainability
        } or nil
    }

    table.insert(spec.maintenanceLog, entry)
    spec.lastLogEntry = entry
    return entry
end

-- Manual works use the same per-procedure entries as workshop orders. Only
-- their presentation group differs: all player works on this vehicle on the
-- same calendar day belong to one record, regardless of workshop visits.
-- The hired worker's works of a day form their own record.
function M.getLogRecordKey(entry)
    if entry.isManualService == true then
        if entry.location == M.WORKER_SERVICE_LOG_LOCATION then
            return "worker:" .. ADS_Utils.serializeDate(entry.date)
        end
        return "manual:" .. ADS_Utils.serializeDate(entry.date)
    end
    local location = ADS_Workshop ~= nil and ADS_Workshop.normalizeType ~= nil
        and ADS_Workshop.normalizeType(entry.location) or entry.location
    if location == AdvancedDamageSystem.WORKSHOP.PLAYER
        and entry.type == AdvancedDamageSystem.STATUS.REPAIR then
        return "playerRepair:" .. ADS_Utils.serializeDate(entry.date)
    end
    local workOrderId = tonumber(entry.workOrderId) or 0
    if workOrderId > 0 then
        return "order:" .. tostring(workOrderId)
    end
    -- Standalone entries must stay distinct even in old saves with missing
    -- or repeated ids. The dialog passes the original selected entry.
    return entry
end

function M.syncManualServiceEntry(vehicle, entry)
    if vehicle == nil or not vehicle.isServer or entry == nil then return end
    -- Upsert also handles a client joining during a pour: its initial stream
    -- may already contain the entry before the first batched event arrives.
    ADS_LogEntrySyncEvent.updateOnClients(vehicle, entry)
end

local function captureManualServiceResult(vehicle, entry)
    local procedureType = entry.procedureType
    local levelOnly = procedureType == M.PROCEDURE_TYPES.TOP_UP_FLUID
        or procedureType == M.PROCEDURE_TYPES.LUBRICATE
        or procedureType == M.PROCEDURE_TYPES.TIGHTEN_FASTENERS
    local replacement = procedureType == M.PROCEDURE_TYPES.REPLACE_FLUID
        or procedureType == M.PROCEDURE_TYPES.REPLACE_CONSUMABLE
    local spec = M.getVehicleSpec(vehicle)
    local state = spec.consumables ~= nil and spec.consumables[entry.targetId] or nil
    entry.servicedConsumables = nil
    if entry.isCompleted == false or state == nil or (not levelOnly and not replacement) then
        return
    end

    -- A top-up confirms the achieved level, not the condition of the old
    -- fluid. Replacement confirms the installed consumable's own readings.
    local fields = {level = state.level}
    if procedureType == M.PROCEDURE_TYPES.TIGHTEN_FASTENERS then
        fields.lastReplacementOperatingHours = state.lastReplacementOperatingHours
    end
    if replacement then
        fields.quality = state.quality
        fields.clogging = state.clogging
        fields.permanentClogging = state.permanentClogging
        fields.health = state.health
        fields.lastReplacementOperatingHours = state.lastReplacementOperatingHours
        fields.tierIndex = ADS_Consumables.getTierIndex(state.tier)
        if entry.targetId == "battery" then
            fields.charge = spec.batterySoc
        end
    end
    entry.servicedConsumables = {[entry.targetId] = fields}
end

function M.recordManualService(vehicle, procedureType, targetId, tier, price, liters, isCompleted, deferSync)
    local spec = M.getVehicleSpec(vehicle)
    if spec == nil or not vehicle.isServer then return nil end
    if isUsedAirFilterReplacement(vehicle, procedureType, targetId) then return nil end

    local date = getLogDate()
    local entry = spec.maintenanceLog[#spec.maintenanceLog]
    local isLubrication = procedureType == M.PROCEDURE_TYPES.LUBRICATE
        or procedureType == M.PROCEDURE_TYPES.TIGHTEN_FASTENERS
    if isLubrication then
        entry = nil
        -- One side can service several points. Reuse their lines while the
        -- session continues, but keep later confirmations after any inspection
        -- or other work that could have measured a different state.
        for index = #spec.maintenanceLog, 1, -1 do
            local candidate = spec.maintenanceLog[index]
            if candidate.isManualService ~= true or candidate.location ~= "MANUAL"
                or candidate.procedureType ~= procedureType
                or ADS_Utils.serializeDate(candidate.date) ~= ADS_Utils.serializeDate(date) then
                break
            end
            if candidate.targetId == targetId then
                if candidate.optionTwo == (tier or "NONE") then
                    entry = candidate
                end
                break
            end
        end
    end
    -- Coalesce a continuous pour or grease strokes, preserving separate work
    -- lines and the boundary between player and worker service.
    local merge = (liters ~= nil or isLubrication) and entry ~= nil
        and entry.isManualService == true and entry.location == "MANUAL"
        and entry.procedureType == procedureType and entry.targetId == targetId
        and entry.optionTwo == (tier or "NONE")
        and ADS_Utils.serializeDate(entry.date) == ADS_Utils.serializeDate(date)
    price = AdvancedDamageSystem.sanitizeNumber(price, 0, 0)
    if merge then
        entry.price = (entry.price or 0) + price
        if liters ~= nil then
            entry.liters = (entry.liters or 0) + liters
        end
        entry.isCompleted = isCompleted ~= false
        entry.operatingHours = getServiceCounterOperatingHours(vehicle)
    else
        entry = M.addEntryToMaintenanceLog(vehicle, AdvancedDamageSystem.STATUS.MAINTENANCE,
            procedureType, tier, false, price, isCompleted,
            {procedureType = procedureType, targetId = targetId, isManualService = true})
        entry.liters = liters
        entry.location = "MANUAL"
        entry.isVisible = true
    end
    entry.conditionData, entry.inspectionLevel, entry.inspectionSnapshot = nil, nil, nil
    captureManualServiceResult(vehicle, entry)
    rememberCompletedEntry(vehicle, entry)
    if not deferSync then M.syncManualServiceEntry(vehicle, entry) end
    return entry
end

--- Server: a receipt line of the hired worker's self-service. The worker's
--- works of one day form one record of their own (WORKER_SERVICE_LOG_LOCATION);
--- a repeated work of the same procedure, target and grade adds its price to
--- the existing line instead of a new one. Greasing and tightening confirm the
--- achieved level like the player's own work; a blow-out measures nothing.
function M.recordWorkerService(vehicle, procedureType, targetId, tier, price)
    local spec = M.getVehicleSpec(vehicle)
    if spec == nil or not vehicle.isServer or spec.maintenanceLog == nil then return nil end

    local dateKey = ADS_Utils.serializeDate(getLogDate())
    price = AdvancedDamageSystem.sanitizeNumber(price, 0, 0)
    local entry = nil
    for index = #spec.maintenanceLog, 1, -1 do
        local candidate = spec.maintenanceLog[index]
        if ADS_Utils.serializeDate(candidate.date) ~= dateKey then break end
        if candidate.isManualService == true
            and candidate.location == M.WORKER_SERVICE_LOG_LOCATION
            and candidate.procedureType == procedureType
            and candidate.targetId == targetId
            and candidate.optionTwo == (tier or "NONE") then
            entry = candidate
            break
        end
    end
    if entry ~= nil then
        entry.price = (entry.price or 0) + price
        entry.operatingHours = getServiceCounterOperatingHours(vehicle)
    else
        entry = M.addEntryToMaintenanceLog(vehicle, AdvancedDamageSystem.STATUS.MAINTENANCE,
            procedureType, tier, false, price, true,
            {procedureType = procedureType, targetId = targetId, isManualService = true})
        entry.location = M.WORKER_SERVICE_LOG_LOCATION
        entry.isVisible = true
        entry.conditionData, entry.inspectionLevel, entry.inspectionSnapshot = nil, nil, nil
    end
    captureManualServiceResult(vehicle, entry)
    rememberCompletedEntry(vehicle, entry)
    M.syncManualServiceEntry(vehicle, entry)
    return entry
end

-- ==========================================================
--                         QUERIES
-- ==========================================================

-- ----------------------------------------------------------
--                       SERVICE STATE
-- ----------------------------------------------------------

function M.isUnderService(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    return spec ~= nil and ((spec.currentState ~= nil and spec.currentState ~= AdvancedDamageSystem.STATUS.READY)
        or (spec.workOrder ~= nil and spec.workOrder.status == M.WORK_ORDER_STATUS.RUNNING))
end

function M.isVehicleSaleBlocked(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    return spec ~= nil and (M.isUnderService(vehicle)
        or (spec.fieldInspection ~= nil and spec.fieldInspection.isActive == true)
        or M.getFrontLoaderWorkOrder(vehicle) ~= nil or M.getHeaderWorkOrder(vehicle) ~= nil)
end

function M.getCurrentStatus(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    return spec ~= nil and spec.currentState or AdvancedDamageSystem.STATUS.READY
end

function M.setNewStatus(vehicle, status)
    M.getVehicleSpec(vehicle).currentState = status
    ADS_VehicleChangeStatusEvent.send(vehicle)
end

-- ----------------------------------------------------------
--                        REPORT DATA
-- ----------------------------------------------------------

function M.getIsLogEntryHasReport(entry)
    local isVisible = ADS_Utils.normalizeBoolValue(entry.isVisible, true)
    local isCompleted = ADS_Utils.normalizeBoolValue(entry.isCompleted, true)
    local isLegacyEntry = ADS_Utils.normalizeBoolValue(entry.isLegacyEntry, false)
    return entry.type ~= AdvancedDamageSystem.STATUS.REPAIR
        and entry.isManualService ~= true
        and entry.optionOne ~= AdvancedDamageSystem.INSPECTION_TYPES.VISUAL
        and entry.optionOne ~= "NONE"
        and isVisible
        and isCompleted
        and not isLegacyEntry
end

function M.getIsCompleteReport(entry)
    return entry.optionOne == AdvancedDamageSystem.INSPECTION_TYPES.COMPLETE
end

-- ----------------------------------------------------------
--                       SERVICE HISTORY
-- ----------------------------------------------------------

function M.getLastInspectedCondition(vehicle)
    local value, source = getLatestConfirmedMeasurement(vehicle, "condition")
    if value == nil then
        return nil, false, true
    end
    local freshness = M.getConfirmedSourceFreshness(
        source,
        getServiceCounterOperatingHours(vehicle),
        M.getInspectionRecheckHours()
    )
    return value,
        M.isConfirmedSourceExact(source),
        freshness.stale == true
end

function M.getLastInspectedService(vehicle)
    -- A visual inspection does not establish aggregate condition/service data.
    local value, source = getLatestConfirmedMeasurement(vehicle, "service")
    if value == nil then
        return nil, false, true
    end
    local freshness = M.getConfirmedSourceFreshness(
        source,
        getServiceCounterOperatingHours(vehicle),
        M.getInspectionRecheckHours()
    )
    return value,
        source.level >= M.INSPECTION_LEVELS.COMPONENTS,
        freshness.stale == true
end

local function isInspectionHistoryEntry(entry)
    -- A completed legacy inspection still has a valid date and hour counter,
    -- even when its measurements cannot be used as a confirmed report.
    return entry ~= nil and entry.type == AdvancedDamageSystem.STATUS.INSPECTION
        and entry.isCompleted ~= false and entry.isManualService ~= true
        and (ADS_Utils.normalizeBoolValue(entry.isVisible, true)
            or (isBaselineLogEntry(entry) and entry.unknownHistory ~= true))
end

function M.getLastInspectionDate(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    local log = spec ~= nil and spec.maintenanceLog or {}
    local implement = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement ~= nil
    local date
    for i = #log, 1, -1 do
        local entry = log[i]
        if isInspectionHistoryEntry(entry) and not (implement and entry.id == 0 and isBaselineLogEntry(entry)) then
            date = entry.date
            break
        end
    end
    if implement then
        local key = ADS_WorkshopState ~= nil and ADS_WorkshopState.getVehicleKey(vehicle) or nil
        local record = key ~= nil and ADS_WorkshopState.get(IMPLEMENT_INSPECTION_STATE, key) or nil
        local preShiftDate = record ~= nil and record.date or nil
        if preShiftDate ~= nil and (date == nil or getObservationTime(preShiftDate, 0) > getObservationTime(date, 0)) then
            return preShiftDate
        end
        return date
    end
    return date or (#log == 0 and 0 or nil)
end

function M.getLastMaintenanceDate(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    if spec == nil or spec.maintenanceLog == nil or #spec.maintenanceLog == 0 then
        return 0
    end
    local maintenanceLog = spec.maintenanceLog
    for i = #maintenanceLog, 1, -1 do
        local entry = maintenanceLog[i]
        if entry.type == AdvancedDamageSystem.STATUS.MAINTENANCE then
            return entry.date
        end
    end
end

function M.getLastInspectionOperatingHours(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    if spec == nil or spec.maintenanceLog == nil or #spec.maintenanceLog == 0 then
        return 0
    end
    local maintenanceLog = spec.maintenanceLog
    for i = #maintenanceLog, 1, -1 do
        local entry = maintenanceLog[i]
        local migrated = vehicle.spec_AdvancedDamageSystemImplement ~= nil and entry.id == 0 and isBaselineLogEntry(entry)
        if isInspectionHistoryEntry(entry) and not migrated then
            return entry.conditionData ~= nil
                and (tonumber(entry.conditionData.operatingHours) or 0) or 0
        end
    end
    return 0
end

function M.getServiceIntervalResetOperatingHours(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    if spec == nil then
        return 0
    end
    return AdvancedDamageSystem.sanitizeNumber(
        spec.serviceIntervalResetOperatingHours,
        0
    )
end

function M.getServiceInterval(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    if spec == nil then
        return 0
    end
    return AdvancedDamageSystem.sanitizeNumber(
        spec.serviceIntervalHours,
        getDefaultServiceInterval(),
        M.MIN_SERVICE_INTERVAL_HOURS,
        M.MAX_SERVICE_INTERVAL_HOURS
    )
end

function M.getServiceIntervalElapsedHours(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    if spec == nil then
        return 0
    end
    return math.max(
        ADS_Utils.getOperatingHours(vehicle) - M.getServiceIntervalResetOperatingHours(vehicle),
        0
    )
end

function M.applyServiceIntervalState(vehicle, intervalHours, resetOperatingHours)
    local spec = M.getVehicleSpec(vehicle)
    if spec == nil then
        return false
    end

    spec.serviceIntervalHours = AdvancedDamageSystem.sanitizeNumber(
        intervalHours,
        getDefaultServiceInterval(),
        M.MIN_SERVICE_INTERVAL_HOURS,
        M.MAX_SERVICE_INTERVAL_HOURS
    )
    spec.serviceIntervalResetOperatingHours = AdvancedDamageSystem.sanitizeNumber(
        resetOperatingHours,
        0
    )
    return true
end

function M.updateServiceInterval(vehicle, intervalHours, shouldSetInterval, shouldResetCounter)
    local spec = M.getVehicleSpec(vehicle)
    if spec == nil or not vehicle.isServer then
        return false
    end

    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then
        return false
    end

    if shouldSetInterval == true then
        spec.serviceIntervalWearMultiplier = getServiceIntervalWearMultiplier()
        spec.serviceIntervalHours = AdvancedDamageSystem.sanitizeNumber(
            intervalHours,
            M.getServiceInterval(vehicle),
            M.MIN_SERVICE_INTERVAL_HOURS,
            M.MAX_SERVICE_INTERVAL_HOURS
        )
    end
    if shouldResetCounter == true then
        spec.serviceIntervalResetOperatingHours = ADS_Utils.getOperatingHours(vehicle)
    end

    M.raiseDirty(vehicle)
    return true
end

-- Preserve the elapsed fraction, including overdue intervals, without changing
-- actual operating hours. The virtual origin can be negative on young vehicles.
function M.rescaleServiceIntervals()
    if g_currentMission == nil or not g_currentMission:getIsServer() then
        return 0
    end

    local multiplier = getServiceIntervalWearMultiplier()
    local changedCount = 0
    for _, vehicle in pairs(ADS_Main ~= nil and ADS_Main.vehicles or {}) do
        local spec = vehicle.spec_AdvancedDamageSystem
        if spec ~= nil and vehicle.isServer then
            local previousMultiplier = AdvancedDamageSystem.sanitizeNumber(
                spec.serviceIntervalWearMultiplier, multiplier, 0.005
            )
            if math.abs(previousMultiplier - multiplier) > 0.0001 then
                local oldInterval = M.getServiceInterval(vehicle)
                local newInterval = AdvancedDamageSystem.sanitizeNumber(
                    oldInterval * previousMultiplier / multiplier,
                    oldInterval, M.MIN_SERVICE_INTERVAL_HOURS, M.MAX_SERVICE_INTERVAL_HOURS
                )
                local elapsedHours = M.getServiceIntervalElapsedHours(vehicle) * newInterval / oldInterval
                M.applyServiceIntervalState(
                    vehicle, newInterval, ADS_Utils.getOperatingHours(vehicle) - elapsedHours
                )
                spec.serviceIntervalWearMultiplier = multiplier
                M.raiseDirty(vehicle)
                changedCount = changedCount + 1
            end
        end
    end
    return changedCount
end

-- The interval follows the generated engine service visit, rather than the
-- whole odometer. Special handovers can explicitly request fresh service.
function M.initializeServiceIntervalFromHistory(vehicle, elapsedHours, useDefaultInterval)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or not vehicle.isServer then return false end
    if useDefaultInterval then
        spec.serviceIntervalHours = getDefaultServiceInterval()
        spec.serviceIntervalWearMultiplier = getServiceIntervalWearMultiplier()
    end
    spec.serviceIntervalResetOperatingHours = math.max(ADS_Utils.getOperatingHours(vehicle)
        - AdvancedDamageSystem.sanitizeNumber(elapsedHours, 0, 0), 0)
    M.raiseDirty(vehicle)
    return true
end

function M.initializeServiceIntervalFromDamage(vehicle, damageAmount)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or not vehicle.isServer then
        return false
    end

    local resolvedDamage = tonumber(damageAmount)
    if resolvedDamage == nil then
        resolvedDamage = vehicle.getDamageAmount ~= nil and vehicle:getDamageAmount() or 0
    end
    resolvedDamage = AdvancedDamageSystem.sanitizeNumber(resolvedDamage, 0, 0.0, 1.0)
    if resolvedDamage <= 0.0001 then
        return M.initializeServiceIntervalFromHistory(vehicle, 0)
    end

    local elapsedHours = resolvedDamage * M.getServiceInterval(vehicle)
    return M.initializeServiceIntervalFromHistory(vehicle, elapsedHours)
end

-- Compatibility wrappers for integrations which used the previous API names.
function M.getMaintenanceInterval(vehicle)
    return M.getServiceInterval(vehicle)
end

function M.getHoursSinceLastMaintenance(vehicle)
    return M.getServiceIntervalElapsedHours(vehicle)
end

function M.getLastServiceOptions(vehicle)
    local spec = M.getVehicleSpec(vehicle)
    if spec == nil or spec.maintenanceLog == nil or #spec.maintenanceLog == 0 then
        return AdvancedDamageSystem.INSPECTION_TYPES.STANDARD, "NONE", false
    end

    local maintenanceLog = spec.maintenanceLog
    for index = #maintenanceLog, 1, -1 do
        local entry = maintenanceLog[index]
        if entry.isCompleted ~= false then
            return entry.optionOne, entry.optionTwo, entry.optionThree
        end
    end
    return AdvancedDamageSystem.INSPECTION_TYPES.STANDARD, "NONE", false
end

-- ==========================================================
--                         REGISTRATION
-- ==========================================================

-- ----------------------------------------------------------
--                    VEHICLE FUNCTIONS
-- ----------------------------------------------------------

function M.registerFunctions(vehicleType, implement)
    SpecializationUtil.registerFunction(vehicleType, "createWorkOrder", M.createWorkOrder)
    SpecializationUtil.registerFunction(vehicleType, "getWorkOrder", M.getWorkOrder)
    SpecializationUtil.registerFunction(vehicleType, "getLastInspectionSnapshot", M.getLastInspectionSnapshot)
    SpecializationUtil.registerFunction(vehicleType, "getLastInspectionReport", M.getLastInspectionReport)
    SpecializationUtil.registerFunction(vehicleType, "getInspectionSnapshotFromLogEntry", M.getInspectionSnapshotFromLogEntry)
    SpecializationUtil.registerFunction(vehicleType, "addWorkOrderProcedure", M.addWorkOrderProcedure)
    SpecializationUtil.registerFunction(vehicleType, "removeWorkOrderProcedure", M.removeWorkOrderProcedure)
    SpecializationUtil.registerFunction(vehicleType, "validateWorkOrderProcedure", M.validateWorkOrderProcedure)
    SpecializationUtil.registerFunction(vehicleType, "startWorkOrder", M.startWorkOrder)
    SpecializationUtil.registerFunction(vehicleType, "submitWorkOrder", M.submitWorkOrder)
    SpecializationUtil.registerFunction(vehicleType, "processWorkOrder", M.processWorkOrder)
    SpecializationUtil.registerFunction(vehicleType, "cancelWorkOrder", M.cancelWorkOrder)
    SpecializationUtil.registerFunction(vehicleType, "setWorkOrderHold", M.setWorkOrderHold)
    SpecializationUtil.registerFunction(vehicleType, "clearWorkOrderHold", M.clearWorkOrderHold)
    if not implement then
        SpecializationUtil.registerFunction(vehicleType, "initService", M.initService)
        SpecializationUtil.registerFunction(vehicleType, "processService", M.processService)
        SpecializationUtil.registerFunction(vehicleType, "completeService", M.completeService)
        SpecializationUtil.registerFunction(vehicleType, "cancelService", M.cancelService)
    end
    SpecializationUtil.registerFunction(vehicleType, "isUnderService", M.isUnderService)
    SpecializationUtil.registerFunction(vehicleType, "getCurrentStatus", M.getCurrentStatus)
    SpecializationUtil.registerFunction(vehicleType, "getServicePrice", M.getServicePrice)
    SpecializationUtil.registerFunction(vehicleType, "getADSRepairEstimate", M.getVehicleRepairEstimate)
    SpecializationUtil.registerFunction(vehicleType, "getServiceDuration", M.getServiceDuration)
    SpecializationUtil.registerFunction(vehicleType, "getServiceFinishTime", M.getServiceFinishTime)
    SpecializationUtil.registerFunction(vehicleType, "addEntryToMaintenanceLog", M.addEntryToMaintenanceLog)
    SpecializationUtil.registerFunction(vehicleType, "getLastInspectedCondition", M.getLastInspectedCondition)
    SpecializationUtil.registerFunction(vehicleType, "getLastInspectedService", M.getLastInspectedService)
    SpecializationUtil.registerFunction(vehicleType, "getLastInspectionDate", M.getLastInspectionDate)
    SpecializationUtil.registerFunction(vehicleType, "getLastMaintenanceDate", M.getLastMaintenanceDate)
    SpecializationUtil.registerFunction(vehicleType, "getLastInspectionOperatingHours", M.getLastInspectionOperatingHours)
    SpecializationUtil.registerFunction(vehicleType, "getServiceInterval", M.getServiceInterval)
    SpecializationUtil.registerFunction(vehicleType, "getServiceIntervalElapsedHours", M.getServiceIntervalElapsedHours)
    SpecializationUtil.registerFunction(vehicleType, "getServiceIntervalResetOperatingHours", M.getServiceIntervalResetOperatingHours)
    if not implement then
        SpecializationUtil.registerFunction(vehicleType, "applyServiceIntervalState", M.applyServiceIntervalState)
        SpecializationUtil.registerFunction(vehicleType, "updateServiceInterval", M.updateServiceInterval)
    end
    SpecializationUtil.registerFunction(vehicleType, "getMaintenanceInterval", M.getMaintenanceInterval)
    SpecializationUtil.registerFunction(vehicleType, "getHoursSinceLastMaintenance", M.getHoursSinceLastMaintenance)
    SpecializationUtil.registerFunction(vehicleType, "getLastServiceOptions", M.getLastServiceOptions)
end

-- ----------------------------------------------------------
--                  COMPATIBILITY ALIASES
-- ----------------------------------------------------------

function M.installCompatibilityAliases()
    AdvancedDamageSystem.createWorkOrder = M.createWorkOrder
    AdvancedDamageSystem.getWorkOrder = M.getWorkOrder
    AdvancedDamageSystem.getLastInspectionSnapshot = M.getLastInspectionSnapshot
    AdvancedDamageSystem.getLastInspectionReport = M.getLastInspectionReport
    AdvancedDamageSystem.getInspectionSnapshotFromLogEntry = M.getInspectionSnapshotFromLogEntry
    AdvancedDamageSystem.addWorkOrderProcedure = M.addWorkOrderProcedure
    AdvancedDamageSystem.removeWorkOrderProcedure = M.removeWorkOrderProcedure
    AdvancedDamageSystem.validateWorkOrderProcedure = M.validateWorkOrderProcedure
    AdvancedDamageSystem.startWorkOrder = M.startWorkOrder
    AdvancedDamageSystem.submitWorkOrder = M.submitWorkOrder
    AdvancedDamageSystem.processWorkOrder = M.processWorkOrder
    AdvancedDamageSystem.cancelWorkOrder = M.cancelWorkOrder
    AdvancedDamageSystem.setWorkOrderHold = M.setWorkOrderHold
    AdvancedDamageSystem.clearWorkOrderHold = M.clearWorkOrderHold
    AdvancedDamageSystem.initService = M.initService
    AdvancedDamageSystem.processService = M.processService
    AdvancedDamageSystem.completeService = M.completeService
    AdvancedDamageSystem.cancelService = M.cancelService
    AdvancedDamageSystem.isUnderService = M.isUnderService
    AdvancedDamageSystem.getCurrentStatus = M.getCurrentStatus
    AdvancedDamageSystem.raiseServiceLifecycleDirtyFlags = M.raiseLifecycleDirtyFlags
    AdvancedDamageSystem.forceFinishService = M.forceFinishService
    AdvancedDamageSystem.setNewStatus = M.setNewStatus
    AdvancedDamageSystem.getIsLogEntryHasReport = M.getIsLogEntryHasReport
    AdvancedDamageSystem.getIsCompleteReport = M.getIsCompleteReport
    AdvancedDamageSystem.addEntryToMaintenanceLog = M.addEntryToMaintenanceLog
    AdvancedDamageSystem.getLastInspectedCondition = M.getLastInspectedCondition
    AdvancedDamageSystem.getLastInspectedService = M.getLastInspectedService
    AdvancedDamageSystem.getLastInspectionDate = M.getLastInspectionDate
    AdvancedDamageSystem.getLastMaintenanceDate = M.getLastMaintenanceDate
    AdvancedDamageSystem.getLastInspectionOperatingHours = M.getLastInspectionOperatingHours
    AdvancedDamageSystem.getServiceInterval = M.getServiceInterval
    AdvancedDamageSystem.getServiceIntervalElapsedHours = M.getServiceIntervalElapsedHours
    AdvancedDamageSystem.getServiceIntervalResetOperatingHours = M.getServiceIntervalResetOperatingHours
    AdvancedDamageSystem.applyServiceIntervalState = M.applyServiceIntervalState
    AdvancedDamageSystem.updateServiceInterval = M.updateServiceInterval
    AdvancedDamageSystem.getMaintenanceInterval = M.getMaintenanceInterval
    AdvancedDamageSystem.getHoursSinceLastMaintenance = M.getHoursSinceLastMaintenance
    AdvancedDamageSystem.getLastServiceOptions = M.getLastServiceOptions
    AdvancedDamageSystem.getServicePrice = M.getServicePrice
    AdvancedDamageSystem.getServiceDuration = M.getServiceDuration
    AdvancedDamageSystem.getServiceFinishTime = M.getServiceFinishTime
end

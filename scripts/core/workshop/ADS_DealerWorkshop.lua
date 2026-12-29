ADS_Warranty = ADS_Warranty or {}
ADS_DealerQueue = ADS_DealerQueue or {}

-- ==========================================================
--                     DEALER WORKSHOP
-- ==========================================================
--
-- The mechanics of the dealer workshop type, built on the workshop API only
-- (ADS_Workshop, ADS_WorkshopState). Each mechanic keeps its own public
-- table, so other mods, savegames and the network see the same names:
--
--     ADS_Warranty     - factory and component warranty ("warrantyService")
--     ADS_DealerQueue  - seasonal queue and express service ("seasonalQueue")
--
-- Each section declares its own local M for its table. The queue section
-- does not depend on the warranty section.

-- ==========================================================
--                         WARRANTY
-- ==========================================================

-- The warranty is built on the workshop API only: a vehicle scoped state
-- module holds the coverage records, workshop events record fitted parts,
-- a quote adjuster settles covered work, two badges
-- tell the player the warranty status (factory coverage or its loss, and the
-- parts under their own coverage) and the dealer window marks every covered
-- component with a chip (M.isComponentCovered).
--
-- Two kinds of coverage exist (ADS_Config.MAINTENANCE.WARRANTY):
--   factory   - a vehicle that is younger than DURATION_MONTHS game months
--               and below LIFESPAN_SHARE of the vehicle lifespan in
--               operating hours when the server first sees it; covers every
--               component that still carries its factory part.
--   component - a part installed by a workshop with the "warrantyService"
--               feature (the dealer); lasts DURATION_MONTHS or LIFESPAN_SHARE
--               of the component lifespan, scaled per part tier.
--
-- A covered component is repaired or replaced free of charge at a
-- "warrantyService" workshop when it has an active failure, and replaced
-- free of charge when the complete inspection revealed a defective part.
-- Maintenance and continued operation with low engine oil pressure can
-- decline an individual component claim. The first unresolved failure
-- freezes its assessment; factory defects take priority. Coverage elsewhere
-- remains active. A proper repair or replacement starts a new assessment.
--
-- Coverage records are created on the server by a short periodic scan and
-- workshop lifecycle events; clients read synchronized claim assessments.
-- Calendar deadlines retain the month length at issue. A change to days
-- per month preserves the expiry date and the separate operating-hour cap.

local M = ADS_Warranty

M.STATE_MODULE = "warranty"
M.FEATURE = "warrantyService"
M.PRICE_LINE_ID = "warranty"

local SCAN_INTERVAL_MS = 2000

-- ----------------------------------------------------------
--                          HELPERS
-- ----------------------------------------------------------

local function getConfig()
    return ADS_Config.MAINTENANCE.WARRANTY or {}
end

local function isEnabled()
    return getConfig().ENABLED ~= false
end

local function getOperatingHours(vehicle)
    if vehicle ~= nil and vehicle.getOperatingTime ~= nil then
        return math.max((tonumber(vehicle:getOperatingTime()) or 0) / 3600000, 0)
    end
    return 0
end

local function getMonthHours()
    local environment = g_currentMission ~= nil
        and g_currentMission.environment or nil
    local daysPerPeriod = environment ~= nil
        and tonumber(environment.daysPerPeriod) or nil
    return math.max(daysPerPeriod or 1, 1) * 24
end

--- Express the recorded expiry on today's calendar without rewriting the
--- record. Day 1 at midnight is hour 24 on every calendar. Only the time
--- since that origin scales with days per month.
function M.getExpiryCalendarHours(coverage)
    local expiry = tonumber(coverage.expiresAt)
    if expiry == nil then return nil end
    local issued = tonumber(coverage.monthHours)
    local current = getMonthHours()
    if issued == nil or issued <= 0 or issued == current then return expiry end
    return 24 + (expiry - 24) * current / issued
end

local function getLifespan()
    return math.max(tonumber(ADS_Config.COMPONENTS.VEHICLE_LIFESPAN)
        or tonumber(ADS_Config.COMPONENTS.DEFAULT_VEHICLE_LIFESPAN) or 100, 0)
end

local function getDurationMonths()
    return math.max(tonumber(getConfig().DURATION_MONTHS) or 12, 0)
end

local function getLifespanShare()
    return math.max(tonumber(getConfig().LIFESPAN_SHARE) or 0.2, 0)
end

function M.getFactoryWarrantyLimits()
    return getDurationMonths(), getLifespan() * getLifespanShare()
end

local function getPartTierKey(partType)
    return ADS_Utils.getNameByValue(AdvancedDamageSystem.PART_TYPES, partType) or "OEM"
end

local function getPartTierCoverage(partType)
    local coverage = getConfig().PART_TIER_COVERAGE or {}
    return math.max(tonumber(coverage[getPartTierKey(partType)]) or 0, 0)
end

local function hasActiveBreakdown(vehicle, componentId)
    if vehicle == nil or vehicle.getActiveBreakdowns == nil then
        return false
    end
    for _, breakdown in pairs(vehicle:getActiveBreakdowns() or {}) do
        if type(breakdown) == "table" and breakdown.componentId == componentId then
            return true
        end
    end
    return false
end

local function isCoverageActive(coverage, operatingHours, now)
    return type(coverage) == "table"
        and coverage.covered ~= false
        and coverage.voided ~= true
        and now < (M.getExpiryCalendarHours(coverage) or 0)
        and operatingHours < (tonumber(coverage.opHoursLimit) or 0)
end

local function getMaintenanceClaimDenialReason(vehicle, componentId)
    local assessment = ADS_Components.getComponentMaintenanceAssessment(vehicle, componentId, true)
    if assessment.requiresRepair then
        return assessment.operationReason or "maintenance"
    end
    return nil
end

local function hasMaintenanceClaimViolation(vehicle, componentId)
    return hasActiveBreakdown(vehicle, componentId)
        and getMaintenanceClaimDenialReason(vehicle, componentId) ~= nil
end

-- ----------------------------------------------------------
--                        STATE ACCESS
-- ----------------------------------------------------------

ADS_WorkshopState.registerModule(M.STATE_MODULE, {
    scope = ADS_WorkshopState.SCOPES.VEHICLE,
    version = 5,
    createDefault = function()
        return {}
    end,
    migrate = function(data, fromVersion)
        -- Earlier saves only know a calendar hour. Keep the remaining
        -- term as seen at load, including an already expired deadline.
        local monthHours = getMonthHours()
        local function migrateCoverage(coverage)
            if type(coverage) ~= "table" then return end
            if fromVersion < 5 and coverage.expiresAt ~= nil then
                coverage.monthHours = monthHours
            end
            if fromVersion < 4 then
                -- Legacy automatic cancellations had no per-claim evidence.
                coverage.voided = false
                coverage.voidedComponents = nil
                coverage.maintenanceBadMs = nil
                coverage.maintenanceBaselines = nil
                coverage.maintenanceExposureHours = nil
            end
        end
        migrateCoverage(data.factory)
        for _, coverage in pairs(data.components or {}) do migrateCoverage(coverage) end
        for _, coverage in pairs(data.repairs or {}) do migrateCoverage(coverage) end
        return data
    end
})

--- Warranty record of a vehicle (read only; empty until the server created
--- it). Fields: initialized, baselineOpHours, factory,
--- components[componentId].
function M.getRecord(vehicle)
    local key = ADS_WorkshopState.getVehicleKey(vehicle)
    if key == nil then
        return {}
    end
    return ADS_WorkshopState.get(M.STATE_MODULE, key) or {}
end

--- Whole-vehicle headers describe factory coverage, not a separate warranty
--- on one installed part or a decision on one unresolved claim.
function M.isFactoryWarrantyActive(vehicle)
    return isEnabled() and vehicle ~= nil
        and isCoverageActive(M.getRecord(vehicle).factory,
            getOperatingHours(vehicle), ADS_Workshop.getCalendarHours())
end

--- Read-only factory term for header help; calendar conversion stays with warranty rules.
function M.getFactoryWarrantyRemaining(vehicle)
    if not isEnabled() or vehicle == nil then return nil end
    local coverage = M.getRecord(vehicle).factory
    local operatingHours, now = getOperatingHours(vehicle), ADS_Workshop.getCalendarHours()
    if not isCoverageActive(coverage, operatingHours, now) then return nil end
    return {
        months = math.max((M.getExpiryCalendarHours(coverage) - now) / getMonthHours(), 0),
        operatingHours = math.max(coverage.opHoursLimit - operatingHours, 0)
    }
end

--- Coverage that applies to a component: the record of its installed part
--- when the part was replaced after the warranty system saw the vehicle,
--- otherwise the factory coverage. Returns coverage, kind, coveredPartType
--- or nil.
function M.getCoverage(vehicle, componentId, record)
    record = record or M.getRecord(vehicle)
    local components = type(record.components) == "table" and record.components or {}
    local componentRecord = components[componentId]
    if type(componentRecord) == "table" and componentRecord.installedAt ~= nil then
        return componentRecord, "component", componentRecord.partType
    end
    if type(record.factory) == "table" then
        return record.factory, "factory", AdvancedDamageSystem.PART_TYPES.OEM
    end
    return nil
end

--- Coverage of the last dealer repair of a component (F2b), or nil.
function M.getRepairCoverage(vehicle, componentId, record)
    record = record or M.getRecord(vehicle)
    local repairs = type(record.repairs) == "table" and record.repairs or {}
    local coverage = repairs[componentId]
    return type(coverage) == "table" and coverage or nil
end

--- Read-only reason for denying an unresolved claim that would otherwise be covered.
function M.getClaimDenialReason(vehicle, componentId)
    if not isEnabled() or not hasActiveBreakdown(vehicle, componentId) then return nil end
    local record = M.getRecord(vehicle)
    local coverage = M.getCoverage(vehicle, componentId, record)
    local repair = M.getRepairCoverage(vehicle, componentId, record)
    local hours, now = getOperatingHours(vehicle), ADS_Workshop.getCalendarHours()
    if isCoverageActive(coverage, hours, now) or isCoverageActive(repair, hours, now) then
        return getMaintenanceClaimDenialReason(vehicle, componentId)
    end
    return nil
end

function M.isClaimDenied(vehicle, componentId)
    return M.getClaimDenialReason(vehicle, componentId) ~= nil
end

--- Active (not expired, not voided) coverage of a component, or nil. The
--- part or factory coverage comes first; a dealer repair adds its own
--- shorter coverage of the work (kind "repair") and never shortens them.
function M.getActiveCoverage(vehicle, componentId, record)
    record = record or M.getRecord(vehicle)
    local coverage, kind, partType = M.getCoverage(vehicle, componentId, record)
    local operatingHours = getOperatingHours(vehicle)
    local now = ADS_Workshop.getCalendarHours()
    if isCoverageActive(coverage, operatingHours, now)
        and not hasMaintenanceClaimViolation(vehicle, componentId) then
        return coverage, kind, partType
    end
    local repair = M.getRepairCoverage(vehicle, componentId, record)
    if isCoverageActive(repair, operatingHours, now)
        and not hasMaintenanceClaimViolation(vehicle, componentId) then
        return repair, "repair", repair.partType
    end
    return nil
end

--- Whether a component is under active warranty at a workshop that honors
--- it (the dealer): the coverage of its installed part or, for a factory
--- part, the factory coverage. Drives the warranty chip of the component.
function M.isComponentCovered(ctx, vehicle, componentId)
    if not isEnabled() or vehicle == nil or componentId == nil
        or not ADS_Workshop.hasFeature(ctx, M.FEATURE) then
        return false
    end
    return M.getActiveCoverage(vehicle, componentId) ~= nil
end

--- Compatibility entry point for callers of the warranty API.
function M.isDefectRevealed(vehicle, componentId)
    return ADS_Components.isPartDefectRevealed(vehicle, componentId)
end

--- Older saves stored discoveries by slot. Carry one forward only when a
--- full workshop inspection covered the part after its last recorded change.
function M.migratePartDiscoveries(vehicle)
    if vehicle == nil or not vehicle.isServer then return end
    local records = M.getRecord(vehicle).components or {}
    local spec = ADS_Maintenance.getVehicleSpec(vehicle)
    local log = spec ~= nil and spec.maintenanceLog or {}
    local types = ADS_Maintenance.PROCEDURE_TYPES
    local pending = {}
    for componentId, record in pairs(records) do
        if record.defectRevealed == true and ADS_Components.isComponentDefective(vehicle, componentId) then
            pending[componentId] = true
        end
    end
    for index = #log, 1, -1 do
        if next(pending) == nil then break end
        local entry = log[index]
        if entry.isCompleted ~= false then
            local kind = entry.procedureType
            if kind == types.INSPECTION and entry.inspectionLevel == ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS then
                local snapshot = ADS_Maintenance.getInspectionSnapshotFromLogEntry(vehicle, entry)
                if snapshot ~= nil and snapshot.scope == nil then
                    local scope = {}
                    for componentId in pairs(snapshot.components or {}) do
                        if pending[componentId] then
                            scope[componentId] = true
                            pending[componentId] = nil
                        end
                    end
                    ADS_Components.revealPartDefects(vehicle, scope)
                end
            elseif kind == types.REPLACE_COMPONENT or kind == types.DISMANTLE_COMPONENT
                or kind == types.INSTALL_COMPONENT then
                if entry.targetId ~= nil then pending[entry.targetId] = nil end
            elseif kind == types.ADDITIONAL_WORK then
                local work = ADS_Maintenance.getAdditionalWorkDefinition(entry.targetId)
                if work ~= nil and work.replacesComponent ~= nil then
                    pending[work.replacesComponent] = nil
                end
            end
        end
    end
end

--- Summary for the badges and the console: {factory = coverage|nil,
--- factoryActive, factoryVoided, activeComponents, voidedComponents, voided, remainingHours,
--- remainingOperatingHours, deniedClaims}. The voided fields remain for
--- legacy integrations; deniedClaims counts only unresolved component claims.
function M.getVehicleStatus(vehicle)
    local record = M.getRecord(vehicle)
    local operatingHours = getOperatingHours(vehicle)
    local now = ADS_Workshop.getCalendarHours()
    local status = {
        factory = record.factory,
        factoryActive = isCoverageActive(record.factory, operatingHours, now),
        factoryVoided = false,
        activeComponents = 0,
        voidedComponents = 0,
        voided = false,
        deniedClaims = 0
    }
    local function isVoided(coverage)
        return type(coverage) == "table" and coverage.voided == true
            and now < (M.getExpiryCalendarHours(coverage) or 0)
            and operatingHours < (tonumber(coverage.opHoursLimit) or 0)
    end
    status.factoryVoided = isVoided(record.factory)
    status.voided = status.factoryVoided
    for componentId, componentRecord in pairs(type(record.components) == "table"
        and record.components or {}) do
        if isCoverageActive(componentRecord, operatingHours, now) then
            status.activeComponents = status.activeComponents + 1
        end
        if isVoided(componentRecord) then
            status.voidedComponents = status.voidedComponents + 1
            status.voided = true
        end
    end
    for _, definition in ipairs(ADS_Components.getApplicableComponents(vehicle)) do
        if M.isClaimDenied(vehicle, definition.id) then
            status.deniedClaims = status.deniedClaims + 1
        end
    end
    if status.factoryActive then
        status.remainingHours = M.getExpiryCalendarHours(record.factory) - now
        status.remainingOperatingHours = (tonumber(record.factory.opHoursLimit) or operatingHours)
            - operatingHours
    end
    return status
end

-- ----------------------------------------------------------
--                     SERVER BOOKKEEPING
-- ----------------------------------------------------------

local function createCoverage(now, durationMonths, operatingLimit)
    local monthHours = getMonthHours()
    return {
        covered = true,
        voided = false,
        expiresAt = now + durationMonths * monthHours,
        monthHours = monthHours,
        opHoursLimit = operatingLimit
    }
end

-- First sight of a vehicle: a young vehicle gets the rest of its factory
-- warranty, measured from its age in months and its operating hours.
local function initializeRecord(vehicle, data)
    local operatingHours = getOperatingHours(vehicle)
    local now = ADS_Workshop.getCalendarHours()
    local ageMonths = math.max(math.floor(tonumber(vehicle.age) or 0), 0)
    local durationMonths, factoryLimit = M.getFactoryWarrantyLimits()
    data.initialized = true
    data.baselineOpHours = operatingHours
    data.components = data.components or {}
    if ageMonths < durationMonths and operatingHours < factoryLimit then
        data.factory = createCoverage(now, durationMonths - ageMonths, factoryLimit)
    end
end

--- A diagnostic ownership reinitialization installs an unrelated set of
--- parts. Preserve no discovery/installed-part receipts from the old set;
--- factory coverage is still limited by the actual vehicle age and hours.
function M.resetForInitialization(vehicle)
    if not vehicle.isServer or vehicle.uniqueId == nil then return false end
    return ADS_WorkshopState.update(M.STATE_MODULE, vehicle.uniqueId, function(data)
        for key in pairs(data) do data[key] = nil end
        initializeRecord(vehicle, data)
    end)
end

local function updateRecord(vehicle, mutate)
    return ADS_WorkshopState.update(M.STATE_MODULE, vehicle.uniqueId, mutate)
end

--- Server: a vehicle a third party brings for repair (ADS_RepairContracts)
--- has no factory coverage of the farm. Parts a dealer installs later still
--- get their own coverage.
function M.removeFactoryCoverage(vehicle)
    if vehicle == nil or not vehicle.isServer or vehicle.uniqueId == nil then return false end
    return updateRecord(vehicle, function(data)
        data.initialized = true
        data.baselineOpHours = data.baselineOpHours or getOperatingHours(vehicle)
        data.components = data.components or {}
        data.factory = nil
    end)
end

--- Initialize coverage only. Claims read the synchronized failure snapshot;
--- refreshing never cancels coverage or bills exposure.
function M.refresh(vehicle)
    if not isEnabled() then
        return
    end
    if vehicle == nil or not vehicle.isServer or vehicle.uniqueId == nil then
        return
    end
    local hasMotorizedSpec = vehicle.spec_AdvancedDamageSystem ~= nil
    local hasImplementSpec = vehicle.spec_AdvancedDamageSystemImplement ~= nil
    if not hasMotorizedSpec and not hasImplementSpec then
        return
    end
    if hasImplementSpec and not hasMotorizedSpec
        and ADS_ImplementState ~= nil
        and ADS_ImplementState.isSupportedImplement ~= nil
        and not ADS_ImplementState.isSupportedImplement(vehicle) then
        return
    end
    local record = M.getRecord(vehicle)
    if record.initialized ~= true then
        updateRecord(vehicle, function(data)
            initializeRecord(vehicle, data)
        end)
        return
    end
end

--- Server: records the part a workshop installed. A replacement settled
--- by the warranty keeps the remaining coverage of the replaced part; any
--- other replacement at a "warrantyService" workshop starts new coverage for
--- the tiers PART_TIER_COVERAGE covers. A hand-fitted part ends the prior coverage.
local function recordInstalledPart(ctx, vehicle, procedure)
    local componentId = procedure.targetId
    local definition = ADS_Components.getComponentDefinition(componentId)
    if definition == nil then
        return
    end
    local wasWarrantyReplacement = false
    for _, line in ipairs(procedure.priceLines or {}) do
        if line.id == M.PRICE_LINE_ID then
            wasWarrantyReplacement = true
            break
        end
    end
    local previousCoverage = wasWarrantyReplacement
        and M.getActiveCoverage(vehicle, componentId) or nil
    local operatingHours = getOperatingHours(vehicle)
    local now = ADS_Workshop.getCalendarHours()
    local partType = procedure.partType or AdvancedDamageSystem.PART_TYPES.OEM
    local tierCoverage = getPartTierCoverage(partType)
    local covered = procedure.type == ADS_Maintenance.PROCEDURE_TYPES.REPLACE_COMPONENT
        and ADS_Workshop.hasFeature(ctx, M.FEATURE) and tierCoverage > 0

    updateRecord(vehicle, function(data)
        if data.initialized ~= true then
            initializeRecord(vehicle, data)
        end
        data.components = data.components or {}
        local componentRecord = {
            installedAt = now,
            opHoursAt = operatingHours,
            partType = partType,
            workshop = ctx ~= nil and ctx.typeKey or "",
            covered = covered or previousCoverage ~= nil,
            voided = false,
            expiresAt = now,
            monthHours = getMonthHours(),
            opHoursLimit = operatingHours
        }
        if previousCoverage ~= nil then
            componentRecord.expiresAt = tonumber(previousCoverage.expiresAt) or now
            componentRecord.monthHours = previousCoverage.monthHours or componentRecord.monthHours
            componentRecord.opHoursLimit = tonumber(previousCoverage.opHoursLimit)
                or operatingHours
        elseif covered then
            local nominalLife = math.max(tonumber(definition.nominalLife) or 1, 0)
            componentRecord.expiresAt = now + getDurationMonths() * componentRecord.monthHours
            componentRecord.opHoursLimit = operatingHours
                + getLifespan() * nominalLife * getLifespanShare() * tierCoverage
        end
        data.components[componentId] = componentRecord
        -- A new part ends the coverage of an earlier repair.
        if type(data.repairs) == "table" then
            data.repairs[componentId] = nil
        end
    end)
end

--- Server: a repair at a "warrantyService" workshop covers the work against a
--- repeated failure for REPAIR_DURATION_MONTHS or REPAIR_LIFESPAN_SHARE of
--- the component lifespan, scaled per tier of the part in place (F2b).
local function recordRepairedPart(ctx, vehicle, procedure)
    local componentId = procedure.targetId
    local definition = ADS_Components.getComponentDefinition(componentId)
    if definition == nil or not ADS_Workshop.hasFeature(ctx, M.FEATURE) then
        return
    end
    local state = ADS_Components.getComponentState(vehicle, componentId)
    local partType = state ~= nil and state.partType or AdvancedDamageSystem.PART_TYPES.OEM
    local tierCoverage = getPartTierCoverage(partType)
    if tierCoverage <= 0 then
        return
    end
    local config = getConfig()
    local months = math.max(tonumber(config.REPAIR_DURATION_MONTHS) or 6, 0)
    local share = math.max(tonumber(config.REPAIR_LIFESPAN_SHARE) or 0.1, 0)
    local operatingHours = getOperatingHours(vehicle)
    local now = ADS_Workshop.getCalendarHours()
    updateRecord(vehicle, function(data)
        if data.initialized ~= true then
            initializeRecord(vehicle, data)
        end
        data.repairs = data.repairs or {}
        local limit = operatingHours
            + getLifespan() * math.max(tonumber(definition.nominalLife) or 1, 0) * share * tierCoverage
        local repair = createCoverage(now, months, limit)
        repair.repairedAt = now
        repair.partType = partType
        data.repairs[componentId] = repair
    end)
end

-- Server: completed work updates coverage for the parts and repairs it supplied.
ADS_Workshop.addListener(ADS_Workshop.EVENTS.PROCEDURE_COMPLETED,
    function(ctx, vehicle, workOrder, procedure)
        if not isEnabled() or vehicle == nil or not vehicle.isServer
            or vehicle.uniqueId == nil or type(procedure) ~= "table" then
            return
        end
        if procedure.attachmentId ~= nil then
            vehicle = ADS_Maintenance.getComponentProcedureTarget(vehicle, procedure)
            if vehicle == nil then return end
        end
        local procedureTypes = ADS_Maintenance.PROCEDURE_TYPES
        if procedure.type == procedureTypes.REPLACE_COMPONENT or procedure.type == procedureTypes.INSTALL_COMPONENT then
            recordInstalledPart(ctx, vehicle, procedure)
        elseif procedure.type == procedureTypes.REPAIR_COMPONENT then
            recordRepairedPart(ctx, vehicle, procedure)
        end
    end)

-- ----------------------------------------------------------
--                        WARRANTY CLAIMS
-- ----------------------------------------------------------

--- Whether a procedure is settled by the warranty in this workshop: a
--- repair or replacement of a component with active coverage that has an
--- active failure, or a replacement of a part with a revealed defect. A
--- replacement is covered with the covered part tier only.
function M.isProcedureCovered(ctx, vehicle, procedure)
    if not isEnabled() or type(procedure) ~= "table"
        or not ADS_Workshop.hasFeature(ctx, M.FEATURE) then
        return false
    end
    local procedureTypes = ADS_Maintenance.PROCEDURE_TYPES
    local isRepair = procedure.type == procedureTypes.REPAIR_COMPONENT
    local isReplacement = procedure.type == procedureTypes.REPLACE_COMPONENT
    if not isRepair and not isReplacement then
        return false
    end
    if procedure.attachmentId ~= nil then
        vehicle = ADS_Maintenance.getComponentProcedureTarget(vehicle, procedure)
        if vehicle == nil then return false end
    end
    local componentId = procedure.targetId
    local coverage, kind, coveredPartType = M.getActiveCoverage(vehicle, componentId)
    if coverage == nil then
        return false
    end
    if isReplacement and kind == "repair" then
        -- The repair coverage pays for the repeated repair only.
        return false
    end
    if isReplacement then
        local partType = procedure.partType or AdvancedDamageSystem.PART_TYPES.OEM
        if getPartTierKey(partType) ~= getPartTierKey(coveredPartType) then
            return false
        end
        return hasActiveBreakdown(vehicle, componentId)
            or M.isDefectRevealed(vehicle, componentId)
    end
    return hasActiveBreakdown(vehicle, componentId)
end

ADS_Workshop.registerPriceLineIcon(M.PRICE_LINE_ID, "workshop_warranty.dds")
ADS_Workshop.registerPriceLineIcon("warrantyDenied", "workshop_warranty.dds")

ADS_Workshop.registerQuoteAdjuster(M.PRICE_LINE_ID, {
    priority = 10,
    adjust = function(ctx, vehicle, procedure, quote)
        if quote == nil or (tonumber(quote.price) or 0) <= 0 then
            return nil
        end
        local types = ADS_Maintenance.PROCEDURE_TYPES
        local target = vehicle
        if procedure.attachmentId ~= nil then
            target = ADS_Maintenance.getComponentProcedureTarget(vehicle, procedure)
        end
        if (procedure.type == types.REPAIR_COMPONENT or procedure.type == types.REPLACE_COMPONENT)
            and target ~= nil and ADS_Workshop.hasFeature(ctx, M.FEATURE) then
            local reason = M.getClaimDenialReason(target, procedure.targetId)
            if reason ~= nil then
                local labelKey = reason == "lowEngineOilPressure"
                    and "ads_ws_warranty_claim_denied_low_engine_oil_pressure" or "ads_ws_warranty_claim_denied"
                return {{id = "warrantyDenied", labelKey = labelKey, kind = "information", amount = 0}}
            end
        end
        if not M.isProcedureCovered(ctx, vehicle, procedure) then return nil end
        return {{
            id = M.PRICE_LINE_ID,
            labelKey = "ads_ws_warranty_line",
            kind = "discount",
            amount = -(tonumber(quote.price) or 0)
        }}
    end
})

--- Whether a quote was settled by the warranty (the workshop window shows
--- "Warranty" instead of the price).
function M.isQuoteCovered(quote)
    for _, line in ipairs(quote ~= nil and quote.lines or {}) do
        if line.id == M.PRICE_LINE_ID then
            return true
        end
    end
    return false
end

-- ----------------------------------------------------------
--                           BADGES
-- ----------------------------------------------------------

M.PARTS_BADGE_ID = "warrantyParts"

-- Vehicle badge: factory coverage or its loss through poor maintenance.
-- The loss is shown even while parts installed afterwards are covered, so
-- the player learns why the original parts are no longer free to fix.
-- Outside the dealer any active coverage only reminds where it is honored.
ADS_Workshop.registerBadge(M.STATE_MODULE, {
    priority = 30,
    getBadge = function(ctx, vehicle)
        if not isEnabled() or vehicle == nil then
            return nil
        end
        local status = M.getVehicleStatus(vehicle)
        local tones = ADS_Workshop.BADGE_TONES
        local isDealer = ADS_Workshop.hasFeature(ctx, M.FEATURE)
        if status.factoryActive then
            if not isDealer then
                return {textKey = "ads_ws_badge_warranty_dealer_only", tone = tones.NEUTRAL}
            end
            -- A floating-point remainder can turn 12 months into 13 on the
            -- badge. Round only the displayed time to game milliseconds.
            local remainingMs = math.floor(status.remainingHours * 3600000 + 0.5)
            return {
                textKey = "ads_ws_badge_warranty_factory",
                args = {
                    math.max(math.ceil(remainingMs / (getMonthHours() * 3600000)), 1),
                    math.max(math.floor(status.remainingOperatingHours or 0), 0)
                },
                tone = tones.POSITIVE
            }
        end
        if status.factoryVoided then
            return {textKey = "ads_ws_badge_warranty_voided", tone = tones.CRITICAL}
        end
        if status.activeComponents > 0 and not isDealer then
            return {textKey = "ads_ws_badge_warranty_dealer_only", tone = tones.NEUTRAL}
        end
        return nil
    end
})

-- Dealer badge: parts installed by the dealer under their own coverage,
-- counted apart from the factory coverage.
ADS_Workshop.registerBadge(M.PARTS_BADGE_ID, {
    priority = 31,
    getBadge = function(ctx, vehicle)
        if not isEnabled() or vehicle == nil
            or not ADS_Workshop.hasFeature(ctx, M.FEATURE) then
            return nil
        end
        local status = M.getVehicleStatus(vehicle)
        if status.activeComponents == 0 then
            if status.voidedComponents > 0 then
                return {textKey = "ads_ws_badge_warranty_parts_voided",
                    args = {status.voidedComponents}, tone = ADS_Workshop.BADGE_TONES.CRITICAL}
            end
            return nil
        end
        return {
            textKey = "ads_ws_badge_warranty_parts",
            args = {status.activeComponents},
            tone = ADS_Workshop.BADGE_TONES.POSITIVE
        }
    end
})

ADS_Workshop.registerBadge("warrantyClaims", {
    priority = 32,
    getBadge = function(ctx, vehicle)
        if not isEnabled() or vehicle == nil or not ADS_Workshop.hasFeature(ctx, M.FEATURE) then return nil end
        local status = M.getVehicleStatus(vehicle)
        if status.deniedClaims > 0 then
            return {textKey = "ads_ws_badge_warranty_claims_denied", args = {status.deniedClaims},
                tone = ADS_Workshop.BADGE_TONES.CRITICAL}
        end
        return nil
    end
})

-- ----------------------------------------------------------
--                        SERVER SCAN
-- ----------------------------------------------------------

-- A short periodic pass creates the record of newly seen vehicles (so a
-- vehicle bought a moment ago shows its warranty right away).
-- It only writes when a new record is needed.
local scanner = {elapsed = 0}

function scanner:loadMap()
    self.elapsed = 0
end

function scanner:deleteMap()
    self.elapsed = 0
end

function scanner:update(dt)
    self.elapsed = self.elapsed + (tonumber(dt) or 0)
    if self.elapsed < SCAN_INTERVAL_MS then
        return
    end
    self.elapsed = 0
    if not isEnabled() or g_currentMission == nil
        or g_currentMission.getIsServer == nil
        or not g_currentMission:getIsServer()
        or ADS_Main == nil or ADS_Main.vehicles == nil then
        return
    end
    for _, vehicle in pairs(ADS_Main.vehicles) do
        M.refresh(vehicle)
    end
end

addModEventListener(scanner)

-- ==========================================================
--                  SEASONAL QUEUE AND EXPRESS
-- ==========================================================

-- Built on the workshop API only (ADS_Config.MAINTENANCE.DEALER_QUEUE):
--   - a start delay holds a new order at a workshop with the
--     "seasonalQueue" feature for the queue of the current period: the work
--     queue for an order with repair or service work, the (much shorter)
--     inspection queue for an inspection only;
--   - an inspection that plans follow-up work holds the order again when it
--     completes, for the rest of the work queue, so that work waits for its
--     workshop bay while an inspection without findings is not slowed down;
--   - the "dealerExpress" order option skips both waits for a surcharge on
--     the labor price of every procedure;
--   - a badge on the workshop type plate shows the current work queue.
--
-- Short months reduce both queues and badge thresholds proportionally;
-- months at or above BASE_DAYS_PER_PERIOD keep the configured durations.
-- The queue length is a pure function of the game calendar, so the
-- server and every client resolve the same values without shared state.

local M = ADS_DealerQueue

M.FEATURE = "seasonalQueue"
M.EXPRESS_OPTION_ID = "dealerExpress"
M.HOLD_LABEL = "ads_ws_hold_dealer_queue"

M.KIND_WORK = "work"
M.KIND_INSPECTION = "inspection"

-- ----------------------------------------------------------
--                        QUEUE LENGTH
-- ----------------------------------------------------------

local function getQueueConfig()
    return ADS_Config.MAINTENANCE.DEALER_QUEUE or {}
end

local function isQueueEnabled()
    return getQueueConfig().ENABLED ~= false
end

local function getEnvironment()
    return g_currentMission ~= nil and g_currentMission.environment or nil
end

local function getCalendarScale()
    local environment = getEnvironment()
    local daysPerPeriod = environment ~= nil and tonumber(environment.daysPerPeriod) or 1
    local baseDays = math.max(tonumber(getQueueConfig().BASE_DAYS_PER_PERIOD) or 3, 1)
    return math.min(math.max(daysPerPeriod or 1, 1) / baseDays, 1)
end

local function getPeriod()
    local environment = getEnvironment()
    local period = environment ~= nil and tonumber(environment.currentPeriod) or 1
    return math.clamp(math.floor(period or 1), 1, 12)
end

-- Deterministic day factor in [1 - variation, 1 + variation]: the classic
-- sine hash of the day number, identical on the server and the clients.
local function getDayFactor()
    local environment = getEnvironment()
    local day = environment ~= nil and tonumber(environment.currentDay) or 0
    local variation = math.clamp(tonumber(getQueueConfig().DAILY_VARIATION) or 0, 0, 1)
    local hash = math.sin((day or 0) * 12.9898 + 78.233) * 43758.5453
    local random = hash - math.floor(hash)
    return 1 + variation * (2 * random - 1)
end

--- Queue length in game hours for the kind of order ("work" or
--- "inspection") at the current period and day.
function M.getQueueHours(kind)
    if not isQueueEnabled() then
        return 0
    end
    local config = getQueueConfig()
    local hoursByPeriod = kind == M.KIND_INSPECTION
        and config.INSPECTION_HOURS or config.WORK_HOURS
    local base = math.max(tonumber(hoursByPeriod ~= nil
        and hoursByPeriod[getPeriod()]) or 0, 0)
    local range = kind == M.KIND_INSPECTION
        and config.INSPECTION_HOURS_RANGE or config.WORK_HOURS_RANGE
    local minimum = math.max(tonumber(range ~= nil and range[1]) or 0, 0)
    local maximum = math.max(tonumber(range ~= nil and range[2]) or math.huge, minimum)
    return math.clamp(base * getDayFactor(), minimum, maximum) * getCalendarScale()
end

local function hasQueue(ctx)
    return isQueueEnabled() and ADS_Workshop.hasFeature(ctx, M.FEATURE)
end

local function hasExpress(options)
    for _, optionId in ipairs(options or {}) do
        if optionId == M.EXPRESS_OPTION_ID then
            return true
        end
    end
    return false
end

-- An order is an inspection order while it contains nothing but
-- inspections; any other procedure makes it a work order.
local function getOrderKind(order)
    local procedureTypes = ADS_Maintenance.PROCEDURE_TYPES
    for _, quote in ipairs(order ~= nil and order.quotes or {}) do
        local procedure = quote.procedure or quote.descriptor or quote
        if procedure ~= nil and procedure.type ~= procedureTypes.INSPECTION then
            return M.KIND_WORK
        end
    end
    return M.KIND_INSPECTION
end

-- ----------------------------------------------------------
--                       QUEUE AND HOLDS
-- ----------------------------------------------------------

ADS_Workshop.registerStartDelay("dealerQueue", {
    priority = 10,
    getDelay = function(ctx, vehicle, order)
        if not hasQueue(ctx) or hasExpress(order.options) then
            return 0
        end
        -- A forecast of an inspection with planned follow-up work counts the
        -- whole work queue: the inspection queue now and the rest after it.
        local kind = order.followUpPlanned == true
            and M.KIND_WORK or getOrderKind(order)
        return M.getQueueHours(kind), M.HOLD_LABEL
    end
})

-- The second wait of an inspection order: when the inspection completes and
-- the order plans follow-up work, the rest of the work queue holds that
-- work. The hold does not matter when the inspection found nothing, because
-- the order completes right away.
ADS_Workshop.addListener(ADS_Workshop.EVENTS.PROCEDURE_COMPLETED,
    function(ctx, vehicle, workOrder, procedure)
        if vehicle == nil or not vehicle.isServer or workOrder == nil
            or type(procedure) ~= "table"
            or procedure.type ~= ADS_Maintenance.PROCEDURE_TYPES.INSPECTION
            or not hasQueue(ctx) or hasExpress(workOrder.options) then
            return
        end
        if (tonumber(workOrder.followUpRepair) or 0) <= 0
            and (tonumber(workOrder.followUpMaintenance) or 0) <= 0 then
            return
        end
        -- An order that already carried work waited the work queue at its
        -- start.
        for _, pending in ipairs(workOrder.procedures or {}) do
            if pending ~= procedure
                and pending.type ~= ADS_Maintenance.PROCEDURE_TYPES.INSPECTION then
                return
            end
        end
        local remaining = M.getQueueHours(M.KIND_WORK)
            - M.getQueueHours(M.KIND_INSPECTION)
        if remaining > 0 then
            ADS_Maintenance.setWorkOrderHold(
                vehicle,
                M.HOLD_LABEL,
                ADS_Workshop.getAbsoluteHours() + remaining
            )
        end
    end)

-- ----------------------------------------------------------
--                       EXPRESS SERVICE
-- ----------------------------------------------------------

ADS_Workshop.registerOrderOption(M.EXPRESS_OPTION_ID, {
    priority = 10,
    labelKey = "ads_ws_option_express",
    descriptionKey = "ads_ws_option_express_description",
    isVisible = function(ctx, vehicle)
        return hasQueue(ctx)
    end,
    isAvailable = function(ctx, vehicle)
        if M.getQueueHours(M.KIND_WORK) <= 0
            and M.getQueueHours(M.KIND_INSPECTION) <= 0 then
            return false, "dealerQueueEmpty"
        end
        return true
    end
})

-- Express service is one surcharge on the whole order, listed once.
ADS_Workshop.registerPriceLine(M.EXPRESS_OPTION_ID, {
    icon = "workshop_express.dds",
    aggregate = true
})

ADS_Workshop.registerQuoteAdjuster(M.EXPRESS_OPTION_ID, {
    priority = 20,
    adjust = function(ctx, vehicle, procedure, quote, options)
        if quote == nil or not hasQueue(ctx)
            or not hasExpress(options ~= nil and options.orderOptions or nil) then
            return nil
        end
        local surcharge = ADS_Workshop.getQuoteLaborBase(quote)
            * math.max(tonumber(getQueueConfig().EXPRESS_LABOR_SURCHARGE) or 0, 0)
        if surcharge <= 0 then
            return nil
        end
        return {{
            id = M.EXPRESS_OPTION_ID,
            labelKey = "ads_ws_express_line",
            kind = "surcharge",
            amount = surcharge
        }}
    end
})

-- ----------------------------------------------------------
--                           BADGE
-- ----------------------------------------------------------

ADS_Workshop.registerBadge("dealerQueue", {
    priority = 20,
    getBadge = function(ctx, vehicle)
        if not hasQueue(ctx) then
            return nil
        end
        local config = getQueueConfig()
        local hours = M.getQueueHours(M.KIND_WORK)
        local scale = getCalendarScale()
        local tones = ADS_Workshop.BADGE_TONES
        if hours < 1 / 6 * scale then
            return {textKey = "ads_ws_badge_queue_none", tone = tones.POSITIVE}
        end
        local tone = tones.NOTICE
        if hours < (tonumber(config.SHORT_HOURS) or 2) * scale then
            tone = tones.NEUTRAL
        elseif hours >= (tonumber(config.LONG_HOURS) or 6) * scale then
            tone = tones.WARNING
        end
        if hours < 1 then
            return {
                textKey = "ads_ws_badge_queue_minutes",
                args = {math.max(math.floor(hours * 60 / 5 + 0.5) * 5, 5)},
                tone = tone
            }
        end
        return {
            textKey = "ads_ws_badge_queue_hours",
            args = {math.floor(hours + 0.5)},
            tone = tone
        }
    end
})

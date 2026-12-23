ADS_RepairContracts = ADS_RepairContracts or {}

local M = ADS_RepairContracts

-- ==========================================================
--                     REPAIR CONTRACTS
-- ==========================================================
--
-- Repair contracts of other mods (The Contractor): a third party brings a
-- vehicle or supported implement that the farm repairs or services for a fee.
-- The other mod owns the offer, the price talks and the vehicle spawn; ADS
-- prepares the vehicle with a known set of faults, prices the job and reports
-- when it is done. Every way of doing the work counts: the player in person,
-- the farm's own or own mobile workshop, or a paid dealer or mobile workshop
-- as a subcontractor.
--
-- Three kinds of contracts (M.KINDS):
--   breakdown   - a field call-out: one critical fault (two at severity 3),
--                 sometimes the engine does not start. Its fieldService says
--                 who can fix it on the spot: "player" - the player with the
--                 tool box (PLAYER kit); "mobile" - only with the tools of a
--                 mobile workshop van (MOBILE kit), the player alone cannot.
--   repair      - a workshop job: one to three faults, field or shop work,
--                 the vehicle stays drivable (progress below the first
--                 effect that stops the engine or the wheels).
--   maintenance - a service: worn fluids, filters, grease, fasteners, battery;
--                 no faults. Done when every listed consumable meets the
--                 thresholds of ADS_Config.REPAIR_CONTRACTS.SERVICED.
--                 Equipped detachable headers also accept gearOil and
--                 implementChainLubrication as explicit or random targets.
--
-- Faults are hidden: an inspection finds them. The quote is an estimate at a
-- reference workshop (dealer, or the mobile workshop for a call-out), fixed
-- when the contract is prepared, for the other mod to make its own offer. A
-- contract vehicle has no factory warranty (ADS_Warranty), so a dealer
-- repair is never free.
--
-- Server API (mutations return ok, reason; reads work on clients too):
--
--     local ok, contractId = ADS_RepairContracts.prepareVehicle(vehicle, {
--         kind = "breakdown",         -- "breakdown" | "repair" | "maintenance"
--         severity = 2,               -- 1..3, default 2
--         fieldService = "mobile",    -- breakdown only: "player" | "mobile" | nil (random)
--         maxFaults = 2,              -- optional cap of the fault count
--         seed = 12345,               -- optional, repeats the same vehicle
--         operatingHours = 4200,      -- optional; default a random OPERATING_HOURS_SHARE
--                                     -- of the component lifespan (VEHICLE_LIFESPAN)
--         ref = "tc_contract_17",     -- the other mod's contract id
--         targets = {{consumable = "battery"}}
--                                     -- maintenance only, optional: exactly what's worn
--     })
--
-- Targets (getInfo().targets): a service of exactly these consumables
-- instead of a random share. They're worn as a service wears them, at any
-- severity (the battery included), and only they are the contract's items,
-- quote and status, whatever else the history left worn. Refusals:
-- invalidTargets (not a list of {consumable = id}, an unknown id, a
-- duplicate, or targets on another kind), targetNotApplicable (the vehicle
-- has no such consumable, checked before anything changes).
--     local quote = ADS_RepairContracts.getQuote(vehicle)
--     -- {workshopType, price, marketPrice, partsCost, laborHours, operatingHours,
--     --  toolList,       -- tools of the priced work (every item together)
--     --  minTools,       -- the smallest tool set that clears every fault
--     --  serviceLevel,   -- who can do it all: "player" | "mobile" | "workshop"
--     --  fieldService,   -- breakdown: the generated field service level
--     --  items = {{id, kind, componentId|consumableId, nameKey, procedure,
--     --            partType, price, partsCost, laborHours,
--     --            tools,        -- tools of the priced procedure
--     --            minTools,     -- the smallest option of this item
--     --            toolOptions = {{operation = "repair"|"replacement", tools,
--     --                            partsCost, laborHours}}}}}
--
-- Tool ids are ADS_Workshop.TOOLS without the hand tools (an empty list means
-- hand tools only); "ads_ws_tool_<id>" names each one. Option costs are at
-- the reference workshop: a repair is labor only (partsCost 0), a
-- replacement adds the OEM part.
--     local status = ADS_RepairContracts.getStatus(vehicle)
--     -- {stage = "inspection"|"authorized", state = "open"|"done"|"tampered"|"invalid",
--     --  kind, operational, tampered, items = {{id, done}}}
--     ADS_RepairContracts.authorize(vehicle) -- the customer agreed: all work allowed
--     local tampered, findings = ADS_RepairContracts.checkTampering(vehicle)
--     local parts = ADS_RepairContracts.getFittedParts(vehicle)
--     -- {{kind = "component", id, nameKey, partType, used}
--     --  | {kind = "consumable", id, nameKey, tier, acceptedTier}}
--     local farm = ADS_RepairContracts.getFarmTools(farmId)
--     -- {farmId, tools, places = {{id = "player"|"ownMobile"|"ownWorkshop", tools}}}
--     local check = ADS_RepairContracts.checkFarmTools(vehicle, farmId)
--     -- {canDo, farmId, missing, items = {{id, canDo, place, operation, subcontractPrice,
--     --  options = {{operation, tools, canDo, place, missing, partsCost, laborHours}}}},
--     --  plan = {canDo, partsCost, laborHours, subcontractCost, items = {...}}}
--     ADS_RepairContracts.registerListener("myMod", function(vehicle, status, contract) end)
--     ADS_RepairContracts.release(vehicle)   -- before the vehicle leaves
--
-- A contract starts in the "inspection" stage: until authorize, only
-- inspections are possible on the vehicle (any workshop, the pre-shift
-- inspection). The rule "repairContractApproval" refuses every other
-- workshop procedure; hands-on work (canister and oil gun pours, draining,
-- greasing, part swaps, blowing out, the hired worker's self-service) checks
-- isWorkLocked. A record saved before stages existed counts as authorized.
--
-- prepareVehicle runs right after the vehicle is loaded: it sets the
-- operating hours, regenerates the standard ADS ownership history for them
-- from the seed (ADS_UsedVehicles, without own failures), makes that history
-- unknown to the farm (ADS_Maintenance.setBaselineUnknown: no statuses, no
-- findings, no inspection date), adds the faults or wears the consumables
-- and stores the contract. The record lives
-- in a vehicle scoped ADS_WorkshopState module, so it is saved and
-- synchronized like the warranty. On a failure after the history step (no
-- applicable fault) the vehicle keeps its new history without a contract.
--
-- checkTampering compares the vehicle with the state it was accepted in:
-- component resource, battery health, every part that can be taken out by
-- hand (ADS_Consumables.getTransferablePartKeys) and each fitted filter's
-- condition. A contract whose vehicle lost a good part reports the state
-- "tampered". Findings: {kind, id, accepted, current} with kind
-- "component" (resource), "battery" (health), "filter" (1 - clogging) or
-- "dismantled" (no values). Callers should allow for kinds added later.
-- A baseline saved before filters were recorded checks only what it holds.
--
-- A short server scan (SCAN_INTERVAL) calls the listeners when the status of
-- a contract vehicle changes; status signatures are not saved, so the first
-- scan after a load only records them.

M.API_VERSION = 1
M.STATE_MODULE = "repairContract"

M.KINDS = {
    BREAKDOWN = "breakdown",
    REPAIR = "repair",
    MAINTENANCE = "maintenance"
}

M.FIELD_SERVICES = {
    PLAYER = "player",
    MOBILE = "mobile"
}

M.STATES = {
    OPEN = "open",
    DONE = "done",
    TAMPERED = "tampered",
    INVALID = "invalid"
}

-- A contract starts in the inspection stage: until the other mod authorizes
-- the work (the customer agreed the price), the vehicle allows inspections
-- only. Every other workshop procedure and all hands-on work (fluids, grease,
-- parts, blowing out) is refused with WORK_LOCK_REASON.
M.STAGES = {
    INSPECTION = "inspection",
    AUTHORIZED = "authorized"
}
M.WORK_LOCK_REASON = "contractNotAuthorized"
M.WORK_LOCK_TEXT_KEY = "ads_ws_error_contractNotAuthorized"

M.ITEM_KINDS = {
    FAULT = "fault",
    CONSUMABLE = "consumable",
    SERVICE = "service"
}

-- Effects that keep the engine from running, and effects that stop the
-- vehicle or can seize the engine at any moment. The thresholds of a fault
-- are the first progress at which one of them applies.
local NO_START_EFFECTS = {ENGINE_FAILURE = true, STARTER_FULL_FAILURE_EFFECT = true}
local STOP_EFFECTS = {WHEEL_SEIZURE_EFFECT = true, ENGINE_SEIZURE_CHANCE = true}

-- Workshop type kit that decides each field service level.
local FIELD_SERVICE_KITS = {
    {id = M.FIELD_SERVICES.PLAYER, kit = "PLAYER"},
    {id = M.FIELD_SERVICES.MOBILE, kit = "MOBILE"}
}

local CONSUMABLE_ITEMS = {
    {id = "motorOil", nameKey = "ads_ws_consumable_motor_oil"},
    {id = "transmissionHydraulicOil", nameKey = "ads_ws_consumable_transmission_hydraulic_oil"},
    {id = "hydraulicOil", nameKey = "ads_ws_consumable_hydraulic_oil"},
    {id = "coolant", nameKey = "ads_ws_consumable_coolant"},
    {id = "oilFilter", nameKey = "ads_ws_consumable_oil_filter"},
    {id = "transmissionHydraulicOilFilter", nameKey = "ads_ws_consumable_transmission_hydraulic_filter"},
    {id = "hydraulicOilFilter", nameKey = "ads_ws_consumable_hydraulic_filter"},
    {id = "airFilter", nameKey = "ads_ws_consumable_air_filter"},
    {id = "fuelFilter", nameKey = "ads_ws_consumable_fuel_filter"},
    {id = "workUnitLubrication", nameKey = "ads_ws_consumable_work_unit_lubrication"},
    {id = "harvestDriveLubrication", nameKey = "ads_ws_consumable_harvest_drive_lubrication"},
    {id = "harvestProcessingLubrication", nameKey = "ads_ws_consumable_harvest_processing_lubrication"},
    {id = "harvestUnloadingLubrication", nameKey = "ads_ws_consumable_harvest_unloading_lubrication"},
    {id = "chassisLubrication", nameKey = "ads_ws_consumable_chassis_lubrication"},
    {id = "loaderLubrication", nameKey = "ads_ws_consumable_loader_lubrication"},
    {id = "hitchLubrication", nameKey = "ads_ws_consumable_hitch_lubrication"},
    {id = "ptoLubrication", nameKey = "ads_ws_consumable_pto_lubrication"},
    {id = "implementJointLubrication", nameKey = "ads_lubrication_point_implement_joints"},
    {id = "implementBearingLubrication", nameKey = "ads_lubrication_point_implement_bearings"},
    {id = "implementFasteners", nameKey = "ads_fasteners_point_implement"},
    {id = "battery", nameKey = "ads_ws_consumable_battery"},
    {id = "gearOil", nameKey = "ads_ws_consumable_gear_oil"},
    {id = "implementChainLubrication", nameKey = "ads_ws_consumable_header_chain_grease"}
}

local listeners = {}
local listenerOrder = {}
local statusSignatures = {}

-- ==========================================================
--                         HELPERS
-- ==========================================================

local function getConfig()
    return ADS_Config.REPAIR_CONTRACTS or {}
end

local function getRange(values, fallbackLow, fallbackHigh)
    local low = tonumber(type(values) == "table" and values[1] or nil) or fallbackLow
    local high = tonumber(type(values) == "table" and values[2] or nil) or fallbackHigh
    return low, math.max(high, low)
end

local function isServer()
    return g_currentMission ~= nil and g_currentMission.getIsServer ~= nil
        and g_currentMission:getIsServer()
end

--- A private Park-Miller stream: a seed repeats the same contract without
--- reseeding the game's random generator.
local function createRandom(seed)
    local state = seed
    local function random()
        state = state * 16807 % 2147483647
        return (state - 1) / 2147483646
    end
    for _ = 1, 3 do random() end
    return random
end

local function pickIndex(random, count)
    return math.min(math.floor(random() * count) + 1, count)
end

local function between(random, low, high)
    return low + random() * (high - low)
end

local function joinTools(tools)
    local names = {}
    for index, tool in ipairs(tools or {}) do
        names[index] = tostring(tool)
    end
    return table.concat(names, ",")
end

local function splitTools(value)
    local tools = {}
    for tool in string.gmatch(tostring(value or ""), "[^,]+") do
        tools[#tools + 1] = tool
    end
    return tools
end

local function isSupportedImplement(vehicle)
    return ADS_ImplementState ~= nil and ADS_ImplementState.isSupportedImplement ~= nil
        and ADS_ImplementState.isSupportedImplement(vehicle) == true
end

local function hasADS(vehicle)
    if vehicle == nil or vehicle.isDeleted == true then
        return false
    end
    return vehicle.spec_AdvancedDamageSystem ~= nil or isSupportedImplement(vehicle)
end

--- True when the vehicle or implement is supported by ADS and not excluded.
function M.isSupportedVehicle(vehicle)
    return hasADS(vehicle) and (vehicle.getIsADSExcluded == nil or not vehicle:getIsADSExcluded())
end

local function getVehicleComponents(vehicle)
    if vehicle == nil then
        return {}
    end
    local spec = vehicle.spec_AdvancedDamageSystem or vehicle.spec_AdvancedDamageSystemImplement
    if spec ~= nil and spec.components ~= nil then
        return spec.components
    end
    if ADS_Components ~= nil and ADS_Components.getComponentSpec ~= nil then
        local resolved = ADS_Components.getComponentSpec(vehicle)
        if resolved ~= nil and resolved.components ~= nil then
            return resolved.components
        end
    end
    return {}
end

local function getConsumableItem(consumableId)
    for _, item in ipairs(CONSUMABLE_ITEMS) do
        if item.id == consumableId then
            return item
        end
    end
    return nil
end

-- ==========================================================
--                          STATE
-- ==========================================================

ADS_WorkshopState.registerModule(M.STATE_MODULE, {
    scope = ADS_WorkshopState.SCOPES.VEHICLE,
    version = 1,
    createDefault = function()
        return {}
    end
})

--- Contract record of a vehicle (read only), or nil when it has none.
function M.getContract(vehicle)
    local key = ADS_WorkshopState.getVehicleKey(vehicle)
    if key == nil then
        return nil
    end
    local record = ADS_WorkshopState.peek(M.STATE_MODULE, key)
    if type(record) ~= "table" or record.kind == nil then
        return nil
    end
    return record
end

function M.isContractVehicle(vehicle)
    return M.getContract(vehicle) ~= nil
end

local function storeContract(vehicle, record)
    return ADS_WorkshopState.update(M.STATE_MODULE, vehicle.uniqueId, function(data)
        for key in pairs(data) do
            data[key] = nil
        end
        for key, value in pairs(record or {}) do
            data[key] = value
        end
    end)
end

-- ==========================================================
--                     FAULT THRESHOLDS
-- ==========================================================

local function getEffectProgress(vehicle, definition, effectIds)
    local result = nil
    for _, effect in ipairs(definition.effects or {}) do
        if effectIds[effect.id] == true
            and (vehicle == nil or ADS_VehiclePerformance.isEntryApplicable(vehicle, effect)) then
            local progress = math.max(tonumber(effect.startProgress) or 0,
                tonumber(effect.activationProgress) or 0)
            result = result == nil and progress or math.min(result, progress)
        end
    end
    return result
end

--- Progress marks of a fault on this vehicle: critical (the critical
--- indicator, or the configured fallback), noStart (the engine cannot run)
--- and stop (the wheels lock or the engine can seize); nil when the fault
--- has no such effect.
function M.getFaultThresholds(vehicle, breakdownId)
    local definition = ADS_VehiclePerformance.getConditionDefinition(breakdownId)
    if definition == nil then
        return nil
    end
    local critical = nil
    local criticalColor = ADS_VehiclePerformance.COLORS ~= nil
        and ADS_VehiclePerformance.COLORS.CRITICAL or nil
    for _, indicator in ipairs(definition.indicators or {}) do
        if criticalColor ~= nil and indicator.color == criticalColor then
            local progress = tonumber(indicator.startProgress) or 0
            critical = critical == nil and progress or math.min(critical, progress)
        end
    end
    local breakdownConfig = getConfig().BREAKDOWN or {}
    return {
        critical = critical or tonumber(breakdownConfig.CRITICAL_PROGRESS) or 0.75,
        noStart = getEffectProgress(vehicle, definition, NO_START_EFFECTS),
        stop = getEffectProgress(vehicle, definition, STOP_EFFECTS)
    }
end

--- Whether an active component fault keeps the vehicle from running or
--- moving now.
function M.isOperational(vehicle)
    if not hasADS(vehicle) or vehicle.getActiveBreakdowns == nil then
        return false
    end
    for breakdownId, breakdown in pairs(vehicle:getActiveBreakdowns() or {}) do
        if type(breakdown) == "table" and ADS_VehiclePerformance.isComponentBreakdown(breakdownId) then
            local thresholds = M.getFaultThresholds(vehicle, breakdownId)
            local progress = tonumber(breakdown.breakdownProgress) or 0
            local noStart = thresholds ~= nil and thresholds.noStart or nil
            local stop = thresholds ~= nil and thresholds.stop or nil
            -- A stop effect below 1 only drags or risks a seizure; a terminal
            -- fault with one locks the vehicle.
            if (noStart ~= nil and progress >= noStart)
                or (stop ~= nil and progress >= 1) then
                return false
            end
        end
    end
    return true
end

-- ==========================================================
--                    FIELD SERVICE LEVEL
-- ==========================================================

local function kitCovers(kitKey, tools)
    for _, tool in ipairs(tools or {}) do
        if not ADS_Workshop.typeKitHasTool(kitKey, tool) then
            return false
        end
    end
    return true
end

local function canRepair(vehicle, definition, terminal)
    local state = ADS_Components.getComponentState(vehicle, definition.id)
    local minimum = tonumber(ADS_Config.MAINTENANCE.COMPONENT_MIN_REPAIR_RESOURCE) or 0.30
    return not terminal
        and definition.workshop ~= nil and definition.workshop.repairAllowed == true
        and state ~= nil and (tonumber(state.resource) or 0) >= minimum
end

--- Operation a fault needs with a kit (nil: any workshop): a repair when
--- the kit covers it, otherwise a replacement. A terminal fault (progress
--- 1) can only be replaced. Returns operation, tools or nil.
local function getFaultOperation(vehicle, definition, terminal, kitKey)
    local operations = {}
    if canRepair(vehicle, definition, terminal) then
        operations[#operations + 1] = "repair"
    end
    operations[#operations + 1] = "replacement"
    for _, operation in ipairs(operations) do
        local tools = ADS_Maintenance.getComponentRequiredTools(definition, operation, vehicle)
        if tools ~= nil and (kitKey == nil or kitCovers(kitKey, tools)) then
            return operation, tools
        end
    end
    return nil
end

--- Who can fix a fault of the component on the spot: "player" (the tool
--- box), "mobile" (only a mobile workshop van) or nil (workshop only).
function M.getFieldService(vehicle, componentId, terminal)
    local definition = ADS_Components.getComponentDefinition(componentId)
    if definition == nil or definition.workshop == nil then
        return nil
    end
    for _, level in ipairs(FIELD_SERVICE_KITS) do
        if getFaultOperation(vehicle, definition, terminal == true, level.kit) ~= nil then
            return level.id
        end
    end
    return nil
end

local function getFieldServiceKit(fieldService)
    for _, level in ipairs(FIELD_SERVICE_KITS) do
        if level.id == fieldService then
            return level.kit
        end
    end
    return nil
end

-- ==========================================================
--                     FAULT GENERATION
-- ==========================================================

local function collectFaultOptions(vehicle)
    local options = {}
    for _, definition in ipairs(ADS_Components.getApplicableComponents(vehicle) or {}) do
        if definition.workshop ~= nil then
            for _, breakdownId in ipairs(definition.failureModes or {}) do
                local breakdownDefinition = ADS_VehiclePerformance.getConditionDefinition(breakdownId)
                if breakdownDefinition ~= nil
                    and ADS_VehiclePerformance.isFailureRandomlyTriggerable(breakdownDefinition)
                    and ADS_VehiclePerformance.isEntryApplicable(vehicle, breakdownDefinition)
                    and (vehicle.hasBreakdown == nil or not vehicle:hasBreakdown(breakdownId)) then
                    options[#options + 1] = {
                        breakdownId = breakdownId,
                        definition = definition,
                        thresholds = M.getFaultThresholds(vehicle, breakdownId)
                    }
                end
            end
        end
    end
    table.sort(options, function(first, second)
        return first.breakdownId < second.breakdownId
    end)
    return options
end

-- Variants of a field fault: at its critical stage, or past the point where
-- the engine no longer runs. levels lists the field service levels allowed.
local function getBreakdownVariants(vehicle, option, levels)
    local config = getConfig().BREAKDOWN or {}
    local margin = tonumber(config.PROGRESS_MARGIN) or 0.01
    local thresholds = option.thresholds
    local variants = {}
    local cap = math.min(thresholds.noStart or 1, 1) - margin
    if thresholds.critical < cap then
        local level = M.getFieldService(vehicle, option.definition.id, false)
        if level ~= nil and levels[level] then
            variants[#variants + 1] = {option = option, noStart = false, low = thresholds.critical,
                high = cap, level = level}
        end
    end
    if thresholds.noStart ~= nil then
        local terminal = thresholds.noStart >= 1
        local level = M.getFieldService(vehicle, option.definition.id, terminal)
        if level ~= nil and levels[level] then
            variants[#variants + 1] = {option = option, noStart = true, low = thresholds.noStart,
                high = terminal and 1 or math.max(1 - margin, thresholds.noStart), level = level}
        end
    end
    return variants
end

local function getSeverityProgress(random, low, high, severity)
    local band = (high - low) / 3
    return math.min(low + band * (severity - 1) + random() * band, high)
end

local function chooseVariant(random, variants, preferNoStart, usedComponents)
    local preferred, others = {}, {}
    for _, variant in ipairs(variants) do
        if not usedComponents[variant.option.definition.id] then
            if variant.noStart == preferNoStart then
                preferred[#preferred + 1] = variant
            else
                others[#others + 1] = variant
            end
        end
    end
    local list = #preferred > 0 and preferred or others
    if #list == 0 then
        return nil
    end
    return list[pickIndex(random, #list)]
end

local function planBreakdownFaults(vehicle, random, request)
    local config = getConfig().BREAKDOWN or {}
    local options = collectFaultOptions(vehicle)
    local fieldServices = {request.fieldService}
    if request.fieldService == nil then
        local first = random() < 0.5 and M.FIELD_SERVICES.PLAYER or M.FIELD_SERVICES.MOBILE
        fieldServices = {first, first == M.FIELD_SERVICES.PLAYER
            and M.FIELD_SERVICES.MOBILE or M.FIELD_SERVICES.PLAYER}
    end
    local preferNoStart = random() < (tonumber(config.NO_START_CHANCE) or 0.35)
    for _, fieldService in ipairs(fieldServices) do
        local variants = {}
        for _, option in ipairs(options) do
            for _, variant in ipairs(getBreakdownVariants(vehicle, option, {[fieldService] = true})) do
                variants[#variants + 1] = variant
            end
        end
        local usedComponents = {}
        local main = chooseVariant(random, variants, preferNoStart, usedComponents)
        if main ~= nil then
            local plan = {fieldService = fieldService, faults = {}}
            usedComponents[main.option.definition.id] = true
            plan.faults[1] = {variant = main,
                progress = main.noStart and between(random, main.low, main.high)
                    or getSeverityProgress(random, main.low, main.high, request.severity)}
            -- A second, smaller fault at severity 3: one the same crew can fix.
            if request.severity >= 3 and request.maxFaults >= 2 then
                local allowed = {[M.FIELD_SERVICES.PLAYER] = true, [fieldService] = true}
                local extra = {}
                for _, option in ipairs(options) do
                    for _, variant in ipairs(getBreakdownVariants(vehicle, option, allowed)) do
                        if not variant.noStart then
                            extra[#extra + 1] = variant
                        end
                    end
                end
                local second = chooseVariant(random, extra, false, usedComponents)
                if second ~= nil then
                    plan.faults[2] = {variant = second,
                        progress = getSeverityProgress(random, second.low, second.high, 1)}
                end
            end
            return plan
        end
    end
    return nil
end

local function getRepairFaultCount(random, request)
    local counts = (getConfig().REPAIR or {}).FAULTS_BY_SEVERITY or {}
    local low, high = getRange(counts[request.severity], 1, request.severity)
    local count = math.floor(low + random() * (high - low + 1))
    return math.max(math.min(count, high, request.maxFaults), 1)
end

local function planRepairFaults(vehicle, random, request)
    local config = getConfig().REPAIR or {}
    local margin = tonumber(config.DRIVABLE_MARGIN) or 0.05
    local minimum = tonumber(config.MIN_PROGRESS) or 0.15
    local variants = {}
    for _, option in ipairs(collectFaultOptions(vehicle)) do
        local thresholds = option.thresholds
        local cap = math.min(thresholds.noStart or 1, thresholds.stop or 1, 1) - margin
        if cap - minimum >= (tonumber(config.MIN_PROGRESS_SPAN) or 0.10) then
            variants[#variants + 1] = {option = option, noStart = false, low = minimum, high = cap}
        end
    end
    local plan = {faults = {}}
    local usedComponents = {}
    for _ = 1, getRepairFaultCount(random, request) do
        local variant = chooseVariant(random, variants, false, usedComponents)
        if variant == nil then
            break
        end
        usedComponents[variant.option.definition.id] = true
        plan.faults[#plan.faults + 1] = {variant = variant,
            progress = getSeverityProgress(random, variant.low, variant.high, request.severity)}
    end
    return #plan.faults > 0 and plan or nil
end

--- Adds the planned faults hidden; returns the fault records.
local function applyFaults(vehicle, plan)
    local faults = {}
    local kitKey = getFieldServiceKit(plan.fieldService)
    for _, planned in ipairs(plan.faults) do
        local option = planned.variant.option
        local progress = math.clamp(planned.progress, 0, 1)
        local added = vehicle:addBreakdown(option.breakdownId, {
            breakdownProgress = progress,
            isVisible = false,
            isSelectedForRepair = true,
            componentId = option.definition.id
        })
        if added == true then
            local terminal = progress >= 1
            local operation, tools = getFaultOperation(vehicle, option.definition, terminal, kitKey)
            if operation == nil then
                operation, tools = getFaultOperation(vehicle, option.definition, terminal, nil)
            end
            faults[#faults + 1] = {
                id = option.breakdownId,
                breakdownId = option.breakdownId,
                componentId = option.definition.id,
                progress = progress,
                noStart = planned.variant.noStart == true,
                operation = operation or "replacement",
                tools = joinTools(tools)
            }
        end
    end
    return faults
end

-- ==========================================================
--                   CONSUMABLE GENERATION
-- ==========================================================

local function getServicedThresholds()
    local config = getConfig().SERVICED or {}
    return {
        fluidLevel = tonumber(config.FLUID_LEVEL) or 0.85,
        fluidQuality = tonumber(config.FLUID_QUALITY) or 0.95,
        condition = tonumber(config.CONDITION) or 0.95,
        lubricationLevel = tonumber(config.LUBRICATION_LEVEL) or 0.85,
        fastenersLevel = tonumber(config.FASTENERS_LEVEL) or 0.85
    }
end

--- Whether a consumable meets the contract thresholds: fluids by level and
--- quality, grease and fasteners by level, filters and the battery by
--- condition. A dismantled filter or battery is not serviced.
function M.isConsumableServiced(vehicle, consumableId)
    if consumableId == "workUnitLubrication"
        and not ADS_Consumables.isConsumableApplicable(vehicle, consumableId) then
        -- An existing contract can still name the combined point after the
        -- machine has switched to separate drive, processing and unloading.
        local hasReplacement = false
        for _, key in ipairs(ADS_Consumables.HARVEST_LUBRICATION_KEYS or {}) do
            if ADS_Consumables.isConsumableApplicable(vehicle, key) then
                hasReplacement = true
                if not M.isConsumableServiced(vehicle, key) then return false end
            end
        end
        if hasReplacement then return true end
    end
    local state = ADS_Consumables.getConsumableState(vehicle, consumableId)
    if state == nil then
        return false
    end
    local thresholds = getServicedThresholds()
    local kind = ADS_Consumables.getConsumableKind(consumableId)
    if kind == "fluid" then
        return (tonumber(state.level) or 1) > thresholds.fluidLevel
            and (state.quality == nil or (tonumber(state.quality) or 0) > thresholds.fluidQuality)
    elseif kind == "lubrication" then
        return (tonumber(state.level) or 0) > thresholds.lubricationLevel
    elseif kind == "fasteners" then
        return (tonumber(state.level) or 0) > thresholds.fastenersLevel
    elseif state.installed == false then
        return false
    elseif kind == "battery" then
        return (tonumber(state.health) or 0) > thresholds.condition
    end
    return 1 - (tonumber(state.clogging) or 0) > thresholds.condition
end

local function isContractConsumableApplicable(vehicle, consumableId)
    -- Mechanical seed drills share this key. Keep their seeded work list intact.
    if consumableId == "implementChainLubrication"
        and (ADS_Headers == nil or ADS_Headers.getProfile(vehicle) == nil) then return false end
    return ADS_Consumables.isConsumableApplicable(vehicle, consumableId)
end

local function getApplicableConsumables(vehicle)
    local result = {}
    for _, item in ipairs(CONSUMABLE_ITEMS) do
        if isContractConsumableApplicable(vehicle, item.id) then
            result[#result + 1] = item.id
        end
    end
    return result
end

local function wearConsumable(vehicle, consumableId, random, severity)
    local config = getConfig().MAINTENANCE or {}
    local state = ADS_Consumables.getConsumableState(vehicle, consumableId)
    if state == nil then
        return
    end
    local kind = ADS_Consumables.getConsumableKind(consumableId)
    if kind == "fluid" then
        local wearQuality = severity >= 3 or random() < 0.5
        local wearLevel = severity >= 3 or not wearQuality
        if wearQuality and state.quality ~= nil then
            state.quality = math.min(state.quality, between(random, getRange(config.FLUID_QUALITY, 0.35, 0.60)))
        end
        if wearLevel or state.quality == nil then
            state.level = math.min(state.level or 1, between(random, getRange(config.FLUID_LEVEL, 0.70, 0.82)))
        end
    elseif kind == "lubrication" then
        state.level = math.min(state.level or 1, between(random, getRange(config.LUBRICATION_LEVEL, 0.10, 0.50)))
    elseif kind == "fasteners" then
        state.level = math.min(state.level or 1, between(random, getRange(config.FASTENERS_LEVEL, 0.10, 0.45)))
    elseif kind == "battery" then
        state.health = math.min(state.health or 1, between(random, getRange(config.BATTERY_HEALTH, 0.55, 0.75)))
    else
        local clogging = between(random, getRange(config.FILTER_CLOGGING, 0.40, 0.75))
        state.clogging = math.max(state.clogging or 0, clogging)
        if consumableId == "airFilter" then
            state.permanentClogging = math.max(state.permanentClogging or 0,
                clogging * (tonumber(config.AIR_FILTER_PERMANENT_SHARE) or 0.6))
            ADS_Consumables.normalizeAirFilterState(state)
        end
    end
end

local function getConsumableProcedureType(vehicle, consumableId)
    local P = ADS_Maintenance.PROCEDURE_TYPES
    local kind = ADS_Consumables.getConsumableKind(consumableId)
    if kind == "lubrication" then
        return P.LUBRICATE
    elseif kind == "fasteners" then
        return P.TIGHTEN_FASTENERS
    elseif kind == "fluid" then
        local state = ADS_Consumables.getConsumableState(vehicle, consumableId)
        if state ~= nil and state.quality ~= nil
            and (tonumber(state.quality) or 0) <= getServicedThresholds().fluidQuality then
            return P.REPLACE_FLUID
        end
        return P.TOP_UP_FLUID
    end
    return P.REPLACE_CONSUMABLE
end

--- Wears a share of the consumables; every consumable below the thresholds
--- afterwards is part of the service. With targets, wears exactly those and
--- the service is them alone.
local function applyMaintenance(vehicle, random, request)
    local config = getConfig().MAINTENANCE or {}
    if request.targets ~= nil then
        for _, consumableId in ipairs(request.targets) do
            wearConsumable(vehicle, consumableId, random, request.severity)
        end
    else
        local pool = {}
        for _, consumableId in ipairs(getApplicableConsumables(vehicle)) do
            if consumableId ~= "battery" or request.severity >= 3 then
                pool[#pool + 1] = consumableId
            end
        end
        local counts = config.WORN_BY_SEVERITY or {}
        local count = math.min(tonumber(counts[request.severity]) or request.severity * 2, #pool)
        for _ = 1, count do
            local consumableId = table.remove(pool, pickIndex(random, #pool))
            wearConsumable(vehicle, consumableId, random, request.severity)
        end
    end
    ADS_Consumables.refreshDerivedOilState(vehicle)
    ADS_Consumables.raiseDirty(vehicle)

    local consumables = {}
    for _, consumableId in ipairs(request.targets or getApplicableConsumables(vehicle)) do
        if request.targets ~= nil or not M.isConsumableServiced(vehicle, consumableId) then
            consumables[#consumables + 1] = {
                id = consumableId,
                consumableId = consumableId,
                procedure = getConsumableProcedureType(vehicle, consumableId)
            }
        end
    end
    return consumables
end

-- ==========================================================
--                       QUOTE AND BASELINE
-- ==========================================================

local function getReferenceWorkshopKey(kind)
    local references = getConfig().REFERENCE_WORKSHOPS or {}
    return references[kind] or (kind == M.KINDS.BREAKDOWN and "MOBILE" or "DEALER")
end

local function getFaultDescriptor(fault)
    local P = ADS_Maintenance.PROCEDURE_TYPES
    if fault.operation == "repair" then
        return {type = P.REPAIR_COMPONENT, targetId = fault.componentId}
    end
    return {type = P.REPLACE_COMPONENT, targetId = fault.componentId,
        partType = AdvancedDamageSystem.PART_TYPES.OEM}
end

-- Lighter tools first: a tie between tool sets of one size keeps the set a
-- smaller workshop has.
local TOOL_WEIGHTS = {jack = 1, scanner = 2, welding = 3, lightCrane = 4, lift = 5,
    machining = 6, bench = 7, heavyCrane = 8}

local function copyTools(tools)
    local result = {}
    for index, tool in ipairs(tools or {}) do
        result[index] = tool
    end
    table.sort(result)
    return result
end

--- Every way to clear a fault with its tools: a repair (when the component
--- allows it at this progress) and a replacement.
local function getFaultToolOptions(vehicle, fault, ctx)
    local definition = ADS_Components.getComponentDefinition(fault.componentId)
    if definition == nil then
        return {}
    end
    local terminal = (tonumber(fault.progress) or 0) >= 1
    local options = {}
    local operations = canRepair(vehicle, definition, terminal) and {"repair", "replacement"} or {"replacement"}
    for _, operation in ipairs(operations) do
        local tools = ADS_Maintenance.getComponentRequiredTools(definition, operation, vehicle)
        if tools ~= nil then
            local option = {operation = operation, tools = copyTools(tools), partsCost = 0, laborHours = 0}
            -- The cost of the option at the reference workshop: a repair is
            -- labor only, a replacement adds the OEM part.
            if ctx ~= nil then
                local P = ADS_Maintenance.PROCEDURE_TYPES
                local quote = ADS_Maintenance.quoteProcedure(vehicle, operation == "repair"
                    and {type = P.REPAIR_COMPONENT, targetId = fault.componentId}
                    or {type = P.REPLACE_COMPONENT, targetId = fault.componentId,
                        partType = AdvancedDamageSystem.PART_TYPES.OEM}, ctx)
                option.partsCost = (tonumber(quote.partPrice) or 0) + (tonumber(quote.materialPrice) or 0)
                option.laborHours = tonumber(quote.laborHours) or 0
            end
            options[#options + 1] = option
        end
    end
    return options
end

local function getToolSetCost(tools)
    local weight = 0
    for _, tool in ipairs(tools) do
        weight = weight + (TOOL_WEIGHTS[tool] or 9)
    end
    return #tools * 100 + weight
end

local function unionTools(sets)
    local result, seen = {}, {}
    for _, tools in ipairs(sets) do
        for _, tool in ipairs(tools) do
            if not seen[tool] then
                seen[tool] = true
                result[#result + 1] = tool
            end
        end
    end
    table.sort(result)
    return result
end

--- The smallest union of tools over one option per fault (an exhaustive
--- search: a contract has at most a handful of faults).
local function getMinimalTools(optionLists)
    local best, bestCost = {}, nil
    local chosen = {}
    local function search(index)
        if index > #optionLists then
            local tools = unionTools(chosen)
            local cost = getToolSetCost(tools)
            if bestCost == nil or cost < bestCost then
                best, bestCost = tools, cost
            end
            return
        end
        for _, option in ipairs(optionLists[index]) do
            chosen[index] = option.tools
            search(index + 1)
        end
        chosen[index] = nil
    end
    search(1)
    return best
end

local function roundPrice(value)
    local step = math.max(tonumber(getConfig().PRICE_ROUNDING) or 10, 1)
    return math.floor((tonumber(value) or 0) / step + 0.5) * step
end

--- Estimate at the reference workshop, fixed at preparation: the hidden
--- faults need an inspection first; order charges (the call-out fee) count.
local function buildQuote(vehicle, record)
    local workshopKey = getReferenceWorkshopKey(record.kind)
    local ctx = ADS_Workshop.resolveContext(AdvancedDamageSystem.WORKSHOP[workshopKey], vehicle)
    local quotes, items, tools, seenTools = {}, {}, {}, {}
    local partsCost, laborHours = 0, 0
    local optionLists = {}
    local serviceLevel = M.FIELD_SERVICES.PLAYER
    -- Tool lists are stored joined: the state codec allows six levels.
    local function addQuote(item, descriptor)
        item.tools = item.tools or ""
        item.minTools = item.minTools or ""
        item.toolOptions = item.toolOptions or {}
        local quote = ADS_Maintenance.quoteProcedure(vehicle, descriptor, ctx)
        quotes[#quotes + 1] = quote
        item.procedure = descriptor.type
        item.partType = descriptor.partType
        item.price = math.max(tonumber(quote.price) or 0, 0)
        item.partsCost = (tonumber(quote.partPrice) or 0) + (tonumber(quote.materialPrice) or 0)
        item.laborHours = tonumber(quote.laborHours) or 0
        partsCost = partsCost + (tonumber(quote.partPrice) or 0) + (tonumber(quote.materialPrice) or 0)
        laborHours = laborHours + (tonumber(quote.laborHours) or 0)
        items[#items + 1] = item
    end
    if #(record.faults or {}) > 0 then
        addQuote({id = "inspection", kind = M.ITEM_KINDS.SERVICE, nameKey = "ads_spec_inspection_visual"},
            {type = ADS_Maintenance.PROCEDURE_TYPES.INSPECTION,
                inspectionLevel = ADS_Maintenance.INSPECTION_LEVELS.BREAKDOWNS})
    end
    for _, fault in ipairs(record.faults or {}) do
        local definition = ADS_Components.getComponentDefinition(fault.componentId)
        local toolOptions = getFaultToolOptions(vehicle, fault, ctx)
        optionLists[#optionLists + 1] = toolOptions
        local storedOptions = {}
        for index, option in ipairs(toolOptions) do
            storedOptions[index] = string.format("%s:%s:%.2f:%.3f", option.operation,
                joinTools(option.tools), option.partsCost, option.laborHours)
        end
        local level = M.getFieldService(vehicle, fault.componentId, (tonumber(fault.progress) or 0) >= 1)
        if level == nil then
            serviceLevel = "workshop"
        elseif level == M.FIELD_SERVICES.MOBILE and serviceLevel == M.FIELD_SERVICES.PLAYER then
            serviceLevel = level
        end
        addQuote({id = fault.id, kind = M.ITEM_KINDS.FAULT, componentId = fault.componentId,
            nameKey = definition ~= nil and definition.name or nil,
            tools = joinTools(copyTools(splitTools(fault.tools))),
            minTools = joinTools(getMinimalTools({toolOptions})),
            toolOptions = storedOptions}, getFaultDescriptor(fault))
        for _, tool in ipairs(splitTools(fault.tools)) do
            if not seenTools[tool] then
                seenTools[tool] = true
                tools[#tools + 1] = tool
            end
        end
    end
    for _, consumable in ipairs(record.consumables or {}) do
        local item = getConsumableItem(consumable.consumableId)
        addQuote({id = consumable.id, kind = M.ITEM_KINDS.CONSUMABLE, consumableId = consumable.consumableId,
            nameKey = item ~= nil and ADS_Consumables.getConsumableNameKey(vehicle,
                consumable.consumableId, item.nameKey) or nil},
            {type = consumable.procedure, targetId = consumable.consumableId})
    end
    table.sort(tools)
    local totals = ADS_Maintenance.calculateOrderTotals(vehicle, ctx, quotes, {})
    local marketPrice = math.max(tonumber(totals.totalPrice) or 0, 0)
    return {
        workshopType = workshopKey,
        price = roundPrice(marketPrice),
        marketPrice = marketPrice,
        partsCost = partsCost,
        laborHours = laborHours,
        tools = joinTools(tools),
        minTools = joinTools(getMinimalTools(optionLists)),
        serviceLevel = serviceLevel,
        fieldService = record.fieldService,
        items = items
    }
end

-- Condition of a fitted filter (1 - clogging, as isConsumableServiced reads
-- it), or nil for a part without clogging (the battery).
local function getFilterCondition(state)
    local clogging = type(state) == "table" and tonumber(state.clogging) or nil
    return clogging ~= nil and 1 - clogging or nil
end

local function captureBaseline(vehicle)
    local baseline = {components = {}, installed = {}, filters = {}}
    for componentId, state in pairs(getVehicleComponents(vehicle)) do
        if type(state) == "table" and tonumber(state.resource) ~= nil then
            baseline.components[componentId] = tonumber(state.resource)
        end
    end
    local battery = ADS_Consumables.getConsumableState(vehicle, "battery")
    if battery ~= nil and ADS_Consumables.isConsumableApplicable(vehicle, "battery") then
        baseline.batteryHealth = tonumber(battery.health) or 1
    end
    for _, consumableId in ipairs(ADS_Consumables.getTransferablePartKeys()) do
        local state = ADS_Consumables.getConsumableState(vehicle, consumableId)
        if state ~= nil and state.installed ~= false
            and ADS_Consumables.isConsumableApplicable(vehicle, consumableId) then
            baseline.installed[consumableId] = true
            baseline.filters[consumableId] = getFilterCondition(state)
        end
    end
    -- The quality tier of every consumable, for getFittedParts.
    baseline.tiers = {}
    for _, item in ipairs(CONSUMABLE_ITEMS) do
        if isContractConsumableApplicable(vehicle, item.id) then
            baseline.tiers[item.id] = ADS_Consumables.getStateTier(ADS_Consumables.getConsumableState(vehicle, item.id))
        end
    end
    return baseline
end

-- ==========================================================
--                        PREPARATION
-- ==========================================================

-- A service's targets as consumable ids, nil without any, or nil,
-- "invalidTargets".
local function normalizeTargets(kind, targets)
    if targets == nil then
        return nil
    end
    if kind ~= M.KINDS.MAINTENANCE or type(targets) ~= "table" or #targets == 0 then
        return nil, "invalidTargets"
    end
    local ids, seen = {}, {}
    for _, target in ipairs(targets) do
        local consumableId = type(target) == "table" and target.consumable or nil
        if getConsumableItem(consumableId) == nil or seen[consumableId] then
            return nil, "invalidTargets"
        end
        seen[consumableId] = true
        ids[#ids + 1] = consumableId
    end
    return ids
end

local function normalizeRequest(request)
    if type(request) ~= "table" then
        return nil, "invalidRequest"
    end
    local kind = request.kind
    if kind ~= M.KINDS.BREAKDOWN and kind ~= M.KINDS.REPAIR and kind ~= M.KINDS.MAINTENANCE then
        return nil, "invalidKind"
    end
    local fieldService = request.fieldService
    if fieldService ~= nil and getFieldServiceKit(fieldService) == nil then
        return nil, "invalidFieldService"
    end
    local seed = request.seed ~= nil and tonumber(request.seed) or math.random(1, 2147483646)
    if seed == nil or seed ~= seed or seed < 1 or seed > 2147483646 then
        return nil, "invalidSeed"
    end
    if request.ref ~= nil and (type(request.ref) ~= "string" or #request.ref > 200) then
        return nil, "invalidRef"
    end
    local operatingHours = request.operatingHours ~= nil and tonumber(request.operatingHours) or nil
    if request.operatingHours ~= nil and (operatingHours == nil or operatingHours < 0) then
        return nil, "invalidOperatingHours"
    end
    local targets, targetsReason = normalizeTargets(kind, request.targets)
    if targetsReason ~= nil then
        return nil, targetsReason
    end
    return {
        kind = kind,
        severity = math.clamp(math.floor(tonumber(request.severity) or 2), 1, 3),
        fieldService = kind == M.KINDS.BREAKDOWN and fieldService or nil,
        maxFaults = math.max(math.floor(tonumber(request.maxFaults) or 3), 1),
        seed = math.floor(seed),
        operatingHours = operatingHours,
        ref = request.ref,
        targets = targets
    }
end

local function getOperatingHoursMs(vehicle)
    return tonumber(vehicle.getOperatingTime ~= nil and vehicle:getOperatingTime() or vehicle.operatingTime) or 0
end

local function setOperatingHoursMs(vehicle, operatingTimeMs)
    if vehicle.spec_AdvancedDamageSystem ~= nil then
        ADS_VehicleState.setTrackedOperatingTime(vehicle, operatingTimeMs, false)
        ADS_VehicleState.raiseDirty(vehicle)
    elseif vehicle.setOperatingTime ~= nil then
        vehicle:setOperatingTime(operatingTimeMs, false)
    elseif operatingTimeMs ~= nil then
        vehicle.operatingTime = math.max(tonumber(operatingTimeMs) or 0, 0)
    end
end

--- Server: prepares a contract vehicle (see the header). Returns true,
--- contractId or false, reason: notServer, invalidVehicle, adsExcluded,
--- alreadyContract, invalidRequest/Kind/FieldService/Seed/Ref/Targets,
--- targetNotApplicable, vehicleBusy, initializationFailed,
--- noApplicableFaults, noApplicableConsumables.
function M.prepareVehicle(vehicle, request)
    if not isServer() or (vehicle ~= nil and vehicle.isServer == false) then
        return false, "notServer"
    end
    if not hasADS(vehicle) or vehicle.uniqueId == nil then
        return false, "invalidVehicle"
    end
    if vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded() then
        return false, "adsExcluded"
    end
    if M.isContractVehicle(vehicle) then
        return false, "alreadyContract"
    end
    local normalized, reason = normalizeRequest(request)
    if normalized == nil then
        return false, reason
    end
    -- Before the history: a target the vehicle hasn't got leaves it untouched.
    for _, consumableId in ipairs(normalized.targets or {}) do
        if not isContractConsumableApplicable(vehicle, consumableId) then
            return false, "targetNotApplicable"
        end
    end

    -- A second stream: the history below consumes the seed itself.
    local random = createRandom((normalized.seed * 48271) % 2147483647 + 1)

    -- The age of the vehicle first (a share of the component lifespan), then
    -- the standard ADS history for those hours, then the contract's work.
    local hours = normalized.operatingHours
    if hours == nil then
        local lifespan = math.max(tonumber(ADS_Config.COMPONENTS.VEHICLE_LIFESPAN) or 100, 0.001)
        hours = lifespan * between(random, getRange(getConfig().OPERATING_HOURS_SHARE, 0.20, 0.60))
    end
    local previousOperatingTime = getOperatingHoursMs(vehicle)
    setOperatingHoursMs(vehicle, hours * 3600000)
    local ok, _, initReason = ADS_UsedVehicles.reinitializeVehicle(vehicle,
        {seed = normalized.seed, allowFailures = false})
    if not ok then
        setOperatingHoursMs(vehicle, previousOperatingTime)
        return false, initReason == "BUSY" and "vehicleBusy" or "initializationFailed"
    end
    if ADS_Warranty ~= nil and ADS_Warranty.removeFactoryCoverage ~= nil then
        ADS_Warranty.removeFactoryCoverage(vehicle)
    end
    -- Another farm's vehicle: no known statuses, findings or inspection date.
    ADS_Maintenance.setBaselineUnknown(vehicle)

    local record = {
        id = string.format("rc%d", normalized.seed),
        operatingHours = hours,
        kind = normalized.kind,
        severity = normalized.severity,
        seed = normalized.seed,
        ref = normalized.ref,
        createdAt = ADS_Workshop.getAbsoluteHours(),
        stage = M.STAGES.INSPECTION
    }
    if normalized.kind == M.KINDS.MAINTENANCE then
        record.consumables = applyMaintenance(vehicle, random, normalized)
        if #record.consumables == 0 then
            return false, "noApplicableConsumables"
        end
    else
        local plan
        if normalized.kind == M.KINDS.BREAKDOWN then
            plan = planBreakdownFaults(vehicle, random, normalized)
        else
            plan = planRepairFaults(vehicle, random, normalized)
        end
        if plan == nil then
            return false, "noApplicableFaults"
        end
        record.fieldService = plan.fieldService
        record.faults = applyFaults(vehicle, plan)
        if #record.faults == 0 then
            return false, "noApplicableFaults"
        end
    end
    if vehicle.updateConditionLevel ~= nil then
        vehicle:updateConditionLevel()
    elseif ADS_Components ~= nil and ADS_Components.updateConditionLevel ~= nil then
        ADS_Components.updateConditionLevel(vehicle)
    end
    record.baseline = captureBaseline(vehicle)
    record.quote = buildQuote(vehicle, record)
    local stored, storeReason = storeContract(vehicle, record)
    if not stored then
        return false, storeReason
    end
    statusSignatures[vehicle.uniqueId] = nil
    return true, record.id
end

--- Stage of the contract: "inspection" until authorize, then "authorized";
--- nil without a contract. A record saved before stages existed counts as
--- authorized.
function M.getStage(vehicle)
    local record = M.getContract(vehicle)
    if record == nil then
        return nil
    end
    return record.stage or M.STAGES.AUTHORIZED
end

--- Server and clients: whether the contract still waits for the customer's
--- approval, so only inspections are allowed.
function M.isWorkLocked(vehicle)
    return M.getStage(vehicle) == M.STAGES.INSPECTION
end

function M.getWorkLockText()
    return g_i18n ~= nil and g_i18n:getText(M.WORK_LOCK_TEXT_KEY) or M.WORK_LOCK_TEXT_KEY
end

--- Server: the customer approved the work; every work is allowed from now.
function M.authorize(vehicle)
    if not isServer() then
        return false, "notServer"
    end
    local record = M.getContract(vehicle)
    if record == nil then
        return false, "noContract"
    end
    if M.getStage(vehicle) == M.STAGES.AUTHORIZED then
        return true
    end
    return ADS_WorkshopState.update(M.STATE_MODULE, vehicle.uniqueId, function(data)
        data.stage = M.STAGES.AUTHORIZED
    end)
end

-- Workshop procedures: only an inspection before the approval.
ADS_Workshop.registerRule("repairContractApproval", {priority = 1, check = function(ctx, vehicle, procedure)
    if procedure ~= nil and procedure.type ~= ADS_Maintenance.PROCEDURE_TYPES.INSPECTION
        and M.isWorkLocked(vehicle) then
        return false, M.WORK_LOCK_REASON
    end
    return true
end})

--- Server: removes the contract of a vehicle (before it leaves the farm).
function M.release(vehicle)
    if not isServer() then
        return false, "notServer"
    end
    if not M.isContractVehicle(vehicle) then
        return false, "noContract"
    end
    statusSignatures[vehicle.uniqueId] = nil
    return storeContract(vehicle, {})
end

-- ==========================================================
--                       QUOTE AND STATUS
-- ==========================================================

function M.getInfo()
    return {
        version = M.API_VERSION,
        kinds = {M.KINDS.BREAKDOWN, M.KINDS.REPAIR, M.KINDS.MAINTENANCE},
        fieldServices = {M.FIELD_SERVICES.PLAYER, M.FIELD_SERVICES.MOBILE},
        -- prepareVehicle takes a service's targets.
        targets = true,
        implements = true
    }
end

--- The estimate fixed at preparation (a copy), or nil, reason.
function M.getQuote(vehicle)
    local record = M.getContract(vehicle)
    if record == nil then
        return nil, "noContract"
    end
    local quote = ADS_Utils.deepCopy(record.quote or {})
    quote.contractId = record.id
    quote.kind = record.kind
    quote.ref = record.ref
    quote.operatingHours = record.operatingHours
    quote.toolList = splitTools(quote.tools)
    quote.minTools = splitTools(quote.minTools)
    for _, item in ipairs(quote.items or {}) do
        item.tools = splitTools(item.tools)
        item.minTools = splitTools(item.minTools)
        for index, option in ipairs(item.toolOptions or {}) do
            local operation, tools, partsCost, laborHours =
                string.match(tostring(option), "^([^:]*):([^:]*):?([^:]*):?([^:]*)$")
            item.toolOptions[index] = {operation = operation, tools = splitTools(tools),
                partsCost = tonumber(partsCost) or 0, laborHours = tonumber(laborHours) or 0}
        end
    end
    return quote
end

--- Server and clients: whether the vehicle lost something since it was
--- accepted. Returns tampered, findings {{kind, id, accepted, current}}.
function M.checkTampering(vehicle)
    local record = M.getContract(vehicle)
    if record == nil or not hasADS(vehicle) then
        return false, {}
    end
    local baseline = record.baseline or {}
    local tolerance = tonumber(getConfig().TAMPER_TOLERANCE) or 0.05
    local findings = {}
    local components = getVehicleComponents(vehicle)
    local componentIds = {}
    for componentId in pairs(baseline.components or {}) do
        componentIds[#componentIds + 1] = componentId
    end
    table.sort(componentIds)
    for _, componentId in ipairs(componentIds) do
        local accepted = tonumber(baseline.components[componentId]) or 0
        local state = components[componentId]
        local current = type(state) == "table" and tonumber(state.resource) or 0
        if current < accepted - tolerance then
            findings[#findings + 1] = {kind = "component", id = componentId, accepted = accepted, current = current}
        end
    end
    if baseline.batteryHealth ~= nil then
        local battery = ADS_Consumables.getConsumableState(vehicle, "battery")
        local current = battery ~= nil and tonumber(battery.health) or 0
        if current < baseline.batteryHealth - tolerance then
            findings[#findings + 1] = {kind = "battery", id = "battery",
                accepted = baseline.batteryHealth, current = current}
        end
    end
    local installedIds = {}
    for consumableId in pairs(baseline.installed or {}) do
        installedIds[#installedIds + 1] = consumableId
    end
    table.sort(installedIds)
    local filterTolerance = tonumber(getConfig().FILTER_TAMPER_TOLERANCE) or 0.15
    local filters = baseline.filters or {}
    for _, consumableId in ipairs(installedIds) do
        local state = ADS_Consumables.getConsumableState(vehicle, consumableId)
        if state == nil or state.installed == false then
            findings[#findings + 1] = {kind = "dismantled", id = consumableId}
        else
            -- A clean filter swapped for a clogged one: still fitted, but worse.
            local accepted = tonumber(filters[consumableId])
            local current = getFilterCondition(state)
            if accepted ~= nil and current ~= nil and current < accepted - filterTolerance then
                findings[#findings + 1] = {kind = "filter", id = consumableId,
                    accepted = accepted, current = current}
            end
        end
    end
    return #findings > 0, findings
end

-- ==========================================================
--                       FITTED PARTS
-- ==========================================================

--- Server, from ADS_Components.replaceComponent: a part was fitted to a
--- component. partType is the part tier key (OEM, USED, AFTERMARKET,
--- PREMIUM); used is true for a used part or one taken out of a vehicle. The
--- last part fitted to a component is kept.
function M.onComponentFitted(vehicle, componentId, partType, used)
    if not isServer() or not M.isContractVehicle(vehicle) then
        return
    end
    ADS_WorkshopState.update(M.STATE_MODULE, vehicle.uniqueId, function(data)
        data.fitted = data.fitted or {}
        data.fitted[componentId] = {partType = tostring(partType), used = used == true}
    end)
end

--- Server and clients: what was fitted to the vehicle since the contract was
--- prepared, for the other mod to judge the work by. A list (components by
--- id, then consumables), or nil, "noContract":
---   {kind = "component", id = componentId, nameKey, partType, used}
---       a part fitted to a component (the last one, if several): partType
---       is the tier key (OEM, USED, AFTERMARKET, PREMIUM), used is true for
---       a used part or one taken out of a vehicle, whatever its tier.
---   {kind = "consumable", id = consumableId, nameKey, tier, acceptedTier}
---       a consumable whose quality tier (LIZARD, ORIGINAL, PREMIUM) is not
---       the one it arrived with (ADS_Consumables.getTierIndex ranks them).
--- Nothing hidden is given away: no condition values and no defects. A
--- contract prepared before this was recorded lists only what it holds.
function M.getFittedParts(vehicle)
    local record = M.getContract(vehicle)
    if record == nil then
        return nil, "noContract"
    end
    local parts = {}
    local componentIds = {}
    for componentId in pairs(record.fitted or {}) do
        componentIds[#componentIds + 1] = componentId
    end
    table.sort(componentIds)
    for _, componentId in ipairs(componentIds) do
        local fitted = record.fitted[componentId]
        local definition = ADS_Components.getComponentDefinition(componentId)
        parts[#parts + 1] = {kind = "component", id = componentId,
            nameKey = definition ~= nil and definition.name or nil,
            partType = fitted.partType, used = fitted.used == true}
    end
    local tiers = record.baseline ~= nil and record.baseline.tiers or {}
    for _, item in ipairs(CONSUMABLE_ITEMS) do
        local acceptedTier = tiers[item.id]
        local state = acceptedTier ~= nil and ADS_Consumables.getConsumableState(vehicle, item.id) or nil
        local tier = state ~= nil and ADS_Consumables.getStateTier(state) or nil
        if acceptedTier ~= nil and tier ~= nil and tier ~= acceptedTier then
            parts[#parts + 1] = {kind = "consumable", id = item.id,
                nameKey = ADS_Consumables.getConsumableNameKey(vehicle, item.id, item.nameKey),
                tier = tier, acceptedTier = acceptedTier}
        end
    end
    return parts
end

--- Status of the contract: open, done (every item done), tampered (a good
--- part is missing; wins over done) or invalid (no ADS vehicle). nil,
--- "noContract" without a contract. A fault is done once its breakdown is
--- gone and its component has a part installed.
function M.getStatus(vehicle)
    local record = M.getContract(vehicle)
    if record == nil then
        return nil, "noContract"
    end
    local status = {contractId = record.id, kind = record.kind, ref = record.ref, items = {}}
    if not hasADS(vehicle) or (vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded()) then
        status.state = M.STATES.INVALID
        return status
    end
    local allDone = true
    for _, fault in ipairs(record.faults or {}) do
        local done = vehicle.hasBreakdown == nil or not vehicle:hasBreakdown(fault.breakdownId)
        -- Dismantling a component takes its breakdowns away with the removed
        -- part, so the fault is fixed only once a part is installed again.
        local component = fault.componentId ~= nil
            and ADS_Components.getComponentState(vehicle, fault.componentId) or nil
        if component ~= nil and component.installed == false then
            done = false
        end
        status.items[#status.items + 1] = {id = fault.id, kind = M.ITEM_KINDS.FAULT, done = done}
        allDone = allDone and done
    end
    for _, consumable in ipairs(record.consumables or {}) do
        local done = M.isConsumableServiced(vehicle, consumable.consumableId)
        status.items[#status.items + 1] = {id = consumable.id, kind = M.ITEM_KINDS.CONSUMABLE, done = done}
        allDone = allDone and done
    end
    status.stage = M.getStage(vehicle)
    status.operational = M.isOperational(vehicle)
    status.tampered = M.checkTampering(vehicle)
    if status.tampered then
        status.state = M.STATES.TAMPERED
    elseif allDone then
        status.state = M.STATES.DONE
    else
        status.state = M.STATES.OPEN
    end
    return status
end

-- ==========================================================
--                        FARM TOOLS
-- ==========================================================

-- The quote judges a job by the fixed kits; these functions tell what one
-- farm can do itself. Tools do not travel between places: a job needs every
-- tool of one of its options at one place. A dealer or a hired mobile
-- workshop (subcontracting) can always do the work and is not listed.

M.FARM_PLACES = {
    PLAYER = "player",            -- the player with an ADS tool box the farm owns
    OWN_MOBILE = "ownMobile",     -- an own mobile workshop (site, toolbox kit, service trailer)
    OWN_WORKSHOP = "ownWorkshop"  -- the own workshop building with its bought equipment
}

local function getKitToolList(typeKey, extra)
    local definition = ADS_Workshop.getType(typeKey)
    local tools, seen = {}, {}
    local function add(tool)
        if tool ~= nil and tool ~= ADS_Workshop.TOOLS.HAND and not seen[tool] then
            seen[tool] = true
            tools[#tools + 1] = tool
        end
    end
    for _, tool in ipairs(ADS_Workshop.getKitTools(definition ~= nil and definition.kit or nil)) do
        add(tool)
    end
    for tool in pairs(extra or {}) do
        add(tool)
    end
    table.sort(tools)
    return tools
end

local function farmOwnsToolBox(farmId)
    if ADS_PlayerWorkshop == nil or ADS_PlayerWorkshop.isToolBox == nil or g_currentMission == nil then
        return false
    end
    local lists = {g_currentMission.vehicles}
    local vehicleSystem = g_currentMission.vehicleSystem
    if vehicleSystem ~= nil then
        lists[#lists + 1] = vehicleSystem.vehicles
    end
    for _, list in ipairs(lists) do
        for _, object in pairs(list or {}) do
            if type(object) == "table" and object.getOwnerFarmId ~= nil
                and object:getOwnerFarmId() == farmId and ADS_PlayerWorkshop.isToolBox(object) then
                return true
            end
        end
    end
    return false
end

local function getFarmSiteTypes(farmId)
    local types = {}
    for _, site in ipairs(ADS_Workshop.getSites()) do
        local point = site.point
        if point.isEnabled ~= false and ADS_Workshop.isSiteAccessibleToFarm(site.owner, farmId) then
            local siteType = ADS_Workshop.getSiteType(site.owner, point)
            if siteType ~= nil then
                types[siteType] = true
            end
        end
    end
    return types
end

--- What a farm can do itself: {farmId, places = {{id, tools}}, tools}. A
--- place is listed only when the farm has it; tools leave the hand tools out
--- and are sorted; tools is the union of all places.
function M.getFarmTools(farmId)
    farmId = tonumber(farmId)
    local result = {farmId = farmId, places = {}, tools = {}}
    if farmId == nil or farmId <= 0 then
        return result
    end
    local W = AdvancedDamageSystem.WORKSHOP
    local siteTypes = getFarmSiteTypes(farmId)
    if farmOwnsToolBox(farmId) then
        result.places[#result.places + 1] = {id = M.FARM_PLACES.PLAYER, tools = getKitToolList("PLAYER")}
    end
    if siteTypes[W.OWN_MOBILE] then
        result.places[#result.places + 1] = {id = M.FARM_PLACES.OWN_MOBILE, tools = getKitToolList("OWN_MOBILE")}
    end
    if siteTypes[W.OWN] then
        local record = ADS_OwnWorkshop ~= nil and ADS_OwnWorkshop.getRecord(farmId) or nil
        local equipment = record ~= nil and ADS_OwnWorkshop.getEquipmentTools(record) or {}
        result.places[#result.places + 1] = {id = M.FARM_PLACES.OWN_WORKSHOP, tools = getKitToolList("OWN", equipment)}
    end
    local all = {}
    for _, place in ipairs(result.places) do
        all[#all + 1] = place.tools
    end
    result.tools = unionTools(all)
    return result
end

local function containsTools(have, need)
    local set = {}
    for _, tool in ipairs(have) do
        set[tool] = true
    end
    for _, tool in ipairs(need) do
        if not set[tool] then
            return false
        end
    end
    return true
end

local function getMissingTools(have, need)
    local set, missing = {}, {}
    for _, tool in ipairs(have) do
        set[tool] = true
    end
    for _, tool in ipairs(need) do
        if not set[tool] then
            missing[#missing + 1] = tool
        end
    end
    return missing
end

--- Tools an option still needs at the farm's best place for it (the place
--- that misses the fewest); every tool when the farm has no place.
local function getOptionMissingTools(places, tools)
    local best = nil
    for _, place in ipairs(places) do
        local missing = getMissingTools(place.tools, tools)
        if best == nil or #missing < #best then
            best = missing
        end
    end
    return best or copyTools(tools)
end

--- Whether a farm can do the contract itself (default farm: the owner of the
--- vehicle), option by option, and what its cheapest plan costs.
--- Returns nil, reason without a contract, otherwise:
---   {canDo, farmId, missing,
---    items = {{id, kind, canDo, place, operation,      -- the first doable option
---              subcontractPrice,                       -- the reference workshop's price
---              options = {{operation, tools, canDo, place, missing,
---                          partsCost, laborHours}}}},
---    plan = {canDo, partsCost, laborHours, subcontractCost,
---            items = {{id, operation, place, partsCost, laborHours,
---                      subcontract, subcontractPrice}}}}
--- A fault option is doable when all its tools are at one place; missing is
--- what it still needs at the farm's best place for it. The plan takes, per
--- fault, the doable option with the lowest parts cost (then labor); a fault
--- the farm cannot do is subcontracted at the reference workshop's price.
--- Inspection and consumables need hand tools only: their parts cost is the
--- material. missing is the smallest tool set to buy for the faults the farm
--- cannot do (against all the farm's tools together).
function M.checkFarmTools(vehicle, farmId)
    local quote, reason = M.getQuote(vehicle)
    if quote == nil then
        return nil, reason
    end
    if farmId == nil and vehicle.getOwnerFarmId ~= nil then
        farmId = vehicle:getOwnerFarmId()
    end
    local farmTools = M.getFarmTools(farmId)
    local result = {canDo = true, farmId = farmTools.farmId, missing = {}, items = {},
        plan = {canDo = true, partsCost = 0, laborHours = 0, subcontractCost = 0, items = {}}}
    local plan = result.plan
    local lacking = {}
    for _, item in ipairs(quote.items or {}) do
        local isFault = item.kind == M.ITEM_KINDS.FAULT
        local entry = {id = item.id, kind = item.kind, canDo = not isFault,
            subcontractPrice = item.price, options = {}}
        local planItem = {id = item.id, operation = nil, place = nil,
            partsCost = tonumber(item.partsCost) or 0, laborHours = tonumber(item.laborHours) or 0,
            subcontract = false, subcontractPrice = item.price}
        if isFault then
            local best = nil
            for _, option in ipairs(item.toolOptions or {}) do
                local judged = {operation = option.operation, tools = option.tools, canDo = false,
                    partsCost = option.partsCost, laborHours = option.laborHours}
                for _, place in ipairs(farmTools.places) do
                    if not judged.canDo and containsTools(place.tools, option.tools) then
                        judged.canDo, judged.place = true, place.id
                    end
                end
                judged.missing = judged.canDo and {} or getOptionMissingTools(farmTools.places, option.tools)
                entry.options[#entry.options + 1] = judged
                if judged.canDo and not entry.canDo then
                    entry.canDo, entry.place, entry.operation = true, judged.place, judged.operation
                end
                if judged.canDo and (best == nil or judged.partsCost < best.partsCost
                    or (judged.partsCost == best.partsCost and judged.laborHours < best.laborHours)) then
                    best = judged
                end
            end
            if best ~= nil then
                planItem.operation, planItem.place = best.operation, best.place
                planItem.partsCost, planItem.laborHours = best.partsCost, best.laborHours
            else
                planItem.subcontract = true
                planItem.partsCost, planItem.laborHours = 0, 0
                plan.subcontractCost = plan.subcontractCost + (tonumber(item.price) or 0)
                plan.canDo = false
                local options = {}
                for _, option in ipairs(item.toolOptions or {}) do
                    options[#options + 1] = {tools = getMissingTools(farmTools.tools, option.tools)}
                end
                lacking[#lacking + 1] = options
                result.canDo = false
            end
        end
        plan.partsCost = plan.partsCost + planItem.partsCost
        plan.laborHours = plan.laborHours + planItem.laborHours
        plan.items[#plan.items + 1] = planItem
        result.items[#result.items + 1] = entry
    end
    if #lacking > 0 then
        result.missing = getMinimalTools(lacking)
    end
    return result
end

-- ==========================================================
--                         LISTENERS
-- ==========================================================

--- Server: fn(vehicle, status, contract) runs when the status of a contract
--- vehicle changes (state, an item or operational).
function M.registerListener(id, fn)
    if id == nil or type(fn) ~= "function" then
        return false, "invalidListener"
    end
    if listeners[id] == nil then
        listenerOrder[#listenerOrder + 1] = id
    end
    listeners[id] = fn
    return true
end

function M.unregisterListener(id)
    if listeners[id] == nil then
        return false
    end
    listeners[id] = nil
    for index, listenerId in ipairs(listenerOrder) do
        if listenerId == id then
            table.remove(listenerOrder, index)
            break
        end
    end
    return true
end

local function getStatusSignature(status)
    local parts = {status.state, status.operational and "1" or "0"}
    for _, item in ipairs(status.items or {}) do
        parts[#parts + 1] = tostring(item.id) .. (item.done and "+" or "-")
    end
    return table.concat(parts, "|")
end

--- One server pass over the contract vehicles; exposed for the console and
--- tests. Listener errors are logged and do not stop the pass.
function M.processServer()
    if not isServer() or ADS_Main == nil or ADS_Main.vehicles == nil then
        return
    end
    for key, vehicle in pairs(ADS_Main.vehicles) do
        local record = M.getContract(vehicle)
        if record == nil then
            statusSignatures[key] = nil
        else
            local status = M.getStatus(vehicle)
            local signature = getStatusSignature(status)
            local previous = statusSignatures[key]
            statusSignatures[key] = signature
            if previous ~= nil and previous ~= signature then
                for _, id in ipairs(listenerOrder) do
                    local ok, err = pcall(listeners[id], vehicle, status, record)
                    if not ok then
                        Logging.error("ADS_RepairContracts: listener '%s' failed: %s", tostring(id), tostring(err))
                    end
                end
            end
        end
    end
end

local scanner = {elapsed = 1500}

function scanner:loadMap()
    self.elapsed = 1500
    statusSignatures = {}
end

function scanner:deleteMap()
    self.elapsed = 0
    statusSignatures = {}
end

function scanner:update(dt)
    self.elapsed = self.elapsed + (tonumber(dt) or 0)
    if self.elapsed < (tonumber(getConfig().SCAN_INTERVAL) or 2000) then
        return
    end
    self.elapsed = 0
    if #listenerOrder > 0 then
        M.processServer()
    end
end

addModEventListener(scanner)

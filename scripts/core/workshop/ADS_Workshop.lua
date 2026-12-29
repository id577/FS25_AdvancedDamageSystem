ADS_Workshop = ADS_Workshop or {}

local M = ADS_Workshop

-- ==========================================================
--                       WORKSHOP API
-- ==========================================================
--
-- Single source of truth for the workshop types (dealer, mobile, own, own
-- mobile) and everything that differs between them: pricing, timing,
-- equipment, feature availability and access rules. The API follows the
-- same idea as ADS_VehiclePerformance.ConditionRegistry: plain data
-- definitions plus modifiers that are aggregated into resolved parameters.
-- Cranes on registered mobile stations use their current deployment and area.
-- Delays run on elapsed game hours. Calendar hours are for dates and
-- converting deadlines saved before the two clocks were separated.
--
-- Workshop types are registered from ADS_Config MAINTENANCE.WORKSHOP.TYPES
-- at load, so the built-in values live with the rest of the balance data.
-- Other mods can extend the set without touching this module:
--
--     ADS_Workshop.registerType("partner", {
--         id = "ads_spec_workshop_partner",
--         order = 4,
--         titleKey = "ads_spec_workshop_partner",
--         icon = "workshop_type_dealer.dds",
--         color = {0.4, 0.5, 0.9, 1},
--         schedule = {alwaysAvailableSetting = "PARTNER_ALWAYS_AVAILABLE"},
--         equipmentLevel = 2,
--         features = {vehicleCleaning = true},
--         pricing = {priceMultiplier = 0.9, laborRatePerHour = 100},
--         timing = {durationMultiplier = 1.0},
--         quality = {repairRemainingStress = 0, installDefectMultiplier = 1.0},
--         maintainabilityLimits = {},
--         serviceLimits = {
--             driveline = {replace = 1.1, topUp = false}
--         }
--     })
--
-- Runtime changes (an upgraded own workshop, a night surcharge, a season
-- modifier) are contributed by modifier providers. Providers must be pure
-- functions of synchronized state only, so a client and the server resolve
-- the same quotes. Provider and adjuster contract: they may depend only on
-- ADS_WorkshopState, synchronized vehicle data and the game time down to the
-- hour. Anything that changes more often (a minute clock, a market price)
-- must call ADS_Workshop.invalidateContexts() explicitly when it changes, so
-- the cached contexts and the open windows rebuild.
--
--     ADS_Workshop.registerModifierProvider("ownWorkshopUpgrades", function(ctx)
--         return {
--             {id = "ownWorkshopStaff", source = "ownWorkshop", priority = 10, effects = {
--                 {param = "laborRatePerHour", op = "mul", value = 0.9},
--                 {param = "durationMultiplier", op = "mul", value = 0.9},
--                 {feature = "quickFix", op = "enable"}
--             }}
--         }
--     end)
--
-- Access to a single procedure is decided by rules. A rule only sees the
-- resolved context, the vehicle, the procedure, its requirements and the
-- optional quote options (transient input such as a nearby parts snapshot).
-- Requirements come from ADS_Maintenance.registerProcedureType:
--
--     ADS_Workshop.registerRule("partnerTrucks", {priority = 50, check = function(ctx, vehicle, procedure, requirements)
--         if requirements.category == ADS_Workshop.WORK_CATEGORIES.COMPONENT_REPLACEMENT
--             and not canServe(ctx, vehicle) then
--             return false, "workshopMaintainabilityTooLow",
--                 {"$l10n_ads_spec_state_high"}
--         end
--         return true
--     end})
--
-- Price corrections that are not part of the base formula (a warranty
-- discount, a night urgency surcharge) come from quote adjusters. Their
-- lines are added to the quote price after the category rounding:
--
--     ADS_Workshop.registerQuoteAdjuster("warranty", {priority = 10, adjust = function(ctx, vehicle, procedure, quote, options)
--         return {{id = "warranty", labelKey = "ads_ws_warranty_discount",
--             kind = "discount", amount = -quote.price}}
--     end})
--
-- Whole-order charges and selectable options use their own ordered registries:
--
--     ADS_Workshop.registerOrderCharge("callOut", {priority = 10,
--         refundable = false, getLines = function(ctx, vehicle, order)
--             return {{id = "callOut", labelKey = "ads_ws_call_out",
--                 kind = "surcharge", amount = 75}}
--         end})
--
--     ADS_Workshop.registerOrderOption("express", {priority = 10,
--         labelKey = "ads_ws_express", descriptionKey = "ads_ws_express_desc",
--         isAvailable = function(ctx, vehicle) return true end})
--
-- Procedure types (inspection, component work, consumables, ...) live in
-- ADS_Maintenance.registerProcedureType. A new procedure type and its
-- position in the workshop window need no changes to the core modules:
--
--     ADS_Maintenance.registerProcedureType("quickFix", {
--         priority = 25,
--         getCategory = function(procedure) return ADS_Workshop.WORK_CATEGORIES.ADDITIONAL_WORK end,
--         validate = function(vehicle, procedure, ctx) return true end,
--         getRequirements = function(vehicle, procedure)
--             return {category = ADS_Workshop.WORK_CATEGORIES.ADDITIONAL_WORK, features = {"quickFix"}}
--         end,
--         quote = function(vehicle, procedure, ctx) return {...} end,
--         apply = function(vehicle, workOrder, procedure) return true end,
--         getLogServiceType = function(procedure) return AdvancedDamageSystem.STATUS.MAINTENANCE end
--     })
--
--     ADS_WorkshopDialog.registerOrderItemProvider("quickFix", {
--         priority = 100,
--         sectionId = nil,  -- an additional works section id, nil for the common one
--         getItems = function(dialog, vehicle, ctx)
--             return {
--                 {type = "quickFix", targetId = "engine", name = "Quick fix",
--                     icon = "workshop_additional_works.dds"}
--             }
--         end
--     })
--
-- Lifecycle events are emitted by ADS_Maintenance on the server:
--
--     ADS_Workshop.addListener(ADS_Workshop.EVENTS.WORK_ORDER_FINISHED, function(ctx, vehicle, workOrder, status)
--         ...
--     end)
--
-- Mission state (building types, upgrades, warranty contracts, dealer queues) lives
-- in ADS_WorkshopState; its header documents a state module with a player
-- action and a modifier provider reading it. Contexts are cached per type
-- and vehicle behind ADS_Workshop.getRevision() and must never be mutated;
-- ADS_WorkshopState raises the revision on every state change.
-- Registered modifier providers, access rules, quote adjusters and progress
-- rules can be removed with matching unregister functions. A successful
-- registration or removal invalidates contexts and quote epochs.
--
-- The time events arrive on the server and carry {dayTime, hour, day,
-- period}; a daily cost cycle bills the farm account through the single
-- money entry:
--
--     ADS_Workshop.addListener(ADS_Workshop.EVENTS.DAY_CHANGED, function(timeInfo)
--         ADS_Workshop.changeFarmBalance(farmId, -getWages(farmId))
--     end)
--
-- Progress rules and quote adjusters read the mission state through the
-- context, so a dealer queue can gate the work and a warranty discount adds
-- a price line that reaches the bill and the service log:
--
--     ADS_Workshop.registerProgressRule("dealerQueue", {priority = 20, check = function(ctx, vehicle, workOrder, options)
--         if not isNextInQueue(ctx.getState("dealerQueue"), vehicle) then
--             return false, "workshopQueueFull", {
--                 labelKey = "ads_ws_hold_dealer_queue",
--                 untilHours = getNextSlotHours(ctx)
--             }
--         end
--         return true
--     end})
--
--     ADS_Workshop.registerQuoteAdjuster("warranty", {priority = 10, adjust = function(ctx, vehicle, procedure, quote)
--         return {{id = "warranty", labelKey = "ads_ws_warranty_discount",
--             kind = "discount", amount = -quote.price}}
--     end})
--
-- The lower left plate of the workshop window lists what makes the current
-- workshop different right now. A badge returns nil to stay hidden:
--
--     ADS_Workshop.registerBadge("dealerQueue", {priority = 10, getBadge = function(ctx, vehicle)
--         if ctx.typeKey ~= "DEALER" then
--             return nil
--         end
--         return {textKey = "ads_ws_badge_queue", args = {"$l10n_ads_ws_queue_long", 8},
--             tone = ADS_Workshop.BADGE_TONES.WARNING}
--     end})
--
-- Supported modifier effect operations:
--   mul  - multiply the current value
--   add  - add to the current value
--   set  - replace the value (repeated set effects resolve through the
--          registered "combine" function, default: the last one wins)
--   min  - raise the value to at least the given floor
--   max  - cap the value at the given ceiling
-- Feature effects use {feature = "...", op = "enable" | "disable"}.
-- A parameter can be addressed as "name" (all categories) or
-- "name:CATEGORY"; reading "name:CATEGORY" falls back to "name" and then
-- to the registered default.
-- Service limits use the exact dynamic parameter name
-- "serviceLimit:<class>:<operation>"; a modifier set effect can replace its
-- numeric threshold or set it to false.

AdvancedDamageSystem.WORKSHOP = {
    DEALER = "ads_spec_workshop_dealer",
    MOBILE = "ads_spec_workshop_mobile",
    OWN = "ads_spec_workshop_own",
    OWN_MOBILE = "ads_spec_workshop_own_mobile",
    PLAYER = "ads_spec_workshop_player",
    [1] = "ads_spec_workshop_dealer",
    [2] = "ads_spec_workshop_mobile",
    [3] = "ads_spec_workshop_own"
}

-- ==========================================================
--                        CONSTANTS
-- ==========================================================

--- Trades of the work: the kind of specialist a procedure needs. Every
--- procedure type handler names one in its requirements (trade); workshop
--- rules can gate work by it.
M.TRADES = {
    MECHANICAL = "mechanical",
    ELECTRICAL = "electrical",
    DIAGNOSTICS = "diagnostics",
    BODY = "body"
}

--- Tools a component work can need (F1). A workshop type has a kit of them,
--- seeded as the parameter "tool:<id>" = true; modifiers (bought equipment)
--- set more of them, kit resolvers add the tools of a place for a vehicle.
M.TOOLS = {
    HAND = "hand",
    JACK = "jack",
    LIFT = "lift",
    LIGHT_CRANE = "lightCrane",
    HEAVY_CRANE = "heavyCrane",
    SCANNER = "scanner",
    BENCH = "bench",
    MACHINING = "machining",
    WELDING = "welding"
}

--- Work categories used by pricing/timing parameters and access rules. The
--- category of a procedure is decided by its type handler.
M.WORK_CATEGORIES = {
    INSPECTION = "inspection",
    COMPONENT_REPAIR = "componentRepair",
    COMPONENT_REPLACEMENT = "componentReplacement",
    FLUID = "fluid",
    CONSUMABLE = "consumable",
    LUBRICATION = "lubrication",
    ADDITIONAL_WORK = "additionalWork"
}

--- Work order and time events are emitted on the server. Time events receive
--- the current timeInfo table {dayTime, hour, day, period}. Service partner
--- changes fire on either side when the farm record changes.
M.EVENTS = {
    WORK_ORDER_STARTED = "workOrderStarted",
    PROCEDURE_COMPLETED = "procedureCompleted",
    WORK_ORDER_FINISHED = "workOrderFinished",
    HOUR_CHANGED = "hourChanged",
    DAY_CHANGED = "dayChanged",
    PERIOD_CHANGED = "periodChanged",
    SERVICE_PARTNERS_CHANGED = "servicePartnersChanged"
}

-- ==========================================================
--                          HELPERS
-- ==========================================================

local typesByKey = {}
local typesById = {}
local parameters = {}
local modifierProviders = {}
local ruleDefinitions = {}
local ruleOrder = {}
local quoteAdjusterDefinitions = {}
local quoteAdjusterOrder = {}
local orderChargeDefinitions = {}
local orderChargeOrder = {}
local orderOptionDefinitions = {}
local orderOptionOrder = {}
local listeners = {}

local function getWorkshopConfig()
    return ADS_Config ~= nil and ADS_Config.MAINTENANCE ~= nil
        and ADS_Config.MAINTENANCE.WORKSHOP or nil
end

local function sortedEntries(definitions, order)
    local entries = {}
    for index, id in ipairs(order) do
        entries[index] = definitions[id]
    end
    return entries
end

local function insertByPriority(definitions, order, id, definition)
    definitions[id] = definition
    local position = #order + 1
    for index, existingId in ipairs(order) do
        local existing = definitions[existingId]
        if (definition.priority or 0) < (existing.priority or 0)
            or ((definition.priority or 0) == (existing.priority or 0)
                and tostring(id) < tostring(existingId)) then
            position = index
            break
        end
    end
    table.insert(order, position, id)
end

local function removeOrderedEntry(definitions, order, id)
    if definitions[id] == nil then
        return false
    end
    definitions[id] = nil
    for index, registeredId in ipairs(order) do
        if registeredId == id then
            table.remove(order, index)
            break
        end
    end
    return true
end

-- ==========================================================
--                     TYPE REGISTRY
-- ==========================================================

--- Registers a workshop type under a registry key ("DEALER", "MOBILE", ...).
--- The definition fields are all optional except "id"; missing fields take
--- neutral defaults here so the rest of the API never needs nil checks.
function M.registerType(key, definition)
    definition = type(definition) == "table" and definition or {}
    if definition.id == nil then
        return nil, "missingWorkshopTypeId"
    end
    local normalized = {
        key = key,
        id = definition.id,
        order = tonumber(definition.order) or 0,
        titleKey = definition.titleKey or definition.id,
        icon = definition.icon,
        color = definition.color,
        schedule = {
            alwaysAvailableSetting = definition.schedule ~= nil
                and definition.schedule.alwaysAvailableSetting or nil,
            openHour = definition.schedule ~= nil
                and definition.schedule.openHour or nil,
            closeHour = definition.schedule ~= nil
                and definition.schedule.closeHour or nil
        },
        equipmentLevel = tonumber(definition.equipmentLevel) or 0,
        -- Tool kit: a list of ADS_Workshop.TOOLS ids, or "all".
        kit = definition.kit,
        -- false: work orders of this type are not accepted yet (the window
        -- only shows the quotes; see M.isSubmittable).
        submittable = definition.submittable ~= false,
        -- Consumable targets the type services (a set; nil = all), whether
        -- it offers the service packages and whether the customer picks the
        -- part quality (false: the quality of the part at hand is shown).
        consumables = nil,
        servicePackages = definition.servicePackages ~= false,
        qualityChoice = definition.qualityChoice ~= false,
        qualitySource = definition.qualitySource,
        features = {},
        pricing = type(definition.pricing) == "table" and definition.pricing or {},
        timing = type(definition.timing) == "table" and definition.timing or {},
        quality = type(definition.quality) == "table" and definition.quality or {},
        maintainabilityLimits = type(definition.maintainabilityLimits) == "table"
            and definition.maintainabilityLimits or {},
        serviceLimits = type(definition.serviceLimits) == "table"
            and definition.serviceLimits or {}
    }
    for feature, enabled in pairs(definition.features or {}) do
        if enabled then
            normalized.features[feature] = true
        end
    end
    if type(definition.consumables) == "table" then
        normalized.consumables = {}
        for _, targetId in ipairs(definition.consumables) do
            normalized.consumables[targetId] = true
        end
    end
    typesByKey[key] = normalized
    typesById[normalized.id] = normalized
    return normalized
end

--- Resolves a workshop definition from a registry key ("DEALER") or a
--- workshop type id (the value stored in saves and network events).
-- Former type ids still found in saves and from older clients. The
-- inspection call-out was a separate copy of the mobile workshop until it
-- merged into MOBILE (23.10.2026).
local LEGACY_TYPE_IDS = {
    ads_spec_workshop_mobile_call_out = "ads_spec_workshop_mobile"
}

function M.getType(typeOrKey)
    if typeOrKey == nil then
        return nil
    end
    return typesByKey[typeOrKey] or typesById[typeOrKey]
        or typesById[LEGACY_TYPE_IDS[typeOrKey] or ""]
end

--- Registry key of a workshop type id; the replacement for the former
--- ADS_Utils.getNameByValue(AdvancedDamageSystem.WORKSHOP, ...) scans.
function M.getTypeKey(workshopType)
    local definition = M.getType(workshopType)
    return definition ~= nil and definition.key or nil
end

local function getTypeDefinition(typeOrCtx)
    if type(typeOrCtx) == "table" then
        return typeOrCtx.definition
    end
    return M.getType(typeOrCtx)
end

--- Whether a type services a consumable target (a fluid, filter, battery or
--- lubrication point); types without a consumables list service all.
function M.isConsumableOffered(typeOrCtx, targetId)
    local definition = getTypeDefinition(typeOrCtx)
    return definition == nil or definition.consumables == nil
        or definition.consumables[targetId] == true
end

--- Whether a type offers the service packages of the workshop window.
function M.offersServicePackages(typeOrCtx)
    local definition = getTypeDefinition(typeOrCtx)
    return definition == nil or definition.servicePackages ~= false
end

--- Whether the customer picks the part quality at this type.
function M.allowsQualityChoice(typeOrCtx)
    local definition = getTypeDefinition(typeOrCtx)
    return definition == nil or definition.qualityChoice ~= false
end

--- Where procedure quality choices come from (nil: the workshop catalog).
function M.getQualitySource(typeOrCtx)
    local definition = getTypeDefinition(typeOrCtx)
    return definition ~= nil and definition.qualitySource or nil
end

--- Whether work orders of a type are accepted (a type may be shown before
--- its work can start, as the self-service type is during its build-up).
function M.isSubmittable(typeOrKey)
    local definition = M.getType(typeOrKey)
    return definition == nil or definition.submittable ~= false
end

function M.isValidType(workshopType)
    return M.getType(workshopType) ~= nil
end

--- Canonical workshop type id for a registry key or a type id; nil for
--- unknown values. Everything that stores a workshop type writes this id, so
--- a key like "DEALER" can never leak into a work order or a save.
function M.normalizeType(value)
    local definition = M.getType(value)
    return definition ~= nil and definition.id or nil
end

--- All registered workshop types ordered by their "order" field.
function M.getTypes()
    local result = {}
    for _, definition in pairs(typesByKey) do
        result[#result + 1] = definition
    end
    table.sort(result, function(first, second)
        return first.order == second.order and first.key < second.key
            or first.order < second.order
    end)
    return result
end

-- ==========================================================
--                    PARAMETER REGISTRY
-- ==========================================================

--- Registers a resolved workshop parameter. "default" is returned when no
--- definition value and no modifier provides one; "combine" optionally
--- resolves repeated set effects (default: the last one wins).
function M.registerParameter(name, definition)
    definition = type(definition) == "table" and definition or {}
    parameters[name] = {
        name = name,
        default = definition.default,
        combine = definition.combine
    }
end

M.registerParameter("priceMultiplier", {default = 1})
M.registerParameter("laborPriceMultiplier", {default = 1})
M.registerParameter("materialPriceMultiplier", {default = 1})
M.registerParameter("partPriceMultiplier", {default = 1})
M.registerParameter("laborRatePerHour", {default = 0})
M.registerParameter("durationMultiplier", {default = 1})
-- Work quality: the share of the accumulated component stress a repair
-- leaves behind (0 = the repair clears it) and the multiplier of the defect
-- chance of an installed part.
M.registerParameter("repairRemainingStress", {default = 0})
M.registerParameter("installDefectMultiplier", {default = 1})
-- Share of the dealer price of a full repaint (F3, own workshop bodyworker).
M.registerParameter("repaintPriceMultiplier", {default = 1})
-- Multiplier of the poor repair chance per trade ("repairDefectMultiplier:
-- <trade>"); without one the install defect multiplier applies (F2b).
M.registerParameter("repairDefectMultiplier", {})
-- Share of resource a repair restores, per trade ("repairRestoreMin:<trade>"):
-- a uniform random amount between min and max (F2, own workshop staff).
M.registerParameter("repairRestoreMin", {default = 0})
M.registerParameter("repairRestoreMax", {default = 0})
-- Multiplier of the shop supplies charge of an order.
M.registerParameter("suppliesPriceMultiplier", {default = 1})
-- Work time multiplier per trade ("tradeDurationMultiplier:<trade>"), on top
-- of the category durationMultiplier: a specialist speeds up the work of
-- their trade whatever its category.
M.registerParameter("tradeDurationMultiplier", {default = 1})
M.registerParameter("equipmentLevel", {default = 0})
-- Tools of the place ("tool:<id>", true when present); see M.TOOLS.
M.registerParameter("tool", {default = false})
M.registerParameter("minMaintainability", {default = 0})
-- Calendar hours a vehicle waits before its work time starts counting (a
-- workshop queue slot, a call-out trip). Zero everywhere for now.
M.registerParameter("startDelayHours", {default = 0})
-- Working hours of the shift. They are ordinary parameters, so a modifier can
-- extend them (a hired night crew) or shorten them (a limited mobile service).
-- closeHour <= openHour marks a shift running through the midnight.
M.registerParameter("openHour", {default = 8})
M.registerParameter("closeHour", {default = 19})
-- Real seconds one hour of work takes when the player does it in person
-- (ADS_PlayerWorkshop); 0 = the work runs on the game clock.
M.registerParameter("realSecondsPerWorkHour", {default = 0})

-- ==========================================================
--                 MODIFIERS AND CONTEXTS
-- ==========================================================

-- Resolved contexts are cached per workshop type and vehicle and rebuilt when
-- the revision grows or the game hour changes. The revision is the single
-- "something that shapes contexts changed" signal: ADS_WorkshopState raises it
-- on every state change, the registries on every registration and the
-- settings on every apply.
local contextCache = {}
local vehicleOwnerFarms = {}
local revision = 0

--- Monotone revision of the resolved contexts. A consumer that rebuilds on
--- every revision never serves a context older than the state it was
--- resolved from.
function M.getRevision()
    return revision
end

--- Drops every cached context and raises the revision, so every consumer
--- resolves fresh values on its next call.
function M.invalidateContexts()
    contextCache = {}
    revision = revision + 1
end

-- The cache follows the game hour (not minute): no built-in modifier reads
-- anything finer, and one rebuild per hour keeps the polling cost trivial.
local function getContextCacheStamp()
    local environment = g_currentMission ~= nil
        and g_currentMission.environment or nil
    local dayTime = environment ~= nil
        and tonumber(environment.dayTime) or nil
    if dayTime == nil then
        return 0
    end
    return (tonumber(environment.currentDay) or 0) * 24
        + math.floor(dayTime / 3600000)
end

--- Quote epoch: the revision and the cache hour stamp in one value. A window
--- that rebuilds when its context signature or this epoch moves never shows
--- quotes older than the state, the game hour or the modifiers behind them
--- (a time based quote adjuster changes prices without changing the context
--- signature).
function M.getQuoteEpoch()
    return revision .. ":" .. getContextCacheStamp()
end

--- The customer farm of a workshop: the vehicle's owner, the customer
--- of a listed UEY inspection, or the original payer of a guest order.
--- Staff and equipment of guest orders resolve separately to the provider.
function M.getServiceFarmId(vehicle, workOrder)
    if vehicle == nil then
        return nil
    end
    if workOrder ~= nil and (workOrder.guestCustomerFarmId or 0) > 0 then
        return workOrder.guestCustomerFarmId
    end
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.getCustomerFarmId ~= nil then
        local customerFarmId = ADS_UsedVehicles.getCustomerFarmId(vehicle, workOrder)
        if customerFarmId ~= nil then
            return customerFarmId
        end
    end
    return vehicle.getOwnerFarmId ~= nil and vehicle:getOwnerFarmId() or nil
end

-- A service grant applies only to ADS work on a vehicle of a real farm.
-- The owner and the mechanic keep their usual permissions elsewhere.
M.SERVICE_PARTNERS_MODULE = "servicePartners"

function M.hasServicePartner(vehicle, farmId)
    local owner = vehicle ~= nil and vehicle.getOwnerFarmId ~= nil and vehicle:getOwnerFarmId() or nil
    if owner == nil or owner <= 0 or farmId == nil or farmId <= 0 or owner == farmId
        or ADS_Maintenance.getVehicleSpec(vehicle) == nil
        or (vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded())
        or (ADS_ImplementState ~= nil and ADS_ImplementState.isTractorFrontLoader ~= nil
            and ADS_ImplementState.isTractorFrontLoader(vehicle))
        or ADS_WorkshopState == nil
        or (ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle))
        or (ADS_RepairContracts ~= nil and ADS_RepairContracts.isWorkLocked(vehicle)) then
        return false
    end
    local record = ADS_WorkshopState.get(M.SERVICE_PARTNERS_MODULE, owner)
    return record ~= nil and record[tostring(farmId)] == true
end

function M.canSubmitAsFarm(vehicle, workshopType, farmId)
    if farmId == nil or farmId <= 0 then
        return false
    end
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then
        return ADS_UsedVehicles.canFarmOrderInspection(vehicle, farmId)
    end
    return vehicle:getOwnerFarmId() == farmId
        or (M.normalizeType(workshopType) == AdvancedDamageSystem.WORKSHOP.PLAYER
            and M.hasServicePartner(vehicle, farmId))
end

function M.canUseServiceTools(vehicle, player)
    local mission = g_currentMission
    local farmId = player ~= nil and player.farmId or nil
    if M.hasServicePartner(vehicle, farmId) then
        return true
    end
    local accessHandler = mission ~= nil and mission.accessHandler or nil
    return accessHandler == nil or accessHandler.canPlayerAccess == nil
        or accessHandler:canPlayerAccess(vehicle, player) ~= false
end

local function getVehicleFarmId(vehicle)
    return M.getServiceFarmId(vehicle)
end

local function getVehicleCacheIdentity(vehicle)
    return vehicle ~= nil and tostring(vehicle.uniqueId or vehicle) or nil
end

-- The key carries the served farm and the cache hit re-checks it, so a sold
-- or transferred vehicle resolves against its new farm immediately instead
-- of serving the context of the previous owner within the same hour. This is
-- the owner change detection: no game hook is needed, the change is noticed
-- at every cache access.
local function getContextCacheKey(workshopType, definition, vehicle)
    local typeId = definition ~= nil and definition.id or tostring(workshopType)
    if vehicle ~= nil then
        return typeId .. "|vehicle:" .. getVehicleCacheIdentity(vehicle)
            .. "|farm:" .. tostring(getVehicleFarmId(vehicle))
    end
    return typeId .. "|type"
end

--- Registers a modifier provider: a pure function of the synchronized state
--- that returns additional modifiers for a context. Providers must never read
--- unsynchronized state, otherwise a client and the server resolve different
--- quotes. They must not mutate the context either: a cached context is
--- shared between every consumer of the same type and vehicle.
function M.registerModifierProvider(id, provider)
    modifierProviders[id] = provider
    M.invalidateContexts()
end

--- Removes a registered modifier provider and invalidates every resolved
--- context when the provider existed.
function M.unregisterModifierProvider(id)
    if modifierProviders[id] == nil then
        return false
    end
    modifierProviders[id] = nil
    M.invalidateContexts()
    return true
end

-- Definition values seed the base parameter values. A table value is
-- category scoped ("name:CATEGORY"), a scalar value is shared. The "default"
-- entry of a table is the shared value of the categories it does not name.
local function seedValues(values, name, value)
    if type(value) == "table" then
        for category, categoryValue in pairs(value) do
            if category == "default" then
                values[name] = categoryValue
            else
                values[name .. ":" .. category] = categoryValue
            end
        end
    elseif value ~= nil then
        values[name] = value
    end
end

local function seedDefinitionValues(definition, values)
    if definition == nil then
        return
    end
    for name, value in pairs(definition.pricing or {}) do
        seedValues(values, name, value)
    end
    for name, value in pairs(definition.timing or {}) do
        seedValues(values, name, value)
    end
    for name, value in pairs(definition.quality or {}) do
        seedValues(values, name, value)
    end
    seedValues(values, "equipmentLevel", definition.equipmentLevel)
    for _, tool in ipairs(M.getKitTools(definition.kit)) do
        values["tool:" .. tool] = true
    end
    for category, minimum in pairs(definition.maintainabilityLimits or {}) do
        values["minMaintainability:" .. category] = minimum
    end
    for serviceClass, operations in pairs(definition.serviceLimits or {}) do
        for operation, limit in pairs(operations or {}) do
            values["serviceLimit:" .. tostring(serviceClass) .. ":"
                .. tostring(operation)] = limit
        end
    end
end

-- The working hours and the 24/7 flag seed the context the same way the
-- definition values do, so schedule changes flow through the modifier
-- pipeline. A definition may pin its own hours; the default follows the live
-- configurable dealer hours.
local function seedScheduleValues(definition, ctx)
    local workshopConfig = getWorkshopConfig() or {}
    local schedule = definition ~= nil and definition.schedule or nil
    ctx.values.openHour = tonumber(schedule ~= nil and schedule.openHour or nil)
        or tonumber(workshopConfig.OPEN_HOUR) or 8
    ctx.values.closeHour = tonumber(schedule ~= nil and schedule.closeHour or nil)
        or tonumber(workshopConfig.CLOSE_HOUR) or 19
    local settingKey = schedule ~= nil and schedule.alwaysAvailableSetting or nil
    if settingKey ~= nil and workshopConfig[settingKey] == true then
        ctx.features.roundTheClock = true
    end
end

local function applyEffect(values, effect)
    local name = effect.param
    if name == nil then
        return
    end
    local key = effect.category ~= nil
        and (name .. ":" .. effect.category)
        or name
    local parameter = parameters[name]
    -- A category scoped effect starts from the resolved generic value, so it
    -- composes on the type base instead of the plain default.
    local current = values[key]
    if current == nil then
        current = values[name]
    end
    if current == nil then
        current = parameter ~= nil and parameter.default or nil
    end
    if effect.op == "mul" then
        current = tonumber(current) or 0
        local value = tonumber(effect.value) or 0
        values[key] = current * value
    elseif effect.op == "add" then
        current = tonumber(current) or 0
        local value = tonumber(effect.value) or 0
        values[key] = current + value
    elseif effect.op == "set" then
        local combine = parameter ~= nil and parameter.combine or nil
        if values[key] ~= nil and combine ~= nil then
            values[key] = combine(values[key], effect.value)
        else
            values[key] = effect.value
        end
    elseif effect.op == "min" then
        current = tonumber(current) or 0
        local value = tonumber(effect.value) or 0
        values[key] = math.max(current, value)
    elseif effect.op == "max" then
        current = tonumber(current) or 0
        local value = tonumber(effect.value) or 0
        values[key] = math.min(current, value)
    end
end

local function applyModifier(ctx, modifier)
    ctx.modifiers[#ctx.modifiers + 1] = modifier
    for _, effect in ipairs(modifier.effects or {}) do
        if effect.param ~= nil then
            applyEffect(ctx.values, effect)
        elseif effect.feature ~= nil then
            if effect.op == "enable" then
                ctx.features[effect.feature] = true
            elseif effect.op == "disable" then
                ctx.features[effect.feature] = nil
            end
        end
    end
end

local function collectModifiers(ctx)
    local modifiers = {}
    for _, provider in pairs(modifierProviders) do
        local provided = provider(ctx)
        for _, modifier in ipairs(provided or {}) do
            modifiers[#modifiers + 1] = modifier
        end
    end
    table.sort(modifiers, function(first, second)
        local firstPriority = tonumber(first.priority) or 0
        local secondPriority = tonumber(second.priority) or 0
        if firstPriority ~= secondPriority then
            return firstPriority < secondPriority
        end
        return tostring(first.id) < tostring(second.id)
    end)
    return modifiers
end

local function getEnvironmentTime()
    local environment = g_currentMission ~= nil
        and g_currentMission.environment or nil
    local dayTime = environment ~= nil
        and tonumber(environment.dayTime) or nil
    return {
        dayTime = dayTime or 0,
        hour = dayTime ~= nil and (dayTime / 3600000) % 24 or 0,
        day = environment ~= nil and environment.currentDay or nil,
        period = environment ~= nil and environment.currentPeriod or nil
    }
end

--- Builds a fresh resolved workshop context: the type definition, the served
--- farm (the provider for guest service), the current time, the resolved parameter
--- values, the resolved feature set and the applied modifiers.
local function buildContext(workshopType, vehicle, options, providerFarmId)
    local definition = M.getType(workshopType)
    local ctx = {
        type = definition ~= nil and definition.id or workshopType,
        typeKey = definition ~= nil and definition.key or nil,
        definition = definition,
        vehicle = vehicle,
        farmId = providerFarmId or (vehicle ~= nil and getVehicleFarmId(vehicle))
            or (options ~= nil and options.farmId or nil),
        guestService = providerFarmId ~= nil,
        time = (options ~= nil and options.time) or getEnvironmentTime(),
        values = {},
        features = {},
        modifiers = {}
    }
    for feature in pairs(definition ~= nil and definition.features or {}) do
        ctx.features[feature] = true
    end
    seedDefinitionValues(definition, ctx.values)
    seedScheduleValues(definition, ctx)
    if ctx.guestService then
        -- Guest work uses the configured dealer labor rates; the host's staff
        -- and equipment still determine which work can be done and how fast.
        local dealer = M.getContext(AdvancedDamageSystem.WORKSHOP.DEALER)
        ctx.features.freeLabor = nil
        ctx.values.laborRatePerHour = M.getLaborRate(dealer)
        ctx.values.laborPriceMultiplier = 1
        ctx.values["priceMultiplier:inspection"] = 1
    end
    -- Providers read mission state through the context, so the scope of the
    -- module (global, farm, vehicle) resolves to the right record. The
    -- accessor exists before the modifiers are collected: providers are
    -- documented to call ctx.getState. The returned data is shared state and
    -- must not be mutated.
    ctx.getState = function(moduleId)
        if ADS_WorkshopState == nil then
            return nil
        end
        return ADS_WorkshopState.getForContext(ctx, moduleId)
    end
    for _, modifier in ipairs(collectModifiers(ctx)) do
        applyModifier(ctx, modifier)
    end
    return ctx
end

--- Resolved workshop context for a type and a vehicle, cached per type and
--- vehicle identity. The cache is dropped when the revision grows or the game
--- hour changes. The returned context is shared and must never be mutated;
--- options.time (a fixed clock), options.noCache and options.farmId (management
--- without a vehicle) request an uncached context instead.
function M.getContext(workshopType, vehicle, options)
    local uncached = options ~= nil
        and (options.time ~= nil or options.noCache == true or options.farmId ~= nil)
    local providerFarmId = vehicle ~= nil and ADS_OwnWorkshop ~= nil
        and ADS_OwnWorkshop.getGuestProvider ~= nil
        and M.normalizeType(workshopType) == AdvancedDamageSystem.WORKSHOP.OWN
        and ADS_OwnWorkshop.getGuestProvider(vehicle) or nil
    local cacheKey, cacheStamp, farmId = nil, nil, nil
    if not uncached then
        local definition = M.getType(workshopType)
        cacheKey = getContextCacheKey(workshopType, definition, vehicle)
        cacheStamp = getContextCacheStamp()
        farmId = providerFarmId or getVehicleFarmId(vehicle)
        local vehicleIdentity = getVehicleCacheIdentity(vehicle)
        if vehicleIdentity ~= nil then
            local owner = getVehicleFarmId(vehicle)
            local ownerEntry = vehicleOwnerFarms[vehicleIdentity]
            if ownerEntry ~= nil and ownerEntry.farmId ~= owner then
                M.invalidateContexts()
            end
            vehicleOwnerFarms[vehicleIdentity] = {farmId = owner}
        end
        local cached = contextCache[cacheKey]
        if cached ~= nil
            and cached.revision == revision
            and cached.stamp == cacheStamp
            and cached.farmId == farmId then
            return cached.ctx
        end
    end

    local ctx = buildContext(workshopType, vehicle, options, providerFarmId)
    if not uncached then
        contextCache[cacheKey] = {
            ctx = ctx,
            revision = revision,
            stamp = cacheStamp,
            farmId = farmId
        }
    end
    return ctx
end

--- Accepts either a ready context or a workshop type (with optional
--- vehicle), so every quote and schedule API can be called with both.
function M.resolveContext(workshopTypeOrCtx, vehicle)
    if type(workshopTypeOrCtx) == "table"
        and workshopTypeOrCtx.values ~= nil
        and workshopTypeOrCtx.features ~= nil
        and workshopTypeOrCtx.modifiers ~= nil then
        return workshopTypeOrCtx
    end
    return M.getContext(workshopTypeOrCtx, vehicle)
end

--- Resolved parameter value: "name:CATEGORY" first, then "name", then the
--- registered default.
function M.getValue(ctx, name, category)
    local values = ctx ~= nil and ctx.values or nil
    local value = nil
    if values ~= nil and category ~= nil then
        value = values[name .. ":" .. category]
    end
    if value == nil and values ~= nil then
        value = values[name]
    end
    if value == nil then
        local parameter = parameters[name]
        value = parameter ~= nil and parameter.default or nil
    end
    return value
end

function M.hasFeature(ctx, feature)
    return ctx ~= nil and ctx.features ~= nil
        and ctx.features[feature] == true
end

function M.getPriceMultiplier(ctx, category)
    return tonumber(M.getValue(ctx, "priceMultiplier", category)) or 1
end

function M.getLaborRate(ctx, category)
    return tonumber(M.getValue(ctx, "laborRatePerHour", category)) or 0
end

function M.getMaterialMultiplier(ctx, category)
    return tonumber(M.getValue(ctx, "materialPriceMultiplier", category)) or 1
end

function M.getPartMultiplier(ctx, category)
    return tonumber(M.getValue(ctx, "partPriceMultiplier", category)) or 1
end

function M.getLaborMultiplier(ctx, category)
    return tonumber(M.getValue(ctx, "laborPriceMultiplier", category)) or 1
end

function M.getDurationMultiplier(ctx, category)
    return tonumber(M.getValue(ctx, "durationMultiplier", category)) or 1
end

function M.getRepairRemainingStress(ctx, category)
    return math.clamp(tonumber(M.getValue(ctx, "repairRemainingStress", category)) or 0, 0, 1)
end

--- Resource share a repair of this trade restores: min, max (0, 0: none).
function M.getRepairRestore(ctx, trade)
    local minimum = math.clamp(tonumber(M.getValue(ctx, "repairRestoreMin", trade)) or 0, 0, 1)
    local maximum = math.clamp(tonumber(M.getValue(ctx, "repairRestoreMax", trade)) or 0, 0, 1)
    return minimum, math.max(maximum, minimum)
end

function M.getInstallDefectMultiplier(ctx, category)
    return math.max(tonumber(M.getValue(ctx, "installDefectMultiplier", category)) or 1, 0)
end

--- Multiplier of the poor repair chance of a trade (F2b).
function M.getRepairDefectMultiplier(ctx, trade)
    local value = tonumber(M.getValue(ctx, "repairDefectMultiplier", trade))
    if value == nil then
        return M.getInstallDefectMultiplier(ctx, trade)
    end
    return math.max(value, 0)
end

function M.getTradeDurationMultiplier(ctx, trade)
    return math.max(tonumber(M.getValue(ctx, "tradeDurationMultiplier", trade)) or 1, 0)
end

function M.getSuppliesMultiplier(ctx)
    return math.max(tonumber(M.getValue(ctx, "suppliesPriceMultiplier")) or 1, 0)
end

function M.getEquipmentLevel(ctx)
    return tonumber(M.getValue(ctx, "equipmentLevel")) or 0
end

--- Real seconds per work hour, or 0 when the work follows the game clock.
function M.getRealSecondsPerWorkHour(ctx)
    return math.max(tonumber(M.getValue(ctx, "realSecondsPerWorkHour")) or 0, 0)
end

--- Resolved limit for one service class and operation: number, false or nil.
function M.getServiceLimit(ctx, serviceClass, operation)
    if serviceClass == nil or operation == nil then
        return nil
    end
    return M.getValue(
        ctx,
        "serviceLimit:" .. tostring(serviceClass) .. ":" .. tostring(operation)
    )
end

--- Debug lines describing a context: parameters, features and modifiers.
function M.describeContext(ctx)
    local lines = {}
    if ctx == nil then
        return lines
    end
    lines[#lines + 1] = string.format(
        "workshop: %s (%s)",
        tostring(ctx.typeKey or "-"),
        tostring(ctx.type or "-")
    )
    lines[#lines + 1] = string.format("revision: %d", revision)
    lines[#lines + 1] = string.format(
        "schedule: open=%s close=%s roundTheClock=%s",
        tostring(M.getValue(ctx, "openHour")),
        tostring(M.getValue(ctx, "closeHour")),
        tostring(M.hasFeature(ctx, "roundTheClock"))
    )
    lines[#lines + 1] = string.format(
        "time: dayTime=%d hour=%.2f day=%s period=%s",
        math.floor(tonumber(ctx.time ~= nil and ctx.time.dayTime) or 0),
        tonumber(ctx.time ~= nil and ctx.time.hour) or 0,
        tostring(ctx.time ~= nil and ctx.time.day or "-"),
        tostring(ctx.time ~= nil and ctx.time.period or "-")
    )
    local valueKeys = {}
    for key in pairs(ctx.values or {}) do
        valueKeys[#valueKeys + 1] = key
    end
    table.sort(valueKeys)
    for _, key in ipairs(valueKeys) do
        lines[#lines + 1] = string.format("value %s: %s", key, tostring(ctx.values[key]))
    end
    local features = {}
    for feature in pairs(ctx.features or {}) do
        features[#features + 1] = feature
    end
    table.sort(features)
    for _, feature in ipairs(features) do
        lines[#lines + 1] = string.format("feature %s: enabled", feature)
    end
    for _, modifier in ipairs(ctx.modifiers or {}) do
        lines[#lines + 1] = string.format(
            "modifier %s: source=%s priority=%s",
            tostring(modifier.id or "-"),
            tostring(modifier.source or "-"),
            tostring(modifier.priority or 0)
        )
    end
    return lines
end

--- Deterministic signature of a resolved context: the type id, owner farm,
--- resolved parameter values (sorted keys, fixed point numbers), the enabled
--- features and the applied modifier ids. The workshop dialog polls it to notice
--- modifier changes (night rates, own workshop upgrades) while it is open.
function M.getContextSignature(ctx)
    if ctx == nil then
        return ""
    end
    local parts = {
        "type=" .. tostring(ctx.type or ""),
        "farm=" .. tostring(ctx.farmId or "")
    }
    local valueKeys = {}
    for key in pairs(ctx.values or {}) do
        valueKeys[#valueKeys + 1] = key
    end
    table.sort(valueKeys)
    for _, key in ipairs(valueKeys) do
        local value = ctx.values[key]
        if type(value) == "number" then
            value = string.format("%.6f", value)
        else
            value = tostring(value)
        end
        parts[#parts + 1] = "value:" .. key .. "=" .. value
    end
    local features = {}
    for feature in pairs(ctx.features or {}) do
        features[#features + 1] = feature
    end
    table.sort(features)
    for _, feature in ipairs(features) do
        parts[#parts + 1] = "feature:" .. feature
    end
    local modifierIds = {}
    for _, modifier in ipairs(ctx.modifiers or {}) do
        modifierIds[#modifierIds + 1] = tostring(modifier.id or "")
    end
    table.sort(modifierIds)
    for _, modifierId in ipairs(modifierIds) do
        parts[#parts + 1] = "modifier:" .. modifierId
    end
    return table.concat(parts, ";")
end

-- ==========================================================
--                       ACCESS RULES
-- ==========================================================

--- Registers an access rule; check(ctx, vehicle, procedure, requirements)
--- returns ok, reasonCode, reasonArgs. The rules run in priority order (then by id) and
--- the first violation is reported.
function M.registerRule(id, definition)
    definition = type(definition) == "table" and definition or {}
    if ruleDefinitions[id] == nil then
        insertByPriority(ruleDefinitions, ruleOrder, id, definition)
    else
        ruleDefinitions[id] = definition
    end
    M.invalidateContexts()
end

--- Removes a registered access rule and invalidates contexts when it existed.
function M.unregisterRule(id)
    if ruleDefinitions[id] == nil then
        return false
    end
    ruleDefinitions[id] = nil
    for index, registeredId in ipairs(ruleOrder) do
        if registeredId == id then
            table.remove(ruleOrder, index)
            break
        end
    end
    M.invalidateContexts()
    return true
end

--- Runs the registered rules for one procedure. Requirements come from the
--- procedure type handler: {category, equipmentLevel, serviceClass,
--- operation, trade, features = {...}, parts = {componentId, tier, quantity}}.
--- Optional quote options are forwarded to rules without changing the cached context.
function M.checkProcedure(ctx, vehicle, procedure, requirements, options)
    for _, rule in ipairs(sortedEntries(ruleDefinitions, ruleOrder)) do
        if rule.check ~= nil then
            local ok, reason, reasonArgs = rule.check(ctx, vehicle, procedure, requirements, options)
            if ok ~= true then
                return false, reason, reasonArgs
            end
        end
    end
    return true
end

-- Equipment by place: a resolver(ctx, vehicle, options) may raise the equipment level
-- of a context for one vehicle (the player inside the own workshop works
-- with its equipment). The highest level wins.
local equipmentLevelResolvers = {}

function M.registerEquipmentLevelResolver(id, resolver)
    if id == nil then
        return false
    end
    equipmentLevelResolvers[id] = type(resolver) == "function" and resolver or nil
    return true
end

--- The equipment level of the context at this vehicle.
function M.getEquipmentLevelAt(ctx, vehicle, options)
    local level = M.getEquipmentLevel(ctx)
    for _, resolver in pairs(equipmentLevelResolvers) do
        local resolved = tonumber(resolver(ctx, vehicle, options))
        if resolved ~= nil and resolved > level then
            level = resolved
        end
    end
    return level
end

M.registerRule("equipment", {priority = 10, check = function(ctx, vehicle, procedure, requirements, options)
    local required = requirements ~= nil
        and tonumber(requirements.equipmentLevel) or nil
    if required ~= nil and required > M.getEquipmentLevelAt(ctx, vehicle, options) then
        return false, "workshopEquipmentInsufficient"
    end
    return true
end})

-- ==========================================================
--                          TOOLS (F1)
-- ==========================================================

--- Ordered tool ids (ADS_Config WORKSHOP.TOOLS.IDS).
function M.getToolIds()
    local config = getWorkshopConfig()
    local ids = config ~= nil and config.TOOLS ~= nil and config.TOOLS.IDS or nil
    if type(ids) == "table" then
        return ids
    end
    local fallback = {}
    for _, tool in pairs(M.TOOLS) do
        fallback[#fallback + 1] = tool
    end
    table.sort(fallback)
    return fallback
end

--- Tools of a kit definition: a list, or "all".
function M.getKitTools(kit)
    if kit == "all" then
        return M.getToolIds()
    end
    return type(kit) == "table" and kit or {}
end

-- Kit by place: a resolver(ctx, vehicle, requestedTool) returns a set {[tool] = true} of
-- tools the context has at this vehicle besides its own (the player inside
-- the own workshop works with its equipment).
local kitResolvers = {}

function M.registerKitResolver(id, resolver)
    if id == nil then
        return false
    end
    kitResolvers[id] = type(resolver) == "function" and resolver or nil
    return true
end

--- Whether the context has a tool at this vehicle. Hand tools are everywhere.
function M.hasToolAt(ctx, vehicle, tool)
    if tool == M.TOOLS.HAND or M.getValue(ctx, "tool", tool) == true then
        if tool == M.TOOLS.LIGHT_CRANE and ctx ~= nil and ctx.type == AdvancedDamageSystem.WORKSHOP.OWN_MOBILE
            and ADS_OwnWorkshop ~= nil and ADS_OwnWorkshop.getSite ~= nil then
            return M.hasMobileCraneAt(vehicle or ctx.vehicle)
        end
        return true
    end
    if tool == M.TOOLS.HEAVY_CRANE and ctx ~= nil and ctx.type == AdvancedDamageSystem.WORKSHOP.OWN_MOBILE
        and M.hasMobileCraneAt(vehicle or ctx.vehicle, nil, tool) then
        return true
    end
    for _, resolver in pairs(kitResolvers) do
        local tools = resolver(ctx, vehicle, tool)
        if type(tools) == "table" and tools[tool] == true then
            return true
        end
    end
    return false
end

--- The tools of a list the context lacks at this vehicle, in list order.
function M.getMissingTools(ctx, vehicle, tools)
    local missing = {}
    for _, tool in ipairs(tools or {}) do
        if not M.hasToolAt(ctx, vehicle, tool) then
            missing[#missing + 1] = tool
        end
    end
    return missing
end

--- Whether a type kit (without places and modifiers) has a tool.
function M.typeKitHasTool(typeOrKey, tool)
    if tool == M.TOOLS.HAND then
        return true
    end
    local definition = M.getType(typeOrKey)
    for _, kitTool in ipairs(M.getKitTools(definition ~= nil and definition.kit or nil)) do
        if kitTool == tool then
            return true
        end
    end
    return false
end

--- The refusal of a tool list at this vehicle: reason, args naming the
--- missing tools; nil when the context has them all.
function M.getMissingToolsReason(ctx, vehicle, tools)
    if tools == nil or #tools == 0 then
        return nil
    end
    local missing = M.getMissingTools(ctx, vehicle, tools)
    if #missing == 0 then
        return nil
    end
    local names = {}
    for index, tool in ipairs(missing) do
        names[index] = "$l10n_ads_ws_tool_" .. tool
    end
    return "workshopToolMissing", {table.concat(names, ", ")}
end

M.registerRule("tools", {priority = 10, check = function(ctx, vehicle, procedure, requirements)
    local reason, args = M.getMissingToolsReason(ctx, vehicle,
        requirements ~= nil and requirements.tools or nil)
    if reason ~= nil then
        return false, reason, args
    end
    return true
end})

-- Consumable work only on the targets the type services.
local CONSUMABLE_CATEGORIES = {
    [M.WORK_CATEGORIES.FLUID] = true,
    [M.WORK_CATEGORIES.CONSUMABLE] = true,
    [M.WORK_CATEGORIES.LUBRICATION] = true
}

M.registerRule("consumables", {priority = 15, check = function(ctx, vehicle, procedure, requirements)
    if requirements ~= nil and CONSUMABLE_CATEGORIES[requirements.category]
        and procedure ~= nil and not M.isConsumableOffered(ctx, procedure.targetId) then
        return false, "workshopConsumableNotOffered"
    end
    return true
end})

-- requirements.featureReason lets a work say where it is done instead of the
-- generic refusal.
M.registerRule("features", {priority = 20, check = function(ctx, vehicle, procedure, requirements)
    for _, feature in ipairs(requirements ~= nil and requirements.features or {}) do
        if not M.hasFeature(ctx, feature) then
            return false, requirements.featureReason or "workshopFeatureMissing"
        end
    end
    return true
end})

-- No built-in type sets maintainability limits yet; the rule exists so each
-- type can restrict low-maintainability vehicles per work category.
M.registerRule("maintainability", {priority = 30, check = function(ctx, vehicle, procedure, requirements)
    local category = requirements ~= nil and requirements.category or nil
    local minimum = tonumber(M.getValue(ctx, "minMaintainability", category)) or 0
    if minimum > 0 then
        local spec = ADS_Maintenance.getVehicleSpec(vehicle)
        local maintainability = tonumber(spec ~= nil and spec.maintainability) or 1
        if maintainability < minimum then
            local levelKey = ADS_Utils ~= nil
                and ADS_Utils.getMaintainabilityLocalizationKey ~= nil
                and ADS_Utils.getMaintainabilityLocalizationKey(minimum) or nil
            return false, "workshopMaintainabilityTooLow",
                levelKey ~= nil and {"$l10n_" .. levelKey} or nil
        end
    end
    return true
end})

-- serviceLimits are seeded into the resolved value map as
-- serviceLimit:<class>:<operation>. Modifier providers can therefore change a
-- single limit with an ordinary set effect without mutating the type definition.
M.registerRule("serviceLimits", {priority = 40, check = function(ctx, vehicle, procedure, requirements)
    local serviceClass = requirements ~= nil and requirements.serviceClass or nil
    local operation = requirements ~= nil and requirements.operation or nil
    if serviceClass == nil or operation == nil then
        return true
    end
    local limit = M.getServiceLimit(ctx, serviceClass, operation)
    if limit == false then
        return false, "workshopServiceUnavailable"
    end
    local minimum = tonumber(limit)
    if minimum ~= nil then
        local spec = ADS_Maintenance.getVehicleSpec(vehicle)
        local maintainability = tonumber(spec ~= nil and spec.maintainability) or 1
        if maintainability < minimum then
            local levelKey = ADS_Utils ~= nil
                and ADS_Utils.getMaintainabilityLocalizationKey ~= nil
                and ADS_Utils.getMaintainabilityLocalizationKey(minimum) or nil
            return false, "workshopMaintainabilityTooLow",
                levelKey ~= nil and {"$l10n_" .. levelKey} or nil
        end
    end
    return true
end})

local REASON_RESTRICTION_KEYS = {
    repairNotAllowed = {
        field = "repairRestriction",
        keys = {
            componentNotRepairable = "ads_ws_tip_block_component_not_repairable",
            componentTooWorn = "ads_ws_tip_block_component_worn",
            componentTerminalDamage = "ads_ws_tip_block_component_terminal"
        }
    },
    quickFixNotAllowed = {
        field = "quickFixRestriction",
        keys = {
            quickFixTerminalDamage = "ads_ws_tip_block_quick_fix_terminal"
        }
    },
    stockMaterialMissing = {
        field = "stockKind",
        keys = {
            grease = "ads_ws_error_stockGreaseMissing"
        }
    }
}

--- Localizes an access error and formats its simple arguments. An argument
--- prefixed with "$l10n_" is itself resolved as a localization key first.
function M.formatReason(reasonCode, reasonArgs)
    if reasonCode == "vehicleMoving" then return g_i18n:getText("ads_vehicle_toolbox_moving") end
    if reasonCode == nil or reasonCode == "" then
        return ""
    end
    local key = "ads_ws_error_" .. tostring(reasonCode)
    local restriction = REASON_RESTRICTION_KEYS[reasonCode]
    if restriction ~= nil and type(reasonArgs) == "table" then
        local specificKey = restriction.keys[reasonArgs[restriction.field]]
        if specificKey ~= nil then
            key = specificKey
        end
    end
    local text = g_i18n ~= nil and g_i18n:getText(key) or key
    local arguments = {}
    for index, value in ipairs(reasonArgs or {}) do
        if type(value) == "string" then
            arguments[index] = string.gsub(value, "%$l10n_([%w_]+)", function(textKey)
                return g_i18n ~= nil and g_i18n:getText(textKey) or textKey
            end)
        elseif type(value) == "number" then
            arguments[index] = value
        else
            arguments[index] = tostring(value)
        end
    end
    if #arguments == 0 then
        return text
    end
    local ok, formatted = pcall(string.format, text, unpack(arguments))
    return ok and formatted or text
end

-- ==========================================================
--                     QUOTE ADJUSTERS
-- ==========================================================

--- Registers a quote adjuster: adjust(ctx, vehicle, procedure, quote) returns
--- price lines {id, labelKey, kind = "surcharge" | "discount", amount}. The
--- lines are summed onto the quote price after the category rounding and
--- stored in quote.lines.
function M.registerQuoteAdjuster(id, definition)
    definition = type(definition) == "table" and definition or {}
    if quoteAdjusterDefinitions[id] == nil then
        insertByPriority(quoteAdjusterDefinitions, quoteAdjusterOrder, id, definition)
    else
        quoteAdjusterDefinitions[id] = definition
    end
    M.invalidateContexts()
end

--- Removes a registered quote adjuster and invalidates quote contexts when it
--- existed.
function M.unregisterQuoteAdjuster(id)
    if quoteAdjusterDefinitions[id] == nil then
        return false
    end
    quoteAdjusterDefinitions[id] = nil
    for index, registeredId in ipairs(quoteAdjusterOrder) do
        if registeredId == id then
            table.remove(quoteAdjusterOrder, index)
            break
        end
    end
    M.invalidateContexts()
    return true
end

--- Labor share of a quote, the base of labor surcharges: the labor price
--- where the procedure bills it separately, otherwise the part of the price
--- that is neither material nor part (an inspection or an additional work
--- bills labor only).
function M.getQuoteLaborBase(quote)
    if quote == nil then
        return 0
    end
    local labor = tonumber(quote.laborPrice) or 0
    if labor > 0 then
        return labor
    end
    return math.max((tonumber(quote.price) or 0)
        - (tonumber(quote.materialPrice) or 0)
        - (tonumber(quote.partPrice) or 0), 0)
end

--- Collects the price lines of all quote adjusters in priority order.
function M.collectQuoteAdjustmentLines(ctx, vehicle, procedure, quote, options)
    local lines = {}
    for _, adjuster in ipairs(sortedEntries(quoteAdjusterDefinitions, quoteAdjusterOrder)) do
        if adjuster.adjust ~= nil then
            for _, line in ipairs(adjuster.adjust(
                ctx,
                vehicle,
                procedure,
                quote,
                options
            ) or {}) do
                lines[#lines + 1] = line
            end
        end
    end
    return lines
end

-- ==========================================================
--                  WHOLE-ORDER EXTENSIONS
-- ==========================================================

--- Registers a whole-order charge provider. getLines(ctx, vehicle, order)
--- returns ordinary invoice lines; refundable defaults to false.
function M.registerOrderCharge(id, definition)
    if id == nil then
        return false
    end
    definition = type(definition) == "table" and definition or {}
    if orderChargeDefinitions[id] ~= nil then
        removeOrderedEntry(orderChargeDefinitions, orderChargeOrder, id)
    end
    insertByPriority(orderChargeDefinitions, orderChargeOrder, id, {
        id = id,
        priority = tonumber(definition.priority) or 0,
        refundable = definition.refundable == true,
        getLines = definition.getLines
    })
    M.invalidateContexts()
    return true
end

function M.unregisterOrderCharge(id)
    if not removeOrderedEntry(orderChargeDefinitions, orderChargeOrder, id) then
        return false
    end
    M.invalidateContexts()
    return true
end

--- Collects fresh copies of all whole-order invoice lines in priority order.
--- chargeId and refundable identify the provider and cancellation behavior.
function M.collectOrderChargeLines(ctx, vehicle, order)
    local lines = {}
    for _, charge in ipairs(sortedEntries(orderChargeDefinitions, orderChargeOrder)) do
        if type(charge.getLines) == "function" then
            for _, source in ipairs(charge.getLines(ctx, vehicle, order) or {}) do
                if type(source) == "table" then
                    local line = {}
                    for key, value in pairs(source) do
                        line[key] = value
                    end
                    line.chargeId = charge.id
                    line.refundable = charge.refundable
                    lines[#lines + 1] = line
                end
            end
        end
    end
    return lines
end

--- Registers an order option shown by confirmation UIs. isAvailable returns
--- ok, reasonCode, reasonArgs for the current context and vehicle.
function M.registerOrderOption(id, definition)
    if id == nil then
        return false
    end
    definition = type(definition) == "table" and definition or {}
    if orderOptionDefinitions[id] ~= nil then
        removeOrderedEntry(orderOptionDefinitions, orderOptionOrder, id)
    end
    insertByPriority(orderOptionDefinitions, orderOptionOrder, id, {
        id = id,
        priority = tonumber(definition.priority) or 0,
        labelKey = definition.labelKey,
        descriptionKey = definition.descriptionKey,
        isVisible = definition.isVisible,
        isAvailable = definition.isAvailable
    })
    M.invalidateContexts()
    return true
end

function M.unregisterOrderOption(id)
    if not removeOrderedEntry(orderOptionDefinitions, orderOptionOrder, id) then
        return false
    end
    M.invalidateContexts()
    return true
end

--- Priority-ordered registered option definitions. Callers must treat the
--- returned definitions as read-only.
function M.getOrderOptions()
    return sortedEntries(orderOptionDefinitions, orderOptionOrder)
end

--- Whether an order option is offered at all for this workshop context. An
--- option without isVisible is always offered; an invisible option is not
--- listed in the confirmation window and cannot be selected.
function M.isOrderOptionVisible(ctx, vehicle, id)
    local definition = orderOptionDefinitions[id]
    if definition == nil then
        return false
    end
    if type(definition.isVisible) == "function" then
        return definition.isVisible(ctx, vehicle) == true
    end
    return true
end

function M.checkOrderOption(ctx, vehicle, id)
    local definition = orderOptionDefinitions[id]
    if definition == nil or not M.isOrderOptionVisible(ctx, vehicle, id) then
        return false, "orderOptionUnavailable", {tostring(id or "")}
    end
    if type(definition.isAvailable) == "function" then
        local ok, reason, reasonArgs = definition.isAvailable(ctx, vehicle)
        if ok ~= true then
            return false, reason or "orderOptionUnavailable", reasonArgs
        end
    end
    return true
end

--- Validates the selected option id list and rejects duplicates. The public
--- failure code deliberately stays stable while the UI can use
--- checkOrderOption to present a provider's more specific reason.
function M.validateOrderOptions(ctx, vehicle, ids)
    local seen = {}
    for _, id in ipairs(ids or {}) do
        if type(id) ~= "string" or id == "" or seen[id] then
            return false, "orderOptionUnavailable", {tostring(id or "")}
        end
        seen[id] = true
        local ok = M.checkOrderOption(ctx, vehicle, id)
        if not ok then
            local definition = orderOptionDefinitions[id]
            local labelKey = definition ~= nil and definition.labelKey or nil
            local label = labelKey ~= nil and ("$l10n_" .. labelKey) or id
            return false, "orderOptionUnavailable", {label}
        end
    end
    return true
end

-- ==========================================================
--                        SCHEDULE
-- ==========================================================

--- Whether this workshop type runs around the clock. The flag is seeded from
--- the "alwaysAvailableSetting" of the type and can be flipped by modifiers.
function M.isAlwaysAvailable(typeOrCtx)
    return M.hasFeature(M.resolveContext(typeOrCtx), "roundTheClock")
end

--- Working hours of the shift as resolved in the context: the definition may
--- pin its own hours, the default follows the configurable dealer hours.
--- Modifiers can move both ends of the shift.
function M.getScheduleHours(typeOrCtx)
    local ctx = M.resolveContext(typeOrCtx)
    return tonumber(M.getValue(ctx, "openHour")) or 8,
        tonumber(M.getValue(ctx, "closeHour")) or 19
end

local function getCurrentHour()
    local environment = g_currentMission ~= nil
        and g_currentMission.environment or nil
    local dayTime = environment ~= nil
        and tonumber(environment.dayTime) or nil
    if dayTime == nil then
        return nil
    end
    return (dayTime / 3600000) % 24
end

local function getGameHours(useCalendar)
    local environment = g_currentMission ~= nil
        and g_currentMission.environment or nil
    if environment == nil then
        return 0
    end
    local day = not useCalendar and tonumber(environment.currentMonotonicDay)
        or tonumber(environment.currentDay) or 0
    return day * 24
        + (tonumber(environment.dayTime) or 0) / 3600000
end

--- Elapsed game hours. Changing the number of days per month can move
--- currentDay in either direction without changing the elapsed time.
function M.getAbsoluteHours()
    return getGameHours(false)
end

function M.getCalendarHours()
    return getGameHours(true)
end

--- Localized hold label, optionally followed by its absolute release time.
--- Stock holds also return the full breakdown for the service list and dialog.
function M.formatHoldStatus(hold)
    if type(hold) ~= "table" or hold.labelKey == nil then
        return ""
    end
    if hold.shortage ~= nil and ADS_PlayerWorkshop ~= nil and g_i18n ~= nil then
        local short, detail = ADS_PlayerWorkshop.formatStockShortage(hold.shortage)
        if short ~= nil then
            if hold.labelKey == "ads_ws_hold_part_lost" then
                detail = detail .. " · " .. g_i18n:getText(hold.labelKey)
            end
            return short, detail
        end
    end
    local label = g_i18n ~= nil and g_i18n:getText(hold.labelKey)
        or tostring(hold.labelKey)
    local untilHours = tonumber(hold.untilHours)
    if untilHours == nil then
        return label
    end
    local dayOffset = math.floor(untilHours / 24)
        - math.floor(M.getAbsoluteHours() / 24)
    local timeText = ADS_Utils ~= nil and ADS_Utils.formatFinishTime ~= nil
        and ADS_Utils.formatFinishTime(untilHours % 24, math.max(dayOffset, 0))
        or string.format("%02d:%02d", math.floor(untilHours % 24),
            math.floor((untilHours * 60) % 60))
    local format = g_i18n ~= nil and g_i18n:getText("ads_ws_hold_until")
        or "%s until %s"
    local ok, result = pcall(string.format, format, label, timeText)
    return ok and result or label
end

--- Whether the clock is inside the working hours of the shift. A shift with
--- closeHour <= openHour runs through the midnight: it is open when
--- hour >= openHour or hour < closeHour. Without any clock the schedule is
--- not enforced.
function M.isInWorkingHours(typeOrCtx, dayTime)
    local hour = dayTime ~= nil
        and ((tonumber(dayTime) or 0) / 3600000) % 24
        or getCurrentHour()
    if hour == nil then
        return true
    end
    local openHour, closeHour = M.getScheduleHours(typeOrCtx)
    if closeHour > openHour then
        return hour >= openHour and hour < closeHour
    end
    return hour >= openHour or hour < closeHour
end

--- Whether the workshop type accepts work right now: around the clock by its
--- roundTheClock feature, otherwise inside its working hours. dayTime is the
--- environment day time in milliseconds.
function M.isOpen(ctxOrType, dayTime)
    return M.isAlwaysAvailable(ctxOrType) or M.isInWorkingHours(ctxOrType, dayTime)
end

--- Calendar hours a work of workDurationMs takes: the start delay first, then
--- the closed hours of the workshop are skipped. The vehicle is only used to
--- resolve the context of a plain workshop type. This is the single
--- implementation behind the legacy service durations and the work order
--- durations.
function M.getCalendarDurationHours(ctxOrType, workDurationMs, vehicle, extraDelayHours)
    local workDurationHours = math.max(tonumber(workDurationMs) or 0, 0) / 3600000
    if workDurationHours <= 0 then
        return 0
    end
    local ctx = M.resolveContext(ctxOrType, vehicle)
    -- The context delay applies to every order of the workshop; the order
    -- delay (M.collectStartDelay) depends on the order and comes as
    -- extraDelayHours.
    local startDelayHours = math.max(
        tonumber(M.getValue(ctx, "startDelayHours")) or 0,
        0
    ) + math.max(tonumber(extraDelayHours) or 0, 0)
    if M.isAlwaysAvailable(ctx) then
        return startDelayHours + workDurationHours
    end
    local currentHour = getCurrentHour()
    if currentHour == nil then
        return startDelayHours + workDurationHours
    end

    local openHour, closeHour = M.getScheduleHours(ctx)
    -- Counting the length of one working session instead of the clock window
    -- keeps one loop for both a normal shift and one running through the
    -- midnight (closeHour <= openHour).
    local sessionLength = closeHour > openHour
        and (closeHour - openHour)
        or (closeHour + 24 - openHour)

    -- The work time starts counting after the delay.
    local totalElapsedHours = startDelayHours
    local sessionOffset = (currentHour + startDelayHours - openHour) % 24
    if sessionOffset >= sessionLength then
        -- Closed right now: wait for the start of the next session.
        totalElapsedHours = totalElapsedHours + 24 - sessionOffset
        sessionOffset = 0
    end

    local timeRemaining = workDurationHours
    while timeRemaining > 0 do
        local availableInSession = sessionLength - sessionOffset
        if timeRemaining <= availableInSession then
            totalElapsedHours = totalElapsedHours + timeRemaining
            timeRemaining = 0
        else
            totalElapsedHours = totalElapsedHours + availableInSession
                + (24 - sessionLength)
            timeRemaining = timeRemaining - availableInSession
            sessionOffset = 0
        end
    end
    return totalElapsedHours
end

--- Finish clock hour and days ahead for a work of workDurationMs, counting
--- the start delay in.
function M.getFinishTime(ctxOrType, workDurationMs, vehicle, extraDelayHours)
    local currentHour = getCurrentHour() or 0
    local calendarDuration = M.getCalendarDurationHours(
        ctxOrType,
        workDurationMs,
        vehicle,
        extraDelayHours
    )
    local absoluteFinish = currentHour + calendarDuration
    return absoluteFinish % 24, math.floor(absoluteFinish / 24)
end

-- ==========================================================
--                     PROGRESS RULES
-- ==========================================================

local progressRuleDefinitions = {}
local progressRuleOrder = {}

--- Registers a work order progress rule: check(ctx, vehicle, workOrder)
--- returns ok, reasonCode, holdInfo. Progress rules run after the built-in schedule
--- rule in priority order (then by id); the first violation is reported.
--- Workshop queues will gate progress here.
function M.registerProgressRule(id, definition)
    definition = type(definition) == "table" and definition or {}
    if progressRuleDefinitions[id] == nil then
        insertByPriority(progressRuleDefinitions, progressRuleOrder, id, definition)
    else
        progressRuleDefinitions[id] = definition
    end
    M.invalidateContexts()
end

--- Removes a registered work order progress rule and invalidates contexts
--- when it existed.
function M.unregisterProgressRule(id)
    if progressRuleDefinitions[id] == nil then
        return false
    end
    progressRuleDefinitions[id] = nil
    for index, registeredId in ipairs(progressRuleOrder) do
        if registeredId == id then
            table.remove(progressRuleOrder, index)
            break
        end
    end
    M.invalidateContexts()
    return true
end

--- Whether a work order can make progress right now: the schedule rule plus
--- every registered progress rule. The schedule is always enforced unless
--- options.ignoreSchedule is set (the forced completion path); the progress
--- rules run in that case as well and can inspect the options themselves.
function M.canProgressWorkOrder(ctx, vehicle, workOrder, options)
    -- A listed vehicle allows inspections only: listing it suspends an order
    -- with other work before any materials are taken. Forced completion may
    -- bypass a schedule, not seller access.
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle)
        and not ADS_UsedVehicles.isWorkOrderAllowed(vehicle, workOrder) then
        return false, "vehicleForSale", {labelKey = "ads_ws_error_vehicleForSale"}
    end
    if not (type(options) == "table" and options.ignoreSchedule == true)
        and not M.isOpen(ctx) then
        return false, "workshopClosed"
    end
    for _, rule in ipairs(sortedEntries(progressRuleDefinitions, progressRuleOrder)) do
        if rule.check ~= nil then
            local ok, reason, holdInfo = rule.check(ctx, vehicle, workOrder, options)
            if ok ~= true then
                return false, reason, holdInfo
            end
        end
    end
    return true
end

-- Holds set through ADS_Maintenance.setWorkOrderHold carry the explicit flag
-- and keep the order waiting until their untilHours passes (or until they are
-- cleared when they have no end time). The forced completion path
-- (options.ignoreSchedule) is never held. Rule holds are recomputed on every
-- tick by their own progress rules, so they need no entry here.
M.registerProgressRule("explicitHold", {priority = -1000, check = function(ctx, vehicle, workOrder, options)
    if type(options) == "table" and options.ignoreSchedule == true then
        return true
    end
    local hold = workOrder ~= nil and workOrder.hold or nil
    if type(hold) ~= "table" or hold.explicit ~= true then
        return true
    end
    local untilHours = tonumber(hold.untilHours)
    if untilHours ~= nil and M.getAbsoluteHours() >= untilHours then
        return true
    end
    return false, "workOrderOnHold", hold
end})

-- ==========================================================
--                       START DELAYS
-- ==========================================================

-- A start delay keeps a new work order waiting before its work begins (a
-- dealer queue, the trip of a mobile workshop). Unlike the context parameter
-- startDelayHours it depends on the order: getDelay(ctx, vehicle, order)
-- returns hours and the hold label shown while the order waits, where order
-- carries the procedure quotes (quotes), the selected option ids (options)
-- and followUpPlanned for a forecast that includes the work planned after an
-- inspection. The delays of all registrations add up. When a work order
-- starts, ADS_Maintenance holds it for the total delay with the label of
-- the longest delay, and the finish forecasts count the delay in.

local startDelayDefinitions = {}
local startDelayOrder = {}

function M.registerStartDelay(id, definition)
    if id == nil then
        return false
    end
    definition = type(definition) == "table" and definition or {}
    if startDelayDefinitions[id] ~= nil then
        removeOrderedEntry(startDelayDefinitions, startDelayOrder, id)
    end
    insertByPriority(startDelayDefinitions, startDelayOrder, id, {
        id = id,
        priority = tonumber(definition.priority) or 0,
        forecastOnly = definition.forecastOnly == true,
        getDelay = definition.getDelay
    })
    M.invalidateContexts()
    return true
end

function M.unregisterStartDelay(id)
    if not removeOrderedEntry(startDelayDefinitions, startDelayOrder, id) then
        return false
    end
    M.invalidateContexts()
    return true
end

--- Total start delay of an order in hours, the hold label of the longest
--- delay and the individual entries {id, hours, labelKey}. A registration
--- with forecastOnly only estimates a wait that a progress rule enforces
--- (a free workshop bay): it counts in the forecasts, and options.holdOnly
--- (the explicit hold of a started order) leaves it out.
function M.collectStartDelay(ctx, vehicle, order, options)
    local holdOnly = type(options) == "table" and options.holdOnly == true
    local total = 0
    local longest = nil
    local entries = {}
    for _, definition in ipairs(sortedEntries(startDelayDefinitions, startDelayOrder)) do
        if type(definition.getDelay) == "function"
            and not (holdOnly and definition.forecastOnly) then
            local hours, labelKey = definition.getDelay(ctx, vehicle, order or {})
            hours = math.max(tonumber(hours) or 0, 0)
            if hours > 0 then
                local entry = {id = definition.id, hours = hours, labelKey = labelKey}
                entries[#entries + 1] = entry
                total = total + hours
                if longest == nil or hours > longest.hours then
                    longest = entry
                end
            end
        end
    end
    return total, longest ~= nil and longest.labelKey or nil, entries
end

-- ==========================================================
--                     PRICE LINE ICONS
-- ==========================================================

-- Quote adjustment lines and order charge lines show with an icon wherever
-- they are listed (work order, confirmation, service log). The icon and the
-- presentation are resolved from the line id, because stored lines keep only
-- id, label, kind and amount. Icon files live in images/icons/workshop/.
-- An aggregated line (an order wide surcharge such as express service) is
-- listed once with the sum of all procedures instead of under every
-- procedure; other lines (a warranty discount) stay with their procedure.
M.DEFAULT_PRICE_LINE_ICON = "workshop_total_cost.dds"

local priceLineDefinitions = {}

function M.registerPriceLine(lineId, definition)
    if lineId == nil then
        return false
    end
    definition = type(definition) == "table" and definition or {}
    priceLineDefinitions[lineId] = {
        icon = definition.icon,
        aggregate = definition.aggregate == true
    }
    return true
end

--- Shorthand for a line that only needs an icon.
function M.registerPriceLineIcon(lineId, iconFilename)
    local current = priceLineDefinitions[lineId] or {}
    return M.registerPriceLine(lineId, {
        icon = iconFilename,
        aggregate = current.aggregate
    })
end

local function getPriceLineDefinition(line)
    local lineId = type(line) == "table" and line.id or nil
    return lineId ~= nil and priceLineDefinitions[lineId] or nil
end

--- Icon file name (in images/icons/workshop/) of a price line.
function M.getPriceLineIcon(line)
    local definition = getPriceLineDefinition(line)
    return definition ~= nil and definition.icon or M.DEFAULT_PRICE_LINE_ICON
end

function M.isPriceLineAggregated(line)
    local definition = getPriceLineDefinition(line)
    return definition ~= nil and definition.aggregate == true
end

--- Splits the lines of one procedure: returns the lines listed with the
--- procedure and adds the aggregated ones to the aggregate collector (create
--- it with an empty table and read it with getAggregatedPriceLines).
function M.splitPriceLines(lines, aggregate)
    local ownLines = {}
    for _, line in ipairs(lines or {}) do
        if aggregate ~= nil and M.isPriceLineAggregated(line) then
            aggregate.byId = aggregate.byId or {}
            aggregate.order = aggregate.order or {}
            local entry = aggregate.byId[line.id]
            if entry == nil then
                entry = {
                    id = line.id,
                    labelKey = line.labelKey,
                    kind = line.kind,
                    amount = 0
                }
                aggregate.byId[line.id] = entry
                aggregate.order[#aggregate.order + 1] = entry
            end
            entry.amount = entry.amount + (tonumber(line.amount) or 0)
        else
            ownLines[#ownLines + 1] = line
        end
    end
    return ownLines
end

--- The aggregated lines collected by splitPriceLines, in first-seen order.
function M.getAggregatedPriceLines(aggregate)
    return aggregate ~= nil and aggregate.order or {}
end

-- ==========================================================
--                      WORKSHOP BADGES
-- ==========================================================

-- Badges tell the player what makes the current workshop different right
-- now (a long dealer queue, a night rate, an active warranty). They are
-- shown in the tooltip of the workshop type in the lower left corner of the
-- workshop window, at most MAX_BADGES in priority order (lower first, then
-- by id). getBadge(ctx, vehicle) returns nil to stay hidden or
-- {textKey, args, tone}, where args are formatted like reason arguments
-- ("$l10n_" strings are resolved) and tone is one of M.BADGE_TONES.
-- Badges follow the same purity rule as modifier providers: they may only
-- read synchronized state and the context time.

M.MAX_BADGES = 3

M.BADGE_TONES = {
    NEUTRAL = "neutral",
    POSITIVE = "positive",
    NOTICE = "notice",
    WARNING = "warning",
    CRITICAL = "critical"
}

local badgeDefinitions = {}
local badgeOrder = {}

function M.registerBadge(id, definition)
    if id == nil then
        return false
    end
    definition = type(definition) == "table" and definition or {}
    if badgeDefinitions[id] ~= nil then
        removeOrderedEntry(badgeDefinitions, badgeOrder, id)
    end
    insertByPriority(badgeDefinitions, badgeOrder, id, {
        id = id,
        priority = tonumber(definition.priority) or 0,
        getBadge = definition.getBadge
    })
    M.invalidateContexts()
    return true
end

function M.unregisterBadge(id)
    if not removeOrderedEntry(badgeDefinitions, badgeOrder, id) then
        return false
    end
    M.invalidateContexts()
    return true
end

local function formatBadgeText(textKey, args)
    local text = g_i18n ~= nil and g_i18n:getText(textKey) or tostring(textKey)
    local arguments = {}
    for index, value in ipairs(args or {}) do
        if type(value) == "string" then
            arguments[index] = string.gsub(value, "%$l10n_([%w_]+)", function(key)
                return g_i18n ~= nil and g_i18n:getText(key) or key
            end)
        else
            arguments[index] = value
        end
    end
    if #arguments == 0 then
        return text
    end
    local ok, formatted = pcall(string.format, text, unpack(arguments))
    return ok and formatted or text
end

--- Visible badges for a context: {id, text, tone} in display order, at most
--- limit (default M.MAX_BADGES). A failing badge is skipped with a log line
--- instead of breaking the workshop window.
function M.collectBadges(ctx, vehicle, limit)
    limit = tonumber(limit) or M.MAX_BADGES
    local badges = {}
    for _, definition in ipairs(sortedEntries(badgeDefinitions, badgeOrder)) do
        if #badges >= limit then
            break
        end
        if type(definition.getBadge) == "function" then
            local ok, badge = pcall(definition.getBadge, ctx, vehicle)
            if not ok then
                print(string.format(
                    "ADS_Workshop: badge '%s' failed: %s",
                    tostring(definition.id),
                    tostring(badge)
                ))
            elseif type(badge) == "table" and badge.textKey ~= nil then
                badges[#badges + 1] = {
                    id = definition.id,
                    text = formatBadgeText(badge.textKey, badge.args),
                    tone = badge.tone or M.BADGE_TONES.NEUTRAL
                }
            end
        end
    end
    return badges
end

-- ==========================================================
--                      LIFECYCLE EVENTS
-- ==========================================================

--- Subscribes to a lifecycle event id from M.EVENTS.
function M.addListener(eventId, fn)
    if eventId == nil or type(fn) ~= "function" then
        return false
    end
    local eventListeners = listeners[eventId] or {}
    listeners[eventId] = eventListeners
    eventListeners[#eventListeners + 1] = fn
    return true
end

function M.removeListener(eventId, fn)
    local eventListeners = listeners[eventId]
    if eventListeners == nil then
        return false
    end
    for index, listener in ipairs(eventListeners) do
        if listener == fn then
            table.remove(eventListeners, index)
            return true
        end
    end
    return false
end

--- Emits a lifecycle event to all registered listeners.
function M.emit(eventId, ...)
    local eventListeners = listeners[eventId]
    if eventListeners == nil then
        return
    end
    for _, listener in ipairs(eventListeners) do
        listener(...)
    end
end

-- ==========================================================
--                        TIME EVENTS
-- ==========================================================

-- The environment messages drive the shared time events and the context
-- cache: every hour change drops the cached contexts on both sides and emits
-- the time event on the server. The subscription lives for one mission;
-- ADS_Main calls attachMessageCenter from loadMap and detachMessageCenter
-- from deleteMap.

local attachedTimeSubscriptions = {}

local function getTimeMessageSubscriptions()
    if MessageType == nil then
        return {}
    end
    return {
        {messageType = MessageType.HOUR_CHANGED, eventId = M.EVENTS.HOUR_CHANGED},
        {messageType = MessageType.DAY_CHANGED, eventId = M.EVENTS.DAY_CHANGED},
        {messageType = MessageType.PERIOD_CHANGED, eventId = M.EVENTS.PERIOD_CHANGED}
    }
end

local function onTimeMessage(subscription)
    -- A new hour invalidates contexts on every side; the event itself is a
    -- server notification for the later workshop mechanics (wages, warranty
    -- and queue shifts).
    M.invalidateContexts()
    if g_currentMission == nil or g_currentMission.getIsServer == nil
        or not g_currentMission:getIsServer() then
        return
    end
    M.emit(subscription.eventId, getEnvironmentTime())
end

--- Subscribes to MessageType.HOUR_CHANGED / DAY_CHANGED / PERIOD_CHANGED.
function M.attachMessageCenter()
    if g_messageCenter == nil then
        return false
    end
    M.detachMessageCenter()
    if ADS_WorkshopState ~= nil and MessageType ~= nil and MessageType.FARM_DELETED ~= nil then
        g_messageCenter:subscribe(MessageType.FARM_DELETED, ADS_WorkshopState.clearServicePartners, ADS_WorkshopState)
    end
    for _, subscription in ipairs(getTimeMessageSubscriptions()) do
        if subscription.messageType ~= nil then
            g_messageCenter:subscribe(
                subscription.messageType,
                onTimeMessage,
                subscription
            )
            attachedTimeSubscriptions[#attachedTimeSubscriptions + 1] = subscription
        end
    end
    return #attachedTimeSubscriptions > 0
end

--- Removes the environment subscriptions of this mission.
function M.detachMessageCenter()
    if g_messageCenter ~= nil then
        if ADS_WorkshopState ~= nil and MessageType ~= nil and MessageType.FARM_DELETED ~= nil then
            g_messageCenter:unsubscribe(MessageType.FARM_DELETED, ADS_WorkshopState)
        end
        for _, subscription in ipairs(attachedTimeSubscriptions) do
            g_messageCenter:unsubscribeAll(subscription)
        end
    end
    attachedTimeSubscriptions = {}
end

-- ==========================================================
--                 TYPE DETECTION AND TRUST
-- ==========================================================

M.SITE_TYPE_MODULE = "workshopSiteType"

--- Types of physical workshops; player self-service is an executor, not a
--- building type. With a selling point, only the types that site may take:
--- the own mobile workshop needs a vanilla mobile workshop (a workshop built
--- as a dealer or an own workshop cannot become one).
function M.getSiteTypes(point)
    local types = AdvancedDamageSystem.WORKSHOP
    local result = {}
    for _, typeId in ipairs({types.DEALER, types.MOBILE, types.OWN, types.OWN_MOBILE}) do
        if point == nil or M.isSiteTypeAllowed(point, typeId) then
            result[#result + 1] = typeId
        end
    end
    return result
end

--- Whether a selling point may be classified as the type.
function M.isSiteTypeAllowed(point, typeId)
    if typeId == AdvancedDamageSystem.WORKSHOP.OWN_MOBILE then
        return point ~= nil and point.mobileWorkshop == true
    end
    return M.isSiteType(typeId)
end

function M.isSiteType(typeId)
    for _, candidate in ipairs(M.getSiteTypes()) do
        if candidate == typeId then
            return true
        end
    end
    return false
end

--- Stable on both peers and after loading. Bought placeable uniqueIds are
--- not sent by vanilla FS25, so use the map index or the fixed building
--- location and XML basename, never a runtime node/object id.
-- Workshops carried by a vehicle: the object a mod passes to the vanilla
-- workshop screen as its owner, kept in one of the vehicle's
-- specializations. Mods build it differently (a VehicleSellingPoint in the
-- toolbox of FS25_MobileServiceKit, an own workshop object with a vehicle
-- trigger in the service trailer of FS25_FST99Service); both keep the
-- vanilla vehicleShapesInRange set and a vehicle trigger node. Found once
-- per vehicle object; a vehicle without one is looked at again after
-- CARRIED_RETRY_MS, in case its mod builds the workshop late.
local CARRIED_RETRY_MS = 30000
local carriedWorkshops = setmetatable({}, {__mode = "k"})

local function getFieldServiceSkids()
    local skid = ADS_FieldServiceSkid
    return skid ~= nil and skid.getWorkshopStations ~= nil and skid.getWorkshopStations() or nil
end

local function getFieldServiceSkidPoint(station)
    if station.adsFieldServiceSkidWorkshopPoint == nil then
        station.adsFieldServiceSkidWorkshopPoint = {fieldServiceSkid = station, mobileWorkshop = true}
    end
    return station.adsFieldServiceSkidWorkshopPoint
end

--- The active light (default) or heavy crane available at an own mobile site.
--- Ordinary vans retain their built-in light crane. Registered stations can
--- share a deployed crane within the farm's overlapping service areas.
function M.hasMobileCraneAt(vehicle, site, tool, farmId)
    local heavy = tool == M.TOOLS.HEAVY_CRANE
    if vehicle == nil then return not heavy end
    if site == nil and ADS_OwnWorkshop ~= nil and ADS_OwnWorkshop.getSite ~= nil then
        local siteType
        site, siteType = ADS_OwnWorkshop.getSite(vehicle, farmId)
        if siteType ~= AdvancedDamageSystem.WORKSHOP.OWN_MOBILE then return false end
    end
    if site == nil then return false end
    local station = site.fieldServiceSkid
    if station == nil and not heavy then return true end
    local stations = getFieldServiceSkids()
    if stations == nil then return false end
    local isReady = ADS_FieldServiceSkid.isWorkshopCraneReady
    if heavy then isReady = ADS_FieldServiceSkid.isWorkshopHeavyCraneReady end
    if isReady == nil then return false end
    farmId = farmId or M.getServiceFarmId(vehicle)
    if station ~= nil and stations[station] and M.isSiteAccessibleToFarm(station, farmId)
        and isReady(station) and M.isVehicleInSellingPoint(site, vehicle) then
        return true
    end
    for other in pairs(stations) do
        if other ~= station and M.isSiteAccessibleToFarm(other, farmId)
            and isReady(other)
            and M.isVehicleInSellingPoint(getFieldServiceSkidPoint(other), vehicle) then
            return true
        end
    end
    return false
end

--- The skid has a measured service area instead of a vanilla physics trigger.
function M.getFieldServiceSkidArea(point)
    local station = point ~= nil and point.fieldServiceSkid or nil
    local stations = station ~= nil and getFieldServiceSkids() or nil
    if stations ~= nil and stations[station] and not station.isDeleted
        and station.rootNode ~= nil and station.rootNode ~= 0
        and ADS_FieldServiceSkid.isWorkshopActive(station) then
        if ADS_FieldServiceSkid.getWorkshopArea ~= nil then return ADS_FieldServiceSkid.getWorkshopArea(station) end
        return station.rootNode, ADS_Config.FIELD_SERVICE_SKID.WORKSHOP_RADIUS
    end
    return nil
end

--- The skid registers and unregisters its workshop site on both peers.
function M.invalidateFieldServiceSkidSites()
    if ADS_OwnWorkshop ~= nil then
        ADS_OwnWorkshop.invalidateSiteCache()
    end
    M.invalidateContexts()
end

--- The vehicle trigger node of a workshop point (building or carried).
function M.getSiteTriggerNode(point)
    if type(point) ~= "table" then
        return nil
    end
    return point.sellTriggerNode or point.vehicleTrigger
end

local function isWorkshopObject(value)
    return type(value) == "table" and type(value.vehicleShapesInRange) == "table"
        and M.getSiteTriggerNode(value) ~= nil
end

local function findCarriedWorkshop(vehicle)
    for key, spec in pairs(vehicle) do
        if type(key) == "string" and string.sub(key, 1, 5) == "spec_" and type(spec) == "table"
            and key ~= "spec_AdvancedDamageSystem" then
            if isWorkshopObject(spec) then
                return spec
            end
            for _, value in pairs(spec) do
                if isWorkshopObject(value) then
                    return value
                end
            end
        end
    end
    return nil
end

local function getCarriedWorkshop(vehicle)
    local cached = carriedWorkshops[vehicle]
    local now = g_time or 0
    if cached == nil or (cached.point == nil and now >= cached.retryAt) then
        cached = {point = findCarriedWorkshop(vehicle), retryAt = now + CARRIED_RETRY_MS}
        carriedWorkshops[vehicle] = cached
    end
    return cached.point
end

--- Whether a site owner is a vehicle that carries the workshop.
function M.isVehicleSite(owner)
    if owner == nil or owner.spec_workshop ~= nil then
        return false
    end
    local stations = getFieldServiceSkids()
    return (stations ~= nil and stations[owner] == true) or getCarriedWorkshop(owner) ~= nil
end

--- Workshops of the map: {owner, point}. Pass stationaryOnly to enumerate
--- building sites without scanning the vehicle fleet.
function M.getSites(stationaryOnly)
    local sites = {}
    local mission = g_currentMission
    local system = mission ~= nil and mission.placeableSystem or nil
    for _, placeable in pairs(system ~= nil and system.placeables or {}) do
        local spec = placeable.spec_workshop
        local point = spec ~= nil and spec.sellingPoint or nil
        if not placeable.isDeleted and point ~= nil and point.sellTriggerNode ~= nil then
            sites[#sites + 1] = {owner = placeable, point = point}
        end
    end
    if stationaryOnly then return sites end
    local vehicles = mission ~= nil and mission.vehicleSystem ~= nil and mission.vehicleSystem.vehicles or {}
    local fieldServiceSkids = getFieldServiceSkids()
    for _, vehicle in pairs(vehicles) do
        if type(vehicle) == "table" and not vehicle.isDeleted and vehicle.spec_workshop == nil
            and (fieldServiceSkids == nil or not fieldServiceSkids[vehicle]) then
            local point = getCarriedWorkshop(vehicle)
            if point ~= nil then
                sites[#sites + 1] = {owner = vehicle, point = point}
            end
        end
    end
    if fieldServiceSkids ~= nil then
        for station in pairs(fieldServiceSkids) do
            if not station.isDeleted and ADS_FieldServiceSkid.isWorkshopActive(station) then
                sites[#sites + 1] = {owner = station, point = getFieldServiceSkidPoint(station)}
            end
        end
    end
    return sites
end

--- Stable site key of a workshop building. A workshop carried by a vehicle
--- moves and has no key on the clients, so it has none: its type follows
--- the vanilla flags and cannot be overridden.
function M.getSiteKey(placeable)
    if placeable == nil or placeable.isDeleted or M.isVehicleSite(placeable) then
        return nil
    end
    if placeable.isPreplaced and placeable.preplacedIndex ~= nil then
        return "preplaced:" .. tostring(placeable.preplacedIndex)
    end
    if placeable.rootNode == nil or getWorldTranslation == nil then
        return nil
    end
    local x, y, z = getWorldTranslation(placeable.rootNode)
    local filename = string.match(placeable.configFileName or "", "[^/\\]+$") or "workshop"
    -- Decimetres absorb the float32 position precision of the vanilla stream.
    return string.format("%s:%.1f:%.1f:%.1f", filename, x, y, z)
end

function M.isVehicleInSellingPoint(point, vehicle)
    if point == nil or vehicle == nil or vehicle.isDeleted or point.isEnabled == false then
        return false
    end
    if point.fieldServiceSkid ~= nil then
        if vehicle == point.fieldServiceSkid or vehicle.rootNode == nil or vehicle.rootNode == 0 then
            return false
        end
        local node, radius = M.getFieldServiceSkidArea(point)
        if node == nil then
            return false
        end
        local x, y, z = getWorldTranslation(node)
        local distance = ADS_Utils.getDistanceToVehicleBounds(vehicle, x, y, z, true)
        return distance ~= nil and distance <= radius
    end
    local mission = g_currentMission
    local nodeToObject = mission ~= nil and mission.nodeToObject or {}
    local root = vehicle.rootVehicle or vehicle
    for shapeId in pairs(point.vehicleShapesInRange or {}) do
        if entityExists == nil or entityExists(shapeId) then
            local object = nodeToObject[shapeId]
            if object ~= nil and (object == vehicle or object == root
                or (object.rootVehicle ~= nil and object.rootVehicle == root)) then
                return true
            end
        end
    end
    return false
end

--- Find a physical workshop (a building or a carried one), optionally the
--- exact point that opened the UI. Used at menu open and state changes;
--- periodic own-site scans keep their cache.
function M.getWorkshopSite(vehicle, sellingPoint, siteKey)
    for _, site in ipairs(M.getSites()) do
        local point = site.point
        if site.owner ~= vehicle
            and (vehicle == nil or point.isEnabled ~= false)
            and (sellingPoint == nil or sellingPoint == point)
            and (siteKey == nil or M.getSiteKey(site.owner) == siteKey)
            and (vehicle == nil or M.isVehicleInSellingPoint(point, vehicle)) then
            return site.owner, point
        end
    end
    return nil
end

--- An override changes ADS only; the vanilla selling/buying permissions stay intact.
--- Without one, a vanilla mobile workshop a farm owns is its own mobile
--- workshop; a public one is the hired mobile workshop. A workshop carried by
--- a vehicle is mobile whatever its flags: the farm's own when it owns it.
function M.getSiteType(placeable, point)
    local types = AdvancedDamageSystem.WORKSHOP
    if M.isVehicleSite(placeable) then
        local owner = placeable.getOwnerFarmId ~= nil and placeable:getOwnerFarmId() or 0
        local spectator = FarmManager ~= nil and FarmManager.SPECTATOR_FARM_ID or 0
        if owner ~= nil and owner > 0 and owner ~= spectator then
            return types.OWN_MOBILE
        end
        return types.MOBILE
    end
    local key = M.getSiteKey(placeable)
    local record = key ~= nil and ADS_WorkshopState ~= nil
        and ADS_WorkshopState.get(M.SITE_TYPE_MODULE, key) or nil
    if record ~= nil and M.isSiteType(record.type) and M.isSiteTypeAllowed(point, record.type) then
        return record.type
    end
    if point ~= nil and point.mobileWorkshop then
        local owner = placeable ~= nil and placeable.getOwnerFarmId ~= nil and placeable:getOwnerFarmId() or 0
        local spectator = FarmManager ~= nil and FarmManager.SPECTATOR_FARM_ID or 0
        if owner ~= nil and owner > 0 and owner ~= spectator then
            return types.OWN_MOBILE
        end
        return types.MOBILE
    elseif point ~= nil and point.ownWorkshop then
        return types.OWN
    end
    return types.DEALER
end

local function hasRunningWorkshopOrder(vehicle)
    local order = ADS_Maintenance ~= nil and ADS_Maintenance.getWorkOrder(vehicle) or nil
    return order ~= nil
        and order.status == ADS_Maintenance.WORK_ORDER_STATUS.RUNNING
end

--- Public map buildings serve the visiting farm; owned sites serve their owner.
function M.isSiteAccessibleToFarm(placeable, farmId)
    if placeable == nil or placeable.isDeleted or farmId == nil or farmId <= 0 then
        return false
    end
    local owner = placeable.getOwnerFarmId ~= nil and placeable:getOwnerFarmId() or 0
    local stations = getFieldServiceSkids()
    if stations ~= nil and stations[placeable] then
        return owner == farmId and (FarmManager == nil or farmId ~= FarmManager.SPECTATOR_FARM_ID)
    end
    return owner == nil or owner <= 0 or owner == farmId
end

function M.isGuestWorkshopOpen(placeable, point)
    local key = M.getSiteKey(placeable)
    local owner = key ~= nil and placeable.getOwnerFarmId ~= nil and placeable:getOwnerFarmId() or nil
    if owner == nil or owner <= 0 or point == nil or point.isEnabled == false
        or ADS_WorkshopState == nil
        or M.getSiteType(placeable, point) ~= AdvancedDamageSystem.WORKSHOP.OWN then
        return false
    end
    local record = ADS_WorkshopState.get(M.SITE_TYPE_MODULE, key)
    return record ~= nil and record.guestFarmOwner == owner
end

--- Both UI and server validation use the same ownership and location rules.
function M.checkSiteTypeChange(vehicle, siteKey, farmId)
    if vehicle == nil or ADS_Maintenance.getVehicleSpec(vehicle) == nil
        or vehicle.getOwnerFarmId == nil or vehicle:getOwnerFarmId() ~= farmId then
        return false, "permissionDenied"
    end
    local placeable, point = M.getWorkshopSite(vehicle, nil, siteKey)
    if placeable == nil or M.getSiteKey(placeable) == nil then
        return false, "workshopNotInZone"
    end
    if not M.isSiteAccessibleToFarm(placeable, farmId) then
        return false, "permissionDenied"
    end
    -- Reclassifying an own building would remove its storage/staff location
    -- from work already in progress. Wait until every vehicle there is done.
    local nodeToObject = g_currentMission ~= nil and g_currentMission.nodeToObject or {}
    for shapeId in pairs(point.vehicleShapesInRange or {}) do
        local object = nodeToObject[shapeId]
        if hasRunningWorkshopOrder(object)
            or (object ~= nil and hasRunningWorkshopOrder(object.rootVehicle)) then
            return false, "workshopSiteBusy"
        end
    end
    return true, nil, placeable, point
end

--- Resolves the workshop type from the vanilla workshop screen. This is the
--- selling point is stored as owner by WorkshopScreen:setSellingPoint. This
--- is the only place that reads its isOwnWorkshop/isMobileWorkshop flags. The mobile
--- screen sets both flags, so isMobileWorkshop has to be checked first.
function M.detectWorkshopType(workshopScreen)
    if workshopScreen ~= nil then
        if workshopScreen.owner ~= nil then
            local placeable, point = M.getWorkshopSite(nil, workshopScreen.owner)
            if placeable ~= nil then
                return M.getSiteType(placeable, point)
            end
        end
        if workshopScreen.isMobileWorkshop then
            return AdvancedDamageSystem.WORKSHOP.MOBILE
        elseif workshopScreen.isOwnWorkshop then
            return AdvancedDamageSystem.WORKSHOP.OWN
        end
    end
    return AdvancedDamageSystem.WORKSHOP.DEALER
end

-- Location checks per canonical type: check(vehicle) returns ok, reason.
-- A workshop type bound to a place on the map registers one, so the server
-- accepts its orders only for a vehicle standing there (own workshop: C1).
local typeLocationChecks = {}

function M.registerTypeLocationCheck(typeId, check)
    if typeId == nil then
        return false
    end
    typeLocationChecks[typeId] = type(check) == "function" and check or nil
    return true
end

--- Whether the vehicle stands where the workshop type works (true without a
--- registered check or without a vehicle), and the reason when not.
function M.checkTypeLocation(typeId, vehicle)
    local check = typeLocationChecks[typeId]
    if check == nil or vehicle == nil then
        return true
    end
    return check(vehicle)
end

--- Server-side resolution of a client-requested workshop type. Returns the
--- canonical type id or nil with a reason code: the id must be valid and
--- submittable, and the vehicle must stand where the type works (a
--- registered location check, e.g. the own workshop area).
--- TODO(workshop-trust): dealer/mobile calls outside a classified building
--- still have no location check.
function M.resolveRequestedType(vehicle, requestedType, connection)
    local canonicalType = requestedType == nil and AdvancedDamageSystem.WORKSHOP.DEALER
        or M.normalizeType(requestedType)
    if canonicalType == nil then
        return nil, "invalidWorkshopType"
    end
    if not M.isSubmittable(canonicalType) then
        return nil, "workshopTypeNotSubmittable"
    end
    -- A stale client must refresh its quote after a building changes type.
    -- Existing orders keep their stored type; only new requests pass here.
    local placeable, point
    if vehicle ~= nil then
        placeable, point = M.getWorkshopSite(vehicle)
    end
    local key = placeable ~= nil and M.getSiteKey(placeable) or nil
    local record = key ~= nil and ADS_WorkshopState ~= nil
        and ADS_WorkshopState.get(M.SITE_TYPE_MODULE, key) or nil
    if requestedType == nil and record ~= nil and M.isSiteType(record.type) then
        canonicalType = M.getSiteType(placeable, point)
    end
    if record ~= nil and M.isSiteType(record.type) and M.isSiteType(canonicalType)
        and canonicalType ~= M.getSiteType(placeable, point) then
        return nil, "workshopTypeChanged"
    end
    local atPlace, placeReason = M.checkTypeLocation(canonicalType, vehicle)
    if not atPlace then
        return nil, placeReason or "workshopNotInZone"
    end
    return canonicalType
end

-- ==========================================================
--                    CONFIGURED TYPES
-- ==========================================================

-- The built-in workshop types come from the shared config so their balance
-- values live with the rest of the maintenance data.
local function registerConfiguredTypes()
    local configuredTypes = getWorkshopConfig() ~= nil
        and getWorkshopConfig().TYPES or nil
    for key, definition in pairs(configuredTypes or {}) do
        M.registerType(key, definition)
    end
end

registerConfiguredTypes()

-- ==========================================================
--                           MONEY
-- ==========================================================

local registeredMoneyTypes = {}

--- Registers an own mod money type (wages and other workshop expenses) via
--- the vanilla MoneyType mechanism and returns its id; nil when no vanilla
--- registration entry point is available. The vanilla money type list is
--- fixed once a mission is running, so this must run at mod load time (the
--- mod source block or the specialization registration), before any savegame
--- is opened. This mod deliberately registers no money type of its own yet.
function M.registerMoneyType(name, titleKey)
    if name == nil then
        return nil, "missingMoneyTypeName"
    end
    if registeredMoneyTypes[name] ~= nil then
        return registeredMoneyTypes[name]
    end
    local moneyType = nil
    if g_moneyTypeManager ~= nil and g_moneyTypeManager.registerMoneyType ~= nil then
        moneyType = g_moneyTypeManager:registerMoneyType(name, titleKey)
    elseif MoneyType ~= nil and MoneyType.register ~= nil then
        moneyType = MoneyType.register(name)
    elseif MoneyType ~= nil and MoneyType[name] ~= nil then
        moneyType = MoneyType[name]
    end
    if moneyType == nil then
        return nil, "moneyTypeRegistrationUnavailable"
    end
    registeredMoneyTypes[name] = moneyType
    return moneyType
end

--- Moves money on a farm account. Server only; moneyType defaults to
--- MoneyType.VEHICLE_RUNNING_COSTS and options is reserved for the expense
--- metadata of the later workshop mechanics. This is the single money entry
--- of the workshop paths (ADS_Maintenance.changeWorkOrderBalance delegates
--- to it).
function M.changeFarmBalance(farmId, amount, moneyType, options)
    if g_currentMission == nil
        or (g_currentMission.getIsServer ~= nil
            and not g_currentMission:getIsServer()) then
        return false, "serverOnly"
    end
    amount = tonumber(amount) or 0
    if amount == 0 then
        return true
    end
    local farm = g_farmManager ~= nil and g_farmManager.getFarmById ~= nil
        and g_farmManager:getFarmById(tonumber(farmId) or -1) or nil
    if farm == nil then
        return false, "farmNotFound"
    end
    if moneyType == nil and MoneyType ~= nil then
        moneyType = MoneyType.VEHICLE_RUNNING_COSTS
    end
    farm:changeBalance(amount, moneyType)
    if g_currentMission.addMoneyChange ~= nil then
        g_currentMission:addMoneyChange(amount, farmId, moneyType, true)
    end
    return true
end

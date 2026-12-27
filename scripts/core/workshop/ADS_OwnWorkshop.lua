ADS_OwnWorkshop = ADS_OwnWorkshop or {}

local M = ADS_OwnWorkshop

-- ==========================================================
--                       OWN WORKSHOP
-- ==========================================================
--
-- The own workshop does the work itself: its type pricing bills no labor
-- (ADS_Config WORKSHOP.TYPES.OWN.pricing), so the farm pays parts,
-- materials and shop supplies only. Built on the workshop API only
-- (ADS_Config.MAINTENANCE.OWN_WORKSHOP), for a workshop type with the
-- "workshopUpgrades" feature:
--   - a farm scoped state module holds the staff (one per profession, level
--     1-3), the equipment, the upgrade plan, the last paid month and the
--     vehicles in work (bays);
--   - player actions put hires, trainings and equipment purchases on the
--     plan (paid at once, done after their time, in parallel) and fire staff
--     (with a severance pay) or sell equipment right away;
--   - training and dismissal must match the player's quoted level and cost.
--     Earlier sales and dismissals remove their targets from the projection;
--   - unfinished plan items can be cancelled with a full refund, together
--     with the later trainings of the same profession. Other staff must
--     keep their mechanic and required equipment, even while paused;
--   - a modifier provider turns staff and equipment into work times, work
--     quality, working hours and price discounts; without them the workshop
--     is a garage: slow, by day, one vehicle at a time;
--   - a rule blocks the work the workshop cannot do yet and names the staff
--     level and the equipment it needs;
--   - a progress rule keeps an order waiting for a free bay, and a forecast
--     start delay estimates that wait;
--   - the server completes plan items, pays the monthly salaries and keeps
--     the bay list in step with the running orders;
--   - badges tell the player the free labor, the staff and the bays.
-- The player trigger also opens farm management without a vehicle; storage
-- is then resolved from the selected building rather than a vehicle's site.
-- Adjustable staff costs and equipment prices are rounded here for both the GUI
-- and server; the plan duration multiplier applies when each item starts.
-- Plan deadlines use the monotonic game day, so changing days per month
-- cannot extend or shorten an upgrade. Version 1 calendar deadlines are
-- migrated once; inflated legacy waits are capped at one item's duration.
-- With management disabled, effective staff/equipment are fully upgraded;
-- the purchased composition stays untouched. Plans pause using the optional
-- managementPausedAtHours in the shared save/network record; no wages accrue.
-- With Contractor staff enabled, the internal roster is preserved but has
-- no effects or wages. Only hire/training plans pause (staffPausedAtHours);
-- equipment keeps progressing. Overlapping pauses never shift a deadline twice.
-- Contractor staff come in whenever they are free, so the workshop then works
-- around the clock.
-- External staff are supplied through the versioned STAFF PROVIDER API below.
-- Its farm snapshots use the shared network codec but are not saved: the
-- provider owns people, qualifications and assignments and rebuilds them.
-- External qualifications use the same role effects and work requirements as
-- internal staff. Required trades may queue while their assigned person is
-- away; progress waits for that person. Reception/storekeeping bonuses apply
-- only while those workers are available; an assigned storekeeper also needs
-- the parts storage, as for hiring. The required-trade check holds execution
-- for either staff source. Started work keeps its bay, and every order keeps
-- the parts source chosen at its start, so support staff coming and going
-- never stops, re-sources or re-bills work in progress.
-- A hired storekeeper can sell removed parts immediately at their residual
-- value, with a level bonus; otherwise successful replacements return them.
-- The own mobile workshop (type OWN_MOBILE) is a second place of the same
-- farm workshop: the same staff, plan and settings, but no bays and the
-- tools of the mobile van (its type kit) instead of the bought equipment.
-- Staff and effects follow "workshopUpgrades" at both places; the
-- "workshopBuilding" feature marks the building with its bought equipment
-- and bays. Each staff member works in one place at a time (CREW below).

M.FREE_LABOR_FEATURE = "freeLabor"
M.UPGRADES_FEATURE = "workshopUpgrades"
M.BUILDING_FEATURE = "workshopBuilding"
M.STATE_MODULE = "ownWorkshop"
M.BAY_HOLD_LABEL = "ads_ws_hold_own_bay"

M.ACTION_START_PLAN = "ownWorkshopStartPlan"
M.ACTION_CANCEL_PLAN_ITEM = "ownWorkshopCancelPlanItem"
M.ACTION_SET_SETTING = "ownWorkshopSetSetting"

-- Workshop settings (management page). PARTS_SOURCE: whether the staff
-- with a storekeeper uses the workshop storage only, takes from storage first
-- and buys what is missing, or always buys new parts and materials; without a
-- storekeeper the storage is always used. USED_PARTS: whether the staff may
-- install used parts from the storage (none / any / >50% / >80%).
-- REMOVED_PARTS: keep the old items (default) or let the storekeeper sell them.
M.SETTINGS = {PARTS_SOURCE = "partsSource", USED_PARTS = "usedParts", REMOVED_PARTS = "removedParts"}
M.PARTS_SOURCES = {STORAGE = "storage", STORAGE_FIRST = "storageFirst", BUY = "buy"}
M.USED_PARTS = {NONE = "none", ANY = "any", ABOVE_50 = "above50", ABOVE_80 = "above80"}
M.NEW_PART_RESOURCE_TOLERANCE = 0.99
M.REMOVED_PARTS = {KEEP = "keep", SELL = "sell"}

M.PLAN_KINDS = {
    HIRE = "hire",
    TRAIN = "train",
    FIRE = "fire",
    BUY = "buy",
    SELL = "sell"
}

M.PLAN_STATUS = {
    RUNNING = "running",
    WAITING = "waiting"
}

M.ROLES = {
    MECHANIC = "mechanic",
    DIAGNOSTICIAN = "diagnostician",
    RECEPTIONIST = "receptionist",
    STOREKEEPER = "storekeeper",
    BODYWORKER = "bodyworker"
}

M.EQUIPMENT = {
    LIFT = "lift",
    CRANE = "crane",
    DIAGNOSTIC_BENCH = "diagnosticBench",
    PARTS_STORAGE = "partsStorage",
    PAINT_BOOTH = "paintBooth",
    MACHINING_SHOP = "machiningShop",
    WELDING_STATION = "weldingStation"
}

M.MAX_LEVEL = 3
M.STAFF_API_VERSION = 1
M.STAFF_STATE_MODULE = "ownWorkshopStaff"
M.STAFF_STATUSES = {
    AVAILABLE = "available", WORKING = "working", SICK = "sick",
    HOLIDAY = "holiday", TRAINING = "training", UNAVAILABLE = "unavailable"
}

local SCAN_INTERVAL_MS = 1000

-- ==========================================================
--                          CONFIG
-- ==========================================================

local function getConfig()
    return ADS_Config.MAINTENANCE.OWN_WORKSHOP or {}
end

local function isEnabled()
    return getConfig().ENABLED ~= false
end

function M.isManagementEnabled()
    return getConfig().MANAGEMENT_ENABLED ~= false
end

function M.isContractorInstalled()
    return g_modIsLoaded ~= nil and g_modIsLoaded.FS25_TheContractor == true
end

function M.isContractorStaffEnabled()
    return M.isManagementEnabled() and M.isContractorInstalled()
        and getConfig().CONTRACTOR_STAFF_ENABLED ~= false
end

function M.isInternalStaffEnabled()
    return M.isManagementEnabled() and not M.isContractorStaffEnabled()
end

function M.isStaffPlanItem(item)
    return item.kind == M.PLAN_KINDS.HIRE or item.kind == M.PLAN_KINDS.TRAIN
        or item.kind == M.PLAN_KINDS.FIRE
end

local function hasUpgrades(ctx)
    return isEnabled() and ADS_Workshop.hasFeature(ctx, M.UPGRADES_FEATURE)
end

-- The bought equipment and the bays belong to the own workshop building;
-- the own mobile workshop works with its van kit and has no bays.
local function hasBuilding(ctx)
    return hasUpgrades(ctx) and ADS_Workshop.hasFeature(ctx, M.BUILDING_FEATURE)
end

--- Whether a workshop type is a place of the farm workshop (its staff and
--- bays): the own workshop and the own mobile workshop.
function M.isStaffType(typeOrKey)
    local definition = ADS_Workshop.getType(typeOrKey)
    return definition ~= nil and definition.features[M.UPGRADES_FEATURE] == true
end

function M.getRoleConfig(role)
    return (getConfig().STAFF or {})[role]
end

function M.getEquipmentConfig(equipmentId)
    return (getConfig().EQUIPMENT or {})[equipmentId]
end

--- Profession ids in display order.
function M.getRoles()
    return M.getSortedIds(getConfig().STAFF)
end

--- Equipment ids in display order.
function M.getEquipmentIds()
    return M.getSortedIds(getConfig().EQUIPMENT)
end

function M.getSortedIds(definitions)
    local ids = {}
    for id in pairs(definitions or {}) do
        ids[#ids + 1] = id
    end
    table.sort(ids, function(first, second)
        local firstOrder = tonumber(definitions[first].order) or 0
        local secondOrder = tonumber(definitions[second].order) or 0
        if firstOrder ~= secondOrder then
            return firstOrder < secondOrder
        end
        return first < second
    end)
    return ids
end

-- Value of a level table: index 1 holds level 0 (no one hired).
local function getLevelValue(values, level, default)
    local value = type(values) == "table" and values[(tonumber(level) or 0) + 1] or nil
    if value == nil then
        return default
    end
    return value
end

-- Salaries and training share one multiplier and rounding rule.
local function getStaffCost(baseCost)
    local cost = math.max(tonumber(baseCost) or 0, 0)
    return math.floor(cost * (tonumber(getConfig().SALARY_MULTIPLIER) or 1) / 10 + 0.5) * 10
end

--- Monthly salary of a profession at a level (0 when no one is hired).
function M.getSalary(role, level)
    level = tonumber(level) or 0
    local config = M.getRoleConfig(role)
    if config == nil or level <= 0 then
        return 0
    end
    return getStaffCost(config.SALARY ~= nil and config.SALARY[level])
end

--- Cost of the training to a level (2 or 3).
function M.getTrainingCost(role, level)
    local config = M.getRoleConfig(role)
    local costs = config ~= nil and config.TRAINING_COST or nil
    return getStaffCost(costs ~= nil and costs[(tonumber(level) or 0) - 1])
end

--- Tools the bought equipment adds to the workshop kit (F1): a set
--- {[toolId] = true} (ADS_Workshop.TOOLS).
function M.getEquipmentTools(record)
    local tools = {}
    for _, equipmentId in ipairs(M.getEquipmentIds()) do
        if M.hasEquipment(record, equipmentId) then
            local config = M.getEquipmentConfig(equipmentId) or {}
            for _, tool in ipairs(config.TOOLS or {}) do
                tools[tool] = true
            end
        end
    end
    return tools
end

function M.getEquipmentPrice(equipmentId)
    local config = M.getEquipmentConfig(equipmentId)
    local price = math.max(tonumber(config ~= nil and config.PRICE) or 0, 0)
    return math.floor(price * (tonumber(getConfig().EQUIPMENT_PRICE_MULTIPLIER) or 1) / 100 + 0.5) * 100
end

local function getMoneyType(kind)
    if MoneyType == nil then
        return nil
    end
    if kind == "salary" then
        return MoneyType.WORKER_WAGES or MoneyType.VEHICLE_RUNNING_COSTS
    end
    return MoneyType.OTHER or MoneyType.VEHICLE_RUNNING_COSTS
end

-- ==========================================================
--                         PLAN TIME
-- ==========================================================

--- Time a plan item takes in game hours.
function M.getItemHours(item)
    local config = getConfig()
    local hours = config.INSTALL_HOURS
    if item.kind == M.PLAN_KINDS.HIRE then
        hours = config.HIRE_HOURS
    elseif item.kind == M.PLAN_KINDS.TRAIN then
        hours = config.TRAINING_HOURS
    end
    return math.max(tonumber(hours) or 0, 0) * (tonumber(config.UPGRADE_TIME_MULTIPLIER) or 1)
end

--- Elapsed game hours for upgrade plans, independent of calendar length.
function M.getPlanAbsoluteHours()
    return ADS_Workshop.getAbsoluteHours()
end

-- ==========================================================
--                           STATE
-- ==========================================================

ADS_WorkshopState.registerModule(M.STATE_MODULE, {
    scope = ADS_WorkshopState.SCOPES.FARM,
    version = 2,
    createDefault = function()
        return {staff = {}, equipment = {}, plan = {}, nextPlanId = 1, bays = {}}
    end,
    migrate = function(data, fromVersion)
        if fromVersion < 2 then
            local calendarNow = ADS_Workshop.getCalendarHours()
            local planNow = M.getPlanAbsoluteHours()
            for _, item in ipairs(data.plan or {}) do
                if item.status == M.PLAN_STATUS.RUNNING then
                    -- Old saves have no start time or calendar history. Keep
                    -- a normal remainder; an inflated wait cannot be recovered
                    -- exactly and must not exceed a full item at current settings.
                    local remaining = math.clamp((tonumber(item.untilHours) or calendarNow)
                        - calendarNow, 0, M.getItemHours(item))
                    item.untilHours = planNow + remaining
                end
            end
        end
        return data
    end
})

--- Upgrade record of a farm (read only): staff[role] = level,
--- equipment[id] = true, plan = items, paidMonth, bays = vehicle ids,
--- orderParts[vehicle id] = {id = work order id, storage = parts from storage}.
--- Optional managementPausedAtHours/staffPausedAtHours preserve plan remainders.
function M.getRecord(farmId)
    if farmId == nil then
        return {staff = {}, equipment = {}, plan = {}, bays = {}}
    end
    return ADS_WorkshopState.get(M.STATE_MODULE, farmId) or {}
end

local function getContextRecord(ctx)
    return ADS_WorkshopState.getForContext(ctx, M.STATE_MODULE) or {}
end

local function getStoredStaffLevel(record, role)
    return math.clamp(math.floor(tonumber(record ~= nil and record.staff ~= nil
        and record.staff[role]) or 0), 0, M.MAX_LEVEL)
end

--- Effective qualification. External staff require the farm id; includeUnavailable
--- is for employment/capability checks and quotes for work that must wait for its trade.
function M.getStaffLevel(record, role, farmId, includeUnavailable)
    if not M.isManagementEnabled() and M.getRoleConfig(role) ~= nil then
        return M.MAX_LEVEL
    end
    if M.isContractorStaffEnabled() then
        local worker = farmId ~= nil and M.getExternalStaff(farmId, role) or nil
        if worker == nil or not (worker.available or includeUnavailable == true) then
            return 0
        end
        -- The internal plan cannot hire this profession without its equipment
        -- (F2); an assigned person likewise works only once it is installed.
        local required = (M.getRoleConfig(role) or {}).REQUIRES_EQUIPMENT
        if required ~= nil and not M.hasEquipment(record, required) then
            return 0
        end
        return worker.level
    end
    return getStoredStaffLevel(record, role)
end

function M.hasEquipment(record, equipmentId)
    if not M.isManagementEnabled() and M.getEquipmentConfig(equipmentId) ~= nil then
        return true
    end
    return record ~= nil and record.equipment ~= nil
        and record.equipment[equipmentId] == true
end

--- Whether the own workshop of the context has a piece of equipment; true
--- outside an own workshop building, where the place brings its own.
function M.contextHasEquipment(ctx, equipmentId)
    if not hasBuilding(ctx) then
        return true
    end
    return M.hasEquipment(getContextRecord(ctx), equipmentId)
end

--- The profession hired only with this equipment, or nil (F2).
function M.getRoleRequiringEquipment(equipmentId)
    for _, role in ipairs(M.getRoles()) do
        if (M.getRoleConfig(role) or {}).REQUIRES_EQUIPMENT == equipmentId then
            return role
        end
    end
    return nil
end

--- Monthly salary of all hired staff.
function M.getMonthlySalary(record)
    if not M.isInternalStaffEnabled() then
        return 0
    end
    local total = 0
    for _, role in ipairs(M.getRoles()) do
        total = total + M.getSalary(role, M.getStaffLevel(record, role))
    end
    return total
end

--- People employed in the workshop. Contractor staff count while assigned,
--- also when absent or missing their equipment, matching the staff cards.
function M.getStaffCount(record, farmId)
    local external = M.isContractorStaffEnabled()
    local count = 0
    for _, role in ipairs(M.getRoles()) do
        local employed
        if external then
            employed = farmId ~= nil and M.getExternalStaff(farmId, role) ~= nil
        else
            employed = M.getStaffLevel(record, role, farmId, true) > 0
        end
        if employed then
            count = count + 1
        end
    end
    return count
end

--- Vehicles the workshop works on at the same time.
function M.getBayCount(record, farmId)
    local config = M.getRoleConfig(M.ROLES.RECEPTIONIST) or {}
    return math.max(math.floor(tonumber(getLevelValue(
        config.BAYS,
        M.getStaffLevel(record, M.ROLES.RECEPTIONIST, farmId),
        1
    )) or 1), 1)
end

local function updateRecord(farmId, mutate)
    return ADS_WorkshopState.update(M.STATE_MODULE, farmId, function(data)
        data.staff = data.staff or {}
        data.equipment = data.equipment or {}
        data.plan = data.plan or {}
        data.bays = data.bays or {}
        data.nextPlanId = data.nextPlanId or 1
        mutate(data)
    end)
end

-- ==========================================================
--                          EFFECTS
-- ==========================================================

local TRADES = ADS_Workshop.TRADES

local function getRoleValue(record, role, key, default, farmId)
    local config = M.getRoleConfig(role) or {}
    -- A trade's work is held until its specialist returns, so quote that
    -- person's qualification. Optional support staff contribute only while free.
    local requiredTrade = role == M.ROLES.MECHANIC or role == M.ROLES.DIAGNOSTICIAN or role == M.ROLES.BODYWORKER
    return getLevelValue(config[key], M.getStaffLevel(record, role, farmId, requiredTrade), default)
end

ADS_Workshop.registerModifierProvider(M.STATE_MODULE, function(ctx)
    if not hasUpgrades(ctx) then
        return {}
    end
    local record = getContextRecord(ctx)
    local roles = M.ROLES
    -- The reception speeds up every work of the workshop (F2).
    local reception = tonumber(getRoleValue(record, roles.RECEPTIONIST, "DURATION", 1, ctx.farmId)) or 1
    local function trade(tradeId, role)
        return {param = "tradeDurationMultiplier", category = tradeId, op = "mul",
            value = (tonumber(getRoleValue(record, role, "DURATION", 1, ctx.farmId)) or 1) * reception}
    end
    local effects = {
        -- The mechanic: mechanical work and the replacement of electrical
        -- parts (their trade is mechanical, ADS_Maintenance); the
        -- diagnostician: inspections and the repair of electronics.
        trade(TRADES.MECHANICAL, roles.MECHANIC),
        trade(TRADES.ELECTRICAL, roles.DIAGNOSTICIAN),
        trade(TRADES.DIAGNOSTICS, roles.DIAGNOSTICIAN),
        trade(TRADES.BODY, roles.BODYWORKER),
        -- The bodyworker paints for a share of the dealer price (F3).
        {param = "repaintPriceMultiplier", op = "set",
            value = tonumber(getRoleValue(record, roles.BODYWORKER, "REPAINT_PRICE", 1, ctx.farmId)) or 1},
        {param = "installDefectMultiplier", op = "set",
            value = getRoleValue(record, roles.MECHANIC, "INSTALL_DEFECT_MULTIPLIER", 1, ctx.farmId)}
    }
    -- A skilled repair restores some resource of the component (F2); the
    -- same specialist decides the poor repair chance (F2b).
    for tradeId, role in pairs({[TRADES.MECHANICAL] = roles.MECHANIC, [TRADES.ELECTRICAL] = roles.DIAGNOSTICIAN}) do
        effects[#effects + 1] = {param = "repairDefectMultiplier", category = tradeId, op = "set",
            value = tonumber(getRoleValue(record, role, "INSTALL_DEFECT_MULTIPLIER", 1, ctx.farmId)) or 1}
        local restore = getRoleValue(record, role, "REPAIR_RESTORE", false, ctx.farmId)
        if type(restore) == "table" then
            effects[#effects + 1] = {param = "repairRestoreMin", category = tradeId, op = "set",
                value = tonumber(restore[1]) or 0}
            effects[#effects + 1] = {param = "repairRestoreMax", category = tradeId, op = "set",
                value = tonumber(restore[2]) or tonumber(restore[1]) or 0}
        end
    end
    -- The bought equipment adds its tools to the kit (F1), in the building only.
    if hasBuilding(ctx) then
        for tool in pairs(M.getEquipmentTools(record)) do
            effects[#effects + 1] = {param = "tool", category = tool, op = "set", value = true}
        end
    end
    -- The storekeeper buys the parts cheaper.
    local discount = math.clamp(tonumber(getRoleValue(
        record, roles.STOREKEEPER, "PART_DISCOUNT", 0, ctx.farmId)) or 0, 0, 1)
    if discount > 0 then
        effects[#effects + 1] = {param = "partPriceMultiplier", op = "mul", value = 1 - discount}
    end
    -- Contractor owns its people's time: they come in whenever they are free,
    -- day or night, so the workshop has no working hours of its own.
    if M.isContractorStaffEnabled() then
        effects[#effects + 1] = {feature = "roundTheClock", op = "enable"}
    end
    return {{id = "ownWorkshopUpgrades", source = M.STATE_MODULE, priority = 10, effects = effects}}
end)

-- ==========================================================
--                       WORK ACCESS
-- ==========================================================

-- What a work needs from the own workshop: {role, level, equipment} (F2).
-- The mechanic opens every work but the repair of electronics; the
-- diagnostician the complete inspection, tuning and the electronics repair;
-- the bodyworker the body works. The tools of component work are checked by
-- the generic tools rule (F1); the complete inspection, tuning and the
-- repaint keep their equipment here.
local function getWorkNeed(vehicle, procedure, requirements)
    local serviceClass = requirements.serviceClass
    local operation = requirements.operation
    local trade = requirements.trade
    local roles = M.ROLES
    if serviceClass == "inspection"
        and operation == "inspection:" .. tostring(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS) then
        return {role = roles.DIAGNOSTICIAN, level = 1, equipment = M.EQUIPMENT.DIAGNOSTIC_BENCH}
    end
    if trade == TRADES.BODY then
        local definition = procedure ~= nil
            and ADS_Maintenance.getAdditionalWorkDefinition(procedure.targetId) or nil
        if definition ~= nil and definition.repaintsVehicle == true then
            return {role = roles.BODYWORKER, level = 1, equipment = M.EQUIPMENT.PAINT_BOOTH}
        end
        return {role = roles.BODYWORKER, level = 1}
    end
    if serviceClass == "additionalWork" and trade == TRADES.MECHANICAL then
        return {role = roles.MECHANIC, level = 1}
    end
    if serviceClass == "additionalWork" then
        return {role = roles.DIAGNOSTICIAN, level = 1, equipment = M.EQUIPMENT.DIAGNOSTIC_BENCH}
    end
    if trade == TRADES.ELECTRICAL and operation == "repair" then
        return {role = roles.DIAGNOSTICIAN, level = 1}
    end
    return {role = roles.MECHANIC, level = 1}
end

M.getWorkNeed = getWorkNeed

ADS_Workshop.registerRule(M.STATE_MODULE, {priority = 45, check = function(ctx, vehicle, procedure, requirements)
    if not hasUpgrades(ctx) or requirements == nil then
        return true
    end
    -- Without staff the workshop does nothing (C2): the simple work the
    -- garage used to do needs a mechanic.
    local need = getWorkNeed(vehicle, procedure, requirements)
        or {role = M.ROLES.MECHANIC, level = 1}
    local record = getContextRecord(ctx)
    local hasStaff = M.getStaffLevel(record, need.role, ctx.farmId, true) >= need.level
    -- Away from the building the van's equipment level and kit already
    -- refuse the work that needs bought equipment (complete inspection,
    -- tuning, repaint): only the staff is checked here.
    local hasEquipment = need.equipment == nil or not hasBuilding(ctx)
        or M.hasEquipment(record, need.equipment)
    if hasStaff and hasEquipment then
        return true
    end
    local roleName = "$l10n_ads_own_staff_" .. need.role
    local equipmentName = need.equipment ~= nil and ("$l10n_ads_own_equipment_" .. need.equipment) or nil
    if not hasStaff and not hasEquipment then
        return false, "ownNeedsStaffAndEquipment", {roleName, need.level, equipmentName}
    elseif not hasStaff then
        return false, "ownNeedsStaff", {roleName, need.level}
    end
    return false, "ownNeedsEquipment", {equipmentName}
end})

-- What the current work of an order needs from the staff (getWorkNeed of
-- its first procedure), or nil.
local function getOrderNeed(vehicle, workOrder)
    local procedure = workOrder ~= nil and (workOrder.procedures or {})[1] or nil
    if procedure == nil then return nil end
    local handler = ADS_Maintenance.getProcedureTypeHandler(procedure.type)
    if handler == nil or handler.getRequirements == nil then return nil end
    local requirements = handler.getRequirements(vehicle, procedure) or {}
    return getWorkNeed(vehicle, procedure, requirements)
end

-- Keep the existing profession requirements during execution as well as
-- quoting, whatever the staff source: an order started with Contractor
-- staff can continue after switching back to an ADS roster without that
-- trade. An absent trade holds its operation; optional support staff do not.
-- Forced completion (ignoreSchedule) is never held, like the parts rules.
ADS_Workshop.registerProgressRule("ownWorkshopStaff", {priority = 20, check = function(ctx, vehicle, workOrder, options)
    if not hasUpgrades(ctx) or (type(options) == "table" and options.ignoreSchedule == true) then
        return true
    end
    local need = getOrderNeed(vehicle, workOrder)
    if need == nil then return true end
    if M.getStaffLevel(getContextRecord(ctx), need.role, ctx.farmId) >= need.level then return true end
    return false, "ownWorkshopStaffUnavailable", {labelKey = "ads_ws_hold_own_" .. need.role}
end})

-- ==========================================================
--                        UPGRADE PLAN
-- ==========================================================

-- Staff and equipment as they will be once the whole plan is done.
local function getProjection(record)
    local projection = {staff = {}, equipment = {}, roleBusy = {}, equipmentBusy = {}}
    for _, role in ipairs(M.getRoles()) do
        -- Keep equipment dependencies of the saved roster while it is paused.
        projection.staff[role] = getStoredStaffLevel(record, role)
    end
    for _, equipmentId in ipairs(M.getEquipmentIds()) do
        projection.equipment[equipmentId] = M.hasEquipment(record, equipmentId)
    end
    for _, item in ipairs(record.plan or {}) do
        if item.kind == M.PLAN_KINDS.HIRE then
            projection.staff[item.target] = 1
            projection.roleBusy[item.target] = true
        elseif item.kind == M.PLAN_KINDS.TRAIN then
            projection.staff[item.target] = math.max(projection.staff[item.target] or 0,
                tonumber(item.level) or 0)
            projection.roleBusy[item.target] = true
        elseif item.kind == M.PLAN_KINDS.BUY then
            projection.equipment[item.target] = true
            projection.equipmentBusy[item.target] = true
        end
    end
    return projection
end

local function needsStaffQuote(kind)
    return kind == M.PLAN_KINDS.TRAIN or kind == M.PLAN_KINDS.FIRE
end

--- Checks plan items against the farm record and prices them. Returns ok,
--- reason, reasonArgs, priced items {kind, target, level, cost}, the total
--- cost (negative for a sale) and the projected staff and equipment once
--- the plan and the items are done. allowEmpty accepts an empty item list
--- (the window prices its plan cart with it). Player actions require the
--- confirmed staff quote, unlike previews and trusted server commands.
function M.priceItems(record, items, allowEmpty, requireStaffQuote)
    if not M.isManagementEnabled() then
        return false, "ownPlanInvalid"
    end
    if type(items) ~= "table" or (#items == 0 and allowEmpty ~= true) then
        return false, "ownPlanEmpty"
    end
    local projection = getProjection(record)
    local priced = {}
    local total = 0
    -- The mechanic is hired first (C2): other professions only once a
    -- mechanic works here or is hired in the same plan.
    local hiresMechanic = false
    for _, item in ipairs(items) do
        if type(item) == "table" and item.kind == M.PLAN_KINDS.HIRE and item.target == M.ROLES.MECHANIC then
            hiresMechanic = true
            break
        end
    end
    for _, item in ipairs(items) do
        local kind = type(item) == "table" and item.kind or nil
        local target = type(item) == "table" and item.target or nil
        local entry = {kind = kind, target = target, cost = 0}
        if kind == M.PLAN_KINDS.HIRE or kind == M.PLAN_KINDS.TRAIN or kind == M.PLAN_KINDS.FIRE then
            if not M.isInternalStaffEnabled() then
                return false, "ownStaffManagedByContractor"
            end
            if M.getRoleConfig(target) == nil then
                return false, "ownPlanInvalid"
            end
            local level = projection.staff[target] or 0
            if kind == M.PLAN_KINDS.HIRE then
                if level > 0 then
                    return false, "ownPlanAlreadyHired"
                end
                -- A dismissal earlier in this cart may have removed the mechanic.
                if target ~= M.ROLES.MECHANIC and not hiresMechanic
                    and (projection.staff[M.ROLES.MECHANIC] or 0) <= 0 then
                    return false, "ownPlanNeedsMechanic"
                end
                -- A profession may need equipment to be hired (the
                -- storekeeper the parts storage, F2).
                local required = (M.getRoleConfig(target) or {}).REQUIRES_EQUIPMENT
                if required ~= nil and not projection.equipment[required] then
                    return false, "ownPlanNeedsEquipment", {"$l10n_ads_own_equipment_" .. required}
                end
                projection.staff[target] = 1
                projection.roleBusy[target] = true
                entry.level = 1
            elseif kind == M.PLAN_KINDS.TRAIN then
                if level <= 0 then
                    return false, "ownPlanNotHired"
                elseif level >= M.MAX_LEVEL then
                    return false, "ownPlanMaxLevel"
                end
                entry.level = level + 1
                entry.cost = M.getTrainingCost(target, entry.level)
                projection.staff[target] = entry.level
                projection.roleBusy[target] = true
            else
                -- Firing needs a hired employee whose plan is done.
                local current = M.getStaffLevel(record, target)
                if current <= 0 or level <= 0 then
                    return false, "ownPlanNotHired"
                elseif projection.roleBusy[target] then
                    return false, "ownPlanRoleBusy"
                end
                -- The mechanic leaves last: the others work under him.
                if target == M.ROLES.MECHANIC then
                    local others = {}
                    for _, role in ipairs({M.ROLES.DIAGNOSTICIAN, M.ROLES.RECEPTIONIST,
                        M.ROLES.STOREKEEPER, M.ROLES.BODYWORKER}) do
                        if (projection.staff[role] or 0) > 0 then
                            others[#others + 1] = "$l10n_ads_own_staff_" .. role
                        end
                    end
                    if #others > 0 then
                        return false, "ownPlanMechanicLast", {table.concat(others, ", ")}
                    end
                end
                entry.level = current
                entry.cost = M.getSalary(target, current)
                    * math.max(tonumber(getConfig().SEVERANCE_MONTHS) or 0, 0)
                projection.staff[target] = 0
            end
            if needsStaffQuote(kind) and (requireStaffQuote or item.level ~= nil or item.cost ~= nil)
                and (item.level ~= entry.level or item.cost ~= entry.cost) then
                return false, "ownPlanChanged"
            end
        elseif kind == M.PLAN_KINDS.BUY or kind == M.PLAN_KINDS.SELL then
            if M.getEquipmentConfig(target) == nil then
                return false, "ownPlanInvalid"
            end
            if kind == M.PLAN_KINDS.BUY then
                if projection.equipment[target] then
                    return false, "ownPlanAlreadyOwned"
                end
                entry.cost = M.getEquipmentPrice(target)
                projection.equipment[target] = true
                projection.equipmentBusy[target] = true
            else
                if not projection.equipment[target] or projection.equipmentBusy[target] then
                    return false, "ownPlanNotOwned"
                end
                -- Staff that needs this equipment is let go first.
                local dependent = M.getRoleRequiringEquipment(target)
                if dependent ~= nil and (projection.staff[dependent] or 0) > 0 then
                    return false, "ownPlanNeedsFire", {"$l10n_ads_own_staff_" .. dependent}
                end
                entry.cost = -M.getEquipmentPrice(target)
                    * math.clamp(tonumber(getConfig().EQUIPMENT_SELL_REFUND) or 0, 0, 1)
                projection.equipment[target] = false
            end
        else
            return false, "ownPlanInvalid"
        end
        priced[#priced + 1] = entry
        total = total + entry.cost
    end
    return true, nil, nil, priced, total, projection
end

local function getFarmMoney(farmId)
    local farm = g_farmManager ~= nil and g_farmManager.getFarmById ~= nil
        and g_farmManager:getFarmById(farmId) or nil
    return farm ~= nil and tonumber(farm.money) or nil
end

-- A training starts once the employee holds the level below it and no
-- other plan item of the profession runs.
local function canStartItem(data, item)
    if M.isStaffPlanItem(item) and not M.isInternalStaffEnabled() then
        return false
    end
    if item.kind ~= M.PLAN_KINDS.TRAIN then
        return true
    end
    if M.getStaffLevel(data, item.target) ~= (tonumber(item.level) or 0) - 1 then
        return false
    end
    for _, other in ipairs(data.plan or {}) do
        if other ~= item and other.target == item.target
            and other.status == M.PLAN_STATUS.RUNNING then
            return false
        end
    end
    return true
end

local function startItem(item, now)
    item.status = M.PLAN_STATUS.RUNNING
    item.untilHours = now + M.getItemHours(item)
end

-- Repeat only while an item completed: instant hire/training chains finish
-- in the same state update, without waiting for another periodic scan.
local function advancePlan(data, now)
    local completed
    repeat
        completed = false
        local kept = {}
        for _, item in ipairs(data.plan) do
            if item.status == M.PLAN_STATUS.WAITING and canStartItem(data, item) then
                startItem(item, now)
            end
            if item.status == M.PLAN_STATUS.RUNNING
                and (not M.isStaffPlanItem(item) or M.isInternalStaffEnabled())
                and (tonumber(item.untilHours) or 0) <= now then
                if item.kind == M.PLAN_KINDS.HIRE then
                    data.staff[item.target] = 1
                elseif item.kind == M.PLAN_KINDS.TRAIN then
                    data.staff[item.target] = math.max(M.getStaffLevel(data, item.target),
                        tonumber(item.level) or 0)
                elseif item.kind == M.PLAN_KINDS.BUY then
                    data.equipment[item.target] = true
                end
                completed = true
            else
                kept[#kept + 1] = item
            end
        end
        data.plan = kept
    until not completed
end

ADS_WorkshopState.registerAction(M.ACTION_START_PLAN, {
    permission = "farmManager",
    validate = function(context, payload)
        if not isEnabled() or not M.isManagementEnabled() then
            return false, "ownPlanInvalid"
        end
        local ok, reason, reasonArgs, _, total = M.priceItems(
            M.getRecord(context.farmId), payload ~= nil and payload.items or nil,
            false, context.isServerAction ~= true)
        if not ok then
            return false, reason, reasonArgs
        end
        local money = getFarmMoney(context.farmId)
        if total > 0 and money ~= nil and money < total then
            return false, "insufficientFunds"
        end
        return true
    end,
    apply = function(context, payload)
        local farmId = context.farmId
        local ok, reason, _, priced = M.priceItems(M.getRecord(farmId), payload.items,
            false, context.isServerAction ~= true)
        if not ok then
            return false, reason
        end
        local now = M.getPlanAbsoluteHours()
        local updated, updateReason = updateRecord(farmId, function(data)
            for _, entry in ipairs(priced) do
                if entry.kind == M.PLAN_KINDS.FIRE then
                    data.staff[entry.target] = nil
                elseif entry.kind == M.PLAN_KINDS.SELL then
                    data.equipment[entry.target] = nil
                else
                    local item = {
                        id = data.nextPlanId,
                        kind = entry.kind,
                        target = entry.target,
                        level = entry.level,
                        cost = entry.cost,
                        status = M.PLAN_STATUS.WAITING
                    }
                    data.nextPlanId = data.nextPlanId + 1
                    data.plan[#data.plan + 1] = item
                    if canStartItem(data, item) then
                        startItem(item, now)
                    end
                end
            end
            advancePlan(data, now)
        end)
        if not updated then
            return false, updateReason
        end
        -- Money moves after the state accepted the plan.
        for _, entry in ipairs(priced) do
            if entry.cost ~= 0 then
                ADS_Workshop.changeFarmBalance(farmId, -entry.cost,
                    getMoneyType(entry.kind == M.PLAN_KINDS.FIRE and "salary" or "upgrade"))
            end
        end
        return true
    end
})

-- Check only dependencies of the item being removed. Repricing the rest
-- would reject old paid quotes, paused staff and unrelated legacy entries.
-- The third return value names the action the manager needs to take first.
function M.canCancelPlanItem(record, id)
    if not M.isManagementEnabled() then
        return false, "ownPlanInvalid"
    end
    local item
    for _, candidate in ipairs(record.plan or {}) do
        if candidate.id == id then
            item = candidate
            break
        end
    end
    if item == nil then
        return false, "ownPlanItemNotFound"
    end
    if M.isStaffPlanItem(item) and not M.isInternalStaffEnabled() then
        return false, "ownStaffManagedByContractor"
    end
    local mechanic = item.kind == M.PLAN_KINDS.HIRE and item.target == M.ROLES.MECHANIC
    if mechanic or item.kind == M.PLAN_KINDS.BUY then
        for _, role in ipairs(M.getRoles()) do
            if (mechanic and role ~= M.ROLES.MECHANIC)
                or (not mechanic and M.getRoleConfig(role).REQUIRES_EQUIPMENT == item.target) then
                for _, other in ipairs(record.plan) do
                    if other.target == role and M.isStaffPlanItem(other) then
                        return false, "ownPlanDependency", other
                    end
                end
                -- A later hire can finish first if the duration setting changed.
                if getStoredStaffLevel(record, role) > 0 then
                    return false, "ownPlanDependency", {kind = M.PLAN_KINDS.FIRE, target = role}
                end
            end
        end
    end
    return true
end

-- Waiting and running items refund their original payment, including any
-- queued training of the same profession that would lose a prerequisite.
ADS_WorkshopState.registerAction(M.ACTION_CANCEL_PLAN_ITEM, {
    permission = "farmManager",
    validate = function(context, payload)
        return M.canCancelPlanItem(M.getRecord(context.farmId), tonumber(payload ~= nil and payload.id))
    end,
    apply = function(context, payload)
        local farmId = context.farmId
        local id = tonumber(payload.id)
        local refund = 0
        local updated, reason = updateRecord(farmId, function(data)
            local cancelled = nil
            for _, item in ipairs(data.plan) do
                if item.id == id then
                    cancelled = item
                    break
                end
            end
            if cancelled == nil then
                return
            end
            local kept = {}
            for _, item in ipairs(data.plan) do
                local dependent = item.target == cancelled.target
                    and item.kind == M.PLAN_KINDS.TRAIN
                    and item.status == M.PLAN_STATUS.WAITING
                    and (tonumber(item.level) or 0) >= (tonumber(cancelled.level) or 0)
                if item == cancelled or dependent then
                    refund = refund + (tonumber(item.cost) or 0)
                else
                    kept[#kept + 1] = item
                end
            end
            data.plan = kept
        end)
        if not updated then
            return false, reason
        end
        if refund ~= 0 then
            ADS_Workshop.changeFarmBalance(farmId, refund, getMoneyType("upgrade"))
        end
        return true
    end
})

-- A workshop setting of the farm (management page).
ADS_WorkshopState.registerAction(M.ACTION_SET_SETTING, {
    permission = "farmManager",
    validate = function(context, payload)
        local key = payload ~= nil and payload.key or nil
        local value = payload ~= nil and payload.value or nil
        if key == M.SETTINGS.PARTS_SOURCE
            and (value == M.PARTS_SOURCES.STORAGE
                or value == M.PARTS_SOURCES.STORAGE_FIRST
                or value == M.PARTS_SOURCES.BUY) then
            return true
        end
        if key == M.SETTINGS.USED_PARTS
            and (value == M.USED_PARTS.NONE
                or value == M.USED_PARTS.ANY
                or value == M.USED_PARTS.ABOVE_50
                or value == M.USED_PARTS.ABOVE_80)
            and M.getStaffLevel(M.getRecord(context.farmId), M.ROLES.STOREKEEPER, context.farmId) > 0 then
            return true
        end
        if key == M.SETTINGS.REMOVED_PARTS
            and (value == M.REMOVED_PARTS.KEEP or value == M.REMOVED_PARTS.SELL)
            and M.getStaffLevel(M.getRecord(context.farmId), M.ROLES.STOREKEEPER, context.farmId) > 0 then
            return true
        end
        return false, "ownSettingInvalid"
    end,
    apply = function(context, payload)
        return updateRecord(context.farmId, function(data)
            data.settings = data.settings or {}
            data.settings[payload.key] = payload.value
        end)
    end
})

--- Client request helpers (the result arrives through callback(ok, reason)).
function M.requestPlan(vehicle, items, callback, farmId)
    -- Console commands and existing callers may omit quotes. priceItems
    -- also checks any terms already supplied before filling in missing ones.
    for _, item in ipairs(type(items) == "table" and items or {}) do
        if type(item) == "table" and needsStaffQuote(item.kind)
            and item.level == nil and item.cost == nil then
            local owner = vehicle ~= nil and vehicle.getOwnerFarmId ~= nil
                and vehicle:getOwnerFarmId() or farmId
            local _, _, _, priced = M.priceItems(M.getRecord(owner), items)
            items = priced or items
            break
        end
    end
    return ADS_WorkshopState.requestAction(M.ACTION_START_PLAN, {items = items},
        {vehicle = vehicle, farmId = farmId}, callback)
end

function M.requestSetting(vehicle, key, value, callback, farmId)
    return ADS_WorkshopState.requestAction(M.ACTION_SET_SETTING, {key = key, value = value},
        {vehicle = vehicle, farmId = farmId}, callback)
end

function M.requestCancelPlanItem(vehicle, id, callback, farmId)
    return ADS_WorkshopState.requestAction(M.ACTION_CANCEL_PLAN_ITEM, {id = id},
        {vehicle = vehicle, farmId = farmId}, callback)
end

-- ==========================================================
--                    SALARY AND PLAN (SERVER)
-- ==========================================================

--- Index of the current game month; nil without an environment.
function M.getMonthIndex()
    local environment = g_currentMission ~= nil and g_currentMission.environment or nil
    if environment == nil then
        return nil
    end
    local period = tonumber(environment.currentPeriod)
    if period == nil then
        return nil
    end
    return (tonumber(environment.currentYear) or 0) * 12 + period
end

-- Completes due plan items, starts the trainings that may start now and
-- pays the salaries of the months that changed since the last payment.
local function processFarm(farmId, record, now, month)
    if not M.isManagementEnabled() then
        if record.managementPausedAtHours == nil or record.paidMonth ~= month then
            updateRecord(farmId, function(data)
                data.managementPausedAtHours = data.managementPausedAtHours or now
                data.paidMonth = month
            end)
        end
        return
    end
    if record.managementPausedAtHours ~= nil then
        local updated = updateRecord(farmId, function(data)
            local pausedHours = math.max(now - data.managementPausedAtHours, 0)
            for _, item in ipairs(data.plan) do
                if item.status == M.PLAN_STATUS.RUNNING
                    and (not M.isStaffPlanItem(item) or data.staffPausedAtHours == nil) then
                    item.untilHours = (tonumber(item.untilHours) or now) + pausedHours
                end
            end
            data.managementPausedAtHours = nil
            data.paidMonth = month
        end)
        if not updated then
            return
        end
        record = M.getRecord(farmId)
    end
    local pauseStaff = not M.isInternalStaffEnabled()
    if pauseStaff ~= (record.staffPausedAtHours ~= nil) then
        local updated = updateRecord(farmId, function(data)
            if pauseStaff then
                data.staffPausedAtHours = now
            else
                local pausedHours = math.max(now - data.staffPausedAtHours, 0)
                for _, item in ipairs(data.plan) do
                    if M.isStaffPlanItem(item) and item.status == M.PLAN_STATUS.RUNNING then
                        item.untilHours = (tonumber(item.untilHours) or now) + pausedHours
                    end
                end
                data.staffPausedAtHours = nil
            end
            -- Resuming starts a fresh payroll period; paused months never accrue.
            data.paidMonth = month
        end)
        if not updated then
            return
        end
        record = M.getRecord(farmId)
    end
    local due = false
    for _, item in ipairs(record.plan or {}) do
        if item.status == M.PLAN_STATUS.RUNNING
            and (not M.isStaffPlanItem(item) or not pauseStaff)
            and (tonumber(item.untilHours) or 0) <= now then
            due = true
        elseif item.status == M.PLAN_STATUS.WAITING and canStartItem(record, item) then
            due = true
        end
    end
    local salary = M.getMonthlySalary(record)
    local months = 0
    if month ~= nil and record.paidMonth ~= nil and month > record.paidMonth then
        months = month - record.paidMonth
    end
    local needsMonth = month ~= nil and (record.paidMonth == nil or months > 0)
    if not due and not needsMonth then
        return
    end
    updateRecord(farmId, function(data)
        if month ~= nil then
            data.paidMonth = month
        end
        advancePlan(data, now)
    end)
    -- A new employee is paid from the next change of the month on, so the
    -- salary covers the staff of the month that ended.
    if months > 0 and salary > 0 then
        ADS_Workshop.changeFarmBalance(farmId, -salary * months, getMoneyType("salary"))
    end
end

local function getFarmIds()
    local ids = {}
    local farms = g_farmManager ~= nil and g_farmManager.getFarms ~= nil
        and g_farmManager:getFarms() or {}
    for _, farm in pairs(farms) do
        local farmId = tonumber(farm.farmId)
        if farmId ~= nil and farmId > 0
            and (FarmManager == nil or farmId ~= FarmManager.SPECTATOR_FARM_ID) then
            ids[#ids + 1] = farmId
        end
    end
    return ids
end

-- ==========================================================
--                     STAFF PROVIDER API
-- ==========================================================
--
-- Register on every machine after both mods have loaded:
--   ADS_OwnWorkshop.registerStaffProvider("contractor", {
--       version = ADS_OwnWorkshop.STAFF_API_VERSION,
--       getAssignments = function(farmId)
--           return {mechanic = {id = "42", name = "Alex", level = 2,
--               status = ADS_OwnWorkshop.STAFF_STATUSES.AVAILABLE}}
--       end,
--       openStaffMenu = function(farmId, role, workerId) ... end -- optional
--   })
-- getAssignments(farmId) runs on the server only: on registration, on
-- refreshStaffProvider and once per second per farm while Contractor staff is
-- enabled. It returns the farm's complete roster every time. Return nil until
-- the roster is ready; {} means ready with nobody assigned. Role keys come
-- from getRoles(); each person occupies at most one role of a farm. IDs are
-- strings or positive integers (normalized to strings), levels 1-3, statuses
-- come from STAFF_STATUSES and only "available" counts as present. Names are
-- display text (UTF-8, up to 128 bytes), not l10n keys. The callback must only
-- read the provider's data; salary, training and saving stay there. An error
-- or an invalid roster makes the whole farm notReady (nobody available) and
-- logs one warning per farm and problem.
--
-- refreshStaffProvider(farmId) immediately rereads one farm after a change;
-- omitting farmId refreshes all farms. Removing a role from the returned
-- table clears that assignment. unregisterStaffProvider(id) disconnects it.
-- Both return ok, reason; mutation and refresh are server only. Registration
-- itself is local so the client's optional menu callback remains available;
-- a mission end drops it. A changed roster reaches every client once; an
-- unchanged poll sends nothing. ADS never saves the snapshot, so a loaded
-- game starts notConnected and rebuilds it from the provider.
-- getStaffProviderInfo(farmId) and getExternalStaff(farmId, role) return copies
-- of the synchronized snapshot. States distinguish disabled, notConnected,
-- notReady, ready and unassigned (the last is returned by getExternalStaff).
-- openStaffMenu receives the farm, profession and normalized worker id on
-- the local client; profession and worker are nil for the staff overview (the
-- button of the management summary). Without that callback the existing
-- Contractor Staff tab opens directly. Gameplay effects/progress consume this API separately.
-- getStaffActivity(farmId, role) tells the provider where a profession is
-- working right now (see CREW below), on the server and clients alike.

local staffProvider = nil

ADS_WorkshopState.registerModule(M.STAFF_STATE_MODULE, {
    scope = ADS_WorkshopState.SCOPES.FARM,
    version = 1,
    persistent = false,
    createDefault = function()
        return {providerId = "", state = "notConnected", assignments = {}}
    end
})

local function getStaffSnapshot(farmId)
    return ADS_WorkshopState.get(M.STAFF_STATE_MODULE, farmId)
        or {providerId = "", state = "notConnected", assignments = {}}
end

local function isStaffServer()
    return g_currentMission ~= nil and g_currentMission.getIsServer ~= nil
        and g_currentMission:getIsServer()
end

local function validStaffText(value, maxLength)
    return type(value) == "string" and #value > 0 and #value <= maxLength
        and string.find(value, "%S") ~= nil and string.find(value, "%c") == nil
end

local function normalizeStaffAssignments(assignments)
    if type(assignments) ~= "table" then
        return nil, "invalidStaffAssignments"
    end
    local normalized, people = {}, {}
    for role, worker in pairs(assignments) do
        if M.getRoleConfig(role) == nil or type(worker) ~= "table" then
            return nil, "invalidStaffRole", tostring(role)
        end
        local id = worker.id
        if type(id) == "number" and id > 0 and id < math.huge and id == math.floor(id) then
            id = tostring(id)
        end
        local statusValid = false
        for _, status in pairs(M.STAFF_STATUSES) do
            if worker.status == status then statusValid = true; break end
        end
        if not validStaffText(id, 64) or not validStaffText(worker.name, 128)
            or type(worker.level) ~= "number" or worker.level ~= math.floor(worker.level)
            or worker.level < 1 or worker.level > M.MAX_LEVEL or not statusValid then
            return nil, "invalidStaffWorker", role
        end
        if people[id] then return nil, "duplicateStaffWorker", role end
        people[id] = true
        normalized[role] = {id = id, name = worker.name, level = worker.level, status = worker.status}
    end
    return normalized
end

local function sameStaffSnapshot(first, second)
    if first.providerId ~= second.providerId or first.state ~= second.state then return false end
    for _, role in ipairs(M.getRoles()) do
        local a, b = first.assignments[role], second.assignments[role]
        if (a == nil) ~= (b == nil) then return false end
        if a ~= nil and (a.id ~= b.id or a.name ~= b.name or a.level ~= b.level or a.status ~= b.status) then
            return false
        end
    end
    return true
end

-- A rejected or failing roster makes the farm's staff unavailable. Warn
-- once per farm and problem so the provider author sees why, without a log
-- line on every scan.
local staffProviderIssues = {}

local function reportStaffProviderIssue(farmId, reason, detail)
    local issue = reason ~= nil and (detail ~= nil and (reason .. ": " .. tostring(detail)) or reason) or nil
    if staffProviderIssues[farmId] == issue then
        return
    end
    staffProviderIssues[farmId] = issue
    if issue == nil then
        return
    end
    local message = string.format("ADS staff provider '%s', farm %s: %s",
        tostring(staffProvider ~= nil and staffProvider.id or ""), tostring(farmId), issue)
    if Logging ~= nil and Logging.warning ~= nil then
        Logging.warning(message)
    else
        print("Warning: " .. message)
    end
end

local function refreshFarmStaff(farmId)
    local snapshot = {providerId = "", state = "notConnected", assignments = {}}
    local reason, detail
    if staffProvider ~= nil then
        snapshot.providerId, snapshot.state = staffProvider.id, "notReady"
        local ok, assignments = pcall(staffProvider.getAssignments, farmId)
        if not ok then
            reason, detail = "staffProviderFailed", assignments
        elseif assignments ~= nil then
            snapshot.assignments, reason, detail = normalizeStaffAssignments(assignments)
            if snapshot.assignments ~= nil then
                snapshot.state = "ready"
            else
                snapshot.assignments = {}
            end
        end
    end
    local current = getStaffSnapshot(farmId)
    if not sameStaffSnapshot(current, snapshot) then
        local updated, updateReason = ADS_WorkshopState.update(M.STAFF_STATE_MODULE, farmId, function(data)
            data.providerId, data.state, data.assignments = snapshot.providerId, snapshot.state, snapshot.assignments
        end)
        if not updated then return false, updateReason end
    end
    reportStaffProviderIssue(farmId, reason, detail)
    return reason == nil, reason
end

function M.refreshStaffProvider(farmId)
    if not isStaffServer() then return false, "serverOnly" end
    if farmId == nil then
        local result, reason = true, nil
        for _, id in ipairs(getFarmIds()) do
            local ok, farmReason = refreshFarmStaff(id)
            if not ok then result, reason = false, farmReason end
        end
        return result, reason
    end
    if type(farmId) ~= "number" or farmId ~= math.floor(farmId) or farmId <= 0
        or g_farmManager == nil or g_farmManager.getFarmById == nil
        or g_farmManager:getFarmById(farmId) == nil
        or (FarmManager ~= nil and farmId == FarmManager.SPECTATOR_FARM_ID) then
        return false, "invalidStaffFarm"
    end
    return refreshFarmStaff(farmId)
end

function M.registerStaffProvider(id, definition)
    if not validStaffText(id, 64) or type(definition) ~= "table"
        or type(definition.getAssignments) ~= "function"
        or (definition.openStaffMenu ~= nil and type(definition.openStaffMenu) ~= "function") then
        return false, "invalidStaffProvider"
    end
    if definition.version ~= M.STAFF_API_VERSION then return false, "unsupportedStaffAPIVersion" end
    if staffProvider ~= nil and staffProvider.id ~= id then return false, "staffProviderAlreadyRegistered" end
    staffProvider = {id = id, getAssignments = definition.getAssignments, openStaffMenu = definition.openStaffMenu}
    staffProviderIssues = {}
    if isStaffServer() then M.refreshStaffProvider() end
    return true
end

function M.unregisterStaffProvider(id)
    if staffProvider == nil or staffProvider.id ~= id then return false, "unknownStaffProvider" end
    staffProvider = nil
    staffProviderIssues = {}
    if isStaffServer() then M.refreshStaffProvider() end
    return true
end

function M.getStaffProviderInfo(farmId)
    local snapshot = getStaffSnapshot(farmId)
    return {version = M.STAFF_API_VERSION, enabled = M.isContractorStaffEnabled(),
        providerId = snapshot.providerId,
        state = M.isContractorStaffEnabled() and snapshot.state or "disabled"}
end

function M.getExternalStaff(farmId, role)
    local info = M.getStaffProviderInfo(farmId)
    if info.state ~= "ready" then return nil, info.state end
    local worker = getStaffSnapshot(farmId).assignments[role]
    if worker == nil then return nil, "unassigned" end
    return {id = worker.id, name = worker.name, level = worker.level,
        status = worker.status, available = worker.status == M.STAFF_STATUSES.AVAILABLE}, "ready"
end

local function getContractorStaffMenu()
    local tc = g_currentMission ~= nil and g_currentMission.TheContractor or nil
    return tc ~= nil and tc.MenuContractor or nil
end

function M.canOpenStaffMenu()
    if not M.isContractorStaffEnabled() or g_currentMission == nil
        or g_currentMission.getIsClient == nil or not g_currentMission:getIsClient() then return false end
    if staffProvider ~= nil and staffProvider.openStaffMenu ~= nil then return true end
    local menu = getContractorStaffMenu()
    return menu ~= nil and type(menu.onClickStaff) == "function"
        and g_gui ~= nil and type(g_gui.showGui) == "function"
        and g_inGameMenu ~= nil and type(g_inGameMenu.goToPage) == "function"
end

function M.openStaffMenu(farmId, role)
    if not M.canOpenStaffMenu() then return false, "staffMenuUnavailable" end
    -- A nil role opens the staff overview (the management summary button).
    if g_currentMission.getFarmId == nil or g_currentMission:getFarmId() ~= farmId
        or (role ~= nil and M.getRoleConfig(role) == nil) then return false, "staffMenuUnavailable" end
    local worker = role ~= nil and M.getExternalStaff(farmId, role) or nil
    local ok, result = pcall(function()
        if staffProvider ~= nil and staffProvider.openStaffMenu ~= nil then
            return staffProvider.openStaffMenu(farmId, role, worker ~= nil and worker.id or nil)
        end
        local menu = getContractorStaffMenu()
        if g_gui.currentGuiName ~= "InGameMenu" then g_gui:showGui("InGameMenu") end
        g_inGameMenu:goToPage(menu)
        menu:onClickStaff()
        if menu.staffView ~= "roster" and menu.staffViewSelector ~= nil
            and type(menu.onClickStaffView) == "function" then
            menu.staffViewSelector:setState(1)
            menu:onClickStaffView()
        end
        return true
    end)
    if not ok or result == false then return false, "staffMenuUnavailable" end
    return true
end

-- ==========================================================
--                            BAYS
-- ==========================================================

-- The running staff order of a vehicle and its context, or nil: the own
-- workshop or the own mobile workshop.
local function getStaffWorkOrder(vehicle)
    local spec = ADS_Maintenance.getVehicleSpec(vehicle)
    local workOrder = spec ~= nil and spec.workOrder or nil
    if workOrder == nil or workOrder.status ~= ADS_Maintenance.WORK_ORDER_STATUS.RUNNING then
        return nil
    end
    local ctx = ADS_Workshop.resolveContext(workOrder.workshopType, vehicle)
    if not hasUpgrades(ctx) then
        return nil
    end
    return workOrder, ctx
end

-- Bays store the network-stable vehicle key (ADS_WorkshopState.getVehicleKey),
-- so clients match them as well.
local function getVehicleByUniqueId(uniqueId)
    for _, vehicle in pairs(ADS_Main ~= nil and ADS_Main.vehicles or {}) do
        if ADS_WorkshopState.getVehicleKey(vehicle) == uniqueId then
            return vehicle
        end
    end
    return nil
end

-- The farm the vehicle's work serves: the owner, or the customer of an
-- inspection of a listed UEY vehicle (ADS_Workshop.getServiceFarmId).
local function getVehicleFarmId(vehicle)
    local spec = ADS_Maintenance.getVehicleSpec(vehicle)
    local order = spec ~= nil and spec.workOrder or nil
    if order ~= nil and (order.guestProviderFarmId or 0) > 0 then
        return order.guestProviderFarmId
    end
    return ADS_Workshop.getServiceFarmId(vehicle, order)
end

-- The bay list keeps the running orders of the own workshop building of a
-- farm in start order; the first BAYS of them are in work. The own mobile
-- workshop has no bays. The parts sources fixed at their start (orderParts)
-- follow every running staff order, at either place.
local function reconcileBays(farmId, record, running, inBuilding)
    if (running == nil or next(running) == nil)
        and (record.orderParts == nil or next(record.orderParts) == nil)
        and (record.bays == nil or #record.bays == 0) then
        return
    end
    running = running or {}
    inBuilding = inBuilding or {}
    local staleParts = {}
    for uniqueId in pairs(record.orderParts or {}) do
        if not running[uniqueId] then
            staleParts[#staleParts + 1] = uniqueId
        end
    end
    local bays = {}
    local listed = {}
    for _, uniqueId in ipairs(record.bays or {}) do
        if inBuilding[uniqueId] and not listed[uniqueId] then
            bays[#bays + 1] = uniqueId
            listed[uniqueId] = true
        end
    end
    local missing = {}
    for uniqueId in pairs(running) do
        if inBuilding[uniqueId] and not listed[uniqueId] then
            missing[#missing + 1] = uniqueId
        end
    end
    table.sort(missing)
    for _, uniqueId in ipairs(missing) do
        bays[#bays + 1] = uniqueId
    end
    local changed = #bays ~= #(record.bays or {})
    for index, uniqueId in ipairs(bays) do
        if record.bays[index] ~= uniqueId then
            changed = true
        end
    end
    if changed or #staleParts > 0 then
        updateRecord(farmId, function(data)
            data.bays = bays
            for _, uniqueId in ipairs(staleParts) do
                data.orderParts[uniqueId] = nil
            end
        end)
    end
end

local function getBayIndex(record, uniqueId)
    for index, listedId in ipairs(record.bays or {}) do
        if listedId == uniqueId then
            return index
        end
    end
    return nil
end

ADS_Workshop.addListener(ADS_Workshop.EVENTS.WORK_ORDER_STARTED,
    function(ctx, vehicle, workOrder)
        if vehicle == nil or not vehicle.isServer or vehicle.uniqueId == nil
            or not hasUpgrades(ctx) or ctx.farmId == nil then
            return
        end
        -- startWorkOrder priced and reserved the parts by the storekeeper of
        -- this tick. Keep that source for the whole order, so a storekeeper
        -- leaving or returning never re-sources or re-bills started work.
        local source = M.getOrderPartsSource(ctx)
        local storage = source ~= M.PARTS_SOURCES.BUY
        local workOrderId = workOrder ~= nil and tonumber(workOrder.id) or nil
        local takesBay = hasBuilding(ctx)
        updateRecord(ctx.farmId, function(data)
            if takesBay and getBayIndex(data, vehicle.uniqueId) == nil then
                data.bays[#data.bays + 1] = vehicle.uniqueId
            end
            if workOrderId ~= nil then
                data.orderParts = data.orderParts or {}
                data.orderParts[vehicle.uniqueId] = {id = workOrderId, storage = storage, source = source}
            end
        end)
    end)

ADS_Workshop.addListener(ADS_Workshop.EVENTS.WORK_ORDER_FINISHED,
    function(ctx, vehicle, workOrder)
        if vehicle == nil or not vehicle.isServer or vehicle.uniqueId == nil
            or ctx == nil or not hasUpgrades(ctx) then
            return
        end
        local farmId = (workOrder.guestProviderFarmId or 0) > 0 and workOrder.guestProviderFarmId or ctx.farmId
        if farmId == nil then return end
        local record = M.getRecord(farmId)
        if getBayIndex(record, vehicle.uniqueId) ~= nil
            or (record.orderParts ~= nil and record.orderParts[vehicle.uniqueId] ~= nil) then
            updateRecord(farmId, function(data)
                local bays = {}
                for _, uniqueId in ipairs(data.bays) do
                    if uniqueId ~= vehicle.uniqueId then
                        bays[#bays + 1] = uniqueId
                    end
                end
                data.bays = bays
                if data.orderParts ~= nil then
                    data.orderParts[vehicle.uniqueId] = nil
                end
            end)
        end
    end)

-- Work that has begun keeps its bay: a smaller reception (its receptionist
-- away or dismissed) only delays the vehicles that have not started yet.
local function hasWorkStarted(workOrder)
    if workOrder == nil then
        return false
    end
    if #(workOrder.completedProcedures or {}) > 0 then
        return true
    end
    local procedure = (workOrder.procedures or {})[1]
    return procedure ~= nil
        and (tonumber(procedure.remainingTime) or 0) < (tonumber(procedure.duration) or 0)
end

ADS_Workshop.registerProgressRule("ownWorkshopBays", {priority = 30, check = function(ctx, vehicle, workOrder, options)
    local key = ADS_WorkshopState.getVehicleKey(vehicle)
    if not hasBuilding(ctx) or key == nil then
        return true
    end
    local record = getContextRecord(ctx)
    local index = getBayIndex(record, key)
    if index ~= nil and index > M.getBayCount(record, ctx.farmId) and not hasWorkStarted(workOrder) then
        return false, "ownWorkshopBaysFull", {labelKey = M.BAY_HOLD_LABEL}
    end
    return true
end})

-- Remaining work of a running order in hours (its hold included).
local function getRemainingHours(vehicle)
    local spec = ADS_Maintenance.getVehicleSpec(vehicle)
    local workOrder = spec ~= nil and spec.workOrder or nil
    if workOrder == nil then
        return 0
    end
    local hours = 0
    for _, procedure in ipairs(workOrder.procedures or {}) do
        hours = hours + math.max(tonumber(procedure.remainingTime) or 0, 0) / 3600000
    end
    local hold = workOrder.hold
    if type(hold) == "table" and tonumber(hold.untilHours) ~= nil then
        hours = hours + math.max(tonumber(hold.untilHours) - ADS_Workshop.getAbsoluteHours(), 0)
    end
    return hours
end

--- Forecast wait for a free bay of a new order in hours: the time until
--- enough of the orders in work finish. Estimated from their remaining work.
function M.getBayWaitHours(ctx, vehicle)
    if not hasBuilding(ctx) then
        return 0
    end
    local record = getContextRecord(ctx)
    local remaining = {}
    local vehicleKey = ADS_WorkshopState.getVehicleKey(vehicle)
    for _, uniqueId in ipairs(record.bays or {}) do
        if vehicle == nil or uniqueId ~= vehicleKey then
            remaining[#remaining + 1] = getRemainingHours(getVehicleByUniqueId(uniqueId))
        end
    end
    local bays = M.getBayCount(record, ctx.farmId)
    if #remaining < bays then
        return 0
    end
    table.sort(remaining)
    return remaining[#remaining - bays + 1] or 0
end

ADS_Workshop.registerStartDelay("ownWorkshopBay", {
    priority = 30,
    forecastOnly = true,
    getDelay = function(ctx, vehicle, order)
        return M.getBayWaitHours(ctx, vehicle), M.BAY_HOLD_LABEL
    end
})

-- ==========================================================
--                     CREW (ONE PLACE)
-- ==========================================================
-- A profession is one person, and a person works in one place at a time:
-- in the own workshop building (its bays run in parallel there) or on one
-- order of an own mobile workshop. record.crew[role] names the place that
-- has the person: CREW_BUILDING or the vehicle key of the mobile order. A
-- staff order whose current work needs a person held elsewhere waits with
-- a label that names where that person works. The server gives a free
-- person to the first ready order that asks (the progress rule, after the
-- staff, parts and bay rules) and frees them in its scan once no
-- progressing order of that place needs the profession; an order held for
-- another reason (parts, a bay) does not keep the person.

M.CREW_BUILDING = "building"
M.CREW_HOLD_REASON = "ownWorkshopCrewBusy"

-- The place of a staff order: the building, or the vehicle key of the
-- mobile order (one order per person away from the building).
local function getCrewPlace(ctx, vehicle)
    if hasBuilding(ctx) then
        return M.CREW_BUILDING
    end
    return ADS_WorkshopState.getVehicleKey(vehicle)
end

--- Hold label for a profession busy at a place: "...own" in the building,
--- "...mobile" at an own mobile workshop.
function M.getCrewHoldLabel(role, holder)
    return string.format("ads_ws_hold_crew_%s_%s", tostring(role),
        holder == M.CREW_BUILDING and "own" or "mobile")
end

ADS_Workshop.registerProgressRule("ownWorkshopCrew", {priority = 35, check = function(ctx, vehicle, workOrder, options)
    if not hasUpgrades(ctx) or ctx.farmId == nil
        or (type(options) == "table" and options.ignoreSchedule == true) then
        return true
    end
    local need = getOrderNeed(vehicle, workOrder)
    local place = need ~= nil and getCrewPlace(ctx, vehicle) or nil
    if place == nil then
        return true
    end
    local holder = (getContextRecord(ctx).crew or {})[need.role]
    if holder == nil and isStaffServer() then
        updateRecord(ctx.farmId, function(data)
            data.crew = data.crew or {}
            if data.crew[need.role] == nil then
                data.crew[need.role] = place
            end
        end)
        holder = (M.getRecord(ctx.farmId).crew or {})[need.role]
    end
    if holder == nil or holder == place then
        return true
    end
    return false, M.CREW_HOLD_REASON, {labelKey = M.getCrewHoldLabel(need.role, holder)}
end})

--- Whether a farm's staff member in `role` is busy on a job right now, and where:
--- CREW_BUILDING if in the workshop building, the vehicle key if at an own
--- mobile workshop job, or nil if not working on anything. Works on clients too.
function M.getStaffActivity(farmId, role)
    return (M.getRecord(farmId).crew or {})[role]
end

-- Server: frees every person whose place has no progressing order that
-- needs them any more, so a waiting order elsewhere takes them on its next tick.
local function reconcileCrew(farmId, record, working)
    if record.crew == nil or next(record.crew) == nil then
        return
    end
    local released = {}
    for role, place in pairs(record.crew) do
        if working == nil or not working[role .. "|" .. tostring(place)] then
            released[#released + 1] = role
        end
    end
    if #released > 0 then
        updateRecord(farmId, function(data)
            for _, role in ipairs(released) do
                data.crew[role] = nil
            end
        end)
    end
end

-- ==========================================================
--                        SERVER SCAN
-- ==========================================================

local function collectActiveStaffSnapshot()
    local runningByFarm = {}
    local inBuildingByFarm = {}
    local workingByFarm = {}
    for _, vehicle in pairs(ADS_Main ~= nil and ADS_Main.vehicles or {}) do
        -- Few vehicles are in the workshop: resolve the farm only for those.
        local workOrder, ctx = getStaffWorkOrder(vehicle)
        if workOrder ~= nil then
            local farmId = getVehicleFarmId(vehicle)
            if farmId ~= nil then
                local uniqueId = vehicle.uniqueId
                if uniqueId ~= nil then
                    local farmRunning = runningByFarm[farmId]
                    if farmRunning == nil then
                        farmRunning = {}
                        runningByFarm[farmId] = farmRunning
                        inBuildingByFarm[farmId] = {}
                    end
                    farmRunning[uniqueId] = true
                    inBuildingByFarm[farmId][uniqueId] = hasBuilding(ctx)
                end
                if workOrder.hold == nil then
                    local need = getOrderNeed(vehicle, workOrder)
                    local place = need ~= nil and getCrewPlace(ctx, vehicle) or nil
                    if place ~= nil then
                        local farmWorking = workingByFarm[farmId]
                        if farmWorking == nil then
                            farmWorking = {}
                            workingByFarm[farmId] = farmWorking
                        end
                        farmWorking[need.role .. "|" .. place] = true
                    end
                end
            end
        end
    end
    return runningByFarm, inBuildingByFarm, workingByFarm
end

--- One server pass over all farms: external staff, plan, salary, bays and crew. Exposed for the
--- console commands and tests.
function M.processServer()
    if not isEnabled() or g_currentMission == nil
        or g_currentMission.getIsServer == nil
        or not g_currentMission:getIsServer() then
        return
    end
    local now = M.getPlanAbsoluteHours()
    local month = M.getMonthIndex()
    local runningByFarm, inBuildingByFarm, workingByFarm = collectActiveStaffSnapshot()
    for _, farmId in ipairs(getFarmIds()) do
        if M.isContractorStaffEnabled() then refreshFarmStaff(farmId) end
        local record = M.getRecord(farmId)
        processFarm(farmId, record, now, month)
        local refreshed = M.getRecord(farmId)
        reconcileBays(farmId, refreshed, runningByFarm[farmId], inBuildingByFarm[farmId])
        reconcileCrew(farmId, refreshed, workingByFarm[farmId])
    end
end

local managementEnabled = M.isManagementEnabled()
local internalStaffEnabled = M.isInternalStaffEnabled()

-- Capture the toggle time immediately, including changes between server scans.
function M.onConfigChanged()
    local enabled = M.isManagementEnabled()
    local staffEnabled = M.isInternalStaffEnabled()
    if enabled ~= managementEnabled or staffEnabled ~= internalStaffEnabled then
        managementEnabled = enabled
        internalStaffEnabled = staffEnabled
        M.processServer()
    end
end

local scanner = {elapsed = 250}

function scanner:loadMap()
    self.elapsed = 250
end

function scanner:deleteMap()
    self.elapsed = 0
    staffProvider = nil
    staffProviderIssues = {}
end

function scanner:update(dt)
    self.elapsed = self.elapsed + (tonumber(dt) or 0)
    if self.elapsed < SCAN_INTERVAL_MS then
        return
    end
    self.elapsed = 0
    M.processServer()
end

addModEventListener(scanner)

-- ==========================================================
--                           BADGES
-- ==========================================================

local function formatMoney(amount)
    if g_i18n ~= nil and g_i18n.formatMoney ~= nil then
        return g_i18n:formatMoney(amount, 0, true, false)
    end
    return tostring(math.floor(amount + 0.5))
end

ADS_Workshop.registerBadge("ownFreeLabor", {
    priority = 10,
    getBadge = function(ctx, vehicle)
        if not ADS_Workshop.hasFeature(ctx, M.FREE_LABOR_FEATURE) then
            return nil
        end
        return {
            textKey = "ads_ws_badge_own_free_labor",
            tone = ADS_Workshop.BADGE_TONES.POSITIVE
        }
    end
})

ADS_Workshop.registerBadge("ownStaff", {
    priority = 11,
    getBadge = function(ctx, vehicle)
        if not hasUpgrades(ctx) or not M.isManagementEnabled() then
            return nil
        end
        local record = getContextRecord(ctx)
        local count = M.getStaffCount(record, ctx.farmId)
        if count == 0 then
            return {textKey = "ads_ws_badge_own_no_staff", tone = ADS_Workshop.BADGE_TONES.NOTICE}
        end
        return {
            textKey = "ads_ws_badge_own_staff",
            args = {count, formatMoney(M.getMonthlySalary(record))},
            tone = ADS_Workshop.BADGE_TONES.NEUTRAL
        }
    end
})

ADS_Workshop.registerBadge("ownBays", {
    priority = 12,
    getBadge = function(ctx, vehicle)
        if not hasBuilding(ctx) or not M.isManagementEnabled() then
            return nil
        end
        local record = getContextRecord(ctx)
        local bays = M.getBayCount(record, ctx.farmId)
        local busy = math.min(#(record.bays or {}), bays)
        return {
            textKey = "ads_ws_badge_own_bays",
            args = {busy, bays},
            tone = busy >= bays and ADS_Workshop.BADGE_TONES.NOTICE
                or ADS_Workshop.BADGE_TONES.NEUTRAL
        }
    end
})

-- ==========================================================
--                     WORKSHOP SITES (C1)
-- ==========================================================
--
-- The own workshop stands on the map as a farm placeable with the vanilla
-- workshop (PlaceableWorkshop): its VehicleSellingPoint has a vehicle area
-- (sellTriggerNode) and an own type (vanilla or ADS override). A vehicle in that
-- area of its farm's workshop (or a public map workshop) stands in the own
-- workshop. Upgrades and staff still belong to the visiting farm. The check
-- reads the vanilla trigger list and is cached per vehicle for a second.
-- Parts and storage around the workshop are measured from the area: the
-- trigger origin minus the radius of its shape.
-- Own mobile workshops (OWN_MOBILE), including stopped Field Service Skids,
-- are also sites of the same farm workshop. Each type accepts staff orders
-- only at its own kind of site.

local SITE_CACHE_MS = 1000
local siteCache = setmetatable({}, {__mode = "k"})
local guestSiteCache = setmetatable({}, {__mode = "k"})

--- Building reclassification or skid registration invalidates locations without
--- making unrelated workshop state changes rescan the fleet.
function M.invalidateSiteCache()
    siteCache = setmetatable({}, {__mode = "k"})
    guestSiteCache = setmetatable({}, {__mode = "k"})
end

-- Sites of the farm workshop a farm may use, in site order.
-- Workshops carried by a vehicle (ADS_Workshop.getSites) count as well.
local function getOwnSellingPoints(farmId)
    local points = {}
    for _, site in ipairs(ADS_Workshop.getSites()) do
        local point = site.point
        local siteType = ADS_Workshop.getSiteType(site.owner, point)
        if M.isStaffType(siteType)
            and point.isEnabled ~= false
            and ADS_Workshop.isSiteAccessibleToFarm(site.owner, farmId) then
            points[#points + 1] = {point = point, type = siteType}
        end
    end
    return points
end

--- Own workshops of a farm for the parts delivery (both kinds of site):
--- {placeable, point, name}, in placeable order. Equal names get a number
--- so the player can tell them apart.
function M.getFarmWorkshops(farmId)
    local workshops, counts = {}, {}
    local mission = g_currentMission
    local system = mission ~= nil and mission.placeableSystem or nil
    for _, placeable in pairs(system ~= nil and system.placeables or {}) do
        local spec = placeable.spec_workshop
        local point = spec ~= nil and spec.sellingPoint or nil
        if point ~= nil and point.sellTriggerNode ~= nil
            and M.isStaffType(ADS_Workshop.getSiteType(placeable, point))
            and point.isEnabled ~= false
            and ADS_Workshop.isSiteAccessibleToFarm(placeable, farmId) then
            local name = placeable.getName ~= nil and placeable:getName() or nil
            if type(name) ~= "string" or name == "" then
                name = g_i18n:getText("ads_parts_delivery_workshop_default")
            end
            counts[name] = (counts[name] or 0) + 1
            workshops[#workshops + 1] = {placeable = placeable, point = point, name = name,
                number = counts[name]}
        end
    end
    for _, workshop in ipairs(workshops) do
        if counts[workshop.name] > 1 then
            workshop.name = string.format("%s #%d", workshop.name, workshop.number)
        end
    end
    return workshops
end

--- The own workshop site the vehicle stands in,
--- of either kind, and its workshop type (OWN or OWN_MOBILE); nil outside.
function M.getSite(vehicle, farmId)
    if vehicle == nil or vehicle.isDeleted or vehicle.getOwnerFarmId == nil then
        return nil
    end
    local now = g_time or 0
    farmId = farmId or ADS_Workshop.getServiceFarmId(vehicle)
    local cached = siteCache[vehicle]
    if cached ~= nil and cached.farmId == farmId and now - cached.time < SITE_CACHE_MS and now >= cached.time then
        local station = cached.site ~= nil and cached.site.fieldServiceSkid or nil
        -- A skid can be moved by another player between site-cache refreshes.
        if station == nil or (ADS_Workshop.isVehicleInSellingPoint(cached.site, vehicle)
            and ADS_Workshop.isSiteAccessibleToFarm(station, farmId)) then
            return cached.site, cached.type
        end
    end
    local site, siteType = nil, nil
    for _, entry in ipairs(getOwnSellingPoints(farmId)) do
        if ADS_Workshop.isVehicleInSellingPoint(entry.point, vehicle) then
            site, siteType = entry.point, entry.type
            break
        end
    end
    siteCache[vehicle] = {time = now, farmId = farmId, site = site, type = siteType}
    return site, siteType
end

--- Resolve paid guest service separately from a farm's private workshop.
--- A running order stays assigned to its original provider and site.
function M.getGuestProvider(vehicle)
    if vehicle == nil or vehicle.isDeleted or vehicle.getOwnerFarmId == nil then
        return nil
    end
    local spec = vehicle.spec_AdvancedDamageSystem
        or (ADS_Maintenance ~= nil and ADS_Maintenance.getVehicleSpec(vehicle) or nil)
    local order = spec ~= nil and spec.workOrder or nil
    if order ~= nil and (order.status == ADS_Maintenance.WORK_ORDER_STATUS.RUNNING
        or order.status == ADS_Maintenance.WORK_ORDER_STATUS.DRAFT) then
        if (order.guestProviderFarmId or 0) > 0 then
            return order.guestProviderFarmId, order.guestSiteKey
        end
        return nil
    end
    local owner = vehicle:getOwnerFarmId()
    if owner == nil or owner <= 0
        or (ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle)) then
        return nil
    end
    local now = g_time or 0
    local cached = guestSiteCache[vehicle]
    if cached ~= nil and cached.owner == owner and now >= cached.time and now - cached.time < SITE_CACHE_MS then
        return cached.farmId, cached.key, cached.point
    end
    local result = {time = now, owner = owner}
    if M.getSite(vehicle) == nil then
        for _, site in ipairs(ADS_Workshop.getSites()) do
            if ADS_Workshop.isGuestWorkshopOpen(site.owner, site.point)
                and ADS_Workshop.isVehicleInSellingPoint(site.point, vehicle) then
                result.farmId = site.owner:getOwnerFarmId()
                result.key = ADS_Workshop.getSiteKey(site.owner)
                result.point = site.point
                break
            end
        end
    end
    guestSiteCache[vehicle] = result
    return result.farmId, result.key, result.point
end

function M.getGuestSite(vehicle, order)
    if order ~= nil and (order.guestProviderFarmId or 0) > 0 then
        local now = g_time or 0
        local cached = guestSiteCache[vehicle]
        if cached ~= nil and cached.order == order and now >= cached.time and now - cached.time < SITE_CACHE_MS then
            return cached.point
        end
        local placeable, point = ADS_Workshop.getWorkshopSite(vehicle, nil, order.guestSiteKey)
        if placeable == nil or placeable:getOwnerFarmId() ~= order.guestProviderFarmId
            or ADS_Workshop.getSiteType(placeable, point) ~= AdvancedDamageSystem.WORKSHOP.OWN then
            point = nil
        end
        guestSiteCache[vehicle] = {time = now, order = order, point = point}
        return point
    end
    local _, _, point = M.getGuestProvider(vehicle)
    return point
end

ADS_Workshop.registerProgressRule("guestWorkshopSite", {priority = 5, check = function(ctx, vehicle, order)
    if ctx.guestService and M.getGuestSite(vehicle, order) == nil then
        return false, "ownWorkshopNotInZone", {labelKey = "ads_ws_error_ownWorkshopNotInZone"}
    end
    return true
end})

--- Workshop type of the own site the vehicle stands in (OWN or OWN_MOBILE), or nil.
function M.getSiteWorkshopType(vehicle, farmId)
    local _, siteType = M.getSite(vehicle, farmId)
    return siteType
end

--- Whether the vehicle stands in an own workshop site of its farm; with a
--- type, only in a site of that type.
function M.isVehicleAtSite(vehicle, typeId)
    local site, siteType = M.getSite(vehicle)
    return site ~= nil and (typeId == nil or siteType == typeId)
end

-- Read the live trigger once per synchronous parts or storage scan. No
-- geometry survives the scan, including for a moving workshop or skid.
local function getSiteSphere(site)
    local node, radius
    if site.fieldServiceSkid ~= nil then
        node, radius = ADS_Workshop.getFieldServiceSkidArea(site)
    else
        node = ADS_Workshop.getSiteTriggerNode(site)
    end
    if node == nil or node == 0 then
        return nil
    end
    if radius == nil and getShapeBoundingSphere ~= nil then
        local _, _, _, shapeRadius = getShapeBoundingSphere(node)
        radius = tonumber(shapeRadius)
    end
    local cx, cy, cz = getWorldTranslation(node)
    return cx, cy, cz, radius or 0
end

--- Metres from a point to the vehicle area of the workshop (0 inside it).
function M.getSiteDistance(site, x, y, z, scan)
    if site == nil or x == nil then return nil end
    local cx, cy, cz, radius
    if scan == nil then
        cx, cy, cz, radius = getSiteSphere(site)
    else
        if scan.measuredSite ~= site then
            scan.measuredSite = site
            scan.cx, scan.cy, scan.cz, scan.radius = getSiteSphere(site)
        end
        cx, cy, cz, radius = scan.cx, scan.cy, scan.cz, scan.radius
    end
    if cx == nil then return nil end
    local dx, dy, dz = x - cx, y - cy, z - cz
    return math.max(math.sqrt(dx * dx + dy * dy + dz * dz) - radius, 0)
end

-- Server trust: work orders for the staff only for a vehicle in a site of
-- the ordered kind.
ADS_Workshop.registerTypeLocationCheck(AdvancedDamageSystem.WORKSHOP.OWN, function(vehicle)
    if M.isVehicleAtSite(vehicle, AdvancedDamageSystem.WORKSHOP.OWN)
        or M.getGuestProvider(vehicle) ~= nil then
        return true
    end
    return false, "ownWorkshopNotInZone"
end)

ADS_Workshop.registerTypeLocationCheck(AdvancedDamageSystem.WORKSHOP.OWN_MOBILE, function(vehicle)
    if M.isVehicleAtSite(vehicle, AdvancedDamageSystem.WORKSHOP.OWN_MOBILE) then
        return true
    end
    return false, "ownMobileWorkshopNotInZone"
end)

-- ==========================================================
--                  PARTS FROM STORAGE (C3)
-- ==========================================================

--- Effective parts source for this context and vehicle. A running order keeps
--- the source fixed at its start (orderParts).
function M.getOrderPartsSource(ctx, vehicle)
    if not hasUpgrades(ctx) then
        return M.PARTS_SOURCES.BUY
    end
    local record = getContextRecord(ctx)
    local spec = ADS_Maintenance.getVehicleSpec(vehicle)
    local workOrder = spec ~= nil and spec.workOrder or nil
    local key = ADS_WorkshopState.getVehicleKey(vehicle)
    local fixed = key ~= nil and record.orderParts ~= nil and record.orderParts[key] or nil
    if fixed ~= nil and workOrder ~= nil and workOrder.status == ADS_Maintenance.WORK_ORDER_STATUS.RUNNING
        and fixed.id == tonumber(workOrder.id) then
        if fixed.source == M.PARTS_SOURCES.STORAGE
            or fixed.source == M.PARTS_SOURCES.STORAGE_FIRST
            or fixed.source == M.PARTS_SOURCES.BUY then
            return fixed.source
        end
        return fixed.storage == true and M.PARTS_SOURCES.STORAGE or M.PARTS_SOURCES.BUY
    end
    return M.getPartsSource(record, ctx.farmId)
end

--- Whether the staff of this context uses parts boxes and materials from the
--- workshop storage (STORAGE or STORAGE_FIRST).
function M.needsPhysicalParts(ctx, vehicle)
    return M.getOrderPartsSource(ctx, vehicle) ~= M.PARTS_SOURCES.BUY
end

--- Whether the storekeeper automatically buys parts and materials that are
--- missing from the workshop storage (STORAGE_FIRST).
function M.canBuyMissingParts(ctx, vehicle)
    return M.getOrderPartsSource(ctx, vehicle) == M.PARTS_SOURCES.STORAGE_FIRST
end

--- Storekeeper level (0..3) of the own workshop of this context, 0 for any
--- other workshop. Without management every role works at the top level.
--- Used by ADS_UsedFluids: the storekeeper disposes of drained fluids.
function M.getStorekeeperLevel(ctx)
    if not hasUpgrades(ctx) then
        return 0
    end
    return M.getStaffLevel(getContextRecord(ctx), M.ROLES.STOREKEEPER, ctx.farmId)
end

--- Where the staff takes parts and materials: storage only (default), storage
--- first with automatic purchase of missing items, or always buy new. Without
--- a storekeeper always the storage.
function M.getPartsSource(record, farmId)
    if M.getStaffLevel(record, M.ROLES.STOREKEEPER, farmId) <= 0 then
        return M.PARTS_SOURCES.STORAGE
    end
    local settings = record ~= nil and record.settings or nil
    local value = settings ~= nil and settings[M.SETTINGS.PARTS_SOURCE] or nil
    if value == M.PARTS_SOURCES.STORAGE_FIRST or value == M.PARTS_SOURCES.BUY then
        return value
    end
    return M.PARTS_SOURCES.STORAGE
end

--- Policy for installing used parts from the workshop storage. Safe default
--- for old saves and without a storekeeper is ANY; the saved preference is
--- kept so hiring a storekeeper again restores the chosen mode.
function M.getUsedPartsMode(record, farmId)
    if M.getStaffLevel(record, M.ROLES.STOREKEEPER, farmId) <= 0 then
        return M.USED_PARTS.ANY
    end
    local settings = record ~= nil and record.settings or nil
    local value = settings ~= nil and settings[M.SETTINGS.USED_PARTS] or nil
    if value == M.USED_PARTS.NONE or value == M.USED_PARTS.ABOVE_50 or value == M.USED_PARTS.ABOVE_80 then
        return value
    end
    return M.USED_PARTS.ANY
end

function M.getContextUsedPartsMode(ctx)
    if ctx == nil or not hasUpgrades(ctx) then
        return M.USED_PARTS.ANY
    end
    return M.getUsedPartsMode(getContextRecord(ctx), ctx.farmId)
end

--- Whether a part with the given usage/condition satisfies the workshop's
--- used-parts installation policy. Parts at >= 99% resource without stress,
--- defects or breakdowns are treated as new within tolerance.
function M.isUsedPartAllowed(mode, isUsed, resource, stress, defect, breakdowns)
    if mode == nil or mode == M.USED_PARTS.ANY then
        return true
    end
    local res = tonumber(resource)
    if res == nil or res < 0 then
        res = 1.0
    end
    local st = tonumber(stress) or 0
    local cleanNew = (not isUsed)
        or (res >= M.NEW_PART_RESOURCE_TOLERANCE and st <= 0.01 and defect ~= true and (breakdowns == nil or breakdowns == ""))
    if mode == M.USED_PARTS.NONE then
        return cleanNew
    end
    if cleanNew then
        return true
    end
    if mode == M.USED_PARTS.ABOVE_50 then
        return res >= 0.50
    elseif mode == M.USED_PARTS.ABOVE_80 then
        return res >= 0.80
    end
    return true
end

-- ==========================================================
--                       REMOVED PARTS
-- ==========================================================

--- Safe default for old saves and after dismissing the storekeeper. The
--- preference stays saved so hiring him again restores the chosen mode.
function M.getRemovedPartsMode(record, farmId)
    local settings = record ~= nil and record.settings or nil
    return M.getStaffLevel(record, M.ROLES.STOREKEEPER, farmId) > 0
        and settings ~= nil and settings[M.SETTINGS.REMOVED_PARTS] == M.REMOVED_PARTS.SELL
        and M.REMOVED_PARTS.SELL or M.REMOVED_PARTS.KEEP
end

function M.getPartsSaleBonus(record, farmId)
    return math.max(tonumber(getLevelValue((M.getRoleConfig(M.ROLES.STOREKEEPER) or {}).PART_SALE_BONUS,
        M.getStaffLevel(record, M.ROLES.STOREKEEPER, farmId), 0)) or 0, 0)
end

--- Server: sell only the old part of a successful staff replacement. A
--- failed credit falls back to the physical return, never losing the part.
function M.sellRemovedPartServer(ctx, vehicle, procedure, removed)
    if ctx ~= nil and ctx.guestService then return false end
    if g_server == nil or vehicle == nil or not vehicle.isServer or removed == nil
        or not hasUpgrades(ctx)
        or M.getRemovedPartsMode(getContextRecord(ctx), ctx.farmId) ~= M.REMOVED_PARTS.SELL then
        return false
    end
    local record = getContextRecord(ctx)
    local state = removed.state
    local tier = removed.tier or ADS_Utils.getNameByValue(
        ADS_Config.SPARE_PARTS_BOX.CONSUMABLE_PART_QUALITIES, state.quality) or "OEM"
    local resource = removed.boxed and state.resource
        or state.health or (1 - (tonumber(state.clogging) or 0))
    local target = ADS_PartsShop.getModelTarget(vehicle)
    if removed.boxed and target == nil then return false end
    local info = ADS_PartsShop.getPartResaleInfo(target, procedure.targetId, tier, resource, state.grade)
    if info == nil then return false end
    local amount = math.floor(info.value * (1 + M.getPartsSaleBonus(record, ctx.farmId)) + 0.5)
    return amount == 0 or ADS_Workshop.changeFarmBalance(vehicle:getOwnerFarmId(), amount,
        getMoneyType("partsSale")) == true
end

-- ==========================================================
--                     WORKSHOP STORAGE (C5)
-- ==========================================================
-- Everything lying within the parts radius of the workshop area, grouped by
-- type for the storage list of the management page: fluids in litres, grease
-- in grams (per quality), fixed-size parts per size grade and quality, and
-- parts boxes (filters and components) per vehicle model and quality. Only
-- free boxes count as available; reserved ones are counted apart. Read only,
-- the client scans the synchronized objects.

M.STORAGE_GROUPS = {FLUIDS = "fluids", CONSUMABLES = "consumables", PARTS = "parts"}
M.STORAGE_KINDS = {FLUID = "fluid", GREASE = "grease", PACK = "pack", BOX = "box"}
M.STORAGE_GREASE_KEY = "grease"
local STORAGE_EPSILON = 0.001

function M.getStorageRadius()
    local config = ADS_Config ~= nil and ADS_Config.MAINTENANCE ~= nil
        and ADS_Config.MAINTENANCE.PLAYER_WORKSHOP or nil
    return math.max(tonumber(config ~= nil and config.PARTS_RADIUS_WORKSHOP) or 30, 0)
end

local function isConsumablePart(componentId)
    local config = ADS_Config.SPARE_PARTS_BOX or {}
    for _, entry in ipairs(config.CONSUMABLE_PARTS or {}) do
        if entry.id == componentId then
            return true
        end
    end
    return false
end

local function addStorage(storage, group, key, kind, detailKey, detail, amount, reserved)
    local entry = storage.entries[key]
    if entry == nil then
        entry = {group = group, key = key, kind = kind, total = 0, reserved = 0,
            details = {}, detailIndex = {}}
        storage.entries[key] = entry
        storage.list[#storage.list + 1] = entry
    end
    local line = entry.detailIndex[detailKey]
    if line == nil then
        line = detail
        line.key = detailKey
        line.amount = 0
        line.reserved = 0
        entry.detailIndex[detailKey] = line
        entry.details[#entry.details + 1] = line
    end
    line.amount = line.amount + (amount or 0)
    line.reserved = line.reserved + (reserved or 0)
    entry.total = entry.total + (amount or 0)
    entry.reserved = entry.reserved + (reserved or 0)
end

local function isParkedItem(object)
    return ADS_Canisters ~= nil and ADS_Canisters.isParked ~= nil and ADS_Canisters.isParked(object)
end

--- Adds one object of the world to the storage (no distance check).
function M.collectStorageObject(storage, object)
    if ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isBox(object) then
        local state = ADS_SparePartsBox.getState(object)
        if state.isPreview or state.componentId == "" then
            return
        end
        local reserved = ADS_SparePartsBox.isReserved(object)
        local group = isConsumablePart(state.componentId)
            and M.STORAGE_GROUPS.CONSUMABLES or M.STORAGE_GROUPS.PARTS
        addStorage(storage, group, state.componentId, M.STORAGE_KINDS.BOX,
            (state.vehicleModel or "") .. "|" .. tostring(state.tier),
            {vehicleName = state.vehicleName, tier = state.tier},
            reserved and 0 or 1, reserved and 1 or 0)
        return
    end
    if isParkedItem(object) then
        return
    end
    if ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack(object) then
        local state = ADS_ConsumablePack.getPartState(object)
        local _, _, count = ADS_ConsumablePack.getSelection(object)
        count = math.floor(tonumber(count) or 0)
        if state ~= nil and state.targetId ~= nil and count > 0 then
            addStorage(storage, M.STORAGE_GROUPS.CONSUMABLES, state.targetId, M.STORAGE_KINDS.PACK,
                tostring(state.grade) .. "|" .. tostring(state.quality),
                {grade = state.grade, tier = state.quality}, count, 0)
        end
        return
    end
    if ADS_Canisters ~= nil and ADS_Canisters.isToolItem ~= nil and ADS_Canisters.isToolItem(object) then
        return
    end
    local fillUnits = object.spec_fillUnit ~= nil and object.spec_fillUnit.fillUnits or nil
    if fillUnits == nil or object.getFillUnitFillLevel == nil or object.getFillUnitFillType == nil then
        return
    end
    for index = 1, #fillUnits do
        local level = tonumber(object:getFillUnitFillLevel(index)) or 0
        if level > STORAGE_EPSILON then
            local fillTypeIndex = object:getFillUnitFillType(index)
            local fluid = ADS_Canisters ~= nil and ADS_Canisters.getFluidInfo(fillTypeIndex) or nil
            local greaseTier = fluid == nil and ADS_Consumables ~= nil
                and ADS_Consumables.getGreaseTierByFillType ~= nil
                and ADS_Consumables.getGreaseTierByFillType(fillTypeIndex) or nil
            if fluid ~= nil then
                addStorage(storage, M.STORAGE_GROUPS.FLUIDS, fluid.consumableKey, M.STORAGE_KINDS.FLUID,
                    fluid.tier, {tier = fluid.tier}, level, 0)
            elseif greaseTier ~= nil then
                addStorage(storage, M.STORAGE_GROUPS.FLUIDS, M.STORAGE_GREASE_KEY, M.STORAGE_KINDS.GREASE,
                    greaseTier, {tier = greaseTier}, level, 0)
            elseif ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isChainOilStock ~= nil
                and ADS_PlayerWorkshop.isChainOilStock(object, fillTypeIndex) then
                addStorage(storage, M.STORAGE_GROUPS.FLUIDS, "chainOil", ADS_PlayerWorkshop.STOCK_KINDS.CHAIN_OIL,
                    "", {}, level, 0)
            end
        end
    end
end

--- The storage of the explicit site or the workshop the vehicle stands in: {site, radius,
--- entries = {[key] = entry}, list = {entry, ...}}. Without a site the
--- lists stay empty.
function M.getStorage(vehicle, site, farmId)
    local storage = {site = site or M.getSite(vehicle), radius = M.getStorageRadius(), entries = {}, list = {}}
    if storage.site == nil then
        return storage
    end
    local mission = g_currentMission
    local objects = mission ~= nil and mission.vehicleSystem ~= nil
        and mission.vehicleSystem.vehicles or {}
    farmId = farmId or ADS_Workshop.getServiceFarmId(vehicle)
    local seen, scan = {}, {}
    for _, object in pairs(objects) do
        if not seen[object] and type(object) == "table" and not object.isDeleted
            and object.rootNode ~= nil and object.rootNode ~= 0
            and ADS_PlayerWorkshop.canUseSupply(object, farmId) then
            seen[object] = true
            local x, y, z = getWorldTranslation(object.rootNode)
            local distance = M.getSiteDistance(storage.site, x, y, z, scan)
            if distance ~= nil and distance <= storage.radius then
                M.collectStorageObject(storage, object)
            end
        end
    end
    return storage
end

-- ==========================================================
--                    ON-FOOT MANAGEMENT ACCESS
-- ==========================================================

function M.canManageSite(placeable, point, farmId)
    return isEnabled() and placeable ~= nil and point ~= nil and point.isEnabled ~= false
        and placeable.spec_workshop ~= nil
        and placeable.spec_workshop.sellingPoint == point
        and ADS_Workshop.isSiteAccessibleToFarm(placeable, farmId)
        and ADS_Workshop.getSiteType(placeable, point) == AdvancedDamageSystem.WORKSHOP.OWN
end

local function onManagementTrigger(point, triggerId, otherId, onEnter, onLeave)
    if g_localPlayer == nil or otherId ~= g_localPlayer.rootNode then
        return
    end
    local system = g_currentMission.activatableObjectsSystem
    if onLeave then
        if point.adsManagementActivatable ~= nil then
            system:removeActivatable(point.adsManagementActivatable)
        end
        point.adsManagementPlayerInRange = false
        return
    end
    if not onEnter then
        return
    end
    if point.adsManagementActivatable ~= nil then
        system:removeActivatable(point.adsManagementActivatable)
    end
    point.adsManagementPlayerInRange = true
    -- Resolve the building only on trigger entry, never in per-frame checks.
    local placeable = ADS_Workshop.getWorkshopSite(nil, point)
    if placeable ~= nil then
        local action = {placeable = placeable, point = point,
            activateText = g_i18n:getText("ads_own_manage_action")}
        function action:getIsActivatable()
            if not self.point.adsManagementPlayerInRange
                or g_localPlayer == nil or g_localPlayer:getIsInVehicle() then
                return false
            end
            local farmId = g_currentMission:getFarmId()
            if M.canManageSite(self.placeable, self.point, farmId) then
                self.activateText = g_i18n:getText("ads_own_manage_action")
                return true
            end
            self.activateText = g_i18n:getText("ads_own_guest_action")
            return farmId > 0 and ADS_Workshop.isGuestWorkshopOpen(self.placeable, self.point)
                and not ADS_Workshop.isSiteAccessibleToFarm(self.placeable, farmId)
        end
        function action:getDistance(x, y, z)
            local px, py, pz = getWorldTranslation(self.point.playerTrigger)
            return MathUtil.vector3Length(x - px, y - py, z - pz)
        end
        function action:run()
            if not self:getIsActivatable() then return end
            local farmId = g_currentMission:getFarmId()
            if M.canManageSite(self.placeable, self.point, farmId) then
                ADS_WorkshopDialog.showManagement(self.placeable, self.point, farmId)
            else
                local vehicles = self.point:determineCurrentVehicles()
                if #vehicles == 0 then
                    InfoDialog.show(g_i18n:getText("ads_own_guest_no_vehicle"))
                    return
                end
                g_workshopScreen:setSellingPoint(self.point, false, true, false)
                g_workshopScreen:setVehicles(vehicles)
                g_gui:showGui("WorkshopScreen")
            end
        end
        point.adsManagementActivatable = action
        system:addActivatable(action)
    end
end

local function onManagementPointDelete(point)
    if point.adsManagementActivatable ~= nil and g_currentMission ~= nil then
        g_currentMission.activatableObjectsSystem:removeActivatable(point.adsManagementActivatable)
    end
    point.adsManagementActivatable = nil
    point.adsManagementPlayerInRange = false
end

local function onOpenWorkshopMenu(point, superFunc, ...)
    if g_currentMission ~= nil and g_localPlayer ~= nil
        and not g_localPlayer:getIsInVehicle() then
        local farmId = g_currentMission:getFarmId()
        local placeable = ADS_Workshop.getWorkshopSite(nil, point)
        if M.canManageSite(placeable, point, farmId)
            and #point:determineCurrentVehicles() == 0 then
            -- The vanilla action may win selection over the extra management
            -- action at the same trigger. Empty own workshops must still open
            -- management through that ordinary entry, never an empty vehicle UI.
            ADS_WorkshopDialog.showManagement(placeable, point, farmId)
            return
        end
    end
    return superFunc(point, ...)
end

-- Reuse the vanilla player's interaction trigger and its enter/leave lifecycle.
-- The vehicle action remains available alongside the management action.
if VehicleSellingPoint ~= nil then
    VehicleSellingPoint.openMenu = Utils.overwrittenFunction(
        VehicleSellingPoint.openMenu, onOpenWorkshopMenu)
    VehicleSellingPoint.triggerCallback = Utils.appendedFunction(
        VehicleSellingPoint.triggerCallback, onManagementTrigger)
    VehicleSellingPoint.delete = Utils.prependedFunction(
        VehicleSellingPoint.delete, onManagementPointDelete)
end

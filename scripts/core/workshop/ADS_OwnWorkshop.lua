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

M.FREE_LABOR_FEATURE = "freeLabor"
M.UPGRADES_FEATURE = "workshopUpgrades"
M.STATE_MODULE = "ownWorkshop"
M.BAY_HOLD_LABEL = "ads_ws_hold_own_bay"

M.ACTION_START_PLAN = "ownWorkshopStartPlan"
M.ACTION_CANCEL_PLAN_ITEM = "ownWorkshopCancelPlanItem"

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
    PAINT_BOOTH = "paintBooth"
}

M.MAX_LEVEL = 3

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

local function hasUpgrades(ctx)
    return isEnabled() and ADS_Workshop.hasFeature(ctx, M.UPGRADES_FEATURE)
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

--- Monthly salary of a profession at a level (0 when no one is hired).
function M.getSalary(role, level)
    level = tonumber(level) or 0
    local config = M.getRoleConfig(role)
    if config == nil or level <= 0 then
        return 0
    end
    return math.max(tonumber(config.SALARY ~= nil and config.SALARY[level]) or 0, 0)
end

--- Cost of the training to a level (2 or 3).
function M.getTrainingCost(role, level)
    local config = M.getRoleConfig(role)
    local costs = config ~= nil and config.TRAINING_COST or nil
    return math.max(tonumber(costs ~= nil and costs[(tonumber(level) or 0) - 1]) or 0, 0)
end

function M.getEquipmentPrice(equipmentId)
    local config = M.getEquipmentConfig(equipmentId)
    return math.max(tonumber(config ~= nil and config.PRICE) or 0, 0)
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
--                           STATE
-- ==========================================================

ADS_WorkshopState.registerModule(M.STATE_MODULE, {
    scope = ADS_WorkshopState.SCOPES.FARM,
    version = 1,
    createDefault = function()
        return {staff = {}, equipment = {}, plan = {}, nextPlanId = 1, bays = {}}
    end
})

--- Upgrade record of a farm (read only): staff[role] = level,
--- equipment[id] = true, plan = items, paidMonth, bays = vehicle ids.
function M.getRecord(farmId)
    if farmId == nil then
        return {staff = {}, equipment = {}, plan = {}, bays = {}}
    end
    return ADS_WorkshopState.get(M.STATE_MODULE, farmId) or {}
end

local function getContextRecord(ctx)
    return ADS_WorkshopState.getForContext(ctx, M.STATE_MODULE) or {}
end

function M.getStaffLevel(record, role)
    return math.clamp(math.floor(tonumber(record ~= nil and record.staff ~= nil
        and record.staff[role]) or 0), 0, M.MAX_LEVEL)
end

function M.hasEquipment(record, equipmentId)
    return record ~= nil and record.equipment ~= nil
        and record.equipment[equipmentId] == true
end

--- Monthly salary of all hired staff.
function M.getMonthlySalary(record)
    local total = 0
    for _, role in ipairs(M.getRoles()) do
        total = total + M.getSalary(role, M.getStaffLevel(record, role))
    end
    return total
end

function M.getStaffCount(record)
    local count = 0
    for _, role in ipairs(M.getRoles()) do
        if M.getStaffLevel(record, role) > 0 then
            count = count + 1
        end
    end
    return count
end

--- Vehicles the workshop works on at the same time.
function M.getBayCount(record)
    local config = M.getRoleConfig(M.ROLES.RECEPTIONIST) or {}
    return math.max(math.floor(tonumber(getLevelValue(
        config.BAYS,
        M.getStaffLevel(record, M.ROLES.RECEPTIONIST),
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

local function getRoleValue(record, role, key, default)
    local config = M.getRoleConfig(role) or {}
    return getLevelValue(config[key], M.getStaffLevel(record, role), default)
end

ADS_Workshop.registerModifierProvider(M.STATE_MODULE, function(ctx)
    if not hasUpgrades(ctx) then
        return {}
    end
    local record = getContextRecord(ctx)
    local roles = M.ROLES
    local mechanicDuration = getRoleValue(record, roles.MECHANIC, "DURATION", 1)
    local diagnosticsDuration = getRoleValue(record, roles.DIAGNOSTICIAN, "DURATION", 1)
    local effects = {
        {param = "tradeDurationMultiplier", category = TRADES.MECHANICAL, op = "mul", value = mechanicDuration},
        {param = "tradeDurationMultiplier", category = TRADES.ELECTRICAL, op = "mul", value = diagnosticsDuration},
        {param = "tradeDurationMultiplier", category = TRADES.DIAGNOSTICS, op = "mul", value = diagnosticsDuration},
        {param = "tradeDurationMultiplier", category = TRADES.BODY, op = "mul",
            value = getRoleValue(record, roles.BODYWORKER, "DURATION", 1)},
        {param = "repairRemainingStress", op = "set",
            value = getRoleValue(record, roles.MECHANIC, "REPAIR_REMAINING_STRESS", 0)},
        {param = "installDefectMultiplier", op = "set",
            value = getRoleValue(record, roles.MECHANIC, "INSTALL_DEFECT_MULTIPLIER", 1)}
    }
    local lift = M.getEquipmentConfig(M.EQUIPMENT.LIFT) or {}
    if M.hasEquipment(record, M.EQUIPMENT.LIFT) then
        effects[#effects + 1] = {
            param = "durationMultiplier",
            category = ADS_Workshop.WORK_CATEGORIES.COMPONENT_REPLACEMENT,
            op = "mul",
            value = tonumber(lift.REPLACEMENT_DURATION) or 1
        }
    end
    -- The reception staff sets the working hours; false runs around the clock.
    local hours = getRoleValue(record, roles.RECEPTIONIST, "HOURS", nil)
    if hours == false then
        effects[#effects + 1] = {feature = "roundTheClock", op = "enable"}
    elseif type(hours) == "table" then
        effects[#effects + 1] = {param = "openHour", op = "set", value = hours[1]}
        effects[#effects + 1] = {param = "closeHour", op = "set", value = hours[2]}
    end
    -- The storekeeper buys cheaper with a parts storage only.
    if M.hasEquipment(record, M.EQUIPMENT.PARTS_STORAGE) then
        local discount = math.clamp(tonumber(getRoleValue(
            record, roles.STOREKEEPER, "PART_DISCOUNT", 0)) or 0, 0, 1)
        effects[#effects + 1] = {param = "partPriceMultiplier", op = "mul", value = 1 - discount}
        effects[#effects + 1] = {param = "materialPriceMultiplier", op = "mul", value = 1 - discount}
        effects[#effects + 1] = {param = "suppliesPriceMultiplier", op = "mul",
            value = getRoleValue(record, roles.STOREKEEPER, "SUPPLIES_MULTIPLIER", 1)}
    end
    return {{id = "ownWorkshopUpgrades", source = M.STATE_MODULE, priority = 10, effects = effects}}
end)

-- ==========================================================
--                       WORK ACCESS
-- ==========================================================

-- What a work needs from the own workshop: {role, level, equipment} or nil.
-- The classes and operations come from the procedure type requirements.
local function getWorkNeed(vehicle, procedure, requirements)
    local serviceClass = requirements.serviceClass
    local operation = requirements.operation
    local trade = requirements.trade
    local roles = M.ROLES
    if serviceClass == "inspection" then
        if operation == "inspection:" .. tostring(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS) then
            return {role = roles.DIAGNOSTICIAN, level = 2, equipment = M.EQUIPMENT.DIAGNOSTIC_BENCH}
        end
        return nil
    end
    if trade == TRADES.BODY then
        local definition = procedure ~= nil
            and ADS_Maintenance.getAdditionalWorkDefinition(procedure.targetId) or nil
        if definition ~= nil and definition.repaintsVehicle == true then
            return {role = roles.BODYWORKER, level = 2, equipment = M.EQUIPMENT.PAINT_BOOTH}
        end
        return {role = roles.BODYWORKER, level = 1}
    end
    if serviceClass == "additionalWork" then
        return {role = roles.DIAGNOSTICIAN, level = 3, equipment = M.EQUIPMENT.DIAGNOSTIC_BENCH}
    end
    if serviceClass ~= "field" and serviceClass ~= "shop" then
        -- Service, fluids and lubrication: the garage does them.
        return nil
    end
    local isReplacement = operation == "replacement"
    if trade == TRADES.ELECTRICAL then
        return {role = roles.DIAGNOSTICIAN, level = isReplacement and 2 or 1}
    end
    if serviceClass == "shop" then
        if isReplacement then
            return {role = roles.MECHANIC, level = 3, equipment = M.EQUIPMENT.CRANE}
        end
        return {role = roles.MECHANIC, level = 2}
    end
    if isReplacement then
        return {role = roles.MECHANIC, level = 2, equipment = M.EQUIPMENT.LIFT}
    end
    -- The garage repairs field components of maintainable vehicles only.
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local maintainability = tonumber(spec ~= nil and spec.maintainability) or 1
    if maintainability < (tonumber(getConfig().GARAGE_FIELD_REPAIR_MAINTAINABILITY) or 0) then
        return {role = roles.MECHANIC, level = 1}
    end
    return nil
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
    local hasStaff = M.getStaffLevel(record, need.role) >= need.level
    local hasEquipment = need.equipment == nil or M.hasEquipment(record, need.equipment)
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

-- ==========================================================
--                        UPGRADE PLAN
-- ==========================================================

-- Staff and equipment as they will be once the whole plan is done.
local function getProjection(record)
    local projection = {staff = {}, equipment = {}, roleBusy = {}, equipmentBusy = {}}
    for _, role in ipairs(M.getRoles()) do
        projection.staff[role] = M.getStaffLevel(record, role)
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

--- Checks plan items against the farm record and prices them. Returns ok,
--- reason, reasonArgs, priced items {kind, target, level, cost}, the total
--- cost (negative for a sale) and the projected staff and equipment once
--- the plan and the items are done. allowEmpty accepts an empty item list
--- (the window prices its plan cart with it).
function M.priceItems(record, items, allowEmpty)
    if type(items) ~= "table" or (#items == 0 and allowEmpty ~= true) then
        return false, "ownPlanEmpty"
    end
    local projection = getProjection(record)
    local priced = {}
    local total = 0
    -- The mechanic is hired first (C2): other professions only once a
    -- mechanic works here or is hired in the same plan.
    local mechanicPlanned = (projection.staff[M.ROLES.MECHANIC] or 0) > 0
    for _, item in ipairs(items) do
        if type(item) == "table" and item.kind == M.PLAN_KINDS.HIRE and item.target == M.ROLES.MECHANIC then
            mechanicPlanned = true
        end
    end
    for _, item in ipairs(items) do
        local kind = type(item) == "table" and item.kind or nil
        local target = type(item) == "table" and item.target or nil
        local entry = {kind = kind, target = target, cost = 0}
        if kind == M.PLAN_KINDS.HIRE or kind == M.PLAN_KINDS.TRAIN or kind == M.PLAN_KINDS.FIRE then
            if M.getRoleConfig(target) == nil then
                return false, "ownPlanInvalid"
            end
            local level = projection.staff[target] or 0
            if kind == M.PLAN_KINDS.HIRE then
                if level > 0 then
                    return false, "ownPlanAlreadyHired"
                end
                if target ~= M.ROLES.MECHANIC and not mechanicPlanned then
                    return false, "ownPlanNeedsMechanic"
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
                if current <= 0 then
                    return false, "ownPlanNotHired"
                elseif projection.roleBusy[target] then
                    return false, "ownPlanRoleBusy"
                end
                entry.level = current
                entry.cost = M.getSalary(target, current)
                    * math.max(tonumber(getConfig().SEVERANCE_MONTHS) or 0, 0)
                projection.staff[target] = 0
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
                if not M.hasEquipment(record, target) or projection.equipmentBusy[target] then
                    return false, "ownPlanNotOwned"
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

--- Time a plan item takes in game hours.
function M.getItemHours(item)
    local config = getConfig()
    if item.kind == M.PLAN_KINDS.HIRE then
        return math.max(tonumber(config.HIRE_HOURS) or 0, 0)
    elseif item.kind == M.PLAN_KINDS.TRAIN then
        return math.max(tonumber(config.TRAINING_HOURS) or 0, 0)
    end
    return math.max(tonumber(config.INSTALL_HOURS) or 0, 0)
end

-- A training starts once the employee holds the level below it and no
-- other plan item of the profession runs.
local function canStartItem(data, item)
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

ADS_WorkshopState.registerAction(M.ACTION_START_PLAN, {
    permission = "farmManager",
    validate = function(context, payload)
        if not isEnabled() then
            return false, "ownPlanInvalid"
        end
        local ok, reason, reasonArgs, _, total = M.priceItems(
            M.getRecord(context.farmId), payload ~= nil and payload.items or nil)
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
        local ok, reason, _, priced = M.priceItems(M.getRecord(farmId), payload.items)
        if not ok then
            return false, reason
        end
        local now = ADS_Workshop.getAbsoluteHours()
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

-- Only a waiting item can be cancelled, with a full refund; the trainings
-- queued after it for the same profession are cancelled with it.
ADS_WorkshopState.registerAction(M.ACTION_CANCEL_PLAN_ITEM, {
    permission = "farmManager",
    validate = function(context, payload)
        local record = M.getRecord(context.farmId)
        local id = tonumber(payload ~= nil and payload.id)
        for _, item in ipairs(record.plan or {}) do
            if item.id == id then
                if item.status ~= M.PLAN_STATUS.WAITING then
                    return false, "ownPlanItemStarted"
                end
                return true
            end
        end
        return false, "ownPlanItemNotFound"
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

--- Client request helpers (the result arrives through callback(ok, reason)).
function M.requestPlan(vehicle, items, callback)
    return ADS_WorkshopState.requestAction(M.ACTION_START_PLAN, {items = items},
        {vehicle = vehicle}, callback)
end

function M.requestCancelPlanItem(vehicle, id, callback)
    return ADS_WorkshopState.requestAction(M.ACTION_CANCEL_PLAN_ITEM, {id = id},
        {vehicle = vehicle}, callback)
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
    local due = false
    for _, item in ipairs(record.plan or {}) do
        if item.status == M.PLAN_STATUS.RUNNING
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
        local kept = {}
        for _, item in ipairs(data.plan) do
            if item.status == M.PLAN_STATUS.RUNNING
                and (tonumber(item.untilHours) or 0) <= now then
                if item.kind == M.PLAN_KINDS.HIRE then
                    data.staff[item.target] = 1
                elseif item.kind == M.PLAN_KINDS.TRAIN then
                    data.staff[item.target] = math.max(M.getStaffLevel(data, item.target),
                        tonumber(item.level) or 0)
                elseif item.kind == M.PLAN_KINDS.BUY then
                    data.equipment[item.target] = true
                end
            else
                kept[#kept + 1] = item
            end
        end
        data.plan = kept
        for _, item in ipairs(data.plan) do
            if item.status == M.PLAN_STATUS.WAITING and canStartItem(data, item) then
                startItem(item, now)
            end
        end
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
--                            BAYS
-- ==========================================================

local function isOwnWorkOrder(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local workOrder = spec ~= nil and spec.workOrder or nil
    if workOrder == nil or workOrder.status ~= ADS_Maintenance.WORK_ORDER_STATUS.RUNNING then
        return false
    end
    return hasUpgrades(ADS_Workshop.resolveContext(workOrder.workshopType, vehicle))
end

local function getVehicleByUniqueId(uniqueId)
    for _, vehicle in pairs(ADS_Main ~= nil and ADS_Main.vehicles or {}) do
        if vehicle.uniqueId == uniqueId then
            return vehicle
        end
    end
    return nil
end

local function getVehicleFarmId(vehicle)
    return vehicle ~= nil and vehicle.getOwnerFarmId ~= nil and vehicle:getOwnerFarmId() or nil
end

-- The bay list keeps the running own workshop orders of a farm in start
-- order; the first BAYS of them are in work.
local function reconcileBays(farmId, record)
    local running = {}
    for _, vehicle in pairs(ADS_Main ~= nil and ADS_Main.vehicles or {}) do
        if vehicle.uniqueId ~= nil and getVehicleFarmId(vehicle) == farmId
            and isOwnWorkOrder(vehicle) then
            running[vehicle.uniqueId] = true
        end
    end
    local bays = {}
    local listed = {}
    for _, uniqueId in ipairs(record.bays or {}) do
        if running[uniqueId] and not listed[uniqueId] then
            bays[#bays + 1] = uniqueId
            listed[uniqueId] = true
        end
    end
    local missing = {}
    for uniqueId in pairs(running) do
        if not listed[uniqueId] then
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
    if changed then
        updateRecord(farmId, function(data)
            data.bays = bays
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
        if getBayIndex(getContextRecord(ctx), vehicle.uniqueId) == nil then
            updateRecord(ctx.farmId, function(data)
                data.bays[#data.bays + 1] = vehicle.uniqueId
            end)
        end
    end)

ADS_Workshop.addListener(ADS_Workshop.EVENTS.WORK_ORDER_FINISHED,
    function(ctx, vehicle, workOrder)
        if vehicle == nil or not vehicle.isServer or vehicle.uniqueId == nil
            or ctx == nil or ctx.farmId == nil or not hasUpgrades(ctx) then
            return
        end
        if getBayIndex(getContextRecord(ctx), vehicle.uniqueId) ~= nil then
            updateRecord(ctx.farmId, function(data)
                local bays = {}
                for _, uniqueId in ipairs(data.bays) do
                    if uniqueId ~= vehicle.uniqueId then
                        bays[#bays + 1] = uniqueId
                    end
                end
                data.bays = bays
            end)
        end
    end)

ADS_Workshop.registerProgressRule("ownWorkshopBays", {priority = 30, check = function(ctx, vehicle, workOrder, options)
    if not hasUpgrades(ctx) or vehicle == nil or vehicle.uniqueId == nil then
        return true
    end
    local record = getContextRecord(ctx)
    local index = getBayIndex(record, vehicle.uniqueId)
    if index ~= nil and index > M.getBayCount(record) then
        return false, "ownWorkshopBaysFull", {labelKey = M.BAY_HOLD_LABEL}
    end
    return true
end})

-- Remaining work of a running order in hours (its hold included).
local function getRemainingHours(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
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
    if not hasUpgrades(ctx) then
        return 0
    end
    local record = getContextRecord(ctx)
    local remaining = {}
    for _, uniqueId in ipairs(record.bays or {}) do
        if vehicle == nil or uniqueId ~= vehicle.uniqueId then
            remaining[#remaining + 1] = getRemainingHours(getVehicleByUniqueId(uniqueId))
        end
    end
    local bays = M.getBayCount(record)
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
--                        SERVER SCAN
-- ==========================================================

--- One server pass over all farms: plan, salary and bays. Exposed for the
--- console commands and tests.
function M.processServer()
    if not isEnabled() or g_currentMission == nil
        or g_currentMission.getIsServer == nil
        or not g_currentMission:getIsServer() then
        return
    end
    local now = ADS_Workshop.getAbsoluteHours()
    local month = M.getMonthIndex()
    for _, farmId in ipairs(getFarmIds()) do
        local record = M.getRecord(farmId)
        processFarm(farmId, record, now, month)
        reconcileBays(farmId, M.getRecord(farmId))
    end
end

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
        if not hasUpgrades(ctx) then
            return nil
        end
        local record = getContextRecord(ctx)
        local count = M.getStaffCount(record)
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
        if not hasUpgrades(ctx) then
            return nil
        end
        local record = getContextRecord(ctx)
        local bays = M.getBayCount(record)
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
-- (sellTriggerNode) and ownWorkshop set. A vehicle whose body is in that
-- area of a workshop of its own farm stands in the own workshop. The check
-- reads the vanilla trigger list and is cached per vehicle for a second.
-- Parts and storage around the workshop are measured from the area: the
-- trigger origin minus the radius of its shape.

local SITE_CACHE_MS = 1000
local siteCache = setmetatable({}, {__mode = "k"})

local function getOwnSellingPoints(farmId)
    local points = {}
    local mission = g_currentMission
    local system = mission ~= nil and mission.placeableSystem or nil
    for _, placeable in pairs(system ~= nil and system.placeables or {}) do
        local spec = placeable.spec_workshop
        local point = spec ~= nil and spec.sellingPoint or nil
        if point ~= nil and point.ownWorkshop == true and point.sellTriggerNode ~= nil
            and point.isEnabled ~= false
            and placeable.getOwnerFarmId ~= nil and placeable:getOwnerFarmId() == farmId then
            points[#points + 1] = point
        end
    end
    return points
end

local function isVehicleInPoint(point, vehicle)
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

--- The own workshop (vanilla selling point) the vehicle stands in, or nil.
function M.getSite(vehicle)
    if vehicle == nil or vehicle.isDeleted or vehicle.getOwnerFarmId == nil then
        return nil
    end
    local now = g_time or 0
    local cached = siteCache[vehicle]
    if cached ~= nil and now - cached.time < SITE_CACHE_MS and now >= cached.time then
        return cached.site
    end
    local site = nil
    for _, point in ipairs(getOwnSellingPoints(vehicle:getOwnerFarmId())) do
        if isVehicleInPoint(point, vehicle) then
            site = point
            break
        end
    end
    siteCache[vehicle] = {time = now, site = site}
    return site
end

--- Whether the vehicle stands in an own workshop of its farm.
function M.isVehicleAtSite(vehicle)
    return M.getSite(vehicle) ~= nil
end

--- Metres from a point to the vehicle area of the workshop (0 inside it).
function M.getSiteDistance(site, x, y, z)
    local node = site ~= nil and site.sellTriggerNode or nil
    if node == nil or node == 0 or x == nil then
        return nil
    end
    local radius = 0
    if getShapeBoundingSphere ~= nil then
        local _, _, _, shapeRadius = getShapeBoundingSphere(node)
        radius = tonumber(shapeRadius) or 0
    end
    local cx, cy, cz = getWorldTranslation(node)
    local dx, dy, dz = x - cx, y - cy, z - cz
    return math.max(math.sqrt(dx * dx + dy * dy + dz * dz) - radius, 0)
end

-- Server trust: work orders for the staff only for a vehicle in the workshop.
ADS_Workshop.registerTypeLocationCheck(AdvancedDamageSystem.WORKSHOP.OWN, function(vehicle)
    if M.isVehicleAtSite(vehicle) then
        return true
    end
    return false, "ownWorkshopNotInZone"
end)

-- ==========================================================
--                  PARTS FROM STORAGE (C3)
-- ==========================================================

--- Whether the staff of this context works only with the parts boxes in
--- the workshop storage: no storekeeper buys them. With a storekeeper the
--- part is bought at the catalog price when the work starts.
function M.needsPhysicalParts(ctx)
    if not hasUpgrades(ctx) then
        return false
    end
    return M.getStaffLevel(getContextRecord(ctx), M.ROLES.STOREKEEPER) <= 0
end

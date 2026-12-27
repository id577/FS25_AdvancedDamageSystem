-- ==========================================================
--             WORKSHOP WINDOW: OWN WORKSHOP MANAGEMENT
-- ==========================================================
--
-- The management page of ADS_WorkshopDialog for a workshop type with the
-- "workshopUpgrades" feature (ADS_OwnWorkshop). It shows the summary of the
-- own workshop in the scrolling list, one card per profession and per piece
-- of equipment, and replaces the work order on the right with the upgrade
-- plan: the card
-- actions collect hires, trainings, dismissals, purchases and sales in a
-- plan cart, and "Start plan" sends the confirmed quote to the server,
-- including each training level and price. Running and waiting items are listed
-- under the cart.
-- Both waiting and running plan rows keep their cancellation button; running
-- rows show the activity spinner to its left. A blocked cancellation names
-- the dependent plan item or employee that needs attention first.
-- Remaining upgrade times use the same monotonic clock as the server plan.
-- On-foot management supplies the farm and building explicitly, without a vehicle.
-- With management disabled the summary becomes a warning above the workshop
-- settings and storage, pointing to the mod setting that restores management.
-- With Contractor management, profession cards show the synchronized person's
-- name, qualification and status; an absent person, or one whose room or
-- equipment is missing (named on the card), is shown in orange. Their action
-- opens Contractor staff instead of adding a hire/training to the internal
-- ADS upgrade cart. The summary then keeps only bays and staff, followed by
-- a note and a button to the Contractor staff menu, and the overtime
-- setting is hidden (Contractor staff work around the clock).

local W = ADS_WorkshopDialog

local CARDS_PER_ROW = 3
local LEVEL_COUNT = 3
local CARD_HEIGHT = 386
local EQUIPMENT_CARD_HEIGHT = 192
local LEVEL_HEIGHT = 88
local BUSY_BANNER_COLOR = {0.60, 0.28, 0.045, 1}
local BUSY_ICON_COLOR = {0.95, 0.50, 0.10, 1}

-- Equipment named by the level descriptions; these hints describe unlocks,
-- while the workshop API remains responsible for validating each job.
local LEVEL_EQUIPMENT = {
    diagnostician = {"diagnosticBench", "diagnosticBench", "diagnosticBench"},
    storekeeper = {"partsStorage", "partsStorage", "partsStorage"},
    bodyworker = {"paintBooth", "paintBooth", "paintBooth"}
}

local function helpers()
    return ADS_WorkshopDialog.helpers
end

local function text(key, fallback)
    return helpers().getLocalizedText(key, fallback)
end

local function format(key, fallback, ...)
    local ok, result = pcall(string.format, text(key, fallback), ...)
    return ok and result or text(key, fallback)
end

local function iconPath(filename)
    return helpers().workshopIconDirectory .. filename
end

-- Small crisp versions of the page icons for rows, tiles and cards.
local function summaryIconPath(filename)
    return iconPath("summary/" .. filename)
end

local function formatMoney(amount)
    return g_i18n:formatMoney(tonumber(amount) or 0, 0, true, false)
end

local function formatHours(hours)
    hours = math.max(tonumber(hours) or 0, 0)
    if hours <= 0 then
        return "-"
    end
    if hours < 1 / 60 then
        return format("ads_own_short_seconds", "%d s", math.max(math.ceil(hours * 3600), 1))
    end
    return ADS_Utils.formatDuration(hours)
end

local function formatClock(hour)
    local minutes = math.floor(((tonumber(hour) or 0) % 24) * 60 + 0.5)
    return string.format("%02d:%02d", math.floor(minutes / 60) % 24, minutes % 60)
end

local function getFarmId(self)
    return self.vehicle ~= nil and self.vehicle.getOwnerFarmId ~= nil
        and self.vehicle:getOwnerFarmId() or self.managementFarmId
end

local function getRoleName(role)
    return text("ads_own_staff_" .. role, role)
end

local function getEquipmentName(equipmentId)
    return text("ads_own_equipment_" .. equipmentId, equipmentId)
end

local function getTargetName(item)
    if ADS_OwnWorkshop.getRoleConfig(item.target) ~= nil then
        return getRoleName(item.target)
    end
    return getEquipmentName(item.target)
end

function W:isManageList(list)
    return list ~= nil and (list == self.manageList or list == self.planList)
end

-- ==========================================================
--                          DATA
-- ==========================================================

-- The plan items of the farm for a profession or a piece of equipment.
local function findPlanItem(record, target, status)
    for _, item in ipairs(record.plan or {}) do
        if item.target == target and (status == nil or item.status == status) then
            return item
        end
    end
    return nil
end

local function isInCart(cart, target, kind)
    for _, item in ipairs(cart) do
        if item.target == target and (kind == nil or item.kind == kind) then
            return true
        end
    end
    return false
end

-- Whether the cart with one more item still forms a valid plan.
local function canAdd(record, cart, candidate)
    local items = {}
    for _, item in ipairs(cart) do
        items[#items + 1] = item
    end
    items[#items + 1] = candidate
    return ADS_OwnWorkshop.priceItems(record, items) == true
end

-- Drops the cart items that no longer fit the synchronized farm record
-- (another player changed the plan, a training finished), keeping the order.
local function sanitizeCart(record, cart)
    local kept = {}
    for _, item in ipairs(cart) do
        if canAdd(record, kept, item) then
            kept[#kept + 1] = item
        end
    end
    return kept
end

-- Compact remaining time for the status banner: days or hours.
local function getShortRemainingText(item, now)
    local hours = math.max((tonumber(item.untilHours) or now) - now, 0)
    if hours >= 24 then
        return format("ads_own_short_days", "%d d", math.ceil(hours / 24))
    end
    return format("ads_own_short_hours", "%d h", math.max(math.ceil(hours), 1))
end

local function getRemainingText(item, now)
    return formatHours((tonumber(item.untilHours) or now) - now)
end

-- The first equipment named by the levels up to the person's level that the
-- workshop lacks, or nil. Contractor can assign people the workshop cannot
-- equip yet; their card names what to install.
local function getMissingLevelEquipment(record, role, level)
    for staffLevel = 1, math.max(level, 1) do
        local equipmentId = (LEVEL_EQUIPMENT[role] or {})[staffLevel]
        if equipmentId ~= nil and not ADS_OwnWorkshop.hasEquipment(record, equipmentId) then
            return equipmentId
        end
    end
    return nil
end

local function buildRoleCard(record, cart, projection, role, now, farmId)
    local O = ADS_OwnWorkshop
    local external = O.isContractorStaffEnabled()
    local worker, providerState
    if external then worker, providerState = O.getExternalStaff(farmId, role) end
    local level = external and (worker ~= nil and worker.level or 0) or O.getStaffLevel(record, role)
    local projected = projection ~= nil and projection.staff[role] or level
    local card = {
        target = role,
        icon = "summary/own_staff_" .. role .. ".dds",
        title = getRoleName(role),
        pips = level,
        removeIcon = "own_plan_fire.dds"
    }
    local running = findPlanItem(record, role, O.PLAN_STATUS.RUNNING)
    -- The banner shows employment or progress; salary sits below the name.
    if running ~= nil and running.kind == O.PLAN_KINDS.HIRE then
        card.status = format("ads_own_card_hiring", "hiring: %s", getShortRemainingText(running, now))
    elseif running ~= nil then
        card.status = format("ads_own_card_training", "training: %s",
            getShortRemainingText(running, now))
    elseif level <= 0 then
        card.status = text("ads_own_status_not_hired", "not hired")
    else
        card.status = text("ads_own_status_hired", "Hired")
    end
    card.active = level > 0
    card.value = format("ads_own_card_level_progress", "Lv. %d / %d", level, O.MAX_LEVEL)
    card.note = format("ads_own_card_salary", "Salary %s/month",
        formatMoney(O.getSalary(role, math.max(level, 1))))
    card.levels = {}
    for staffLevel = 1, O.MAX_LEVEL do
        local reached = staffLevel <= level
        local description = text("ads_own_staff_" .. role .. "_level" .. staffLevel, "")
        local benefits = {}
        -- Each localized benefit has its own line; preserve sentence punctuation.
        for benefit in string.gmatch(description, "[^\n]+") do
            benefit = string.gsub(benefit, "%s*%b()", "")
            benefit = string.gsub(benefit, "^%s*(.-)%s*$", "%1")
            if benefit ~= "" then
                benefits[#benefits + 1] = "→ " .. benefit
            end
        end
        local equipmentId = (LEVEL_EQUIPMENT[role] or {})[staffLevel]
        local equipmentReady = equipmentId ~= nil and O.hasEquipment(record, equipmentId)
        local requirement = equipmentId ~= nil and format(equipmentReady
            and "ads_own_card_equipment_ready" or "ads_own_card_equipment_needed",
            equipmentReady and "Installed: %s" or "Required: %s", getEquipmentName(equipmentId)) or ""
        local salaryIncrease = O.getSalary(role, staffLevel) - O.getSalary(role, staffLevel - 1)
        card.levels[staffLevel] = {
            title = format("ads_own_card_level", "Level %d", staffLevel),
            state = requirement ~= "" and requirement
                or (external and "" or ((salaryIncrease < 0 and "-" or "+") .. formatMoney(math.abs(salaryIncrease)))),
            description = table.concat(benefits, "\n"),
            reached = reached,
            current = staffLevel == level,
            requirement = requirement,
            equipmentReady = equipmentReady
        }
    end

    -- The action follows the projected level, so a hire and its trainings
    -- can go into one plan.
    if projected <= 0 then
        card.action = {kind = O.PLAN_KINDS.HIRE, target = role}
        card.actionText = text("ads_own_action_hire", "Hire")
    elseif projected < O.MAX_LEVEL then
        card.action = {kind = O.PLAN_KINDS.TRAIN, target = role}
        card.actionText = format("ads_own_action_train", "Train · %s",
            formatMoney(O.getTrainingCost(role, projected + 1)))
    else
        card.actionText = text("ads_own_action_max", "Max level")
    end
    card.actionEnabled = card.action ~= nil and canAdd(record, cart, card.action)
    if level > 0 then
        card.remove = {kind = O.PLAN_KINDS.FIRE, target = role}
        card.removeEnabled = not isInCart(cart, role) and canAdd(record, cart, card.remove)
        -- The mechanic cannot leave before the others: the button stays
        -- active and explains why in a dialog.
        if not card.removeEnabled and not isInCart(cart, role) then
            local items = {}
            for _, item in ipairs(cart) do
                items[#items + 1] = item
            end
            items[#items + 1] = card.remove
            local _, reason, args = O.priceItems(record, items)
            if reason == "ownPlanMechanicLast" then
                card.removeEnabled = true
                card.removeBlocked = {reason = reason, args = args}
            end
        end
    end
    if external then
        local status = worker ~= nil and worker.status or providerState
        card.status = text("ads_own_staff_status_" .. tostring(status), "Staff unavailable")
        card.note = worker ~= nil and worker.name or text("ads_own_staff_contractor_note", "Managed via Contractor")
        card.active = worker ~= nil
        card.busy = worker ~= nil and not worker.available
        -- An assigned person without the room or equipment of the profession
        -- (parts storage, diagnostic bench, paint booth) is employed but
        -- limited; the missing item takes priority over an absence status.
        local missing = worker ~= nil and getMissingLevelEquipment(record, role, worker.level) or nil
        if missing ~= nil then
            card.status = format("ads_own_card_equipment_needed", "Required: %s", getEquipmentName(missing))
            card.busy = true
        end
        card.action = {kind = "staffMenu", target = role}
        card.actionText = worker == nil and text("ads_own_action_hire", "Hire")
            or text("ads_own_staff_manage", "Manage employee")
        card.actionEnabled = O.canOpenStaffMenu()
        card.remove = nil
        card.removeEnabled = false
    end
    return card
end

local function buildEquipmentCard(record, cart, equipmentId, now)
    local O = ADS_OwnWorkshop
    local owned = O.hasEquipment(record, equipmentId)
    local installing = findPlanItem(record, equipmentId, O.PLAN_STATUS.RUNNING)
    local equipmentConfig = O.getEquipmentConfig(equipmentId) or {}
    local card = {
        target = equipmentId,
        icon = equipmentConfig.ICON or ("own_equipment_" .. string.gsub(equipmentId, "(%u)", function(letter)
            return "_" .. string.lower(letter)
        end) .. ".dds"),
        title = getEquipmentName(equipmentId),
        description = text("ads_own_equipment_" .. equipmentId .. "_description", ""),
        removeIcon = "own_plan_sell.dds"
    }
    card.active = owned
    card.note = formatMoney(O.getEquipmentPrice(equipmentId))
    if installing ~= nil then
        card.status = format("ads_own_card_installing", "installing: %s",
            getShortRemainingText(installing, now))
    elseif owned then
        card.status = text("ads_own_status_owned", "installed")
    else
        card.status = text("ads_own_status_not_owned", "not owned")
    end
    if isInCart(cart, equipmentId) then
        card.actionText = text("ads_own_action_planned", "In plan")
    elseif installing ~= nil then
        card.actionText = text("ads_own_action_installing", "Installing")
    elseif owned then
        card.actionText = text("ads_own_action_owned", "Owned")
    else
        card.action = {kind = O.PLAN_KINDS.BUY, target = equipmentId}
        card.actionText = text("ads_own_action_buy", "Buy")
    end
    card.actionEnabled = card.action ~= nil and canAdd(record, cart, card.action)
    if owned then
        card.remove = {kind = O.PLAN_KINDS.SELL, target = equipmentId}
        card.removeEnabled = not isInCart(cart, equipmentId) and canAdd(record, cart, card.remove)
        -- Selling equipment some staff needs lets that employee go first (F2).
        local dependent = O.getRoleRequiringEquipment ~= nil and O.getRoleRequiringEquipment(equipmentId) or nil
        if not card.removeEnabled and dependent ~= nil and not isInCart(cart, equipmentId)
            and not isInCart(cart, dependent) then
            local fire = {kind = O.PLAN_KINDS.FIRE, target = dependent}
            local items = {}
            for _, item in ipairs(cart) do
                items[#items + 1] = item
            end
            items[#items + 1] = fire
            if canAdd(record, cart, fire) and canAdd(record, items, card.remove) then
                card.removeEnabled = true
                card.removeFires = dependent
            end
        end
    end
    return card
end

local PLAN_ITEM_NAME_KEYS = {
    hire = "ads_own_plan_hire",
    train = "ads_own_plan_train",
    fire = "ads_own_plan_fire",
    buy = "ads_own_plan_buy",
    sell = "ads_own_plan_sell"
}

local function getPlanItemName(item)
    local key = PLAN_ITEM_NAME_KEYS[item.kind] or "ads_own_plan_buy"
    if item.kind == ADS_OwnWorkshop.PLAN_KINDS.TRAIN then
        return format(key, "%s (level %d)", getTargetName(item), tonumber(item.level) or 0)
    end
    return format(key, "%s", getTargetName(item))
end

local function getCostText(cost)
    cost = tonumber(cost) or 0
    if cost < 0 then
        return "+" .. formatMoney(-cost)
    end
    return formatMoney(cost)
end

-- Estimated time until the plan and the cart are done: the items of a
-- profession run one after another, everything else in parallel.
local function getReadyHours(record, priced, now)
    local O = ADS_OwnWorkshop
    local byTarget = {}
    for _, item in ipairs(record.plan or {}) do
        if not O.isStaffPlanItem(item) or O.isInternalStaffEnabled() then
            local hours = item.status == O.PLAN_STATUS.RUNNING
                and math.max((tonumber(item.untilHours) or now) - now, 0)
                or O.getItemHours(item)
            byTarget[item.target] = (byTarget[item.target] or 0) + hours
        end
    end
    for _, item in ipairs(priced or {}) do
        if item.kind ~= O.PLAN_KINDS.FIRE and item.kind ~= O.PLAN_KINDS.SELL then
            byTarget[item.target] = (byTarget[item.target] or 0) + O.getItemHours(item)
        end
    end
    local ready = 0
    for _, hours in pairs(byTarget) do
        ready = math.max(ready, hours)
    end
    return ready
end

local function getProjectedSalary(projection)
    local O = ADS_OwnWorkshop
    if not O.isInternalStaffEnabled() then
        return 0
    end
    local total = 0
    for _, role in ipairs(O.getRoles()) do
        total = total + O.getSalary(role, projection ~= nil and projection.staff[role] or 0)
    end
    return total
end

--- Builds everything the page shows from the synchronized farm record and
--- the plan cart of the window.
function W:buildManageData()
    local O = ADS_OwnWorkshop
    local farmId = getFarmId(self)
    local record = O.getRecord(farmId)
    if not O.isManagementEnabled() then
        self.planCart = {}
        self.planSections = {}
        self.planPriced = {}
        self.planSummary = {}
        self.manageInfo = {}
        self.manageInfoSlots = {}
        self.manageSections = {self:buildSettingsSection(record)}
        for _, section in ipairs(self:buildStorageSections()) do
            self.manageSections[#self.manageSections + 1] = section
        end
        return
    end
    self.planCart = sanitizeCart(record, self.planCart or {})
    local cart = self.planCart
    local _, _, _, priced, total, projection = O.priceItems(record, cart, true)
    local now = O.getPlanAbsoluteHours()

    local staffCards = {}
    for _, role in ipairs(O.getRoles()) do
        staffCards[#staffCards + 1] = buildRoleCard(record, cart, projection, role, now, farmId)
    end
    local equipmentCards = {}
    for _, equipmentId in ipairs(O.getEquipmentIds()) do
        equipmentCards[#equipmentCards + 1] = buildEquipmentCard(record, cart, equipmentId, now)
    end
    self.manageSections = {
        self:buildSettingsSection(record),
        {title = text("ads_own_section_staff", "Staff"), cards = staffCards},
        {title = text("ads_own_section_equipment", "Equipment"), cards = equipmentCards}
    }
    for _, section in ipairs(self:buildStorageSections()) do
        self.manageSections[#self.manageSections + 1] = section
    end

    local newRows = {}
    for index, item in ipairs(priced or {}) do
        local immediate = item.kind == O.PLAN_KINDS.FIRE or item.kind == O.PLAN_KINDS.SELL
        newRows[#newRows + 1] = {
            icon = "own_plan_" .. item.kind .. ".dds",
            name = getPlanItemName(item),
            status = immediate and text("ads_own_plan_immediate", "at once")
                or format("ads_own_plan_takes", "takes %s", formatHours(O.getItemHours(item))),
            price = getCostText(item.cost),
            cartIndex = index
        }
    end
    local activeRows = {}
    for _, item in ipairs(record.plan or {}) do
        local paused = O.isStaffPlanItem(item) and not O.isInternalStaffEnabled()
        local running = item.status == O.PLAN_STATUS.RUNNING and not paused
        activeRows[#activeRows + 1] = {
            running = running,
            icon = "own_plan_" .. item.kind .. ".dds",
            name = getPlanItemName(item),
            status = paused and text("ads_own_staff_contractor_paused", "ADS staff paused")
                or (running and format("ads_own_plan_left", "%s left", getRemainingText(item, now))
                    or text("ads_own_plan_waiting", "waiting")),
            price = "",
            planId = not paused and item.id or nil
        }
    end
    self.planSections = {}
    if #newRows > 0 then
        self.planSections[#self.planSections + 1] = {
            title = text("ads_own_plan_section_new", "New"), rows = newRows}
    end
    if #activeRows > 0 then
        self.planSections[#self.planSections + 1] = {
            title = text("ads_own_plan_section_active", "In progress"), rows = activeRows}
    end

    local ctx = helpers().getWorkshopContext(self)
    local hoursText
    if ADS_Workshop.isAlwaysAvailable(ctx) then
        hoursText = text("ads_own_info_hours_always", "around the clock")
    else
        local openHour, closeHour = ADS_Workshop.getScheduleHours(ctx)
        hoursText = formatClock(openHour) .. "–" .. formatClock(closeHour)
    end
    local environment = g_currentMission ~= nil and g_currentMission.environment or nil
    local daysPerPeriod = environment ~= nil and tonumber(environment.daysPerPeriod) or 1
    local dayInPeriod = environment ~= nil and tonumber(environment.currentDayInPeriod) or 1
    self.manageInfo = {
        hoursText,
        string.format("%d/%d", math.min(#(record.bays or {}), O.getBayCount(record, farmId)),
            O.getBayCount(record, farmId)),
        string.format("%d/%d", O.getStaffCount(record, farmId), #O.getRoles()),
        format("ads_own_info_salary_value", "%s/month", formatMoney(O.getMonthlySalary(record))),
        format("ads_own_info_payday_value", "in %d d", math.max(daysPerPeriod - dayInPeriod + 1, 1))
    }
    -- Contractor owns its people's hours and pay; only bays and staff stay,
    -- next to the way into its staff menu.
    self.manageInfoSlots = O.isContractorStaffEnabled() and {2, 3} or {1, 2, 3, 4, 5}
    self.planSummary = {
        total = #cart > 0 and getCostText(total) or "-",
        salary = format("ads_own_info_salary_value", "%s/month",
            formatMoney(getProjectedSalary(projection))),
        ready = formatHours(getReadyHours(record, priced, now)),
        canStart = #cart > 0
    }
    self.planPriced = priced or {}
end

-- ==========================================================
--                     WORKSHOP STORAGE (C5)
-- ==========================================================
-- Sections under the equipment: one row per type with what is available in
-- total; the row expands into one line per quality (fluids, grease), per size
-- grade and quality (battery, air filter) or per vehicle model and quality
-- (parts boxes).

local STORAGE_SECTIONS = {
    {group = "fluids", key = "ads_own_section_storage_fluids", fallback = "Storage: fluids and grease"},
    {group = "consumables", key = "ads_own_section_storage_consumables", fallback = "Storage: consumables"},
    {group = "parts", key = "ads_own_section_storage_parts", fallback = "Storage: parts"}
}

local FLUID_ORDER = {
    motorOil = 1, transmissionHydraulicOil = 2, hydraulicOil = 3, coolant = 4, grease = 5, chainOil = 6
}
local TIER_ORDER = {USED = 1, LIZARD = 2, AFTERMARKET = 2, ORIGINAL = 3, OEM = 3, PREMIUM = 4}
local GRADE_ORDER = {S = 1, M = 2, L = 3}

local STORAGE_LAYOUT = {NAME_X = 60, MAX_RIGHT = 430, HEIGHT = 12, PADDING = 4, GAP = 6, MIN_WIDTH = 18}

local function getConsumablePartOrder()
    local config = ADS_Config.SPARE_PARTS_BOX or {}
    local order, names = {}, {}
    for _, list in ipairs({config.CONSUMABLE_PARTS or {}, config.GRADED_PARTS or {}}) do
        for _, entry in ipairs(list) do
            order[entry.id] = #names + 1
            names[#names + 1] = entry.id
            names[entry.id] = entry.nameKey
        end
    end
    return order, names
end

local function getStorageEntryName(entry, consumableNames)
    if entry.group == "fluids" then
        return text(ADS_PlayerWorkshop.STOCK_NAME_KEYS[entry.key] or entry.key, entry.key)
    elseif entry.group == "consumables" then
        return text(consumableNames[entry.key] or entry.key, entry.key)
    end
    local definition = ADS_Components ~= nil and ADS_Components.getComponentDefinition ~= nil
        and ADS_Components.getComponentDefinition(entry.key) or nil
    return definition ~= nil and definition.name ~= nil and text(definition.name, entry.key) or entry.key
end

local function getStorageIcon(entry)
    if entry.group == "parts" then
        local definition = ADS_Components ~= nil and ADS_Components.getComponentDefinition ~= nil
            and ADS_Components.getComponentDefinition(entry.key) or nil
        local icon = definition ~= nil and definition.icon ~= nil and definition.icon:match("^images/icons/service/(.+)$")
        return icon or "components/" .. entry.key .. ".dds"
    end
    if entry.key == "grease" then
        return "consumables/chassisLubrication.dds"
    end
    return "consumables/" .. entry.key .. ".dds"
end

local function formatNumber(value)
    value = math.floor((tonumber(value) or 0) * 10 + 0.5) / 10
    if value == math.floor(value) then
        return string.format("%d", value)
    end
    return string.format("%.1f", value)
end

local function formatStorageAmount(kind, amount)
    if kind == "fluid" then
        return formatNumber(amount) .. " " .. text("ads_ws_liters_unit", "l")
    elseif kind == "chainOil" then
        return formatNumber(amount) .. " " .. text("ads_unit_ml_short", "ml")
    elseif kind == "grease" then
        if amount >= 1000 then
            return formatNumber(amount / 1000) .. " " .. text("ads_unit_kilogram_short", "kg")
        end
        return string.format("%d", math.floor(amount + 0.5)) .. " " .. text("ads_unit_gram_short", "g")
    end
    return format("ads_own_storage_pieces", "%d pcs.", math.floor(amount + 0.5))
end

local function getDetailBadges(entry, line)
    if entry.kind == "fluid" then
        return nil, ADS_Utils.getTierBadge("consumable", line.tier)
    elseif entry.kind == "grease" then
        return nil, ADS_Utils.getTierBadge("grease", line.tier)
    elseif entry.kind == "chainOil" then
        return nil, nil
    elseif entry.kind == "pack" then
        local grade = string.upper(tostring(line.grade or ""))
        local presentation = ADS_Utils.CONSUMABLE_SIZE_BADGES ~= nil
            and ADS_Utils.CONSUMABLE_SIZE_BADGES[grade] or nil
        local sizeBadge = presentation ~= nil and {text = grade, color = presentation.color} or nil
        return sizeBadge, ADS_Utils.getTierBadge("consumable", line.tier)
    elseif entry.group == "consumables" then
        local qualities = (ADS_Config.SPARE_PARTS_BOX or {}).CONSUMABLE_PART_QUALITIES or {}
        return nil, ADS_Utils.getTierBadge("consumable", qualities[line.tier] or line.tier)
    end
    return nil, ADS_Utils.getTierBadge("component", line.tier)
end

local function sortDetails(entry)
    local details = {}
    for _, line in ipairs(entry.details) do
        details[#details + 1] = line
    end
    table.sort(details, function(a, b)
        local nameA, nameB = tostring(a.vehicleName or ""), tostring(b.vehicleName or "")
        if nameA ~= nameB then
            return nameA < nameB
        end
        local gradeA, gradeB = GRADE_ORDER[a.grade or ""] or 0, GRADE_ORDER[b.grade or ""] or 0
        if gradeA ~= gradeB then
            return gradeA < gradeB
        end
        return (TIER_ORDER[a.tier or ""] or 0) < (TIER_ORDER[b.tier or ""] or 0)
    end)
    return details
end

local function buildStorageDetailRow(entry, line)
    local sizeBadge, tierBadge = getDetailBadges(entry, line)
    local amount = formatStorageAmount(entry.kind, line.amount)
    if (line.reserved or 0) > 0 then
        amount = amount .. " · " .. format("ads_own_storage_reserved", "reserved: %d", line.reserved)
    end
    return {
        template = "storageDetailTemplate",
        name = entry.kind == "box" and tostring(line.vehicleName or "") or "",
        sizeBadge = sizeBadge,
        tierBadge = tierBadge,
        amount = amount
    }
end

--- The storage sections of the page (C5), built from ADS_OwnWorkshop.getStorage.
function W:buildStorageSections()
    local O = ADS_OwnWorkshop
    if O.getStorage == nil then
        return {}
    end
    self.expandedStorage = self.expandedStorage or {}
    local storage = O.getStorage(self.vehicle, self.managementOnly and self.workshopSitePoint or nil, getFarmId(self))
    local message = nil
    if storage.site == nil then
        message = text("ads_own_storage_no_site", "The vehicle is not in the workshop area")
    elseif #storage.list == 0 then
        message = format("ads_own_storage_empty", "Nothing within %d m of the workshop",
            math.floor(storage.radius + 0.5))
    end
    if message ~= nil then
        return {{title = text("ads_own_section_storage", "Storage"),
            rows = {{template = "storageMessageTemplate", name = message}}}}
    end

    local partOrder, consumableNames = getConsumablePartOrder()
    local sections = {}
    for _, definition in ipairs(STORAGE_SECTIONS) do
        local entries = {}
        for _, entry in ipairs(storage.list) do
            if entry.group == definition.group then
                entry.name = getStorageEntryName(entry, consumableNames)
                entries[#entries + 1] = entry
            end
        end
        table.sort(entries, function(a, b)
            local orderA, orderB
            if definition.group == "fluids" then
                orderA, orderB = FLUID_ORDER[a.key] or 99, FLUID_ORDER[b.key] or 99
            elseif definition.group == "consumables" then
                orderA, orderB = partOrder[a.key] or 99, partOrder[b.key] or 99
            else
                orderA, orderB = 0, 0
            end
            if orderA ~= orderB then
                return orderA < orderB
            end
            return a.name < b.name
        end)
        local rows = {}
        for _, entry in ipairs(entries) do
            local expanded = self.expandedStorage[entry.key] == true
            local amount = formatStorageAmount(entry.kind, entry.total)
            if entry.total <= 0 and entry.reserved > 0 then
                amount = format("ads_own_storage_reserved", "reserved: %d", entry.reserved)
            end
            rows[#rows + 1] = {
                template = "storageRowTemplate",
                storageKey = entry.key,
                icon = getStorageIcon(entry),
                name = entry.name,
                amount = amount,
                expanded = expanded
            }
            if expanded then
                for _, line in ipairs(sortDetails(entry)) do
                    rows[#rows + 1] = buildStorageDetailRow(entry, line)
                end
            end
        end
        if #rows > 0 then
            sections[#sections + 1] = {title = text(definition.key, definition.fallback), rows = rows}
        end
    end
    return sections
end

function W:getManageCellType(list, section, index)
    if list == self.planList then
        return "planRowTemplate"
    end
    local data = self.manageSections ~= nil and self.manageSections[section] or nil
    local row = data ~= nil and data.rows ~= nil and data.rows[index] or nil
    if row ~= nil then
        return row.template
    end
    if data ~= nil and data.cards ~= nil and data.cards[1] ~= nil
        and data.cards[1].levels == nil then
        return "equipmentRowTemplate"
    end
    return "manageRowTemplate"
end

-- ==========================================================
--                     WORKSHOP SETTINGS
-- ==========================================================
-- Overtime: shown, not available yet; hidden with Contractor staff, who
-- work around the clock. Parts source: with a storekeeper the
-- staff uses the storage (default) or buys new parts and materials; without
-- one the switch is locked on the storage.
-- Removed parts are kept by default; a hired storekeeper can sell them.
-- Guest service (own building of the farm only) opens the workshop to other
-- farms; it is shown but locked outside multiplayer.
-- Locked options explain their requirement in a small raised label.

function W:buildSettingsSection(record)
    local O = ADS_OwnWorkshop
    local farmId = getFarmId(self)
    local hasStorekeeper = O.getStaffLevel(record, O.ROLES.STOREKEEPER, farmId) > 0
    local partsSource = O.getPartsSource(record, farmId)
    local partsSourceState = partsSource == O.PARTS_SOURCES.STORAGE_FIRST and 2
        or partsSource == O.PARTS_SOURCES.BUY and 3 or 1
    local usedParts = O.getUsedPartsMode(record, farmId)
    local usedPartsState = usedParts == O.USED_PARTS.NONE and 1
        or usedParts == O.USED_PARTS.ABOVE_50 and 3
        or usedParts == O.USED_PARTS.ABOVE_80 and 4 or 2
    local saleText = text("ads_own_setting_parts_sell", "Sell immediately")
    local bonus = O.getPartsSaleBonus(record, farmId)
    if bonus > 0 then
        saleText = format("ads_own_setting_parts_sell_bonus", "Sell immediately (+%.0f%%)", bonus * 100)
    end
    local settings = {
        {key = "overtime", label = text("ads_own_setting_overtime", "Overtime work"),
            texts = {text("ads_own_setting_off", "Off"), text("ads_own_setting_on", "On")},
            state = 1, disabled = true, disabledReason = text("ads_own_setting_not_implemented", "not implemented yet")},
        {key = O.SETTINGS.PARTS_SOURCE, label = text("ads_own_setting_parts_source", "Parts and materials"),
            texts = {text("ads_own_setting_parts_storage", "From the storage"),
                text("ads_own_setting_parts_storage_first", "Storage first"),
                text("ads_own_setting_parts_buy", "Buy new")},
            state = partsSourceState, disabled = not hasStorekeeper,
            disabledReason = not hasStorekeeper and text("ads_own_setting_requires_storekeeper", "requires a storekeeper") or nil},
        {key = O.SETTINGS.USED_PARTS, label = text("ads_own_setting_used_parts", "Install used parts"),
            texts = {text("ads_own_setting_used_none", "No"),
                text("ads_own_setting_used_any", "Yes (any)"),
                text("ads_own_setting_used_above_50", "Above 50%"),
                text("ads_own_setting_used_above_80", "Above 80%")},
            state = usedPartsState, disabled = not hasStorekeeper,
            disabledReason = not hasStorekeeper and text("ads_own_setting_requires_storekeeper", "requires a storekeeper") or nil},
        {key = O.SETTINGS.REMOVED_PARTS, label = text("ads_own_setting_removed_parts", "Removed parts"),
            texts = {text("ads_own_setting_parts_keep", "Keep"), saleText},
            state = O.getRemovedPartsMode(record, farmId) == O.REMOVED_PARTS.SELL and 2 or 1,
            disabled = not hasStorekeeper,
            disabledReason = not hasStorekeeper and text("ads_own_setting_requires_storekeeper", "requires a storekeeper") or nil}
    }
    -- Contractor staff work around the clock: there is no overtime to switch.
    if not O.isManagementEnabled() or O.isContractorStaffEnabled() then
        table.remove(settings, 1)
    end
    local site, point = self.workshopSite, self.workshopSitePoint
    local siteKey = site ~= nil and ADS_Workshop.getSiteKey(site) or nil
    if siteKey ~= nil and site.getOwnerFarmId ~= nil and site:getOwnerFarmId() == farmId
        and ADS_Workshop.getSiteType(site, point) == AdvancedDamageSystem.WORKSHOP.OWN then
        local dynamicInfo = g_currentMission ~= nil and g_currentMission.missionDynamicInfo or nil
        local multiplayer = dynamicInfo ~= nil and dynamicInfo.isMultiplayer == true
        local enabled = ADS_Workshop.isGuestWorkshopOpen(site, point)
        settings[#settings + 1] = {key = "guestService",
            label = text("ads_own_setting_guest_service", "Allow other farms"),
            texts = {text("ads_own_setting_off", "Off"), text("ads_own_setting_on", "On")},
            state = enabled and 2 or 1,
            disabled = not multiplayer or not ADS_WorkshopState.canManageFarm(farmId),
            disabledReason = not multiplayer
                and text("ads_own_setting_multiplayer_only", "multiplayer only") or nil}
    end
    local stateText = {}
    for _, setting in ipairs(settings) do
        stateText[#stateText + 1] = tostring(setting.state) .. tostring(setting.disabled)
            .. table.concat(setting.texts or {}, "|") .. (setting.disabledReason or "")
    end
    -- The summary starts at the viewport's top; the settings block draws
    -- its own title, so this section needs no separate list header.
    -- The block height follows the number of settings (two to five).
    local template = #settings < 3 and "settingsBlockCompactTemplate"
        or #settings == 3 and "settingsBlockTemplate"
        or #settings == 4 and "settingsBlockWideTemplate"
        or "settingsBlockExtraWideTemplate"
    local rows = {{template = template,
        name = text("ads_own_section_settings", "Workshop settings"),
        amount = table.concat(stateText, ","), settings = settings}}
    table.insert(rows, 1, {template = "infoBlockTemplate"})
    return {
        title = "",
        hideHeader = true,
        rows = rows
    }
end

function W:onClickManageSetting(state, element)
    local key = element ~= nil and element.adsSettingKey or nil
    local O = ADS_OwnWorkshop
    local farmId = getFarmId(self)
    local record = O.getRecord(farmId)
    local value, current
    if key == "guestService" then
        local siteKey = ADS_Workshop.getSiteKey(self.workshopSite)
        if siteKey ~= nil then
            ADS_WorkshopState.requestAction("setGuestWorkshopAccess",
                {siteKey = siteKey, enabled = state == 2}, {farmId = farmId}, function(ok, reason)
                    if not ok then InfoDialog.show(ADS_Workshop.formatReason(reason)) end
                end)
        end
        return
    end
    if key == O.SETTINGS.PARTS_SOURCE then
        value = state == 2 and O.PARTS_SOURCES.STORAGE_FIRST
            or state == 3 and O.PARTS_SOURCES.BUY
            or O.PARTS_SOURCES.STORAGE
        current = O.getPartsSource(record, farmId)
    elseif key == O.SETTINGS.USED_PARTS then
        value = state == 1 and O.USED_PARTS.NONE
            or state == 3 and O.USED_PARTS.ABOVE_50
            or state == 4 and O.USED_PARTS.ABOVE_80
            or O.USED_PARTS.ANY
        current = O.getUsedPartsMode(record, farmId)
    elseif key == O.SETTINGS.REMOVED_PARTS then
        value = state == 2 and O.REMOVED_PARTS.SELL or O.REMOVED_PARTS.KEEP
        current = O.getRemovedPartsMode(record, farmId)
    else
        return
    end
    if value == current then
        return
    end
    -- The page picks the new state up on its next refresh (once per second);
    -- reloading the list from inside the click of its own cell is unsafe.
    O.requestSetting(self.vehicle, key, value, function(ok, reason)
        if not ok and reason ~= nil then
            InfoDialog.show(ADS_Workshop.formatReason(reason))
        end
    end, getFarmId(self))
end

function W:isManageSectionHeaderHidden(list, section)
    local data = list == self.manageList and self.manageSections ~= nil
        and self.manageSections[section] or nil
    return data ~= nil and data.hideHeader == true
end

function W:onCreateManageList(list)
    ADS_Utils.trimHeaderlessListSections(list)
end

local function populateStorageRow(self, cell, row)
    if row.template == "storageMessageTemplate" then
        cell:getAttribute("storageMessage"):setText(row.name or "")
        return
    end
    if row.template == "settingsBlockTemplate" or row.template == "settingsBlockCompactTemplate"
        or row.template == "settingsBlockWideTemplate" or row.template == "settingsBlockExtraWideTemplate" then
        cell:getAttribute("settingsTitle"):setText(row.name or "")
        for index = 1, 5 do
            local setting = (row.settings or {})[index]
            local label = cell:getAttribute("settingLabel" .. index)
            if label ~= nil then
                label:setVisible(setting ~= nil)
                if setting ~= nil then
                    label:setText(setting.label or "")
                    label:setDisabled(setting.disabled == true)
                end
            end
            local surface = cell:getAttribute("settingSurface" .. index)
            if surface ~= nil then surface:setVisible(setting ~= nil) end
            local reason = cell:getAttribute("settingReason" .. index)
            if reason ~= nil and label ~= nil then
                local visible = setting ~= nil and setting.disabled == true and setting.disabledReason ~= nil
                reason:setVisible(visible)
                local pixel = GuiUtils.getNormalizedScreenValues("1px 0px")[1]
                -- SmoothList reuses cells: restore the full label width before
                -- measuring, and leave room before the option for long locales.
                label:setSize(580 * pixel, label.size[2])
                if visible then
                    reason:setText("* " .. setting.disabledReason)
                    local right, gap = 606 * pixel, 5 * pixel
                    local reasonWidth = math.min(reason:getTextWidth(false), 320 * pixel)
                    local nameWidth = math.min(label:getTextWidth(false),
                        math.max(right - label.position[1] - reasonWidth - gap, 0))
                    label:setSize(nameWidth, label.size[2])
                    local x = label.position[1] + nameWidth + gap
                    reason:setPosition(x, reason.position[2])
                    reason:setSize(math.max(right - x, 0), reason.size[2])
                end
            end
            local option = cell:getAttribute("settingOption" .. index)
            if option ~= nil then
                option:setVisible(setting ~= nil)
                option.adsSettingKey = setting ~= nil and setting.key or nil
                if setting ~= nil then
                    option:setTexts(setting.texts or {"-"})
                    -- No second argument: true would fire onClick while the list builds.
                    option:setState(setting.state or 1)
                    option:setDisabled(setting.disabled == true)
                end
            end
        end
        return
    end
    if row.template == "storageRowTemplate" then
        local icon = cell:getAttribute("storageIcon")
        if icon ~= nil then
            icon:setImageFilename(helpers().serviceIconDirectory .. row.icon)
        end
        cell:getAttribute("storageName"):setText(row.name or "")
        cell:getAttribute("storageAmount"):setText(row.amount or "")
        local button = cell:getAttribute("storageExpand")
        if button ~= nil then
            button.adsStorageKey = row.storageKey
        end
        local expandIcon = cell:getAttribute("storageExpandIcon")
        if expandIcon ~= nil then
            expandIcon:setImageFilename(iconPath(row.expanded and "workshop_collapse.dds"
                or "workshop_expand.dds"))
        end
        return
    end
    local name = cell:getAttribute("storageDetailName")
    name:setText(row.name or "")
    cell:getAttribute("storageDetailAmount"):setText(row.amount or "")
    ADS_Utils.applyNameBadges(name, {
        {element = cell:getAttribute("sizeBadge"), textElement = cell:getAttribute("sizeBadgeText"),
            badge = row.sizeBadge},
        {element = cell:getAttribute("tierBadge"), textElement = cell:getAttribute("tierBadgeText"),
            badge = row.tierBadge}
    }, STORAGE_LAYOUT)
end

local function toggleStorage(self, key)
    if key == nil then
        return
    end
    self.expandedStorage = self.expandedStorage or {}
    self.expandedStorage[key] = not (self.expandedStorage[key] == true)
    self:refreshManagePage(true)
end

function W:onClickExpandStorageRow(button)
    toggleStorage(self, button ~= nil and button.adsStorageKey or nil)
end

function W:onClickManageRow(list, section, index)
    if list ~= self.manageList then
        return
    end
    local data = self.manageSections ~= nil and self.manageSections[section] or nil
    local row = data ~= nil and data.rows ~= nil and data.rows[index] or nil
    if row ~= nil and row.storageKey ~= nil then
        toggleStorage(self, row.storageKey)
    end
end

-- A text signature of the page, so the lists reload only on a change.
local function getManageSignature(self)
    local parts = {}
    for _, section in ipairs(self.manageSections or {}) do
        parts[#parts + 1] = section.title
        for _, row in ipairs(section.rows or {}) do
            parts[#parts + 1] = table.concat({row.template, row.name or "", row.amount or "",
                tostring(row.state), tostring(row.disabled),
                row.sizeBadge ~= nil and row.sizeBadge.text or "",
                row.tierBadge ~= nil and row.tierBadge.text or "", tostring(row.expanded)}, "|")
        end
        for _, card in ipairs(section.cards or {}) do
            for _, level in ipairs(card.levels or {}) do
                parts[#parts + 1] = table.concat({level.title, level.state, level.description,
                    level.requirement, tostring(level.equipmentReady)}, "|")
            end
            parts[#parts + 1] = table.concat({card.status or "", card.note or "",
                card.value or "", card.description or "",
                card.actionText or "", tostring(card.actionEnabled), tostring(card.pips),
                tostring(card.remove ~= nil), tostring(card.removeEnabled), tostring(card.busy)}, "|")
        end
    end
    for _, section in ipairs(self.planSections or {}) do
        parts[#parts + 1] = section.title
        for _, row in ipairs(section.rows) do
            parts[#parts + 1] = row.name .. "|" .. row.status .. "|" .. row.price
        end
    end
    parts[#parts + 1] = table.concat(self.manageInfo or {}, "|")
    parts[#parts + 1] = table.concat(self.manageInfoSlots or {}, ",")
        .. tostring(ADS_OwnWorkshop.canOpenStaffMenu())
    return table.concat(parts, ";")
end

-- ==========================================================
--                        PRESENTATION
-- ==========================================================

local INFO_ICONS = {
    "workshop_work_time.dds",
    "own_info_bays.dds",
    "own_info_staff.dds",
    "own_info_salary.dds",
    "own_info_payday.dds"
}

local INFO_LABELS = {
    {"ads_own_info_hours", "Hours"},
    {"ads_own_info_bays", "Bays"},
    {"ads_own_info_staff", "Staff"},
    {"ads_own_info_salary", "Salary"},
    {"ads_own_info_payday", "Payday"}
}

local function populateManageInfo(self, cell)
    local managementEnabled = ADS_OwnWorkshop.isManagementEnabled()
    local warningIcon = cell:getAttribute("ownManagementWarningIcon")
    warningIcon:setVisible(not managementEnabled)
    warningIcon:setImageFilename(iconPath("workshop_status_attention.dds"))
    local warningTexts = {
        {"ownManagementWarningTitle", text("ads_own_management_disabled_title",
            "Staff and equipment management is disabled")},
        {"ownManagementWarningDescription", text("ads_own_management_disabled_description",
            "All staff and equipment are available without purchases or wages.")},
        {"ownManagementWarningHint", format("ads_own_management_disabled_hint",
            "Enable it in the mod settings: %s.", text("ads_ownWorkshopManagement_label",
                "Own Workshop: Staff and Equipment"))}
    }
    for _, entry in ipairs(warningTexts) do
        local element = cell:getAttribute(entry[1])
        element:setVisible(not managementEnabled)
        element:setText(entry[2])
    end
    local external = managementEnabled and ADS_OwnWorkshop.isContractorStaffEnabled()
    -- The dark plate carries the warning or the Contractor note; the summary
    -- entries have their own tiles.
    local plate = cell:getAttribute("ownInfoPlate")
    if plate ~= nil then
        plate:setVisible(not managementEnabled or external)
        helpers().setElementBoundsPx(plate, external and 394 or 0, 0, external and 586 or 980, 52)
    end
    -- Each slot of the block shows one summary entry; Contractor mode fills
    -- the first two and uses the rest of the block for its staff menu.
    local slots = self.manageInfoSlots or {}
    for slot = 1, #INFO_ICONS do
        local index = slots[slot]
        local shown = managementEnabled and index ~= nil
        local surface = cell:getAttribute("ownInfoSurface" .. slot)
        if surface ~= nil then surface:setVisible(shown) end
        local icon = cell:getAttribute("ownInfoIcon" .. slot)
        if icon ~= nil then
            icon:setVisible(shown)
            if shown then icon:setImageFilename(summaryIconPath(INFO_ICONS[index])) end
        end
        local label = cell:getAttribute("ownInfoLabel" .. slot)
        if label ~= nil then
            label:setVisible(shown)
            if shown then label:setText(text(INFO_LABELS[index][1], INFO_LABELS[index][2])) end
        end
        local value = cell:getAttribute("ownInfoValue" .. slot)
        if value ~= nil then
            value:setVisible(shown)
            if shown then value:setText(self.manageInfo[index] or "-") end
        end
    end
    local hint = cell:getAttribute("ownContractorHint")
    if hint ~= nil then
        hint:setVisible(external)
        hint:setText(text("ads_own_contractor_staff_hint",
            "Staff are hired, trained and assigned to the workshop in The Contractor menu."))
    end
    local button = cell:getAttribute("ownContractorButton")
    if button ~= nil then
        button:setVisible(external)
        button:setText(text("ads_own_contractor_staff_open", "Contractor staff"))
        button:setDisabled(not ADS_OwnWorkshop.canOpenStaffMenu())
    end
end

function W:refreshManagePage(force)
    if self.manageList == nil or ADS_OwnWorkshop == nil then
        return
    end
    self:buildManageData()
    if self.planContainer ~= nil then
        self.planContainer:setVisible(self.activePage == "manage" and ADS_OwnWorkshop.isManagementEnabled())
    end
    local signature = getManageSignature(self)
    if not force and signature == self.manageSignature then
        return
    end
    self.manageSignature = signature

    -- The rows register their spinner slots again while the list reloads;
    -- slots of rows that are gone (the plan finished, an item was removed)
    -- must not stay behind, or draw() keeps turning spinners at their old
    -- places.
    self.planSpinnerSlots = {}
    for _, list in ipairs({self.manageList, self.planList}) do
        list:setDataSource(self)
        list:setDelegate(self)
        list:reloadData(true)
    end
    local empty = #(self.planSections or {}) == 0
    self.planEmptyIcon:setVisible(empty)
    self.planEmptyText:setVisible(empty)

    local summary = self.planSummary or {}
    self.planTotalText:setText(summary.total or "-")
    self.planSalaryText:setText(summary.salary or "-")
    self.planReadyText:setText(summary.ready or "-")
    local startText = utf8ToUpper(text("ads_own_plan_start", "Start plan"))
    self.startPlanButton:setText(startText)
    self.startPlanButton:setDisabled(summary.canStart ~= true)
    self.clearPlanButton:setDisabled(#(self.planCart or {}) == 0)
    helpers().alignIconToCenteredText(self.startPlanIcon, self.startPlanButton,
        340, 18, 6, 9, startText, 13, 0)
end

function W:getManageSectionCount(list)
    if list == self.planList then
        return #(self.planSections or {})
    end
    return #(self.manageSections or {})
end

function W:getManageSectionTitle(list, section)
    local sections = list == self.planList and self.planSections or self.manageSections
    local data = sections ~= nil and sections[section] or nil
    if data ~= nil and data.hideHeader == true then
        return nil
    end
    return data ~= nil and data.title or nil
end

function W:getManageItemCount(list, section)
    if list == self.planList then
        local data = self.planSections ~= nil and self.planSections[section] or nil
        return data ~= nil and #data.rows or 0
    end
    local data = self.manageSections ~= nil and self.manageSections[section] or nil
    if data ~= nil and data.rows ~= nil then
        return #data.rows
    end
    return data ~= nil and math.ceil(#data.cards / CARDS_PER_ROW) or 0
end

local function setVisible(element, visible)
    if element ~= nil then
        element:setVisible(visible)
    end
end

local function setCardTextColor(element, r, g, b)
    element:setTextColor(r, g, b, 1)
    element:setTextFocusedColor(r, g, b, 1)
    element:setTextHighlightedColor(r, g, b, 1)
    element:setTextSelectedColor(r, g, b, 1)
end

local function layoutCard(cell, slot, card)
    local prefix = "card" .. slot
    local bounds = helpers().setElementBoundsPx
    -- Staff keeps three aligned levels; equipment needs only its description.
    local height = card.levels ~= nil and CARD_HEIGHT or EQUIPMENT_CARD_HEIGHT
    bounds(cell:getAttribute(prefix), (slot - 1) * 331, 2, 318, height)
    bounds(cell:getAttribute(prefix .. "Border"), 0, 0, 318, height)
    bounds(cell:getAttribute(prefix .. "Surface"), 2, 2, 314, height - 4)
    bounds(cell:getAttribute(prefix .. "InstalledFrame"), 0, 0, 318, height)
    bounds(cell:getAttribute(prefix .. "InstalledSurface"), 2, 2, 314, height - 4)
    bounds(cell:getAttribute(prefix .. "Banner"), 2, height - 24, 314, 22)
    bounds(cell:getAttribute(prefix .. "StatusIcon"), 10, height - 20, 14, 14)
    bounds(cell:getAttribute(prefix .. "StatusLockedIcon"), 10, height - 20, 14, 14)
    bounds(cell:getAttribute(prefix .. "Status"), 28, height - 22, 214, 18)
    bounds(cell:getAttribute(prefix .. "Value"), 246, height - 22, 62, 18)
    bounds(cell:getAttribute(prefix .. "Icon"), 10, height - 74, 40, 40)
    bounds(cell:getAttribute(prefix .. "Title"), 54, height - 54, 254, 24)
    bounds(cell:getAttribute(prefix .. "Note"), 54, height - 72, 254, 18)
    -- Reserve the smaller action slot only while the remove button is visible.
    bounds(cell:getAttribute(prefix .. "Action"), 10, 9, card.remove ~= nil and 260 or 298, 27)
    bounds(cell:getAttribute(prefix .. "Remove"), 276, 9, 28, 27)
    bounds(cell:getAttribute(prefix .. "RemoveIcon"), 5, 4.5, 18, 18)
    if card.levels ~= nil then
        local top = height - 80
        for index, level in ipairs(card.levels) do
            local levelPrefix = prefix .. "Level" .. index
            top = top - LEVEL_HEIGHT
            bounds(cell:getAttribute(levelPrefix), 10, top, 298, LEVEL_HEIGHT)
            bounds(cell:getAttribute(levelPrefix .. "Surface"), 0, 2, 298, LEVEL_HEIGHT - 4)
            bounds(cell:getAttribute(levelPrefix .. "Icon"), 8, LEVEL_HEIGHT - 22, 14, 14)
            bounds(cell:getAttribute(levelPrefix .. "LockedIcon"), 8, LEVEL_HEIGHT - 22, 14, 14)
            bounds(cell:getAttribute(levelPrefix .. "Title"), 28, LEVEL_HEIGHT - 24, 68, 18)
            bounds(cell:getAttribute(levelPrefix .. "State"), 98, LEVEL_HEIGHT - 24, 192, 18)
            bounds(cell:getAttribute(levelPrefix .. "Description"), 10, 5,
                280, LEVEL_HEIGHT - 30)
        end
    else
        bounds(cell:getAttribute(prefix .. "Description"), 10, 48, 298, height - 134)
    end
end

local function populateCard(cell, slot, card)
    local prefix = "card" .. slot
    setVisible(cell:getAttribute(prefix), card ~= nil)
    if card == nil then
        return
    end
    local installedFrame = cell:getAttribute(prefix .. "InstalledFrame")
    -- List cells are reused, so retain the profile color before tinting a busy worker.
    installedFrame.adsManageDefaultColor = installedFrame.adsManageDefaultColor or {unpack(installedFrame.color)}
    local installedColor = card.busy and BUSY_ICON_COLOR or installedFrame.adsManageDefaultColor
    installedFrame.color = {unpack(installedColor)}
    installedFrame.colorFocused = installedFrame.color
    installedFrame.colorHighlighted = installedFrame.color
    installedFrame.colorSelected = installedFrame.color
    installedFrame.colorDisabled = installedFrame.color
    local icon = cell:getAttribute(prefix .. "Icon")
    icon:setImageFilename(iconPath(card.icon))
    local iconColor = card.active and installedColor
        or {0.64, 0.64, 0.64, 1}
    icon:setImageColor(nil, unpack(iconColor))
    for _, state in ipairs({GuiOverlay.STATE_FOCUSED, GuiOverlay.STATE_HIGHLIGHTED,
        GuiOverlay.STATE_SELECTED, GuiOverlay.STATE_DISABLED}) do
        icon:setImageColor(state, unpack(iconColor))
    end
    cell:getAttribute(prefix .. "Title"):setText(card.title or "")
    cell:getAttribute(prefix .. "Status"):setText(card.status or "")
    cell:getAttribute(prefix .. "Description"):setText(card.description or "")
    cell:getAttribute(prefix .. "Note"):setText(card.note or "")
    cell:getAttribute(prefix .. "Value"):setText(card.value or "")
    setVisible(cell:getAttribute(prefix .. "InstalledFrame"), card.active == true)
    setVisible(cell:getAttribute(prefix .. "InstalledSurface"), card.active == true)
    setVisible(cell:getAttribute(prefix .. "StatusIcon"), card.active == true)
    setVisible(cell:getAttribute(prefix .. "StatusLockedIcon"), card.active ~= true)
    local banner = cell:getAttribute(prefix .. "Banner")
    -- RoundCornerElement reads color tables; it has no setColor method.
    local frame = cell:getAttribute(prefix .. (card.active and "InstalledFrame" or "Border"))
    banner.color = {unpack(card.busy and BUSY_BANNER_COLOR or frame.color)}
    banner.colorFocused = banner.color
    banner.colorHighlighted = banner.color
    banner.colorSelected = banner.color
    banner.colorDisabled = banner.color
    setCardTextColor(cell:getAttribute(prefix .. "Status"), 1, 1, 1)
    setCardTextColor(cell:getAttribute(prefix .. "Value"), 1, 1, 1)
    for index = 1, LEVEL_COUNT do
        local level = card.levels ~= nil and card.levels[index] or nil
        local levelPrefix = prefix .. "Level" .. index
        setVisible(cell:getAttribute(levelPrefix), level ~= nil)
        if level ~= nil then
            cell:getAttribute(levelPrefix .. "Title"):setText(level.title)
            cell:getAttribute(levelPrefix .. "State"):setText(level.state)
            local description = cell:getAttribute(levelPrefix .. "Description")
            description:setText(level.description)
            local color = level.reached and 1 or 0.64
            setCardTextColor(description, color, color, color)
            setVisible(cell:getAttribute(levelPrefix .. "Icon"), level.reached)
            setVisible(cell:getAttribute(levelPrefix .. "LockedIcon"), not level.reached)
            local title = cell:getAttribute(levelPrefix .. "Title")
            setCardTextColor(title, level.current and 0.65 or 1, level.current and 0.80 or 1,
                level.current and 0.16 or 1)
            local state = cell:getAttribute(levelPrefix .. "State")
            if level.requirement ~= "" then
                setCardTextColor(state, level.equipmentReady and 0.65 or 1,
                    level.equipmentReady and 0.72 or 0.65, level.equipmentReady and 0.60 or 0.15)
            else
                setCardTextColor(state, level.current and 0.65 or 0.64,
                    level.current and 0.80 or 0.70, level.current and 0.16 or 0.60)
            end
        end
    end
    setVisible(cell:getAttribute(prefix .. "Description"), card.levels == nil)
    layoutCard(cell, slot, card)
    local action = cell:getAttribute(prefix .. "Action")
    action:setText(card.actionText or "")
    action:setDisabled(card.actionEnabled ~= true)
    action.adsManageItem = card.action
    local remove = cell:getAttribute(prefix .. "Remove")
    remove:setVisible(card.remove ~= nil)
    remove:setDisabled(card.removeEnabled ~= true)
    remove.adsManageItem = card.remove
    remove.adsManageFires = card.removeFires
    remove.adsManageBlocked = card.removeBlocked
    local removeIcon = cell:getAttribute(prefix .. "RemoveIcon")
    removeIcon:setImageFilename(summaryIconPath(card.removeIcon or "own_plan_fire.dds"))
end

function W:populateManageCell(list, section, index, cell)
    if list == self.planList then
        local data = self.planSections ~= nil and self.planSections[section] or nil
        local row = data ~= nil and data.rows[index] or nil
        if row == nil then
            setVisible(cell:getAttribute("planSpinner"), false)
            return
        end
        cell:getAttribute("planIcon"):setImageFilename(summaryIconPath(row.icon))
        cell:getAttribute("planName"):setText(row.name)
        cell:getAttribute("planStatus"):setText(row.status)
        cell:getAttribute("planPrice"):setText(row.price)
        -- The spinner slot marks where draw() renders the spinner.
        local spinner = cell:getAttribute("planSpinner")
        if spinner ~= nil then
            spinner:setVisible(row.running == true)
            self.planSpinnerSlots = self.planSpinnerSlots or {}
            self.planSpinnerSlots[spinner] = true
        end
        local remove = cell:getAttribute("planRemove")
        local removable = row.cartIndex ~= nil or row.planId ~= nil
        remove:setVisible(removable)
        remove.adsPlanRow = row
        local removeIcon = cell:getAttribute("planRemoveIcon")
        if removeIcon ~= nil then
            removeIcon:setImageFilename(iconPath("workshop_cart.dds"))
        end
        return
    end
    local data = self.manageSections ~= nil and self.manageSections[section] or nil
    if data ~= nil and data.rows ~= nil then
        local row = data.rows[index]
        if row ~= nil then
            if row.template == "infoBlockTemplate" then
                populateManageInfo(self, cell)
            else
                populateStorageRow(self, cell, row)
            end
        end
        return
    end
    for slot = 1, CARDS_PER_ROW do
        local card = data ~= nil and data.cards[(index - 1) * CARDS_PER_ROW + slot] or nil
        populateCard(cell, slot, card)
    end
end

-- ==========================================================
--                          ACTIONS
-- ==========================================================

local function addToCart(self, item)
    if item == nil then
        return
    end
    local record = ADS_OwnWorkshop.getRecord(getFarmId(self))
    if not canAdd(record, self.planCart or {}, item) then
        return
    end
    self.planCart[#self.planCart + 1] = {kind = item.kind, target = item.target}
    self:refreshManagePage(true)
end

--- The summary button: the Contractor staff overview, without a profession.
function W:onClickManageContractorStaff(button)
    if button ~= nil and button.getIsDisabled ~= nil and button:getIsDisabled() then
        return
    end
    if not ADS_OwnWorkshop.canOpenStaffMenu() then
        return
    end
    local farmId = getFarmId(self)
    self:close()
    local ok, reason = ADS_OwnWorkshop.openStaffMenu(farmId, nil)
    if not ok then InfoDialog.show(ADS_Workshop.formatReason(reason)) end
end

function W:onClickManageCardAction(button)
    if button ~= nil and (button.getIsDisabled == nil or not button:getIsDisabled()) then
        local item = button.adsManageItem
        if item ~= nil and item.kind == "staffMenu" then
            local farmId = getFarmId(self)
            if not ADS_OwnWorkshop.canOpenStaffMenu() then return end
            self:close()
            local ok, reason = ADS_OwnWorkshop.openStaffMenu(farmId, item.target)
            if not ok then InfoDialog.show(ADS_Workshop.formatReason(reason)) end
        else
            addToCart(self, item)
        end
    end
end

function W:onClickManageCardRemove(button)
    if button == nil or (button.getIsDisabled ~= nil and button:getIsDisabled()) then
        return
    end
    local item = button.adsManageItem
    local fires = button.adsManageFires
    local blocked = button.adsManageBlocked
    if blocked ~= nil then
        InfoDialog.show(ADS_Workshop.formatReason(blocked.reason, blocked.args))
        return
    end
    if fires == nil then
        addToCart(self, item)
        return
    end
    -- The employee who needs this equipment is fired (with the severance
    -- pay) in the same plan, after a confirmation.
    YesNoDialog.show(function(target, yes)
        if yes then
            addToCart(target, {kind = ADS_OwnWorkshop.PLAN_KINDS.FIRE, target = fires})
            addToCart(target, item)
        end
    end, self, format("ads_own_sell_fires_question", "Selling it means firing the %s. Continue?",
        getRoleName(fires)), text("ads_own_sell_fires_title", "Sell equipment"))
end

local function showResult(self, ok, reason, blocker)
    if not ok and reason ~= nil then
        local message = ADS_Workshop.formatReason(reason)
        if blocker ~= nil then
            if blocker.kind == ADS_OwnWorkshop.PLAN_KINDS.FIRE then
                message = ADS_Workshop.formatReason("ownPlanNeedsFire", {getRoleName(blocker.target)})
            else
                message = message .. "\n" .. getPlanItemName(blocker)
            end
            if not ADS_OwnWorkshop.isInternalStaffEnabled() then
                message = message .. "\n" .. ADS_Workshop.formatReason("ownStaffManagedByContractor")
            end
        end
        InfoDialog.show(message)
    end
    self:refreshManagePage(true)
end

function W:onClickRemovePlanItem(button)
    local row = button ~= nil and button.adsPlanRow or nil
    if row == nil then
        return
    end
    if row.cartIndex ~= nil then
        table.remove(self.planCart, row.cartIndex)
        self:refreshManagePage(true)
    elseif row.planId ~= nil then
        local farmId, planId = getFarmId(self), row.planId
        local allowed, reason, blocker = ADS_OwnWorkshop.canCancelPlanItem(
            ADS_OwnWorkshop.getRecord(farmId), planId)
        if not allowed then
            showResult(self, false, reason, blocker)
            return
        end
        ADS_OwnWorkshop.requestCancelPlanItem(self.vehicle, planId, function(ok, reason)
            -- Another manager may have added a hire since the click.
            if reason == "ownPlanDependency" then
                local _, _, current = ADS_OwnWorkshop.canCancelPlanItem(
                    ADS_OwnWorkshop.getRecord(farmId), planId)
                showResult(self, ok, reason, current)
            else
                showResult(self, ok, reason)
            end
        end, farmId)
    end
end

function W:onClickClearPlan()
    self.planCart = {}
    self:refreshManagePage(true)
end

function W:onClickStartPlan()
    self:buildManageData()
    if #(self.planCart or {}) == 0 then
        return
    end
    -- A refresh replaces planPriced while this dialog is open. Keep the
    -- exact quote the player sees, even if another manager starts training.
    local items = self.planPriced
    local procedures = {}
    for _, item in ipairs(items) do
        local immediate = item.kind == ADS_OwnWorkshop.PLAN_KINDS.FIRE
            or item.kind == ADS_OwnWorkshop.PLAN_KINDS.SELL
        procedures[#procedures + 1] = {
            name = getPlanItemName(item),
            icon = summaryIconPath("own_plan_" .. item.kind .. ".dds"),
            duration = immediate and text("ads_own_plan_immediate", "at once")
                or formatHours(ADS_OwnWorkshop.getItemHours(item)),
            price = getCostText(item.cost)
        }
    end
    local summary = self.planSummary or {}
    ADS_WorkOrderConfirmationDialog.show({
        vehicle = self.vehicle,
        title = text("ads_own_plan_confirm_title", "Start the upgrade plan"),
        question = text("ads_own_plan_confirm_question",
            "The cost is paid at once, the upgrades take their time."),
        confirmText = text("ads_own_plan_start", "Start plan"),
        procedures = procedures,
        showResetServiceInterval = false,
        options = {},
        summary = {total = summary.total, duration = summary.ready, finish = summary.salary},
        summaryLabels = {
            total = text("ads_own_plan_total", "To pay"),
            duration = text("ads_own_plan_ready", "Ready in"),
            finish = text("ads_own_plan_salary", "Salary")
        },
        summaryIcons = {finish = "own_info_salary.dds"},
        callback = function()
            ADS_OwnWorkshop.requestPlan(self.vehicle, items, function(ok, reason)
                if ok then
                    self.planCart = {}
                end
                showResult(self, ok, reason)
            end, getFarmId(self))
        end
    })
end

-- The spinner of a running plan row is drawn the way the HUD activity panel
-- draws it (the overlay of the workshop status spinner profile, turned every
-- frame), over the slots of the visible running rows. A cloned animation
-- element in a list row would not turn around its own center.

-- Whether a spinner slot still sits in a row shown by the plan list: the
-- list keeps the cells it takes out of view for reuse, and those must not
-- get a spinner.
local function isSlotInList(slot, list)
    if not slot:getIsVisible() or slot.absPosition == nil then
        return false
    end
    local element = slot.parent
    while element ~= nil do
        if element == list then
            return true
        end
        element = element.parent
    end
    return false
end

function W:draw()
    W:superClass().draw(self)
    if self.activePage ~= "manage" or self.planSpinnerSlots == nil
        or ADS_Main == nil or ADS_Main.hud == nil
        or ADS_Main.hud.drawActivitySpinner == nil or self.planList == nil
        or #(self.planSections or {}) == 0 then
        return
    end
    local list = self.planList
    local listBottom = list.absPosition[2]
    local listTop = listBottom + list.absSize[2]
    for slot in pairs(self.planSpinnerSlots) do
        if isSlotInList(slot, list)
            and slot.absPosition[2] >= listBottom
            and slot.absPosition[2] + slot.absSize[2] <= listTop then
            ADS_Main.hud:drawActivitySpinner(slot.absPosition[1], slot.absPosition[2],
                slot.absSize[1], slot.absSize[2])
        end
    end
end

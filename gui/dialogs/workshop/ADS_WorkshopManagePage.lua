-- ==========================================================
--             WORKSHOP WINDOW: OWN WORKSHOP MANAGEMENT
-- ==========================================================
--
-- The management page of ADS_WorkshopDialog for a workshop type with the
-- "workshopUpgrades" feature (ADS_OwnWorkshop). It shows the summary of the
-- own workshop, one card per profession and per piece of equipment, and
-- replaces the work order on the right with the upgrade plan: the card
-- actions collect hires, trainings, dismissals, purchases and sales in a
-- plan cart, and "Start plan" sends the cart to the server after a
-- confirmation. The running and waiting items of the farm plan are listed
-- under the cart.

local W = ADS_WorkshopDialog

local CARDS_PER_ROW = 3
local PIP_COUNT = 3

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

local function formatMoney(amount)
    return g_i18n:formatMoney(tonumber(amount) or 0, 0, true, false)
end

local function formatHours(hours)
    hours = math.max(tonumber(hours) or 0, 0)
    if hours <= 0 then
        return "-"
    end
    return ADS_Utils.formatDuration(hours)
end

local function formatClock(hour)
    local minutes = math.floor(((tonumber(hour) or 0) % 24) * 60 + 0.5)
    return string.format("%02d:%02d", math.floor(minutes / 60) % 24, minutes % 60)
end

local function getFarmId(self)
    return self.vehicle ~= nil and self.vehicle.getOwnerFarmId ~= nil
        and self.vehicle:getOwnerFarmId() or nil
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

-- Compact remaining time for the big status line of a card: days or hours.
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

local function buildRoleCard(record, cart, projection, role, now)
    local O = ADS_OwnWorkshop
    local level = O.getStaffLevel(record, role)
    local projected = projection ~= nil and projection.staff[role] or level
    local card = {
        target = role,
        icon = "own_staff_" .. role .. ".dds",
        title = getRoleName(role),
        pips = level,
        removeIcon = "own_plan_fire.dds"
    }
    local running = findPlanItem(record, role, O.PLAN_STATUS.RUNNING)
    local waiting = findPlanItem(record, role, O.PLAN_STATUS.WAITING)
    -- Keep progress and salary below the position name in the card header.
    if running ~= nil and running.kind == O.PLAN_KINDS.HIRE then
        card.status = format("ads_own_card_hiring", "hiring: %s", getShortRemainingText(running, now))
    elseif running ~= nil then
        card.status = format("ads_own_card_training", "training: %s",
            getShortRemainingText(running, now))
    elseif waiting ~= nil and level > 0 then
        card.status = format("ads_own_card_level", "level %d", level)
    elseif level <= 0 then
        card.status = text("ads_own_status_not_hired", "not hired")
    else
        card.status = format("ads_own_card_level", "level %d", level)
    end
    if level > 0 then
        card.note = format("ads_own_info_salary_value", "%s/month", formatMoney(O.getSalary(role, level)))
    end
    card.levelDescriptions = {}
    for staffLevel = 1, O.MAX_LEVEL do
        card.levelDescriptions[staffLevel] = format("ads_own_level_prefix", "Level %d: %s", staffLevel,
            text("ads_own_staff_" .. role .. "_level" .. staffLevel, ""))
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
    card.value = formatMoney(O.getEquipmentPrice(equipmentId))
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
        local hours = item.status == O.PLAN_STATUS.RUNNING
            and math.max((tonumber(item.untilHours) or now) - now, 0)
            or O.getItemHours(item)
        byTarget[item.target] = (byTarget[item.target] or 0) + hours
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
    local record = O.getRecord(getFarmId(self))
    self.planCart = sanitizeCart(record, self.planCart or {})
    local cart = self.planCart
    local _, _, _, priced, total, projection = O.priceItems(record, cart, true)
    local now = ADS_Workshop.getAbsoluteHours()

    local staffCards = {}
    for _, role in ipairs(O.getRoles()) do
        staffCards[#staffCards + 1] = buildRoleCard(record, cart, projection, role, now)
    end
    local equipmentCards = {}
    for _, equipmentId in ipairs(O.getEquipmentIds()) do
        equipmentCards[#equipmentCards + 1] = buildEquipmentCard(record, cart, equipmentId, now)
    end
    self.manageSections = {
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
        local running = item.status == O.PLAN_STATUS.RUNNING
        activeRows[#activeRows + 1] = {
            running = running,
            icon = "own_plan_" .. item.kind .. ".dds",
            name = getPlanItemName(item),
            status = running
                and format("ads_own_plan_left", "%s left", getRemainingText(item, now))
                or text("ads_own_plan_waiting", "waiting"),
            price = "",
            planId = not running and item.id or nil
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
        string.format("%d/%d", math.min(#(record.bays or {}), O.getBayCount(record)),
            O.getBayCount(record)),
        string.format("%d/%d", O.getStaffCount(record), #O.getRoles()),
        format("ads_own_info_salary_value", "%s/month", formatMoney(O.getMonthlySalary(record))),
        format("ads_own_info_payday_value", "in %d d", math.max(daysPerPeriod - dayInPeriod + 1, 1))
    }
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

local FLUID_NAME_KEYS = {
    motorOil = "ads_ws_consumable_motor_oil",
    transmissionHydraulicOil = "ads_ws_consumable_transmission_hydraulic_oil",
    coolant = "ads_ws_consumable_coolant",
    grease = "ads_own_storage_grease"
}
local FLUID_ORDER = {motorOil = 1, transmissionHydraulicOil = 2, coolant = 3, grease = 4}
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
        return text(FLUID_NAME_KEYS[entry.key] or entry.key, entry.key)
    elseif entry.group == "consumables" then
        return text(consumableNames[entry.key] or entry.key, entry.key)
    end
    local definition = ADS_Components ~= nil and ADS_Components.getComponentDefinition ~= nil
        and ADS_Components.getComponentDefinition(entry.key) or nil
    return definition ~= nil and definition.name ~= nil and text(definition.name, entry.key) or entry.key
end

local function getStorageIcon(entry)
    if entry.group == "parts" then
        return "components/" .. entry.key .. ".dds"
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
    local storage = O.getStorage(self.vehicle)
    local message = nil
    if storage.site == nil then
        message = text("ads_own_storage_no_site", "The vehicle is not in the workshop area")
    elseif #storage.list == 0 then
        message = format("ads_own_storage_empty", "Nothing within %d m of the workshop",
            math.floor(storage.radius + 0.5))
    end
    if message ~= nil then
        return {{title = text("ads_own_section_storage", "Storage"),
            rows = {{template = "storageDetailTemplate", name = message, amount = ""}}}}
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
    return "manageRowTemplate"
end

local function populateStorageRow(self, cell, row)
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
                row.sizeBadge ~= nil and row.sizeBadge.text or "",
                row.tierBadge ~= nil and row.tierBadge.text or "", tostring(row.expanded)}, "|")
        end
        for _, card in ipairs(section.cards or {}) do
            parts[#parts + 1] = table.concat({card.status or "", card.note or "",
                card.value or "", card.description or "",
                table.concat(card.levelDescriptions or {}, "|"),
                card.actionText or "", tostring(card.actionEnabled), tostring(card.pips),
                tostring(card.remove ~= nil), tostring(card.removeEnabled)}, "|")
        end
    end
    for _, section in ipairs(self.planSections or {}) do
        parts[#parts + 1] = section.title
        for _, row in ipairs(section.rows) do
            parts[#parts + 1] = row.name .. "|" .. row.status .. "|" .. row.price
        end
    end
    parts[#parts + 1] = table.concat(self.manageInfo or {}, "|")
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

function W:refreshManagePage(force)
    if self.manageList == nil or ADS_OwnWorkshop == nil then
        return
    end
    self:buildManageData()
    local signature = getManageSignature(self)
    if not force and signature == self.manageSignature then
        return
    end
    self.manageSignature = signature

    for index = 1, #INFO_ICONS do
        local icon = self["ownInfoIcon" .. index]
        if icon ~= nil then
            icon:setImageFilename(iconPath(INFO_ICONS[index]))
        end
        local label = self["ownInfoLabel" .. index]
        if label ~= nil then
            label:setText(text(INFO_LABELS[index][1], INFO_LABELS[index][2]))
        end
        local value = self["ownInfoValue" .. index]
        if value ~= nil then
            value:setText(self.manageInfo[index] or "-")
        end
    end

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

local function populateCard(cell, slot, card)
    local prefix = "card" .. slot
    setVisible(cell:getAttribute(prefix), card ~= nil)
    if card == nil then
        return
    end
    cell:getAttribute(prefix .. "Icon"):setImageFilename(iconPath(card.icon))
    cell:getAttribute(prefix .. "Title"):setText(card.status or "")
    cell:getAttribute(prefix .. "Status"):setText(card.title or "")
    cell:getAttribute(prefix .. "Description"):setText(card.description or "")
    cell:getAttribute(prefix .. "Note"):setText(card.note or "")
    for level = 1, PIP_COUNT do
        local description = cell:getAttribute(prefix .. "Level" .. level)
        local levelText = card.levelDescriptions ~= nil and card.levelDescriptions[level] or nil
        description:setVisible(levelText ~= nil)
        description:setText(levelText or "")
        local color = level <= (card.pips or 0) and 1 or 0.40
        description:setTextColor(color, color, color, 1)
        description:setTextFocusedColor(color, color, color, 1)
        description:setTextHighlightedColor(color, color, color, 1)
        description:setTextSelectedColor(color, color, color, 1)
    end
    setVisible(cell:getAttribute(prefix .. "Description"), card.levelDescriptions == nil)
    -- The equipment price shares the secondary header with the staff salary.
    local value = cell:getAttribute(prefix .. "Value")
    value:setText(card.pips == nil and card.value or "")
    for pip = 1, PIP_COUNT do
        local element = cell:getAttribute(prefix .. "Pip" .. pip)
        if element ~= nil then
            element:setVisible(card.pips ~= nil)
            if card.pips ~= nil then
                element:setImageFilename(iconPath(pip <= card.pips
                    and "own_level_on.dds" or "own_level_off.dds"))
            end
        end
    end
    local action = cell:getAttribute(prefix .. "Action")
    action:setText(utf8ToUpper(card.actionText or ""))
    action:setDisabled(card.actionEnabled ~= true)
    action.adsManageItem = card.action
    local remove = cell:getAttribute(prefix .. "Remove")
    remove:setVisible(card.remove ~= nil)
    remove:setDisabled(card.removeEnabled ~= true)
    remove.adsManageItem = card.remove
    local removeIcon = cell:getAttribute(prefix .. "RemoveIcon")
    if removeIcon ~= nil and card.removeIcon ~= nil then
        removeIcon:setImageFilename(iconPath(card.removeIcon))
    end
end

function W:populateManageCell(list, section, index, cell)
    if list == self.planList then
        local data = self.planSections ~= nil and self.planSections[section] or nil
        local row = data ~= nil and data.rows[index] or nil
        if row == nil then
            setVisible(cell:getAttribute("planSpinner"), false)
            return
        end
        cell:getAttribute("planIcon"):setImageFilename(iconPath(row.icon))
        cell:getAttribute("planName"):setText(row.name)
        cell:getAttribute("planStatus"):setText(row.status)
        cell:getAttribute("planPrice"):setText(row.price)
        -- A running item takes the row up to the edge, with a spinner where
        -- the remove button of the other rows sits.
        helpers().setElementBoundsPx(cell:getAttribute("planRowSurface"), 0, 0,
            row.running and 320 or 270, 40)
        -- The spinner slot marks where draw() renders the spinner.
        local spinner = cell:getAttribute("planSpinner")
        if spinner ~= nil then
            spinner:setVisible(row.running == true)
            self.planSpinnerSlots = self.planSpinnerSlots or {}
            self.planSpinnerSlots[spinner] = true
        end
        local remove = cell:getAttribute("planRemove")
        local removable = row.cartIndex ~= nil or row.planId ~= nil
        remove:setVisible(removable and not row.running)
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
            populateStorageRow(self, cell, row)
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

function W:onClickManageCardAction(button)
    if button ~= nil and (button.getIsDisabled == nil or not button:getIsDisabled()) then
        addToCart(self, button.adsManageItem)
    end
end

function W:onClickManageCardRemove(button)
    if button ~= nil and (button.getIsDisabled == nil or not button:getIsDisabled()) then
        addToCart(self, button.adsManageItem)
    end
end

local function showResult(self, ok, reason)
    if not ok and reason ~= nil then
        InfoDialog.show(ADS_Workshop.formatReason(reason))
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
        ADS_OwnWorkshop.requestCancelPlanItem(self.vehicle, row.planId, function(ok, reason)
            showResult(self, ok, reason)
        end)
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
    local procedures = {}
    for _, item in ipairs(self.planPriced or {}) do
        local immediate = item.kind == ADS_OwnWorkshop.PLAN_KINDS.FIRE
            or item.kind == ADS_OwnWorkshop.PLAN_KINDS.SELL
        procedures[#procedures + 1] = {
            name = getPlanItemName(item),
            icon = iconPath("own_plan_" .. item.kind .. ".dds"),
            duration = immediate and text("ads_own_plan_immediate", "at once")
                or formatHours(ADS_OwnWorkshop.getItemHours(item)),
            price = getCostText(item.cost)
        }
    end
    local items = {}
    for _, item in ipairs(self.planCart) do
        items[#items + 1] = {kind = item.kind, target = item.target}
    end
    local summary = self.planSummary or {}
    ADS_WorkOrderConfirmationDialog.show({
        vehicle = self.vehicle,
        title = text("ads_own_plan_confirm_title", "Start the upgrade plan"),
        question = text("ads_own_plan_confirm_question",
            "The cost is paid at once, the upgrades take their time."),
        headerIcon = "own_plan.dds",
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
            end)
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

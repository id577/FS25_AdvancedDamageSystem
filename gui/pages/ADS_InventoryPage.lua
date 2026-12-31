-- ==========================================================
--                     INVENTORY PAGE
-- ==========================================================
-- Controller for the Inventory sub-category in ADS_InGameMenuFrame. It looks like
-- the vehicle page: one full-width table below the cards of the categories and a
-- lower zone (invZone, which the player can hide) with the card of the selected item on the left (facts,
-- purpose, map, actions; a group shows its stock), the value of every category
-- and the stock of fluids on the right. Tools open to show what they hold, consumables are grouped by kind, parts by machine,
-- identical parts share a row. The footer shows grid power, consumption and
-- charges only when the farm has something to report this month.
-- Confirm the server's current offer. Changed contents or terms require a
-- fresh decision, even if the rounded price has stayed the same.

ADS_InventoryPage = ADS_InventoryPage or {}

local M = ADS_InventoryPage
local saleRequestId = 0
local saleRequest

M.ROW_EXPAND_ICON = "images/icons/workshop/workshop_expand.dds"
M.ROW_COLLAPSE_ICON = "images/icons/workshop/workshop_collapse.dds"

local LIST_SPECS = {
    {
        key = "tools",
        itemTemplate = "invToolsTemplate",
        nestedTemplate = "invToolsNestedTemplate",
        sectionField = "invToolsSection",
        listField = "invToolsList",
        headerField = "invToolsHeader",
        sliderField = "invToolsSliderBox",
        navSelectionField = "invNavToolsSelection",
        navIconField = "invNavToolsIcon",
        navNoteField = "invNavToolsNote",
        navCountField = "invNavToolsCount",
        navIcon = "images/icons/workshop/summary/workshop_visit_repair.dds",
        emptyKey = "ads_ingame_menu_inv_empty_tools"
    },
    {
        key = "consumables",
        groupTemplate = "invConsumablesGroupTemplate",
        itemTemplate = "invConsumablesItemTemplate",
        sectionField = "invConsumablesSection",
        listField = "invConsumablesList",
        headerField = "invConsumablesHeader",
        sliderField = "invConsumablesSliderBox",
        navSelectionField = "invNavConsumablesSelection",
        navIconField = "invNavConsumablesIcon",
        navNoteField = "invNavConsumablesNote",
        navCountField = "invNavConsumablesCount",
        navIcon = "images/icons/workshop/workshop_consumables.dds",
        emptyKey = "ads_ingame_menu_inv_empty_consumables"
    },
    {
        key = "parts",
        groupTemplate = "invPartsGroupTemplate",
        itemTemplate = "invPartsTemplate",
        sectionField = "invPartsSection",
        listField = "invPartsList",
        headerField = "invPartsHeader",
        sliderField = "invPartsSliderBox",
        navSelectionField = "invNavPartsSelection",
        navIconField = "invNavPartsIcon",
        navNoteField = "invNavPartsNote",
        navCountField = "invNavPartsCount",
        navIcon = "images/icons/workshop/workshop_components.dds",
        emptyKey = "ads_ingame_menu_inv_empty_parts"
    }
}

local STATIC_ICONS = {
    invElectricityIcon = "images/icons/service/powerPlug.dds",
    invTeleportIcon = "images/icons/inventory/teleport.dds",
    invMapIcon = "images/icons/workshop/fleet_map.dds",
    invSellIcon = "images/icons/workshop/own_plan_sell.dds",
    invToolsTileIcon = "images/icons/workshop/summary/workshop_visit_repair.dds",
    invConsumablesTileIcon = "images/icons/workshop/workshop_consumables.dds",
    invPartsTileIcon = "images/icons/workshop/workshop_components.dds"
}

local VISIBLE_ROWS = 8 -- Rows above the totals band, with the lower zone shown.

-- Widths of the meters in reference pixels.
local ROW_METER_WIDTH, FLUID_METER_WIDTH = 100, 379

-- Buttons with a centered symbol and label: the step runs from the symbol to the label.
local BUTTON_LAYOUT = { width = 198, step = 28, iconY = 11, textY = 1, textHeight = 38 }

local CHIP_COLUMN_CENTER_X = 481
local CHIP_Y = 11
local CHIP_HEIGHT = 14
local CHIP_PAIR_GAP = 6

local COLOR_NORMAL = { 1, 1, 1, 1 }
local COLOR_MUTED = { 0.65, 0.65, 0.65, 1 }
local COLOR_EMPTY = { 0.16, 0.16, 0.155, 1 }
local COLOR_HEADER = { 0.584, 0.584, 0.552, 1 }
local COLOR_IN_USE = { 0.40, 0.58, 0.85, 1 } -- As the machines in service.
local COLOR_WARNING = { 0.95, 0.65, 0.25, 1 }
local COLOR_NEGATIVE = { 0.88, 0.25, 0.20, 1 }

-- ==========================================================
--                         HELPERS
-- ==========================================================

local function getModDir()
    return (ADS_InGameMenuFrame ~= nil and ADS_InGameMenuFrame.MOD_DIR) or g_currentModDirectory or ""
end

local function getSpecByKey(key)
    for _, spec in ipairs(LIST_SPECS) do
        if spec.key == key then
            return spec
        end
    end
    return nil
end

local function getSpecByList(frame, list)
    if frame == nil or list == nil then
        return nil
    end
    for _, spec in ipairs(LIST_SPECS) do
        if frame[spec.listField] == list then
            return spec
        end
    end
    return nil
end

local function getRowsByCategory(frame, category)
    if frame == nil or frame.invRows == nil then
        return {}
    end
    -- Grouped tables show rows of their own.
    return frame.invDisplayRows ~= nil and frame.invDisplayRows[category] or frame.invRows[category] or {}
end

local function getVisibleRows()
    return VISIBLE_ROWS + (ADS_Config.HUD.HIDE_INVENTORY_DETAILS and ADS_InGameMenuFrame.TABLE_EXTRA_ROWS or 0)
end

local function getTextSafe(key, fallback)
    if g_i18n ~= nil and key ~= nil then
        if g_i18n.hasText == nil or g_i18n:hasText(key) then
            local text = g_i18n:getText(key)
            if text ~= nil and text ~= "" and text ~= key then
                return text
            end
        end
    end
    return fallback or key or ""
end

local function setElementBoundsPx(element, x, y, width, height)
    if element == nil or GuiUtils == nil or GuiUtils.getNormalizedScreenValues == nil then
        return
    end
    if x ~= nil and y ~= nil then
        local pos = GuiUtils.getNormalizedScreenValues(string.format("%dpx %dpx", x, y))
        if type(pos) == "table" then
            element:setPosition(pos[1], pos[2])
        end
    end
    if width ~= nil and height ~= nil then
        local size = GuiUtils.getNormalizedScreenValues(string.format("%dpx %dpx", width, height))
        if type(size) == "table" then
            element:setSize(size[1], size[2])
        end
    end
end

-- Centers a symbol and its label together in a button. False while the text has no width yet.
local function centerIconText(icon, text, layout)
    if icon == nil or text == nil or text.getTextWidth == nil then
        return false
    end
    local pixel = GuiUtils.getNormalizedScreenValues("1px 1px")[1]
    setElementBoundsPx(text, 0, layout.textY, layout.width, layout.textHeight)
    local textWidth = math.ceil(text:getTextWidth(false) / pixel) + 2
    if textWidth <= 2 then
        return false
    end
    local x = math.floor((layout.width - layout.step - textWidth) * 0.5 + 0.5)
    setElementBoundsPx(icon, x, layout.iconY)
    setElementBoundsPx(text, x + layout.step, layout.textY, textWidth + 4, layout.textHeight)
    return true
end

local function selectTargetInList(list, rows, targetUniqueId)
    if list == nil then
        return 1
    end
    if #rows == 0 then
        return 1
    end
    local selectedIndex = 1
    if targetUniqueId ~= nil then
        for index, row in ipairs(rows) do
            if row.uniqueId == targetUniqueId then
                selectedIndex = index
                break
            end
        end
    end
    list:setSelectedItem(1, selectedIndex, false, false)
    return selectedIndex
end

local function reloadListWithTemplates(list, rows, targetUniqueId)
    if list == nil then
        return 1
    end
    local viewOffset = list.viewOffset
    if list.deleteListItems ~= nil then
        list:deleteListItems()
    end
    list:reloadData(true)
    if viewOffset ~= nil and viewOffset > 0 and list.viewOffset ~= viewOffset and list.scrollTo ~= nil then
        list:scrollTo(viewOffset)
    end
    return selectTargetInList(list, rows, targetUniqueId)
end

local function formatMoneyValue(value)
    local amount = tonumber(value) or 0
    if g_i18n ~= nil and g_i18n.formatMoney ~= nil then
        return g_i18n:formatMoney(amount, 0, true)
    end
    return tostring(amount)
end

-- A missing value is a dim dash.
local function setValue(element, text, color)
    if element == nil then
        return
    end
    local isEmpty = text == nil or text == "" or text == "-"
    element:setText(isEmpty and "-" or text)
    element:setTextColor(unpack(isEmpty and COLOR_EMPTY or color or COLOR_NORMAL))
end

local function setVisible(element, isVisible)
    if element ~= nil then
        element:setVisible(isVisible)
    end
end

local function setMeter(track, fill, share, width)
    setVisible(track, share ~= nil)
    if fill == nil then
        return
    end
    fill:setVisible(share ~= nil and share > 0)
    if share ~= nil and share > 0 then
        local pixel = GuiUtils.getNormalizedScreenValues("1px 1px")
        fill:setSize(math.max(width * math.min(share, 1), 3) * pixel[1], nil)
    end
end

local function getContentsShare(contents)
    if contents == nil or (contents.capacity or 0) <= 0 or contents.capacity == math.huge then
        return nil
    end
    return contents.used / contents.capacity
end

local function formatDistance(row)
    return row.distance ~= nil
        and ADS_Units.format(row.distance, "m", nil, 0) or "-"
end

local function formatLiters(liters)
    return M.formatGroupQuantity(liters, "liters")
end

local function hideChips(cell)
    for _, prefix in ipairs({ "chip1", "chip2" }) do
        local bg = cell:getAttribute(prefix)
        local text = cell:getAttribute(prefix .. "Text")
        if bg ~= nil then bg:setVisible(false) end
        if text ~= nil then text:setVisible(false) end
    end
end

local function applyBadgePair(cell, badges)
    hideChips(cell)
    if type(badges) ~= "table" or #badges == 0
        or ADS_Utils == nil or ADS_Utils.applyValueBadge == nil or ADS_Utils.applyValueBadgeCentered == nil then
        return false
    end

    local chip1 = cell:getAttribute("chip1")
    local chip1Text = cell:getAttribute("chip1Text")
    if #badges == 1 then
        return ADS_Utils.applyValueBadgeCentered(
            chip1, chip1Text, badges[1].text, badges[1].color, CHIP_COLUMN_CENTER_X, CHIP_Y, CHIP_HEIGHT
        )
    end

    local chip2 = cell:getAttribute("chip2")
    local chip2Text = cell:getAttribute("chip2Text")
    local ok1, w1 = ADS_Utils.applyValueBadge(chip1, chip1Text, badges[1].text, badges[1].color, 0, CHIP_Y, CHIP_HEIGHT)
    local ok2, w2 = ADS_Utils.applyValueBadge(chip2, chip2Text, badges[2].text, badges[2].color, 0, CHIP_Y, CHIP_HEIGHT)
    if not (ok1 and ok2 and w1 ~= nil and w2 ~= nil) then
        if not ok1 then
            if chip1 ~= nil then chip1:setVisible(false) end
            if chip1Text ~= nil then chip1Text:setVisible(false) end
        end
        if not ok2 then
            if chip2 ~= nil then chip2:setVisible(false) end
            if chip2Text ~= nil then chip2Text:setVisible(false) end
        end
        if ok1 then
            return ADS_Utils.applyValueBadgeCentered(
                chip1, chip1Text, badges[1].text, badges[1].color, CHIP_COLUMN_CENTER_X, CHIP_Y, CHIP_HEIGHT
            )
        end
        return false
    end

    local startX = math.floor(CHIP_COLUMN_CENTER_X - (w1 + CHIP_PAIR_GAP + w2) * 0.5 + 0.5)
    setElementBoundsPx(chip1, startX, CHIP_Y)
    setElementBoundsPx(chip1Text, startX, CHIP_Y)
    setElementBoundsPx(chip2, startX + w1 + CHIP_PAIR_GAP, CHIP_Y)
    setElementBoundsPx(chip2Text, startX + w1 + CHIP_PAIR_GAP, CHIP_Y)
    return true
end

local function safeLower(value)
    return string.lower(tostring(value or ""))
end

local function extractBadgeText(row, fallback)
    if row ~= nil and type(row.badges) == "table" and #row.badges > 0 then
        local parts = {}
        for _, badge in ipairs(row.badges) do
            if badge.text ~= nil and badge.text ~= "" then
                parts[#parts + 1] = badge.text
            end
        end
        if #parts > 0 then
            return table.concat(parts, " ")
        end
    end
    return fallback or ""
end

local function parseLeadingNumber(text)
    if type(text) ~= "string" then
        return nil
    end
    local numStr = text:match("^%s*([+-]?%d+%.?%d*)")
    return numStr ~= nil and tonumber(numStr) or nil
end

local function compareDirectional(va, vb, ascending)
    if va == vb then
        return nil
    end
    if ascending then
        return va < vb
    end
    return va > vb
end

local function compareRowsByColumn(a, b, column, ascending)
    if column == "quantity" then
        local na = tonumber(a.quantityValue) or parseLeadingNumber(a.quantityText) or -math.huge
        local nb = tonumber(b.quantityValue) or parseLeadingNumber(b.quantityText) or -math.huge
        local cmp = compareDirectional(na, nb, ascending)
        if cmp ~= nil then
            return cmp
        end
        return compareDirectional(safeLower(a.quantityText), safeLower(b.quantityText), ascending)
    elseif column == "location" then
        local bucketA = safeLower(a.location or a.locationText)
        local bucketB = safeLower(b.location or b.locationText)
        local bucketCmp = compareDirectional(bucketA, bucketB, ascending)
        if bucketCmp ~= nil then
            return bucketCmp
        end
        if a.distance ~= nil and b.distance ~= nil then
            local distCmp = compareDirectional(tonumber(a.distance) or 0, tonumber(b.distance) or 0, ascending)
            if distCmp ~= nil then
                return distCmp
            end
        end
        return compareDirectional(safeLower(a.placeText or a.locationText), safeLower(b.placeText or b.locationText),
            ascending)
    elseif column == "distance" then
        return compareDirectional(tonumber(a.distance) or math.huge, tonumber(b.distance) or math.huge, ascending)
    elseif column == "purpose" then
        return compareDirectional(safeLower(a.purposeText), safeLower(b.purposeText), ascending)
    elseif column == "contents" then
        return compareDirectional(getContentsShare(a.contents) or -1, getContentsShare(b.contents) or -1, ascending)
    elseif column == "price" then
        local pa = a.isStorage and -math.huge or (tonumber(a.sellPrice) or 0)
        local pb = b.isStorage and -math.huge or (tonumber(b.sellPrice) or 0)
        return compareDirectional(pa, pb, ascending)
    elseif column == "class" then
        return compareDirectional(safeLower(extractBadgeText(a, a.classText)), safeLower(extractBadgeText(b, b.classText)), ascending)
    elseif column == "status" then
        return compareDirectional(safeLower(extractBadgeText(a, a.statusText)), safeLower(extractBadgeText(b, b.statusText)), ascending)
    end

    return compareDirectional(safeLower(a.name), safeLower(b.name), ascending)
end

function M.sortRows(rows, column, ascending)
    if type(rows) ~= "table" then
        return rows
    end
    local col = column or "name"
    local asc = ascending ~= false

    table.sort(rows, function(a, b)
        local cmp = compareRowsByColumn(a, b, col, asc)
        if cmp ~= nil then
            return cmp
        end

        local na = safeLower(a.name)
        local nb = safeLower(b.name)
        if na ~= nb then
            return na < nb
        end

        return tostring(a.uniqueId or "") < tostring(b.uniqueId or "")
    end)

    return rows
end

function M.formatGroupQuantity(value, unit)
    if unit == "liters" then
        return ADS_Units.format(value, "l", getTextSafe("unit_literShort", "l"), 1, true)
    end
    local rounded = math.floor((tonumber(value) or 0) * 10 + 0.5) / 10
    local numberText = (rounded == math.floor(rounded))
        and string.format("%d", rounded)
        or string.format("%.1f", rounded)
    return string.format("%s %s", numberText, getTextSafe("ads_ingame_menu_inv_pcs", "pcs"))
end

-- Parts nobody can tell apart: same kind, class, state and price. The nearest
-- one stands first, the card and its buttons work with it.
local function stackParts(items)
    local stacks, byKey = {}, {}
    for _, item in ipairs(items) do
        local price = item.isStorage and "storage" or math.floor((tonumber(item.sellPrice) or 0) + 0.5)
        local key = table.concat({ "stack", tostring(item.groupKey), tostring(item.name),
            tostring(item.statusText), tostring(item.isReserved == true), tostring(price) }, "|")
        if byKey[key] == nil then
            byKey[key] = { uniqueId = key, category = "parts", units = {}, sellPrice = 0 }
            stacks[#stacks + 1] = byKey[key]
        end
        local stack = byKey[key]
        stack.units[#stack.units + 1] = item
        stack.sellPrice = stack.sellPrice + (tonumber(item.sellPrice) or 0)
    end

    for _, stack in ipairs(stacks) do
        M.sortRows(stack.units, "distance", true)
        local nearest, places, placeCount = stack.units[1], {}, 0
        for _, unit in ipairs(stack.units) do
            local place = unit.placeText or ""
            if not places[place] then
                places[place] = true
                placeCount = placeCount + 1
            end
        end
        for _, field in ipairs({ "name", "iconFilename", "iconTile", "badges", "statusText", "statusColor",
            "isReserved", "isStorage", "location", "distance" }) do
            stack[field] = nearest[field]
        end
        stack.placeText = placeCount > 1
            and string.format("%s: %d", g_i18n:getText("ads_inv_fact_places"), placeCount) or nearest.placeText
        stack.quantityValue = #stack.units
        stack.quantityText = M.formatGroupQuantity(#stack.units, "pcs")
    end
    return stacks
end

function M.buildDisplayRows(category, items, expandedGroups, sortColumn, sortAsc)
    local groups = {}
    local groupByKey = {}

    for _, item in ipairs(items or {}) do
        local groupKey = item.groupKey or ("other:" .. safeLower(item.name))
        local group = groupByKey[groupKey]
        if group == nil then
            group = {
                groupKey = groupKey,
                groupName = item.groupName or item.name or "",
                iconFilename = item.groupIcon or item.iconFilename,
                quantityUnit = item.quantityUnit or "pcs",
                totalQuantity = 0,
                totalSellPrice = 0,
                hasPricedItem = false,
                items = {}
            }
            groupByKey[groupKey] = group
            groups[#groups + 1] = group
        end
        group.totalQuantity = group.totalQuantity + (tonumber(item.quantityValue) or 0)
        if not item.isStorage then
            group.hasPricedItem = true
            group.totalSellPrice = group.totalSellPrice + (tonumber(item.sellPrice) or 0)
        end
        group.items[#group.items + 1] = item
    end

    local col = sortColumn or "name"
    local asc = sortAsc ~= false
    table.sort(groups, function(a, b)
        local cmp = nil
        if col == "quantity" then
            cmp = compareDirectional(a.totalQuantity, b.totalQuantity, asc)
        elseif col == "price" then
            local pa = a.hasPricedItem and a.totalSellPrice or -math.huge
            local pb = b.hasPricedItem and b.totalSellPrice or -math.huge
            cmp = compareDirectional(pa, pb, asc)
        else
            cmp = compareDirectional(safeLower(a.groupName), safeLower(b.groupName), asc)
        end
        if cmp ~= nil then
            return cmp
        end
        local na = safeLower(a.groupName)
        local nb = safeLower(b.groupName)
        if na ~= nb then
            return na < nb
        end
        return tostring(a.groupKey) < tostring(b.groupKey)
    end)

    local displayRows = {}
    for _, group in ipairs(groups) do
        local isParts = category == "parts"
        local children = isParts and stackParts(group.items) or group.items
        M.sortRows(children, col, asc)
        local isExpanded = expandedGroups ~= nil and expandedGroups[group.groupKey] == true
        displayRows[#displayRows + 1] = {
            uniqueId = string.format("group:%s:%s", category, tostring(group.groupKey)),
            category = category,
            isGroup = true,
            expanded = isExpanded,
            groupKey = group.groupKey,
            expandKey = group.groupKey,
            name = isParts and group.groupName or string.format("%s (%d)", group.groupName, #group.items),
            groupTitle = group.groupName,
            itemCount = #group.items,
            iconFilename = group.iconFilename,
            items = group.items,
            quantityValue = group.totalQuantity,
            quantityUnit = group.quantityUnit,
            quantityText = M.formatGroupQuantity(group.totalQuantity, group.quantityUnit),
            sellPrice = group.hasPricedItem and group.totalSellPrice or nil,
            hasPricedItem = group.hasPricedItem
        }
        if isExpanded then
            for _, child in ipairs(children) do
                displayRows[#displayRows + 1] = child
            end
        end
    end

    return displayRows
end

-- Tools that hold something open to show it. What lies in a listed tool has its
-- row there only.
function M.buildToolRows(items, expandedGroups, sortColumn, sortAsc)
    local tools = items.tools or {}
    local stored = ADS_Inventory.getStoredItems(items)
    local isListed = {}
    for _, tool in ipairs(tools) do
        isListed[tool.object or tool] = true
    end

    local displayRows = {}
    local function addRows(rows, isNested)
        M.sortRows(rows, sortColumn, sortAsc)
        for _, row in ipairs(rows) do
            local children = row.object ~= nil and stored[row.object] or nil
            row.isNested = isNested
            row.children = children
            row.expandKey = children ~= nil and "container:" .. tostring(row.uniqueId) or nil
            row.expanded = children ~= nil and expandedGroups ~= nil and expandedGroups[row.expandKey] == true
            displayRows[#displayRows + 1] = row
            if row.expanded then
                addRows(children, true)
            end
        end
    end

    local topRows = {}
    for _, tool in ipairs(tools) do
        local container = tool.locationInfo ~= nil and tool.locationInfo.container or nil
        if container == nil or not isListed[container] then
            topRows[#topRows + 1] = tool
        end
    end
    addRows(topRows, false)
    return displayRows
end

-- ==========================================================
--                         LIFECYCLE
-- ==========================================================

function M.resetState(frame)
    if frame == nil then
        return
    end
    saleRequest = nil
    frame.invRows = { tools = {}, consumables = {}, parts = {} }
    frame.invDisplayRows = { tools = {}, consumables = {}, parts = {} }
    frame.invExpandedGroups = {}
    frame.invSelectedIndex = { tools = 1, consumables = 1, parts = 1 }
    frame.invSelectedUniqueId = { tools = nil, consumables = nil, parts = nil }
    frame.invSortColumn = { tools = "name", consumables = "name", parts = "name" }
    frame.invSortAsc = { tools = true, consumables = true, parts = true }
    frame.invActiveCategory = "tools"
    frame.invSelectedCategory = nil
    frame.invReloading = false
    frame.pendingTeleportObject = nil
    frame.pendingSale = nil
end

function M.initialize(frame)
    if frame == nil then
        return
    end
    M.resetState(frame)
    local modDir = getModDir()
    for _, spec in ipairs(LIST_SPECS) do
        local list = frame[spec.listField]
        if list ~= nil then
            list:setDataSource(frame)
            list:setDelegate(frame)
        end
        local navIcon = frame[spec.navIconField]
        if navIcon ~= nil and spec.navIcon ~= nil then
            navIcon:setImageFilename(modDir .. spec.navIcon)
        end
    end
    for id, filename in pairs(STATIC_ICONS) do
        if frame[id] ~= nil then
            frame[id]:setImageFilename(modDir .. filename)
        end
    end
end

function M.onFrameClose(frame)
    if frame == nil then
        return
    end
    saleRequest = nil
    for _, spec in ipairs(LIST_SPECS) do
        local list = frame[spec.listField]
        if list ~= nil then
            list.selectedIndex = 1
        end
    end
    frame.invSelectedIndex = { tools = 1, consumables = 1, parts = 1 }
    frame.invButtonsCentered = nil
    frame.pendingTeleportObject = nil
    frame.pendingSale = nil
    setVisible(frame.invElectricityStatus, false)
end

function M.hasItems(frame)
    local rows = frame ~= nil and frame.invRows or nil
    return rows ~= nil and (#(rows.tools or {}) + #(rows.consumables or {}) + #(rows.parts or {})) > 0
end

function M.getSelectedRow(frame)
    if frame == nil or frame.invSelectedCategory == nil then
        return nil
    end
    local rows = getRowsByCategory(frame, frame.invSelectedCategory)
    local index = (frame.invSelectedIndex and frame.invSelectedIndex[frame.invSelectedCategory]) or 1
    local row = rows[index]
    if row ~= nil and row.isGroup then
        return nil
    end
    -- Of identical parts the nearest counts.
    if row ~= nil and row.units ~= nil then
        return row.units[1]
    end
    return row
end

-- ==========================================================
--                  NAVIGATION & RELOAD
-- ==========================================================

function M.updateNavButtons(frame)
    if frame == nil then
        return
    end
    local activeKey = frame.invActiveCategory or "tools"
    for _, spec in ipairs(LIST_SPECS) do
        setVisible(frame[spec.navSelectionField], spec.key == activeKey)
    end
end

-- The sorted column has a green heading.
local function updateSortHeaders(frame)
    for _, spec in ipairs(LIST_SPECS) do
        local header = frame[spec.headerField]
        local sortColumn = frame.invSortColumn ~= nil and frame.invSortColumn[spec.key] or "name"
        for _, button in ipairs(header ~= nil and header.elements or {}) do
            if button.name ~= nil and button.setTextColor ~= nil then
                button:setTextColor(unpack(button.name == sortColumn
                    and ADS_Utils.COLOR_WORKSHOP_POSITIVE or COLOR_HEADER))
            end
        end
    end
end

-- Number and value of the open table. The meter also has room in an empty table.
local function updateTotals(frame, spec)
    local totals = frame.invSummary ~= nil and frame.invSummary.categories[spec.key] or nil
    local hasRows = totals ~= nil and totals.count > 0
    setVisible(frame.invTotals, true)
    setVisible(frame.invCategoryTotals, hasRows)
    if hasRows and frame.invTotalCount ~= nil then
        frame.invTotalCount:setText(string.format(g_i18n:getText("ads_inv_count_items"), totals.count))
        frame.invTotalValue:setText(formatMoneyValue(totals.value))
        setVisible(frame.invTotalsDivider, #getRowsByCategory(frame, spec.key) < getVisibleRows())
    end
end

function M.updateElectricity(frame)
    if frame.invElectricityStatus == nil or frame.invElectricityText == nil then
        return
    end

    local mission = g_currentMission
    local farmId = mission ~= nil and mission:getFarmId() or FarmManager.SPECTATOR_FARM_ID
    local canRead = ADS_Electricity ~= nil and ADS_Electricity.getFarmReading ~= nil
        and farmId > 0 and farmId ~= FarmManager.SPECTATOR_FARM_ID
    local reading = canRead and ADS_Electricity.getFarmReading(farmId) or nil
    -- A wall heater can draw power even with an empty inventory. Ignore
    -- lifetime totals and values that round to zero at two decimal places.
    local show = reading ~= nil and (reading.kw >= 0.005 or reading.kWh >= 0.005 or reading.cost >= 0.005
        or (reading.generatedKW or 0) > 0 or (reading.generatedKWh or 0) >= 0.005)
    setVisible(frame.invElectricityStatus, show)
    if not show then
        return
    end

    local chargeText
    if reading.cost > 0 or ADS_Config.ELECTRICITY.ENABLED then
        chargeText = string.format(g_i18n:getText("ads_inv_electricity_due"),
            g_i18n:formatMoney(reading.cost, 2, true))
    else
        chargeText = g_i18n:getText("ads_inv_electricity_no_charge")
    end
    -- The small heater in fan mode draws only 0.04 kW.
    local displayText = string.format(g_i18n:getText("ads_inv_electricity_reading"),
        g_i18n:formatNumber(reading.kw, reading.kw < 1 and 2 or 1),
        g_i18n:formatNumber(reading.kWh, reading.kWh < 1 and 2 or 1), chargeText)
    if (reading.generatedKW or 0) > 0 or (reading.generatedKWh or 0) >= 0.005 then
        displayText = string.format(g_i18n:getText("ads_inv_wo8_reading"),
            g_i18n:formatNumber(reading.kWh + reading.generatedKWh, 2),
            g_i18n:formatNumber(reading.generatedKWh, 2),
            g_i18n:formatMoney(reading.savedCost, 2, true), chargeText)
    end
    if displayText ~= frame.invElectricityDisplayText then
        frame.invElectricityText:setText(displayText)
        frame.invElectricityDisplayText = displayText
    end
end

function M.applyActiveCategoryView(frame)
    if frame == nil then
        return
    end

    local hasItems = M.hasItems(frame)
    setVisible(frame.invZone, hasItems and not ADS_Config.HUD.HIDE_INVENTORY_DETAILS)
    setVisible(frame.invTableFrame, hasItems)
    setVisible(frame.invTableSurface, hasItems)
    setVisible(frame.invNavContainer, hasItems)

    local activeSpec = getSpecByKey(frame.invActiveCategory) or LIST_SPECS[1]
    if not hasItems then
        updateTotals(frame, activeSpec)
        if frame.inventoryEmptyTableText ~= nil then
            frame.inventoryEmptyTableText:setVisible(false)
        end
        for _, spec in ipairs(LIST_SPECS) do
            local sectionEl = frame[spec.sectionField]
            if sectionEl ~= nil then
                sectionEl:setVisible(false)
            end
        end
        if frame.inventoryEmptyAllText ~= nil then
            frame.inventoryEmptyAllText:setVisible(true)
        end
        frame.invSelectedCategory = nil
        M.updateDetailsPanel(frame)
        return
    end

    if frame.inventoryEmptyAllText ~= nil then
        frame.inventoryEmptyAllText:setVisible(false)
    end

    frame.invActiveCategory = activeSpec.key

    M.updateNavButtons(frame)
    updateSortHeaders(frame)

    for _, spec in ipairs(LIST_SPECS) do
        local rows = frame.invRows ~= nil and frame.invRows[spec.key] or {}
        local showSection = (spec.key == activeSpec.key) and (#rows > 0)

        local sectionEl = frame[spec.sectionField]
        if sectionEl ~= nil then
            sectionEl:setVisible(showSection)
        end
        local headerEl = frame[spec.headerField]
        if headerEl ~= nil then
            headerEl:setVisible(showSection)
        end
        local listEl = frame[spec.listField]
        if listEl ~= nil then
            listEl:setVisible(showSection)
        end
        local sliderEl = frame[spec.sliderField]
        if sliderEl ~= nil then
            local displayCount = #getRowsByCategory(frame, spec.key)
            sliderEl:setVisible(showSection and (displayCount > getVisibleRows()))
        end
        if showSection and sectionEl ~= nil and sectionEl.updateAbsolutePosition ~= nil then
            sectionEl:updateAbsolutePosition()
        end
    end
    -- Laying out the section moves its slider back from the screen edge.
    if frame.updateScreenEdgeSliders ~= nil then
        frame:updateScreenEdgeSliders()
    end

    local activeRows = frame.invRows ~= nil and frame.invRows[activeSpec.key] or {}
    if frame.inventoryEmptyTableText ~= nil then
        frame.inventoryEmptyTableText:setVisible(#activeRows == 0)
        frame.inventoryEmptyTableText:setText(g_i18n:getText(activeSpec.emptyKey))
    end

    updateTotals(frame, activeSpec)
    frame.invSelectedCategory = (#activeRows > 0) and activeSpec.key or nil
    M.updateDetailsPanel(frame)
end

local function refreshList(frame, spec)
    local rawRows = (frame.invRows and frame.invRows[spec.key]) or {}
    local sortCol = frame.invSortColumn ~= nil and frame.invSortColumn[spec.key] or "name"
    local sortAsc = frame.invSortAsc == nil or frame.invSortAsc[spec.key] ~= false
    local displayRows
    if spec.key == "tools" then
        displayRows = M.buildToolRows(frame.invRows or {}, frame.invExpandedGroups, sortCol, sortAsc)
    else
        displayRows = M.buildDisplayRows(spec.key, rawRows, frame.invExpandedGroups, sortCol, sortAsc)
    end
    frame.invDisplayRows[spec.key] = displayRows
    local index = reloadListWithTemplates(frame[spec.listField], displayRows, frame.invSelectedUniqueId[spec.key])
    frame.invSelectedIndex[spec.key] = index
    frame.invSelectedUniqueId[spec.key] = displayRows[index] ~= nil and displayRows[index].uniqueId or nil
    if frame[spec.sliderField] ~= nil and frame.invActiveCategory == spec.key then
        frame[spec.sliderField]:setVisible(#rawRows > 0 and (#displayRows > getVisibleRows()))
    end
    updateTotals(frame, getSpecByKey(frame.invActiveCategory) or spec)
end

function M.reload(frame)
    if frame == nil or ADS_Inventory == nil then
        return
    end
    if frame.invRows == nil then
        M.resetState(frame)
    end

    local mission = g_currentMission
    local currentFarmId = mission ~= nil and mission:getFarmId() or FarmManager.SPECTATOR_FARM_ID

    frame.invReloading = true
    frame.invRows = ADS_Inventory.collectItems(currentFarmId, g_localPlayer)
    frame.invSummary = ADS_Inventory.buildSummary(frame.invRows)
    M.updateSummary(frame)

    for _, spec in ipairs(LIST_SPECS) do
        refreshList(frame, spec)
    end

    frame.invReloading = false
    M.applyActiveCategoryView(frame)
end

local function setItemImage(element, filename, tile)
    element:setVisible(filename ~= nil and filename ~= "")
    if filename == nil or filename == "" then
        return
    end

    element:setImageFilename(filename)
    -- Reused list cells can switch between atlas tiles and full textures.
    if tile ~= nil then
        local uvs = GuiUtils.getUVs({tile % 4 * 128, math.floor(tile / 4) * 128, 128, 128}, {512, 256})
        element:setImageUVs(GuiOverlay.STATE_NORMAL, unpack(uvs))
    else
        element:setImageUVs(GuiOverlay.STATE_NORMAL, unpack(Overlay.DEFAULT_UVS))
    end
end

-- ----------------------------------------------------------
--                         ITEM CARD
-- ----------------------------------------------------------

-- An item in a container is shown on the map by its container.
local function getMapVehicle(row)
    local locInfo = row ~= nil and row.locationInfo or nil
    for _, vehicle in ipairs({ row ~= nil and row.object or false, locInfo ~= nil and locInfo.container or false }) do
        if vehicle and not vehicle.isDeleted and vehicle.getMapHotspot ~= nil and vehicle:getMapHotspot() ~= nil then
            return vehicle
        end
    end
    return nil
end

local function setFact(frame, index, label, value, note, color)
    setVisible(frame["invFact" .. index], value ~= nil)
    if value == nil or frame["invFactLabel" .. index] == nil then
        return
    end
    frame["invFactLabel" .. index]:setText(label)
    setValue(frame["invFactValue" .. index], value, color)
    frame["invFactNote" .. index]:setText(note or "")
end

local function getPriceNote(price)
    return g_i18n:getText(price < 0 and "ads_inv_note_disposal" or "ads_inv_note_sale")
end

-- The third fact is what the item holds, its amount or its class, the fourth
-- names the contents.
local function updateFacts(frame, row, stack)
    local contents = row.contents
    local price = tonumber(row.sellPrice) or 0
    local note = not row.isStorage and getPriceNote(price) or nil
    if stack ~= nil and not row.isStorage then
        note = string.format(g_i18n:getText("ads_inv_note_each"), formatMoneyValue(price))
    end
    setFact(frame, 1, g_i18n:getText("ads_ingame_menu_header_price"),
        row.isStorage and "-" or formatMoneyValue(stack ~= nil and stack.sellPrice or price),
        note,
        price < 0 and COLOR_NEGATIVE or nil)
    setFact(frame, 2, g_i18n:getText("ads_ingame_menu_inv_header_location"),
        ADS_Inventory.formatLocationText(row.locationInfo, true),
        row.distance ~= nil and formatDistance(row) or nil)

    if row.category == "consumables" then
        setFact(frame, 3, g_i18n:getText("ads_ingame_menu_inv_header_quantity"), row.quantityText or "-")
        setFact(frame, 4, g_i18n:getText("ads_ingame_menu_inv_header_class"), row.classText or "-")
    elseif row.category == "parts" then
        setFact(frame, 3, g_i18n:getText("ads_ingame_menu_inv_header_status"), row.statusText or "-")
        setFact(frame, 4, g_i18n:getText("ads_ingame_menu_inv_header_quantity"),
            stack ~= nil and stack.quantityText or nil)
    elseif contents == nil then
        setFact(frame, 3, nil, nil)
        setFact(frame, 4, nil, nil)
    elseif contents.unit == "slots" then
        local count, value = 0, 0
        for _, item in ipairs(row.children or {}) do
            count, value = count + 1, value + (tonumber(item.sellPrice) or 0)
        end
        setFact(frame, 3, g_i18n:getText("ads_inv_fact_slots"),
            string.format("%d / %d", contents.used, contents.capacity),
            string.format(g_i18n:getText("ads_inv_note_free"), math.max(contents.capacity - contents.used, 0)))
        setFact(frame, 4, g_i18n:getText("ads_inv_header_contents"), formatMoneyValue(value),
            string.format(g_i18n:getText("ads_inv_count_items"), count))
    else
        setFact(frame, 3, g_i18n:getText("ads_inv_header_contents"), row.detailText)
        setFact(frame, 4, g_i18n:getText("ads_inv_fact_fluid"), contents.fluidName or nil)
    end
end

-- A list symbol is drawn smaller than a shop picture.
local function updatePhoto(frame, imageFilename, iconFilename, iconTile)
    local hasImage = imageFilename ~= nil
    setItemImage(frame.invItemPhoto, imageFilename or iconFilename, not hasImage and iconTile or nil)
    if hasImage then
        setElementBoundsPx(frame.invItemPhoto, 25, 156, 128, 128)
    else
        setElementBoundsPx(frame.invItemPhoto, 53, 184, 72, 72)
    end
end

local function updateMap(frame, row)
    local hasPosition = row ~= nil and row.worldX ~= nil and row.worldZ ~= nil
    setVisible(frame.itemDetailsMap, hasPosition)
    setVisible(frame.invMapMarker, hasPosition)
    if hasPosition and frame.itemDetailsMap ~= nil then
        frame.itemDetailsMap:setCenterToWorldPosition(row.worldX, row.worldZ)
        frame.itemDetailsMap:setMapZoom(7)
        frame.itemDetailsMap:setMapAlpha(1)
    end
    frame.invMapButton.adsInvRow = row
    frame.invMapButton:setDisabled(getMapVehicle(row) == nil)
end

-- The symbol and the label of a wide button are centered together.
local function centerButtons(frame)
    if frame.invButtonsCentered then
        return
    end
    for _, name in ipairs({ "Teleport", "Map", "Sell" }) do
        if not centerIconText(frame["inv" .. name .. "Icon"], frame["inv" .. name .. "Text"], BUTTON_LAYOUT) then
            return
        end
    end
    frame.invButtonsCentered = true
end

local function getSelectedDisplayRow(frame)
    local category = frame.invSelectedCategory
    return category ~= nil and getRowsByCategory(frame, category)[frame.invSelectedIndex[category] or 1] or nil
end

local function getSelectedGroup(frame)
    local row = getSelectedDisplayRow(frame)
    return row ~= nil and row.isGroup and row or nil
end

-- Parts have no description of their own: they tell whether they fit the farm;
-- their machine is all a group has in common.
local function getAboutText(row, isGroup)
    if row.category == "parts" then
        if (row.vehicleLabel or "-") == "-" then
            return row.functionText or ""
        end
        local text = g_i18n:getText(row.hasMatchingVehicle and "ads_inv_part_fits" or "ads_inv_part_unused")
        return not isGroup and (row.functionText or "") ~= "" and text .. " " .. row.functionText or text
    end
    return row.functionText or ""
end

-- A group shows its whole stock; the map leads to the nearest item.
local function updateGroupCard(frame, group)
    local nearest, places, placeCount = nil, {}, 0
    for _, item in ipairs(group.items) do
        if item.worldX ~= nil and (nearest == nil
            or (item.distance or math.huge) < (nearest.distance or math.huge)) then
            nearest = item
        end
        local place = item.placeText or ""
        if not places[place] then
            places[place] = true
            placeCount = placeCount + 1
        end
    end
    local first = group.items[1]
    local price = tonumber(group.sellPrice) or 0
    if group.category == "parts" then
        updatePhoto(frame, first ~= nil and first.vehicleImage or nil,
            group.iconFilename or getModDir() .. getSpecByKey("parts").navIcon)
        if first ~= nil and first.vehicleImage == nil and group.iconFilename ~= nil then
            setElementBoundsPx(frame.invItemPhoto, 21, 213, 98, 49)
        end
    else
        updatePhoto(frame, first ~= nil and first.imageFilename or nil, group.iconFilename)
    end
    frame.invItemName:setText(group.groupTitle or "")
    frame.invItemType:setText(string.format(g_i18n:getText("ads_inv_count_items"), group.itemCount))
    frame.invAboutText:setText(first ~= nil and getAboutText(first, true) or "")
    setFact(frame, 1, g_i18n:getText("ads_ingame_menu_header_price"),
        group.hasPricedItem and formatMoneyValue(price) or "-",
        group.hasPricedItem and getPriceNote(price) or nil, price < 0 and COLOR_NEGATIVE or nil)
    setFact(frame, 2, g_i18n:getText("ads_ingame_menu_inv_header_quantity"), group.quantityText)
    setFact(frame, 3, g_i18n:getText("ads_inv_fact_places"), tostring(placeCount))
    setFact(frame, 4, g_i18n:getText("ads_inv_fact_nearest"), nearest ~= nil and formatDistance(nearest) or nil)
    updateMap(frame, nearest)
    frame.invTeleportButton.adsInvRow = nil
    frame.invTeleportButton:setDisabled(true)
    frame.invSellButton.adsInvRow = nil
    frame.invSellButton:setDisabled(true)
end

function M.updateDetailsPanel(frame)
    if frame == nil or frame.invItemPanel == nil then
        return
    end

    local row = M.getSelectedRow(frame)
    local group = row == nil and getSelectedGroup(frame) or nil
    frame.invItemPanel:setVisible(row ~= nil or group ~= nil)
    setVisible(frame.invItemEmptyText, row == nil and group == nil)
    if row == nil and group == nil then
        return
    end
    centerButtons(frame)
    if group ~= nil then
        updateGroupCard(frame, group)
        return
    end

    local displayRow = getSelectedDisplayRow(frame)
    local stack = displayRow ~= nil and displayRow.units ~= nil and #displayRow.units > 1 and displayRow or nil
    updatePhoto(frame, row.imageFilename, row.iconFilename, row.iconTile)
    frame.invItemName:setText(ADS_Inventory.getItemTitle(row))
    local subtitle = row.purposeText
    if row.category == "consumables" then
        subtitle = row.groupName
    elseif row.category == "parts" then
        subtitle = string.format("%s: %s", g_i18n:getText("ads_ingame_menu_inv_header_for_vehicle"),
            row.vehicleLabel or "-")
    end
    frame.invItemType:setText(subtitle or "")

    frame.invAboutText:setText(getAboutText(row))
    updateFacts(frame, row, stack)
    updateMap(frame, row)

    frame.invTeleportButton.adsInvRow = row
    frame.invTeleportButton:setDisabled(not row.canTeleport)
    frame.invSellButton.adsInvRow = row
    frame.invSellButton:setDisabled(row.isStorage or row.object == nil or row.canSell == false
        or not ADS_Inventory.canLocalPlayerSell(row.object))
end

-- ----------------------------------------------------------
--                         SUMMARY
-- ----------------------------------------------------------

-- Every fluid has its line, one out of stock is dimmed. The bars compare the
-- stock with the largest one.
local function updateFluids(frame, fluids)
    local maxLiters = 0
    for _, fluid in ipairs(fluids) do
        maxLiters = math.max(maxLiters, fluid.liters)
    end
    for index, fluid in ipairs(fluids) do
        local icon, name, value = frame["invFluidIcon" .. index], frame["invFluidName" .. index],
            frame["invFluidValue" .. index]
        if icon ~= nil and name ~= nil and value ~= nil then
            local isInStock = fluid.liters > 0.05
            local color = isInStock and COLOR_NORMAL or COLOR_HEADER
            setItemImage(icon, fluid.iconFilename)
            icon:setImageColor(nil, unpack(color))
            name:setText(fluid.name)
            name:setTextColor(unpack(color))
            value:setText(formatLiters(fluid.liters))
            value:setTextColor(unpack(color))
            setMeter(frame["invFluidBar" .. index], frame["invFluidBarFill" .. index],
                isInStock and fluid.liters / maxLiters or 0, FLUID_METER_WIDTH)
        end
    end
end

-- Value of every category, on its card and in the summary, and the fluids in
-- stock, whichever table is open.
function M.updateSummary(frame)
    local summary = frame.invSummary
    if summary == nil or frame.invSummaryTotal == nil then
        return
    end

    frame.invSummaryTotal:setText(string.format("%s     %s",
        string.format(g_i18n:getText("ads_inv_count_items"), summary.count),
        string.format(g_i18n:getText("ads_inv_total_value"), formatMoneyValue(summary.value))))

    local notes = {
        tools = string.format(g_i18n:getText("ads_inv_count_in_use"), summary.inUse),
        consumables = string.format(g_i18n:getText("ads_inv_count_kinds"), summary.kinds),
        parts = string.format(g_i18n:getText("ads_inv_count_reserved"), summary.reserved)
    }
    for key, prefix in pairs({ tools = "invToolsTile", consumables = "invConsumablesTile", parts = "invPartsTile" }) do
        local totals = summary.categories[key]
        local hasItems = totals.count > 0
        setValue(frame[prefix .. "Value"], hasItems and formatMoneyValue(totals.value) or "-")
        frame[prefix .. "Note"]:setText(notes[key])
        frame[prefix .. "Count"]:setText(tostring(totals.count))
        frame[prefix .. "Count"]:setTextColor(unpack(hasItems and ADS_Utils.COLOR_WORKSHOP_POSITIVE or COLOR_EMPTY))

        local spec = getSpecByKey(key)
        frame[spec.navNoteField]:setText(hasItems
            and string.format("%s · %s", formatMoneyValue(totals.value), notes[key]) or "-")
        frame[spec.navCountField]:setText(tostring(totals.count))
        frame[spec.navCountField]:setTextColor(unpack(hasItems and ADS_Utils.COLOR_WORKSHOP_POSITIVE or COLOR_EMPTY))
    end
    updateFluids(frame, summary.fluids)
end

-- ==========================================================
--                    LIST DATA & DELEGATE
-- ==========================================================

-- The value stands above its meter, without one in the row center.
local function populateMeterCell(cell, element, text, contents)
    local share = getContentsShare(contents)
    setValue(element, text)
    setMeter(cell:getAttribute("contentsBar"), cell:getAttribute("contentsBarFill"), share, ROW_METER_WIDTH)
    if element ~= nil then
        local pixel = GuiUtils.getNormalizedScreenValues("1px 1px")
        element:setPosition(element.position[1], (share ~= nil and 13 or 8.5) * pixel[2])
    end
end

local function populateExpandButton(cell, spec, row)
    local button, icon = cell:getAttribute("expandButton"), cell:getAttribute("expandIcon")
    if button ~= nil then
        button:setVisible(row.expandKey ~= nil)
        button.adsInvRow = row
        button.adsInvCategory = spec.key
    end
    if icon ~= nil then
        icon:setImageFilename(getModDir() .. (row.expanded and M.ROW_COLLAPSE_ICON or M.ROW_EXPAND_ICON))
    end
end

function M.getCellTypeForItemInSection(frame, list, index)
    local spec = getSpecByList(frame, list)
    if spec == nil then
        return nil
    end
    local row = getRowsByCategory(frame, spec.key)[index]
    if row ~= nil and row.isGroup then
        return spec.groupTemplate
    end
    return row ~= nil and row.isNested and spec.nestedTemplate or spec.itemTemplate
end

function M.getNumberOfItemsInSection(frame, list)
    local spec = getSpecByList(frame, list)
    if spec == nil then
        return nil
    end
    return #getRowsByCategory(frame, spec.key)
end

function M.populateCellForItemInSection(frame, list, index, cell)
    local spec = getSpecByList(frame, list)
    if spec == nil then
        return false
    end

    local row = getRowsByCategory(frame, spec.key)[index]
    if row == nil then
        return true
    end

    local modDir = getModDir()
    local itemIcon = cell:getAttribute("itemIcon")

    if row.isGroup then
        local groupNameText = cell:getAttribute("groupNameText")
        local groupQtyText = cell:getAttribute("groupQtyText")
        local groupPriceText = cell:getAttribute("groupPriceText")

        if itemIcon ~= nil and spec.key == "parts" then
            -- The brand logo is twice as wide as high.
            setItemImage(itemIcon, row.iconFilename or modDir .. spec.navIcon)
            if row.iconFilename ~= nil then
                setElementBoundsPx(itemIcon, 16, 2.5, 64, 32)
            else
                setElementBoundsPx(itemIcon, 35, 5.5, 26, 26)
            end
            local first = row.items[1]
            setVisible(cell:getAttribute("groupWarningText"), first ~= nil and first.hasMatchingVehicle == false)
        elseif itemIcon ~= nil then
            setItemImage(itemIcon, row.iconFilename, row.iconTile)
            if row.iconFilename ~= nil then
                itemIcon:setImageColor(nil, 1, 1, 1, 1)
            end
        end
        if groupNameText ~= nil then
            groupNameText:setText(row.name or "")
            groupNameText:setTextColor(unpack(COLOR_NORMAL))
        end
        if groupQtyText ~= nil then
            groupQtyText:setText(row.quantityText or "-")
            groupQtyText:setTextColor(unpack(COLOR_NORMAL))
        end
        if groupPriceText ~= nil then
            if not row.hasPricedItem then
                groupPriceText:setText("-")
                groupPriceText:setTextColor(unpack(COLOR_MUTED))
            else
                groupPriceText:setText(formatMoneyValue(row.sellPrice))
                local color = (tonumber(row.sellPrice) or 0) < 0 and COLOR_NEGATIVE or COLOR_NORMAL
                groupPriceText:setTextColor(unpack(color))
            end
        end
        populateExpandButton(cell, spec, row)
        return true
    end

    local itemNameText = cell:getAttribute("itemNameText")
    local itemLocationText = cell:getAttribute("itemLocationText")
    local itemPriceText = cell:getAttribute("itemPriceText")

    if itemIcon ~= nil then
        setItemImage(itemIcon, row.iconFilename, row.iconTile)
        if row.iconFilename ~= nil then
            itemIcon:setImageColor(nil, 1, 1, 1, 1)
        end
    end

    if itemNameText ~= nil then
        -- A nested row stands outside its group: a canister names its fluid.
        itemNameText:setText(spec.key == "tools" and row.isNested and ADS_Inventory.getItemTitle(row) or row.name or "")
        itemNameText:setTextColor(unpack(COLOR_NORMAL))
    end

    local isInUse = row.location == ADS_Inventory.LOCATION.CONNECTED or row.location == ADS_Inventory.LOCATION.HANDS
    setValue(itemLocationText, row.placeText, isInUse and COLOR_IN_USE or row.isStorage and COLOR_MUTED or nil)
    setValue(cell:getAttribute("itemDistanceText"), formatDistance(row))

    if itemPriceText ~= nil then
        if row.isStorage then
            itemPriceText:setText("-")
            itemPriceText:setTextColor(unpack(COLOR_MUTED))
        else
            itemPriceText:setText(formatMoneyValue(row.sellPrice))
            local color = (tonumber(row.sellPrice) or 0) < 0 and COLOR_NEGATIVE or COLOR_NORMAL
            itemPriceText:setTextColor(unpack(color))
        end
    end

    if spec.key == "tools" then
        -- Consumables and parts lie in tools too.
        setValue(cell:getAttribute("itemPurposeText"), row.purposeText or row.classText or row.statusText)
        populateMeterCell(cell, cell:getAttribute("itemContentsText"), row.detailText or row.quantityText, row.contents)
        populateExpandButton(cell, spec, row)
    elseif spec.key == "consumables" then
        local itemClassText = cell:getAttribute("itemClassText")
        local itemQtyText = cell:getAttribute("itemQtyText")
        local chipsApplied = applyBadgePair(cell, row.badges)
        if itemClassText ~= nil then
            itemClassText:setVisible(not chipsApplied)
            itemClassText:setText(row.classText or "-")
            local color = row.classColor or COLOR_NORMAL
            itemClassText:setTextColor(color[1], color[2], color[3], color[4] or 1)
        end
        populateMeterCell(cell, itemQtyText, row.quantityText, row.contents)
    elseif spec.key == "parts" then
        local itemStatusText = cell:getAttribute("itemStatusText")
        local chipsApplied = applyBadgePair(cell, row.badges)
        if itemStatusText ~= nil then
            itemStatusText:setVisible(not chipsApplied)
            itemStatusText:setText(row.statusText or "-")
            local color = row.isReserved and COLOR_WARNING or (row.statusColor or COLOR_NORMAL)
            itemStatusText:setTextColor(color[1], color[2], color[3], color[4] or 1)
        end
        setValue(cell:getAttribute("itemQtyText"), row.quantityText)
    end

    return true
end

function M.onListSelectionChanged(frame, list, index)
    local spec = getSpecByList(frame, list)
    if spec == nil then
        return false
    end

    local row = getRowsByCategory(frame, spec.key)[index]
    frame.invSelectedIndex[spec.key] = index
    frame.invSelectedUniqueId[spec.key] = row ~= nil and row.uniqueId or nil

    if not frame.invReloading then
        frame.invSelectedCategory = spec.key
        M.updateDetailsPanel(frame)
        frame:updateActionButtons()
    end

    return true
end

-- ==========================================================
--                         ACTIONS
-- ==========================================================

function M.onClickCategory(frame, button)
    if frame == nil or button == nil or button.name == nil then
        return
    end
    local spec = getSpecByKey(button.name)
    if spec == nil or frame.invActiveCategory == spec.key then
        return
    end

    frame.invActiveCategory = spec.key
    frame:playSample(GuiSoundPlayer.SOUND_SAMPLES.CLICK)
    M.applyActiveCategoryView(frame)
    frame:updateActionButtons()
end

function M.toggleRow(frame, category, row)
    local spec = getSpecByKey(category)
    if frame == nil or spec == nil or row == nil or row.expandKey == nil then
        return
    end
    local nextExpanded = not (frame.invExpandedGroups[row.expandKey] == true)
    frame.invExpandedGroups[row.expandKey] = nextExpanded

    if not nextExpanded then
        frame.invSelectedUniqueId[category] = row.uniqueId
    end

    if frame.playSample ~= nil and GuiSoundPlayer ~= nil and GuiSoundPlayer.SOUND_SAMPLES ~= nil then
        frame:playSample(GuiSoundPlayer.SOUND_SAMPLES.CLICK)
    end

    frame.invReloading = true
    refreshList(frame, spec)
    frame.invReloading = false
    frame.invSelectedCategory = category
    M.updateDetailsPanel(frame)
    if frame.updateActionButtons ~= nil then
        frame:updateActionButtons()
    end
end

function M.onClickExpandRow(frame, element)
    if element ~= nil then
        M.toggleRow(frame, element.adsInvCategory, element.adsInvRow)
    end
end

function M.onClickRow(frame, list, index)
    local spec = getSpecByList(frame, list)
    if spec ~= nil then
        M.toggleRow(frame, spec.key, getRowsByCategory(frame, spec.key)[index])
    end
end

function M.onClickSortHeader(frame, element)
    local column = element ~= nil and element.name or nil
    if frame == nil or column == nil or column == "" then
        return
    end
    if frame.invRows == nil then
        M.resetState(frame)
    end

    local category = frame.invActiveCategory or "tools"
    if frame.invSortColumn[category] == column then
        frame.invSortAsc[category] = not frame.invSortAsc[category]
    else
        frame.invSortColumn[category] = column
        frame.invSortAsc[category] = true
    end

    if frame.playSample ~= nil and GuiSoundPlayer ~= nil and GuiSoundPlayer.SOUND_SAMPLES ~= nil then
        frame:playSample(GuiSoundPlayer.SOUND_SAMPLES.CLICK)
    end

    frame.invReloading = true
    refreshList(frame, getSpecByKey(category))
    frame.invReloading = false

    updateSortHeaders(frame)
    M.updateDetailsPanel(frame)
    if frame.updateActionButtons ~= nil then
        frame:updateActionButtons()
    end
end

function M.onClickOnMap(frame, element)
    local vehicle = getMapVehicle(element ~= nil and element.adsInvRow or nil)
    if vehicle ~= nil then
        frame:showVehicleOnMap(vehicle)
    end
end

function M.onClickTeleport(frame, element)
    local row = element ~= nil and element.adsInvRow or nil
    if row == nil or row.object == nil or ADS_InventoryActionEvent == nil then
        return
    end
    local mission = g_currentMission
    local farmId = mission ~= nil and mission:getFarmId() or nil
    if ADS_Inventory == nil or not ADS_Inventory.canTeleport(row.object, farmId) then
        return
    end

    local message = string.format(
        g_i18n:getText("ads_ingame_menu_inv_teleport_confirm"),
        row.name or ""
    )

    frame.pendingTeleportObject = row.object
    YesNoDialog.show(
        M.onTeleportConfirmed,
        frame,
        message,
        g_i18n:getText("ads_ingame_menu_inv_teleport")
    )
end

function M.onTeleportConfirmed(frame, yes)
    local object = frame.pendingTeleportObject
    frame.pendingTeleportObject = nil
    if not yes or object == nil or object.isDeleted or ADS_InventoryActionEvent == nil then
        return
    end

    local mission = g_currentMission
    local farmId = mission ~= nil and mission:getFarmId() or nil
    if ADS_Inventory == nil or not ADS_Inventory.canTeleport(object, farmId) then
        return
    end

    if ADS_InventoryActionEvent.send(ADS_InventoryActionEvent.ACTION.TELEPORT, object) then
        frame:playSample(GuiSoundPlayer.SOUND_SAMPLES.CLICK)
        M.reload(frame)
        frame:updateActionButtons()
    end
end

-- A remote response can arrive after a new selection or after leaving the
-- page. Keep only the latest request and no reference to a sold object.
local function requestSale(frame, object, name, signature)
    local event = ADS_InventoryActionEvent
    saleRequestId = (saleRequestId + 1) % 65536
    saleRequest = {frame = frame, name = name, changed = signature ~= nil}
    local sent, offer = event.send(event.ACTION.QUOTED_SALE, object, saleRequestId, signature)
    if offer ~= nil then
        M.onSaleQuote(saleRequestId, object, offer)
    elseif not sent or g_server ~= nil then
        saleRequest = nil
    end
    return sent
end

function M.onClickSell(frame, element)
    local row = element ~= nil and element.adsInvRow or nil
    if row == nil or row.object == nil or ADS_Inventory == nil or ADS_InventoryActionEvent == nil
        or not ADS_Inventory.canLocalPlayerSell(row.object) then
        return
    end
    requestSale(frame, row.object, row.name, nil)
end

function M.onSaleQuote(requestId, object, quote)
    local request = saleRequest
    if request == nil or requestId ~= saleRequestId then return end
    saleRequest = nil
    local frame = request.frame
    if frame.isPageOpen == false or frame.pendingTeleportObject ~= nil
        or (frame.getCurrentSubCategory ~= nil and frame:getCurrentSubCategory() ~= ADS_InGameMenuFrame.SUB_CATEGORY.INVENTORY)
        or not ADS_Inventory.canLocalPlayerSell(object) then
        return
    end

    local name = request.name or ""
    if request.changed then M.reload(frame) end
    if quote.drumLabel ~= nil then
        name = getTextSafe(quote.drumLabel, getTextSafe("ads_infohud_pallet_barrels", "Pallet of Drums"))
        if quote.liters > 0 then name = name .. " (" .. formatLiters(quote.liters) .. ")" end
    end
    local message
    local title = "ads_ingame_menu_inv_sell"
    if quote.wasteOnly then
        title = "ads_disposal_confirm"
        local key = ADS_Inventory.takesWasteContainer(quote) and "ads_ingame_menu_inv_waste_take_confirm"
            or "ads_ingame_menu_inv_waste_confirm"
        message = string.format(g_i18n:getText(key), name, formatMoneyValue(quote.payout))
    elseif quote.payout < 0 then
        message = string.format(
            g_i18n:getText("ads_ingame_menu_inv_dispose_fee_confirm"),
            name,
            formatMoneyValue(math.abs(quote.payout))
        )
    elseif quote.payout == 0 then
        message = string.format(
            g_i18n:getText("ads_ingame_menu_inv_dispose_free_confirm"),
            name
        )
    else
        message = string.format(
            g_i18n:getText("ads_ingame_menu_inv_sell_confirm"),
            name,
            formatMoneyValue(quote.payout)
        )
    end

    local wasteOil = object.adsWasteOilDelivery
    if wasteOil ~= nil and wasteOil.liters > 0 then
        message = message .. "\n\n" .. string.format(g_i18n:getText("ads_wo8_sell_oil"), ADS_Units.volume(wasteOil.liters, 1))
    end

    if request.changed then
        message = g_i18n:getText("ads_ingame_menu_inv_quote_changed") .. "\n\n" .. message
    end
    frame.pendingSale = {object = object, name = request.name, signature = quote.signature}
    YesNoDialog.show(
        M.onSellConfirmed,
        frame,
        message,
        g_i18n:getText(title)
    )
end

function M.onSellConfirmed(frame, yes)
    local sale = frame.pendingSale
    local object = sale ~= nil and sale.object or nil
    frame.pendingSale = nil
    if not yes or object == nil or object.isDeleted or ADS_InventoryActionEvent == nil then
        return
    end

    if requestSale(frame, object, sale.name, sale.signature) then
        frame:updateBalanceDisplay()
        M.reload(frame)
        frame:updateActionButtons()
    end
end

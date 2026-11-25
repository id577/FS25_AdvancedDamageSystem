-- ==========================================================
--                     INVENTORY PAGE
-- ==========================================================
-- Controller for the Inventory sub-category in ADS_InGameMenuFrame
-- (workshop-style category buttons on the left, one table on the right).

ADS_InventoryPage = ADS_InventoryPage or {}

local M = ADS_InventoryPage

M.ROW_TELEPORT_ICON = "images/icons/inventory/teleport.dds"
M.ROW_SELL_ICON = "images/icons/workshop/own_plan_sell.dds"
M.ROW_EXPAND_ICON = "images/icons/workshop/workshop_expand.dds"
M.ROW_COLLAPSE_ICON = "images/icons/workshop/workshop_collapse.dds"

local LIST_SPECS = {
    {
        key = "tools",
        sectionField = "invToolsSection",
        listField = "invToolsList",
        headerField = "invToolsHeader",
        sliderField = "invToolsSliderBox",
        navButtonField = "invNavToolsButton",
        navSelectionField = "invNavToolsSelection",
        navIconField = "invNavToolsIcon",
        navTextField = "invNavToolsText",
        navIcon = "images/icons/workshop/workshop_repair.dds",
        titleKey = "ads_ingame_menu_inv_section_tools",
        emptyKey = "ads_ingame_menu_inv_empty_tools"
    },
    {
        key = "consumables",
        sectionField = "invConsumablesSection",
        listField = "invConsumablesList",
        headerField = "invConsumablesHeader",
        sliderField = "invConsumablesSliderBox",
        navButtonField = "invNavConsumablesButton",
        navSelectionField = "invNavConsumablesSelection",
        navIconField = "invNavConsumablesIcon",
        navTextField = "invNavConsumablesText",
        navIcon = "images/icons/workshop/workshop_consumables.dds",
        titleKey = "ads_ingame_menu_inv_section_consumables",
        emptyKey = "ads_ingame_menu_inv_empty_consumables"
    },
    {
        key = "parts",
        sectionField = "invPartsSection",
        listField = "invPartsList",
        headerField = "invPartsHeader",
        sliderField = "invPartsSliderBox",
        navButtonField = "invNavPartsButton",
        navSelectionField = "invNavPartsSelection",
        navIconField = "invNavPartsIcon",
        navTextField = "invNavPartsText",
        navIcon = "images/icons/workshop/workshop_components.dds",
        titleKey = "ads_ingame_menu_inv_section_parts",
        emptyKey = "ads_ingame_menu_inv_empty_parts"
    }
}

-- 11 visible rows inside 456px list (11 * 37px + 10 * 4px spacing = 447px).
local VISIBLE_ROWS = 11

local CHIP_COLUMN_CENTER_X = 417
local CHIP_Y = 11
local CHIP_HEIGHT = 14
local CHIP_PAIR_GAP = 6

local COLOR_NAV_ACTIVE = { 0.02, 0.02, 0.02, 1 }
local COLOR_NAV_INACTIVE = { 0.86, 0.86, 0.86, 1 }
local COLOR_NORMAL = { 1, 1, 1, 1 }
local COLOR_MUTED = { 0.65, 0.65, 0.65, 1 }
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
    if category == "consumables" then
        return frame.invConsumablesDisplayRows or {}
    end
    return frame.invRows[category] or {}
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

local function restoreListSelection(list, rows, targetUniqueId)
    if list == nil then
        return 1
    end
    list:reloadData()
    return selectTargetInList(list, rows, targetUniqueId)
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
        return compareDirectional(safeLower(a.locationText), safeLower(b.locationText), ascending)
    elseif column == "price" then
        local pa = a.isStorage and -math.huge or (tonumber(a.sellPrice) or 0)
        local pb = b.isStorage and -math.huge or (tonumber(b.sellPrice) or 0)
        return compareDirectional(pa, pb, ascending)
    elseif column == "detail" then
        return compareDirectional(safeLower(a.detailText), safeLower(b.detailText), ascending)
    elseif column == "class" then
        return compareDirectional(safeLower(extractBadgeText(a, a.classText)), safeLower(extractBadgeText(b, b.classText)), ascending)
    elseif column == "status" then
        return compareDirectional(safeLower(extractBadgeText(a, a.statusText)), safeLower(extractBadgeText(b, b.statusText)), ascending)
    elseif column == "vehicle" then
        return compareDirectional(safeLower(a.vehicleLabel), safeLower(b.vehicleLabel), ascending)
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
    local rounded = math.floor((tonumber(value) or 0) * 10 + 0.5) / 10
    local numberText = (rounded == math.floor(rounded))
        and string.format("%d", rounded)
        or string.format("%.1f", rounded)
    local unitText = (unit == "liters")
        and getTextSafe("unit_literShort", "l")
        or getTextSafe("ads_ingame_menu_inv_pcs", "pcs")
    return string.format("%s %s", numberText, unitText)
end

function M.buildConsumableDisplayRows(items, expandedGroups, sortColumn, sortAsc)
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
        M.sortRows(group.items, col, asc)
        local isExpanded = expandedGroups ~= nil and expandedGroups[group.groupKey] == true
        displayRows[#displayRows + 1] = {
            uniqueId = "group:consumables:" .. tostring(group.groupKey),
            category = "consumables",
            isGroup = true,
            expanded = isExpanded,
            groupKey = group.groupKey,
            name = string.format("%s (%d)", group.groupName, #group.items),
            groupTitle = group.groupName,
            itemCount = #group.items,
            iconFilename = group.iconFilename,
            quantityValue = group.totalQuantity,
            quantityUnit = group.quantityUnit,
            quantityText = M.formatGroupQuantity(group.totalQuantity, group.quantityUnit),
            sellPrice = group.hasPricedItem and group.totalSellPrice or nil,
            hasPricedItem = group.hasPricedItem
        }
        if isExpanded then
            for _, child in ipairs(group.items) do
                displayRows[#displayRows + 1] = child
            end
        end
    end

    return displayRows
end

-- ==========================================================
--                         LIFECYCLE
-- ==========================================================

function M.resetState(frame)
    if frame == nil then
        return
    end
    frame.invRows = { tools = {}, consumables = {}, parts = {} }
    frame.invConsumablesDisplayRows = {}
    frame.invExpandedConsumableGroups = {}
    frame.invSelectedIndex = { tools = 1, consumables = 1, parts = 1 }
    frame.invSelectedUniqueId = { tools = nil, consumables = nil, parts = nil }
    frame.invSortColumn = { tools = "name", consumables = "name", parts = "name" }
    frame.invSortAsc = { tools = true, consumables = true, parts = true }
    frame.invActiveCategory = "tools"
    frame.invSelectedCategory = nil
    frame.invReloading = false
    frame.pendingTeleportObject = nil
    frame.pendingSellObject = nil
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
end

function M.onFrameClose(frame)
    if frame == nil then
        return
    end
    for _, spec in ipairs(LIST_SPECS) do
        local list = frame[spec.listField]
        if list ~= nil then
            list.selectedIndex = 1
        end
    end
    frame.invSelectedIndex = { tools = 1, consumables = 1, parts = 1 }
    frame.pendingTeleportObject = nil
    frame.pendingSellObject = nil
end

function M.hasSelection(frame)
    return M.getSelectedRow(frame) ~= nil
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
        local isActive = spec.key == activeKey
        local rows = frame.invRows ~= nil and frame.invRows[spec.key] or {}
        local navButton = frame[spec.navButtonField]
        local navSelection = frame[spec.navSelectionField]
        local navIcon = frame[spec.navIconField]
        local navText = frame[spec.navTextField]

        if navSelection ~= nil then
            navSelection:setVisible(isActive)
        end
        if navText ~= nil then
            navText:setText(string.format("%s (%d)", g_i18n:getText(spec.titleKey), #rows))
            local textColor = isActive and COLOR_NAV_ACTIVE or COLOR_NAV_INACTIVE
            navText:setTextColor(textColor[1], textColor[2], textColor[3], textColor[4])
        end
        if navIcon ~= nil and navIcon.setImageColor ~= nil then
            local iconColor = isActive and COLOR_NAV_ACTIVE or COLOR_NAV_INACTIVE
            navIcon:setImageColor(nil, iconColor[1], iconColor[2], iconColor[3], iconColor[4])
        end
        if navButton ~= nil and navButton.setSelected ~= nil then
            navButton:setSelected(isActive)
        end
    end
end

function M.applyActiveCategoryView(frame)
    if frame == nil then
        return
    end

    local invRows = frame.invRows or {}
    local totalItems = #(invRows.tools or {}) + #(invRows.consumables or {}) + #(invRows.parts or {})
    if totalItems == 0 then
        if frame.invNavContainer ~= nil then
            frame.invNavContainer:setVisible(false)
        end
        if frame.invTableArea ~= nil then
            frame.invTableArea:setVisible(false)
        end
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
        if frame.inventoryTableFooter ~= nil then
            frame.inventoryTableFooter:setVisible(false)
        end
        frame.invSelectedCategory = nil
        M.updateDetailsPanel(frame)
        return
    end

    if frame.invNavContainer ~= nil then
        frame.invNavContainer:setVisible(true)
    end
    if frame.invTableArea ~= nil then
        frame.invTableArea:setVisible(true)
    end
    if frame.inventoryEmptyAllText ~= nil then
        frame.inventoryEmptyAllText:setVisible(false)
    end

    local activeSpec = getSpecByKey(frame.invActiveCategory) or LIST_SPECS[1]
    frame.invActiveCategory = activeSpec.key

    M.updateNavButtons(frame)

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
            sliderEl:setVisible(showSection and (displayCount > VISIBLE_ROWS))
        end
        if showSection and sectionEl ~= nil and sectionEl.updateAbsolutePosition ~= nil then
            sectionEl:updateAbsolutePosition()
        end
    end

    local activeRows = frame.invRows ~= nil and frame.invRows[activeSpec.key] or {}
    if frame.inventoryEmptyTableText ~= nil then
        frame.inventoryEmptyTableText:setVisible(#activeRows == 0)
        frame.inventoryEmptyTableText:setText(g_i18n:getText(activeSpec.emptyKey))
    end
    if frame.inventoryTableFooter ~= nil then
        frame.inventoryTableFooter:setVisible(#activeRows > 0)
    end

    frame.invSelectedCategory = (#activeRows > 0) and activeSpec.key or nil
    M.updateDetailsPanel(frame)
end

local function refreshConsumablesList(frame)
    local rawRows = (frame.invRows and frame.invRows.consumables) or {}
    local sortCol = frame.invSortColumn ~= nil and frame.invSortColumn.consumables or "name"
    local sortAsc = frame.invSortAsc == nil or frame.invSortAsc.consumables ~= false
    frame.invConsumablesDisplayRows = M.buildConsumableDisplayRows(
        rawRows,
        frame.invExpandedConsumableGroups,
        sortCol,
        sortAsc
    )
    local spec = getSpecByKey("consumables")
    local listEl = spec ~= nil and frame[spec.listField] or nil
    local displayRows = frame.invConsumablesDisplayRows
    local index = reloadListWithTemplates(listEl, displayRows, frame.invSelectedUniqueId.consumables)
    frame.invSelectedIndex.consumables = index
    frame.invSelectedUniqueId.consumables = displayRows[index] ~= nil and displayRows[index].uniqueId or nil
    if spec ~= nil and frame[spec.sliderField] ~= nil and frame.invActiveCategory == "consumables" then
        frame[spec.sliderField]:setVisible(#rawRows > 0 and (#displayRows > VISIBLE_ROWS))
    end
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

    for _, spec in ipairs(LIST_SPECS) do
        if spec.key == "consumables" then
            refreshConsumablesList(frame)
        else
            local rows = frame.invRows[spec.key] or {}
            local sortCol = frame.invSortColumn ~= nil and frame.invSortColumn[spec.key] or "name"
            local sortAsc = frame.invSortAsc == nil or frame.invSortAsc[spec.key] ~= false
            M.sortRows(rows, sortCol, sortAsc)
            local listEl = frame[spec.listField]
            local index = restoreListSelection(listEl, rows, frame.invSelectedUniqueId[spec.key])
            frame.invSelectedIndex[spec.key] = index
            frame.invSelectedUniqueId[spec.key] = rows[index] ~= nil and rows[index].uniqueId or nil
        end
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

function M.updateDetailsPanel(frame)
    if frame == nil then
        return
    end

    local row = M.getSelectedRow(frame)
    frame:clearDetailElements()

    if frame.detailBox ~= nil then
        frame.detailBox:setVisible(row ~= nil)
    end
    if row == nil then
        return
    end

    if frame.itemDetailsImage ~= nil then
        setItemImage(frame.itemDetailsImage, row.imageFilename)
    end

    if frame.itemDetailsName ~= nil then
        local title = row.name or ""
        if row.locationText ~= nil and row.locationText ~= "" then
            title = string.format("%s  (%s)", title, row.locationText)
        end
        frame.itemDetailsName:setText(title)
    end

    if frame.itemDetailsMap ~= nil then
        if row.worldX ~= nil and row.worldZ ~= nil then
            frame.itemDetailsMap:setVisible(true)
            frame.itemDetailsMap:setCenterToWorldPosition(row.worldX, row.worldZ)
            frame.itemDetailsMap:setMapZoom(7)
            frame.itemDetailsMap:setMapAlpha(1)
        else
            frame.itemDetailsMap:setVisible(false)
        end
    end

    if frame.attributesLayout == nil or frame.valueTemplate == nil or row.isStorage then
        return
    end

    local element = frame.valueTemplate:clone(frame.attributesLayout)
    table.insert(frame.elementCache, element)

    local iconElement = element:getDescendantByName("icon")
    local textElement = element:getDescendantByName("text")
    if textElement ~= nil then
        textElement:setText(formatMoneyValue(row.sellPrice))
    end
    element:setVisible(true)
    if iconElement ~= nil and textElement ~= nil then
        element:setSize(textElement.size[1] + iconElement.size[1] + 0.0025, textElement.size[2])
    end
    frame.attributesLayout:invalidateLayout()
end

-- ==========================================================
--                    LIST DATA & DELEGATE
-- ==========================================================

function M.getCellTypeForItemInSection(frame, list, index)
    local spec = getSpecByList(frame, list)
    if spec == nil then
        return nil
    end
    if spec.key == "consumables" then
        local row = getRowsByCategory(frame, "consumables")[index]
        if row ~= nil and row.isGroup then
            return "invConsumablesGroupTemplate"
        end
        return "invConsumablesItemTemplate"
    elseif spec.key == "tools" then
        return "invToolsTemplate"
    elseif spec.key == "parts" then
        return "invPartsTemplate"
    end
    return nil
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

    if spec.key == "consumables" and row.isGroup then
        local groupNameText = cell:getAttribute("groupNameText")
        local groupQtyText = cell:getAttribute("groupQtyText")
        local groupLocationText = cell:getAttribute("groupLocationText")
        local groupPriceText = cell:getAttribute("groupPriceText")
        local expandButton = cell:getAttribute("expandButton")
        local expandIcon = cell:getAttribute("expandIcon")

        if itemIcon ~= nil then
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
        if groupLocationText ~= nil then
            groupLocationText:setText("-")
            groupLocationText:setTextColor(unpack(COLOR_MUTED))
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
        if expandButton ~= nil then
            expandButton.adsInvGroupKey = row.groupKey
        end
        if expandIcon ~= nil then
            expandIcon:setImageFilename(modDir .. (row.expanded and M.ROW_COLLAPSE_ICON or M.ROW_EXPAND_ICON))
        end
        return true
    end

    local itemNameText = cell:getAttribute("itemNameText")
    local itemLocationText = cell:getAttribute("itemLocationText")
    local itemPriceText = cell:getAttribute("itemPriceText")
    local teleportButton = cell:getAttribute("teleportButton")
    local teleportIcon = cell:getAttribute("teleportIcon")
    local sellButton = cell:getAttribute("sellButton")
    local sellIcon = cell:getAttribute("sellIcon")

    if itemIcon ~= nil then
        setItemImage(itemIcon, row.iconFilename, row.iconTile)
        if row.iconFilename ~= nil then
            itemIcon:setImageColor(nil, 1, 1, 1, 1)
        end
    end

    if itemNameText ~= nil then
        itemNameText:setText(row.name or "")
        itemNameText:setTextColor(unpack(COLOR_NORMAL))
    end

    if itemLocationText ~= nil then
        itemLocationText:setText(row.locationText or "")
        itemLocationText:setTextColor(unpack(row.isStorage and COLOR_MUTED or COLOR_NORMAL))
    end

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
        local itemDetailText = cell:getAttribute("itemDetailText")
        if itemDetailText ~= nil then
            itemDetailText:setText(row.detailText or "-")
            itemDetailText:setTextColor(unpack(COLOR_MUTED))
        end
        if teleportButton ~= nil then
            teleportButton.adsInvRow = row
            teleportButton:setDisabled(not row.canTeleport)
            if teleportIcon ~= nil then
                teleportIcon:setImageFilename(modDir .. M.ROW_TELEPORT_ICON)
            end
        end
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
        if itemQtyText ~= nil then
            itemQtyText:setText(row.quantityText or "-")
            itemQtyText:setTextColor(unpack(COLOR_NORMAL))
        end
    elseif spec.key == "parts" then
        local itemVehicleText = cell:getAttribute("itemVehicleText")
        local itemStatusText = cell:getAttribute("itemStatusText")
        local chipsApplied = applyBadgePair(cell, row.badges)
        if itemStatusText ~= nil then
            itemStatusText:setVisible(not chipsApplied)
            itemStatusText:setText(row.statusText or "-")
            local color = row.isReserved and COLOR_WARNING or (row.statusColor or COLOR_NORMAL)
            itemStatusText:setTextColor(color[1], color[2], color[3], color[4] or 1)
        end
        if itemVehicleText ~= nil then
            local label = row.vehicleLabel or "-"
            if row.hasMatchingVehicle == false and label ~= "-" then
                label = label .. " (!)"
                itemVehicleText:setTextColor(unpack(COLOR_WARNING))
            else
                itemVehicleText:setTextColor(unpack(COLOR_NORMAL))
            end
            itemVehicleText:setText(label)
        end
    end

    if sellButton ~= nil then
        sellButton.adsInvRow = row
        local canSell = not row.isStorage and row.object ~= nil
            and ADS_Inventory ~= nil and ADS_Inventory.canLocalPlayerSell(row.object)
        sellButton:setDisabled(not canSell)
        if sellIcon ~= nil then
            sellIcon:setImageFilename(modDir .. M.ROW_SELL_ICON)
        end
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

function M.toggleConsumableGroup(frame, groupKey)
    if frame == nil or groupKey == nil or groupKey == "" then
        return
    end
    frame.invExpandedConsumableGroups = frame.invExpandedConsumableGroups or {}
    local nextExpanded = not (frame.invExpandedConsumableGroups[groupKey] == true)
    frame.invExpandedConsumableGroups[groupKey] = nextExpanded

    if not nextExpanded then
        frame.invSelectedUniqueId.consumables = "group:consumables:" .. tostring(groupKey)
    end

    if frame.playSample ~= nil and GuiSoundPlayer ~= nil and GuiSoundPlayer.SOUND_SAMPLES ~= nil then
        frame:playSample(GuiSoundPlayer.SOUND_SAMPLES.CLICK)
    end

    frame.invReloading = true
    refreshConsumablesList(frame)
    frame.invReloading = false
    frame.invSelectedCategory = "consumables"
    M.updateDetailsPanel(frame)
    if frame.updateActionButtons ~= nil then
        frame:updateActionButtons()
    end
end

function M.onClickExpandGroup(frame, element)
    local groupKey = element ~= nil and element.adsInvGroupKey or nil
    M.toggleConsumableGroup(frame, groupKey)
end

function M.onClickConsumablesRow(frame, list, index)
    if frame == nil or list ~= frame.invConsumablesList then
        return
    end
    local row = getRowsByCategory(frame, "consumables")[index]
    if row ~= nil and row.isGroup and row.groupKey ~= nil then
        M.toggleConsumableGroup(frame, row.groupKey)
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

    if category == "consumables" then
        frame.invReloading = true
        refreshConsumablesList(frame)
        frame.invReloading = false
    else
        local rows = frame.invRows[category] or {}
        M.sortRows(rows, frame.invSortColumn[category], frame.invSortAsc[category])

        local spec = getSpecByKey(category)
        if spec ~= nil then
            local index = restoreListSelection(frame[spec.listField], rows, frame.invSelectedUniqueId[category])
            frame.invSelectedIndex[category] = index
            frame.invSelectedUniqueId[category] = rows[index] ~= nil and rows[index].uniqueId or nil
        end
    end

    M.updateDetailsPanel(frame)
    if frame.updateActionButtons ~= nil then
        frame:updateActionButtons()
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

function M.onClickSell(frame, element)
    local row = element ~= nil and element.adsInvRow or nil
    if row == nil or row.object == nil or ADS_Inventory == nil
        or not ADS_Inventory.canLocalPlayerSell(row.object) then
        return
    end

    local quote = ADS_Inventory.getSellQuote(row.object)
    if quote == nil then
        return
    end

    local message
    if quote.payout < 0 then
        message = string.format(
            g_i18n:getText("ads_ingame_menu_inv_dispose_fee_confirm"),
            row.name or "",
            formatMoneyValue(math.abs(quote.payout))
        )
    elseif quote.payout == 0 then
        message = string.format(
            g_i18n:getText("ads_ingame_menu_inv_dispose_free_confirm"),
            row.name or ""
        )
    else
        message = string.format(
            g_i18n:getText("ads_ingame_menu_inv_sell_confirm"),
            row.name or "",
            formatMoneyValue(quote.payout)
        )
    end

    frame.pendingSellObject = row.object
    YesNoDialog.show(
        M.onSellConfirmed,
        frame,
        message,
        g_i18n:getText("ads_ingame_menu_inv_sell")
    )
end

function M.onSellConfirmed(frame, yes)
    local object = frame.pendingSellObject
    frame.pendingSellObject = nil
    if not yes or object == nil or object.isDeleted or ADS_InventoryActionEvent == nil then
        return
    end

    if ADS_InventoryActionEvent.send(ADS_InventoryActionEvent.ACTION.SELL, object) then
        frame:updateBalanceDisplay()
        M.reload(frame)
        frame:updateActionButtons()
    end
end

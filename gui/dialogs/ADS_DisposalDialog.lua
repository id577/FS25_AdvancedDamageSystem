-- ==========================================================
--  Dealer delivery and collection: one physical-item list with selected
--  rows highlighted. The opening item starts selected; bulk actions only add.
--  Prices, eligibility and settlement belong to ADS_UsedFluids. The dialog
--  keeps object references and the quote signature the player reviewed.
--  Collection losses are informational: the total already uses the worse
--  prices. An orange warning in the bottom panel explains dealer delivery.
--  Shared item-trade profiles also style ADS_PartsDialog.
-- ==========================================================

ADS_DisposalDialog = ADS_DisposalDialog or {}
local M = ADS_DisposalDialog
local dialogMt = Class(M, MessageDialog)
local modDirectory = g_currentModDirectory
local ICON_DIRECTORY = modDirectory .. "images/icons/workshop/"
local SUMMARY_ICONS = {totalIcon = "workshop_total_cost.dds", incomeIcon = "own_info_salary.dds",
    expenseIcon = "workshop_visit_charges.dds", lossIcon = "workshop_call_out.dds"}

local ROW_COLOR = {0.03, 0.03, 0.03, 1}
local SELECTED_COLOR = {0.1575, 0.1905, 0.0555, 1}
local DIALOG_WIDTH = 660
local SECTION_X = 20
local SECTION_WIDTH = 600
local LIST_WIDTH = 576
local LIST_SCROLL_WIDTH = 562
local ROW_STEP = 40
local ROW_SPACING = 3
local TITLE_HEIGHT = 32
local LIST_PADDING = 10 + TITLE_HEIGHT
local CATALOG_ROWS = 4
local SUMMARY_Y = 20
local SUMMARY_STEP = 31
local SECTION_GAP = 10
local BULK_HEIGHT = 76
local WARNING_HEIGHT = 60

-- ==========================================================
--                         HELPERS
-- ==========================================================

local function setBounds(element, x, y, width, height)
    local position = GuiUtils.getNormalizedScreenValues(string.format("%dpx %dpx", x, y))
    element:setPosition(position[1], position[2])
    if width ~= nil then
        local size = GuiUtils.getNormalizedScreenValues(string.format("%dpx %dpx", width, height))
        element:setSize(size[1], size[2])
    end
end

-- The panel is as high as its rows up to CATALOG_ROWS, then the list scrolls
-- and gives way to the scrollbar. Returns the top of the panel.
local function layoutCatalog(self, y)
    local rows = math.clamp(#self.catalog, 1, CATALOG_ROWS)
    local scrolls = #self.catalog > CATALOG_ROWS
    local listHeight = rows * ROW_STEP - ROW_SPACING
    local height = listHeight + LIST_PADDING
    setBounds(self.catalogSection, SECTION_X, y, SECTION_WIDTH, height)
    setBounds(self.catalogSurface, 2, 2, SECTION_WIDTH - 4, height - 4)
    setBounds(self.catalogTitle, 20, height - TITLE_HEIGHT)
    setBounds(self.catalogList, 12, 10, scrolls and LIST_SCROLL_WIDTH or LIST_WIDTH, listHeight)
    self.catalogSliderBox:setVisible(scrolls)
    return y + height
end

local function findItem(self, object)
    for _, item in ipairs(self.catalog) do
        if item.object == object then return item end
    end
    return nil
end

-- SmoothList can reserve space for its scrollbar inside the row. Preserve
-- the purchase Add button's right inset for both actions against the cell width,
-- keeping the price clear of the action buttons. Fluid rates sit under the
-- name so the compact window still leaves room for descriptive item names.
local function layoutRow(cell, hasDetail)
    local reference = GuiUtils.getNormalizedScreenValues("576px 0px")
    local offset = cell.size[1] - reference[1]
    for name, bounds in pairs({addButton = {476, 4}, removeButton = {516, 4}, itemPrice = {356, 0}}) do
        local position = GuiUtils.getNormalizedScreenValues(string.format("%dpx %dpx", bounds[1], bounds[2]))
        cell:getAttribute(name):setPosition(position[1] + offset, position[2])
    end
    local name = cell:getAttribute("itemName")
    setBounds(name, 52, hasDetail and 16 or 0)
    local size = GuiUtils.getNormalizedScreenValues(hasDetail and "288px 20px" or "288px 37px")
    name:setSize(size[1] + offset, size[2])
    local detail = cell:getAttribute("itemDetail")
    setBounds(detail, 52, 3)
    size = GuiUtils.getNormalizedScreenValues("288px 15px")
    detail:setSize(size[1] + offset, size[2])
end

-- ==========================================================
--                       REGISTRATION
-- ==========================================================

function M.register()
    local dialog = MessageDialog.new(nil, dialogMt)
    g_gui:loadGui(modDirectory .. "gui/dialogs/ADS_DisposalDialog.xml", "ADS_DisposalDialog", dialog)
    for id, filename in pairs(SUMMARY_ICONS) do
        dialog[id]:setImageFilename(ICON_DIRECTORY .. "summary/" .. filename)
    end
    rawset(M, "INSTANCE", dialog)
end

function M.show(data)
    if rawget(M, "INSTANCE") == nil then M.register() end
    local self = rawget(M, "INSTANCE")
    self.data = data
    self.catalog = data.items
    self.selected = {}
    self.requestPending = false
    if findItem(self, data.anchor) ~= nil then self.selected[data.anchor] = true end
    if data.selectAll then
        for _, item in ipairs(self.catalog) do self.selected[item.object] = true end
    end
    self.titleText:setText(data.title)
    self.contextText:setText(data.context)
    self.catalogList:setDataSource(self)
    self.catalogList:setDelegate(self)
    self:refresh()
    g_gui:showDialog("ADS_DisposalDialog")
end

-- ==========================================================
--                          CART
-- ==========================================================

function M:getSelection()
    local selection = {}
    for _, item in ipairs(self.catalog) do
        if self.selected[item.object] then selection[#selection + 1] = item.object end
    end
    return selection
end

function M:refresh()
    -- Refresh existing rows on cart changes, without admitting objects that
    -- arrived after opening. Invalid/moved items leave the cart visibly.
    local current = {}
    for _, item in ipairs(self.data.getItems()) do current[item.object] = item end
    local catalog = {}
    for _, item in ipairs(self.catalog) do
        if current[item.object] ~= nil then
            catalog[#catalog + 1] = current[item.object]
        else
            self.selected[item.object] = nil
        end
    end
    self.catalog = catalog
    self.orderLines = {}
    local remainingFluids, remainingParts = false, false
    for _, item in ipairs(self.catalog) do
        if self.selected[item.object] then
            self.orderLines[#self.orderLines + 1] = item
        elseif item.kind == "fluids" then
            remainingFluids = true
        else
            remainingParts = true
        end
    end
    self.quote = self.data.quoteSelection(self:getSelection())
    local summary = self.quote ~= nil and self.quote.summary or {}
    self.totalText:setText(summary.total or "-")
    self.incomeText:setText(summary.income or "-")
    self.expenseText:setText(summary.expense or "-")
    self.lossText:setText(summary.loss or "-")
    self.confirmButton:setDisabled(self.requestPending or #self.orderLines == 0 or self.quote == nil)
    self.addFluidsButton:setDisabled(self.requestPending or not remainingFluids)
    self.addPartsButton:setDisabled(self.requestPending or not remainingParts)
    self.addAllButton:setDisabled(self.requestPending or not (remainingFluids or remainingParts))
    self:layoutSections()
    self.catalogList:reloadData()
end

function M:layoutSections()
    local rows = {self.totalRow, self.expenseRow, self.incomeRow}
    local isPickup = self.data.isPickup == true
    self.lossRow:setVisible(isPickup)
    self.warningSurface:setVisible(isPickup)
    if isPickup then rows[#rows + 1] = self.lossRow end
    for index, row in ipairs(rows) do setBounds(row, 0, 4 + (index - 1) * SUMMARY_STEP) end
    local height = #rows * SUMMARY_STEP + 8
    local summaryY = SUMMARY_Y
    if isPickup then
        setBounds(self.warningSurface, SECTION_X, SUMMARY_Y, SECTION_WIDTH, WARNING_HEIGHT)
        summaryY = summaryY + WARNING_HEIGHT + SECTION_GAP
    end
    setBounds(self.summarySurface, SECTION_X, summaryY, SECTION_WIDTH, height)
    local y = summaryY + height + SECTION_GAP
    setBounds(self.bulkSection, SECTION_X, y, SECTION_WIDTH, BULK_HEIGHT)
    y = y + BULK_HEIGHT + SECTION_GAP
    y = layoutCatalog(self, y)
    setBounds(self.contextText, SECTION_X, y + 8)
    setBounds(self.titleText, SECTION_X, y + 28)
    -- The title of 34px, the frame and the button bar.
    self.layoutHeight = y + 163
    local size = GuiUtils.getNormalizedScreenValues(string.format("%dpx %dpx", DIALOG_WIDTH, self.layoutHeight))
    self.dialogElement:setSize(size[1], size[2])
end

function M:getNumberOfItemsInSection(list, section)
    return #self.catalog
end

function M:populateCellForItemInSection(list, section, index, cell)
    local item = self.catalog[index]
    if item == nil then return end
    local selected = self.selected[item.object] == true
    layoutRow(cell, item.detail ~= nil and item.detail ~= "")
    local color = selected and SELECTED_COLOR or ROW_COLOR
    cell:getAttribute("rowSurface").color = {color[1], color[2], color[3], color[4]}
    cell:getAttribute("itemIcon"):setImageFilename(item.icon)
    cell:getAttribute("itemName"):setText(item.name)
    cell:getAttribute("itemDetail"):setText(item.detail)
    cell:getAttribute("itemPrice"):setText(item.price)
    local addButton = cell:getAttribute("addButton")
    if addButton ~= nil then
        addButton:setVisible(not selected)
        addButton:setDisabled(self.requestPending)
        addButton.adsObject = not selected and item.object or nil
    end
    local removeButton = cell:getAttribute("removeButton")
    removeButton:setVisible(selected)
    removeButton:setDisabled(self.requestPending)
    removeButton.adsObject = selected and item.object or nil
    cell:getAttribute("removeIcon"):setImageFilename(ICON_DIRECTORY .. "workshop_cart.dds")
end

-- ==========================================================
--                         CALLBACKS
-- ==========================================================

function M:onClickAdd(button)
    local object = button ~= nil and button.adsObject or nil
    if self.requestPending or findItem(self, object) == nil then return end
    self.selected[object] = true
    self:refresh()
end

function M:onClickRemove(button)
    local object = button ~= nil and button.adsObject or nil
    if self.requestPending or object == nil or not self.selected[object] then return end
    self.selected[object] = nil
    self:refresh()
end

function M:addGroup(kind)
    if self.requestPending then return end
    for _, item in ipairs(self.catalog) do
        if kind == nil or item.kind == kind then self.selected[item.object] = true end
    end
    self:refresh()
end

function M:onClickAddFluids()
    self:addGroup("fluids")
end

function M:onClickAddParts()
    self:addGroup("parts")
end

function M:onClickAddAll()
    self:addGroup(nil)
end

function M:onClickClear()
    if self.requestPending then return end
    self.selected = {}
    self:refresh()
end

function M:onClickConfirm()
    if self.requestPending or self.quote == nil or #self.orderLines == 0 then return end
    local selection = self:getSelection()
    local quote = self.data.quoteSelection(selection)
    if quote == nil or quote.signature ~= self.quote.signature then
        self:refresh()
        InfoDialog.show(g_i18n:getText("ads_disposal_quote_changed"))
        return
    end
    local callback = self.data.callback
    self.requestPending = true
    self.confirmButton:setDisabled(true)
    self:close()
    callback(selection, quote.signature)
end

function M:onClickBack()
    self:close()
end

function M:onClose()
    self.data, self.quote = nil, nil
    self.catalog, self.orderLines, self.selected = {}, {}, {}
    self.requestPending = false
    M:superClass().onClose(self)
end

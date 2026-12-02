ADS_WorkOrderConfirmationDialog = {}
ADS_WorkOrderConfirmationDialog.INSTANCE = nil

local ADS_WorkOrderConfirmationDialog_mt = Class(
    ADS_WorkOrderConfirmationDialog,
    MessageDialog
)
local modDirectory = g_currentModDirectory
local workshopIconDirectory = modDirectory .. "images/icons/workshop/"

local function setImageFilename(element, filename)
    if element ~= nil and filename ~= nil and element.setImageFilename ~= nil then
        element:setImageFilename(filename)
    end
end

local function setupList(list, dialog)
    if list == nil then
        return
    end

    list:setDataSource(dialog)
    list:setDelegate(dialog)
    list:reloadData(true)
end

local function getInfoValue(infoData, index)
    local row = infoData ~= nil and infoData[index] or nil
    return row ~= nil and row.value or "-"
end

-- Pixel metrics of ADS_WorkOrderConfirmationDialog.xml. Both pages are laid
-- out from the bottom up in code: the start page stacks the toggle rows, the
-- summary, the procedure list, the section title, the divider, the question
-- and the header; the cancel page stacks the finance summary, the pending
-- list and the optional completed list the same way. Lists grow with their
-- rows up to a maximum and scroll beyond it, and the dialog height follows
-- the content.
-- Self-service orders add a separate compact hint below the summary.
-- Dealer handover optionally supplies a row-removal callback. Excluding a
-- row re-quotes the selection and totals without deleting physical objects.
local LAYOUT = {
    -- The XML height of the start list, the reference for the screen unit.
    START_LIST_XML_HEIGHT = 231,
    -- Everything above the content top: the dialog top and the button bar.
    DIALOG_FRAME_HEIGHT = 94,
    TOGGLE_BOTTOM = 13,
    TOGGLE_STEP = 34,
    TOGGLE_HEIGHT = 28,
    TOGGLE_GAP = 8,
    START_SUMMARY_BOTTOM = 20,
    SUMMARY_ROW_BOTTOM = 9,
    SUMMARY_ROW_STEP = 36,
    SUMMARY_PADDING = 12,
    SELF_SERVICE_HINT_HEIGHT = 64,
    SELF_SERVICE_HINT_GAP = 10,
    START_ROW_STEP = 45,
    START_MAX_ROWS = 5,
    CANCEL_FINANCE_BOTTOM = 20,
    CANCEL_FINANCE_HEIGHT = 97,
    CANCEL_ROW_STEP = 43,
    CANCEL_PENDING_MAX_ROWS = 5,
    CANCEL_COMPLETED_MAX_ROWS = 3,
    LIST_SPACING = 4,
    SECTION_GAP = 10,
    SECTION_TITLE_HEIGHT = 24,
    QUESTION_BELOW_DIVIDER = 20,
    TITLE_ABOVE_DIVIDER = 58,
    ICON_BELOW_TITLE = 4,
    ICON_HEIGHT = 52
}
local MAX_ORDER_OPTIONS = 3

local function getLocalizedOrFallback(key, fallback)
    if key ~= nil and g_i18n ~= nil and g_i18n.hasText ~= nil and g_i18n:hasText(key) then
        return g_i18n:getText(key)
    end
    return fallback
end

--- Option presentations for the start page, shared by every window that
--- starts a work order: the registered order options with their
--- availability for the given workshop context.
function ADS_WorkOrderConfirmationDialog.buildOptionPresentations(ctx, vehicle)
    local options = {}
    if ADS_Workshop == nil or ADS_Workshop.getOrderOptions == nil then
        return options
    end
    for _, definition in ipairs(ADS_Workshop.getOrderOptions()) do
        if #options >= MAX_ORDER_OPTIONS then
            break
        end
        if ADS_Workshop.isOrderOptionVisible(ctx, vehicle, definition.id) then
            local available, reason, reasonArgs = ADS_Workshop.checkOrderOption(
                ctx, vehicle, definition.id)
            options[#options + 1] = {
                id = definition.id,
                label = getLocalizedOrFallback(definition.labelKey, definition.id),
                description = getLocalizedOrFallback(definition.descriptionKey, ""),
                available = available,
                reason = not available and ADS_Workshop.formatReason(reason, reasonArgs) or nil
            }
        end
    end
    return options
end

function ADS_WorkOrderConfirmationDialog.register()
    local dialog = ADS_WorkOrderConfirmationDialog.new()
    g_gui:loadGui(
        modDirectory .. "gui/dialogs/workshop/ADS_WorkOrderConfirmationDialog.xml",
        "ADS_WorkOrderConfirmationDialog",
        dialog
    )
    dialog:loadIcons()
    dialog:captureLayout()
    ADS_WorkOrderConfirmationDialog.INSTANCE = dialog
end

function ADS_WorkOrderConfirmationDialog.new(target, customMt)
    local dialog = MessageDialog.new(
        target,
        customMt or ADS_WorkOrderConfirmationDialog_mt
    )
    dialog.mode = "start"
    dialog.startProcedureData = {}
    dialog.completedProcedureData = {}
    dialog.pendingProcedureData = {}
    dialog.confirmCallback = nil
    dialog.vehicle = nil
    dialog.resetServiceInterval = false
    dialog.orderOptions = {}
    dialog.selectedOrderOptions = {}
    dialog.requoteCallback = nil
    return dialog
end

function ADS_WorkOrderConfirmationDialog:loadIcons()
    setImageFilename(self.startHeaderIcon, workshopIconDirectory .. "workshop_work_order_start_confirm.dds")
    setImageFilename(self.cancelHeaderIcon, workshopIconDirectory .. "workshop_work_order_cancel_confirm.dds")
    setImageFilename(self.startTotalIcon, workshopIconDirectory .. "workshop_total_cost.dds")
    setImageFilename(self.startDurationIcon, workshopIconDirectory .. "workshop_work_time.dds")
    setImageFilename(self.startFinishIcon, workshopIconDirectory .. "workshop_finish_time.dds")
    setImageFilename(self.startWaitIcon, workshopIconDirectory .. "workshop_queue.dds")
    setImageFilename(self.chargedIcon, workshopIconDirectory .. "workshop_total_cost.dds")
    setImageFilename(self.refundIcon, workshopIconDirectory .. "workshop_cart.dds")
end

-- Remembers the screen unit of one layout pixel and the dialog width; the
-- XML start list is START_LIST_XML_HEIGHT pixels high.
function ADS_WorkOrderConfirmationDialog:captureLayout()
    local list = self.startProcedureList
    if list == nil or list.size == nil or self.dialogElement == nil then
        return
    end
    self.pixelUnitY = list.size[2] / LAYOUT.START_LIST_XML_HEIGHT
end

local function setPixelY(dialog, element, y)
    if element ~= nil and element.position ~= nil then
        element:setPosition(element.position[1], y * dialog.pixelUnitY)
    end
end

local function setPixelHeight(dialog, element, height)
    if element ~= nil and element.size ~= nil then
        element:setSize(element.size[1], height * dialog.pixelUnitY)
    end
end

local function getListHeight(rowCount, maxRows, rowStep)
    local visibleRows = math.clamp(rowCount, 1, maxRows)
    return visibleRows * rowStep - LAYOUT.LIST_SPACING
end

-- The header block above a divider: the divider, the question under it and
-- the title with its icon above it. Returns the content top.
local function layoutHeader(dialog, divider, question, title, icon, dividerY)
    setPixelY(dialog, divider, dividerY)
    setPixelY(dialog, question, dividerY - LAYOUT.QUESTION_BELOW_DIVIDER)
    local titleY = dividerY + LAYOUT.TITLE_ABOVE_DIVIDER
    setPixelY(dialog, title, titleY)
    setPixelY(dialog, icon, titleY - LAYOUT.ICON_BELOW_TITLE)
    return titleY - LAYOUT.ICON_BELOW_TITLE + LAYOUT.ICON_HEIGHT
end

local function setDialogContentHeight(dialog, contentTop)
    if dialog.dialogElement ~= nil and dialog.dialogElement.size ~= nil then
        dialog.dialogElement:setSize(
            dialog.dialogElement.size[1],
            (contentTop + LAYOUT.DIALOG_FRAME_HEIGHT) * dialog.pixelUnitY
        )
    end
end

-- Start page: toggles (top to bottom) under the summary, the list as high as
-- its rows, the header above it.
function ADS_WorkOrderConfirmationDialog:layoutStartPage(toggleRows)
    if self.pixelUnitY == nil then
        return
    end
    local toggleCount = #toggleRows
    for index, row in ipairs(toggleRows) do
        setPixelY(self, row, LAYOUT.TOGGLE_BOTTOM
            + (toggleCount - index) * LAYOUT.TOGGLE_STEP)
    end
    local summaryY = toggleCount > 0
        and (LAYOUT.TOGGLE_BOTTOM + toggleCount * LAYOUT.TOGGLE_STEP + LAYOUT.TOGGLE_GAP)
        or LAYOUT.START_SUMMARY_BOTTOM
    self.startSelfServiceHintSurface:setVisible(self.showSelfServiceHint == true)
    if self.showSelfServiceHint then
        setPixelY(self, self.startSelfServiceHintSurface, summaryY)
        setPixelHeight(self, self.startSelfServiceHintSurface, LAYOUT.SELF_SERVICE_HINT_HEIGHT)
        summaryY = summaryY + LAYOUT.SELF_SERVICE_HINT_HEIGHT + LAYOUT.SELF_SERVICE_HINT_GAP
    end
    setPixelY(self, self.startSummarySurface, summaryY)

    -- Summary rows from the bottom: finish time, the optional wait, duration,
    -- total.
    local summaryRows = {self.startFinishRow}
    if self.showWaitRow == true then
        summaryRows[#summaryRows + 1] = self.startWaitRow
    end
    summaryRows[#summaryRows + 1] = self.startDurationRow
    summaryRows[#summaryRows + 1] = self.startTotalRow
    for index, row in ipairs(summaryRows) do
        setPixelY(self, row, LAYOUT.SUMMARY_ROW_BOTTOM
            + (index - 1) * LAYOUT.SUMMARY_ROW_STEP)
    end
    if self.startWaitRow ~= nil then
        self.startWaitRow:setVisible(self.showWaitRow == true)
    end
    local summaryHeight = #summaryRows * LAYOUT.SUMMARY_ROW_STEP
        + LAYOUT.SUMMARY_PADDING
    setPixelHeight(self, self.startSummarySurface, summaryHeight)

    local listY = summaryY + summaryHeight + LAYOUT.SECTION_GAP
    local listHeight = getListHeight(#self.startProcedureData,
        LAYOUT.START_MAX_ROWS, LAYOUT.START_ROW_STEP)
    setPixelY(self, self.startProcedureList, listY)
    setPixelHeight(self, self.startProcedureList, listHeight)

    local sectionTitleY = listY + listHeight + LAYOUT.SECTION_GAP
    setPixelY(self, self.startSectionTitle, sectionTitleY)
    local contentTop = layoutHeader(self, self.startHeaderDivider,
        self.startQuestionText, self.startTitleElement, self.startHeaderIcon,
        sectionTitleY + LAYOUT.SECTION_TITLE_HEIGHT + LAYOUT.SECTION_GAP)
    setDialogContentHeight(self, contentTop)
end

-- Cancel page: the finance summary, the pending list and, only when work was
-- completed, the completed list with its title.
function ADS_WorkOrderConfirmationDialog:layoutCancelPage()
    if self.pixelUnitY == nil then
        return
    end
    setPixelY(self, self.cancelFinanceSurface, LAYOUT.CANCEL_FINANCE_BOTTOM)
    local pendingY = LAYOUT.CANCEL_FINANCE_BOTTOM + LAYOUT.CANCEL_FINANCE_HEIGHT
        + LAYOUT.SECTION_GAP
    local pendingHeight = getListHeight(#self.pendingProcedureData,
        LAYOUT.CANCEL_PENDING_MAX_ROWS, LAYOUT.CANCEL_ROW_STEP)
    setPixelY(self, self.pendingProcedureList, pendingY)
    setPixelHeight(self, self.pendingProcedureList, pendingHeight)
    local pendingTitleY = pendingY + pendingHeight + LAYOUT.SECTION_GAP
    setPixelY(self, self.cancelPendingTitle, pendingTitleY)
    local topTitleY = pendingTitleY

    local hasCompleted = #self.completedProcedureData > 0
    self.completedProcedureList:setVisible(hasCompleted)
    if self.cancelCompletedTitle ~= nil then
        self.cancelCompletedTitle:setVisible(hasCompleted)
    end
    if self.completedEmptyText ~= nil then
        self.completedEmptyText:setVisible(false)
    end
    if hasCompleted then
        local completedY = pendingTitleY + LAYOUT.SECTION_TITLE_HEIGHT + LAYOUT.SECTION_GAP
        local completedHeight = getListHeight(#self.completedProcedureData,
            LAYOUT.CANCEL_COMPLETED_MAX_ROWS, LAYOUT.CANCEL_ROW_STEP)
        setPixelY(self, self.completedProcedureList, completedY)
        setPixelHeight(self, self.completedProcedureList, completedHeight)
        topTitleY = completedY + completedHeight + LAYOUT.SECTION_GAP
        setPixelY(self, self.cancelCompletedTitle, topTitleY)
    end
    local contentTop = layoutHeader(self, self.cancelHeaderDivider,
        self.cancelQuestionText, self.cancelTitleElement, self.cancelHeaderIcon,
        topTitleY + LAYOUT.SECTION_TITLE_HEIGHT + LAYOUT.SECTION_GAP)
    setDialogContentHeight(self, contentTop)
end

-- The visible toggle rows of the start page from top to bottom: the service
-- interval question, then the order options.
function ADS_WorkOrderConfirmationDialog:getVisibleToggleRows()
    local rows = {}
    if self.resetServiceIntervalRow ~= nil and self.showResetServiceInterval == true then
        rows[#rows + 1] = self.resetServiceIntervalRow
    end
    for index = 1, MAX_ORDER_OPTIONS do
        local row = self["orderOptionRow" .. index]
        if row ~= nil and self.orderOptions[index] ~= nil then
            rows[#rows + 1] = row
        end
    end
    return rows
end

function ADS_WorkOrderConfirmationDialog.show(data)
    if ADS_WorkOrderConfirmationDialog.INSTANCE == nil then
        ADS_WorkOrderConfirmationDialog.register()
    end

    data = data or {}
    local dialog = ADS_WorkOrderConfirmationDialog.INSTANCE
    dialog.mode = data.mode == "cancel" and "cancel" or "start"
    dialog.confirmCallback = data.callback
    dialog.vehicle = data.vehicle
    dialog.requoteCallback = data.requote
    dialog.removeProcedureCallback = data.removeProcedure

    local isCancel = dialog.mode == "cancel"
    dialog.showSelfServiceHint = not isCancel and data.workshopType ~= nil
        and ADS_PlayerWorkshop.isSelfService(
            ADS_Workshop.getContext(data.workshopType, dialog.vehicle))
    dialog.startDialog:setVisible(not isCancel)
    dialog.cancelDialog:setVisible(isCancel)
    dialog.confirmButton:setText(data.confirmText or g_i18n:getText("button_confirm"))
    dialog.canConfirm = data.canConfirm ~= false
    dialog.confirmButton:setDisabled(not dialog.canConfirm)

    if isCancel then
        dialog.completedProcedureData = data.completedProcedures or {}
        dialog.pendingProcedureData = data.procedures or {}
        dialog.cancelTitleElement:setText(data.title or "")
        dialog.cancelQuestionText:setText(data.question or "")
        local financial = data.financial or {}
        dialog.chargedValue:setText(financial.charged or getInfoValue(data.infoData, 1))
        dialog.refundValue:setText(financial.refund or getInfoValue(data.infoData, 2))

        dialog:layoutCancelPage()
        setupList(dialog.completedProcedureList, dialog)
        setupList(dialog.pendingProcedureList, dialog)
    else
        dialog.startProcedureData = data.procedures or {}
        dialog.startTitleElement:setText(data.title or "")
        dialog.startQuestionText:setText(data.question or "")
        dialog.startSectionTitle:setText(data.sectionTitle or g_i18n:getText("ads_ws_confirm_selected_work"))
        -- Orders without a service (an inspection) hide the service interval
        -- question.
        local showResetServiceInterval = data.showResetServiceInterval ~= false
        dialog.showResetServiceInterval = showResetServiceInterval
        dialog.resetServiceInterval = showResetServiceInterval
            and data.resetServiceInterval == true
        dialog.resetServiceIntervalOption:setIsChecked(
            dialog.resetServiceInterval,
            true,
            false
        )
        if dialog.resetServiceIntervalRow ~= nil then
            dialog.resetServiceIntervalRow:setVisible(showResetServiceInterval)
        end
        dialog.orderOptions = {}
        for index, option in ipairs(data.options or {}) do
            if index > MAX_ORDER_OPTIONS then
                break
            end
            dialog.orderOptions[index] = option
        end
        dialog.selectedOrderOptions = {}
        for index = 1, MAX_ORDER_OPTIONS do
            local option = dialog.orderOptions[index]
            local row = dialog["orderOptionRow" .. index]
            local label = dialog["orderOptionLabel" .. index]
            local switch = dialog["orderOptionSwitch" .. index]
            row:setVisible(option ~= nil)
            if option ~= nil then
                local labelText = option.label or option.id
                if option.available == false and option.reason ~= nil then
                    labelText = labelText .. " (" .. option.reason .. ")"
                end
                label:setText(labelText)
                local color = option.available == false
                    and ADS_Utils.COLOR_ORANGE or {0.8513, 0.8513, 0.8513, 1}
                label:setTextColor(color[1], color[2], color[3], color[4])
                switch.adsOptionId = option.id
                switch:setIsChecked(false, true, false)
                switch:setDisabled(option.available == false)
            end
        end

        -- Other confirmations (the own workshop upgrade plan) relabel the
        -- summary rows and the header; the work order defaults come back on
        -- every show.
        local labels = data.summaryLabels or {}
        local icons = data.summaryIcons or {}
        dialog.startTotalLabel:setText(labels.total or g_i18n:getText("ads_ws_order_total"))
        dialog.startDurationLabel:setText(labels.duration or g_i18n:getText("ads_ws_order_duration"))
        dialog.startFinishLabel:setText(labels.finish or g_i18n:getText("ads_ws_order_finish"))
        setImageFilename(dialog.startTotalIcon,
            workshopIconDirectory .. (icons.total or "workshop_total_cost.dds"))
        setImageFilename(dialog.startDurationIcon,
            workshopIconDirectory .. (icons.duration or "workshop_work_time.dds"))
        setImageFilename(dialog.startFinishIcon,
            workshopIconDirectory .. (icons.finish or "workshop_finish_time.dds"))
        setImageFilename(dialog.startHeaderIcon,
            workshopIconDirectory .. (data.headerIcon or "workshop_work_order_start_confirm.dds"))

        local summary = data.summary or {}
        dialog.startTotalValue:setText(summary.total or getInfoValue(data.infoData, 1))
        dialog.startDurationValue:setText(summary.duration or getInfoValue(data.infoData, 2))
        dialog.startFinishValue:setText(summary.finish or getInfoValue(data.infoData, 3))
        dialog.showWaitRow = summary.wait ~= nil
        if dialog.startWaitValue ~= nil then
            dialog.startWaitValue:setText(summary.wait or "-")
        end

        dialog:layoutStartPage(dialog:getVisibleToggleRows())
        setupList(dialog.startProcedureList, dialog)
    end

    g_gui:showDialog("ADS_WorkOrderConfirmationDialog")
end

local function refreshStartQuote(dialog, result)
    if result == nil then return end
    dialog.startProcedureData = result.procedures or dialog.startProcedureData
    local summary = result.summary or {}
    dialog.startTotalValue:setText(summary.total or "-")
    dialog.startDurationValue:setText(summary.duration or "-")
    dialog.startFinishValue:setText(summary.finish or "-")
    dialog.showWaitRow = summary.wait ~= nil
    if dialog.startWaitValue ~= nil then dialog.startWaitValue:setText(summary.wait or "-") end
    dialog.canConfirm = result.canConfirm ~= false
    dialog.confirmButton:setDisabled(not dialog.canConfirm)
    dialog:layoutStartPage(dialog:getVisibleToggleRows())
    setupList(dialog.startProcedureList, dialog)
end

function ADS_WorkOrderConfirmationDialog:onClickRemoveProcedure(button)
    local index = button ~= nil and button.adsProcedureIndex or nil
    if self.mode ~= "start" or self.removeProcedureCallback == nil or index == nil
        or self.startProcedureData[index] == nil then return end
    refreshStartQuote(self, self.removeProcedureCallback(index))
end

function ADS_WorkOrderConfirmationDialog:onClickOrderOption(index)
    local button = self["orderOptionSwitch" .. index]
    if button == nil or button.adsOptionId == nil then
        return
    end
    if button:getIsChecked() then
        self.selectedOrderOptions[button.adsOptionId] = true
    else
        self.selectedOrderOptions[button.adsOptionId] = nil
    end
    local selected = {}
    for _, option in ipairs(self.orderOptions) do
        if self.selectedOrderOptions[option.id] == true then
            selected[#selected + 1] = option.id
        end
    end
    if self.requoteCallback ~= nil then
        refreshStartQuote(self, self.requoteCallback(selected))
    end
end

function ADS_WorkOrderConfirmationDialog:onClickOrderOption1()
    self:onClickOrderOption(1)
end

function ADS_WorkOrderConfirmationDialog:onClickOrderOption2()
    self:onClickOrderOption(2)
end

function ADS_WorkOrderConfirmationDialog:onClickOrderOption3()
    self:onClickOrderOption(3)
end

function ADS_WorkOrderConfirmationDialog:getNumberOfItemsInSection(list, section)
    if list == self.startProcedureList then
        return #self.startProcedureData
    elseif list == self.completedProcedureList then
        return #self.completedProcedureData
    elseif list == self.pendingProcedureList then
        return #self.pendingProcedureData
    end
    return 0
end

local function setProcedureColumn(element, x, width)
    local position = GuiUtils.getNormalizedScreenValues(string.format("%dpx 0px", x))
    local size = GuiUtils.getNormalizedScreenValues(string.format("%dpx 41px", width))
    element:setPosition(position[1], position[2])
    element:setSize(size[1], size[2])
end

function ADS_WorkOrderConfirmationDialog:populateCellForItemInSection(list, section, index, cell)
    if list == self.startProcedureList then
        local procedure = self.startProcedureData[index]
        if procedure == nil then
            return
        end

        -- Cells are reused, so a row without an icon hides the element
        -- instead of showing the icon of a previous row.
        local procedureIcon = cell:getAttribute("procedureIcon")
        if procedureIcon ~= nil then
            procedureIcon:setVisible(procedure.icon ~= nil)
        end
        setImageFilename(procedureIcon, procedure.icon)
        cell:getAttribute("procedureName"):setText(procedure.name or "-")
        cell:getAttribute("procedureDuration"):setText(procedure.duration or "-")
        cell:getAttribute("procedurePrice"):setText(procedure.price or "-")
        local removable = self.removeProcedureCallback ~= nil and procedure.removable ~= false
        local removeButton = cell:getAttribute("removeProcedure")
        if removeButton ~= nil then
            removeButton:setVisible(removable)
            removeButton.adsProcedureIndex = removable and index or nil
            removeButton:setDisabled(not removable)
        end
        setImageFilename(cell:getAttribute("removeProcedureIcon"), workshopIconDirectory .. "workshop_cart.dds")
        -- Restore the full columns on reused work-order cells.
        setProcedureColumn(cell:getAttribute("procedureName"), 45, removable and 235 or 250)
        setProcedureColumn(cell:getAttribute("procedureDuration"), removable and 290 or 300, removable and 102 or 140)
        setProcedureColumn(cell:getAttribute("procedurePrice"), removable and 402 or 450, 80)
        return
    end

    if list == self.completedProcedureList then
        local procedure = self.completedProcedureData[index]
        if procedure == nil then
            return
        end

        setImageFilename(
            cell:getAttribute("statusIcon"),
            workshopIconDirectory .. "workshop_work_order_completed.dds"
        )
        cell:getAttribute("procedureName"):setText(procedure.name or "-")
        return
    end

    if list == self.pendingProcedureList then
        local procedure = self.pendingProcedureData[index]
        if procedure == nil then
            return
        end

        setImageFilename(
            cell:getAttribute("statusIcon"),
            workshopIconDirectory .. "workshop_work_order_pending.dds"
        )
        cell:getAttribute("procedureName"):setText(procedure.name or "-")
        cell:getAttribute("procedureRefund"):setText(procedure.refund or "-")
    end
end

function ADS_WorkOrderConfirmationDialog:onOpen()
    ADS_WorkOrderConfirmationDialog:superClass().onOpen(self)
end

function ADS_WorkOrderConfirmationDialog:onClickConfirm()
    if self.canConfirm == false then return end
    local callback = self.confirmCallback
    local shouldResetServiceInterval = self.mode == "start"
        and self.resetServiceInterval == true
    local selectedOptions = {}
    for _, option in ipairs(self.orderOptions) do
        if self.selectedOrderOptions[option.id] == true then
            selectedOptions[#selectedOptions + 1] = option.id
        end
    end
    self:close()
    if callback ~= nil then
        callback(shouldResetServiceInterval, selectedOptions)
    end
end

function ADS_WorkOrderConfirmationDialog:onClickResetServiceIntervalOption()
    self.resetServiceInterval = self.resetServiceIntervalOption:getIsChecked()
end

function ADS_WorkOrderConfirmationDialog:onClickBack()
    self:close()
end

function ADS_WorkOrderConfirmationDialog:onClose(superFunc)
    self.confirmCallback = nil
    self.startProcedureData = {}
    self.completedProcedureData = {}
    self.pendingProcedureData = {}
    self.vehicle = nil
    self.resetServiceInterval = false
    self.orderOptions = {}
    self.selectedOrderOptions = {}
    self.requoteCallback = nil
    self.removeProcedureCallback = nil
    ADS_WorkOrderConfirmationDialog:superClass().onClose(self)
end

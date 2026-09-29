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

-- Pixel metrics of the start page (ADS_WorkOrderConfirmationDialog.xml): the
-- procedure list is 231px high at full size, an option row is 28px high and
-- rows are stacked 30px apart below the list with a 4px gap.
local START_LIST_HEIGHT_PX = 231
local OPTION_ROW_HEIGHT_PX = 28
local OPTION_ROW_STEP_PX = 30
local OPTION_BLOCK_GAP_PX = 4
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
        modDirectory .. "gui/dialogs/ADS_WorkOrderConfirmationDialog.xml",
        "ADS_WorkOrderConfirmationDialog",
        dialog
    )
    dialog:loadIcons()
    dialog:captureStartLayout()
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
    setImageFilename(self.chargedIcon, workshopIconDirectory .. "workshop_total_cost.dds")
    setImageFilename(self.refundIcon, workshopIconDirectory .. "workshop_cart.dds")
end

-- Remembers the loaded (full height) list geometry in screen units, so the
-- option block can be laid out relative to it without pixel conversions.
function ADS_WorkOrderConfirmationDialog:captureStartLayout()
    local list = self.startProcedureList
    local firstRow = self.orderOptionRow1
    if list == nil or list.position == nil or list.size == nil then
        return
    end
    self.startListLayout = {
        x = list.position[1],
        y = list.position[2],
        width = list.size[1],
        height = list.size[2],
        unitY = list.size[2] / START_LIST_HEIGHT_PX,
        rowX = firstRow ~= nil and firstRow.position ~= nil
            and firstRow.position[1] or list.position[1]
    }
    self.appliedOptionCount = 0
end

-- Gives the option rows room below the procedure list: the list keeps its
-- top edge and loses height from below. Without options the list keeps the
-- geometry of the XML layout and is not touched at all.
function ADS_WorkOrderConfirmationDialog:layoutOrderOptions(count)
    local layout = self.startListLayout
    local list = self.startProcedureList
    if layout == nil or list == nil or count == self.appliedOptionCount then
        return
    end
    local reservedPx = count > 0
        and (count * OPTION_ROW_STEP_PX + OPTION_BLOCK_GAP_PX) or 0
    list:setPosition(layout.x, layout.y + reservedPx * layout.unitY)
    list:setSize(layout.width, layout.height - reservedPx * layout.unitY)
    for index = 1, MAX_ORDER_OPTIONS do
        local row = self["orderOptionRow" .. index]
        if row ~= nil then
            local rowTopPx = reservedPx - OPTION_BLOCK_GAP_PX
                - (index - 1) * OPTION_ROW_STEP_PX
            row:setPosition(
                layout.rowX,
                layout.y + (rowTopPx - OPTION_ROW_HEIGHT_PX) * layout.unitY
            )
        end
    end
    self.appliedOptionCount = count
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

    local isCancel = dialog.mode == "cancel"
    dialog.startDialog:setVisible(not isCancel)
    dialog.cancelDialog:setVisible(isCancel)
    dialog.confirmButton:setText(data.confirmText or g_i18n:getText("button_confirm"))

    if isCancel then
        dialog.completedProcedureData = data.completedProcedures or {}
        dialog.pendingProcedureData = data.procedures or {}
        dialog.cancelTitleElement:setText(data.title or "")
        dialog.cancelQuestionText:setText(data.question or "")
        local hasCompletedProcedures = #dialog.completedProcedureData > 0
        dialog.completedProcedureList:setVisible(hasCompletedProcedures)
        dialog.completedEmptyText:setVisible(not hasCompletedProcedures)

        local financial = data.financial or {}
        dialog.chargedValue:setText(financial.charged or getInfoValue(data.infoData, 1))
        dialog.refundValue:setText(financial.refund or getInfoValue(data.infoData, 2))

        setupList(dialog.completedProcedureList, dialog)
        setupList(dialog.pendingProcedureList, dialog)
    else
        dialog.startProcedureData = data.procedures or {}
        dialog.startTitleElement:setText(data.title or "")
        dialog.startQuestionText:setText(data.question or "")
        -- Orders without a service (an inspection) hide the service interval
        -- question.
        local showResetServiceInterval = data.showResetServiceInterval ~= false
        dialog.resetServiceInterval = showResetServiceInterval
            and data.resetServiceInterval == true
        dialog.resetServiceIntervalOption:setIsChecked(
            dialog.resetServiceInterval,
            true,
            false
        )
        dialog.resetServiceIntervalOption:setVisible(showResetServiceInterval)
        if dialog.resetServiceIntervalLabel ~= nil then
            dialog.resetServiceIntervalLabel:setVisible(showResetServiceInterval)
        end
        dialog.orderOptions = {}
        for index, option in ipairs(data.options or {}) do
            if index > MAX_ORDER_OPTIONS then
                break
            end
            dialog.orderOptions[index] = option
        end
        dialog.selectedOrderOptions = {}
        dialog:layoutOrderOptions(#dialog.orderOptions)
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
                    and ADS_Utils.COLOR_ORANGE or {1, 1, 1, 1}
                label:setTextColor(color[1], color[2], color[3], color[4])
                switch.adsOptionId = option.id
                switch:setIsChecked(false, true, false)
                switch:setDisabled(option.available == false)
            end
        end

        local summary = data.summary or {}
        dialog.startTotalValue:setText(summary.total or getInfoValue(data.infoData, 1))
        dialog.startDurationValue:setText(summary.duration or getInfoValue(data.infoData, 2))
        dialog.startFinishValue:setText(summary.finish or getInfoValue(data.infoData, 3))

        setupList(dialog.startProcedureList, dialog)
    end

    g_gui:showDialog("ADS_WorkOrderConfirmationDialog")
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
        local result = self.requoteCallback(selected)
        if result ~= nil then
            self.startProcedureData = result.procedures or self.startProcedureData
            local summary = result.summary or {}
            self.startTotalValue:setText(summary.total or "-")
            self.startDurationValue:setText(summary.duration or "-")
            self.startFinishValue:setText(summary.finish or "-")
            setupList(self.startProcedureList, self)
        end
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
    ADS_WorkOrderConfirmationDialog:superClass().onClose(self)
end

ADS_InspectionSetupDialog = {}
ADS_InspectionSetupDialog.INSTANCE = nil

local ADS_InspectionSetupDialog_mt = Class(ADS_InspectionSetupDialog, MessageDialog)
local modDirectory = g_currentModDirectory
local inspectionIconDirectory = modDirectory .. "images/icons/inspection/"
local workshopIconDirectory = modDirectory .. "images/icons/workshop/"

local inspectionTypes = nil

local function getInspectionTypes()
    if inspectionTypes == nil then
        inspectionTypes = {
            quick = {
                level = ADS_Maintenance.INSPECTION_LEVELS.BREAKDOWNS,
                type = AdvancedDamageSystem.INSPECTION_TYPES.VISUAL
            },
            standard = {
                level = ADS_Maintenance.INSPECTION_LEVELS.CONSUMABLES,
                type = AdvancedDamageSystem.INSPECTION_TYPES.STANDARD
            },
            full = {
                level = ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS,
                type = AdvancedDamageSystem.INSPECTION_TYPES.COMPLETE
            }
        }
    end

    return inspectionTypes
end

function ADS_InspectionSetupDialog.register()
    local dialog = ADS_InspectionSetupDialog.new()
    g_gui:loadGui(
        modDirectory .. "gui/dialogs/workshop/ADS_InspectionSetupDialog.xml",
        "ADS_InspectionSetupDialog",
        dialog
    )
    dialog:loadIcons()
    ADS_InspectionSetupDialog.INSTANCE = dialog
end

function ADS_InspectionSetupDialog.new(target, customMt)
    local dialog = MessageDialog.new(target, customMt or ADS_InspectionSetupDialog_mt)
    dialog.vehicle = nil
    dialog.inspectionType = "standard"
    dialog.typeAvailability = {}
    -- One-based MultiTextOption states: both follow-up options start disabled.
    dialog.repairFollowupState = 1
    dialog.maintenanceFollowupState = 1

    return dialog
end

function ADS_InspectionSetupDialog:loadIcons()
    self.quickIcon:setImageFilename(inspectionIconDirectory .. "inspection_quick_visual.dds")
    self.standardIcon:setImageFilename(inspectionIconDirectory .. "inspection_standard.dds")
    self.fullIcon:setImageFilename(inspectionIconDirectory .. "inspection_full_diagnostics.dds")

    for _, element in ipairs({self.quickPriceIcon, self.standardPriceIcon, self.fullPriceIcon}) do
        element:setImageFilename(workshopIconDirectory .. "summary/workshop_total_cost.dds")
    end
    for _, element in ipairs({self.quickTimeIcon, self.standardTimeIcon, self.fullTimeIcon}) do
        element:setImageFilename(workshopIconDirectory .. "summary/workshop_work_time.dds")
    end

end

function ADS_InspectionSetupDialog.show(vehicle, workshopType)
    if ADS_InspectionSetupDialog.INSTANCE == nil then
        ADS_InspectionSetupDialog.register()
    end

    local dialog = ADS_InspectionSetupDialog.INSTANCE
    dialog.vehicle = vehicle
    dialog.workshopType = workshopType or AdvancedDamageSystem.WORKSHOP.DEALER
    dialog.inspectionType = "standard"
    dialog:updateContent()
    g_gui:showDialog("ADS_InspectionSetupDialog")
end

-- The card quotes use the same entry point as the work order, so the shown
-- price and duration are exactly what the server bills.
local function getInspectionQuote(self, definition, orderOptions)
    return ADS_Maintenance.quoteProcedure(self.vehicle, {
        type = ADS_Maintenance.PROCEDURE_TYPES.INSPECTION,
        inspectionLevel = definition.level
    }, self.workshopType, orderOptions ~= nil
        and {orderOptions = orderOptions} or nil)
end

-- Reason text of a blocked card, keyed like the work order errors; the
-- neutral text is the fallback for unknown codes.
local function getUnavailableText(reason)
    local key = "ads_ws_error_" .. tostring(reason or "")
    local text = g_i18n:getText(key)
    if text == nil or text == "" or text == key then
        text = g_i18n:getText("ads_inspection_setup_unavailable")
    end
    return text
end

-- Keep the card/header spacing when the area below the cards gets smaller: the
-- follow-up section loses its maintenance row, or the compact personal-work
-- hint replaces it. The XML layout is the full section with both rows.
function ADS_InspectionSetupDialog:updateLayout(showFollowUp, showMaintenance)
    if self.baseLayout == nil then
        self.baseLayout = {
            height = self.dialogElement.size[2],
            hintOffset = self.followupSection.size[2] - self.selfServiceHint.size[2],
            rowOffset = self.repairOption.position[2] - self.maintenanceOption.position[2],
            sectionHeight = self.followupSection.size[2],
            surfaceHeight = self.followupSurface.size[2],
            positions = {},
            sectionPositions = {}
        }
        for _, element in ipairs({self.titleText,
                self.subtitleText, self.typeSection}) do
            self.baseLayout.positions[element] = element.position[2]
        end
        for _, element in ipairs({self.followupTitle,
                self.repairOptionLabel, self.repairOption}) do
            self.baseLayout.sectionPositions[element] = element.position[2]
        end
    end
    local base = self.baseLayout
    -- Element positions and sizes are in screen units, so the row step comes
    -- from the laid out elements instead of pixel values.
    local sectionOffset = showFollowUp and not showMaintenance and -base.rowOffset or 0
    for element, y in pairs(base.sectionPositions) do
        element:setPosition(nil, y + sectionOffset)
    end
    self.followupSection:setSize(nil, base.sectionHeight + sectionOffset)
    self.followupSurface:setSize(nil, base.surfaceHeight + sectionOffset)

    local offset = showFollowUp and sectionOffset or -base.hintOffset
    for element, y in pairs(base.positions) do
        element:setPosition(nil, y + offset)
    end
    self.dialogElement:setSize(nil, base.height + offset)
end

function ADS_InspectionSetupDialog:updateContent()
    local ctx = ADS_Workshop.getContext(self.workshopType, self.vehicle)
    local selfService = ADS_PlayerWorkshop.isSelfService(ctx)
    -- A listed UEY vehicle allows the inspection alone: no follow-up work.
    local forSale = ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(self.vehicle)
    local showFollowUp = not selfService and not forSale
    local supportsPackages = ADS_Maintenance == nil
        or ADS_Maintenance.supportsServicePackages == nil
        or ADS_Maintenance.supportsServicePackages(self.vehicle)
    local showMaintenanceFollowUp = showFollowUp and supportsPackages
    self.followupSection:setVisible(showFollowUp)
    self.selfServiceHint:setVisible(selfService)
    self:updateLayout(showFollowUp, showMaintenanceFollowUp)
    self.maintenanceOptionLabel:setVisible(showMaintenanceFollowUp)
    self.maintenanceOption:setVisible(showMaintenanceFollowUp)
    if not showFollowUp then
        -- The shared dialog can retain options from a previous staff inspection.
        self.repairFollowupState = 1
        self.maintenanceFollowupState = 1
    elseif not showMaintenanceFollowUp then
        self.maintenanceFollowupState = 1
    end

    self.typeAvailability = {}
    for key, definition in pairs(getInspectionTypes()) do
        -- The same rule the server enforces on the work order.
        local quote = getInspectionQuote(self, definition)
        local available = quote.allowed
        self.typeAvailability[key] = available
        self[key .. "Card"]:setDisabled(not available)
        local blockedReason = quote.blockedByWorkshop == true
            and ADS_Workshop.formatReason(quote.reason, quote.reasonArgs) or nil
        local description = self[key .. "Description"]
        description:setText(available
            and g_i18n:getText("ads_inspection_setup_" .. key .. "_description")
            or blockedReason or getUnavailableText(quote.reason))
        local color = blockedReason ~= nil and ADS_Utils.COLOR_ORANGE or {1, 1, 1, 1}
        description:setTextColor(color[1], color[2], color[3], color[4])
        -- A blocked card still shows what the work would cost and how long
        -- it takes whenever the quote computed it.
        if quote.price ~= nil then
            self[key .. "PriceText"]:setText(g_i18n:formatMoney(quote.price, 0, true, false))
        else
            self[key .. "PriceText"]:setText("-")
        end
        local timeText = self[key .. "TimeText"]
        if timeText ~= nil then
            local durationHours = quote.duration ~= nil
                and ADS_Workshop.getCalendarDurationHours(
                    self.workshopType,
                    quote.duration,
                    self.vehicle
                ) or nil
            timeText:setText(durationHours ~= nil
                and ADS_Utils.formatDurationShort(durationHours)
                or "-")
        end
    end

    self.repairOption:setTexts({
        g_i18n:getText("ads_inspection_setup_option_no"),
        g_i18n:getText("ads_inspection_setup_option_critical"),
        g_i18n:getText("ads_inspection_setup_option_all")
    })
    self.repairOption:setState(self.repairFollowupState)
    self.maintenanceOption:setTexts({
        g_i18n:getText("ads_inspection_setup_option_no"),
        g_i18n:getText("ads_inspection_setup_option_basic"),
        g_i18n:getText("ads_inspection_setup_option_seasonal"),
        g_i18n:getText("ads_inspection_setup_option_full")
    })
    self.maintenanceOption:setState(self.maintenanceFollowupState)

    self:setInspectionType(self.inspectionType)
    self.quoteEpoch = ADS_Workshop.getQuoteEpoch()
    self.contextSignature = ADS_Workshop.getContextSignature(ctx)
end

-- The card quotes move with time based quote adjusters and context
-- modifiers, so a long-open window polls once per second and rebuilds when
-- the context signature or the quote epoch moved.
function ADS_InspectionSetupDialog:update(dt)
    ADS_InspectionSetupDialog:superClass().update(self, dt)

    self.quotePollElapsed = (self.quotePollElapsed or 0) + dt
    if self.quotePollElapsed < 1000 then
        return
    end
    self.quotePollElapsed = 0
    local quoteEpoch = ADS_Workshop.getQuoteEpoch()
    local contextSignature = ADS_Workshop.getContextSignature(
        ADS_Workshop.getContext(self.workshopType, self.vehicle)
    )
    if quoteEpoch ~= self.quoteEpoch
        or contextSignature ~= self.contextSignature then
        self:updateContent()
    end
end

-- MultiTextOption states are one-based; the work order follow-up levels start
-- at "none" = 0.
local function toFollowUpLevel(state)
    return math.max((tonumber(state) or 1) - 1, 0)
end

-- The follow-up work is decided by the inspection result, so the confirmation
-- can only quote the work that is already known before the inspection runs.
local function getFollowUpEstimate(self, inspectionLevel, attachmentId)
    return ADS_Maintenance.getInspectionFollowUpQuotes(
        self.vehicle,
        toFollowUpLevel(self.repairFollowupState),
        toFollowUpLevel(self.maintenanceFollowupState),
        self.workshopType,
        inspectionLevel,
        nil,
        attachmentId
    )
end

local function formatFollowUpEstimate(hasFollowUp, text)
    if not hasFollowUp then
        return text
    end
    return string.format(g_i18n:getText("ads_inspection_setup_estimate_prefix"), text)
end

function ADS_InspectionSetupDialog:setInspectionType(inspectionType)
    local types = getInspectionTypes()
    if types[inspectionType] == nil
        or self.typeAvailability[inspectionType] == false then
        inspectionType = "standard"
    end
    self.inspectionType = inspectionType

    self.quickCard:setSelected(inspectionType == "quick")
    self.standardCard:setSelected(inspectionType == "standard")
    self.fullCard:setSelected(inspectionType == "full")
    self.startButton:setDisabled(self.typeAvailability[inspectionType] ~= true)
end

function ADS_InspectionSetupDialog:onClickInspectionType(button)
    if button ~= nil then
        self:setInspectionType(button.name)
    end
end

local INSPECTION_ICONS = {
    quick = "inspection_quick_visual.dds",
    standard = "inspection_standard.dds",
    full = "inspection_full_diagnostics.dds"
}

-- Start page content of the shared work order confirmation for the selected
-- inspection. Only the inspection itself is charged when the order starts;
-- the selected follow-up work is quoted and charged once the inspection
-- results are known, so it appears as an estimate row and in the estimated
-- duration and finish time only. A server quote replaces the local prices.
local function buildInspectionConfirmation(self, definition, orderOptions, serverQuote)
    local ctx = ADS_Workshop.getContext(self.workshopType, self.vehicle)
    local quote = serverQuote ~= nil and serverQuote.procedures[1]
        or getInspectionQuote(self, definition, orderOptions)
    local hasFollowUp = toFollowUpLevel(self.repairFollowupState) > 0
        or toFollowUpLevel(self.maintenanceFollowupState) > 0
    local totals = serverQuote or ADS_Maintenance.calculateOrderTotals(
        self.vehicle, ctx, {quote},
        {ids = orderOptions or {}, followUpPlanned = hasFollowUp})
    totals.procedures = totals.procedures or {quote}
    local procedures = {{
        name = g_i18n:getText("ads_inspection_setup_" .. self.inspectionType .. "_title"),
        icon = inspectionIconDirectory .. INSPECTION_ICONS[self.inspectionType],
        duration = ADS_Utils.formatDuration(quote.workHours or 0),
        price = g_i18n:formatMoney(quote.price or 0, 0, true, false)
    }}
    for _, line in ipairs(quote.lines or {}) do
        procedures[#procedures + 1] = {
            name = g_i18n:getText(line.labelKey),
            icon = workshopIconDirectory .. ADS_Workshop.getPriceLineIcon(line),
            duration = "",
            price = ADS_Utils.formatSignedMoney(line.amount)
        }
    end
    if (tonumber(totals.suppliesPrice) or 0) > 0 then
        procedures[#procedures + 1] = {
            name = g_i18n:getText("ads_ws_shop_supplies"),
            icon = workshopIconDirectory .. "workshop_supplies_diagnostics.dds",
            duration = "",
            price = g_i18n:formatMoney(totals.suppliesPrice, 0, true, false)
        }
    end
    for _, line in ipairs(totals.orderLines or {}) do
        procedures[#procedures + 1] = {
            name = g_i18n:getText(line.labelKey),
            icon = workshopIconDirectory .. ADS_Workshop.getPriceLineIcon(line),
            duration = "",
            price = ADS_Utils.formatSignedMoney(line.amount)
        }
    end

    local totalHours = totals.workHours
    if hasFollowUp then
        -- The whole-order charges are already part of the inspection order,
        -- so the estimate only sums the follow-up procedure quotes.
        local followUpPrice = 0
        local followUpHours = 0
        for _, followUpQuote in ipairs(getFollowUpEstimate(self, definition.level,
            quote.procedure ~= nil and quote.procedure.attachmentId or nil)) do
            followUpPrice = followUpPrice + math.max(tonumber(followUpQuote.price) or 0, 0)
            followUpHours = followUpHours + math.max(tonumber(followUpQuote.workHours)
                or ((tonumber(followUpQuote.duration) or 0) / 3600000), 0)
        end
        totalHours = totalHours + followUpHours
        procedures[#procedures + 1] = {
            name = g_i18n:getText("ads_inspection_confirm_followup"),
            icon = workshopIconDirectory .. "workshop_work_time.dds",
            duration = formatFollowUpEstimate(true,
                ADS_Utils.formatDuration(followUpHours)),
            price = formatFollowUpEstimate(true,
                g_i18n:formatMoney(followUpPrice, 0, true, false))
        }
    end
    local finishTime, finishDays = ADS_Maintenance.getWorkOrderFinishTime(
        self.vehicle,
        totalHours * 3600000,
        ctx,
        nil,
        totals.startDelayHours
    )
    return totals.totalPrice, {
        procedures = procedures,
        summary = {
            total = g_i18n:formatMoney(totals.totalPrice, 0, true, false),
            duration = formatFollowUpEstimate(hasFollowUp,
                ADS_Utils.formatDuration(totalHours)),
            wait = (tonumber(totals.startDelayHours) or 0) > 0
                and ADS_Utils.formatDuration(totals.startDelayHours) or nil,
            finish = formatFollowUpEstimate(hasFollowUp,
                ADS_Utils.formatFinishTime(finishTime, finishDays))
        }
    }, totals
end

-- Starting an inspection goes through the shared work order confirmation,
-- so the order options, charges and the summary are presented the same way
-- as for every other work order.
function ADS_InspectionSetupDialog:onClickStart()
    local definition = getInspectionTypes()[self.inspectionType]
    if self.vehicle == nil or definition == nil then
        return
    end
    local quote = getInspectionQuote(self, definition)
    if not quote.allowed then
        self:updateContent()
        return
    end
    local descriptors = {quote.procedure}
    local repairLevel = toFollowUpLevel(self.repairFollowupState)
    local supportsPackages = ADS_Maintenance == nil
        or ADS_Maintenance.supportsServicePackages == nil
        or ADS_Maintenance.supportsServicePackages(self.vehicle)
    local maintenanceLevel = supportsPackages and toFollowUpLevel(self.maintenanceFollowupState) or 0
    -- This window closes with the request; the order keeps what its
    -- confirmation page needs if the server answers with another price.
    local order = {
        vehicle = self.vehicle,
        workshopType = self.workshopType,
        inspectionType = self.inspectionType,
        repairFollowupState = self.repairFollowupState,
        maintenanceFollowupState = self.maintenanceFollowupState
    }

    local function showConfirmation(serverQuote, requestedOptions)
        local totalPrice, confirmation, shownQuote = buildInspectionConfirmation(
            order, definition, requestedOptions or {}, serverQuote)
        ADS_WorkOrderConfirmationDialog.show({
            mode = "start",
            vehicle = order.vehicle,
            workshopType = order.workshopType,
            showResetServiceInterval = false,
            title = g_i18n:getText("ads_inspection_setup_title"),
            question = g_i18n:getText(serverQuote ~= nil and "ads_ws_server_price_question"
                or "ads_inspection_confirm_question"),
            procedures = confirmation.procedures,
            confirmText = g_i18n:getText("ads_inspection_setup_start"),
            summary = confirmation.summary,
            options = serverQuote == nil and ADS_WorkOrderConfirmationDialog.buildOptionPresentations(
                ADS_Workshop.getContext(order.workshopType, order.vehicle),
                order.vehicle
            ) or {},
            requote = serverQuote == nil and function(selectedOptions)
                local newPrice, result, newQuote = buildInspectionConfirmation(
                    order, definition, selectedOptions)
                totalPrice, shownQuote = newPrice, newQuote
                return result
            end or nil,
            callback = function(_, selectedOptions)
                local success = true
                local errorCode, newQuote = nil, nil
                selectedOptions = requestedOptions or selectedOptions or {}
                local function onServerQuote(quote)
                    local workshopDialog = ADS_WorkshopDialog ~= nil
                        and ADS_WorkshopDialog.INSTANCE or nil
                    if order.vehicle.isDeleted or #quote.procedures ~= 1
                        or (self.vehicle ~= order.vehicle and (workshopDialog == nil
                            or not workshopDialog.isDialogOpen or workshopDialog.vehicle ~= order.vehicle)) then
                        return false
                    end
                    showConfirmation(quote, selectedOptions)
                    return true
                end
                if g_server ~= nil then
                    success, errorCode, newQuote = order.vehicle:submitWorkOrder(
                        order.workshopType,
                        descriptors,
                        false,
                        repairLevel,
                        maintenanceLevel,
                        totalPrice,
                        selectedOptions,
                        g_currentMission:getFarmId()
                    )
                else
                    ADS_WorkOrderRequestEvent.send(
                        order.vehicle,
                        order.workshopType,
                        descriptors,
                        false,
                        repairLevel,
                        maintenanceLevel,
                        totalPrice,
                        selectedOptions,
                        onServerQuote,
                        ADS_Maintenance.describeOrderQuote(order.vehicle, shownQuote)
                    )
                end
                if not success then
                    if errorCode == "priceChanged" and self.vehicle ~= nil then
                        self:updateContent()
                    end
                    if newQuote ~= nil and onServerQuote(newQuote) then
                        return false
                    end
                    local key = "ads_ws_error_" .. tostring(errorCode)
                    local message = g_i18n:getText(key)
                    if message == nil or message == "" or message == key then
                        message = tostring(errorCode or "Unable to start inspection")
                    end
                    InfoDialog.show(message)
                    return false
                end
                local workshopDialog = ADS_WorkshopDialog ~= nil
                    and ADS_WorkshopDialog.INSTANCE or nil
                if workshopDialog ~= nil and workshopDialog.isDialogOpen then
                    workshopDialog.workOrderRequestPending = g_server == nil
                    workshopDialog:setActivePage("overview")
                    workshopDialog:updateInspectionState()
                    workshopDialog:syncOrderControls()
                end
                if self.vehicle ~= nil then
                    self:close()
                end
                return true
            end
        })
    end
    showConfirmation()
end

function ADS_InspectionSetupDialog:onClickRepairOption(state)
    self.repairFollowupState = state
    self:setInspectionType(self.inspectionType)
end

function ADS_InspectionSetupDialog:onClickMaintenanceOption(state)
    local supportsPackages = ADS_Maintenance == nil
        or ADS_Maintenance.supportsServicePackages == nil
        or ADS_Maintenance.supportsServicePackages(self.vehicle)
    self.maintenanceFollowupState = supportsPackages and state or 1
    self:setInspectionType(self.inspectionType)
end

function ADS_InspectionSetupDialog:onClickBack()
    self:close()
end

function ADS_InspectionSetupDialog:onOpen()
    ADS_InspectionSetupDialog:superClass().onOpen(self)
    self:updateContent()
end

function ADS_InspectionSetupDialog:onClose()
    self.vehicle = nil
    self.workshopType = nil
    ADS_InspectionSetupDialog:superClass().onClose(self)
end

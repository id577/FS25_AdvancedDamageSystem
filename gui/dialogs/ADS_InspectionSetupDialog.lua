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
        modDirectory .. "gui/dialogs/ADS_InspectionSetupDialog.xml",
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
    self.headerIcon:setImageFilename(inspectionIconDirectory .. "inspection_start.dds")
    self.quickIcon:setImageFilename(inspectionIconDirectory .. "inspection_quick_visual.dds")
    self.standardIcon:setImageFilename(inspectionIconDirectory .. "inspection_standard.dds")
    self.fullIcon:setImageFilename(inspectionIconDirectory .. "inspection_full_diagnostics.dds")

    for _, element in ipairs({self.quickPriceIcon, self.standardPriceIcon, self.fullPriceIcon}) do
        element:setImageFilename(workshopIconDirectory .. "workshop_total_cost.dds")
    end
    for _, element in ipairs({self.quickTimeIcon, self.standardTimeIcon, self.fullTimeIcon}) do
        element:setImageFilename(workshopIconDirectory .. "workshop_work_time.dds")
    end

    self.summaryTotalIcon:setImageFilename(workshopIconDirectory .. "workshop_total_cost.dds")
    self.summaryDurationIcon:setImageFilename(workshopIconDirectory .. "workshop_work_time.dds")
    self.summaryFinishIcon:setImageFilename(workshopIconDirectory .. "workshop_finish_time.dds")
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
local function getInspectionQuote(self, definition)
    return ADS_Maintenance.quoteProcedure(self.vehicle, {
        type = ADS_Maintenance.PROCEDURE_TYPES.INSPECTION,
        inspectionLevel = definition.level
    }, self.workshopType)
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

function ADS_InspectionSetupDialog:updateContent()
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
    self.contextSignature = ADS_Workshop.getContextSignature(
        ADS_Workshop.getContext(self.workshopType, self.vehicle)
    )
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

-- The follow-up work is decided by the inspection result, so the summary can
-- only quote the work that is already known before the inspection runs.
local function getFollowUpEstimate(self, inspectionLevel)
    return ADS_Maintenance.getInspectionFollowUpQuotes(
        self.vehicle,
        toFollowUpLevel(self.repairFollowupState),
        toFollowUpLevel(self.maintenanceFollowupState),
        self.workshopType,
        inspectionLevel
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

    local definition = types[inspectionType]
    local quote = getInspectionQuote(self, definition)
    local quotes = {quote}
    for _, followUpQuote in ipairs(getFollowUpEstimate(self, definition.level)) do
        quotes[#quotes + 1] = followUpQuote
    end
    local totals = ADS_Maintenance.calculateOrderTotals(self.vehicle,
        ADS_Workshop.getContext(self.workshopType, self.vehicle), quotes, {})
    local hasFollowUp = toFollowUpLevel(self.repairFollowupState) > 0
        or toFollowUpLevel(self.maintenanceFollowupState) > 0
    local totalDurationMs = totals.workHours * 3600000
    local finishTime, finishDays = ADS_Maintenance.getWorkOrderFinishTime(
        self.vehicle,
        totalDurationMs,
        self.workshopType
    )
    self.summaryTotalValue:setText(formatFollowUpEstimate(
        hasFollowUp,
        g_i18n:formatMoney(totals.totalPrice, 0, true, false)
    ))
    self.summaryDurationValue:setText(formatFollowUpEstimate(
        hasFollowUp,
        ADS_Utils.formatDuration(totalDurationMs / 3600000)
    ))
    self.summaryFinishValue:setText(formatFollowUpEstimate(
        hasFollowUp,
        ADS_Utils.formatFinishTime(finishTime, finishDays)
    ))
end

function ADS_InspectionSetupDialog:onClickInspectionType(button)
    if button ~= nil then
        self:setInspectionType(button.name)
    end
end

function ADS_InspectionSetupDialog:onClickStart()
    local definition = getInspectionTypes()[self.inspectionType]
    if self.vehicle == nil or definition == nil then
        return
    end
    local descriptors = {{
        type = ADS_Maintenance.PROCEDURE_TYPES.INSPECTION,
        inspectionLevel = definition.level
    }}
    local success = true
    local errorCode = nil
    local repairLevel = toFollowUpLevel(self.repairFollowupState)
    local maintenanceLevel = toFollowUpLevel(self.maintenanceFollowupState)
    local baseQuote = getInspectionQuote(self, definition)
    local baseTotal = ADS_Maintenance.calculateOrderTotals(self.vehicle,
        ADS_Workshop.getContext(self.workshopType, self.vehicle), {baseQuote}, {})
    if g_server ~= nil then
        success, errorCode = self.vehicle:submitWorkOrder(
            self.workshopType,
            descriptors,
            false,
            repairLevel,
            maintenanceLevel,
            baseTotal.totalPrice,
            {}
        )
    else
        ADS_WorkOrderRequestEvent.send(
            self.vehicle,
            self.workshopType,
            descriptors,
            false,
            repairLevel,
            maintenanceLevel,
            baseTotal.totalPrice,
            {}
        )
    end
    if not success then
        local key = "ads_ws_error_" .. tostring(errorCode)
        local message = g_i18n:getText(key)
        if message == nil or message == "" or message == key then
            message = tostring(errorCode or "Unable to start inspection")
        end
        InfoDialog.show(message)
        return
    end
    local workshopDialog = ADS_WorkshopDialog ~= nil and ADS_WorkshopDialog.INSTANCE or nil
    if workshopDialog ~= nil and workshopDialog.isDialogOpen then
        workshopDialog.workOrderRequestPending = g_server == nil
        workshopDialog:setActivePage("overview")
        workshopDialog:updateInspectionState()
        workshopDialog:syncOrderControls()
    end
    self:close()
end

function ADS_InspectionSetupDialog:onClickRepairOption(state)
    self.repairFollowupState = state
    self:setInspectionType(self.inspectionType)
end

function ADS_InspectionSetupDialog:onClickMaintenanceOption(state)
    self.maintenanceFollowupState = state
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

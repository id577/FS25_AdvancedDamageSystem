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
    dialog.repairFollowupState = 2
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

function ADS_InspectionSetupDialog:updateContent()
    for key, definition in pairs(getInspectionTypes()) do
        local price = self.vehicle:getServicePrice(
            AdvancedDamageSystem.STATUS.INSPECTION,
            definition.type,
            nil,
            false,
            self.workshopType
        )
        local durationHours = self.vehicle:getServiceDuration(
            AdvancedDamageSystem.STATUS.INSPECTION,
            definition.type,
            nil,
            false,
            self.workshopType
        )
        self[key .. "PriceText"]:setText(g_i18n:formatMoney(price, 0, true, false))
        durationHours = math.max(tonumber(durationHours) or 0, 0)
        local timeText = self[key .. "TimeText"]
        if timeText ~= nil then
            timeText:setText(ADS_Utils.formatDurationShort(durationHours))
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
end

function ADS_InspectionSetupDialog:setInspectionType(inspectionType)
    local types = getInspectionTypes()
    if types[inspectionType] == nil then
        inspectionType = "standard"
    end
    self.inspectionType = inspectionType

    self.quickCard:setSelected(inspectionType == "quick")
    self.standardCard:setSelected(inspectionType == "standard")
    self.fullCard:setSelected(inspectionType == "full")

    local definition = types[inspectionType]
    local price = self.vehicle:getServicePrice(
        AdvancedDamageSystem.STATUS.INSPECTION,
        definition.type,
        nil,
        false,
        self.workshopType
    )
    local durationHours = self.vehicle:getServiceDuration(
        AdvancedDamageSystem.STATUS.INSPECTION,
        definition.type,
        nil,
        false,
        self.workshopType
    )
    durationHours = math.max(tonumber(durationHours) or 0, 0)
    local finishTime, finishDays = self.vehicle:getServiceFinishTime(
        AdvancedDamageSystem.STATUS.INSPECTION,
        definition.type,
        nil,
        false,
        self.workshopType
    )
    self.summaryTotalValue:setText(g_i18n:formatMoney(price, 0, true, false))
    self.summaryDurationValue:setText(ADS_Utils.formatDurationShort(durationHours))
    self.summaryFinishValue:setText(ADS_Utils.formatFinishTime(finishTime, finishDays))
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
    -- TODO: Convert selected repair and maintenance follow-up options into
    -- work-order procedures once automatic follow-up execution is implemented.
    local success = true
    local errorCode = nil
    if g_server ~= nil then
        success, errorCode = self.vehicle:submitWorkOrder(self.workshopType, descriptors)
    else
        ADS_WorkOrderRequestEvent.send(self.vehicle, self.workshopType, descriptors)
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
end

function ADS_InspectionSetupDialog:onClickMaintenanceOption(state)
    self.maintenanceFollowupState = state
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

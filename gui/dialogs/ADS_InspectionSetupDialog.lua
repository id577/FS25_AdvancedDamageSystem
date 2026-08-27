ADS_InspectionSetupDialog = {}
ADS_InspectionSetupDialog.INSTANCE = nil

local ADS_InspectionSetupDialog_mt = Class(ADS_InspectionSetupDialog, MessageDialog)
local modDirectory = g_currentModDirectory
local inspectionIconDirectory = modDirectory .. "images/icons/inspection/"
local workshopIconDirectory = modDirectory .. "images/icons/workshop/"

local INSPECTION_TYPES = {
    quick = {
        price = 80,
        durationText = "ads_inspection_setup_quick_duration",
        finishTime = "04:43"
    },
    standard = {
        price = 280,
        durationText = "ads_inspection_setup_standard_duration",
        finishTime = "05:13"
    },
    full = {
        price = 650,
        durationText = "ads_inspection_setup_full_duration",
        finishTime = "05:58"
    }
}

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
    self.repairFollowupIcon:setImageFilename(workshopIconDirectory .. "workshop_repair.dds")
    self.maintenanceFollowupIcon:setImageFilename(workshopIconDirectory .. "workshop_maintenance.dds")
end

function ADS_InspectionSetupDialog.show(vehicle)
    if ADS_InspectionSetupDialog.INSTANCE == nil then
        ADS_InspectionSetupDialog.register()
    end

    local dialog = ADS_InspectionSetupDialog.INSTANCE
    dialog.vehicle = vehicle
    dialog.inspectionType = "standard"
    dialog.repairFollowupState = 2
    dialog.maintenanceFollowupState = 1
    dialog:updateContent()
    g_gui:showDialog("ADS_InspectionSetupDialog")
end

function ADS_InspectionSetupDialog:updateContent()
    self.quickPriceText:setText(g_i18n:formatMoney(INSPECTION_TYPES.quick.price, 0, true, false))
    self.standardPriceText:setText(g_i18n:formatMoney(INSPECTION_TYPES.standard.price, 0, true, false))
    self.fullPriceText:setText(g_i18n:formatMoney(INSPECTION_TYPES.full.price, 0, true, false))

    self.repairOption:setTexts({
        g_i18n:getText("ads_inspection_setup_option_no"),
        g_i18n:getText("ads_inspection_setup_option_critical"),
        g_i18n:getText("ads_inspection_setup_option_all")
    })
    self.maintenanceOption:setTexts({
        g_i18n:getText("ads_inspection_setup_option_no"),
        g_i18n:getText("ads_inspection_setup_option_basic"),
        g_i18n:getText("ads_inspection_setup_option_seasonal"),
        g_i18n:getText("ads_inspection_setup_option_full")
    })
    self.repairOption:setState(self.repairFollowupState)
    self.maintenanceOption:setState(self.maintenanceFollowupState)

    self:setInspectionType(self.inspectionType)
end

function ADS_InspectionSetupDialog:setInspectionType(inspectionType)
    if INSPECTION_TYPES[inspectionType] == nil then
        inspectionType = "standard"
    end
    self.inspectionType = inspectionType

    self.quickCard:setSelected(inspectionType == "quick")
    self.standardCard:setSelected(inspectionType == "standard")
    self.fullCard:setSelected(inspectionType == "full")

    local definition = INSPECTION_TYPES[inspectionType]
    self.summaryTotalValue:setText(g_i18n:formatMoney(definition.price, 0, true, false))
    self.summaryDurationValue:setText(g_i18n:getText(definition.durationText))
    self.summaryFinishValue:setText(definition.finishTime)
end

function ADS_InspectionSetupDialog:onClickInspectionType(button)
    if button ~= nil then
        self:setInspectionType(button.name)
    end
end

function ADS_InspectionSetupDialog:onClickRepairOption(state)
    self.repairFollowupState = state
end

function ADS_InspectionSetupDialog:onClickMaintenanceOption(state)
    self.maintenanceFollowupState = state
end

function ADS_InspectionSetupDialog:onClickStart()
    -- UI-only placeholder. Gameplay and networking will be connected separately.
    self:close()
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
    ADS_InspectionSetupDialog:superClass().onClose(self)
end

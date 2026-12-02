ADS_WorkshopTypeDialog = {}
ADS_WorkshopTypeDialog.INSTANCE = nil

local ADS_WorkshopTypeDialog_mt = Class(ADS_WorkshopTypeDialog, MessageDialog)
local modDirectory = g_currentModDirectory

-- ==========================================================
--                   WORKSHOP TYPE DIALOG
-- ==========================================================
-- Changes the physical building through the shared server action. The
-- site key is captured at open, so moving a vehicle cannot edit another site.

function ADS_WorkshopTypeDialog.register()
    local dialog = ADS_WorkshopTypeDialog.new()
    g_gui:loadGui(modDirectory .. "gui/dialogs/workshop/ADS_WorkshopTypeDialog.xml",
        "ADS_WorkshopTypeDialog", dialog)
    dialog.headerIcon:setImageFilename(modDirectory .. "images/icons/workshop/badge_manage.dds")
    ADS_WorkshopTypeDialog.INSTANCE = dialog
end

function ADS_WorkshopTypeDialog.new(target, customMt)
    return MessageDialog.new(target, customMt or ADS_WorkshopTypeDialog_mt)
end

function ADS_WorkshopTypeDialog.show(vehicle, siteKey)
    local farmId = vehicle ~= nil and vehicle.getOwnerFarmId ~= nil and vehicle:getOwnerFarmId() or nil
    local ok, reason, placeable, point = ADS_Workshop.checkSiteTypeChange(vehicle, siteKey, farmId)
    if not ok then
        InfoDialog.show(ADS_WorkshopState.getErrorMessage(reason))
        return
    end
    if ADS_WorkshopTypeDialog.INSTANCE == nil then
        ADS_WorkshopTypeDialog.register()
    end
    local dialog = ADS_WorkshopTypeDialog.INSTANCE
    dialog.vehicle = vehicle
    dialog.siteKey = ADS_Workshop.getSiteKey(placeable)
    dialog.requestPending = false
    dialog.openingId = (dialog.openingId or 0) + 1
    dialog.typeValues = ADS_Workshop.getSiteTypes(point)
    local texts, selectedIndex = {}, 1
    local currentType = ADS_Workshop.getSiteType(placeable, point)
    for index, typeId in ipairs(dialog.typeValues) do
        local definition = ADS_Workshop.getType(typeId)
        texts[index] = g_i18n:getText(definition ~= nil and definition.titleKey or typeId)
        if currentType == typeId then
            selectedIndex = index
        end
    end
    dialog.siteNameText:setText(placeable.getName ~= nil and placeable:getName() or "")
    dialog.typeOption:setTexts(texts)
    dialog.typeOption:setState(selectedIndex)
    dialog.applyButton:setDisabled(false)
    g_gui:showDialog("ADS_WorkshopTypeDialog")
end

function ADS_WorkshopTypeDialog:onClickApply()
    if self.requestPending or self.vehicle == nil then
        return
    end
    local selectedType = self.typeValues[self.typeOption:getState()]
    if selectedType == nil then
        return
    end
    self.requestPending = true
    self.applyButton:setDisabled(true)
    local openingId = self.openingId
    ADS_WorkshopState.requestAction("setWorkshopSiteType", {siteKey = self.siteKey, type = selectedType},
        {vehicle = self.vehicle}, function(ok, reason)
            -- A response from an earlier opening must not close a new dialog.
            if self.vehicle == nil or self.openingId ~= openingId then
                return
            end
            self.requestPending = false
            self.applyButton:setDisabled(false)
            if ok then
                self:close()
            else
                InfoDialog.show(ADS_WorkshopState.getErrorMessage(reason))
            end
        end)
end

function ADS_WorkshopTypeDialog:onClickBack()
    self:close()
end

function ADS_WorkshopTypeDialog:onOpen()
    ADS_WorkshopTypeDialog:superClass().onOpen(self)
end

function ADS_WorkshopTypeDialog:onClose()
    self.vehicle = nil
    self.siteKey = nil
    local workshop = ADS_WorkshopDialog.INSTANCE
    if workshop ~= nil and workshop.isDialogOpen then
        workshop:refreshWorkshopSiteType()
    end
    ADS_WorkshopTypeDialog:superClass().onClose(self)
end

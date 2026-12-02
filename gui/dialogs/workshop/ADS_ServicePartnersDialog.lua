-- ==========================================================
--                   SERVICE PARTNERS DIALOG
-- ==========================================================
-- Lets the farm manager allow or revoke ADS service of the farm's vehicles
-- by another farm (ADS_Workshop.hasServicePartner). Opened from the ADS
-- menu; the server validates every change through the setServicePartner
-- action of ADS_WorkshopState.
ADS_ServicePartnersDialog = ADS_ServicePartnersDialog or {}
local M = ADS_ServicePartnersDialog
local dialogMt = Class(M, MessageDialog)
local modDirectory = g_currentModDirectory
local iconDirectory = modDirectory .. "images/icons/workshop/"

-- TODO(service-partners-preview): temporary single player preview. With no
-- other farm the dialog lists fake farms and the toggle only flips a local
-- flag, so the layout can be checked without a server. Remove it before
-- release: the button must then stay disabled in single player.
local PREVIEW_FARMS = {
    {farmId = 9001, name = "Preview farm A"},
    {farmId = 9002, name = "Preview farm B"}
}

-- Same green and red as the open/closed status of the workshop header.
local ALLOWED_COLOR = {0.455, 0.565, 0.115, 1}
local DENIED_COLOR = {0.8, 0.18, 0.12, 1}

local function text(key)
    return g_i18n:getText(key)
end

local function getOwnFarmId()
    local mission = g_currentMission
    local farmId = mission ~= nil and mission.getFarmId ~= nil and mission:getFarmId() or nil
    return farmId ~= nil and farmId > 0 and farmId or nil
end

local function isPreviewEnabled()
    return true
end

--- Other real farms of a multiplayer session, sorted by name; the preview
--- farms only when there is none and the preview is enabled.
local function collectFarms()
    local farmId = getOwnFarmId()
    local mission = g_currentMission
    local farms = {}
    if farmId ~= nil and mission.missionDynamicInfo ~= nil
        and mission.missionDynamicInfo.isMultiplayer and g_farmManager ~= nil then
        for _, farm in pairs(g_farmManager:getFarms()) do
            if farm.farmId > 0 and farm.farmId ~= farmId then
                farms[#farms + 1] = farm
            end
        end
        table.sort(farms, function(a, b)
            return a.name == b.name and a.farmId < b.farmId or a.name < b.name
        end)
    end
    if #farms == 0 and farmId ~= nil and isPreviewEnabled() then
        return PREVIEW_FARMS, true
    end
    return farms, false
end

-- ==========================================================
--                         LIFECYCLE
-- ==========================================================

function M.new(target, customMt)
    local self = MessageDialog.new(target, customMt or dialogMt)
    self.farms = {}
    self.selectedFarmId = nil
    self.previewRecord = {}
    self.rows = {}
    return self
end

function M.register()
    local dialog = M.new()
    g_gui:loadGui(modDirectory .. "gui/dialogs/workshop/ADS_ServicePartnersDialog.xml", "ADS_ServicePartnersDialog", dialog)
    if dialog.headerIcon ~= nil then
        dialog.headerIcon:setImageFilename(iconDirectory .. "own_staff_mechanic.dds")
    end
    dialog.accessList:setDataSource(dialog)
    dialog.accessList:setDelegate(dialog)
    M.INSTANCE = dialog
end

--- Whether the menu offers the dialog: another farm exists (or the preview).
function M.isAvailable()
    return #collectFarms() > 0
end

function M.show()
    if not M.isAvailable() then
        return
    end
    -- MessageDialog.INSTANCE is inherited; only our own controller holds the
    -- elements loaded from this dialog's XML.
    if rawget(M, "INSTANCE") == nil then M.register() end
    local dialog = M.INSTANCE
    dialog.pending = false
    dialog:updateContent()
    g_gui:showDialog("ADS_ServicePartnersDialog")
end

function M:onOpen()
    M:superClass().onOpen(self)
end

function M:onClose()
    self.pending = false
    M:superClass().onClose(self)
end

-- ==========================================================
--                         PRESENTATION
-- ==========================================================

function M:getRecord(farmId)
    if self.preview then
        return self.previewRecord
    end
    return farmId ~= nil and ADS_WorkshopState.get(ADS_Workshop.SERVICE_PARTNERS_MODULE, farmId) or {}
end

function M:updateContent()
    local farmId = getOwnFarmId()
    local farms, preview = collectFarms()
    self.farms = farms
    self.preview = preview

    local farm = farmId ~= nil and g_farmManager ~= nil and g_farmManager:getFarmById(farmId) or nil
    self.farmNameText:setText(farm ~= nil and farm.name or "-")

    local record = self:getRecord(farmId)
    local labels, state, partners = {}, 1, 0
    self.rows = {}
    for index, entry in ipairs(farms) do
        local allowed = record[tostring(entry.farmId)] == true
        labels[index] = entry.name
        self.rows[index] = {name = entry.name, allowed = allowed}
        if allowed then
            partners = partners + 1
        end
        if entry.farmId == self.selectedFarmId then
            state = index
        end
    end
    if #labels == 0 then
        labels[1] = "-"
    end
    self.selectedFarmId = farms[state] ~= nil and farms[state].farmId or nil
    self.farmOption:setTexts(labels)
    self.farmOption:setState(state)
    self.farmOption:setDisabled(#farms < 2)

    local enabled = self.selectedFarmId ~= nil and record[tostring(self.selectedFarmId)] == true
    local canManage = self.preview or (farmId ~= nil and ADS_WorkshopState.canManageFarm(farmId))
    self.toggleButton:setText(text(enabled and "ads_service_partners_revoke" or "ads_service_partners_grant"))
    self.toggleButton:setDisabled(self.selectedFarmId == nil or not canManage or self.pending == true)

    self.partnerCountText:setText(string.format(text("ads_service_partners_count"), partners))
    self.accessList:reloadData()

    local hint = text("ads_service_partners_hint")
    if not canManage then
        hint = hint .. " " .. text("ads_service_partners_manager_only")
    end
    self.hintText:setText(hint)
end

-- ----------------------------------------------------------
--                       ACCESS TABLE
-- ----------------------------------------------------------

function M:getNumberOfItemsInSection(list, section)
    return #self.rows
end

function M:populateCellForItemInSection(list, section, index, cell)
    local row = self.rows[index]
    if row == nil then
        return
    end
    cell:getAttribute("farmName"):setText(row.name)
    local status = cell:getAttribute("accessStatus")
    status:setText(text(row.allowed and "ads_service_partners_status_granted"
        or "ads_service_partners_status_none"))
    status:setTextColor(unpack(row.allowed and ALLOWED_COLOR or DENIED_COLOR))
end

-- ==========================================================
--                         CALLBACKS
-- ==========================================================

function M:onClickFarm(state)
    local farm = self.farms[state]
    self.selectedFarmId = farm ~= nil and farm.farmId or nil
    self:updateContent()
end

function M:onClickToggle()
    local partnerFarmId = self.selectedFarmId
    if partnerFarmId == nil or self.pending then
        return
    end
    local key = tostring(partnerFarmId)
    if self.preview then
        self.previewRecord[key] = not self.previewRecord[key] or nil
        self:updateContent()
        return
    end
    local farmId = getOwnFarmId()
    if farmId == nil or not ADS_WorkshopState.canManageFarm(farmId) then
        return
    end
    local record = self:getRecord(farmId)
    self.pending = true
    ADS_WorkshopState.requestAction("setServicePartner", {
        partnerFarmId = partnerFarmId,
        enabled = record[key] ~= true
    }, {farmId = farmId}, function(ok, reason)
        self.pending = false
        if not ok then
            InfoDialog.show(ADS_Workshop.formatReason(reason))
        end
        self:updateContent()
    end)
    self:updateContent()
end

function M:onClickBack()
    self:close()
end

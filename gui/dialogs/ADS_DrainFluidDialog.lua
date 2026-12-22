-- Keep the header's original mount until the final waste-disposal confirmation.
ADS_DrainFluidDialog = {}
ADS_DrainFluidDialog.INSTANCE = nil

local ADS_DrainFluidDialog_mt = Class(ADS_DrainFluidDialog, MessageDialog)
local modDirectory = g_currentModDirectory

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

local HEADER_ICON = "images/icons/workshop/badge_drain_fluid.dds"
local FLUID_ICONS = {
    motorOil = "images/icons/service/consumables/motorOil.dds",
    transmissionHydraulicOil = "images/icons/service/consumables/transmissionHydraulicOil.dds",
    hydraulicOil = "images/icons/service/consumables/hydraulicOil.dds",
    gearOil = "images/icons/service/consumables/gearOil.dds",
    coolant = "images/icons/service/consumables/coolant.dds"
}

-- Switcher step in liters, chosen by the volume currently in the system so
-- the list stays short for big trucks and precise for small tractors.
local VOLUME_STEPS = {
    { maxLiters = 20, step = 0.5 },
    { maxLiters = 60, step = 1 },
    { maxLiters = 200, step = 5 },
    { maxLiters = math.huge, step = 10 }
}

-- ==========================================================
--                          HELPERS
-- ==========================================================

local function getVehicleName(vehicle)
    if vehicle ~= nil then
        if vehicle.getFullName ~= nil then
            return vehicle:getFullName()
        elseif vehicle.getName ~= nil then
            return vehicle:getName()
        end
    end
    return "-"
end

local function formatLiters(value)
    return string.format("%.1f %s", tonumber(value) or 0, g_i18n:getText("ads_ws_liters_unit"))
end

local function getVolumeStep(liters)
    for _, entry in ipairs(VOLUME_STEPS) do
        if liters <= entry.maxLiters then
            return entry.step
        end
    end
    return 10
end

--- Drain amounts from one step up to the whole content; the last entry is
--- always the exact current volume so "everything" leaves nothing behind.
local function buildVolumeOptions(currentLiters)
    local values = {}
    local step = getVolumeStep(currentLiters)

    local value = step
    while value < currentLiters - step * 0.25 do
        table.insert(values, value)
        value = value + step
    end
    table.insert(values, currentLiters)

    return values
end

-- ==========================================================
--                        REGISTRATION
-- ==========================================================

function ADS_DrainFluidDialog.register()
    local dialog = ADS_DrainFluidDialog.new()
    g_gui:loadGui(modDirectory .. "gui/dialogs/ADS_DrainFluidDialog.xml", "ADS_DrainFluidDialog", dialog)
    if dialog.headerIcon ~= nil then
        dialog.headerIcon:setImageFilename(modDirectory .. HEADER_ICON)
    end
    -- rawset/rawget: the class inherits from MessageDialog, so a plain
    -- lookup of an unset INSTANCE falls through to the base class and returns
    -- a game dialog instead of ours.
    rawset(ADS_DrainFluidDialog, "INSTANCE", dialog)
end

local function getInstance()
    return rawget(ADS_DrainFluidDialog, "INSTANCE")
end

function ADS_DrainFluidDialog.new(target, customMt)
    local dialog = MessageDialog.new(target, customMt or ADS_DrainFluidDialog_mt)
    dialog.vehicle = nil
    dialog.consumableKey = nil
    dialog.volumeValues = {}
    dialog.selectedLiters = nil
    dialog.currentLiters = 0
    dialog.capacity = 0
    return dialog
end

function ADS_DrainFluidDialog.show(vehicle, consumableKey, fluidTitle, fromServicePoint)
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.showServiceRefusal(vehicle) then return end
    if vehicle == nil or consumableKey == nil or ADS_Consumables == nil
        or not ADS_Config.isSimplifiedServiceEnabled() then
        return
    end

    if not ADS_Consumables.isConsumableApplicable(vehicle, consumableKey) then
        InfoDialog.show(g_i18n:getText("ads_drain_not_applicable"))
        return
    end

    local _, capacity, level = ADS_Consumables.getFluidRoomLiters(vehicle, consumableKey)
    local currentLiters = capacity * level
    if capacity <= 0 or currentLiters < 0.05 then
        InfoDialog.show(g_i18n:getText("ads_drain_nothing"))
        return
    end

    if getInstance() == nil then
        ADS_DrainFluidDialog.register()
    end

    local dialog = getInstance()
    dialog.vehicle = vehicle
    dialog.headerMount = ADS_Headers ~= nil and ADS_Headers.getServiceMount(vehicle) or nil
    dialog.consumableKey = consumableKey
    dialog.fluidTitle = fluidTitle
    dialog.fromServicePoint = fromServicePoint
    dialog.capacity = capacity
    dialog.currentLiters = currentLiters
    dialog:updateContent()
    g_gui:showDialog("ADS_DrainFluidDialog")
end

-- ==========================================================
--                          CONTENT
-- ==========================================================

function ADS_DrainFluidDialog:updateContent()
    self.vehicleNameText:setText(getVehicleName(self.vehicle))
    self.fluidTitleText:setText(self.fluidTitle or "-")

    if self.fluidIcon ~= nil then
        local iconPath = FLUID_ICONS[self.consumableKey]
        self.fluidIcon:setVisible(iconPath ~= nil)
        if iconPath ~= nil then
            self.fluidIcon:setImageFilename(modDirectory .. iconPath)
        end
    end

    self.currentValueText:setText(string.format("%s / %s", formatLiters(self.currentLiters), formatLiters(self.capacity)))

    self.volumeValues = buildVolumeOptions(self.currentLiters)
    local texts = {}
    local allSuffix = g_i18n:getText("ads_drain_all_suffix")
    for index, value in ipairs(self.volumeValues) do
        texts[index] = formatLiters(value)
        if index == #self.volumeValues then
            texts[index] = texts[index] .. " " .. allSuffix
        end
    end

    -- Default is the whole content, as a full drain is the usual service.
    local defaultIndex = #self.volumeValues
    self.selectedLiters = self.volumeValues[defaultIndex]
    self.volumeOption:setTexts(texts)
    self.volumeOption:setState(defaultIndex)
    self:updateRemainingText()
end

function ADS_DrainFluidDialog:updateRemainingText()
    local remaining = math.max(self.currentLiters - (self.selectedLiters or 0), 0)
    self.remainingText:setText(string.format(g_i18n:getText("ads_drain_remaining"), formatLiters(remaining)))
end

-- ==========================================================
--                         CALLBACKS
-- ==========================================================

function ADS_DrainFluidDialog:onClickVolumeOption(state)
    if self.volumeValues[state] ~= nil then
        self.selectedLiters = self.volumeValues[state]
        self:updateRemainingText()
    end
end

function ADS_DrainFluidDialog:onClickDrain()
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.showServiceRefusal(self.vehicle) then return end
    local vehicle, consumableKey, liters = self.vehicle, self.consumableKey, self.selectedLiters
    local currentLiters = self.currentLiters
    local fromServicePoint = self.fromServicePoint
    local headerMount = self.headerMount
    self:close()
    if vehicle == nil or consumableKey == nil or liters == nil or not ADS_Config.isSimplifiedServiceEnabled() then
        return
    end

    -- The last option drains everything; sent as "all" so float rounding
    -- never leaves a trace of fluid in the system.
    local isAll = liters >= currentLiters
    local function drain()
        if not ADS_Config.isSimplifiedServiceEnabled() then return end
        if headerMount ~= nil and not ADS_Headers.isServiceMountCurrent(vehicle, headerMount) then return end
        local operation = "drain"
        if fromServicePoint then
            local blockKey = ADS_ServicePoints.getDrainBlockKey(vehicle, g_localPlayer, consumableKey)
            if blockKey ~= nil then
                InfoDialog.show(g_i18n:getText(blockKey))
                return
            end
            operation = ADS_ConsumableActionRequestEvent.FIELD_DRAIN
        end
        ADS_ConsumableActionRequestEvent.send(vehicle, consumableKey, operation, isAll and -1 or liters)
    end

    -- No waste drum nearby and no free spot for one: the fluid would be lost.
    if ADS_UsedFluids ~= nil and not ADS_UsedFluids.canCollect(vehicle, consumableKey, liters) then
        YesNoDialog.show(function(_, yes)
            if yes and vehicle ~= nil and not vehicle.isDeleted then
                drain()
            end
        end, nil, g_i18n:getText("ads_used_fluids_no_spot_confirm"), g_i18n:getText("ads_used_fluids_no_spot_title"))
        return
    end
    drain()
end

function ADS_DrainFluidDialog:onClickBack()
    self:close()
end

function ADS_DrainFluidDialog:onClose()
    self.vehicle = nil
    self.consumableKey = nil
    self.fromServicePoint = nil
    self.headerMount = nil
    ADS_DrainFluidDialog:superClass().onClose(self)
end

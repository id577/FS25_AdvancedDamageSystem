-- Shared gameplay settings require admin access. Personal tutorial, HUD and sound
-- preferences are available to every client and save immediately to its profile.
-- Dashboard, speedometer and light strip can use automatic or manual styles.
-- An open session tracks its own edits independently of incoming server settings.
ADS_SettingsPage = ADS_SettingsPage or {}
ADS_InGameSettings = ADS_SettingsPage

local M = ADS_InGameSettings

-- ==========================================================
--                         STATE INITIALIZATION
-- ==========================================================

local function initializeState()
    M.name = g_currentModName
    M.modDirectory = g_currentModDirectory
    M.steps = {}
    M.initialConfig = nil
    M.pendingConfig = nil
    M.ads_hasPendingSettingsChange = false
    M.embeddedPage = nil
end

-- ==========================================================
--                         HELPERS
-- ==========================================================

-- ----------------------------------------------------------
--                         CONFIGURATION
-- ----------------------------------------------------------

local function formatAh(val)
    local text = string.format("%.2f", val)
    text = text:gsub("(%..-)0+$", "%1")
    text = text:gsub("%.$", "")
    return text .. " Ah"
end

local function valuesDiffer(a, b)
    if type(a) == "number" or type(b) == "number" then
        return math.abs((tonumber(a) or 0) - (tonumber(b) or 0)) > 0.0001
    end

    return a ~= b
end

local function buildPendingConfigFromAdsConfig()
    local config = ADS_SettingsSyncEvent.captureConfig()
    config.tutorialMode = ADS_Config.TUTORIAL.MODE
    return config
end

local function getPendingConfig()
    if M.pendingConfig == nil then
        M.beginSettingsSession()
    end

    return M.pendingConfig
end

-- ----------------------------------------------------------
--                         GUI
-- ----------------------------------------------------------

local function getSettingsProfile(defaultProfileName)
    return g_gui:getProfile(defaultProfileName)
end

local function applyMultiTextOptionBackgroundProfile(option)
    if option == nil or option.elements == nil then
        return
    end

    for _, child in pairs(option.elements) do
        if child ~= nil and child.applyProfile ~= nil and child.profile == "fs25_multiTextOptionBg" then
            child:applyProfile("ads_settingsMultiTextOptionBg")
            return
        end
    end
end

-- The GUI resolves sizes when a profile is applied, so an element must be part
-- of its parent first: a percentage size applied to a parentless element is
-- resolved against the screen and smears the layout.
local function addProfiledElement(parent, element, profileName)
    if parent == nil or element == nil then
        return element
    end

    parent:addElement(element)
    element:loadProfile(getSettingsProfile(profileName), true)

    return element
end

-- Fleet card behind a settings row. It goes in first so it stays behind the
-- control and the label, and it stretches with the row.
local function addSettingsRowSurface(rowElement)
    if rowElement == nil then
        return nil
    end

    local surface = addProfiledElement(rowElement, RoundCornerElement.new(), "ads_menuTableRowSurface")
    if surface ~= nil then
        surface:onGuiSetupFinished()
    end

    return surface
end

local function addSettingsRowTitle(rowElement, title)
    local titleElement = addProfiledElement(rowElement, TextElement.new(), "ads_menuSettingsRowTitle")
    if titleElement ~= nil then
        titleElement:setText(title)
    end
    return titleElement
end

local function addSettingsTooltip(parentElement, tooltip)
    local tooltipElement = addProfiledElement(parentElement, TextElement.new(), "fs25_multiTextOptionTooltip")
    if tooltipElement ~= nil then
        tooltipElement.name = "ignore"
        tooltipElement:setText(tooltip)
    end
    return tooltipElement
end

local function addDisabledLockToSettingsRow(rowElement, optionElement, tooltip)
    if rowElement == nil or optionElement == nil then
        return nil
    end

    local lockButton = ButtonElement.new()
    lockButton.name = "iconDisabled"
    rowElement:addElement(lockButton)
    lockButton:loadProfile(getSettingsProfile("fs25_settingsMultiTextOptionLocked"), true)
    lockButton.target = M
    lockButton:setCallback("onClickCallback", "onClickSettingsLockedIcon")
    lockButton:setCallback("onFocusCallback", "onFocusSettingsLockedIcon")

    local lockTooltip = addSettingsTooltip(lockButton, tooltip)
    if lockTooltip ~= nil then
        lockTooltip:setPosition(unpack(GuiUtils.getNormalizedScreenValues("940px 0px", lockTooltip.position)))
    end

    lockButton:onGuiSetupFinished()
    if lockTooltip ~= nil then
        lockTooltip:onGuiSetupFinished()
    end
    lockButton:setDisabled(true)

    local oldSetDisabled = optionElement.setDisabled
    optionElement.setDisabled = function(element, disabled, ...)
        oldSetDisabled(element, disabled, ...)
        lockButton:setDisabled(not disabled)
    end

    optionElement.ads_disabledLockIcon = lockButton

    return lockButton
end

local function deleteElementById(page, elementId)
    local root = page.settingsPage or page.settingsLayout or page
    local element = root ~= nil and root:getDescendantById(elementId) or nil
    if element ~= nil then
        element:delete()
    end
end

-- ----------------------------------------------------------
--                         PAGE STATE
-- ----------------------------------------------------------

local function getCurrentSettingsPage()
    local embeddedPage = M.embeddedPage
    if embeddedPage ~= nil
        and embeddedPage.getCurrentSubCategory ~= nil
        and ADS_InGameMenuFrame ~= nil
        and ADS_InGameMenuFrame.SUB_CATEGORY ~= nil
        and embeddedPage:getCurrentSubCategory() == ADS_InGameMenuFrame.SUB_CATEGORY.SETTINGS then
        return embeddedPage
    end

    return nil
end

local function isCurrentMissionMultiplayer()
    return g_currentMission ~= nil
        and g_currentMission.missionDynamicInfo ~= nil
        and g_currentMission.missionDynamicInfo.isMultiplayer == true
end

local function canChangePersonalSettings()
    return g_currentMission ~= nil
        and g_currentMission.getIsClient ~= nil
        and g_currentMission:getIsClient()
end

local function canChangeADSSettings()
    return canChangePersonalSettings()
        and (not isCurrentMissionMultiplayer() or g_currentMission:getIsServer() or g_currentMission.isMasterUser)
end

local SETTINGS_ACCESS_RULES = {
    {"ads_resetSettings"},
    {"ads_consumablesWear"},
    {"ads_rescaleServiceIntervals"},
    {"ads_vehicleLifespan"},
    {"ads_passiveWear"},
    {"ads_headerSkips"},
    {"ads_mowerSkips"},
    {"ads_reinitializeVehicles"},
    {"ads_systemStressRate"},
    {"ads_batteryCapacity"},
    {"ads_alternatorMaxOutput"},
    {"ads_storageDischarge"},
    {"ads_mobileChargerBattery"},
    {"ads_electricityEnabled"},
    {"ads_electricityDualRate"},
    {"ads_electricityDayPrice", "electricityPricing"},
    {"ads_electricityNightPrice", "electricityNightPricing"},
    {"ads_instantInspection"},
    {"ads_parkVehicle"},
    {"ads_maintenancePrice"},
    {"ads_maintenanceDuration"},
    {"ads_selfRepairDuration"},
    {"ads_ownWorkshopManagement"},
    {"ads_ownWorkshopContractorStaff", "ownWorkshopManagement"},
    {"ads_ownWorkshopSalary", "ownWorkshopInternalStaff"},
    {"ads_ownWorkshopEquipmentPrice", "ownWorkshopManagement"},
    {"ads_ownWorkshopUpgradeDuration", "ownWorkshopManagement"},
    {"ads_dealerWorkshopAvailable"},
    {"ads_thermalSensitivity"},
    {"ads_temperatureChangeSpeed"},
    {"ads_parkedThermalSpeed"},
    {"ads_roomHeatLoss"},
    {"ads_radiatorDirtInfluence"},
    {"ads_warmingBoostPower"},
    {"ads_cloggingSpeed"},
    {"ads_lubricationDryingSpeed"},
    {"ads_fieldInspectionDuration"},
    {"ads_preShiftInspectionCache"},
    {"ads_aiOverloadAndOverheatControl"},
    {"ads_contractVehicleProtection"},
    {"ads_aiWorkerTargetStress", "aiControl"},
    {"ads_aiWorkerMinSpeed", "aiControl"},
    {"ads_aiWorkerSelfService"},
    {"ads_aiWorkerRefusal"},
    {"ads_warningMessages"},
    {"ads_debugMode"},
    {"ads_mainUpdateDelay"},
    {"ads_inactiveUpdateDelay"},
    {"ads_exhaustSmoke"},
    {"ads_smokeSettings", "exhaustSmoke"},
    {"ads_simplifiedService"},
    {"ads_usedFluids"},
    {"ads_triWallAutoLoad"},
    {"ads_equipmentPower"},
    {"ads_puddleFadeSpeed"},
    {"ads_instantEvacuation"},
    {"ads_workshopOpenHour", "dealerSchedule"},
    {"ads_workshopCloseHour", "dealerSchedule"},
}

local function updateSettingsAccess(page, pending)
    local permitted = canChangeADSSettings()
    local availability = {
        ownWorkshopManagement = pending.ownWorkshopManagement ~= false,
        ownWorkshopInternalStaff = pending.ownWorkshopManagement ~= false
            and not (ADS_OwnWorkshop ~= nil and ADS_OwnWorkshop.isContractorInstalled()
                and pending.ownWorkshopContractorStaff ~= false),
        aiControl = pending.aiOverloadControl == true,
        dealerSchedule = pending.dealerAlwaysAvailable ~= true,
        exhaustSmoke = pending.exhaustSmokeEnabled ~= false,
        electricityPricing = pending.electricityEnabled,
        electricityNightPricing = pending.electricityEnabled and pending.electricityDualRate
    }
    for _, rule in ipairs(SETTINGS_ACCESS_RULES) do
        local element = page[rule[1]]
        if element ~= nil then
            local dependencyAvailable = rule[2] == nil or availability[rule[2]]
            element:setDisabled(not permitted or not dependencyAvailable)
        end
    end
    for _, elementId in ipairs({"ads_tutorialMode", "ads_tutorialResetTips"}) do
        local element = page[elementId]
        if element ~= nil then element:setDisabled(not canChangePersonalSettings()) end
    end
end

local function refreshCurrentSettingsPage()
    local currentPage = getCurrentSettingsPage()
    if currentPage ~= nil then
        M:updateADSSettings(currentPage)
    end
end

local function setIndex(element, valueList, targetValue)
    local bestIndex = 1
    local bestDiff = math.huge

    for i, v in ipairs(valueList) do
        local diff = math.abs((tonumber(v) or 0) - (tonumber(targetValue) or 0))
        if diff < bestDiff then
            bestDiff = diff
            bestIndex = i
        end
    end

    element:setState(bestIndex)
end

local function setPendingValue(key, value)
    getPendingConfig()[key] = value
    M.ads_hasPendingSettingsChange = true
    refreshCurrentSettingsPage()
end

-- ----------------------------------------------------------
--                         OPTION DATA
-- ----------------------------------------------------------

local function createSteps(startVal, count, stepSize, formatter)
    local data = { values = {}, texts = {} }
    for i = 0, count - 1 do
        local val = startVal + (i * stepSize)
        table.insert(data.values, val)
        table.insert(data.texts, formatter and formatter(val) or tostring(val))
    end
    return data
end

-- ==========================================================
--                         CONFIGURATION SESSION
-- ==========================================================

function M.applyPendingConfigSideEffects(oldConfig, newConfig)
    if g_currentMission == nil or not g_currentMission:getIsServer() then
        return
    end

    if oldConfig == nil or newConfig == nil or ADS_Main == nil or ADS_Main.vehicles == nil then
        return
    end

    local parkVehicleChanged = valuesDiffer(oldConfig.parkVehicle, newConfig.parkVehicle)
    local instantInspectionEnabled = (oldConfig.instantInspection ~= true and newConfig.instantInspection == true)

    if not parkVehicleChanged and not instantInspectionEnabled then
        return
    end

    local states = AdvancedDamageSystem.STATUS

    for _, vehicle in pairs(ADS_Main.vehicles) do
        local spec = ADS_Maintenance ~= nil and ADS_Maintenance.getVehicleSpec ~= nil
            and ADS_Maintenance.getVehicleSpec(vehicle)
            or (vehicle ~= nil and (vehicle.spec_AdvancedDamageSystem or vehicle.spec_AdvancedDamageSystemImplement) or nil)
        if vehicle ~= nil and spec ~= nil
            and (vehicle.getIsADSExcluded == nil or not vehicle:getIsADSExcluded()) then
            local currentState = spec.currentState

            if parkVehicleChanged
                and currentState ~= states.READY
                and currentState ~= states.BROKEN
                and vehicle.spec_enterable ~= nil
                and vehicle.spec_enterable.setIsTabbable ~= nil then
                vehicle.spec_enterable:setIsTabbable(not newConfig.parkVehicle)
            end

            if instantInspectionEnabled and currentState == states.INSPECTION then
                if ADS_Maintenance.forceFinishService(vehicle) then
                    ADS_Maintenance.raiseLifecycleDirtyFlags(vehicle)
                end
            end
        end
    end
end

function M.rescaleVehicleBatteryCharge()
    if ADS_Main == nil or ADS_Main.vehicles == nil then
        return
    end

    for _, vehicle in pairs(ADS_Main.vehicles) do
        if vehicle ~= nil and vehicle.spec_AdvancedDamageSystem ~= nil and not vehicle:getIsADSExcluded() then
            ADS_Electrical.rescaleBatteryChargeFromSoc(vehicle)
            ADS_Electrical.markDirty(vehicle)
        end
    end
end

-- React to the actual transition on the server or its authoritative snapshot
-- on a client. Sending a request alone must not rescale the fleet.
function M.onSharedConfigChanged(previous, current)
    M.applyPendingConfigSideEffects(previous, current)
    if valuesDiffer(previous.batteryUsableCapacityFactor, current.batteryUsableCapacityFactor) then
        M.rescaleVehicleBatteryCharge()
    end
    local workshopChanged =
        valuesDiffer(previous.ownWorkshopManagement, current.ownWorkshopManagement) or
        valuesDiffer(previous.ownWorkshopContractorStaff, current.ownWorkshopContractorStaff) or
        valuesDiffer(previous.dealerAlwaysAvailable, current.dealerAlwaysAvailable) or
        valuesDiffer(previous.openHour, current.openHour) or
        valuesDiffer(previous.closeHour, current.closeHour)
    if workshopChanged and ADS_Main ~= nil and ADS_Main.forceWorkshopUpdate ~= nil then
        ADS_Main:forceWorkshopUpdate(true)
    end

    -- Follow the server for untouched controls. Keep both the original and
    -- the draft for an edited control until the player commits or reverts it.
    if M.pendingConfig ~= nil and M.initialConfig ~= nil then
        for key, value in pairs(current) do
            if not valuesDiffer(M.pendingConfig[key], M.initialConfig[key]) then
                M.initialConfig[key] = value
                M.pendingConfig[key] = value
            end
        end
        refreshCurrentSettingsPage()
    end
end

function M.commitPendingConfig(initial, pending)
    if initial == nil or pending == nil or not canChangeADSSettings() then return end
    local changes = {}
    for key, value in pairs(initial) do
        if valuesDiffer(pending[key], value) then
            changes[key] = pending[key]
        end
    end
    if next(changes) ~= nil then ADS_SettingsChangeEvent.send(changes) end
end

function M.beginSettingsSession()
    M.initialConfig = ADS_SettingsSyncEvent.captureConfig()
    M.pendingConfig = {tutorialMode = ADS_Config.TUTORIAL.MODE}
    for key, value in pairs(M.initialConfig) do M.pendingConfig[key] = value end
    M.ads_hasPendingSettingsChange = false
end

function M:onFrameClose()
    local initial, pending, edited = M.initialConfig, M.pendingConfig, M.ads_hasPendingSettingsChange
    M.initialConfig = nil
    M.pendingConfig = nil
    M.ads_hasPendingSettingsChange = false
    if edited then M.commitPendingConfig(initial, pending) end
end

-- ==========================================================
--                         PAGE LIFECYCLE
-- ==========================================================

function M:onClickSettingsLockedIcon()
end

function M:onFocusSettingsLockedIcon(icon)
    local page = M.embeddedPage
    if page ~= nil and page.settingsLayout ~= nil and page.settingsLayout.scrollToMakeElementVisible ~= nil then
        page.settingsLayout:scrollToMakeElementVisible(icon)
    end
end

local function fuelModeTexts()
    local texts = {}
    for index, kind in ipairs(ADS_Config.HUD_FUEL_MODES) do
        texts[index] = ADS_Units.label(kind)
    end
    return texts
end

function M:initializeSettingsPageControls(targetPage)
    local page = targetPage
    if page == nil or page.ads_initSettingsMenuDone then
        return
    end

    M:generateAllSteps()

    -- ----------------------------------------------------------
    --                         GENERAL
    -- ----------------------------------------------------------

    page.ads_tutorialMode = M:addBinaryOption(
        page,
        "onTutorialModeChanged",
        g_i18n:getText("ads_tutorialMode_label"),
        g_i18n:getText("ads_tutorialMode_tooltip")
    )
    page.ads_tutorialResetTips = M:addButtonOption(
        page,
        "onResetTutorialTipsClicked",
        g_i18n:getText("ads_tutorialResetTips_label"),
        g_i18n:getText("ads_tutorialResetTips_text"),
        g_i18n:getText("ads_tutorialResetTips_tooltip")
    )
    page.ads_warningMessages = M:addBinaryOption(
        page,
        "onWarningMessagesChanged",
        g_i18n:getText("ads_warningMessages_label"),
        g_i18n:getText("ads_warningMessages_tooltip")
    )
    page.ads_debugMode = M:addBinaryOption(
        page,
        "onDebugModeChanged",
        g_i18n:getText("ads_debugMode_label"),
        g_i18n:getText("ads_debugMode_tooltip")
    )
    page.ads_resetSettings = M:addButtonOption(
        page,
        "onResetSettingsClicked",
        g_i18n:getText("ads_resetSettings_label"),
        g_i18n:getText("ads_resetSettings_text"),
        g_i18n:getText("ads_resetSettings_tooltip")
    )

    -- ----------------------------------------------------------
    --                    GAMEPLAY AND BALANCE
    -- ----------------------------------------------------------

    M:addSectionHeader(page, g_i18n:getText("ads_settings_section_gameplay"))

    page.ads_instantEvacuation = M:addBinaryOption(
        page,
        "onInstantEvacuationChanged",
        g_i18n:getText("ads_instantEvacuation_label"),
        g_i18n:getText("ads_instantEvacuation_tooltip")
    )

    -- Smoke controls are suspended while the exhaust presets are being tuned.
    -- Keep callbacks and saved/networked settings for compatibility.
    --[[
    page.ads_exhaustSmoke = M:addBinaryOption(
        page,
        "onExhaustSmokeChanged",
        g_i18n:getText("ads_exhaustSmoke_label"),
        g_i18n:getText("ads_exhaustSmoke_tooltip")
    )
    page.ads_smokeSettings = M:addButtonOption(
        page, "onSmokeSettingsClicked",
        g_i18n:getText("ads_smokeSettings_title"),
        g_i18n:getText("ads_smokeSettings_open"),
        g_i18n:getText("ads_smokeSettings_tooltip")
    )
    ]]
    page.ads_simplifiedService = M:addBinaryOption(
        page,
        "onSimplifiedServiceChanged",
        g_i18n:getText("ads_simplifiedService_label"),
        g_i18n:getText("ads_simplifiedService_tooltip")
    )
    page.ads_usedFluids = M:addBinaryOption(
        page,
        "onUsedFluidsChanged",
        g_i18n:getText("ads_usedFluids_label"),
        g_i18n:getText("ads_usedFluids_tooltip")
    )
    page.ads_triWallAutoLoad = M:addBinaryOption(
        page,
        "onTriWallAutoLoadChanged",
        g_i18n:getText("ads_triWallAutoLoad_label"),
        g_i18n:getText("ads_triWallAutoLoad_tooltip")
    )
    page.ads_equipmentPower = M:addBinaryOption(
        page,
        "onEquipmentPowerChanged",
        g_i18n:getText("ads_equipmentPower_label"),
        g_i18n:getText("ads_equipmentPower_tooltip")
    )
    page.ads_puddleFadeSpeed = M:addMultiTextOption(
        page, "onPuddleFadeSpeedChanged",
        M.steps.puddleFadeSpeed.texts,
        g_i18n:getText("ads_puddleFadeSpeed_label"),
        g_i18n:getText("ads_puddleFadeSpeed_tooltip")
    )
    page.ads_cloggingSpeed = M:addMultiTextOption(
        page,
        "onCloggingSpeedChanged",
        M.steps.cloggingSpeed.texts,
        g_i18n:getText("ads_cloggingSpeed_label"),
        g_i18n:getText("ads_cloggingSpeed_tooltip")
    )
    page.ads_lubricationDryingSpeed = M:addMultiTextOption(
        page,
        "onLubricationDryingSpeedChanged",
        M.steps.lubricationDryingSpeed.texts,
        g_i18n:getText("ads_lubricationDryingSpeed_label"),
        g_i18n:getText("ads_lubricationDryingSpeed_tooltip")
    )
    page.ads_fieldInspectionDuration = M:addMultiTextOption(
        page,
        "onFieldInspectionDurationChanged",
        M.steps.fieldInspectionDuration.texts,
        g_i18n:getText("ads_fieldInspectionDuration_label"),
        g_i18n:getText("ads_fieldInspectionDuration_tooltip")
    )
    page.ads_preShiftInspectionCache = M:addBinaryOption(
        page,
        "onPreShiftInspectionCacheChanged",
        g_i18n:getText("ads_preShiftInspectionCache_label"),
        g_i18n:getText("ads_preShiftInspectionCache_tooltip")
    )

    -- ----------------------------------------------------------
    --                    SERVICE AND COMPONENTS
    -- ----------------------------------------------------------

    M:addSectionHeader(page, g_i18n:getText("ads_settings_section_service_wear"))

    page.ads_vehicleLifespan = M:addMultiTextOption(
        page, "onVehicleLifespanChanged",
        M.steps.vehicleLifespan.texts,
        g_i18n:getText("ads_vehicleLifespan_label"),
        g_i18n:getText("ads_vehicleLifespan_tooltip")
    )
    page.ads_consumablesWear = M:addMultiTextOption(
        page, "onConsumablesWearChanged",
        M.steps.consumablesWear.texts,
        g_i18n:getText("ads_consumablesWear_label"),
        g_i18n:getText("ads_consumablesWear_tooltip")
    )
    page.ads_rescaleServiceIntervals = M:addButtonOption(
        page, "onRescaleServiceIntervalsClicked",
        g_i18n:getText("ads_rescaleServiceIntervals_label"),
        g_i18n:getText("ads_rescaleServiceIntervals_text"),
        g_i18n:getText("ads_rescaleServiceIntervals_tooltip")
    )
    page.ads_systemStressRate = M:addMultiTextOption(
        page, "onSystemStressRateChanged",
        M.steps.systemStressRate.texts,
        g_i18n:getText("ads_systemStressRate_label"),
        g_i18n:getText("ads_systemStressRate_tooltip")
    )
    page.ads_passiveWear = M:addBinaryOption(
        page,
        "onPassiveWearChanged",
        g_i18n:getText("ads_passiveWear_label"),
        g_i18n:getText("ads_passiveWear_tooltip")
    )
    page.ads_headerSkips = M:addBinaryOption(
        page,
        "onHeaderSkipsChanged",
        g_i18n:getText("ads_headerSkips_label"),
        g_i18n:getText("ads_headerSkips_tooltip")
    )
    page.ads_mowerSkips = M:addBinaryOption(
        page,
        "onMowerSkipsChanged",
        g_i18n:getText("ads_mowerSkips_label"),
        g_i18n:getText("ads_mowerSkips_tooltip")
    )
    page.ads_reinitializeVehicles = M:addButtonOption(
        page,
        "onReinitializeVehiclesClicked",
        g_i18n:getText("ads_reinitializeVehicles_label"),
        g_i18n:getText("ads_reinitializeVehicles_text"),
        g_i18n:getText("ads_reinitializeVehicles_tooltip")
    )

    -- ----------------------------------------------------------
    --                         WORKSHOP
    -- ----------------------------------------------------------

    M:addSectionHeader(page, g_i18n:getText("ads_ws_header_title"))

    page.ads_instantInspection = M:addBinaryOption(
        page,
        "onInstantInspectionChanged",
        g_i18n:getText("ads_instantInspection_label"),
        g_i18n:getText("ads_instantInspection_tooltip")
    )

    page.ads_parkVehicle = M:addBinaryOption(
        page,
        "onParkVehicleChanged",
        g_i18n:getText("ads_parkVehicle_label"),
        g_i18n:getText("ads_parkVehicle_tooltip")
    )

    page.ads_maintenancePrice = M:addMultiTextOption(
        page,
        "onMaintenancePriceChanged",
        M.steps.maintPrice.texts,
        g_i18n:getText("ads_maintenancePrice_label"),
        g_i18n:getText("ads_maintenancePrice_tooltip")
    )

    page.ads_maintenanceDuration = M:addMultiTextOption(
        page,
        "onMaintenanceDurationChanged",
        M.steps.maintDuration.texts,
        g_i18n:getText("ads_maintenanceDuration_label"),
        g_i18n:getText("ads_maintenanceDuration_tooltip")
    )

    page.ads_ownWorkshopManagement = M:addBinaryOption(
        page, "onOwnWorkshopManagementChanged",
        g_i18n:getText("ads_ownWorkshopManagement_label"),
        g_i18n:getText("ads_ownWorkshopManagement_tooltip")
    )

    if ADS_OwnWorkshop ~= nil and ADS_OwnWorkshop.isContractorInstalled() then
        page.ads_ownWorkshopContractorStaff = M:addBinaryOption(
            page, "onOwnWorkshopContractorStaffChanged",
            g_i18n:getText("ads_ownWorkshopContractorStaff_label"),
            g_i18n:getText("ads_ownWorkshopContractorStaff_tooltip")
        )
    end

    page.ads_ownWorkshopSalary = M:addMultiTextOption(
        page, "onOwnWorkshopSalaryChanged",
        M.steps.ownWorkshopSalary.texts,
        g_i18n:getText("ads_ownWorkshopSalary_label"),
        g_i18n:getText("ads_ownWorkshopSalary_tooltip")
    )

    page.ads_ownWorkshopEquipmentPrice = M:addMultiTextOption(
        page, "onOwnWorkshopEquipmentPriceChanged",
        M.steps.ownWorkshopEquipmentPrice.texts,
        g_i18n:getText("ads_ownWorkshopEquipmentPrice_label"),
        g_i18n:getText("ads_ownWorkshopEquipmentPrice_tooltip")
    )

    page.ads_ownWorkshopUpgradeDuration = M:addMultiTextOption(
        page, "onOwnWorkshopUpgradeDurationChanged",
        M.steps.ownWorkshopUpgradeDuration.texts,
        g_i18n:getText("ads_ownWorkshopUpgradeDuration_label"),
        g_i18n:getText("ads_ownWorkshopUpgradeDuration_tooltip")
    )

    page.ads_selfRepairDuration = M:addMultiTextOption(
        page,
        "onSelfRepairDurationChanged",
        M.steps.selfRepairDuration.texts,
        g_i18n:getText("ads_selfRepairDuration_label"),
        g_i18n:getText("ads_selfRepairDuration_tooltip")
    )

    page.ads_dealerWorkshopAvailable = M:addBinaryOption(
        page,
        "onDealerWorkshopAvailableChanged",
        g_i18n:getText("ads_dealerWorkshopAvailable_label"),
        g_i18n:getText("ads_dealerWorkshopAvailable_tooltip")
    )

    -- TODO(workshop-differentiation): temporarily unavailable. Mobile and owned
    -- workshops run around the clock until the ADS_Workshop types get distinct
    -- service rules. Restore these rows together with the SETTINGS_SCHEMA and
    -- CONFIG_PERSISTENCE_FIELDS entries when that lands.
    -- page.ads_mobileWorkshopAvailable = M:addBinaryOption(
    --     page,
    --     "onMobileWorkshopAvailableChanged",
    --     g_i18n:getText("ads_mobileWorkshopAvailable_label"),
    --     g_i18n:getText("ads_mobileWorkshopAvailable_tooltip")
    -- )
    -- page.ads_ownWorkshopAvailable = M:addBinaryOption(
    --     page,
    --     "onOwnWorkshopAvailableChanged",
    --     g_i18n:getText("ads_ownWorkshopAvailable_label"),
    --     g_i18n:getText("ads_ownWorkshopAvailable_tooltip")
    -- )

    page.ads_workshopOpenHour = M:addMultiTextOption(
        page,
        "onWorkshopOpenHourChanged",
        M.steps.hours.texts,
        g_i18n:getText("ads_workshopOpenHour_label"),
        g_i18n:getText("ads_workshopOpenHour_tooltip")
    )

    page.ads_workshopCloseHour = M:addMultiTextOption(
        page,
        "onWorkshopCloseHourChanged",
        M.steps.hours.texts,
        g_i18n:getText("ads_workshopCloseHour_label"),
        g_i18n:getText("ads_workshopCloseHour_tooltip")
    )

    -- ----------------------------------------------------------
    --                         THERMAL MODEL
    -- ----------------------------------------------------------

    M:addSectionHeader(page, g_i18n:getText("ads_settings_section_thermal_model"))

    page.ads_thermalSensitivity = M:addMultiTextOption(
        page, "onThermalSensitivityChanged",
        M.steps.thermalSensitivity.texts,
        g_i18n:getText("ads_thermalSensitivity_label"),
        g_i18n:getText("ads_thermalSensitivity_tooltip")
    )
    page.ads_temperatureChangeSpeed = M:addMultiTextOption(
        page,
        "onTemperatureChangeSpeedChanged",
        M.steps.temperatureChangeSpeed.texts,
        g_i18n:getText("ads_temperatureChangeSpeed_label"),
        g_i18n:getText("ads_temperatureChangeSpeed_tooltip")
    )
    page.ads_parkedThermalSpeed = M:addMultiTextOption(
        page, "onParkedThermalSpeedChanged",
        M.steps.temperatureChangeSpeed.texts,
        g_i18n:getText("ads_parkedThermalSpeed_label"),
        g_i18n:getText("ads_parkedThermalSpeed_tooltip")
    )
    page.ads_roomHeatLoss = M:addMultiTextOption(
        page, "onRoomHeatLossChanged",
        M.steps.roomHeatLoss.texts,
        g_i18n:getText("ads_roomHeatLoss_label"),
        g_i18n:getText("ads_roomHeatLoss_tooltip")
    )
    page.ads_radiatorDirtInfluence = M:addMultiTextOption(
        page,
        "onRadiatorDirtInfluenceChanged",
        M.steps.radiatorDirtInfluence.texts,
        g_i18n:getText("ads_radiatorDirtInfluence_label"),
        g_i18n:getText("ads_radiatorDirtInfluence_tooltip")
    )
    page.ads_warmingBoostPower = M:addMultiTextOption(
        page,
        "onWarmingBoostPowerChanged",
        M.steps.thermalPower.texts,
        g_i18n:getText("ads_warmingBoostPower_label"),
        g_i18n:getText("ads_warmingBoostPower_tooltip")
    )

    -- ----------------------------------------------------------
    --                         ELECTRICAL MODEL
    -- ----------------------------------------------------------

    M:addSectionHeader(page, g_i18n:getText("ads_settings_section_battery_alternator"))

    page.ads_batteryCapacity = M:addMultiTextOption(
        page, "onBatteryCapacityChanged",
        M.steps.batteryCapacity.texts,
        g_i18n:getText("ads_batteryCapacity_label"),
        g_i18n:getText("ads_batteryCapacity_tooltip")
    )
    page.ads_alternatorMaxOutput = M:addMultiTextOption(
        page,
        "onAlternatorMaxOutputChanged",
        M.steps.alternatorMaxOutput.texts,
        g_i18n:getText("ads_alternatorMaxOutput_label"),
        g_i18n:getText("ads_alternatorMaxOutput_tooltip")
    )
    page.ads_storageDischarge = M:addMultiTextOption(
        page,
        "onStorageDischargeChanged",
        M.steps.storageDischarge.texts,
        g_i18n:getText("ads_storageDischarge_label"),
        g_i18n:getText("ads_storageDischarge_tooltip")
    )
    page.ads_mobileChargerBattery = M:addMultiTextOption(
        page,
        "onMobileChargerBatteryChanged",
        M.steps.mobileChargerBattery.texts,
        g_i18n:getText("ads_mobileChargerBattery_label"),
        g_i18n:getText("ads_mobileChargerBattery_tooltip")
    )
    page.ads_electricityEnabled = M:addBinaryOption(
        page, "onElectricityEnabledChanged",
        g_i18n:getText("ads_electricityEnabled_label"),
        g_i18n:getText("ads_electricityEnabled_tooltip")
    )
    page.ads_electricityDualRate = M:addBinaryOption(
        page, "onElectricityDualRateChanged",
        g_i18n:getText("ads_electricityDualRate_label"),
        g_i18n:getText("ads_electricityDualRate_tooltip")
    )
    page.ads_electricityDayPrice = M:addMultiTextOption(
        page, "onElectricityDayPriceChanged", M.steps.electricityPrice.texts,
        g_i18n:getText("ads_electricityDayPrice_label"),
        g_i18n:getText("ads_electricityDayPrice_tooltip")
    )
    page.ads_electricityNightPrice = M:addMultiTextOption(
        page, "onElectricityNightPriceChanged", M.steps.electricityPrice.texts,
        g_i18n:getText("ads_electricityNightPrice_label"),
        g_i18n:getText("ads_electricityNightPrice_tooltip")
    )

    -- ----------------------------------------------------------
    --                         AI AND OTHER
    -- ----------------------------------------------------------

    M:addSectionHeader(page, g_i18n:getText("ads_settings_section_other"))

    page.ads_aiOverloadAndOverheatControl = M:addBinaryOption(
        page,
        "onAiOverloadAndOverheatControlChanged",
        g_i18n:getText("ads_aiOverloadAndOverheatControl_label"),
        g_i18n:getText("ads_aiOverloadAndOverheatControl_tooltip")
    )
    page.ads_contractVehicleProtection = M:addBinaryOption(
        page,
        "onContractVehicleProtectionChanged",
        g_i18n:getText("ads_contractVehicleProtection_label"),
        g_i18n:getText("ads_contractVehicleProtection_tooltip")
    )
    page.ads_aiWorkerTargetStress = M:addMultiTextOption(
        page,
        "onAiWorkerTargetStressChanged",
        M.steps.aiWorkerTargetStress.texts,
        g_i18n:getText("ads_aiWorkerTargetStress_label"),
        g_i18n:getText("ads_aiWorkerTargetStress_tooltip")
    )
    page.ads_aiWorkerMinSpeed = M:addMultiTextOption(
        page,
        "onAiWorkerMinSpeedChanged",
        M.steps.aiWorkerMinSpeed.texts,
        g_i18n:getText("ads_aiWorkerMinSpeed_label"),
        g_i18n:getText("ads_aiWorkerMinSpeed_tooltip")
    )
    page.ads_aiWorkerSelfService = M:addBinaryOption(
        page,
        "onAiWorkerSelfServiceChanged",
        g_i18n:getText("ads_aiWorkerSelfService_label"),
        g_i18n:getText("ads_aiWorkerSelfService_tooltip")
    )
    page.ads_aiWorkerRefusal = M:addBinaryOption(
        page,
        "onAiWorkerRefusalChanged",
        g_i18n:getText("ads_aiWorkerRefusal_label"),
        g_i18n:getText("ads_aiWorkerRefusal_tooltip")
    )

    -- ----------------------------------------------------------
    --                         PERFORMANCE
    -- ----------------------------------------------------------

    M:addSectionHeader(page, g_i18n:getText("ads_settings_section_performance"))

    page.ads_mainUpdateDelay = M:addMultiTextOption(
        page,
        "onMainUpdateDelayChanged",
        M.steps.mainUpdateDelay.texts,
        g_i18n:getText("ads_mainUpdateDelay_label"),
        g_i18n:getText("ads_mainUpdateDelay_tooltip")
    )
    page.ads_inactiveUpdateDelay = M:addMultiTextOption(
        page,
        "onInactiveUpdateDelayChanged",
        M.steps.inactiveUpdateDelay.texts,
        g_i18n:getText("ads_inactiveUpdateDelay_label"),
        g_i18n:getText("ads_inactiveUpdateDelay_tooltip")
    )

    -- ----------------------------------------------------------
    --                         HUD
    -- ----------------------------------------------------------

    -- Personal preferences of the local player: applied and saved at once,
    -- outside the synchronized server settings session.
    M:addSectionHeader(page, g_i18n:getText("ads_settings_section_hud"))

    page.ads_hudBrandedDashboards = M:addBinaryOption(
        page,
        "onHudBrandedDashboardsChanged",
        g_i18n:getText("ads_hudBrandedDashboards_label"),
        g_i18n:getText("ads_hudBrandedDashboards_tooltip")
    )
    page.ads_hudDashboard = M:addMultiTextOption(
        page,
        "onHudDashboardChanged",
        M.steps.hudDashboard,
        g_i18n:getText("ads_hudDashboard"),
        g_i18n:getText("ads_hudDashboard_tooltip")
    )
    page.ads_hudSpeedMeter = M:addMultiTextOption(
        page,
        "onHudSpeedMeterChanged",
        M.steps.hudSpeedMeter,
        g_i18n:getText("ads_hudSpeedMeter_label"),
        g_i18n:getText("ads_hudSpeedMeter_tooltip")
    )
    page.ads_hudShowOdometer = M:addBinaryOption(
        page,
        "onHudShowOdometerChanged",
        g_i18n:getText("ads_hudShowOdometer_label"),
        g_i18n:getText("ads_hudShowOdometer_tooltip")
    )
    page.ads_hudShowLightSymbols = M:addMultiTextOption(
        page,
        "onHudShowLightSymbolsChanged",
        M.steps.hudLightSymbols,
        g_i18n:getText("ads_hudShowLightSymbols_label"),
        g_i18n:getText("ads_hudShowLightSymbols_tooltip")
    )
    page.ads_hudBackgroundOpacity = M:addMultiTextOption(
        page,
        "onHudBackgroundOpacityChanged",
        M.steps.hudBackgroundOpacity.texts,
        g_i18n:getText("ads_hudBackgroundOpacity_label"),
        g_i18n:getText("ads_hudBackgroundOpacity_tooltip")
    )
    page.ads_hudUnitSystem = M:addMultiTextOption(
        page,
        "onHudUnitSystemChanged",
        M.steps.hudUnitSystem,
        g_i18n:getText("ads_units_label"),
        g_i18n:getText("ads_units_tooltip")
    )
    page.ads_hudFuelUnit = M:addMultiTextOption(
        page,
        "onHudFuelUnitChanged",
        fuelModeTexts(),
        g_i18n:getText("ads_hudFuelUnit_label"),
        g_i18n:getText("ads_hudFuelUnit_tooltip")
    )

    page.ads_hudSoftFocusCone = M:addBinaryOption(
        page,
        "onHudSoftFocusConeChanged",
        g_i18n:getText("ads_hudSoftFocusCone_label"),
        g_i18n:getText("ads_hudSoftFocusCone_tooltip")
    )

    deleteElementById(page, "subTitlePrefab")
    deleteElementById(page, "binaryPrefab")
    deleteElementById(page, "multiPrefab")

    page.settingsLayout:invalidateLayout()
    page.ads_initSettingsMenuDone = true
end

function M:activateEmbeddedSettingsPage(page)
    if page == nil then
        return
    end

    self.embeddedPage = page

    if self.pendingConfig == nil then
        M.beginSettingsSession()
    end

    self:updateADSPageVisibility(page)

    if not canChangePersonalSettings() then
        return
    end

    self:initializeSettingsPageControls(page)
    if page.settingsSlider ~= nil and page.settingsSlider.setDataElement ~= nil then
        page.settingsSlider:setDataElement(page.settingsLayout)
    end
    M.registerEmbeddedFocus(page)
    self:updateADSPageVisibility(page)
    self:updateADSSettings(page)
end

function M.registerEmbeddedFocus(page)
    if page == nil
        or page.ads_settingsFocusLoaded
        or page.settingsLayout == nil
        or FocusManager == nil
        or FocusManager.loadElementFromCustomValues == nil then
        return
    end

    local currentGui = FocusManager.currentGui
    if page.name ~= nil and FocusManager.setGui ~= nil then
        FocusManager:setGui(page.name)
    end

    if FocusManager.removeElement ~= nil then
        FocusManager:removeElement(page.settingsLayout)
    end
    FocusManager:loadElementFromCustomValues(page.settingsLayout)

    if currentGui ~= nil and FocusManager.setGui ~= nil then
        FocusManager:setGui(currentGui)
    end

    page.ads_settingsFocusLoaded = true
end

function M:updateADSPageVisibility(targetPage)
    local page = targetPage
    if page == nil then
        return
    end

    local canChangeSettings = canChangePersonalSettings()

    if page.noPermissionText ~= nil then
        page.noPermissionText:setVisible(not canChangeSettings)
    end
    if page.settingsLayout ~= nil then
        page.settingsLayout:setVisible(canChangeSettings and page.ads_initSettingsMenuDone == true)
    end
    if page.settingsSliderBox ~= nil then
        page.settingsSliderBox:setVisible(canChangeSettings and page.ads_initSettingsMenuDone == true)
    end
    if page.settingsTooltipSeparator ~= nil then
        page.settingsTooltipSeparator:setVisible(canChangeSettings and page.ads_initSettingsMenuDone == true)
    end
end

function M:updateADSSettings(currentPage)
    if currentPage == nil or not currentPage.ads_initSettingsMenuDone then return end

    local steps = M.steps
    local pending = M.pendingConfig or buildPendingConfigFromAdsConfig()
    local tutorialOption = currentPage.ads_tutorialMode

    setIndex(currentPage.ads_mainUpdateDelay, steps.mainUpdateDelay.values, pending.mainUpdateDelay)
    setIndex(currentPage.ads_inactiveUpdateDelay, steps.inactiveUpdateDelay.values, pending.inactiveUpdateDelay)

    setIndex(currentPage.ads_systemStressRate, steps.systemStressRate.values, pending.systemStressGlobalMultiplier)
    setIndex(currentPage.ads_batteryCapacity, steps.batteryCapacity.values, pending.batteryUsableCapacityFactor)
    setIndex(currentPage.ads_alternatorMaxOutput, steps.alternatorMaxOutput.values, pending.alternatorMaxOutput)
    setIndex(currentPage.ads_storageDischarge, steps.storageDischarge.values, pending.storageDischargeFactor)
    setIndex(currentPage.ads_mobileChargerBattery, steps.mobileChargerBattery.values, pending.mobileChargerBattery)
    currentPage.ads_electricityEnabled:setIsChecked(pending.electricityEnabled, false, false)
    currentPage.ads_electricityDualRate:setIsChecked(pending.electricityDualRate, false, false)
    setIndex(currentPage.ads_electricityDayPrice, steps.electricityPrice.values, pending.electricityDayPrice)
    setIndex(currentPage.ads_electricityNightPrice, steps.electricityPrice.values, pending.electricityNightPrice)
    setIndex(currentPage.ads_consumablesWear, steps.consumablesWear.values, pending.consumablesWearMultiplier)
    setIndex(currentPage.ads_vehicleLifespan, steps.vehicleLifespan.values, pending.vehicleLifespan)
    setIndex(currentPage.ads_maintenancePrice, steps.maintPrice.values, pending.globalPriceMultiplier * 100)
    setIndex(currentPage.ads_maintenanceDuration, steps.maintDuration.values, pending.globalTimeMultiplier * 100)
    setIndex(currentPage.ads_ownWorkshopSalary, steps.ownWorkshopSalary.values, pending.ownWorkshopSalary * 100)
    setIndex(currentPage.ads_ownWorkshopEquipmentPrice, steps.ownWorkshopEquipmentPrice.values, pending.ownWorkshopEquipmentPrice * 100)
    setIndex(currentPage.ads_ownWorkshopUpgradeDuration, steps.ownWorkshopUpgradeDuration.values, pending.ownWorkshopUpgradeDuration * 100)
    setIndex(currentPage.ads_selfRepairDuration, steps.selfRepairDuration.values, pending.selfRepairSecondsPerNormHour)
    setIndex(currentPage.ads_thermalSensitivity, steps.thermalSensitivity.values, pending.engineMaxHeat)
    setIndex(currentPage.ads_temperatureChangeSpeed, steps.temperatureChangeSpeed.values, pending.temperatureChangeSpeed)
    setIndex(currentPage.ads_parkedThermalSpeed, steps.temperatureChangeSpeed.values, pending.parkedThermalSpeed)
    setIndex(currentPage.ads_roomHeatLoss, steps.roomHeatLoss.values, pending.roomHeatLoss)
    setIndex(currentPage.ads_radiatorDirtInfluence, steps.radiatorDirtInfluence.values, pending.maxDirtInfluence)
    setIndex(currentPage.ads_warmingBoostPower, steps.thermalPower.values, pending.warmingBoostPower)
    setIndex(currentPage.ads_cloggingSpeed, steps.cloggingSpeed.values, pending.cloggingSpeed)
    setIndex(currentPage.ads_lubricationDryingSpeed, steps.lubricationDryingSpeed.values, pending.lubricationDryingSpeed)
    if currentPage.ads_puddleFadeSpeed ~= nil then
        setIndex(currentPage.ads_puddleFadeSpeed, steps.puddleFadeSpeed.values, pending.puddleFadeSpeed)
    end
    setIndex(currentPage.ads_fieldInspectionDuration, steps.fieldInspectionDuration.values, pending.fieldInspectionDuration)
    setIndex(currentPage.ads_aiWorkerTargetStress, steps.aiWorkerTargetStress.values, pending.aiWorkerTargetStress)
    setIndex(currentPage.ads_aiWorkerMinSpeed, steps.aiWorkerMinSpeed.values, pending.aiWorkerMinSpeed)
    if tutorialOption ~= nil then
        tutorialOption:setIsChecked(ADS_Config.TUTORIAL.MODE == true, false, false)
    end
    currentPage.ads_instantInspection:setIsChecked(pending.instantInspection, false, false)
    if currentPage.ads_ownWorkshopManagement ~= nil then
        currentPage.ads_ownWorkshopManagement:setIsChecked(pending.ownWorkshopManagement ~= false, false, false)
    end
    if currentPage.ads_ownWorkshopContractorStaff ~= nil then
        currentPage.ads_ownWorkshopContractorStaff:setIsChecked(pending.ownWorkshopContractorStaff ~= false, false, false)
    end
    currentPage.ads_parkVehicle:setIsChecked(pending.parkVehicle, false, false)
    currentPage.ads_passiveWear:setIsChecked(pending.passiveWearEnabled, false, false)
    currentPage.ads_headerSkips:setIsChecked(pending.headerSkipsEnabled, false, false)
    currentPage.ads_mowerSkips:setIsChecked(pending.mowerSkipsEnabled, false, false)
    currentPage.ads_warningMessages:setIsChecked(pending.enableWarningMessages, false, false)
    currentPage.ads_aiOverloadAndOverheatControl:setIsChecked(pending.aiOverloadControl, false, false)
    currentPage.ads_contractVehicleProtection:setIsChecked(pending.contractVehicleProtection, false, false)
    currentPage.ads_aiWorkerSelfService:setIsChecked(pending.aiWorkerSelfService == true, false, false)
    currentPage.ads_aiWorkerRefusal:setIsChecked(pending.aiWorkerRefusal == true, false, false)
    currentPage.ads_dealerWorkshopAvailable:setIsChecked(pending.dealerAlwaysAvailable, false, false)
    currentPage.ads_preShiftInspectionCache:setIsChecked(pending.preShiftInspectionCache, false, false)
    currentPage.ads_debugMode:setIsChecked(pending.debugMode, false, false)
    if currentPage.ads_exhaustSmoke ~= nil then
        currentPage.ads_exhaustSmoke:setIsChecked(pending.exhaustSmokeEnabled, false, false)
    end
    if currentPage.ads_usedFluids ~= nil then
        currentPage.ads_usedFluids:setIsChecked(pending.usedFluidsEnabled ~= false, false, false)
    end
    if currentPage.ads_equipmentPower ~= nil then
        currentPage.ads_equipmentPower:setIsChecked(pending.equipmentNeedsPower ~= false, false, false)
    end
    if currentPage.ads_triWallAutoLoad ~= nil then
        currentPage.ads_triWallAutoLoad:setIsChecked(pending.triWallAutoLoad ~= false, false, false)
    end
    if currentPage.ads_simplifiedService ~= nil then
        currentPage.ads_simplifiedService:setIsChecked(pending.manualDrainEnabled == false, false, false)
    end
    if currentPage.ads_instantEvacuation ~= nil then
        currentPage.ads_instantEvacuation:setIsChecked(pending.instantEvacuation == true, false, false)
    end
    currentPage.ads_hudBrandedDashboards:setIsChecked(ADS_Config.HUD.BRANDED_DASHBOARDS, false, false)
    currentPage.ads_hudDashboard:setState(ADS_Config.HUD.DASHBOARD)
    currentPage.ads_hudSpeedMeter:setState(ADS_Config.HUD.CUSTOM_SPEED_METER and ADS_Config.HUD.SPEED_METER_STYLE + 1 or 1)
    currentPage.ads_hudShowOdometer:setIsChecked(ADS_Config.HUD.SHOW_ODOMETER, false, false)
    currentPage.ads_hudShowLightSymbols:setState(ADS_Config.HUD.SHOW_LIGHT_SYMBOLS and ADS_Config.HUD.LIGHT_SYMBOL_STYLE + 1 or 1)
    setIndex(currentPage.ads_hudBackgroundOpacity, steps.hudBackgroundOpacity.values, ADS_Config.HUD.BACKGROUND_OPACITY_BOOST)
    currentPage.ads_hudUnitSystem:setState(ADS_Config.HUD.UNIT_SYSTEM)
    currentPage.ads_hudFuelUnit:setTexts(fuelModeTexts())
    currentPage.ads_hudFuelUnit:setState(ADS_Config.HUD.FUEL_MODE)
    currentPage.ads_hudSoftFocusCone:setIsChecked(ADS_Config.HUD.SOFT_FOCUS_CONE, false, false)
    setIndex(currentPage.ads_workshopOpenHour, steps.hours.values, pending.openHour)
    setIndex(currentPage.ads_workshopCloseHour, steps.hours.values, pending.closeHour)

    updateSettingsAccess(currentPage, pending)
end

-- ==========================================================
--                         SETTINGS CALLBACKS
-- ==========================================================

-- ----------------------------------------------------------
--                      GENERAL AND COMPONENTS
-- ----------------------------------------------------------

function M:onConsumablesWearChanged(state)
    setPendingValue("consumablesWearMultiplier", M.steps.consumablesWear.values[state])
end

function M:onTutorialModeChanged(state, optionElement)
    if not canChangePersonalSettings() then return end
    local newValue = false

    if optionElement ~= nil and optionElement.getIsChecked ~= nil then
        newValue = optionElement:getIsChecked()
    elseif M.embeddedPage ~= nil
        and M.embeddedPage.ads_tutorialMode ~= nil
        and M.embeddedPage.ads_tutorialMode.getIsChecked ~= nil then
        newValue = M.embeddedPage.ads_tutorialMode:getIsChecked()
    elseif BinaryOptionElement ~= nil and state == BinaryOptionElement.STATE_RIGHT then
        newValue = true
    elseif type(state) == "boolean" then
        newValue = not state
    end

    ADS_Config.setTutorialMode(newValue)
    if M.pendingConfig ~= nil then M.pendingConfig.tutorialMode = newValue end
    refreshCurrentSettingsPage()
end

function M:onResetTutorialTipsClicked()
    if not canChangePersonalSettings() then return end
    local mission = g_currentMission

    YesNoDialog.show(function(shouldReset)
        if shouldReset and g_currentMission == mission and canChangePersonalSettings() then
            ADS_Config.resetTutorialMessages()
        end
    end, nil, g_i18n:getText("ads_tutorialResetConfirm_message"), g_i18n:getText("ads_tutorialResetConfirm_title"))
end

function M.showRescaleServiceIntervalsResult(changedCount)
    InfoDialog.show(string.format(g_i18n:getText("ads_rescaleServiceIntervals_result"), changedCount or 0))
end

function M:onRescaleServiceIntervalsClicked()
    if not canChangeADSSettings() then
        return
    end

    YesNoDialog.show(function(shouldRescale)
        if not shouldRescale or not canChangeADSSettings() then
            return
        end

        -- Commit the selected wear rate before the ordered request reaches the server.
        M:onFrameClose()
        M.beginSettingsSession()
        refreshCurrentSettingsPage()
        if g_currentMission:getIsServer() then
            M.showRescaleServiceIntervalsResult(ADS_Maintenance.rescaleServiceIntervals())
        else
            ADS_ServiceIntervalRescaleEvent.sendToServer()
        end
    end, nil, g_i18n:getText("ads_rescaleServiceIntervalsConfirm_message"), g_i18n:getText("ads_rescaleServiceIntervalsConfirm_title"))
end

function M:onVehicleLifespanChanged(state)
    setPendingValue("vehicleLifespan", M.steps.vehicleLifespan.values[state])
end

function M:onPassiveWearChanged(state)
    setPendingValue("passiveWearEnabled", (state == BinaryOptionElement.STATE_RIGHT))
end
function M:onHeaderSkipsChanged(state)
    setPendingValue("headerSkipsEnabled", (state == BinaryOptionElement.STATE_RIGHT))
end
function M:onMowerSkipsChanged(state)
    setPendingValue("mowerSkipsEnabled", (state == BinaryOptionElement.STATE_RIGHT))
end

function M.showReinitializeVehiclesResult(reinitializedCount, busyCount, skippedCount)
    local message = string.format(
        g_i18n:getText("ads_reinitializeVehicles_result"),
        tonumber(reinitializedCount) or 0,
        tonumber(busyCount) or 0,
        tonumber(skippedCount) or 0
    )

    if InfoDialog ~= nil and InfoDialog.show ~= nil then
        InfoDialog.show(message)
    else
        print("ADS: " .. message)
    end
end

function M:onReinitializeVehiclesClicked()
    if not canChangeADSSettings() then
        return
    end

    YesNoDialog.show(function(shouldReinitialize)
        if not shouldReinitialize then
            return
        end

        M:onFrameClose()
        M.beginSettingsSession()

        if g_currentMission:getIsServer() then
            local reinitializedCount, busyCount, skippedCount = AdvancedDamageSystem.reinitializeAllVehicles()
            M.showReinitializeVehiclesResult(reinitializedCount, busyCount, skippedCount)
        else
            ADS_ReinitializeVehiclesEvent.sendToServer()
        end
    end, nil, g_i18n:getText("ads_reinitializeVehiclesConfirm_message"), g_i18n:getText("ads_reinitializeVehiclesConfirm_title"))
end

-- ----------------------------------------------------------
--                         MAINTENANCE AND WORKSHOP
-- ----------------------------------------------------------

function M:onInstantInspectionChanged(state)
    setPendingValue("instantInspection", (state == BinaryOptionElement.STATE_RIGHT))
end

function M:onParkVehicleChanged(state)
    setPendingValue("parkVehicle", (state == BinaryOptionElement.STATE_RIGHT))
end

function M:onOwnWorkshopManagementChanged(state)
    setPendingValue("ownWorkshopManagement", state == BinaryOptionElement.STATE_RIGHT)
end

function M:onOwnWorkshopContractorStaffChanged(state)
    setPendingValue("ownWorkshopContractorStaff", state == BinaryOptionElement.STATE_RIGHT)
end

function M:onOwnWorkshopSalaryChanged(state)
    setPendingValue("ownWorkshopSalary", M.steps.ownWorkshopSalary.values[state] / 100)
end

function M:onOwnWorkshopEquipmentPriceChanged(state)
    setPendingValue("ownWorkshopEquipmentPrice", M.steps.ownWorkshopEquipmentPrice.values[state] / 100)
end

function M:onOwnWorkshopUpgradeDurationChanged(state)
    setPendingValue("ownWorkshopUpgradeDuration", M.steps.ownWorkshopUpgradeDuration.values[state] / 100)
end

function M:onMaintenancePriceChanged(state)
    setPendingValue("globalPriceMultiplier", M.steps.maintPrice.values[state] / 100)
end

function M:onMaintenanceDurationChanged(state)
    setPendingValue("globalTimeMultiplier", M.steps.maintDuration.values[state] / 100)
end

function M:onSelfRepairDurationChanged(state)
    setPendingValue("selfRepairSecondsPerNormHour", M.steps.selfRepairDuration.values[state])
end

function M:onDealerWorkshopAvailableChanged(state)
    setPendingValue("dealerAlwaysAvailable", (state == BinaryOptionElement.STATE_RIGHT))
end

-- TODO(workshop-differentiation): restore with the commented-out settings
-- rows.
-- function M:onMobileWorkshopAvailableChanged(state)
--     setPendingValue("mobileAlwaysAvailable", (state == BinaryOptionElement.STATE_RIGHT))
-- end

-- function M:onOwnWorkshopAvailableChanged(state)
--     setPendingValue("ownAlwaysAvailable", (state == BinaryOptionElement.STATE_RIGHT))
-- end

function M:onWorkshopOpenHourChanged(state)
    local pending = getPendingConfig()
    local newOpen = M.steps.hours.values[state]
    local currentClose = pending.closeHour

    if newOpen >= currentClose then
        currentClose = newOpen + 1
        if currentClose > 23 then
            currentClose = 23
            newOpen = 22
        end
        pending.closeHour = currentClose
    end

    pending.openHour = newOpen
    M.ads_hasPendingSettingsChange = true
    refreshCurrentSettingsPage()
end

function M:onWorkshopCloseHourChanged(state)
    local pending = getPendingConfig()
    local newClose = M.steps.hours.values[state]
    local currentOpen = pending.openHour

    if currentOpen >= newClose then
        currentOpen = newClose - 1
        if currentOpen < 0 then
            currentOpen = 0
            newClose = 1
        end
        pending.openHour = currentOpen
    end

    pending.closeHour = newClose
    M.ads_hasPendingSettingsChange = true
    refreshCurrentSettingsPage()
end

-- ----------------------------------------------------------
--                         SYSTEM MODELS AND FIELD CARE
-- ----------------------------------------------------------

function M:onSystemStressRateChanged(state)
    setPendingValue("systemStressGlobalMultiplier", M.steps.systemStressRate.values[state])
end

function M:onBatteryCapacityChanged(state)
    setPendingValue("batteryUsableCapacityFactor", M.steps.batteryCapacity.values[state])
end

function M:onAlternatorMaxOutputChanged(state)
    setPendingValue("alternatorMaxOutput", M.steps.alternatorMaxOutput.values[state])
end

function M:onEquipmentPowerChanged(state)
    setPendingValue("equipmentNeedsPower", state == BinaryOptionElement.STATE_RIGHT)
end

function M:onMobileChargerBatteryChanged(state)
    setPendingValue("mobileChargerBattery", M.steps.mobileChargerBattery.values[state])
end

function M:onStorageDischargeChanged(state)
    setPendingValue("storageDischargeFactor", M.steps.storageDischarge.values[state])
end

function M:onElectricityEnabledChanged(state)
    setPendingValue("electricityEnabled", state == BinaryOptionElement.STATE_RIGHT)
end

function M:onElectricityDualRateChanged(state)
    setPendingValue("electricityDualRate", state == BinaryOptionElement.STATE_RIGHT)
end

function M:onElectricityDayPriceChanged(state)
    setPendingValue("electricityDayPrice",
        ADS_Config.normalizeElectricityPrice("DAY_PRICE", M.steps.electricityPrice.values[state]))
end

function M:onElectricityNightPriceChanged(state)
    setPendingValue("electricityNightPrice",
        ADS_Config.normalizeElectricityPrice("NIGHT_PRICE", M.steps.electricityPrice.values[state]))
end

function M:onThermalSensitivityChanged(state)
    local val = M.steps.thermalSensitivity.values[state]
    local pending = getPendingConfig()

    -- The sensitivity is the full-load heat ceiling of the engine. Every
    -- transmission type keeps its configured ladder (manual < powershift <
    -- CVT) by being rescaled with the same factor the CVT ceiling moves, so
    -- the Default state leaves the balance values untouched.
    local cvtMaxHeat = tonumber(pending.transMaxHeat)
    local scale = (cvtMaxHeat ~= nil and cvtMaxHeat > 0) and (val / cvtMaxHeat) or 1

    pending.engineMaxHeat = val
    pending.transMaxHeat = val

    local manualMaxHeat = tonumber(pending.transManualMaxHeat)
    if manualMaxHeat ~= nil then
        pending.transManualMaxHeat = manualMaxHeat * scale
    end

    local powershiftMaxHeat = tonumber(pending.transPsMaxHeat)
    if powershiftMaxHeat ~= nil then
        pending.transPsMaxHeat = powershiftMaxHeat * scale
    end

    M.ads_hasPendingSettingsChange = true
    refreshCurrentSettingsPage()
end

function M:onTemperatureChangeSpeedChanged(state)
    setPendingValue("temperatureChangeSpeed", M.steps.temperatureChangeSpeed.values[state])
end

function M:onParkedThermalSpeedChanged(state)
    setPendingValue("parkedThermalSpeed", M.steps.temperatureChangeSpeed.values[state])
end

function M:onRoomHeatLossChanged(state)
    setPendingValue("roomHeatLoss", M.steps.roomHeatLoss.values[state])
end

function M:onRadiatorDirtInfluenceChanged(state)
    setPendingValue("maxDirtInfluence", M.steps.radiatorDirtInfluence.values[state])
end

function M:onWarmingBoostPowerChanged(state)
    setPendingValue("warmingBoostPower", M.steps.thermalPower.values[state])
end

function M:onCloggingSpeedChanged(state)
    setPendingValue("cloggingSpeed", M.steps.cloggingSpeed.values[state])
end

function M:onLubricationDryingSpeedChanged(state)
    setPendingValue("lubricationDryingSpeed", M.steps.lubricationDryingSpeed.values[state])
end

function M:onPuddleFadeSpeedChanged(state)
    setPendingValue("puddleFadeSpeed", M.steps.puddleFadeSpeed.values[state])
end

function M:onMainUpdateDelayChanged(state)
    setPendingValue("mainUpdateDelay", M.steps.mainUpdateDelay.values[state])
end

function M:onInactiveUpdateDelayChanged(state)
    setPendingValue("inactiveUpdateDelay", M.steps.inactiveUpdateDelay.values[state])
end

function M:onFieldInspectionDurationChanged(state)
    setPendingValue("fieldInspectionDuration", M.steps.fieldInspectionDuration.values[state])
end

function M:onPreShiftInspectionCacheChanged(state)
    setPendingValue("preShiftInspectionCache", (state == BinaryOptionElement.STATE_RIGHT))
end

-- ----------------------------------------------------------
--                         AI AND DIAGNOSTICS
-- ----------------------------------------------------------

function M:onAiOverloadAndOverheatControlChanged(state)
    setPendingValue("aiOverloadControl", (state == BinaryOptionElement.STATE_RIGHT))
end

function M:onContractVehicleProtectionChanged(state)
    setPendingValue("contractVehicleProtection", (state == BinaryOptionElement.STATE_RIGHT))
end

function M:onAiWorkerTargetStressChanged(state)
    setPendingValue("aiWorkerTargetStress", M.steps.aiWorkerTargetStress.values[state])
end

function M:onAiWorkerMinSpeedChanged(state)
    setPendingValue("aiWorkerMinSpeed", M.steps.aiWorkerMinSpeed.values[state])
end

function M:onAiWorkerSelfServiceChanged(state)
    setPendingValue("aiWorkerSelfService", (state == BinaryOptionElement.STATE_RIGHT))
end

function M:onAiWorkerRefusalChanged(state)
    setPendingValue("aiWorkerRefusal", (state == BinaryOptionElement.STATE_RIGHT))
end

function M:onWarningMessagesChanged(state)
    setPendingValue("enableWarningMessages", (state == BinaryOptionElement.STATE_RIGHT))
end

function M:onDebugModeChanged(state)
    setPendingValue("debugMode", (state == BinaryOptionElement.STATE_RIGHT))
end

function M:onExhaustSmokeChanged(state)
    setPendingValue("exhaustSmokeEnabled", (state == BinaryOptionElement.STATE_RIGHT))
end

function M:onSmokeSettingsClicked()
    if not canChangeADSSettings() or getPendingConfig().exhaustSmokeEnabled == false then return end
    local pending = getPendingConfig()
    local mission = g_currentMission
    ADS_SmokeSettingsDialog.show({
        LIFESPAN = pending.exhaustSmokeLifespan,
        SIZE = pending.exhaustSmokeSize,
        RATE = pending.exhaustSmokeRate
    }, function(values)
        if g_currentMission ~= mission or M.pendingConfig ~= pending or not canChangeADSSettings() then return end
        if values.LIFESPAN ~= nil then pending.exhaustSmokeLifespan = values.LIFESPAN end
        if values.SIZE ~= nil then pending.exhaustSmokeSize = values.SIZE end
        if values.RATE ~= nil then pending.exhaustSmokeRate = values.RATE end
        M.ads_hasPendingSettingsChange = true
        refreshCurrentSettingsPage()
    end)
end

function M:onUsedFluidsChanged(state)
    setPendingValue("usedFluidsEnabled", (state == BinaryOptionElement.STATE_RIGHT))
end

function M:onTriWallAutoLoadChanged(state)
    setPendingValue("triWallAutoLoad", state == BinaryOptionElement.STATE_RIGHT)
end

function M:onSimplifiedServiceChanged(state)
    setPendingValue("manualDrainEnabled", state ~= BinaryOptionElement.STATE_RIGHT)
end

function M:onInstantEvacuationChanged(state)
    setPendingValue("instantEvacuation", state == BinaryOptionElement.STATE_RIGHT)
end

-- ----------------------------------------------------------
--              DEFAULT SETTINGS AND LOCAL PREFERENCES
-- ----------------------------------------------------------

-- HUD preferences belong to the local player: they apply immediately and are
-- saved to the player's profile, not through the pending server config.
local function applyHudPreferences(values)
    for key, value in pairs(values) do
        ADS_Config.HUD[key] = value
    end
    ADS_Config.saveHudSettings()

    local hud = ADS_Main ~= nil and ADS_Main.hud or nil
    if hud ~= nil and hud.storeScaledValues ~= nil then
        hud:storeScaledValues()
    end
end

function M:onResetSettingsClicked()
    if not canChangeADSSettings() then
        return
    end
    local mission = g_currentMission

    YesNoDialog.show(function(shouldReset)
        if not shouldReset or g_currentMission ~= mission or not canChangeADSSettings() then
            return
        end

        -- An explicit reset covers every shared setting, even if another
        -- admin changed one that still looked like its default here.
        local tutorialMode = ADS_Config.getDefaultSettingValue("TUTORIAL.MODE")
        if ADS_Config.TUTORIAL.MODE ~= tutorialMode then ADS_Config.setTutorialMode(tutorialMode) end
        ADS_SettingsChangeEvent.send(ADS_SettingsSyncEvent.captureDefaultConfig())
        M.beginSettingsSession()
        applyHudPreferences(ADS_Config.HUD_DEFAULTS)
        refreshCurrentSettingsPage()
    end, nil, g_i18n:getText("ads_resetSettingsConfirm_message"), g_i18n:getText("ads_resetSettingsConfirm_title"))
end

function M:onHudSpeedMeterChanged(state)
    if not M.steps.hudSpeedMeter[state] then return end
    applyHudPreferences({ CUSTOM_SPEED_METER = state > 1, SPEED_METER_STYLE = math.max(1, state - 1) })
end

function M:onHudBrandedDashboardsChanged(state)
    applyHudPreferences({ BRANDED_DASHBOARDS = state == BinaryOptionElement.STATE_RIGHT })
end

function M:onHudShowOdometerChanged(state)
    applyHudPreferences({ SHOW_ODOMETER = state == BinaryOptionElement.STATE_RIGHT })
end

function M:onHudBackgroundOpacityChanged(state)
    applyHudPreferences({ BACKGROUND_OPACITY_BOOST = M.steps.hudBackgroundOpacity.values[state] })
end

function M:onHudDashboardChanged(state)
    if ADS_Config.HUD_DASHBOARDS[state] == nil or state == ADS_Config.HUD.DASHBOARD then return end
    applyHudPreferences({ DASHBOARD = state })
end

function M:onHudUnitSystemChanged(state)
    if ADS_Config.HUD_UNIT_SYSTEMS[state] == nil or state == ADS_Config.HUD.UNIT_SYSTEM then return end
    applyHudPreferences({ UNIT_SYSTEM = state })
    refreshCurrentSettingsPage()
end

function M:onHudFuelUnitChanged(state)
    if ADS_Config.HUD_FUEL_MODES[state] ~= nil then
        applyHudPreferences({ FUEL_MODE = state })
    end
end

function M:onHudSoftFocusConeChanged(state)
    applyHudPreferences({ SOFT_FOCUS_CONE = state == BinaryOptionElement.STATE_RIGHT })
end

function M:onHudShowLightSymbolsChanged(state)
    if not M.steps.hudLightSymbols[state] then return end
    applyHudPreferences({ SHOW_LIGHT_SYMBOLS = state > 1, LIGHT_SYMBOL_STYLE = math.max(1, state - 1) })
end

-- ==========================================================
--                         UI ELEMENT FACTORIES
-- ==========================================================

function M:addSectionHeader(inGameMenuSettingsFrame, titleText)
    local layout = inGameMenuSettingsFrame.settingsLayout
    local sectionRow = addProfiledElement(layout, BitmapElement.new(), "ads_menuSettingsSection")
    if sectionRow == nil then
        return
    end
    sectionRow.name = "sectionHeader"

    local titleElement = addProfiledElement(sectionRow, TextElement.new(), "ads_menuSettingsSectionTitle")
    if titleElement ~= nil then
        titleElement:setText(titleText)
        titleElement:onGuiSetupFinished()
    end

    local divider = addProfiledElement(sectionRow, BitmapElement.new(), "ads_menuSettingsSectionDivider")
    if divider ~= nil then
        divider:onGuiSetupFinished()
    end

    sectionRow:onGuiSetupFinished()
end

function M:addMultiTextOption(inGameMenuSettingsFrame, onClickCallback, texts, title, tooltip)
    local row = addProfiledElement(inGameMenuSettingsFrame.settingsLayout, BitmapElement.new(), "ads_menuSettingsRow")
    if row == nil then
        return nil
    end
    addSettingsRowSurface(row)

    local multiTextOption = addProfiledElement(row, MultiTextOptionElement.new(), "ads_menuSettingsMultiTextOption")
    multiTextOption.updateChildrenState = true
    multiTextOption.target = M
    multiTextOption:setCallback("onClickCallback", onClickCallback)
    multiTextOption:setTexts(texts)

    local multiTextOptionTooltip = addSettingsTooltip(multiTextOption, tooltip)
    addDisabledLockToSettingsRow(row, multiTextOption, tooltip)

    multiTextOption:onGuiSetupFinished()
    applyMultiTextOptionBackgroundProfile(multiTextOption)
    if multiTextOptionTooltip ~= nil then
        multiTextOptionTooltip:onGuiSetupFinished()
    end

    local multiTextOptionTitle = addSettingsRowTitle(row, title)
    if multiTextOptionTitle ~= nil then
        multiTextOptionTitle:onGuiSetupFinished()
    end
    row:onGuiSetupFinished()

    return multiTextOption
end

function M:addBinaryOption(inGameMenuSettingsFrame, onClickCallback, title, tooltip)
    local row = addProfiledElement(inGameMenuSettingsFrame.settingsLayout, BitmapElement.new(), "ads_menuSettingsRow")
    if row == nil then
        return nil
    end
    addSettingsRowSurface(row)

    local binaryOption = addProfiledElement(row, BinaryOptionElement.new(), "ads_menuSettingsBinaryOption")
    binaryOption.useYesNoTexts = true
    binaryOption.target = M
    binaryOption:setCallback("onClickCallback", onClickCallback)

    local binaryOptionTooltip = addSettingsTooltip(binaryOption, tooltip)
    addDisabledLockToSettingsRow(row, binaryOption, tooltip)

    binaryOption:onGuiSetupFinished()
    if binaryOptionTooltip ~= nil then
        binaryOptionTooltip:onGuiSetupFinished()
    end

    local binaryOptionTitle = addSettingsRowTitle(row, title)
    if binaryOptionTitle ~= nil then
        binaryOptionTitle:onGuiSetupFinished()
    end
    row:onGuiSetupFinished()

    return binaryOption
end

function M:addButtonOption(inGameMenuSettingsFrame, onClickCallback, title, text, tooltip)
    local row = addProfiledElement(inGameMenuSettingsFrame.settingsLayout, BitmapElement.new(), "ads_menuSettingsRow")
    if row == nil then
        return nil
    end
    addSettingsRowSurface(row)

    local button = addProfiledElement(row, ButtonElement.new(), "ads_settingsButton")
    button.target = M
    button:setCallback("onClickCallback", onClickCallback)
    button:setText(text)
    button.isAlwaysFocusedOnOpen = false
    button.focused = false

    -- The plate profile is a three part slice, so it needs the element that
    -- renders the rounded end caps the option plates use.
    local buttonBackground = addProfiledElement(button, ThreePartBitmapElement.new(), "ads_settingsButtonBg")
    local buttonTooltip = addSettingsTooltip(button, tooltip)

    button:onGuiSetupFinished()
    if buttonBackground ~= nil then
        buttonBackground:onGuiSetupFinished()
    end
    if buttonTooltip ~= nil then
        buttonTooltip:onGuiSetupFinished()
    end

    local buttonTitle = addSettingsRowTitle(row, title)
    if buttonTitle ~= nil then
        buttonTitle:onGuiSetupFinished()
    end
    row:onGuiSetupFinished()

    return button
end

-- ==========================================================
--                         OPTION DATA GENERATION
-- ==========================================================

function M:generateAllSteps()
    if self.steps.generated then return end

    for _, setting in ipairs({
        {"mainUpdateDelay", "UPDATE_DELAY"},
        {"inactiveUpdateDelay", "INACTIVE_UPDATE_DELAY"}
    }) do
        local definition = ADS_Config.MAIN[setting[2] .. "_TUNING"]
        self.steps[setting[1]] = createSteps(definition.min,
            (definition.max - definition.min) / definition.step + 1, definition.step, function(value)
                if value == 0 then return g_i18n:getText("ads_updateDelay_disabled") end
                if setting[2] == "INACTIVE_UPDATE_DELAY" then
                    return string.format(g_i18n:getText("ads_updateDelay_seconds"), value / 1000)
                end
                return string.format(g_i18n:getText("ads_updateDelay_milliseconds"), value)
            end)
    end

    do
        -- Wear speed as a percentage of the base rate (100% == 5 base hours,
        -- the former default service interval). The bounds match the legacy
        -- 1..1000 hour interval range of the removed hours option.
        local values = {
            0.005, 0.01, 0.02, 0.05,
            0.1, 0.2, 0.25, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9,
            1.0,
            1.1, 1.2, 1.3, 1.4, 1.5, 1.75, 2.0, 2.5, 3.0, 3.5, 4.0, 4.5, 5.0
        }
        local data = { values = values, texts = {} }
        for _, value in ipairs(values) do
            local percent = value * 100
            if percent < 1 then
                table.insert(data.texts, string.format("%.1f%%", percent))
            else
                table.insert(data.texts, string.format("%.0f%%", percent))
            end
        end

        self.steps.consumablesWear = data
    end

    do
        local data = { values = {}, texts = {} }

        local function addHourRange(startHour, endHour, stepHour)
            local hours = startHour
            while hours <= endHour + 0.0001 do
                table.insert(data.values, hours)
                table.insert(data.texts, string.format("%d h", hours))
                hours = hours + stepHour
            end
        end

        addHourRange(40, 200, 10)
        addHourRange(220, 500, 20)
        addHourRange(550, 1000, 50)
        addHourRange(2000, 10000, 1000)
        addHourRange(20000, 50000, 10000)

        self.steps.vehicleLifespan = data
    end

    do
        local data = createSteps(0.1, 30, 0.1, function(v)
            return string.format("%.0f%%", v * 100)
        end)

        for percent = 350, 1000, 50 do
            table.insert(data.values, percent / 100)
            table.insert(data.texts, string.format("%d%%", percent))
        end

        self.steps.systemStressRate = data
    end

    do
        local nominalCapacity = tonumber(ADS_Config.ELECTRICAL.BATTERY_NOMINAL_CAPACITY) or 150
        local data = { values = {}, texts = {} }
        local factors = {0.025, 0.05, 0.075, 0.1}

        for factor = 0.2, 1.0, 0.1 do
            table.insert(factors, factor)
        end

        for _, factor in ipairs(factors) do
            table.insert(data.values, factor)
            table.insert(data.texts, formatAh(nominalCapacity * factor))
        end

        self.steps.batteryCapacity = data
    end

    self.steps.alternatorMaxOutput = createSteps(100, 5, 50, function(v)
        return string.format("%d A", v)
    end)

    self.steps.mobileChargerBattery = createSteps(50, 4, 50, formatAh)

    self.steps.storageDischarge = createSteps(0, 5, 0.5, function(v)
        return string.format("%.0f%%", v * 100)
    end)

    local price = ADS_Config.ELECTRICITY.PRICE_TUNING
    self.steps.electricityPrice = createSteps(price.min, (price.max - price.min) / price.step + 1,
        price.step, function(value)
            return (string.format("%.2f", value):gsub("%.", g_i18n.decimalSeparator or "."))
        end)

    self.steps.ownWorkshopSalary = createSteps(0, 31, 10, function(v)
        return v == 0 and g_i18n:getText("ads_ownWorkshopSalary_zero") or string.format("%.0f%%", v)
    end)

    self.steps.ownWorkshopEquipmentPrice = createSteps(0, 31, 10, function(v)
        return v == 0 and g_i18n:getText("ads_ownWorkshopEquipmentPrice_zero") or string.format("%.0f%%", v)
    end)

    self.steps.ownWorkshopUpgradeDuration = createSteps(0, 31, 10, function(v)
        return v == 0 and g_i18n:getText("ads_ownWorkshopUpgradeDuration_zero") or string.format("%.0f%%", v)
    end)

    self.steps.maintPrice = createSteps(10, 30, 10, function(v)
        return string.format("%.0f%%", v)
    end)

    self.steps.maintDuration = createSteps(10, 30, 10, function(v)
        return string.format("%.0f%%", v)
    end)

    -- Real seconds per norm hour of self-service work: 30 s to 3 min.
    self.steps.selfRepairDuration = createSteps(30, 11, 15, function(v)
        return string.format("%d s", v)
    end)

    self.steps.hours = createSteps(0, 24, 1, function(v)
        return string.format("%02d:00", v)
    end)

    self.steps.thermalSensitivity = {
        values = {0.9, 1.0, 1.05, 1.1},
        texts  = {
            g_i18n:getText("ads_thermal_none"),
            g_i18n:getText("ads_thermal_mild"),
            g_i18n:getText("ads_thermal_default"),
            g_i18n:getText("ads_thermal_aggressive"),
        }
    }

    self.steps.temperatureChangeSpeed = createSteps(0.5, 16, 0.1, function(v)
        return string.format("%.1fx", v)
    end)

    local loss = ADS_Config.ROOM_PROBE.HEAT.LOSS_TUNING
    self.steps.roomHeatLoss = createSteps(loss.min, (loss.max - loss.min) / loss.step + 1, loss.step, function(v)
        return string.format("%d%%", v)
    end)

    do
        local data = { values = {0.0}, texts = {g_i18n:getText("ads_option_off")} }
        for percent = 10, 80, 10 do
            table.insert(data.values, percent / 100)
            table.insert(data.texts, string.format("%d%%", percent))
        end
        self.steps.radiatorDirtInfluence = data
    end

    do
        local data = { values = {1.0}, texts = {g_i18n:getText("ads_option_off")} }
        for multiplier = 2, 20 do
            table.insert(data.values, multiplier)
            table.insert(data.texts, string.format("%dx", multiplier))
        end
        self.steps.thermalPower = data
    end

    self.steps.cloggingSpeed = createSteps(0.1, 30, 0.1, function(v)
        return string.format("%.0f%%", v * 100)
    end)

    self.steps.lubricationDryingSpeed = createSteps(0.1, 30, 0.1, function(v)
        return string.format("%.0f%%", v * 100)
    end)

    do
        -- Fluid stain lifetime speed-up; the last entry (0) clears stains in seconds.
        local data = { values = {0.1, 0.2, 0.3, 0.5, 0.75, 1, 1.5, 2, 3, 5, 7.5, 10, 0}, texts = {} }
        for _, value in ipairs(data.values) do
            if value == 0 then
                table.insert(data.texts, g_i18n:getText("ads_puddleFadeSpeed_instant"))
            else
                table.insert(data.texts, string.format("x%s", tostring(value)))
            end
        end
        self.steps.puddleFadeSpeed = data
    end

    do
        local values = ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_POINT_OPTIONS_MS
        local texts = {g_i18n:getText("ads_fieldInspectionDuration_instant")}
        for index = 2, #values do
            local seconds = values[index] / 1000
            local decimals = seconds % 1 == 0 and 0 or 1
            texts[index] = g_i18n:formatNumber(seconds, decimals) .. " s"
        end
        self.steps.fieldInspectionDuration = {values = values, texts = texts}
    end

    self.steps.aiWorkerTargetStress = {
        values = {0.4, 0.3, 0.2, 0.1},
        texts = {
            g_i18n:getText("ads_aiWorkerTargetStress_relaxed"),
            g_i18n:getText("ads_aiWorkerTargetStress_balanced"),
            g_i18n:getText("ads_aiWorkerTargetStress_sensitive"),
            g_i18n:getText("ads_aiWorkerTargetStress_verySensitive"),
        }
    }

    self.steps.aiWorkerMinSpeed = createSteps(3, 8, 1, function(v)
        return string.format("%d km/h", v)
    end)

    do
        -- Show increasing transparency while keeping the saved opacity values unchanged.
        local data = { values = {}, texts = {} }
        for percent = 0, 40, 5 do
            table.insert(data.values, ADS_Config.getHudOpacityBoost((100 - percent) / 100))
            table.insert(data.texts, string.format("%d%%", percent))
        end
        self.steps.hudBackgroundOpacity = data
    end

    local function hudStyleOptions(path, choices)
        local texts = {}
        -- Only Vehicle Setup offers the first choice, "Use HUD".
        for i = 2, #choices do
            local key, suffix = ADS_Config.getHudStyleLabel(path, choices[i])
            texts[i - 1] = g_i18n:getText(key) .. suffix
        end
        return texts
    end
    self.steps.hudDashboard = hudStyleOptions("dashboard", ADS_Config.MODEL_DASHBOARDS)
    self.steps.hudSpeedMeter = hudStyleOptions("speedMeter", ADS_Config.MODEL_SPEED_METERS)
    self.steps.hudLightSymbols = hudStyleOptions("lightSymbols", ADS_Config.MODEL_LIGHT_SYMBOLS)
    self.steps.hudUnitSystem = {}
    for index, key in ipairs(ADS_Config.HUD_UNIT_SYSTEMS) do
        self.steps.hudUnitSystem[index] = g_i18n:getText(key)
    end

    self.steps.generated = true
end

-- ==========================================================
--                         STATE RESET
-- ==========================================================

function M.reset()
    M.steps = {}
    M.initialConfig = nil
    M.pendingConfig = nil
    M.ads_hasPendingSettingsChange = false
    M.embeddedPage = nil
end

-- ==========================================================
--                         BOOTSTRAP
-- ==========================================================

initializeState()
